#!/usr/bin/env python3
"""Generate the goldens of units/fpc/HttpClient from real CPython 3.12.

    LIB=.../cpython/Lib python3.12 src/httpclient_goldens.py CERTDIR [-v]

LIB is that of the 3.12 branch, whose http.client is newer than that of
most interpreters.
See netscript.py for the scripts. CERTDIR holds the public test
certificates of CPython (Lib/test/certdata). In the arguments of the
verbs, %P is the port of the server.

    conn|HOST|PORT|TIMEOUT|BLOCKSIZE   HTTPConnection; PORT '' is None
    https|HOST|PORT|CONTEXT            HTTPSConnection; CONTEXT '' is
                                       None, 'check' trusts the CA of the
                                       server, 'none' verifies nothing
    request|METHOD|URL|BODY|HEADER...  requestc sets encode_chunked
    putrequest|METHOD|URL|SKIPHOST|SKIPACCEPTENCODING
    putheader|NAME|VALUE...
    endheaders|BODY|CHUNKED, send|BODY
    getresponse                        the response becomes the current one

A BODY is '-' for None, b:BYTES, s:STR, f:BYTES in a BytesIO, t:STR in a
StringIO, or l:A,B,... a list of bytes. A NAME is s:STR or b:BYTES, and a
VALUE s:STR, b:BYTES or i:INT; a HEADER of request is NAME:VALUE with a
str name, as s:Name:value."""

import importlib
import io
import re
import ssl
import sys

import netscript

netscript.module('http')
client = importlib.import_module('http.client')


def body(spec):
    if spec == '-':
        return None
    kind, text = spec[:2], spec[2:]
    if kind == 'b:':
        return text.encode('utf-8', 'surrogateescape')
    if kind == 's:':
        return text
    if kind == 'f:':
        return io.BytesIO(text.encode('utf-8', 'surrogateescape'))
    if kind == 't:':
        return io.StringIO(text)
    if kind == 'l:':
        return [c.encode('utf-8', 'surrogateescape')
                for c in text.split(',')] if text else []
    raise AssertionError(spec)


def value(spec):
    kind, text = spec[:2], spec[2:]
    if kind == 's:':
        return text
    if kind == 'b:':
        return text.encode('utf-8', 'surrogateescape')
    if kind == 'i:':
        return int(text)
    raise AssertionError(spec)


def summary(r):
    return '%r %r %r close=%r chunked=%r length=%r' % (
        r.status, r.reason, r.version, r.will_close, r.chunked, r.length)


class Runner(netscript.Runner):
    conn = None
    resp = None

    def __init__(self, certdir):
        super().__init__(certdir)
        self.resps = []

    def port(self):
        return self.server.port if self.server else 0

    def arg(self, s):
        return s.replace('%P', str(self.port()))

    def hide(self, s):
        p = self.port()
        if not p:
            return s
        return re.sub(r'(127\.0\.0\.1|localhost|\[::1\]):%d(?!\d)' % p,
                      r'\1:<port>', s)

    def run(self, line):
        return self.hide(super().run(line))

    def error(self, e):
        r = '%s: %s' % (type(e).__name__, e)
        if isinstance(e, client.IncompleteRead):
            if len(e.partial) > 100:
                r += ' partial=<%d bytes>' % len(e.partial)
            else:
                r += ' partial=%r' % (e.partial,)
        return r

    def close(self):
        for r in self.resps:
            r.close()
        self.resps = []
        self.resp = None
        if self.conn:
            self.conn.close()
            self.conn = None

    def made(self):
        c = self.conn
        port = '<port>' if self.port() and c.port == self.port() \
            else repr(c.port)
        return '%r %s' % (c.host, port)

    def do_conn(self, host='', port='', timeout='', blocksize=''):
        kw = {}
        if timeout:
            kw['timeout'] = float(timeout)
        if blocksize:
            kw['blocksize'] = int(blocksize)
        self.conn = client.HTTPConnection(
            self.arg(host), int(self.arg(port)) if port else None, **kw)
        return self.made()

    def do_https(self, host, port='', context=''):
        ctx = None
        if context == 'check':
            ctx = ssl.create_default_context(
                cafile=netscript.cert_files(self.certdir)[1])
        elif context == 'none':
            ctx = ssl._create_unverified_context()
        self.conn = client.HTTPSConnection(
            self.arg(host), int(self.arg(port)) if port else None,
            context=ctx, timeout=netscript.WAIT)
        return self.made()

    def do_debug(self, level):
        self.conn.set_debuglevel(int(level))
        return ''

    def do_vsn(self, vsn):
        self.conn._http_vsn = int(vsn)
        self.conn._http_vsn_str = 'HTTP/%s.%s' % (vsn[0], vsn[1])
        return ''

    def do_autoopen(self, flag):
        self.conn.auto_open = int(flag)
        return ''

    def do_tunnel(self, host, port='', *headers):
        hs = {}
        for h in headers:
            k, _, v = h.partition(':')
            hs[k] = v
        self.conn.set_tunnel(self.arg(host),
                             int(self.arg(port)) if port else None, hs)
        return repr((self.conn._tunnel_host, self.conn._tunnel_port))

    def do_proxyheaders(self):
        m = self.conn.get_proxy_response_headers()
        return 'None' if m is None else repr(m.items())

    def do_connect(self):
        self.conn.connect()
        return ''

    def do_close(self):
        self.conn.close()
        return repr(self.conn.sock)

    def do_state(self):
        return self.conn._HTTPConnection__state

    def do_request(self, method, url='', spec='-', *headers, chunked=False):
        hs = {}
        for h in headers:
            k, _, v = h[2:].partition(':')
            hs[k] = value(h[:2] + v)
        self.conn.request(method, self.arg(url), body(spec), hs,
                          encode_chunked=chunked)
        return ''

    def do_requestc(self, method, url, spec='-', *headers):
        return self.do_request(method, url, spec, *headers, chunked=True)

    def do_putrequest(self, method, url, skiphost='', skipae=''):
        self.conn.putrequest(method, self.arg(url), bool(skiphost),
                             bool(skipae))
        return ''

    def do_putheader(self, name, *values):
        self.conn.putheader(value(name), *map(value, values))
        return ''

    def do_endheaders(self, spec='-', chunked=''):
        self.conn.endheaders(body(spec), encode_chunked=bool(chunked))
        return ''

    def do_send(self, spec):
        self.conn.send(body(spec))
        return ''

    def do_getresponse(self):
        self.resp = self.conn.getresponse()
        self.resps.append(self.resp)
        return summary(self.resp)

    def do_status(self):
        return summary(self.resp)

    def do_read(self, n=''):
        return repr(self.resp.read(int(n)) if n else self.resp.read())

    def do_readlen(self, n=''):
        b = self.resp.read(int(n)) if n else self.resp.read()
        return '%d %r' % (len(b), b[-20:])

    def do_read1(self, n='-1'):
        return repr(self.resp.read1(int(n)))

    def do_readinto(self, n):
        b = bytearray(int(n))
        got = self.resp.readinto(b)
        return '%d %r' % (got, bytes(b[:got]))

    def do_readinto1(self, n):
        b = bytearray(int(n))
        got = self.resp.readinto1(b)
        return '%d %r' % (got, bytes(b[:got]))

    def do_peek(self, n):
        return repr(self.resp.peek(int(n))[:int(n)])

    def do_readline(self, n='-1'):
        return repr(self.resp.readline(int(n)))

    def do_readlines(self, hint='-1'):
        return repr(self.resp.readlines(int(hint)))

    def do_lines(self):
        return repr(list(self.resp))

    def do_getheader(self, name, *default):
        return repr(self.resp.getheader(name, *default))

    def do_getheaders(self):
        return repr(self.resp.getheaders())

    def do_msg(self, op, name=''):
        m = self.resp.msg
        if op == 'get':
            return repr(m.get(name))
        if op == 'all':
            return repr(m.get_all(name))
        if op == 'in':
            return repr(name in m)
        if op == 'keys':
            return repr(m.keys())
        if op == 'len':
            return repr(len(m))
        if op == 'match':
            return repr(m.getallmatchingheaders(name))
        raise AssertionError(op)

    def do_rclose(self):
        self.resp.close()
        return '%r %r' % (self.resp.closed, self.resp.isclosed())

    def do_isclosed(self):
        return '%r %r' % (self.resp.closed, self.resp.isclosed())

    def do_flush(self):
        self.resp.flush()
        return ''

    def do_info(self):
        r = self.resp
        return '%r %r %r' % (r.getcode(), r.code, r.info() is r.headers)

    def do_geturl(self):
        return self.resp.geturl()

    def do_parse(self, raw=''):
        fp = io.BytesIO(raw.encode('utf-8', 'surrogateescape'))
        m = client.parse_headers(fp)
        return '%r %r %r' % (m.items(), m.get_unixfrom(), fp.read())


SCRIPT = r'''
= a GET
server
 head
 send HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 5\r\n\r\nhello
conn|127.0.0.1|%P
state
request|GET|/
state
getresponse
state
getheader|content-type
getheader|X-None
getheader|X-None|dflt
getheaders
msg|get|CONTENT-LENGTH
msg|all|content-length
msg|all|x-none
msg|keys
msg|len
msg|in|content-type
msg|match|content-type
info
geturl
read
isclosed
read
read|5
read1
readline
readinto|4
peek|3
readlines
lines
rclose
flush
end

= two requests on one connection
server
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 3\r\n\r\none
 head
 send HTTP/1.1 201 Created\r\nContent-Length: 3\r\n\r\ntwo
conn|127.0.0.1|%P
getresponse
request|GET|/a
getresponse
request|GET|/b
state
getresponse
read
getresponse
read
state
getresponse
end

= a request while one is unsent
server
 head
conn|127.0.0.1|%P
putrequest|GET|/
request|GET|/
state
putheader|s:X|s:1
endheaders
endheaders
putheader|s:X|s:1
end

= HTTP/1.0 without a length
server
 head
 send HTTP/1.0 200 OK\r\nServer: test\r\n\r\nall of this\r\nand more
conn|127.0.0.1|%P
request|GET|/
getresponse
state
close
read|3
read
isclosed
end

= HTTP/1.0 keep-alive
server
 head
 send HTTP/1.0 200 OK\r\nKeep-Alive: timeout=5\r\nContent-Length: 2\r\n\r\nok
 head
 send HTTP/1.0 200 OK\r\nConnection: Keep-Alive\r\nContent-Length: 2\r\n\r\nok
 head
 send HTTP/1.0 200 OK\r\nProxy-Connection: keep-alive\r\nContent-Length: 2\r\n\r\nok
 head
 send HTTP/1.0 200 OK\r\nConnection: other\r\nContent-Length: 2\r\n\r\nok
conn|127.0.0.1|%P
request|GET|/1
getresponse
read
request|GET|/2
getresponse
read
request|GET|/3
getresponse
read
request|GET|/4
getresponse
read
end

= closing in HTTP/1.1
server
 head
 send HTTP/1.1 200 OK\r\nConnection: Keep-Alive, CLOSE\r\nContent-Length: 2\r\n\r\nok
 accept
 head
 send HTTP/1.1 200 OK\r\n\r\nno length
conn|127.0.0.1|%P
request|GET|/
getresponse
close
read
request|GET|/
getresponse
read
end

= chunked
server
 head
 send HTTP/1.1 200 OK\r\nTransfer-Encoding: Chunked\r\n\r\n5;name=value\r\nhello\r\n0006\r\n world\r\n0\r\nX-Trailer: 1\r\n\r\n
conn|127.0.0.1|%P
request|GET|/
getresponse
read
isclosed
read
end

= chunked in pieces
server
 head
 send HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n4\r\nab\ncd\r\n3\r\nefg\r\n5\r\nhi\njk\r\n0\r\n\r\n
conn|127.0.0.1|%P
request|GET|/
getresponse
read|2
peek|10
read1|1
read1
readline
readinto|4
readinto1|9
readline
read|0
read1|0
readlines
read
end

= chunked lines and readinto
server
 head
 send HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n6\r\nline1\n\r\n7\r\nline2\nx\r\n0\r\n\r\n
 head
 send HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n3\r\nabc\r\n3\r\ndef\r\n0\r\n\r\n
conn|127.0.0.1|%P
request|GET|/
getresponse
lines
request|GET|/
getresponse
readinto|100
readinto|5
end

= chunk sizes
server
 head
 send HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n 0x3 \r\nabc\r\n+0X_2\r\nde\r\n1_0\r\n0123456789abcdef\r\n\x0b1\x0c\r\nz\r\n0\r\n
conn|127.0.0.1|%P
request|GET|/
getresponse
read
end

= bad chunk sizes
server
 head
 send HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n3\r\nabc\r\nzz\r\nmore
 accept
 head
 send HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n2\r\nab\r\n_1\r\nmore
 accept
 head
 send HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n\x1c1\r\nq\r\n0\r\n\r\n
conn|127.0.0.1|%P
request|GET|/
getresponse
read
isclosed
close
request|GET|/
getresponse
read|10
close
request|GET|/
getresponse
peek|1
read1
readline
end

= a negative chunk size
server
 head
 send HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n-1\r\nthe rest
conn|127.0.0.1|%P
request|GET|/
getresponse
read
end

= a chunk cut short
server
 head
 send HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n3\r\nabc\r\n9\r\nhalf
 accept
 head
 send HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n3\r\nabc\r\n9\r\nhalf
 accept
 head
 send HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n3\r\nabc\r\n9\r\nhalf
 accept
 head
 send HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n3\r\nabc
conn|127.0.0.1|%P
request|GET|/
getresponse
read
close
request|GET|/
getresponse
readinto|20
close
request|GET|/
getresponse
read1|2
read1|5
read1
read1
close
request|GET|/
getresponse
read|2
read
end

= a chunked body without its end
server
 head
 send HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n3\r\nabc\r\n
 accept
 head
 send HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n3\r\nabc\r\n0\r\nX: 1\r\n
conn|127.0.0.1|%P
request|GET|/
getresponse
read
close
request|GET|/
getresponse
read
isclosed
end

= a length cut short
server
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 10\r\n\r\nabc
 accept
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 10\r\n\r\nabc
 accept
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 10\r\n\r\nabc
conn|127.0.0.1|%P
request|GET|/
getresponse
read
isclosed
close
request|GET|/
getresponse
read|20
read|20
isclosed
close
request|GET|/
getresponse
readline|20
readline
isclosed
end

= lengths
server
 head
 send HTTP/1.1 200 OK\r\nContent-Length:  +4 \r\n\r\nabcd
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 1_0\r\n\r\n0123456789
 head
 send HTTP/1.1 200 OK\r\nContent-Length: \xa03\x85\r\n\r\nxyz
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 2\r\nContent-Length: 9\r\n\r\nab
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n
 head
 send HTTP/1.1 200 OK\r\nContent-Length: -1\r\n\r\nrest
conn|127.0.0.1|%P
request|GET|/
getresponse
read
request|GET|/
getresponse
read
request|GET|/
getresponse
read
request|GET|/
getresponse
read
request|GET|/
getresponse
isclosed
read
isclosed
request|GET|/
getresponse
read
end

= lengths that are not numbers
server
 head
 send HTTP/1.1 200 OK\r\nContent-Length: abc\r\n\r\nall
 accept
 head
 send HTTP/1.1 200 OK\r\nContent-Length: \x1c3\r\n\r\nall
 accept
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 1__0\r\n\r\nall
 accept
 head
 send HTTP/1.1 200 OK\r\nContent-Length: \r\n\r\nall
conn|127.0.0.1|%P
request|GET|/
getresponse
read
request|GET|/
getresponse
read
request|GET|/
getresponse
read
request|GET|/
getresponse
read
end

= a body larger than a read
server
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 2400000\r\n\r\n
 rep 100000 0123456789abcdefghijklmn
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 3000000\r\n\r\n
 rep 50000 0123456789abcdefghijklmn
conn|127.0.0.1|%P
request|GET|/
getresponse
readlen
request|GET|/
getresponse
readlen
end

= a large chunk
server
 head
 send HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n249f00\r\n
 rep 100000 0123456789abcdefghijklmn
 send \r\n0\r\n\r\n
conn|127.0.0.1|%P
request|GET|/
getresponse
readlen|2000000
readlen
end

= HEAD
server
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 5\r\n\r\n
 head
 send HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n
 head
 send HTTP/1.1 200 OK\r\n\r\n
conn|127.0.0.1|%P
request|HEAD|/
getresponse
read1
peek|1
readline
isclosed
readinto|4
read
isclosed
request|HEAD|/
getresponse
read
request|HEAD|/
getresponse
read
isclosed
end

= statuses without a body
server
 head
 send HTTP/1.1 204 No Content\r\nContent-Length: 5\r\n\r\n
 head
 send HTTP/1.1 304 Not Modified\r\n\r\n
 head
 send HTTP/1.1 199 Odd\r\n\r\n
 head
 send HTTP/1.1 101 Switching Protocols\r\nUpgrade: x\r\n\r\nraw
conn|127.0.0.1|%P
request|GET|/
getresponse
read
request|GET|/
getresponse
read
request|GET|/
getresponse
read
request|GET|/
getresponse
read
end

= 100 Continue
server
 head
 send HTTP/1.1 100 Continue\r\nX-A: 1\r\n\r\nHTTP/1.1 100 Continue\r\n\r\nHTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nhi
 head
 send HTTP/1.1 100 Continue\r\n\r\nHTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nhi
conn|127.0.0.1|%P
request|GET|/
getresponse
read
debug|1
request|GET|/
getresponse
read
end

= status lines
server
 head
 send HTTP/1.1  200   Fine  dandy \t\r\nContent-Length: 0\r\n\r\n
 head
 send HTTP/1.1 200\r\nContent-Length: 0\r\n\r\n
 head
 send HTTP/1.1\x0c+2_00\x1cOK\xa0\r\nContent-Length: 0\r\n\r\n
 head
 send HTTP/1.9 200 \xe9t\xe9\r\nContent-Length: 0\r\n\r\n
 head
 send HTTP/0.9 999 x\nContent-Length: 0\n\n
conn|127.0.0.1|%P
request|GET|/
getresponse
read
request|GET|/
getresponse
read
request|GET|/
getresponse
read
request|GET|/
getresponse
read
request|GET|/
getresponse
read
end

= bad status lines
server
 head
 send GARBAGE\r\n\r\n
 accept
 head
 send HTTP/1.1 abc OK\r\n\r\n
 accept
 head
 send HTTP/1.1 99 Low\r\n\r\n
 accept
 head
 send HTTP/1.1 1000 High\r\n\r\n
 accept
 head
 send HTTP/1.1 99999999999999999999 Big\r\n\r\n
 accept
 head
 send HTTP/1.1\r\n\r\n
 accept
 head
 send \r\n
 accept
 head
 send HTTP/2.0 200 OK\r\n\r\n
 accept
 head
 send HTTP/1.1 -100 OK\r\n\r\n
conn|127.0.0.1|%P
request|GET|/
getresponse
state
close
request|GET|/
getresponse
close
request|GET|/
getresponse
close
request|GET|/
getresponse
close
request|GET|/
getresponse
close
request|GET|/
getresponse
close
request|GET|/
getresponse
close
request|GET|/
getresponse
state
close
request|GET|/
getresponse
end

= no response
server
 head
conn|127.0.0.1|%P
request|GET|/
getresponse
state
close
end

= a status line too long
server
 head
 send HTTP/1.1 200\x20
 rep 65530 x
 send \r\n\r\n
conn|127.0.0.1|%P
request|GET|/
getresponse
end

= a status line of the longest kind
server
 head
 send HTTP/1.1 200\x20
 rep 65521 x
 send \r\nContent-Length: 0\r\n\r\n
conn|127.0.0.1|%P
request|GET|/
getresponse
end

= header lines
server
 head
 send HTTP/1.1 200 OK\r\nX-Fold: one\r\n  two\r\n\tthree\r\nSet-Cookie: a=1\r\nset-cookie: b=2\r\nX-Empty:\r\nX-Spaces:   lead and trail  \r\nContent-Length: 0\r\n\r\n
conn|127.0.0.1|%P
request|GET|/
getresponse
getheaders
getheader|set-cookie
getheader|x-empty
getheader|x-empty|d
getheader|X-Fold
msg|all|SET-COOKIE
msg|match|set-cookie
end

= a line that is not a header
server
 head
 send HTTP/1.1 200 OK\r\nX-A: 1\r\nnot a header\r\nContent-Length: 4\r\n\r\nbody
conn|127.0.0.1|%P
request|GET|/
getresponse
getheaders
read
end

= too many headers
server
 head
 send HTTP/1.1 200 OK\r\n
 rep 100 X-H: v\r\n
 send \r\n
 accept
 head
 send HTTP/1.1 200 OK\r\n
 rep 98 X-H: v\r\n
 send Content-Length: 0\r\n\r\n
conn|127.0.0.1|%P
request|GET|/
getresponse
close
request|GET|/
getresponse
msg|len
end

= a header line too long
server
 head
 send HTTP/1.1 200 OK\r\nX-Long:\x20
 rep 65530 y
 send \r\n\r\n
 accept
 head
 send HTTP/1.1 200 OK\r\nX-Long:\x20
 rep 65526 y
 send \r\nContent-Length: 0\r\n\r\n
conn|127.0.0.1|%P
request|GET|/
getresponse
close
request|GET|/
getresponse
end

= headers cut off
server
 head
 send HTTP/1.1 200 OK\r\nX-A: 1\r\nContent-Length: 3
conn|127.0.0.1|%P
request|GET|/
getresponse
read
end

= headers with odd line ends
server
 head
 send HTTP/1.1 200 OK\nX-A: 1\rX-B: 2\r\nX-C: 3\n\n
conn|127.0.0.1|%P
request|GET|/
getresponse
getheaders
read
end

= reading a length
server
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 24\r\n\r\nline1\nline2\nline3\nrest\n\n
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 12\r\n\r\na\nb\nc\nd\ne\nf\n
conn|127.0.0.1|%P
request|GET|/
getresponse
readline|3
readline
readlines|1
read1|2
readinto|100
isclosed
readinto|1
request|GET|/
getresponse
readlines|3
lines
isclosed
end

= chunked reads across chunks
server
 head
 send HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n3\r\nabc\r\n3\r\nd\nf\r\n2\r\ngh\r\n0\r\n\r\n
conn|127.0.0.1|%P
request|GET|/
getresponse
read|5
readline|1
readline|9
readlines|-1
isclosed
end

= the response of a closed connection
server
 head
 send HTTP/1.1 200 OK\r\nConnection: close\r\nContent-Length: 4\r\n\r\nlast
conn|127.0.0.1|%P
request|GET|/
getresponse
state
close
read|2
rclose
read
isclosed
end

= parse_headers
parse|A: 1\r\nB: 2\r\n\r\nbody
parse|A: 1\n\nbody
parse|From someone\r\nA: 1\r\n\r\n
parse|A: 1\r\nFrom someone\r\nB: 2\r\n\r\n
parse|A: 1\r\nFrom someone\r\n\r\n
parse|A: 1\r\nFrom someone\r\n continued\r\nB: 2\r\n\r\n
parse| first continuation\r\nA: 1\r\n\r\n
parse|:no name\r\nA: 1\r\n\r\n
parse|A:1\r\n\r\n
parse|A :1\r\nB: 2\r\n\r\n
parse|A: x\ry\r\n\r\n
parse|A: x\r\n\ty\r\n\r\n
parse|A: \xe9\xff\r\n\r\n
parse|\xe9: 1\r\nA: 2\r\n\r\n
parse|A: 1\r\nB: 2
parse|
parse|\r\nA: 1\r\n
parse|A: 1\r\n\n
parse|A: v\r\n \r\n\r\n
parse|A:\t\t v \t\r\n\r\n
parse|A: 1\r\n\rB: 2\r\n\r\n
parse|X-Y-Z_!#$%&'*+.^`\p~: ok\r\n\r\n
parse|A::: 1\r\n\r\n

= request bodies
server
 eof
 accept
 eof
 accept
 eof
 accept
 eof
 accept
 eof
 accept
 eof
 accept
 eof
 accept
 eof
conn|127.0.0.1|%P
request|POST|/b|b:abc
close
request|POST|/s|s:\xc3\xa9t\xc3\xa9
close
request|PUT|/none
close
request|GET|/none
close
request|GET|/empty|b:
close
request|POST|/given|b:xyz|s:Content-Length:3
close
request|POST|/zero|b:|s:content-length:0
close
request|POST|/file|f:file data
end

= chunked request bodies
server
 eof
 accept
 eof
 accept
 eof
 accept
 eof
 accept
 eof
 accept
 eof
conn|127.0.0.1|%P||4
request|POST|/t|t:text \xc3\xa9 file
close
request|POST|/l|l:a,,bc,,
close
request|POST|/e|l:
close
requestc|POST|/c|b:abc|s:Transfer-Encoding:chunked
close
requestc|POST|/d|b:abc
close
request|POST|/k|b:data|s:Transfer-Encoding:gzip
end

= a body that is not Latin-1
server
 head
conn|127.0.0.1|%P
request|POST|/|s:a\xe2\x82\xac\xe2\x82\xacb\xc3\xa9\xe2\x82\xac
state
request|POST|/
close
request|POST|/|s:\xe2\x82\xac
close
request|POST|/|t:\xe2\x82\xac
end

= request headers
server
 eof
 accept
 eof
 accept
 eof
 accept
 eof
conn|127.0.0.1|%P
request|GET|/|-|s:Host:example.org|s:Accept-Encoding:gzip|i:X-Int:42|b:X-Bytes:\xc3\xa9|s:X-Text:\xc3\xa9
close
request|GET|http://example.com:8080/path
close
request|GET|https://b\xc3\xbccher.example/
close
request|GET|
close
request|GET|/|-|s:HOST:x|s:X-A:1
end

= putheader
server
 head
conn|127.0.0.1|%P
putheader|s:X|s:1
putrequest|GET|/|1|1
putheader|s:X|s:1|b:2|i:3
putheader|b:Y|s:a\r\n b|s:c\r\n\td|s:e\n f
putheader|s:Bad Name|s:1
putheader|s: lead|s:1
putheader|s:a:b|s:1
putheader|s:a\nb|s:1
putheader|s:|s:1
putheader|s:\xc3\xa9|s:1
putheader|s:V|s:a\nb
putheader|s:V|s:a\rb
putheader|s:V|s:a\r
putheader|s:V|s:a\n
putheader|s:V|s:\xe2\x82\xac
putheader|s:V
putheader|b:\xff|b:\xff
putheader|s:V|b:\r\n
endheaders
end

= putrequest
server
 head
 accept
 head
 accept
 head
conn|127.0.0.1|%P
putrequest|GE\tT|/
state
putrequest|GET|/
close
putrequest|GET|/a b
close
putrequest|GET|/\x7f
close
putrequest|GET|/caf\xc3\xa9
close
putrequest|G\xc3\x89T|/
close
putrequest|GET|http://[fe80::1%eth0]:8080/x
endheaders
close
putrequest|GET|http://[fe80::1%eth0]/x
endheaders
close
putrequest|GET|http://fe80::1%eth0/x
close
putrequest|GET|httpfoo
endheaders
end

= HTTP/1.0 requests
server
 eof
 accept
 eof
conn|127.0.0.1|%P
vsn|10
request|GET|/
close
request|POST|/|l:ab,cd
send|b:x
end

= hosts and ports
conn|example.com
conn|example.com:8080
conn|example.com:
conn|example.com:+8_0
conn|example.com: 81
conn|example.com:abc
conn|example.com:-1
conn|[::1]
conn|[::1]:99
conn|[::1]:
conn|::1
conn|fe80::1:x
conn|example.com|1234
conn|[example.com]|1
conn|a b
conn|a\x7f
conn|
conn|:80
https|example.com
https|example.com:8443
https|[::1]

= not connected
conn|127.0.0.1|9
autoopen|0
request|GET|/
state
send|b:x
close
getresponse

= wrong states
conn|127.0.0.1|9
getresponse
endheaders
autoopen|0
putrequest|GET|/
getresponse
putheader|s:A|s:b

= send
server
 head
 line
 eof
conn|127.0.0.1|%P
send|b:GET / HTTP/1.1\r\n\r\n
send|l:a,b,
send|s:
send|s:text
send|-
send|f:file\n
send|t:text\n
endheaders
close
end

= endheaders with a str
server
 head
 accept
 head
 accept
 head
conn|127.0.0.1|%P
putrequest|POST|/
endheaders|s:
close
putrequest|POST|/
endheaders|s:ab
close
putrequest|POST|/
endheaders|s:ab|1
end

= debug output
server
 head
 bytes 2
 send HTTP/1.1 200 OK\r\nX-A: 1\r\nContent-Length: 2\r\n\r\nok
 head
 line
 line
 line
 line
 line
 send HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n
conn|127.0.0.1|%P
debug|1
request|POST|/|b:hi|s:X-B:2
getresponse
read
request|POST|/l|l:x,,y
getresponse
end

= debug output with a file
server
 head
 bytes 2
 send HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n
conn|127.0.0.1|%P
debug|1
putrequest|POST|/f
endheaders|t:ab
getresponse
end

= a tunnel
server
 head
 send HTTP/1.1 200 Connection established\r\nX-Proxy: yes\r\n\r\n
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nok
conn|127.0.0.1|%P
proxyheaders
tunnel|example.com
tunnel|example.com:8080||X-T:1
request|GET|/
proxyheaders
getresponse
read
tunnel|other
end

= a tunnel with a Host and headers
server
 head
 send HTTP/1.0 200 OK\r\nX-Proxy: a\r\n\r\n
 head
conn|127.0.0.1|%P
debug|1
tunnel|b\xc3\xbccher.example|99|host:given|X-B:2
connect
proxyheaders
end

= a tunnel refused
server
 head
 send HTTP/1.1 407 Proxy Authentication Required \r\nProxy-Authenticate: Basic\r\n\r\n
conn|127.0.0.1|%P
tunnel|[::1]|443
request|GET|/
state
proxyheaders
end

= a tunnel with no answer
server
 head
conn|127.0.0.1|%P
tunnel|example.com|80
request|GET|/
state
end

= HTTPS
tlsserver
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 6\r\n\r\nsecure
https|localhost|%P|check
request|GET|/
getresponse
read
end

= HTTPS and an unknown certificate
tlsserver
 eof
https|localhost|%P
request|GET|/
state
end

= HTTPS and a certificate for another name
tlsserver
 eof
https|127.0.0.1|%P|check
request|GET|/
end

= HTTPS that verifies nothing
tlsserver
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nok
https|127.0.0.1|%P|none
request|GET|/
getresponse
read
end

= HTTPS through a tunnel
server
 head
 send HTTP/1.1 200 OK\r\n\r\n
 tls
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 6\r\n\r\ninside
https|127.0.0.1|%P|check
tunnel|localhost|443
request|GET|/x
getresponse
read
end

= closing the connection under a response
server
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 10\r\n\r\n0123456789
conn|127.0.0.1|%P
request|GET|/
getresponse
read|2
close
isclosed
read
end
= audit events
server
 head
 send HTTP/1.1 200 OK\r\nContent-Length: 5\r\n\r\nhello
audit|http.client.
conn|127.0.0.1|%P
request|GET|/a
getresponse
read
veto|http.client.send
request|GET|/b
audited
end
= a refused connection
server
conn|127.0.0.1|%P
audit|http.client.
veto|http.client.connect
request|GET|/a
audited
end
'''

if __name__ == '__main__':
    netscript.generate('HttpClient', Runner(sys.argv[1]), SCRIPT)
