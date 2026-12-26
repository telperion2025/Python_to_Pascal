#!/usr/bin/env python3
"""Generate the goldens of units/fpc/HttpServer from real CPython 3.12.

    LIB=.../cpython/Lib python3.12 src/httpserver_goldens.py CERTDIR [-v]

LIB is that of the 3.12 branch. CERTDIR is not used; netscript.Runner
wants one. See netscript.py for the format of the scripts. The server is
http.server; the clients are plain sockets.

    serve|KIND|OPTIONS   an HTTPServer on 127.0.0.1; KIND is probe (a
                         BaseHTTPRequestHandler whose do_GET, do_HEAD,
                         do_POST and do_PUT write what they see and act on
                         the path), plain (a BaseHTTPRequestHandler with no
                         do_ methods) or simple (a SimpleHTTPRequestHandler
                         of the tree) or cgi (a CGIHTTPRequestHandler of
                         the tree); thread_ in front: a
                         ThreadingHTTPServer that serves for ever. OPTIONS:
                         p11 (protocol_version HTTP/1.1), timeout=SECONDS,
                         reject (handle_expect_100 sends 417), fmt (an
                         error_message_format of its own), d10
                         (default_request_version HTTP/1.0), nofork
                         (have_fork is False, and sys.executable is
                         pythonw.exe of the tree)
    name                 whether server_name is getfqdn() of the host, and
                         server_port the port
    client|BYTES         connects, sends BYTES and shuts its sending down;
                         in BYTES, {AN} is N times 'a' and {HN} the header
                         lines H0: v to HN-1: v
    hold|BYTES           the same without the shutdown
    handle               handle_request()
    recv                 what the client gets until the end, then it closes
    options|ARGS         what the command line makes of ARGS, with ' '
                         between them
    main|ARGS            the server of the command line, with the logging
                         handlers of simple and cgi; it serves for ever
    interrupt            Ctrl-C for that server, and the end of its thread
    stop                 shutdown() of a server that serves for ever
    close                server_close()
    tree                 makes the tree that simple serves
    scripts              adds the CGI scripts to the tree
    collapse|PATH        _url_collapse_path()
    iscgi|PATH           is_cgi() of a CGIHTTPRequestHandler, and cgi_info
    ispython|PATH        its is_python()
    translate|PATH, guess|PATH   of SimpleHTTPRequestHandler, in /srv
    datestr|TIMESTAMP    date_time_string()
    responses|CODE       BaseHTTPRequestHandler.responses.get(CODE)
    parsedate|TEXT       email.utils.parsedate_to_datetime: the seconds
                         of its fields since 1970 and the offset of its
                         zone, or error

A server that closes a connection with bytes still unread resets it, and
Windows then drops what the client has not read yet; the scripts never
send more than the server reads.

The paths of probe: /ok, /err/CODE/MESSAGE/EXPLAIN ('-' for None), /only/
CODE/MESSAGE, /hdr/NAME/VALUE, /body (reads Content-Length bytes), /log/
TEXT, /flush, /nobuf (end_headers without a buffer), /enc/MESSAGE (a
response whose message is not Latin-1), /version, each part %-decoded.

What the handlers write and what is logged comes before the answer of a
step, with the time of a log line as [<date>]; the Date headers are
'<date>', sys_version is '<sys>' and the path of the tree '<tree>'. What
handle_error() of the server prints is left out."""

import atexit
import calendar
import importlib
import os
import re
import shutil
import socket
import sys
import tempfile
import threading
import urllib.parse

import netscript

netscript.module('http')
server = importlib.import_module('http.server')
import email.utils  # noqa: E402

LOG = []
LOCK = threading.Lock()


def note(text):
    with LOCK:
        LOG.append(text)


class Stderr:
    def write(self, text):
        note(text)

    def flush(self):
        pass


def take():
    with LOCK:
        text = ''.join(LOG)
        LOG.clear()
    return text


class Probe(server.BaseHTTPRequestHandler):

    def act(self):
        note('%s %r %r %r close=%r\n' % (
            'do_' + self.command, self.path, self.request_version,
            self.requestline, self.close_connection))
        note('headers %r\n' % (self.headers.items(),))
        parts = [urllib.parse.unquote(p)
                 for p in self.path.split('?')[0].split('/')[1:]]
        what = parts[0] if parts else ''
        arg = parts[1:]
        if what == 'ok':
            self.send_response(200)
            self.send_header('Content-Type', 'text/plain')
            self.send_header('Content-Length', '5')
            self.end_headers()
            if self.command != 'HEAD':
                self.wfile.write(b'hello')
        elif what == 'err':
            message = arg[1] if len(arg) > 1 and arg[1] != '-' else None
            explain = arg[2] if len(arg) > 2 and arg[2] != '-' else None
            self.send_error(int(arg[0]), message, explain)
        elif what == 'only':
            self.send_response_only(int(arg[0]),
                                    arg[1] if len(arg) > 1 else None)
            self.end_headers()
        elif what == 'hdr':
            self.send_response(200)
            self.send_header(arg[0], arg[1])
            self.send_header('Content-Length', '0')
            self.end_headers()
            note('close=%r\n' % self.close_connection)
        elif what == 'body':
            n = int(self.headers.get('Content-Length', 0))
            note('body %r\n' % self.rfile.read(n))
            self.send_response(200)
            self.send_header('Content-Length', '0')
            self.end_headers()
        elif what == 'log':
            self.log_message('%s', arg[0])
            self.send_response(204)
            self.end_headers()
        elif what == 'flush':
            self.send_response(200)
            self.flush_headers()
            self.wfile.write(b'raw')
        elif what == 'nobuf':
            try:
                self.end_headers()
            except AttributeError as e:
                note('AttributeError: %s\n' % e)
            self.send_response(204)
            self.end_headers()
        elif what == 'enc':
            try:
                self.send_response(200, arg[0])
            except UnicodeEncodeError as e:
                note('UnicodeEncodeError: %s\n' % e)
            self.send_response(204)
            self.end_headers()
        elif what == 'version':
            note('%s %s\n' % (self.version_string(), self.address_string()))
            self.send_response(204)
            self.end_headers()
        else:
            self.send_error(404)

    do_GET = do_HEAD = do_POST = do_PUT = act


class Plain(server.BaseHTTPRequestHandler):
    pass


class Simple(server.SimpleHTTPRequestHandler):

    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=TREE, **kwargs)


class Cgi(server.CGIHTTPRequestHandler):

    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=TREE, **kwargs)


TREE = None
FILES = {
    'a.txt': b'hello\n',
    'b.html': b'<p>b</p>\n',
    'c.gz': b'gz',
    'd.Z': b'zz',
    'e.png': b'png',
    'data': b'raw',
    'up.TXT': b'upper',
    'Odd & name%.txt': b'odd',
    '\u00e9.txt': b'e acute',
    'sub/index.html': b'index\n',
    'dir2/x.txt': b'x',
    'dir2/zeta.json': b'{}',
    'dir2/Inner/y.txt': b'y',
    'dir2/inner2/z.txt': b'z',
}
# the scripts of the CGI server; those without a .txt or .py can be run
SCRIPTS = {
    'cgi-bin/env.sh':
        '#!/bin/sh\n'
        "echo 'Content-Type: text/plain'\n"
        'echo\n'
        'echo "$# <$1> <$2>"\n'
        'for v in GATEWAY_INTERFACE SERVER_SOFTWARE SERVER_PROTOCOL \\\n'
        '  REQUEST_METHOD PATH_INFO PATH_TRANSLATED SCRIPT_NAME QUERY_STRING REMOTE_HOST \\\n'
        '  REMOTE_ADDR AUTH_TYPE REMOTE_USER CONTENT_TYPE CONTENT_LENGTH \\\n'
        '  HTTP_REFERER HTTP_ACCEPT HTTP_USER_AGENT HTTP_COOKIE\n'
        'do\n'
        '  eval "echo \\"$v=\\${$v-unset}\\""\n'
        'done\n',
    'cgi-bin/body.sh':
        '#!/bin/sh\n'
        'echo\n'
        "printf 'got <'\n"
        'cat\n'
        "printf '>'\n",
    'cgi-bin/skip.sh':
        '#!/bin/sh\n'
        'echo\n'
        'echo skipped\n',
    'cgi-bin/fail.sh':
        '#!/bin/sh\n'
        'echo\n'
        'echo failing\n'
        'exit 3\n',
    'cgi-bin/kill.sh':
        '#!/bin/sh\n'
        'kill -9 $$\n',
    'cgi-bin/err.sh':
        '#!/bin/sh\n'
        'echo\n'
        'echo "it\'s wrong" >&2\n'
        'exit 200\n',
    'cgi-bin/bad':
        'no script\n',
    'cgi-bin/hi.py':
        'no matter\n',
    'cgi-bin/inner/x.sh':
        '#!/bin/sh\n'
        'echo\n'
        'echo "inner $SCRIPT_NAME $PATH_INFO"\n',
    'htbin/y.sh':
        '#!/bin/sh\n'
        'echo\n'
        'echo "htbin $*"\n',
    'cgi-bin/plain.txt':
        'text\n',
    'python.exe':
        '#!/bin/sh\n'
        'echo\n'
        'echo "python $*" | sed "s:${PATH_TRANSLATED%/}:<tree>:"\n',
}
MTIME = 1700000000


def make_tree():
    root = tempfile.mkdtemp()
    atexit.register(shutil.rmtree, root)
    for name, data in FILES.items():
        path = os.path.join(root, *name.split('/'))
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, 'wb') as f:
            f.write(data)
        os.utime(path, (MTIME, MTIME))
    links = os.path.join(root, 'links')
    os.mkdir(links)
    os.symlink(os.path.join(root, 'a.txt'), os.path.join(links, 'to-a'))
    os.symlink(os.path.join(root, 'sub'), os.path.join(links, 'to-sub'))
    return root


def make_scripts():
    # the scripts run as the user nobody when this program is root
    os.chmod(TREE, 0o755)
    for name, data in SCRIPTS.items():
        path = os.path.join(TREE, *name.split('/'))
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, 'w', newline='\n') as f:
            f.write(data)
        plain = name.endswith(('.txt', '.py'))
        os.chmod(path, 0o644 if plain else 0o755)


def tidy(text):
    if TREE:
        text = text.replace(TREE, '<tree>')
    # what handle_error of the server prints
    text = re.sub(r'(?s)(-{40}\n)Exception occurred during.*?\n\1', '',
                  text)
    text = re.sub(r'\[\d\d/\w\w\w/\d{4} \d\d:\d\d:\d\d\]', '[<date>]', text)
    return text.replace(server.BaseHTTPRequestHandler.sys_version, '<sys>')


def command_line(args):
    """the arguments that python -m http.server ARGS gives test(), and the
    directory"""
    with open(server.__file__) as f:
        source = f.read()
    # its last statement is the call of test()
    body, call = source.rsplit('\n    test(\n', 1)
    names = {'__name__': '__main__', '__file__': server.__file__}
    argv, out = sys.argv, sys.stdout
    sys.argv = ['server.py'] + args
    sys.stdout = sys.stderr
    try:
        exec(compile(body + '\n    RESULT = dict(\n' + call,
                     server.__file__, 'exec'), names)
    finally:
        sys.argv, sys.stdout = argv, out
    return names['RESULT'], names['args'].directory


class Runner(netscript.Runner):
    httpd = None
    sock = None
    thread = None

    def run(self, line):
        # netscript.Runner.run, with what the handlers and the server
        # write to sys.stderr in the order they write it
        verb, _, rest = line.partition('|')
        args = [netscript.unescape(a).decode('utf-8', 'surrogateescape')
                for a in rest.split('|')] if rest else []
        try:
            r = getattr(self, 'do_' + verb)(*args)
        except Exception as e:
            if isinstance(e, (AssertionError, TypeError)) and \
                    e.__traceback__.tb_next is None:
                raise
            r = self.error(e)
        if self.thread and verb in ('client', 'hold'):
            # the server may be quicker than this thread, so what it writes
            # is part of the next answer
            return tidy(r)
        return tidy(take() + r)

    def do_serve(self, kind, options=''):
        opts = {}
        for o in options.split(','):
            if o:
                k, _, v = o.partition('=')
                opts[k] = v
        threaded = kind.startswith('thread_')
        base = {'probe': Probe, 'plain': Plain,
                'simple': Simple, 'cgi': Cgi}[kind.replace('thread_', '')]
        attrs = {}
        if 'p11' in opts:
            attrs['protocol_version'] = 'HTTP/1.1'
        if 'timeout' in opts:
            attrs['timeout'] = float(opts['timeout'])
        if 'd10' in opts:
            attrs['default_request_version'] = 'HTTP/1.0'
        if 'nofork' in opts:
            attrs['have_fork'] = False
            sys.executable = os.path.join(TREE, 'pythonw.exe')
        if 'fmt' in opts:
            attrs['error_message_format'] = \
                '%(code)s|%(message)r|%(explain)s|%%'
            attrs['error_content_type'] = 'text/plain'
        if 'reject' in opts:
            def handle_expect_100(self):
                self.send_error(417)
                return False
            attrs['handle_expect_100'] = handle_expect_100
        handler = type(base.__name__, (base,), attrs)
        cls = server.ThreadingHTTPServer if threaded else server.HTTPServer
        self.httpd = cls(('127.0.0.1', 0), handler)
        if threaded:
            self.thread = threading.Thread(target=self.httpd.serve_forever,
                                           args=(0.05,))
            self.thread.start()
        return ''

    def do_options(self, args=''):
        try:
            res, directory = command_line(args.split(' ') if args else [])
        except SystemExit as e:
            return 'exit %s' % e.code
        return '%s %s %r %s %s' % (
            res['HandlerClass'].__name__, res['port'], res['bind'] or '',
            '<cwd>' if directory == os.getcwd() else directory,
            res['protocol'])

    def do_main(self, args):
        res, _ = command_line(args.replace('<tree>', TREE).split(' '))
        started = threading.Event()
        me = self
        self.interrupted = False

        class Server(res['ServerClass']):
            def __init__(self, *a):
                super().__init__(*a)
                me.httpd = self

            def serve_forever(self):
                started.set()
                super().serve_forever(0.05)

            def service_actions(self):
                if me.interrupted:
                    raise KeyboardInterrupt

        def run():
            try:
                server.test(**res)
            except SystemExit as e:
                assert e.code == 0

        res['ServerClass'] = Server
        server.print = lambda *a: note(' '.join(a) + '\n')
        self.thread = threading.Thread(target=run)
        self.thread.start()
        assert started.wait(10)
        return take().replace(str(self.httpd.server_port), '<port>')

    def do_interrupt(self):
        self.interrupted = True
        self.thread.join()
        self.thread = None
        return ''

    def do_name(self):
        return '%r %r' % (
            self.httpd.server_name == socket.getfqdn('127.0.0.1'),
            self.httpd.server_port == self.httpd.server_address[1])

    def connect(self, data):
        data = re.sub(r'\{A(\d+)\}', lambda m: 'a' * int(m.group(1)), data)
        data = re.sub(r'\{H(\d+)\}', lambda m: ''.join(
            'H%d: v\r\n' % i for i in range(int(m.group(1)))), data)
        self.sock = socket.create_connection(self.httpd.server_address)
        self.sock.sendall(data.encode('utf-8', 'surrogateescape'))

    def do_client(self, data):
        self.connect(data)
        self.sock.shutdown(socket.SHUT_WR)
        return ''

    def do_hold(self, data):
        self.connect(data)
        return ''

    def do_handle(self):
        self.httpd.handle_request()
        return ''

    def do_recv(self):
        got = b''
        while True:
            b = self.sock.recv(65536)
            if not b:
                break
            got += b
        self.sock.close()
        self.sock = None
        got = re.sub(rb'\r\nDate: [^\r]*\r\n', b'\r\nDate: <date>\r\n', got)
        return repr(got)

    def do_stop(self):
        self.httpd.shutdown()
        self.thread.join()
        self.thread = None
        return ''

    def do_close(self):
        self.httpd.server_close()
        self.httpd = None
        return ''

    def do_tree(self):
        global TREE
        TREE = make_tree()
        return ''

    def do_scripts(self):
        make_scripts()
        return ''

    def do_collapse(self, path=''):
        return server._url_collapse_path(path)

    def cgi(self):
        return server.CGIHTTPRequestHandler.__new__(
            server.CGIHTTPRequestHandler)

    def do_iscgi(self, path):
        h = self.cgi()
        h.path = path
        return '%r %r' % (h.is_cgi(), getattr(h, 'cgi_info', None))

    def do_ispython(self, path=''):
        return repr(self.cgi().is_python(path))

    def handler(self):
        h = server.SimpleHTTPRequestHandler.__new__(
            server.SimpleHTTPRequestHandler)
        h.directory = '/srv'
        return h

    def do_translate(self, path):
        return self.handler().translate_path(path).replace(os.sep, '/')

    def do_guess(self, path):
        return self.handler().guess_type(path)

    def do_datestr(self, ts):
        return self.handler().date_time_string(float(ts))

    def do_responses(self, code):
        return repr(server.BaseHTTPRequestHandler.responses.get(int(code)))

    def do_parsedate(self, text):
        try:
            d = email.utils.parsedate_to_datetime(text)
        except (ValueError, OverflowError):
            return 'error'
        off = d.utcoffset()
        return '%d %s' % (calendar.timegm(d.timetuple()),
                          None if off is None else int(off.total_seconds()))


SCRIPT = r'''
= a GET
serve|probe
name
client|GET /ok HTTP/1.0\r\nHost: x\r\n\r\n
handle
recv
close

= HEAD, POST and PUT
serve|probe
client|HEAD /ok HTTP/1.0\r\n\r\n
handle
recv
client|POST /body HTTP/1.0\r\nContent-Length: 4\r\n\r\nabcd
handle
recv
client|PUT /body HTTP/1.0\r\nContent-Length: 0\r\n\r\n
handle
recv
close

= a method that is not there
serve|probe
client|PATCH /ok HTTP/1.0\r\n\r\n
handle
recv
client|get /ok HTTP/1.0\r\n\r\n
handle
recv
client|do_GET /ok HTTP/1.0\r\n\r\n
handle
recv
close

= a handler without methods
serve|plain
client|GET / HTTP/1.0\r\n\r\n
handle
recv
client|HEAD / HTTP/1.0\r\n\r\n
handle
recv
client|GET / HTTP/1.1\r\n\r\n
handle
recv
close

= keep-alive with HTTP/1.1
serve|probe|p11
client|GET /ok HTTP/1.1\r\nHost: x\r\n\r\nGET /hdr/X-A/1 HTTP/1.1\r\n\r\nHEAD /ok HTTP/1.1\r\n\r\n
handle
recv
client|GET /ok HTTP/1.1\r\nConnection: close\r\n\r\n
handle
recv
client|GET /ok HTTP/1.0\r\n\r\n
handle
recv
client|GET /ok HTTP/1.0\r\nConnection: keep-alive\r\n\r\nGET /ok HTTP/1.0\r\n\r\n
handle
recv
client|GET /hdr/Connection/close HTTP/1.1\r\n\r\n
handle
recv
client|GET /ok HTTP/1.1\r\nConnection: Keep-Alive\r\n\r\nGET /ok HTTP/1.1\r\nConnection: CLOSE\r\n\r\n
handle
recv
close

= keep-alive with HTTP/1.0
serve|probe
client|GET /ok HTTP/1.1\r\n\r\n
handle
recv
client|GET /ok HTTP/1.0\r\nConnection: keep-alive\r\n\r\n
handle
recv
client|GET /hdr/Connection/keep-alive HTTP/1.0\r\n\r\nGET /ok HTTP/1.0\r\n\r\n
handle
recv
client|GET /hdr/connection/KEEP-ALIVE HTTP/1.0\r\n\r\nGET /ok HTTP/1.0\r\n\r\n
handle
recv
close

= request lines
serve|probe|p11
client|\r\n
handle
recv
client|   \r\n
handle
recv
client|GET /ok HTTP/1.1 extra\r\n
handle
recv
client|GET /ok HTTP/1\r\n
handle
recv
client|GET /ok HTTP/1.x\r\n
handle
recv
client|GET /ok HTTP/1.1.1\r\n
handle
recv
client|GET /ok HTTP/12345678901.1\r\n
handle
recv
client|GET /ok HTTP/1.12345678901\r\n
handle
recv
client|GET /ok HTTP/1234567890.0\r\n
handle
recv
client|GET /ok HTTP/2.0\r\n
handle
recv
client|GET /ok HTTP/3.1\r\n
handle
recv
client|GET /ok HTTP/-1.1\r\n
handle
recv
client|GET /ok HTTP/+1.1\r\n
handle
recv
client|GET /ok HTTP/1_0.1\r\n
handle
recv
client|GET /ok HTTP/.1\r\n
handle
recv
client|GET /ok HTTP/1.\r\n
handle
recv
client|GET /ok http/1.1\r\n
handle
recv
client|GET /ok HTTP/\xb2.1\r\n
handle
recv
client|GET /ok HTTP/01.01\r\n\r\n
handle
recv
client|GET /ok HTTP/1.0\n\n
handle
recv
client|GET   /ok \t HTTP/1.0  \r\n\r\n
handle
recv
client|GET /ok HTTP/1.0\r\r\n\r\n
handle
recv
client|GET /ok HTTP/1.0
handle
recv
close

= odd characters in the request line
serve|probe
client|GET /a\x1cb HTTP/1.0\r\n
handle
recv
client|GET /a\x85b HTTP/1.0\r\n
handle
recv
client|GET /a\xa0b HTTP/1.0\r\n
handle
recv
client|GET /\xe9t\xe9 HTTP/1.0\r\n\r\n
handle
recv
client|GET /\x01\x7f\\ HTTP/1.0\r\n\r\n
handle
recv
client|GET /ok\x0b HTTP/1.0\r\n\r\n
handle
recv
close

= HTTP/0.9
serve|probe
client|GET /ok\r\n
handle
recv
client|GET /err/404\r\n
handle
recv
client|POST /ok\r\n
handle
recv
client|GET\r\n
handle
recv
client|GET /ok extra words HTTP/1.0\r\n
handle
recv
close

= the default request version
serve|probe|d10
client|GET\r\n
handle
recv
client|GET /ok\r\n
handle
recv
close

= paths
serve|probe
client|GET //ok HTTP/1.0\r\n\r\n
handle
recv
client|GET ///ok//x HTTP/1.0\r\n\r\n
handle
recv
client|GET //// HTTP/1.0\r\n\r\n
handle
recv
client|GET /ok?a=1&b=%20 HTTP/1.0\r\n\r\n
handle
recv
client|GET http://host/ok HTTP/1.0\r\n\r\n
handle
recv
close

= a request line that is too long
serve|probe
client|GET /{A65532}
handle
recv
close

= headers
serve|probe
client|GET /ok HTTP/1.0\r\nA: 1\r\nB:2\r\nC:  3  \r\nlong: x\r\n  y\r\n\r\n
handle
recv
client|GET /ok HTTP/1.0\r\nA: \xe9\r\n\r\n
handle
recv
client|GET /ok HTTP/1.0\r\nA: 1\r\na: 2\r\n\r\n
handle
recv
client|GET /ok HTTP/1.0\nA: 1\n\n
handle
recv
client|GET /ok HTTP/1.0\r\nnot a header\r\n\r\n
handle
recv
close

= errors
serve|probe
client|GET /err/404 HTTP/1.0\r\n\r\n
handle
recv
client|GET /err/400/Bad%20%3Cthing%3E/Explain%20%26%20more HTTP/1.0\r\n\r\n
handle
recv
client|GET /err/500/-/why HTTP/1.0\r\n\r\n
handle
recv
client|GET /err/599 HTTP/1.0\r\n\r\n
handle
recv
client|GET /err/599/Odd HTTP/1.0\r\n\r\n
handle
recv
client|GET /err/204 HTTP/1.0\r\n\r\n
handle
recv
client|GET /err/205 HTTP/1.0\r\n\r\n
handle
recv
client|GET /err/304 HTTP/1.0\r\n\r\n
handle
recv
client|GET /err/100 HTTP/1.0\r\n\r\n
handle
recv
client|GET /err/200 HTTP/1.0\r\n\r\n
handle
recv
client|HEAD /err/404 HTTP/1.0\r\n\r\n
handle
recv
client|GET /err/404/caf%C3%A9 HTTP/1.0\r\n\r\n
handle
recv
client|GET /nothing HTTP/1.0\r\n\r\n
handle
recv
close

= an error message format of its own
serve|probe|fmt
client|GET /err/404/it's HTTP/1.0\r\n\r\n
handle
recv
close

= responses
serve|probe
client|GET /only/200 HTTP/1.0\r\n\r\n
handle
recv
client|GET /only/299 HTTP/1.0\r\n\r\n
handle
recv
client|GET /only/200/Fine HTTP/1.0\r\n\r\n
handle
recv
client|GET /only/200/caf%C3%A9 HTTP/1.0\r\n\r\n
handle
recv
client|GET /flush HTTP/1.0\r\n\r\n
handle
recv
client|GET /nobuf HTTP/1.0\r\n\r\n
handle
recv
client|GET /enc/%E2%98%83%E2%98%83x HTTP/1.0\r\n\r\n
handle
recv
client|GET /version HTTP/1.0\r\n\r\n
handle
recv
close

= logging
serve|probe
client|GET /log/a%01b%1Fc%7Fd%C2%85e%C2%9Ff%C2%A0g%5Ch%E2%98%83 HTTP/1.0\r\n\r\n
handle
recv
close

= header limits
serve|probe
client|GET /ok HTTP/1.0\r\nX: {A65534}
handle
recv
client|GET /ok HTTP/1.0\r\n{H101}
handle
recv
client|GET /ok HTTP/1.0\r\n{H100}\r\n
handle
recv
close

= Expect: 100-continue
serve|probe|p11
client|POST /body HTTP/1.1\r\nExpect: 100-continue\r\nContent-Length: 3\r\n\r\nabc
handle
recv
client|POST /body HTTP/1.0\r\nExpect: 100-continue\r\nContent-Length: 3\r\n\r\nabc
handle
recv
client|POST /body HTTP/1.1\r\nExpect: 100-CONTINUE\r\nContent-Length: 3\r\nConnection: close\r\n\r\nabc
handle
recv
close
serve|probe
client|POST /body HTTP/1.1\r\nExpect: 100-continue\r\nContent-Length: 3\r\n\r\nabc
handle
recv
close

= rejecting Expect
serve|probe|p11,reject
client|POST /body HTTP/1.1\r\nExpect: 100-continue\r\nContent-Length: 3\r\n\r\n
handle
recv
close

= a request that times out
serve|probe|timeout=0.3
hold|GET /ok HTTP/1.0\r\n
handle
recv
close

= a threading server
serve|thread_probe|p11
client|GET /ok HTTP/1.1\r\n\r\nGET /hdr/A/b HTTP/1.1\r\n\r\n
recv
client|GET /err/404 HTTP/1.1\r\n\r\n
recv
stop
close

= dates
datestr|0
datestr|1700000000
datestr|1700000000.4
datestr|1700000000.9999994
datestr|1700000000.9999996
datestr|-1
datestr|-0.5
datestr|951782400
datestr|253402300799
datestr|253402300800
datestr|-62135596800
datestr|-62135596801
datestr|1e20
datestr|nan
responses|200
responses|404
responses|418
responses|599
responses|100
parsedate|Tue, 14 Nov 2023 22:13:20 GMT
parsedate|Tue, 14 Nov 2023 22:13:20 +0000
parsedate|Tue, 14 Nov 2023 22:13:20 -0000
parsedate|Tue, 14 Nov 2023 22:13:20 +0130
parsedate|Tue, 14 Nov 2023 22:13:20 -0130
parsedate|Tue, 14 Nov 2023 22:13:20 EST
parsedate|Tue, 14 Nov 2023 22:13:20 PDT
parsedate|Tue, 14 Nov 2023 22:13:20 pst
parsedate|Tue, 14 Nov 2023 22:13:20 z
parsedate|Tue, 14 Nov 2023 22:13:20 XYZ
parsedate|Tue, 14 Nov 2023 22:13:20
parsedate|14 Nov 2023 22:13:20 GMT
parsedate|Nov 14 2023 22:13:20 GMT
parsedate|Tuesday, 14-Nov-23 22:13:20 GMT
parsedate|Tue Nov 14 22:13:20 2023
parsedate|14 Nov 23 22:13 GMT
parsedate|14 Nov 69 22:13 GMT
parsedate|14 Nov 68 22:13 GMT
parsedate|14 november 2023 22.13.20 GMT
parsedate|14 Nov 2023 22.13 GMT
parsedate|14 Nov 2023 22:13:20+0200
parsedate|14 Nov 2023 22:13:20-0200
parsedate|14, Nov, 2023, 22:13:20, GMT
parsedate|x,14 Nov 2023 22:13:20 GMT
parsedate|31 Feb 2023 22:13:20 GMT
parsedate|14 Nov 2023 24:00:00 GMT
parsedate|14 Nov 2023 22:60:00 GMT
parsedate|14 Nov 10000 22:13:20 GMT
parsedate|14 Nov 99999999999999999999 22:13:20 GMT
parsedate|14 Nov 2023 22:13:20 +2400
parsedate|14 Nov 2023 22:13:20 +2359
parsedate|14 Nov 2023 22:13:20 +99999999999999999999
parsedate|14 Nov 2023 22:13:20 +1_0
parsedate|14 Nov 2_023 22:13:20 GMT
parsedate|14 Nov +2023 22:13:20 GMT
parsedate|14 Nov -5 22:13:20 GMT
parsedate|Nov 2023 22:13:20 GMT
parsedate|\x20
parsedate|14 Nov 2023 x:13:20 GMT
parsedate|14 Nov 2023 22:13 GMT extra
parsedate|14 Nov \xc2\xb22023 22:13:20 GMT
parsedate|14 Nov , 22:13:20 GMT
translate|/
translate|/a/b.txt
translate|/a/b/
translate|/a/b/?x=1
translate|/a#frag
translate|/../../etc/passwd
translate|/a/../../b
translate|/%2e%2e/x
translate|/a/./b
translate|//a//b
translate|/a%20b
translate|/caf%C3%A9
translate|/bad%FF
translate|/a/b/ \x20
translate|/a%2Fb
translate|a/b
translate|\x20
guess|x.txt
guess|x.html
guess|x.gz
guess|x.tar.gz
guess|x.Z
guess|x.z
guess|x.TXT
guess|x.GZ
guess|x.png
guess|x
guess|x.unknownext
guess|dir.d/file

= serving files
tree
serve|simple
client|GET /a.txt HTTP/1.0\r\n\r\n
handle
recv
client|HEAD /a.txt HTTP/1.0\r\n\r\n
handle
recv
client|GET /b.html HTTP/1.0\r\n\r\n
handle
recv
client|GET /c.gz HTTP/1.0\r\n\r\n
handle
recv
client|GET /d.Z HTTP/1.0\r\n\r\n
handle
recv
client|GET /e.png HTTP/1.0\r\n\r\n
handle
recv
client|GET /data HTTP/1.0\r\n\r\n
handle
recv
client|GET /up.TXT HTTP/1.0\r\n\r\n
handle
recv
client|GET /Odd%20%26%20name%25.txt HTTP/1.0\r\n\r\n
handle
recv
client|GET /%C3%A9.txt HTTP/1.0\r\n\r\n
handle
recv
client|GET /missing HTTP/1.0\r\n\r\n
handle
recv
client|GET /a.txt/ HTTP/1.0\r\n\r\n
handle
recv
client|GET /a.txt?x=1#y HTTP/1.0\r\n\r\n
handle
recv
client|GET /../a.txt HTTP/1.0\r\n\r\n
handle
recv
client|POST /a.txt HTTP/1.0\r\n\r\n
handle
recv
close

= directories
serve|simple
client|GET / HTTP/1.0\r\n\r\n
handle
recv
client|GET /sub HTTP/1.0\r\n\r\n
handle
recv
client|GET /sub/ HTTP/1.0\r\n\r\n
handle
recv
client|GET /dir2 HTTP/1.0\r\n\r\n
handle
recv
client|GET /dir2?x=1 HTTP/1.0\r\n\r\n
handle
recv
client|GET /dir2/ HTTP/1.0\r\n\r\n
handle
recv
client|HEAD /dir2/ HTTP/1.0\r\n\r\n
handle
recv
client|GET /dir2/?q=%3C HTTP/1.0\r\n\r\n
handle
recv
client|GET /dir2/Inner/ HTTP/1.0\r\n\r\n
handle
recv
client|GET /dir2/%3Cb%3E/ HTTP/1.0\r\n\r\n
handle
recv
close

= directories with links (Unix)
serve|simple
client|GET /links/ HTTP/1.0\r\n\r\n
handle
recv
client|GET /links/to-a HTTP/1.0\r\n\r\n
handle
recv
client|GET /links/to-sub HTTP/1.0\r\n\r\n
handle
recv
close

= If-Modified-Since
serve|simple
client|GET /a.txt HTTP/1.0\r\nIf-Modified-Since: Tue, 14 Nov 2023 22:13:20 GMT\r\n\r\n
handle
recv
client|GET /a.txt HTTP/1.0\r\nIf-Modified-Since: Tue, 14 Nov 2023 22:13:19 GMT\r\n\r\n
handle
recv
client|GET /a.txt HTTP/1.0\r\nIf-Modified-Since: Wed, 15 Nov 2023 00:00:00 GMT\r\n\r\n
handle
recv
client|GET /a.txt HTTP/1.0\r\nIf-Modified-Since: Tue, 14 Nov 2023 22:13:20 -0000\r\n\r\n
handle
recv
client|GET /a.txt HTTP/1.0\r\nIf-Modified-Since: Tue, 14 Nov 2023 22:13:20 +0000\r\n\r\n
handle
recv
client|GET /a.txt HTTP/1.0\r\nIf-Modified-Since: Wed, 15 Nov 2023 22:13:20 +0200\r\n\r\n
handle
recv
client|GET /a.txt HTTP/1.0\r\nIf-Modified-Since: Tue, 14 Nov 2023 22:13:20\r\n\r\n
handle
recv
client|GET /a.txt HTTP/1.0\r\nIf-Modified-Since: Tue, 14 Nov 2023 22:13:20 GMT\r\nIf-None-Match: x\r\n\r\n
handle
recv
client|GET /a.txt HTTP/1.0\r\nIf-Modified-Since: garbage\r\n\r\n
handle
recv
client|GET /a.txt HTTP/1.0\r\nIf-Modified-Since: 31 Feb 2023 22:13:20 GMT\r\n\r\n
handle
recv
client|GET /a.txt HTTP/1.0\r\nIf-Modified-Since: 14 Nov 99999999999999999999 22:13:20 GMT\r\n\r\n
handle
recv
client|GET /a.txt HTTP/1.0\r\nIf-Modified-Since: 14 Nov 23 22:13:20 GMT\r\n\r\n
handle
recv
client|GET / HTTP/1.0\r\nIf-Modified-Since: Wed, 15 Nov 2025 00:00:00 GMT\r\n\r\n
handle
recv
close

= paths of CGI scripts
collapse|/
collapse|
collapse|/a
collapse|/a/b
collapse|//a//b/
collapse|/a/./b/.
collapse|/a/../b
collapse|/a/b/..
collapse|/a/..
collapse|/..
collapse|/a/../../b
collapse|../x
collapse|/a/%2e%2e/b
collapse|/a%2fb/c
collapse|/a?b/../c
collapse|/a/b?
collapse|/a/b?x?y/..
collapse|/\xe9/%c3%a9
collapse|a/b
collapse|.
collapse|/%2E
collapse|/a/b/.?q
iscgi|/cgi-bin/x
iscgi|/cgi-bin
iscgi|/cgi-bin/
iscgi|/htbin/a/b?c
iscgi|/x/cgi-bin/y
iscgi|//cgi-bin//y
iscgi|/cgi-bin/../y
iscgi|/a/../cgi-bin/y
iscgi|/cgi-bin2/y
iscgi|/CGI-BIN/y
iscgi|/%63gi-bin/y%20z
iscgi|/../cgi-bin/y
iscgi|/
iscgi|cgi-bin/y
iscgi|/index.html
ispython|a.py
ispython|a.PYW
ispython|/x.py/b
ispython|.py
ispython|a.pyc
ispython|a.py 
ispython|

= CGI: what is no script
scripts
serve|cgi
client|GET /a.txt HTTP/1.0\r\n\r\n
handle
recv
client|HEAD /a.txt HTTP/1.0\r\n\r\n
handle
recv
client|POST /a.txt HTTP/1.0\r\n\r\n
handle
recv
client|GET /cgi-bin/none.sh HTTP/1.0\r\n\r\n
handle
recv
client|POST /cgi-bin/it's%20not?x HTTP/1.0\r\n\r\n
handle
recv
client|GET /cgi-bin/inner HTTP/1.0\r\n\r\n
handle
recv
client|GET /cgi-bin/ HTTP/1.0\r\n\r\n
handle
recv
client|PUT /cgi-bin/env.sh HTTP/1.0\r\n\r\n
handle
recv
close

= CGI scripts with a fork (Unix)
serve|cgi
client|GET /cgi-bin/env.sh HTTP/1.0\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh?a+b%20c HTTP/1.0\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh?a=b+c HTTP/1.0\r\n\r\n
handle
recv
client|HEAD /cgi-bin/env.sh/more%20path/..//x?q?r HTTP/1.0\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh/%C3%A9/./y HTTP/1.0\r\nReferer: http://x/\r\nUser-Agent: me \xe9\r\nAccept: a/b\r\nCookie: k=v\r\nAccept: c/d;q=1\r\nCookie:\r\nCookie: m=n\r\nContent-Type: a/b; c=d\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh HTTP/1.0\r\nAuthorization: Basic dXNlcjpwYXNz\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh HTTP/1.0\r\nAuthorization: bAsIc  dXNlcjpwYXNz \r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh HTTP/1.0\r\nAuthorization: Basic dXNlcg==\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh HTTP/1.0\r\nAuthorization: Basic dTpwOng=\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh HTTP/1.0\r\nAuthorization: Basic w6k6eA==\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh HTTP/1.0\r\nAuthorization: Basic a\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh HTTP/1.0\r\nAuthorization: Basic \xe9\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh HTTP/1.0\r\nAuthorization: Digest abc\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh HTTP/1.0\r\nAuthorization: Basic\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh HTTP/1.0\r\nAuthorization: Basic a b\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh/%00x HTTP/1.0\r\n\r\n
handle
recv
client|POST /cgi-bin/body.sh HTTP/1.0\r\nContent-Length: 5\r\n\r\na\x00\xffbc
handle
recv
client|POST /cgi-bin/body.sh HTTP/1.0\r\nContent-Length: 100\r\n\r\nabc
handle
recv
client|POST /cgi-bin/body.sh HTTP/1.0\r\nContent-Length: 2\r\n\r\nabcdef
handle
recv
client|POST /cgi-bin/body.sh HTTP/1.0\r\nContent-Length: x\r\n\r\nabcdef
handle
recv
client|POST /cgi-bin/body.sh HTTP/1.0\r\n\r\nabcdef
handle
recv
client|POST /cgi-bin/body.sh HTTP/1.0\r\nContent-Length: 70000\r\n\r\n{A70000}
handle
recv
client|POST /cgi-bin/skip.sh HTTP/1.0\r\nContent-Length: 3\r\n\r\nabc
handle
recv
client|GET /cgi-bin/fail.sh HTTP/1.0\r\n\r\n
handle
recv
client|GET /cgi-bin/kill.sh HTTP/1.0\r\n\r\n
handle
recv
client|GET /cgi-bin/inner/x.sh/p/q HTTP/1.0\r\n\r\n
handle
recv
client|GET /htbin/y.sh?1+2 HTTP/1.0\r\n\r\n
handle
recv
client|GET /cgi-bin/plain.txt HTTP/1.0\r\n\r\n
handle
recv
client|GET /cgi-bin/hi.py HTTP/1.0\r\n\r\n
handle
recv
client|GET /cgi-bin/bad HTTP/1.0\r\n\r\n
handle
recv
close
serve|cgi|p11
client|GET /cgi-bin/skip.sh HTTP/1.1\r\n\r\n
handle
recv
close

= CGI scripts without a fork (Unix)
serve|cgi|nofork
client|GET /cgi-bin/env.sh HTTP/1.0\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh?a+b%20c HTTP/1.0\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh?a=b+c HTTP/1.0\r\n\r\n
handle
recv
client|HEAD /cgi-bin/env.sh/more%20path/..//x?q?r HTTP/1.0\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh/%C3%A9/./y HTTP/1.0\r\nReferer: http://x/\r\nUser-Agent: me \xe9\r\nAccept: a/b\r\nCookie: k=v\r\nAccept: c/d;q=1\r\nCookie:\r\nCookie: m=n\r\nContent-Type: a/b; c=d\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh HTTP/1.0\r\nAuthorization: Basic dXNlcjpwYXNz\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh HTTP/1.0\r\nAuthorization: bAsIc  dXNlcjpwYXNz \r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh HTTP/1.0\r\nAuthorization: Basic dXNlcg==\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh HTTP/1.0\r\nAuthorization: Basic dTpwOng=\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh HTTP/1.0\r\nAuthorization: Basic w6k6eA==\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh HTTP/1.0\r\nAuthorization: Basic a\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh HTTP/1.0\r\nAuthorization: Basic \xe9\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh HTTP/1.0\r\nAuthorization: Digest abc\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh HTTP/1.0\r\nAuthorization: Basic\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh HTTP/1.0\r\nAuthorization: Basic a b\r\n\r\n
handle
recv
client|GET /cgi-bin/env.sh/%00x HTTP/1.0\r\n\r\n
handle
recv
client|POST /cgi-bin/body.sh HTTP/1.0\r\nContent-Length: 5\r\n\r\na\x00\xffbc
handle
recv
client|POST /cgi-bin/body.sh HTTP/1.0\r\nContent-Length: 100\r\n\r\nabc
handle
recv
client|POST /cgi-bin/body.sh HTTP/1.0\r\nContent-Length: 2\r\n\r\nabcdef
handle
recv
client|POST /cgi-bin/body.sh HTTP/1.0\r\nContent-Length: x\r\n\r\nabcdef
handle
recv
client|POST /cgi-bin/body.sh HTTP/1.0\r\n\r\nabcdef
handle
recv
client|POST /cgi-bin/body.sh HTTP/1.0\r\nContent-Length: 70000\r\n\r\n{A70000}
handle
recv
client|POST /cgi-bin/skip.sh HTTP/1.0\r\nContent-Length: 3\r\n\r\nabc
handle
recv
client|GET /cgi-bin/fail.sh HTTP/1.0\r\n\r\n
handle
recv
client|GET /cgi-bin/kill.sh HTTP/1.0\r\n\r\n
handle
recv
client|GET /cgi-bin/inner/x.sh/p/q HTTP/1.0\r\n\r\n
handle
recv
client|GET /htbin/y.sh?1+2 HTTP/1.0\r\n\r\n
handle
recv
client|GET /cgi-bin/plain.txt HTTP/1.0\r\n\r\n
handle
recv
client|GET /cgi-bin/err.sh HTTP/1.0\r\n\r\n
handle
recv
client|GET /cgi-bin/hi.py?1+2 HTTP/1.0\r\n\r\n
handle
recv
client|GET /cgi-bin/hi.py?a=b HTTP/1.0\r\n\r\n
handle
recv
close

= a CGI server with threads (Unix)
serve|thread_cgi
client|POST /cgi-bin/body.sh HTTP/1.0\r\nContent-Length: 3\r\n\r\nabc
recv
client|GET /htbin/y.sh HTTP/1.0\r\n\r\n
recv
stop
close

= the arguments of the command line
options
options|--cgi
options|-b localhost 80
options|--bind ::1 -p HTTP/1.1 -d /srv 0
options|--directory=/srv --protocol HTTP/2 --cgi 9
options|-h
options|x
options|1 2
options|--nope
options|-b

= the server of the command line
main|-b 127.0.0.1 -d <tree> 0
client|GET /a.txt HTTP/1.0\r\n\r\n
recv
client|GET /none HTTP/1.0\r\n\r\n
recv
interrupt
main|--bind 127.0.0.1 -p HTTP/1.1 -d <tree> 0
client|GET /a.txt HTTP/1.1\r\nHost: x\r\n\r\n
recv
stop
close

= the server of the command line for CGI (Unix)
main|--cgi -b 127.0.0.1 -d <tree> 0
client|GET /htbin/y.sh?1+2 HTTP/1.0\r\n\r\n
recv
interrupt

'''

if __name__ == '__main__':
    os.environ['COLUMNS'] = '80'
    sys.stderr = Stderr()
    netscript.generate('HttpServer', Runner(sys.argv[1]), SCRIPT)
