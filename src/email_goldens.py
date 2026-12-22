"""Goldens of units/fpc/Email from CPython 3.12.13.

    /opt/py312/bin/python3.12 -u src/email_goldens.py [-v]

The steps are those of netscript, "verb|argument|...", with the answer of
real CPython. An argument is a str (its bytes decoded from UTF-8 with
surrogateescape) unless the verb says bytes. "-" stands for None. A
defect is shown by its class name."""

import re

import netscript

from email import (base64mime, charset, errors, header, quoprimime,  # noqa
                   utils, _encoded_words as ew, _parseaddr)


def opt(s):
    return None if s == '-' else s


def data_of(s):
    return s.encode('utf-8', 'surrogateescape')


def names(defects):
    return '[' + ', '.join(type(d).__name__ for d in defects) + ']'


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__(None)
        self.h = None

    def error(self, e):
        return re.sub(r' at 0x[0-9a-f]+', '', '%s: %s' % (type(e).__name__, e))

    # ---- charset

    def do_charset(self, name=''):
        c = charset.Charset(name)
        be = c.body_encoding
        try:
            gbe = c.get_body_encoding()
            gbe = gbe if isinstance(gbe, str) else gbe.__name__
        except AssertionError:
            gbe = 'AssertionError'
        return ('input=%r header=%r body=%r output=%r incodec=%r '
                'outcodec=%r body_encoding=%s output_charset=%r repr=%r' % (
                    c.input_charset, c.header_encoding, be, c.output_charset,
                    c.input_codec, c.output_codec, gbe,
                    c.get_output_charset(), repr(c)))

    def do_cheq(self, name='', other=''):
        return repr(charset.Charset(name) == other)

    def do_chenc(self, name='', text=''):
        return repr(charset.Charset(name).header_encode(text))

    def do_chlines(self, name='', text='', first='', rest=''):
        def gen():
            yield int(first)
            while True:
                yield int(rest)
        return repr(charset.Charset(name).header_encode_lines(text, gen()))

    def do_chbody(self, name='', text=''):
        return repr(charset.Charset(name).body_encode(text))

    # ---- base64mime and quoprimime

    def do_b64hlen(self, b=''):
        return repr(base64mime.header_length(data_of(b)))

    def do_b64henc(self, b='', cs='iso-8859-1'):
        return repr(base64mime.header_encode(data_of(b), cs))

    def do_b64body(self, b='', maxlinelen='76', eol='\n'):
        return repr(base64mime.body_encode(data_of(b), int(maxlinelen), eol))

    def do_b64dec(self, s=''):
        return repr(base64mime.decode(s))

    def do_qphlen(self, b=''):
        return repr(quoprimime.header_length(data_of(b)))

    def do_qpblen(self, b=''):
        return repr(quoprimime.body_length(data_of(b)))

    def do_qpcheck(self, n=''):
        n = int(n)
        return repr((quoprimime.header_check(n), quoprimime.body_check(n)))

    def do_qphenc(self, b='', cs='iso-8859-1'):
        return repr(quoprimime.header_encode(data_of(b), cs))

    def do_qpbody(self, s='', maxlinelen='76', eol='\n'):
        return repr(quoprimime.body_encode(s, int(maxlinelen), eol))

    def do_qpdec(self, s='', eol='\n'):
        return repr(quoprimime.decode(s, eol))

    def do_qphdec(self, s=''):
        return repr(quoprimime.header_decode(s))

    def do_qpquote(self, c=''):
        return repr((quoprimime.quote(c), quoprimime.unquote('=' +
                     '%02X' % ord(c) if ord(c) < 256 else '=00')))

    def do_qpunquote(self, s=''):
        return repr(quoprimime.unquote(s))

    def do_maxappend(self, maxlen='', extra='', *items):
        L = []
        for s in items:
            quoprimime._max_append(L, s, int(maxlen), extra)
        return repr(L)

    # ---- _encoded_words

    def do_ewdecq(self, b=''):
        r, d = ew.decode_q(data_of(b))
        return repr(r) + ' ' + names(d)

    def do_ewdecb(self, b=''):
        r, d = ew.decode_b(data_of(b))
        return repr(r) + ' ' + names(d)

    def do_ewencq(self, b=''):
        return repr((ew.encode_q(data_of(b)), ew.len_q(data_of(b))))

    def do_ewencb(self, b=''):
        return repr((ew.encode_b(data_of(b)), ew.len_b(data_of(b))))

    def do_ewdec(self, s=''):
        string, cs, lang, d = ew.decode(s)
        return repr((string, cs, lang)) + ' ' + names(d) + ' ' + repr(
            [str(x) for x in d])

    def do_ewenc(self, s='', cs='utf-8', encoding='-', lang=''):
        return repr(ew.encode(s, cs, opt(encoding), lang))

    # ---- _parseaddr dates

    def do_pdtz(self, s=''):
        return repr(_parseaddr.parsedate_tz(s))

    def do_pdraw(self, s=''):
        return repr(_parseaddr._parsedate_tz(s))

    def do_pd(self, s=''):
        return repr(_parseaddr.parsedate(s))

    def do_mktz(self, s=''):
        return repr(_parseaddr.mktime_tz(_parseaddr.parsedate_tz(s)))

    def do_quote(self, s=''):
        return repr(_parseaddr.quote(s))

    # ---- utils

    def do_formataddr(self, name='', addr='', cs='utf-8'):
        return repr(utils.formataddr((name, addr), cs))

    def do_getaddrs(self, strict='', *values):
        return repr(utils.getaddresses(list(values), strict=strict == '1'))

    def do_parseaddr(self, s='', strict='1'):
        return repr(utils.parseaddr(s, strict=strict == '1'))

    def do_fmtdt(self, y='', mo='', d='', h='', mi='', s='', off='-', usegmt='0'):
        import datetime
        tz = None if off == '-' else datetime.timezone(
            datetime.timedelta(seconds=int(off)))
        dt = datetime.datetime(int(y), int(mo), int(d), int(h), int(mi),
                               int(s), tzinfo=tz)
        return repr(utils.format_datetime(dt, usegmt == '1'))

    def do_formatdate(self, t='', usegmt='0'):
        return repr(utils.formatdate(float(t), usegmt=usegmt == '1'))

    def do_p2dt(self, s=''):
        dt = utils.parsedate_to_datetime(s)
        return dt.isoformat()

    def do_unquote(self, s=''):
        return repr(utils.unquote(s))

    def do_d2231(self, s=''):
        return repr(tuple(utils.decode_rfc2231(s)))

    def do_e2231(self, s='', cs='-', lang='-'):
        return repr(utils.encode_rfc2231(s, opt(cs), opt(lang)))

    def do_decparams(self, *pairs):
        params = [tuple(p.split('=', 1)) for p in pairs]
        return repr(utils.decode_params(params))

    def do_collapse(self, value='', cs='', lang='', errors='replace',
                    fallback='us-ascii'):
        v = value if cs == '' else (opt(cs), opt(lang), value)
        return repr(utils.collapse_rfc2231_value(v, errors, fallback))

    def do_surr(self, s=''):
        return repr((utils._has_surrogates(s), utils._sanitize(s)))

    # ---- header

    def do_dechdr(self, s=''):
        return repr(header.decode_header(s))

    def do_hnew(self, s='-', cs='-', maxlinelen='-', name='-', cws=' '):
        self.h = header.Header(opt(s), opt(cs), None if maxlinelen == '-'
                               else int(maxlinelen), opt(name), cws)
        return ''

    def do_happ(self, s='', cs='-', errors='strict'):
        self.h.append(s, opt(cs), errors)
        return ''

    def do_happb(self, b='', cs='-', errors='strict'):
        self.h.append(data_of(b), opt(cs), errors)
        return ''

    def do_hstr(self):
        return repr(str(self.h))

    def do_henc(self, splitchars=';, \t', maxlinelen='-', linesep='\n'):
        return repr(self.h.encode(splitchars, None if maxlinelen == '-'
                                  else int(maxlinelen), linesep))

    def do_hdec(self):
        return repr(header.decode_header(self.h))

    def do_mkhdr(self, s='', maxlinelen='-', name='-'):
        self.h = header.make_header(header.decode_header(s), None
                                    if maxlinelen == '-' else int(maxlinelen),
                                    opt(name))
        return repr(str(self.h))


SCRIPTS = r'''
= charset
charset|us-ascii
charset|utf-8
charset|UTF-8
charset|latin_1
charset|iso-8859-15
charset|euc-jp
charset|shift_jis
charset|iso-2022-jp
charset|gb2312
charset|big5
charset|koi8-r
charset|windows-1252
charset|unknown-8bit
charset|x-weird
charset|ascii
charset|cp949
charset|é
cheq|utf-8|UTF-8
cheq|latin-1|iso-8859-1
cheq|utf-8|utf8
chenc|utf-8|hello
chenc|utf-8|héllo wörld
chenc|iso-8859-1|café
chenc|us-ascii|plain
chenc|us-ascii|é
chenc|koi8-r|привет
chenc|euc-jp|日本語
chenc|big5|中文
chenc|unknown-8bit|a\xe9b
chlines|utf-8|héllo wörld and some more text to fold here|20|30
chlines|utf-8|ééééééééééééééééééééééééé|20|30
chlines|iso-8859-1|ééééééééééééééé|5|20
chlines|utf-8|abc|-5|30
chbody|utf-8|héllo
chbody|iso-8859-1|café\n
chbody|us-ascii|plain\n
chbody|us-ascii|é
chbody|utf-8|
chbody|koi8-r|привет

= base64mime and quoprimime
b64hlen|
b64hlen|a
b64hlen|abcd
b64henc|
b64henc|hello
b64henc|\xe9t\xe9|utf-8
b64body|hello world
b64body|0123456789012345678901234567890123456789012345678901234567890123456789|20
b64body|0123456789012345678901234567890123456789012345678901234567890123456789|20|\r\n
b64body|
b64dec|aGVsbG8=
b64dec|aGVsbG8
b64dec|aGVs bG8=
b64dec|
b64dec|a
b64dec|é
qphlen|hello world
qphlen|=?é
qpblen|hello world\n
qpcheck|32
qpcheck|61
qpcheck|65
qpcheck|9
qpcheck|255
qphenc|hello world
qphenc|caf\xe9|iso-8859-1
qphenc|
qpbody|hello world
qpbody|hello world   \nnext line\t\nend
qpbody|caf\xe9 = r\xe8gle
qpbody|0123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789
qpbody|0123456789012345678901234567890123456789012345678901234567890123456789012=456789
qpbody|01234567890123456789=12345678901234567890|10
qpbody|aaaaaaaaa aaaaaaaa |10
qpbody|aaaaaaaa |10
qpbody|aaaaaaa |10
qpbody|line\r\nline\r\n|76|\r\n
qpbody|end with newline\n
qpbody|abc|3
qpbody|
qpbody|é
qpdec|hello=20world
qpdec|soft=\nbreak
qpdec|caf=E9
qpdec|bad=ZZ and =4
qpdec|trailing   \nline
qpdec|a\r\nb\r\n
qpdec|a\nb|\r\n
qpdec|
qpdec|=
qpdec|x=\n
qphdec|hello_world=21
qphdec|caf=e9=FF=G0
qpquote|a
qpquote|=
qpquote|é
qpunquote|=41
qpunquote|=4
qpunquote|=ZZ
maxappend|10| |aa|bb|cccccccc| dd
maxappend|5|-|abc|def|g

= _encoded_words
ewdecq|hello_world=21
ewdecq|=E9t=e9=G
ewdecb|aGVsbG8=
ewdecb|aGVsbG8
ewdecb|aGV*sbG8=
ewdecb|aGVsb
ewdecb|a
ewdecb|
ewencq|hello world!
ewencq|\xc3\xa9t\xc3\xa9 = ?
ewencb|hello
ewencb|
ewdec|=?utf-8?q?caf=C3=A9?=
ewdec|=?UTF-8?B?Y2Fmw6k=?=
ewdec|=?utf-8*en?q?hello?=
ewdec|=?utf-8?b?Y2Fmw6k?=
ewdec|=?utf-8?q?caf=E9?=
ewdec|=?x-unknown?q?caf=E9?=
ewdec|=?unknown-8bit?q?caf=E9?=
ewdec|=?iso-8859-1?q?caf=E9?=
ewdec|=?utf-8?x?abc?=
ewdec|=?utf-8?q?a?b?=
ewenc|café
ewenc|café|utf-8|b
ewenc|café|iso-8859-1
ewenc|hello world|utf-8|-|en
ewenc|日本語テキスト
ewenc|a\xe9|unknown-8bit
ewenc|é|ascii

= _parseaddr dates
pdtz|Mon, 20 Nov 1995 19:12:08 -0500
pdtz|20 Nov 1995 19:12:08 -0500
pdtz|Mon, 20 Nov 1995 19:12:08 GMT
pdtz|Mon, 20 Nov 1995 19:12:08 EST
pdtz|Mon, 20 Nov 1995 19:12:08
pdtz|Mon, 20 Nov 95 19:12:08 +0000
pdtz|Mon, 20 Nov 68 19:12:08 +0000
pdtz|Mon, 20 Nov 69 19:12:08 +0000
pdtz|Mon, 20 Nov 1995 19:12 +0130
pdtz|Nov 20 1995 19:12:08 -0500
pdtz|20-Nov-1995 19:12:08 -0500
pdtz|Mon, 20 Nov 1995 19:12:08-0500
pdtz|Mon, 20 Nov 1995 19.12.08 -0500
pdtz|Mon, 20 Nov 1995 19.12 -0500
pdtz|Mon, 20 Nov 1995 -0000
pdtz|Mon, 20 Nov 1995 19:12:08 -0000
pdtz|Mon, 20 Nov 1995 19:12:08 XYZ
pdtz|Mon, 20 November 1995 19:12:08 +0200
pdtz|Monday, 20 Nov 1995 19:12:08 +0200
pdtz|Mon,20 Nov 1995 19:12:08 +0200
pdtz|20 Nov, 1995 19:12:08 +0200
pdtz|1995 20 Nov 19:12:08
pdtz|19:12:08 20 Nov 1995 +0000
pdtz|Mon, 20 Nov 1995 19:12:08 +0000 (UTC)
pdtz|
pdtz|   
pdtz|garbage
pdtz|Mon, 20 Foo 1995 19:12:08 +0000
pdtz|Mon, 32 Nov 1995 19:12:08 +0000
pdtz|Mon, 20 Nov 1995 25:12:08 +0000
pdtz|Mon, 20 Nov 1995 19:12:xx +0000
pdtz|Mon, , Nov 1995 19:12:08 +0000
pdtz|Mon, 20 Nov , 19:12:08 +0000
pdtz|Mon, 20 Nov 1995 19:12:08 +05
pdtz|Mon, 20 Nov 1995 19:12:08 +5
pdtz|Mon, 20 Nov 1995 19:12:08 -9999
pdraw|Mon, 20 Nov 1995 19:12:08
pdraw|Mon, 20 Nov 1995 19:12:08 -0000
pd|Mon, 20 Nov 1995 19:12:08 -0500
pd|garbage
mktz|Mon, 20 Nov 1995 19:12:08 -0500
mktz|Thu, 01 Jan 1970 00:00:00 +0000
mktz|Sat, 29 Feb 2020 12:00:00 +0130
quote|a"b\\c
quote|plain

= utils
formataddr|Joe|joe@example.com
formataddr||joe@example.com
formataddr|Joe Q. Public|joe@example.com
formataddr|a"b\\c|x@y
formataddr|Jöe|joe@example.com
formataddr|Jöe|joe@example.com|iso-8859-1
formataddr|Joe|jöe@example.com
formataddr|Jöe|joe@example.com|x-unknown
getaddrs|1|Joe <joe@example.com>, Ann <ann@x.org>
getaddrs|1|a@b|c@d, e@f
getaddrs|1|"Doe, John" <jd@x.org>
getaddrs|1|alice@example.org)Bob
getaddrs|0|alice@example.org)Bob
getaddrs|1|"a\\"b" <c@d>
getaddrs|1|x@[1.2.3.4]
getaddrs|1|
parseaddr|Joe <joe@example.com>
parseaddr|joe@example.com (Joe)
parseaddr|a@b, c@d
parseaddr|a@b, c@d|0
parseaddr|
parseaddr|"unclosed
parseaddr|<@route:a@b>
fmtdt|2020|2|29|12|34|56
fmtdt|2020|2|29|12|34|56|0
fmtdt|2020|2|29|12|34|56|0|1
fmtdt|2020|2|29|12|34|56|3600
fmtdt|2020|2|29|12|34|56|-19800
fmtdt|2020|2|29|12|34|56|3601
fmtdt|2020|2|29|12|34|56|3600|1
fmtdt|2020|2|29|12|34|56|-|1
fmtdt|1|1|1|0|0|0
formatdate|0
formatdate|0|1
formatdate|1700000000.75
formatdate|-1
p2dt|Mon, 20 Nov 1995 19:12:08 -0500
p2dt|Mon, 20 Nov 1995 19:12:08 -0000
p2dt|Mon, 20 Nov 1995 19:12:08
p2dt|garbage
p2dt|Mon, 20 Nov 1995 25:12:08 +0000
unquote|"a\\"b\\\\c"
unquote|<addr>
unquote|"
unquote|x
unquote|"abc
d2231|utf-8'en'caf%C3%A9
d2231|noquotes
d2231|a'b
d2231|a'b'c'd
e2231|café|utf-8
e2231|café|utf-8|en
e2231|plain text
e2231|a b|-|en
e2231|café
decparams|text/plain|charset="utf-8"
decparams|text/plain|title*=us-ascii'en'This%20is%20%2A%2A%2Afun%2A%2A%2A
decparams|text/plain|title*0*=us-ascii'en'This%20is%20even%20more%20|title*1*=%2A%2A%2Afun%2A%2A%2A%20|title*2="isn't it!"
decparams|text/plain|name*1="b"|name*0="a"
decparams|text/plain|name*0*=utf-8''%C3%A9|name*1=x
decparams|text/plain|name*="plain"
decparams|text/plain|a="q\\"x"|b=plain
decparams|text/plain|name*=utf-8''%E9
decparams|text/plain|name*|x*=1
collapse|"plain"
collapse|caf\xc3\xa9|utf-8|en
collapse|caf\xe9|iso-8859-1|
collapse|abc|x-unknown|
collapse|caf\xc3\xa9|-|en
collapse|caf\xc3\xa9|-|en|replace|utf-8
collapse|\xff|utf-8||strict
surr|plain
surr|a\xe9b

= decode_header and Header
dechdr|plain text
dechdr|=?utf-8?q?caf=C3=A9?=
dechdr|=?utf-8?q?caf=C3=A9?= =?utf-8?q?_au_lait?=
dechdr|before =?iso-8859-1?q?caf=E9?= after
dechdr|=?utf-8?b?Y2Fmw6k=?= =?iso-8859-1?q?caf=E9?=
dechdr|=?utf-8?b?Y2Fmw6k?=
dechdr|=?utf-8?b?Y2Fmw6?=
dechdr|=?utf-8?b?!!!!?=
dechdr|a\n =?utf-8?q?b?=\n c
dechdr|=?UTF-8?Q?x?= plain =?utf-8?q?y?=
dechdr|=?utf-8?q?a?==?utf-8?q?b?=
dechdr|=?bad
dechdr|é =?utf-8?q?x?=
hnew|Hello world
hstr
henc
hnew|-
happ|Hello
happ|café|iso-8859-1
happ|world
hstr
henc
hdec
hnew|-|-|-|Subject
happ|This is a very long subject line that will certainly need folding because it is far longer than seventy-eight characters
henc
henc|; \t|40
henc|; \t|0
henc|; \t|20|\r\n
hnew|-|utf-8|-|Subject
happ|Ein sehr langer Betreff mit Umlauten äöü, der gefaltet werden muss, weil er so lang ist
henc
hstr
hnew|a; b, c d|-|20
henc|;
henc|,
henc|; ,
hnew|é
hstr
henc
hnew|-
happb|caf\xe9|iso-8859-1
happb|\xe9\xe8|unknown-8bit
hstr
henc
hdec
hnew|-
happ|line one\nline two\n  indented
henc
hnew|-
happ|ok\nEvil: header
henc
hnew|-|-|-|-|\t
happ|word word word word word word word word word word word word word word word word word
henc
hnew|-
happ|日本語|euc-jp
happ|text
hstr
henc
hnew|-
happ|x|utf-8
happ|(paren)|us-ascii
happ|y|utf-8
hstr
henc
hnew|-
happ|é|ascii
mkhdr|=?utf-8?q?caf=C3=A9?= au =?iso-8859-1?q?lait_=E9?=
henc
mkhdr|plain
henc
mkhdr|=?utf-8?b?Y2Fmw6k=?=|20|X
henc
'''


if __name__ == '__main__':
    netscript.generate('Email', Runner(), SCRIPTS)
