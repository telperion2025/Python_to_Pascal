"""Generate units/fpc/Ftplib/ftplib_goldens.inc from real CPython 3.12.

    LIB=<Lib of the 3.12 branch> python3.12 src/ftplib_goldens.py CERTDIR

CERTDIR is Lib/test/certdata of CPython. netscript.py explains the steps."""

import io
import re
import socket
import ssl
import sys

import netscript

ftplib = netscript.module('ftplib')


class Runner(netscript.Runner):
    ftp = None

    def close(self):
        ftp, self.ftp = self.ftp, None
        if ftp:
            ftp.close()

    def run(self, line):
        # the port in the answer to PASV, when the debug output shows it
        return re.sub(r'127,0,0,1,\d+,\d+\)', '<address>)',
                      super().run(line))

    def context(self, kind):
        if kind == 'check':
            ctx = ssl.create_default_context()
            ctx.load_verify_locations(netscript.cert_files(self.certdir)[1])
            return ctx
        return ssl.create_default_context() if kind == 'strict' else None

    def dial(self, host, timeout, **kw):
        self.ftp.connect(host, self.server.port, float(timeout), **kw)
        return self.ftp.getwelcome()

    def do_connect(self, host='127.0.0.1', timeout='20'):
        self.close()
        self.ftp = ftplib.FTP()
        return self.dial(host, timeout)

    def do_connecttls(self, host='127.0.0.1', timeout='20', context=''):
        self.close()
        self.ftp = ftplib.FTP_TLS(context=self.context(context))
        return self.dial(host, timeout)

    def do_new(self, kind='', timeout='20', encoding='utf-8'):
        self.close()
        cls = ftplib.FTP_TLS if kind == 'tls' else ftplib.FTP
        self.ftp = cls(timeout=float(timeout), encoding=encoding)

    def do_dial(self, host='127.0.0.1'):
        self.ftp.connect(host, self.server.port)
        return self.ftp.getwelcome()

    def do_dialfrom(self):
        self.ftp.connect('127.0.0.1', self.server.port,
                         source_address=('127.0.0.1', 0))
        return repr(self.ftp.source_address)

    def do_open(self, *args):
        """the constructor with a host"""
        self.close()
        ftplib.FTP.port = self.server.port
        try:
            self.ftp = ftplib.FTP('127.0.0.1', *args, timeout=20)
        finally:
            ftplib.FTP.port = ftplib.FTP_PORT
        return self.ftp.lastresp

    def do_opentls(self, *args):
        self.close()
        ftplib.FTP.port = self.server.port
        try:
            self.ftp = ftplib.FTP_TLS('127.0.0.1', *args, timeout=20)
        finally:
            ftplib.FTP.port = ftplib.FTP_PORT
        return self.ftp.lastresp

    def do_debug(self, level):
        self.ftp.set_debuglevel(int(level))

    def do_welcome(self):
        return self.ftp.getwelcome()

    def do_pasv(self, val):
        self.ftp.set_pasv(val == '1')

    def do_trust(self):
        self.ftp.trust_server_pasv_ipv4_address = True

    def do_maxline(self, n):
        self.ftp.maxline = int(n)

    def do_family(self, n):
        self.ftp.af = {'6': socket.AF_INET6, '0': 99}[n]

    def do_last(self):
        return self.ftp.lastresp

    def do_close(self):
        self.ftp.close()
        return repr(self.ftp.sock)

    def do_exit(self):
        self.ftp.__exit__()
        return repr(self.ftp.sock)

    def do_sanitize(self, s):
        return self.ftp.sanitize(s)

    def do_eprt(self, host, port):
        return self.ftp.sendeprt(host, int(port))

    def do_port(self, host, port):
        return self.ftp.sendport(host, int(port))

    def do_makepasv(self):
        return self.ftp.makepasv()

    def do_size(self, name):
        return repr(self.ftp.size(name))

    def do_ntransfer(self, cmd, rest=None):
        conn, size = self.ftp.ntransfercmd(cmd, rest)
        data = b''
        while more := conn.recv(8192):
            data += more
        conn.close()
        return '%r %r' % (size, data)

    def do_retrbinary(self, cmd, size='8192', rest=None):
        got = []
        r = self.ftp.retrbinary(cmd, got.append, int(size), rest)
        return '%s %d %r' % (r, max(map(len, got), default=0) <= int(size),
                             b''.join(got))

    def do_retrlines(self, cmd):
        got = []
        return '%s %r' % (self.ftp.retrlines(cmd, got.append), got)

    def do_printlines(self, cmd):
        return self.ftp.retrlines(cmd)

    def do_storbinary(self, cmd, data, size='8192', rest=None):
        got = []
        r = self.ftp.storbinary(cmd, io.BytesIO(data.encode()), int(size),
                                got.append, rest)
        return '%s %r' % (r, got)

    def do_storlines(self, cmd, data):
        got = []
        r = self.ftp.storlines(cmd, io.BytesIO(data.encode()), got.append)
        return '%s %r' % (r, got)

    def do_storlist(self, cmd, *lines):
        return self.ftp.storlines(cmd, io.BytesIO(
            ''.join(x if x.endswith('\n') else x + '\n'
                    for x in lines).encode()))

    def do_nlst(self, *args):
        return self.ftp.nlst(*args)

    def do_dir(self, *args):
        got = []
        self.ftp.dir(*args, got.append)
        return got

    def do_mlsd(self, path='', *facts):
        return list(self.ftp.mlsd(path, list(facts)))

    def do_cwd(self, name=''):
        return self.ftp.cwd(name)

    def do_loginplain(self, user='', passwd=''):
        return self.ftp.login(user, passwd, secure=False)

    def do_copy(self, source, target='', kind='I'):
        ftplib.ftpcp(self.ftp, source, self.ftp, target, kind)

    def do_parse150(self, s=''):
        return repr(ftplib.parse150(s))

    def do_parse227(self, s=''):
        return ftplib.parse227(s)

    def do_parse229(self, s):
        return ftplib.parse229(s, ('peer', 21))

    def do_parse257(self, s=''):
        return ftplib.parse257(s)

    def __getattr__(self, name):
        """the methods with nothing but strings"""
        if name[:3] == 'do_' and name[3:] in (
                'login', 'sendcmd', 'voidcmd', 'getline', 'getmultiline',
                'getresp', 'voidresp', 'putline', 'abort', 'acct', 'rename',
                'delete', 'mkd', 'rmd', 'pwd', 'quit', 'auth', 'ccc',
                'prot_p', 'prot_c'):
            return lambda *a: getattr(self.ftp, name[3:])(*a)
        raise AttributeError(name)


# @I, @A: the answer to TYPE; @P takes a passive connection and the command;
# @E ends the transfer
SCRIPT = r'''
= Login
server
 send 220 hello\r\n
 line
 send 331 password\r\n
 line
 send 230 in\r\n
 line
 send 331 password\r\n
 line
 send 332 account\r\n
 line
 send 230 in\r\n
 line
 send 230 no password\r\n
 line
 send 530 no\r\n
 line
 send 331 password\r\n
 line
 send 331 again\r\n
 line
 send 331 and again\r\n
connect
last
login
login|bob|secret|money
login|anonymous|-
login|eve
login|bob
end
= The constructor with a host
server
 send 220 hello\r\n
 line
 send 331 password\r\n
 line
 send 332 account\r\n
 line
 send 230 in\r\n
open|bob|secret|money
end
server
 send 220 hello\r\n
open
welcome
end
server
 send 220 hello\r\n
 line
 send 530 no\r\n
open|bob
end
= Greetings
server
 send 220-hello\r\n220-more\r\n 220 no\r\n221 no\r\n220 done\r\n
connect
welcome
end
server
 send 421 too many\r\n
connect
end
server
 send 554 go away\r\n
connect
end
server
 send hello\r\n
connect
end
server
 send \r\n
connect
end
server
connect
end
server
 send 220 no end of line
connect
end
server
 send 220-never\r\n220-done\r\n
connect
end
server
 send 120 later\r\n
connect
voidresp
end
= Host names, timeouts and other ends
server
 send 220 hello\r\n
connect|localhost
end
server
 send 220 hello\r\n
new
dialfrom
end
server
 pause 600
connect|127.0.0.1|0.2
end
server
new||0
dial
end
new
sendcmd|NOOP
getline
port|1.2.3.4|5
login
makepasv
retrlines|LIST
eprt|::1|5
exit
close
new|tls
login
ccc
makepasv
abort
end
= Reconnecting
server
 send 220 one\r\n
 accept
 send 220 two\r\n
 line
 send 200 ok\r\n
connect
dial
sendcmd|NOOP
end
= Lines
server
 send 220 hello\r\n200 crlf\r\n200 lf\n200 cr\r200 \xc3\xa9\xe2\x82\xac\r\n
 line
 send 200 bad \xff\r\n
connect
getline
getline
getline
getresp
sendcmd|NOOP
end
server
 send 220 hello\r\n
 rep 8188 x
 send \r\n
 rep 9000 x
connect
getline
getline
getline
end
server
 send 220\r\n12345678\r\n123456789\r\n1234567890\r\n\xc3\xa9\xc3\xa9\xc3\xa9\xc3\xa9\xc3\xa9\xc3\xa9\xc3\xa9\xc3\xa9\xc3\xa9\r\n
connect
maxline|10
getline
getline
getline
getline
end
server
 send 220 \r\n200-a\r\n200-b\r\n200\r\n200-x\r\n2000\r\n200 x\r\n
connect
getmultiline
last
getresp
last
end
= Encodings
server
 send 220 caf\xe9\r\n
 line
 send 257 "/\xfc" there\r\n
 line
new||20|latin-1
dial
pwd
cwd|ä€
cwd|ä
end
server
 send 220 ok\r\n
 line
 send 250 ok\r\n
connect
cwd|ä€/x
end
= Bad lines and answers
server
 send 220 hello\r\n
 line
 send 350 more\r\n
 line
 send 200 ok\r\n
 line
 send 150 wait\r\n
 line
 send 500 what\r\n
 line
 send 450 busy\r\n
 line
 send 999 huh\r\n
connect
putline|a\rb
putline|a\nb
sendcmd|USER a\r\nDELE b
voidcmd|ONE
last
voidcmd|TWO
last
voidcmd|THREE
sendcmd|FOUR
last
sendcmd|FIVE
last
sendcmd|SIX
last
sendcmd|SEVEN
end
= The commands
server
 send 220 hello\r\n
 line
 send 230 ok\r\n
 line
 send 350 ready\r\n
 line
 send 250 renamed\r\n
 line
 send 250 what\r\n
 line
 send 350 ready\r\n
 line
 send 553 not allowed\r\n
 line
 send 250 gone\r\n
 line
 send 200 gone\r\n
 line
 send 226 odd\r\n
 line
 send 550 no such file\r\n
 line
 send 250 removed\r\n
 line
 send 221 bye\r\n
connect
acct|money
rename|a b|c
rename|a|b
rename|a|b
delete|x
delete|x
delete|x
delete|x
rmd|dir
quit
quit
close
end
= Directories
server
 send 220 hello\r\n
 line
 send 250 up\r\n
 line
 send 500 what is that\r\n
 line
 send 250 up\r\n
 line
 send 550 not there\r\n
 line
 send 421 closing\r\n
 line
 send 250 same\r\n
 line
 send 250 down\r\n
connect
cwd|..
cwd|..
cwd|..
cwd|..
cwd|
cwd|sub dir
end
server
 send 220 hello\r\n
 line
 send 257 "/a ""b"" c" is here\r\n
 line
 send 257 /a is here\r\n
 line
 send 200 /a\r\n
 line
 send 257 "/new" made\r\n
 line
 send 250 made\r\n
 line
 send 257 "/half
 send \r\n
 line
 send 550 no\r\n
connect
pwd
pwd
pwd
mkd|new
mkd|new
mkd|new
mkd|new
end
= Sizes
server
 send 220 hello\r\n
 line
 send 213 12345\r\n
 line
 send 213\t 7 \r\n
 line
 send 213 1 2\r\n
 line
 send 213\r\n
 line
 send 250 12\r\n
 line
 send 550 no\r\n
connect
size|a
size|a
size|a
size|a
size|a
size|a
end
= Leaving
server
 send 220 hello\r\n
 line
 send 221 bye\r\n
connect
exit
exit
end
server
 send 220 hello\r\n
 line
connect
exit
end
server
 send 220 hello\r\n
 line
 send 500 stay\r\n
connect
exit
close
end
= Passive transfers
server
 send 220 hello\r\n
 @I
 @P
 send 150 Opening data connection for x (11 bytes).\r\n
 dsend hello world
 @E
 @I
 @P
 send 125 it is open\r\n
 dsend \x00\xff
 @E
 @A
 @P
 send 200 first this\r\n150 here\r\n
 dsend one\r\ntwo\nthree\rfour\r\n\r\nend
 @E
 @A
 @P
 send 150 here\r\n
 dsend a\r\nb\r\n
 @E
connect
retrbinary|RETR x|4
retrbinary|RETR y
retrlines|LIST
printlines|LIST
end
= Restarting
server
 send 220 hello\r\n
 @I
 listen
 line
 send 227 (%P)\r\n
 daccept
 line
 send 350 from there\r\n
 line
 send 150 here (5 BYTES)\r\n
 dsend tail
 @E
 @I
 listen
 line
 send 227 (%P)\r\n
 daccept
 line
 send 350 from there\r\n
 line
 send 150 give\r\n
 dread
 dclose
 send 226 done\r\n
 listen
 line
 send 227 (%P)\r\n
 daccept
 line
 send 502 no REST\r\n
connect
retrbinary|RETR x|8192|1000
storbinary|STOR x|data|3|7
ntransfer|RETR x|5
end
= Sizes of transfers
server
 send 220 hello\r\n
 @P
 send 150 Opening BINARY for x (1234 bytes)\r\n
 dsend abc
 dclose
 @P
 send 150 Opening (1234 bits)\r\n
 dclose
 @P
 send 125 Opening (1234 bytes)\r\n
 dclose
connect
ntransfer|RETR x
ntransfer|RETR x
ntransfer|RETR x
end
= Transfers the server refuses
server
 send 220 hello\r\n
 @I
 @P
 dclose
 send 550 no such file\r\n
 @I
 @P
 dclose
 send 200 one\r\n200 two\r\n
 @I
 @P
 dclose
 send 350 what\r\n
 @I
 line
 send 500 no PASV\r\n
 @I
 line
 send 200 PASV\r\n
 @I
 line
 send 227 nowhere\r\n
 line
 send 500 no type\r\n
 line
 send 350 no type\r\n
 @P
 send 150 but\r\n
 dsend x
 @E
connect
retrbinary|RETR x
retrbinary|RETR x
retrbinary|RETR x
retrbinary|RETR x
retrbinary|RETR x
retrbinary|RETR x
storlines|STOR x|a
retrlines|LIST
end
server
 send 220 hello\r\n
 @I
 @P
 send 150 here\r\n
 dsend half
 dclose
 send 426 broken off\r\n
 @I
 @P
 send 150 here\r\n
 dsend all
 dclose
connect
retrbinary|RETR x
retrbinary|RETR x
end
= Long lines in a transfer
server
 send 220 hello\r\n
 @A
 @P
 send 150 here\r\n
 drep 49 x
 dsend \r\n
 drep 49 \xc3\xa9
 dsend \r\n
 drep 50 x
 dsend \r\n
 dclose
 quiet
connect
maxline|50
debug|3
retrlines|LIST
end
server
 send 220 hello\r\n
 @A
 @P
 send 150 here\r\n
 dsend \xff\r\n
 dclose
 quiet
connect
retrlines|LIST
end
= Storing
server
 send 220 hello\r\n
 @I
 @P
 send 150 give\r\n
 dread
 @E
 @I
 @P
 send 150 give\r\n
 dread
 @E
 @A
 @P
 send 150 give\r\n
 dread
 @E
 @A
 @P
 send 150 give\r\n
 dread
 @E
 @A
 @P
 send 150 give\r\n
 dread
 @E
connect
storbinary|STOR x|hello world|4
storbinary|STOR x|
storlines|STOR x|a\nb\r\n\nc\rd\r\re
storlines|STOR x|end\r
storlist|STOR x|one|two\n|three\r\n
end
server
 send 220 hello\r\n
 @A
 @P
 send 150 give\r\n
 dread
 quiet
connect
maxline|50
storlines|STOR x|xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx\nxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx\n
end
= Lists
server
 send 220 hello\r\n
 @A
 @P
 send 150 here\r\n
 dsend a\r\nb c\r\n
 @E
 @A
 @P
 send 150 here\r\n
 @E
 @A
 @P
 send 150 here\r\n
 dsend -rw-r--r-- 1 a a 1 Jan 1 1970 x\r\n
 @E
 @A
 @P
 send 150 here\r\n
 @E
 @A
 @P
 dclose
 send 550 empty\r\n
connect
nlst
nlst|sub dir|*.txt
dir
dir|-a||sub
nlst
end
= Facts
server
 send 220 hello\r\n
 line
 send 200 MLST Type;Size;\r\n
 @A
 @P
 send 150 here\r\n
 dsend type=cdir;perm=el;Size=; .\r\n
 dsend Type=file;SIZE=25;Modify=20120206232929.213; a b  c\r\n
 dsend type=file;x=a=b;novalue;type=dir; \xc3\xa9\r\n
 dsend ; none\r\n
 dsend  only a name\r\n
 dsend nofacts\r\n
 dsend \r\n
 dsend type=\xc3\xa4\xc3\xb6 cut\r\n
 @E
 @A
 @P
 send 150 here\r\n
 @E
 line
 send 501 no facts\r\n
connect
mlsd||type|size
mlsd|sub
mlsd||type
end
= Active transfers
server
 send 220 hello\r\n
 @I
 line
 send 200 fine\r\n
 line
 send 150 coming (5 bytes)\r\n
 dconnect
 dsend hello
 @E
 @A
 line
 send 200 fine\r\n
 line
 send 200 ok\r\n150 give\r\n
 dconnect
 dread
 @E
 line
 send 200 fine\r\n
 line
 send 350 there\r\n
 line
 send 150 coming (5 bytes)\r\n
 dconnect
 dsend hello
 dclose
 line
 send 500 no PORT\r\n
 line
 send 200 fine\r\n
 line
 send 550 no file\r\n
 line
 send 200 fine\r\n
 line
 send 250 no\r\n350 no\r\n
connect
pasv|0
retrbinary|RETR x
storlines|STOR x|a\nb
ntransfer|RETR x|10
ntransfer|RETR x
ntransfer|RETR x
ntransfer|RETR x
end
= Extended passive mode
server
 send 220 hello\r\n
 listen
 line
 send 229 ok (|||%E|)\r\n
 daccept
 line
 send 150 coming\r\n
 dsend hello
 dclose
 line
 send 229 ok (|||9|\r\n
 line
 send 500 what\r\n
 line
 send 200 ok\r\n
 line
 send 501 no\r\n
connect
family|6
ntransfer|RETR x
makepasv
makepasv
eprt|::1|1234
eprt|::1|1234
family|0
eprt|::1|1234
end
= Addresses
server
 send 220 hello\r\n
 line
 send 200 ok\r\n
 line
 send 200 ok\r\n
 line
 send 227 Entering Passive Mode (10,20,30,40,1,2)\r\n
 line
 send 227 Entering Passive Mode (10,20,30,40,1,2)\r\n
connect
port|1.2.3.4|51342
eprt|1.2.3.4|51342
makepasv
trust
makepasv
end
= Breaking off
server
 send 220 hello\r\n
 bytes 5
 send 426 broken off\r\n
 send 226 abort done\r\n
connect
abort
voidresp
end
server
 send 220 hello\r\n
 bytes 5
 send 225 nothing to do\r\n
connect
debug|2
abort
end
server
 send 220 hello\r\n
 bytes 5
 send 500 no\r\n
connect
abort
end
= What it prints
server
 send 220 hello\r\n
 line
 send 331 pass'word\r\n
 line
 send 230-in\r\n230 now\r\n
 line
 send 500 no\r\n
connect
debug|1
login|bob|secret
debug|2
welcome
cwd|"x"
end
server
 send 220 hello\r\n
 @A
 @P
 send 150 here\r\n
 dsend one\r\ntwo\n
 @E
 line
 send 230 in\r\n
connect
debug|3
retrlines|LIST
sanitize|PASS é\\n\r\n\n
sanitize|pass 
sanitize|Pass word
sanitize|PASS \rx\r
login|\x7f
end
= Copying
server
 send 220 hello\r\n
 line
 send 200 ok\r\n
 line
 send 200 ok\r\n
 line
 send 227 (1,2,3,4,5,6)\r\n
 line
 send 200 ok\r\n
 line
 send 150 come\r\n
 line
 send 125 going\r\n
 send 226 sent\r\n226 got\r\n
 line
 send 200 ok\r\n
 line
 send 200 ok\r\n
 line
 send 227 (1,2,3,4,5,6)\r\n
 line
 send 200 ok\r\n
 line
 send 250 come\r\n
 line
 send 200 ok\r\n
 line
 send 200 ok\r\n
 line
 send 227 (1,2,3,4,5,6)\r\n
 line
 send 200 ok\r\n
 line
 send 150 come\r\n
 line
 send 350 what\r\n
connect
copy|a
copy|a|b|A
trust
copy|a|b
end
= FTP_TLS
server
 send 220 hello\r\n
 line
 send 234 go\r\n
 tls
 line
 send 331 password\r\n
 line
 send 230 in\r\n
 line
 send 200 ok\r\n
 line
 send 200 private\r\n
 @I
 @P
 send 150 here (6 bytes)\r\n
 dtls
 dsend secret
 dclose
 send 226 done\r\n
 @A
 @P
 send 150 here\r\n
 dtls
 dsend one\r\ntwo\r\n
 dclose
 send 226 done\r\n
 @I
 @P
 send 150 give\r\n
 dtls
 dread
 dclose
 send 226 done\r\n
 @A
 @P
 send 150 give\r\n
 dtls
 dread
 dclose
 send 226 done\r\n
 line
 send 200 clear\r\n
 @I
 @P
 send 150 here\r\n
 dsend open
 @E
 line
 send 226 nothing\r\n
 line
 send 221 bye\r\n
connecttls
login|bob|secret
auth
prot_p
retrbinary|RETR x
retrlines|LIST
storbinary|STOR x|data
storlines|STOR x|a\nb
prot_c
retrbinary|RETR x
abort
quit
end
= FTP_TLS from the constructor
server
 send 220 hello\r\n
 line
 send 234 go\r\n
 tls
 line
 send 331 password\r\n
 line
 send 230 in\r\n
opentls|bob|secret
end
= FTP_TLS back in the clear
server
 send 220 hello\r\n
 line
 send 234 go\r\n
 tls
 line
 send 200 ok\r\n
 untls
 line
 send 200 clear\r\n
connecttls
ccc
auth
ccc
sendcmd|NOOP
auth
end
= FTP_TLS that is refused
server
 send 220 hello\r\n
 line
 send 500 what\r\n
 line
 send 230 in\r\n
 line
 send 500 what\r\n
 line
 send 200 ok\r\n
 line
 send 536 no\r\n
connecttls
login|bob
loginplain|bob
prot_p
prot_p
end
= FTP_TLS with a context that checks
server
 send 220 hello\r\n
 line
 send 234 go\r\n
 tls
 line
 send 200 ok\r\n
connecttls|localhost|20|check
auth
sendcmd|NOOP
end
server
 send 220 hello\r\n
 line
 send 234 go\r\n
 tls
connecttls|localhost|20|strict
auth
end
server
 send 220 hello\r\n
 line
 send 234 go\r\n
 tls
connecttls|127.0.0.1|20|check
auth
end
= Injected answers before TLS
server
 send 220 hello\r\n
 line
 send 234 go\r\n200 injected\r\n
 tls
 line
 send 200 real\r\n
connecttls
auth
sendcmd|NOOP
end
= Parse150
parse150|150 Opening (12 bytes)
parse150|150 opening (a) (12 BYTES) (13 bytes)
parse150|150 (12 bytes)
parse150|150  (12 bytes)
parse150|150 x (12 bits)
parse150|150 x\n (12 bytes)
parse150|125 x (12 bytes)
parse150|150
parse150|
= Parse227
parse227|227 Entering Passive Mode (127,0,0,1,4,210)
parse227|227 =127,0,0,1,4,210
parse227|227 1,2,3,4,5,6,7,8
parse227|227 1,2,3,4,5
parse227|227 300,2,3,4,999,1000
parse227|227 007,2,3,4,0,0
parse227|227-1,2,3,4,5,6
parse227|228 1,2,3,4,5,6
parse227|
= Parse229
parse229|229 ok (\p\p\p1234\p)
parse229|229 ok (!!!1234!) (
parse229|229 ok (\p1\p::1\p1234\p)
parse229|229 ok (\p\p\p1234\p\p)
parse229|229 ok (\p\p1234\p)
parse229|229 ok (\p\p\p1234!)
parse229|229 ok (\p\p\p\p)
parse229|229 ok (\p\p\p12a\p)
parse229|229 ok (\p\p\p 12 \p)
parse229|229 ok (éééé12é)
parse229|229 ok (ééé12é)
parse229|229 ok ()
parse229|229 ok (\p)
parse229|229 ok (
parse229|229 ok )(
parse229|229 ok
parse229|227 ok (\p\p\p1234\p)
= Parse257
parse257|257 "/a"
parse257|257 "/a" and "/b"
parse257|257 "/a""b"
parse257|257 "/a""
parse257|257 """"
parse257|257 ""
parse257|257 "
parse257|257  "/a"
parse257|257 /a
parse257|257 "/é" x
parse257|250 "/a"
= Audit events
server
 send 220 hello\r\n
 line
 send 331 password\r\n
 line
 send 230 in\r\n
 line
 send 221 bye\r\n
audit|ftplib.
connect
login|bob|it's
veto|ftplib.sendcmd
login|eve|x
audited
quit
end
= Audit events, a refusal
server
audit|ftplib.
veto|ftplib.connect
connect
audited
end
'''
for _short, _long in (
        ('@I', 'line\n send 200 binary\\r\\n'),
        ('@A', 'line\n send 200 ascii\\r\\n'),
        ('@P', 'listen\n line\n send 227 Entering Passive Mode (%P)\\r\\n\n'
               ' daccept\n line'),
        ('@E', 'dclose\n send 226 done\\r\\n')):
    SCRIPT = SCRIPT.replace(' ' + _short + '\n', ' ' + _long + '\n')

if __name__ == '__main__':
    netscript.generate('Ftplib', Runner(sys.argv[1]), SCRIPT)
