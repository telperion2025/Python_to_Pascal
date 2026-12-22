"""Generate units/fpc/SocketServer/socketserver_goldens.inc from CPython 3.12.

    LIB=<Lib of the 3.12 branch> python3.12 src/socketserver_goldens.py

The steps are "verb|argument|...", as netscript.py writes them:

    new|KIND|HANDLER|OPTIONS   creates a server. KIND is tcp or udp, with
                      thread_ or fork_ in front, and _unix behind; a * in
                      front takes the class of the module, any other has
                      hooks that write a log. OPTIONS are attributes, and
                      nobind, noactivate, taken (the address is in use),
                      deny, getfails, geterror
    attrs             the attributes of the server
    set|NAME|VALUE    changes one
    client|A          connects client A (udp: gives it an address)
    send|A|TEXT, line|A, recv|A (all there is, or one datagram), shut|A,
    close|A           what the client does; a process of the server also has
                      the socket of the client, only shut ends it there
    handle            handle_request()
    serve, stop, over serve_forever() in a thread, with shutdown() after it,
                      or only waiting for its end
    gate              lets the handler 'gate' go on
    active            the number of child processes
    collect|BLOCKING  collect_children()
    shutserver        server_close()
    log               what the hooks wrote: first the thread of the server,
                      then the threads of the requests, by client
    end               closes everything"""

import io
import os
import socket
import sys
import tempfile
import threading
import traceback

import netscript

ss = netscript.module('socketserver')
WAIT = 20


class Log:
    def __init__(self):
        self.lock = threading.Lock()
        self.local = threading.local()
        self.entries = {}

    def add(self, text):
        with self.lock:
            key = getattr(self.local, 'client', '')
            self.entries.setdefault(key, []).append(text)

    def take(self):
        with self.lock:
            res = []
            for key in sorted(self.entries):
                res += [(key + ' ' if key else '') + e
                        for e in self.entries[key]]
            self.entries = {}
            return '\n'.join(res)


runner = None


def log(text):
    runner.log.add(text)


class Stderr(threading.local):
    """what sys.stderr is for socketserver, one for every thread"""
    out = None

    @property
    def stderr(self):
        return self.out


def print_exc():
    """leaves out the lines of the traceback"""
    text = traceback.format_exception_only(sys.exc_info()[1])
    print(''.join(text), end='', file=STDERR.out)


STDERR = ss.sys = Stderr()
traceback.print_exc = print_exc


# ---- handlers

class Logged:
    def setup(self):
        log('setup')
        super().setup()

    def finish(self):
        log('finish')
        super().finish()


class Base(Logged, ss.BaseRequestHandler):
    def handle(self):
        log('handle %s %s' % (runner.name(self.client_address),
                              self.server is runner.server))


class Fail(Base):
    def handle(self):
        super().handle()
        raise ValueError('boom')


class FailSetup(Base):
    def setup(self):
        super().setup()
        raise ValueError('no setup')


class FailFinish(Base):
    def finish(self):
        super().finish()
        raise KeyError('no finish')


class FailEmpty(Base):
    def handle(self):
        raise RuntimeError


class Quit(Base):
    def handle(self):
        super().handle()
        raise SystemExit('bye')


class Echo(Logged, ss.StreamRequestHandler):
    def handle(self):
        log('handle')
        for line in self.rfile:
            self.wfile.write(line.upper())


class Plain(ss.StreamRequestHandler):
    def handle(self):
        for line in self.rfile:
            self.wfile.write(line.upper())


class Once(Logged, ss.StreamRequestHandler):
    def handle(self):
        log('handle %r' % self.rfile.readline())
        self.wfile.write(b'done\n')


class Slow(Once):
    timeout = 0.1


class Buffered(Logged, ss.StreamRequestHandler):
    wbufsize = -1
    rbufsize = 0
    disable_nagle_algorithm = True
    timeout = 5

    def handle(self):
        nodelay = self.connection.getsockopt(socket.IPPROTO_TCP,
                                             socket.TCP_NODELAY)
        log('handle %s %r' % (nodelay != 0, self.connection.gettimeout()))
        self.wfile.write(b'one ')
        self.wfile.write(b'two\n')


class Info(Logged, ss.StreamRequestHandler):
    def handle(self):
        w = self.wfile
        log('same %s' % (self.connection is self.request))
        log('write %r' % w.write(b'abc'))
        log('write %r' % w.write(b''))
        log('about %s %s %s %s %s' % (
            w.writable(), w.readable(), w.seekable(), w.closed,
            w.fileno() == self.connection.fileno()))
        for f in (w.read, w.tell, w.readline, w.isatty, w.flush, w.close,
                  w.flush):
            try:
                log('%s %r' % (f.__name__, f()))
            except Exception as e:
                log('%s %s: %s' % (f.__name__, type(e).__name__, e))
        try:
            w.write(b'def')
            log('written')
        except Exception as e:
            log('%s: %s' % (type(e).__name__, e))


class Gate(Logged, ss.StreamRequestHandler):
    def handle(self):
        self.wfile.write(b'waiting\n')
        runner.gate.wait(WAIT)
        self.wfile.write(b'gone\n')


class Stop(Logged, ss.StreamRequestHandler):
    def handle(self):
        self.server.shutdown()
        self.wfile.write(b'stopped\n')


class Dgram(Logged, ss.DatagramRequestHandler):
    def handle(self):
        log('handle %s %r %s' % (runner.name(self.client_address),
                                 self.packet,
                                 self.socket is self.server.socket))
        for line in self.rfile:
            self.wfile.write(line.upper())


class PlainDgram(ss.DatagramRequestHandler):
    def handle(self):
        self.wfile.write(self.rfile.read().upper())


class Mute(ss.DatagramRequestHandler):
    def handle(self):
        pass


HANDLERS = {c.__name__.lower(): c for c in (
    Base, Fail, FailSetup, FailFinish, FailEmpty, Quit, Echo, Plain, Once,
    Slow, Buffered, Info, Gate, Stop, Dgram, PlainDgram, Mute)}


# ---- servers

class Hooks:
    options = ()

    def server_bind(self):
        log('server_bind')
        super().server_bind()

    def server_activate(self):
        log('server_activate')
        super().server_activate()

    def get_request(self):
        log('get_request')
        if 'getfails' in self.options:
            raise OSError('no request')
        if 'geterror' in self.options:
            raise ValueError('bad request')
        return super().get_request()

    def handle_timeout(self):
        log('handle_timeout')
        super().handle_timeout()

    def verify_request(self, request, address):
        log('verify_request ' + runner.name(address))
        return super().verify_request(request, address) and \
            'deny' not in self.options

    def process_request(self, request, address):
        log('process_request ' + runner.name(address))
        super().process_request(request, address)

    def process_request_thread(self, request, address):
        runner.log.local.client = runner.client_of(address)
        super().process_request_thread(request, address)

    def finish_request(self, request, address):
        log('finish_request ' + runner.name(address))
        super().finish_request(request, address)

    def shutdown_request(self, request):
        log('shutdown_request')
        super().shutdown_request(request)

    def close_request(self, request):
        log('close_request')
        super().close_request(request)

    def service_actions(self):
        runner.serviced = True
        super().service_actions()

    def server_close(self):
        log('server_close')
        super().server_close()

    def handle_error(self, request, address):
        STDERR.out = io.StringIO()
        super().handle_error(request, address)
        log('handle_error\n' + STDERR.out.getvalue().rstrip('\n'))


CLASSES = {
    'tcp': 'TCPServer', 'udp': 'UDPServer',
    'thread_tcp': 'ThreadingTCPServer', 'thread_udp': 'ThreadingUDPServer',
    'fork_tcp': 'ForkingTCPServer', 'fork_udp': 'ForkingUDPServer',
    'tcp_unix': 'UnixStreamServer', 'udp_unix': 'UnixDatagramServer',
    'thread_tcp_unix': 'ThreadingUnixStreamServer',
    'thread_udp_unix': 'ThreadingUnixDatagramServer',
    'fork_tcp_unix': 'ForkingUnixStreamServer',
    'fork_udp_unix': 'ForkingUnixDatagramServer'}


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__(None)
        self.clear()

    def clear(self):
        self.log = Log()
        self.clients = {}
        self.names = {}
        self.paths = []
        self.gate = threading.Event()
        self.thread = self.taken = None
        self.serviced = False

    def path(self):
        self.paths.append(tempfile.mktemp())
        return self.paths[-1]

    def client_of(self, address):
        return self.names.get(
            address if isinstance(address, str) else address[1], '?')

    def name(self, address):
        return self.hide(repr(address))

    def hide(self, text):
        for key, name in self.names.items():
            if isinstance(key, int):
                text = text.replace(', %d)' % key, ', <%s>)' % name)
            else:
                text = text.replace(key, '<%s>' % name)
        return text

    def run(self, line):
        return self.hide(super().run(line))

    def end(self):
        self.gate.set()
        for c in self.clients.values():
            c.close()
        if self.server:
            if self.thread:
                self.server.shutdown()
                self.thread.join(WAIT)
            if self.server.socket.fileno() >= 0:
                self.server.server_close()
        if self.taken:
            self.taken.close()
        for p in self.paths:
            if os.path.exists(p):
                os.unlink(p)
        self.server = None
        self.clear()
        return ''

    def do_new(self, kind, handler, options=''):
        assert not self.server
        attrs = {}
        self.unix = kind.endswith('_unix')
        self.kind = kind.lstrip('*')
        self.udp = 'udp' in kind
        options = options.split(',')
        for o in options:
            k, _, v = o.partition('=')
            if v:
                attrs[k] = eval(v)
        cls = getattr(ss, CLASSES[self.kind])
        attrs['options'] = options
        if not kind.startswith('*'):
            cls = type('Server', (Hooks, cls), attrs)
        address = self.path() if self.unix else ('127.0.0.1', 0)
        if self.unix:
            self.names[address] = 'server'
        if 'taken' in options:
            self.taken = socket.create_server(address)
            address = self.taken.getsockname()
        nobind = 'nobind' in options or 'noactivate' in options
        self.server = cls(address, HANDLERS[handler], not nobind)
        if 'noactivate' in options:
            self.server.server_bind()
        if not self.unix and self.server.server_address[1]:
            self.names[self.server.server_address[1]] = 'server'
        return repr(self.server.server_address)

    def do_attrs(self):
        s = self.server
        names = ['timeout', 'request_queue_size', 'allow_reuse_address',
                 'allow_reuse_port']
        if self.udp:
            names += ['max_packet_size']
        if 'thread' in self.kind:
            names += ['daemon_threads', 'block_on_close']
        if 'fork' in self.kind:
            names += ['max_children', 'block_on_close']
        return ' '.join(
            [s.address_family.name, s.socket_type.name] +
            ['%s=%r' % (n, getattr(s, n)) for n in names])

    def do_socket(self):
        s = self.server.socket
        # Windows does not know SO_ACCEPTCONN of a datagram socket
        return '%s %s %s' % (
            s.getsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR) != 0,
            '-' if self.udp else
            s.getsockopt(socket.SOL_SOCKET, socket.SO_ACCEPTCONN) != 0,
            self.server.fileno() == s.fileno())

    def do_reuseport(self):
        s = self.server.socket
        return s.getsockopt(socket.SOL_SOCKET, socket.SO_REUSEPORT) != 0

    def do_set(self, name, value):
        value = eval(value)
        if name == 'socket_timeout':
            self.server.socket.settimeout(value)
        else:
            setattr(self.server, name, value)
        return ''

    def do_client(self, a):
        c = socket.socket(socket.AF_UNIX if self.unix else socket.AF_INET,
                          socket.SOCK_DGRAM if self.udp
                          else socket.SOCK_STREAM)
        c.settimeout(WAIT)
        self.clients[a] = c
        if self.udp:
            c.bind(self.path() if self.unix else ('127.0.0.1', 0))
        c.connect(self.server.server_address)
        name = c.getsockname()
        if name:
            self.names[name if self.unix else name[1]] = a
        return ''

    def do_send(self, a, text):
        self.clients[a].sendall(text.encode())
        return ''

    def do_line(self, a):
        res = b''
        while not res.endswith(b'\n'):
            b = self.clients[a].recv(1)
            if not b:
                break
            res += b
        return repr(res)

    def do_recv(self, a):
        c = self.clients[a]
        res = c.recv(65536)
        while not self.udp:
            more = c.recv(65536)
            if not more:
                break
            res += more
        return repr(res)

    def do_shut(self, a):
        self.clients[a].shutdown(socket.SHUT_WR)
        return ''

    def do_close(self, a):
        self.clients[a].close()
        return ''

    def do_handle(self):
        try:
            self.server.handle_request()
        except SystemExit as e:
            return 'SystemExit: %s' % e
        return ''

    def serve(self):
        try:
            self.server.serve_forever(0.02)
            self.result = ''
        except SystemExit as e:
            self.result = 'SystemExit: %s' % e
        except Exception as e:
            self.result = '%s: %s' % (type(e).__name__, e)

    def do_serve(self):
        self.thread = threading.Thread(target=self.serve)
        self.thread.start()
        return ''

    def do_over(self):
        self.thread.join(WAIT)
        assert not self.thread.is_alive()
        self.thread = None
        return '%s%s' % (self.result, ' served' if self.serviced else '')

    def do_stop(self):
        self.server.shutdown()
        return self.do_over()

    def do_gate(self):
        self.gate.set()
        return ''

    def do_active(self):
        return len(self.server.active_children or ())

    def do_collect(self, blocking):
        self.server.collect_children(blocking=blocking == '1')
        return self.do_active()

    def do_shutserver(self):
        self.server.server_close()
        return self.server.socket.fileno() < 0

    def do_log(self):
        return self.log.take()


SCRIPT = r'''
= Attributes
new|*tcp|plain
attrs
socket
end
new|*udp|plaindgram
attrs
socket
end
new|*thread_tcp|plain
attrs
end
new|*thread_udp|plaindgram
attrs
end
new|tcp|base|allow_reuse_address=True,timeout=1.5,request_queue_size=1
attrs
socket
end
new|udp|base|max_packet_size=5,allow_reuse_address=True
attrs
socket
end
= Attributes (Unix)
new|*fork_tcp|plain
attrs
end
new|*fork_udp|plaindgram
attrs
end
new|*tcp_unix|plain
attrs
socket
end
new|*udp_unix|plaindgram
attrs
socket
end
new|*thread_tcp_unix|plain
attrs
end
new|*thread_udp_unix|plaindgram
attrs
end
new|*fork_tcp_unix|plain
attrs
end
new|*fork_udp_unix|plaindgram
attrs
end
new|tcp|base|allow_reuse_port=True
reuseport
end
new|tcp|base
reuseport
end
new|tcp_unix|base|allow_reuse_port=True
reuseport
end
new|tcp|base|taken
log
end
= Construction
new|tcp|base
log
shutserver
log
end
new|tcp|base|nobind
socket
log
shutserver
log
end
new|tcp|base|noactivate
socket
log
end
new|udp|base
log
end
= One request
new|tcp|base
client|a
log
handle
log
recv|a
end
new|tcp|once
client|a
send|a|hello\n
handle
log
recv|a
client|b
client|c
send|c|third\n
send|b|second\n
handle
handle
log
recv|b
recv|c
end
new|tcp|echo
client|a
send|a|one\ntwo\nthree
shut|a
handle
recv|a
log
end
new|tcp|base|deny
client|a
handle
log
recv|a
end
new|tcp|base|getfails
client|a
handle
log
end
new|tcp|base|geterror
client|a
handle
log
end
= Errors
new|tcp|fail
client|a
handle
log
recv|a
end
new|tcp|failsetup
client|a
handle
log
recv|a
end
new|tcp|failfinish
client|a
handle
log
end
new|tcp|failempty
client|a
handle
log
end
new|tcp|quit
client|a
handle
log
recv|a
end
new|udp|fail
client|a
send|a|x
handle
log
end
new|udp|quit
client|a
send|a|x
handle
log
end
= Timeouts
new|tcp|base|timeout=0.05
handle
log
client|a
handle
log
end
new|tcp|base
set|socket_timeout|0.05
handle
log
set|timeout|9
handle
log
set|socket_timeout|9
set|timeout|0.05
handle
log
set|timeout|0
handle
log
client|a
handle
log
end
new|udp|dgram|timeout=0.05
handle
log
end
new|tcp|slow
client|a
handle
log
recv|a
end
= Stream handlers
new|tcp|buffered
client|a
handle
log
recv|a
end
new|tcp|info
client|a
handle
log
recv|a
end
new|tcp|once
client|a
shut|a
handle
log
recv|a
end
= Datagrams
new|udp|dgram
client|a
send|a|hello\nworld
handle
recv|a
log
client|b
send|b|second
send|a|first
handle
handle
recv|a
recv|b
log
end
new|udp|mute
client|a
send|a|x
handle
recv|a
end
new|udp|dgram|max_packet_size=5
client|a
send|a|hello
handle
recv|a
end
new|udp|dgram|deny
client|a
send|a|x
handle
log
end
= Truncated datagram (Unix)
new|udp|dgram|max_packet_size=5
client|a
send|a|hello world
handle
recv|a
end
= Serving
new|tcp|echo
serve
client|a
send|a|one\n
line|a
send|a|two\n
line|a
shut|a
recv|a
client|b
send|b|three\n
line|b
close|b
stop
log
serve
client|c
send|c|again\n
line|c
close|c
stop
shutserver
end
new|tcp|fail
serve
client|a
recv|a
client|b
recv|b
stop
log
end
new|tcp|quit
serve
client|a
recv|a
over
log
end
new|udp|dgram
serve
client|a
send|a|x
recv|a
send|a|y
recv|a
stop
log
end
new|tcp|base|geterror
client|a
serve
over
log
end
new|*tcp|plain
serve
client|a
send|a|x\n
line|a
close|a
stop
end
new|*udp|plaindgram
serve
client|a
send|a|x\n
recv|a
stop
end
= Threads
new|thread_tcp|gate
serve
client|a
line|a
client|b
line|b
client|c
line|c
gate
line|b
line|a
line|c
recv|a
recv|b
recv|c
stop
shutserver
log
end
new|thread_tcp|echo
client|a
handle
client|b
handle
send|b|to b\n
line|b
send|a|to a\n
line|a
close|a
close|b
shutserver
log
end
new|thread_tcp|fail
client|a
handle
recv|a
shutserver
log
end
new|thread_tcp|echo|daemon_threads=True
attrs
client|a
handle
shutserver
send|a|still here\n
line|a
shut|a
recv|a
end
new|thread_tcp|echo|block_on_close=False
attrs
client|a
handle
shutserver
send|a|still here\n
line|a
shut|a
recv|a
end
new|thread_tcp|stop
serve
client|a
recv|a
over
shutserver
log
end
new|thread_tcp|echo|deny
client|a
handle
recv|a
log
end
new|thread_udp|dgram
serve
client|a
client|b
send|a|one
recv|a
send|b|two
recv|b
stop
shutserver
log
end
new|*thread_tcp|plain
serve
client|a
client|b
send|b|x\n
line|b
send|a|y\n
line|a
close|a
close|b
stop
shutserver
end
new|*thread_udp|plaindgram
serve
client|a
send|a|x
recv|a
stop
end
= Processes (Unix)
new|fork_tcp|echo
client|a
handle
active
client|b
handle
active
send|b|to b\n
line|b
send|a|to a\n
line|a
shut|a
shut|b
collect|1
log
shutserver
end
new|fork_tcp|fail
client|a
handle
recv|a
collect|1
log
end
new|fork_tcp|quit
client|a
handle
recv|a
collect|1
log
end
new|fork_tcp|echo|max_children=2
client|a
handle
collect|0
client|b
handle
shut|a
active
collect|0
shut|b
collect|1
end
new|fork_tcp|echo|block_on_close=False
client|a
handle
shutserver
active
send|a|still here\n
line|a
shut|a
collect|1
end
new|fork_tcp|echo
client|a
handle
shut|a
shutserver
active
end
new|fork_tcp|echo|timeout=0.05
client|a
handle
handle
active
log
shut|a
collect|1
end
new|fork_udp|dgram
client|a
send|a|x
handle
recv|a
collect|1
log
end
new|*fork_tcp|plain
serve
client|a
send|a|x\n
line|a
shut|a
stop
shutserver
active
end
new|*fork_udp|plaindgram
serve
client|a
send|a|x
recv|a
stop
shutserver
end
= Local sockets (Unix)
new|tcp_unix|echo
client|a
send|a|x\n
shut|a
handle
recv|a
log
end
new|udp_unix|dgram
client|a
send|a|x\n
handle
recv|a
log
end
new|tcp_unix|fail
client|a
handle
log
end
new|*thread_tcp_unix|plain
serve
client|a
send|a|x\n
line|a
close|a
stop
end
new|*thread_udp_unix|plaindgram
serve
client|a
send|a|x\n
recv|a
stop
end
new|*fork_tcp_unix|plain
serve
client|a
send|a|x\n
line|a
shut|a
stop
end
new|*fork_udp_unix|plaindgram
serve
client|a
send|a|x\n
recv|a
stop
end
'''

if __name__ == '__main__':
    runner = Runner()
    netscript.generate('SocketServer', runner, SCRIPT)
