"""Generate units/fpc/XmlRpc/xmlrpc_goldens.inc from real CPython 3.12.

    LIB=<Lib of the 3.12 branch> python3.12 src/xmlrpc_goldens.py CERTDIR

CERTDIR is Lib/test/certdata of CPython. netscript.py explains the steps
of a script. A value in a step is written much as in Python: N T F for
None, True and False; numbers; '..' or ".." without escapes; b'..' bytes,
B'..' Binary, D'..' DateTime, E'..' Decimal, O'19980717T14:08:55'
datetime; [..], (..) and {..}; a tuple of one is (x), without comma."""

import datetime
import decimal
import importlib
import os
import random
import re
import ssl
import sys
from xml.parsers import expat

import netscript

netscript.module('xmlrpc')
client = importlib.import_module('xmlrpc.client')


def value(s):
    toks = re.findall(r"""[bBDEO]?'[^']*'|"[^"]*"|[][(){},:]|[^][(){},:\s]+""", s)
    toks.append('')

    def one():
        t = toks.pop(0)
        if t in '[(':
            r = []
            while toks[0] not in '])':
                r.append(one())
                if toks[0] == ',':
                    toks.pop(0)
            toks.pop(0)
            return r if t == '[' else tuple(r)
        if t == '{':
            r = {}
            while toks[0] != '}':
                k = one()
                assert toks.pop(0) == ':'
                r[k] = one()
                if toks[0] == ',':
                    toks.pop(0)
            toks.pop(0)
            return r
        if t in ('N', 'T', 'F'):
            return {'N': None, 'T': True, 'F': False}[t]
        if t[0] in '\'"':
            return t[1:-1]
        if t[1:2] == "'":
            x = t[2:-1]
            raw = x.encode('utf-8', 'surrogateescape')
            if t[0] == 'O':
                return datetime.datetime.strptime(x, '%Y%m%dT%H:%M:%S')
            return {'b': lambda: raw, 'B': lambda: client.Binary(raw),
                    'D': lambda: client.DateTime(x),
                    'E': lambda: decimal.Decimal(x)}[t[0]]()
        return int(t) if re.fullmatch(r'-?\d+', t) else float(t)
    r = one()
    assert toks == [''], s
    return r


class Point:
    """an object; test_XmlRpc.pas has the same classes"""
    def __init__(self, x, name, next=None):
        self.x = x
        self.y = x / 4
        self.name = name
        self.ok = x > 0
        self.big = x << 40
        self.when = datetime.datetime(2001, 2, 3, 4, 5, 6)
        self.next = next


class Empty:
    pass


class Bag:
    """an object with any attributes"""
    def __init__(self, d):
        self.__dict__ = d


class Own:
    """an object that writes itself"""
    def encode(self, out):
        out.write('<value><own/></value>\n')


client.WRAPPERS += (Own,)


def dump_int(self, value, write):
    write('<value><i8>%d</i8></value>\n' % value)


def dump_decimal(self, value, write):
    write('<value><bigdecimal>%s</bigdecimal></value>\n' % value)


def end_upper(self, data):
    self.append(data.upper())
    self._value = 0


class Runner(netscript.Runner):
    proxy = transport = um = results = None

    def close(self):
        if self.proxy:
            self.proxy('close')()
        self.proxy = self.transport = None

    def run(self, line):
        r = super().run(line)
        r = re.sub(r' at 0x[0-9a-fA-F]+>', '>', r)
        if self.server:
            r = r.replace(':%d' % self.server.port, ':<port>')
        return r

    def error(self, e):
        if isinstance(e, ConnectionRefusedError):
            return type(e).__name__     # the rest is of the system
        r = super().error(e)
        if isinstance(e, client.ProtocolError):
            r += ' %s %s' % (e.errcode, sorted(e.headers.items()))
        if isinstance(e, client.Fault):
            r += ' %r %r' % (e.faultCode, e.faultString)
        return r

    # ---- the events of the XML parser

    def do_events(self, cut, doc):
        """cut: the size of the pieces, 0 for one, t for a str"""
        out = []

        def add(kind, text):
            if kind == 'D' and out and out[-1][0] == 'D':
                out[-1] = 'D', out[-1][1] + text
            else:
                out.append((kind, text))
        p = expat.ParserCreate(None, None)
        p.StartElementHandler = lambda n, a: add('S', n)
        p.EndElementHandler = lambda n: add('E', n)
        p.CharacterDataHandler = lambda t: add('D', t)
        d = doc if cut == 't' else doc.encode('utf-8', 'surrogateescape')
        try:
            if cut in ('t', '0'):
                p.Parse(d, False)
            else:
                for i in range(0, len(d), int(cut)):
                    p.Parse(d[i:i + int(cut)], False)
            p.Parse(b'', True)
        except expat.ExpatError as e:
            out.append(('!', '%s (%d, %d, %d)' % (e, e.code, e.lineno,
                                                  e.offset)))
        return ' '.join(k + repr(t) for k, t in out)

    # ---- values

    def do_value(self, spec):
        v = value(spec)
        print(repr(v))
        print(v)
        print(type(v))
        return bool(v)

    def do_int(self, text=''):
        return int(text)

    def do_equal(self, spec):
        """a table of a == b"""
        v = value(spec)
        return '\n'.join(''.join('01'[a == b] for b in v) for a in v)

    def do_order(self, a, b):
        a, b = value(a), value(b)
        res = []
        for op in ('<', '<=', '>', '>='):
            try:
                res.append(str(eval('a %s b' % op)))
            except TypeError as e:
                res.append(str(e))
        return '\n'.join(res)

    def do_tuple(self, spec):
        return tuple(value(spec).timetuple())[:6]

    def do_seconds(self, spec):
        """a DateTime of a time; only the seconds do not depend on the
        time zone"""
        return client.DateTime(value(spec)).value[14:]

    def do_datetime(self, spec):
        return client.DateTime(value(spec)).value

    # ---- dumps and loads

    def do_object(self, which, spec=''):
        p = None
        if which == 'point':
            p = Point(5, '<a>', Point(-3, ''))
            p.big = p.next.big = 7
        elif which == 'big':
            p = Point(5, 'a')
        elif which == 'cycle':
            p = Point(0, 'a')
            p.next = [p]
            p.next = Point(0, 'b', p)
        elif which == 'empty':
            p = Empty()
        elif which == 'own':
            p = Own()
        elif which == 'bag':
            p = Bag(value(spec))
        s = client.dumps(([p, p],), allow_none=True)
        return s + repr(client.loads(s.replace('own', 'nil'))[0])

    def do_cycle(self, kind, spec=''):
        """the last item of the value becomes the value itself"""
        v = value(spec)
        if kind == 'list':
            v[-1] = v
        elif kind == 'dict':
            v[list(v)[-1]] = v
        elif kind == 'inner':
            v[-1] = (1, {'v': v})
        print(repr(v))
        print(v == v, v == value(spec))
        return client.dumps((v,))

    def do_extended(self, spec):
        """with more types in the dispatch tables"""
        out, inp = client.Marshaller.dispatch, client.Unmarshaller.dispatch
        client.Marshaller.dispatch = {**out, int: dump_int,
                                      decimal.Decimal: dump_decimal}
        client.Unmarshaller.dispatch = {**inp, 'upper': end_upper}
        try:
            s = client.dumps(tuple(value(spec)))
            print(s)
            s = s.replace('string>', 'upper>')
            return self.result(client.loads(s))
        finally:
            client.Marshaller.dispatch = out
            client.Unmarshaller.dispatch = inp

    def do_escape(self, text=''):
        return client.escape(text)

    def do_dumps(self, spec, method='', response='', encoding='', none=''):
        return client.dumps(tuple(value(spec)), method or None,
                            response == '1' or None, encoding or None,
                            none == '1')

    def do_fault(self, code, text, method='', encoding='', none=''):
        return client.dumps(client.Fault(value(code), value(text)),
                            method or None, None, encoding or None,
                            none == '1')

    def result(self, r):
        params, method = r
        return '%r %r' % (list(params), method)

    def do_loads(self, opts, doc=''):
        """opts: d use_datetime, b use_builtin_types, y the document is
        bytes"""
        if 'y' in opts:
            doc = doc.encode('utf-8', 'surrogateescape')
        return self.result(client.loads(doc, 'd' in opts, 'b' in opts))

    def do_param(self, opts, xml=''):
        """a document with one parameter"""
        return self.do_loads(opts, '<params><param>' + xml +
                             '</param></params>')

    def do_again(self, opts, spec, encoding=''):
        """loads(dumps())"""
        s = client.dumps(tuple(value(spec)), 'm', None, encoding or None, True)
        if encoding:
            s = s.encode(encoding, 'xmlcharrefreplace')
        return self.result(client.loads(s, 'd' in opts, 'b' in opts))

    def do_unmarshal(self, opts='', *events):
        """without a parser: <tag >tag, other text is data"""
        u = client.Unmarshaller('d' in opts, 'b' in opts)
        u.xml(None, None)
        for e in events:
            if e[:1] == '<':
                u.start(e[1:], {})
            elif e[:1] == '>':
                u.end(e[1:])
            else:
                u.data(e)
        return '%r %r' % (list(u.close()), u.getmethodname())

    # ---- gzip

    def do_gunzip(self, data='', limit=None):
        data = data.encode('utf-8', 'surrogateescape')
        return client.gzip_decode(data, *([int(limit)] if limit else []))

    def do_zip(self, count, text, limit=None):
        """there and back"""
        data = text.encode() * int(count)
        z = client.gzip_encode(data)
        back = client.gzip_decode(z, *([int(limit)] if limit else []))
        return '%s %s' % (z[:4] + z[8:10], back == data)

    def do_encode(self, encoding, text=''):
        return text.encode(encoding, 'xmlcharrefreplace')

    # ---- a client

    def do_proxy(self, uri='', opts='', encoding='', headers=''):
        """opts: n allow_none, d use_datetime, b use_builtin_types,
        v verbose, s a context that trusts the server, z no gzip,
        t a transport of one's own, <number> encode_threshold"""
        self.close()
        ctx = None
        if 's' in opts:
            ctx = ssl.create_default_context(
                cafile=netscript.cert_files(self.certdir)[1])
        headers = [tuple(h.split('=')) for h in headers.split(',') if h]
        self.transport = None
        if 't' in opts:
            self.transport = client.Transport('d' in opts, 'b' in opts,
                                              headers=headers)
            self.transport.user_agent = 'own/1'
            self.transport.accept_gzip_encoding = 'z' not in opts
            n = re.search(r'\d+', opts)
            if n:
                self.transport.encode_threshold = int(n[0])
        port = self.server.port if self.server else 0
        self.proxy = client.ServerProxy(
            uri.replace('%P', str(port)), self.transport, encoding or None,
            'v' in opts, 'n' in opts, 'd' in opts, headers=headers,
            use_builtin_types='b' in opts, context=ctx)
        return repr(self.proxy)

    def do_call(self, name, spec='[]'):
        """name: a.b is proxy.a.b"""
        m = self.proxy
        for part in name.split('.'):
            m = getattr(m, part)
        return self.answer(m(*value(spec)))

    def answer(self, r):
        """a tuple is a list in Pascal"""
        return repr(list(r) if isinstance(r, tuple) else r)

    def do_closeproxy(self):
        self.proxy('close')()

    def do_multi(self, *calls):
        """name, parameters, name, ..."""
        m = client.MultiCall(self.proxy)
        for name, spec in zip(calls[::2], calls[1::2]):
            getattr(m, name)(*value(spec))
        self.results = m()

    def do_result(self, i):
        return self.answer(self.results[int(i)])


def response(body, *headers, status='200 OK', length=True):
    """an operation of the server that sends an answer"""
    body = body.replace('\n', '\\n')
    n = len(netscript.unescape(body))
    head = ['HTTP/1.1 ' + status, *headers]
    if length:
        head.append('Content-Length: %d' % n)
    return ' send ' + '\\r\\n'.join(head + ['', '']) + body


def answer(spec, *headers):
    return response(client.dumps((value(spec),), methodresponse=True,
                                 allow_none=True), *headers)


def request():
    return ' until </methodCall>\\n'


CALL = "<?xml version='1.0'?>\\n<methodCall>\\n<methodName>m</methodName>\\n"

VALUES = r'''
= Values
value|N
value|T
value|F
value|0
value|-12345678901234567890
value|0.0
value|1.5
value|-1e100
value|1e16
value|1e-5
value|inf
value|nan
value|''
value|'text'
value|"it's"
value|'\n\t\x07\xe2\x82\xac'
value|b''
value|b'\x00\xffab"'
value|B'abc\xe9'
value|B''
value|D'19980717T14:08:55'
value|D''
value|E'1.50'
value|E'0'
value|E'-0.00'
value|E'1E+10'
value|E'NaN'
value|O'19980717T14:08:55'
value|O'19980717T14:08:00'
value|O'00010101T00:00:00'
value|[]
value|[1, 'a', [N, T], {'x': B'1', 'y': D'2'}]
value|{}
value|{'a': 1, "b'": [E'1'], 'a': 2}
int|12
int|-0
int|007
int| \t+5\n
int|\xc2\xa05\xe3\x80\x80
int|\x1c5\x1f
int|1_000
int|1__0
int|_1
int|1_
int|+_1
int|
int|-
int|- 5
int|--5
int|1.0
int|0x10
int|1 2
int|a\xe2\x82\xac'
int|\xd9\xa1\xd9\xa2
int|-\xef\xbc\x90\xef\xbc\x97_\xe0\xa5\xa9
int|\xf0\x9d\x9f\x98\xf0\x9d\x9f\xa9
int|\xe3\x80\x801\xc2\x85
int|\xc2\xb2
int|\xe2\x85\xa7
int|1\xe3\x80\x801
int|_\xd9\xa1
value|()
value|(1)
value|(1, 'a', (), [(N)], {'k': (T, F)})
value|{1: 2, 'a': 3, N: 4, 1.0: 5, T: 6, 'a': 7}
value|{(1, 'x'): [], b'y': {}, E'1.5': 1, 1.5: 2, O'19980717T14:08:55': 3}
value|{nan: 1, nan: 2, '': 3, 0: 4, F: 5, -0.0: 6, '0': 7}
value|{'': 1, N: 2, '': 3}
value|{[]: 1}
value|{{}: 1}
value|{D'1': 1}
value|{B'1': 1}
value|{1: 1, ('a', (1, [])): 1}
datetime|'x y'
datetime|(1998, 7, 17, 14, 8, 55)
datetime|(1998, 7, 17, 14, 8, 55, 4, 198, 1)
datetime|(1, 2, 3, 4.75, -5, T)
datetime|(1, 2, 3)
datetime|(1, 2, 3, 4, 5, 'x')
datetime|(12345, 200, -3000, 4, 5, N)
datetime|O'19980717T14:08:55'
= Comparisons
equal|[(), [], (1), [1], (1.0), (1, 2), ([1]), ([T]), {1: 1}, {T: 1.0}, {'1': 1}, {1: 1, 'a': 2}, {'a': 2, 1.0: 1}, {(1, 2): 3}, {(T, 2.0): 3}, {N: 1}, {'': 1}]
equal|[N, F, T, 0, 1, 2, 0.0, 1.0, -0.0, 1.5, nan, inf, E'0', E'1.0', E'1.5', E'NaN', '', '1', b'', b'1', B'', B'1', [], [1], {}, {'a': 1}]
equal|['20000101T00:00:00', D'20000101T00:00:00', O'20000101T00:00:00', D'20000101T00:00:01', O'20000101T00:00:01', '20000101T00:00:01', b'20000101T00:00:00', N, 1]
equal|[9007199254740993, 9007199254740992.0, 9007199254740992, E'9007199254740993', 1e100, 10000000000000000159028911097599180468360808563945281389781327557747838772170381060813469985856815104, 0.1, E'0.1']
equal|[{'a': 1, 'b': [T]}, {'b': [1.0], 'a': T}, {'a': 1}, {'a': 1, 'c': [T]}, [1, 'x', b'y'], [1.0, 'x', B'y'], [1, 'x']]
order|D'2'|D'1'
order|D'1'|D'1'
order|D'20000101T00:00:00'|O'20000101T00:00:01'
order|D'20000101T00:00:00'|'2'
order|D'1'|1
order|D'1'|N
order|D'1'|1.5
order|D'1'|B'1'
order|D'1'|[]
tuple|D'19980717T14:08:55'
tuple|D'20000229T23:59:59'
tuple|D'20010229T23:59:59'
tuple|D'1998-07-17'
tuple|D''
seconds|1
seconds|1000000000
seconds|1000000000.75
seconds|1720000000.25
= escape
escape|
escape|plain
escape|<a href="x">&amp;</a> 'q'
escape|&<>&<>\xe2\x82\xac\n
= dumps
dumps|[]
dumps|[]|m
dumps|[]|a.b/c:d
dumps|[1]||1
dumps|[1]|m|1
dumps|[]||1
dumps|[1, 2]||1
dumps|[0, -1, 2147483647, -2147483648, T, F]
dumps|[2147483648]
dumps|[-2147483649]
dumps|[123456789012345678901234567890]
dumps|[0.0, -0.0, 1.5, 1e16, 1e-7, 123456789.125, inf, -inf, nan]
dumps|['', 'text', '<&>"', ' \xe2\x82\xac\r\n ']
dumps|[b'', b'a', b'abc', B'\x00\xff', B'']
dumps|[b'0123456789012345678901234567890123456789012345678901234567890123456789']
dumps|[b'012345678901234567890123456789012345678901234567890123456']
dumps|[[], [1, [2, []]], {}, {'a': 1, '<b>': {'c': []}}]
dumps|[D'19980717T14:08:55', O'19980717T14:08:55', D'<x>', O'00010203T04:05:06']
dumps|[N]
dumps|[[1, {'a': N}]]
dumps|[N, [N]]|m|0||1
dumps|[E'1.5']
dumps|[1]|m||utf-8
dumps|[1]|m||UTF-8
dumps|['\xc3\xa9']|m||iso-8859-1
dumps|['\xc3\xa9']||1|ascii
dumps|[(), (1, (2, [])), {'a': ('b')}]
dumps|[{1: 2}]
dumps|[{'a': N, 1: 2}]
dumps|[{'a': 1, 1: N}]
dumps|[{'a': 1, N: 2}]|m|||1
object|point
object|big
object|cycle
object|empty
object|own
object|none
object|bag|{}
object|bag|{'a': 1, 'b': [T, (1)]}
object|bag|{'a': E'1'}
cycle|list|[1, 2]
cycle|dict|{'a': 1, 'b': 2}
cycle|dict|{'a': 1, 2: 3}
cycle|inner|['a', 2]
cycle|inner|[N, 2]
extended|[1, 12345678901234567890, 'text', '', E'1.50', [2, ('b')], {'k': 3}]
fault|1|'text'
fault|1|'text'|m
fault|-32700|'<&>'||iso-8859-1
fault|N|N
fault|N|N|||1
fault|'c'|[1, 2]
= loads(dumps)
again||[1, -5, T, F, 1.5, 'a', '', ' x ', N]
again||[b'bytes', B'\x00\x01\xff', b'', D'19980717T14:08:55', O'19980717T14:08:55']
again|d|[b'bytes', B'', D'19980717T14:08:55', O'19980717T14:08:55']
again|b|[b'bytes', B'', D'19980717T14:08:55', O'19980717T14:08:55']
again||[[], {}, [[[]]], [{'a': {'b': {'c': [1]}}}], {'': '', '<&>': "'"}]
again||[inf, -inf, nan, 1e300, 5e-324]
again||['\x01']
again||['a\r\nb\rc']
again||['\xc3\xa9\xe2\x82\xac']|iso-8859-1
again||['\xc3\xa9\xe2\x82\xac']|ascii
again||['\xc3\xa9\xe2\x82\xac', {'\xc3\xa9': 1}]|utf-16
again||['\xc3\xa9\xe2\x82\xac']|cp1252
again||['\xc3\xa9\xe2\x82\xac']|iso-8859-15
again||['0123456789 0123456789 0123456789 0123456789 0123456789 0123456789']
again|b|[b'0123456789 0123456789 0123456789 0123456789 0123456789 0123456789']
'''

LOADS = [
    # numbers
    '<value><int>5</int></value>', '<value><i4>-5</i4></value>',
    '<value><i1>500</i1></value>', '<value><i2>1</i2></value>',
    '<value><i8>123456789012</i8></value>',
    '<value><biginteger>123456789012345678901234567890</biginteger></value>',
    '<value><int> 7 </int></value>', '<value><int>+1_0</int></value>',
    '<value><int></int></value>', '<value><int/></value>',
    '<value><int>x</int></value>', '<value><int>1.5</int></value>',
    '<value><boolean>1</boolean></value>',
    '<value><boolean>0</boolean></value>',
    '<value><boolean>true</boolean></value>',
    '<value><boolean> 1</boolean></value>', '<value><boolean/></value>',
    '<value><double>1.5</double></value>',
    '<value><double> -1e3 </double></value>',
    '<value><float>.5</float></value>', '<value><double>nan</double></value>',
    '<value><double>-Infinity</double></value>',
    '<value><double>x</double></value>', '<value><double></double></value>',
    '<value><double>1_0.5</double></value>',
    '<value><double>0x1</double></value>',
    '<value><bigdecimal>1.50</bigdecimal></value>',
    '<value><bigdecimal>1e5</bigdecimal></value>',
    '<value><bigdecimal> 2 </bigdecimal></value>',
    '<value><bigdecimal>x</bigdecimal></value>',
    # text
    '<value>text</value>', '<value></value>', '<value/>', '<value> </value>',
    '<value><string>text</string></value>', '<value><string/></value>',
    '<value> <string> x </string> </value>', '<value>x<int>5</int>y</value>',
    '<value><string>&lt;&amp;&#233;&#x20AC;</string></value>',
    '<value><![CDATA[<x>&amp;]]></value>', '<value>a<!-- c -->b</value>',
    '<value><name>n</name></value>',
    # none
    '<value><nil/></value>', '<value><nil>x</nil></value>',
    '<value><ex:nil/></value>', '<value><ex:i8>5</ex:i8></value>',
    '<value><a:b:string>5</a:b:string></value>',
    '<value><ex:value/></value>',
    # tags out of place
    '<value><foo/></value>', '<value><foo>x</foo></value>',
    '<value><x:foo/></value>', '<foo/>', '<foo>x</foo>',
    '<value><value>x</value></value>', '<int>5</int>', 'text',
    '<value><int><int>5</int></int></value>', '<value>a</value><value/>',
    '<value><param/></value>', '<value><params/></value>',
    '<value><Int>5</Int></value>',
    # arrays
    '<value><array><data/></array></value>', '<value><array/></value>',
    '<value><array><data><value>1</value><value><int>2</int></value></data>'
    '</array></value>', '<value><array><value>1</value></array></value>',
    '<value><array><data>x</data></array></value>',
    '<value><array><data><value><array><data><value/></data></array></value>'
    '</data></array></value>',
    # structures
    '<value><struct/></value>',
    '<value><struct><member><name>a</name><value>1</value></member></struct>'
    '</value>',
    '<value><struct><member><name>a</name><value>1</value></member>'
    '<member><name>a</name><value>2</value></member></struct></value>',
    '<value><struct><member><value>1</value><name>a</name></member></struct>'
    '</value>', '<value><struct><member><name>a</name></member></struct>'
    '</value>', '<value><struct><member><name/><value/></member></struct>'
    '</value>',
    '<value><struct><member><name>a<b/></name><value/></member></struct>'
    '</value>',
    '<value><struct><member><value><array/></value><value/></member></struct>'
    '</value>',
    '<value><struct><member><value><struct/></value><value/></member>'
    '</struct></value>',
    '<value><struct><value><base64/></value><value/></struct></value>',
    '<value><struct><name>a</name><value>1</value><name>b</name>'
    '</struct></value>',
    '<value><struct><int>1</int><int>2</int><nil/><nil/></struct></value>',
    '<value><struct><int>1</int><int>2</int><double>1</double><nil/>'
    '<boolean>1</boolean><int>3</int></struct></value>',
    '<value><struct><dateTime.iso8601>19980717T14:08:55</dateTime.iso8601>'
    '<nil/></struct></value>',
    '<value><struct><base64>YQ==</base64><nil/><name>a</name><nil/></struct>'
    '</value>',
    '<value><struct><bigdecimal>1.0</bigdecimal><nil/><int>1</int><int>2'
    '</int></struct></value>',
    '<value><int>\u0661\uff12</int></value>',
    '<value><double>\u0661.\u0662</double></value>',
    '<value><bigdecimal>\u0661.\u0662</bigdecimal></value>',
    # base64
    '<value><base64>YWJj</base64></value>', '<value><base64/></value>',
    '<value><base64>\nYWJj\nZGVm\n</base64></value>',
    '<value><base64>YWJjZA==</base64></value>',
    '<value><base64>YWJjZA</base64></value>',
    '<value><base64>Y</base64></value>',
    '<value><base64>YW*Jj</base64></value>',
    '<value><base64>YWI=YWI=</base64></value>',
    '<value><base64>YW\u00e9Jj</base64></value>',
    '<value><base64>YW\u00e9\u20acJj</base64></value>',
    # dates
    '<value><dateTime.iso8601>19980717T14:08:55</dateTime.iso8601></value>',
    '<value><dateTime.iso8601> x </dateTime.iso8601></value>',
    '<value><dateTime.iso8601/></value>',
    '<value><dateTime.iso8601>19980717T14:08</dateTime.iso8601></value>',
    '<value><dateTime.iso8601>19980717T14:08:55Z</dateTime.iso8601></value>',
    '<value><dateTime.iso8601>19981317T14:08:55</dateTime.iso8601></value>',
    '<value><dateTime.iso8601>19980230T14:08:55</dateTime.iso8601></value>',
]

DOCS = [
    ('', ''), ('', ' '), ('', 'x'), ('', '<params/>'), ('', '<fault/>'),
    ('', '<params>'), ('', '<params></param>'), ('', '<params/><params/>'),
    ('', '<x/>'), ('', '<value/>'), ('', '<methodName>m</methodName>'),
    ('', '<methodName/>'),
    ('', '<methodCall><methodName>m</methodName></methodCall>'),
    ('', '<methodCall><methodName> m </methodName><params/></methodCall>'),
    ('', '<methodCall><params/><methodName>m</methodName></methodCall>'),
    ('', '<methodCall><methodName>a</methodName><methodName>b</methodName>'
         '</methodCall>'),
    ('', "<?xml version='1.0' encoding='iso-8859-1'?><params><param><value>"
         "\\xc3\\xa9</value></param></params>"),
    ('y', "<?xml version='1.0' encoding='iso-8859-1'?><params><param><value>"
          "\\xe9</value></param></params>"),
    ('y', "<params><param><value>\\xe9</value></param></params>"),
    ('y', "\\xef\\xbb\\xbf<params><param><value>\\xc3\\xa9</value></param>"
          "</params>"),
    ('y', "<?xml version='1.0' encoding='nope'?><params/>"),
    ('y', "<?xml version='1.0' encoding='cp1252'?><params><param><value>"
          "\\x80</value></param></params>"),
    ('', '<!DOCTYPE params [<!ENTITY e "ent">]><params><param><value>&e;'
         '</value></param></params>'),
    ('', '<params><param><value>&nope;</value></param></params>'),
    ('', '<array><value/></array>'), ('', '<array/>'), ('', '<struct/>'),
    ('', '<a><params/><fault/></a>'), ('', '<a><fault/><params/></a>'),
]

FAULTS = [
    "{'faultCode': 1, 'faultString': 'x'}",
    "{'faultString': 'x', 'faultCode': 'c'}",
    "{'faultCode': 1.5, 'faultString': [1, 'a', N]}",
    "{'faultCode': 1}", "{'faultString': 'x'}", "{}", "[]", "5", "'x'",
    "N", "D'x'", "B'x'",
    "{'faultCode': 1, 'faultString': 'x', 'other': 2}",
]

# with the events of a parser, for a key that is not a string
FAULT_KEYS = ['1|>int|2|>int',
              '<n|faultCode|>name|<i|1|>int|<i|1|>int|<i|2|>int',
              '<n|faultCode|>name|<i|1|>int|<n|faultString|>name|>nil|>nil|'
              '>nil']


def random_value(rnd, depth):
    k = rnd.randrange(20 if depth else 14)
    if k > 13:
        n = rnd.randrange(4)
        if k > 17:
            return '{%s}' % ', '.join(
                '%s: %s' % (random_key(rnd), random_value(rnd, depth - 1))
                for i in range(n))
        return '[('[k % 2] + ', '.join(random_value(rnd, depth - 1)
                                       for i in range(n)) + '])'[k % 2]
    return rnd.choice([
        'N', 'T', 'F', '0', '1', '-7', '2147483647', '2147483648', '0.0',
        '1.0', '1e100', "''", "'a<b'", "'k'", "b''", "b'k'", "B'k'", "D'k'",
        "E'1'", "O'20000101T00:00:00'"])


def random_key(rnd):
    while True:
        s = random_value(rnd, rnd.randrange(2)) if rnd.random() < 0.2 else \
            rnd.choice(["'a'", "'b'", "''", "'<'"])
        if not re.search(r'[\[{BD]', s):
            return s


def random_events(rnd):
    """events for the Unmarshaller, most of them in a sensible order"""
    r = []

    def one(depth):
        t = rnd.choice(['int', 'string', 'name', 'nil', 'boolean', 'double',
                        'base64', 'dateTime.iso8601', 'array', 'struct',
                        'array', 'struct', 'x:i4', 'foo', 'value'])
        if rnd.random() < 0.3:
            r.append('<value')
        r.append('<' + t)
        if t in ('array', 'struct') and depth:
            for i in range(rnd.randrange(3) * 2):
                one(depth - 1)
        elif rnd.random() < 0.95:
            r.append(rnd.choice(['1', '1', '0', '1', '12', 'YQ==']))
        r.append('>' + t)
        if rnd.random() < 0.3:
            r.append('>value')
    one(3)
    if rnd.random() < 0.2:
        r.pop(rnd.randrange(len(r)))
    r.append('>params')
    return '|'.join(r)


def events_docs(count):
    """documents for the parser, first good ones and then damaged ones"""
    rnd = random.Random(20)
    base = [
        b"<?xml version='1.0'?><a><b>x&amp;y</b><c/>z</a>",
        b"<?xml version='1.0' encoding='utf-8' standalone='yes'?>\n<!-- c -->"
        b"<?pi x?>\n<a x='1' y=\"2&lt;\">t<![CDATA[<x>]]]]>&#65;&#x263a;\r\nq"
        b"\r</a>\n<!--e-->",
        b"<!DOCTYPE a [<!ENTITY e 'one &#38;two; <b>x</b>'><!ENTITY two 'T'>"
        b"<!ELEMENT a (#PCDATA|b)*><!ATTLIST a x CDATA #IMPLIED y (p|q) 'p'>"
        b"]><a>&e;&two;</a>",
        b"<!DOCTYPE a SYSTEM 'x.dtd' [<!ENTITY % p 'z'>%p;<!NOTATION n PUBLIC"
        b" 'pub' 'sys'><!ENTITY u SYSTEM 'f' NDATA n>"
        b"<!ELEMENT b ((c,d)|(e|f)+)>]><a t='&nope;'>&nope;</a>",
        b"<!DOCTYPE a PUBLIC \"-//X//Y\" 'x.dtd'>"
        b"<a>\xc3\xa9\xe2\x82\xac\xf0\x9f\x98\x80</a>",
        b"<!DOCTYPE a [<!ENTITY x '&y;'><!ENTITY y '&x;'><!ENTITY z '<q>'>]>"
        b"<a><b c='&y;'/>&z;</q></a>",
        b"\xef\xbb\xbf<?xml version='1.0' encoding='utf-8'?><a>\xc3\xa9</a>",
        b"<?xml version='1.0' encoding='iso-8859-1'?>"
        b"<\xe9l \xe9='\xe8'>\xe9</\xe9l>",
        b"<?xml version='1.0' encoding='us-ascii'?><a>\xe9</a>",
        b"<?xml version='1.0' encoding='cp1252'?><a>\x80\x81</a>",
        b"<?xml version='1.0' encoding='koi8-r'?><a>\xc1\xc2</a>",
        "<?xml version='1.0' encoding='utf-16'?><a>\u00e9\U0001f600b</a>"
        .encode('utf-16'),
        "<?xml version='1.0'?><a>\u00e9\U0001f600b</a>".encode('utf-16-be'),
        "<a>\u00e9\U0001f600b\n]]</a>".encode('utf-16-le'),
        b"<!DOCTYPE a [<!ENTITY a 'aaaaaaaaaa'><!ENTITY b '&a;&a;&a;'>"
        b"<!ENTITY c '&b;&b;&b;'>]><a>&c;</a>",
        b"<!DOCTYPE a [<!ENTITY x SYSTEM 'f'>]><a>&x;</a>",
        b"<!DOCTYPE a [<!ENTITY x SYSTEM 'f'>]><a b='&x;'/>",
        b"<!DOCTYPE a [<![INCLUDE[]]>]><a/>",
        b"<a b='<'/>", b"<a b='1' b='2'/>", b"<a></b>", b"<a/><b/>",
        b"<a>&#0;</a>", b"<a>&#xD800;</a>", b"<a>]]></a>", b"<a", b"<!",
        b"<a><!-- -- --></a>", b"<?xml?><a/>", b" <?xml version='1.0'?><a/>",
        b"<a:b xmlns:a='u'><a:c/></a:b>", b"\xff", b"\xfe\xff", b"\xef\xbb",
    ]
    toks = [
        b"<", b">", b"&", b";", b"]]>", b"]", b"<a>", b"</a>", b"<b/>", b"'",
        b'"', b"=", b" ", b"\n", b"\r", b"\t", b"<!--", b"-->", b"--", b"<?",
        b"?>", b"<![CDATA[", b"&#99999999;", b"&#x1F600;", b"&lt;", b"&foo;",
        b"\x00", b"\x01", b"\xff", b"\xc3", b"\x80", b"\xe2\x82",
        b"\xef\xbf\xbe", b"%", b"#", b"(", b")", b",", b"*", b"+", b"?",
        b"<!DOCTYPE a [", b"]>", b"<!ENTITY ", b"SYSTEM", b" x='1'", b":",
        b"-", b".", b"1", b"<!", b"[", b"/", b"$", b"\xc3\x97",
        b"\xe0\xa4\x95", b"\xcc\x81", b"NDATA", b"#PCDATA", b"%p;", b"!"]
    for d in base:
        yield 0, d
        yield 1, d
    n = 0
    while n < count:
        d = rnd.choice(base)
        # the first line of a document stays: its version is checked more
        # strictly by a later expat than that of CPython 3.12.3
        i = d.find(b'?>') + 2 if d[:5] == b'<?xml' else 0
        for _ in range(rnd.choice([1, 1, 1, 2, 3])):
            k = rnd.randrange(4)
            p = rnd.randrange(i, len(d) + 1)
            if k == 0:
                d = d[:p]
            elif k == 1:
                d = d[:p] + rnd.choice(toks) + d[p:]
            elif k == 2:
                d = d[:p] + d[p + rnd.randrange(1, 6):]
            else:
                d = d[:p] + rnd.choice(toks) + d[p + 1:]
        yield rnd.choice([0, 0, 1, 3, 7, 50]), d
        n += 1


def raw(b):
    """bytes as the argument of a step"""
    return ''.join(chr(c) if 32 < c < 127 and c not in b'\\|'
                   else '\\x%02x' % c for c in b)


def text(s):
    return raw(s.encode()).replace('\\x20', ' ').replace('\\x0a', '\\n')


def z(data, **kw):
    """a gzip file"""
    import gzip
    return gzip.compress(data, 6, mtime=1)


HELLO = z(b'hello world, hello world')
GUNZIP = [
    HELLO, HELLO + z(b' and more'), HELLO + b'\0' * 5 + z(b'x'),
    HELLO + b'\0\0', HELLO + b'junk', b'', b'\x1f', b'\x1f\x8b', b'ab', b'a',
    HELLO[:5], HELLO[:12], HELLO[:-9], HELLO[:-8], HELLO[:-1],
    HELLO[:-8] + b'\1\2\3\4' + HELLO[-4:], HELLO[:-4] + b'\1\2\3\4',
    b'\x1f\x8b\x07' + HELLO[3:], HELLO[:10] + b'\xff' * 20,
    HELLO[:10] + b'\x07\0\0\0', z(b''),
    # with an extra field, a name, a comment and a checksum of the header
    HELLO[:3] + b'\x1e' + HELLO[4:10] + b'\2\0xxname\0comment\0cc' +
    HELLO[10:],
    HELLO[:3] + b'\x08' + HELLO[4:10] + b'name',
    HELLO[:3] + b'\x04' + HELLO[4:10] + b'\x20\0x',
]

CLIENT = r'''
= A proxy without a server
proxy|http://example.com
proxy|http://example.com/
proxy|http://example.com/path/x?q=1#f
proxy|http://user:pw@example.com:81/RPC
proxy|https://example.com
proxy|HTTP://EXAMPLE.com
proxy|ftp://example.com
proxy|example.com
proxy|
proxy|//example.com/x
proxy|http://example.com
call|f|[N]
call|f|[123456789012]
end
'''


def client_script():
    s = [CLIENT.strip('\n')]

    def script(title, server, *steps):
        s.append('= ' + title)
        s.append('server' if server[0] != 'tls' else 'tlsserver')
        s.extend(server[server[0] == 'tls':])
        s.extend(steps)
        s.append('end')
    req = request()
    uri = 'proxy|http://127.0.0.1:%P'
    script('A call', [req, answer("5")], uri, 'call|f')
    script('Calls on one connection', [
        req, answer("'one'"), req, answer("[1, {'a': N}]"), req,
        answer("N")], uri + '/RPC|n', "call|a|[1, 'x']",
        "call|a.b.c|[[1, 2], {'k': b'v'}]", "call|system.listMethods|[N]")
    script('The server closes in between', [
        req, answer('1', 'Connection: close'), ' accept', req, answer('2'),
        ' accept', req, answer('3')],
        uri, 'call|f', 'call|f', 'closeproxy', 'call|f')
    script('The connection has gone', [
        req, answer('1'), ' accept', req, answer('2')],
        uri, 'call|f', 'call|f')
    script('It goes twice', [req, ' accept', req], uri, 'call|f')
    script('A fault', [
        req, response(client.dumps(client.Fault(4, 'Too <many>'))), req,
        answer('1')], uri, 'call|f', 'call|f')
    script('Other states', [
        req, response('gone', 'X-A: 1', 'x-a: 2', 'B: 3',
                      status='404 Not Found'), ' accept', req,
        response('', status='500', length=False)],
        uri, 'call|f', 'call|f')
    script('Not XML', [req, response('nothing')], uri, 'call|f')
    script('Not XML-RPC', [
        req, response('<html/>'), ' accept', req,
        response('<value><html/></value>'), ' accept', req, response('')],
        uri, 'call|f', 'call|f', 'call|f')
    script('No single result', [
        req, response('<params/>'), req,
        response('<params><param><value/></param><param><value>x</value>'
                 '</param></params>')], uri, 'call|f', 'call|f')
    script('Not HTTP', [req, ' send nonsense\\r\\n\\r\\n'], uri, 'call|f')
    script('A short answer', [
        req, ' send HTTP/1.1 200 OK\\r\\nContent-Length: 500\\r\\n\\r\\n'
        '<params>'], uri, 'call|f')
    script('Chunks', [
        req, ' send HTTP/1.1 200 OK\\r\\nTransfer-Encoding: chunked\\r\\n\\r'
        '\\n8\\r\\n<params>\\r\\n9\\r\\n</params>\\r\\n0\\r\\n\\r\\n'],
        uri, 'call|f')
    big = 'x' * 3000
    script('Verbose', [req, answer("'%s'" % big)], uri + '|v', 'call|f')
    script('Verbose with gzip', [
        req, response(raw(z(client.dumps((big,), methodresponse=True)
                            .encode())), 'Content-Encoding: gzip')],
        uri + '|v', 'call|f')
    script('Bad gzip', [
        req, response(raw(z(b'<params/>')[:-3]), 'Content-Encoding: gzip'),
        ' accept', req, response('<params/>', 'Content-Encoding: gzip')],
        uri, 'call|f', 'call|f')
    script('Options', [
        req, answer("[D'19980717T14:08:55', b'abc']"), ' accept', req,
        answer("[D'19980717T14:08:55', b'abc']"), ' accept', req,
        answer("[D'19980717T14:08:55', b'abc']")],
        uri, 'call|f', uri + '|d', 'call|f', uri + '|b', 'call|f')
    script('An encoding', [
        req, answer('1'), ' accept', req, answer('1'), ' accept', req,
        answer('1'), req, answer('1')],
        uri + '||iso-8859-1', r"call|f|['\xc3\xa9\xe2\x82\xac']",
        uri + '||ascii', r"call|f|['\xc3\xa9\xe2\x82\xac']",
        uri + '||utf-8', r"call|f|['\xc3\xa9\xe2\x82\xac']",
        r'call|\xc3\xa9<&>')
    script('An unknown encoding', [''], uri + '||nope', 'call|f')
    script('Authentication and headers', [
        req, answer('1')], 'proxy|http://us%40er:p%3Aw@127.0.0.1:%P/x|||'
        'X-One=1,X-Two=two words', 'call|f')
    script('A long name', [req, answer('1')],
           'proxy|http://%s:%s@127.0.0.1:%%P/x' % ('u' * 60, 'p' * 60),
           'call|f')
    script('An empty name', [req, answer('1')],
           'proxy|http://@127.0.0.1:%P/x', 'call|f')
    script('A transport', [
        req, answer('1'), ' accept', req, answer('1')],
        uri + '|tz||X-One=1', 'call|f', uri + '|td', "call|f")
    script('Encoded requests', [
        ' head', answer('1', 'Connection: close'), ' quiet'],
        uri + '|t100', "call|f|['%s']" % ('y' * 500))
    script('Short requests', [req, answer('1')], uri + '|t1000', 'call|f')
    script('A bad header', [req], uri + '||| X=1', 'call|f')
    script('MultiCall', [
        req, answer("[[1], ['two'], {'faultCode': 3, 'faultString': 'no'}, "
                    "5, [], [[1, 2]], {'faultCode': 1}, {}, 'x', N]")],
        uri, "multi|add|[1, 2]|b.c|[]|name|['x', {'y': N}]",
        "multi|add|[1, 2]|b.c|[]|name|['x', {'y': 1}]",
        *['result|%d' % i for i in range(11)], 'result|-1', 'result|-9')
    script('MultiCall without a list', [
        req, answer("{'a': 1}"), req, answer('5')], uri, 'multi', 'result|0',
        'multi|f|[]', 'result|0')
    script('MultiCall with other answers', [
        req, answer("'ab'"), req, answer('N'), req, answer("b'x'")],
        uri + '|nb', 'multi', 'result|1', 'result|2', 'multi', 'result|0',
        'multi', 'result|0', 'result|1')
    script('TLS', ['tls', req, answer("'safe'"), req, answer('2')],
           'proxy|https://localhost:%P/x|s', 'call|f|[1]', 'call|f')
    script('TLS without trust', ['tls'], 'proxy|https://localhost:%P/x',
           'call|f')
    s += ['= Nobody there', 'proxy|http://127.0.0.1:1', 'call|f', 'end']
    return '\n'.join(s)


def script():
    s = [VALUES.strip('\n'), '= loads']
    for d in LOADS:
        s.append('param||' + text(d))
        if 'date' in d or 'base64' in d:
            s.append('param|b|' + text(d))
            s.append('param|d|' + text(d))
    s.append('param||<value><int>%s</int></value>' % ('9' * 4300))
    s.append('param||<value><int>%s</int></value>' % ('9' * 4301))
    s.append('= loads: documents')
    for opts, d in DOCS:
        s.append('loads|%s|%s' % (opts, d))
    s.append('= loads: faults')
    for f in FAULTS:
        s.append('loads||<fault>%s</fault>' % client.dumps(
            (value(f),), allow_none=True).split('<param>\n')[1]
            .split('</param>')[0].replace('\n', '\\n'))
    s.append('= Random values')
    rnd = random.Random(26)
    count = int(os.environ.get('COUNT', 150))
    for i in range(count):
        v = [random_value(rnd, 3) for j in range(4)]
        s += ['value|' + v[0], 'equal|[%s]' % ', '.join(v),
              'dumps|[%s]' % v[1], 'again|%s|[%s]' % (rnd.choice(
                  ['', 'b', 'd']), v[2]),
              'unmarshal|%s|%s' % (rnd.choice(['', 'b', 'd']),
                                   random_events(rnd))]
    s.append('= Unmarshaller')
    s += ['unmarshal||<struct|%s|>struct|>fault' % k for k in FAULT_KEYS]
    s += ['unmarshal|', 'unmarshal||<params|>params',
          'unmarshal||>array', 'unmarshal||>struct', 'unmarshal||<array',
          'unmarshal||<value|a|b|>value|>params',
          'unmarshal||<value|a|<string|b|>string|>value|>params',
          'unmarshal||<value|>nope|>value|>params',
          'unmarshal||<value|>x:value|>params', 'unmarshal||>x:params',
          'unmarshal||m|>methodName', 'unmarshal||<struct|1|>int|>struct',
          'unmarshal||<struct|1|>int|>value|>struct',
          'unmarshal||<struct|1|>string|>value|>struct|>params',
          'unmarshal||>nil|>nil|>params', 'unmarshal||>nil|>fault']
    s.append('= gzip')
    for d in GUNZIP:
        s.append('gunzip|' + raw(d))
        s.append('gunzip|%s|-1' % raw(d))
        s.append('gunzip|%s|5' % raw(d))
    s += ['gunzip|%s|24' % raw(HELLO), 'gunzip|%s|23' % raw(HELLO),
          'gunzip|%s|0' % raw(HELLO), 'gunzip|%s|0' % raw(z(b'')),
          'gunzip|%s|24' % raw(HELLO + b'junk'),
          'gunzip|%s|24' % raw(HELLO[:-1]),
          'gunzip|%s|23' % raw(HELLO[:-1]),
          'zip|1|abc', 'zip|0|abc', 'zip|100000|0123456789',
          'zip|2000000|0123456789', 'zip|2097152|0123456789',
          'zip|2097153|0123456789', 'zip|3000000|0123456789|-1',
          'zip|10|0123456789|100', 'zip|10|0123456789|99']
    s.append('= Encodings')
    t = r'a\xc3\xa9\xe2\x82\xac\xf0\x9f\x98\x80'
    s += ['encode|%s|%s' % (e, t) for e in (
        'utf-8', 'ascii', 'iso-8859-1', 'iso-8859-15', 'cp1252', 'utf-16-le',
        'utf-16', 'koi8-r', 'nope')]
    s.append(client_script())
    s.append('= The parser')
    for d in ('<a>\u00e9</a>', "<?xml version='1.0' encoding='iso-8859-1'?>"
              '<a>\u00e9</a>', "<?xml version='1.0' encoding='utf-16'?><a/>",
              "<?xml version='1.0' encoding='nope'?><a/>", '\ufeff<a/>'):
        s.append('events|t|' + text(d))
    for cut, d in events_docs(700):
        s.append('events|%d|%s' % (cut, raw(d)))
    return '\n'.join(s)


if __name__ == '__main__':
    netscript.generate('XmlRpc', Runner(sys.argv[1]), script())
