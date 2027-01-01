"""Generate goldens for units/fpc/Pickle/PickleObjects.

Graphs: values with shared and circular parts and objects of classes. Each
is pickled with the protocols 0 to 5; each of those pickles is read again
and written with every protocol, as the Pascal test does. '=' stands for
the same bytes as the first pickle of that protocol.
Streams: the malformed and odd pickles of pickle_error_goldens.py.
Scenarios: the classes Pickler and Unpickler with their options.
Writes units/fpc/Pickle/pickle_objects_goldens.inc.

Run: PYTHONHASHSEED=0 python3.12 src/pickle_objects_goldens.py
"""
import array
import collections
import copyreg
import datetime as dt
import decimal
import enum
import fractions
import functools
import hashlib
import io
import os
import pickle
import random
import sys
import types
import warnings
import zoneinfo

warnings.simplefilter('ignore')
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'units', 'fpc', 'Pickle',
                   'pickle_objects_goldens.inc')
SHAPES = '''
import collections, enum

class Point:
    def __init__(self, x=0, y=0):
        self.x = x
        self.y = y
    def method(self): pass

class Empty: pass

class Slotted:
    __slots__ = ('a', 'b')
    def __init__(self, a=None):
        self.a = a

class SlotDict(Slotted):
    pass

class MyList(list): pass
class MyDict(dict): pass
class MyTuple(tuple): pass
class MyInt(int): pass
class MyStr(str): pass
class MyFloat(float): pass
class MyBytes(bytes): pass
class MySet(set): pass
class NT(collections.namedtuple('NT', 'a b')):
    __slots__ = ()
class Args:
    def __new__(cls, *args):
        self = object.__new__(cls)
        self.args = args
        return self
    def __getnewargs__(self):
        return self.args
class Kw:
    def __new__(cls, *args, **kw):
        self = object.__new__(cls)
        self.__dict__['args'] = args
        self.__dict__['kw'] = kw
        return self
    def __getnewargs_ex__(self):
        return self.args, self.kw
    def __getstate__(self):
        return None
class State:
    def __init__(self, v): self.v = v
    def __getstate__(self): return ('state', self.v, 3)
    def __setstate__(self, s): self.v = s[1]
class Color(enum.Enum):
    RED = 1
    GREEN = 'g'
class Error(Exception): pass
class Outer:
    class Inner:
        def method(self): pass
def function(): pass
'''
S = types.ModuleType('shapes')
sys.modules['shapes'] = S
exec(SHAPES, S.__dict__)


def fresh(s):
    """an equal str that is another object"""
    return (s + '!')[:-1]


def with_attrs(obj, **kw):
    obj.__dict__.update(kw)
    return obj


def named():
    a = [1, 2]
    d = {'k': a}
    t = (a, a)
    shared = 'a shared text'
    data = b'shared bytes'
    yield 'shared', [a, d, a, (d, a), t, t]
    yield 'texts', [shared, shared, fresh(shared), {shared: shared}, 'x',
                    'x', '', '\xe9', '\xe9']
    yield 'bytes', [data, data, bytes(bytearray(data)), b'', b'', b'q', b'q',
                    bytearray(b'z'), bytearray(b'zz'), bytearray()]
    l1 = []
    l1.append(l1)
    yield 'list in itself', l1
    d1 = {}
    d1['self'] = d1
    yield 'dict in itself', d1
    l2 = []
    t2 = (l2,)
    l2.append(t2)
    yield 'tuple in itself', t2
    yield 'list of that tuple', l2
    l3 = []
    t3 = (1, l3, 2, 3)
    l3.append(t3)
    yield 'long tuple in itself', t3
    p = S.Point(1, 'two')
    yield 'object', p
    yield 'objects', [p, p, S.Point(p, p), S.Empty(), S.Empty()]
    q = S.Point()
    q.x = q
    q.y = [q]
    yield 'object in itself', q
    f = S.Point()
    fs = frozenset([f])
    f.x = fs
    yield 'frozenset in itself', fs
    yield 'object in its frozenset', f
    yield 'more attributes', with_attrs(S.Empty(), x=1, method=2, Point=3,
                                        shapes='shapes')
    sl = S.Slotted(5)
    yield 'slots', sl
    sd = S.SlotDict([1])
    sd.other = 'attribute'
    yield 'slots and attributes', [sd, sd]
    yield 'slots without attributes', S.SlotDict(7)
    yield 'slots without values', S.SlotDict.__new__(S.SlotDict)
    for base, v in ((S.MyList, [1, 'a', [2]]), (S.MyList, []),
                    (S.MyList, [7]),
                    (S.MyDict, {'a': 1, 2: 'b'}), (S.MyDict, {}),
                    (S.MyDict, {'one': 1}),
                    (S.MyTuple, (1, 2)), (S.MyTuple, ()),
                    (S.MyInt, 5), (S.MyInt, 2 ** 70), (S.MyStr, 'text'),
                    (S.MyStr, ''), (S.MyFloat, 1.5), (S.MyBytes, b'abc'),
                    (S.MySet, [1, 2, 3]), (S.MySet, [])):
        yield base.__name__, base(v)
        yield base.__name__ + ' with attributes', with_attrs(
            base(v), name='n', value=base(v))
    ml = S.MyList()
    ml.append(ml)
    ml.me = ml
    yield 'MyList in itself', ml
    yield 'namedtuple', [S.NT(1, 2), S.NT('a', [S.NT(3, 4)])]
    yield 'new arguments', S.Args('a', p, 3)
    yield 'keyword arguments', S.Kw('a', 2, name='n', other=[p])
    yield 'keyword arguments alone', S.Kw(name=1)
    yield 'own state', [S.State(4), S.State([p])]
    yield 'enum', [S.Color.RED, S.Color.GREEN, S.Color.RED]
    yield 'error', S.Error('message', 3)
    yield 'error with attributes', with_attrs(S.Error(), code=3)
    yield 'built-in errors', [ValueError('v'), KeyError(1), OSError('no')]
    yield 'classes', [S.Point, S.Point, S.Outer, S.Outer.Inner, S.function,
                      S.Outer.Inner.method, S.Outer.Inner, S.Color, int,
                      list, dict, type, object, ValueError]
    yield 'function', len
    yield 'singletons', [Ellipsis, NotImplemented, type(None),
                         type(Ellipsis), type(NotImplemented), None, True]
    yield 'OrderedDict', collections.OrderedDict([('b', 1), ('a', [2])])
    yield 'OrderedDict with attributes', with_attrs(
        collections.OrderedDict(a=1), note='x')
    yield 'defaultdict', collections.defaultdict(list, {'a': [1]})
    yield 'deque', collections.deque([1, 2, 'c'])
    yield 'deque with maxlen', collections.deque([1, 2], 5)
    yield 'Counter', collections.Counter('aab')
    yield 'numbers', [complex(1, -2.5), fractions.Fraction(1, 3),
                      decimal.Decimal('1.50')]
    yield 'ranges', [range(3), range(1, 10, 2), slice(1, None, 2)]
    yield 'namespace', types.SimpleNamespace(a=1, b=p)
    yield 'partial', functools.partial(S.function, 1, k=p)
    yield 'array', array.array('i', [1, 2, 3])
    yield 'bytes of all kinds', [bytes(range(256)), b'a' * 300,
                                 bytearray(b'b' * 300)]
    z = zoneinfo.ZoneInfo('Europe/London')
    tz = dt.timezone(dt.timedelta(hours=1), 'CET')
    when = dt.datetime(2026, 5, 4, 3, 2, 1, 6, z)
    yield 'dates', [when, when, dt.datetime(2020, 1, 1, tzinfo=z), z,
                    dt.datetime(2020, 1, 1, tzinfo=tz), tz,
                    dt.time(1, 2, tzinfo=dt.timezone.utc), dt.timezone.utc,
                    dt.date(2000, 1, 2), dt.timedelta(1, 2, 3),
                    dt.datetime(2020, 1, 1, fold=1), dt.time(3)]
    yield 'sets', [set(), {1}, {1, 2, 3}, frozenset(), frozenset([5]),
                   {'a'}, {(1, 2)}]
    yield 'numbers of all sizes', [0, 255, 256, 65535, 65536, -1, 2 ** 31,
                                   -2 ** 31, -2 ** 31 - 1, 2 ** 63, 2 ** 2100,
                                   -2 ** 2100, 0.1, float('inf'), -0.0, True]


WORDS = ['alpha', 'x', 'Point', 'shapes', '', 'caf\xe9', 'long ' * 60,
         '\u4e2d\u6587', 'line\nend', 'back\\slash', '\U0001f600']


def graph(rng):
    """a random graph, with cycles"""
    pool = []
    words = [fresh(w) for w in WORDS]

    def leaf():
        k = rng.randrange(9)
        if k == 0:
            return rng.choice([None, True, False])
        if k == 1:
            return rng.choice([0, 7, -1, 300, 70000, 2 ** 40])
        if k == 2:
            return rng.choice([0.5, -1e300])
        if k in (3, 4):
            return rng.choice(words)
        if k == 5:
            return fresh(rng.choice(WORDS))
        if k == 6:
            return bytes(rng.randrange(256) for _ in range(rng.randrange(4)))
        return rng.choice([S.Point, S.Color.RED, dt.date(2020, 2, 3), (),
                           frozenset(), S.Outer.Inner, dt.timezone.utc])

    def ref():
        if pool and rng.random() < 0.6:
            return rng.choice(pool)
        return leaf()

    for _ in range(rng.randint(2, 9)):
        k = rng.randrange(11)
        if k == 0:
            v = []
        elif k == 1:
            v = {}
        elif k in (2, 3):
            v = tuple(ref() for _ in range(rng.randrange(6)))
        elif k == 4:
            v = S.Empty()
        elif k == 5:
            v = S.Point(ref(), ref())
        elif k == 6:
            v = S.MyList()
        elif k == 7:
            v = S.MyDict()
        elif k == 8:
            v = S.Args(ref(), ref(), 1)
        elif k == 9:
            v = S.NT(ref(), ref())
        else:
            v = collections.OrderedDict()
        pool.append(v)
    for v in pool:
        n = rng.choice([0, 1, 2, 3])
        for i in range(n):
            if isinstance(v, list):
                v.append(ref())
            elif isinstance(v, dict):
                v[rng.choice(words)] = ref()
            elif isinstance(v, (S.Empty, S.Point)):
                setattr(v, rng.choice(['x', 'y', 'alpha', 'zeta']), ref())
        if isinstance(v, (S.MyList, S.MyDict)) and rng.random() < 0.3:
            v.note = ref()
    return rng.choice(pool)


def outcome(f):
    try:
        return f()
    except Exception as e:  # noqa: BLE001 - every error is recorded
        return '!' + type(e).__name__ + ': ' + str(e)


def unknown(name, data, p, q):
    """True where the code of a class decides, which a pickle doesn't tell:
    the arguments of __new__ in the old protocols, and empty slots; an
    array is written anew as the call that it was read from"""
    return ((p < 2 and (b'\nArgs\n' in data or b'\nKw\n' in data)) or
            (name == 'array' and (p < 3) != (q < 3)) or
            (name == 'keyword arguments' and q < 2 <= p) or
            (name == 'slots without values' and q < 2 <= p))


def graph_case(name, v):
    """one text: the name, six pickles, and 36 pickles of what they give,
    or '?' for one that Pascal can't know"""
    first = []
    for p in range(6):
        r = outcome(lambda: pickle.dumps(v, p).hex())
        first.append(r)
    parts = [name] + first
    for p in range(6):
        if first[p].startswith('!'):
            continue
        for q in range(6):
            if unknown(name, bytes.fromhex(first[p]), p, q):
                parts.append('?')
                continue
            r = outcome(lambda: pickle.dumps(
                pickle.loads(bytes.fromhex(first[p])), q).hex())
            parts.append('=' if r == first[q] else r)
    return '|'.join(parts)


def stream_cases():
    sys.path.insert(0, HERE)
    import pickle_error_goldens as g
    rng = random.Random(20270101)
    # in the unit a memoryview is read as the bytes that it shows
    cases = [c for c in g.MALFORMED if c[0] != 'bytearray_readonly']
    # every early end of some pickles
    for v in ([1, 'a', S.Point(1, 2), S.Color.RED], S.Kw('a', k=1)):
        for p in range(6):
            d = pickle.dumps(v, p)
            for n in sorted(rng.sample(range(len(d)), 12)):
                cases.append(('cut', d[:n]))
    cases += [
        ('build none', b'NNb.'), ('build int', b'K\x01}b.'),
        ('build pair', b'N(}}tb.'), ('build slots', b'N(N}X\x01\x00\x00\x00a'
                                     b'K\x01stb.'),
        ('build class', b'cshapes\nPoint\n}b.'),
        ('build class x', b'cshapes\nPoint\n}X\x01\x00\x00\x00aK\x01sb.'),
        ('build list', b'N]b.'), ('build slots list', b'N(N]tb.'),
        ('inst', b'(ishapes\nPoint\n.'), ('obj', b'(cshapes\nPoint\no.'),
        ('inst state', b'(ishapes\nEmpty\n}X\x01\x00\x00\x00aK\x05sb.'),
        ('newobj args', b'cshapes\nEmpty\nN\x81.'),
        ('newobj_ex kwargs', b'cshapes\nEmpty\n)N\x92.'),
        ('newobj class', b'K\x01)\x81.'), ('persid', b'P12\n.'),
        ('binpersid', b'K\x01Q.'), ('ext', b'\x82\x05.'),
        ('dotted', b'cshapes\nOuter.Inner\n.'),
        ('dup', b'](K\x01e2\x86.'), ('dup append', b']2K\x01a\x86.'),
        ('get append', b']q\x00h\x00K\x01a\x86.'),
        ('same key', b'}(K\x01K\x02\x88K\x03G?\xf0\x00\x00\x00\x00\x00\x00'
                     b'K\x04u.'),
        ('memo far', b'K\x07r\x00\x00\x00\x050j\x00\x00\x00\x05.'),
    ]
    out = []
    for name, data in cases:
        r = outcome(lambda: 'ok ' + pickle.dumps(pickle.loads(data), 4).hex())
        out.append('|'.join([name, data.hex(), r]))
    return out


# ---- the classes Pickler and Unpickler

class Store(pickle.Pickler):
    def persistent_id(self, obj):
        if isinstance(obj, S.Point):
            return 'point %s' % obj.x if self.text else (obj.x, obj.y)
        return None


class Restore(pickle.Unpickler):
    def persistent_load(self, pid):
        return ['loaded', pid]


class Override(pickle.Pickler):
    def reducer_override(self, obj):
        if isinstance(obj, S.Point):
            return S.Empty, (), {'from': obj.x}
        if obj is S.function:
            return S.Empty, ()
        return NotImplemented


def scenarios():
    rows = []

    def add(name, value):
        rows.append('%s|%s' % (name, value))

    def dump(cls, p, *objs, text=None, **kw):
        f = io.BytesIO()
        pk = cls(f, p, **kw)
        if text is not None:
            pk.text = text
        for o in objs:
            pk.dump(o)
        return f.getvalue()

    for p in range(6):
        pt = S.Point(5, 6)
        v = [pt, 'x', pt, S.Empty()]
        d = dump(Store, p, v, text=True)
        add('persistent id %d' % p, d.hex())
        r = Restore(io.BytesIO(d)).load()
        add('persistent load %d' % p, pickle.dumps(r, 4).hex())
        if p:
            add('persistent tuple %d' % p, dump(Store, p, v,
                                                text=False).hex())
        add('override %d' % p, dump(Override, p, [
            pt, S.function, pt, S.Empty()]).hex())
        l = [1, 'text in both']
        add('two dumps %d' % p, dump(pickle.Pickler, p, l, [l, l[1]]).hex())
        f = io.BytesIO()
        pk = pickle.Pickler(f, p)
        pk.dump(l)
        pk.clear_memo()
        pk.dump(l)
        add('clear memo %d' % p, f.getvalue().hex())
        f = io.BytesIO()
        pk = pickle.Pickler(f, p)
        pk.fast = True
        pk.dump([l, l, (l, l), {'a': l}, 'a', 'a', S.Empty()])
        add('fast %d' % p, f.getvalue().hex())
        f = io.BytesIO()
        pk = pickle.Pickler(f, p)
        pk.dispatch_table = copyreg.dispatch_table.copy()
        pk.dispatch_table[S.Point] = lambda o: (S.Point, (o.x, 'table'))
        pk.dump([pt, pt])
        add('dispatch table %d' % p, f.getvalue().hex())

        def setter(obj, state):
            pass
        setter.__module__ = 'shapes'
        setter.__qualname__ = setter.__name__ = 'setter'
        S.setter = setter
        f = io.BytesIO()
        pk = pickle.Pickler(f, p)
        pk.dispatch_table = {S.Point: lambda o: (
            S.Empty, (), {'x': o.x}, iter([1, 2]), iter([(3, 4)]), setter)}
        if p >= 2:
            pk.dump(pt)
            add('setter %d' % p, f.getvalue().hex())
        pk = pickle.Pickler(io.BytesIO(), p)
        pk.dispatch_table = {S.Point: lambda o: 'Empty'}
        add('no fix %d' % p, pickle.dumps(
            [S.Empty(), int, collections.UserDict, range], p,
            fix_imports=False).hex())
        add('fix %d' % p, pickle.dumps(
            [S.Empty(), int, collections.UserDict, range, map,
             ConnectionError, __import__('queue').Queue,
             __import__('urllib.parse').parse.quote], p).hex())
        copyreg.add_extension('shapes', 'Point', 7)
        copyreg.add_extension('shapes', 'Empty', 700)
        copyreg.add_extension('shapes', 'MyList', 70000)
        add('extensions %d' % p, pickle.dumps(
            [S.Point, S.Point(1, 2), S.Empty(), S.MyList(), S.Point],
            p).hex())
        copyreg.remove_extension('shapes', 'Point', 7)
        copyreg.remove_extension('shapes', 'Empty', 700)
        copyreg.remove_extension('shapes', 'MyList', 70000)
    add('fast circle', outcome(lambda: fast_circle()).split(' at 0x')[0])
    for ro in (False, True):
        data = bytearray(b'buffer data')
        if ro:
            data = bytes(data)
        b = pickle.PickleBuffer(data)
        bufs = []
        add('in band %d' % ro, pickle.dumps([b, b], 5).hex())
        add('out of band %d' % ro, pickle.dumps(
            [b, 1, b], 5, buffer_callback=bufs.append).hex())
        add('protocol 4 buffer %d' % ro, outcome(
            lambda: pickle.dumps(b, 4)))
    add('callback needs 5', outcome(lambda: pickle.dumps(
        1, 4, buffer_callback=print)))
    add('protocol 6', outcome(lambda: pickle.dumps(1, 6)))
    old = b"(S'caf\\xe9'\nU\x02\xe9!T\x01\x00\x00\x00at."
    add('ASCII', outcome(lambda: pickle.loads(old)))
    for enc, err in (('latin1', 'strict'), ('bytes', 'strict'),
                     ('utf-8', 'replace'), ('ASCII', 'ignore'),
                     ('cp1252', 'strict')):
        add('%s %s' % (enc, err), pickle.dumps(
            pickle.loads(old, encoding=enc, errors=err), 4).hex())
    return rows


def fast_circle():
    pk = pickle.Pickler(io.BytesIO(), 4)
    pk.fast = True
    l = []
    l.append(l)
    pk.dump(l)


def literal(s):
    """a Pascal constant for a text"""
    out = []
    for i in range(0, max(len(s), 1), 200):
        t = "'"
        for b in s[i:i + 200].encode('utf-8', 'surrogatepass'):
            if 32 <= b < 127:
                t += chr(b).replace("'", "''")
            else:
                t += "'#%d'" % b
        out.append((t + "'").replace("''#", '#') if t.startswith("''#")
                   else t + "'")
    return ' +\n      '.join(out)


def large():
    """values that are too large for a list of goldens: an MD5 of each"""
    yield 'bytes', ['a' * 70000, b'b' * 70000, 'small', bytearray(70000)]
    yield 'lists', [list(range(1000)), list(range(1001)),
                    dict.fromkeys(range(1000)), dict.fromkeys(range(1001))]
    yield 'MyList', [S.MyList(range(1000)), S.MyList(range(1001)),
                     S.MyList(range(2002))]
    yield 'MyDict', [S.MyDict.fromkeys(range(1000)),
                     S.MyDict.fromkeys(range(1001)),
                     S.MyDict.fromkeys(range(2002))]


def main():
    rng = random.Random(312)
    graphs = [graph_case(n, v) for n, v in named()]
    graphs += [graph_case('random %d' % i, graph(rng)) for i in range(300)]
    lines = ['{ Written by src/pickle_objects_goldens.py from CPython %s. '
             'Do not edit. }' % sys.version.split()[0], '', 'const']
    hashes = ['%s %d|%s' % (n, p, hashlib.md5(pickle.dumps(v, p)).hexdigest())
              for n, v in large() for p in range(6)]
    for name, rows in (('Graphs', graphs), ('Streams', stream_cases()),
                       ('Scenarios', scenarios()), ('Large', hashes)):
        lines.append('  %s: array[0..%d] of string = (' % (
            name, len(rows) - 1))
        lines += ['    ' + literal(r) + ',' for r in rows]
        lines[-1] = lines[-1][:-1] + ');'
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('\n'.join(lines) + '\n')


main()
