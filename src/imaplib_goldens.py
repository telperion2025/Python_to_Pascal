"""Generate units/fpc/Imaplib/imaplib_goldens.inc from real CPython 3.12.

    LIB=<Lib of the 3.12 branch> python3.12 src/imaplib_goldens.py CERTDIR

CERTDIR is Lib/test/certdata of CPython. netscript.py explains the steps."""

import os
import re
import ssl
import sys
import time

import netscript

imaplib = netscript.module('imaplib')
COMMANDS = dict(imaplib.Commands)


class Random:
    """for the prefix of the tags, BCDE"""

    @staticmethod
    def randint(a, b):
        return 0x1234


imaplib.random = Random

METHODS = '''append capability check close copy create delete deleteacl
enable expunge fetch getacl getannotation getquota getquotaroot list login
login_cram_md5 logout lsub myrights namespace noop partial proxyauth recent
rename response search select setacl setannotation setquota sort starttls
status store subscribe thread uid unsubscribe unselect xatom'''.split()


class Runner(netscript.Runner):
    imap = None

    def close(self):
        imaplib.Debug = 0
        imaplib.Commands = dict(COMMANDS)
        imap, self.imap = self.imap, None
        if isinstance(imap, imaplib.IMAP4_stream):
            if imap.process.returncode is None:
                imap.shutdown()
        elif imap and imap.sock.fileno() >= 0:
            imap.shutdown()

    def run(self, line):
        return re.sub(r'(?m)^  \d\d:\d\d\.\d\d ', '  <time> ',
                      super().run(line))

    def context(self, kind):
        if kind == 'check':
            ctx = ssl.create_default_context()
            ctx.load_verify_locations(netscript.cert_files(self.certdir)[1])
            return ctx
        return ssl.create_default_context() if kind == 'strict' else None

    def about(self):
        m = self.imap
        return '%s %r %s %s' % (m.state, m.welcome, m.PROTOCOL_VERSION,
                                ' '.join(m.capabilities))

    def do_connect(self, host='127.0.0.1', timeout='20'):
        self.close()
        self.imap = imaplib.IMAP4(host, self.server.port, float(timeout))
        return self.about()

    def do_stream(self, command):
        """over the pipes of a command"""
        self.close()
        self.imap = imaplib.IMAP4_stream(command)
        return self.about()

    def do_connectany(self):
        """without a host"""
        self.close()
        self.imap = imaplib.IMAP4(port=self.server.port)
        return self.about()

    def do_connectssl(self, host='127.0.0.1', timeout='20', context=''):
        self.close()
        self.imap = imaplib.IMAP4_SSL(host, self.server.port,
                                      ssl_context=self.context(context),
                                      timeout=float(timeout))
        return self.about()

    def do_connectdebug(self, level):
        self.close()
        imaplib.Debug = int(level)
        self.imap = imaplib.IMAP4('127.0.0.1', self.server.port, 20)
        return self.about()

    def do_about(self):
        return '%s %s %s' % (self.about(), self.imap.is_readonly,
                             self.imap.utf8_enabled)

    def do_debug(self, level):
        self.imap.debug = int(level)

    def do_getquota(self, root=''):
        return self.imap.getquota(root)

    def do_log(self):
        self.imap.print_log()

    def do_literal(self, data=''):
        self.imap.literal = data.encode()

    def do_append(self, mailbox='', flags='', date='', message=''):
        return self.imap.append(mailbox, flags, date, message.encode())

    def do_auth(self, mechanism, *answers):
        """answers the challenges in turn; '*' is None"""
        answers = list(answers)

        def answer(challenge):
            print(challenge)
            a = answers.pop(0)
            return None if a == '*' else a
        return self.imap.authenticate(mechanism, answer)

    def do_readonly(self, mailbox):
        return self.imap.select(mailbox, True)

    def do_big(self, *args):
        """the size of a literal, and its end"""
        typ, data = self.imap.fetch(*args)
        return '%s %r %d %r %r' % (typ, data[0][0], len(data[0][1]),
                                   data[0][1][-3:], data[1:])

    def do_tls(self, context=''):
        return self.imap.starttls(self.context(context))

    def do_exit(self):
        self.imap.__exit__()
        return self.imap.state

    def do_tz(self, zone):
        os.environ['TZ'] = zone
        time.tzset()

    def do_int2ap(self, n):
        return imaplib.Int2AP(int(n))

    def do_parseflags(self, s=''):
        return list(imaplib.ParseFlags(s.encode()))

    def do_todate(self, seconds):
        return imaplib.Time2Internaldate(float(seconds))

    def do_todatetext(self, s=''):
        return imaplib.Time2Internaldate(s)

    def do_fromdate(self, s=''):
        t = imaplib.Internaldate2tuple(s.encode())
        return repr(t and tuple(t))

    def __getattr__(self, name):
        if name[3:] in METHODS and name[:3] == 'do_':
            def call(*a):
                # an empty charset stands for None
                a = list(a)
                i = {'search': 0, 'sort': 1, 'thread': 1}.get(name[3:])
                if i is not None and a[i] == '':
                    a[i] = None
                return getattr(self.imap, name[3:])(*a)
            return call
        raise AttributeError(name)


# '> TEXT' waits for a command and answers with a line, '+ TEXT' sends one
# more, '@HELLO' is the start of a session, and # the prefix of the tags.
# '@SELECTED' and what connects are for the commands of an open mailbox.
SCRIPT = r'''
@ Greetings
server
 + * OK ready
 > * CAPABILITY IMAP4rev1 AUTH=PLAIN
 + #0 OK done
connect
about
end
server
 + * PREAUTH in already
 > * CAPABILITY Imap4
 + #0 OK done
connect
end
server
 + * BYE go away
connect
end
server
 + * NO luck
connect
end
server
 + hello
connect
end
server
 + + hello
connect
end
server
 send * OK
connect
end
server
connect
end
server
 + * OK ready
 > #0 OK done
connect
end
server
 + * OK ready
 > #0 NO done
connect
end
server
 + * OK ready
 > #0 BAD done
connect
end
server
 + * OK ready
 > * CAPABILITY IMAP2
 + #0 OK done
connect
end
server
 + * OK ready
 > * BYE too late
connect
end
server
 + * OK ready
 line
connect
end
server
 pause 600
connect|127.0.0.1|0.2
end
server
connect|127.0.0.1|0
end
server
 @HELLO
connect|localhost
end
server
 @HELLO
connectany
end
@ Commands before login
server
 @HELLO
 > #1 OK noop
 > * CAPABILITY IMAP4rev1 X
 + #2 OK done
 > #3 NO that is wrong
 > #4 BAD what
 > #5 OK in
 > * OK [ALERT] quota
 + #6 OK [READ-WRITE] fine
 > * LIST (\\HasNoChildren) "/" "INBOX"
 + * LIST () "/" {3}
 + a b
 + * LIST () "/" c
 + #7 OK done
 > #8 OK none
 > * LSUB () "/" x
 + #9 NO sorry
 > #10 OK empty
 > * 3 LSUB
 + #11 OK numbers
connect
noop
capability
login|bob|se"cr\\et
login|bob|x
login|bob|secret
about
noop
response|alert
response|READ-WRITE
response|OK
response|xx
response|NO
list
list|a|b
lsub
lsub|a|b
lsub|a|b
login|bob|secret
fetch|1|2
select|INBOX\r
select|ä
end
@ Mailboxes
server
 @HELLO
 > #1 OK in
 > #2 OK created
 > #3 NO exists
 > #4 OK renamed
 > #5 OK deleted
 > #6 OK subscribed
 > #7 OK unsubscribed
 > * STATUS a (MESSAGES 5)
 + #8 OK done
 > * NAMESPACE (("" "/")) NIL NIL
 + #9 OK done
 > * ACL a bob lrs
 + #10 OK done
 > #11 OK done
 > #12 OK done
 > * MYRIGHTS a lrs
 + #13 OK done
 > * QUOTA "" (STORAGE 1 5)
 + #14 OK done
 > * QUOTAROOT a ""
 + * QUOTA "" (STORAGE 1 5)
 + #15 OK done
 > * QUOTA "" (STORAGE 1 6)
 + #16 OK done
 > #17 NO quota
 > * ANNOTATION a x y
 + #18 OK done
 > #19 OK done
 > #20 OK you are
connect
login|a|b
create|a
create|a b
rename|a|b
delete|b
subscribe|a
unsubscribe|a
status|a|(MESSAGES)
namespace
getacl|a
setacl|a|bob|lrs
deleteacl|a|bob
myrights|a
getquota|
getquotaroot|a
setquota||(STORAGE 6)
getquotaroot|a
getannotation|a|x|y
setannotation|a|x|("y" "z")
proxyauth|eve
end
@ Selecting
server
 @HELLO
 > #1 OK in
 > * 17 EXISTS
 + * 2 RECENT
 + * FLAGS (\\Answered \\Seen)
 + * OK [UIDVALIDITY 5] valid
 + #2 OK [READ-WRITE] done
 > #3 OK closed
 > #4 NO such mailbox
 > * 1 EXISTS
 + * 2 EXISTS
 + #5 OK [READ-ONLY] done
 > #6 OK [READ-ONLY] done
 > #7 OK [READ-ONLY] done
 > #8 OK
 > #9 OK
 + #9 OK twice
 > #10 OK unselected
connect
login|a|b
select
about
response|RECENT
response|FLAGS
response|UIDVALIDITY
response|EXISTS
response|EXISTS
close
about
select|none
about
readonly|a
about
noop
noop
select|a
noop
readonly|b
about
end
server
 @HELLO
 > #1 OK in
 > #2 OK in
 > #3 OK unselected
 > #4 OK in
 > #5 BAD no
 > #6 OK in
 > * OK [READ-ONLY] now
 + #7 OK [READ-ONLY] now
connect
login|a|b
select
unselect
about
select
unselect
about
select
noop
noop
end
@ In a mailbox
server
 @SELECTED
 > #3 OK checked
 > * 1 EXPUNGE
 + * 3 EXPUNGE
 + #4 OK done
 > * SEARCH 1 2 3
 + #5 OK done
 > * SEARCH
 + #6 OK done
 > * SORT 3 1 2
 + #7 OK done
 > * SORT 3
 + #8 OK done
 > * THREAD (1)(2 3)
 + #9 OK done
 > * 2 FETCH (FLAGS (\\Deleted))
 + #10 OK done
 > #11 OK copied
 > * 1 FETCH (RFC822 {5}
 send hello
 + )
 + #12 OK done
 > * OK [APPENDUID 1 2] x
 + #13 OK moved
 > #14 OK noted
 > * 5 RECENT
 + #15 OK noted
 > #16 OK noted
connect
login|a|b
select
check
expunge
search||ALL
search|utf-8|TEXT|x
sort|DATE|utf-8|ALL
sort|(DATE)||ALL
thread|REFERENCES|utf-8|ALL
store|2|+FLAGS|\\Deleted
copy|1:2|b
partial|1|RFC822|1|5
xatom|move|1|b
response|appenduid
recent
recent
recent
end
server
 @SELECTED
 > * 1 FETCH (UID 5 FLAGS ())
 + #3 OK done
 > * SEARCH 5
 + #4 OK done
 > * SORT 5
 + #5 OK done
 > * THREAD (5)
 + #6 OK done
 > #7 OK copied
 > #8 NO copied
connect
uid|fetch|1|(FLAGS)
login|a|b
uid|fetch|1|(FLAGS)
select
uid|fetch|5|(FLAGS)
uid|search|ALL
uid|Sort|(DATE)|utf-8|ALL
uid|THREAD|REFERENCES|utf-8|ALL
uid|copy|5|b
uid|copy|5|b
uid|nonsense|5
uid|append|5
uid|login|5
end
@ Fetching
server
 @SELECTED
 > * 1 FETCH (FLAGS (\\Seen) BODY[TEXT] {11}
 send hello\r\nyou}
 +  BODY[HEADER] {0}
 +  UID 7)
 + * 2 FETCH (BODY[] {3}
 send {5}
 + )
 + #3 OK done
 > * 1 FETCH (FLAGS ({5}))
 + * 2 FETCH (X {}
 + * 3 FETCH (X {a5}
 + * 4 FETCH {05}
 send 12345
 + 
 + #4 OK done
 > * 1 FETCH (RFC822 {1100000}
 rep 1099997 x
 send end
 + )
 + #5 OK done
 > #6 OK nothing
 > #7 NO nothing
 > * 1 FETCH (RFC822 {10}
 send short
connect
login|a|b
select
fetch|1:2|(FLAGS BODY[TEXT])
fetch|1:4|(X)
big|1|(RFC822)
fetch|1|(X)
fetch|1|(X)
fetch|1|(X)
end
@ Lines
server
 @HELLO
 > #1 OK a\rb
 > * XX\t1
 + * 5 YY zz 6
 + * 5 YY-Z
 + * xx
 > * OK [] x
 + * OK [A] x
 + * OK [B c] d]
 + * OK [D e
 + * OK [f] g
 + * OK [G]h
 + * OK [H i]
 + * OK [J-K l  ]
 + #3 OK done
 > #4 ok
 > #5 OK
 > #55 OK not mine
 > XXXX7 OK not mine
 > * OK \xff
 + #8 OK \xe4
 > #9 OK \xff [X y]
 > + go on
 + #10 OK then
connect
noop
noop
response|XX
response|YY
response|YY-Z
noop
response|A
response|B
response|D
response|G
response|H
response|J-K
noop
noop
noop
noop
noop
response|OK
noop
noop
end
server
 @HELLO
 line
 send * OK no carriage return\n
 line
 rep 1000001 x
 send \r\n
 + #3 OK
connect
noop
noop
noop
end
@ A server that says goodbye
server
 @HELLO
 > * BYE time is up
 + #1 OK but
 > #2 OK still
connect
noop
noop
response|BYE
noop
end
server
 @HELLO
 > * BYE \xff
connect
noop
end
server
 @HELLO
 > * BYE [ALERT x] you
 + #1 NO
connect
login|a|b
end
@ Leaving
server
 @HELLO
 > * BYE see you
 + #1 OK done
connect
logout
about
exit
end
server
 @HELLO
 > #1 OK done
connect
logout
end
server
 @HELLO
 > #1 BAD done
connect
logout
about
exit
end
server
 @HELLO
 > * BYE see you
connect
exit
exit
end
server
 @HELLO
 line
connect
exit
end
@ Appending
server
 @HELLO
 > #1 OK in
 > + go
 dot
 bytes 2
 + #2 OK [APPENDUID 1 2] done
 > + go
 > #3 OK done
 > #4 NO such mailbox
 > * OK wait
 + + go
 > #5 OK empty
 > #6 BAD no
connect
append|a|||x
login|a|b
append|a|\\Seen|"17-Jul-1996 02:44:25 -0700"|one\ntwo\r\nthree\rfour\n\r\n.\r\n
append||(\\Seen \\Draft)||x
append|none|||x
append|a|||
append|a||17-Jul-1996|x
noop
end
@ Literals for other commands
server
 @HELLO
 > + go
 bytes 6
 > #1 OK done
 > #2 OK done
 > + go
 > #3 OK done
connect
literal|hellö
xatom|XTRA|a
xatom|xtra
literal|
xatom|xtra
end
@ Authentication
server
 @HELLO
 > + Y2hhbGxlbmdl
 > +
 > #1 NO not you \xe4 \xff
 > + 
 > +
 > #2 OK in
connect
auth|x|user name|a very long answer that goes over the border of fourty-eight bytes and more
about
auth|LOGIN|a||
about
auth|LOGIN|a|
end
server
 @HELLO
 > +
 > #1 BAD stopped
 > + PDE+
 > #2 NO no
 > + PDE+
 > #3 OK in
 > #4 OK in
connect
auth|LOGIN|*
login_cram_md5|bob|secret
login_cram_md5|bob|sécret
noop
end
server
 @HELLO
 > + abc
connect
auth|LOGIN|x
end
@ UTF-8 mode
server
 + * OK ready
 > * CAPABILITY IMAP4rev1 ENABLE UTF8=ACCEPT
 + #0 OK done
 > #2 OK in
 > #3 NO that
 > * ENABLED X
 + #4 OK done
 > * ENABLED UTF8=ACCEPT
 + #5 OK done
 > #6 OK [X \xc3\xa9] done
 > * 1 FETCH (X {2}
 send \xc3\xa9
 + )
 + #7 OK done
 > + go
 > #8 OK done
 > * BYE \xc3\xa9
connect
enable|UTF8=ACCEPT
login|ä|b
login|a|b
enable|utf8=accept
enable|X
about
enable|utf8=accept
response|ENABLED
about
select|ä
response|X
search|utf-8|TEXT|ä
fetch|1|é
append|é|||é
noop
end
server
 @HELLO
 > #1 OK in
connect
login|a|b
enable|X
end
@ Debugging
server
 @HELLO
 > * BYE see you
 + #1 OK done
connectdebug|1
debug|0
logout
end
server
 + * OK [ALERT] hi
 > * CAPABILITY IMAP4rev1 X
 + #0 OK done
 > * 5 RECENT
 + #1 NO noted
 > #2 OK in
 > * 1 EXISTS
 + #3 OK [READ-ONLY] in
 line
connectdebug|3
noop
login|a|b
select
noop
end
server
 + * PREAUTH hi
 > * CAPABILITY IMAP4rev1
 + #0 OK done
 > * LIST {3}
 send abc
 + 
 + * 5 XX
 + #1 OK [X-Y] in
 > +
 > #2 OK done
 > + go
 > #3 NO [B c] done
connectdebug|5
noop
response|LIST
append|a|||x
debug|4
append|a|||x
end
server
 @HELLO
 > #1 OK 1
 > #2 OK 2
 > #3 OK 3
 > #4 OK 4
 > #5 OK 5
connect
log
noop
log
noop
noop
noop
noop
log
end
@ IMAP4_SSL
tlsserver
 @HELLO
 > #1 OK in
 > * BYE see you
connectssl
login|a|b
exit
end
tlsserver
 @HELLO
connectssl|localhost|20|check
end
tlsserver
 @HELLO
connectssl|localhost|20|strict
end
tlsserver
 @HELLO
connectssl|127.0.0.1|20|check
end
@ STARTTLS
server
 @TLSHELLO
 > * OK injected
 + #1 OK go
 tls
 > * CAPABILITY IMAP4rev1 AUTH=PLAIN
 + #2 OK done
 > #3 OK in
connect
tls
about
response|OK
tls
login|a|b
end
server
 @TLSHELLO
 > #1 OK go
 tls
 > * CAPABILITY IMAP4rev1
 + #2 OK done
connect|localhost
tls|check
end
server
 @TLSHELLO
 > #1 OK go
 tls
connect|localhost
tls|strict
end
server
 @TLSHELLO
 > #1 NO way
 > #2 BAD way
 line
connect
tls
tls
tls
end
server
 @HELLO
connect
tls
end
@ Functions
int2ap|0
int2ap|1
int2ap|16
int2ap|4660
int2ap|-65535
parseflags|* 1 FETCH (FLAGS (\\Seen \\Draft))
parseflags|FLAGS () FLAGS (a  b)
parseflags|FLAGS (a) FLAGS (b
parseflags|FLAGS (a\nb)
parseflags|x\nFLAGS (a)
parseflags|flags (a)
parseflags|
tz|UTC0
todate|0
todate|1.9999996
todate|1.9999994
todate|951782400
todate|2000000000.5
todatetext|"17-Jul-1996 02:44:25 -0700"
todatetext|17-Jul-1996 02:44:25 -0700
todatetext|"
todatetext|
fromdate|25 (INTERNALDATE "17-Jul-1996 02:44:25 -0700")
fromdate|25 (INTERNALDATE "01-Jan-1970 00:00:00 +0000")
fromdate|25 (INTERNALDATE " 1-Jan-2000 00:00:00 +0130")
fromdate|25 (INTERNALDATE "31-Feb-2000 23:59:60 +0000")
fromdate|25 (INTERNALDATE "29-Feb-2024 12:00:00 -9999")
fromdate|INTERNALDATE "01-Jan-2001 00:00:00 +0000" INTERNALDATE "01-Jan-2002 00:00:00 +0000"
fromdate|INTERNALDATE "01-Jan-2001 00:00:00 +0000" INTERNALDATE "01-Jan-2002"
fromdate|25 (INTERNALDATE "01-Xyz-2000 00:00:00 +0000")
fromdate|25 (INTERNALDATE "41-Jan-2000 00:00:00 +0000")
fromdate|25 (INTERNALDATE "1-Jan-2000 00:00:00 +0000")
fromdate|25 (INTERNALDATE "01-Jan-2000 00:00:00 0000")
fromdate|a\nINTERNALDATE "01-Jan-2000 00:00:00 +0000"
fromdate|
tz|EST5
todate|1000000000
fromdate|25 (INTERNALDATE "17-Jul-1996 02:44:25 -0700")
tz|IST-5:30
todate|1000000000
fromdate|25 (INTERNALDATE "17-Jul-1996 02:44:25 -0700")
tz|UTC0
@ Functions with summer time (Unix)
tz|EST5EDT,M3.2.0,M11.1.0
todate|1300000000
todate|1310000000
todate|1320000000
fromdate|25 (INTERNALDATE "17-Jul-2011 02:44:25 -0700")
fromdate|25 (INTERNALDATE "17-Jan-2011 02:44:25 -0700")
tz|LMT0:01:15
todate|0
tz|UTC0
@ Audit events
server
 @HELLO
 > #1 OK in
audit|imaplib.open
connect
login|bob|secret
audited
end
@ IMAP4_stream (Unix)
stream|r() { read a; printf "$1 OK done\\r\\n"; }; printf '* OK ready\r\n'; read a; printf '* CAPABILITY IMAP4rev1 STARTTLS\r\nBCDE0 OK done\r\n'; r BCDE1; r BCDE2; r BCDE3; read a; printf "* BYE $a\\n"; printf 'BCDE4 OK bye\r\n'
tls
login|bob|secret
noop
logout
end
stream|printf '* BYE no\r\n'
stream|exit 3
end
'''
SCRIPT = re.sub('(?m)^@ ', '= ', SCRIPT)
HELLO = ''' + * OK ready
 > * CAPABILITY IMAP4rev1%s
 + #0 OK done
'''
SCRIPT = SCRIPT.replace(' @SELECTED\n', ''' @HELLO
 > #1 OK in
 > #2 OK [READ-WRITE] in
''')
SCRIPT = SCRIPT.replace(' @HELLO\n', HELLO % '')
SCRIPT = SCRIPT.replace(' @TLSHELLO\n', HELLO % ' STARTTLS')
SCRIPT = re.sub('(?m)^ > ', ' line\n + ', SCRIPT)
SCRIPT = re.sub('(?m)^ >$', ' line\n +', SCRIPT)
SCRIPT = re.sub('(?m)^ [+] (.*)$', r' send \1\\r\\n', SCRIPT)
SCRIPT = re.sub(r'(?m)^( send.*?)#(?=\d+ )', r'\1BCDE', SCRIPT)

if __name__ == '__main__':
    netscript.generate('Imaplib', Runner(sys.argv[1]), SCRIPT)
