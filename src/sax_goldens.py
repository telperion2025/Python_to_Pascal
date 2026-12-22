"""Goldens of units/fpc/Sax from CPython 3.12.

    /usr/bin/python3.12 -u src/sax_goldens.py [-v]

Run it with a Python whose pyexpat uses the libexpat of the system, which
is the library test_Sax loads through the Expat unit. The steps are those
of netscript, "verb|argument|...", with the answer of real CPython. The
handlers of a reader record their calls as NAME(arguments), one a line;
consecutive characters() calls are joined into one, because where Expat
cuts character data depends on its version. "-" stands for None. A
handler that records an error with the "keep" mode returns, and the
steps never parse again after such an error (what Expat does then
depends on its version)."""

import io
import os
import sys

import netscript

import xml.sax  # noqa: E402
from xml.sax import handler, saxutils, xmlreader, expatreader  # noqa: E402
from xml.sax import SAXException, SAXParseException  # noqa: E402


def opt(s):
    return None if s == '-' else s


def data_of(s):
    return s.encode('utf-8', 'surrogateescape')


class Log:
    def __init__(self):
        self.lines = []

    def add(self, line):
        if line.startswith('characters(') and self.lines and \
                self.lines[-1].startswith('characters('):
            prev = eval(self.lines[-1][len('characters('):-1])
            cur = eval(line[len('characters('):-1])
            line = 'characters(%r)' % (prev + cur)
            self.lines[-1] = line
            return
        self.lines.append(line)

    def take(self):
        r, self.lines = self.lines, []
        return r


class Content(handler.ContentHandler):
    def __init__(self, log, runner, mark=''):
        super().__init__()
        self.log = log
        self.runner = runner
        self.mark = mark

    def rec(self, s):
        self.log.add(self.mark + s)

    def setDocumentLocator(self, locator):
        super().setDocumentLocator(locator)
        self.rec('setDocumentLocator')

    def startDocument(self):
        self.rec('startDocument')

    def endDocument(self):
        self.rec('endDocument')

    def startPrefixMapping(self, prefix, uri):
        self.rec('startPrefixMapping(%r, %r)' % (prefix, uri))

    def endPrefixMapping(self, prefix):
        self.rec('endPrefixMapping(%r)' % (prefix,))

    def startElement(self, name, attrs):
        self.rec('startElement(%r, %r)' % (name, attrs.items()))
        self.special(name)

    def endElement(self, name):
        self.rec('endElement(%r)' % (name,))

    def startElementNS(self, name, qname, attrs):
        self.rec('startElementNS(%r, %r, %r, %r)' % (
            name, qname, attrs.items(), attrs.getQNames()))
        self.special(name[1])

    def endElementNS(self, name, qname):
        self.rec('endElementNS(%r, %r)' % (name, qname))

    def characters(self, content):
        self.rec('characters(%r)' % (content,))

    def ignorableWhitespace(self, whitespace):
        self.rec('ignorableWhitespace(%r)' % (whitespace,))

    def processingInstruction(self, target, data):
        self.rec('processingInstruction(%r, %r)' % (target, data))

    def skippedEntity(self, name):
        self.rec('skippedEntity(%r)' % (name,))

    def special(self, name):
        """the element names that do something"""
        r = self.runner
        if name == 'boom':
            raise ValueError('boom')
        if name == 'swap' and r.p is not None:
            r.p.setContentHandler(Content(self.log, r, '2:'))
        if name == 'where':
            loc = self._locator
            self.rec('locator line=%r col=%r' % (loc.getLineNumber(),
                                                  loc.getColumnNumber()))
        if name == 'xmlstring' and r.p is not None:
            try:
                v = r.p.getProperty(handler.property_xml_string)
                self.rec('xml-string %s' % type(v).__name__)
            except Exception as e:
                self.rec(r.error(e))
        if name == 'setfeature' and r.p is not None:
            try:
                r.p.setFeature(handler.feature_namespaces, True)
            except Exception as e:
                self.rec(r.error(e))
        if name == 'lexoff' and r.p is not None:
            r.p.setProperty(handler.property_lexical_handler, None)


class DTD(handler.DTDHandler):
    def __init__(self, log):
        self.log = log

    def notationDecl(self, name, publicId, systemId):
        self.log.add('notationDecl(%r, %r, %r)' % (name, publicId, systemId))

    def unparsedEntityDecl(self, name, publicId, systemId, ndata):
        self.log.add('unparsedEntityDecl(%r, %r, %r, %r)' % (
            name, publicId, systemId, ndata))


class Resolver(handler.EntityResolver):
    def __init__(self, log, texts):
        self.log = log
        self.texts = texts

    def resolveEntity(self, publicId, systemId):
        self.log.add('resolveEntity(%r, %r)' % (publicId, systemId))
        src = xmlreader.InputSource(systemId)
        src.setCharacterStream(io.StringIO(self.texts.get(systemId, '')))
        return src


class Errors(handler.ErrorHandler):
    def __init__(self, log, runner):
        self.log = log
        self.runner = runner
        self.keep = False

    def fatalError(self, exception):
        self.log.add('fatalError(%s)' % self.runner.error(exception))
        if not self.keep:
            raise exception

    def error(self, exception):
        self.log.add('error(%s)' % exception)
        raise exception


class Lexical(handler.LexicalHandler):
    def __init__(self, log):
        self.log = log

    def comment(self, content):
        self.log.add('comment(%r)' % (content,))

    def startDTD(self, name, public_id, system_id):
        self.log.add('startDTD(%r, %r, %r)' % (name, public_id, system_id))

    def endDTD(self):
        self.log.add('endDTD')

    def startCDATA(self):
        self.log.add('startCDATA')

    def endCDATA(self):
        self.log.add('endCDATA')


class Loc(xmlreader.Locator):
    def __init__(self, sysid, pubid, line, col):
        self.v = (sysid, pubid, line, col)

    def getSystemId(self):
        return self.v[0]

    def getPublicId(self):
        return self.v[1]

    def getLineNumber(self):
        return self.v[2]

    def getColumnNumber(self):
        return self.v[3]


def num(s):
    return None if s == '-' else int(s)


def items_ns(args):
    """uri|local|qname|value, ...: the dicts of AttributesNSImpl"""
    attrs, qnames = {}, {}
    for i in range(0, len(args), 4):
        k = (opt(args[i]), args[i + 1])
        qnames[k] = args[i + 2]
        attrs[k] = args[i + 3]
    return attrs, qnames


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__(None)
        self.log = Log()
        self.texts = {}
        self.p = None
        self.g = None
        self.out = None

    def error(self, e):
        r = '%s: %s' % (type(e).__name__, e)
        if isinstance(e, SAXException) and e.getException() is not None:
            x = e.getException()
            r += ' [%s' % type(x).__name__
            if hasattr(x, 'code'):
                r += ' code=%r' % x.code
            r += ']'
        return r

    def handlers(self, p):
        self.content = Content(self.log, self)
        self.errors = Errors(self.log, self)
        self.lexical = Lexical(self.log)
        p.setContentHandler(self.content)
        p.setDTDHandler(DTD(self.log))
        p.setErrorHandler(self.errors)

    def done(self, r=None):
        lines = self.log.take()
        if r is not None:
            lines.append(r)
        return '\n'.join(lines)

    def run_logged(self, f):
        try:
            f()
            r = 'ok'
        except Exception as e:
            r = self.error(e)
        return self.done(r)

    # ---- the reader

    def do_new(self, ns='0', bufsize='-'):
        """new|ns|bufsize: create_parser() with the recording handlers"""
        kw = {}
        if bufsize != '-':
            kw['bufsize'] = int(bufsize)
        self.p = expatreader.create_parser(int(ns), **kw)
        self.handlers(self.p)
        self.log.take()
        return ''

    def do_keep(self):
        """the error handler returns"""
        self.errors.keep = True
        return ''

    def do_resolver(self):
        self.p.setEntityResolver(Resolver(self.log, self.texts))
        return ''

    def do_text(self, sysid, text):
        """the text of an entity for the resolver"""
        self.texts[sysid] = text
        return ''

    def do_lex(self):
        self.p.setProperty(handler.property_lexical_handler, self.lexical)
        return ''

    def do_feature(self, name, state=None):
        name = getattr(handler, 'feature_' + name, name)
        if state is None:
            return repr(bool(self.p.getFeature(name)))
        self.p.setFeature(name, bool(int(state)))
        return ''

    def do_prop(self, name, value=None):
        name = getattr(handler, 'property_' + name, name)
        if value is None:
            v = self.p.getProperty(name)
            if v is None:
                return 'None'
            if v is self.lexical:
                return 'lexical'
            return type(v).__name__
        v = {'lexical': self.lexical, 'dict': {}, '-': None}[value]
        self.p.setProperty(name, v)
        return ''

    def do_locale(self, name):
        self.p.setLocale(name)
        return ''

    def do_feed(self, data, final='0'):
        """feed a str; the log is shown by a later step"""
        self.p.feed(data, bool(int(final)))
        return ''

    def do_feedb(self, data, final='0'):
        self.p.feed(data_of(data), bool(int(final)))
        return ''

    def do_flush(self):
        self.p.flush()
        return ''

    def do_close(self):
        return self.run_logged(self.p.close)

    def do_reset(self):
        self.p.reset()
        return ''

    def do_log(self):
        return self.done()

    def source(self, text, binary, sysid='-', pubid='-', enc='-'):
        src = xmlreader.InputSource(opt(sysid))
        if binary:
            src.setByteStream(io.BytesIO(data_of(text)))
        else:
            src.setCharacterStream(io.StringIO(text))
        src.setPublicId(opt(pubid))
        if enc != '-':
            src.setEncoding(enc)
        return src

    def do_parse(self, text="", *more):
        """parse an InputSource with a character stream: text|sysid|pubid"""
        src = self.source(text, False, *more)
        return self.run_logged(lambda: self.p.parse(src))

    def do_parseb(self, text, *more):
        """parse an InputSource with a byte stream: text|sysid|pubid|enc"""
        src = self.source(text, True, *more)
        return self.run_logged(lambda: self.p.parse(src))

    def do_parsefile(self, name):
        """parse(system id)"""
        return self.run_logged(lambda: self.p.parse(name))

    def do_parsestream(self, name):
        """parse(open file)"""
        f = open(name, 'rb')
        r = self.run_logged(lambda: self.p.parse(f))
        return r + ' closed=%r' % f.closed

    def do_loc(self):
        p = self.p
        return 'line=%r col=%r sysid=%r pubid=%r' % (
            p.getLineNumber(), p.getColumnNumber(), p.getSystemId(),
            p.getPublicId())

    def do_docloc(self):
        """the locator that setDocumentLocator was given"""
        loc = self.content._locator
        return 'line=%r col=%r sysid=%r pubid=%r' % (
            loc.getLineNumber(), loc.getColumnNumber(), loc.getSystemId(),
            loc.getPublicId())

    def do_writefile(self, name, text):
        with open(name, 'wb') as f:
            f.write(data_of(text))
        return ''

    def do_rmfile(self, name):
        os.remove(name)
        return ''

    # ---- xml.sax functions

    def do_parsestring(self, text, keep='0'):
        h = Content(self.log, self)
        e = Errors(self.log, self)
        e.keep = bool(int(keep))
        return self.run_logged(lambda: xml.sax.parseString(text, h, e))

    def do_parsestringb(self, text):
        h = Content(self.log, self)
        return self.run_logged(lambda: xml.sax.parseString(data_of(text), h))

    def do_saxparse(self, name):
        h = Content(self.log, self)
        return self.run_logged(lambda: xml.sax.parse(name, h))

    def do_make(self, *names):
        p = xml.sax.make_parser(list(names))
        return type(p).__name__

    def do_filter(self, text, ns='0'):
        """XMLFilterBase over a reader, recording what passes through"""
        parent = xml.sax.make_parser()
        parent.setFeature(handler.feature_namespaces, bool(int(ns)))
        f = saxutils.XMLFilterBase(parent)
        f.setContentHandler(Content(self.log, self, 'f:'))
        f.setErrorHandler(Errors(self.log, self))
        f.setDTDHandler(DTD(self.log))
        src = xmlreader.InputSource()
        src.setCharacterStream(io.StringIO(text))
        r = self.run_logged(lambda: f.parse(src))
        return r + ' parent=%s ns=%r' % (
            f.getParent() is parent, bool(f.getFeature(
                handler.feature_namespaces)))

    def do_reader(self, which, method, *args):
        """the methods of the XMLReader and IncrementalParser bases"""
        r = {'XMLReader': xmlreader.XMLReader,
             'IncrementalParser': xmlreader.IncrementalParser}[which]()
        a = list(args)
        if method in ('setFeature',):
            a[1] = bool(int(a[1]))
        if method == 'setProperty':
            a[1] = None
        if method == 'parse':
            a = [self.source(a[0], False)]
        res = getattr(r, method)(*a)
        if res is None or isinstance(res, (str, int)):
            return repr(res)
        return type(res).__name__

    def do_handlers(self):
        """the defaults of the handler classes"""
        out = []
        c = handler.ContentHandler()
        out.append('locator=%r' % (c._locator,))
        e = handler.ErrorHandler()
        exc = SAXParseException('m', None, Loc('s', None, 1, 2))
        for m in ('error', 'fatalError'):
            try:
                getattr(e, m)(exc)
            except SAXParseException as x:
                out.append('%s raises %s' % (m, x))
        out.append('resolveEntity=%r' % (
            handler.EntityResolver().resolveEntity('p', 's'),))
        out.append('version=%r' % handler.version)
        out.append('features=%r' % handler.all_features)
        out.append('properties=%r' % handler.all_properties)
        out.append('expatreader=%r' % expatreader.version)
        return '\n'.join(out)

    # ---- exceptions and InputSource

    def do_exc(self, msg):
        e = SAXException(msg)
        return '%r %r %s %s' % (e.getMessage(), e.getException(), e,
                               type(e).__mro__[1].__name__)

    def do_excof(self, name, msg):
        e = getattr(xml.sax, name)(msg, None)
        return '%s %s isSAX=%r notsup=%r' % (
            type(e).__name__, e, isinstance(e, SAXException),
            isinstance(e, xml.sax.SAXNotSupportedException))

    def do_pexc(self, msg, sysid, pubid, line, col):
        e = SAXParseException(msg, None, Loc(opt(sysid), opt(pubid),
                                             num(line), num(col)))
        return '%s | %r %r %r %r %r' % (
            e, e.getMessage(), e.getSystemId(), e.getPublicId(),
            e.getLineNumber(), e.getColumnNumber())

    def do_locator(self):
        loc = xmlreader.Locator()
        return '%r %r %r %r' % (loc.getColumnNumber(), loc.getLineNumber(),
                                loc.getPublicId(), loc.getSystemId())

    def do_inputsource(self, sysid='-'):
        s = xmlreader.InputSource(opt(sysid))
        out = ['%r %r %r' % (s.getSystemId(), s.getPublicId(),
                             s.getEncoding())]
        s.setPublicId('pub')
        s.setSystemId('sys')
        s.setEncoding('utf-8')
        out.append('%r %r %r %r %r' % (
            s.getSystemId(), s.getPublicId(), s.getEncoding(),
            s.getByteStream(), s.getCharacterStream()))
        return ' | '.join(out)

    def do_prepare(self, what, sysid='-', base=''):
        """prepare_input_source of a system id, or of an InputSource"""
        if what == 'str':
            s = saxutils.prepare_input_source(sysid, base)
        else:
            s = saxutils.prepare_input_source(
                xmlreader.InputSource(opt(sysid)), base)
        r = 'sysid=%r bytes=%r chars=%r' % (
            s.getSystemId(), s.getByteStream() is not None,
            s.getCharacterStream() is not None)
        if s.getByteStream() is not None:
            r += ' data=%r' % s.getByteStream().read()
            s.getByteStream().close()
        return r

    # ---- attributes

    def show_attrs(self, a, ns, key, missing, qname, qmissing):
        out = []

        def t(label, f):
            try:
                out.append('%s=%r' % (label, f()))
            except Exception as e:
                out.append('%s=%s' % (label, self.error(e)))
        t('len', lambda: len(a))
        t('getLength', a.getLength)
        t('getNames', a.getNames)
        t('getQNames', a.getQNames)
        t('getType', lambda: a.getType(key))
        t('getValue', lambda: a.getValue(key))
        t('missing', lambda: a.getValue(missing))
        t('item', lambda: a[key])
        t('byQName', lambda: a.getValueByQName(qname))
        t('byQNameMissing', lambda: a.getValueByQName(qmissing))
        t('nameByQName', lambda: a.getNameByQName(qname))
        t('nameByQNameMissing', lambda: a.getNameByQName(qmissing))
        t('qnameByName', lambda: a.getQNameByName(key))
        t('qnameByNameMissing', lambda: a.getQNameByName(missing))
        t('keys', a.keys)
        t('contains', lambda: key in a)
        t('containsMissing', lambda: missing in a)
        t('get', lambda: a.get(key, 'alt'))
        t('getMissing', lambda: a.get(missing, 'alt'))
        t('items', a.items)
        t('values', a.values)
        t('copy', lambda: a.copy().items())
        return '\n'.join(out)

    def do_attrs(self, *args):
        """name|value|...; the queries use the first name and 'zz'"""
        d = dict(zip(args[0::2], args[1::2]))
        a = xmlreader.AttributesImpl(d)
        k = args[0] if args else 'a'
        return self.show_attrs(a, False, k, 'zz', k, 'zz')

    def do_attrsns(self, *args):
        """uri|local|qname|value|...; the queries use the first name"""
        attrs, qnames = items_ns(args)
        a = xmlreader.AttributesNSImpl(attrs, qnames)
        k = (opt(args[0]), args[1]) if args else (None, 'a')
        q = args[2] if args else 'a'
        return self.show_attrs(a, True, k, (None, 'zz'), q, 'zz')

    # ---- saxutils

    def do_escape(self, data="", *ents):
        return repr(saxutils.escape(data, dict(zip(ents[0::2], ents[1::2]))))

    def do_unescape(self, data="", *ents):
        return repr(saxutils.unescape(data,
                                      dict(zip(ents[0::2], ents[1::2]))))

    def do_quoteattr(self, data="", *ents):
        return repr(saxutils.quoteattr(data,
                                       dict(zip(ents[0::2], ents[1::2]))))

    def do_gen(self, kind, enc='iso-8859-1', short='0'):
        """a new XMLGenerator into a StringIO (kind str) or BytesIO"""
        self.out = io.StringIO() if kind == 'str' else io.BytesIO()
        self.g = saxutils.XMLGenerator(self.out, enc, bool(int(short)))
        return ''

    def do_g(self, method, *args):
        """a call of the generator: names with '-' for None; attributes
        are name|value pairs (startElement) or uri|local|qname|value
        (startElementNS)"""
        g = self.g
        if method == 'startElement':
            g.startElement(args[0], xmlreader.AttributesImpl(
                dict(zip(args[1::2], args[2::2]))))
        elif method == 'startElementNS':
            attrs, qnames = items_ns(args[2:])
            g.startElementNS((opt(args[0]), args[1]), None,
                             xmlreader.AttributesNSImpl(attrs, qnames))
        elif method == 'endElementNS':
            g.endElementNS((opt(args[0]), args[1]), None)
        else:
            getattr(g, method)(*[opt(a) for a in args])
        return ''

    def do_gout(self):
        return repr(self.out.getvalue())

    def do_xmlgen(self, text, ns='0', enc='iso-8859-1', short='0',
                  kind='str'):
        """parse text into an XMLGenerator"""
        out = io.StringIO() if kind == 'str' else io.BytesIO()
        g = saxutils.XMLGenerator(out, enc, bool(int(short)))
        p = xml.sax.make_parser()
        p.setFeature(handler.feature_namespaces, bool(int(ns)))
        p.setContentHandler(g)
        try:
            p.parse(io.StringIO(text))
            r = repr(out.getvalue())
        except Exception as e:
            r = repr(out.getvalue()) + ' ' + self.error(e)
        return r


SCRIPTS = r'''
= handler, exceptions, locator and InputSource
handlers
exc|a message
excof|SAXNotRecognizedException|nr
excof|SAXNotSupportedException|ns
excof|SAXReaderNotAvailable|na
excof|SAXException|plain
pexc|bad thing|file.xml|pub|3|7
pexc|bad thing|-|-|-|-
pexc||s|-|0|0
locator
inputsource
inputsource|doc.xml

= reader bases
reader|XMLReader|setLocale|en
reader|XMLReader|getFeature|f
reader|XMLReader|setFeature|f|1
reader|XMLReader|getProperty|p
reader|XMLReader|setProperty|p|x
reader|XMLReader|parse|<a/>
reader|IncrementalParser|feed|x
reader|IncrementalParser|close
reader|IncrementalParser|reset
reader|IncrementalParser|parse|<a/>
reader|XMLReader|getContentHandler
make
make|no.such.module
make|xml.sax.expatreader
make|no.such|xml.sax.expatreader

= simple documents
new
parse|<a>text</a>
parse|<a x="1" y="2"><b/>t<!--c--><?pi data?>u</a>
parse|<?xml version="1.0"?>\n<r>\n  <c a="&lt;&amp;"/>\n</r>\n
parse|<a>&lt;&#65;&#x42;&amp;</a>
parse|<a><![CDATA[x<y]]></a>
parse|<a>\xc3\xa9\xe2\x82\xac</a>
parse|<?pi?><a/><?pi2 x y?>
parse|<a b='1' c="'"/>
parse|<!DOCTYPE a [<!ENTITY e "ent">]><a>&e;</a>
parse|<!DOCTYPE a [<!ENTITY e "<b>in</b>">]><a>&e;</a>
parse|  <a/>
loc

= byte streams and encodings
new
parseb|<a>\xc3\xa9</a>
parseb|<?xml version="1.0" encoding="iso-8859-1"?><a>\xe9</a>
parseb|<a>\xe9</a>|-|-|iso-8859-1
parseb|<?xml version="1.0" encoding="utf-16"?><a/>
parseb|\xff\xfe<\x00a\x00/\x00>\x00
parseb|<a>\xe9</a>
parseb|<?xml version="1.0" encoding="no-such-codec"?><a/>
parseb|<?xml version="1.0" encoding="cp1252"?><a>\x80</a>

= errors
new
parse|<a>
parse|<a></b>
parse|<a><b></a>
parse|
parse|<a/><b/>
parse|<a x="1" x="2"/>
parse|<a>&undefined;</a>
parse|<a>&#0;</a>
parse|<a/>|doc.xml|pub-id
loc
docloc
parse|<a>\n<b>\n</c></a>|f.xml
loc
parse|<a>ok</a>
loc
docloc

= error handler that returns
new
keep
parse|<a>
loc
parse|<a><b>t
parsestring|<a>|1
parsestring|<a>
parsestring|<r><boom/></r>

= handler exceptions
new
parse|<r><boom/></r>
loc
parse|<r>after</r>

= locator during the parse
new
parse|<r>\n  <where/>\n</r>
docloc
loc

= namespaces
new|1
feature|namespaces
parse|<a xmlns="http://d"><b/></a>
parse|<p:a xmlns:p="http://p" p:x="1" y="2"><p:b/></p:a>
parse|<a xmlns:p="http://p" xmlns:q="http://q" p:x="1" q:x="2"/>
parse|<a xmlns="http://d" x="1"><b xmlns="">t</b></a>
parse|<a xml:lang="en"/>
parse|<p:a xmlns:p="http://p"><p:b xmlns:p="http://other"/></p:a>
parse|<p:a/>
new
feature|namespaces|1
feature|namespaces
parse|<n:a xmlns:n="urn:n" n:k="v"/>
feature|namespaces|0
parse|<n:a xmlns:n="urn:n" n:k="v"/>

= features and properties
new
feature|namespaces
feature|string_interning
feature|validation
feature|external_pes
feature|namespace_prefixes
feature|external_ges
feature|http://unknown/feature
feature|http://unknown/feature|1
feature|validation|0
feature|validation|1
feature|external_pes|1
feature|external_pes|0
feature|namespace_prefixes|1
feature|namespace_prefixes|0
feature|string_interning|1
feature|string_interning
prop|interning_dict
feature|string_interning|0
feature|string_interning
prop|interning_dict
prop|interning_dict|dict
feature|string_interning
prop|interning_dict
prop|lexical_handler
prop|lexical_handler|lexical
prop|lexical_handler
prop|lexical_handler|-
prop|lexical_handler
prop|xml_string
prop|xml_string|dict
prop|http://unknown/prop
prop|http://unknown/prop|dict
prop|declaration_handler
locale|en_US
parse|<r><setfeature/></r>
parse|<r><xmlstring/></r>
prop|xml_string
parse|<a>
prop|xml_string

= lexical handler
new
lex
parse|<!DOCTYPE r [<!ELEMENT r ANY>]><r><!--one--><![CDATA[c]]><!-- two --></r>
parse|<!DOCTYPE r PUBLIC "-//P//DTD r//EN" "r.dtd"><r/>
parse|<!DOCTYPE r SYSTEM "r.dtd"><r/>
parse|<r><!--a--><lexoff/><!--b--></r>
prop|lexical_handler
parse|<r><!--c--></r>

= DTD handler and skipped entities
new
parse|<!DOCTYPE r [<!NOTATION n PUBLIC "pub-n" "sys-n"><!NOTATION m SYSTEM "m.exe"><!ENTITY u SYSTEM "u.gif" NDATA n>]><r/>
parse|<!DOCTYPE r [<!NOTATION n PUBLIC "pub-only">]><r/>
parse|<!DOCTYPE r SYSTEM "x.dtd"><r>&e;</r>
parse|<!DOCTYPE r [<!ENTITY % pe SYSTEM "pe.ent"> %pe;]><r>&e;</r>
parse|<!DOCTYPE r [<!ENTITY ext SYSTEM "ext.xml">]><r>&ext;</r>

= external entities
new
feature|external_ges|1
feature|external_ges
resolver
text|ext.xml|<b>from ext</b>
text|bad.xml|<b>
parse|<!DOCTYPE r [<!ENTITY ext SYSTEM "ext.xml">]><r>&ext;</r>
parse|<!DOCTYPE r [<!ENTITY ext PUBLIC "pub" "ext.xml">]><r>[&ext;][&ext;]</r>
parse|<!DOCTYPE r [<!ENTITY ext SYSTEM "missing.xml">]><r>&ext;</r>
parse|<!DOCTYPE r [<!ENTITY ext SYSTEM "bad.xml">]><r>&ext;</r>
loc
new
feature|external_ges|1
writefile|sax_ext_tmp.xml|<b>file entity</b>
parse|<!DOCTYPE r [<!ENTITY ext SYSTEM "sax_ext_tmp.xml">]><r>&ext;</r>
parse|<!DOCTYPE r [<!ENTITY ext SYSTEM "sax_no_such_file.xml">]><r>&ext;</r>
rmfile|sax_ext_tmp.xml

= files and streams
new
writefile|sax_doc_tmp.xml|<doc a="1">file text</doc>
parsefile|sax_doc_tmp.xml
loc
docloc
parsestream|sax_doc_tmp.xml
loc
saxparse|sax_doc_tmp.xml
prepare|str|sax_doc_tmp.xml
prepare|src|sax_doc_tmp.xml
prepare|str|sax_doc_tmp.xml|x/../base.xml
rmfile|sax_doc_tmp.xml
parsefile|sax_no_such_file.xml
prepare|str|sax_no_such_file.xml
prepare|src|-
writefile|sax_bad_tmp.xml|<doc>\n<x></doc>
parsefile|sax_bad_tmp.xml
loc
rmfile|sax_bad_tmp.xml

= incremental feeding
new
feed|<r a="1">te
feed|xt<b/>
feed|</r>
close
loc
close
new
feedb|<r>\xc3
feedb|\xa9</r>
close
new
feed|<r>
flush
feed|x</r>
close
new
feed|<r>
close
loc
close
new
flush
feed|<a/>|1
log
close
new
feed|<r>
reset
feed|<s/>
close
new|0|4
parse|<root attr="value">some longer text in chunks</root>
parseb|<root>\xc3\xa9\xc3\xa9\xc3\xa9\xc3\xa9</root>

= changing the content handler
new
parse|<r>a<swap/>b<c/>d</r>

= parseString and parse
parsestring|<a b="c">t</a>
parsestringb|<a>\xc3\xa9</a>
parsestringb|<?xml version="1.0" encoding="iso-8859-1"?><a>\xe9</a>
parsestring|<a></b>
saxparse|sax_no_such_file.xml

= XMLFilterBase
filter|<a x="1">t<?p d?></a>
filter|<p:a xmlns:p="urn:p"/>|1
filter|<a>

= AttributesImpl
attrs|a|1|b|2
attrs|only|v
attrs
attrsns|http://u|a|p:a|1|-|b|b|2
attrsns|-|x|x|v
attrsns

= escape, unescape and quoteattr
escape|a < b & c > d
escape|&amp;
escape|x"y'z|"|&quot;|'|&apos;
escape|abc|b|&b;|a|&a;
escape|
unescape|&lt;a&gt; &amp;lt; &amp;amp;
unescape|&quot;x&quot;|&quot;|"
unescape|&amp;quot;|&quot;|"
quoteattr|plain
quoteattr|has "double"
quoteattr|has 'single'
quoteattr|both " and '
quoteattr|tab\tnl\ncr\r<&>
quoteattr|x\ny|\n|NL
quoteattr|abc|b|B

= XMLGenerator
xmlgen|<a x="1&amp;2" y='q"'>t&lt;<b/><?p d?></a>
xmlgen|<a><b/><c></c>t</a>|0|utf-8|1
xmlgen|<p:a xmlns:p="urn:p" p:x="1"><p:b/><c xmlns="urn:d" a="2"/></p:a>|1
xmlgen|<a xmlns="urn:d"><b xmlns=""/></a>|1
xmlgen|<a xml:lang="en"/>|1
xmlgen|<a>\xc3\xa9\xe2\x82\xac</a>|0|iso-8859-1|0|bytes
xmlgen|<a>\xc3\xa9\xe2\x82\xac</a>|0|utf-8|0|bytes
xmlgen|<a x="\xe2\x82\xac"/>|0|ascii|1|bytes
xmlgen|<a><b></a>
xmlgen|<a>\n  <b/>\r\n</a>
gen|str
g|startDocument
g|startElement|r|k|v
g|characters|a<b
g|characters|
g|ignorableWhitespace| \n
g|ignorableWhitespace|
g|processingInstruction|t|d
g|endElement|r
g|endDocument
gout
gen|str|utf-8|1
g|startPrefixMapping|p|urn:p
g|startPrefixMapping|-|urn:d
g|startElementNS|urn:p|r|urn:p|a|p:a|1|-|b|b|2
g|startElementNS|urn:d|c
g|endElementNS|urn:d|c
g|endElementNS|urn:p|r
g|endPrefixMapping|-
g|endPrefixMapping|p
g|startElementNS|urn:p|after
gout
gen|str
g|startElementNS|urn:unknown|x
gout
gen|str
g|startPrefixMapping|q|urn:q
g|startElementNS|-|plain
g|startElementNS||empty
g|startElementNS|http://www.w3.org/XML/1998/namespace|lang
gout
gen|bytes|ascii|1
g|startElement|\xc3\xa9|\xe2\x82\xac|\xc3\xa9
g|characters|\xe2\x82\xac
g|endElement|\xc3\xa9
gout
'''


if __name__ == '__main__':
    netscript.generate('Sax', Runner(), SCRIPTS)
