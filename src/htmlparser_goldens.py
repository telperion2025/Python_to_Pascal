#!/usr/bin/env python3.12
"""Generate units/fpc/HtmlParser/htmlparser_goldens.inc from CPython 3.12.

    python3.12 -I src/htmlparser_goldens.py > units/fpc/HtmlParser/htmlparser_goldens.inc

Every expected value is recorded from the html.parser module of the
interpreter running this script; the committed file comes from
CPython 3.12.13. Deterministic (fixed random seed).

A case is a JSON object:
    c   convert_charrefs          s   scripting
    n   call _set_support_cdata(False) first
    f   list of str chunks passed to feed() one by one
    e   call close() at the end
The expected value is a JSON list of events, each recorded with
getpos() at the time of the call:
    ["start"|"startend", tag, [[name, value|null], ...], line, col,
     get_starttag_text()]
    ["end", tag, line, col]
    ["data"|"comment"|"decl"|"pi"|"entityref"|"charref"|"unknown",
     text, line, col]
followed by ["fed", line, col] after each feed()/close() and a final
["last", lasttag, cdata_elem|null, len(rawdata)] where len counts code
points.
"""

import json
import random
import sys
from html.parser import HTMLParser

random.seed(20261219)


class Rec(HTMLParser):
    def __init__(self, **kw):
        super().__init__(**kw)
        self.ev = []

    def p(self, *a):
        self.ev.append(list(a) + list(self.getpos()))

    def handle_starttag(self, tag, attrs):
        self.ev.append(['start', tag, [list(x) for x in attrs]] +
                       list(self.getpos()) + [self.get_starttag_text()])

    def handle_startendtag(self, tag, attrs):
        self.ev.append(['startend', tag, [list(x) for x in attrs]] +
                       list(self.getpos()) + [self.get_starttag_text()])

    def handle_endtag(self, tag):
        self.p('end', tag)

    def handle_data(self, d):
        self.p('data', d)

    def handle_comment(self, d):
        self.p('comment', d)

    def handle_decl(self, d):
        self.p('decl', d)

    def handle_pi(self, d):
        self.p('pi', d)

    def handle_entityref(self, d):
        self.p('entityref', d)

    def handle_charref(self, d):
        self.p('charref', d)

    def unknown_decl(self, d):
        self.p('unknown', d)


def run(case):
    r = Rec(convert_charrefs=case['c'], scripting=case['s'])
    if case['n']:
        r._set_support_cdata(False)
    try:
        for ch in case['f']:
            r.feed(ch)
            r.ev.append(['fed'] + list(r.getpos()))
        if case['e']:
            r.close()
            r.ev.append(['fed'] + list(r.getpos()))
    except Exception as e:  # none expected; recorded if it happens
        r.ev.append(['E', type(e).__name__, str(e)])
    r.ev.append(['last', r.lasttag, r.cdata_elem, len(r.rawdata)])
    return json.dumps(r.ev, ensure_ascii=False, separators=(',', ':'))


CASES = []


def add(text_or_chunks, c=None, s=None, n=None, e=None, split=True):
    if isinstance(text_or_chunks, str):
        text = text_or_chunks
        chunks = [text]
        if split and len(text) > 1 and random.random() < 0.5:
            cuts = sorted(random.sample(range(1, len(text)),
                                        min(len(text) - 1, random.randint(1, 4))))
            chunks = [text[a:b] for a, b in zip([0] + cuts, cuts + [len(text)])]
    else:
        chunks = text_or_chunks
    case = {'c': random.random() < 0.5 if c is None else c,
            's': random.random() < 0.2 if s is None else s,
            'n': random.random() < 0.1 if n is None else n,
            'f': chunks,
            'e': random.random() < 0.85 if e is None else e}
    CASES.append((json.dumps(case, ensure_ascii=False, separators=(',', ':')),
                  run(case)))


NAMES = ['a', 'div', 'P', 'Img', 'br', 'x-y', 'a1', 'svg:rect', 'É', 'ΣΑΣ',
         'İx', 'a"b', "a'b", 'a\x00b', 'table', 'ul', 'li']
ANAMES = ['href', 'class', 'ID', 'data-x', 'a=b', '"q', "'q", '=x', 'Σ',
          'checked', 'x\x0by', 'É', 'on-click', 'ΣΑΣ', 'aς']
AVALS = ['"x y"', "'x y'", 'bare', '"&amp;&lt;x"', "'a\"b'", '"a\'b"',
         '&quot;q', '""', "''", '"unterminated', "'unterm", '"Σ é"',
         'a&#65;b', '&#x26;', 'v>w', '"a>b"', '&notit;', '&amp']
WS = [' ', '  ', '\t', '\n', '\r\n', '\x0c', '\x0b', '/', ' / ', '']


def rtag():
    name = random.choice(NAMES)
    out = '<' + name
    for _ in range(random.choice([0, 0, 1, 1, 2, 3])):
        out += random.choice([' ', ' ', '\t', '\n', '/', '', '  '])
        out += random.choice(ANAMES)
        r = random.random()
        if r < 0.6:
            out += random.choice(['=', ' = ', '=\n', ' =']) + random.choice(AVALS)
    out += random.choice(['>', '>', '>', '/>', ' />', ' >', '', ' / >', '//>'])
    return out


def rend():
    return random.choice(['</a>', '</DIV>', '</ p>', '</a b="c">', '</>',
                          '</1>', '</!x>', '</a\n>', '</Σ>', '</', '</a',
                          '</p/>', '</p x=">">'])


TEXTS = ['hello', ' ', '\n', 'a b\nc', 'Σ é ü', '1 < 2', 'x > y',
         'tab\there', '\r\n', '<', '< 3', '<1', '<?', '&', '& ', '&&',
         '&amp;', '&amp', '&lt', '&#65;', '&#65', '&#x41;', '&#X41z',
         '&#12a;', '&#;', '&#x;', '&a.b', '&a-b;', '&zz;', '&notin;',
         '&notit;', '&#0;', '&#x110000;', '&#128;', '&#xD800;', '\x00',
         '\x0b', '&nbsp', 'x&y', '&Σ;', 'αβγ']


def rcomment():
    return random.choice(['<!-- c -->', '<!---->', '<!-->', '<!--->',
                          '<!-- a -- b -->', '<!-- x --!>', '<!-- x',
                          '<!--x--', '<!--x-', '<!--x--!', '<!-- <a> -->',
                          '<!--\n-->'])


def rdecl():
    return random.choice(['<!DOCTYPE html>', '<!doctype HTML PUBLIC "x">',
                          '<!DocType', '<![CDATA[x<y]]>', '<![CDATA[open',
                          '<![if !IE]>', '<![endif]>', '<![x>', '<!bogus>',
                          '<!>', '<!x', '<?php echo 1 ?>', '<?xml v="1"?>',
                          '<?pi', '<!ELEMENT a>'])


RAW = ['script', 'style', 'textarea', 'title', 'xmp', 'iframe', 'noembed',
       'noframes', 'noscript', 'plaintext', 'SCRIPT', 'TextArea']


def rraw():
    tag = random.choice(RAW)
    inner = ''.join(random.choice(
        ['x', ' ', '<b>', '</b>', '&amp;', '&lt', '<!-- c -->', 'a<b',
         '</' + tag.lower() + 'x>', '</' + tag.upper() + '\t',
         '</' + tag, '\n', 'Σ', '</scr', ']]>', '&#65;'])
        for _ in range(random.randint(0, 6)))
    close = random.choice(['</%s>' % tag, '</%s >' % tag.upper(),
                           '</%s/>' % tag, '</%s x>' % tag, ''])
    return '<%s>%s%s' % (tag, inner, close)


def rdoc():
    parts = []
    for _ in range(random.randint(1, 9)):
        r = random.random()
        if r < 0.3:
            parts.append(rtag())
        elif r < 0.45:
            parts.append(rend())
        elif r < 0.7:
            parts.append(random.choice(TEXTS))
        elif r < 0.8:
            parts.append(rcomment())
        elif r < 0.9:
            parts.append(rdecl())
        else:
            parts.append(rraw())
    return ''.join(parts)


# fixed documents (each in both convert modes, whole and closed)
FIXED = [
    '<html><head><title>T &amp; t</title></head><body><p class=x>Hi</p></body></html>',
    '<a href="x?a=1&b=2">l</a>', '<img src=x alt="&quot;q&quot;"/>',
    '<script>if (a<b && c>d) {}</script>after', '<style>p{}</style>',
    '<textarea>&lt;b&gt;</textarea>', '<title>&amp</title>',
    '<plaintext><a>&amp;</a>', '<noscript><b></b></noscript>',
    '<!DOCTYPE html>\n<p>x</p>', 'a&b c&amp;d e&#x26;f', '&a.b &a-b',
    '<p\n  class="x"\n  id=y>', '<a b c=d e="f" g=\'h\' i= j>',
    '<a b="unterminated>', '<a b= "x>', '<a/b>', '<a\x0bb>', '<a/>',
    '<br/>', '<br />', '<br / >', '<!-- a --> <!---> <!-->',
    '<![CDATA[<x>]]>', '<![if x]>y<![endif]>', '</>', '</ a>', '</1x>',
    '&#12a;', '&#x;', '<p>&#65;&#x42;&#67</p>', 'Σ<ΣΑΣ>', '<a ΣΑΣ=1>',
    '<?xml version="1.0"?>', '<', 'a<', 'a</', '<!', '<!-', '<!--',
    '<?', '&', '&#', '&#1', '&a', '&amp', 'x&',
]

for doc in FIXED:
    for c in (True, False):
        add(doc, c=c, s=False, n=False, e=True, split=False)
        add(doc, c=c, s=True, n=True, e=False, split=False)

# byte-at-a-time feeding
for doc in FIXED[:20]:
    add(list(doc), c=random.random() < 0.5, e=True)

for _ in range(2600):
    add(rdoc())


def lit(s, indent='    '):
    pieces, cur = [], ''
    for ch in s:
        if 32 <= ord(ch) < 127:
            cur += ch.replace("'", "''")
        else:
            if cur:
                pieces.append("'%s'" % cur)
                cur = ''
            pieces.append(''.join('#%d' % b for b in ch.encode('utf-8')))
        if len(cur) >= 200:
            pieces.append("'%s'" % cur)
            cur = ''
    if cur or not pieces:
        pieces.append("'%s'" % cur)
    lines, line = [], ''
    for p in pieces:
        if len(line) + len(p) > 200 and line:
            lines.append(line)
            line = ''
        line += p
    lines.append(line)
    return (" +\n" + indent).join(lines)


n = len(CASES)
w = sys.stdout.write
w('{ htmlparser_goldens.inc - generated by src/htmlparser_goldens.py\n'
  '  from CPython %d.%d.%d. Do not edit by hand.\n'
  '  HtmlCases[i] is a parser run (see the generator) and\n'
  '  HtmlExpected[i] its CPython event stream. }\n\n' % sys.version_info[:3])
w('const\n  HtmlCaseCount = %d;\n' % n)
w('  HtmlCases: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(c) for c, _ in CASES))
w('\n  );\n')
w('  HtmlExpected: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(e) for _, e in CASES))
w('\n  );\n')
