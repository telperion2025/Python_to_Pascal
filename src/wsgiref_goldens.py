"""Goldens of units/fpc/Wsgiref from CPython 3.12.

    LIB=.../lib/python3.12 python3.12 src/wsgiref_goldens.py [-v]

The steps are those of netscript, "verb|argument|...", with the answer of
real CPython. The applications are named, the same in Python here and in
test_Wsgiref: NAME or NAME:ARGUMENT (see APPS). handle runs one through a
SimpleHandler over in-memory streams, serve and req through a WSGIServer
on a real socket, cgi through CGIHandler in a child process (this
program run with --cgi; test_Wsgiref --cgi in Pascal).

What varies from run to run is hidden in both programs: the Date header
is Date: <date>, the Server header of simple_server <software>, a log
line's date [<date>], and a traceback its last line. The sections marked
(Unix) are where Windows differs: read_environ of Windows keeps the
variables as they are."""

import io
import os
import re
import socket
import sys
import threading

import netscript

wsgiref = netscript.module('wsgiref')
from wsgiref import handlers, headers, simple_server, util, validate  # noqa
import warnings  # noqa: E402

VARIES = ('SERVER_NAME', 'SERVER_PORT', 'HTTP_HOST')


# ---- the applications ----

class Closer:
    """a result with close()"""

    def __init__(self, environ, items):
        self.environ = environ
        self.items = items

    def __iter__(self):
        return iter(self.items)

    def close(self):
        self.environ['wsgi.errors'].write('closed\n')


def show(environ, keys=None):
    out = []
    for k in sorted(environ) if keys is None else keys:
        if k not in environ:
            out.append('%s = <missing>' % k)
        elif k in ('wsgi.input', 'wsgi.errors'):
            out.append('%s = <stream>' % k)
        elif k in VARIES:
            out.append('%s = <varies>' % k)
        else:
            out.append('%s = %r' % (k, environ[k]))
    return '\n'.join(out) + '\n'


def app(spec):
    name, _, arg = spec.partition(':')
    text = [('Content-Type', 'text/plain')]

    def hello(environ, start_response):
        start_response('200 OK', text[:])
        return [b'hello']

    def two(environ, start_response):
        start_response('200 OK', text[:])
        return [b'a', b'bc']

    def empty(environ, start_response):
        start_response('204 No Content', [])
        return []

    def write(environ, start_response):
        w = start_response('200 OK', text[:])
        w(b'written ')
        w(b'twice ')
        return [b'and returned']

    def raise_before(environ, start_response):
        raise ValueError('boom')

    def raise_after(environ, start_response):
        w = start_response('200 OK', text[:])
        w(b'partial')
        raise ValueError('late')

    def excinfo(environ, start_response):
        start_response('200 OK', text[:])
        try:
            raise KeyError('k')
        except KeyError:
            start_response('500 Oops', text[:], sys.exc_info())
        return [b'replaced']

    def excinfo_sent(environ, start_response):
        w = start_response('200 OK', text[:])
        w(b'sent')
        try:
            raise KeyError('again')
        except KeyError:
            start_response('500 Oops', text[:], sys.exc_info())
        return [b'never']

    def double(environ, start_response):
        start_response('200 OK', text[:])
        start_response('200 OK', text[:])
        return []

    def status(environ, start_response):
        start_response(arg, text[:])
        return [b'x']

    def header(environ, start_response):
        n, _, v = arg.partition('=')
        start_response('200 OK', text + [(n, v)])
        return [b'h']

    def length(environ, start_response):
        start_response('200 OK', text + [('Content-Length', '10')])
        return []

    def filewrap(environ, start_response):
        start_response('200 OK', text[:])
        return environ['wsgi.file_wrapper'](io.BytesIO(b'file data'), 4)

    def echo(environ, start_response):
        n = int(environ.get('CONTENT_LENGTH') or 0)
        body = environ['wsgi.input'].read(n)
        start_response('200 OK', text[:])
        return [b'got ' + body]

    def lines(environ, start_response):
        inp = environ['wsgi.input']
        got = [inp.readline(), inp.readline()]
        start_response('200 OK', text[:])
        return [repr(got).encode()]

    def environ_(environ, start_response):
        start_response('200 OK', text[:])
        keys = arg.split(',') if arg else None
        return [show(environ, keys).encode('utf-8')]

    def closer(environ, start_response):
        start_response('200 OK', text[:])
        return Closer(environ, [b'one', b'two'])

    def errors(environ, start_response):
        environ['wsgi.errors'].write('to errors\n')
        start_response('200 OK', text[:])
        return [b'e']

    def uri(environ, start_response):
        start_response('200 OK', text[:])
        return [(util.request_uri(environ) + ' ' +
                 util.application_uri(environ)).encode('utf-8')]

    def method(environ, start_response):
        start_response('200 OK', text[:])
        return [environ['REQUEST_METHOD'].encode()]

    return {'hello': hello, 'two': two, 'empty': empty, 'write': write,
            'raise_before': raise_before, 'raise_after': raise_after,
            'excinfo': excinfo, 'excinfo_sent': excinfo_sent,
            'double': double, 'status': status, 'header': header,
            'length': length, 'filewrap': filewrap, 'echo': echo,
            'lines': lines, 'environ': environ_, 'closer': closer,
            'errors': errors, 'uri': uri, 'method': method}[name]


def tidy(text):
    text = re.sub(r'Traceback \(most recent call last\):\n(?:  .*\n)*', '',
                  text)
    text = re.sub(r'Date: [^\r\n]*', 'Date: <date>', text)
    text = re.sub(r'Server: WSGIServer/0\.2 [^\r\n]*', 'Server: <software>',
                  text)
    return re.sub(r'\[\d\d/\w\w\w/\d{4} \d\d:\d\d:\d\d\]', '[<date>]', text)


def btidy(b):
    return tidy(b.decode('latin-1')).encode('latin-1')


def fields(text):
    """K=V;K=V"""
    res = {}
    for item in text.split(';') if text else []:
        k, _, v = item.partition('=')
        res[k] = v
    return res


class Capture(simple_server.WSGIRequestHandler):
    log = []

    def get_stderr(self):
        return Errors

    def log_message(self, format, *args):
        Capture.log.append(tidy('%s - - [%s] %s\n' % (
            self.address_string(), self.log_date_time_string(),
            format % args)))


class ErrorsStream(io.StringIO):
    pass


Errors = ErrorsStream()


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__(None)
        self.env = {}
        self.h = None
        self.server = None
        self.wsgi = None

    # -- util --

    def do_env(self, *items):
        self.env = {}
        return self.do_set(*items)

    def do_set(self, *items):
        for item in items:
            k, _, v = item.partition('=')
            self.env[k] = v
        return ''

    def do_unset(self, k):
        del self.env[k]
        return ''

    def do_show(self):
        return show(self.env)

    def do_scheme(self):
        return util.guess_scheme(self.env)

    def do_appuri(self):
        return util.application_uri(self.env)

    def do_requri(self, query='1'):
        return util.request_uri(self.env, query == '1')

    def do_shift(self):
        name = util.shift_path_info(self.env)
        return '%r %r %r' % (name, self.env.get('SCRIPT_NAME'),
                             self.env.get('PATH_INFO'))

    def do_testing(self):
        util.setup_testing_defaults(self.env)
        return show(self.env)

    def do_hop(self, name):
        return util.is_hop_by_hop(name)

    def do_filewrapper(self, data, blksize):
        return list(util.FileWrapper(io.BytesIO(data.encode('latin-1')),
                                     int(blksize)))

    def do_date(self, t):
        return handlers.format_date_time(float(t))

    def do_readenv(self, k, v):
        os.environ[k] = v
        try:
            return repr(handlers.read_environ()[k])
        finally:
            del os.environ[k]

    def do_demo(self):
        res = []
        simple_server.demo_app(self.env, lambda s, h: res.append((s, h)))
        return '%r %s' % (res, simple_server.demo_app(
            self.env, lambda s, h: None)[0].decode())

    # -- headers --

    def do_hdrs(self, *nv):
        self.h = headers.Headers(list(zip(nv[::2], nv[1::2])))
        return ''

    def do_hset(self, n, v):
        self.h[n] = v
        return ''

    def do_hdel(self, n):
        del self.h[n]
        return ''

    def do_hget(self, n):
        return repr(self.h[n])

    def do_hall(self, n):
        return self.h.get_all(n)

    def do_hin(self, n):
        return n in self.h

    def do_hkeys(self):
        return self.h.keys()

    def do_hvalues(self):
        return self.h.values()

    def do_hitems(self):
        return self.h.items()

    def do_hrepr(self):
        return repr(self.h)

    def do_hstr(self):
        return repr(str(self.h))

    def do_hbytes(self):
        return bytes(self.h)

    def do_hlen(self):
        return len(self.h)

    def do_hsetdefault(self, n, v):
        return repr(self.h.setdefault(n, v))

    def do_hadd(self, n, v, *params):
        kw = {}
        for p in params:
            k, eq, pv = p.partition('=')
            kw[k] = pv if eq else None
        self.h.add_header(n, None if v == '@none' else v, **kw)
        return ''

    # -- handlers --

    def do_handle(self, opts, spec, data=''):
        o = fields(opts)
        cls = handlers.BaseCGIHandler if 'cgi' in o else handlers.SimpleHandler
        stdin = io.BytesIO(data.encode('utf-8', 'surrogateescape'))
        stdout, stderr = io.BytesIO(), io.StringIO()
        h = cls(stdin, stdout, stderr, dict(self.env))
        h.os_environ = {}
        if 'http' in o:
            h.http_version = o['http']
        if 'software' in o:
            h.server_software = o['software']
        if 'fw0' in o:
            h.wsgi_file_wrapper = None
        if 'errstatus' in o:
            h.error_status = o['errstatus']
        if 'errbody' in o:
            h.error_body = o['errbody'].encode()
        a = app(spec)
        caught = []
        with warnings.catch_warnings(record=True) as w:
            warnings.simplefilter('always')
            if 'lint' in o:
                a = validate.validator(a)
            try:
                h.run(a)
            except Exception as e:
                caught.append(self.error(e))
            caught += ['%s: %s' % (x.category.__name__, x.message)
                       for x in w]
        res = '%r | %r' % (btidy(stdout.getvalue()), tidy(stderr.getvalue()))
        if caught:
            res += ' | ' + ' | '.join(caught)
        return res

    # -- simple_server --

    def do_serve(self, spec):
        self.wsgi = simple_server.make_server('127.0.0.1', 0, app(spec),
                                              handler_class=Capture)
        self.port = self.wsgi.server_port
        t = threading.Thread(target=self.wsgi.serve_forever,
                             kwargs={'poll_interval': 0.05})
        t.start()
        self.thread = t
        return '%s %s' % (self.wsgi.base_environ['GATEWAY_INTERFACE'],
                          self.wsgi.base_environ['SCRIPT_NAME'] == '')

    def do_req(self, raw):
        Capture.log = []
        Errors.seek(0)
        Errors.truncate()
        with socket.create_connection(('127.0.0.1', self.port)) as s:
            s.sendall(raw.encode('utf-8', 'surrogateescape'))
            data = b''
            while True:
                b = s.recv(65536)
                if not b:
                    break
                data += b
        # the log line is written before the connection closes
        return '%r | %s%s' % (btidy(data), ''.join(Capture.log),
                              tidy(Errors.getvalue()))

    def do_stop(self):
        self.wsgi.shutdown()
        self.thread.join()
        self.wsgi.server_close()
        self.wsgi = None
        return ''

    # -- CGI --

    def do_cgi(self, spec, env, data='', iis=''):
        import subprocess
        e = fields(env)
        for k in ('SystemRoot', 'PATH', 'LIB'):
            if k in os.environ:
                e[k] = os.environ[k]
        args = [sys.executable, __file__, '--cgi', spec] + ([iis] if iis
                                                           else [])
        p = subprocess.run(args, input=data.encode(), capture_output=True,
                           env=e)
        # sys.stderr of Windows writes \r\n
        return '%r | %r' % (btidy(p.stdout), tidy(
            p.stderr.decode('utf-8', 'replace').replace('\r\n', '\n')))


SCRIPTS = r'''
= util: guess_scheme, application_uri, request_uri
env|SERVER_NAME=example.com|SERVER_PORT=80|wsgi.url_scheme=http
scheme
appuri
requri
set|HTTPS=on
scheme
set|HTTPS=yes
scheme
set|HTTPS=1
scheme
set|HTTPS=off
scheme
set|SERVER_PORT=8080
appuri
set|wsgi.url_scheme=https|SERVER_PORT=443
appuri
set|SERVER_PORT=8443
appuri
set|HTTP_HOST=host.example:99
appuri
set|SCRIPT_NAME=/app root|PATH_INFO=/a b/ü;x=1,2|QUERY_STRING=q=1&r
appuri
requri
requri|0
set|SCRIPT_NAME=
requri
set|PATH_INFO=/€
requri
unset|HTTP_HOST
appuri
= util: shift_path_info
env|SCRIPT_NAME=|PATH_INFO=/a/b/c
shift
shift
shift
shift
env|SCRIPT_NAME=/x|PATH_INFO=/./y//z/
shift
shift
shift
env|SCRIPT_NAME=/x|PATH_INFO=/.
shift
env|SCRIPT_NAME=/x|PATH_INFO=/
shift
env|SCRIPT_NAME=/x/y|PATH_INFO=/../z
shift
env|PATH_INFO=
shift
env|PATH_INFO=noslash
shift
= util: setup_testing_defaults and the rest
env
testing
env|wsgi.url_scheme=https|SERVER_NAME=s|PATH_INFO=/p
testing
env|HTTPS=on
testing
hop|Connection
hop|keep-alive
hop|TE
hop|Upgrade
hop|Content-Type
hop|X-Keep-Alive
filewrapper|abcdefghij|3
filewrapper|abc|8192
filewrapper||4
date|0
date|1700000000.9
date|-1
date|951782400
date|4102444800
date|-62135596800
= read_environ
readenv|HTTP_X_TEST|plain
readenv|OTHER_VAR_X|ü
= read_environ: the bytes of the CGI variables as latin-1 (Unix)
readenv|HTTP_X_TEST|é
readenv|QUERY_STRING|a=ü
readenv|REDIRECT_HTTP_X|ü
= demo_app
env|REQUEST_METHOD=GET|PATH_INFO=/x|a=1
demo
= headers.Headers
hdrs|Content-Type|text/plain|X-Two|1|x-two|2
hlen
hget|content-type
hget|missing
hall|X-TWO
hall|none
hin|x-two
hin|nope
hkeys
hvalues
hitems
hrepr
hstr
hbytes
hset|X-Two|3
hitems
hdel|CONTENT-TYPE
hitems
hdel|absent
hsetdefault|X-Two|9
hsetdefault|New|v
hitems
hadd|Content-Disposition|attachment|filename=bud.gif
hadd|X-Flag|@none|no_cache
hadd|X-Q|v|a=x y|b=semi;colon|c=quo"te\\|d=|e
hadd|X-None|@none
hitems
hstr
hdrs
hrepr
hstr
hlen
= headers: control characters and latin-1
hdrs|Bad|a\nb
hdrs|Bad\tName|v
hdrs|Tab|a\tb
hrepr
hset|X|\x7f
hset|X|\x01
hadd|X|ok|p=\r
hset|Euro|€
hstr
hbytes
hset|Latin|é
hdel|Euro
hbytes
= handlers: SimpleHandler runs
env|SERVER_PROTOCOL=HTTP/1.0|REQUEST_METHOD=GET|SERVER_NAME=s|SERVER_PORT=80
handle||hello
handle||two
handle||empty
handle||write
handle||length
handle||filewrap
handle|fw0|filewrap
handle||closer
handle||errors
handle|software=Test/1.0|hello
handle|http=1.1|hello
handle||header:Date=Mon, 01 Jan 2024 00:00:00 GMT
handle||header:Server=Mine
handle|software=Test/1.0|header:Server=Mine
handle||environ
handle|software=Test/1.0|environ:SERVER_SOFTWARE,wsgi.run_once
set|CONTENT_LENGTH=5
handle||echo|12345678
handle||lines|one\ntwo\nthree
set|SERVER_PROTOCOL=HTTP/0.9
handle||hello
set|SERVER_PROTOCOL=http/0.9
handle||hello
set|SERVER_PROTOCOL=HTTP/1.1
set|HTTPS=on
handle||environ:wsgi.url_scheme
= handlers: errors
env|SERVER_PROTOCOL=HTTP/1.0|REQUEST_METHOD=GET|SERVER_NAME=s|SERVER_PORT=80
handle||raise_before
handle||raise_after
handle||excinfo
handle||excinfo_sent
handle||double
handle||status:20 OK
handle||status:200OK
handle||status:OK
handle||status:abc def
handle||status:200 OK
handle||header:Connection=close
handle||header:Keep-Alive=x
handle||header:X-Bad=a\nb
handle||header:X-Euro=€
handle|errstatus=503 Unavailable|raise_before
handle|errbody=custom|raise_before
unset|SERVER_PROTOCOL
handle||hello
= handlers: BaseCGIHandler
env|SERVER_PROTOCOL=HTTP/1.0|REQUEST_METHOD=GET|SERVER_NAME=s|SERVER_PORT=80
handle|cgi|hello
handle|cgi|empty
handle|cgi;software=Test/1.0|hello
handle|cgi|raise_before
handle|cgi|environ:SERVER_SOFTWARE,wsgi.multithread,wsgi.multiprocess
= validate
env|SERVER_PROTOCOL=HTTP/1.0|REQUEST_METHOD=GET|SERVER_NAME=s|SERVER_PORT=80|QUERY_STRING=|SCRIPT_NAME=|PATH_INFO=/
handle|lint|hello
handle|lint|two
handle|lint|write
handle|lint|empty
handle|lint|status:99 Low
handle|lint|status:2000 Long
handle|lint|status:200
handle|lint|status:200  Double
handle|lint|header:Status=200
handle|lint|header:X:Y=1
handle|lint|header:9Bad=1
handle|lint|header:Bad-=1
handle|lint|header:Bad_=1
handle|lint|header:X-Ctrl=a\tb
handle|lint|length
set|REQUEST_METHOD=BREW
handle|lint|hello
set|REQUEST_METHOD=GET|SCRIPT_NAME=noslash
handle|lint|hello
set|SCRIPT_NAME=/|PATH_INFO=/
handle|lint|hello
set|SCRIPT_NAME=|PATH_INFO=relative
handle|lint|hello
set|PATH_INFO=/|CONTENT_LENGTH=-1
handle|lint|hello
set|CONTENT_LENGTH=x
handle|lint|hello
set|CONTENT_LENGTH=3|HTTP_CONTENT_TYPE=t
handle|lint|echo|abc
unset|HTTP_CONTENT_TYPE
handle|lint|echo|abc
unset|QUERY_STRING
handle|lint|hello
unset|SERVER_PORT
handle|lint|hello
= simple_server over a socket
serve|environ
req|GET /path%20x/%C3%A9?a=1&b HTTP/1.0\r\nHost: h\r\nX-Multi: 1\r\nx-multi:  2 \r\nContent-Type: text/x\r\n\r\n
req|POST /p HTTP/1.0\r\nHost: h\r\nContent-Length: 3\r\n\r\nabc
req|GET / HTTP/1.1\r\nHost: h\r\nConnection: close\r\n\r\n
req|GET /\r\n\r\n
req|BAD\r\n\r\n
req|GET / HTTP/2.0\r\n\r\n
stop
serve|echo
req|POST /e HTTP/1.0\r\nContent-Length: 4\r\n\r\nbody
stop
serve|hello
req|GET / HTTP/1.0\r\n\r\n
req|HEAD / HTTP/1.0\r\n\r\n
stop
serve|raise_before
req|GET / HTTP/1.0\r\n\r\n
stop
serve|write
req|GET / HTTP/1.1\r\nHost: h\r\n\r\n
stop
serve|uri
req|GET /a%2Fb?q HTTP/1.0\r\nHost: example.org:8000\r\n\r\n
stop
= CGIHandler in a child process
cgi|hello|REQUEST_METHOD=GET;SERVER_NAME=s;SERVER_PORT=80;SERVER_PROTOCOL=HTTP/1.0
cgi|environ:PATH_INFO,SCRIPT_NAME|REQUEST_METHOD=GET;SERVER_NAME=s;SERVER_PORT=80;SERVER_PROTOCOL=HTTP/1.0;PATH_INFO=/app/x;SCRIPT_NAME=/app||iis
cgi|environ:PATH_INFO,SCRIPT_NAME|REQUEST_METHOD=GET;SERVER_NAME=s;SERVER_PORT=80;SERVER_PROTOCOL=HTTP/1.0;PATH_INFO=/other;SCRIPT_NAME=/app||iis
cgi|echo|REQUEST_METHOD=POST;SERVER_NAME=s;SERVER_PORT=80;SERVER_PROTOCOL=HTTP/1.0;CONTENT_LENGTH=5|input
cgi|raise_before|REQUEST_METHOD=GET;SERVER_NAME=s;SERVER_PORT=80;SERVER_PROTOCOL=HTTP/1.0
cgi|method|REQUEST_METHOD=GET;SERVER_NAME=s;SERVER_PORT=80;SERVER_PROTOCOL=HTTP/1.0;HTTPS=on
= CGIHandler: a variable's bytes as latin-1 (Unix)
cgi|environ:REQUEST_METHOD,PATH_INFO,SCRIPT_NAME,HTTP_X,wsgi.run_once,wsgi.multithread,wsgi.multiprocess,wsgi.url_scheme|REQUEST_METHOD=GET;SERVER_NAME=s;SERVER_PORT=80;SERVER_PROTOCOL=HTTP/1.0;PATH_INFO=/app/x;SCRIPT_NAME=/app;HTTP_X=é
'''


def cgi_main():
    spec = sys.argv[2]
    cls = handlers.IISCGIHandler if sys.argv[3:] == ['iis'] else \
        handlers.CGIHandler
    cls().run(app(spec))


if __name__ == '__main__':
    if sys.argv[1:2] == ['--cgi']:
        cgi_main()
    else:
        # the handlers' os_environ would put this process's environment
        # into every request
        handlers.BaseHandler.os_environ.clear()
        netscript.generate('Wsgiref', Runner(), SCRIPTS)
