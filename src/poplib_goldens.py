#!/usr/bin/env python3
"""Generate the goldens of units/fpc/Poplib from real CPython 3.12.

    LIB=.../cpython/Lib python3.12 src/poplib_goldens.py CERTDIR [-v]

LIB is that of the 3.12 branch, whose poplib is newer than most
interpreters. See netscript.py for the scripts. CERTDIR holds the public test
certificates of CPython (Lib/test/certdata)."""

import ssl
import sys

import netscript

poplib = netscript.module('poplib')


class Runner(netscript.Runner):
    pop = None

    def close(self):
        if self.pop:
            self.pop.close()
            self.pop = None

    def context(self, kind):
        if not kind:
            return None
        if kind == 'check':
            return ssl.create_default_context(
                cafile=netscript.cert_files(self.certdir)[1])
        return ssl.create_default_context()

    def connect(self, cls, host, timeout, **kw):
        if timeout:
            kw['timeout'] = float(timeout)
        self.pop = cls(host, self.server.port, **kw)
        return self.pop.getwelcome()

    def do_connect(self, host='127.0.0.1', timeout=''):
        return self.connect(poplib.POP3, host, timeout)

    def do_connectssl(self, host='127.0.0.1', timeout='', context=''):
        return self.connect(poplib.POP3_SSL, host, timeout,
                            context=self.context(context))

    def do_debug(self, level):
        self.pop.set_debuglevel(int(level))
        return ''

    def do_encoding(self, name):
        self.pop.encoding = name
        return ''

    def do_close(self):
        self.pop.close()
        return repr(self.pop.sock)

    def do_long(self, method, *args):
        """a long result, in short"""
        resp, lines, octets = getattr(self.pop, method)(*args)
        return repr((resp, len(lines), lines[0], lines[-1], octets))

    def do_stls(self, context=''):
        return self.pop.stls(self.context(context))

    def do_version(self):
        return '%s %s' % (isinstance(self.pop.sock, ssl.SSLSocket),
                          self.pop.sock.server_hostname)

    def __getattr__(self, name):
        if name.startswith('do_'):
            return getattr(self.pop, name[3:])
        raise AttributeError(name)


SCRIPT = r'''
= a session
server
 send +OK POP3 server ready <1896.697170952@dbc.mtview.ca.us>\r\n
 line
 send +OK password required\r\n
 line
 send +OK 2 messages (320 octets)\r\n
 line
 send +OK 2 320\r\n
 line
 send +OK 2 messages\r\n1 120\r\n2 200\r\n.\r\n
 line
 send +OK 2 200\r\n
 line
 send +OK 1\r\nSubject: hi\r\n\r\n..dot\r\n...\r\ntext\r\n.\r\n
 line
 send +OK top\r\nFrom: a@b\r\n\r\n.\r\n
 line
 send +OK\r\n1 uid1\r\n2 uid2\r\n.\r\n
 line
 send +OK 2 uid2\r\n
 line
 send +OK deleted\r\n
 line
 send +OK\r\n
 line
 send +OK\r\n
 line
 send +OK bye\r\n
connect
getwelcome
user|bob
pass_|secret
stat
list
list|2
retr|1
top|2|0
uidl
uidl|2
dele|1
noop
rset
quit
noop
close
end

= line ends
server
 send +OK hi\n
 line
 send \r+OK odd\n
 line
 send +OK\na\n\rb\n\r\n\n\rc\r\n\r\r\n..\n.\r\n
 line
 send +OK\r\n\r.\n
 line
 send +
connect
noop
retr|1
retr|2
noop
end

= lines of the longest kind
server
 rep 1 +OK\r\n
 line
 send +
 rep 2045 x
 send \r\n
 line
 send +
 rep 2046 x
 send \r\n
 eof
connect
noop
noop
end

= a large message
server
 send +OK\r\n
 line
 send +OK big\r\n
 rep 3000 0123456789abcdefghij\xe9\xff\x00zyxwvutsrqponmlkjihgfedcba\r\n
 send last\r\n.\r\n
connect
long|retr|1
end

= refusals
server
 send +OK\r\n
 line
 send -ERR no such user\r\n
 line
 send \r\n
 line
 send -ERR it's "bad"\\\x01\xff\r\n
 line
 send -ERR none\r\n
 line
 send what\r\n
connect
user|x
pass_|y
dele|3
list
quit
noop
end

= a refused greeting
server
 send -ERR go away\r\n
connect
end

= no greeting
server
 pause 1
connect
end

= the end in a message
server
 send +OK\r\n
 line
 send +OK\r\nhalf
connect
retr|1
noop
end

= stat
server
 send +OK\r\n
 line
 send +OK 1\r\n
 line
 send +OK\r\n
 line
 send +OK a b\r\n
 line
 send +OK 1 b\r\n
 line
 send +OK +1 -20 more words\r\n
 line
 send +OK\t1_0\x0b0020\x0c\r\n
 line
 send +OK 1_ 2\r\n
 line
 send +OK\x1c1 2 3\r\n
 line
 send +OK 5 9223372036854775807\r\n
 line
 send +OK 5 4294967296000 x\r\n
connect
stat
stat
stat
stat
stat
stat
stat
stat
stat
stat
end

= apop
server
 send +OK POP3 <1896.697170952@dbc.mtview.ca.us> ready\r\n
 line
 send +OK in\r\n
 line
 send -ERR no\r\n
connect
apop|mrose|tanstaaf
apop|\xc3\xbc|p\xc3\xa4ss
end
= apop with two angles
server
 send +OK x<a<b>c>d\r\n
 line
 send +OK in\r\n
connect
apop|u|
end
= apop, the timestamp too early
server
 send +OK<a>\r\n
connect
apop|u|p
end
= apop, an empty timestamp
server
 send +OK <>\r\n
 line
 send +OK\r\n
connect
apop|u|p
end
= apop, half a timestamp
server
 send +OK a> <b\r\n
connect
apop|u|p
end
= apop, no timestamp
server
 send +OK\r\n
connect
apop|u|p
end

= capabilities
server
 send +OK\r\n
 line
 send +OK\r\nTOP\r\nLOGIN-DELAY 0\r\nSASL A  B\x1cC\r\nUSER\r\nTOP x\r\n.\r\n
 line
 send -ERR what\r\n
 line
 send +OK\r\n.\r\n
 line
 send +OK\r\nA\r\n \r\n.\r\n
 line
 send +OK\r\n\xe9\r\n.\r\n
connect
capa
capa
capa
capa
capa
end

= other commands and encodings
server
 send +OK\r\n
 line
 send +OK\r\n
 line
 send +OK\r\n
 line
 send +OK\r\n
 line
 send +OK\r\n
connect
utf8
rpop|m\xc3\xbcller
encoding|latin-1
user|m\xc3\xbcller
user|\xe2\x82\xac
encoding|ascii
user|\xc3\xbc
encoding|nonsense
user|x
end

= what debugging prints
server
 send +OK\r\n
 line
 send +OK 1 2\r\n
 line
 send +OK\r\n
 line
 send +OK 1 2\r\n
 line
 send +OK\r\nit's\xff\r\n.\r\n
 line
 send -ERR\r\n
connect
debug|1
stat
user|it's
debug|2
stat
retr|1
user|m\xc3\xbcller
debug|0
end

= timeouts
server
 send +OK\r\n
 eof
connect|127.0.0.1|0.2
noop
end
server
 pause 1
connect|127.0.0.1|0
end
server
 eof
connect|127.0.0.1|-1
end
server
 eof
connect|127.0.0.1|0.2
end

= the server is gone
server
 send +OK\r\n
connect
close
close
user|x
end

= STLS
server
 send +OK\r\n
 line
 send +OK\r\nSTLS\r\n.\r\n
 line
 send +OK begin\r\n
 tls
 line
 send +OK 1 2\r\n
 line
 send +OK bye\r\n
connect|localhost
version
stls
version
stls
stat
quit
end
= STLS with a checked certificate
server
 send +OK\r\n
 line
 send +OK\r\nSTLS\r\n.\r\n
 line
 send +OK begin\r\n
 tls
 line
 send +OK\r\n
connect|localhost
stls|check
noop
end
= STLS and a certificate for another name
server
 send +OK\r\n
 line
 send +OK\r\nSTLS\r\n.\r\n
 line
 send +OK begin\r\n
 tls
connect|127.0.0.1
stls|check
end
= STLS and an unknown certificate
server
 send +OK\r\n
 line
 send +OK\r\nSTLS\r\n.\r\n
 line
 send +OK begin\r\n
 tls
connect|localhost
stls|strict
end
= STLS not offered, and refused
server
 send +OK\r\n
 line
 send +OK\r\nTOP\r\n.\r\n
 line
 send -ERR\r\n
 line
 send +OK\r\nSTLS\r\n.\r\n
 line
 send -ERR not now\r\n
 line
 send +OK\r\n
connect
stls
stls
stls
noop
end
= STLS with a response injected before TLS
server
 send +OK\r\n
 line
 send +OK\r\nSTLS\r\n.\r\n
 line
 send +OK begin\r\n+OK injected\r\n
 bytes 3
 quiet
connect
stls
end

= POP3_SSL
tlsserver
 send +OK over TLS\r\n
 line
 send +OK\r\nSTLS\r\n.\r\n
 line
 send +OK\r\n1\r\n.\r\n
 line
 send +OK bye\r\n
connectssl|localhost
version
stls
capa
list
quit
end
= POP3_SSL with a checked certificate
tlsserver
 send +OK\r\n
 line
 send +OK bye\r\n
connectssl|localhost|5|check
quit
end
= POP3_SSL and a certificate for another name
tlsserver
 send +OK\r\n
connectssl|127.0.0.1|5|check
end
= POP3_SSL without blocking
server
 pause 1
connectssl|localhost|0
end
= POP3_SSL refused inside TLS
tlsserver
 send -ERR no\r\n
connectssl|localhost
end
= audit events
server
 send +OK ready\r\n
 line
 send +OK\r\n
 line
 send +OK in\r\n
 line
 send +OK 2 320\r\n
 line
 send +OK bye\r\n
audit|poplib.
connect
user|bob
pass_|it's
stat
veto|poplib.putline
noop
audited
quit
end
= a connection that is refused
server
audit|poplib.
veto|poplib.connect
connect
audited
end
'''

if __name__ == '__main__':
    netscript.generate('Poplib', Runner(sys.argv[1]), SCRIPT)
