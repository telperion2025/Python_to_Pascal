"""A scripted server, and what the generators of the network clients share.

units/fpc/ServerKit is the same thing in Pascal. The goldens of Poplib,
Smtplib, Ftplib, Imaplib, Nntplib and TelnetX are lists of steps,
"verb|argument|...", with the answer real CPython 3.12 gave. The verbs
below are common to all of them; the others belong to a client.

    server|OP<newline>OP...   start a server that runs these operations
    tlsserver|OP...           the same, behind TLS from the start
    unixserver|OP...          the same, on a Unix socket; the title of the
                              script has '(Unix)' and Windows skips it
    end                       close the client; the answer is what the
                              server received
    audit|PREFIX              records the audit events whose names begin so
    audited                   ends that; the answer is the events. Bytes are
                              shown as text, the client as 'self', and the
                              port of the server as <port>.
    veto|EVENT                refuses the event with a ValueError, until
                              audit or audited

Operations of the server, one a line:

    send TEXT       TEXT has the escapes \\r \\n \\t \\\\ \\p (for |) \\xNN,
                    %P (h,h,h,h,p,p of the data port) and %E (its number)
    rep N TEXT      sends TEXT N times
    line            reads a line        bytes N   reads N bytes
    dot             reads up to a line with a single dot
    head            reads up to an empty line, \r\n\r\n
    until TEXT      reads up to TEXT
    eof             reads all there is
    quiet           what the client sends from here on is not recorded
    tls, untls      starts and ends TLS
    accept          closes and waits for another connection
    pause MS        waits
    reset           closes the connection the hard way
    listen          opens a data port; daccept accepts there
    dconnect        connects to the address in the last PORT or EPRT
    dtls, dsend TEXT, drep N TEXT, dread, dclose

At the end of the script the server stops sending, and reads until the
client closes. What the server records has 127.0.0.1:<port>, localhost:<port>
and [::1]:<port> in place of its own address."""

import contextlib
import importlib.util
import io
import os
import re
import socket
import ssl
import struct
import sys
import tempfile
import threading
import time

HERE = os.path.dirname(os.path.abspath(__file__))
UNITS = os.path.join(HERE, '..', 'units', 'fpc')
WAIT = 20


def quote(s):
    """a Pascal expression for the UTF-8 bytes of s"""
    out = []
    cur = ''
    for b in s.encode('utf-8', 'surrogateescape'):
        if 32 <= b < 127:
            cur += "''" if b == 39 else chr(b)
            if len(cur) > 60 and not cur.endswith("'"):
                out.append("'" + cur + "'")
                cur = ''
        else:
            if cur:
                out.append("'" + cur + "'")
                cur = ''
            out.append('#%d' % b)
    if cur:
        out.append("'" + cur + "'")
    lines, line, last = [], '', ''
    for p in out:
        # two strings side by side would be one with a quote inside
        touch = last[:1] == "'" and p[0] == "'"
        if line and (len(line) + len(p) > 64 or touch):
            lines.append(line)
            line = ''
        line += p
        last = p
    lines.append(line)
    return ' +\n    '.join(lines) if s else "''"


def unescape(s):
    """to bytes"""
    b = s.encode('utf-8')
    return re.sub(rb'\\(x..|.)', lambda m: {
        b'r': b'\r', b'n': b'\n', b't': b'\t', b'\\': b'\\', b'p': b'|',
    }.get(m[1]) or bytes([int(m[1][1:], 16)]), b)


def cert_files(certdir):
    return (os.path.join(certdir, 'keycert3.pem'),
            os.path.join(certdir, 'pycacert.pem'))


class Server(threading.Thread):
    def __init__(self, script, certdir, tls=False, path=None):
        super().__init__(daemon=True)
        self.ops = script.split('\n')
        self.cert = cert_files(certdir)[0]
        self.start_tls = tls
        self.path = path
        if path:
            self.port = 0
            self.listener = socket.socket(socket.AF_UNIX)
            self.listener.bind(path)
            self.listener.listen()
        else:
            self.listener = socket.create_server(('127.0.0.1', 0))
            self.port = self.listener.getsockname()[1]
        self.listener.settimeout(WAIT)
        self.log = []
        self.sock = self.data = self.dlistener = None
        self.buf = b''
        self.address = ''
        self.quiet = False
        self.poke = None
        self.start()

    def wrap(self, sock):
        ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        ctx.load_cert_chain(self.cert)
        return ctx.wrap_socket(sock, server_side=True)

    def note(self, b, mark=''):
        def port(m):
            self.address = m[2].decode()
            return m[1] + b' <address>'
        b = re.sub(rb'^(PORT|EPRT) (.*?)(?=\r)', port, b)
        # a Host header of HTTP names the port of the server
        b = re.sub(rb'(127\.0\.0\.1|localhost|\[::1\]):%d(?!\d)' % self.port,
                   rb'\1:<port>', b)
        self.log.append(mark + repr(b))

    def until(self, done):
        while True:
            n = done(self.buf)
            if n is not None:
                r, self.buf = self.buf[:n], self.buf[n:]
                return r
            more = self.sock.recv(65536)
            if not more:
                r, self.buf = self.buf, b''
                return r
            self.buf += more

    def text(self, s):
        if self.dlistener:
            p = self.dlistener.getsockname()[1]
            s = s.replace('%P', '127,0,0,1,%d,%d' % (p >> 8, p & 255))
            s = s.replace('%E', str(p))
        return unescape(s)

    def do(self, op):
        verb, _, arg = op.partition(' ')
        if verb == 'send':
            self.sock.sendall(self.text(arg))
        elif verb == 'rep':
            n, _, arg = arg.partition(' ')
            self.sock.sendall(self.text(arg) * int(n))
        elif verb == 'line':
            self.note(self.until(lambda b: b.find(b'\n') + 1 or None))
        elif verb == 'bytes':
            n = int(arg)
            self.note(self.until(lambda b: n if len(b) >= n else None))
        elif verb == 'dot':
            def end(b):
                if b.startswith(b'.\r\n'):
                    return 3
                i = b.find(b'\r\n.\r\n')
                return i + 5 if i >= 0 else None
            self.note(self.until(end))
        elif verb == 'head':
            self.note(self.until(
                lambda b: b.find(b'\r\n\r\n') + 4 or None
                if b'\r\n\r\n' in b else None))
        elif verb == 'until':
            end = unescape(arg)
            self.note(self.until(
                lambda b: b.find(end) + len(end) if end in b else None))
        elif verb == 'eof':
            self.note(self.until(lambda b: None))
        elif verb == 'quiet':
            self.quiet = True
        elif verb == 'tls':
            self.sock = self.wrap(self.sock)
        elif verb == 'untls':
            self.sock = self.sock.unwrap()
        elif verb == 'accept':
            if self.sock:
                self.sock.close()
            self.buf = b''
            self.sock, peer = self.listener.accept()
            if peer and peer == self.poke:
                raise EOFError
            self.sock.settimeout(WAIT)
            if self.start_tls:
                self.sock = self.wrap(self.sock)
        elif verb == 'pause':
            time.sleep(int(arg) / 1000)
        elif verb == 'reset':
            self.sock.setsockopt(socket.SOL_SOCKET, socket.SO_LINGER,
                                 struct.pack('HH' if os.name == 'nt'
                                             else 'ii', 1, 0))
            self.sock.close()
            raise EOFError
        elif verb == 'listen':
            if self.dlistener:
                self.dlistener.close()
            self.dlistener = socket.create_server(('127.0.0.1', 0))
            self.dlistener.settimeout(WAIT)
        elif verb == 'daccept':
            self.data = self.dlistener.accept()[0]
            self.data.settimeout(WAIT)
        elif verb == 'dconnect':
            if '|' in self.address:
                port = int(self.address.split('|')[3])
            else:
                a, b = self.address.split(',')[4:]
                port = int(a) * 256 + int(b)
            self.data = socket.create_connection(('127.0.0.1', port), WAIT)
        elif verb == 'dtls':
            self.data = self.wrap(self.data)
        elif verb == 'dsend':
            self.data.sendall(unescape(arg))
        elif verb == 'drep':
            n, _, arg = arg.partition(' ')
            self.data.sendall(unescape(arg) * int(n))
        elif verb == 'dread':
            got = b''
            while more := self.data.recv(65536):
                got += more
            self.note(got, 'data ')
        elif verb == 'dclose':
            if isinstance(self.data, ssl.SSLSocket):
                self.data = self.data.unwrap()
            self.data.close()
        else:
            raise AssertionError(op)

    def run(self):
        try:
            self.do('accept')
            for op in self.ops:
                if op:
                    self.do(op)
            if isinstance(self.sock, ssl.SSLSocket):
                self.sock.shutdown(socket.SHUT_WR)
                while self.sock.recv(65536):
                    pass
            else:
                self.sock.shutdown(socket.SHUT_WR)
                rest = self.until(lambda b: None)
                if rest and not self.quiet:
                    self.note(rest, 'rest ')
        except (OSError, EOFError):
            pass
        finally:
            for s in self.sock, self.data, self.dlistener, self.listener:
                if s:
                    s.close()
            if self.path:
                os.unlink(self.path)


class Audit:
    """records the audit events of the main thread"""
    prefix = veto = None
    log = []
    hooked = False

    @classmethod
    def hook(cls, event, args):
        if cls.prefix is None or not event.startswith(cls.prefix) or \
                threading.current_thread() is not threading.main_thread():
            return
        prefix, cls.prefix = cls.prefix, None
        try:
            cls.log.append(event + cls.text(args))
        finally:
            cls.prefix = prefix
        if event == cls.veto:
            raise ValueError('veto')

    @staticmethod
    def text(args):
        out = []
        for a in args:
            if isinstance(a, bytes):
                out.append(repr(a)[1:])
            elif a is None or isinstance(a, (str, int, float)):
                out.append(repr(a))
            elif isinstance(a, (list, tuple, dict)):
                out.append(repr(repr(a)))
            else:
                out.append('self')
        return '(' + ', '.join(out) + (',)' if len(out) == 1 else ')')

    @classmethod
    def start(cls, prefix):
        if not cls.hooked:
            sys.addaudithook(cls.hook)
            cls.hooked = True
        cls.log, cls.veto, cls.prefix = [], None, prefix

    @classmethod
    def stop(cls, port):
        cls.prefix = cls.veto = None
        return '\n'.join(cls.log).replace(str(port), '<port>')


class Runner:
    """runs the steps; a subclass has a method do_VERB for each of its
    verbs, close() to drop the client, and error() for its exceptions"""

    def __init__(self, certdir):
        self.certdir = certdir
        self.server = None

    def close(self):
        pass

    def error(self, e):
        return '%s: %s' % (type(e).__name__, e)

    def end(self):
        with contextlib.suppress(OSError):
            self.close()
        if not self.server:
            return ''
        if not self.server.sock and not self.server.path:
            # nobody came, or the server has not seen it yet; let it stop
            # waiting
            with contextlib.suppress(OSError), socket.socket() as s:
                s.bind(('127.0.0.1', 0))
                self.server.poke = s.getsockname()
                s.connect(('127.0.0.1', self.server.port))
        self.server.join(2 * WAIT)
        assert not self.server.is_alive()
        log, self.server = '\n'.join(self.server.log), None
        return log

    def run(self, line):
        verb, _, rest = line.partition('|')
        if verb in ('server', 'tlsserver', 'unixserver'):
            self.end()
            path = tempfile.mktemp() if verb == 'unixserver' else None
            self.server = Server(rest, self.certdir, verb == 'tlsserver',
                                 path)
            return ''
        if verb == 'end':
            return self.end()
        if verb == 'audit':
            Audit.start(rest)
            return ''
        if verb == 'audited':
            return Audit.stop(self.server.port if self.server else -1)
        if verb == 'veto':
            Audit.veto = rest
            return ''
        args = [unescape(a).decode('utf-8', 'surrogateescape')
                for a in rest.split('|')] if rest else []
        out = io.StringIO()
        with contextlib.redirect_stdout(out), \
                contextlib.redirect_stderr(out):
            try:
                r = getattr(self, 'do_' + verb)(*args)
                r = r if isinstance(r, str) else repr(r)
            except Exception as e:
                if isinstance(e, (AssertionError, TypeError)) and \
                        e.__traceback__.tb_next is None:
                    raise
                r = self.error(e)
        # the line of _ssl.c differs between the releases of 3.12
        r = re.sub(r'\(_ssl\.c:\d+\)', '(_ssl.c:1000)', r)
        return out.getvalue() + r


def module(name):
    """the module or package NAME, or its later version in the directory LIB of the
    environment: the last 3.12 releases have no binaries"""
    lib = os.environ.get('LIB')
    if not lib:
        return importlib.import_module(name)
    path = os.path.join(lib, name + '.py')
    parts = None
    if not os.path.exists(path):
        parts = [os.path.join(lib, name)]
        path = os.path.join(lib, name, '__init__.py')
    for old in list(sys.modules):
        if old == name or old.startswith(name + '.'):
            del sys.modules[old]
    spec = importlib.util.spec_from_file_location(
        name, path, submodule_search_locations=parts)
    mod = importlib.util.module_from_spec(spec)
    sys.modules[name] = mod
    spec.loader.exec_module(mod)
    return mod


def scripts(text):
    """'= title' starts a script; a server script is written on the lines
    after 'server' that begin with a blank"""
    res = []
    for line in text.strip('\n').split('\n'):
        if line.startswith('= '):
            res.append((line[2:], []))
        elif line.startswith(' '):
            cmds = res[-1][1]
            cmds[-1] += ('|' if '|' not in cmds[-1] else '\n') + line.strip()
        elif line and not line.startswith('#'):
            res[-1][1].append(line)
    return res


def generate(name, runner, text, unit=None):
    """write units/fpc/UNIT/name_goldens.inc; UNIT is NAME by default"""
    import warnings
    warnings.simplefilter('ignore')
    body = []
    show = '-v' in sys.argv
    for title, cmds in scripts(text):
        body.append("  (C: ''; R: %s)" % quote(title))
        for cmd in cmds:
            began = time.monotonic()
            res = runner.run(cmd)
            if show:
                print('%.1f' % (time.monotonic() - began),
                      cmd.replace('\n', ' ; '), '=>', res)
            body.append('  (C: %s;\n    R: %s)' % (quote(cmd), quote(res)))
        assert not runner.server, title + ' has no end'
    lower = name.lower()
    path = os.path.join(UNITS, unit or name, lower + '_goldens.inc')
    with open(path, 'w', newline='\n') as f:
        f.write('{ Generated by src/%s_goldens.py from CPython 3.12. '
                'Do not edit. }\nconst\n' % lower)
        f.write('  STEPS: array[0..%d] of TKitStep = (\n' % (len(body) - 1))
        f.write(',\n'.join(body) + ');\n')
    print(len(body), 'steps')


if __name__ == '__main__':
    # netscript.py CERTDIR: the certificates of ServerKit
    out = ['{ Public test certificates of CPython, Lib/test/certdata:',
           '  keycert3.pem for localhost, and pycacert.pem that signed it.',
           '  Generated by src/netscript.py. Do not edit. }', 'const']
    for name, path in zip(('KIT_KEYCERT', 'KIT_CACERT'),
                          cert_files(sys.argv[1])):
        pem = re.findall(r'-----BEGIN.*?-----END[^\n]*\n',
                         open(path).read(), re.S)
        out.append('  %s =\n    %s;' % (name, quote(''.join(pem))))
    with open(os.path.join(UNITS, 'ServerKit', 'servercerts.inc'), 'w',
              newline='\n') as f:
        f.write('\n'.join(out) + '\n')
