"""Goldens of units/fpc/ElemTree from CPython 3.12.

    /usr/bin/python3.12 -u src/elementtree_goldens.py [-v]

The pure-Python xml.etree.ElementTree is recorded (the C accelerator
_elementtree is blocked), over the pyexpat of the system libexpat, which
is the library that test_ElemTree loads through the Expat unit. The steps
are those of netscript, "verb|argument|...". Elements are kept by name;
"show" prints an element and its subtree, one line an element:
tag, attribute items, text and tail. An empty argument is None where a
verb says so."""

import contextlib
import io
import os
import sys
import tempfile
import warnings

sys.modules['_elementtree'] = None

import netscript  # noqa: E402
import xml.etree.ElementTree as ET  # noqa: E402


def tagrepr(e):
    if e.tag is ET.Comment:
        return 'Comment'
    if e.tag is ET.ProcessingInstruction:
        return 'PI'
    return repr(e.tag)


def desc(e, depth=0):
    lines = ['  ' * depth + '%s %r %r %r' % (tagrepr(e), list(e.attrib.items()),
                                              e.text, e.tail)]
    for c in e:
        lines.extend(desc(c, depth + 1))
    return lines


def short(e):
    if e is None:
        return 'None'
    return tagrepr(e)


def tags(es):
    return '[' + ', '.join(short(e) for e in es) + ']'


def none(s):
    return None if s == '' else s


def unesc(s):
    return s


def nsmap(s):
    """p=uri,q=uri; '' is None"""
    if s == '':
        return None
    r = {}
    for part in s.split(','):
        k, _, v = part.partition('=')
        r[k] = v
    return r


def attrs(s):
    r = {}
    if s:
        for part in s.split(','):
            k, _, v = part.partition('=')
            r[k] = v
    return r


def decl(s):
    return {'': None, '0': False, '1': True}[s]


class LogTarget:
    """a target with every method, which records its calls"""

    def __init__(self, log):
        self.log = log

    def start(self, tag, attrib):
        self.log.append('start %r %r' % (tag, list(attrib.items())))

    def end(self, tag):
        self.log.append('end %r' % (tag,))

    def data(self, data):
        self.log.append('data %r' % (data,))

    def comment(self, text):
        self.log.append('comment %r' % (text,))

    def pi(self, target, data):
        self.log.append('pi %r %r' % (target, data))

    def start_ns(self, prefix, uri):
        self.log.append('start_ns %r %r' % (prefix, uri))

    def end_ns(self, prefix):
        self.log.append('end_ns %r' % (prefix,))

    def doctype(self, name, pubid, system):
        self.log.append('doctype %r %r %r' % (name, pubid, system))

    def close(self):
        self.log.append('close')
        return None


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__(None)
        self.el = {}
        self.pull = None
        self.tmp = tempfile.mkdtemp(prefix='etgold')

    def error(self, e):
        r = '%s: %s' % (type(e).__name__, e)
        if isinstance(e, ET.ParseError):
            r += ' (code=%r position=%r)' % (e.code, e.position)
        return r

    def run(self, cmd):
        with warnings.catch_warnings(record=True) as w:
            warnings.simplefilter('always')
            r = super().run(cmd)
        return r if not w else '\n'.join(
            'warn: %s: %s' % (x.category.__name__, x.message) for x in w) + '\n' + r

    # building

    def do_xml(self, name, text):
        self.el[name] = ET.XML(text)
        return '\n'.join(desc(self.el[name]))

    def do_xmlb(self, name, data):
        self.el[name] = ET.XML(data.encode('utf-8', 'surrogateescape'))
        return '\n'.join(desc(self.el[name]))

    def do_fromlist(self, name, *parts):
        self.el[name] = ET.fromstringlist(list(parts))
        return '\n'.join(desc(self.el[name]))

    def do_new(self, name, tag, a=''):
        self.el[name] = ET.Element(none(tag), attrs(a))
        return ''

    def do_sub(self, name, parent, tag, a=''):
        self.el[name] = ET.SubElement(self.el[parent], tag, attrs(a))
        return ''

    def do_comment(self, name, *text):
        self.el[name] = ET.Comment(*text)
        return ''

    def do_pi(self, name, target, *text):
        self.el[name] = ET.PI(target, *text)
        return ''

    def do_child(self, name, parent, index):
        self.el[name] = self.el[parent][int(index)]
        return short(self.el[name])

    def do_found(self, name, parent, path):
        self.el[name] = self.el[parent].find(path)
        return short(self.el[name])

    def do_show(self, name):
        return '\n'.join(desc(self.el[name]))

    def do_copy(self, name, src):
        import copy
        self.el[name] = copy.copy(self.el[src])
        return ''

    def do_deepcopy(self, name, src):
        import copy
        self.el[name] = copy.deepcopy(self.el[src])
        return ''

    # the element protocol

    def do_append(self, p, c):
        self.el[p].append(self.el[c])
        return ''

    def do_extend(self, p, *cs):
        self.el[p].extend([self.el[c] for c in cs])
        return ''

    def do_insert(self, p, i, c):
        self.el[p].insert(int(i), self.el[c])
        return ''

    def do_remove(self, p, c):
        self.el[p].remove(self.el[c])
        return ''

    def do_len(self, name):
        return len(self.el[name])

    def do_item(self, name, i):
        return short(self.el[name][int(i)])

    def do_setitem(self, name, i, c):
        self.el[name][int(i)] = self.el[c]
        return ''

    def do_delitem(self, name, i):
        del self.el[name][int(i)]
        return ''

    def slice_of(self, a, b):
        return slice(None if a == '' else int(a), None if b == '' else int(b))

    def do_getslice(self, name, a, b):
        return tags(self.el[name][self.slice_of(a, b)])

    def do_setslice(self, name, a, b, *cs):
        self.el[name][self.slice_of(a, b)] = [self.el[c] for c in cs]
        return ''

    def do_delslice(self, name, a, b):
        del self.el[name][self.slice_of(a, b)]
        return ''

    def do_clear(self, name):
        self.el[name].clear()
        return ''

    def do_get(self, name, key, *default):
        return repr(self.el[name].get(key, *default))

    def do_set(self, name, key, value):
        self.el[name].set(key, value)
        return ''

    def do_delattr(self, name, key):
        del self.el[name].attrib[key]
        return ''

    def do_keys(self, name):
        return repr(list(self.el[name].keys()))

    def do_items(self, name):
        return repr(list(self.el[name].items()))

    def do_text(self, name, *v):
        if v:
            self.el[name].text = none(v[0])
            return ''
        return repr(self.el[name].text)

    def do_tail(self, name, *v):
        if v:
            self.el[name].tail = none(v[0])
            return ''
        return repr(self.el[name].tail)

    def do_tag(self, name, v):
        self.el[name].tag = v
        return ''

    def do_iter(self, name, *tag):
        return tags(self.el[name].iter(*[none(t) for t in tag]))

    def do_itertext(self, name):
        return repr(list(self.el[name].itertext()))

    # ElementPath

    def do_find(self, name, path, ns=''):
        return short(self.el[name].find(path, nsmap(ns)))

    def do_findall(self, name, path, ns=''):
        return tags(self.el[name].findall(path, nsmap(ns)))

    def do_iterfind(self, name, path, ns=''):
        return tags(self.el[name].iterfind(path, nsmap(ns)))

    def do_findtext(self, name, path, *default):
        if default:
            return repr(self.el[name].findtext(path, none(default[0])))
        return repr(self.el[name].findtext(path))

    def do_treefind(self, name, path):
        return short(ET.ElementTree(self.el[name]).find(path))

    def do_treefindall(self, name, path):
        return tags(ET.ElementTree(self.el[name]).findall(path))

    def do_treefindtext(self, name, path):
        return repr(ET.ElementTree(self.el[name]).findtext(path))

    # serialization

    def do_tostring(self, name, enc='', method='', xd='', dn='', se='1'):
        return repr(ET.tostring(self.el[name], none(enc), none(method),
                                xml_declaration=decl(xd),
                                default_namespace=none(dn),
                                short_empty_elements=se == '1'))

    def do_tostringlist(self, name, enc='', method='', xd='', dn='', se='1'):
        return repr(ET.tostringlist(self.el[name], none(enc), none(method),
                                    xml_declaration=decl(xd),
                                    default_namespace=none(dn),
                                    short_empty_elements=se == '1'))

    def do_writefile(self, name, enc='', method='', xd=''):
        path = os.path.join(self.tmp, 'out.xml')
        ET.ElementTree(self.el[name]).write(path, none(enc), decl(xd),
                                            None, none(method))
        with open(path, 'rb') as f:
            return repr(f.read())

    def do_writetext(self, name, enc='unicode'):
        s = io.StringIO()
        ET.ElementTree(self.el[name]).write(s, enc)
        return repr(s.getvalue())

    def do_dump(self, name):
        s = io.StringIO()
        with contextlib.redirect_stdout(s):
            ET.dump(self.el[name])
        return repr(s.getvalue())

    def do_indent(self, name, space='  ', level='0'):
        ET.indent(self.el[name], space, int(level))
        return ''

    def do_regns(self, prefix, uri):
        ET.register_namespace(prefix, uri)
        return ''

    def do_qname(self, a, *b):
        return ET.QName(a, *[none(x) for x in b]).text

    # parsing

    def do_parsefile(self, name, data):
        path = os.path.join(self.tmp, 'in.xml')
        with open(path, 'wb') as f:
            f.write(data.encode('utf-8', 'surrogateescape'))
        tree = ET.parse(path)
        self.el[name] = tree.getroot()
        return '\n'.join(desc(self.el[name]))

    def do_xmlid(self, name, text):
        tree, ids = ET.XMLID(text)
        self.el[name] = tree
        return repr([(k, short(v)) for k, v in ids.items()])

    def do_builder(self, name, ic, ip, text):
        b = ET.TreeBuilder(insert_comments=ic == '1', insert_pis=ip == '1')
        p = ET.XMLParser(target=b)
        p.feed(text)
        self.el[name] = p.close()
        return '\n'.join(desc(self.el[name]))

    def do_target(self, text):
        log = []
        p = ET.XMLParser(target=LogTarget(log))
        try:
            p.feed(text)
            r = repr(p.close())
        except Exception as e:
            r = self.error(e)
        return '\n'.join(log + [r])

    def do_entity(self, defs, text):
        p = ET.XMLParser()
        for d in defs.split(','):
            k, _, v = d.partition('=')
            p.entity[k] = v
        p.feed(text)
        return '\n'.join(desc(p.close()))

    def do_feeds(self, *parts):
        p = ET.XMLParser()
        for part in parts:
            p.feed(part)
        r = p.close()
        return '\n'.join(desc(r))

    def do_feedclosed(self):
        p = ET.XMLParser()
        p.feed('<a/>')
        p.close()
        p.feed('<b/>')
        return ''

    def do_version(self):
        return ET.XMLParser().version.startswith('Expat ')

    def events(self, it):
        out = []
        for ev, x in it:
            if ev in ('start-ns',):
                out.append('%s %r' % (ev, x))
            elif ev == 'end-ns':
                out.append('%s %r' % (ev, x))
            else:
                out.append('%s %s' % (ev, short(x)))
        return out

    def do_iterparse(self, events, data):
        path = os.path.join(self.tmp, 'it.xml')
        with open(path, 'wb') as f:
            f.write(data.encode('utf-8', 'surrogateescape'))
        it = ET.iterparse(path, events.split(',') if events else None)
        out = []
        try:
            for ev, x in it:
                out.extend(self.events([(ev, x)]))
        except Exception as e:
            out.append(self.error(e))
        out.append('root ' + short(it.root))
        return '\n'.join(out)

    def options(self, opts):
        kw = {}
        for o in opts.split(',') if opts else []:
            k, _, v = o.partition('=')
            name = {'wc': 'with_comments', 'st': 'strip_text',
                    'rp': 'rewrite_prefixes', 'qt': 'qname_aware_tags',
                    'qa': 'qname_aware_attrs', 'ea': 'exclude_attrs',
                    'et': 'exclude_tags'}[k]
            kw[name] = True if not v else v.split(';')
        return kw

    def do_c14n(self, opts, text):
        return repr(ET.canonicalize(text, **self.options(opts)))

    def do_c14nfile(self, opts, data):
        path = os.path.join(self.tmp, 'c14n.xml')
        with open(path, 'wb') as f:
            f.write(data.encode('utf-8', 'surrogateescape'))
        out = io.StringIO()
        r = ET.canonicalize(from_file=path, out=out, **self.options(opts))
        return repr((r, out.getvalue()))

    def do_pull(self, events=''):
        self.pull = ET.XMLPullParser(events.split(',') if events else None)
        return ''

    def do_pfeed(self, data):
        self.pull.feed(data)
        return ''

    def do_pfeedb(self, data):
        self.pull.feed(data.encode('utf-8', 'surrogateescape'))
        return ''

    def do_pread(self):
        out = []
        try:
            for ev in self.pull.read_events():
                out.extend(self.events([ev]))
        except Exception as e:
            out.append(self.error(e))
        return '\n'.join(out)

    def do_pclose(self):
        self.pull.close()
        return ''

    def do_pflush(self):
        self.pull.flush()
        return ''


SCRIPTS = r'''
= parsing a document
version
xml|a|<a x="1" y='2'>text<b>in</b>tail<c/><!-- c --><?pi data?></a>
xml|a|<a>&amp;&lt;&gt;&quot;&apos;&#65;&#x42;</a>
xml|a|<a><![CDATA[<x>&]]></a>
xml|a|<a>\n  <b/>\n</a>\n
xml|a|<?xml version="1.0"?>\n<!-- top --><a/><!-- after -->
xml|a|<a xmlns="urn:x" xmlns:p="urn:p"><p:b p:c="1" d="2"/></a>
xml|a|<a xmlns:xml="http://www.w3.org/XML/1998/namespace" xml:lang="en"/>
xml|a|<a>é€😀</a>
xmlb|a|<?xml version="1.0" encoding="iso-8859-1"?><a>\xe9</a>
xmlb|a|<a>\xc3\xa9</a>
xml|a|<?xml version="1.0" encoding="iso-8859-1"?><a>é</a>
xml|a|<a b="1" b="2"/>
xml|a|
xml|a|<a>
xml|a|<a></b>
xml|a|<a/><b/>
xml|a|<a>&nope;</a>
xml|a|<p:a/>
xml|a|<a><</a>
xmlb|a|<a>\xff</a>
xml|a|<!DOCTYPE a [<!ENTITY e "entity">]><a>&e;</a>
xml|a|<!DOCTYPE a SYSTEM "a.dtd"><a>&e;</a>
xml|a|<!DOCTYPE a PUBLIC "-//X//Y" "a.dtd"><a/>
fromlist|a|<a>|te|xt</|a>
parsefile|a|<?xml version="1.0" encoding="utf-8"?>\n<root><x>1</x><y/></root>
feeds|<a>|<b/>|</a>
feeds|<a>|<b>
feedclosed
xmlid|a|<a id="1"><b id="2"/><c id=""/><d id="1"/></a>

= targets and builders
target|<?xml version="1.0"?><!DOCTYPE a SYSTEM "a.dtd"><a xmlns:p="u" p:x="1">t<!--c--><?pi d?></a>
target|<!DOCTYPE a PUBLIC "-//X//Y" "a.dtd" [<!ENTITY e "x">]><a/>
target|<a><b>
builder|a|0|0|<a><!--c--><?pi d?></a>
builder|a|1|0|<a>x<!--c-->y</a>
builder|a|0|1|<a>x<?pi d?>y<?q?></a>
builder|a|1|1|<!--before--><a><!--c--><?pi?></a><!--after-->
entity|e=E,f=F|<a>&e;&f;</a>
entity|e=E|<a>&g;</a>

= the element protocol
new|r|root|a=1,b=2
sub|c1|r|one
sub|c2|r|two|k=v
sub|c3|r|three
show|r
len|r
item|r|0
item|r|-1
item|r|3
item|r|-4
getslice|r||
getslice|r|1|
getslice|r|-2|
getslice|r|5|9
new|n|new
insert|r|1|n
insert|r|-100|n
insert|r|100|n
show|r
remove|r|n
show|r
remove|r|n
remove|r|n
remove|r|n
remove|r|n
setitem|r|0|n
show|r
delitem|r|0
setslice|r|0|1|c1|c2
show|r
delslice|r|1|
show|r
delitem|r|5
setitem|r|5|n
extend|r|c3|n
show|r
get|r|a
get|r|zz
get|r|zz|d
set|r|c|3
set|r|a|9
keys|r
items|r
delattr|r|b
delattr|r|b
items|r
text|r
text|r|hello
tail|r|after
text|r
show|r
text|r|
show|r
tag|r|renamed
show|r
iter|r
iter|r|two
iter|r|*
iter|r|
copy|cp|r
show|cp
item|cp|0
deepcopy|dc|r
set|c1|changed|yes
show|cp
show|dc
clear|r
show|r
len|r
new|none|
text|none|x
sub|nc|none|child
show|none
tostring|none|unicode
comment|cm|a comment
comment|cm0
pi|pi1|target|the data
pi|pi2|target
show|cm
show|cm0
show|pi1
show|pi2
qname|{u}a
qname|u|a
qname|u|

= text and iteration
xml|t|<a>1<b>2<c>3</c>4</b>5<!--x-->6<?p?>7</a>
itertext|t
iter|t
findtext|t|b
findtext|t|zz
findtext|t|zz|dflt
findtext|t|b/c
xml|t|<a><b/></a>
findtext|t|b
findtext|t|b|x

= ElementPath
xml|p|<r><a id="1"><b>x</b><c/></a><a id="2"><b>y</b><b>z</b></a><d><a id="3"/></d><!--c--></r>
findall|p|a
findall|p|*
findall|p|.
findall|p|./a
findall|p|a/b
findall|p|.//a
findall|p|.//b
findall|p|.//*
findall|p|a/..
findall|p|a/b/..
findall|p|.//a/..
findall|p|a/
findall|p|a[@id]
findall|p|a[@id='2']
findall|p|a[@id="2"]
findall|p|a[@id!='2']
findall|p|a[@nope]
findall|p|a[b]
findall|p|a[c]
findall|p|a[b='y']
findall|p|a[b!='y']
findall|p|a[b='z']
findall|p|a/b[.='z']
findall|p|a/b[.!='z']
findall|p|a[1]
findall|p|a[2]
findall|p|a[3]
findall|p|a[last()]
findall|p|a/b[last()]
findall|p|a/b[last()-1]
findall|p|a[0]
findall|p|a[last()-0]
findall|p|a[last()+1]
findall|p|a[first()]
findall|p|a[@id=2]
findall|p|a[
findall|p|.//
findall|p|//a
findall|p|/a
findall|p|@id
findall|p|a/b/
findall|p|*/b
findall|p|*[@id='3']
findall|p|.//a[@id='3']
findall|p|d//a
findall|p|a[b][@id='2']
find|p|a
find|p|zz
find|p|.//b
iterfind|p|.//b
findall|p|a[ @id = '1' ]
findall|p|{}a
findall|p|{*}a
findall|p|{*}*
findall|p|{}*
findall|p|.//{*}b
treefind|p|a
treefind|p|/a
treefindall|p|//b
treefindtext|p|//b
findall|p|..
findall|p|a/../..

= ElementPath namespaces
xml|q|<r xmlns="urn:d" xmlns:x="urn:x"><a/><x:b/><x:b><c/></x:b><e xmlns=""/></r>
findall|q|a
findall|q|{urn:d}a
findall|q|d:a|d=urn:d
findall|q|a|=urn:d
findall|q|x:b|x=urn:x
findall|q|x:b/d:c|x=urn:x,d=urn:d
findall|q|y:b|x=urn:x
findall|q|y:b
findall|q|{urn:x}*
findall|q|{*}b
findall|q|{}e
findall|q|{}*
findall|q|*
findall|q|.//{urn:d}c
findall|q|e|=urn:d
findall|q|{}e|=urn:d
xml|q|<r><a x="1"/></r>
findall|q|a[@x='1']|=urn:d
findall|q|{}a[@x='1']|=urn:d

= serialization
xml|s|<a x="1" y="&lt;&amp;&quot;&#10;&#13;&#9;">t&amp;&lt;&gt;<b/>tail<!--c--><?pi d?><c></c></a>
tostring|s
tostring|s|unicode
tostring|s|utf-8
tostring|s|us-ascii
tostring|s|unicode|xml|1
tostring|s||xml|1
tostring|s|utf-8|xml|1
tostring|s|unicode|xml|0
tostring|s|unicode|xml||
tostring|s|unicode|xml|||0
tostring|s|unicode|html
tostring|s|unicode|text
tostring|s||text
tostring|s|unicode|c14n
tostring|s|unicode|nope
xml|s|<a>é€😀<b x="é"/></a>
tostring|s
tostring|s|unicode
tostring|s|utf-8
tostring|s|iso-8859-1
tostring|s|latin-1|xml|0
tostring|s|ascii
tostring|s|utf-16
tostring|s|UTF-8
tostring|s|Unicode
tostring|s|nope-enc
xml|s|<h><br/><p>x</p><script>a&lt;b</script><style>s&amp;</style><img src="a&amp;&quot;&lt;"/><input></input></h>
tostring|s|unicode|html
tostring|s|unicode|xml
xml|s|<a xmlns="urn:a" xmlns:b="urn:b"><b:c b:x="1" y="2"/><d xmlns="urn:a"/></a>
tostring|s|unicode
tostring|s|unicode|xml||urn:a
tostring|s|unicode|xml||urn:b
tostring|s|unicode|html
xml|s|<a><b xmlns="http://www.w3.org/1999/xhtml"/><c xmlns="http://purl.org/dc/elements/1.1/"/><d xmlns="urn:z"/></a>
tostring|s|unicode
regns|zz|urn:z
tostring|s|unicode
regns|dc|urn:dc2
tostring|s|unicode
regns|ns1|urn:q
regns|ns|urn:q
regns|ns1x|urn:q
new|s|{bad
tostring|s|unicode
new|s|{u}a|{u}b=1,c=2
tostring|s|unicode
tostring|s|unicode|xml||urn:u
new|s|{http://www.w3.org/XML/1998/namespace}a
tostring|s|unicode
comment|s|com
tostring|s|unicode
tostring|s|unicode|html
comment|s
tostring|s|unicode
tostring|s|unicode|html
pi|s|t|d
tostring|s|unicode|html
new|s|
text|s|top & text
sub|sc|s|child
tail|sc|tailtext
tostring|s|unicode
tostring|s|unicode|html
tostring|s|unicode|text
xml|s|<a>x<b>y</b>z</a>
tail|s|outer
tostring|s|unicode
tostring|s|unicode|text
tostringlist|s|unicode
tostringlist|s
tostringlist|s|utf-8
tostringlist|s|iso-8859-1
tostringlist|s|unicode|text
writefile|s
writefile|s|utf-8
writefile|s|unicode
writefile|s|iso-8859-1
writefile|s|utf-8|xml|1
writefile|s|utf-8|html
writetext|s
writetext|s|utf-8
dump|s
tail|s|
dump|s
tail|s|x\n
dump|s

= indent
xml|i|<a><b><c>t</c><d/></b><e/></a>
indent|i
tostring|i|unicode
xml|i|<a>  <b>  <c>t</c>  </b>  </a>
indent|i|\t
tostring|i|unicode
xml|i|<a><b/></a>
indent|i| |2
tostring|i|unicode
indent|i||-1
xml|i|<a/>
indent|i
tostring|i|unicode
xml|i|<a>text<b>keep</b>x</a>
indent|i
tostring|i|unicode

= C14N 2.0
c14n||<?xml version="1.0"?>\n<!-- c --><?pi  data ?>\n<doc b="2" a="1"><e/><f x="&#9;&#10;&#13;"> t\r&amp;&lt;&gt;"' </f><!--in--></doc>\n<!--after--><?end?>
c14n|wc|<?xml version="1.0"?>\n<!-- c --><?pi  data ?>\n<doc b="2" a="1"><e/><f x="&#9;&#10;&#13;"> t\r&amp;&lt;&gt;"' </f><!--in--></doc>\n<!--after--><?end?>
c14n|st|<doc>\n  <a>  x  </a>\n  <b xml:space="preserve">  y  </b>\n</doc>
c14n||<doc xmlns="urn:d" xmlns:b="urn:b" xmlns:unused="urn:u"><b:e b:x="1" y="2" a="3"/><f xmlns=""/></doc>
c14n|rp|<doc xmlns="urn:d" xmlns:b="urn:b" xmlns:unused="urn:u"><b:e b:x="1" y="2" a="3"/><f xmlns=""/></doc>
c14n||<a:doc xmlns:a="urn:a" xmlns:z="urn:z"><a:e z:k="1" a:k="2" k="3"/></a:doc>
c14n|qt=v,qa=t|<doc xmlns:p="urn:p" xmlns:q="urn:q"><v>p:name</v><v>plain</v><w t="q:x" u="q:y"/></doc>
c14n|qt=v|<doc xmlns:p="urn:p"><v>z:name</v></doc>
c14n|ea=b;c|<doc a="1" b="2" c="3"><e b="x"/></doc>
c14n|et=skip|<doc>a<skip>no<x/>no</skip>b</doc>
c14n|et=skip,wc|<doc><skip><!--no--></skip><!--yes--></doc>
c14n||<doc xmlns:x="urn:x"><x:e xmlns:x="urn:y"/></doc>
c14n||<doc xml:lang="en" xmlns:xml="http://www.w3.org/XML/1998/namespace"/>
c14n||<!DOCTYPE doc [<!ATTLIST doc a CDATA "dflt">]><doc>&#x20AC;</doc>
c14n||<doc>é€😀</doc>
c14n||<doc><
c14nfile|wc|<doc><!--c--><e a="1"/></doc>

= iterparse and XMLPullParser
iterparse||<a><b/><c>t</c></a>
iterparse|start,end|<a><b/><c>t</c></a>
iterparse|start,end,start-ns,end-ns|<a xmlns="u" xmlns:p="v"><p:b/></a>
iterparse|comment,pi|<a><!--c--><?p d?></a>
iterparse|end|<a><b></a>
iterparse|nope|<a/>
pull
pfeed|<a><b>te
pread
pfeed|xt</b><c/>
pread
pfeed|</a>
pread
pclose
pread
pfeed|<x/>
pflush
pull|start,end
pfeedb|<?xml version="1.0" encoding="iso-8859-1"?><a>\xe9
pread
pfeedb|</a>
pclose
pread
pull|end
pfeed|<a><b/></c>
pread
pread
pull|start,end,comment,pi,start-ns,end-ns
pfeed|<a xmlns:p="u"><!--c--><?t d?><p:b/></a>
pread
pflush
pread
pclose
pread
'''


if __name__ == '__main__':
    netscript.generate('ElemTree', Runner(), SCRIPTS)
