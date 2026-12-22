"""Goldens of units/fpc/Expat from CPython 3.12.

    /usr/bin/python3.12 -u src/pyexpat_goldens.py [-v]

Run it with a Python whose pyexpat uses the libexpat of the system, which
is the library test_Expat loads. The steps are those of netscript,
"verb|argument|...", with the answer of real CPython. A parser has a
handler for every event that records it as NAME(arguments); the answer
of a parse is what the handlers recorded, one a line, then the result or
the error with its code, lineno and offset. A handler named in "raise"
raises ValueError('NAME'). What depends on the build of libexpat (its
version and features) is not printed."""

import io
import sys

import netscript

from xml.parsers import expat  # noqa: E402

HANDLERS = [
    'StartElementHandler', 'EndElementHandler',
    'ProcessingInstructionHandler', 'CharacterDataHandler',
    'UnparsedEntityDeclHandler', 'NotationDeclHandler',
    'StartNamespaceDeclHandler', 'EndNamespaceDeclHandler',
    'CommentHandler', 'StartCdataSectionHandler', 'EndCdataSectionHandler',
    'DefaultHandler', 'DefaultHandlerExpand', 'NotStandaloneHandler',
    'ExternalEntityRefHandler', 'StartDoctypeDeclHandler',
    'EndDoctypeDeclHandler', 'EntityDeclHandler', 'XmlDeclHandler',
    'ElementDeclHandler', 'AttlistDeclHandler', 'SkippedEntityHandler']

ATTRS = ['buffer_text', 'buffer_size', 'buffer_used', 'ordered_attributes',
         'specified_attributes', 'namespace_prefixes', 'ErrorCode',
         'ErrorLineNumber', 'ErrorColumnNumber', 'ErrorByteIndex',
         'CurrentLineNumber', 'CurrentColumnNumber', 'CurrentByteIndex']


def data_of(s):
    """the bytes of a step's argument"""
    return s.encode('utf-8', 'surrogateescape')


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__(None)
        self.p = None
        self.log = []
        self.raising = set()
        self.ret = {}
        self.sub = None

    def error(self, e):
        r = '%s: %s' % (type(e).__name__, e)
        if isinstance(e, expat.ExpatError):
            r += ' (code=%r lineno=%r offset=%r)' % (e.code, e.lineno,
                                                     e.offset)
        return r

    def handler(self, name):
        def h(*args):
            if name == 'CharacterDataHandler' and self.ctx:
                self.log.append('context %r' % (self.p.GetInputContext(),))
            self.log.append('%s%r' % (name, args))
            if name in self.raising:
                raise ValueError(name)
            if name == 'ExternalEntityRefHandler' and self.sub is not None:
                sub = self.p.ExternalEntityParserCreate(args[0])
                self.log.append('sub ' + self.parse_with(sub, self.sub, True))
                return 1
            return self.ret.get(name)
        return h

    def install(self, p, names):
        for n in names:
            setattr(p, n, self.handler(n))

    def do_create(self, *opts):
        """create|enc=E|sep=S|none=H,H: a parser; none lists the handlers
        that are left unset (all are set otherwise)"""
        o = dict(opt.partition('=')[::2] for opt in opts)
        kw = {}
        if 'enc' in o:
            kw['encoding'] = o['enc']
        if 'sep' in o:
            kw['namespace_separator'] = o['sep']
        self.p = expat.ParserCreate(**kw)
        skip = o.get('none', '').split(',')
        self.install(self.p, [n for n in HANDLERS if n not in skip])
        self.raising = set()
        self.ret = {'NotStandaloneHandler': 1, 'ExternalEntityRefHandler': 1}
        self.sub = None
        self.ctx = False
        return ''

    def do_set(self, attr, value):
        setattr(self.p, attr, eval(value))
        return ''

    def do_get(self, attr):
        return getattr(self.p, attr)

    def do_info(self):
        return ' '.join('%s=%r' % (a, getattr(self.p, a)) for a in ATTRS)

    def do_unset(self, name):
        setattr(self.p, name, None)
        return ''

    def do_handler(self, name):
        return 'set' if getattr(self.p, name) is not None else 'None'

    def do_raise(self, name):
        self.raising.add(name)
        return ''

    def do_ret(self, name, value):
        self.ret[name] = eval(value)
        return ''

    def do_ctx(self):
        self.ctx = True
        return ''

    def do_sub(self, text):
        """the text of the external entities"""
        self.sub = text
        return ''

    def parse_with(self, p, data, final, as_bytes=False):
        self.log = [] if p is self.p else self.log
        mark = len(self.log)
        try:
            if as_bytes:
                r = repr(p.Parse(data_of(data), final))
            else:
                r = repr(p.Parse(data, final))
        except Exception as e:
            r = self.error(e)
        lines = self.log[mark:]
        if p is not self.p:
            del self.log[mark:]
        return '\n'.join(lines + [r])

    def do_parse(self, data='', final='1'):
        return self.parse_with(self.p, data, final == '1')

    def do_parseb(self, data='', final='1'):
        return self.parse_with(self.p, data, final == '1', True)

    def do_parsefile(self, data):
        self.log = []
        try:
            r = repr(self.p.ParseFile(io.BytesIO(data_of(data))))
        except Exception as e:
            r = self.error(e)
        return '\n'.join(self.log + [r])

    def do_base(self, *v):
        if v:
            self.p.SetBase(v[0])
            return ''
        return self.p.GetBase()

    def do_context(self):
        return self.p.GetInputContext()

    def do_paramentity(self, flag):
        return self.p.SetParamEntityParsing(int(flag))

    def do_foreign(self, flag='1'):
        self.p.UseForeignDTD(flag == '1')
        return ''

    def do_deferral(self, *v):
        if v:
            self.p.SetReparseDeferralEnabled(v[0] == '1')
            return ''
        return self.p.GetReparseDeferralEnabled()

    def do_errorstring(self, code):
        return expat.ErrorString(int(code))

    def do_version(self):
        return (expat.EXPAT_VERSION.startswith('expat_'),
                len(expat.version_info), expat.native_encoding)

    def do_code(self, name):
        msg = getattr(expat.errors, name)
        return '%s %r %r' % (msg, expat.errors.codes[msg],
                             expat.errors.messages[expat.errors.codes[msg]])

    def do_const(self, name):
        return getattr(expat.model, name)

    def do_paramconst(self, name):
        return getattr(expat, name)


SCRIPTS = r'''
= the module
version
errorstring|0
errorstring|2
errorstring|4
errorstring|7
errorstring|9
errorstring|27
errorstring|1000
code|XML_ERROR_SYNTAX
code|XML_ERROR_NO_ELEMENTS
code|XML_ERROR_INVALID_TOKEN
code|XML_ERROR_TAG_MISMATCH
code|XML_ERROR_UNDEFINED_ENTITY
code|XML_ERROR_UNBOUND_PREFIX
code|XML_ERROR_RESERVED_PREFIX_XML
code|XML_ERROR_INVALID_ARGUMENT
code|XML_ERROR_NO_BUFFER
code|XML_ERROR_AMPLIFICATION_LIMIT_BREACH
const|XML_CTYPE_EMPTY
const|XML_CTYPE_SEQ
const|XML_CQUANT_PLUS
paramconst|XML_PARAM_ENTITY_PARSING_NEVER
paramconst|XML_PARAM_ENTITY_PARSING_UNLESS_STANDALONE
paramconst|XML_PARAM_ENTITY_PARSING_ALWAYS

= a document and its events
create
info
parse|<?xml version="1.0"?><!-- c --><a x="1" y='2'>t<b/>&amp;&#65;<?pi data?><![CDATA[<c>]]></a>
info
parse|<a/>
create
parse|<a>
info
create
parse|<a>|0
parse|</a>|1
create
parse|<?xml version="1.0" encoding="utf-8" standalone="yes"?><r/>
create
parse|<r>a|0
parse|b</r>
create
parse|<r>\n  <s>x</s>\r\n</r>
create
parse|<r>é€😀</r>
create
parseb|<r>\xc3\xa9</r>
create
parseb|<?xml version="1.0" encoding="iso-8859-1"?><r>\xe9</r>
create|enc=iso-8859-1
parseb|<r>\xe9</r>
create|enc=utf-16
parseb|<\x00r\x00/\x00>\x00
create
parseb|<?xml version="1.0" encoding="cp1252"?><r>\x80</r>
create
parseb|<?xml version="1.0" encoding="nope"?><r/>
create
parseb|<?xml version="1.0" encoding="shift_jis"?><r/>
create
parseb|<?xml version="1.0" encoding="koi8-r"?><r>\xc1</r>
create
parseb|<?xml version="1.0" encoding="ascii"?><r>\xc1</r>
create
parseb|<r>\xff</r>
create
parse|<r>a</r>|0
info
parse||1

= errors
create
parse|<a></b>
info
create
parse|<a>
create
parse|
create
parse|<a/><b/>
create
parse|<a x="1" x="2"/>
create
parse|<a>&nope;</a>
create
parse|<a>&#0;</a>
create
parse|<a><</a>
create
parse|<a>\n</b>
create
parse|<?xml version="1.0"?>\n<a></a>\n<?xml version="1.0"?>
create
parse|<a><![CDATA[x</a>
create
parse|<a/>
parse|<b/>
create
parse|<p:a/>
create
parse|<a xmlns:xml="x"/>

= namespaces
create|sep=}
parse|<a xmlns="u" xmlns:p="v"><p:b p:c="1" d="2"/><e/></a>
create|sep=\p
parse|<a xmlns="u"><b/></a>
create|sep=}
set|namespace_prefixes|True
get|namespace_prefixes
parse|<p:a xmlns:p="v"><p:b/></p:a>
create|sep=}
parse|<p:a/>
create
parse|<p:a xmlns:p="v"/>

= attributes and the buffer
create
set|ordered_attributes|True
get|ordered_attributes
parse|<a z="1" y="2" x="3"/>
create
parse|<!DOCTYPE a [<!ATTLIST a d CDATA "dflt">]><a x="1"/>
create
set|specified_attributes|True
parse|<!DOCTYPE a [<!ATTLIST a d CDATA "dflt">]><a x="1"/>
create
set|buffer_text|True
get|buffer_text
get|buffer_used
parse|<a>one&amp;two<![CDATA[three]]>four<b/>five</a>
create
set|buffer_text|True
parse|<a>abc|0
get|buffer_used
parse|def</a>
create
set|buffer_size|4
get|buffer_text
get|buffer_size
parse|<a>ab&amp;cdefgh&amp;i</a>
set|buffer_size|0
set|buffer_size|-1
set|buffer_size|2147483648
create
set|buffer_text|True
set|buffer_size|3
parse|<a>abcdef</a>
set|buffer_text|False
get|buffer_text

= the doctype and declarations
create
parse|<!DOCTYPE r PUBLIC "-//P//X" "r.dtd" [\n<!ELEMENT r (a, b*, (c \p d)+, e?)>\n<!ELEMENT a EMPTY>\n<!ELEMENT b ANY>\n<!ELEMENT c (#PCDATA)>\n<!ELEMENT d (#PCDATA \p a)*>\n<!ATTLIST r x CDATA #REQUIRED y (p\pq) "p" z CDATA #FIXED "f">\n<!ENTITY e "entity text">\n<!ENTITY % pe "param">\n<!ENTITY ext SYSTEM "ext.xml">\n<!ENTITY un SYSTEM "un.bin" NDATA png>\n<!NOTATION png SYSTEM "image/png">\n]>\n<r x="1">&e;</r>
create
parse|<!DOCTYPE r SYSTEM "r.dtd"><r>&ext;</r>
create
paramentity|2
parse|<!DOCTYPE r SYSTEM "r.dtd"><r/>
create
ret|NotStandaloneHandler|0
parse|<?xml version="1.0" standalone="no"?><!DOCTYPE r SYSTEM "r.dtd"><r/>
create
sub|<x>sub text</x>
parse|<!DOCTYPE r [<!ENTITY ext SYSTEM "ext.xml">]><r>&ext;</r>
create
ret|ExternalEntityRefHandler|0
parse|<!DOCTYPE r [<!ENTITY ext SYSTEM "ext.xml">]><r>&ext;</r>
create
foreign
parse|<r/>
create
parse|<r/>
foreign
create|none=DefaultHandler,DefaultHandlerExpand
parse|<!DOCTYPE r [<!ENTITY e "x">]><r>&e;&amp;</r>
create|none=DefaultHandlerExpand
parse|<!DOCTYPE r [<!ENTITY e "x">]><r>&e;</r>
create|none=DefaultHandler
parse|<!DOCTYPE r [<!ENTITY e "x">]><r>&e;</r>

= exceptions in handlers
create
raise|StartElementHandler
parse|<a><b/></a>
info
handler|StartElementHandler
handler|EndElementHandler
create
raise|CharacterDataHandler
parse|<a>x<b/>y</a>
create
set|buffer_text|True
raise|CharacterDataHandler
parse|<a>x<b/>y</a>
create
raise|EndElementHandler
parse|<a>x</a>
create
raise|CommentHandler
parse|<a><!--c--></a>
create
raise|ExternalEntityRefHandler
parse|<!DOCTYPE r [<!ENTITY ext SYSTEM "e">]><r>&ext;</r>
create
raise|XmlDeclHandler
parse|<?xml version="1.0"?><a/>

= setting handlers
create
unset|StartElementHandler
handler|StartElementHandler
handler|EndElementHandler
parse|<a>t</a>
create|none=CharacterDataHandler
parse|<a>t</a>

= ParseFile, base, context and deferral
create
parsefile|<a>file text</a>
create
parsefile|<a>
create
base
base|http://x/y/
base
parse|<!DOCTYPE r [<!ENTITY ext SYSTEM "e.xml">]><r>&ext;</r>
create
ctx
parse|<a>x</a>
context
create
deferral
deferral|0
deferral
deferral|1
deferral
'''


if __name__ == '__main__':
    netscript.generate('Expat', Runner(), SCRIPTS)
