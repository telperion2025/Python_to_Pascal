def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# abs
print('abs pos', abs(5))
print('abs neg', abs(-5))
print('abs float', abs(-3.14))
print('abs complex', abs(3 + 4j))
err('abs str', abs, 'hello')

# all / any
print('all true', all([1, 2, 3]))
print('all false', all([1, 0, 3]))
print('all empty', all([]))
print('any true', any([0, 0, 1]))
print('any false', any([0, 0, 0]))
print('any empty', any([]))

# ascii
print('ascii str', ascii('hello'))
print('ascii unicode', ascii('héllo'))
print('ascii bytes', ascii(b'hi'))

# bin (avoid 0b prefix in output)
b = bin(10)
print('bin startswith', b.startswith('0b'))
print('bin slice', b[2:])
print('bin neg slice', bin(-10)[3:])

# bool
print('bool int', bool(1), bool(0))
print('bool str', bool('a'), bool(''))
print('bool list', bool([1]), bool([]))
print('bool none', bool(None))

# bytearray
ba = bytearray(b'hello')
print('bytearray', ba)
ba[0] = ord('H')
print('bytearray mut', ba)
print('bytearray from list', bytearray([65, 66, 67]))
print('bytearray from int', bytearray(5))

# bytes
print('bytes from str', bytes('hello', 'utf-8'))
print('bytes from list', bytes([65, 66, 67]))
print('bytes from int', bytes(5))
print('bytes empty', bytes())

# callable
print('callable func', callable(print))
print('callable class', callable(int))
print('callable obj', callable(42))
print('callable lambda', callable(lambda: 1))

# chr / ord
print('chr 65', chr(65))
print('chr 0', chr(0))
print('chr max valid', chr(0x10FFFF) == chr(1114111))
try:
    chr(-1)
except ValueError as e:
    print('chr neg ValueError', 'not in range' in str(e))
try:
    chr(1114112)
except ValueError as e:
    print('chr too big ValueError', 'not in range' in str(e))
print('ord A', ord('A'))
print('ord euro', ord('€'))
err('ord multi', ord, 'ab')
err('ord empty', ord, '')

# classmethod / staticmethod
class CMTest:
    @classmethod
    def cm(cls):
        return cls.__name__
    @staticmethod
    def sm():
        return 'static'
print('classmethod', CMTest.cm())
print('staticmethod', CMTest.sm())

# compile
code = compile('1 + 1', '<test>', 'eval')
print('compile eval', eval(code))
code2 = compile('x = 42', '<test>', 'exec')
g = {}
exec(code2, g)
print('compile exec', g['x'])
err('compile bad', compile, '1 +', '<test>', 'eval')

# complex
print('complex real', complex(3))
print('complex both', complex(3, 4))
print('complex str', complex('5'))
print('complex str both', complex('3+4j'))
err('complex bad str', complex, 'abc')

# delattr
class DelTest:
    x = 1
print('delattr before', hasattr(DelTest, 'x'))
delattr(DelTest, 'x')
print('delattr after', hasattr(DelTest, 'x'))
err('delattr missing', delattr, DelTest, 'nonexistent')

# dict
print('dict empty', dict())
print('dict from list', dict([('a', 1), ('b', 2)]))
print('dict from kwargs', dict(a=1, b=2))
print('dict from map', dict(zip(['x', 'y'], [1, 2])))
err('dict bad', dict, [1, 2, 3])

# dir
print('dir int has real', 'real' in dir(5))
print('dir list has append', 'append' in dir([]))
print('dir custom', [x for x in dir(DelTest) if not x.startswith('_')])

# divmod
print('divmod pos', divmod(10, 3))
print('divmod neg', divmod(-10, 3))
print('divmod float', divmod(10.5, 3))
err('divmod zero', divmod, 1, 0)

# enumerate
print('enumerate list', list(enumerate(['a', 'b'])))
print('enumerate start', list(enumerate(['a', 'b'], 10)))
print('enumerate dict', list(enumerate({'x': 1})))

# eval
print('eval simple', eval('2 + 2'))
print('eval with globals', eval('x + 1', {'x': 10}))
err('eval bad', eval, '1 +')

# exec
exec('y = 20')
print('exec result', y)

# filter
print('filter even', list(filter(lambda x: x % 2 == 0, range(10))))
print('filter none', list(filter(None, [0, 1, '', 'a', None])))

# float
print('float int', float(42))
print('float str', float('3.14'))
print('float str exp', float('1e3'))
print('float inf', float('inf'))
print('float nan', float('nan') != float('nan'))
err('float bad', float, 'abc')

# format
print('format int', format(42, '05d'))
print('format float', format(3.14159, '.2f'))
print('format str', format('hello', '>10'))
print('format bin', format(10, 'b'))
print('format hex no prefix', format(255, 'x'))

# frozenset
fs = frozenset([1, 2, 3])
print('frozenset', sorted(fs))
print('frozenset from str', sorted(frozenset('abc')))
err('frozenset add', lambda: fs.add(4))

# getattr
class GetTest:
    x = 42
    def method(self):
        return 'method'
gt = GetTest()
print('getattr x', getattr(gt, 'x'))
print('getattr method', getattr(gt, 'method')())
print('getattr default', getattr(gt, 'nonexistent', 'default'))
err('getattr no default', getattr, gt, 'nonexistent')

# globals
gl = globals()
print('globals has __name__', '__name__' in gl)
print('globals type', type(gl).__name__)

# hasattr
print('hasattr existing', hasattr(gt, 'x'))
print('hasattr missing', hasattr(gt, 'nonexistent'))

# hash
print('hash int', hash(42) == 42)
print('hash str deterministic', hash('abc') == hash('abc'))
print('hash tuple', hash((1, 2)) == hash((1, 2)))
err('hash list', hash, [1, 2])

# help (skip - prints to stdout with paths)

# hex (avoid 0x in output)
h = hex(255)
print('hex startswith', h.startswith('0x'))
print('hex slice', h[2:])

# id (don't print, just check type)
print('id type', type(id(42)).__name__)

# input (skip - needs stdin)

# int
print('int str', int('42'))
print('int str base', int('ff', 16))
print('int float', int(3.14))
print('int float neg', int(-3.14))
print('int bytes', int(b'42'))
err('int bad', int, 'abc')

# isinstance
print('isinstance int', isinstance(5, int))
print('isinstance tuple', isinstance(5, (int, str)))
print('isinstance bool int', isinstance(True, int))
print('isinstance str', isinstance('a', int))

# issubclass
print('issubclass bool int', issubclass(bool, int))
print('issubclass int object', issubclass(int, object))
print('issubclass str int', issubclass(str, int))

# iter
it = iter([1, 2, 3])
print('iter type', type(it).__name__)
print('iter next', next(it))
print('iter next2', next(it))

# len
print('len str', len('hello'))
print('len list', len([1, 2, 3]))
print('len dict', len({'a': 1}))
print('len empty', len(''))
err('len int', len, 42)

# list
print('list empty', list())
print('list from str', list('abc'))
print('list from range', list(range(3)))
print('list from tuple', list((1, 2)))

# locals
def local_test():
    a = 1
    b = 2
    lc = locals()
    print('locals keys', sorted(lc.keys()))
    print('locals a', lc['a'])
local_test()

# map
print('map square', list(map(lambda x: x * x, range(5))))
print('map multi', list(map(lambda x, y: x + y, [1, 2], [10, 20])))
print('map str', list(map(str, [1, 2, 3])))

# max / min
print('max list', max([1, 5, 3]))
print('max key', max(['a', 'abc', 'ab'], key=len))
print('max default', max([], default='empty'))
print('min list', min([1, 5, 3]))
print('min key', min(['a', 'abc', 'ab'], key=len))
print('min default', min([], default='empty'))
err('max empty', max, [])

# memoryview
mv = memoryview(b'hello')
print('memoryview len', len(mv))
print('memoryview slice', bytes(mv[1:3]))
print('memoryview readonly', mv.readonly)

# next
it2 = iter([10, 20])
print('next basic', next(it2))
print('next default', next(it2, 'end'))
print('next default 2', next(it2, 'end'))
err('next exhausted', next, iter([]))

# object
o = object()
print('object type', type(o).__name__)
print('object str eq', str(o) == object.__str__(o))

# oct (avoid 0o in output)
oc = oct(8)
print('oct startswith', oc.startswith('0o'))
print('oct slice', oc[2:])

# open (skip - file I/O)

# ord already done

# pow
print('pow basic', pow(2, 3))
print('pow mod', pow(2, 10, 100))
print('pow neg exp', pow(2, -1))
print('pow float', pow(2.0, 0.5))
err('pow mod float', pow, 2.0, 3, 5)

# print (already used everywhere)

# property
class PropTest:
    def __init__(self):
        self._x = 0
    @property
    def x(self):
        return self._x
    @x.setter
    def x(self, v):
        self._x = v
    @x.deleter
    def x(self):
        del self._x
pt = PropTest()
pt.x = 42
print('property get', pt.x)
print('property fget', PropTest.x.fget is not None)
print('property fset', PropTest.x.fset is not None)
print('property fdel', PropTest.x.fdel is not None)

# range
print('range list', list(range(5)))
print('range start stop', list(range(2, 5)))
print('range step', list(range(0, 10, 2)))
print('range neg', list(range(5, 0, -1)))
print('range len', len(range(10)))
print('range contains', 3 in range(5))

# repr
print('repr str', repr('hello'))
print('repr int', repr(42))
print('repr list', repr([1, 'a']))
print('repr none', repr(None))

# reversed
print('reversed list', list(reversed([1, 2, 3])))
print('reversed str', ''.join(reversed('abc')))
print('reversed range', list(reversed(range(3))))

# round
print('round int', round(3.7))
print('round ndigits', round(3.14159, 2))
print('round neg', round(-3.7))
print('round bankers', round(2.5), round(3.5))

# set
print('set empty', set())
print('set from list', sorted(set([3, 1, 2, 1])))
print('set from str', sorted(set('hello')))

# setattr
class SetTest:
    pass
st = SetTest()
setattr(st, 'x', 42)
print('setattr', st.x)

# slice
sl = slice(1, 5, 2)
print('slice start', sl.start)
print('slice stop', sl.stop)
print('slice step', sl.step)
print('slice indices', sl.indices(10))
print('slice in list', list(range(10))[sl])

# sorted
print('sorted list', sorted([3, 1, 2]))
print('sorted reverse', sorted([3, 1, 2], reverse=True))
print('sorted key', sorted(['a', 'abc', 'ab'], key=len))
print('sorted str', sorted('hello'))

# str
print('str int', str(42))
print('str float', str(3.14))
print('str list', str([1, 2]))
print('str bytes', str(b'abc'))

# sum
print('sum list', sum([1, 2, 3]))
print('sum start', sum([1, 2, 3], 10))
print('sum empty', sum([]))
err('sum str', sum, ['a', 'b'])

# super
class Base:
    def method(self):
        return 'base'
class Derived(Base):
    def method(self):
        return super().method() + '+derived'
d = Derived()
print('super method', d.method())

# tuple
print('tuple empty', tuple())
print('tuple from list', tuple([1, 2, 3]))
print('tuple from str', tuple('ab'))

# type
print('type int', type(42).__name__)
print('type str', type('a').__name__)
print('type type', type(int).__name__)
print('type 3 args', type('MyClass', (object,), {'x': 1}).__name__)

# vars
class VarsTest2:
    x = 1
print('vars class', 'x' in vars(VarsTest2))
vt2 = VarsTest2()
vt2.y = 2
print('vars instance', sorted(vars(vt2).keys()))

# zip
print('zip basic', list(zip([1, 2], ['a', 'b'])))
print('zip unequal', list(zip([1, 2, 3], ['a', 'b'])))
print('zip empty', list(zip()))
print('zip single', list(zip([1, 2, 3])))

# __import__ (skip - imports)

# final
print('builtinsfn final', 'done')

# === More builtins ===
print('abs bool', abs(True))
print('abs neg float', abs(-0.0))
print('all genexp', all(x > 0 for x in [1, 2, 3]))
print('any genexp', any(x > 2 for x in [1, 2, 3]))
print('ascii int', ascii(42))
print('ascii list', ascii([1, 'a']))
print('bin zero', bin(0)[2:])
print('bin large', bin(255)[2:])
print('bool float', bool(0.0), bool(1.5))
print('bool dict', bool({}), bool({'a': 1}))
print('callable instance', callable(object()))
class Callable:
    def __call__(self):
        return 1
print('callable with call', callable(Callable()))
print('chr printable', chr(65).isprintable())
print('chr newline', repr(chr(10)))
print('complex zero', complex())
print('complex neg', complex(-1, -2))
print('delattr instance', end=' ')
class DelInst:
    pass
di = DelInst()
di.x = 1
delattr(di, 'x')
print('deleted', not hasattr(di, 'x'))
print('dict from tuple', dict((('a', 1), ('b', 2))))
print('dir str methods', 'upper' in dir(''))
print('divmod neg neg', divmod(-10, -3))
print('divmod float float', divmod(7.5, 2.0))
print('enumerate tuple', list(enumerate(('a', 'b'), 1)))
print('eval multiline', eval('1 + 2'))
print('filter multi', list(filter(lambda x: x > 2, [1, 2, 3, 4, 5])))
print('float neg', float('-3.14'))
print('float sci', float('1.5e2'))
print('format plus', format(42, '+d'))
print('format comma', format(1000000, ','))
print('format pct', format(0.25, '.0%'))
print('frozenset empty', len(frozenset()))
print('frozenset ops', sorted(frozenset([1,2]) | frozenset([2,3])))
print('getattr method', getattr('hello', 'upper')())
print('globals len', len(globals()) > 0)
print('hasattr dunder', hasattr(42, '__add__'))
print('hash float', hash(3.14) == hash(3.14))
print('hash none', hash(None) == hash(None))
print('hex zero', hex(0)[2:])
print('hex large', hex(65535)[2:])
print('int base2', int('101', 2))
print('int base8', int('77', 8))
print('int base neg', int('-ff', 16))
print('int unicode', int('٤٢'))
print('isinstance type', isinstance(int, type))
print('isinstance NoneType', isinstance(None, type(None)))
print('issubclass tuple', issubclass(bool, (int, float)))
print('iter callable', end=' ')
it_c = iter(lambda: 42, 42)
print('sentinel reached', next(it_c, 'stop') == 'stop')
print('len bytes', len(b'abc'))
print('len bytearray', len(bytearray(5)))
print('list from genexp', list(x for x in range(3)))
print('map multi 3', list(map(lambda a,b,c: a+b+c, [1],[2],[3])))
print('max multi', max(1, 5, 3))
print('max empty default', max([], default=0))
print('min multi', min(1, 5, 3))
print('next iter', next(iter([42])))
print('oct zero', oct(0)[2:])
print('oct large', oct(64)[2:])
print('pow three args', pow(3, 4, 5))
print('pow neg mod', pow(2, -1, 5))
print('range reversed', list(reversed(range(5))))
print('range step zero err', end=' ')
try:
    list(range(0, 5, 0))
except ValueError as e:
    print('ValueError', 'zero' in str(e))
print('repr bytes', repr(b'ab'))
print('repr set', repr({1}))
print('reversed tuple', list(reversed((1, 2, 3))))
print('round half even', round(0.5), round(1.5), round(2.5))
print('round ndigits neg', round(123.456, -1))
print('set ops union', sorted({1, 2} | {2, 3}))
print('set ops intersect', sorted({1, 2} & {2, 3}))
print('setattr class', end=' ')
class SetCls:
    pass
setattr(SetCls, 'attr', 42)
print(SetCls.attr)
print('slice none start', list(range(5))[slice(None, 3)])
print('slice none stop', list(range(5))[slice(2, None)])
print('slice neg step', list(range(5))[slice(None, None, -1)])
print('sorted tuple', sorted((3, 1, 2)))
print('sorted stable', sorted([(1, 'a'), (0, 'b'), (1, 'c')], key=lambda x: x[0]))
print('str bool', str(True))
print('str none', str(None))
print('sum floats', sum([1.5, 2.5]))
print('sum genexp', sum(x for x in range(5)))
print('tuple from genexp', tuple(x for x in range(3)))
print('type lambda', type(lambda: 0).__name__)
print('type module', type(type).__name__)
print('vars no args err', end=' ')
try:
    vars()
except TypeError as e:
    print('TypeError')
print('zip longest diff', list(zip([1, 2, 3], ['a'])))
print('zip with range', list(zip(range(3), range(3, 6))))
print('builtinsfn final2 done')
