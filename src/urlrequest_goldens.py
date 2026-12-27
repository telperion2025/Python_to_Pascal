#!/usr/bin/env python3
"""Generate the goldens of units/fpc/UrlRequest from real CPython 3.12.

    python3.12 src/urlrequest_goldens.py CERTDIR [-v]

Run it on Linux with CPython 3.12.13, whose data: and file: handlers are
newer than those of the last 3.12 with binaries. See netscript.py for the
scripts and CERTDIR. In the arguments of the verbs, %P is the port of the
server, and %D the path of a directory for files, as in a URL.

    env|NAME=VALUE...      sets the proxy variables, and drops the others
    file|NAME|TEXT         writes a file in %D
    pw|KIND                a new password manager: realm, default or prior
    add|REALM|URIS|USER|PASSWORD[|1]      URIS with blanks between them,
                           REALM 'None' for None, 1 for is_authenticated
    opener|TOKEN...        build_opener with these handlers, see handler()
    req|URL|METHOD|BODY|NAME:VALUE...     a new current request
    open                   the opener opens the current request
    get|URL[|BODY]         the opener opens a URL
    urlopen|URL|BODY|CONTEXT|TIMEOUT      urllib.request.urlopen

A BODY is '-' for None, b:BYTES, s:STR, f:BYTES in a BytesIO or l:A,B,...
a list of bytes."""

import io
import os
import re
import ssl
import sys
import tempfile
import urllib.error
import urllib.request as R
import warnings

import netscript

DATE = 1700000000


def body(spec):
    if spec in ('', '-'):
        return None
    kind, text = spec[:2], spec[2:]
    data = text.encode('utf-8', 'surrogateescape')
    if kind == 'b:':
        return data
    if kind == 's:':
        return text
    if kind == 'f:':
        return io.BytesIO(data)
    if kind == 'l:':
        return data.split(b',')
    raise AssertionError(spec)


class Trace(R.BaseHandler):
    """prints what the opener asks of it"""

    def __init__(self, name, order):
        self.name = name
        self.handler_order = order

    def http_request(self, req):
        print(self.name, 'request', req.full_url)
        return req

    def http_response(self, req, resp):
        print(self.name, 'response', resp.code)
        return resp

    def default_open(self, req):
        print(self.name, 'default_open', req.type)

    def http_open(self, req):
        print(self.name, 'open', req.host)

    def unknown_open(self, req):
        print(self.name, 'unknown_open', req.type)

    def http_error_404(self, req, fp, code, msg, hdrs):
        print(self.name, 'error 404', msg)

    def http_error_default(self, req, fp, code, msg, hdrs):
        print(self.name, 'error default', code, msg)


class NewRequest(R.BaseHandler):
    """replaces the request"""

    def http_request(self, req):
        new = R.Request(req.full_url + '?new')
        new.timeout = req.timeout
        return new


class Keeper(R.HTTPErrorProcessor):
    """returns every response as it is"""

    def http_response(self, req, resp):
        return resp

    https_response = http_response


class NoRedirect(R.HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


class Digest(R.HTTPDigestAuthHandler):
    def get_cnonce(self, nonce):
        return 'c' + nonce[::-1]


class ProxyDigest(R.ProxyDigestAuthHandler):
    def get_cnonce(self, nonce):
        return 'p' + nonce[::-1]


class Jar:
    def add_cookie_header(self, req):
        if not req.has_header('Cookie'):
            req.add_unredirected_header('Cookie', 'a=b')

    def extract_cookies(self, resp, req):
        print('cookies', resp.info().get_all('Set-Cookie'), req.full_url)


class Login(R.FancyURLopener):
    """answers the questions itself, and has methods of its own"""

    def __init__(self, proxies, answers):
        super().__init__(proxies)
        self.answers = answers

    def http_error_401(self, url, fp, code, msg, headers, data=None):
        return super().http_error_401(url, fp, code, msg, headers, data, True)

    def http_error_407(self, url, fp, code, msg, headers, data=None):
        return super().http_error_407(url, fp, code, msg, headers, data, True)

    def prompt_user_passwd(self, host, realm):
        print('prompt', host, realm)
        return self.answers.pop(0).split(':') if self.answers else (None, None)

    def open_my_type(self, url, data=None):
        print('open_my_type', url)
        return self.open_data(',' + url)

    def http_error_404(self, url, fp, code, msg, headers, data=None):
        print('error 404', url, msg, items(headers), fp.readline(), fp.read(3),
              fp.read())

    def http_error_500(self, url, fp, code, msg, headers, data=None):
        print('error 500', url, msg)
        return self.http_error_default(url, fp, code, msg, headers)


def undate(s):
    """without the date of today"""
    return re.sub(r"(Date(?:: |', ')).{25} GMT", r'\1<now>', s)


def items(h):
    return repr(list(h.items()))


def summary(r):
    msg = getattr(r, 'msg', '')
    if msg is r.info():
        # the msg of an HTTPResponse that urlopen() did not change
        msg = r.fp.reason
    return '%r %r %s %s' % (r.code, msg, r.geturl(), items(r.info()))


class Runner(netscript.Runner):
    def __init__(self, certdir):
        super().__init__(certdir)
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = R.pathname2url(self.tmp.name)
        self.opener = self.pw = self.req = self.resp = None
        self.urlopener = None
        self.do_env()

    def port(self):
        return self.server.port if self.server else 0

    def arg(self, s):
        return s.replace('%P', str(self.port())).replace('%D', self.dir)

    def hide(self, s):
        s = s.replace(self.dir, '<dir>')
        s = re.sub(r'\(_ssl\.c:\d+\)', '(_ssl.c)', s)
        p = self.port()
        if not p:
            return s
        return re.sub(r'(127\.0\.0\.1|localhost):%d(?!\d)' % p,
                      r'\1:<port>', s)

    def run(self, line):
        return self.hide(super().run(line))

    def error(self, e):
        r = '%s: %s' % (type(e).__name__, e)
        if isinstance(e, urllib.error.HTTPError):
            r += ' [%r %r %s %s] %r' % (
                e.code, e.reason, e.url, items(e.headers),
                'closed' if e.closed else e.read())
            e.close()
        elif isinstance(e, urllib.error.ContentTooShortError):
            with open(e.content[0], 'rb') as f:
                r += ' %r' % f.read()
        elif isinstance(e, urllib.error.URLError) and \
                isinstance(e.reason, Exception):
            r += ' [%s]' % type(e.reason).__name__
        return r

    def close(self):
        if self.resp:
            self.resp.close()
        for h in self.opener.handlers if self.opener else ():
            if isinstance(h, R.CacheFTPHandler):
                h.clear_cache()
        self.opener = self.req = self.resp = None
        if self.urlopener:
            self.urlopener.close()
            self.urlopener = None
        for c in R.ftpcache.values():
            c.close()
        R.ftpcache.clear()
        R.urlcleanup()

    def handler(self, token):
        kind, _, rest = token.partition(':')
        if kind == 'proxy':
            return R.ProxyHandler(dict(
                p.split('=', 1) for p in rest.split(' ') if p))
        if kind == 'trace':
            return Trace(rest[0], int(rest[1:]))
        if kind == 'check':
            return R.HTTPSHandler(context=self.context(kind))
        return {
            'basic': lambda: R.HTTPBasicAuthHandler(self.pw),
            'pbasic': lambda: R.ProxyBasicAuthHandler(self.pw),
            'digest': lambda: Digest(self.pw),
            'pdigest': lambda: ProxyDigest(self.pw),
            'new': NewRequest, 'keep': Keeper, 'noredirect': NoRedirect,
            'cookies': lambda: R.HTTPCookieProcessor(Jar()),
            'cacheftp': R.CacheFTPHandler,
        }[kind]()

    def context(self, name):
        if name == 'check':
            return ssl.create_default_context(
                cafile=netscript.cert_files(self.certdir)[1])
        return None

    def opened(self, r):
        if self.resp and self.resp is not r:
            self.resp.close()
        self.resp = r
        return 'None' if r is None else summary(r)

    # setting up

    def do_env(self, *settings):
        for k in list(os.environ):
            if k.lower().endswith('_proxy') or k == 'REQUEST_METHOD':
                del os.environ[k]
        for s in settings:
            k, _, v = s.partition('=')
            os.environ[k] = self.arg(v)
        return ''

    def do_file(self, name, text=''):
        path = os.path.join(self.tmp.name, name)
        with open(path, 'wb') as f:
            f.write(text.encode('utf-8', 'surrogateescape'))
        os.utime(path, (DATE, DATE))
        return ''

    def do_pw(self, kind):
        self.pw = {'realm': R.HTTPPasswordMgr,
                   'default': R.HTTPPasswordMgrWithDefaultRealm,
                   'prior': R.HTTPPasswordMgrWithPriorAuth}[kind]()
        return ''

    def do_add(self, realm, uris, user, passwd, auth=''):
        realm = None if realm == 'None' else realm
        uris = self.arg(uris).split(' ')
        if len(uris) == 1:
            uris = uris[0]
        if auth:
            self.pw.add_password(realm, uris, user, passwd,
                                 is_authenticated=True)
        else:
            self.pw.add_password(realm, uris, user, passwd)
        return ''

    def do_opener(self, *tokens):
        self.opener = R.build_opener(*(self.handler(self.arg(t))
                                       for t in tokens))
        return ''

    # passwords

    def do_find(self, realm, uri):
        return self.pw.find_user_password(
            None if realm == 'None' else realm, self.arg(uri))

    def do_reduce(self, uri, port='1'):
        return self.pw.reduce_uri(uri, port == '1')

    def do_suburi(self, base, test):
        return self.pw.is_suburi(self.pw.reduce_uri(base),
                                 self.pw.reduce_uri(test))

    def do_isauth(self, uri):
        return bool(self.pw.is_authenticated(uri))

    # requests

    def do_req(self, url='', method='', spec='-', *headers):
        hs = {}
        for h in headers:
            k, _, v = h.partition(':')
            hs[k] = v
        self.req = R.Request(self.arg(url), body(spec), hs,
                             method=method or None)
        return ''

    def do_show(self):
        r = self.req
        return '\n'.join([
            r.full_url, r.type, repr(r.host or ''), r.selector,
            repr(r.fragment or ''), r.origin_req_host, r.get_method(),
            repr(r._tunnel_host or ''), items(r.headers),
            items(r.unredirected_hdrs), repr(r.has_proxy())])

    def do_seturl(self, url):
        self.req.full_url = url
        return self.do_show()

    def do_data(self, spec):
        self.req.data = body(spec)
        return '%s %s' % (self.req.get_method(), items(self.req.headers))

    # URLopener

    def do_urlopener(self, kind, proxies='', *answers):
        proxies = dict(p.split('=', 1)
                       for p in self.arg(proxies).split(' ') if p)
        with warnings.catch_warnings(record=True) as w:
            warnings.simplefilter('always')
            if kind == 'env':
                self.urlopener = R.URLopener()
            elif kind == 'login':
                self.urlopener = Login(proxies, list(answers))
            else:
                self.urlopener = {'plain': R.URLopener,
                                  'fancy': R.FancyURLopener}[kind](proxies)
        return '' if kind == 'login' else str(w[0].message)

    def do_uheader(self, name, value):
        self.urlopener.addheader(name, value)
        return ''

    def do_uset(self, name, value):
        if name == 'tempcache':
            self.urlopener.tempcache = {}
        else:
            setattr(self.urlopener, name, int(value))
        return ''

    def do_uget(self, url, spec='-'):
        args = [] if spec == '-' else [body(spec)]
        return undate(self.opened(self.urlopener.open(self.arg(url), *args)))

    def do_uread(self):
        r = self.resp.read()
        return undate(repr(r.encode() if isinstance(r, str) else r))

    def do_uretrieve(self, url, name='', spec='-'):
        name, headers = self.urlopener.retrieve(
            self.arg(url), os.path.join(self.tmp.name, name) if name else None,
            print, body(spec))
        with open(name, 'rb') as f:
            data = f.read()
        ext = os.path.splitext(name)[1]
        return '%r %s %s' % (ext, items(headers),
                             data if len(data) < 100 else len(data))

    def do_ustate(self):
        return '%s %d' % (self.urlopener.type, len(R.ftpcache))

    def do_uclean(self):
        self.urlopener.cleanup()
        return ''

    def do_addheader(self, name, value):
        self.req.add_header(name, value)
        return repr(self.req.header_items())

    def do_unredirected(self, name, value):
        self.req.add_unredirected_header(name, value)
        return repr(self.req.header_items())

    def do_rmheader(self, name):
        self.req.remove_header(name)
        return repr(self.req.header_items())

    def do_header(self, name, *default):
        return '%r %r' % (self.req.has_header(name),
                          self.req.get_header(name, *default))

    def do_setproxy(self, host, kind):
        self.req.set_proxy(host, kind)
        return self.do_show()

    def do_requesthost(self):
        return repr(R.request_host(self.req))

    # opening

    def do_open(self):
        return self.opened(self.opener.open(self.req))

    def do_get(self, url, spec='-'):
        return self.opened(self.opener.open(self.arg(url), body(spec)))

    def do_urlopen(self, url, spec='-', context='', timeout=''):
        kw = {'timeout': float(timeout)} if timeout else {}
        return self.opened(R.urlopen(
            self.arg(url), body(spec), context=self.context(context), **kw))

    def do_read(self, n=''):
        return repr(self.resp.read(int(n)) if n else self.resp.read())

    def do_readline(self):
        return repr(self.resp.readline())

    def do_lines(self):
        return repr(self.resp.readlines())

    def do_rclose(self):
        self.resp.close()
        return repr(self.resp.closed)

    def do_retrieve(self, url, name='', spec='-'):
        path = os.path.join(self.tmp.name, name) if name else None
        got, headers = R.urlretrieve(self.arg(url), path,
                                     lambda *a: print(*a), body(spec))
        with open(got, 'rb') as f:
            data = f.read()
            return '%s %r' % (items(headers), data if len(data) < 100
                              else len(data))

    def do_cached(self):
        for h in self.opener.handlers:
            if isinstance(h, R.CacheFTPHandler):
                return len(h.cache)

    # functions

    def do_httplist(self, s=''):
        return R.parse_http_list(s)

    def do_keqv(self, *parts):
        return items(R.parse_keqv_list(list(parts)))

    def do_parseproxy(self, s):
        return R._parse_proxy(s)

    def do_proxies(self):
        return sorted(R.getproxies_environment().items())

    def do_bypass(self, *hosts):
        return [bool(R.proxy_bypass_environment(h)) for h in hosts]

    def do_mac(self, simple, exceptions, *hosts):
        settings = {'exclude_simple': bool(simple),
                    'exceptions': exceptions.split(' ')}
        return [bool(R._proxy_bypass_macosx_sysconf(h, settings))
                for h in hosts]

    def do_winreg(self, override, *hosts):
        return [bool(R._proxy_bypass_winreg_override(h, override))
                for h in hosts]

    def do_topath(self, s=''):
        return R.url2pathname(s)

    def do_tourl(self, s=''):
        return R.pathname2url(s)


SCRIPT = r'''
= a request
req|http://Example.COM:8080/a/b?q=1#frag
show
requesthost
addheader|content-TYPE|text/x
addheader|X-Two-Words|1
unredirected|x-UN|2
unredirected|X-two-words|3
header|Content-type
header|Content-Type
header|X-un
header|X-none
header|X-none|dflt
rmheader|X-two-words
data|b:abc
addheader|Content-Length|3
data|b:abc
data|b:abcd
data|-
seturl|https://user@h:1/x;p?q
setproxy|proxy:3128|http
setproxy|proxy2:3128|http
seturl|<URL:ftp://h/p%20q#>
seturl|http://a%41b/x
seturl|http:rel
seturl|/no/type
seturl|http://h
setproxy|proxy:3128|http
requesthost
req|http://h/|PUT|b:x|Host: Other.Org:80|A:1
show
requesthost
req|mailto:me@example.org
show
requesthost
req|
req|nothing
req|:x

= lists of headers
httplist
httplist|a, b , c
httplist|a, "b, c" , d
httplist|a="1\\, 2", b="x\\"y,z", c
httplist|"open, b
httplist|a,,b,
httplist|a \\, b
httplist| , 
keqv|a=1|b="2"|c="|d=x=y|a=3
keqv|a
keqv|a=
keqv|a=""

= parts of a proxy
parseproxy|file:/ftp.example.com/
parseproxy|proxy.example.com
parseproxy|proxy.example.com:3128
parseproxy|joe:password@proxy.example.com
parseproxy|joe:password@proxy.example.com:3128
parseproxy|http://proxy.example.com/
parseproxy|http://proxy.example.com:3128/
parseproxy|http://joe:password@proxy.example.com/
parseproxy|http://joe:password@proxy.example.com:3128
parseproxy|http://joe@proxy.example.com:3128/p
parseproxy|ftp://joe:pa/ss@proxy.example.com/x
parseproxy|joe@
parseproxy|http:///x

= password managers
pw|realm
add|Some Realm|http://example.com/|joe|password
add|Some Realm|http://example.com/ni|ni|ni
add|c|http://example.com/foo|foo|ni
add|c|http://example.com/bar|bar|nini
add|b|http://example.com/|first|blah
add|b|http://example.com/|second|spam
add|a|http://example.com|1|a
add|Some Realm|http://c.example.com:3128|3|c
add|Some Realm|d.example.com|4|d
add|Some Realm|e.example.com:3128|5|e
add|two|http://one.example.com http://two.example.com/x|6|f
find|Some Realm|example.com
find|Some Realm|http://example.com
find|Some Realm|http://example.com/
find|Some Realm|http://example.com/spam
find|Some Realm|http://example.com/spam/spam
find|Some Realm|http://example.com/ni
find|c|http://example.com/foo
find|c|http://example.com/foobar
find|c|http://example.com/foo/
find|c|http://example.com/bar
find|c|http://example.com/
find|b|http://example.com/
find|a|http://example.com/
find|a|http://a.example.com/
find|Some Realm|c.example.com
find|Some Realm|c.example.com:3128
find|Some Realm|d.example.com
find|Some Realm|e.example.com:3128
find|Some Realm|http://e.example.com:3128/x
find|two|http://two.example.com/x/y
find|two|http://two.example.com:80/x/y
find|two|http://two.example.com/xy
find|two|one.example.com
find|None|http://example.com/
reduce|http://h
reduce|http://h|0
reduce|https://h/x
reduce|ftp://h/x
reduce|h
reduce|h:1
reduce|h/p
reduce|http://u@h/p?q
suburi|http://h/a|http://h/a/b
suburi|http://h/a|http://h/ab
suburi|http://h/a/|http://h/a
suburi|http://h/a|http://g/a
pw|default
add|None|http://h/|any|1
add|r|http://h/x|one|2
find|r|http://h/x
find|r|http://h/
find|s|http://h/x
find|None|http://h/x
find|None|http://g/x
pw|prior
add|r|http://h/x|u|p|1
add|r|http://h/y|u|p
isauth|http://h/x/z
isauth|http://h/y
isauth|http://g/
find|None|http://h/x

= proxies of the environment
env
proxies
env|http_proxy=http://p:1|no_proxy=localhost, .example.com,x.org:88
proxies
bypass|localhost|LocalHost:9|a.example.com|example.com|badexample.com|x.org|x.org:88|sub.x.org:88|other
env|no_proxy=*
bypass|anything
env
bypass|anything

= proxies in the environment in both cases (Unix)
env|HTTP_PROXY=http://upper|http_proxy=http://lower|FTP_PROXY=http://f|Https_Proxy=http://mixed|_PROXY=x|NO_proxy=a
proxies
env|HTTP_PROXY=http://upper|http_proxy=|FTP_PROXY=
proxies
env|HTTP_PROXY=http://upper|REQUEST_METHOD=GET
proxies
env|http_proxy=http://lower|REQUEST_METHOD=GET
proxies
env

= bypassing as macOS and Windows do
mac|1|foo.bar *.local 169.254/16 10.1.2.3 192.168.1.0/24|foo.bar|x.local|169.254.3.4|169.255.0.1|10.1.2.3|10.1.2.4|192.168.1.77|192.168.2.1|simple|a.b
mac||simple 10/8 1.2/0|simple|other|10.200.1.1|9.9.9.9|10.0.0.1:80
mac||10.0.0.0/33 10.0.0.0/11|10.31.0.1|10.32.0.1|11.0.0.1|10.x
winreg|example.com;*.example.net; <local> ;192.168.*|example.com|example.com:80|www.example.com|a.example.net|host|host:80|192.168.3.4|192.169.3.4

= paths (Unix)
topath|///a/b
topath|//localhost/a%20b
topath|//localhosts/a
topath|//host/a
topath|/%C3%A9%2F+x
topath|a//b
topath|
tourl|/a b/%c?d#e
tourl|//a
tourl|/é~_.-
tourl|

= GET through urlopen
server
 head
 send HTTP/1.1 200 Fine\r\nContent-Type: text/plain\r\nX-A: 1\r\nX-A: 2\r\nContent-Length: 12\r\n\r\none\ntwo\nthree
urlopen|http://127.0.0.1:%P/a%20b?c=d#frag
read|2
readline
lines
read
rclose
read
end

= the data and headers of a request
server
 until l=1
 send HTTP/1.1 204 No Content\r\n\r\n
 accept
 until 0\r\n\r\n
 send HTTP/1.0 200 OK\r\n\r\nx
 accept
 until 0\r\n\r\n
 send HTTP/1.0 200 OK\r\n\r\ny
 accept
 until four
 send HTTP/1.0 201 OK\r\n\r\nz
 accept
 head
 send HTTP/1.0 200 OK\r\n\r\n
opener
get|http://127.0.0.1:%P/|b:a=2&l=1
read
get|http://127.0.0.1:%P/|f:from a file
read
req|http://127.0.0.1:%P/x|PUT|l:ab,cde|content-type:x/y|user-agent:me
open
read
req|http://127.0.0.1:%P/|PATCH|b:four|Content-Length:4|Connection:keep-alive|X-FOO-bar:Baz
open
read
req|http://127.0.0.1:%P|DELETE
open
end

= requests that cannot be sent
opener
get|http:///x
get|http://h/|s:text
get|gopher://h/x
req|http://127.0.0.1:1/a b
open
get|https:///x

= nobody listens (Unix)
opener
get|http://127.0.0.1:1/

= the server hangs up
server
 head
opener
get|http://127.0.0.1:%P/
end

= a timeout
server
 head
 pause 900
urlopen|http://127.0.0.1:%P/|-||0.3
end

= errors of the server
server
 head
 send HTTP/1.1 404 Not Here\r\nContent-Length: 4\r\nX: y\r\n\r\ngone
 accept
 head
 send HTTP/1.1 500 \r\n\r\nbroken
 accept
 head
 send HTTP/1.1 304 Not Modified\r\n\r\n
 accept
 head
 send HTTP/1.1 404 Not Here\r\nContent-Length: 4\r\n\r\ngone
opener
get|http://127.0.0.1:%P/x
get|http://127.0.0.1:%P/
get|http://127.0.0.1:%P/#f
opener|keep
get|http://127.0.0.1:%P/
read
end

= redirects
server
 head
 send HTTP/1.1 302 Found\r\nLocation: /next page?\xe9#there\r\nContent-Length: 3\r\n\r\nold
 accept
 head
 send HTTP/1.1 301 Moved\r\nURI: ../up\r\n\r\n
 accept
 head
 send HTTP/1.1 303 See\r\nLocation: ?a\r\nLocation: x\r\n\r\n
 accept
 head
 send HTTP/1.1 200 OK\r\n\r\n
opener
req|http://127.0.0.1:%P/first/one|||X-Mine:1|Content-Type:a/b|Host:other
unredirected|X-Not|2
open
end

= redirects that arrive
server
 until abc
 send HTTP/1.1 303 See\r\nLocation: a/b\r\n\r\n
 accept
 head
 send HTTP/1.1 307 Temp\r\nLocation: ?q\r\n\r\n
 accept
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nok
 accept
 head
 send HTTP/1.1 302 Found\r\n\r\nnowhere
opener
get|http://127.0.0.1:%P/x/y|b:abc
get|http://127.0.0.1:%P/x/y
end

= redirects that are refused
server
 until abc
 send HTTP/1.1 307 Temp\r\nLocation: /b\r\nContent-Length: 1\r\n\r\nz
 accept
 head
 send HTTP/1.1 302 Found\r\nLocation: file:///etc/passwd\r\n\r\n
 accept
 head
 send HTTP/1.1 302 Found\r\nLocation: /b\r\n\r\nstay
opener
get|http://127.0.0.1:%P/|b:abc
get|http://127.0.0.1:%P/
opener|noredirect
get|http://127.0.0.1:%P/
end

= a loop on one page
server
 head
 send HTTP/1.1 302 Found\r\nLocation: /a\r\n\r\n
 accept
 head
 send HTTP/1.1 302 Found\r\nLocation: /a\r\n\r\n
 accept
 head
 send HTTP/1.1 302 Found\r\nLocation: /a\r\n\r\n
 accept
 head
 send HTTP/1.1 302 Found\r\nLocation: /a\r\n\r\n
 accept
 head
 send HTTP/1.1 302 Again\r\nLocation: /a\r\n\r\nlast
opener
get|http://127.0.0.1:%P/a
end

= too many pages
server
 head
 send HTTP/1.1 302 Found\r\nLocation: /1\r\n\r\n
 accept
 head
 send HTTP/1.1 302 Found\r\nLocation: /2\r\n\r\n
 accept
 head
 send HTTP/1.1 302 Found\r\nLocation: /3\r\n\r\n
 accept
 head
 send HTTP/1.1 302 Found\r\nLocation: /4\r\n\r\n
 accept
 head
 send HTTP/1.1 302 Found\r\nLocation: /5\r\n\r\n
 accept
 head
 send HTTP/1.1 302 Found\r\nLocation: /6\r\n\r\n
 accept
 head
 send HTTP/1.1 302 Found\r\nLocation: /7\r\n\r\n
 accept
 head
 send HTTP/1.1 302 Found\r\nLocation: /8\r\n\r\n
 accept
 head
 send HTTP/1.1 302 Found\r\nLocation: /9\r\n\r\n
 accept
 head
 send HTTP/1.1 302 Found\r\nLocation: /10\r\n\r\n
 accept
 head
 send HTTP/1.1 302 Found\r\nLocation: /11\r\n\r\nlast
opener
get|http://127.0.0.1:%P/
end

= the order of the handlers
server
 head
 send HTTP/1.1 200 OK\r\n\r\n
 accept
 head
 send HTTP/1.1 404 No\r\n\r\n
 accept
 head
 send HTTP/1.1 418 Teapot\r\n\r\n
opener|trace:a500|trace:b10|trace:c2000|trace:d500
get|http://127.0.0.1:%P/
get|http://127.0.0.1:%P/
get|http://127.0.0.1:%P/
get|nix://x/
end

= another request and cookies
server
 head
 send HTTP/1.1 200 OK\r\nSet-Cookie: x=1\r\nSet-Cookie: y=2\r\n\r\n
 accept
 head
 send HTTP/1.1 302 OK\r\nSet-Cookie: x=1\r\nLocation: /b\r\n\r\n
 accept
 head
 send HTTP/1.1 200 OK\r\n\r\n
opener|new|cookies
get|http://127.0.0.1:%P/
opener|cookies
req|http://127.0.0.1:%P/|||Cookie:mine
open
end

= basic login
server
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: Digest realm="x", Basic realm="My Realm"\r\n\r\n
 accept
 head
 send HTTP/1.1 200 OK\r\n\r\nin
 accept
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: Basic realm=bare\r\n\r\nout
 accept
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: basic realm='single', x=y\r\n\r\n
 accept
 head
 send HTTP/1.1 401 Still\r\nWWW-Authenticate: basic realm='single'\r\n\r\nout
pw|realm
add|My Realm|http://127.0.0.1:%P/|joe|päss
add|single|127.0.0.1:%P|joe|wrong
opener|basic
get|http://127.0.0.1:%P/a
read
get|http://127.0.0.1:%P/a
get|http://127.0.0.1:%P/a
end

= basic login, other challenges
server
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: NTLM\r\n\r\n
 accept
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: Basic\r\n\r\nx
 accept
 head
 send HTTP/1.1 401 No\r\n\r\ny
 accept
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: Kerberos\r\nWWW-Authenticate: Basic realm="r"\r\n\r\n
 accept
 head
 send HTTP/1.1 200 OK\r\n\r\n
pw|default
add|None|http://127.0.0.1:%P/|u|p
opener|basic
get|http://127.0.0.1:%P/
get|http://127.0.0.1:%P/
get|http://127.0.0.1:%P/
get|http://127.0.0.1:%P/
end

= login before it is asked for
server
 head
 send HTTP/1.1 200 OK\r\n\r\n
 accept
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: Basic realm="r"\r\n\r\n
 accept
 head
 send HTTP/1.1 200 OK\r\n\r\n
 accept
 head
 send HTTP/1.1 200 OK\r\n\r\n
pw|prior
add|r|http://127.0.0.1:%P/a|u|p|1
add|r|http://127.0.0.1:%P/b|v|q
opener|basic
get|http://127.0.0.1:%P/a/x
get|http://127.0.0.1:%P/b
get|http://127.0.0.1:%P/b
end

= digest login
server
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: Digest realm="R", nonce="abc", qop="auth,auth-int", opaque="op", algorithm=MD5\r\n\r\n
 accept
 head
 send HTTP/1.1 200 OK\r\n\r\nin
 accept
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: Digest realm="R", nonce="abc", qop="auth"\r\n\r\n
 accept
 head
 send HTTP/1.1 200 OK\r\n\r\nin
 accept
 until \r\n\r\nx
 send HTTP/1.1 401 No\r\nWWW-Authenticate: Digest realm="R", nonce="def", algorithm=SHA\r\n\r\n
 accept
 until \r\n\r\nx
 send HTTP/1.1 200 OK\r\n\r\nin
pw|realm
add|R|http://127.0.0.1:%P/|joe|secret
opener|digest|basic
get|http://127.0.0.1:%P/a?b=c#d
get|http://127.0.0.1:%P/b
get|http://127.0.0.1:%P/c|b:x
end

= digest login that fails
server
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: Digest realm="R", nonce="1"\r\n\r\n
 accept
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: Digest realm="R", nonce="2"\r\n\r\n
 accept
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: Digest realm="R", nonce="3"\r\n\r\n
 accept
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: Digest realm="R", nonce="4"\r\n\r\n
 accept
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: Digest realm="R", nonce="5"\r\n\r\n
 accept
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: Digest realm="R", nonce="6"\r\n\r\n
 accept
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: Digest realm="R", nonce="7"\r\n\r\nend
pw|realm
add|R|http://127.0.0.1:%P/|joe|secret
opener|digest
get|http://127.0.0.1:%P/
end

= digest login, other challenges
server
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: Digest realm="R", nonce="1", algorithm="MD5-sess"\r\n\r\n
 accept
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: Digest realm="R", nonce="1", qop="auth-int"\r\n\r\n
 accept
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: Digest realm="Other", nonce="1"\r\n\r\n
 accept
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: Digest nonce="1"\r\n\r\n
 accept
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: Bearer x\r\n\r\n
 accept
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: Digest\r\n\r\n
 accept
 head
 send HTTP/1.1 401 No\r\nWWW-Authenticate: Basic realm="R"\r\n\r\n
pw|realm
add|R|http://127.0.0.1:%P/|joe|secret
opener|digest
get|http://127.0.0.1:%P/
get|http://127.0.0.1:%P/
get|http://127.0.0.1:%P/
get|http://127.0.0.1:%P/
get|http://127.0.0.1:%P/
get|http://127.0.0.1:%P/
get|http://127.0.0.1:%P/
end

= a proxy
server
 head
 send HTTP/1.1 200 OK\r\n\r\nproxied
 accept
 head
 send HTTP/1.1 200 OK\r\n\r\nftp by http
opener|proxy:http=http://joe:pass%20word@127.0.0.1:%P/ ftp=http://127.0.0.1:%P
get|http://www.example.com:80/x?y#z
read
get|ftp://ftp.example.com/x
read
end

= a proxy of the environment
server
 head
 send HTTP/1.1 200 OK\r\n\r\nproxied
 accept
 head
 send HTTP/1.1 200 OK\r\n\r\ndirect
env|http_proxy=127.0.0.1:%P|no_proxy=127.0.0.1
opener
get|http://www.example.com/x
read
get|http://127.0.0.1:%P/x
read
env
end

= logins at a proxy
server
 head
 send HTTP/1.1 407 Proxy\r\nProxy-Authenticate: Basic realm="P"\r\n\r\n
 accept
 head
 send HTTP/1.1 200 OK\r\n\r\nin
 accept
 head
 send HTTP/1.1 407 Proxy\r\nProxy-Authenticate: Digest realm="P", nonce="n", qop="auth"\r\n\r\n
 accept
 head
 send HTTP/1.1 200 OK\r\n\r\nin
pw|default
add|None|127.0.0.1:%P http://www.example.com/|joe|secret
opener|proxy:http=127.0.0.1:%P|pbasic
get|http://www.example.com/x
opener|proxy:http=127.0.0.1:%P|pdigest
get|http://www.example.com/x
end

= https
tlsserver
 head
 send HTTP/1.1 302 Found\r\nLocation: /in\r\n\r\n
 accept
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 6\r\n\r\nsecret
urlopen|https://localhost:%P/|-|check
read
end

= https and an unknown certificate
tlsserver
 eof
opener
get|https://localhost:%P/
end

= https through a proxy
server
 head
 send HTTP/1.1 200 OK\r\n\r\n
 tls
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 6\r\n\r\ninside
opener|proxy:https=http://u:p@127.0.0.1:%P|check
get|https://localhost/x
read
end

= https through a proxy that refuses
server
 head
 send HTTP/1.1 403 No\r\n\r\n
opener|proxy:https=http://127.0.0.1:%P
get|https://localhost/x
end

= data URLs
opener
get|data:,Hello%2C%20World!
read
get|data:text/plain;charset=UTF-8;base64,SGVs%62G8=
read|3
read
get|data:;base64,
read
get|data:image/x;a=b,%FF%00#frag
read
get|data:nothing
get|data:a%0Ab,x
get|data:a\nb,x
get|data:;base64,x
get|DATA:,x

= files
file|a.txt|line 1\nline 2\n
file|b.html|<p>
file|c d.zzz|
opener
get|file:%D/a.txt
readline
read
rclose
get|file://localhost%D/b.html
read
get|file:%D/c%20d.zzz
read
get|file://127.0.0.1%D/a.txt
get|file://127.0.0.1:80%D/a.txt
get|file://192.0.2.1%D/a.txt

= a file that is not there (Unix)
opener
get|file:%D/none
get|file:/

= ftp
server
 send 220 hi\r\n
 line
 send 331 pass\r\n
 line
 send 230 in\r\n
 line
 send 250 cwd\r\n
 line
 send 200 type\r\n
 listen
 line
 send 227 pasv (%P)\r\n
 line
 send 150 open (5 bytes)\r\n
 daccept
 dsend hello
 dclose
 send 226 done\r\n
opener
get|ftp://me:se%20cret@127.0.0.1:%P/dir/sub%2Fx/a%20b.txt
read
rclose
end

= ftp, a directory
server
 send 220 hi\r\n
 line
 send 331 pass\r\n
 line
 send 230 in\r\n
 line
 send 250 cwd\r\n
 line
 send 200 type\r\n
 listen
 line
 send 227 pasv (%P)\r\n
 line
 send 550 no file\r\n
 line
 send 200 type\r\n
 line
 send 257 "/here"\r\n
 line
 send 250 cwd\r\n
 line
 send 250 back\r\n
 listen
 line
 send 227 pasv (%P)\r\n
 line
 send 150 open\r\n
 daccept
 dsend a\r\nb\r\n
 dclose
 send 226 done\r\n
opener
get|ftp://127.0.0.1:%P/sub
lines
rclose
end

= ftp, a listing and its type
server
 send 220 hi\r\n
 line
 send 230 in\r\n
 line
 send 250 cwd\r\n
 line
 send 200 type\r\n
 line
 send 200 type\r\n
 listen
 line
 send 227 pasv (%P)\r\n
 line
 send 150 open\r\n
 daccept
 dsend a\r\nb\r\n
 dclose
 send 226 done\r\n
opener
get|ftp://127.0.0.1:%P/;type=d
read
rclose
end

= ftp that fails
server
 send 220 hi\r\n
 line
 send 530 go away\r\n
 accept
 send 220 hi\r\n
 line
 send 230 in\r\n
 line
 send 250 cwd\r\n
 line
 send 200 type\r\n
 listen
 line
 send 227 pasv (%P)\r\n
 line
 send 553 name\r\n
 accept
 send 220 hi\r\n
 line
 send 230 in\r\n
 line
 send 250 cwd\r\n
 line
 send 200 type\r\n
 listen
 line
 send 227 pasv (%P)\r\n
 line
 send 550 no file\r\n
 line
 send 200 type\r\n
 line
 send 257 "/"\r\n
 line
 send 550 no dir\r\n
 line
 send 250 back\r\n
opener
get|ftp://127.0.0.1:%P/a/b
get|ftp://127.0.0.1:%P/a/b;type=a
get|ftp://127.0.0.1:%P/a/b;type=x;y
get|ftp:///x
end

= ftp with a cache
server
 send 220 hi\r\n
 line
 send 230 in\r\n
 line
 send 250 cwd\r\n
 line
 send 200 type\r\n
 listen
 line
 send 227 pasv (%P)\r\n
 line
 send 150 open (1 bytes)\r\n
 daccept
 dsend 1
 dclose
 send 226 done\r\n
 line
 send 200 type\r\n
 listen
 line
 send 227 pasv (%P)\r\n
 line
 send 150 open (1 bytes)\r\n
 daccept
 dsend 2
 dclose
 send 226 done\r\n
opener|cacheftp
get|ftp://127.0.0.1:%P/d/one
read
rclose
cached
get|ftp://127.0.0.1:%P/d/two
read
rclose
cached
end

= urlretrieve of a local file (Unix)
file|r.txt|contents
retrieve|file:%D/r.txt

= urlretrieve
file|r.txt|contents
retrieve|file:%D/r.txt|copy.txt
retrieve|data:,abc
server
 head
 rep 1 HTTP/1.1 200 OK\r\nContent-Length: 20000\r\n\r\n
 rep 2000 0123456789
 accept
 head
 send HTTP/1.1 200 OK\r\n\r\nno length
 accept
 until xy
 send HTTP/1.1 200 OK\r\nContent-Length: 5\r\n\r\nx
retrieve|http://127.0.0.1:%P/
retrieve|http://127.0.0.1:%P/|n.txt
retrieve|http://127.0.0.1:%P/|n.txt|b:xy
end

= audit events
server
 head
 send HTTP/1.0 200 OK\r\n\r\nx
 accept
 until xy
 send HTTP/1.0 200 OK\r\n\r\ny
opener
audit|urllib.
get|http://127.0.0.1:%P/a#b
req|http://127.0.0.1:%P/x|PUT|b:xy|content-type:x/y|user-agent:it's
open
get|data:,abc
get|data:,abc|l:ab,cde
veto|urllib.Request
get|http://127.0.0.1:1/
audited
end

= URLopener: http
server
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 2\r\nX: y\r\n\r\nabcd
 accept
 until a=2
 send HTTP/1.0 201 Made\r\n\r\nz
 accept
 head
 send HTTP/1.0 404 Not here\r\nA: b\r\n\r\ngone
 accept
 head
 send HTTP/1.0 302 There\r\nLocation: /x\r\n\r\n
 accept
 head
 send nonsense\r\n
 accept
 head
urlopener|plain
uget|http://127.0.0.1:%P/a b
uread
rclose
uheader|X-Mine|1
uheader|Accept|text/html
uget|<URL:http://us%20er:p%40ss@127.0.0.1:%P/b?q=1>|b:a=2
uread
uget|http://127.0.0.1:%P/none
uget|http://127.0.0.1:%P/moved
uget|http://127.0.0.1:%P/bad
uget|http://127.0.0.1:%P/closed
ustate
end

= URLopener: errors
urlopener|plain
uget|http:nothing
uget|http:///path
uget|http://user@/path
uget|http://é/
uget|what://h/
uget|my-type:x
uget|unknown:x
uget|local-file:x
uget|file://host/x
uget|file:%D/none|b:x
uget|ftp:nothing
uget|ftp://127.0.0.1/x|b:x
uget|data:nothing

= URLopener: no such file or host (Unix)
urlopener|plain
uget|file:%D/none
uget|none
uretrieve|file:%D/none
uget|ftp://127.0.0.1:x1/x

= URLopener: data
urlopener|plain
uget|data:,A%20b%C3%A9
uread
uget|data:text/plain;charset=latin-1,x|b:ignored
uread
uget|data:image/png;base64,w6nDqQ==
uread
uget|data:image/png;charset=x;base64,YQ==
uread
uget|data:;base64,YQ
uget|data:;a=b,c
uread
uget|data:x;hex,c
uread
uretrieve|data:,abc
uretrieve|data:,abc|n.txt

= URLopener: files
file|u.txt|contents
file|u|plain
urlopener|fancy
uget|file:%D/u.txt
uread
uget|file://localhost%D/u.txt
uread
uget|%D/u
uread
uretrieve|file:%D/u.txt
uretrieve|%D/u
uretrieve|file:%D/u.txt|copy.txt
uretrieve|file://localhost%D/u.txt

= URLopener: retrieve
server
 head
 rep 1 HTTP/1.1 200 OK\r\nContent-Length: 20000\r\n\r\n
 rep 2000 0123456789
 accept
 head
 send HTTP/1.1 200 OK\r\n\r\nno length
 accept
 until xy
 send HTTP/1.1 200 OK\r\nContent-Length: 5\r\n\r\nx
 accept
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 1\r\n\r\nx
 accept
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 1\r\n\r\ny
urlopener|plain
uretrieve|http://127.0.0.1:%P/a/b.tar.gz;x=y?q
uretrieve|http://127.0.0.1:%P/n|m.txt
uretrieve|http://127.0.0.1:%P/|m.txt|b:xy
uset|tempcache|1
uretrieve|http://127.0.0.1:%P/c
uretrieve|http://127.0.0.1:%P/c
uget|http://127.0.0.1:%P/c
uread
uclean
uretrieve|http://127.0.0.1:%P/c
end

= URLopener: proxies
server
 head
 send HTTP/1.0 200 OK\r\n\r\n1
 accept
 head
 send HTTP/1.0 200 OK\r\n\r\n2
 accept
 head
 send HTTP/1.0 200 OK\r\n\r\n3
urlopener|plain|http=http://us:p%25w@127.0.0.1:%P/ ftp=http://127.0.0.1:%P what=no://x file=file://h data=data:x https=ftp://h x=nothing y=http:h
uget|http://a.example/path
uread
uget|http://me:secret@a.example:81/path
uread
uget|ftp://a.example/file
uread
uget|what://x
uget|file:/x
uget|data:,x
uget|https://h/
uget|x:y
uget|y:z
end

= URLopener: proxies of the environment
server
 head
 send HTTP/1.0 200 OK\r\n\r\n1
 accept
 head
 send HTTP/1.0 200 OK\r\n\r\n2
env|http_proxy=http://127.0.0.1:%P|no_proxy=localhost
urlopener|env
uget|http://a.example/path
uget|http://localhost:%P/direct
end
env

= URLopener: ftp
server
 send 220 hi\r\n
 line
 send 331 pass\r\n
 line
 send 230 in\r\n
 line
 send 250 cwd\r\n
 line
 send 200 type\r\n
 listen
 line
 send 227 pasv (%P)\r\n
 line
 send 150 open (5 bytes)\r\n
 daccept
 dsend hello
 dclose
 send 226 done\r\n
 line
 send 200 type\r\n
 listen
 line
 send 227 pasv (%P)\r\n
 line
 send 150 open\r\n
 daccept
 dsend 2
 dclose
 send 226 done\r\n
urlopener|plain
uget|ftp://me:se%20cret@127.0.0.1:%P//dir/a%20b.txt
uread
rclose
uget|ftp://me:se%20cret@127.0.0.1:%P//dir/two;type=a
uread
rclose
ustate
end

= URLopener: ftp that fails
server
 send 220 hi\r\n
 line
 send 530 no\r\n
urlopener|plain
uget|ftp://127.0.0.1:%P/x
ustate
end

= FancyURLopener: errors and redirects
server
 head
 send HTTP/1.1 404 Not here\r\nContent-Length: 4\r\n\r\ngone
 accept
 head
 send HTTP/1.1 301 There\r\nLocation: /x\r\n\r\n
 accept
 head
 send HTTP/1.1 302 There\r\nURI: y?z\r\n\r\n
 accept
 head
 send HTTP/1.1 307 There\r\nLocation: last\r\n\r\n
 accept
 head
 send HTTP/1.1 200 OK\r\n\r\nend
 accept
 until xy
 send HTTP/1.1 303 There\r\nLocation: /seen\r\n\r\n
 accept
 head
 send HTTP/1.1 200 OK\r\n\r\nseen
 accept
 until xy
 send HTTP/1.1 307 There\r\nLocation: /seen\r\n\r\n
 accept
 head
 send HTTP/1.1 308 There\r\nLocation: file:///etc/passwd\r\n\r\n
 accept
 head
 send HTTP/1.1 302 Nowhere\r\n\r\n
 accept
 head
 send HTTP/1.1 401 Who\r\n\r\n
 accept
 head
 send HTTP/1.1 401 Who\r\nWWW-Authenticate: Digest realm="r"\r\n\r\n
 accept
 head
 send HTTP/1.1 401 Who\r\nWWW-Authenticate: Basic realm="r"\r\n\r\n
 accept
 head
 send HTTP/1.1 407 Who\r\nProxy-Authenticate: Basic\r\n\r\n
urlopener|fancy
uget|http://127.0.0.1:%P/none
uread
readline
uget|http://127.0.0.1:%P/a/b
uread
uget|http://127.0.0.1:%P/post|b:xy
uread
uget|http://127.0.0.1:%P/post|b:xy
uget|http://127.0.0.1:%P/evil
uget|http://127.0.0.1:%P/no
uget|http://127.0.0.1:%P/401
uget|http://127.0.0.1:%P/401
uget|http://127.0.0.1:%P/401
uget|http://127.0.0.1:%P/407
end

= FancyURLopener: too many redirects
server
 head
 send HTTP/1.1 302 There\r\nLocation: /1\r\n\r\n
 accept
 head
 send HTTP/1.1 302 There\r\nLocation: /2\r\n\r\n
 accept
 head
 send HTTP/1.1 302 There\r\nLocation: /3\r\n\r\n
 accept
 head
 send HTTP/1.1 302 There\r\nLocation: /4\r\n\r\n
 accept
 head
 send HTTP/1.1 302 There\r\nLocation: /5\r\n\r\n
urlopener|fancy
uset|maxtries|3
uget|http://127.0.0.1:%P/0
urlopener|login
uset|maxtries|2
uget|http://127.0.0.1:%P/0
end

= FancyURLopener: logins
server
 head
 send HTTP/1.1 401 Who\r\nWWW-Authenticate: Basic realm="My r"\r\n\r\n
 accept
 head
 send HTTP/1.1 200 OK\r\n\r\nin
 accept
 until xy
 send HTTP/1.1 401 Who\r\nWWW-Authenticate: basic realm="My r"\r\n\r\n
 accept
 until xy
 send HTTP/1.1 401 Who\r\nWWW-Authenticate: Basic realm="My r"\r\n\r\n
 accept
 until xy
 send HTTP/1.1 401 Who\r\nWWW-Authenticate: Basic realm="My r"\r\n\r\n
 accept
 head
 send HTTP/1.1 404 No\r\nA: b\r\n\r\nline\r\nabcdef
urlopener|login||us er:p/w|second:
uget|http://127.0.0.1:%P/a
uread
uget|http://127.0.0.1:%P/b|b:xy
uget|http://127.0.0.1:%P/c
uget|my-type:x
uread
end

= FancyURLopener: logins of a proxy
server
 head
 send HTTP/1.1 407 Who\r\nProxy-Authenticate: Basic realm="P"\r\n\r\n
 accept
 head
 send HTTP/1.1 407 Who\r\nProxy-Authenticate: Basic realm="P"\r\n\r\n
 accept
 head
 send HTTP/1.1 200 OK\r\n\r\nin
 accept
 until xy
 send HTTP/1.1 407 Who\r\nProxy-Authenticate: Basic realm="Q"\r\n\r\n
urlopener|login|http=http://127.0.0.1:%P/|a:b|c:d
uget|http://a.example/a
uread
uget|http://a.example/b|b:xy
end
'''

if __name__ == '__main__':
    netscript.generate('UrlRequest', Runner(sys.argv[1]), SCRIPT)
