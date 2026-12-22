"""Generate CPython 3.12 socket goldens for units/fpc/SocketX.

Sessions of socket operations over the loopback interface and Unix
sockets, each result recorded: states and errors of TCP, UDP and
AF_UNIX sockets, timeouts, options, makefile() streams, sendfile(),
ancillary data; then the address and name functions. Every session is
played four times and dropped unless the results agree, so nothing that
depends on timing gets in.

One line is 'op args|result'. '!P' starts a session for POSIX, '!W' one
that every platform must reproduce, '!F' and '!G' (POSIX) introduce
plain functions. Text is percent-encoded. '$a' is the port of socket a;
in results the ports the system chose are P1, P2... in the order they
appear, and descriptors are '#'.

Run: python3.12 -I src/socket_goldens.py
"""
import array
import gc
import io
import os
import random
import re
import select
import shutil
import socket
import struct
import tempfile

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'SocketX', 'socket_goldens.inc')
KEEP = frozenset(b'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ'
                 b'0123456789._-+:/=,()<>[]*')
lines = []
rng = random.Random(20261222)


def esc(v):
    if isinstance(v, str):
        v = v.encode('utf-8', 'surrogatepass')
    return ''.join(chr(c) if c in KEEP else '%%%02X' % c for c in bytes(v))


def unesc(s):
    return re.sub(rb'%(..)', lambda m: bytes([int(m[1], 16)]), s.encode())


class Env:
    """One session: its objects by name, and the names of its ports."""

    def __init__(self):
        self.o = {}
        self.ports = {}

    def port(self, p):
        if p < 1024:
            return str(p)
        return self.ports.setdefault(p, 'P%d' % (len(self.ports) + 1))

    def text(self, s):
        """A message or repr with ports and descriptors masked."""
        s = re.sub(r"(\('[0-9.]+', )(\d+)", lambda m: m[1] +
                   self.port(int(m[2])), s)
        return re.sub(r'(fd=|name=)\d+', r'\1#', s)

    def show(self, v):
        if v is None or isinstance(v, bool):
            return str(v)
        if isinstance(v, int):
            return str(int(v))
        if isinstance(v, float):
            return 'f' + repr(v)
        if isinstance(v, str):
            return 's:' + esc(self.text(v))
        if isinstance(v, (bytes, bytearray)):
            return 'b:' + esc(v)
        if isinstance(v, Addr):
            return 'a:' + esc(self.text(repr(v.v)))
        if isinstance(v, (list, tuple)):
            return '{' + ';'.join(self.show(x) for x in v) + '}'
        raise TypeError(type(v))

    def addr(self, t):
        p = t.split(':')
        if p[0] == 'N':
            return None
        if p[0] == 'U':
            b = unesc(p[1])
            return b if b[:1] == b'\0' else b.decode()
        port = p[2]
        port = (self.o[port[1:]].getsockname()[1] if port[0] == '$'
                else int(port))
        if p[0] == 'I':
            return (unesc(p[1]).decode(), port)
        return (unesc(p[1]).decode(), port, int(p[3]), int(p[4]))

    def close(self):
        for v in list(self.o.values())[::-1]:
            try:
                v.close()
            except Exception:
                pass
        self.o.clear()
        gc.collect()
        for n in os.listdir('.'):
            os.unlink(n)


class Addr:
    def __init__(self, v):
        self.v = v


def num(s):
    return None if s == 'None' else float(s) if '.' in s else int(s)


def run_op(env, line):
    """Run one operation; returns the value to show."""
    a = line.split(' ')
    op = a[0]
    o = env.o
    if op == 'new':
        o[a[1]] = socket.socket(int(a[2]), int(a[3]), int(a[4]))
        return None
    if op == 'pair':
        o[a[1]], o[a[2]] = socket.socketpair(int(a[3]), int(a[4]))
        return None
    if op == 'file':
        o[a[1]] = open(a[1], 'wb+')
        o[a[1]].write(unesc(a[2]))
        o[a[1]].flush()
        o[a[1]].seek(0)
        return None
    if op == 'bio':
        o[a[1]] = io.BytesIO(unesc(a[2]))
        return None
    if op == 'conn':
        o[a[1]] = socket.create_connection(env.addr(a[2]), num(a[3]),
                                           env.addr(a[4]))
        return None
    if op == 'serve':
        kw = {}
        if a[4] != 'None':
            kw['backlog'] = int(a[4])
        o[a[1]] = socket.create_server(env.addr(a[2]), family=int(a[3]),
                                       reuse_port=a[5] == '1', **kw)
        return None
    s = o[a[1]]
    if op == 'accept':
        o[a[2]], ad = s.accept()
        return [Addr(ad), o[a[2]].gettimeout()]
    if op == 'dup':
        o[a[2]] = s.dup()
        return o[a[2]].gettimeout()
    if op == 'fromfd':
        o[a[2]] = socket.fromfd(s.fileno(), int(a[3]), int(a[4]))
        return None
    if op == 'refd':
        # socket(fileno=detach()) detects family, type and proto
        n = socket.socket(fileno=s.detach())
        o[a[2]] = n
        return [int(n.family), int(n.type), n.proto]
    if op == 'bind':
        return s.bind(env.addr(a[2]))
    if op == 'connect':
        return s.connect(env.addr(a[2]))
    if op == 'connect_ex':
        return s.connect_ex(env.addr(a[2]))
    if op == 'listen':
        return s.listen(*[int(x) for x in a[2:]])
    if op == 'close':
        return s.close()
    if op == 'detach':
        fd = s.detach()
        if fd >= 0:
            os.close(fd)
        return fd >= 0
    if op == 'shutdown':
        return s.shutdown(int(a[2]))
    if op == 'send':
        return s.send(unesc(a[2]), int(a[3]))
    if op == 'sendall':
        return s.sendall(unesc(a[2]), int(a[3]))
    if op == 'sendto':
        return s.sendto(unesc(a[2]), int(a[3]), env.addr(a[4]))
    if op == 'recv':
        return s.recv(int(a[2]), int(a[3]))
    if op == 'recv_into':
        b = bytearray(b'.' * int(a[2]))
        return [s.recv_into(b, int(a[3]), int(a[4])), b]
    if op == 'recvfrom':
        d, ad = s.recvfrom(int(a[2]), int(a[3]))
        return [d, Addr(ad)]
    if op == 'recvfrom_into':
        b = bytearray(b'.' * int(a[2]))
        n, ad = s.recvfrom_into(b, int(a[3]), int(a[4]))
        return [n, b, Addr(ad)]
    if op == 'sendmsg':
        bufs = [unesc(x) for x in a[2].split(',')]
        ad = env.addr(a[4])
        return s.sendmsg(bufs, [], int(a[3]), *([ad] if ad else []))
    if op == 'recvmsg':
        d, anc, fl, ad = s.recvmsg(int(a[2]), int(a[3]), int(a[4]))
        return [d, [list(x) for x in anc], fl & ~socket.MSG_CMSG_CLOEXEC,
                Addr(ad)]
    if op == 'recvmsg_into':
        bufs = [bytearray(b'.' * int(x)) for x in a[2].split(',')]
        n, anc, fl, ad = s.recvmsg_into(bufs, 0, int(a[3]))
        return [n, bufs, fl, Addr(ad)]
    if op == 'send_fds':
        # the descriptors of named files
        return socket.send_fds(s, [unesc(a[2])],
                               [o[x].fileno() for x in a[3].split(',')])
    if op == 'recv_fds':
        d, fds, fl, ad = socket.recv_fds(s, int(a[2]), int(a[3]))
        r = []
        for fd in fds:
            os.lseek(fd, 0, 0)
            r.append(os.read(fd, 100))
            os.close(fd)
        return [d, r, fl & ~socket.MSG_CMSG_CLOEXEC, Addr(ad)]
    if op == 'timeout':
        return s.settimeout(num(a[2]))
    if op == 'gettimeout':
        return s.gettimeout()
    if op == 'blocking':
        return s.setblocking(a[2] == '1')
    if op == 'getblocking':
        return s.getblocking()
    if op == 'name':
        return Addr(s.getsockname())
    if op == 'peer':
        return Addr(s.getpeername())
    if op == 'getopt':
        return s.getsockopt(int(a[2]), int(a[3]))
    if op == 'getoptb':
        return s.getsockopt(int(a[2]), int(a[3]), int(a[4]))
    if op == 'setopt':
        return s.setsockopt(int(a[2]), int(a[3]), int(a[4]))
    if op == 'setoptb':
        return s.setsockopt(int(a[2]), int(a[3]), unesc(a[4]))
    if op == 'setoptn':
        return s.setsockopt(int(a[2]), int(a[3]), None, int(a[4]))
    if op == 'inherit':
        return s.get_inheritable()
    if op == 'setinherit':
        return s.set_inheritable(a[2] == '1')
    if op == 'fileno':
        return s.fileno() >= 0
    if op == 'repr':
        return repr(s)
    if op == 'makefile':
        o[a[2]] = s.makefile(unesc(a[3]).decode(), num(a[4]),
                             encoding=a[5] if a[5] != '-' else None,
                             newline=None if a[6] == 'N' else
                             unesc(a[6][1:]).decode())
        return None
    if op == 'sendfile':
        r = s.sendfile(o[a[2]], int(a[3]), num(a[4]))
        return [r, o[a[2]].tell()]
    # streams
    if op == 'fread':
        return s.read(int(a[2]))
    if op == 'fread1':
        return s.read1(int(a[2]))
    if op == 'freadline':
        return s.readline(int(a[2]))
    if op == 'freadinto':
        b = bytearray(b'.' * int(a[2]))
        return [s.readinto(b), b]
    if op == 'fwrite':
        return s.write(unesc(a[2]))
    if op == 'fwritet':
        return s.write(unesc(a[2]).decode())
    if op == 'fflush':
        return s.flush()
    if op == 'fclose':
        return s.close()
    if op == 'fmode':
        return s.mode
    if op == 'fname':
        return s.name >= 0
    if op == 'fflags':
        return [s.closed, s.readable(), s.writable(), s.seekable()]
    if op == 'ffileno':
        return s.fileno() >= 0
    if op == 'frepr':
        return repr(s)
    raise RuntimeError(op)


def result(env, line):
    try:
        v = run_op(env, line)
        if v is None:
            return 'None'
        return env.show(v)
    except Exception as e:
        if isinstance(e, (RuntimeError, KeyError, NameError)):
            raise
        return '!%s:%s' % (type(e).__name__, esc(env.text(str(e))))


def play(script):
    env = Env()
    try:
        return [result(env, x) for x in script]
    finally:
        env.close()


kept = dropped = 0


def record(kind, script, first=None):
    global kept, dropped
    r = first or play(script)
    for _ in range(3):
        if play(script) != r:
            dropped += 1
            return
    kept += 1
    lines.append('!' + kind + '|')
    for s, v in zip(script, r):
        lines.append(s + '|' + v)


WORDS = [b'', b'a', b'hello', b'line\n', b'two\r\nlines\n', b'\0\xff\x80',
         b'0123456789', 'é€'.encode(), b'x' * 40]


def data():
    return esc(b''.join(rng.choice(WORDS) for _ in range(rng.randint(1, 3))))


SOL, TCP = socket.SOL_SOCKET, socket.IPPROTO_TCP
S = socket


class Gen:
    """Builds one session by running it: what a call may do depends on
    whether it would block."""

    def __init__(self):
        self.env = Env()
        self.script = []
        self.res = []
        self.n = 0

    def do(self, line):
        self.script.append(line)
        r = result(self.env, line)
        self.res.append(r)
        return r

    def fresh(self, prefix='s'):
        self.n += 1
        return prefix + str(self.n)

    def socks(self):
        return [k for k, v in self.env.o.items()
                if isinstance(v, socket.socket)]

    def files(self):
        return [k for k in self.env.o if k[0] == 'f']

    def may_read(self, k):
        s = self.env.o[k]
        if s.fileno() < 0 or s.gettimeout() is not None:
            return True
        return bool(select.select([s], [], [], 0)[0])

    def pick_mode(self, k):
        self.do('timeout %s %s' % (k, rng.choice(
            ['0.01', '0.01', '0.01', '0', '0.0', 'None'])))

    def finish(self, kind='P'):
        self.env.close()
        record(kind, self.script, self.res)


def options(g, k):
    c = rng.choice
    L = [(SOL, S.SO_TYPE), (SOL, S.SO_ERROR), (SOL, S.SO_REUSEADDR),
         (SOL, S.SO_KEEPALIVE), (SOL, S.SO_BROADCAST), (TCP, S.TCP_NODELAY),
         (SOL, S.SO_ACCEPTCONN), (SOL, S.SO_PROTOCOL), (SOL, S.SO_DOMAIN),
         (SOL, S.SO_OOBINLINE), (0, S.IP_TOS), (SOL, 9999), (77, 1)]
    lv, op = c(L)
    r = rng.random()
    if r < 0.3:
        g.do('getopt %s %d %d' % (k, lv, op))
    elif r < 0.5:
        g.do('getoptb %s %d %d %d' % (k, lv, op, c([4, 1, 2, 8, 1024, 1025,
                                                    -1])))
    elif r < 0.7:
        g.do('setopt %s %d %d %d' % (k, lv, op, c([0, 1, 1, 16])))
        g.do('getopt %s %d %d' % (k, lv, op))
    elif r < 0.8:
        g.do('setopt %s %d %d %d' % (k, SOL, c([S.SO_RCVBUF, S.SO_SNDBUF]),
                                     c([8192, 16384])))
        g.do('getopt %s %d %d' % (k, SOL, c([S.SO_RCVBUF])))
        g.script.pop()          # the default size differs between systems
        g.res.pop()
    elif r < 0.9:
        v = c([b'\1\0\0\0', b'', b'\1', b'\0\0\0\0', struct.pack('ii', 1, 0),
               struct.pack('ii', 0, 0)])
        op = c([S.SO_KEEPALIVE, S.SO_LINGER, S.SO_REUSEADDR])
        g.do('setoptb %s %d %d %s' % (k, SOL, op, esc(v)))
        g.do('getoptb %s %d %d %d' % (k, SOL, op, 16))
    else:
        g.do('setoptn %s %d %d %d' % (k, lv, op, c([0, 4, 5])))


def common(g):
    """An operation that any socket takes."""
    k = rng.choice(g.socks())
    s = g.env.o[k]
    r = rng.randrange(24)
    c = rng.choice
    flags = c([0, 0, 0, 0, S.MSG_PEEK, S.MSG_DONTWAIT])
    n = c([0, 1, 3, 5, 10, 100, 1000])
    if r < 3:
        if g.may_read(k):
            g.do('recv %s %d %d' % (k, c([n, n, n, n, n, -1]), flags))
    elif r < 5:
        g.do('send %s %s %d' % (k, data(), 0))
    elif r == 5:
        g.do('sendall %s %s %d' % (k, data(), 0))
    elif r == 6 and g.may_read(k):
        g.do('recv_into %s %d %d %d' % (k, n, c([0, 0, 1, 3, 4000, -1]),
                                        flags))
    elif r == 7 and g.may_read(k):
        g.do('recvfrom %s %d %d' % (k, c([n, n, n, n, -1]), flags))
    elif r == 8 and g.may_read(k):
        g.do('recvfrom_into %s %d %d %d' % (k, n, c([0, 0, 1, 3, 4000, -1]),
                                            flags))
    elif r == 9 and g.may_read(k):
        g.do('recvmsg %s %d %d %d' % (k, c([n, n, n, -1]), c([0, 0, 64, -1]),
                                      flags))
    elif r == 10 and g.may_read(k):
        g.do('recvmsg_into %s %s %d' % (k, c(['1', '1,2,3', '0,4', '10,10']),
                                        flags))
    elif r == 11:
        g.do('sendmsg %s %s 0 N' % (k, ','.join(
            data() for _ in range(rng.randint(1, 3)))))
    elif r < 14:
        options(g, k)
    elif r == 14:
        g.do('name %s' % k)
    elif r == 15:
        g.do('peer %s' % k)
    elif r == 16:
        g.do('repr %s' % k)
    elif r == 17:
        g.pick_mode(k)
        g.do(c(['gettimeout', 'getblocking']) + ' ' + k)
    elif r == 18:
        g.do('blocking %s %d' % (k, c([0, 0, 1])))
        g.do('gettimeout %s' % k)
    elif r == 19:
        g.do('timeout %s %s' % (k, c(['-1', '-0.5', '1.5', '0.0123456789',
                                      '0.0000000001', '3', '10000000000.0',
                                      '1000000.25'])))
        g.do('gettimeout %s' % k)
        g.do('timeout %s 0.01' % k)
    elif r == 20:
        g.do('shutdown %s %d' % (k, c([0, 1, 1, 2, 5])))
    elif r == 21:
        g.do(c(['close', 'close', 'detach', 'inherit', 'fileno']) + ' ' + k)
    elif r == 22:
        if rng.random() < 0.5:
            g.do('dup %s %s' % (k, g.fresh()))
        elif s.fileno() >= 0:
            g.do('refd %s %s' % (k, g.fresh()))
        else:
            g.do('dup %s %s' % (k, 'x'))
    else:
        g.do('setinherit %s %d' % (k, c([0, 1])))
        g.do('inherit %s' % k)


def files_op(g):
    c = rng.choice
    fs = g.files()
    if not fs or rng.random() < 0.15:
        k = c(g.socks())
        mode = c(['r', 'w', 'rw', 'rb', 'wb', 'rwb', 'b', 'rb', 'wb', '',
                  'a', 'rt'])
        f = g.fresh('f')
        g.do('makefile %s %s %s %s %s %s' % (
            k, f, mode, c(['None', 'None', '-1', '0', '4', '100']),
            c(['utf-8', 'latin-1', 'utf-8', 'nope']) if 'b' not in mode
            else '-', c(['N', 'E', 'E%0A', 'E%0D%0A', 'N', 'N'])))
        return
    f = c(fs)
    o = g.env.o[f]
    if isinstance(o, io.TextIOWrapper):
        text = True
    else:
        text = False
    r = rng.randrange(14)
    # a read may only wait on a socket that has a timeout
    ok = all(g.env.o[k].fileno() < 0 or g.env.o[k].gettimeout() is not None
             for k in g.socks())
    n = c([-1, 0, 1, 2, 5, 10, 100])
    if r < 3 and ok:
        g.do('fread %s %d' % (f, n))
    elif r < 5 and ok:
        g.do('freadline %s %d' % (f, c([-1, -1, -1, 0, 3])))
    elif r == 5 and ok and not text and hasattr(o, 'read1'):
        g.do('fread1 %s %d' % (f, n))
    elif r == 6 and ok and not text:
        g.do('freadinto %s %d' % (f, abs(n)))
    elif r < 9:
        g.do('%s %s %s' % ('fwritet' if text else 'fwrite', f,
                           esc(rng.choice([b'x', b'line\n', b'abc\ndef',
                                           'é\n'.encode()]))))
    elif r == 9:
        g.do('fflush ' + f)
    elif r == 10:
        g.do('fclose ' + f)
    elif r == 11:
        g.do('fflags ' + f)
    elif r == 12:
        if type(o).__name__ == 'SocketIO':
            g.do(c(['fmode ', 'fname ', 'ffileno ']) + f)
        else:
            g.do(c(['frepr ', 'ffileno ']) + f)
    else:
        g.do('close ' + c(g.socks()))


def tcp(g):
    c = rng.choice
    a, b = g.fresh(), g.fresh()
    g.do('new %s 2 1 0' % a)
    if rng.random() < 0.2:
        g.do('setopt %s %d %d 1' % (a, SOL, S.SO_REUSEADDR))
    if rng.random() < 0.1:
        g.do(c(['listen', 'accept']) + ' %s' % a + ('' if rng.random() < 2
                                                    else ' x'))  \
            if False else g.do('listen %s -5' % a)
    else:
        g.do('bind %s I:127.0.0.1:0' % a)
        if rng.random() < 0.9:
            g.do('listen %s%s' % (a, c(['', ' 5', ' 10'])))
    g.pick_mode(a)
    g.do('new %s 2 1 0' % b)
    g.pick_mode(b)
    if rng.random() < 0.15:
        g.do('bind %s %s' % (b, c(['I:127.0.0.1:$' + a, 'I:127.0.0.1:0',
                                   'I::0', 'I:1.2.3.4:0',
                                   'I:127.0.0.1:70000', 'I:127.0.0.1:-1',
                                   'U:zz', 'J:127.0.0.1:0:0:0', 'N'])))
    for _ in range(c([1, 1, 1, 2])):
        g.do('%s %s I:127.0.0.1:$%s' % (c(['connect', 'connect',
                                           'connect_ex']), b, a))
    if g.may_read(a):
        d = g.fresh()
        if g.do('accept %s %s' % (a, d))[0] != '!':
            g.pick_mode(d)
        if rng.random() < 0.1 and g.may_read(a):
            g.do('accept %s %s' % (a, g.fresh()))


def udp(g):
    c = rng.choice
    a, b = g.fresh(), g.fresh()
    for k in (a, b):
        g.do('new %s 2 2 0' % k)
        if rng.random() < 0.9:
            g.do('bind %s I:127.0.0.1:0' % k)
        g.pick_mode(k)
    if rng.random() < 0.4:
        g.do('connect %s I:127.0.0.1:$%s' % (a, b))
    for _ in range(3):
        k, j = c([(a, b), (b, a)])
        g.do('%s %s %s 0 %s' % (c(['sendto', 'sendto', 'sendmsg']), k, data(),
                                c(['I:127.0.0.1:$' + j] * 5 +
                                  ['I:255.255.255.255:$' + j, 'I::$' + j,
                                   'I:127.0.0.1:99999', 'U:x'])))


def unix(g):
    c = rng.choice
    kind = c([1, 1, 2, 5])
    if rng.random() < 0.5:
        a, b = g.fresh(), g.fresh()
        g.do('pair %s %s 1 %d' % (a, b, kind))
        g.pick_mode(a)
        g.pick_mode(b)
        if rng.random() < 0.4:
            g.do('file d1 ' + data())
            g.do('file d2 ' + data())
            g.do('send_fds %s %s %s' % (a, c(['m', 'mess']),
                                        c(['d1', 'd1,d2'])))
            if g.may_read(b):
                g.do('recv_fds %s 10 %d' % (b, c([1, 2, 3])))
        return
    a, b = g.fresh(), g.fresh()
    path = c(['p1', 'd%C3%A9', '%00golden' + str(rng.randrange(10 ** 6)),
              'x' * 107, 'x' * 108, 'none/p'])
    g.do('new %s 1 %d 0' % (a, kind))
    g.do('bind %s U:%s' % (a, path))
    if kind != 2 or rng.random() < 0.2:
        g.do('listen %s 5' % a)
    g.pick_mode(a)
    g.do('new %s 1 %d 0' % (b, kind))
    g.pick_mode(b)
    if rng.random() < 0.3:
        g.do('bind %s U:%s' % (b, c(['p2', path])))
    g.do('%s %s U:%s' % (c(['connect', 'connect_ex']), b,
                         c([path, path, path, 'absent'])))
    if kind != 2 and g.may_read(a):
        d = g.fresh()
        if g.do('accept %s %s' % (a, d))[0] != '!':
            g.pick_mode(d)


def sendfile(g):
    c = rng.choice
    a, b = g.fresh(), g.fresh()
    g.do('pair %s %s 1 %d' % (a, b, c([1, 1, 1, 2])))
    for k in (a, b):
        g.do('timeout %s %s' % (k, c(['0.01', '0.01', 'None', '0'])))
    for _ in range(3):
        f = g.fresh('d')
        g.do('%s %s %s' % (c(['file', 'file', 'bio']), f, data()))
        g.do('sendfile %s %s %d %s' % (a, f, c([0, 0, 2, 100]),
                                       c(['None', 'None', '3', '1000', '0',
                                          '-1'])))
        if g.may_read(b):
            g.do('recv %s 1000 0' % b)


os.umask(0o77)
work = tempfile.mkdtemp()
os.chdir(work)
try:
    for i in range(1100):
        g = Gen()
        k = i % 11
        (tcp if k < 5 else udp if k < 7 else unix if k < 10 else sendfile)(g)
        for _ in range(rng.randint(6, 18)):
            if k in (0, 1, 7) and rng.random() < 0.65:
                files_op(g)
            else:
                common(g)
        g.finish()

    # sessions for every platform: no system error texts, and nothing
    # that depends on how fast data arrives
    for i in range(120):
        g = Gen()
        c = rng.choice
        if i % 4 == 3:
            a, b = 's1', 's2'
            for k in (a, b):
                g.do('new %s 2 2 0' % k)
                g.do('bind %s I:127.0.0.1:0' % k)
                g.do('timeout %s 5' % k)
            for _ in range(8):
                k, j = c([(a, b), (b, a)])
                g.do('sendto %s %s 0 I:127.0.0.1:$%s' % (k, data(), j))
                g.do(c(['recvfrom %s 1000 0', 'recvfrom_into %s 200 0 0']) %
                     j)
        else:
            a, b, d = 's1', 's2', 's3'
            if i % 4 == 2:
                g.do('serve %s I:127.0.0.1:0 2 %s 0' % (a, c(['None', '3'])))
                g.do('timeout %s 5' % a)
                g.do('conn %s I:127.0.0.1:$%s 5 %s' % (b, a, c(
                    ['N', 'I:127.0.0.1:0'])))
            else:
                g.do('new %s 2 1 0' % a)
                g.do('bind %s I:127.0.0.1:0' % a)
                g.do('listen ' + a)
                g.do('timeout %s 5' % a)
                g.do('new %s 2 1 0' % b)
                g.do('timeout %s 5' % b)
                g.do('%s %s I:127.0.0.1:$%s' % (c(['connect', 'connect_ex']),
                                                b, a))
            g.do('accept %s %s' % (a, d))
            g.do('timeout %s 5' % d)
            for k in (a, b, d):
                g.do('name ' + k)
                g.do('gettimeout ' + k)
            g.do('peer ' + b)
            g.do('peer ' + d)
            if i % 2:
                f, h = 'f1', 'f2'
                bmode = c([True, False])
                enc = '-' if bmode else c(['utf-8', 'latin-1'])
                nl = 'N' if bmode else c(['E', 'E%0A', 'E%0D%0A'])
                g.do('makefile %s %s %s None %s %s' % (
                    b, f, 'wb' if bmode else 'w', enc, nl))
                g.do('makefile %s %s %s None %s %s' % (
                    d, h, 'rb' if bmode else 'r', enc, nl))
                for _ in range(5):
                    g.do('%s %s %s' % ('fwrite' if bmode else 'fwritet', f,
                                       esc(c([b'one\n', b'two\r\n',
                                              'é\n'.encode(), b'x\ny\n']))))
                    g.do('fflush ' + f)
                    g.do('freadline %s -1' % h)
                g.do('fflags ' + f)
                g.do('close ' + b)
                g.do('fwrite%s %s last' % ('' if bmode else 't', f))
                g.do('fclose ' + f)
                g.do('close ' + d)
                g.do('fread %s -1' % h)
                g.do('fclose ' + h)
                g.do('fflags ' + h)
            else:
                for _ in range(6):
                    k, j = c([(b, d), (d, b)])
                    p = data()
                    n = len(unesc(p))
                    g.do(c(['send', 'sendall']) + ' %s %s 0' % (k, p))
                    if n:
                        g.do(c(['recv %s %d 0', 'recv_into %s %d 0 0']) %
                             (j, n))
                g.do('timeout %s 0.01' % d)
                g.do('recv %s 10 0' % d)
                g.do('shutdown %s 1' % b)
                g.do('timeout %s 5' % d)
                g.do('recv %s 10 0' % d)
                for k in (b, d):
                    g.do('close ' + k)
                    g.do('fileno ' + k)
        g.finish('W')
finally:
    os.chdir('/')
    shutil.rmtree(work)
sessions = kept


# ---- functions ----

def call(line, f):
    env = Env()
    env.ports = {}
    env.port = str
    try:
        r = env.show(f())
    except Exception as e:
        r = '!%s:%s' % (type(e).__name__, esc(str(e)))
    lines.append(line + '|' + r)


def quads():
    c = rng.choice
    r = rng.random()
    if r < 0.4:
        s = '.'.join(str(rng.choice([0, 1, 9, 10, 99, 127, 200, 255, 256,
                                     300]))
                     for _ in range(c([4, 4, 4, 4, 3, 2, 1, 5])))
    elif r < 0.6:
        s = '.'.join(c(['0x7f', '017', '08', '0', '1', '00', '0xg', '1 ',
                        '', '65535', '4294967295', '4294967296', '-1'])
                     for _ in range(rng.randint(1, 4)))
    else:
        s = c(['127.0.0.1', '1.2.3.4', '0.0.0.0', '255.255.255.255']) + \
            c(['', '', ' ', ' x', '.', 'x', '/8', ':1'])
    return s


def six():
    c = rng.choice
    n = rng.randint(0, 9)
    g = [c(['0', '1', 'ffff', 'dead', 'BEEF', '0001', '00000', 'g', 'a'])
         for _ in range(n)]
    r = rng.random()
    if r < 0.6 and n:
        g[rng.randrange(n)] = ''
    s = ':'.join(g)
    if r < 0.3:
        s = c(['::', '']) + s + c(['', '::'])
    if rng.random() < 0.2:
        s = c(['::ffff:', '::', '1:2:3:4:5:6:', '::1:']) + quads()
    return s


lines.append('!F|')
for v in [0, 1, 80, 255, 256, 65535, 65536, -1, 2 ** 31, 2 ** 32 - 1,
          2 ** 32, 2 ** 40, 123456789]:
    if v < 2 ** 31:
        call('htons %d' % v, lambda: S.htons(v))
        call('ntohs %d' % v, lambda: S.ntohs(v))
    if v < 2 ** 32:
        call('htonl %d' % v, lambda: S.htonl(v))
        call('ntohl %d' % v, lambda: S.ntohl(v))
for _ in range(300):
    b = bytes(rng.choice([0, 0, 0, 1, 255, rng.randrange(256)])
              for _ in range(rng.choice([4, 4, 16, 16, 16, 16, 16, 5])))
    call('ntop 2 ' + esc(b), lambda: S.inet_ntop(2, b))
    call('ntoa ' + esc(b), lambda: S.inet_ntoa(b))
    call('ntop 6 ' + esc(b), lambda: S.inet_ntop(S.AF_INET6, b))
call('ntop 77 ', lambda: S.inet_ntop(77, b''))
for t in ['127.0.0.1', '1.2.3.4', '255.255.255.255', '<broadcast>',
          '0.0.0.0', '']:
    call('byname ' + esc(t), lambda: S.gethostbyname(t))
call('byname ' + 'a' * 64, lambda: S.gethostbyname('a' * 64))
call('byname a..b', lambda: S.gethostbyname('a..b'))
call('byname a%00b', lambda: S.gethostbyname('a\0b'))


def getaddr(t):
    return [[int(f), int(k), p, c, Addr(a)] for f, k, p, c, a in t]


# Windows leaves proto 0 unless it was asked for
lines.append('!G|')
for host in ['127.0.0.1', '1.2.3.4']:
    for port in ['80', '0', '65535']:
        for kind in (1, 2):
            call('gai %s %s 2 %d 0 4' % (host, port, kind),
                 lambda: getaddr(S.getaddrinfo(host, port, 2, kind, 0,
                                               S.AI_NUMERICHOST)))
call('ntoh32 1099511627776', lambda: S.htonl(2 ** 40))
for _ in range(500):
    t = quads()
    call('aton ' + esc(t), lambda: S.inet_aton(t))
    call('pton 2 ' + esc(t), lambda: S.inet_pton(2, t))
    t = six()
    call('pton 6 ' + esc(t), lambda: S.inet_pton(S.AF_INET6, t))
call('pton 77 1', lambda: S.inet_pton(77, '1'))
call('aton 1%00', lambda: S.inet_aton('1\0'))
call('pton 2 1%00', lambda: S.inet_pton(2, '1\0'))
for host in [None, '127.0.0.1', '::1', '1.2.3.4', 'fe80::1', '1.2.3',
             'not a host', 'x']:
    for port in ['80', '0', '65536', 'http', 'nosuchservice', '-1', '']:
        for fam in (0, 2, 10, 99):
            kind = rng.choice([0, 1, 2, 3, 9])
            proto = rng.choice([0, 0, 0, 6, 17])
            flags = S.AI_NUMERICHOST | rng.choice([0, 0, 1, 2, 1024, 4096])
            call('gai %s %s %d %d %d %d' % (
                '-' if host is None else '=' + esc(host), esc(port), fam,
                kind, proto, flags),
                lambda: getaddr(S.getaddrinfo(host, port or None, fam, kind,
                                              proto, flags)))
for a in ['I:127.0.0.1:80', 'I:1.2.3.4:65535', 'I:x:1', 'J:::1:80:0:0',
          'J:::1:80:5:0', 'I:::1:80', 'J:127.0.0.1:80:0:0',
          'J:::1:80:9999999:0', 'I:127.0.0.1:70000', 'I::5']:
    p = a.replace(':::1', ':#').replace('I::5', 'I:~:5').split(':')
    h = p[1].replace('#', '::1').replace('~', '')
    v = (h, *[int(x) for x in p[2:]])
    for fl in (S.NI_NUMERICHOST | S.NI_NUMERICSERV, S.NI_NUMERICHOST,
               S.NI_NUMERICHOST | S.NI_DGRAM,
               S.NI_NUMERICHOST | S.NI_NUMERICSERV | 1 << 20):
        call('gni %s %s %s %d' % (p[0], esc(h), ' '.join(p[2:]), fl),
             lambda: list(S.getnameinfo(v, fl)))
for n in ['http', 'https', 'smtp', 'ftp', 'domain', 'nosuch', '', 'HTTP']:
    for p in ['', 'tcp', 'udp', 'xx']:
        call('serv %s %s' % (n, p),
             lambda: S.getservbyname(n, *([p] if p else [])))
for n in [80, 443, 25, 21, 53, 1, 65535, 65536, -1]:
    for p in ['', 'tcp', 'udp', 'xx']:
        call('port %d %s' % (n, p),
             lambda: S.getservbyport(n, *([p] if p else [])))
for n in ['tcp', 'udp', 'icmp', 'nosuch', 'ipv6']:
    call('proto ' + n, lambda: S.getprotobyname(n))
for n in [0, 1, 4, 5, 8, 9, 100, 2 ** 31 - 17, 2 ** 31 - 16, 2 ** 31 - 24,
          2 ** 31 - 1, 2 ** 40, -1]:
    call('cmsglen %d' % n, lambda: S.CMSG_LEN(n))
    call('cmsgspace %d' % n, lambda: S.CMSG_SPACE(n))
for n in ['no-such-if', '']:
    call('ifidx ' + n, lambda: S.if_nametoindex(n))
for n in [0, 99999, 2 ** 32, -1]:
    call('ifname %d' % n, lambda: S.if_indextoname(n))

with open(OUT, 'w', encoding='ascii') as f:
    f.write('{ CPython 3.12 socket goldens, generated by '
            'src/socket_goldens.py.\n')
    f.write('  Do not edit. }\nconst\n')
    f.write('  SOCKET_GOLDENS: array[0..%d] of string = (\n' %
            (len(lines) - 1))
    for i, s in enumerate(lines):
        end = ',' if i < len(lines) - 1 else ');'
        s = s.replace("'", "''")
        parts = [s[j:j + 200] for j in range(0, len(s), 200)]
        # do not split a doubled quote
        out = []
        while s:
            n = 200
            while n < len(s) and s[:n].count("'") % 2:
                n += 1
            out.append(s[:n])
            s = s[n:]
        f.write("    '" + "' +\n    '".join(out) + "'" + end + '\n')
print(len(lines), 'lines;', sessions, 'sessions,', dropped, 'dropped')
