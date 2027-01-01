"""Goldens of units/fpc/Email from CPython 3.12.13.

    /opt/py312/bin/python3.12 -u src/email_goldens.py [-v]

The steps are those of netscript, "verb|argument|...", with the answer of
real CPython. An argument is a str (its bytes decoded from UTF-8 with
surrogateescape) unless the verb says bytes. "-" stands for None. A
defect is shown by its class name."""

import os
import random
import re

import netscript

import copy
import io

from email import (base64mime, charset, errors, header, quoprimime,  # noqa
                   utils, _encoded_words as ew, _parseaddr, encoders,
                   iterators, message, parser, feedparser, generator)
from email import _header_value_parser as hvp
from email._policybase import Compat32, compat32
from email import policy as epolicy, headerregistry, contentmanager  # noqa
from email.mime import (base as mbase, nonmultipart, multipart,  # noqa
                        text as mtext, image as mimage, audio as maudio,
                        application as mapp, message as mmessage)

BOUNDARY = re.compile(r'={15}\d{19}==')


def opt(s):
    return None if s == '-' else s


def data_of(s):
    return s.encode('utf-8', 'surrogateescape')


def names(defects):
    return '[' + ', '.join(type(d).__name__ for d in defects) + ']'


def vrepr(v):
    """a header value: a str, None, or an object as Name('str')"""
    if v is None or isinstance(v, str):
        return repr(v)
    return '%s(%r)' % (type(v).__name__, str(v))


def drepr(defects):
    return '[' + ', '.join(type(d).__name__ + ('(%r)' % str(d) if str(d)
                                               else '') for d in defects) + ']'


def kwargs(args):
    kw = {}
    for name, v in zip(args[::2], args[1::2]):
        if name in ('linesep', 'cte_type', 'refold_source'):
            kw[name] = v
        elif v == 'None':
            kw[name] = None
        elif v in ('True', 'False'):
            kw[name] = v == 'True'
        else:
            kw[name] = int(v)
    return kw


def pvalue(v):
    """a parameter value: *charset'language'value is a tuple"""
    if v.startswith('*'):
        cs, lang, val = v[1:].split("'", 2)
        return (opt(cs), lang, val)
    return v


def dump(m, lvl=0):
    line = '  ' * lvl + m.get_content_type() + ' [' + m.get_default_type() + ']'
    if m.get_unixfrom() is not None:
        line += ' unixfrom=%r' % m.get_unixfrom()
    line += ' headers=[' + ', '.join('(%r, %s)' % (k, vrepr(v))
                                     for k, v in m.raw_items()) + ']'
    if m.is_multipart():
        line += ' parts=%d' % len(m.get_payload())
    else:
        line += ' payload=%r' % (m._payload,)
    if m.preamble is not None:
        line += ' preamble=%r' % m.preamble
    if m.epilogue is not None:
        line += ' epilogue=%r' % m.epilogue
    if m.defects:
        line += ' defects=' + drepr(m.defects)
    out = [line]
    if m.is_multipart():
        for sub in m.get_payload():
            out.append(dump(sub, lvl + 1))
    return '\n'.join(out)


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__(None)
        self.h = None
        self.m = None
        self.path = ''
        self.pol = compat32

    def run(self, line):
        return BOUNDARY.sub('=====BOUNDARY==', super().run(line))

    def t(self):
        m = self.m
        for i in self.path:
            m = m.get_payload(int(i))
        return m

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

    # ---- _policybase

    def do_pol(self, *kw):
        self.pol = Compat32(**kwargs(kw))
        return repr(self.pol)

    def do_pclone(self, *kw):
        self.pol = self.pol.clone(**kwargs(kw))
        return repr(self.pol)

    def do_padd(self, *kw):
        self.pol = self.pol + Compat32(**kwargs(kw))
        return repr(self.pol)

    def do_pattrs(self):
        p = self.pol
        return repr((p.raise_on_defect, p.linesep, p.cte_type,
                     p.max_line_length, p.mangle_from_, p.message_factory,
                     p.verify_generated_headers))

    def do_hsp(self, *lines):
        return repr(self.pol.header_source_parse(list(lines)))

    def do_fold(self, name='', value='', binary='0', hcs='-'):
        if hcs != '-':
            value = header.Header(value, hcs)
        if binary == '1':
            return repr(self.pol.fold_binary(name, value))
        return repr(self.pol.fold(name, value))

    def do_fetch(self, name='', value=''):
        return vrepr(self.pol.header_fetch_parse(name, value))

    # ---- parser and feedparser

    def do_parse(self, text='', headersonly='0'):
        self.m = parser.Parser(policy=self.pol).parsestr(text,
                                                         headersonly == '1')
        self.path = ''
        return dump(self.m)

    def do_hparse(self, text=''):
        self.m = parser.HeaderParser(policy=self.pol).parsestr(text)
        self.path = ''
        return dump(self.m)

    def do_parseb(self, b='', headersonly='0'):
        self.m = parser.BytesParser(policy=self.pol).parsebytes(
            data_of(b), headersonly == '1')
        self.path = ''
        return dump(self.m)

    def do_hparseb(self, b=''):
        self.m = parser.BytesHeaderParser(policy=self.pol).parsebytes(
            data_of(b))
        self.path = ''
        return dump(self.m)

    def do_feed(self, *chunks):
        fp = feedparser.FeedParser(policy=self.pol)
        for c in chunks:
            fp.feed(c)
        self.m = fp.close()
        self.path = ''
        return dump(self.m)

    def do_feeds(self, kind='', *chunks):
        # what each feed() does, and then close()
        cls = (feedparser.BytesFeedParser if 'b' in kind
               else feedparser.FeedParser)
        fp = cls(policy=self.pol)
        if 'h' in kind:
            fp._set_headersonly()
        out = []
        for c in chunks:
            try:
                fp.feed(data_of(c) if 'b' in kind else c)
                out.append('fed')
            except Exception as e:
                out.append(self.error(e))
        try:
            self.m = fp.close()
            self.path = ''
            out.append(dump(self.m))
        except Exception as e:
            out.append(self.error(e))
        return '; '.join(out)

    def do_feedb(self, *chunks):
        fp = feedparser.BytesFeedParser(policy=self.pol)
        for c in chunks:
            fp.feed(data_of(c))
        self.m = fp.close()
        self.path = ''
        return dump(self.m)

    # ---- message

    def do_new(self):
        self.m = message.Message(policy=self.pol)
        self.path = ''
        return ''

    def do_part(self, path=''):
        self.path = path
        return dump(self.t())

    def do_dump(self):
        return dump(self.t())

    def do_copy(self):
        self.m = copy.deepcopy(self.m)
        return dump(self.m)

    def do_set(self, name='', value='-'):
        self.t()[name] = opt(value)
        return ''

    def do_seth(self, name='', value='', cs='-'):
        self.t()[name] = header.Header(value, opt(cs))
        return ''

    def do_del(self, name=''):
        del self.t()[name]
        return ''

    def do_get(self, name=''):
        return vrepr(self.t()[name])

    def do_getall(self, name=''):
        v = self.t().get_all(name)
        return 'None' if v is None else '[' + ', '.join(map(vrepr, v)) + ']'

    def do_keys(self):
        return repr(self.t().keys())

    def do_values(self):
        return '[' + ', '.join(map(vrepr, self.t().values())) + ']'

    def do_items(self):
        return '[' + ', '.join('(%r, %s)' % (k, vrepr(v))
                               for k, v in self.t().items()) + ']'

    def do_len(self):
        return repr(len(self.t()))

    def do_has(self, name=''):
        return repr(name in self.t())

    def do_addh(self, name='', value='-', *params):
        kw = {}
        for p in params:
            k, eq, v = p.partition('=')
            kw[k] = pvalue(v) if eq else None
        self.t().add_header(name, opt(value), **kw)
        return ''

    def do_replh(self, name='', value=''):
        self.t().replace_header(name, value)
        return ''

    def do_ctype(self):
        m = self.t()
        return repr((m.get_content_type(), m.get_content_maintype(),
                     m.get_content_subtype(), m.get_default_type()))

    def do_setdef(self, ctype=''):
        self.t().set_default_type(ctype)
        return ''

    def do_params(self, header='content-type', unquote='1'):
        return repr(self.t().get_params(None, header, unquote == '1'))

    def do_param(self, param='', header='content-type', unquote='1'):
        return repr(self.t().get_param(param, None, header, unquote == '1'))

    def do_setparam(self, param='', value='', header='Content-Type',
                    requote='1', cs='-', lang='', replace='0'):
        self.t().set_param(param, pvalue(value), header, requote == '1',
                           opt(cs), lang, replace == '1')
        return ''

    def do_delparam(self, param='', header='content-type', requote='1'):
        self.t().del_param(param, header, requote == '1')
        return ''

    def do_settype(self, ctype='', header='Content-Type', requote='1'):
        self.t().set_type(ctype, header, requote == '1')
        return ''

    def do_filename(self, fail='-'):
        return repr(self.t().get_filename(opt(fail)))

    def do_boundary(self, fail='-'):
        return repr(self.t().get_boundary(opt(fail)))

    def do_setbnd(self, b=''):
        self.t().set_boundary(b)
        return ''

    def do_ccs(self, fail='-'):
        return repr(self.t().get_content_charset(opt(fail)))

    def do_charsets(self, fail='-'):
        return repr(self.t().get_charsets(opt(fail)))

    def do_cdisp(self):
        return repr(self.t().get_content_disposition())

    def do_payload(self, i='-'):
        m = self.t()
        if i != '-':
            return dump(m.get_payload(int(i)))
        p = m.get_payload()
        if isinstance(p, list):
            return 'list[%d]' % len(p)
        return repr(p)

    def do_payloadd(self):
        m = self.t()
        return repr(m.get_payload(decode=True)) + ' ' + drepr(m.defects)

    def do_setp(self, p='-', cs='-'):
        self.t().set_payload(opt(p), opt(cs))
        return dump(self.t())

    def do_setpb(self, b='', cs='-'):
        self.t().set_payload(data_of(b), opt(cs))
        return dump(self.t())

    def do_setcs(self, cs='-'):
        self.t().set_charset(opt(cs))
        return dump(self.t())

    def do_getcs(self):
        c = self.t().get_charset()
        return 'None' if c is None else repr(str(c))

    def do_unixfrom(self, u='-'):
        self.t().set_unixfrom(opt(u))
        return ''

    def do_attach(self, text=''):
        self.t().attach(parser.Parser(policy=self.pol).parsestr(text))
        return ''

    def do_attachnew(self):
        self.t().attach(message.Message(policy=self.pol))
        return ''

    def do_walk(self):
        return repr([p.get_content_type() for p in self.t().walk()])

    # ---- encoders and iterators

    def do_enc(self, kind=''):
        getattr(encoders, 'encode_' + kind)(self.t())
        return dump(self.t())

    def do_struct(self, include='0'):
        out = io.StringIO()
        iterators._structure(self.t(), out, 0, include == '1')
        return repr(out.getvalue())

    def do_bodylines(self, decode='0'):
        return repr(list(iterators.body_line_iterator(self.t(),
                                                      decode == '1')))

    def do_typed(self, main='text', sub='-'):
        return repr([p.get_content_type() for p in
                     iterators.typed_subpart_iterator(self.t(), main,
                                                      opt(sub))])

    # ---- generator

    def do_str(self, unixfrom='0', maxheaderlen='0'):
        return repr(self.t().as_string(unixfrom == '1', None if maxheaderlen
                                       == '-' else int(maxheaderlen)))

    def do_bytes(self, unixfrom='0'):
        return repr(self.t().as_bytes(unixfrom == '1'))

    def gen(self, cls, mangle, maxheaderlen, linesep, unixfrom, policy,
            **kw):
        fp = io.BytesIO() if cls is generator.BytesGenerator else \
            io.StringIO()
        g = cls(fp, None if mangle == '-' else mangle == '1',
                None if maxheaderlen == '-' else int(maxheaderlen),
                policy=self.pol if policy == '1' else None, **kw)
        g.flatten(self.t(), unixfrom == '1', opt(linesep))
        return repr(fp.getvalue())

    def do_gen(self, mangle='-', maxheaderlen='-', linesep='-',
               unixfrom='0', policy='0'):
        return self.gen(generator.Generator, mangle, maxheaderlen, linesep,
                        unixfrom, policy)

    def do_bgen(self, mangle='-', maxheaderlen='-', linesep='-',
                unixfrom='0', policy='0'):
        return self.gen(generator.BytesGenerator, mangle, maxheaderlen,
                        linesep, unixfrom, policy)

    def do_dgen(self, mangle='-', maxheaderlen='-', fmt='-'):
        return self.gen(generator.DecodedGenerator, mangle, maxheaderlen,
                        '-', '0', '0', fmt=opt(fmt))

    def do_mkbnd(self, text='-'):
        return repr(generator.Generator._make_boundary(opt(text)))

    # ---- headerregistry

    def hattrs(self, h):
        out = ['%s(%r)' % (type(h).__name__, str(h)), 'defects=' +
               drepr(h.defects), 'max_count=%r' % h.max_count]
        if hasattr(h, 'groups'):
            out.append('groups=%r' % (h.groups,))
            out.append('addresses=%r' % (h.addresses,))
        if hasattr(h, 'datetime'):
            out.append('datetime=%s' % (None if h.datetime is None else
                                        h.datetime.isoformat()))
        if hasattr(h, 'version'):
            out.append('version=%r major=%r minor=%r' % (h.version, h.major,
                                                        h.minor))
        if hasattr(h, 'content_type'):
            out.append('content_type=%r maintype=%r subtype=%r' % (
                h.content_type, h.maintype, h.subtype))
        if hasattr(h, 'content_disposition'):
            out.append('content_disposition=%r' % (h.content_disposition,))
        if hasattr(h, 'params'):
            out.append('params=%r' % (dict(h.params),))
        if hasattr(h, 'cte'):
            out.append('cte=%r' % (h.cte,))
        return ' '.join(out)

    def do_c32(self):
        self.pol = compat32
        return ''

    def do_epol(self, base='default', *kw):
        if base == 'new':
            self.pol = epolicy.EmailPolicy(**kwargs(kw))
        else:
            self.pol = getattr(epolicy, base).clone(**kwargs(kw))
        return re.sub(r' at 0x[0-9a-f]+', '', repr(self.pol))

    def do_eattrs(self):
        p = self.pol
        return repr((p.utf8, p.refold_source, p.linesep, p.max_line_length,
                     p.message_factory, p.raise_on_defect))

    def do_maxcount(self, name=''):
        return repr(self.pol.header_max_count(name))

    def do_hdr(self, name='', value=''):
        return self.hattrs(self.pol.header_factory(name, value))

    def do_hfold(self, name='', value=''):
        return repr(self.pol.header_factory(name, value).fold(
            policy=self.pol))

    def addr_of(self, a):
        """disp;user;domain or disp;;;spec"""
        p = a.split(';')
        if len(p) == 4:
            return headerregistry.Address(p[0], addr_spec=p[3])
        return headerregistry.Address(*p)

    def group_of(self, g):
        """a group: name=a1|a2 with name '-' for None"""
        name, _, rest = g.partition('=')
        return headerregistry.Group(opt(name), [self.addr_of(a) for a in
                                                rest.split('+') if a])

    def do_addr(self, a=''):
        x = self.addr_of(a)
        return '%r str=%r addr_spec=%r' % (x, str(x), x.addr_spec)

    def do_group(self, g=''):
        x = self.group_of(g)
        return '%r str=%r' % (x, str(x))

    def do_addreq(self, a='', b=''):
        return repr(self.addr_of(a) == self.addr_of(b))

    def value_of(self, kind, v):
        if kind == 'addr':
            return self.addr_of(v)
        if kind == 'group':
            return self.group_of(v)
        if kind == 'list':
            return [self.group_of(x[1:]) if x.startswith('=') else
                    self.addr_of(x) for x in v.split(',')]
        if kind == 'dt':
            import datetime
            y, mo, d, h, mi, sec, off = v.split(',')
            tz = None if off == '-' else datetime.timezone(
                datetime.timedelta(seconds=int(off)))
            return datetime.datetime(int(y), int(mo), int(d), int(h),
                                     int(mi), int(sec), tzinfo=tz)
        return v

    def do_hdrv(self, name='', kind='', v=''):
        return self.hattrs(self.pol.header_factory(name,
                                                   self.value_of(kind, v)))

    def do_setv(self, name='', kind='', v=''):
        self.t()[name] = self.value_of(kind, v)
        return ''

    def do_hdrget(self, name=''):
        v = self.t()[name]
        return 'None' if v is None else self.hattrs(v)

    def do_hdrall(self, name=''):
        return '[' + ', '.join(self.hattrs(v) for v in
                               self.t().get_all(name, [])) + ']'

    def do_hdrcopy(self, src='', dst=''):
        self.t()[dst] = self.t()[src]
        return ''

    # ---- MIMEPart and EmailMessage

    def do_newe(self, cls='EmailMessage', usepol='0'):
        c = getattr(message, cls)
        self.m = c(policy=self.pol) if usepol == '1' else c()
        self.path = ''
        return ''

    def do_estr(self):
        return repr(str(self.t()))

    def do_asstr(self, unixfrom='0', maxheaderlen='-'):
        return repr(self.t().as_string(unixfrom == '1', None if maxheaderlen
                                       == '-' else int(maxheaderlen)))

    def do_isatt(self):
        return repr(self.t().is_attachment())

    def pname(self, p):
        if p is None:
            return 'None'
        path = self.where(self.m, p)
        return '%s@%s' % (p.get_content_type(), path)

    def where(self, m, p, path=''):
        if m is p:
            return path or '.'
        if m.is_multipart():
            for i, sub in enumerate(m.get_payload()):
                r = self.where(sub, p, path + str(i))
                if r:
                    return r
        return ''

    def do_body(self, *prefs):
        if prefs:
            return self.pname(self.t().get_body(prefs))
        return self.pname(self.t().get_body())

    def do_atts(self):
        return '[' + ', '.join(self.pname(p) for p in
                               self.t().iter_attachments()) + ']'

    def do_iparts(self):
        return '[' + ', '.join(self.pname(p) for p in
                               self.t().iter_parts()) + ']'

    def do_getc(self, errors='-'):
        kw = {} if errors == '-' else {'errors': errors}
        c = self.t().get_content(**kw)
        if isinstance(c, message.Message):
            return '%s(%s)' % (type(c).__name__, self.pname(c))
        return repr(c)

    def content_kw(self, args):
        kw = {}
        pos = []
        for a in args:
            k, _, v = a.partition('=')
            if k in ('maintype', 'subtype') and not kw:
                pos.append(v)
            elif k == 'params':
                kw['params'] = dict(x.split(':', 1) for x in v.split(',')
                                    if x)
            elif k == 'headers':
                kw['headers'] = v.split('~')
            else:
                kw[k] = opt(v)
        return pos, kw

    def content_obj(self, kind, v):
        if kind == 'bytes':
            return data_of(v)
        if kind == 'msg':
            return parser.Parser(policy=self.t().policy).parsestr(v)
        return v

    def do_setc(self, kind='str', v='', *args):
        pos, kw = self.content_kw(args)
        self.t().set_content(self.content_obj(kind, v), *pos, **kw)
        return dump(self.m)

    def do_addc(self, which='', kind='str', v='', *args):
        pos, kw = self.content_kw(args)
        getattr(self.t(), 'add_' + which)(self.content_obj(kind, v), *pos,
                                          **kw)
        return dump(self.m)

    def do_mkmp(self, which='', boundary='-'):
        getattr(self.t(), 'make_' + which)(opt(boundary))
        return dump(self.m)

    def do_clear(self):
        self.t().clear()
        return dump(self.m)

    def do_clearc(self):
        self.t().clear_content()
        return dump(self.m)

    # ---- mime

    def mime_kw(self, args):
        kw = {}
        for a in args:
            k, _, v = a.partition('=')
            if k == '@pol':
                kw['policy'] = self.pol
            elif k == '@enc':
                kw['_encoder'] = getattr(encoders, 'encode_' + v)
            else:
                kw[k] = pvalue(v)
        return kw

    def do_mime(self, kind='', *args):
        if kind == 'base':
            m = mbase.MIMEBase(args[0], args[1], **self.mime_kw(args[2:]))
        elif kind == 'nonmulti':
            m = nonmultipart.MIMENonMultipart(args[0], args[1],
                                              **self.mime_kw(args[2:]))
        elif kind == 'text':
            m = mtext.MIMEText(args[0], args[1], opt(args[2]),
                               **self.mime_kw(args[3:]))
        elif kind == 'image':
            m = mimage.MIMEImage(data_of(args[0]), opt(args[1]),
                                 **self.mime_kw(args[2:]))
        elif kind == 'audio':
            m = maudio.MIMEAudio(data_of(args[0]), opt(args[1]),
                                 **self.mime_kw(args[2:]))
        elif kind == 'app':
            m = mapp.MIMEApplication(data_of(args[0]), opt(args[1]),
                                     **self.mime_kw(args[2:]))
        elif kind == 'msg':
            inner = parser.Parser(policy=self.pol).parsestr(args[0])
            m = mmessage.MIMEMessage(inner, args[1],
                                     **self.mime_kw(args[2:]))
        elif kind == 'multi':
            n = int(args[2])
            parts = [mtext.MIMEText('part %d\n' % i) for i in range(n)]
            m = multipart.MIMEMultipart(args[0], opt(args[1]), parts,
                                        **self.mime_kw(args[3:]))
        self.m = m
        self.path = ''
        return type(m).__name__ + ' ' + dump(m)

    def do_mattach(self, text=''):
        self.t().attach(mtext.MIMEText(text))
        return dump(self.m)

    def do_imgwhat(self, b=''):
        return repr(mimage._what(data_of(b)))

    def do_audwhat(self, b=''):
        return repr(maudio._what(data_of(b)))

    # ---- _header_value_parser

    def do_hvp(self, fn='', value='', *extra):
        r = getattr(hvp, fn)(value, *extra)
        if isinstance(r, tuple):
            tok, rest = r
            return '\n'.join(tok._pp()) + '\nrest=%r' % rest
        return '\n'.join(r._pp())

    def do_hvpa(self, fn='', value='', *attrs):
        if fn == 'get_invalid_mailbox':
            r = hvp.get_invalid_mailbox(value, attrs[0])
            attrs = attrs[1:]
        else:
            r = getattr(hvp, fn)(value)
        tok = r[0] if isinstance(r, tuple) else r
        out = []
        for a in attrs:
            try:
                v = getattr(tok, a)
                if a in ('mailboxes', 'all_mailboxes', 'addresses'):
                    v = [str(x) for x in v]
                elif a == 'params':
                    v = None if v is None else list(v)
                elif a == 'all_defects':
                    v = drepr(v)
                elif a == 'route' and v is not None:
                    v = list(v)
                out.append('%s=%r' % (a, v) if a != 'all_defects'
                           else '%s=%s' % (a, v))
            except Exception as e:
                out.append('%s: %s' % (a, self.error(e)))
        return ' '.join(out)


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
= _policybase and Compat32
pol
pattrs
pol|linesep|\r\n|max_line_length|None
pattrs
pclone|raise_on_defect|True
pclone|linesep|\n
padd|cte_type|7bit
pol|mangle_from_|False|verify_generated_headers|False
pattrs
pol|bogus|1
pclone|bogus|1
pol
hsp|Subject: hello\r\n
hsp|Subject:   folded\r\n|  more\r\n|\tand more\n
hsp|X:\n
hsp|No colon here\n
fetch|Subject|plain
fetch|Subject|caf\xe9
fold|Subject|hello world
fold|Subject|hello world|1
fold|Subject|caf\xe9 au lait
fold|Subject|caf\xe9 au lait|1
fold|Subject|une tr\xc3\xa8s longue ligne de texte qui d\xc3\xa9passe largement la limite de soixante-dix-huit caract\xc3\xa8res
fold|Subject|caf\xc3\xa9|0|utf-8
fold|Subject|caf\xc3\xa9|1|iso-8859-1
fold|To|a@example.com, b@example.com, c@example.com, d@example.com, e@example.com, f@example.com
pol|cte_type|7bit
fold|Subject|caf\xe9|1
pol|max_line_length|None
fold|To|a@example.com, b@example.com, c@example.com, d@example.com, e@example.com, f@example.com
pol|max_line_length|20|linesep|\r\n
fold|To|a@example.com, b@example.com, c@example.com
pol
= parser: simple messages
parse|From: a@example.com\nTo: b@example.com\nSubject: Hi\n\nBody line 1\nBody line 2\n
ctype
keys
values
items
len
has|subject
has|SUBJECT
has|cc
get|subject
get|cc
getall|to
getall|cc
parse|Subject: one\r\nX-Folded: first\r\n second\r\n\tthird\r\n\r\nbody\r\n
items
parse|Subject: no body
parse|Subject: x\n\n
parse|\nonly a body\n
parse|
parse|Subject: x\rX: y\r\rbody\r
parse|From nobody Mon Jan  1 00:00:00 2024\nSubject: unix\n\nbody\n
parse|Subject: a\nFrom not-first\nX: b\n\nbody\n
parse|Subject: a\nX: b\nFrom last\n\nbody\n
parse|  leading continuation\nSubject: a\n\nbody\n
parse|Subject: a\n: no name\nX: b\n\nbody\n
parse|Subject: a\nnot a header line\nmore\n
parse|Subject: a\nX: b\n\n\n\nbody\n
parse|Subject: x\n\nFrom here\n>From there\nFrom: x\n
parse|Subject: a\n\nbody|1
hparse|Subject: a\nX: b\n\nbody\n\nmore\n
parse|Content-Type: text/plain; charset="utf-8"\n\ncaf\xc3\xa9\n
payload
parseb|Content-Type: text/plain; charset="utf-8"\n\ncaf\xc3\xa9\n
payload
payloadd
parseb|Content-Type: text/plain; charset="iso-8859-1"\nSubject: caf\xe9\n\ncaf\xe9\n
get|subject
items
payload
payloadd
hparseb|Subject: x\n\nbody\n
= parser: multipart
parse|MIME-Version: 1.0\nContent-Type: multipart/mixed; boundary="XYZ"\n\npreamble text\n--XYZ\nContent-Type: text/plain\n\npart one\n--XYZ\nContent-Type: text/html\n\n<p>two</p>\n--XYZ--\nepilogue text\n
walk
struct
struct|1
typed
typed|text|html
typed|multipart
charsets
charsets|none
bodylines
payload
payload|1
part|0
payload
part|1
ctype
part|
str
gen
parse|Content-Type: multipart/mixed; boundary=XYZ\r\n\r\n--XYZ\r\n\r\none\r\n--XYZ\r\n\r\ntwo\r\n--XYZ--\r\n
str
parse|Content-Type: multipart/mixed; boundary=XYZ\n\n--XYZ\n\none\n--XYZ--
parse|Content-Type: multipart/mixed; boundary=XYZ\n\n--XYZ\n\none\n--XYZ--  \n\nafter\n
parse|Content-Type: multipart/mixed; boundary=XYZ\n\n--XYZ\n\none\n--XYZ\n--XYZ\n\ntwo\n--XYZ--\n
parse|Content-Type: multipart/mixed\n\n--XYZ\n\none\n--XYZ--\n
parse|Content-Type: multipart/mixed; boundary=XYZ\n\nno boundary here\nat all\n
parse|Content-Type: multipart/mixed; boundary=XYZ\n\n--XYZ\n\none\n--XYZ\n\ntwo\n
parse|Content-Type: multipart/mixed; boundary=XYZ\nContent-Transfer-Encoding: base64\n\n--XYZ\n\none\n--XYZ--\n
parse|Content-Type: multipart/mixed; boundary=XYZ\n\n--XYZ\n\none\n--XYZ--|1
parse|Content-Type: multipart/mixed; boundary=XYZ\n\n--XYZ\nContent-Type: multipart/alternative; boundary=ABC\n\n--ABC\n\nalt one\n--ABC\nContent-Type: text/html\n\nalt two\n--ABC--\n\n--XYZ\n\nlast\n--XYZ--\n
struct
gen
parse|Content-Type: multipart/digest; boundary=D\n\n--D\n\nSubject: inner\n\ninner body\n--D\nContent-Type: text/plain\n\nplain\n--D--\n
struct|1
parse|Content-Type: message/rfc822\n\nSubject: inner\nX: y\n\ninner body\n
struct
part|0
get|subject
part|
gen
parse|Content-Type: message/delivery-status\n\nReporting-MTA: dns; x\n\nFinal-Recipient: rfc822; a@b\nAction: failed\n\n
struct
gen
parse|Content-Type: multipart/mixed; boundary="=_b"\n\n--=_b\n\nhi\n--=_b--\n
parse|Content-Type: multipart/mixed; boundary="(a.b)"\n\n--(a.b)\n\nhi\n--(a.b)--\n
feed|Subject: hi\r|\nX: y\r\n|\r\nbody|\r\nmore
feed|Content-Type: multipart/mixed; boundary=B\n\n--|B\n\nx\n--B-|-\n
feedb|Subject: caf\xe9\n|\nbody\xff\n
= message: headers
new
set|Subject|first
set|subject|second
set|X-Empty|
set|X-None|-
keys
getall|SUBJECT
items
str
del|SUBJECT
keys
del|nothing
replh|x-empty|now full
items
replh|missing|value
addh|Content-Disposition|attachment|filename=bud.gif
get|content-disposition
addh|Content-Disposition|attachment|filename*=*utf-8''Fu\xc3\x9fballer.ppt
getall|content-disposition
addh|X-Flags|-|flag|other=1
get|x-flags
addh|Content-Disposition|attachment|filename=caf\xc3\xa9.txt
getall|content-disposition
addh|X-Q|v|a=has space|b=plain|c=semi;colon|d=quote"inside
get|x-q
seth|X-Header|caf\xc3\xa9|utf-8
get|x-header
items
str
seth|X-Plain|plain ascii
get|x-plain
= message: content type and parameters
new
ctype
setdef|message/rfc822
ctype
set|Content-Type|TEXT/HTML; Charset="UTF-8"; format=flowed
ctype
params
params|content-type|0
params|x-none
param|charset
param|CHARSET|content-type|0
param|format
param|missing
param|charset|x-none
ccs
setparam|charset|iso-8859-1
get|content-type
setparam|new|value
get|content-type
setparam|quoted|has space|Content-Type|0
get|content-type
setparam|unq|plain|Content-Type|0
get|content-type
setparam|title|caf\xc3\xa9
get|content-type
params
setparam|title|*utf-8'en'caf\xc3\xa9
get|content-type
params
params|content-type|0
setparam|name|v|Content-Type|1|utf-8|en
get|content-type
delparam|title
get|content-type
delparam|nothing
get|content-type
delparam|x|x-none
settype|text/plain
items
settype|bad
settype|a/b/c
settype|image/png
get|content-type
setparam|charset|utf-8|Content-Type|1|-||1
get|content-type
new
setparam|charset|utf-8
items
new
setparam|a|b|X-Custom
items
new
set|Content-Type|text
ctype
set|Content-Type|text/plain/extra
del|content-type
set|Content-Type|text/plain/extra
ctype
del|content-type
set|Content-Type|; charset=x
ctype
parse|Content-Type: text/plain; title*0*=us-ascii'en'This%20is%20even%20more%20; title*1*=%2A%2A%2Afun%2A%2A%2A%20; title*2="isn't it!"\n\nbody\n
params
param|title
params|content-type|0
parse|Content-Type: text/plain; name="a;b"; c=d; e="x\\"y;z"\n\n
params
params|content-type|0
parse|Content-Type: text/plain; charset*=us-ascii'en'utf-8\n\n
ccs
parse|Content-Type: text/plain; charset*=bogus''utf-8\n\n
ccs
parse|Content-Type: text/plain; charset="caf\xc3\xa9"\n\n
ccs
ccs|fallback
parse|Content-Type: text/plain; charset=" UTF-8 "\n\n
ccs
parse|Content-Type: text/plain; =x; ;y=1; z\n\n
params
= message: filename, boundary and disposition
parse|Content-Type: application/octet-stream; name="n.bin"\nContent-Disposition: attachment; filename="  f.txt  "\n\n
filename
cdisp
parse|Content-Type: application/octet-stream; name="n.bin"\n\n
filename
cdisp
parse|Content-Disposition: INLINE; filename*=utf-8''caf%C3%A9.txt\n\n
filename
cdisp
parse|Content-Disposition: attachment; filename*=bogus''caf%C3%A9.txt\n\n
filename
parse|Subject: none\n\n
filename
filename|fallback
boundary
boundary|fb
cdisp
setbnd|b
parse|Content-Type: multipart/mixed; boundary="abc  "\n\n
boundary
setbnd|NEW
get|content-type
parse|Content-Type: multipart/mixed; charset=x; flag\nX: y\nContent-Type: second; a=b\n\n
setbnd|NEW
items
parse|Content-Type: multipart/mixed; title*=us-ascii'en'abc\n\n
setbnd|B2
items
= message: payloads and charsets
new
payload
payloadd
setp|hello
payload
payloadd
attachnew
setp|-
setp|text|utf-8
getcs
items
setp|caf\xc3\xa9|utf-8
payload
payloadd
new
setp|caf\xc3\xa9|iso-8859-1
payloadd
new
setp|plain text|us-ascii
new
setp|line\n|iso-2022-jp
new
setp|\xe6\x97\xa5\xe6\x9c\xac|iso-2022-jp
payloadd
new
setp|x|bogus-charset
new
setcs|utf-8
setcs|-
getcs
new
setpb|caf\xe9|iso-8859-1
payload
payloadd
new
setpb|caf\xe9
payload
payloadd
new
attachnew
attachnew
payload
payload|1
payloadd
setp|now a string
attachnew
parse|Content-Transfer-Encoding: quoted-printable\n\ncaf=C3=A9 =\nsoft\n
payloadd
parse|Content-Transfer-Encoding: base64\n\nY2Fmw6k=\n
payloadd
parse|Content-Transfer-Encoding: BASE64 \n\nY2Fm\nw6k\n
payloadd
parse|Content-Transfer-Encoding: base64\n\nY2Fm*w6k=\n
payloadd
parse|Content-Transfer-Encoding: x-uuencode\n\nbegin 644 f.txt\n#8V%T\n`\nend\n
payloadd
parse|Content-Transfer-Encoding: uue\n\nno begin line\n
payloadd
parse|Content-Transfer-Encoding: uuencode\n\nbegin xyz f\nbegin 0o644 f\n#8V%T\n
payloadd
parse|Content-Transfer-Encoding: 7bit\n\nplain\n
payloadd
new
set|Content-Transfer-Encoding|base64
payloadd
parseb|Content-Type: text/plain; charset=utf-8\n\ncaf\xc3\xa9 \xff\n
payload
parseb|Content-Type: text/plain; charset=bogus\n\ncaf\xff\n
payload
parseb|Content-Type: text/plain\nContent-Transfer-Encoding: base64\n\nY2Fm\xff\n
payloadd
= encoders
new
setp|caf\xc3\xa9 au lait
enc|base64
payloadd
new
setp|a line with = and \t tab and space \nnext
enc|quopri
payloadd
new
setp|plain
enc|7or8bit
new
setpb|caf\xe9
enc|7or8bit
new
enc|7or8bit
new
enc|noop
new
enc|base64
= iterators
parse|Content-Type: multipart/mixed; boundary=B\n\n--B\n\nline one\nline two\n--B\nContent-Type: image/png\n\nPNGDATA\n--B\nContent-Type: text/html\n\n<b>x</b>\n--B--\n
bodylines
bodylines|1
typed
typed|image
typed|text|plain
struct|1
= deepcopy
parse|Content-Type: multipart/mixed; boundary=B\nSubject: s\n\npre\n--B\n\none\n--B--\nepi\n
copy
part|0
set|X-New|added
part|
copy
gen
= header value parser: unstructured and words
hvp|get_unstructured|hello world
hvp|get_unstructured|
hvp|get_unstructured|  leading and trailing  
hvp|get_unstructured|=?utf-8?q?caf=C3=A9?= au lait
hvp|get_unstructured|=?utf-8?q?a?= =?utf-8?q?b?=
hvp|get_unstructured|=?utf-8?b?w6k=?=x
hvp|get_unstructured|=?bogus?q?x?=
hvp|get_unstructured|=?utf-8?q?bad\x00?=
hvp|get_unstructured|=?utf-8?x?abc?=
hvp|get_unstructured|tab\there
hvp|get_unstructured|caf\xc3\xa9 direct
hvp|get_unstructured|bad\xe9byte
hvp|get_unstructured|=?iso-8859-1*en?q?caf=E9?=
hvp|get_unstructured|=?utf-8?q?no_end
hvp|get_qp_ctext|abc def)
hvp|get_qcontent|abc"rest
hvp|get_atext|abc def
hvp|get_atext|(x
hvp|get_bare_quoted_string|"quoted \\"inner\\" text" rest
hvp|get_bare_quoted_string|"unterminated
hvp|get_bare_quoted_string|nope
hvp|get_bare_quoted_string|"=?utf-8?q?ew?="
hvp|get_comment|(a comment (nested) here) rest
hvp|get_comment|(unterminated
hvp|get_cfws| (c1) \t(c2) x
hvp|get_quoted_string| (c) "qs" (d) rest
hvp|get_atom| (c) atom (d) rest
hvp|get_atom|=?utf-8?q?ew?= rest
hvp|get_atom|@
hvp|get_dot_atom_text|a.b.c rest
hvp|get_dot_atom_text|a..b
hvp|get_dot_atom_text|.a
hvp|get_dot_atom| a.b (c)
hvp|get_dot_atom|=?utf-8?q?a?=.b
hvp|get_word|"q" rest
hvp|get_word|(c) w
hvp|get_word|
hvp|get_phrase|John Q. Public <x>
hvp|get_phrase|"Smith, John" (c) Jr
hvp|get_phrase|.leading
hvp|get_phrase|a..b
hvpa|get_phrase|John (comment) Smith|value|comments|all_defects|token_type
= header value parser: addresses
hvp|get_local_part|john.smith@example.com
hvp|get_local_part|"john smith"@example.com
hvp|get_local_part|john..smith@x
hvp|get_local_part|caf\xc3\xa9@x
hvp|get_local_part|@x
hvp|get_local_part|john smith@x
hvp|get_obs_local_part|a.."b".c@x
hvp|get_dtext|1.2.3.4]
hvp|get_domain_literal|[1.2.3.4] rest
hvp|get_domain_literal|[1.2.3.4
hvp|get_domain_literal|[]
hvp|get_domain|example.com
hvp|get_domain| (c) example . com (d)
hvp|get_domain|[127.0.0.1]
hvp|get_domain|a..b
hvp|get_domain|@
hvp|get_addr_spec|john@example.com rest
hvp|get_addr_spec|john
hvp|get_addr_spec|"j s"@[1.2.3.4]
hvp|get_addr_spec|john@
hvp|get_obs_route|@a.com,@b.com:j@x
hvp|get_obs_route|,,@a.com,,@b.com:x
hvp|get_obs_route|@a.com x
hvp|get_angle_addr|<john@example.com> rest
hvp|get_angle_addr|<>
hvp|get_angle_addr|<john@example.com
hvp|get_angle_addr|<@a.com:john@example.com>
hvp|get_angle_addr|<john>
hvp|get_angle_addr|john
hvp|get_display_name|John Smith <j@x>
hvp|get_display_name|"Smith, John" <j@x>
hvp|get_name_addr|John Smith <j@x>, rest
hvp|get_name_addr|<j@x>
hvp|get_mailbox|John Smith <j@example.com>
hvp|get_mailbox|j@example.com (John)
hvp|get_mailbox|j\xc3\xa9@example.com
hvp|get_mailbox|
hvp|get_invalid_mailbox|a@b@c, rest|,
hvp|get_mailbox_list|a@x, B <b@y>; rest
hvp|get_mailbox_list|a@x,,b@y
hvp|get_mailbox_list|a@b@c, d@e
hvp|get_mailbox_list|a@x, (comment)
hvp|get_group_list|a@x, b@y;
hvp|get_group_list|;
hvp|get_group_list| (c) ;
hvp|get_group|Friends: a@x, b@y; rest
hvp|get_group|Empty:;
hvp|get_group|Unterminated: a@x
hvp|get_group|NoColon a@x
hvp|get_address|Friends: a@x;
hvp|get_address|John <j@x>
hvp|get_address_list|a@x, John <j@y>, Group: c@z;, "Q, R" <q@r>
hvp|get_address_list|a@x, , b@y
hvp|get_address_list|bad@@x, good@y
hvp|get_address_list|a@x b@y
hvp|get_address_list|
hvp|get_address_list|undisclosed-recipients:;
hvpa|get_address_list|a@x, John <j@y>, G: c@z, d@w;|addresses|mailboxes|all_mailboxes|all_defects
hvpa|get_mailbox|"John Q." <@r.com:john@example.com>|display_name|local_part|domain|route|addr_spec
hvpa|get_mailbox|john.smith@example.com|display_name|local_part|domain|route|addr_spec
hvpa|get_mailbox|"has space"@example.com|local_part|addr_spec
hvpa|get_mailbox|j@[1.2.3.4]|domain|addr_spec
hvpa|get_address|G: a@x, b@y;|display_name|mailboxes|all_mailboxes
hvpa|get_address|J <j@x>|display_name|mailboxes
hvpa|get_domain_literal|[1.2.3.4]|domain|ip
hvpa|get_domain_literal|[IPv6:::1]|domain|ip
hvpa|get_invalid_mailbox|bad stuff|,|display_name|local_part|domain|route|addr_spec
= header value parser: message-id and mime-version
hvp|parse_message_id|<abc.def@example.com>
hvp|parse_message_id| (c) <abc@example.com> (d)
hvp|parse_message_id|<abc@example.com
hvp|parse_message_id|<abc>
hvp|parse_message_id|<a..b@x>
hvp|parse_message_id|<abc@[1.2.3.4]>
hvp|parse_message_id|<abc@x..y>
hvp|parse_message_id|abc@example.com
hvp|parse_message_id|<abc@example.com> extra
hvp|parse_message_id|
hvp|get_msg_id|<a@b> rest
hvp|parse_mime_version|1.0
hvp|parse_mime_version| 1 . 0 (comment)
hvp|parse_mime_version|
hvp|parse_mime_version|(c)
hvp|parse_mime_version|x.0
hvp|parse_mime_version|1
hvp|parse_mime_version|1.
hvp|parse_mime_version|1.x
hvp|parse_mime_version|1.0 extra
hvpa|parse_mime_version|1.0|major|minor
hvpa|parse_mime_version|2|major|minor
= header value parser: parameters and content headers
hvp|parse_content_type_header|text/plain
hvp|parse_content_type_header|text/plain; charset="utf-8"; format=flowed
hvp|parse_content_type_header|TEXT/HTML ; Charset=US-ASCII
hvp|parse_content_type_header|
hvp|parse_content_type_header|text
hvp|parse_content_type_header|text/
hvp|parse_content_type_header|/plain
hvp|parse_content_type_header|text/plain junk
hvp|parse_content_type_header|text/plain;
hvp|parse_content_type_header|text/plain; ;charset=x
hvp|parse_content_type_header|text/plain; charset
hvp|parse_content_type_header|text/plain; bad stuff=x
hvp|parse_content_type_header|text/plain; a=b c
hvp|parse_content_type_header|application/x-stuff; title*=us-ascii'en-us'This%20is%20%2A%2A%2Afun%2A%2A%2A
hvp|parse_content_type_header|application/x-stuff; title*0*=us-ascii'en'This%20is%20even%20more%20; title*1*=%2A%2A%2Afun%2A%2A%2A%20; title*2="isn't it!"
hvp|parse_content_type_header|text/plain; name*="utf-8''caf%C3%A9"
hvp|parse_content_type_header|text/plain; name*=utf-8''caf%C3%A9
hvp|parse_content_type_header|text/plain; name*0=a; name*1=b; name*3=d
hvp|parse_content_type_header|text/plain; name*00=a
hvp|parse_content_type_header|text/plain; name*=bogus''x%FF
hvp|parse_content_type_header|text/plain; name*=''x
hvp|parse_content_type_header|text/plain; name*=x
hvp|parse_content_type_header|text/plain; name="a"; name="b"
hvp|parse_content_type_header|text/plain; name*0*=utf-8''%C3; name*1*=%A9
hvp|parse_content_type_header|multipart/mixed; boundary="===============123=="
hvpa|parse_content_type_header|text/plain; charset="utf-8"; format=flowed|maintype|subtype|params|all_defects
hvpa|parse_content_type_header|application/x-stuff; title*0*=us-ascii'en'This%20is%20even%20more%20; title*1*=%2A%2A%2Afun%2A%2A%2A%20; title*2="isn't it!"|params
hvpa|parse_content_type_header|text/plain; name*0=a; name*1=b; name*3=d|params|all_defects
hvpa|parse_content_type_header|text/plain; name*=bogus''x%FF|params
hvpa|parse_content_type_header|text/plain; name*0*=utf-8''%C3; name*1*=%A9|params
hvpa|parse_content_type_header|text/plain; name*=''x%e9|params
hvpa|parse_content_type_header|junk|maintype|subtype|params
hvpa|parse_content_type_header||maintype|subtype|params
hvp|parse_content_disposition_header|attachment; filename="report.pdf"
hvp|parse_content_disposition_header|inline
hvp|parse_content_disposition_header|
hvp|parse_content_disposition_header|@bad
hvp|parse_content_disposition_header|attachment junk
hvpa|parse_content_disposition_header|Attachment; filename=r.pdf; size=10|content_disposition|params
hvpa|parse_content_disposition_header|@bad|content_disposition|params
hvp|parse_content_transfer_encoding_header|base64
hvp|parse_content_transfer_encoding_header| Quoted-Printable (c)
hvp|parse_content_transfer_encoding_header|
hvp|parse_content_transfer_encoding_header|@
hvp|parse_content_transfer_encoding_header|7bit junk here
hvpa|parse_content_transfer_encoding_header| Base64 |cte
hvpa|parse_content_transfer_encoding_header|@|cte
hvp|parse_mime_parameters|a=1; b="two"; c
hvp|parse_mime_parameters|; a=1
hvp|parse_mime_parameters|(c)
hvp|get_parameter|name="value"; rest
hvp|get_parameter|name*=utf-8'en'v%20x
hvp|get_parameter|name*
hvp|get_parameter|name x
hvp|get_section|*12rest
hvp|get_section|*x
hvp|get_section|x
hvp|get_token| tok (c)
hvp|get_token|;
hvp|get_attribute| attr=v
hvp|get_attribute|*x
hvp|get_value|"qs"
hvp|get_value|(c) tok
hvp|get_value|
hvp|get_ttext|abc def
hvp|get_ttext|;x
hvp|get_attrtext|abc*x
hvp|get_extended_attrtext|a%20b'c
hvp|get_invalid_parameter|bad <stuff>; rest
= policy
epol|default
eattrs
epol|strict
eattrs
epol|SMTP
eattrs
epol|HTTP
eattrs
epol|SMTPUTF8
eattrs
epol|new
epol|new|utf8|True|max_line_length|40
eattrs
epol|default|refold_source|all|linesep|\r\n
eattrs
epol|default|bogus|1
epol|default
maxcount|Subject
maxcount|X-Custom
maxcount|To
maxcount|resent-to
maxcount|content-type
maxcount|mime-version
maxcount|message-id
hsp|Subject: hello\r\n
hsp|Subject:   multi\r\n| line\r\n
hsp|Subject:\r\n
hsp|nocolon
hsp|X:  a\n|\tb\n
fold|Subject|short
fold|Subject|caf\xc3\xa9
fold|Subject|a very long subject line that goes on and on and on and on and on and on and on and on
fold|Subject|line one\n line two
fold|Subject|bad\xe9byte
fold|To|caf\xc3\xa9 <a@example.com>
fold|Subject|caf\xc3\xa9|1
fold|Subject|bad\xe9byte|1
fetch|Subject|folded\r\n value
fetch|To|A <a@x>,\n B <b@y>
epol|SMTPUTF8
fold|Subject|caf\xc3\xa9
fold|Subject|caf\xc3\xa9|1
fold|Subject|bad\xe9byte|1
epol|default|refold_source|none
fold|Subject|a very long subject line that goes on and on and on and on and on and on and on and on
fold|Subject|caf\xc3\xa9
epol|default|refold_source|all
fold|Subject|  extra   spaces  
epol|default|max_line_length|20
fold|Subject|a fairly long subject that must fold
epol|HTTP
fold|Subject|a very long subject line that goes on and on and on and on and on and on and on and on
= headerregistry: Address and Group
addr|John Smith;john;example.com
addr|;john;example.com
addr|;;
addr|"Smith, John";j;x.com
addr|Smith, John;j;x.com
addr|;john smith;x.com
addr|;john;
addr|Name;;;user@example.com
addr|Name;;;"quoted local"@example.com
addr|;;;user@
addr|;;;user
addr|;;;a@b extra
addr|;;;a..b@c
addr|bad\nname;j;x
addr|n;u;d;spec@x
addreq|A;a;x|A;a;x
addreq|A;a;x|B;a;x
group|Friends=A;a;x+B;b;y
group|-=A;a;x
group|-=A;a;x+B;b;y
group|Empty=
group|Odd, Name=A;a;x
group|-=
= headerregistry: header kinds
epol|default
hdr|Subject|Hello world
hdr|Subject|=?utf-8?q?caf=C3=A9?= au lait
hdr|Subject|
hdr|Subject|bad\xe9byte
hdr|X-Custom|anything at all
hdr|Comments|=?bogus?q?x?=
hdr|Date|Fri, 21 Nov 1997 09:55:06 -0600
hdr|Date|Fri, 21 Nov 1997 09:55:06 GMT
hdr|Date|21 Nov 97 09:55 +0000
hdr|Date|not a date
hdr|Date|
hdr|Resent-Date|Fri, 21 Nov 1997 09:55:06 -0600
hdr|Date|Fri, 31 Feb 1997 09:55:06 -0600
hdrv|Date|dt|2024,1,2,3,4,5,3600
hdrv|Date|dt|2024,1,2,3,4,5,-
hdr|To|John Smith <john@example.com>, jane@example.com
hdr|To|Friends: a@x, b@y;, c@z
hdr|To|undisclosed-recipients:;
hdr|To|
hdr|To|bad@@x
hdr|To|"Smith, John" <j@x>
hdr|To|caf\xc3\xa9 <cafe@example.com>
hdr|To|=?utf-8?q?caf=C3=A9?= <cafe@example.com>
hdr|To|j@x (comment)
hdr|Cc|a@x,,b@y
hdr|From|<>
hdr|Resent-To|a@x
hdr|Sender|One <one@x>
hdr|Sender|one@x, two@y
hdr|Resent-Sender|one@x
hdrv|To|addr|John;john;example.com
hdrv|To|group|Team=A;a;x+B;b;y
hdrv|To|list|A;a;x,B;b;y,=G=C;c;z
hdrv|To|list|;a;x
hdrv|To|addr|Smith, John;j;x
hdr|MIME-Version|1.0
hdr|MIME-Version|1.0 (produced by me)
hdr|MIME-Version|
hdr|MIME-Version|2
hdr|MIME-Version|x.y
hdr|Content-Type|text/plain; charset="utf-8"
hdr|Content-Type|TEXT/HTML; CHARSET=US-ASCII; Format=Flowed
hdr|Content-Type|multipart/mixed; boundary="===============123=="
hdr|Content-Type|
hdr|Content-Type|garbage
hdr|Content-Type|text/plain; name*=utf-8''caf%C3%A9
hdr|Content-Type|text/plain; name="a"; NAME="b"
hdr|Content-Type|text/plain; name*0*=utf-8''%C3; name*1*=%A9
hdr|Content-Type|text/plain; name*=unknown-8bit''%E9
hdr|Content-Disposition|attachment; filename="report.pdf"
hdr|Content-Disposition|INLINE
hdr|Content-Disposition|
hdr|Content-Disposition|@bad
hdr|Content-Transfer-Encoding|base64
hdr|Content-Transfer-Encoding|Quoted-Printable
hdr|Content-Transfer-Encoding|
hdr|Content-Transfer-Encoding|7bit junk
hdr|Message-ID|<abc.123@example.com>
hdr|Message-ID|not an id
hdr|Message-ID|<abc@example.com
hdr|Message-ID|
= headerregistry: folding
hfold|Subject|Hello world
hfold|Subject|
hfold|Subject|caf\xc3\xa9 au lait
hfold|Subject|=?utf-8?q?caf=C3=A9?= au lait
hfold|Subject|a very long subject line that goes on and on and on and on and on and on and on and on
hfold|Subject|averylongwordthatcannotbebrokenanywhereatallbecauseithasnospacesinitwhatsoeverandgoesonandon
hfold|Subject|caf\xc3\xa9 caf\xc3\xa9 caf\xc3\xa9 caf\xc3\xa9 caf\xc3\xa9 caf\xc3\xa9 caf\xc3\xa9 caf\xc3\xa9 caf\xc3\xa9 caf\xc3\xa9 caf\xc3\xa9
hfold|Subject|bad\xe9byte
hfold|Subject|mixed caf\xc3\xa9 and a very long run of plain ascii words that continue for quite some way
hfold|To|John Smith <john@example.com>, Jane Doe <jane@example.com>, Bob Jones <bob@example.com>
hfold|To|caf\xc3\xa9 <cafe@example.com>
hfold|To|"Smith, John" <j@x>
hfold|To|Friends: a@x, b@y;
hfold|To|"caf\xc3\xa9, the" <cafe@example.com>
hfold|Date|Fri, 21 Nov 1997 09:55:06 -0600
hfold|Content-Type|text/plain; charset="utf-8"
hfold|Content-Type|text/plain; name="caf\xc3\xa9.txt"
hfold|Content-Type|application/octet-stream; name="a very long file name that will need to be split across several lines.txt"
hfold|Content-Type|application/octet-stream; name="caf\xc3\xa9 a very long file name with accents that will need to be split.txt"
hfold|Content-Disposition|attachment; filename="report.pdf"
hfold|Message-ID|<abc.123@example.com>
hfold|Message-ID|<averyveryveryveryveryveryveryveryveryveryveryveryverylongid@example.com>
hfold|X-Comment|text (a comment) more
hfold|X-Quoted|"quoted string" and "another one with \\"escapes\\""
hfold|MIME-Version|1.0
epol|SMTPUTF8
hfold|Subject|caf\xc3\xa9 au lait
hfold|To|caf\xc3\xa9 <caf\xc3\xa9@example.com>
epol|default|max_line_length|30
hfold|Subject|a subject that needs folding at thirty
hfold|Subject|caf\xc3\xa9 caf\xc3\xa9 caf\xc3\xa9 caf\xc3\xa9 caf\xc3\xa9
hfold|Content-Type|text/plain; name="averylongname.txt"; charset=utf-8
epol|default|max_line_length|10
hfold|Subject|caf\xc3\xa9 caf\xc3\xa9
epol|default|max_line_length|0
hfold|Subject|a very long subject line that goes on and on and on and on and on and on and on and on
= email messages: parse and headers
epol|default
parse|From: A <a@x>\nTo: B <b@y>, C <c@z>\nSubject: =?utf-8?q?caf=C3=A9?=\nDate: Fri, 21 Nov 1997 09:55:06 -0600\nMessage-ID: <1@x>\nMIME-Version: 1.0\nContent-Type: text/plain; charset=utf-8\n\nbody\n
hdrget|from
hdrget|to
hdrget|subject
hdrget|date
hdrget|message-id
hdrget|mime-version
hdrget|content-type
hdrget|x-missing
hdrall|to
ctype
param|charset
str
estr
bytes
gen
parse|Subject: one\nSubject: two\n\nx\n
hdrall|subject
set|Subject|three
set|To|a@x
set|To|b@y
set|X-A|one
set|X-A|two
hdrall|x-a
set|Subject|bad\nvalue
set|Subject|ok
dump
hdrcopy|To|Cc
hdrget|cc
setv|Bcc|addr|Blind;blind;example.com
hdrget|bcc
setv|Date|dt|2001,2,3,4,5,6,0
hdrget|date
gen
parse|Subject: caf\xc3\xa9\nTo: caf\xc3\xa9 <c@x>\n\nbody\n
hdrget|subject
gen
bgen
parse|Content-Type: text/plain; charset="utf-8"\nContent-Transfer-Encoding: base64\n\nY2Fmw6k=\n
payloadd
getc
parse|Subject: x\nContent-Type: multipart/mixed; boundary=B\n\n--B\nContent-Type: text/plain\n\nhello\n--B--\n
dump
part|0
hdrget|content-type
part|
epol|strict
parse|Subject: x\n\nbody\n
parse|From: bad@@x\n\nbody\n
hdrget|from
= email messages: content manager
epol|default
newe
setc|str|Hello, world!\n
str
getc
newe
setc|str|caf\xc3\xa9\n
getc
newe
setc|str|caf\xc3\xa9\n|charset=latin-1
getc
newe
setc|str|caf\xc3\xa9\n|cte=quoted-printable
newe
setc|str|caf\xc3\xa9\n|cte=base64
getc
newe
setc|str|plain ascii\n|cte=8bit
newe
setc|str|plain\n|cte=7bit
newe
setc|str|caf\xc3\xa9\n|cte=7bit
newe
setc|str|caf\xc3\xa9\n|cte=bogus
newe
setc|str|<p>Hi</p>\n|subtype=html
newe
setc|str|line\n|disposition=inline
newe
setc|str|data\n|filename=notes.txt
newe
setc|str|data\n|filename=caf\xc3\xa9.txt
newe
setc|str|data\n|cid=<c1@x>
newe
setc|str|data\n|params=format:flowed,delsp:yes
newe
setc|str|data\n|headers=X-One: 1~X-Two: two
newe
setc|str|data\n|headers=Bad Header
newe
setc|str|data\n|headers=To: bad@@x
newe
setc|str|a very long line of text that goes on and on and on and on and on and on and on and on and on and on\n
newe
setc|str|caf\xc3\xa9 a very long line of text that goes on and on and on and on and on and on and on and on and on and on\n
newe
setc|str|\xd0\xbf\xd1\x80\xd0\xb8\xd0\xb2\xd0\xb5\xd1\x82 \xd0\xbf\xd1\x80\xd0\xb8\xd0\xb2\xd0\xb5\xd1\x82 \xd0\xbf\xd1\x80\xd0\xb8\xd0\xb2\xd0\xb5\xd1\x82\n
newe
setc|str|1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11\n12 caf\xc3\xa9\n
newe
setc|str|no newline
getc
newe
setc|str|
newe
setc|str|crlf\r\nlines\r\n
newe
setc|bytes|GIF89a\x00\x01binary|maintype=image|subtype=gif
getc
newe
setc|bytes|some bytes|maintype=application|subtype=octet-stream|cte=quoted-printable
newe
setc|bytes|some bytes\t \n|maintype=application|subtype=x-thing|cte=quoted-printable
newe
setc|bytes|ascii|maintype=application|subtype=x|cte=7bit
newe
setc|bytes|caf\xc3\xa9|maintype=application|subtype=x|cte=7bit
newe
setc|bytes|caf\xc3\xa9|maintype=application|subtype=x|cte=8bit
newe
setc|bytes|data|maintype=application|subtype=pdf|filename=r.pdf
newe
setc|bytes|data
newe
setc|msg|Subject: inner\n\ninner body\n
getc
newe
setc|msg|Subject: inner\n\ninner body\n|subtype=partial
newe
setc|msg|Subject: inner\n\ninner body\n|cte=base64
newe
setc|msg|Subject: inner\n\ninner body\n|subtype=external-body
newe
setc|msg|Subject: inner\n\ninner body\n|subtype=external-body|cte=8bit
newe
setc|msg|Subject: inner\n\ninner body\n|subtype=news
newe|MIMEPart
setc|str|part text\n
newe
setc|str|x\n
setc|str|y\n
mkmp|mixed
setc|str|z\n
parse|Content-Type: message/delivery-status\n\nReporting-MTA: dns; x\n
getc
parse|Content-Type: application/x-thing\n\nabc\n
getc
parse|Content-Type: foo/bar\n\nabc\n
getc
parse|Content-Type: text/plain; charset=bogus-charset\n\nabc\n
getc
parse|Content-Type: text/plain; charset=latin-1\nContent-Transfer-Encoding: quoted-printable\n\ncaf=E9\n
getc
getc|strict
= email messages: multipart construction
epol|default
newe
set|Subject|Multi
set|From|a@x
setc|str|plain body\n
addc|alternative|str|<p>html body</p>\n|subtype=html
addc|attachment|bytes|PDFDATA|maintype=application|subtype=pdf|filename=report.pdf
gen
body
body|plain
body|html
body|related
body|nothing
atts
iparts
part|0
iparts
isatt
part|1
isatt
part|
newe
setc|str|text\n
mkmp|related
addc|related|bytes|IMG|maintype=image|subtype=png|cid=<img1>
dump
body
atts
newe
mkmp|mixed|XYZ
dump
mkmp|mixed
mkmp|alternative
mkmp|related
newe
mkmp|alternative
mkmp|related
dump
newe
set|Content-Type|text/plain
set|X-Keep|kept
mkmp|mixed
dump
newe
addc|attachment|str|notes\n|filename=n.txt
dump
clearc
clear
parse|Content-Type: multipart/related; boundary=R; start="<b@x>"\n\n--R\nContent-Type: image/png\nContent-ID: <a@x>\n\nAAA\n--R\nContent-Type: text/html\nContent-ID: <b@x>\n\n<p>x</p>\n--R--\n
body
atts
parse|Content-Type: multipart/related; boundary=R; start="<none@x>"\n\n--R\nContent-Type: text/html\n\n<p>x</p>\n--R\nContent-Type: image/png\n\nAAA\n--R--\n
body
atts
parse|Content-Type: multipart/related; boundary=R\n\n--R--\n
body
atts
parse|Content-Type: multipart/mixed; boundary=M\n\n--M\nContent-Type: multipart/alternative; boundary=A\n\n--A\nContent-Type: text/plain\n\nplain\n--A\nContent-Type: text/html\n\nhtml\n--A--\n--M\nContent-Type: text/plain\nContent-Disposition: attachment; filename=a.txt\n\natt\n--M\nContent-Type: text/plain\n\nsecond plain\n--M--\n
body
body|plain
body|html
atts
iparts
part|1
isatt
part|
parse|Content-Type: multipart/mixed; boundary=M\n\n--M\nContent-Type: text/plain\n\none\n--M\nContent-Type: text/plain\n\ntwo\n--M\nContent-Type: text/html\n\nthree\n--M\nContent-Type: text/html\n\nfour\n--M--\n
atts
parse|Content-Type: multipart/alternative; boundary=A\n\n--A\nContent-Type: text/plain\n\nx\n--A--\n
atts
parse|Content-Type: text/plain\n\nx\n
atts
iparts
body
parse|Content-Type: text/plain\nContent-Disposition: attachment\n\nx\n
body
isatt
parse|Content-Type: multipart/mixed; boundary=M\n\npreamble only\n
atts
body
newe|MIMEPart
estr
newe|EmailMessage
set|Subject|caf\xc3\xa9
estr
asstr
asstr|0|20
c32
= mime
c32
mime|base|text|plain
gen
mime|base|application|x-thing|name=thing.bin|@pol
mime|base|text|plain|charset=*utf-8''caf\xc3\xa9
mime|nonmulti|text|plain
mattach|nope
mime|text|hello world\n|plain|-
gen
mime|text|caf\xc3\xa9\n|plain|-
gen
bgen
mime|text|caf\xc3\xa9\n|html|iso-8859-1
gen
mime|text|plain\n|plain|utf-8
gen
mime|text|caf\xc3\xa9\n|plain|us-ascii
mime|text|bad\xe9\n|plain|-
mime|text|x\n|plain|-|@pol
mattach|nope
mime|image|GIF89a\x01\x00\x01\x00\x80\x00\x00|-
gen
mime|image|\x89PNG\r\n\x1a\n0000|-
mime|image|\xff\xd8\xff\xe0\x00\x10JFIF\x00|-
mime|image|\xff\xd8\xff\xdbxx|-
mime|image|BMxxxx|-|name=x.bmp
mime|image|unknown data|-
mime|image|unknown data|png
mime|image|abc|png|@enc=noop
gen
mime|image|abc|png|@enc=quopri
mime|image|abc|png|@enc=7or8bit
imgwhat|MMxx
imgwhat|IIxx
imgwhat|\x01\xdaxx
imgwhat|P1 rest
imgwhat|P5\nrest
imgwhat|P6\trest
imgwhat|P7 rest
imgwhat|Y\xa6j\x95rest
imgwhat|#define x
imgwhat|RIFFxxxxWEBPrest
imgwhat|v/1\x01rest
imgwhat|GIF87a
imgwhat|
imgwhat|xxxxxxExifxx
audwhat|FORMxxxxAIFFrest
audwhat|FORMxxxxAIFCrest
audwhat|FORMxxxxXXXXrest
audwhat|.snd rest
audwhat|RIFFxxxxWAVEfmt rest
audwhat|RIFFxxxxWAVEdata
audwhat|nothing
mime|audio|.snd\x00\x00|-
gen
mime|audio|nothing|-
mime|audio|nothing|mpeg|@enc=noop
mime|app|\x00\x01\x02binary|octet-stream
gen
mime|app|data|-
mime|app|data|pdf|name=r.pdf
mime|app|data|json|@enc=7or8bit
mime|app|caf\xc3\xa9|json|@enc=7or8bit
mime|msg|Subject: inner\n\nbody\n|rfc822
gen
mattach|nope
mime|msg|Subject: inner\n\nbody\n|rfc822|@pol
mime|multi|mixed|-|2
gen
mime|multi|alternative|BOUNDARY|0
gen
mattach|added part\n
gen
mime|multi|related|B|1|type=text/html
gen
epol|default
mime|text|caf\xc3\xa9\n|plain|-|@pol
gen
estr
mime|multi|mixed|B|2|@pol
gen
c32
= generator
parse|From: a@example.com\nSubject: Hi\n\nFrom the start\nline\nFrom inside\n
gen
gen|0
gen|1
str
bytes
bgen
bgen|1
gen|-|-|\r\n
bgen|-|-|\r\n
unixfrom|From a@b Mon Jan  1 00:00:00 2024
gen|-|-|-|1
bgen|-|-|-|1
str|1
parse|Subject: a very long subject line that goes on and on and on and on and on and on and on\n\nbody\n
gen
gen|-|0
gen|-|40
str|0|-
str|0|30
pol|max_line_length|30
gen|-|-|-|0|1
pol
parse|Subject: x\nX-Folded: one\n two\n\nbody
gen
gen|-|-|\r\n
parse|Subject: x\r\n\r\nline1\rline2\r\nline3\n
gen
gen|-|-|\r\n
parse|Subject: x\n\n
gen
new
gen
set|Subject|s
gen
set|X-Bad|bad\nInjected: yes
gen
bgen
del|X-Bad
set|X-Ok|ok\n continued
gen
pol|verify_generated_headers|False
new
set|X-Bad|bad\nInjected: yes
gen|-|-|-|0|1
pol
new
set|X-None|-
gen
parseb|Subject: caf\xe9\nContent-Type: text/plain; charset=iso-8859-1\n\ncaf\xe9 au lait\nFrom here\n
gen
bgen
bgen|1
str
bytes
pol|cte_type|7bit
bgen|-|-|-|0|1
pol
parseb|Subject: x\n\nbody \xff\n
gen
bgen
parseb|Content-Type: text/plain; charset=utf-8\n\ncaf\xc3\xa9 \xff\n
gen
parseb|Content-Type: text/plain; charset*=utf-8''x\n\n\xff\n
gen
parse|Content-Type: multipart/mixed\n\n
gen
new
set|Content-Type|multipart/mixed
attach|Subject: one\n\nfirst\n
attach|Subject: two\n\nsecond\n
gen
get|content-type
boundary
new
set|Content-Type|multipart/alternative; boundary="bnd"
attach|Content-Type: text/plain\n\nplain\n
gen
parse|Content-Type: multipart/mixed; boundary=XYZ\n\n--XYZ\n\none\n--XYZ--\n
setp|raw string payload
gen
parse|Content-Type: multipart/signed; boundary=S\n\n--S\nSubject: a very long subject line that goes on and on and on and on and on and on and on\n\nsigned\n--S--\n
gen
parse|Content-Type: multipart/mixed; boundary=M\nSubject: a very long subject line that goes on and on and on and on and on and on and on\n\n--M\nSubject: a very long subject line that goes on and on and on and on and on and on and on\n\npart\n--M--\n
gen
parse|Content-Type: message/rfc822\n\n
gen
bgen
new
set|Content-Type|message/rfc822
gen
bgen
new
set|Content-Type|message/rfc822
setp|caf\xc3\xa9 str
gen
bgen
parse|Content-Type: multipart/mixed; boundary=B\n\n--B\nContent-Type: text/plain\n\nhello\n--B\nContent-Type: image/gif\nContent-Description: a picture\nContent-Disposition: attachment; filename=p.gif\nContent-Transfer-Encoding: base64\n\nR0lG\n--B\nContent-Type: application/x-thing\n\nthing\n--B--\n
dgen
dgen|-|-|[%(maintype)s/%(subtype)s %(description)r %(encoding)s 100%%]
dgen|-|-|%(nope)s
dgen|-|-|%(type)d
dgen|-|-|%(type)x
dgen|-|-|%(type)c
dgen|-|-|%(type)f
mkbnd
mkbnd|some text
'''


class RandomSteps:
    '''steps that are made of random pieces'''

    LINES = ['', '', '', '--A', '--A', '--A', '--A--', '--A-- ', '--A\t',
             '--B', '--B', '--B--', 'Content-Type: multipart/mixed; boundary=A',
             'Content-Type: multipart/mixed; boundary=B',
             'Content-Type: multipart/digest; boundary=B',
             'Content-Type: multipart/mixed',
             'Content-Type: message/rfc822', 'Content-Type: text/plain',
             'Content-Type: message/delivery-status', 'Subject: x',
             'Subject: caf\u00e9', ' folded', '\tfolded', 'text', 'some text',
             'From a@b', 'From a@b', ': no name', 'To: a@b',
             'Content-Transfer-Encoding: base64', 'X: \xff']
    LETTERS = ['\u00c9', '\u0130', '\u03a3', '\u1e9e', '\u212a', '\u0661',
               '\u00b2', '\u0967', '\uff11', '\u01c5', '\u0345', 'A', 'b',
               '1', '0', 'K', '-', '\U0001d7ce', '\U00010400', '\u00a0',
               '\u3000']

    def __init__(self):
        self.rnd = random.Random(int(os.environ.get('SEED', 29)))
        self.count = int(os.environ.get('COUNT', 300))

    def quoted(self, s):
        for old, new in (('\\', '\\\\'), ('\r', '\\r'), ('\n', '\\n'),
                         ('\t', '\\t'), ('\xa0', '\\xc2\\xa0'),
                         ('\u3000', '\\xe3\\x80\\x80'), ('\xff', '\\xff')):
            s = s.replace(old, new)
        return s

    def message(self):
        rnd = self.rnd
        out = []
        if rnd.random() < 0.7:
            out = [rnd.choice(self.LINES[12:19]), '']
        out += rnd.choices(self.LINES, k=rnd.randint(1, 22))
        if rnd.random() < 0.5:
            sep = ['\n']
        else:
            sep = ['\n', '\n', '\r\n', '\r']
        return ''.join(s + rnd.choice(sep) for s in out[:-1]) + out[-1]

    def feeds(self):
        rnd = self.rnd
        s = self.message()
        cuts = sorted(rnd.randint(0, len(s))
                      for _ in range(rnd.randint(0, 6)))
        parts = [s[a:b] for a, b in zip([0] + cuts, cuts + [len(s)])]
        kind = rnd.choice(['-', '-', '-', 'b', 'h'])
        return 'feeds|%s|%s' % (kind, '|'.join(map(self.quoted, parts)))

    def word(self, n=4):
        return ''.join(self.rnd.choices(self.LETTERS,
                                        k=self.rnd.randint(1, n)))

    def number(self):
        rnd = self.rnd
        return rnd.choice(['1', '0', '12', '\u0661', '\u0967\u0660',
                           '\u00b2', '99999999999999999999', '01',
                           '\u00b9\u0661', '9223372036854775806',
                           self.word(2)])

    def letters(self):
        rnd = self.rnd
        q = self.quoted
        kind = rnd.randrange(10)
        if kind == 0:
            return 'hvp|parse_mime_version|' + q(
                rnd.choice(['', ' ']) + self.number() + rnd.choice(
                    ['.', ' . ', '']) + self.number())
        if kind == 1:
            return 'hvp|parse_content_type_header|text/plain' + q(''.join(
                '; %s*%s%s=v%d' % (rnd.choice('xX'), self.number(),
                                   rnd.choice(['', '*']), i)
                for i in range(rnd.randint(1, 4))))
        if kind == 2:
            return 'hdr|MIME-Version|' + q('%s.%s' % (self.number(),
                                                      self.number()))
        if kind == 3:
            fn = rnd.choice(['parse_content_type_header',
                             'parse_content_disposition_header',
                             'parse_content_transfer_encoding_header'])
            s = self.word()
            if fn == 'parse_content_type_header':
                s += '/' + self.word()
            return 'hvp|%s|%s' % (fn, q(s + '; %s=1' % self.word()))
        if kind == 4:
            verb = rnd.choice(['pdtz', 'pd', 'p2dt', 'hdr|Date'])
            line = q('|%s, %s %s %s %s:%s %s' % (
                rnd.choice(['Mon', 'MON', '\u212aon']), self.number(),
                rnd.choice(['Jan', '\u017fep', 'MAY', 'mar']),
                rnd.choice(['1999', '\u0661\u0669\u0669\u0669', '\u00b2000',
                            self.number()]), self.number(), self.number(),
                rnd.choice(['GMT', 'e\u017ft', '+0100', '-2400',
                            '+2359', self.number(), '+9999999999',
                            '+999999999999', '+9999999999999999999',
                            '-\u0661\u0660\u0660',
                            '', 'E\u0455T'])))
            # the unit has no larger numbers in the tuple of a date
            if verb[0:2] == 'pd':
                line = line.replace('99999999999999999999', '999999999999')
                line = line.replace('9999999999999999999', '999999999999')
            return verb + line
        if kind == 5:
            name = self.word()
            other = rnd.choice([name.lower(), name.upper(), self.word()])
            return 'new\nset|%s|v\nget|%s\nhas|%s\ndel|%s\ndump' % (
                (q(name),) + (q(other),) * 3)
        if kind == 6:
            name = self.word()
            other = rnd.choice([name.lower(), name.upper(), self.word()])
            return ('parse|Content-Type: %s/x; %s=1; b=2\\n\\n\nctype\nparams\n'
                    'param|%s\nsetparam|%s|v\ndelparam|%s\ndump' % (
                        (q(self.word()), q(name)) + (q(other),) * 3))
        if kind == 7:
            return 'charset|' + q(self.word())
        if kind == 8:
            name = rnd.choice(['x', 'X_1', self.word(2)])
            return 'decparams|text/plain|' + q('|'.join(
                '%s*%s%s=v%d' % (name, rnd.choice(
                    ['', '0', '1', '2', '01', '99999999999999999999',
                     '99999999999999999998', '9223372036854775807']),
                                 rnd.choice(['', '*']), i)
                for i in range(rnd.randint(1, 5))))
        return 'dechdr|=?%s?%s?QUJD?=' % (q(self.word()),
                                          rnd.choice('bBqQ'))

    def text(self):
        out = ['= feeding random messages piece by piece']
        for i in range(self.count):
            if i % 10 == 0:
                out.append('pol|raise_on_defect|%s' % (i % 20 == 10))
            out.append(self.feeds())
        out += ['pol', '= letters and digits beyond ASCII']
        for _ in range(self.count):
            out.append(self.letters())
        return '\n' + '\n'.join(out) + '\n'


if __name__ == '__main__':
    netscript.generate('Email', Runner(), SCRIPTS + RandomSteps().text())
