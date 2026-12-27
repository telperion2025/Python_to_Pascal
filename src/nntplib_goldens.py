"""Generate units/fpc/Nntplib/nntplib_goldens.inc from real CPython 3.12.

    LIB=<Lib of the 3.12 branch> python3.12 src/nntplib_goldens.py CERTDIR

CERTDIR is Lib/test/certdata of CPython. netscript.py explains the steps."""

import datetime
import io
import os
import re
import ssl
import sys
import tempfile
import warnings

import netscript

warnings.simplefilter('ignore')
nntplib = netscript.module('nntplib')

METHODS = '''article body capabilities description descriptions
getcapabilities getwelcome group head help ihave last list next quit slave
stat xhdr xover'''.split()


class Runner(netscript.Runner):
    news = None
    to = None                   # what gets the lines

    def close(self):
        news, self.news = self.news, None
        if news and hasattr(news, 'file'):
            news._close()

    def run(self, line):
        # text is bytes in Pascal, and its repr() shows a stray one as such
        return re.sub(r'\\udc([89a-f][0-9a-f])', r'\\x\1',
                      super().run(line))

    def context(self, kind):
        if kind == 'check':
            ctx = ssl.create_default_context()
            ctx.load_verify_locations(netscript.cert_files(self.certdir)[1])
            return ctx
        return ssl.create_default_context() if kind == 'strict' else None

    def about(self):
        n = self.news
        return '%r %s %s %r %s %s' % (
            n.welcome, n.nntp_version, n.nntp_implementation,
            n.getcapabilities(), n.readermode_afterauth, n.tls_on)

    def do_connect(self, user='', password='', flags=''):
        """flags: r for readermode, n for usenetrc"""
        self.close()
        self.news = nntplib.NNTP('127.0.0.1', self.server.port, user or None,
                                 password or None, 'r' in flags,
                                 'n' in flags, 20)
        return self.about()

    def do_connectto(self, host, timeout='20'):
        self.close()
        self.news = nntplib.NNTP(host, self.server.port,
                                 timeout=float(timeout))
        return self.about()

    def do_connectssl(self, host='127.0.0.1', timeout='20', context='',
                      user='', password='', flags=''):
        self.close()
        self.news = nntplib.NNTP_SSL(host, self.server.port, user or None,
                                     password or None, self.context(context),
                                     'r' in flags, 'n' in flags,
                                     float(timeout))
        return self.about()

    def do_about(self):
        return self.about()

    def do_debug(self, level):
        self.news.set_debuglevel(int(level))

    def do_exit(self):
        self.news.__exit__()
        return 'open' if hasattr(self.news, 'file') else 'closed'

    def do_login(self, user='', password='', netrc=''):
        self.news.login(user or None, password or None, netrc != '')

    def do_signedin(self):
        self.news.authenticated = True

    def do_tls(self, context=''):
        self.news.starttls(self.context(context))

    def do_home(self, *lines):
        """a home directory, with a .netrc if there are lines"""
        os.environ['HOME'] = home = tempfile.mkdtemp()
        if lines:
            name = os.path.join(home, '.netrc')
            with open(name, 'w') as f:
                f.write('\n'.join(lines))
            os.chmod(name, 0o600)

    def do_to(self, verb, *args):
        """the command with its lines written to a file"""
        self.to = io.BytesIO()
        try:
            r = getattr(self, 'do_' + verb)(*args)
        finally:
            to, self.to = self.to, None
        return '%s %r' % (r, to.getvalue())

    def do_newgroups(self, *date):
        return self.news.newgroups(self.date(date), file=self.to)

    def do_newnews(self, group, *date):
        return self.news.newnews(group, self.date(date), file=self.to)

    def date(self, date):
        date = [int(d) for d in date]
        if len(date) == 3:
            return datetime.date(*date)
        return datetime.datetime(*date)

    def do_overrange(self, start, end=''):
        return self.news.over((int(start), int(end) if end else None),
                              file=self.to)

    def do_overid(self, spec):
        return self.news.over(spec, file=self.to)

    def do_over(self):
        return self.news.over(None, file=self.to)

    def parts(self, d):
        return '%d-%d-%d %d:%d:%d' % d.timetuple()[:6]

    def do_date(self):
        resp, d = self.news.date()
        return '%r %s' % (resp, self.parts(d))

    def do_parsedate(self, date='', time=None):
        return self.parts(nntplib._parse_datetime(date, time))

    def do_unparsedate(self, legacy, *date):
        return repr(nntplib._unparse_datetime(self.date(date), legacy == '1'))

    def do_post(self, data=''):
        return self.news.post(data.encode())

    def do_postlines(self, *lines):
        return self.news.post([line.encode() for line in lines])

    def do_postfile(self, data=''):
        return self.news.post(io.BytesIO(data.encode()))

    def do_ihave(self, message_id, data=''):
        return self.news.ihave(message_id, data.encode())

    def do_ihavefile(self, message_id, data=''):
        return self.news.ihave(message_id, io.BytesIO(data.encode()))

    def do_header(self, s=''):
        return repr(nntplib.decode_header(s))

    def do_parsefmt(self, *lines):
        return nntplib._parse_overview_fmt(list(lines))

    def do_parseover(self, extra='', *lines):
        """with extra fields, separated by commas"""
        fmt = nntplib._DEFAULT_OVERVIEW_FMT + [f for f in extra.split(',')
                                               if f]
        return nntplib._parse_overview(list(lines), fmt)

    def __getattr__(self, name):
        if name[3:] in METHODS and name[:3] == 'do_':
            def call(*a):
                kw = {'file': self.to} if self.to else {}
                r = getattr(self.news, name[3:])(*a, **kw)
                return repr(r)
            return call
        raise AttributeError(name)


# '> TEXT' waits for a command and answers with a line, '+ TEXT' sends one
# more, and '@HELLO' is the start of a session.
SCRIPT = r'''
@ Greetings
server
 + 200 news ready
 > 101 capabilities
 + VERSION 2 3
 + IMPLEMENTATION INN  2.5 test
 + READER
 + LIST ACTIVE  NEWSGROUPS
 + LIST again
 + .
connect
getwelcome
getcapabilities
end
server
 + 201 no posting
 > 500 what
connect
about
end
server
 + 201 no posting
 > 480 later
connect
end
server
 +
 > 101 list
 + version 7
 + .
connect
end
server
 + 400 closed
connect
end
server
 + 502 never
connect
end
server
 + hello
connect
end
server
 + 600 hello
connect
end
server
connect
end
server
 send 200 no line end
connect
end
server
 send 200 short\n
 line
 send 101 list\n
 send VERSION 2\n
 send IMPLEMENTATION\n
 send .\n
connect
end
server
 + 200 ready
 > 200 not long
connect
end
server
 + 200 ready
 > 101 list
 + VERSION
 + .
connect
end
server
 + 200 ready
 > 101 list
 + VERSION two
 + .
connect
end
server
 + 200 ready
 > 101 list
 +
 + .
connect
end
server
 + 200 ready
 > 101 list
 + VERSION 2
connect
end
server
 rep 2046 2
 send \r\n
 > 500 no
connectto|127.0.0.1
end
server
 rep 2047 2
 send \r\n
connect
end
server
connectto|127.0.0.1|0
end
server
 pause 600
connectto|127.0.0.1|0.2
end
server
 @HELLO
connectto|localhost
end
@ Reader mode and logging in
server
 @HELLO
 > 201 reader mode
 > 101 list
 + VERSION 2
 + READER
 + .
connect|||r
end
server
 + 200 ready
 > 101 list
 + READER
 + .
connect|||r
end
server
 @HELLO
 > 500 what
 > 101 list
 + VERSION 2
 + .
connect|||r
end
server
 @HELLO
 > 400 not now
connect|||r
end
server
 @HELLO
 > 480 first log in
 > 381 password
 > 281 welcome
 > 101 list
 + VERSION 3
 + .
 > 200 reader mode
 > 101 list
 + VERSION 4
 + READER
 + .
connect|bob|secret|r
end
server
 @HELLO
 > 480 first log in
 > 281 no password
 > 101 list
 + READER
 + .
connect|bob||r
end
server
 @HELLO
 > 480 first log in
connect|||r
about
end
server
 @HELLO
 > 381 password
connect|bob
end
server
 @HELLO
 > 381 password
 > 381 more
connect|bob|secret
end
server
 @HELLO
 > 381 password
 > 481 wrong
connect|bob|secret
end
server
 @HELLO
 > 482 wrong
 > 281 fine
 > 500 no capabilities
 > 281 fine again
 > 101 list
 + .
connect
login
login|bob|x
login|bob|x
about
login|eve
about
signedin
login|bob|x
tls
end
@ Logging in with a netrc (Unix)
server
 @HELLO
connect|||n
end
home
server
 @HELLO
connect|||n
login|||n
end
home|machine 127.0.0.1 login bob password secret|default login anyone password any
server
 @HELLO
 > 381 password
 > 281 fine
 > 101 list
 + .
 > 381 password
 > 281 fine
 > 101 list
 + .
connect|||n
login|eve|x|n
end
home|machine example.com login bob password secret
server
 @HELLO
connect|||n
end
home|default login anyone password any
server
 @HELLO
 > 281 fine
 > 101 list
 + .
connect||ignored|n
end
home
@ Groups
server
 @HELLO
 > 231 new groups
 + a.b 5 1 y
 + c.d  7  2 n
 + .
 > 231 none
 + .
 > 231 bad
 + a.b 5
 + .
 > 231 bad
 + a b c d e
 + .
 > 231 bad
 + a b c
 + .
 > 231 bad
 + a
 + .
 > 231 bad
 +
 + .
 > 215 groups
 + ..a 1 2 m
 + .
 > 215 groups
 + a 1 2 =b
 + .
 > 503 not kept
 > 215 groups
 + a 1 2 y
 + ..b
 + .
connect
newgroups|2024|2|3
newgroups|1999|12|31|23|59|58
newgroups|2024|2|3
newgroups|2024|2|3
newgroups|2024|2|3
newgroups|2024|2|3
newgroups|2024|2|3
list
list|a.*
list
to|list|b.*
end
server
 + 200 old
 > 500 what
 > 231 new groups
 + .
 > 230 news
 + .
connect
newgroups|2024|2|3
newnews|a|1999|12|31|1|2|3
end
server
 @HELLO
 > 230 news
 + <1@x>
 + <2@x>
 + .
 > 230 news
 + <1@x>
 + .
 > 200 wrong
 > 435 no
connect
newnews|a|2024|2|3
to|newnews|*|2024|2|3|4|5|6
newnews|a|2024|2|3
newnews|a|2024|2|3
end
server
 @HELLO
 > 215 descriptions
 + a.b\tThe  group\t
 +   c.d    More
 + lonely
 +
 + a.b again
 + e.f \xc3\xa9 \xe9
 + .
 > 215 descriptions
 + x
 + a.b\t The group
 + c.d none
 + .
 > 215 descriptions
 + .
 > 282 other
 + z z
 + .
 > 282 descriptions
 + a b
 + .
 > 282 other
 + .
 > 282 descriptions
 + .
 > 481 none
connect
descriptions|a.*
description|a.b
description|a.b
descriptions|b
description|b
descriptions|b
end
server
 @HELLO
 > 211 5 1 9 A.Group rest
 > 211 5 1 9
 > 211 5 1
 > 211 5
 > 211
 > 211 x 1 9 a
 > 211 5 1_0 +9 a
 > 211 5 1 y a
 > 215 what
 > 411 no such group
connect
group|a.group
group|Mine
group|Mine
group|Mine
group|Mine
group|Mine
group|Mine
group|Mine
group|Mine
group|Mine
end
@ Articles
server
 @HELLO
 > 223 5 <5@x> status
 > 223 6 <6@x>
 > 223 7 <7@x>
 > 223 4 <4@x>
 > 223 5
 > 223
 > 223 x <5@x>
 > 211 5 <5@x>
 > 420 no article
 > 423 no such number
connect
stat
stat|6
next
last
stat|<5@x>
stat|9
stat
next
last
stat|77
end
server
 @HELLO
 > 220 5 <5@x> article
 + Subject: a
 +
 + ..dot
 + ...dots
 + \xff\xfe
 + .
 > 221 5 <5@x> head
 + Subject: a
 + .
 > 222 5 <5@x> body
 + .
 > 222 5
 + body
 + .
 > 223 5 <5@x>
 > 430 no
 > 220 5 <5@x> article
 send bare\n
 send cr\r\r\n
 send in\rside\r\n
 send .\n
 > 222 5 <5@x> body
 send ..bare\n
 send cr\r\r\n
 send \r\n
 send .\n
 > 221 5 <5@x> head
 + a
 + ..
 + .
 > 220 5 <5@x> article
 rep 3000 x
 + 
connect
article
head|5
body|<5@x>
body
article
article|<6@x>
article
to|body|5
to|head
article
end
server
 @HELLO
 > 100 help
 + commands:
 +   \xc3\xa9
 + .
 > 100 help
 + a
 + .
 > 202 slave
 > 500 slave
 > 100 cut
 + short
connect
help
to|help
slave
slave
help
end
@ Overviews
server
 @HELLO
 > 221 xhdr
 + 5 a subject
 + 6
 + 7  two blanks
 + 8tight
 + <5@x> an id
 +
 + .
 > 221 xhdr
 + 5 a
 + .
 > 500 no
connect
xhdr|subject|5-8
to|xhdr|subject|5
xhdr|subject|<5@x>
end
server
 @HELLO
 > 224 over
 + 5\ta subject\tme\ttoday\t<5@x>\t<4@x>\t1000\t10\tXref: a:5\t
 + 6\t\t\t\t\t\t\t\t\t
 + 7\tshort
 + .
 > 215 format
 + Subject:
 + FROM:
 + Date:
 + Message-ID:
 + References:
 + :bytes
 + :lines
 + Xref:full
 + :Meta:x
 + .
 > 224 over
 + .
 > 224 over
 + 5\ta\tb\tc\td\te\t1\t2\tother: x
 + .
 > 224 over
 + x\ta
 + .
 > 420 no
connect
xover|5|8
xover|5|
xover|5|6
xover|5|6
xover|5|6
end
server
 + 200 ready
 > 101 list
 + OVER MSGID
 + .
 > 224 over
 + 5\ta subject\tme\ttoday\t<5@x>\t<4@x>\t1000\t10\tXref: a:5
 + .
 > 503 no format
 > 224 over
 + 0\ta
 + .
 > 224 over
 + 5\ta
 + .
 > 224 over
 + 5\ta
 + .
connect
overrange|5|8
overid|<5@x>
over
to|overrange|5
end
server
 @HELLO
 > 224 over
 + .
 > 215 format
 + Subject:
 + .
 > 224 over
 + .
 > 215 format
 + Subject:
 + From:
 + Date:
 + Message-ID:
 + References:
 + Lines:
 + Bytes:
 + .
 > 224 over
 + .
 > 415 not now
 > 224 over
 + .
 > 215 format
 + Subject:
 + From:
 + Date:
 + Message-ID:
 + References:
 + Bytes:
 + Lines:
 + .
connect
overrange|5|8
overid|x
over
overrange|5|0
end
@ Dates
server
 @HELLO
 > 111 20240203040506
 > 111 2024020304050
 > 111 20240203040506 x
 > 111
 > 111 20241303040506
 > 111 2024020304050x
 > 112 20240203040506
 > 500 no
connect
date
date
date
date
date
date
date
date
end
@ Posting
server
 @HELLO
 > 340 go
 dot
 + 240 thanks
 > 340 go
 dot
 + 240 thanks
 > 340 go
 dot
 + 441 failed
 > 440 no posting
 > 240 too fast
 > 340 go
 dot
 + 240 thanks
 > 340 go
 dot
connect
post|Subject: a\r\n\r\nbody\n.dot\rcr\r\r\n..\n
postlines|Subject: a||.|b\r\n|c\n\n|d\n\r|x\re
postfile|Subject: a\n\n.dot\ncr\rin\r\n.\nend
post|x
post|x
post
post|x
end
server
 @HELLO
 > 335 go
 dot
 + 235 thanks
 > 335 go
 dot
 + 437 no
 > 435 have it
connect
ihave|<5@x>|a\n.b
ihavefile|<5@x>|a\r\nb
ihave|<5@x>|a
end
@ Leaving
server
 @HELLO
 > 205 bye
connect
quit
quit
date
exit
end
server
 @HELLO
 > 400 no
connect
exit
exit
end
server
 @HELLO
 > 205 bye
connect
exit
end
server
 @HELLO
 line
connect
exit
end
server
 @HELLO
 line
connect
quit
end
@ Debug output
server
 @HELLO
 > 111 20240203040506
 > 100 help
 + it's
 + ..x
 + .
 > 400 \xc3\xa9
 > 205 bye
connect
debug|1
getwelcome
date
debug|2
help
slave
quit
quit
end
@ TLS
tlsserver
 @HELLO
 > 205 bye
connectssl
quit
quit
end
tlsserver
 @HELLO
 > 381 password
 > 281 fine
 > 101 list
 + .
connectssl|localhost|20|check|bob|secret
end
tlsserver
connectssl|localhost|20|strict
end
tlsserver
connectssl|127.0.0.1|20|check
end
server
connectssl|127.0.0.1|0
end
server
 @HELLO
 > 382 go
 tls
 > 101 list
 + VERSION 3
 + .
 > 111 20240203040506
connect
tls
about
tls
date
end
server
 @HELLO
 > 382 go
 tls
 > 101 list
 + .
connectto|localhost
tls|check
end
server
 @HELLO
 > 382 go
 tls
connectto|localhost
tls|strict
quit
end
server
 @HELLO
 > 280 no
 > 580 no
connect
tls
tls
end
@ Headers
header|plain text
header|
header|=?utf-8?q?caf=C3=A9_x?=
header|=?ISO-8859-1?Q?caf=E9?=
header|=?iso-8859-1?B?Y2Fm6Q==?=
header|=?iso-8859-1?b?Y2Fm6Q?=
header|=?iso-8859-1?b?Y2Fm6?=
header|=?iso-8859-1?b?Y?=
header|=?iso-8859-1?b??=
header|=?iso-8859-1?q??=
header|=?utf-8?q?a?= =?utf-8?q?b?=
header|=?utf-8?q?a?= =?latin-1?q?=E9?=
header|=?utf-8?q?a?=  mid  =?utf-8?q?b?=
header|  lead =?utf-8?q?a?= trail  
header|=?utf-8?q?=C3?= =?utf-8?q?=A9?=
header|=?utf-8?q?=C3?=
header|=?utf-8?x?a?= b
header|=?utf-8?q?a
header|=?utf-8?q?a?b?=
header|=??q?a?=
header|=?nope?q?a?=
header|=?utf-8?q?a?=\n =?utf-8?q?b?=\r\n  tail\n more
header|one\ntwo =?utf-8?q?b?=
header|é =?utf-8?q?b?=
header|é alone
header|=?utf-8?q?é?=
header|=?latin-1?q?é=2g=e?=
header|=?utf-8?q?€?=
header|=?x=?utf-8?q?b?=
header|=?utf-8*en?q?a?=
header|=?gb2312?b?1tDOxA==?= name
@ Parsing
parsefmt|Subject:|From:|Date:|Message-ID:|References:|Bytes:|Lines:
parsefmt|Subject|From|Date|Message-ID|References|:bytes|:lines|:x:y:z|Xref:full:er
parsefmt|Subject:|From:|Date:|Message-ID:|References:|Bytes:
parsefmt|From:|Subject:|Date:|Message-ID:|References:|Bytes:|Lines:
parsefmt|Subject:||Date:|Message-ID:|References:|Bytes:|Lines:
parsefmt|:|From:|Date:|Message-ID:|References:|Bytes:|Lines:
parseover||1\ta\tb\tc\td\te\tf\tg\th
parseover|xref,subject,:x|1\ta\tb\tc\td\te\tf\tg\tXREF: h\tSubject: i\tj|2\ta\tb\tc\td\te\tf\tg\t\tsubject: \t
parseover|xref|1\ta\tb\tc\td\te\tf\tg\txref:h
parseover||\ta
parseover|
parseover||
parsedate|20240229235960
parsedate|20240229235959
parsedate|20230229235959
parsedate|20230029235959
parsedate|20230100235959
parsedate|20230101245959
parsedate|20230101236059
parsedate|691231000000
parsedate|701231000000
parsedate|991231000000
parsedate|1000101000000
parsedate|00101000000
parsedate|x
parsedate|
parsedate|240203|040506
parsedate|20240203|0405
parsedate|20240203|040506789
unparsedate|0|2024|2|3
unparsedate|1|2024|2|3
unparsedate|1|1999|12|31|1|2|3
unparsedate|0|999|12|31|11|12|13
unparsedate|1|2000|1|1
@ Audit events
server
 @HELLO
 > 111 20240102030405
audit|nntplib.
connect
date
veto|nntplib.putline
date
audited
end
'''
SCRIPT = re.sub('(?m)^@ ', '= ', SCRIPT)
SCRIPT = SCRIPT.replace(' @HELLO\n', ''' + 200 ready
 > 101 list
 + VERSION 2
 + .
''')
SCRIPT = re.sub('(?m)^ > ', ' line\n + ', SCRIPT)
SCRIPT = re.sub('(?m)^ [+] (.*)$', r' send \1\\r\\n', SCRIPT)
SCRIPT = re.sub('(?m)^ [+]$', r' send \\r\\n', SCRIPT)

if __name__ == '__main__':
    netscript.generate('Nntplib', Runner(sys.argv[1]), SCRIPT)
