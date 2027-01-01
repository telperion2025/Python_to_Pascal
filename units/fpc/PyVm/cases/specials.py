def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# __new__ and __init__
class WithNew:
    def __new__(cls, value):
        instance = super().__new__(cls)
        instance.from_new = value
        return instance
    def __init__(self, value):
        self.from_init = value
wn = WithNew(42)
print('new value', wn.from_new)
print('init value', wn.from_init)

# __new__ returning different class
class Base:
    pass
class Derived(Base):
    pass
class Factory:
    def __new__(cls, which):
        if which == 'base':
            return super().__new__(Base)
        return super().__new__(Derived)
f1 = Factory('base')
f2 = Factory('derived')
print('factory base', type(f1).__name__)
print('factory derived', type(f2).__name__)

# __init__ return value (must be None)
class BadInit:
    def __init__(self):
        return 42
err('init returns', BadInit)

# __repr__ and __str__
class RepStr:
    def __repr__(self):
        return 'RepStr()'
    def __str__(self):
        return 'RepStr instance'
rs = RepStr()
print('repr', repr(rs))
print('str', str(rs))

# __format__
class Formattable2:
    def __init__(self, value):
        self.value = value
    def __format__(self, spec):
        if spec == 'hex':
            return hex(self.value)
        return format(self.value, spec)
f = Formattable2(255)
print('format default', format(f, ''))
print('format d', format(f, 'd'))
print('format hex custom', format(f, 'hex').startswith('0x'))

# __bool__
class Boolable:
    def __init__(self, flag):
        self.flag = flag
    def __bool__(self):
        return self.flag
print('bool true', bool(Boolable(True)))
print('bool false', bool(Boolable(False)))

# __len__
class Sized:
    def __init__(self, n):
        self.n = n
    def __len__(self):
        return self.n
print('len', len(Sized(5)))
print('bool from len', bool(Sized(0)))
print('bool from len2', bool(Sized(3)))

# __getitem__ and __setitem__ and __delitem__
class DictLike:
    def __init__(self):
        self.data = {}
    def __getitem__(self, key):
        return self.data[key]
    def __setitem__(self, key, value):
        self.data[key] = value
    def __delitem__(self, key):
        del self.data[key]
dl = DictLike()
dl['a'] = 1
dl['b'] = 2
print('getitem', dl['a'])
print('getitem2', dl['b'])
del dl['a']
err('delitem missing', lambda: dl['a'])

# __contains__
class Contains2:
    def __init__(self, items):
        self.items = items
    def __contains__(self, item):
        return item in self.items
c = Contains2([1, 2, 3])
print('contains', 2 in c)
print('not contains', 5 in c)

# __iter__ and __next__
class Iterator:
    def __init__(self, data):
        self.data = data
        self.idx = 0
    def __iter__(self):
        return self
    def __next__(self):
        if self.idx >= len(self.data):
            raise StopIteration
        val = self.data[self.idx]
        self.idx += 1
        return val
it = Iterator([10, 20, 30])
print('iter next', next(it))
print('iter next2', next(it))
print('iter list', list(it))

# __reversed__
class Reversible2:
    def __init__(self, data):
        self.data = data
    def __reversed__(self):
        return reversed(self.data)
r = Reversible2([1, 2, 3])
print('reversed', list(reversed(r)))

# __call__
class Callable2:
    def __init__(self, multiplier):
        self.multiplier = multiplier
    def __call__(self, x):
        return x * self.multiplier
c2 = Callable2(3)
print('call', c2(5))
print('callable', callable(c2))

# __getattr__ (only called when normal lookup fails)
class GetAttr:
    def __init__(self):
        self.real = 'real'
    def __getattr__(self, name):
        return f'fallback:{name}'
ga = GetAttr()
print('getattr real', ga.real)
print('getattr fallback', ga.nonexistent)

# __getattribute__ (called for every access)
class GetAttribute:
    def __init__(self):
        self.value = 42
    def __getattribute__(self, name):
        if name == 'value':
            return 'intercepted'
        return super().__getattribute__(name)
gat = GetAttribute()
print('getattribute', gat.value)

# __setattr__
class SetAttr:
    def __init__(self):
        self._data = {}
    def __setattr__(self, name, value):
        if name == '_data':
            super().__setattr__(name, value)
        else:
            self._data[name] = value.upper() if isinstance(value, str) else value
    def __getattr__(self, name):
        return self._data.get(name)
sa = SetAttr()
sa.name = 'hello'
sa.age = 30
print('setattr name', sa.name)
print('setattr age', sa.age)

# __delattr__
class DelAttr:
    def __init__(self):
        self._data = {'a': 1, 'b': 2}
    def __getattr__(self, name):
        return self._data[name]
    def __delattr__(self, name):
        del self._data[name]
da = DelAttr()
print('delattr before', da.a)
del da.a
err('delattr after', lambda: da.a)

# __dir__
class DirCustom:
    def __dir__(self):
        return ['alpha', 'beta', 'gamma']
dc = DirCustom()
print('dir', sorted(dir(dc)))

# __instancecheck__ (metaclass)
class MetaInstance(type):
    def __instancecheck__(cls, instance):
        return hasattr(instance, 'quack')
class Duck(metaclass=MetaInstance):
    pass
class RealDuck:
    def quack(self):
        pass
class NotDuck:
    pass
print('instancecheck duck', isinstance(RealDuck(), Duck))
print('instancecheck not', isinstance(NotDuck(), Duck))

# __subclasscheck__ (metaclass)
class MetaSubclass(type):
    def __subclasscheck__(cls, subclass):
        return hasattr(subclass, 'fly')
class Bird(metaclass=MetaSubclass):
    pass
class RealBird:
    def fly(self):
        pass
class NotBird:
    pass
print('subclasscheck bird', issubclass(RealBird, Bird))
print('subclasscheck not', issubclass(NotBird, Bird))

# arithmetic special methods
class Number2:
    def __init__(self, value):
        self.value = value
    def __add__(self, other):
        return Number2(self.value + other.value)
    def __radd__(self, other):
        return Number2(other + self.value)
    def __sub__(self, other):
        return Number2(self.value - other.value)
    def __rsub__(self, other):
        return Number2(other - self.value)
    def __mul__(self, other):
        return Number2(self.value * other.value)
    def __rmul__(self, other):
        return Number2(other * self.value)
    def __truediv__(self, other):
        return Number2(self.value / other.value)
    def __floordiv__(self, other):
        return Number2(self.value // other.value)
    def __mod__(self, other):
        return Number2(self.value % other.value)
    def __pow__(self, other):
        return Number2(self.value ** other.value)
    def __neg__(self):
        return Number2(-self.value)
    def __pos__(self):
        return Number2(+self.value)
    def __abs__(self):
        return Number2(abs(self.value))
    def __repr__(self):
        return f'N({self.value})'
n1 = Number2(10)
n2 = Number2(3)
print('add', n1 + n2)
print('radd', 5 + n1)
print('sub', n1 - n2)
print('rsub', 5 - n1)
print('mul', n1 * n2)
print('rmul', 5 * n1)
print('truediv', n1 / n2)
print('floordiv', n1 // n2)
print('mod', n1 % n2)
print('pow', n1 ** n2)
print('neg', -n1)
print('pos', +n1)
print('abs', abs(Number2(-5)))

# in-place operators
class InPlace:
    def __init__(self, value):
        self.value = value
    def __iadd__(self, other):
        self.value += other
        return self
    def __isub__(self, other):
        self.value -= other
        return self
    def __imul__(self, other):
        self.value *= other
        return self
    def __repr__(self):
        return f'IP({self.value})'
ip = InPlace(10)
ip += 5
print('iadd', ip)
ip -= 3
print('isub', ip)
ip *= 2
print('imul', ip)

# comparison special methods
class Comparable2:
    def __init__(self, value):
        self.value = value
    def __eq__(self, other):
        return self.value == other.value
    def __ne__(self, other):
        return self.value != other.value
    def __lt__(self, other):
        return self.value < other.value
    def __le__(self, other):
        return self.value <= other.value
    def __gt__(self, other):
        return self.value > other.value
    def __ge__(self, other):
        return self.value >= other.value
c1 = Comparable2(5)
c2 = Comparable2(10)
print('eq', c1 == Comparable2(5))
print('ne', c1 != c2)
print('lt', c1 < c2)
print('le', c1 <= c2)
print('gt', c2 > c1)
print('ge', c2 >= c1)

# bitwise operators
class Bits:
    def __init__(self, value):
        self.value = value
    def __and__(self, other):
        return Bits(self.value & other.value)
    def __or__(self, other):
        return Bits(self.value | other.value)
    def __xor__(self, other):
        return Bits(self.value ^ other.value)
    def __lshift__(self, other):
        return Bits(self.value << other)
    def __rshift__(self, other):
        return Bits(self.value >> other)
    def __invert__(self):
        return Bits(~self.value)
    def __repr__(self):
        return f'B({self.value})'
b1 = Bits(12)
b2 = Bits(10)
print('and', b1 & b2)
print('or', b1 | b2)
print('xor', b1 ^ b2)
print('lshift', b1 << 2)
print('rshift', b1 >> 2)
print('invert', ~b1)

# __hash__
class Hashable2:
    def __init__(self, key):
        self.key = key
    def __hash__(self):
        return hash(self.key)
    def __eq__(self, other):
        return self.key == other.key
h1 = Hashable2('a')
h2 = Hashable2('a')
print('hash eq', hash(h1) == hash(h2))
print('hash set', len({h1, h2}))

# __int__, __float__, __complex__
class Convertible:
    def __init__(self, value):
        self.value = value
    def __int__(self):
        return int(self.value)
    def __float__(self):
        return float(self.value)
    def __complex__(self):
        return complex(self.value, 0)
    def __index__(self):
        return int(self.value)
    def __bool__(self):
        return bool(self.value)
cv = Convertible(42.7)
print('int', int(cv))
print('float', float(cv))
print('complex', complex(cv))
print('index', [0, 1, 2, 3, 4, 42][cv] if int(cv) < 5 else 'skip')
print('bool', bool(cv))
print('bool zero', bool(Convertible(0)))

# __round__, __trunc__, __floor__, __ceil__
class Roundable2:
    def __init__(self, value):
        self.value = value
    def __round__(self, n=None):
        return round(self.value, n) if n is not None else round(self.value)
    def __trunc__(self):
        return int(self.value)
    def __floor__(self):
        return int(self.value // 1)
    def __ceil__(self):
        return -int(-self.value // 1)
r = Roundable2(3.7)
print('round', round(r))
print('round 1', round(r, 1))
print('trunc', r.__trunc__())
print('floor', r.__floor__())
print('ceil', r.__ceil__())

# __enter__ and __exit__
class ContextMgr:
    def __init__(self, name):
        self.name = name
    def __enter__(self):
        print(f'enter:{self.name}')
        return self
    def __exit__(self, exc_type, exc_val, exc_tb):
        print(f'exit:{self.name}')
        return False
with ContextMgr('test') as cm:
    print('inside', cm.name)

# __aenter__ and __aexit__ (async)
class AsyncCtx:
    async def __aenter__(self):
        return 'async_enter'
    async def __aexit__(self, exc_type, exc_val, exc_tb):
        return False
print('async ctx', hasattr(AsyncCtx, '__aenter__'))

# __await__
class Awaitable:
    def __await__(self):
        yield 'awaited'
print('awaitable', hasattr(Awaitable, '__await__'))

# __aiter__ and __anext__
class AsyncIter:
    def __init__(self, data):
        self.data = data
        self.idx = 0
    def __aiter__(self):
        return self
    async def __anext__(self):
        if self.idx >= len(self.data):
            raise StopAsyncIteration
        val = self.data[self.idx]
        self.idx += 1
        return val
print('async iter', hasattr(AsyncIter, '__aiter__'))

# __get__, __set__, __delete__ (descriptor protocol)
class Descriptor2:
    def __get__(self, obj, objtype=None):
        return 'got'
    def __set__(self, obj, value):
        pass
    def __delete__(self, obj):
        pass
print('descriptor', hasattr(Descriptor2, '__get__'))

# __set_name__
class SetName:
    def __set_name__(self, owner, name):
        self.name = name
print('set_name', hasattr(SetName, '__set_name__'))

# __init_subclass__
class InitSub:
    def __init_subclass__(cls, **kwargs):
        super().__init_subclass__(**kwargs)
        cls.initialized = True
class SubInit(InitSub):
    pass
print('init_subclass', SubInit.initialized)

# __subclasses__
class Parent:
    pass
class Child1(Parent):
    pass
class Child2(Parent):
    pass
print('subclasses', sorted([c.__name__ for c in Parent.__subclasses__()]))

# __mro__
print('mro', [c.__name__ for c in Child1.__mro__])

# __bases__
print('bases', [c.__name__ for c in Child1.__bases__])

# __class__
obj = Child1()
print('class', obj.__class__.__name__)

# __dict__
class WithDict2:
    pass
wd = WithDict2()
wd.x = 1
print('dict', wd.__dict__)

# __slots__
class WithSlots:
    __slots__ = ('a', 'b')
ws = WithSlots()
ws.a = 1
print('slots', ws.a)
print('slots no dict', hasattr(ws, '__dict__'))

# __weakref__
class WithWeakref:
    pass
ww = WithWeakref()
print('weakref', hasattr(ww, '__weakref__'))

# __module__
print('module', WithNew.__module__)

# __name__
print('name', WithNew.__name__)

# __qualname__
print('qualname', WithNew.__qualname__)

# __doc__
class Documented2:
    '''Doc string.'''
print('doc', Documented2.__doc__)

# __annotations__
class Annotated:
    x: int
    y: str
print('annotations', sorted(Annotated.__annotations__.keys()))

# __match_args__ (3.10+)
class Point3D:
    __match_args__ = ('x', 'y', 'z')
    def __init__(self, x, y, z):
        self.x = x
        self.y = y
        self.z = z
print('match_args', Point3D.__match_args__)

# __type_params__ (3.12+)
class Generic:
    pass
print('type_params', hasattr(Generic, '__type_params__'))

# final special methods test
class FinalSpecial:
    def __init__(self, value):
        self.value = value
    def __repr__(self):
        return f'Final({self.value})'
    def __str__(self):
        return f'Final value={self.value}'
    def __eq__(self, other):
        return self.value == other.value
    def __hash__(self):
        return hash(self.value)
    def __bool__(self):
        return self.value != 0
    def __len__(self):
        return abs(self.value)
    def __call__(self):
        return self.value
fs = FinalSpecial(42)
print('final repr', repr(fs))
print('final str', str(fs))
print('final eq', fs == FinalSpecial(42))
print('final hash', hash(fs) == hash(FinalSpecial(42)))
print('final bool', bool(fs))
print('final bool zero', bool(FinalSpecial(0)))
print('final len', len(fs))
print('final call', fs())
print('final callable', callable(fs))
# more special methods
class MoreSpecial:
    def __init__(self, value):
        self.value = value
    def __getitem__(self, key):
        return self.value[key]
    def __setitem__(self, key, val):
        self.value[key] = val
    def __delitem__(self, key):
        del self.value[key]
    def __contains__(self, item):
        return item in self.value
    def __iter__(self):
        return iter(self.value)
    def __len__(self):
        return len(self.value)
    def __reversed__(self):
        return reversed(self.value)
ms = MoreSpecial([1, 2, 3])
print('ms getitem', ms[0])
ms[0] = 10
print('ms setitem', ms[0])
print('ms contains', 2 in ms)
print('ms iter', list(ms))
print('ms len', len(ms))
print('ms reversed', list(reversed(ms)))
del ms[0]
print('ms delitem', list(ms))

# __missing__ for dict subclass
class MissingDict(dict):
    def __missing__(self, key):
        return f'missing:{key}'
md = MissingDict()
print('missing', md['nonexistent'])
md['exists'] = 42
print('not missing', md['exists'])

# __reduce__ and __reduce_ex__
class Reducible:
    def __init__(self, value):
        self.value = value
    def __reduce__(self):
        return (Reducible, (self.value,))
r = Reducible(42)
print('reduce', r.__reduce__())

# __getstate__ and __setstate__
class Stateful:
    def __init__(self, value):
        self.value = value
    def __getstate__(self):
        return {'value': self.value}
    def __setstate__(self, state):
        self.value = state['value']
st = Stateful(42)
print('getstate', st.__getstate__())
st2 = Stateful(0)
st2.__setstate__({'value': 99})
print('setstate', st2.value)

# __copy__ and __deepcopy__ (manual test)
class Copyable:
    def __init__(self, value):
        self.value = value
    def __copy__(self):
        return Copyable(self.value)
    def __deepcopy__(self, memo):
        return Copyable(list(self.value))
c = Copyable([1, 2])
c2 = c.__copy__()
print('copy', c2.value is c.value)
c3 = c.__deepcopy__({})
print('deepcopy', c3.value is c.value)

# __bytes__
class ByteConvertible:
    def __bytes__(self):
        return b'converted'
bc = ByteConvertible()
print('bytes', bytes(bc))

# __fspath__ (path-like)
class PathLike:
    def __fspath__(self):
        return '/tmp/test'
pl = PathLike()
print('fspath', pl.__fspath__())

# __index__ for sequence indexing
class Indexable2:
    def __init__(self, idx):
        self.idx = idx
    def __index__(self):
        return self.idx
idx_obj = Indexable2(2)
print('index', [10, 20, 30, 40][idx_obj])

# __round__ with ndigits
class Roundable3:
    def __init__(self, value):
        self.value = value
    def __round__(self, n=None):
        if n is None:
            return round(self.value)
        return round(self.value, n)
r3 = Roundable3(3.14159)
print('round none', round(r3))
print('round 2', round(r3, 2))
print('round 0', round(r3, 0))

# __format__ with nested spec
class NestedFormat:
    def __init__(self, value):
        self.value = value
    def __format__(self, spec):
        return format(self.value, spec)
nf = NestedFormat(42)
print('nested format', format(nf, '05d'))
print('nested format2', f'{nf:>10}')

# __sizeof__
class Sized2:
    def __sizeof__(self):
        return 100
sz = Sized2()
print('sizeof', sz.__sizeof__())

# __dir__ with default
class DirDefault:
    def __dir__(self):
        return sorted(set(super().__dir__()) | {'custom1', 'custom2'})
dd = DirDefault()
print('dir default has custom', 'custom1' in dir(dd))

# __class__ assignment
class ClassA:
    pass
class ClassB:
    pass
ca = ClassA()
print('class before', ca.__class__.__name__)
ca.__class__ = ClassB
print('class after', ca.__class__.__name__)

# __doc__ modification
class DocMod:
    pass
DocMod.__doc__ = 'Modified doc'
print('doc mod', DocMod.__doc__)

# __name__ modification
class NameMod:
    pass
NameMod.__name__ = 'Renamed'
print('name mod', NameMod.__name__)

# __qualname__ modification
class QualMod:
    pass
QualMod.__qualname__ = 'Custom.QualName'
print('qualname mod', QualMod.__qualname__)

# __module__ modification
class ModuleMod:
    pass
ModuleMod.__module__ = 'custom_module'
print('module mod', ModuleMod.__module__)

# __dict__ modification
class DictMod:
    pass
DictMod.new_attr = 'added'
print('dict mod', DictMod.new_attr)

# __bases__ modification (limited)
class BaseMod:
    pass
class DerivedMod(BaseMod):
    pass
print('bases mod', [b.__name__ for b in DerivedMod.__bases__])

# __mro__ access
class MroAccess:
    pass
print('mro access', [c.__name__ for c in MroAccess.__mro__])

# __subclasses__ access
class SubAccess:
    pass
class SubAccessChild(SubAccess):
    pass
print('subclasses access', [c.__name__ for c in SubAccess.__subclasses__()])

# __init_subclass__ with kwargs
class InitSubKwargs:
    def __init_subclass__(cls, option=None, **kwargs):
        super().__init_subclass__(**kwargs)
        cls.option = option
class InitSubKwargsChild(InitSubKwargs, option='value'):
    pass
print('init subclass kwargs', InitSubKwargsChild.option)

# __set_name__ on descriptor
class SetNameDesc:
    def __set_name__(self, owner, name):
        self.owner = owner
        self.name = name
    def __get__(self, obj, objtype=None):
        return f'{self.owner.__name__}.{self.name}'
class SetNameOwner:
    attr = SetNameDesc()
print('set name', SetNameOwner.attr)

# final special methods
class FinalSpecial2:
    def __init__(self, data):
        self.data = data
    def __repr__(self):
        return f'Final2({self.data})'
    def __str__(self):
        return str(self.data)
    def __format__(self, spec):
        return format(self.data, spec)
    def __bool__(self):
        return bool(self.data)
    def __len__(self):
        return len(self.data)
    def __getitem__(self, key):
        return self.data[key]
    def __setitem__(self, key, value):
        self.data[key] = value
    def __delitem__(self, key):
        del self.data[key]
    def __contains__(self, item):
        return item in self.data
    def __iter__(self):
        return iter(self.data)
    def __reversed__(self):
        return reversed(self.data)
    def __eq__(self, other):
        return self.data == other.data
    def __ne__(self, other):
        return self.data != other.data
    def __hash__(self):
        return hash(tuple(self.data))
fs2 = FinalSpecial2([1, 2, 3])
print('final2 repr', repr(fs2))
print('final2 str', str(fs2))
print('final2 format', format(fs2, ''))
print('final2 bool', bool(fs2))
print('final2 len', len(fs2))
print('final2 getitem', fs2[0])
fs2[0] = 10
print('final2 setitem', fs2[0])
print('final2 contains', 2 in fs2)
print('final2 iter', list(fs2))
print('final2 reversed', list(reversed(fs2)))
print('final2 eq', fs2 == FinalSpecial2([10, 2, 3]))
print('final2 ne', fs2 != FinalSpecial2([1, 2, 3]))
del fs2[0]
print('final2 delitem', list(fs2))
