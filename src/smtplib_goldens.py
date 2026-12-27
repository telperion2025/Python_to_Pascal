#!/usr/bin/env python3
"""Generate the goldens of units/fpc/Smtplib from real CPython 3.12.

    LIB=.../cpython/Lib python3.12 src/smtplib_goldens.py CERTDIR [-v]

LIB is that of the 3.12 branch: its email package parses addresses
strictly. See netscript.py for the scripts. CERTDIR holds the public test
certificates of CPython (Lib/test/certdata)."""

import re
import ssl
import sys

import netscript

netscript.module('email')
smtplib = netscript.module('smtplib')
import email  # noqa: E402
import email.message  # noqa: E402
import email.policy  # noqa: E402

POLICIES = {'compat32': email.policy.compat32,
            'default': email.policy.default, 'SMTP': email.policy.SMTP,
            'SMTPUTF8': email.policy.SMTPUTF8,
            '7bit': email.policy.default.clone(cte_type='7bit',
                                               max_line_length=40)}

ME = 'me.example.com'


def listed(s):
    """'a;b' to a list; '' is an empty one"""
    return s.split(';') if s else []


class Runner(netscript.Runner):
    smtp = None

    def close(self):
        if self.smtp:
            self.smtp.close()
            self.smtp = None

    def run(self, line):
        r = super().run(line)
        if self.server:
            r = r.replace(str(self.server.port), '<port>')
        # the line of the C source differs from release to release
        r = re.sub(r'_ssl\.c:\d+', '_ssl.c:1000', r)
        return re.sub(r'(?m)^\d\d:\d\d:\d\d\.\d+ ', '<time> ', r)

    def context(self, kind):
        if not kind:
            return None
        if kind == 'check':
            return ssl.create_default_context(
                cafile=netscript.cert_files(self.certdir)[1])
        return ssl.create_default_context()

    def do_connect(self, host='127.0.0.1', timeout='20'):
        self.smtp = smtplib.SMTP(host, self.server.port, ME, float(timeout))
        return 'ok'

    def do_connectssl(self, host='127.0.0.1', timeout='20', context=''):
        self.smtp = smtplib.SMTP_SSL(host, self.server.port, ME,
                                     timeout=float(timeout),
                                     context=self.context(context))
        return 'ok'

    def do_lmtp(self, host='127.0.0.1', timeout='20'):
        self.smtp = smtplib.LMTP(host, self.server.port, ME,
                                 timeout=float(timeout))
        return 'ok'

    def do_lmtppath(self, timeout='20'):
        self.smtp = smtplib.LMTP(self.server.path, 0, ME,
                                 timeout=float(timeout))
        return 'ok'

    def do_new(self, kind='', timeout='20'):
        cls = {'': smtplib.SMTP, 'ssl': smtplib.SMTP_SSL,
               'lmtp': smtplib.LMTP}[kind]
        self.smtp = cls(local_hostname=ME, timeout=float(timeout))
        return 'ok'

    def do_dial(self, host='127.0.0.1'):
        """connect(host, port)"""
        return self.smtp.connect(host, self.server.port)

    def do_dialtext(self, host='127.0.0.1'):
        """connect('host:port')"""
        return self.smtp.connect('%s:%d' % (host, self.server.port))

    def do_dialfrom(self):
        return self.smtp.connect('127.0.0.1', self.server.port,
                                 ('127.0.0.1', 0))

    def do_dialraw(self, host=''):
        return self.smtp.connect(host)

    def do_debug(self, level):
        self.smtp.set_debuglevel(int(level))
        return ''

    def do_state(self):
        s = self.smtp
        return repr((s.helo_resp or b'', s.ehlo_resp or b'', s.does_esmtp,
                     sorted(s.esmtp_features.items()), s.command_encoding,
                     s.sock is None))

    def do_help(self, *a):
        return self.smtp.help(*a)

    def do_mail(self, sender, options=''):
        return self.smtp.mail(sender, listed(options))

    def do_rcpt(self, recip, options=''):
        return self.smtp.rcpt(recip, listed(options))

    def do_databytes(self, msg=''):
        return self.smtp.data(msg.encode('utf-8', 'surrogateescape'))

    def do_needed(self):
        self.smtp.ehlo_or_helo_if_needed()
        return ''

    def do_quietrset(self):
        self.smtp._rset()
        return ''

    def do_login(self, user, password, initial='1'):
        return self.smtp.login(user, password,
                               initial_response_ok=initial == '1')

    def do_auth(self, mechanism, answer, initial='1'):
        """an authobject that prints the challenge; '-' for None"""
        def auth(challenge=None):
            print('challenge', challenge if challenge is not None else '-')
            if challenge is None and answer == '-':
                return None
            return answer
        return self.smtp.auth(mechanism, auth,
                              initial_response_ok=initial == '1')

    def do_starttls(self, context=''):
        return self.smtp.starttls(context=self.context(context))

    def do_sendmail(self, sender, to, msg, mail='', rcpt=''):
        return self.smtp.sendmail(sender, listed(to), msg, listed(mail),
                                  listed(rcpt))

    def do_sendone(self, sender, to, msg):
        return self.smtp.sendmail(sender, to, msg)

    def do_sendbytes(self, sender, to, msg):
        return self.smtp.sendmail(sender, listed(to), msg.encode(
            'utf-8', 'surrogateescape'))

    def do_sendmessage(self, msg, sender='', to='', mail='', rcpt=''):
        m = email.message_from_bytes(msg.encode('utf-8', 'surrogateescape'))
        return self.smtp.send_message(m, sender or None, listed(to) or None,
                                      listed(mail), listed(rcpt))

    def send_parsed(self, policy, text, sender, to, mail, rcpt):
        m = email.message_from_bytes(text.encode('utf-8', 'surrogateescape'),
                                     policy=POLICIES[policy])
        before = m.as_bytes()
        try:
            return self.smtp.send_message(
                m, sender or None, listed(to) or None, listed(mail),
                listed(rcpt))
        finally:
            # the message keeps its blind copies
            assert m.as_bytes() == before

    def do_sendparsed(self, policy, text, sender='', to='', mail='',
                      rcpt=''):
        return self.send_parsed(policy, text, sender, to, mail, rcpt)

    def do_sendbuilt(self, policy, sender, to, bcc='', subject='report'):
        """a message with two bodies and an attachment"""
        m = email.message.EmailMessage(POLICIES[policy])
        m['From'] = sender
        m['To'] = to
        if bcc:
            m['Bcc'] = bcc
        m['Subject'] = subject
        m.set_content('caf\xe9\nFrom here\n.dot\n')
        m.add_alternative('<p>caf\xe9</p>\n', subtype='html')
        m.add_attachment(bytes(range(256)), maintype='application',
                         subtype='octet-stream', filename='d\xe4ta.bin')
        m.set_boundary('=outer')
        m.get_payload(0).set_boundary('=inner')
        return self.smtp.send_message(m)

    def do_exit(self):
        self.smtp.__exit__()
        return ''

    def do_close(self):
        self.smtp.close()
        return ''

    def do_quoteaddr(self, s=''):
        return repr((smtplib.quoteaddr(s), smtplib._addr_only(s)))

    def do_quotedata(self, s=''):
        return repr((smtplib.quotedata(s), smtplib._fix_eols(s),
                     smtplib._quote_periods(s.encode())))

    def __getattr__(self, name):
        if name.startswith('do_'):
            return getattr(self.smtp, name[3:])
        raise AttributeError(name)


# a server that accepts N recipients and a message
def accept(n=1, ehlo='250 mx'):
    return '\n'.join([' send 220 hi\\r\\n', ' line',
                      ' send %s\\r\\n' % ehlo, ' line', ' send 250 ok\\r\\n'] +
                     [' line', ' send 250 ok\\r\\n'] * n +
                     [' line', ' send 354 go\\r\\n', ' dot',
                      ' send 250 done\\r\\n'])


SCRIPT = r'''
= a session
server
 send 220 mx.example.com ESMTP ready\r\n
 line
 send 250-mx greets you\r\n250-SIZE 1000\r\n250-8BITMIME\r\n250 HELP\r\n
 line
 send 250 ok\r\n
 line
 send 251 will forward\r\n
 line
 send 354 go on\r\n
 dot
 send 250 queued\r\n
 line
 send 252 cannot vrfy\r\n
 line
 send 250-a@b\r\n250 c@d\r\n
 line
 send 214-help\r\n214 yourself\r\n
 line
 send 214 on mail\r\n
 line
 send 250 ok\r\n
 line
 send 250 flushed\r\n
 line
 send 502 no\r\n
 line
 send 221 bye\r\n
connect
state
ehlo
state
mail|a@b|size=10;BODY=8BITMIME
rcpt|Some One <c@d>|NOTIFY=NEVER
data|.one\n..two\rthree\r\n\n.
verify|"A, B" <a@b>
expn|staff
help
help|mail
noop
rset
docmd|XYZ|1 2
quit
state
noop
end

= replies
server
 send 220 \r\n
 line
 send 250\r\n
 line
 send 250-a\r\n250-b\n250\tc  \r\n
 line
 send abc def\r\n
 line
 send 25\r\n
 line
 send 250-x\r\nyyy-z\r\n
 line
 send -1 2-x\r\n
 line
 send 1_2 x\r\n
 line
 send 250-\xff\x00\r\n250\r\n
 line
 send \r\n
connect
noop
noop
noop
noop
noop
noop
noop
noop
noop
noop
state
end

= greetings that refuse
server
 send 554 no\r\n
connect
end
server
 send 421-too\r\n421 busy\r\n
connect
end
server
 send hello\r\n
connect
end
server
 pause 1
connect
end
server
 rep 8193 x
connect
end

= the longest line
server
 send 220 \r\n
 line
 send 250\x20
 rep 8186 x
 send \r\n
 line
 send 250\x20
 rep 8187 x
 send \r\n
connect
databytes|x
rset
noop
end

= ehlo refused, then helo
server
 send 220 hi\r\n
 line
 send 500 what\r\n
 line
 send 250 fine\r\n
 line
 send 250 ok\r\n
connect
needed
needed
state
mail|a@b|size=1
end
= ehlo and helo refused
server
 send 220 hi\r\n
 line
 send 500 what\r\n
 line
 send 501 no\r\n
connect
needed
state
end
= a server that leaves at ehlo
server
 send 220 hi\r\n
 line
connect
ehlo
state
ehlo
end
= an empty reply to ehlo
server
 send 220 hi\r\n
 line
 send \r\n
connect
ehlo
end

= extensions
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250-AUTH=PLAIN LOGIN\r\n250-auth cram-md5\r\n250-AUTH PLAIN\r\n250-x-Y-z  a  b \r\n250--no\r\n250-SIZE\r\n250-SIZE 5\r\n250- x\r\n250-a_b c\r\n250-A\xa0b\xa0\r\n250-\xe9 x\r\n250-AuTh=\r\n250 last=1\r\n
 line
 send 250 only the greeting\r\n
connect
ehlo|other.example
state
has_extn|SIZE
has_extn|nothing
helo
ehlo
state
end

= newlines in commands
server
 send 220 hi\r\n
connect
docmd|a\nb
docmd|a|b\r\nc
mail|a@b\r\nx
helo|x\ny
end

= addresses
server
 send 220 hi\r\n
connect
quoteaddr|a@b
quoteaddr|A B <a@b>
quoteaddr|<a@b>
quoteaddr| <a@b@c>
quoteaddr|a@b@c
quoteaddr|
quoteaddr|<>
quoteaddr|nobody
quoteaddr|two words
quoteaddr|a@b, c@d
quoteaddr|x <y> z <w>
quotedata|
quotedata|.
quotedata|a\n.b\r\n..c\r.d\n\r\r\n.
quotedata|a.b\n
end

= encodings
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 SMTPUTF8\r\n
 line
 send 250 ok\r\n
 line
 send 250 ok\r\n
 line
 send 250 ok\r\n
connect
mail|\xc3\xa9@b|SMTPUTF8
ehlo
mail|\xc3\xa9@b
mail|\xc3\xa9@b|smtputf8;x
state
rcpt|\xc3\xa9@c
rset
state
data|\xc3\xa9
end
= SMTPUTF8 not offered
server
 send 220 hi\r\n
 line
 send 250 mx\r\n
connect
ehlo
mail|a@b|SMTPUTF8
end

= data refused, and a str that is not ascii
server
 send 220 hi\r\n
 line
 send 503 no\r\n
 line
 send 354 go\r\n
connect
data|x
data|\xc3\xa9
end

= bytes as data
server
 send 220 hi\r\n
 line
 send 354 go\r\n
 dot
 send 250 ok\r\n
 line
 send 354 go\r\n
 dot
 send 250 ok\r\n
 line
 send 354 go\r\n
 dot
 send 550 bad\r\n
connect
databytes|a\nb\r.\n.c\xff\r\n
databytes|
databytes|x\n
end

= login, plain
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 AUTH PLAIN LOGIN\r\n
 line
 send 235 welcome\r\n
connect
login|user|secret
end
= login, plain without an initial response
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 AUTH PLAIN\r\n
 line
 send 334\r\n
 line
 send 503 already\r\n
connect
login|user|secret|0
end
= login, login
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 AUTH LOGIN\r\n
 line
 send 334 UGFzc3dvcmQ6\r\n
 line
 send 235 welcome\r\n
connect
login|user|secret
end
= login, login without an initial response
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 AUTH=LOGIN\r\n
 line
 send 334 VXNlcm5hbWU6\r\n
 line
 send 334 UGFzc3dvcmQ6\r\n
 line
 send 235 welcome\r\n
connect
login|user|secret|0
end
= login, cram-md5
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 AUTH LOGIN CRAM-MD5\r\n
 line
 send 334 PENCeUxFREJoU0NnbmhNWitOMjNGNndAZWx3b29kLmlubm9zb2Z0LmNvbT4=\r\n
 line
 send 235 welcome\r\n
connect
login|user|secret
end
= login, all methods fail
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 AUTH LOGIN PLAIN X CRAM-MD5\r\n
 line
 send 535 one\r\n
 line
 send 535 two\r\n
 line
 send 535 three\r\n
connect
login|user|secret
end
= login, the second method works
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 AUTH PLAIN CRAM-MD5\r\n
 line
 send 535 one\r\n
 line
 send 235 two\r\n
connect
login|user|secret
end
= login, no method, no extension, no ascii
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 AUTH plain GSSAPI\r\n
 line
 send 250 mx\r\n
 line
 send 250-mx\r\n250 AUTH PLAIN\r\n
connect
login|user|secret
ehlo
login|user|secret
ehlo
login|us\xc3\xa9r|secret
end
= login, challenges without end
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 AUTH LOGIN\r\n
 line
 send 334 YQ==\r\n
 line
 send 334 YQ==\r\n
 line
 send 334 YQ==\r\n
 line
 send 334 YQ==\r\n
 line
 send 334 YQ==\r\n
 line
 send 334 YQ==\r\n
connect
login|user|secret
end
= auth with an own authobject
server
 send 220 hi\r\n
 line
 send 334 aGVsbG8=\r\n
 line
 send 235 ok\r\n
 line
 send 334 !aG VsbG8=\r\n
 line
 send 500 no\r\n
 line
 send 334 a\r\n
connect
auth|x-Own|-
auth|own|an answer that is longer than fifty-seven bytes, which is where base64 lines end
auth|own|x
end

= sendmail
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 SIZE\r\n
 line
 send 250 ok\r\n
 line
 send 250 ok\r\n
 line
 send 550 unknown\r\n
 line
 send 251 ok\r\n
 line
 send 354 go\r\n
 dot
 send 250 done\r\n
connect
sendmail|a@b|c@d;e@f;g@h|Subject: x\n\n.hi\n|BODY=7BIT|NOTIFY=NEVER
end
= sendmail over plain smtp, one recipient
server
 send 220 hi\r\n
 line
 send 500 what\r\n
 line
 send 250 mx\r\n
 line
 send 250 ok\r\n
 line
 send 250 ok\r\n
 line
 send 354 go\r\n
 dot
 send 250 done\r\n
connect
sendone|a@b|c@d|x
end
= sendmail of bytes
server
@ACCEPT1@
connect
sendbytes|a@b|c@d|a\nb\xff
end
= sendmail, not ascii
server
 send 220 hi\r\n
 line
 send 250 mx\r\n
connect
sendmail|a@b|c@d|\xc3\xa9
end
= sendmail, the sender refused
server
 send 220 hi\r\n
 line
 send 250 mx\r\n
 line
 send 550 not you\r\n
 line
 send 250 reset\r\n
connect
sendmail|a@b|c@d|x
state
end
= sendmail, the sender refused and the server gone
server
 send 220 hi\r\n
 line
 send 250 mx\r\n
 line
 send 550 not you\r\n
 line
connect
sendmail|a@b|c@d|x
state
end
= sendmail, the sender refused with 421
server
 send 220 hi\r\n
 line
 send 250 mx\r\n
 line
 send 421 closing\r\n
connect
sendmail|a@b|c@d|x
state
end
= sendmail, all recipients refused
server
 send 220 hi\r\n
 line
 send 250 mx\r\n
 line
 send 250 ok\r\n
 line
 send 550 one\r\n
 line
 send 551 two\r\n
 line
 send 250 reset\r\n
connect
sendmail|a@b|c@d;e'f@g|x
end
= sendmail, a recipient refused twice
server
 send 220 hi\r\n
 line
 send 250 mx\r\n
 line
 send 250 ok\r\n
 line
 send 550 one\r\n
 line
 send 551 two\r\n
 line
 send 354 go\r\n
 dot
 send 250 ok\r\n
connect
sendmail|a@b|c@d;c@d|x
end
= sendmail, no recipients
server
 send 220 hi\r\n
 line
 send 250 mx\r\n
 line
 send 250 ok\r\n
 line
 send 250 reset\r\n
connect
sendmail|a@b||x
end
= sendmail, 421 at a recipient
server
 send 220 hi\r\n
 line
 send 250 mx\r\n
 line
 send 250 ok\r\n
 line
 send 250 ok\r\n
 line
 send 421 closing\r\n
connect
sendmail|a@b|c@d;e@f;g@h|x
state
end
= sendmail, the message refused
server
 send 220 hi\r\n
 line
 send 250 mx\r\n
 line
 send 250 ok\r\n
 line
 send 250 ok\r\n
 line
 send 354 go\r\n
 dot
 send 554 spam\r\n
 line
 send 250 reset\r\n
connect
sendmail|a@b|c@d|x
state
end
= sendmail, 421 after the message
server
 send 220 hi\r\n
 line
 send 250 mx\r\n
 line
 send 250 ok\r\n
 line
 send 250 ok\r\n
 line
 send 354 go\r\n
 dot
 send 421 closing\r\n
connect
sendmail|a@b|c@d|x
state
end

= send_message
server
@ACCEPT4@
connect
sendmessage|From: Alice <alice@x.org>\r\nTo: bob@y.org, "C, D" <cd@y.org>\r\nCc: dave@y.org\r\nBCC: secret@y.org\r\nSubject: hi\r\n\r\nFrom here\r\n.dot\r\nend
end
= send_message, Sender and given recipients
server
@ACCEPT1@
connect
sendmessage|From: a@x, b@x\nSender: s@x\nTo: t@x\nBcc: u@x\n\nbody\n||v@x
end
= send_message, given sender
server
@ACCEPT1@
connect
sendmessage|From: a@x\nTo: t@x\n\nbody\n|me@x
end
= send_message, resent
server
@ACCEPT3@
connect
sendmessage|From: a@x\nTo: t@x\nBcc: u@x\nResent-Date: Mon\nResent-From: r@x\nResent-To: rt@x\nResent-Cc: rc@x\nResent-Bcc: rb@x\n\nbody
end
= send_message, resent twice, or without From
server
 send 220 hi\r\n
 line
 send 250 mx\r\n
 line
 send 550 who\r\n
 line
 send 250 reset\r\n
connect
sendmessage|From: a@x\nTo: t@x\nResent-Date: Mon\nResent-Date: Tue\n\nbody
sendmessage|To: t@x\n\nbody
end
= send_message, a malformed list
server
@ACCEPT1@
connect
sendmessage|From: a@x\nTo: b@x <c@x>\n\nbody
end
= send_message, long headers
server
@ACCEPT1@
connect
sendmessage|From: a@x\nTo: b@x\nSubject: a long subject that goes on and on, with a comma; and a semicolon, and more words than fit on one line of 78\nX-One: aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\nX-Two: bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb cc\tdd  ee\nX-Tab: ttttttttttttttttttttttttttttt\ttttttttttttttttttttttttttttttttttttttttttt\ttttttttttttttt\ttttttt\nX-Folded: one\n two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen\n\tlast\nX-Semi: a=1; b=2; c=3; d=4; e=5; f=6; g=7; h=8; i=9; j=10; k=11; l=12; m=13; n=14; o=15; p=16\nX-Raw: \xe9 raw bytes are not folded at all, however long the line of the header happens to become, see\n\nbody\rwith\r\nall\nline ends
end
= send_message, addresses that are not ascii
server
 send 220 hi\r\n
 line
 send 250 mx\r\n
connect
sendmessage|From: a@x\n\nbody|\xc3\xa9@x|b@x
end

= send_message, messages with parts
server
@ACCEPT3@
connect
sendparsed|compat32|From: A <a@x>\nTo: b@x, C <c@x>\nBcc: d@x\nSubject: parts\nContent-Type: multipart/mixed; boundary="BB"\n\npreamble\n--BB\nContent-Type: multipart/alternative; boundary=CC\n\n--CC\n\nFrom one\n.two\n--CC\nContent-Type: text/html\n\n<p>x\n--CC--\n\n--BB\nContent-Type: message/rfc822\n\nFrom: in@x\nBcc: inner@x\n\ninner\n--BB\nContent-Type: application/octet-stream\nContent-Transfer-Encoding: base64\nContent-Disposition: attachment; filename="a b.bin"\n\nAAEC\n--BB--\nepilogue
end
server
@ACCEPT3@
connect
sendparsed|default|From: A <a@x>\nTo: b@x, C <c@x>\nBcc: d@x\nSubject: parts\nContent-Type: multipart/mixed; boundary="BB"\n\npreamble\n--BB\nContent-Type: multipart/alternative; boundary=CC\n\n--CC\n\nFrom one\n.two\n--CC\nContent-Type: text/html\n\n<p>x\n--CC--\n\n--BB\nContent-Type: message/rfc822\n\nFrom: in@x\nBcc: inner@x\n\ninner\n--BB\nContent-Type: application/octet-stream\nContent-Transfer-Encoding: base64\nContent-Disposition: attachment; filename="a b.bin"\n\nAAEC\n--BB--\nepilogue
end
server
@ACCEPT3@
connect
sendparsed|SMTP|From: A <a@x>\nTo: b@x, C <c@x>\nBcc: d@x\nSubject: parts\nContent-Type: multipart/mixed; boundary="BB"\n\npreamble\n--BB\nContent-Type: multipart/alternative; boundary=CC\n\n--CC\n\nFrom one\n.two\n--CC\nContent-Type: text/html\n\n<p>x\n--CC--\n\n--BB\nContent-Type: message/rfc822\n\nFrom: in@x\nBcc: inner@x\n\ninner\n--BB\nContent-Type: application/octet-stream\nContent-Transfer-Encoding: base64\nContent-Disposition: attachment; filename="a b.bin"\n\nAAEC\n--BB--\nepilogue
end
server
@ACCEPT3@
connect
sendparsed|SMTPUTF8|From: A <a@x>\nTo: b@x, C <c@x>\nBcc: d@x\nSubject: parts\nContent-Type: multipart/mixed; boundary="BB"\n\npreamble\n--BB\nContent-Type: multipart/alternative; boundary=CC\n\n--CC\n\nFrom one\n.two\n--CC\nContent-Type: text/html\n\n<p>x\n--CC--\n\n--BB\nContent-Type: message/rfc822\n\nFrom: in@x\nBcc: inner@x\n\ninner\n--BB\nContent-Type: application/octet-stream\nContent-Transfer-Encoding: base64\nContent-Disposition: attachment; filename="a b.bin"\n\nAAEC\n--BB--\nepilogue
end
server
@ACCEPT3@
connect
sendparsed|7bit|From: A <a@x>\nTo: b@x, C <c@x>\nBcc: d@x\nSubject: parts\nContent-Type: multipart/mixed; boundary="BB"\n\npreamble\n--BB\nContent-Type: multipart/alternative; boundary=CC\n\n--CC\n\nFrom one\n.two\n--CC\nContent-Type: text/html\n\n<p>x\n--CC--\n\n--BB\nContent-Type: message/rfc822\n\nFrom: in@x\nBcc: inner@x\n\ninner\n--BB\nContent-Type: application/octet-stream\nContent-Transfer-Encoding: base64\nContent-Disposition: attachment; filename="a b.bin"\n\nAAEC\n--BB--\nepilogue
end
server
@ACCEPT1@
connect
sendmessage|From: a@x\nTo: b@x\nContent-Type: multipart/mixed; boundary="BB"\n\npreamble\n--BB\nContent-Type: multipart/alternative; boundary=CC\n\n--CC\n\nFrom one\n.two\n--CC\nContent-Type: text/html\n\n<p>x\n--CC--\n\n--BB\nContent-Type: message/rfc822\n\nFrom: in@x\nBcc: inner@x\n\ninner\n--BB\nContent-Type: application/octet-stream\nContent-Transfer-Encoding: base64\nContent-Disposition: attachment; filename="a b.bin"\n\nAAEC\n--BB--\nepilogue
end
= send_message, policies
server
@ACCEPT1@
connect
sendparsed|compat32|From: a@x\nTo: "L, M" <b@x>\nSubject: a long subject that goes on and on, with a comma; and a semicolon, and more words than fit on one line of 78\nX-Eight: caf\xc3\xa9 and \xe9\nContent-Type: text/plain; charset=utf-8\nContent-Transfer-Encoding: 8bit\n\ncaf\xc3\xa9\nFrom me\n
end
server
@ACCEPT1@
connect
sendparsed|default|From: a@x\nTo: "L, M" <b@x>\nSubject: a long subject that goes on and on, with a comma; and a semicolon, and more words than fit on one line of 78\nX-Eight: caf\xc3\xa9 and \xe9\nContent-Type: text/plain; charset=utf-8\nContent-Transfer-Encoding: 8bit\n\ncaf\xc3\xa9\nFrom me\n
end
server
@ACCEPT1@
connect
sendparsed|SMTP|From: a@x\nTo: "L, M" <b@x>\nSubject: a long subject that goes on and on, with a comma; and a semicolon, and more words than fit on one line of 78\nX-Eight: caf\xc3\xa9 and \xe9\nContent-Type: text/plain; charset=utf-8\nContent-Transfer-Encoding: 8bit\n\ncaf\xc3\xa9\nFrom me\n
end
server
@ACCEPT1@
connect
sendparsed|SMTPUTF8|From: a@x\nTo: "L, M" <b@x>\nSubject: a long subject that goes on and on, with a comma; and a semicolon, and more words than fit on one line of 78\nX-Eight: caf\xc3\xa9 and \xe9\nContent-Type: text/plain; charset=utf-8\nContent-Transfer-Encoding: 8bit\n\ncaf\xc3\xa9\nFrom me\n
end
server
@ACCEPT1@
connect
sendparsed|7bit|From: a@x\nTo: "L, M" <b@x>\nSubject: a long subject that goes on and on, with a comma; and a semicolon, and more words than fit on one line of 78\nX-Eight: caf\xc3\xa9 and \xe9\nContent-Type: text/plain; charset=utf-8\nContent-Transfer-Encoding: 8bit\n\ncaf\xc3\xa9\nFrom me\n
end
server
@ACCEPT5@
connect
sendparsed|default|Sender: s@x\nFrom: a@x, b@x\nTo: team: t1@x, t2@x;, u@x\nCc: \nbCC: v@x\n\nbody\n
end
server
@ACCEPT3@
connect
sendparsed|SMTP|From: a@x\nTo: t@x\nResent-Date: Mon, 1 Jan 2024 10:00:00 +0000\nResent-Sender: rs@x\nResent-From: r@x\nResent-To: rt@x\nResent-Bcc: rb@x, rd@x\n\nbody
end
server
@ACCEPT1@
connect
sendparsed|default|From: a@x\nTo: t@x\n\nbody|me@x|you@x|size=9|notify=never
end
= send_message, letters that are not ascii
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 SMTPUTF8\r\n
connect
sendparsed|compat32|From: a@x\nTo: b@x\n\nx|\xc3\xa9@x
end
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 SMTPUTF8\r\n
 line
 send 250 ok\r\n
 line
 send 250 ok\r\n
 line
 send 250 ok\r\n
 line
 send 354 go\r\n
 dot
 send 250 done\r\n
connect
sendparsed|default|From: J\xc3\xbcrgen <\xc3\xbc@x>\nTo: b@x\nBcc: \xc3\xa9@x\nSubject: \xc3\xbc\nContent-Type: multipart/mixed; boundary="BB"\n\npreamble\n--BB\nContent-Type: multipart/alternative; boundary=CC\n\n--CC\n\nFrom one\n.two\n--CC\nContent-Type: text/html\n\n<p>x\n--CC--\n\n--BB\nContent-Type: message/rfc822\n\nFrom: in@x\nBcc: inner@x\n\ninner\n--BB\nContent-Type: application/octet-stream\nContent-Transfer-Encoding: base64\nContent-Disposition: attachment; filename="a b.bin"\n\nAAEC\n--BB--\nepilogue|||size=1
end
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 SMTPUTF8\r\n
 line
 send 250 ok\r\n
 line
 send 250 ok\r\n
 line
 send 250 ok\r\n
 line
 send 354 go\r\n
 dot
 send 250 done\r\n
connect
sendparsed|SMTP|From: J\xc3\xbcrgen <\xc3\xbc@x>\nTo: b@x\nBcc: \xc3\xa9@x\nSubject: \xc3\xbc\nContent-Type: multipart/mixed; boundary="BB"\n\npreamble\n--BB\nContent-Type: multipart/alternative; boundary=CC\n\n--CC\n\nFrom one\n.two\n--CC\nContent-Type: text/html\n\n<p>x\n--CC--\n\n--BB\nContent-Type: message/rfc822\n\nFrom: in@x\nBcc: inner@x\n\ninner\n--BB\nContent-Type: application/octet-stream\nContent-Transfer-Encoding: base64\nContent-Disposition: attachment; filename="a b.bin"\n\nAAEC\n--BB--\nepilogue|||size=1
end
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 SMTPUTF8\r\n
 line
 send 250 ok\r\n
 line
 send 250 ok\r\n
 line
 send 250 ok\r\n
 line
 send 354 go\r\n
 dot
 send 250 done\r\n
connect
sendparsed|SMTPUTF8|From: J\xc3\xbcrgen <\xc3\xbc@x>\nTo: b@x\nBcc: \xc3\xa9@x\nSubject: \xc3\xbc\nContent-Type: multipart/mixed; boundary="BB"\n\npreamble\n--BB\nContent-Type: multipart/alternative; boundary=CC\n\n--CC\n\nFrom one\n.two\n--CC\nContent-Type: text/html\n\n<p>x\n--CC--\n\n--BB\nContent-Type: message/rfc822\n\nFrom: in@x\nBcc: inner@x\n\ninner\n--BB\nContent-Type: application/octet-stream\nContent-Transfer-Encoding: base64\nContent-Disposition: attachment; filename="a b.bin"\n\nAAEC\n--BB--\nepilogue|||size=1
end
server
 send 220 hi\r\n
 line
 send 250 mx\r\n
connect
sendparsed|default|From: a@x\nTo: \xc3\xa9@x\n\nx
sendparsed|default|From: a@x\nTo: b@x\nResent-Date: x\nResent-Date: y\n\nx
sendparsed|default|To: b@x\n\nx|a@x|\xc3\xa9@x
end
= send_message, a built message
server
@ACCEPT2@
connect
sendbuilt|default|a@x|b@x|c@x
end
server
@ACCEPT2@
connect
sendbuilt|SMTP|a@x|b@x|c@x
end
server
@ACCEPT2@
connect
sendbuilt|SMTPUTF8|a@x|b@x|c@x
end
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 SMTPUTF8\r\n
 line
 send 250 ok\r\n
 line
 send 250 ok\r\n
 line
 send 354 go\r\n
 dot
 send 250 done\r\n
connect
sendbuilt|SMTPUTF8|\xc3\xa9@x|b@x||caf\xc3\xa9
end
= what debugging prints
server
 send 220 hi\r\n
 line
 send 250 mx\r\n
 line
 send 250 ok\r\n
 line
 send 250 ok\r\n
 line
 send 354 go\r\n
 dot
 send 250 done\r\n
 line
 send 250-\xe9\r\n250 it's\r\n
 line
 send 250 ok\r\n
new
debug|1
dial|localhost
sendmail|a@b|c@d|\n.x
noop
debug|2
noop
end
= connecting with debugging
server
 send 220 hi\r\n
new
debug|1
dialfrom
end

= connecting later
server
 send 220 hi\r\n
 line
 send 221 bye\r\n
 accept
 send 554 not now\r\n
 line
 send 250 ok\r\n
new
noop
state
dialtext
quit
dial
noop
end
= hosts and ports
new
dialraw|localhost:abc
dialraw|localhost:
end

= leaving the with block
server
 send 220 hi\r\n
 line
 send 221 bye\r\n
connect
exit
state
end
server
 send 220 hi\r\n
 line
 send 500 no\r\n
connect
exit
state
end
server
 send 220 hi\r\n
 line
connect
exit
state
end

= a quiet reset
server
 send 220 hi\r\n
connect
quietrset
state
end

= timeouts
server
 send 220 hi\r\n
 eof
connect|127.0.0.1|0.2
noop
state
end
server
 pause 1
connect|127.0.0.1|0
end
server
 eof
connect|127.0.0.1|0.2
end

= STARTTLS
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 STARTTLS\r\n
 line
 send 220 go\r\n
 tls
 line
 send 250-mx\r\n250 AUTH PLAIN\r\n
 line
 send 235 ok\r\n
 line
 send 221 bye\r\n
connect|localhost
starttls
state
starttls
login|u|p
quit
end
= STARTTLS with a checked certificate
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 STARTTLS\r\n
 line
 send 220 go\r\n
 tls
 line
 send 250 ok\r\n
connect|localhost
starttls|check
noop
end
= STARTTLS and a certificate for another name
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 STARTTLS\r\n
 line
 send 220 go\r\n
 tls
connect|127.0.0.1
starttls|check
end
= STARTTLS not offered, and refused
server
 send 220 hi\r\n
 line
 send 250 mx\r\n
 line
 send 250-mx\r\n250 STARTTLS\r\n
 line
 send 454 not now\r\n
connect
starttls
ehlo
starttls
state
end
= STARTTLS without a name to check
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 STARTTLS\r\n
 line
 send 220 go\r\n
new
dial
starttls
end

= SMTP_SSL
tlsserver
 send 220 hi\r\n
 line
 send 250 mx\r\n
 line
 send 221 bye\r\n
connectssl|localhost
ehlo
quit
end
= SMTP_SSL with a checked certificate
tlsserver
 send 220 hi\r\n
 line
 send 221 bye\r\n
connectssl|localhost|20|check
quit
end
= SMTP_SSL and a certificate for another name
tlsserver
 send 220 hi\r\n
connectssl|127.0.0.1|20|check
end
= SMTP_SSL without blocking
server
 pause 1
connectssl|localhost|0
end
= SMTP_SSL without a name to check
server
 pause 1
new|ssl
debug|1
dial|localhost
end

= LMTP
server
 send 220 hi\r\n
 line
 send 250-mx\r\n250 SIZE\r\n
 line
 send 221 bye\r\n
lmtp
ehlo
quit
end
= LMTP without a host
new|lmtp
dialraw|
end
= LMTP (Unix)
unixserver
 send 220 hi\r\n
 line
 send 250 mx\r\n
 line
 send 250 ok\r\n
 line
 send 250 ok\r\n
 line
 send 354 go\r\n
 dot
 send 250 done\r\n
lmtppath
sendmail|a@b|c@d|x
end
unixserver
 send 554 no\r\n
lmtppath
end
= LMTP, no such socket (Unix)
new|lmtp
debug|1
dialraw|/no/such/socket
end
new|lmtp|0
dialraw|/no/such/socket
end
= audit events
server
 send 220 hi\r\n
 line
 send 250 hello\r\n
 line
 send 250 ok\r\n
 line
 send 250 ok\r\n
 line
 send 354 go on\r\n
 dot
 send 250 queued\r\n
 line
 send 221 bye\r\n
audit|smtplib.
connect
helo|me
mail|a@b
rcpt|c@d
data|text's\r\n
veto|smtplib.send
noop
audited
quit
end
'''
for _n in 1, 2, 3, 4, 5:
    SCRIPT = SCRIPT.replace('@ACCEPT%d@' % _n, accept(_n))

if __name__ == '__main__':
    netscript.generate('Smtplib', Runner(sys.argv[1]), SCRIPT)
