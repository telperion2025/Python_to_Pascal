"""Goldens of units/fpc/PullDom from CPython 3.12.

    /usr/bin/python3.12 -u src/pulldom_goldens.py [-v]

Run it with a Python whose pyexpat uses the libexpat of the system. The
steps are those of netscript, "verb|argument|...", with the answer of real
CPython. An event is shown as TOKEN:what, where what is the toxml() of the
node when the event is taken (an element has no children yet). Where
Expat cuts character data depends on its version, so consecutive
CHARACTERS events are shown as one. An error ends the list with
"! ErrorName: message"."""

import io
import os
import re
import tempfile

import netscript

import xml.sax  # noqa: E402
from xml.dom import pulldom  # noqa: E402
from xml.sax import handler  # noqa: E402


def data_of(s):
    return s.encode('utf-8', 'surrogateescape')


def show(node):
    if node.nodeType == node.DOCUMENT_NODE:
        return '#document'
    return node.toxml()


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__(None)
        self.stream = None

    def error(self, e):
        return re.sub(r' at 0x[0-9a-f]+', '', '%s: %s' % (type(e).__name__, e))

    def events(self, stream, expand=None, until=None):
        out = []
        try:
            for token, node in stream:
                if (token == pulldom.CHARACTERS and out and
                        out[-1][0] == pulldom.CHARACTERS):
                    out[-1][1] += node.data
                    continue
                if token == pulldom.CHARACTERS:
                    out.append([token, node.data])
                    continue
                if (expand is not None and token == pulldom.START_ELEMENT and
                        node.tagName == expand):
                    stream.expandNode(node)
                    out.append(['EXPANDED', show(node)])
                    continue
                out.append([token, show(node)])
                if until is not None and token == until:
                    break
        except Exception as e:
            out.append(['!', self.error(e)])
        return ' '.join('%s:%r' % (t, w) if t != '!' else '! ' + w
                        for t, w in out)

    def do_events(self, text='', expand='-'):
        """pulldom.parseString, every event"""
        return self.events(pulldom.parseString(text),
                           None if expand == '-' else expand)

    def do_file(self, text, bufsize='-', expand='-'):
        """pulldom.parse of a file name and of an open file"""
        fd, path = tempfile.mkstemp(suffix='.xml')
        try:
            with os.fdopen(fd, 'wb') as f:
                f.write(data_of(text))
            bs = None if bufsize == '-' else int(bufsize)
            ex = None if expand == '-' else expand
            st = pulldom.parse(path, bufsize=bs)
            first = self.events(st, ex)
            st.stream.close()
            with open(path, 'rb') as f:
                second = self.events(pulldom.parse(f, bufsize=bs), ex)
            return first + (' / same' if first == second else ' / ' + second)
        finally:
            os.remove(path)

    def do_bytes(self, text, bufsize='-'):
        """pulldom.parse of a BytesIO"""
        bs = None if bufsize == '-' else int(bufsize)
        return self.events(pulldom.parse(io.BytesIO(data_of(text)),
                                         bufsize=bs))

    def do_parser(self, text, ns='1'):
        """parseString with a parser of make_parser"""
        p = xml.sax.make_parser()
        if ns == '0':
            return self.events(pulldom.parseString(text, parser=p))
        return self.events(pulldom.parseString(text, parser=p))

    def do_sax2dom(self, text, ns='1'):
        """SAX2DOM as the content handler of a reader"""
        h = pulldom.SAX2DOM()
        p = xml.sax.make_parser()
        p.setFeature(handler.feature_namespaces, ns == '1')
        p.setContentHandler(h)
        try:
            xml.sax.parseString(data_of(text), h)
        except Exception as e:
            return self.error(e)
        return h.document.toxml() if h.document else 'None'

    def do_pull(self, text, n):
        """the first n events, then expandNode of the last element, then
        the document"""
        st = pulldom.parseString(text)
        last = None
        out = []
        for i in range(int(n)):
            ev = st.getEvent()
            if ev is None:
                out.append('None')
                break
            token, node = ev
            out.append(token)
            if token == pulldom.START_ELEMENT:
                last = node
        if last is not None:
            st.expandNode(last)
            out.append(last.toxml())
        rest = []
        for token, node in st:
            rest.append(token)
        out.append('rest=' + ','.join(rest))
        return ' '.join(out)

    def do_handler(self, text, ns='1'):
        """PullDOM fed by a reader, then its event list"""
        h = pulldom.PullDOM()
        p = xml.sax.make_parser()
        p.setFeature(handler.feature_namespaces, ns == '1')
        p.setContentHandler(h)
        try:
            p.feed(text)
            p.close()
        except Exception as e:
            return self.error(e)
        out = []
        ev = h.firstEvent[1]
        while ev:
            token, node = ev[0][0], ev[0][1]
            out.append('%s:%r' % (token, show(node) if node is not None
                                  else None))
            ev = ev[1]
        return ' '.join(out)


SCRIPTS = r'''
= events
events|<a/>
events|<a x="1" y="2">text<b>inner</b>tail</a>
events|<?xml version="1.0"?><!-- c --><?pi before?><a><?pi in?><!-- in --></a><?pi after?>
events|<a>x &amp; y &lt; &#65;</a>
events|<a><![CDATA[c<d]]></a>
events|<a>\r\nline\n</a>
events|<a>é €</a>
events|<a>  <b/>  </a>
events|<!DOCTYPE a [<!ENTITY e "ent">]><a>&e;</a>

= namespaces
events|<a xmlns="urn:a"><b/></a>
events|<p:a xmlns:p="urn:p" p:x="1" y="2"><p:b/><c/></p:a>
events|<a xmlns:p="urn:p" xmlns:q="urn:q"><q:b p:c="3"/></a>
events|<a xmlns="urn:a"><b xmlns=""/></a>
events|<a xmlns:p="urn:p"><p:b xmlns:p="urn:o"/><p:c/></a>
events|<a xml:lang="en"/>
events|<a xmlns="urn:d" xmlns:p="urn:p"><p:b><c/></p:b></a>

= expandNode
events|<a><b x="1">one<c/>two</b><d/></a>|b
events|<a><b><b>nested</b></b><b/></a>|b
events|<r><item>1</item><item>2</item></r>|item
events|<a/>|a
events|<p:a xmlns:p="urn:p"><p:b><p:c/></p:b></p:a>|p:b
pull|<a><b><c>t</c></b><d/></a>|3
pull|<a><b/></a>|1
pull|<a><b/></a>|2
pull|<a><b/>text</a>|2
pull|<a/>|9

= files and bytes
file|<a><b>file</b></a>
file|<a><b>file</b></a>|4
file|<r><item>1</item><item>2</item></r>|5|item
file|<?xml version="1.0" encoding="iso-8859-1"?><a>\xe9</a>
file|<a>
bytes|<a>\xc3\xa9</a>
bytes|<a>\xc3\xa9</a>|1
bytes|\xef\xbb\xbf<a>bom</a>
bytes|<a><b/></a>|3

= SAX2DOM and PullDOM as handlers
sax2dom|<a x="1">text<b/><?pi d?></a>
sax2dom|<p:a xmlns:p="urn:p" p:x="1"><b/></p:a>
sax2dom|<a x="1">text<b/></a>|0
sax2dom|<a>
handler|<a x="1">t<b/></a>
handler|<a x="1">t<b/></a>|0
handler|<a xmlns="urn:a"><b/></a>
handler|<?pi first?><a/>
parser|<a><b/></a>

= errors
events|
events|<a>
events|<a></b>
events|<a/><b/>
events|<a>&undefined;</a>
events|<p:a/>
events|<a><b>t</b>
bytes|<a>\xff</a>
'''


if __name__ == '__main__':
    netscript.generate('PullDom', Runner(), SCRIPTS)
