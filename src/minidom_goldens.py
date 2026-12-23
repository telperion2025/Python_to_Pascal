"""Goldens of units/fpc/Minidom from CPython 3.12.

    /usr/bin/python3.12 -u src/minidom_goldens.py [-v]

The steps are those of netscript, "verb|argument|...", with the answer of
real CPython. Nodes are made through the DOM and named by the steps; a
node is shown by its name, or as None. "-" stands for None. The repr of
an element has no address (the Pascal one has none)."""

import re

import netscript

import os
import tempfile

import xml.dom  # noqa: E402
from xml.dom import expatbuilder, minidom  # noqa: E402
from xml.parsers import expat  # noqa: E402


def opt(s):
    return None if s == '-' else s


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__(None)
        self.n = {}
        self.doc = None

    def error(self, e):
        r = '%s: %s' % (type(e).__name__, e)
        if isinstance(e, expat.ExpatError):
            r = 'ExpatError: %s' % e
        if isinstance(e, xml.dom.DOMException):
            r += ' [code=%d]' % e.code
        return re.sub(r' at 0x[0-9a-f]+', '', r)

    def name(self, node):
        if node is None:
            return 'None'
        for k, v in self.n.items():
            if v is node:
                return k
        return '?' + re.sub(r' at 0x[0-9a-f]+', '', repr(node))

    def names(self, nodes):
        return '[' + ', '.join(self.name(x) for x in nodes) + ']'

    def g(self, name):
        return None if name == '-' else self.n[name]

    # ---- documents and nodes

    def do_doc(self, qname='root', uri='-'):
        """a document with a root element (named root) or none ('-')"""
        impl = minidom.getDOMImplementation()
        self.n = {}
        self.doc = impl.createDocument(opt(uri), opt(qname), None)
        self.n['doc'] = self.doc
        if self.doc.documentElement is not None:
            self.n['root'] = self.doc.documentElement
        return ''

    def do_doctype(self, name, qname, pub='-', sys_='-', uri='-',
                   root='-'):
        """createDocumentType, then createDocument with it"""
        impl = minidom.getDOMImplementation()
        dt = impl.createDocumentType(opt(qname), opt(pub), opt(sys_))
        self.n = {}
        self.n[name] = dt
        self.doc = impl.createDocument(opt(uri), opt(root), dt)
        self.n['doc'] = self.doc
        if self.doc.documentElement is not None:
            self.n['root'] = self.doc.documentElement
        return 'doctype=%s' % self.name(self.doc.doctype)

    def do_newdoc(self, uri, qname, root='-'):
        impl = minidom.getDOMImplementation()
        self.doc = impl.createDocument(opt(uri), opt(qname), None)
        return ''

    def do_el(self, name, tag):
        self.n[name] = self.doc.createElement(tag)
        return ''

    def do_elns(self, name, uri, qname):
        self.n[name] = self.doc.createElementNS(opt(uri), qname)
        return ''

    def do_text(self, name, data=''):
        self.n[name] = self.doc.createTextNode(data)
        return ''

    def do_cdata(self, name, data=''):
        self.n[name] = self.doc.createCDATASection(data)
        return ''

    def do_comment(self, name, data=''):
        self.n[name] = self.doc.createComment(data)
        return ''

    def do_pi(self, name, target, data=''):
        self.n[name] = self.doc.createProcessingInstruction(target, data)
        return ''

    def do_frag(self, name):
        self.n[name] = self.doc.createDocumentFragment()
        return ''

    def do_attr(self, name, qname):
        self.n[name] = self.doc.createAttribute(qname)
        return ''

    def do_attrns(self, name, uri, qname):
        self.n[name] = self.doc.createAttributeNS(opt(uri), qname)
        return ''

    # ---- the tree

    def do_append(self, parent, child):
        return self.name(self.g(parent).appendChild(self.g(child)))

    def do_insert(self, parent, child, ref):
        return self.name(self.g(parent).insertBefore(self.g(child),
                                                     self.g(ref)))

    def do_replace(self, parent, new, old):
        return self.name(self.g(parent).replaceChild(self.g(new),
                                                     self.g(old)))

    def do_remove(self, parent, child):
        return self.name(self.g(parent).removeChild(self.g(child)))

    def do_info(self, name):
        x = self.g(name)
        return ('type=%r name=%r value=%r local=%r prefix=%r ns=%r '
                'parent=%s first=%s last=%s prev=%s next=%s has=%r '
                'children=%s owner=%s' % (
                    x.nodeType, x.nodeName, x.nodeValue, x.localName,
                    x.prefix, x.namespaceURI, self.name(x.parentNode),
                    self.name(x.firstChild), self.name(x.lastChild),
                    self.name(x.previousSibling), self.name(x.nextSibling),
                    x.hasChildNodes(), self.names(x.childNodes),
                    self.name(x.ownerDocument)))

    def do_xml(self, name, enc='-', standalone='-'):
        x = self.g(name)
        kw = {}
        if enc != '-':
            kw['encoding'] = enc
        if standalone != '-':
            kw['standalone'] = bool(int(standalone))
        return repr(x.toxml(**kw))

    def do_pretty(self, name, indent='\t', newl='\n', enc='-'):
        x = self.g(name)
        kw = {}
        if enc != '-':
            kw['encoding'] = enc
        return repr(x.toprettyxml(indent, newl, **kw))

    # ---- parsing (expatbuilder)

    def parsed(self, doc):
        self.n = {'doc': doc}
        self.doc = doc
        if doc.documentElement is not None:
            self.n['root'] = doc.documentElement
        if doc.doctype is not None:
            self.n['dt'] = doc.doctype
        return self.walk(doc)

    def do_parse(self, text='', ns='1'):
        """minidom.parseString, or expatbuilder's without namespaces"""
        if ns == '1':
            return self.parsed(minidom.parseString(text))
        return self.parsed(expatbuilder.parseString(text, namespaces=False))

    def do_parsebytes(self, text, ns='1'):
        data = text.encode('utf-8', 'surrogateescape')
        if ns == '1':
            return self.parsed(minidom.parseString(data))
        return self.parsed(expatbuilder.parseString(data, namespaces=False))

    def do_parsefile(self, text, ns='1'):
        """minidom.parse of a file name, and of an open binary file"""
        fd, path = tempfile.mkstemp(suffix='.xml')
        try:
            with os.fdopen(fd, 'wb') as f:
                f.write(text.encode('utf-8', 'surrogateescape'))
            if ns == '1':
                first = self.walk(minidom.parse(path))
                with open(path, 'rb') as f:
                    return first + ' / ' + self.parsed(minidom.parse(f))
            with open(path, 'rb') as f:
                return self.parsed(expatbuilder.parse(f, namespaces=False))
        finally:
            os.remove(path)

    def walk(self, x):
        r = '%d:%s' % (x.nodeType, x.nodeName)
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

    def do_walk(self, name):
        return self.walk(self.g(name))

    def do_docinfo(self):
        d = self.doc
        return 'version=%r encoding=%r standalone=%r' % (
            d.version, d.encoding, d.standalone)

    def do_dtinfo(self):
        dt = self.doc.doctype
        if dt is None:
            return 'None'
        r = 'name=%r public=%r system=%r subset=%r' % (
            dt.name, dt.publicId, dt.systemId, dt.internalSubset)
        for i in range(dt.entities.length):
            e = dt.entities.item(i)
            r += ' entity(%s %r %r %r %s)' % (
                e.nodeName, e.publicId, e.systemId, e.notationName,
                self.walk(e))
        for i in range(dt.notations.length):
            e = dt.notations.item(i)
            r += ' notation(%s %r %r)' % (e.nodeName, e.publicId,
                                          e.systemId)
        return r

    def do_find(self, name, path):
        """name a node by child indexes from the document: 0.1.2"""
        x = self.doc
        for i in path.split('.'):
            x = x.childNodes[int(i)]
        self.n[name] = x
        return self.walk(x)

    def do_eltinfo(self, tag, attr='-'):
        """the builder's ElementInfo for tag"""
        info = self.doc._elem_info.get(tag)
        if info is None:
            return 'None'
        r = 'content=%r empty=%r' % (info.isElementContent(), info.isEmpty())
        if attr != '-':
            t = info.getAttributeType(attr)
            r += ' id=%r type=%r' % (info.isId(attr), t.name)
        return r

    def do_repr(self, name):
        return re.sub(r' at 0x[0-9a-f]+', '', repr(self.g(name)))

    def do_normalize(self, name):
        self.g(name).normalize()
        return ''

    def do_clone(self, new, name, deep='1'):
        self.n[new] = self.g(name).cloneNode(bool(int(deep)))
        return self.name(self.n[new]) if self.n[new] is None else ''

    def do_import(self, new, name, deep='1'):
        self.n[new] = self.doc.importNode(self.g(name), bool(int(deep)))
        return ''

    def do_unlink(self, name):
        self.g(name).unlink()
        return ''

    def do_tags(self, name, tag):
        return self.names(self.g(name).getElementsByTagName(tag))

    def do_tagsns(self, name, uri, local):
        return self.names(self.g(name).getElementsByTagNameNS(uri, local))

    def do_docel(self):
        return self.name(self.doc.documentElement)

    def do_feature(self, feature, version='-'):
        return repr(self.doc.implementation.hasFeature(feature,
                                                       opt(version)))

    def do_supported(self, name, feature, version='-'):
        return repr(self.g(name).isSupported(feature, opt(version)))

    # ---- attributes

    def do_set(self, name, attr, value):
        self.g(name).setAttribute(attr, value)
        return ''

    def do_setns(self, name, uri, qname, value):
        self.g(name).setAttributeNS(opt(uri), qname, value)
        return ''

    def do_get(self, name, attr):
        return repr(self.g(name).getAttribute(attr))

    def do_getns(self, name, uri, local):
        return repr(self.g(name).getAttributeNS(opt(uri), local))

    def do_has(self, name, attr):
        return repr(self.g(name).hasAttribute(attr))

    def do_hasns(self, name, uri, local):
        return repr(self.g(name).hasAttributeNS(opt(uri), local))

    def do_hasattrs(self, name):
        return repr(self.g(name).hasAttributes())

    def do_remattr(self, name, attr):
        self.g(name).removeAttribute(attr)
        return ''

    def do_remattrns(self, name, uri, local):
        self.g(name).removeAttributeNS(opt(uri), local)
        return ''

    def do_node(self, new, name, attr):
        """getAttributeNode"""
        self.n[new] = self.g(name).getAttributeNode(attr)
        return self.name(self.n[new])

    def do_nodens(self, new, name, uri, local):
        self.n[new] = self.g(name).getAttributeNodeNS(opt(uri), local)
        return self.name(self.n[new])

    def do_setnode(self, name, attr):
        return self.name(self.g(name).setAttributeNode(self.g(attr)))

    def do_remnode(self, name, attr):
        return self.name(self.g(name).removeAttributeNode(self.g(attr)))

    def do_attrinfo(self, name):
        a = self.g(name)
        return ('name=%r value=%r local=%r prefix=%r ns=%r owner=%s '
                'specified=%r isId=%r children=%d' % (
                    a.name, a.value, a.localName, a.prefix, a.namespaceURI,
                    self.name(a.ownerElement), a.specified, a.isId,
                    len(a.childNodes)))

    def do_setvalue(self, name, value):
        self.g(name).value = value
        return ''

    def do_setprefix(self, name, prefix):
        self.g(name).prefix = opt(prefix)
        return ''

    def do_map(self, name):
        m = self.g(name).attributes
        return 'len=%d keys=%r items=%r itemsNS=%r item0=%s item9=%s' % (
            m.length, list(m.keys()), m.items(), m.itemsNS(),
            self.name(m.item(0)), self.name(m.item(9)))

    def do_mapset(self, name, key, value):
        self.g(name).attributes[key] = value
        return ''

    def do_mapdel(self, name, key):
        del self.g(name).attributes[key]
        return ''

    def do_mapget(self, name, key):
        return self.name(self.g(name).attributes[key])

    def do_mapgetns(self, name, uri, local):
        return self.name(self.g(name).attributes[opt(uri), local])

    def do_mapremove(self, name, key):
        return self.name(self.g(name).attributes.removeNamedItem(key))

    def do_mapremovens(self, name, uri, local):
        return self.name(self.g(name).attributes.removeNamedItemNS(
            opt(uri), local))

    def do_mapsetnode(self, name, attr):
        return self.name(self.g(name).attributes.setNamedItem(self.g(attr)))

    def do_mapcontains(self, name, key):
        return repr(key in self.g(name).attributes)

    def do_setid(self, name, attr):
        self.g(name).setIdAttribute(attr)
        return ''

    def do_setidns(self, name, uri, local):
        self.g(name).setIdAttributeNS(opt(uri), local)
        return ''

    def do_byid(self, id_):
        return self.name(self.doc.getElementById(id_))

    def do_rename(self, name, uri, qname):
        return self.name(self.doc.renameNode(self.g(name), opt(uri), qname))

    # ---- character data

    def do_data(self, name, *op):
        x = self.g(name)
        if not op:
            return '%r len=%r' % (x.data, x.length)
        m = op[0]
        a = [int(v) if v.lstrip('-').isdigit() else v for v in op[1:]]
        r = getattr(x, m)(*a)
        return repr(r) if r is not None else ''

    def do_split(self, new, name, offset):
        self.n[new] = self.g(name).splitText(int(offset))
        return repr(self.n[new].data)

    def do_whole(self, name):
        return repr(self.g(name).wholeText)

    def do_replacewhole(self, name, content=''):
        return self.name(self.g(name).replaceWholeText(content))

    def do_setdata(self, name, data):
        self.g(name).data = data
        return ''

    def do_pidata(self, name):
        x = self.g(name)
        return '%r %r %r %r' % (x.target, x.data, x.nodeName, x.nodeValue)

    # ---- user data

    def do_userdata(self, name, key, value='-'):
        if value == '-':
            return repr(self.g(name).getUserData(key))
        return repr(self.g(name).setUserData(key, opt(value), None))


SCRIPTS = r'''
= documents
doc
info|doc
info|root
xml|doc
xml|doc|utf-8
xml|doc|-|1
xml|doc|utf-8|0
pretty|doc
docel
repr|root
repr|doc
doc|-
docel
xml|doc
info|doc
doc|p:r|urn:p
info|root
xml|doc
doc|r|urn:d
info|root
newdoc|-|p:r
newdoc|urn:x|xml:r
newdoc|http://www.w3.org/XML/1998/namespace|xml:r
newdoc|urn:x|
feature|core|2.0
feature|XML|
feature|core|3.0
feature|ls-load|3.0
feature|html|-
supported|root|core|1.0

= building the tree
doc
el|a|a
el|b|b
text|t|hello
comment|c|note
pi|p|target|some data
cdata|cd|x<y
append|root|a
append|a|t
append|root|b
append|b|cd
append|root|c
append|root|p
xml|doc
pretty|doc
pretty|doc|  |\n
pretty|root|-|.
info|a
info|t
info|b
info|c
pidata|p
insert|root|c|a
xml|root
insert|root|p|-
xml|root
info|p
replace|root|a|b
xml|root
info|a
info|b
remove|root|a
xml|root
remove|root|a
append|t|a
append|c|a
insert|c|a|-
append|doc|a
el|x|x
append|root|doc
append|b|b
append|root|b

= fragments
doc
frag|f
el|a|a
el|b|b
text|t|t
append|f|a
append|f|t
append|f|b
info|f
append|root|f
xml|root
info|f
frag|g
el|c|c
el|d|d
append|g|c
append|g|d
insert|root|g|t
xml|root
frag|h
el|e|e
append|h|e
replace|root|h|a
xml|root

= attributes
doc
el|a|a
append|root|a
set|a|x|1
set|a|y|<&">
get|a|x
get|a|z
has|a|x
has|a|z
hasattrs|a
hasattrs|root
xml|a
set|a|x|2
xml|a
node|nx|a|x
attrinfo|nx
remattr|a|x
xml|a
attrinfo|nx
remattr|a|x
map|a
mapset|a|k|v
map|a
mapget|a|k
mapget|a|zz
mapcontains|a|k
mapcontains|a|zz
mapdel|a|k
map|a
mapremove|a|y
map|a
mapremove|a|y
attr|na|n
setvalue|na|nv
attrinfo|na
setnode|a|na
attrinfo|na
xml|a
attr|nb|n
setvalue|nb|other
setnode|a|nb
attrinfo|na
xml|a
el|b|b
setnode|b|nb
remnode|a|nb
remnode|a|nb
mapsetnode|a|na
xml|a

= namespaced attributes
doc|r|urn:d
setns|root|urn:p|p:x|1
setns|root|-|y|2
setns|root|http://www.w3.org/2000/xmlns/|xmlns:p|urn:p
xml|root
getns|root|urn:p|x
getns|root|urn:q|x
hasns|root|urn:p|x
hasns|root|-|y
nodens|ax|root|urn:p|x
attrinfo|ax
setns|root|urn:p|q:x|3
attrinfo|ax
xml|root
setprefix|ax|-
attrinfo|ax
setprefix|ax|z
attrinfo|ax
map|root
mapgetns|root|urn:p|x
mapremovens|root|urn:p|x
map|root
remattrns|root|-|y
remattrns|root|-|y
map|root
attrns|an|urn:n|n:k
attrinfo|an
setprefix|an|xmlns
attrns|am|http://www.w3.org/2000/xmlns/|xmlns:m
setprefix|am|xmlns
attrinfo|am

= elements by tag name
doc
el|a|item
el|b|item
el|c|other
el|d|item
append|root|a
append|a|b
append|root|c
append|c|d
tags|doc|item
tags|root|item
tags|a|item
tags|doc|*
tags|doc|none
elns|e|urn:x|x:item
elns|f|urn:y|item
append|root|e
append|root|f
tagsns|doc|urn:x|item
tagsns|doc|*|item
tagsns|doc|urn:y|*
tagsns|doc|*|*

= text and character data
doc
text|t|hello world
append|root|t
data|t
data|t|substringData|0|5
data|t|substringData|6|100
data|t|substringData|-1|2
data|t|substringData|11|1
data|t|substringData|0|-1
data|t|appendData|!
data|t
data|t|insertData|5|,
data|t
data|t|insertData|0|
data|t|insertData|100|x
data|t|deleteData|5|1
data|t
data|t|deleteData|0|0
data|t|replaceData|0|5|HELLO
data|t
data|t|replaceData|0|-2|x
split|t2|t|6
data|t
xml|root
info|t2
split|t3|t|-1
split|t3|t|100
text|u|\xc3\xa9t\xc3\xa9
data|u
data|u|substringData|1|1
repr|u
text|long|0123456789abc
repr|long
comment|c|x
repr|c
cdata|cd|y
repr|cd

= normalize and wholeText
doc
text|a|one
text|b|
text|c|two
cdata|d|three
text|e|four
el|x|x
text|f|five
text|g|six
append|root|a
append|root|b
append|root|c
append|root|d
append|root|e
append|root|x
append|x|f
append|x|g
whole|a
whole|d
whole|e
whole|f
normalize|doc
xml|root
info|a
info|d
info|x
info|f
whole|a
replacewhole|e|new
xml|root
replacewhole|f|
xml|root

= comments, PIs and CDATA output
doc
comment|c|bad -- comment
append|root|c
xml|root
setdata|c|ok
xml|root
cdata|cd|a]]>b
append|root|cd
xml|root
setdata|cd|fine
xml|root
pretty|root

= cloning and importing
doc
el|a|a
set|a|k|v
text|t|txt
append|a|t
append|root|a
clone|a2|a|1
xml|a2
info|a2
clone|a3|a|0
xml|a3
clone|t2|t
info|t2
clone|d2|doc|1
xml|d2
clone|d3|doc|0
doc|other
import|imp|root|1
xml|imp
doc
el|b|b
import|imp2|b|0
info|imp2

= document types
doctype|dt|html|-//W3C//DTD XHTML 1.0//EN|http://www.w3.org/TR/xhtml1.dtd|-|html
info|dt
xml|doc
pretty|doc
doctype|dt|r|-|sys.dtd|-|r
xml|doc
doctype|dt|p:r|-|-|-|-
info|dt
xml|doc

= ids
doc
el|a|a
el|b|b
append|root|a
append|a|b
set|a|id|one
set|b|id|two
byid|one
setid|a|id
byid|one
byid|two
setid|b|id
byid|two
node|ida|a|id
attrinfo|ida
setid|a|nope
setvalue|ida|uno
byid|uno
byid|one

= renaming
doc
el|a|a
append|root|a
set|a|k|v
rename|a|urn:x|x:b
info|a
xml|root
node|ak|a|k
rename|ak|urn:y|y:k
attrinfo|ak
xml|root
rename|ak|-|plain
attrinfo|ak
rename|a|urn:x|xmlns:a
rename|ak|urn:x|xmlns
doc|other
rename|root|-|zz

= unlink and user data
doc
el|a|a
append|root|a
userdata|a|k
userdata|a|k|v1
userdata|a|k|v2
userdata|a|k
userdata|a|k|-
unlink|a
info|a
info|root
= parseString
parse|<a/>
parse|<a x="1" y='2'>text<b/>tail<!-- c --><?pi data?></a>
parse|<?xml version="1.0" encoding="utf-8" standalone="yes"?><r/>
docinfo
parse|<?xml version="1.0"?><r/>
docinfo
parse|<?xml version="1.0" standalone="no"?><r/>
docinfo
parse|<r/>
docinfo
parse|<a>x &amp; y &lt; z &#65;&#x42;</a>
parse|<a><![CDATA[one]]><![CDATA[two]]>three</a>
parse|<a>one<![CDATA[two]]></a>
parse|<a>\r\nline\rtwo\n</a>
parse|<a b="x\ty\nz"/>
parse|<a>é ü €</a>
xml|doc
parse|<?pi before?><!-- c --><a/><!-- after -->
parse|<a>  <b>  </b>  </a>
pretty|doc
parse|<a/>|0
parse|<a xmlns="urn:a"><b/></a>|0

= namespaces
parse|<a xmlns="urn:a"><b/><c xmlns=""/></a>
parse|<p:a xmlns:p="urn:p" p:x="1" y="2"><p:b/></p:a>
xml|doc
parse|<a xmlns:p="urn:p" xmlns:q="urn:q" xmlns="urn:d"><q:b p:c="3"/></a>
xml|doc
find|b|0.0
nodens|bc|b|urn:p|c
attrinfo|bc
tagsns|doc|urn:q|b
tagsns|doc|*|*
getns|b|urn:p|c
parse|<a xmlns:p="urn:p"><p:b xmlns:p="urn:other"/></a>
parse|<p:a xmlns:p="urn:p"/>|0
parse|<a xml:lang="en"/>
parse|<a xml:lang="en"/>|0

= DOCTYPE and the internal subset
parse|<!DOCTYPE a><a/>
dtinfo
parse|<!DOCTYPE a SYSTEM "a.dtd"><a/>
dtinfo
parse|<!DOCTYPE a PUBLIC "-//X//DTD A//EN" "http://x/a.dtd"><a/>
dtinfo
xml|doc
parse|<!DOCTYPE a [<!ELEMENT a (b)*><!ELEMENT b EMPTY>]><a><b/>  <b/></a>
dtinfo
eltinfo|a
eltinfo|b
eltinfo|c
xml|doc
parse|<!DOCTYPE a [\n  <!ENTITY e "text">\n  <!ENTITY f SYSTEM "f.xml">\n  <!NOTATION n SYSTEM "viewer">\n  <!ENTITY g SYSTEM "g.bin" NDATA n>\n  <!NOTATION m PUBLIC "-//M//EN" "m">\n]>\n<a>&e;</a>
dtinfo
walk|root
xml|doc
parse|<!DOCTYPE a [<!ENTITY % p "x"><!ENTITY q "&#65;">]><a>&q;</a>
dtinfo
walk|root
parse|<!DOCTYPE a [\r\n<!-- c -->\r<?pi x?>\n]><a/>
dtinfo
walk|doc
parse|<!DOCTYPE a [<!ATTLIST a id ID #IMPLIED k CDATA "d" t (x\p y) "x" n NMTOKEN #REQUIRED>]><a id="i1" n="t"><b id="i2"/></a>
eltinfo|a|id
eltinfo|a|k
eltinfo|a|t
eltinfo|a|n
eltinfo|a|zz
byid|i1
byid|i2
node|aid|root|id
attrinfo|aid
parse|<!DOCTYPE a [<!ATTLIST b id ID #IMPLIED>]><a><b id="x1"/><b id="x2"/></a>
byid|x2
walk|doc
parse|<!DOCTYPE a [<!ELEMENT a ANY><!ELEMENT b (#PCDATA\pc)*><!ELEMENT c (d,e?)+>]><a/>
eltinfo|a
eltinfo|b
eltinfo|c
parse|<!DOCTYPE a [<!ATTLIST a id ID #IMPLIED>]><a id="r"/>|0
byid|r
eltinfo|a|id

= bytes and encodings
parsebytes|<a>\xc3\xa9</a>
parsebytes|<?xml version="1.0" encoding="iso-8859-1"?><a>\xe9</a>
docinfo
parsebytes|\xef\xbb\xbf<a>bom</a>
parsebytes|<a>\xe9</a>
parsebytes|<?xml version="1.0" encoding="utf-8"?><a>\xc3\xa9 \xe2\x82\xac</a>|0
docinfo

= files
parsefile|<a><b>file</b></a>
parsefile|<?xml version="1.0" encoding="utf-8"?>\n<!DOCTYPE a [<!ENTITY e "E">]>\n<a>&e;</a>
dtinfo
parsefile|<a x="1"/>|0
parsefile|<a>

= errors
parse|
parse|<a>
parse|<a></b>
parse|<a/><b/>
parse|<a>&undefined;</a>
parse|<a x="1" x="2"/>
parse|<p:a/>
parse|<a xmlns:p=""/>
parse|text
parse|<a>\x01</a>
parsebytes|<a>\xff</a>
parse|<a b c/>

= parsed trees through the DOM
parse|<r><a k="v">one</a><b/></r>
find|a|0.0
find|t|0.0.0
info|a
info|t
get|a|k
hasattrs|a
el|n|new
append|a|n
xml|doc
normalize|doc
clone|c|root|1
xml|c
data|t
setdata|t|changed
xml|doc
remove|root|a
xml|doc
parse|<r>a<!--x-->b</r>
find|t1|0.0
find|t2|0.2
whole|t1
normalize|root
walk|root
'''


if __name__ == '__main__':
    netscript.generate('Minidom', Runner(), SCRIPTS)
