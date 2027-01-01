def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# class basics
class Simple:
    pass
s = Simple()
print('instance', type(s).__name__)
print('class', Simple.__name__)

# class with attributes
class Point:
    x = 0
    y = 0
p = Point()
print('class attr x', p.x)
print('class attr y', p.y)
p.x = 10
print('instance attr', p.x)
print('class attr unchanged', Point.x)

# __init__
class Person:
    def __init__(self, name, age):
        self.name = name
        self.age = age
per = Person('Alice', 30)
print('init name', per.name)
print('init age', per.age)

# __init__ with defaults
class Config:
    def __init__(self, host='localhost', port=8080):
        self.host = host
        self.port = port
c1 = Config()
print('default host', c1.host)
print('default port', c1.port)
c2 = Config('example.com', 443)
print('custom host', c2.host)
print('custom port', c2.port)

# instance methods
class Calculator:
    def __init__(self, value=0):
        self.value = value
    def add(self, x):
        self.value += x
        return self.value
    def get(self):
        return self.value
calc = Calculator(10)
print('calc add', calc.add(5))
print('calc get', calc.get())

# class methods
class MyClass:
    count = 0
    @classmethod
    def increment(cls):
        cls.count += 1
        return cls.count
    @classmethod
    def get_count(cls):
        return cls.count
print('class method', MyClass.increment())
print('class method2', MyClass.increment())
print('class method get', MyClass.get_count())

# static methods
class MathUtils:
    @staticmethod
    def add(a, b):
        return a + b
    @staticmethod
    def multiply(a, b):
        return a * b
print('static add', MathUtils.add(3, 4))
print('static mul', MathUtils.multiply(3, 4))

# property
class Temperature:
    def __init__(self, celsius):
        self._celsius = celsius
    @property
    def celsius(self):
        return self._celsius
    @celsius.setter
    def celsius(self, value):
        self._celsius = value
    @property
    def fahrenheit(self):
        return self._celsius * 9/5 + 32
    @fahrenheit.setter
    def fahrenheit(self, value):
        self._celsius = (value - 32) * 5/9
t = Temperature(0)
print('property celsius', t.celsius)
print('property fahrenheit', t.fahrenheit)
t.celsius = 100
print('property set celsius', t.celsius)
print('property set fahrenheit', t.fahrenheit)
t.fahrenheit = 32
print('property set f to c', t.celsius)

# class inheritance
class Animal:
    def __init__(self, name):
        self.name = name
    def speak(self):
        return 'Some sound'
class Dog(Animal):
    def speak(self):
        return 'Woof'
class Cat(Animal):
    def speak(self):
        return 'Meow'
d = Dog('Rex')
c = Cat('Whiskers')
print('dog speak', d.speak())
print('cat speak', c.speak())
print('dog name', d.name)
print('inheritance', isinstance(d, Animal))
print('inheritance2', isinstance(d, Dog))
print('not inheritance', isinstance(d, Cat))

# super()
class A:
    def method(self):
        return 'A'
class B(A):
    def method(self):
        return 'B+' + super().method()
class C(B):
    def method(self):
        return 'C+' + super().method()
obj = C()
print('super chain', obj.method())

# multiple inheritance
class Flyable:
    def fly(self):
        return 'flying'
class Swimmable:
    def swim(self):
        return 'swimming'
class Duck(Animal, Flyable, Swimmable):
    def speak(self):
        return 'Quack'
duck = Duck('Donald')
print('multi speak', duck.speak())
print('multi fly', duck.fly())
print('multi swim', duck.swim())

# MRO
print('mro', [c.__name__ for c in Duck.__mro__])

# class attributes vs instance attributes
class Counter:
    count = 0
    def __init__(self):
        Counter.count += 1
        self.id = Counter.count
c1 = Counter()
c2 = Counter()
c3 = Counter()
print('class counter', Counter.count)
print('instance ids', c1.id, c2.id, c3.id)

# __str__ and __repr__
class Book:
    def __init__(self, title):
        self.title = title
    def __str__(self):
        return f'Book: {self.title}'
    def __repr__(self):
        return f'Book({self.title!r})'
b = Book('Python')
print('str', str(b))
print('repr', repr(b))

# __eq__ and __hash__
class Point2:
    def __init__(self, x, y):
        self.x = x
        self.y = y
    def __eq__(self, other):
        return self.x == other.x and self.y == other.y
    def __hash__(self):
        return hash((self.x, self.y))
p1 = Point2(1, 2)
p2 = Point2(1, 2)
p3 = Point2(3, 4)
print('eq', p1 == p2)
print('ne', p1 == p3)
print('hash eq', hash(p1) == hash(p2))
print('in set', len({p1, p2, p3}))

# __lt__ for ordering
class Version:
    def __init__(self, major, minor):
        self.major = major
        self.minor = minor
    def __lt__(self, other):
        return (self.major, self.minor) < (other.major, other.minor)
    def __repr__(self):
        return f'V{self.major}.{self.minor}'
v1 = Version(1, 0)
v2 = Version(2, 0)
v3 = Version(1, 5)
print('lt', v1 < v2)
print('sorted', sorted([v2, v1, v3]))

# __len__
class Bag:
    def __init__(self):
        self.items = []
    def add(self, x):
        self.items.append(x)
    def __len__(self):
        return len(self.items)
bag = Bag()
print('len empty', len(bag))
bag.add(1)
bag.add(2)
print('len 2', len(bag))

# __getitem__ and __setitem__
class MyList:
    def __init__(self):
        self.data = []
    def __getitem__(self, idx):
        return self.data[idx]
    def __setitem__(self, idx, val):
        self.data[idx] = val
    def append(self, x):
        self.data.append(x)
ml = MyList()
ml.append(10)
ml.append(20)
print('getitem', ml[0])
ml[0] = 99
print('setitem', ml[0])

# __contains__
class Container:
    def __init__(self, items):
        self.items = items
    def __contains__(self, x):
        return x in self.items
cont = Container([1, 2, 3])
print('contains', 2 in cont)
print('not contains', 5 in cont)

# __iter__
class Range:
    def __init__(self, n):
        self.n = n
    def __iter__(self):
        return iter(range(self.n))
r = Range(5)
print('iter', list(r))

# __call__
class Adder:
    def __init__(self, n):
        self.n = n
    def __call__(self, x):
        return x + self.n
add5 = Adder(5)
print('call', add5(10))
print('callable', callable(add5))

# __enter__ and __exit__
class Context:
    def __enter__(self):
        return 'entered'
    def __exit__(self, exc_type, exc_val, exc_tb):
        return False
with Context() as c:
    print('with', c)

# __del__
class Disposable:
    def __init__(self, name):
        self.name = name
    def __del__(self):
        pass
d = Disposable('temp')
print('del created', d.name)
del d

# class attributes access
print('class dict keys', sorted(Simple.__dict__.keys()))

# instance __dict__
class WithDict:
    pass
wd = WithDict()
wd.a = 1
wd.b = 2
print('instance dict', sorted(wd.__dict__.keys()))

# __class__ attribute
print('class attr', wd.__class__.__name__)
print('class is', wd.__class__ is WithDict)

# isinstance and issubclass
print('isinstance', isinstance(wd, WithDict))
print('isinstance obj', isinstance(wd, object))
print('issubclass', issubclass(WithDict, object))
print('not issubclass', issubclass(object, WithDict))

# type()
print('type instance', type(wd).__name__)
print('type class', type(WithDict).__name__)

# class dynamic creation
Dynamic = type('Dynamic', (), {'x': 42, 'get_x': lambda self: self.x})
dyn = Dynamic()
print('dynamic x', dyn.x)
print('dynamic method', dyn.get_x())

# class with __slots__
class Slotted:
    __slots__ = ('a', 'b')
    def __init__(self, a, b):
        self.a = a
        self.b = b
sl = Slotted(1, 2)
print('slots a', sl.a)
print('slots b', sl.b)
err('slots no dict', lambda: sl.__dict__)
err('slots new attr', lambda: setattr(sl, 'c', 3))

# class variable vs instance variable
class ClassVar:
    shared = []
    def __init__(self):
        self.own = []
cv1 = ClassVar()
cv2 = ClassVar()
cv1.shared.append(1)
print('shared list', cv2.shared)
cv1.own.append(1)
print('own list', cv2.own)

# name mangling
class Private:
    __secret = 42
    def get_secret(self):
        return self.__secret
priv = Private()
print('name mangling', priv.get_secret())
print('mangled attr', priv._Private__secret)
err('direct access', lambda: priv.__secret)

# class docstring
class Documented:
    '''This is the class docstring.'''
print('class doc', Documented.__doc__)

# method docstring
class WithMethodDoc:
    def method(self):
        '''Method docstring.'''
print('method doc', WithMethodDoc.method.__doc__)

# __module__
print('module', Simple.__module__)

# __qualname__
class Outer:
    class Inner:
        pass
print('qualname', Outer.Inner.__qualname__)

# __bases__
print('bases', [b.__name__ for b in Dog.__bases__])
print('bases object', [b.__name__ for b in Simple.__bases__])

# __subclasses__
class Base:
    pass
class Sub1(Base):
    pass
class Sub2(Base):
    pass
print('subclasses', sorted([c.__name__ for c in Base.__subclasses__()]))

# class comparison
print('class eq', Simple == Simple)
print('class ne', Simple == WithDict)
print('class is', Simple is Simple)

# class hash
print('class hash', hash(Simple) == hash(Simple))

# class bool
print('class bool', bool(Simple))

# class repr (avoid address)
print('class repr type', type(repr(Simple)).__name__)

# instance repr (avoid address)
print('inst repr type', type(repr(s)).__name__)

# class final
class Final:
    def __init__(self, x):
        self.x = x
    def get(self):
        return self.x
    @classmethod
    def class_method(cls):
        return cls.__name__
    @staticmethod
    def static_method():
        return 'static'
    @property
    def prop(self):
        return self.x * 2
f = Final(21)
print('final get', f.get())
print('final class method', Final.class_method())
print('final static', Final.static_method())
print('final prop', f.prop)
# more class tests
class Rectangle:
    def __init__(self, width, height):
        self.width = width
        self.height = height
    def area(self):
        return self.width * self.height
    def perimeter(self):
        return 2 * (self.width + self.height)
    def __repr__(self):
        return f'Rect({self.width}x{self.height})'
    def __eq__(self, other):
        return self.width == other.width and self.height == other.height

r1 = Rectangle(3, 4)
r2 = Rectangle(3, 4)
r3 = Rectangle(5, 6)
print('rect area', r1.area())
print('rect perimeter', r1.perimeter())
print('rect eq', r1 == r2)
print('rect ne', r1 == r3)

# class with class-level registry
class Registered:
    registry = {}
    def __init_subclass__(cls, **kwargs):
        super().__init_subclass__(**kwargs)
        Registered.registry[cls.__name__] = cls

class RegA(Registered):
    pass
class RegB(Registered):
    pass
print('registry', sorted(Registered.registry.keys()))

# class with __new__
class Singleton:
    _instance = None
    def __new__(cls):
        if cls._instance is None:
            cls._instance = super().__new__(cls)
        return cls._instance
s1 = Singleton()
s2 = Singleton()
print('singleton', s1 is s2)

# class with __init_subclass__
class PluginBase:
    plugins = []
    def __init_subclass__(cls, **kwargs):
        super().__init_subclass__(**kwargs)
        PluginBase.plugins.append(cls.__name__)
class PluginA(PluginBase):
    pass
class PluginB(PluginBase):
    pass
print('plugins', PluginBase.plugins)

# class with descriptive class attribute
class WithClassAttr:
    category = 'test'
    version = 1.0
    tags = ['a', 'b']
print('class attr category', WithClassAttr.category)
print('class attr version', WithClassAttr.version)
print('class attr tags', WithClassAttr.tags)

# instance attribute shadowing class attribute
class Shadow:
    value = 'class'
s = Shadow()
print('shadow class', s.value)
s.value = 'instance'
print('shadow instance', s.value)
print('shadow class unchanged', Shadow.value)

# del instance attribute reveals class attribute
del s.value
print('shadow after del', s.value)

# class with __getattr__
class DynamicAttrs:
    def __getattr__(self, name):
        return f'dynamic:{name}'
da = DynamicAttrs()
print('getattr', da.anything)
print('getattr2', da.something_else)

# class with __setattr__
class TrackedAttrs:
    def __init__(self):
        self._data = {}
    def __setattr__(self, name, value):
        if name == '_data':
            super().__setattr__(name, value)
        else:
            self._data[name] = value
    def __getattr__(self, name):
        return self._data.get(name)
ta = TrackedAttrs()
ta.x = 10
ta.y = 20
print('setattr x', ta.x)
print('setattr y', ta.y)

# class with __delattr__
class DeletableAttrs:
    def __init__(self):
        self._data = {'a': 1, 'b': 2}
    def __getattr__(self, name):
        return self._data[name]
    def __delattr__(self, name):
        del self._data[name]
da2 = DeletableAttrs()
print('delattr before', da2.a)
del da2.a
err('delattr after', lambda: da2.a)

# class with __dir__
class CustomDir:
    def __dir__(self):
        return ['a', 'b', 'c']
cd = CustomDir()
print('dir', sorted(dir(cd)))

# class with __format__
class Formattable:
    def __init__(self, value):
        self.value = value
    def __format__(self, spec):
        return f'[{self.value:{spec}}]'
f = Formattable(42)
print('format', format(f, '05d'))
print('format2', f'{f:>10}')

# class with __bool__
class Truthy:
    def __init__(self, flag):
        self.flag = flag
    def __bool__(self):
        return self.flag
print('bool true', bool(Truthy(True)))
print('bool false', bool(Truthy(False)))

# class with __int__ and __float__
class Number:
    def __init__(self, value):
        self.value = value
    def __int__(self):
        return int(self.value)
    def __float__(self):
        return float(self.value)
    def __index__(self):
        return int(self.value)
n = Number(42.7)
print('int', int(n))
print('float', float(n))

# class with __index__
class Indexable:
    def __init__(self, value):
        self.value = value
    def __index__(self):
        return self.value
idx = Indexable(3)
print('index', [0, 1, 2, 3, 4][idx])

# class with __complex__
class Complexable:
    def __complex__(self):
        return complex(3, 4)
comp = Complexable()
print('complex', complex(comp))

# class with __round__
class Roundable:
    def __init__(self, value):
        self.value = value
    def __round__(self, n=None):
        return round(self.value, n) if n is not None else round(self.value)
rnd = Roundable(3.14159)
print('round', round(rnd))
print('round 2', round(rnd, 2))

# class with __trunc__ (manual implementation)
class Truncatable:
    def __init__(self, value):
        self.value = value
    def __trunc__(self):
        return int(self.value)
trunc = Truncatable(3.7)
print('trunc', trunc.__trunc__())

# class with __floor__ and __ceil__ (manual)
class FloorCeil:
    def __init__(self, value):
        self.value = value
    def __floor__(self):
        return int(self.value // 1)
    def __ceil__(self):
        return -int(-self.value // 1)
fc = FloorCeil(3.2)
print('floor', fc.__floor__())
print('ceil', fc.__ceil__())

# class with arithmetic operators
class Vector:
    def __init__(self, x, y):
        self.x = x
        self.y = y
    def __add__(self, other):
        return Vector(self.x + other.x, self.y + other.y)
    def __sub__(self, other):
        return Vector(self.x - other.x, self.y - other.y)
    def __mul__(self, scalar):
        return Vector(self.x * scalar, self.y * scalar)
    def __rmul__(self, scalar):
        return self.__mul__(scalar)
    def __neg__(self):
        return Vector(-self.x, -self.y)
    def __repr__(self):
        return f'V({self.x},{self.y})'
v1 = Vector(1, 2)
v2 = Vector(3, 4)
print('vec add', v1 + v2)
print('vec sub', v2 - v1)
print('vec mul', v1 * 3)
print('vec rmul', 3 * v1)
print('vec neg', -v1)

# class with comparison operators
class Comparable:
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
c1 = Comparable(5)
c2 = Comparable(10)
print('cmp eq', c1 == c1)
print('cmp ne', c1 != c2)
print('cmp lt', c1 < c2)
print('cmp le', c1 <= c2)
print('cmp gt', c2 > c1)
print('cmp ge', c2 >= c1)

# class with __hash__ and __eq__
class Hashable:
    def __init__(self, key):
        self.key = key
    def __eq__(self, other):
        return self.key == other.key
    def __hash__(self):
        return hash(self.key)
h1 = Hashable('a')
h2 = Hashable('a')
h3 = Hashable('b')
print('hash eq', h1 == h2)
print('hash set', len({h1, h2, h3}))
print('hash dict', {h1: 'value'}[h2])

# class with __contains__
class Contains:
    def __init__(self, items):
        self.items = items
    def __contains__(self, item):
        return item in self.items
cont = Contains([1, 2, 3])
print('contains 2', 2 in cont)
print('contains 5', 5 in cont)

# class with __reversed__
class Reversible:
    def __init__(self, items):
        self.items = items
    def __reversed__(self):
        return reversed(self.items)
rev = Reversible([1, 2, 3])
print('reversed', list(reversed(rev)))

# class with __bytes__
class Byteable:
    def __bytes__(self):
        return b'bytes'
byte_obj = Byteable()
print('bytes', bytes(byte_obj))

# class with __fspath__ (no os import needed for basic test)
# skip this one as it requires os module

# class with metaclass conflict
class MetaA(type):
    pass
class MetaB(type):
    pass
try:
    class Conflict(metaclass=MetaA):
        pass
    class Conflict2(Conflict, metaclass=MetaB):
        pass
    print('metaclass conflict ok')
except TypeError as e:
    print('metaclass conflict', type(e).__name__)

# class with abstract method pattern
class Abstract:
    def method(self):
        raise NotImplementedError('subclass must implement')
class Concrete(Abstract):
    def method(self):
        return 'implemented'
print('abstract concrete', Concrete().method())
err('abstract base', lambda: Abstract().method())

# class with __subclasshook__ (ABC-like pattern)
class BaseHook:
    @classmethod
    def __subclasshook__(cls, subclass):
        return (hasattr(subclass, 'method') and
                callable(subclass.method))
class HasMethod:
    def method(self):
        pass
class NoMethod:
    pass
print('subclasshook yes', issubclass(HasMethod, BaseHook))
print('subclasshook no', issubclass(NoMethod, BaseHook))

# class final tests
class FinalTest:
    class_attr = 'class'
    def __init__(self, x):
        self.x = x
    def method(self):
        return self.x
    @classmethod
    def cm(cls):
        return cls.class_attr
    @staticmethod
    def sm():
        return 'static'
    @property
    def prop(self):
        return self.x * 2
ft = FinalTest(21)
print('final method', ft.method())
print('final cm', FinalTest.cm())
print('final sm', FinalTest.sm())
print('final prop', ft.prop)
print('final class attr', ft.class_attr)
print('final mro', [c.__name__ for c in FinalTest.__mro__])

# even more class tests - need to reach 250+
class Stack:
    def __init__(self):
        self._items = []
    def push(self, x):
        self._items.append(x)
    def pop(self):
        return self._items.pop()
    def peek(self):
        return self._items[-1] if self._items else None
    def __len__(self):
        return len(self._items)
    def __bool__(self):
        return len(self._items) > 0
st = Stack()
print('stack empty', bool(st))
st.push(1)
st.push(2)
st.push(3)
print('stack len', len(st))
print('stack peek', st.peek())
print('stack pop', st.pop())
print('stack len2', len(st))

class Queue:
    def __init__(self):
        self._items = []
    def enqueue(self, x):
        self._items.append(x)
    def dequeue(self):
        return self._items.pop(0)
    def __len__(self):
        return len(self._items)
q = Queue()
q.enqueue(1)
q.enqueue(2)
q.enqueue(3)
print('queue len', len(q))
print('queue dequeue', q.dequeue())
print('queue len2', len(q))

class LinkedList:
    class Node:
        def __init__(self, value, next=None):
            self.value = value
            self.next = next
    def __init__(self):
        self.head = None
    def append(self, value):
        if self.head is None:
            self.head = self.Node(value)
        else:
            current = self.head
            while current.next:
                current = current.next
            current.next = self.Node(value)
    def __iter__(self):
        current = self.head
        while current:
            yield current.value
            current = current.next
    def __len__(self):
        count = 0
        current = self.head
        while current:
            count += 1
            current = current.next
        return count
ll = LinkedList()
ll.append(1)
ll.append(2)
ll.append(3)
print('linkedlist', list(ll))
print('linkedlist len', len(ll))

class TreeNode:
    def __init__(self, value):
        self.value = value
        self.children = []
    def add_child(self, child):
        self.children.append(child)
    def __repr__(self):
        return f'Node({self.value})'
root = TreeNode('root')
child1 = TreeNode('child1')
child2 = TreeNode('child2')
root.add_child(child1)
root.add_child(child2)
print('tree root', root)
print('tree children', root.children)

class Cache:
    def __init__(self, maxsize=100):
        self.maxsize = maxsize
        self._data = {}
    def get(self, key, default=None):
        return self._data.get(key, default)
    def set(self, key, value):
        if len(self._data) >= self.maxsize:
            oldest = next(iter(self._data))
            del self._data[oldest]
        self._data[key] = value
    def __contains__(self, key):
        return key in self._data
    def __len__(self):
        return len(self._data)
cache = Cache(3)
cache.set('a', 1)
cache.set('b', 2)
cache.set('c', 3)
print('cache len', len(cache))
print('cache contains a', 'a' in cache)
cache.set('d', 4)
print('cache len after', len(cache))
print('cache contains a after', 'a' in cache)

class Observable:
    def __init__(self):
        self._observers = []
        self._value = None
    def subscribe(self, fn):
        self._observers.append(fn)
    def unsubscribe(self, fn):
        self._observers.remove(fn)
    def set(self, value):
        self._value = value
        for fn in self._observers:
            fn(value)
    def get(self):
        return self._value
obs = Observable()
results = []
obs.subscribe(lambda v: results.append(f'obs1:{v}'))
obs.subscribe(lambda v: results.append(f'obs2:{v}'))
obs.set(42)
print('observable', results)

class Builder:
    def __init__(self):
        self._parts = []
    def add(self, part):
        self._parts.append(part)
        return self
    def build(self):
        return ''.join(str(p) for p in self._parts)
b = Builder()
result = b.add('Hello').add(' ').add('World').build()
print('builder', result)

class Validator:
    def __init__(self):
        self._rules = []
    def add_rule(self, fn, message):
        self._rules.append((fn, message))
        return self
    def validate(self, value):
        errors = []
        for fn, msg in self._rules:
            if not fn(value):
                errors.append(msg)
        return errors
v = Validator()
v.add_rule(lambda x: x > 0, 'must be positive')
v.add_rule(lambda x: x < 100, 'must be less than 100')
print('validator ok', v.validate(50))
print('validator fail', v.validate(-5))
print('validator fail2', v.validate(150))

class EventEmitter:
    def __init__(self):
        self._handlers = {}
    def on(self, event, handler):
        if event not in self._handlers:
            self._handlers[event] = []
        self._handlers[event].append(handler)
    def off(self, event, handler):
        if event in self._handlers:
            self._handlers[event].remove(handler)
    def emit(self, event, *args):
        for h in self._handlers.get(event, []):
            h(*args)
ee = EventEmitter()
log = []
ee.on('click', lambda x: log.append(f'click:{x}'))
ee.on('click', lambda x: log.append(f'click2:{x}'))
ee.emit('click', 42)
print('emitter', log)

class Proxy:
    def __init__(self, target):
        self._target = target
    def __getattr__(self, name):
        return getattr(self._target, name)
    def __setattr__(self, name, value):
        if name == '_target':
            super().__setattr__(name, value)
        else:
            setattr(self._target, name, value)
class Target:
    def __init__(self):
        self.x = 10
    def method(self):
        return self.x * 2
t = Target()
p = Proxy(t)
print('proxy get', p.x)
print('proxy method', p.method())
p.x = 20
print('proxy set', t.x)

class SingletonMeta(type):
    _instances = {}
    def __call__(cls, *args, **kwargs):
        if cls not in cls._instances:
            cls._instances[cls] = super().__call__(*args, **kwargs)
        return cls._instances[cls]
class Single(metaclass=SingletonMeta):
    pass
s1 = Single()
s2 = Single()
print('singleton meta', s1 is s2)

class Immutable:
    def __init__(self, **kwargs):
        for k, v in kwargs.items():
            object.__setattr__(self, k, v)
    def __setattr__(self, name, value):
        raise AttributeError('immutable')
    def __delattr__(self, name):
        raise AttributeError('immutable')
imm = Immutable(a=1, b=2)
print('immutable a', imm.a)
print('immutable b', imm.b)
err('immutable set', lambda: setattr(imm, 'a', 99))
err('immutable del', lambda: delattr(imm, 'a'))

class LazyProperty:
    def __init__(self, fn):
        self.fn = fn
        self.name = fn.__name__
    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        value = self.fn(obj)
        setattr(obj, self.name, value)
        return value
class WithLazy:
    def __init__(self):
        self.computed = False
    @LazyProperty
    def expensive(self):
        self.computed = True
        return 42
wl = WithLazy()
print('lazy before', wl.computed)
print('lazy value', wl.expensive)
print('lazy after', wl.computed)
print('lazy cached', wl.expensive)

class MultiMethod:
    def __init__(self):
        self._methods = {}
    def register(self, types, fn):
        self._methods[types] = fn
    def __call__(self, obj, *args):
        for types, fn in self._methods.items():
            if isinstance(obj, types):
                return fn(obj, *args)
        raise TypeError('no matching method')
mm = MultiMethod()
mm.register(int, lambda x, y: x + y)
mm.register(str, lambda x, y: x + y)
print('multimethod int', mm(5, 3))
print('multimethod str', mm('a', 'b'))

class ContextManager:
    def __init__(self, name):
        self.name = name
    def __enter__(self):
        return f'enter:{self.name}'
    def __exit__(self, exc_type, exc_val, exc_tb):
        return False
with ContextManager('test') as cm:
    print('context', cm)

class AsyncContextManager:
    async def __aenter__(self):
        return 'async_enter'
    async def __aexit__(self, exc_type, exc_val, exc_tb):
        return False
print('async cm defined', hasattr(AsyncContextManager, '__aenter__'))

class DescriptorOwner:
    class InnerDescriptor:
        def __get__(self, obj, objtype=None):
            return 'inner_desc'
    inner = InnerDescriptor()
do = DescriptorOwner()
print('inner desc', do.inner)

class ClassWithSlots:
    __slots__ = ('x', 'y')
    def __init__(self, x, y):
        self.x = x
        self.y = y
cws = ClassWithSlots(1, 2)
print('slots x', cws.x)
print('slots y', cws.y)
print('slots dict', hasattr(cws, '__dict__'))

class ClassWithDict:
    pass
cwd = ClassWithDict()
cwd.a = 1
print('dict class', hasattr(cwd, '__dict__'))
print('dict keys', sorted(cwd.__dict__.keys()))

class BaseClass:
    base_attr = 'base'
    def base_method(self):
        return 'base_method'
class DerivedClass(BaseClass):
    derived_attr = 'derived'
    def derived_method(self):
        return 'derived_method'
    def base_method(self):
        return 'overridden+' + super().base_method()
dc = DerivedClass()
print('derived base attr', dc.base_attr)
print('derived derived attr', dc.derived_attr)
print('derived base method', dc.base_method())
print('derived derived method', dc.derived_method())

class MixinA:
    def method_a(self):
        return 'A'
class MixinB:
    def method_b(self):
        return 'B'
class Combined(MixinA, MixinB):
    def method_c(self):
        return 'C'
comb = Combined()
print('mixin a', comb.method_a())
print('mixin b', comb.method_b())
print('mixin c', comb.method_c())

class FinalClassTest:
    _instance = None
    def __new__(cls, value):
        if cls._instance is None:
            cls._instance = super().__new__(cls)
            cls._instance.value = value
        return cls._instance
    def get_value(self):
        return self.value
f1 = FinalClassTest(42)
f2 = FinalClassTest(99)
print('final singleton', f1 is f2)
print('final value', f1.get_value())
print('final class name', FinalClassTest.__name__)
print('final module', FinalClassTest.__module__)
print('final qualname', FinalClassTest.__qualname__)
print('final doc', FinalClassTest.__doc__)
print('final dict keys', sorted(k for k in FinalClassTest.__dict__.keys() if not k.startswith('__')))

# final batch of class tests to reach 250+
class Node:
    def __init__(self, value):
        self.value = value
        self.next = None
    def __repr__(self):
        return f'Node({self.value})'
n1 = Node(1)
n2 = Node(2)
n3 = Node(3)
n1.next = n2
n2.next = n3
print('node chain', n1, n1.next, n1.next.next)

class DoublyNode:
    def __init__(self, value):
        self.value = value
        self.prev = None
        self.next = None
dn1 = DoublyNode(1)
dn2 = DoublyNode(2)
dn1.next = dn2
dn2.prev = dn1
print('doubly forward', dn1.next.value)
print('doubly back', dn2.prev.value)

class Graph:
    def __init__(self):
        self.nodes = {}
    def add_node(self, name):
        self.nodes[name] = []
    def add_edge(self, from_node, to_node):
        self.nodes[from_node].append(to_node)
    def neighbors(self, name):
        return self.nodes.get(name, [])
g = Graph()
g.add_node('A')
g.add_node('B')
g.add_node('C')
g.add_edge('A', 'B')
g.add_edge('A', 'C')
g.add_edge('B', 'C')
print('graph A neighbors', g.neighbors('A'))
print('graph B neighbors', g.neighbors('B'))

class BinaryTree:
    def __init__(self, value):
        self.value = value
        self.left = None
        self.right = None
    def insert(self, value):
        if value < self.value:
            if self.left is None:
                self.left = BinaryTree(value)
            else:
                self.left.insert(value)
        else:
            if self.right is None:
                self.right = BinaryTree(value)
            else:
                self.right.insert(value)
    def inorder(self):
        result = []
        if self.left:
            result.extend(self.left.inorder())
        result.append(self.value)
        if self.right:
            result.extend(self.right.inorder())
        return result
bt = BinaryTree(5)
bt.insert(3)
bt.insert(7)
bt.insert(1)
bt.insert(9)
print('bst inorder', bt.inorder())

class PriorityQueue:
    def __init__(self):
        self._items = []
    def push(self, priority, value):
        self._items.append((priority, value))
        self._items.sort(key=lambda x: x[0])
    def pop(self):
        return self._items.pop(0)[1]
    def __len__(self):
        return len(self._items)
pq = PriorityQueue()
pq.push(3, 'low')
pq.push(1, 'high')
pq.push(2, 'medium')
print('pq len', len(pq))
print('pq pop1', pq.pop())
print('pq pop2', pq.pop())
print('pq pop3', pq.pop())

class LRUCache:
    def __init__(self, capacity):
        self.capacity = capacity
        self.cache = {}
        self.order = []
    def get(self, key):
        if key in self.cache:
            self.order.remove(key)
            self.order.append(key)
            return self.cache[key]
        return None
    def put(self, key, value):
        if key in self.cache:
            self.order.remove(key)
        elif len(self.cache) >= self.capacity:
            oldest = self.order.pop(0)
            del self.cache[oldest]
        self.cache[key] = value
        self.order.append(key)
lru = LRUCache(2)
lru.put('a', 1)
lru.put('b', 2)
print('lru get a', lru.get('a'))
lru.put('c', 3)
print('lru get b', lru.get('b'))
print('lru get c', lru.get('c'))

class Trie:
    def __init__(self):
        self.children = {}
        self.is_end = False
    def insert(self, word):
        node = self
        for ch in word:
            if ch not in node.children:
                node.children[ch] = Trie()
            node = node.children[ch]
        node.is_end = True
    def search(self, word):
        node = self
        for ch in word:
            if ch not in node.children:
                return False
            node = node.children[ch]
        return node.is_end
trie = Trie()
trie.insert('hello')
trie.insert('help')
print('trie hello', trie.search('hello'))
print('trie help', trie.search('help'))
print('trie hell', trie.search('hell'))
print('trie world', trie.search('world'))

class UnionFind:
    def __init__(self, n):
        self.parent = list(range(n))
    def find(self, x):
        if self.parent[x] != x:
            self.parent[x] = self.find(self.parent[x])
        return self.parent[x]
    def union(self, x, y):
        px, py = self.find(x), self.find(y)
        if px != py:
            self.parent[px] = py
    def connected(self, x, y):
        return self.find(x) == self.find(y)
uf = UnionFind(5)
uf.union(0, 1)
uf.union(1, 2)
uf.union(3, 4)
print('uf 0-1', uf.connected(0, 1))
print('uf 0-2', uf.connected(0, 2))
print('uf 0-3', uf.connected(0, 3))
print('uf 3-4', uf.connected(3, 4))

class MinHeap:
    def __init__(self):
        self.heap = []
    def push(self, val):
        self.heap.append(val)
        self._sift_up(len(self.heap) - 1)
    def pop(self):
        if not self.heap:
            return None
        self.heap[0], self.heap[-1] = self.heap[-1], self.heap[0]
        result = self.heap.pop()
        self._sift_down(0)
        return result
    def _sift_up(self, idx):
        while idx > 0:
            parent = (idx - 1) // 2
            if self.heap[idx] < self.heap[parent]:
                self.heap[idx], self.heap[parent] = self.heap[parent], self.heap[idx]
                idx = parent
            else:
                break
    def _sift_down(self, idx):
        n = len(self.heap)
        while True:
            smallest = idx
            left = 2 * idx + 1
            right = 2 * idx + 2
            if left < n and self.heap[left] < self.heap[smallest]:
                smallest = left
            if right < n and self.heap[right] < self.heap[smallest]:
                smallest = right
            if smallest == idx:
                break
            self.heap[idx], self.heap[smallest] = self.heap[smallest], self.heap[idx]
            idx = smallest
    def __len__(self):
        return len(self.heap)
mh = MinHeap()
mh.push(5)
mh.push(3)
mh.push(7)
mh.push(1)
print('heap len', len(mh))
print('heap pop1', mh.pop())
print('heap pop2', mh.pop())
print('heap pop3', mh.pop())
print('heap pop4', mh.pop())

class CircularBuffer:
    def __init__(self, capacity):
        self.capacity = capacity
        self.buffer = [None] * capacity
        self.head = 0
        self.tail = 0
        self.size = 0
    def push(self, val):
        self.buffer[self.tail] = val
        self.tail = (self.tail + 1) % self.capacity
        if self.size < self.capacity:
            self.size += 1
        else:
            self.head = (self.head + 1) % self.capacity
    def pop(self):
        if self.size == 0:
            return None
        val = self.buffer[self.head]
        self.head = (self.head + 1) % self.capacity
        self.size -= 1
        return val
    def __len__(self):
        return self.size
cb = CircularBuffer(3)
cb.push(1)
cb.push(2)
cb.push(3)
print('cb len', len(cb))
cb.push(4)
print('cb len overflow', len(cb))
print('cb pop1', cb.pop())
print('cb pop2', cb.pop())
print('cb pop3', cb.pop())

class BloomFilter:
    def __init__(self, size, hash_count):
        self.size = size
        self.hash_count = hash_count
        self.bits = [False] * size
    def _hashes(self, item):
        h1 = hash(item) % self.size
        h2 = hash(str(item)) % self.size
        return [(h1 + i * h2) % self.size for i in range(self.hash_count)]
    def add(self, item):
        for h in self._hashes(item):
            self.bits[h] = True
    def contains(self, item):
        return all(self.bits[h] for h in self._hashes(item))
bf = BloomFilter(100, 3)
bf.add('hello')
bf.add('world')
print('bf hello', bf.contains('hello'))
print('bf world', bf.contains('world'))
print('bf test', bf.contains('test'))

class FinalFinalClass:
    '''Final test class with documentation.'''
    class_attr = 'value'
    def __init__(self, x, y=0):
        self.x = x
        self.y = y
    def method(self):
        return self.x + self.y
    @classmethod
    def class_method(cls):
        return cls.class_attr
    @staticmethod
    def static_method():
        return 'static'
    @property
    def prop(self):
        return self.x * self.y
ffc = FinalFinalClass(6, 7)
print('ffc method', ffc.method())
print('ffc class method', FinalFinalClass.class_method())
print('ffc static', FinalFinalClass.static_method())
print('ffc prop', ffc.prop)
print('ffc doc', FinalFinalClass.__doc__)
print('ffc name', FinalFinalClass.__name__)
print('ffc qualname', FinalFinalClass.__qualname__)
print('ffc module', FinalFinalClass.__module__)
print('ffc dict', sorted(k for k in FinalFinalClass.__dict__ if not k.startswith('__')))
print('ffc mro', [c.__name__ for c in FinalFinalClass.__mro__])
print('ffc bases', [c.__name__ for c in FinalFinalClass.__bases__])
print('ffc instance dict', sorted(ffc.__dict__.keys()))
print('ffc isinstance', isinstance(ffc, FinalFinalClass))
print('ffc isinstance obj', isinstance(ffc, object))
print('ffc issubclass', issubclass(FinalFinalClass, object))
print('ffc type', type(ffc).__name__)
print('ffc type class', type(FinalFinalClass).__name__)
print('ffc callable', callable(ffc))
print('ffc callable class', callable(FinalFinalClass))
print('ffc bool', bool(ffc))
print('ffc hash', hash(ffc) == hash(ffc))
print('ffc eq self', ffc == ffc)
print('ffc ne self', ffc != ffc)
