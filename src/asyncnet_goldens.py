"""Generates units/fpc/Asyncio/asyncnet_goldens.inc from real CPython 3.12.

    LIB=<cpython>/Lib python3.12 src/asyncnet_goldens.py <certdir> [-v]

A program is a JSON object: "main" is a list of operations, and the other
keys are procedures that other tasks run, for a server the one for each
connection. An operation is ["verb", argument, ...]; each task has a log of
its own, as the order between tasks depends on the kernel, and so has each
protocol. units/fpc/Asyncio/asyncnet_program.inc runs the same programs."""

import gc
import json
import logging
import os
import random
import re
import signal
import socket
import ssl
import sys
import tempfile
import warnings
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import netscript                                             # noqa: E402

sys.modules['_asyncio'] = None
asyncio = netscript.module('asyncio')

RANDOM_READERS = 250
RANDOM_STREAMS = 250
KEYCERT, CACERT = netscript.cert_files(sys.argv[1])


def data(spec):
    if isinstance(spec, list):
        return spec[1].encode('latin-1') * spec[2]
    return spec.encode('latin-1')


def fmt(b):
    b = bytes(b)
    if len(b) <= 60:
        return repr(b)
    return '<%d bytes, crc %08x>' % (len(b), zlib.crc32(b))


class Failed(BaseException):
    pass


class Crash(Exception):
    pass


class FakeTransport(asyncio.Transport):
    def __init__(self, log, able):
        super().__init__()
        self.log = log
        self.able = able

    def pause_reading(self):
        if not self.able:
            raise NotImplementedError
        self.log.append('pause')

    def resume_reading(self):
        self.log.append('resume')

    def __repr__(self):
        return '<FakeTransport>'


class LogMixin:
    """logs its events; what it does besides is in opts"""

    def __init__(self, program, name, opts):
        self.p = program
        self.name = name
        self.opts = opts
        self.log = program.logs.setdefault(name, [])
        self.joined = False

    def event(self, text, method):
        self.joined = False
        self.log.append(text)
        if self.opts.get('raise') == method:
            raise ValueError('raised in ' + method)

    def connection_made(self, transport):
        self.transport = transport
        self.p.vars[self.name + '.t'] = transport
        self.p.vars[self.name + '.p'] = self
        self.event('made', 'made')

    def connection_lost(self, exc):
        self.p.signal(self.name + '.lost')
        self.event('lost %r' % exc, 'lost')

    def pause_writing(self):
        self.event('pause', 'pause')

    def resume_writing(self):
        self.event('resume', 'resume')


class LogProtocol(LogMixin, asyncio.Protocol):
    total = b''

    def got(self, d):
        d = bytes(d)
        if self.joined:
            self.log.pop()
        else:
            self.total = b''
        self.total += d
        self.log.append('data ' + ('' if self.opts.get('quiet') else
                                   fmt(self.total)))
        self.joined = True
        if self.opts.get('raise') == 'data':
            raise ValueError('raised in data')
        if self.opts.get('echo'):
            self.transport.write(d)
        if self.opts.get('closeon') and \
                self.opts['closeon'].encode() in self.total:
            self.transport.close()
        if self.opts.get('abortondata'):
            self.transport.abort()
        self.p.signal(self.name + '.data')

    def data_received(self, d):
        self.got(d)

    def eof_received(self):
        self.p.signal(self.name + '.eof')
        self.event('eof', 'eof')
        return self.opts.get('eof')


class LogBuffered(LogMixin, asyncio.BufferedProtocol):
    total = b''
    got = LogProtocol.got
    eof_received = LogProtocol.eof_received

    def get_buffer(self, sizehint):
        if self.opts.get('raise') == 'get_buffer':
            raise ValueError('raised in get_buffer')
        self.buf = bytearray(self.opts['buffered'])
        return memoryview(self.buf)

    def buffer_updated(self, n):
        self.got(self.buf[:n])


class LogDatagram(LogMixin, asyncio.DatagramProtocol):
    def datagram_received(self, d, addr):
        self.p.signal(self.name + '.data')
        self.event('dgram ' + fmt(d), 'dgram')
        if self.opts.get('echo'):
            self.transport.sendto(d, addr)

    def error_received(self, exc):
        self.p.signal(self.name + '.err')
        self.event('error %r' % exc, 'error')


class LogProcess(LogMixin, asyncio.SubprocessProtocol):
    def __init__(self, *args):
        super().__init__(*args)
        self.outs = {1: b'', 2: b''}

    def pipe_data_received(self, fd, d):
        self.outs[fd] += d
        self.p.signal(self.name + '.data')

    def pipe_connection_lost(self, fd, exc):
        # the ends of the pipes come in any order
        self.p.logs.setdefault('%s fd %d' % (self.name, fd), []).append(
            'pipe lost %r %s' % (exc, fmt(self.outs.get(fd, b''))))

    def process_exited(self):
        self.event('exited %s' % self.transport.get_returncode(), 'exited')


class Program:
    def __init__(self, source, tmp):
        self.source = source
        self.tmp = tmp
        self.logs = {}
        self.vars = {}
        self.events = {}
        self.ports = {}
        self.numbers = {}
        self.posix = False
        self.failed = False
        self.owned = []

    # ---- texts

    def clean(self, text):
        text = text.replace(self.tmp, 'DIR')
        for port in self.ports:
            text = re.sub(r"(?<![0-9a-z])%d(?![0-9a-z]| bytes)" % port,
                          'PORT', text)
        text = re.sub(r'fd=\d+', 'fd=N', text)
        text = re.sub(r' ?\(_ssl\.c:\d+\)', '', text)
        # OpenSSL 3.2 and later have another text for this error
        text = text.replace('[SSL] record layer failure',
                            '[SSL: WRONG_VERSION_NUMBER] wrong version number')
        text = re.sub(r'pid=\d+', 'pid=N', text)
        text = re.sub(r'<Process \d+>', '<Process N>', text)
        text = re.sub(r'<\w+\.Log[A-Za-z]* object', '<Log object', text)
        text = re.sub(r'(pid|pipe) \d+', r'\1 N', text)
        text = re.sub(r'took [\d.]+ ?ms', 'took T ms', text)
        return re.sub(r' at 0x[0-9a-f]+', ' at 0x', text)

    def debug_line(self, text):
        # which pipes are still open when a child ends is a matter of luck
        text = re.sub(r'^(INFO .*<_UnixSubprocessTransport) .*>',
                      r'\1>', text)
        return self.clean(text)

    def result(self):
        out = []
        for name in sorted(self.logs):
            log = self.logs[name]
            if name in ('debug', 'warnings'):
                # tasks and transports come in any order
                log = sorted(self.debug_line(text) for text in log
                             if not text.startswith('DEBUG Close <') and
                             # the child may have ended already
                             'communicate: stdin got' not in text and
                             not ('exec' in json.dumps(self.source) and
                                  text.endswith(' was closed by peer')))
            if log:
                out.append('[%s]' % name)
                out += log
        return self.clean('\n'.join(out))

    def signal(self, name):
        self.events.setdefault(name, asyncio.Event()).set()

    def number(self, name):
        n = self.numbers[name] = self.numbers.get(name, 0) + 1
        return '%s#%d' % (name, n)

    def handler(self, loop, context):
        self.logs.setdefault('loop', []).append(
            '%s | %r' % (re.sub(r' in callback .*', ' in callback',
                                    context['message'], flags=re.S),
                             context.get('exception')))

    # ---- running

    async def main(self):
        self.loop = asyncio.get_running_loop()
        self.loop.set_exception_handler(self.handler)
        if 'debug' in self.source:
            self.loop.set_debug(True)
            self.loop.slow_callback_duration = 1
            logging.getLogger('asyncio').setLevel(logging.DEBUG)
        await self.run('main', 'main', {})
        for _ in range(5):
            await asyncio.sleep(0)

    async def run(self, name, proc, scope):
        log = self.logs.setdefault(name, [])
        for op in self.source[proc]:
            try:
                res = await self.do(op, scope, log)
            except asyncio.CancelledError:
                log.append(op[0] + ' cancelled')
                raise
            except Crash as e:
                raise RuntimeError(*e.args) from None
            except Exception as e:
                log.append('%s !%r' % (op[0], e))
            else:
                if res is not None:
                    log.append('%s %s' % (op[0], res))

    def start(self):
        async def limited():
            self.runner = asyncio.create_task(self.main())
            done, _ = await asyncio.wait([self.runner], timeout=3)
            if not done:
                print('timeout', self.source, self.logs, file=sys.stderr)
                raise Failed
            self.runner.result()
        try:
            asyncio.run(limited())
        except Failed:
            self.failed = True
        logging.getLogger('asyncio').setLevel(logging.NOTSET)
        for thing in self.owned:
            thing.close()
        if 'debug' in self.source:
            # what was not closed gives warnings
            self.runner = self.loop = None
            self.vars.clear()
            self.events.clear()
            gc.collect()
        return self.result()

    def get(self, scope, name):
        return scope[name] if name in scope else self.vars[name]

    def options(self, opts, server):
        kw = {}
        if 'tls' in opts:
            if server:
                ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
                ctx.load_cert_chain(KEYCERT)
            else:
                ctx = ssl.create_default_context(cafile=CACERT)
                if opts['tls'] == 'unknown':
                    ctx = ssl.create_default_context()
                    ctx.load_verify_locations(KEYCERT)
            if opts['tls'] == '1.2':
                ctx.maximum_version = ssl.TLSVersion.TLSv1_2
            kw['ssl'] = ctx
        for name in ('limit', 'server_hostname', 'ssl_handshake_timeout',
                     'ssl_shutdown_timeout', 'happy_eyeballs_delay',
                     'interleave', 'all_errors', 'start_serving', 'backlog',
                     'family'):
            if name in opts:
                kw[name] = opts[name]
        return kw

    def context(self, opts, server):
        return self.options(opts, server)['ssl']

    def factory(self, name, opts, many=True):
        cls = LogBuffered if 'buffered' in opts else LogProtocol
        if opts.get('raise') == 'factory':
            def fail():
                raise ValueError('raised in factory')
            return fail
        return lambda: cls(self, self.number(name) if many else name, opts)

    def where(self, name):
        """the address of a server"""
        if name in self.vars:
            return self.vars[name + '.addr']
        s = socket.socket()          # a port that nobody uses
        s.bind(('127.0.0.1', 0))
        port = s.getsockname()[1]
        s.close()
        self.ports[port] = 1
        return ('127.0.0.1', port)

    def served(self, name, server):
        self.vars[name] = server
        if server.sockets:
            addr = server.sockets[0].getsockname()
            self.vars[name + '.addr'] = addr
            if isinstance(addr, tuple):
                self.ports[addr[1]] = 1

    def opened(self, name, transport):
        self.vars[name + '.t'] = transport
        addr = transport.get_extra_info('sockname')
        if isinstance(addr, tuple):
            self.ports[addr[1]] = 1

    def temp(self, content):
        path = os.path.join(self.tmp, 'file')
        with open(path, 'wb') as f:
            f.write(content)
        f = open(path, 'rb')
        self.owned.append(f)
        return f

    async def do(self, op, scope, log):
        verb, a = op[0], op[1:]
        method = getattr(self, 'do_' + verb, None)
        if method:
            return await method(scope, *a)
        if verb == 'log':
            log.append(a[0])
        elif verb == 'crash':
            raise Crash(a[0])
        elif verb == 'yield':
            for _ in range(a[0]):
                await asyncio.sleep(0)
        elif verb == 'sleep':
            await asyncio.sleep(a[0] / 1000)
        elif verb == 'set':
            self.signal(a[0])
        elif verb == 'wait':
            await self.events.setdefault(a[0], asyncio.Event()).wait()
        elif verb == 'until':
            data = self.events.setdefault(a[0] + '.data', asyncio.Event())
            while len(self.vars[a[0] + '.p'].total) < a[1]:
                data.clear()
                await data.wait()
        elif verb == 'clear':
            self.events.setdefault(a[0], asyncio.Event()).clear()
        elif verb == 'spawn':
            self.vars[a[0]] = asyncio.create_task(
                self.run(a[0], a[1], dict(scope)))
        elif verb == 'join':
            await asyncio.wait([self.vars[a[0]]], timeout=5)
            t = self.vars[a[0]]
            return 'cancelled' if t.cancelled() else None if t.done() \
                else 'pending'
        elif verb == 'cancel':
            self.vars[a[0]].cancel()
        elif verb == 'drop':
            scope.pop(a[0], None)
            self.vars.pop(a[0], None)
        else:
            return await self.stream(verb, self.get(scope, a[0]), *a[1:])

    # ---- streams

    async def stream(self, verb, x, *a):
        if verb == 'feed':
            x.feed_data(data(a[0]))
        elif verb == 'feedeof':
            x.feed_eof()
        elif verb == 'setexc':
            x.set_exception(ValueError(a[0]))
        elif verb == 'exc':
            return repr(x.exception())
        elif verb == 'settransport':
            x.set_transport(self.vars[a[0]])
        elif verb == 'rl':
            return fmt(await x.readline())
        elif verb == 'rn':
            return fmt(await x.read(a[0]))
        elif verb == 'skip':
            await x.read()
        elif verb == 'rx':
            return fmt(await x.readexactly(a[0]))
        elif verb == 'ru':
            return fmt(await x.readuntil(data(a[0])))
        elif verb == 'all':
            return ' '.join([fmt(line) async for line in x])
        elif verb == 'ateof':
            return str(x.at_eof())
        elif verb == 'repr':
            return repr(x)
        elif verb == 'w':
            x.write(data(a[0]))
        elif verb == 'wl':
            x.writelines([data(d) for d in a[0]])
        elif verb == 'drain':
            await x.drain()
        elif verb == 'eof':
            x.write_eof()
        elif verb == 'caneof':
            return str(x.can_write_eof())
        elif verb == 'close':
            x.close()
        elif verb == 'closing':
            return str(x.is_closing())
        elif verb == 'waitclosed':
            await x.wait_closed()
        elif verb == 'abort':
            getattr(x, 'transport', x).abort()
        elif verb == 'limits':
            getattr(x, 'transport', x).set_write_buffer_limits(
                high=a[0], low=a[1])
        elif verb == 'getlimits':
            return str(getattr(x, 'transport', x).get_write_buffer_limits())
        elif verb == 'bufsize':
            return str(getattr(x, 'transport', x).get_write_buffer_size())
        elif verb == 'pausereading':
            x.pause_reading()
        elif verb == 'resumereading':
            x.resume_reading()
        elif verb == 'reading':
            return str(x.is_reading())
        elif verb == 'trepr':
            return repr(getattr(x, 'transport', x))
        elif verb == 'extra':
            t = getattr(x, 'transport', x)
            o = t.get_extra_info('ssl_object')
            peer = t.get_extra_info('peername')
            return 'socket %s peer %s ssl %s' % (
                t.get_extra_info('socket') is not None,
                peer[0] if isinstance(peer, tuple) else repr(peer),
                o.version() if o else None)
        elif verb == 'cert':
            o = getattr(x, 'transport', x).get_extra_info('ssl_object')
            return str(dict(o.getpeercert()['subject'][-1]))
        elif verb == 'starttls':
            server, opts = a
            await x.start_tls(self.context(opts, server), **{
                k: v for k, v in self.options(opts, server).items()
                if k != 'ssl'})
        elif verb == 'sclose':
            x.close()
        elif verb == 'swaitclosed':
            await x.wait_closed()
        elif verb == 'serving':
            return str(x.is_serving())
        elif verb == 'sstart':
            await x.start_serving()
        elif verb == 'forever':
            await x.serve_forever()
        elif verb == 'sockets':
            return str(len(x.sockets))
        elif verb == 'pwait':
            return str(await x.wait())
        elif verb == 'pcode':
            return str(x.returncode)
        elif verb == 'comm':
            return ' '.join(fmt(d) if d is not None else 'None' for d in
                            await x.communicate(
                                None if a[0] is None else data(a[0])))
        elif verb == 'psignal':
            x.send_signal(a[0])
        elif verb == 'pterm':
            x.terminate()
        elif verb == 'pkill':
            x.kill()
        else:
            raise SystemError(verb)

    async def do_reader(self, scope, name, limit):
        self.vars[name] = asyncio.StreamReader(limit=limit)

    async def do_fake(self, scope, name, able):
        self.vars[name] = FakeTransport(self.logs.setdefault(name, []), able)

    async def do_serve(self, scope, name, proc, opts):
        async def connected(reader, writer):
            await self.run(self.number(proc), proc,
                           {'r': reader, 'w': writer})
        kw = self.options(opts, True)
        if 'unix' in opts:
            server = await asyncio.start_unix_server(
                connected, os.path.join(self.tmp, name), **kw)
        else:
            server = await asyncio.start_server(
                connected, opts.get('host', '127.0.0.1'), 0, **kw)
        self.served(name, server)

    async def do_open(self, scope, name, server, opts):
        kw = self.options(opts, False)
        addr = self.where(server)
        if isinstance(addr, tuple):
            if 'ssl' in kw:
                kw.setdefault('server_hostname', 'localhost')
            r, w = await asyncio.open_connection(
                opts.get('host', addr[0]), addr[1], **kw)
        else:
            r, w = await asyncio.open_unix_connection(addr, **kw)
        self.vars[name + '.r'], self.vars[name + '.w'] = r, w
        self.opened(name, w.transport)

    # ---- protocols

    async def do_listen(self, scope, name, opts):
        kw = self.options(opts, True)
        factory = self.factory(name, opts)
        if 'unix' in opts:
            server = await self.loop.create_unix_server(
                factory, os.path.join(self.tmp, name), **kw)
        else:
            server = await self.loop.create_server(
                factory, '127.0.0.1', 0, **kw)
        self.served(name, server)

    async def do_connect(self, scope, name, server, opts):
        kw = self.options(opts, False)
        addr = self.where(server)
        factory = self.factory(name, opts, False)
        if isinstance(addr, tuple):
            if 'ssl' in kw:
                kw.setdefault('server_hostname', 'localhost')
            t, p = await self.loop.create_connection(factory, *addr, **kw)
        else:
            t, p = await self.loop.create_unix_connection(factory, addr,
                                                          **kw)
        self.opened(name, t)

    async def do_sendfile(self, scope, name, content, offset, count,
                          fallback):
        x = self.get(scope, name)
        f = self.temp(data(content))
        n = await self.loop.sendfile(getattr(x, 'transport', x), f, offset,
                                     count, fallback=fallback)
        return '%d %d' % (n, f.tell())

    async def do_udp(self, scope, name, opts):
        kw = {}
        if 'local' in opts:
            kw['local_addr'] = ('127.0.0.1', 0)
        if 'remote' in opts:
            kw['remote_addr'] = self.where(opts['remote'])
        for k in 'family', 'allow_broadcast', 'reuse_port':
            if k in opts:
                kw[k] = opts[k]
        t, p = await self.loop.create_datagram_endpoint(
            lambda: LogDatagram(self, name, opts), **kw)
        self.vars[name] = t
        self.vars[name + '.addr'] = t.get_extra_info('sockname')
        self.opened(name, t)

    async def do_sendto(self, scope, name, d, to):
        self.vars[name].sendto(data(d), self.where(to) if to else None)

    async def do_bad(self, scope, what, opts):
        """calls with arguments that do not fit"""
        kw = dict(opts)
        kw.pop('tls', None)
        kw.update(self.options(opts, False))
        if 'sock' in kw:
            kind = kw.pop('sock')
            s = kw['sock'] = socket.socket(
                socket.AF_UNIX if kind == 'unix' else socket.AF_INET,
                socket.SOCK_DGRAM if kind == 'dgram' else
                socket.SOCK_STREAM)
            self.owned.append(s)
        if 'family' in kw:
            kw['family'] = socket.AddressFamily(kw['family'])
        for k in 'local_addr', 'remote_addr':
            if k in kw:
                kw[k] = tuple(kw[k])
        await getattr(self.loop, what)(asyncio.Protocol, **kw)

    # ---- sockets

    async def do_sockpair(self, scope, a, b):
        for name, s in zip((a, b), socket.socketpair()):
            s.setblocking(False)
            self.vars[name] = s
            self.owned.append(s)

    async def do_socks(self, scope, name, kind):
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM
                          if kind == 'udp' else socket.SOCK_STREAM)
        s.setblocking(False)
        self.owned.append(s)
        if kind != 'client':
            s.bind(('127.0.0.1', 0))
            if kind == 'server':
                s.listen()
            self.vars[name + '.addr'] = s.getsockname()
            self.ports[s.getsockname()[1]] = 1
        self.vars[name] = s

    async def do_srecv(self, scope, name, n):
        return fmt(await self.loop.sock_recv(self.vars[name], n))

    async def do_srecvall(self, scope, name):
        out = b''
        while d := await self.loop.sock_recv(self.vars[name], 65536):
            out += d
        return fmt(out)

    async def do_srecvinto(self, scope, name, n):
        buf = bytearray(n)
        got = await self.loop.sock_recv_into(self.vars[name], buf)
        return '%d %s' % (got, fmt(buf[:got]))

    async def do_srecvfrom(self, scope, name, n):
        d, addr = await self.loop.sock_recvfrom(self.vars[name], n)
        return '%s %s' % (fmt(d), addr[0])

    async def do_srecvfrominto(self, scope, name, n):
        buf = bytearray(n)
        got, addr = await self.loop.sock_recvfrom_into(self.vars[name], buf)
        return '%d %s %s' % (got, fmt(buf[:got]), addr[0])

    async def do_ssendall(self, scope, name, d):
        await self.loop.sock_sendall(self.vars[name], data(d))

    async def do_ssendto(self, scope, name, d, to):
        return str(await self.loop.sock_sendto(self.vars[name], data(d),
                                               self.where(to)))

    async def do_sconnect(self, scope, name, to):
        await self.loop.sock_connect(self.vars[name], self.where(to))
        self.ports[self.vars[name].getsockname()[1]] = 1

    async def do_saccept(self, scope, name, to):
        s, addr = await self.loop.sock_accept(self.vars[name])
        self.owned.append(s)
        self.vars[to] = s
        return addr[0]

    async def do_sockclose(self, scope, name):
        self.vars[name].close()

    async def do_ssendfile(self, scope, name, content, offset, count):
        f = self.temp(data(content))
        n = await self.loop.sock_sendfile(self.vars[name], f, offset, count)
        return '%d %d' % (n, f.tell())

    async def do_addreader(self, scope, name):
        """add_reader on a socket, or on the one of a transport"""
        x = self.vars[name]
        log = self.logs.setdefault(name + ' reader', [])

        def ready():
            log.append(fmt(x.recv(100)))
            self.signal(name + '.read')
        s = x if isinstance(x, socket.socket) else x.get_extra_info('socket')
        try:
            self.loop.add_reader(s.fileno(), ready)
        except RuntimeError as e:
            if not str(e):
                raise
            raise RuntimeError(str(e).replace(str(s.fileno()), 'N', 1))

    async def do_removereader(self, scope, name):
        return str(self.loop.remove_reader(self.vars[name].fileno()))

    async def do_accepted(self, scope, name, sock, opts):
        s = self.vars.pop(sock)
        self.owned.remove(s)
        t, p = await self.loop.connect_accepted_socket(
            self.factory(name, opts, False), s, **self.options(opts, True))
        self.opened(name, t)

    async def do_resolve(self, scope, host, port):
        infos = await self.loop.getaddrinfo(host, port,
                                            type=socket.SOCK_STREAM,
                                            family=socket.AF_INET)
        # some systems have localhost twice in their hosts file
        return ' '.join(dict.fromkeys(str(i[4]) for i in infos))

    async def do_nameinfo(self, scope, host, port):
        return str(await self.loop.getnameinfo(
            (host, port), socket.NI_NUMERICHOST | socket.NI_NUMERICSERV))

    # ---- pipes and processes

    async def do_pipes(self, scope, reader, writer, ropts, wopts):
        r, w = os.pipe()
        if reader:
            t, p = await self.loop.connect_read_pipe(
                self.factory(reader, ropts, False), open(r, 'rb', 0))
            self.vars[reader + '.t'] = t
        else:
            self.owned.append(open(r, 'rb', 0))
            self.vars[writer + '.end'] = self.owned[-1]
        if writer:
            t, p = await self.loop.connect_write_pipe(
                self.factory(writer, wopts, False), open(w, 'wb', 0))
            self.vars[writer + '.t'] = t
        else:
            self.owned.append(open(w, 'wb', 0))
            self.vars[reader + '.end'] = self.owned[-1]

    async def do_closeend(self, scope, name):
        self.vars[name + '.end'].close()

    async def do_filepipe(self, scope, what):
        f = self.temp(b'abc')
        if what == 'read':
            await self.loop.connect_read_pipe(asyncio.Protocol, f)
        else:
            await self.loop.connect_write_pipe(asyncio.Protocol, f)

    def popen(self, opts):
        modes = {'pipe': asyncio.subprocess.PIPE, 'none': None,
                 'null': asyncio.subprocess.DEVNULL,
                 'stdout': asyncio.subprocess.STDOUT}
        kw = {}
        for k in 'stdin', 'stdout', 'stderr':
            kw[k] = modes[opts.get(k, 'pipe')]
        for k in 'cwd', 'env', 'limit', 'start_new_session':
            if k in opts:
                kw[k] = opts[k]
        return kw

    async def do_exec(self, scope, name, args, opts):
        if isinstance(args, str):
            p = await asyncio.create_subprocess_shell(args,
                                                      **self.popen(opts))
        else:
            p = await asyncio.create_subprocess_exec(*args,
                                                     **self.popen(opts))
        self.vars[name] = p
        self.vars[name + '.r'] = p.stdout
        self.vars[name + '.e'] = p.stderr
        self.vars[name + '.w'] = p.stdin
        return ' '.join('None' if x is None else 'x' for x in
                        (p.stdin, p.stdout, p.stderr))

    async def do_pexec(self, scope, name, args, opts):
        kw = self.popen(opts)
        if isinstance(args, str):
            await self.loop.subprocess_shell(
                lambda: LogProcess(self, name, opts), args, **kw)
        else:
            await self.loop.subprocess_exec(
                lambda: LogProcess(self, name, opts), *args, **kw)

    async def do_pinfo(self, scope, name):
        t = self.vars[name + '.t']
        return '%s %s %s' % (t.get_returncode(), t.is_closing(), ' '.join(
            str(t.get_pipe_transport(i) is not None) for i in range(4)))

    async def do_pipew(self, scope, name, d):
        t = self.vars[name + '.t'].get_pipe_transport(0)
        t.write(data(d))

    async def do_pipeclose(self, scope, name, fd):
        self.vars[name + '.t'].get_pipe_transport(fd).close()

    async def do_tsignal(self, scope, name, signum):
        self.vars[name + '.t'].send_signal(signum)


# ---- programs

def P(title, main, **procs):
    return title, {'main': main, **procs}


ECHO = [['all', 'r']]
LINES = [['rl', 'r'], ['w', 'w', 'got it\n'], ['drain', 'w'], ['rl', 'r'],
         ['close', 'w'], ['waitclosed', 'w'], ['closing', 'w'],
         ['ateof', 'r']]


def both(kinds=('', 'unix', 'tls', '1.2')):
    for k in kinds:
        yield k, ({} if not k else {'unix': 1} if k == 'unix' else
                  {'tls': k if k != 'tls' else '1'})


PROGRAMS = [
    P('reader', [
        ['reader', 'r', 65536], ['repr', 'r'], ['feed', 'r', 'abc\ndef'],
        ['repr', 'r'], ['rl', 'r'], ['rn', 'r', 2], ['ateof', 'r'],
        ['feedeof', 'r'], ['rl', 'r'], ['rl', 'r'], ['ateof', 'r'],
        ['repr', 'r'], ['feed', 'r', 'x'], ['rx', 'r', 0], ['rx', 'r', 2],
        ['rx', 'r', -1], ['ru', 'r', ''], ['rn', 'r', 0], ['rn', 'r', -1]]),
    P('reader exceptions', [
        ['reader', 'r', 100], ['feed', 'r', 'abc\n'], ['exc', 'r'],
        ['setexc', 'r', 'broken'], ['exc', 'r'], ['repr', 'r'], ['rl', 'r'],
        ['rn', 'r', 1], ['rx', 'r', 1], ['rx', 'r', 0], ['ru', 'r', 'x'],
        ['all', 'r'], ['reader', 'z', 0]]),
    P('reader waits', [
        ['reader', 'r', 100], ['spawn', 'a', 'a'], ['spawn', 'b', 'b'],
        ['yield', 2], ['feed', 'r', 'one\n'], ['yield', 3],
        ['feed', 'r', 'two\n'], ['yield', 3], ['spawn', 'a2', 'a'],
        ['yield', 2], ['setexc', 'r', 'bad'], ['yield', 2],
        ['join', 'a'], ['join', 'b'], ['join', 'a2']],
      a=[['rl', 'r']], b=[['rl', 'r'], ['yield', 2], ['rl', 'r']]),
    P('reader cancelled', [
        ['reader', 'r', 100], ['spawn', 'a', 'a'], ['yield', 2],
        ['cancel', 'a'], ['yield', 2], ['repr', 'r'], ['feed', 'r', 'x\n'],
        ['rl', 'r'], ['join', 'a']], a=[['rl', 'r']]),
    P('reader limit', [
        ['reader', 'r', 4], ['fake', 't', True], ['settransport', 'r', 't'],
        ['settransport', 'r', 't'],
        ['feed', 'r', 'abcdefgh'], ['feed', 'r', 'i'], ['repr', 'r'],
        ['ru', 'r', '\n'], ['rx', 'r', 3], ['rl', 'r'],
        ['feed', 'r', 'abcdef\nxy\n'], ['ru', 'r', '\n'], ['rl', 'r'],
        ['rl', 'r'], ['feed', 'r', '0123456789'], ['rx', 'r', 10],
        ['repr', 'r']]),
    P('reader without pause', [
        ['reader', 'r', 2], ['fake', 't', False], ['settransport', 'r', 't'],
        ['feed', 'r', '12345'], ['repr', 'r'], ['settransport', 'r', 't']]),
    P('refused', [['open', 'c', 'nobody', {}], ['connect', 'c', 'nobody', {}],
                  ['open', 'c', 'nobody', {'all_errors': True}],
                  ['open', 'c', 'nobody', {'happy_eyeballs_delay': 0.1}]]),
    P('client callback fails', [
        ['serve', 's', 'h', {}], ['open', 'c', 's', {}], ['rl', 'c.r'],
        ['close', 'c.w'], ['waitclosed', 'c.w'], ['sclose', 's'],
        ['swaitclosed', 's']], h=[['w', 'w', 'x'], ['crash', 'oh']]),
    P('server states', [
        ['serve', 's', 'h', {'start_serving': False}], ['serving', 's'],
        ['sockets', 's'], ['sstart', 's'], ['serving', 's'],
        ['sstart', 's'], ['sclose', 's'], ['serving', 's'],
        ['sockets', 's'], ['repr', 's'], ['sclose', 's'],
        ['swaitclosed', 's'], ['forever', 's']], h=[]),
    P('serve forever', [
        ['serve', 's', 'h', {'start_serving': False}], ['spawn', 'f', 'f'],
        ['yield', 2], ['serving', 's'], ['forever', 's'],
        ['open', 'c', 's', {}], ['rl', 'c.r'], ['close', 'c.w'],
        ['waitclosed', 'c.w'], ['cancel', 'f'], ['join', 'f'],
        ['serving', 's']], h=[['w', 'w', 'hi\n'], ['close', 'w']],
      f=[['forever', 's']]),
    P('close ends serve_forever', [
        ['serve', 's', 'h', {}], ['spawn', 'f', 'f'], ['yield', 2],
        ['sclose', 's'], ['join', 'f'], ['serving', 's']], h=[],
      f=[['forever', 's']]),
    P('dropped writer', [
        ['serve', 's', 'h', {}], ['open', 'c', 's', {}], ['w', 'c.w', 'a\n'],
        ['wait', 'read'], ['drop', 'c.t'], ['drop', 'c.w'], ['drop', 'c.r'],
        ['wait', 'done'], ['sclose', 's'], ['swaitclosed', 's']],
      h=[['rl', 'r'], ['set', 'read'], ['rl', 'r'], ['close', 'w'],
         ['waitclosed', 'w'], ['set', 'done']]),
    P('not closed', [
        ['serve', 's', 'h', {}], ['open', 'c', 's', {}], ['rl', 'c.r'],
        ['listen', 't', {}], ['connect', 'd', 't', {}],
        ['udp', 'u', {'local': 1}]], h=[['w', 'w', 'hi\n'], ['sleep', 50]]),
    P('not closed, TLS', [
        ['listen', 't', {'tls': '1'}], ['connect', 'd', 't', {'tls': '1'}],
        ['yield', 5]]),
    P('pipes not closed', [
        ['pipes', 'r', 'w', {}, {}], ['yield', 3]]),
    P('processes not closed', [
        ['exec', 'p', ['sleep', '5'], {
            'stdin': 'none', 'stdout': 'none', 'stderr': 'null'}],
        ['yield', 3]]),
    P('writers dropped', [
        ['serve', 's', 'h', {}], ['open', 'c', 's', {}],
        ['drop', 'c.w'], ['drop', 'c.r'], ['drop', 'c.t'], ['sleep', 20],
        ['sclose', 's']],
      h=[['drop', 'r'], ['drop', 'w'], ['yield', 2]]),
    P('datagrams', [
        ['udp', 's', {'local': 1, 'echo': 1}],
        ['udp', 'c', {'remote': 's'}], ['repr', 'c'], ['sendto', 'c', 'hi',
                                                       None],
        ['wait', 'c.data'], ['clear', 'c.data'], ['sendto', 'c', '', None],
        ['sendto', 'c', 'x', 'nobody'], ['sendto', 'c', 'again', 's'],
        ['wait', 'c.data'], ['getlimits', 'c'], ['bufsize', 'c'],
        ['closing', 'c'], ['close', 'c'], ['closing', 'c'],
        ['wait', 'c.lost'], ['sendto', 'c', 'late', None], ['abort', 's'],
        ['wait', 's.lost'], ['repr', 's']]),
    P('datagrams to anyone', [
        ['udp', 's', {'local': 1, 'echo': 1}], ['udp', 'c', {'local': 1}],
        ['sendto', 'c', 'hi', 's'], ['wait', 'c.data'], ['clear', 'c.data'],
        ['udp', 'b', {'remote': 's', 'allow_broadcast': True}],
        ['sendto', 'b', 'broad', None], ['wait', 'b.data'],
        ['udp', 'f', {'family': 2}], ['sendto', 'f', 'any', 's'],
        ['wait', 'f.data'],
        ['close', 'f'], ['close', 'b'], ['close', 'c'], ['close', 's'],
        ['wait', 's.lost']]),
    P('datagram errors', [
        ['udp', 'c', {'remote': 'nobody'}], ['sendto', 'c', 'x', None],
        ['wait', 'c.err'], ['close', 'c'], ['wait', 'c.lost'],
        ['udp', 'u', {}]]),
    P('add_reader', [
        ['sockpair', 'a', 'b'], ['addreader', 'a'], ['ssendall', 'b', 'xy'],
        ['wait', 'a.read'], ['removereader', 'a'], ['removereader', 'a'],
        ['listen', 's', {}], ['connect', 'c', 's', {}],
        ['addreader', 'c.t'], ['close', 'c.t'], ['wait', 's#1.lost'],
        ['sclose', 's'], ['swaitclosed', 's']]),
    P('sockets', [
        ['socks', 's', 'server'], ['socks', 'c', 'client'],
        ['spawn', 'x', 'x'], ['yield', 2], ['sconnect', 'c', 's'],
        ['join', 'x'], ['ssendall', 'c', 'hello'], ['srecv', 'd', 3],
        ['srecvinto', 'd', 10], ['spawn', 'y', 'y'], ['yield', 2],
        ['ssendall', 'd', 'back'], ['join', 'y'], ['spawn', 'y2', 'y'],
        ['yield', 2], ['cancel', 'y2'], ['join', 'y2'],
        ['ssendall', 'd', 'more'], ['srecv', 'c', 9], ['sockclose', 'd'],
        ['srecv', 'c', 9]],
      x=[['saccept', 's', 'd']], y=[['srecvinto', 'c', 10]]),
    P('socket refused', [['socks', 'c', 'client'],
                         ['sconnect', 'c', 'nobody']]),
    P('socket datagrams', [
        ['socks', 'a', 'udp'], ['socks', 'b', 'udp'], ['spawn', 'x', 'x'],
        ['yield', 2], ['ssendto', 'a', 'hello', 'b'], ['join', 'x'],
        ['ssendto', 'b', 'world', 'a'], ['srecvfrominto', 'a', 20]],
      x=[['srecvfrom', 'b', 20]]),
    P('socket with a lot', [
        ['sockpair', 'a', 'b'], ['spawn', 'x', 'x'],
        ['ssendall', 'a', ['*', '0123456789', 100000]], ['sockclose', 'a'],
        ['join', 'x']], x=[['sleep', 60], ['srecvall', 'b']]),
    P('socket sendfile', [
        ['sockpair', 'a', 'b'], ['ssendfile', 'a', 'hello world', 0, None],
        ['srecv', 'b', 99], ['ssendfile', 'a', 'hello world', 6, None],
        ['srecv', 'b', 99], ['ssendfile', 'a', 'hello world', 2, 3],
        ['srecv', 'b', 99], ['ssendfile', 'a', '', 0, None],
        ['ssendfile', 'a', 'abc', 0, 0], ['ssendfile', 'a', 'abc', -1, 1],
        ['ssendfile', 'a', 'abc', 0, 100], ['srecv', 'b', 99]]),
    P('names', [['resolve', '127.0.0.1', 80], ['resolve', 'localhost', 80],
                ['nameinfo', '127.0.0.1', 80],
                ['resolve', 'no-such-host.invalid', 1]]),
    P('accepted socket', [
        ['socks', 's', 'server'], ['socks', 'c', 'client'],
        ['sconnect', 'c', 's'], ['saccept', 's', 'd'],
        ['accepted', 'p', 'd', {'echo': 1}], ['ssendall', 'c', 'hello'],
        ['srecv', 'c', 9], ['sockclose', 'c'], ['wait', 'p.lost']]),
    P('pipes', [
        ['pipes', 'r', 'w', {}, {}], ['trepr', 'r.t'], ['trepr', 'w.t'],
        ['w', 'w.t', 'hello'], ['wait', 'r.data'], ['caneof', 'w.t'],
        ['reading', 'r.t'], ['pausereading', 'r.t'], ['reading', 'r.t'],
        ['trepr', 'r.t'], ['resumereading', 'r.t'], ['getlimits', 'w.t'],
        ['limits', 'w.t', 100, None], ['getlimits', 'w.t'],
        ['bufsize', 'w.t'], ['eof', 'w.t'], ['closing', 'w.t'],
        ['trepr', 'w.t'], ['wait', 'r.lost'], ['trepr', 'w.t'],
        ['w', 'w.t', 'x'], ['closing', 'r.t']]),
    P('pipe with a lot', [
        ['pipes', 'r', 'w', {}, {}], ['pausereading', 'r.t'],
        ['w', 'w.t', ['*', 'abcdefgh', 100000]], ['resumereading', 'r.t'],
        ['close', 'w.t'], ['wait', 'r.lost'], ['wait', 'w.lost']]),
    P('pipe with an end', [
        ['pipes', '', 'w', {}, {}], ['closeend', 'w'], ['wait', 'w.lost'],
        ['pipes', 'r', '', {}, {}], ['closeend', 'r'], ['wait', 'r.lost'],
        ['pipes', '', 'x', {}, {}],
        ['w', 'x.t', ['*', 'abcdefgh', 100000]], ['closeend', 'x'],
        ['wait', 'x.lost'], ['pipes', 'q', 'z', {}, {}], ['abort', 'z.t'],
        ['wait', 'z.lost'], ['wait', 'q.lost'],
        ['pipes', 'q2', 'z2', {}, {}], ['close', 'q2.t'],
        ['wait', 'z2.lost'], ['wait', 'q2.lost'], ['w', 'z2.t', 'x']]),
    P('files are no pipes', [['filepipe', 'read'], ['filepipe', 'write']]),
    P('processes', [
        ['exec', 'p', 'cat; echo err >&2; exit 3', {}], ['pcode', 'p'],
        ['comm', 'p', 'some input'], ['pcode', 'p'], ['pwait', 'p'],
        ['repr', 'p'], ['pterm', 'p'],
        ['exec', 'p', ['echo', 'a b', 'c'], {'stdin': 'none',
                                             'stderr': 'null'}],
        ['comm', 'p', None], ['exec', 'p', ['nosuchprogram'], {}],
        ['exec', 'p', ['/'], {}], ['exec', 'p', ['ls'],
                                   {'cwd': '/nosuchdir'}],
        ['exec', 'p', 'pwd; echo $A$B', {'cwd': '/', 'env': {'A': '1',
                                                            'B': 'zwei'}}],
        ['comm', 'p', None],
        ['exec', 'p', 'echo out; echo err >&2', {'stderr': 'stdout'}],
        ['comm', 'p', None], ['exec', 'p', 'exit 7', {
            'stdin': 'null', 'stdout': 'null', 'stderr': 'null'}],
        ['pwait', 'p'], ['pcode', 'p']]),
    P('process with a lot', [
        ['exec', 'p', ['cat'], {}],
        ['comm', 'p', ['*', '0123456789', 100000]],
        ['exec', 'p', ['true'], {}],
        ['comm', 'p', ['*', '0123456789', 100000]], ['pcode', 'p']]),
    P('process, step by step', [
        ['exec', 'p', ['cat'], {'stderr': 'none', 'limit': 10}],
        ['w', 'p.w', 'one\ntwo\n'], ['drain', 'p.w'], ['rl', 'p.r'],
        ['rl', 'p.r'], ['w', 'p.w', '0123456789abcdef\n'], ['rl', 'p.r'],
        ['close', 'p.w'], ['waitclosed', 'p.w'], ['rn', 'p.r', -1],
        ['pwait', 'p']]),
    P('signals to a process', [
        ['exec', 'p', ['sleep', '30'], {}], ['pterm', 'p'], ['pwait', 'p'],
        ['pcode', 'p'], ['exec', 'p', ['sleep', '30'], {}], ['pkill', 'p'],
        ['pwait', 'p'], ['exec', 'p', 'kill -INT $$; sleep 1', {}],
        ['pwait', 'p'], ['exec', 'p', ['sleep', '30'], {}],
        ['psignal', 'p', 1], ['pwait', 'p'], ['psignal', 'p', 1]]),
    P('waiting for a process is cancelled', [
        ['exec', 'p', ['sleep', '30'], {}], ['spawn', 'x', 'x'],
        ['yield', 2], ['cancel', 'x'], ['join', 'x'], ['pkill', 'p'],
        ['pwait', 'p']], x=[['comm', 'p', None]]),
    P('process protocol', [
        ['pexec', 'p', 'read a; echo $a; echo err >&2; exit 5', {}],
        ['pinfo', 'p'], ['pipew', 'p', 'line\n'], ['wait', 'p.lost'],
        ['pinfo', 'p'], ['tsignal', 'p', 15],
        ['pexec', 'q', ['cat'], {'stderr': 'null'}], ['pinfo', 'q'],
        ['pipew', 'q', 'all of it'], ['pipeclose', 'q', 0],
        ['wait', 'q.lost'], ['pinfo', 'q'],
        ['pexec', 'k', ['sleep', '30'], {}], ['close', 'k.t'],
        ['close', 'k.t'], ['wait', 'k.lost'], ['pinfo', 'k'],
        ['pexec', 'n', ['nosuchprogram'], {}]]),
]

for kind, opts in both():
    k = ' ' + kind
    PROGRAMS += [
        P('lines' + k, [
            ['serve', 's', 'h', opts], ['open', 'c', 's', opts],
            ['extra', 'c.w'], ['caneof', 'c.w'], ['getlimits', 'c.w'],
            ['bufsize', 'c.w'], ['w', 'c.w', 'first\n'], ['drain', 'c.w'],
            ['rl', 'c.r'], ['w', 'c.w', 'second\n'], ['rl', 'c.r'],
            ['ateof', 'c.r'], ['close', 'c.w'], ['waitclosed', 'c.w'],
            ['closing', 'c.w'], ['drain', 'c.w'],
            *([] if 'tls' in opts else [['w', 'c.w', 'late']]),
            ['sclose', 's'], ['swaitclosed', 's'], ['trepr', 'c.w']],
          h=LINES),
        P('a lot' + k, [
            ['serve', 's', 'h', opts], ['open', 'c', 's', opts],
            ['w', 'c.w', ['*', '0123456789', 200000]], ['drain', 'c.w'],
            ['wl', 'c.w', ['a', ['*', 'xyz', 100000], '', 'b\n']],
            ['drain', 'c.w'], ['rl', 'c.r'],
            ['close', 'c.w'], ['waitclosed', 'c.w'],
            ['sclose', 's'], ['swaitclosed', 's']],
          h=[['rx', 'r', 2000000], ['rx', 'r', 300003],
             ['w', 'w', 'thanks\n'], ['rl', 'r'], ['close', 'w'],
             ['waitclosed', 'w']]),
        P('protocols' + k, [
            ['listen', 's', {**opts, 'echo': 1}],
            ['connect', 'c', 's', opts], ['trepr', 'c.t'],
            ['w', 'c.t', 'hello'], ['wait', 'c.data'], ['reading', 'c.t'],
            ['pausereading', 'c.t'], ['reading', 'c.t'],
            ['pausereading', 'c.t'], ['clear', 'c.data'],
            ['resumereading', 'c.t'], ['resumereading', 'c.t'],
            ['w', 'c.t', ' again'], ['wait', 'c.data'], ['close', 'c.t'],
            ['close', 'c.t'], ['wait', 'c.lost'], ['wait', 's#1.lost'],
            ['closing', 'c.t'],
            *([] if 'tls' in opts else [['w', 'c.t', 'x']]),
            ['trepr', 'c.t'], ['sclose', 's'], ['swaitclosed', 's']]),
        P('server closes' + k, [
            ['listen', 's', {**opts, 'closeon': 'q'}],
            ['connect', 'c', 's', {**opts, 'buffered': 3}],
            ['w', 'c.t', 'abc'], ['w', 'c.t', 'q'], ['wait', 'c.lost'],
            ['wait', 's#1.lost'], ['sclose', 's'], ['swaitclosed', 's']]),
        P('buffered' + k, [
            ['listen', 's', {**opts, 'buffered': 7, 'echo': 1}],
            ['connect', 'c', 's', {**opts, 'buffered': 1000}],
            ['w', 'c.t', '0123456789abcdefghij'], ['until', 'c', 20],
            ['close', 'c.t'], ['wait', 's#1.lost'], ['sclose', 's'],
            ['swaitclosed', 's']]),
        P('flow control' + k, [
            ['listen', 's', opts], ['connect', 'c', 's', opts],
            ['yield', 3],
            ['pausereading', 's#1.t'], ['limits', 'c.t', 1000, 10],
            ['getlimits', 'c.t'], ['limits', 'c.t', None, 5],
            ['getlimits', 'c.t'], ['limits', 'c.t', 1, 2],
            ['limits', 'c.t', 0, None], ['getlimits', 'c.t'],
            ['w', 'c.t', ['*', 'abcdefgh', 1500000]],
            ['resumereading', 's#1.t'], ['close', 'c.t'],
            ['wait', 's#1.lost'], ['wait', 'c.lost'],
            ['sclose', 's'], ['swaitclosed', 's']]),
        P('abort' + k, [
            ['listen', 's', opts], ['connect', 'c', 's', opts],
            ['w', 'c.t', 'hello'], ['wait', 's#1.data'], ['abort', 'c.t'],
            ['wait', 'c.lost'], ['wait', 's#1.lost'], ['sclose', 's'],
            ['swaitclosed', 's']]),
        P('cancelled reads' + k, [
            ['serve', 's', 'h', opts], ['open', 'c', 's', opts],
            ['spawn', 'x', 'x'], ['yield', 3], ['cancel', 'x'],
            ['join', 'x'], ['set', 'go'], ['rl', 'c.r'], ['close', 'c.w'],
            ['waitclosed', 'c.w'], ['sclose', 's'], ['swaitclosed', 's']],
          h=[['wait', 'go'], ['w', 'w', 'late\n'], ['rl', 'r'],
             ['close', 'w'], ['waitclosed', 'w']], x=[['rl', 'c.r']]),
        P('sendfile' + k, [
            ['serve', 's', 'h', opts], ['open', 'c', 's', opts],
            ['w', 'c.w', 'before '],
            ['sendfile', 'c.w', ['*', '0123456789', 20000], 0, None, True],
            ['sendfile', 'c.w', 'hello world', 6, 3, True],
            ['sendfile', 'c.w', 'hello world', 0, None, False],
            ['w', 'c.w', ' after\n'], ['rl', 'c.r'], ['close', 'c.w'],
            ['waitclosed', 'c.w'],
            ['sendfile', 'c.w', 'x', 0, None, True],
            ['sclose', 's'], ['swaitclosed', 's']],
          h=[['rx', 'r', 200010], ['ru', 'r', ' after\n'], ['w', 'w', 'ok\n'],
             ['rl', 'r'], ['close', 'w'], ['waitclosed', 'w']]),
    ]
    PROGRAMS += [
        P('raise in %s%s' % (what, k), [
            ['listen', 's', {**opts, 'raise': what, **extra}],
            ['connect', 'c', 's', opts], ['w', 'c.t', 'hello'],
            ['eof', 'c.t'] if 'tls' not in opts else ['yield', 1],
            ['sleep', 100], ['close', 'c.t'], ['sleep', 100],
            ['sclose', 's'], ['swaitclosed', 's']])
        for what, extra in (('made', {}), ('data', {}), ('eof', {}),
                            ('lost', {}), ('get_buffer', {'buffered': 9}),
                            ('data', {'buffered': 9}))]

for kind, opts in both(('', 'unix')):
    k = ' ' + kind
    PROGRAMS += [
        P('half closed' + k, [
            ['serve', 's', 'h', opts], ['open', 'c', 's', opts],
            ['w', 'c.w', 'a\nb\nc'], ['eof', 'c.w'], ['eof', 'c.w'],
            ['w', 'c.w', 'x'], ['wl', 'c.w', ['x']], ['rn', 'c.r', -1],
            ['ateof', 'c.r'], ['close', 'c.w'], ['waitclosed', 'c.w'],
            ['sclose', 's'], ['swaitclosed', 's']],
          h=[['all', 'r'], ['ateof', 'r'], ['w', 'w', 'the end'],
             ['close', 'w'], ['waitclosed', 'w']]),
        P('eof keeps open' + k, [
            ['listen', 's', {**opts, 'eof': True}],
            ['connect', 'c', 's', opts], ['w', 'c.t', 'x'], ['eof', 'c.t'],
            ['wait', 's#1.eof'], ['closing', 's#1.t'],
            ['w', 's#1.t', 'still'], ['wait', 'c.data'],
            ['close', 's#1.t'], ['wait', 'c.lost'], ['sclose', 's'],
            ['swaitclosed', 's']]),
        P('eof closes' + k, [
            ['listen', 's', opts], ['connect', 'c', 's', opts],
            # whether the write would pause depends on the kernel's buffers
            ['limits', 'c.t', 5000000, 1000],
            ['w', 'c.t', ['*', 'x', 3000000]], ['eof', 'c.t'],
            ['wait', 'c.lost'], ['wait', 's#1.lost'], ['sclose', 's'],
            ['swaitclosed', 's']]),
        P('start_tls' + k, [
            ['serve', 's', 'h', opts], ['open', 'c', 's', opts],
            ['w', 'c.w', 'STARTTLS\n'], ['rl', 'c.r'],
            ['starttls', 'c.w', False, {'tls': '1',
                                        'server_hostname': 'localhost'}],
            ['extra', 'c.w'], ['cert', 'c.w'], ['w', 'c.w', 'secret\n'],
            ['rl', 'c.r'], ['close', 'c.w'], ['waitclosed', 'c.w'],
            ['sclose', 's'], ['swaitclosed', 's']],
          h=[['rl', 'r'], ['w', 'w', 'go\n'],
             ['starttls', 'w', True, {'tls': '1'}], ['rl', 'r'],
             ['w', 'w', 'whisper\n'], ['rl', 'r'], ['close', 'w'],
             ['waitclosed', 'w']]),
        P('start_tls fails' + k, [
            ['serve', 's', 'h', opts], ['open', 'c', 's', opts],
            ['starttls', 'c.w', False, {'tls': '1',
                                        'ssl_handshake_timeout': 5.0}],
            ['waitclosed', 'c.w'],
            ['sclose', 's'], ['swaitclosed', 's']],
          h=[['rx', 'r', 1], ['w', 'w', 'no TLS here\n'], ['skip', 'r'],
             ['close', 'w'], ['waitclosed', 'w']]),
    ]

PROGRAMS += [
    P('certificate not trusted', [
        ['serve', 's', 'h', {'tls': '1'}],
        ['open', 'c', 's', {'tls': 'unknown'}],
        ['connect', 'c', 's', {'tls': 'unknown'}],
        ['sclose', 's'], ['swaitclosed', 's']], h=[]),
    P('certificate for another host', [
        ['serve', 's', 'h', {'tls': '1'}],
        ['open', 'c', 's', {'tls': '1', 'server_hostname': 'example.org'}],
        ['sclose', 's'], ['swaitclosed', 's']], h=[]),
    P('handshake with no TLS', [
        ['listen', 's', {'quiet': 1}],
        ['open', 'c', 's', {'tls': '1', 'ssl_handshake_timeout': 0.05}],
        ['open', 'c', 's', {'tls': '1', 'ssl_handshake_timeout': 0.0}],
        ['open', 'c', 's', {'tls': '1', 'ssl_shutdown_timeout': -1.0}],
        ['sclose', 's'], ['swaitclosed', 's']]),
    P('shutdown times out', [
        ['listen', 's', {'tls': '1.2', 'quiet': 1}],
        ['connect', 'c', 's', {'tls': '1.2', 'ssl_shutdown_timeout': 0.05}],
        ['yield', 5], ['pausereading', 's#1.t'],
        ['w', 'c.t', ['*', 'x', 9000000]], ['close', 'c.t'],
        ['wait', 'c.lost'], ['resumereading', 's#1.t'],
        ['wait', 's#1.lost'], ['sclose', 's'], ['swaitclosed', 's']]),
    P('happy eyeballs', [
        ['serve', 's', 'h', {}],
        ['open', 'c', 's', {'happy_eyeballs_delay': 0.25,
                            'host': 'localhost'}],
        ['rl', 'c.r'], ['close', 'c.w'], ['waitclosed', 'c.w'],
        ['open', 'c', 's', {'happy_eyeballs_delay': 0.25, 'interleave': 2}],
        ['rl', 'c.r'], ['close', 'c.w'], ['waitclosed', 'c.w'],
        ['sclose', 's'], ['swaitclosed', 's']],
      h=[['w', 'w', 'hi\n'], ['close', 'w'], ['waitclosed', 'w']]),
    P('bad arguments', [['bad', what, opts] for what, opts in (
        ('create_connection', {}),
        ('create_connection', {'server_hostname': 'x', 'host': 'x',
                               'port': 1}),
        ('create_connection', {'ssl_handshake_timeout': 1.0, 'host': 'x',
                               'port': 1}),
        ('create_connection', {'ssl_shutdown_timeout': 1.0, 'host': 'x',
                               'port': 1}),
        ('create_connection', {'tls': '1', 'sock': 'inet'}),
        ('create_connection', {'host': 'x', 'port': 1, 'sock': 'inet'}),
        ('create_connection', {'sock': 'dgram'}),
        ('create_connection', {'host': '127.0.0.1', 'port': 1,
                               'local_addr': ['127.0.0.2', 0],
                               'family': 10}),
        ('create_connection', {'host': '127.0.0.1', 'port': 1,
                               'local_addr': ['::1', 0]}),
        ('create_connection', {'host': '127.0.0.1', 'port': 1,
                               'local_addr': ['8.8.8.8', 0]}),
        ('create_server', {}),
        ('create_server', {'host': '127.0.0.1', 'port': 1,
                           'sock': 'inet'}),
        ('create_server', {'sock': 'dgram'}),
        ('create_server', {'host': '127.0.0.1', 'port': 1,
                           'ssl_handshake_timeout': 1.0}),
        ('create_server', {'host': '8.8.8.8', 'port': 0}),
        ('create_unix_connection', {}),
        ('create_unix_connection', {'path': '/nosuch/path'}),
        ('create_unix_connection', {'path': 'x', 'sock': 'unix'}),
        ('create_unix_connection', {'sock': 'inet'}),
        ('create_unix_connection', {'path': 'x', 'server_hostname': 'x'}),
        ('create_unix_connection', {'path': 'x', 'tls': '1'}),
        ('create_unix_server', {}),
        ('create_unix_server', {'path': 'x', 'sock': 'unix'}),
        ('create_unix_server', {'sock': 'inet'}),
        ('create_unix_server', {'path': '/nosuch/path'}),
        ('create_datagram_endpoint', {}),
        ('create_datagram_endpoint', {'sock': 'inet'}),
        ('create_datagram_endpoint', {'sock': 'dgram', 'family': 2,
                                      'local_addr': ['127.0.0.1', 1]}),
        ('create_datagram_endpoint', {'local_addr': ['8.8.8.8', 0]}),
        ('create_datagram_endpoint', {'local_addr': ['127.0.0.1', 0],
                                      'remote_addr': ['::1', 1]}),
    )]),
]


# ---- random programs

class Maker:
    def __init__(self, seed):
        self.r = random.Random(seed)

    def text(self, longest):
        r = self.r
        return ''.join(r.choice('ab\n;') for _ in range(r.randrange(longest)))

    def reader(self):
        """a reader without a connection"""
        r = self.r
        limit = r.choice((1, 3, 8, 65536))
        main = [['reader', 'r', limit]]
        if r.random() < 0.7:
            main += [['fake', 't', r.random() < 0.9],
                     ['settransport', 'r', 't']]
        procs = {}
        for name in 'abc'[:r.randint(1, 3)]:
            ops = []
            for _ in range(r.randint(1, 6)):
                ops.append(r.choice((
                    ['rl', 'r'], ['rn', 'r', r.randint(-1, 6)],
                    ['rx', 'r', r.randint(0, 9)],
                    ['ru', 'r', r.choice(('\n', ';', 'ab', '\n\n', 'a;b'))],
                    ['ateof', 'r'], ['repr', 'r'], ['yield', r.randint(1, 4)],
                    ['all', 'r'] if r.random() < 0.2 else ['rl', 'r'])))
            procs[name] = ops
            main.append(['spawn', name, name])
        for _ in range(r.randint(2, 12)):
            main.append(['feed', 'r', self.text(12)])
            if r.random() < 0.7:
                main.append(['yield', r.randint(1, 5)])
            if r.random() < 0.08:
                main += [['cancel', r.choice(list(procs))], ['yield', 2]]
        main.append(['feedeof', 'r'] if r.random() < 0.8 else
                    ['setexc', 'r', 'end'])
        main += [['yield', 40], ['repr', 'r']]
        main += [['join', name] for name in procs]
        return {'main': main, **procs}

    def streams(self):
        """two sides that know what the other one sends"""
        r = self.r
        kind, opts = r.choice(list(both()))
        copts, sopts = dict(opts), dict(opts)
        if r.random() < 0.3:
            copts['limit'] = r.choice((10, 1000))
        if r.random() < 0.3:
            sopts['limit'] = r.choice((10, 1000))
        c, s = [], []
        for _ in range(r.randint(1, 8)):
            a, b, w, rd = (c, s, 'c.w', 'r') if r.random() < 0.5 else \
                (s, c, 'w', 'c.r')
            size = r.choice((3, 30, 300, 3000, 90000, 700000))
            size = r.randint(1, size)
            unit = r.choice(('abc', 'x', '0123456789', 'qwerty;'))
            if r.random() < 0.5:
                d = ['*', unit, size // len(unit) + 1]
                a.append(['w', w, d])
                size = len(unit) * d[2]
                pieces = r.randint(1, 3)
                for i in range(pieces):
                    n = size if i == pieces - 1 else r.randint(0, size)
                    b.append(['rx', rd, n])
                    size -= n
            else:
                size = min(size, 60000)
                limit = (copts if rd == 'c.r' else sopts).get('limit', 65536)
                size = min(size, limit)
                d = ['*', 'l', size - 1]
                a.append(['wl', w, [d, '\n']] if r.random() < 0.5 else
                         ['w', w, 'l' * (size % 50) + '\n'])
                b.append(r.choice((['rl', rd], ['ru', rd, '\n'])))
            if r.random() < 0.5:
                a.append(['drain', w])
        a, b, w, rd, ow, ord_ = r.choice((
            (c, s, 'c.w', 'r', 'w', 'c.r'), (s, c, 'w', 'c.r', 'c.w', 'r')))
        if r.random() < 0.4:
            a.append(['w', w, 'the last words'])
        end = r.random()
        if end < 0.3 and 'tls' not in opts:
            a.append(['eof', w])
            b += [['rn', rd, -1], ['ateof', rd], ['w', ow, 'answer']]
            b.append(['close', ow])
            a += [['rn', ord_, -1], ['close', w]]
        else:
            a.append(['close', w])
            b.append(r.choice((['rn', rd, -1], ['all', rd],
                               ['rx', rd, 1000])))
            b += [['ateof', rd]] if b[-1][0] == 'rn' else []
            b.append(['close', ow])
        for ops, x in (c, 'c.w'), (s, 'w'):
            ops += [['waitclosed', x], ['closing', x]]
        return {'main': [['serve', 's', 'h', sopts], ['open', 'c', 's', copts],
                         *c, ['sclose', 's'], ['swaitclosed', 's']], 'h': s}


# ---- writing

class Handler(logging.Handler):
    program = None

    def emit(self, record):
        if self.program:
            self.program.logs.setdefault(
                'loop' if record.levelno >= logging.WARNING else 'debug',
                []).append(record.levelname + ' ' + record.getMessage())


def run(source):
    with tempfile.TemporaryDirectory() as tmp:
        gc.collect()
        p = Handler.program = Program(source, tmp)
        with warnings.catch_warnings():
            warnings.simplefilter('always')

            def show(message, category, *a, **kw):
                # the sockets and files below the transports have their own
                if not re.match('unclosed (<socket|file)|subprocess',
                                str(message)):
                    p.logs.setdefault('warnings', []).append(
                        '%s %s' % (category.__name__, message))

            warnings.showwarning = show
            if 'debug' not in source:
                warnings.simplefilter('ignore')
            text = p.start()
        Handler.program = None
        return None if p.failed else text


POSIX = re.compile(r"Errno|Error\(\d|unix|\"exec|pexec|pipes|filepipe|"
                   r"family|sockpair|local_addr|resolve|reuse|"
                   r'"title": ?"sendfile"')


LONG = re.compile('lot|flow control|sendfile|reader$|reader |times out')


def main():
    logging.getLogger('asyncio').addHandler(Handler())
    logging.getLogger('asyncio').propagate = False
    steps = []

    def add(title, source, times):
        logs = set()
        for _ in range(times):
            if None not in logs:
                logs.add(run(source))
        if len(logs) != 1 or None in logs:
            print('not the same each time:', title)
            if '-v' in sys.argv:
                for log in logs:
                    print(log)
            return False
        log = logs.pop()
        source = {'title': title, **source}
        text = json.dumps(source, separators=(',', ':'))
        if POSIX.search(text) or POSIX.search(log):
            source['posix'] = 1
            text = json.dumps(source, separators=(',', ':'))
        steps.append((text, log))
        if '-v' in sys.argv:
            print('=', text, '\n' + log)
        return True

    for title, source in PROGRAMS:
        if '-t' in sys.argv and sys.argv[-1] not in title:
            continue
        add(title.strip(), json.loads(json.dumps(source)), 4)
        if not LONG.search(title):
            # the same once more, with the messages of debug mode
            add(title.strip() + ', debug',
                json.loads(json.dumps({**source, 'debug': 1})), 4)
    if '-t' in sys.argv:
        return
    for what, wanted in ('reader', RANDOM_READERS), ('streams',
                                                     RANDOM_STREAMS):
        seed = count = 0
        while count < wanted:
            seed += 1
            source = getattr(Maker(seed), what)()
            count += add('%s %d' % (what, seed), source, 2)
    path = os.path.join(netscript.UNITS, 'Asyncio', 'asyncnet_goldens.inc')
    quote = netscript.quote
    with open(path, 'w', newline='\n') as f:
        f.write('{ Generated by src/asyncnet_goldens.py from CPython 3.12. '
                'Do not edit. }\nconst\n')
        f.write('  NET_STEPS: array[0..%d] of TKitStep = (\n' %
                (len(steps) - 1))
        f.write(',\n'.join('  (C: %s;\n    R: %s)' % (quote(c), quote(r))
                           for c, r in steps) + ');\n')
    print(len(steps), 'steps')


if __name__ == '__main__':
    main()
