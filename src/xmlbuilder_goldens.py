"""Goldens of units/fpc/XmlBuilder from CPython 3.12.

    /usr/bin/python3.12 -u src/xmlbuilder_goldens.py [-v]
    /usr/bin/python3.12 -u src/xmlbuilder_goldens.py random SEED COUNT

The steps are those of netscript, "verb|argument|...", with the answer of
real CPython: the DOMBuilder of xml.dom.xmlbuilder, and what the units
Minidom, PullDom, Sax and ElemTree have of the rest of the package xml
(filters, fragments, domreg, documents with a parser, URLs, QName values).
The last of them are made at random."""

import io
import random
import re
import sys

import netscript

import xml.dom  # noqa: E402
import xml.etree.ElementTree as ET  # noqa: E402
import xml.sax  # noqa: E402
import xml.sax.saxutils  # noqa: E402
from xml.dom import expatbuilder, minidom, xmlbuilder  # noqa: E402
from xml.dom import domreg  # noqa: E402
from xml.dom.NodeFilter import NodeFilter  # noqa: E402
from xml.parsers import expat  # noqa: E402


def opt(s):
    return None if s == '-' else s


class Filter(xmlbuilder.DOMBuilderFilter):
    """answers by rules: s:tag=2 at the start and a:tag=3 at the end"""

    def __init__(self, rules, show):
        self.rules = dict(r.split('=') for r in rules.split(',') if r)
        self.whatToShow = int(show)
        self.log = []

    def answer(self, kind, node):
        self.log.append(kind + node.nodeName)
        return int(self.rules.get(kind + node.nodeName, 1))

    def startContainer(self, node):
        return self.answer('s:', node)

    def acceptNode(self, node):
        return self.answer('a:', node)


class Limited:
    """a DOM with one feature"""

    def hasFeature(self, name, version):
        return (name, version) == ('special', '7')


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__(None)
        self.reset()

    def reset(self):
        self.b = xmlbuilder.DOMBuilder()
        self.doc = None

    def error(self, e):
        if isinstance(e, expat.ExpatError):
            return 'ExpatError: %s' % e
        r = '%s: %s' % (type(e).__name__, e)
        if isinstance(e, xml.dom.DOMException):
            r += ' [code=%d]' % e.code
        return re.sub(r' at 0x[0-9a-f]+', '', r)

    def walk(self, x):
        r = '%d:%s' % (x.nodeType, x.nodeName)
        if x.nodeType == x.DOCUMENT_TYPE_NODE:
            r += '{%s}' % ' '.join(
                n.nodeName for n in x.entities._seq + x.notations._seq)
        if x.nodeValue is not None:
            r += '=%r' % x.nodeValue
        if x.nodeType == x.ELEMENT_NODE:
            if x.namespaceURI is not None or x.prefix is not None:
                r += '{%r %r %r}' % (x.namespaceURI, x.prefix, x.localName)
            if x.attributes.length:
                r += '[' + ' '.join(
                    '%s(%r %r %r)=%r' % (a.name, a.namespaceURI, a.prefix,
                                         a.localName, a.value)
                    for a in (x.attributes.item(i)
                              for i in range(x.attributes.length))) + ']'
        if x.childNodes:
            r += '(' + ', '.join(self.walk(c) for c in x.childNodes) + ')'
        return r

    def source(self, text):
        s = self.b and xmlbuilder.DOMImplementationLS().createDOMInputSource()
        s.byteStream = io.BytesIO(text.encode('utf-8', 'surrogateescape'))
        return s

    # ---- DOMBuilder

    def do_new(self):
        """a new DOMBuilder"""
        self.reset()
        return ''

    def do_create(self, mode, schema='-'):
        impl = minidom.getDOMImplementation()
        self.b = impl.createDOMBuilder(int(mode), opt(schema))
        return ''

    def do_writer(self):
        return repr(minidom.getDOMImplementation().createDOMWriter())

    def do_set(self, *states):
        """setFeature for each name=state"""
        for s in states:
            name, _, state = s.partition('=')
            self.b.setFeature(name, state == '1')
        return ''

    def do_feature(self, name=''):
        r = '%r %r %r' % (self.b.supportsFeature(name),
                          self.b.canSetFeature(name, False),
                          self.b.canSetFeature(name, True))
        return r + ' %r' % bool(self.b.getFeature(name))

    def do_parse(self, text):
        self.doc = self.b.parse(self.source(text))
        return self.walk(self.doc)

    def do_filter(self, rules, show, text):
        """parse with a filter: what it was asked, then the document"""
        self.b.filter = f = Filter(rules, show)
        try:
            self.doc = self.b.parse(self.source(text))
            r = self.walk(self.doc)
        except Exception as e:
            r = self.error(e)
        finally:
            self.b.filter = None
        return ' '.join(f.log) + ' / ' + r

    def do_nofilter(self):
        return repr(NodeFilter().acceptNode(None))

    def do_empty(self):
        """a source with nothing in it"""
        return repr(self.b.parse(xmlbuilder.DOMInputSource()))

    def do_context(self, action):
        return repr(self.b.parseWithContext(None, None, int(action)))

    def do_uri(self, uri=''):
        self.doc = self.b.parseURI(uri)
        return self.walk(self.doc)

    def do_sysid(self, uri=''):
        """parse of a source with a system id and no stream"""
        s = xmlbuilder.DOMInputSource()
        s.systemId = uri
        return self.walk(self.b.parse(s))

    def do_resolve(self, pub, uri):
        s = xmlbuilder.DOMEntityResolver().resolveEntity(opt(pub), uri)
        return '%r %r %r %r %r' % (s.publicId, s.systemId, s.encoding,
                                   s.baseURI, s.byteStream.read())

    # ---- DocumentLS

    def do_ls(self, what, arg='-'):
        d = self.doc
        if what == 'async':
            if arg != '-':
                d._set_async(arg == '1')
            return repr(d._get_async())
        if what == 'abort':
            return repr(d.abort())
        if what == 'load':
            return repr(d.load(arg))
        if what == 'loadXML':
            return repr(d.loadXML(arg))
        if what == 'save':
            return repr(d.saveXML(None))
        if what == 'saveroot':
            return repr(d.saveXML(d.documentElement))
        if what == 'saveself':
            return repr(d.saveXML(d))
        if what == 'saveother':
            return repr(d.saveXML(minidom.parseString('<o/>').firstChild))
        raise AssertionError(what)

    # ---- fragments

    def do_doc(self, text, ns='1'):
        self.doc = expatbuilder.parseString(text, ns == '1')
        return self.walk(self.doc)

    def context(self, path):
        x = self.doc
        for i in path.split('.') if path else []:
            x = x.childNodes[int(i)]
        return x

    def do_frag(self, path, text='', ns='1', kind='str'):
        """parseFragmentString at a node of the document"""
        x = self.context(path)
        if kind == 'file':
            f = expatbuilder.parseFragment(
                io.BytesIO(text.encode('utf-8', 'surrogateescape')), x,
                ns == '1')
        elif kind == 'bytes':
            f = expatbuilder.parseFragmentString(
                text.encode('utf-8', 'surrogateescape'), x, ns == '1')
        else:
            f = expatbuilder.parseFragmentString(text, x, ns == '1')
        if f is None:
            return 'None'
        r = '%r ' % all(c.ownerDocument is self.doc for c in f.childNodes)
        r += self.walk(f)
        if path:
            x.appendChild(f)
            r += ' / ' + self.doc.toxml()
        return r

    # ---- domreg

    def do_features(self, text=''):
        return repr([(n, v) for n, v in domreg._parse_feature_string(text)])

    def do_register(self, name):
        xml.dom.registerDOMImplementation(name, Limited)
        return ''

    def do_find(self, name, features=''):
        d = xml.dom.getDOMImplementation(opt(name), features)
        return type(d).__name__

    def do_minidom(self, features=''):
        d = minidom.getDOMImplementation(features)
        return 'None' if d is None else type(d).__name__

    # ---- a document from the events of pulldom

    def do_events(self, text, kind, bufsize='-'):
        bs = None if bufsize == '-' else int(bufsize)
        p = xml.sax.make_parser() if 'p' in kind else None
        if 's' in kind:
            self.doc = minidom.parseString(text, p)
        else:
            self.doc = minidom.parse(
                io.BytesIO(text.encode('utf-8', 'surrogateescape')), p, bs)
        return self.walk(self.doc)

    # ---- xml.sax with a URL

    def do_sax(self, url):
        out = io.StringIO()
        xml.sax.parse(url, xml.sax.saxutils.XMLGenerator(
            out, short_empty_elements=True))
        return repr(out.getvalue())

    def do_prepare(self, sysid, base=''):
        s = xml.sax.saxutils.prepare_input_source(sysid, base)
        return '%r %r' % (s.getSystemId(), s.getByteStream().read())

    # ---- QName values of ElementTree

    def do_qname(self, method, tag, *attrs):
        """an element with attributes, name=value or name==qname; then a
        child with the first one as a text"""
        default = None
        if tag.startswith('!'):
            default, _, tag = tag[1:].partition('!')
        e = ET.Element(tag)
        for a in attrs:
            k, _, v = a.partition('=')
            e.set(k, ET.QName(v[1:]) if v[:1] == '=' else v)
        c = ET.SubElement(e, 'c' if default is None else tag)
        for k, v in e.items():
            c.set(k, v)
        if attrs:
            c.set(attrs[0].partition('=')[0], 'plain')
        return repr(ET.tostring(e, 'unicode', method,
                                default_namespace=default)) + ' ' + repr(
            [isinstance(v, ET.QName) for v in e.attrib.values()] +
            [isinstance(v, ET.QName) for v in c.attrib.values()])


SCRIPTS = r'''
= features
feature|namespaces
feature|NameSpaces
feature|namespace-declarations
feature|validation
feature|external-parameter-entities
feature|external-general-entities
feature|external-dtd-subset
feature|validate-if-schema
feature|validate
feature|datatype-normalization
feature|create-entity-ref-nodes
feature|entities
feature|whitespace-in-element-content
feature|cdata-sections
feature|comments
feature|charset-overrides-xml-encoding
feature|infoset
feature|supported-mediatypes-only
feature|filter
feature|errorHandler
feature|nothing
feature|
set|nothing=1
set|nothing=0
set|validation=1
set|validation=0
set|external-dtd-subset=0
set|datatype-normalization=1
set|supported-mediatypes-only=1
set|filter=1
set|it's=1
set|entities=0
feature|entities
feature|create_entity_ref_nodes
set|entities=1
feature|entities
feature|create_entity_ref_nodes
set|infoset=0
set|infoset=1
feature|infoset
feature|entities
feature|comments
feature|cdata-sections
feature|namespace-declarations
feature|datatype-normalization
feature|whitespace-in-element-content
create|1
feature|entities
create|2
create|3
create|1|schema
writer
context|0
context|1
context|4
context|5
empty

= features at work
parse|<?xml version="1.0"?><!-- c --><a xmlns="urn:a" b="1"><![CDATA[x]]>y<?p q?></a>
set|comments=0|cdata-sections=0
parse|<?xml version="1.0"?><!-- c --><a xmlns="urn:a" b="1"><![CDATA[x]]>y<?p q?></a>
set|namespace-declarations=0
parse|<a xmlns="urn:a" xmlns:p="urn:p" p:b="1"><p:c/></a>
set|namespaces=0
parse|<a xmlns="urn:a" xmlns:p="urn:p" p:b="1"><p:c/></a>
new
parse|<!DOCTYPE a [<!ELEMENT a (b)*><!ENTITY e "x">]><a> <b> &e; </b> </a>
set|whitespace-in-element-content=0|entities=0
parse|<!DOCTYPE a [<!ELEMENT a (b)*><!ENTITY e "x">]><a> <b> &e; </b> </a>
parse|<a>
parse|<!DOCTYPE a [<!ELEMENT a (b)*>]><a> \xc3\xa9 <b/> </a>
new
set|infoset=1
parse|<!DOCTYPE a [<!ELEMENT a (b)*><!ENTITY e "x">]><a xmlns="urn:x"> <b><![CDATA[ &e; ]]></b> </a>

= filters
filter||4294967295|<a><b/>x</a>
set|namespaces=0
nofilter
filter||4294967295|<a><b><c/></b>x</a>
filter|s:b=2|4294967295|<a><b><c/>t<!--k--><?p i?></b>x<d/><!--z--></a>
filter|s:b=3|4294967295|<a><b><c/>t<b>u</b></b>x<d/></a>
filter|s:b=4|4294967295|<a><d/><b><c/>t</b>x</a>
filter|s:b=5|4294967295|<a><d/><b><c/>t</b>x</a>
filter|s:b=0|4294967295|<a><d/><b><c/>t</b>x</a>
filter|a:b=2|4294967295|<a><d/><b><c/>t</b>x</a>
filter|a:b=3|4294967295|<a><d/><b><c/>t</b>x</a>
filter|a:b=4|4294967295|<a><d/><b><c/>t</b>x</a>
filter|a:b=9|4294967295|<a><d/><b><c/>t</b>x</a>
filter|a:b=-1|4294967295|<a><d/><b><c/>t</b>x</a>
filter|s:a=2,a:a=2|4294967295|<a><d/>x</a>
filter|a:b=3,a:c=2|4294967295|<a><b><c/>t<c/></b>x</a>
filter|s:b=2,a:c=2|4294967295|<a><b><b><c/></b></b><c/><c/><b/><d/></a>
filter|s:b=3,s:c=2|4294967295|<a><b><c><b/></c><d><b>1</b></d></b><c/>2</a>
filter|s:b=2|4|<a><b/>x</a>
filter|a:b=2|1|<a><b/>x</a>
filter|a:b=2|4294967294|<a><b/>x</a>
set|namespaces=1
filter|s:b=2|4294967295|<a><b><c/>t</b>x</a>
filter|a:b=3,a:c=2|4294967295|<a><b><c/>t<c/></b>x</a>
filter|a:b=4|4294967295|<a><d/><b><c/>t</b>x</a>
filter|a:p:b=2|4294967295|<a xmlns:p="urn:p"><p:b><c/>t</p:b>x</a>
filter|a:b=2|4294967295|<!DOCTYPE a [<!ELEMENT a (b)*>]><a> <b/> </a>
set|whitespace-in-element-content=0
filter|a:b=2|4294967295|<!DOCTYPE a [<!ELEMENT a (b)*>]><a> <b/> </a>
filter|a:c=3|4294967295|<!DOCTYPE a [<!ELEMENT a (b)*>]><a> <c> <b/> </c> </a>

= load and save
doc|<a x="1"><b/>\xc3\xa9</a>
ls|async
ls|async|0
ls|async|1
ls|abort
ls|load|x.xml
ls|loadXML|<a/>
ls|save
ls|saveroot
ls|saveself
ls|saveother

= addresses
uri|data:text/xml,<a>one</a>
uri|data:text/xml;charset=UTF-8,<a b="c"/>
uri|data:text/xml;base64,PGE+Yjwv YT4=
uri|data:text/xml,<a>
uri|nothing:x
uri|no-scheme
uri|
sysid|data:text/xml,<s/>
sysid|nothing:x
sysid|
resolve|-|data:text/xml,<a/>
resolve|-//P|data:text/xml;charset=ISO-8859-1,x
resolve|-|data:text/xml;charset="Utf-8";x=y,x/y/z?q#f
resolve|-|data:text/xml;charset*=utf-8''x,x
resolve|-|data:,
resolve|-|data:;a=b,dir//
sax|data:text/xml,<a>one<b/></a>
sax|data:text/xml,<a>
sax|nothing:x
sax|no-file
prepare|data:,abc
prepare|data:,abc|http://x.invalid/y
prepare|no-file|data:,abc

= fragments
doc|<a xmlns="urn:a"><b/><p:c xmlns:p="urn:p">x</p:c></a>
frag|0|<n/>text<!--c--><?p i?><![CDATA[z]]>
frag|0.0|<p:n/>
frag|0.1|<n xmlns="urn:n" k="v"><m/></n>
frag|0|plain
frag|0|
frag|0|<n>
frag|0|</wrapper>
frag|0|a &amp; b &#65;
frag|0|&undefined;
frag||<top/>
frag|0|\xc3\xa9<n/>|1|bytes
frag|0|\xe9|1|bytes
frag|0|<n>f</n>|1|file
frag|0|<xml:n/>
doc|<a xmlns="urn:a"><b/></a>|0
frag|0|<n/>text<!--c--><?p i?><![CDATA[z]]>|0
frag|0|<p:n q:k="v"/>|0
frag|0|\xc3\xa9<n/>|0|bytes
frag|0|<n>f</n>|0|file
frag|0|a<m/>b<m>|0

= fragments with declarations
doc|<!DOCTYPE a [<!ENTITY e "text"><!ENTITY f "<i>in</i>">]><a><b/></a>
frag|1|1 &e; 2
frag|1|&f;|0
frag|1|&f;
frag|1|&g;
frag||&e;
doc|<!DOCTYPE a SYSTEM "a.dtd"><a/>
frag|1|<n/>
frag|1|&e;
frag|1|&e;<n/>|0
doc|<!DOCTYPE a PUBLIC "-//A" "a.dtd" [<!ENTITY e "text">]><a/>
frag|1|&e;
frag|1|x&g;y
frag||x
doc|<!DOCTYPE a PUBLIC "-//A" "a.dtd"><a/>
frag|1|<n/>
frag||<n/>
doc|<!DOCTYPE a [<!ATTLIST n k CDATA "dflt"><!ELEMENT n (m)*>]><a/>
frag|1|<n> <m/> </n>
frag|1|<n> <m/> </n>|0
doc|<!DOCTYPE a><a/>
frag|1|<n/>
frag|0|<n/>

= filters of a document type
filter|a:a=2|4294967295|<!DOCTYPE a [<!ENTITY e "x"><!NOTATION n SYSTEM "n"><!ATTLIST a k CDATA "v">]><a>&e;</a>
filter|a:a=3|4294967295|<!DOCTYPE a [<!ENTITY e "x"><!NOTATION n SYSTEM "n">]><a>&e;</a>
filter|a:e=2,a:n=2|4294967295|<!DOCTYPE a [<!ENTITY e "x"><!NOTATION n SYSTEM "n">]><a>&e;</a>
filter|a:e=3|4294967295|<!DOCTYPE a [<!ENTITY e "x">]><a>&e;</a>
filter|a:e=3|4294967295|<!DOCTYPE a [<!ENTITY e SYSTEM "x">]><a>&e;</a>
filter|a:n=3|4294967295|<!DOCTYPE a [<!NOTATION n SYSTEM "x">]><a/>
filter|a:a=4|4294967295|<!DOCTYPE a [<!NOTATION n SYSTEM "x">]><a/>
filter|a:#comment=2,a:i=3|4294967295|<!--1--><?i 1?><a>x<!--2-->y<?i 2?>z</a><!--3-->
parse|<!DOCTYPE a [<!ENTITY e "x"><!NOTATION n SYSTEM "n">]><a>&e;</a>

= implementations
features|
features|core
features|core 1.0 xml
features| core  1.0\tTraversal 2.0  XML
features|1.0
features|core 1.0 2.0
find|-
find|-|core 2.0
find|-|core 3.0
find|-|special 7
find|minidom
find|minidom|nothing 9
find|limited
find|lim'ited
find|4DOM
register|limited
find|limited
find|limited|nothing 9
find|-
find|-|core 2.0
find|-|special 7
find|-|special 8
find|-|7
register|limited
find|limited
minidom|
minidom|core
minidom|core 2.0 XML 1.0
minidom|core 2.0 XML 3.0
minidom|ls-load 3.0
minidom|3.0

= documents made of events
events|<a b="1">x<c/>y<!-- k --><?p i?></a>|-
events|<a b="1">x<c/>y<!-- k --><?p i?></a>|p
events|<a b="1">x<c/>y<!-- k --><?p i?></a>|-|7
events|<a b="1">x<c/>y<!-- k --><?p i?></a>|p|1000
events|<a b="1">x<c/>y<!-- k --><?p i?></a>|s
events|<a b="1">x<c/>y<!-- k --><?p i?></a>|sp
events|<!-- before --><?p i?><a xmlns="urn:a" xmlns:p="urn:p"><p:b p:c="d"/></a><!-- after -->|sp
events|<a>|sp
events|<a>|-|3
events||-|3
events|text|sp

= names as values
qname|xml|e|a=1|b==x
qname|xml|{urn:e}e|a=={urn:e}x|b=={urn:f}y
qname|html|{urn:e}e|a=={urn:e}x|b=={urn:f}y
qname|text|{urn:e}e|a=={urn:e}x
qname|xml|e|a==x<y&"z"|b=x<y&"z"
qname|xml|e|{urn:k}a=={urn:v}x|b=={http://www.w3.org/XML/1998/namespace}lang
qname|xml|!urn:e!{urn:e}e|{urn:e}a=={urn:e}x
qname|xml|!urn:e!{urn:e}e|{urn:e}a==x
qname|xml|e|a=={urn
qname|xml|e|a==
'''


def random_steps(seed, count):
    """steps with random documents, filters and fragments"""
    rnd = random.Random(seed)
    tags = ['a', 'b', 'c', 'd', 'p:b', 'p:e']

    def content(depth):
        out = ''
        for _ in range(rnd.choice((0, 1, 1, 2, 3, 4))):
            k = rnd.randrange(10)
            if k < 5 and depth:
                out += element(depth - 1)
            elif k < 6:
                out += rnd.choice((' ', '\\n ', '  '))
            elif k < 7:
                out += rnd.choice(('t', 'xyz', '&amp;', '&e;', '\\xc3\\xa9'))
            elif k < 8:
                out += rnd.choice(('<!--k-->', '<?p i?>', '<!---->'))
            else:
                out += rnd.choice(('<![CDATA[z]]>', '<![CDATA[ ]]>',
                                   '<![CDATA[]]>'))
        return out

    def element(depth):
        tag = rnd.choice(tags)
        at = ''
        if rnd.random() < .3:
            at += ' %s="%s"' % (rnd.choice(('k', 'id', 'p:k')),
                                rnd.choice(('v', '', '1 2')))
        if rnd.random() < .15:
            at += rnd.choice((' xmlns="urn:a"', ' xmlns:p="urn:q"',
                              ' xmlns=""'))
        return '<%s%s>%s</%s>' % (tag, at, content(depth), tag)

    def doctype():
        decls = [d for d in (
            '<!ENTITY e "ent">', '<!ENTITY e "<b>in</b>">',
            '<!ELEMENT a (b\\pc)*>', '<!ELEMENT b (#PCDATA\\pc)*>',
            '<!ELEMENT c EMPTY>', '<!ATTLIST b k CDATA "dflt">',
            '<!ATTLIST a id ID #IMPLIED>', '<!NOTATION n SYSTEM "n">',
            '<!ENTITY g SYSTEM "g" NDATA n>', '<!-- in -->')
            if rnd.random() < .3]
        return '<!DOCTYPE a%s%s>' % (
            rnd.choice(('', '', ' SYSTEM "s"', ' PUBLIC "p" "s"')),
            ' [' + ''.join(decls) + ']' if decls else '')

    def document():
        return (doctype() if rnd.random() < .6 else '') + \
            '<a xmlns:p="urn:p">' + content(3) + '</a>'

    def rules():
        out = {}
        for _ in range(rnd.randrange(4)):
            out[rnd.choice('sa') + ':' + rnd.choice(tags)] = \
                rnd.choice((1, 2, 2, 2, 3, 3, 3, 3, 4, 5))
        for name in '#comment', 'i', 'a', 'e', 'g', 'n':
            if rnd.random() < .1:
                out['a:' + name] = rnd.choice((1, 2, 2, 3, 3, 4, 0))
        return ','.join('%s=%d' % x for x in out.items())

    steps = ['= random']
    for _ in range(count):
        k = rnd.randrange(10)
        if k < 2:
            steps.append('new')
            steps.append('set|' + '|'.join('%s=%d' % (f, rnd.randrange(2))
                         for f in ('namespaces', 'comments', 'entities',
                                   'cdata-sections', 'namespace-declarations',
                                   'whitespace-in-element-content')
                         if rnd.random() < .6 or f == 'namespaces'))
        elif k < 6:
            steps.append('filter|%s|%d|%s' % (
                rules(), rnd.choice((0xFFFFFFFF,) * 5 + (1, 4)), document()))
        elif k < 8:
            steps.append('doc|%s|%d' % (document(), rnd.randrange(2)))
            for _ in range(rnd.randrange(1, 4)):
                steps.append('frag||%s|%d|%s' % (
                    content(2), rnd.randrange(2),
                    rnd.choice(('str', 'bytes', 'file'))))
        else:
            steps.append('events|%s|%s|%s' % (
                document(), rnd.choice(('-', 'p', 's', 'sp')),
                rnd.choice(('-', '1', '5', '64'))))
    return '\n'.join(steps) + '\n'


if __name__ == '__main__':
    if sys.argv[1:2] == ['random']:
        netscript.generate('XmlBuilder', Runner(), random_steps(
            int(sys.argv[2]), int(sys.argv[3])))
    else:
        netscript.generate('XmlBuilder', Runner(),
                           SCRIPTS + random_steps(312, 60))
