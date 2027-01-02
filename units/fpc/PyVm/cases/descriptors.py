def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# descriptor protocol basics
class Descriptor:
    def __get__(self, obj, objtype=None):
        if obj is None:
            return 'get:class'
        return 'get:instance'
    def __set__(self, obj, value):
        pass
    def __delete__(self, obj):
        pass

class WithDesc:
    attr = Descriptor()

w = WithDesc()
print('desc get', w.attr)
print('desc class get', WithDesc.attr)

# data descriptor (has __set__)
class DataDesc:
    def __get__(self, obj, objtype=None):
        return obj._value if obj else self
    def __set__(self, obj, value):
        obj._value = value * 2

class WithData:
    attr = DataDesc()
    def __init__(self):
        self._value = 0

wd = WithData()
print('data get', wd.attr)
wd.attr = 21
print('data set', wd.attr)
print('data underlying', wd._value)

# non-data descriptor (only __get__)
class NonDataDesc:
    def __get__(self, obj, objtype=None):
        return 'non-data'

class WithNonData:
    attr = NonDataDesc()

wnd = WithNonData()
print('nondata get', wnd.attr)
wnd.attr = 'instance'
print('nondata override', wnd.attr)

# property is a data descriptor
class WithProp:
    def __init__(self):
        self._x = 0
    @property
    def x(self):
        return self._x
    @x.setter
    def x(self, value):
        self._x = value

wp = WithProp()
print('prop get', wp.x)
wp.x = 42
print('prop set', wp.x)

# classmethod is a non-data descriptor
class WithClassMethod:
    @classmethod
    def cm(cls):
        return cls.__name__
print('classmethod', WithClassMethod.cm())

# staticmethod is a non-data descriptor
class WithStaticMethod:
    @staticmethod
    def sm():
        return 'static'
print('staticmethod', WithStaticMethod.sm())

# descriptor __get__ with None obj
class SimpleDesc:
    def __get__(self, obj, objtype=None):
        if obj is None:
            return f'class:{objtype.__name__}'
        return f'instance:{obj.__class__.__name__}'

class WithSimple:
    attr = SimpleDesc()

print('desc class access', WithSimple.attr)
ws = WithSimple()
print('desc instance access', ws.attr)

# descriptor storing per-instance data
class PerInstance:
    def __init__(self):
        self.data = {}
    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        return self.data.get(obj, 0)
    def __set__(self, obj, value):
        self.data[obj] = value

class WithPerInstance:
    attr = PerInstance()

wpi1 = WithPerInstance()
wpi2 = WithPerInstance()
wpi1.attr = 10
wpi2.attr = 20
print('per instance 1', wpi1.attr)
print('per instance 2', wpi2.attr)

# descriptor __set_name__
class NamedDesc:
    def __set_name__(self, owner, name):
        self.name = name
        self.owner = owner
    def __get__(self, obj, objtype=None):
        return f'{self.owner.__name__}.{self.name}'

class WithNamed:
    my_attr = NamedDesc()

print('set_name', WithNamed.my_attr)

# descriptor __delete__
class Deletable:
    def __get__(self, obj, objtype=None):
        return getattr(obj, '_val', 'default')
    def __set__(self, obj, value):
        obj._val = value
    def __delete__(self, obj):
        if hasattr(obj, '_val'):
            del obj._val

class WithDeletable:
    attr = Deletable()

wdel = WithDeletable()
print('delete default', wdel.attr)
wdel.attr = 42
print('delete set', wdel.attr)
del wdel.attr
print('delete after', wdel.attr)

# descriptor priority: data > instance > non-data > class
class Priority:
    def __get__(self, obj, objtype=None):
        return 'descriptor'
    def __set__(self, obj, value):
        pass

class WithPriority:
    attr = Priority()

wp2 = WithPriority()
wp2.__dict__['attr'] = 'instance'
print('data desc priority', wp2.attr)

# non-data descriptor priority
class NonDataPriority:
    def __get__(self, obj, objtype=None):
        return 'descriptor'

class WithNonDataPriority:
    attr = NonDataPriority()

wnp = WithNonDataPriority()
wnp.__dict__['attr'] = 'instance'
print('nondata desc priority', wnp.attr)

# descriptor with __get__ only called on attribute access
class CountingDesc:
    def __init__(self):
        self.count = 0
    def __get__(self, obj, objtype=None):
        self.count += 1
        return self.count

class WithCounting:
    attr = CountingDesc()

wc = WithCounting()
print('counting 1', wc.attr)
print('counting 2', wc.attr)
print('counting 3', wc.attr)

# descriptor inheritance
class BaseDesc:
    def __get__(self, obj, objtype=None):
        return 'base'

class ChildDesc(BaseDesc):
    def __get__(self, obj, objtype=None):
        return 'child+' + super().__get__(obj, objtype)

class WithInheritDesc:
    attr = ChildDesc()

print('desc inheritance', WithInheritDesc().attr)

# multiple descriptors
class MultiDesc:
    def __init__(self, name):
        self.name = name
    def __get__(self, obj, objtype=None):
        if obj is None:
            return f'{self.name}:class'
        return f'{self.name}:instance'

class WithMulti:
    a = MultiDesc('A')
    b = MultiDesc('B')

wm = WithMulti()
print('multi a', wm.a)
print('multi b', wm.b)

# descriptor as class attribute access
class ClassAccessDesc:
    def __get__(self, obj, objtype=None):
        if obj is None:
            return 'class-access'
        return 'instance-access'

class WithClassAccess:
    attr = ClassAccessDesc()

print('class access desc', WithClassAccess.attr)
print('instance access desc', WithClassAccess().attr)

# descriptor __set__ validation
class Validated:
    def __get__(self, obj, objtype=None):
        return obj._val
    def __set__(self, obj, value):
        if value < 0:
            raise ValueError('negative not allowed')
        obj._val = value

class WithValidated:
    attr = Validated()
    def __init__(self):
        self._val = 0

wv = WithValidated()
wv.attr = 10
print('validated ok', wv.attr)
err('validated fail', lambda: setattr(wv, 'attr', -5))

# descriptor with type checking
class Typed:
    def __init__(self, type_):
        self.type = type_
    def __get__(self, obj, objtype=None):
        return obj._val
    def __set__(self, obj, value):
        if not isinstance(value, self.type):
            raise TypeError(f'expected {self.type.__name__}')
        obj._val = value

class WithTyped:
    attr = Typed(int)
    def __init__(self):
        self._val = 0

wt = WithTyped()
wt.attr = 42
print('typed ok', wt.attr)
err('typed fail', lambda: setattr(wt, 'attr', 'string'))

# descriptor __delete__ error
class NoDelete:
    def __get__(self, obj, objtype=None):
        return 42
    def __set__(self, obj, value):
        pass

class WithNoDelete:
    attr = NoDelete()

wnd2 = WithNoDelete()
err('no delete', lambda: delattr(wnd2, 'attr'))

# descriptor __set__ error
class NoSet:
    def __get__(self, obj, objtype=None):
        return 42

class WithNoSet:
    attr = NoSet()

wns = WithNoSet()
wns.attr = 99
print('no set allows instance', wns.attr)

# descriptor lookup order
class LookupDesc:
    def __get__(self, obj, objtype=None):
        return 'desc'

class WithLookup:
    attr = LookupDesc()

wl = WithLookup()
print('lookup 1', wl.attr)
wl.__dict__['attr'] = 'instance'
print('lookup 2 nondata', wl.attr)

# data descriptor lookup order
class DataLookup:
    def __get__(self, obj, objtype=None):
        return 'desc'
    def __set__(self, obj, value):
        pass

class WithDataLookup:
    attr = DataLookup()

wdl = WithDataLookup()
print('data lookup 1', wdl.attr)
wdl.__dict__['attr'] = 'instance'
print('data lookup 2', wdl.attr)

# descriptor with __get__ raising
class RaisingDesc:
    def __get__(self, obj, objtype=None):
        raise AttributeError('custom error')

class WithRaising:
    attr = RaisingDesc()

wr = WithRaising()
err('raising desc', lambda: wr.attr)

# descriptor __set_name__ called once
class SetNameCounter:
    count = 0
    def __set_name__(self, owner, name):
        SetNameCounter.count += 1
        self.name = name

class WithSetName:
    a = SetNameCounter()
    b = SetNameCounter()

print('set_name count', SetNameCounter.count)

# descriptor with __set_name__ and __get__
class FullDesc:
    def __set_name__(self, owner, name):
        self.name = name
        self.owner = owner
    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        return f'{self.owner.__name__}.{self.name}={obj.__dict__.get("_" + self.name, "unset")}'
    def __set__(self, obj, value):
        obj.__dict__['_' + self.name] = value

class WithFull:
    x = FullDesc()
    y = FullDesc()

wf = WithFull()
print('full desc unset', wf.x)
wf.x = 10
wf.y = 20
print('full desc x', wf.x)
print('full desc y', wf.y)

# descriptor final
class FinalDesc:
    def __set_name__(self, owner, name):
        self.name = '_' + name
    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        return getattr(obj, self.name, None)
    def __set__(self, obj, value):
        setattr(obj, self.name, value)
    def __delete__(self, obj):
        if hasattr(obj, self.name):
            delattr(obj, self.name)

class FinalClass:
    value = FinalDesc()

fc = FinalClass()
print('final unset', fc.value)
fc.value = 42
print('final set', fc.value)
del fc.value
print('final deleted', fc.value)
# more descriptor tests
class TypedDesc:
    def __init__(self, name, type_):
        self.name = name
        self.type = type_
    def __set_name__(self, owner, name):
        self.name = name
    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        return obj.__dict__.get(self.name)
    def __set__(self, obj, value):
        if not isinstance(value, self.type):
            raise TypeError(f'{self.name} must be {self.type.__name__}')
        obj.__dict__[self.name] = value

class TypedClass:
    x = TypedDesc('x', int)
    y = TypedDesc('y', str)

tc = TypedClass()
tc.x = 42
tc.y = 'hello'
print('typed x', tc.x)
print('typed y', tc.y)
err('typed wrong type', lambda: setattr(tc, 'x', 'string'))

# descriptor with default value
class DefaultDesc:
    def __init__(self, default):
        self.default = default
    def __set_name__(self, owner, name):
        self.name = name
    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        return obj.__dict__.get(self.name, self.default)
    def __set__(self, obj, value):
        obj.__dict__[self.name] = value

class WithDefault:
    a = DefaultDesc(0)
    b = DefaultDesc('default')
    c = DefaultDesc([])

wd2 = WithDefault()
print('default a', wd2.a)
print('default b', wd2.b)
print('default c', wd2.c)
wd2.a = 10
print('default a set', wd2.a)

# descriptor with validation
class RangeDesc:
    def __init__(self, min_val, max_val):
        self.min = min_val
        self.max = max_val
    def __set_name__(self, owner, name):
        self.name = name
    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        return obj.__dict__.get(self.name, self.min)
    def __set__(self, obj, value):
        if not (self.min <= value <= self.max):
            raise ValueError(f'{self.name} must be in [{self.min}, {self.max}]')
        obj.__dict__[self.name] = value

class WithRange:
    age = RangeDesc(0, 150)
    score = RangeDesc(0, 100)

wr2 = WithRange()
wr2.age = 25
wr2.score = 95
print('range age', wr2.age)
print('range score', wr2.score)
err('range too low', lambda: setattr(wr2, 'age', -1))
err('range too high', lambda: setattr(wr2, 'score', 101))

# descriptor with logging
class LoggingDesc:
    def __init__(self):
        self.log = []
    def __set_name__(self, owner, name):
        self.name = name
    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        self.log.append(f'get:{self.name}')
        return obj.__dict__.get(self.name)
    def __set__(self, obj, value):
        self.log.append(f'set:{self.name}={value}')
        obj.__dict__[self.name] = value

class WithLogging:
    x = LoggingDesc()
    y = LoggingDesc()

wl2 = WithLogging()
wl2.x = 10
wl2.y = 20
_ = wl2.x
_ = wl2.y
print('logging x', WithLogging.x.log)
print('logging y', WithLogging.y.log)

# descriptor with caching
class CachedDesc:
    def __init__(self, func):
        self.func = func
    def __set_name__(self, owner, name):
        self.name = name
    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        cache_name = '_cached_' + self.name
        if cache_name not in obj.__dict__:
            obj.__dict__[cache_name] = self.func(obj)
        return obj.__dict__[cache_name]

class WithCached:
    def __init__(self, x):
        self.x = x
        self.call_count = 0
    @CachedDesc
    def expensive(self):
        self.call_count += 1
        return self.x * 2

wc2 = WithCached(21)
print('cached 1', wc2.expensive)
print('cached 2', wc2.expensive)
print('cached count', wc2.call_count)

# descriptor with __delete__
class DeletableDesc:
    def __set_name__(self, owner, name):
        self.name = name
    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        return obj.__dict__.get(self.name, 'unset')
    def __set__(self, obj, value):
        obj.__dict__[self.name] = value
    def __delete__(self, obj):
        obj.__dict__.pop(self.name, None)

class WithDeletableDesc:
    attr = DeletableDesc()

wdd = WithDeletableDesc()
print('deletable unset', wdd.attr)
wdd.attr = 42
print('deletable set', wdd.attr)
del wdd.attr
print('deletable deleted', wdd.attr)

# non-data descriptor (only __get__)
class NonDataOnly:
    def __get__(self, obj, objtype=None):
        if obj is None:
            return 'class'
        return 'instance'

class WithNonDataOnly:
    attr = NonDataOnly()

wnDO = WithNonDataOnly()
print('nondata only class', WithNonDataOnly.attr)
print('nondata only inst', wnDO.attr)
wnDO.attr = 'overridden'
print('nondata only override', wnDO.attr)

# data descriptor (has __set__)
class DataOnly:
    def __get__(self, obj, objtype=None):
        if obj is None:
            return 'class'
        return 'instance'
    def __set__(self, obj, value):
        pass

class WithDataOnly:
    attr = DataOnly()

wDO = WithDataOnly()
print('data only class', WithDataOnly.attr)
print('data only inst', wDO.attr)
wDO.attr = 'overridden'
print('data only no override', wDO.attr)

# descriptor inheritance
class BaseDescriptor:
    def __get__(self, obj, objtype=None):
        return 'base'

class DerivedDescriptor(BaseDescriptor):
    def __get__(self, obj, objtype=None):
        return 'derived>' + super().__get__(obj, objtype)

class WithDescInherit:
    attr = DerivedDescriptor()

print('desc inherit', WithDescInherit().attr)

# descriptor with __set_name__ receiving owner
class OwnerAware:
    def __set_name__(self, owner, name):
        self.owner = owner
        self.name = name
    def __get__(self, obj, objtype=None):
        if obj is None:
            return f'{self.owner.__name__}.{self.name}'
        return f'instance of {self.owner.__name__}.{self.name}'

class WithOwnerAware:
    attr = OwnerAware()

print('owner aware class', WithOwnerAware.attr)
print('owner aware inst', WithOwnerAware().attr)

# multiple descriptors on same class
class MultiDesc2:
    def __init__(self, prefix):
        self.prefix = prefix
    def __set_name__(self, owner, name):
        self.name = name
    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        return f'{self.prefix}:{self.name}'

class WithMultiDesc:
    a = MultiDesc2('first')
    b = MultiDesc2('second')
    c = MultiDesc2('third')

wmd = WithMultiDesc()
print('multi desc a', wmd.a)
print('multi desc b', wmd.b)
print('multi desc c', wmd.c)

# descriptor with property-like behavior
class PropertyLike:
    def __init__(self, fget=None, fset=None, fdel=None):
        self.fget = fget
        self.fset = fset
        self.fdel = fdel
    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        if self.fget is None:
            raise AttributeError('unreadable')
        return self.fget(obj)
    def __set__(self, obj, value):
        if self.fset is None:
            raise AttributeError('cannot set')
        self.fset(obj, value)
    def __delete__(self, obj):
        if self.fdel is None:
            raise AttributeError('cannot delete')
        self.fdel(obj)
    def setter(self, fset):
        return PropertyLike(self.fget, fset, self.fdel)
    def deleter(self, fdel):
        return PropertyLike(self.fget, self.fset, fdel)

class WithPropertyLike:
    def __init__(self):
        self._x = 0
    @PropertyLike
    def x(self):
        return self._x
    @x.setter
    def x(self, value):
        self._x = value * 2

wpl = WithPropertyLike()
wpl.x = 21
print('property like', wpl.x)

# descriptor final test
class FinalDescriptor:
    def __set_name__(self, owner, name):
        self.name = '_' + name
        self.public_name = name
    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        return getattr(obj, self.name, f'unset:{self.public_name}')
    def __set__(self, obj, value):
        setattr(obj, self.name, value)
    def __delete__(self, obj):
        if hasattr(obj, self.name):
            delattr(obj, self.name)

class FinalDescClass:
    value = FinalDescriptor()
    count = FinalDescriptor()

fdc = FinalDescClass()
print('final desc unset', fdc.value)
fdc.value = 42
fdc.count = 10
print('final desc set', fdc.value)
print('final desc count', fdc.count)
del fdc.value
print('final desc deleted', fdc.value)
print('final desc count still', fdc.count)

# even more descriptor tests
class ValidatedDesc:
    def __init__(self, validator, message):
        self.validator = validator
        self.message = message
    def __set_name__(self, owner, name):
        self.name = name
    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        return obj.__dict__.get(self.name)
    def __set__(self, obj, value):
        if not self.validator(value):
            raise ValueError(f'{self.name}: {self.message}')
        obj.__dict__[self.name] = value

class ValidatedClass:
    email = ValidatedDesc(lambda x: '@' in x, 'must contain @')
    age = ValidatedDesc(lambda x: 0 <= x <= 150, 'must be 0-150')
    name = ValidatedDesc(lambda x: len(x) > 0, 'must not be empty')

vc = ValidatedClass()
vc.email = 'test@example.com'
vc.age = 25
vc.name = 'Alice'
print('validated email', vc.email)
print('validated age', vc.age)
print('validated name', vc.name)
err('validated bad email', lambda: setattr(vc, 'email', 'invalid'))
err('validated bad age', lambda: setattr(vc, 'age', 200))
err('validated empty name', lambda: setattr(vc, 'name', ''))

# descriptor with transformation
class TransformDesc:
    def __init__(self, transform):
        self.transform = transform
    def __set_name__(self, owner, name):
        self.name = name
    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        return obj.__dict__.get(self.name)
    def __set__(self, obj, value):
        obj.__dict__[self.name] = self.transform(value)

class TransformClass:
    upper = TransformDesc(str.upper)
    lower = TransformDesc(str.lower)
    double = TransformDesc(lambda x: x * 2)

tcl = TransformClass()
tcl.upper = 'hello'
tcl.lower = 'WORLD'
tcl.double = 21
print('transform upper', tcl.upper)
print('transform lower', tcl.lower)
print('transform double', tcl.double)

# descriptor with __set_name__ storing owner reference
class OwnerRefDesc:
    def __set_name__(self, owner, name):
        self.owner = owner
        self.name = name
    def __get__(self, obj, objtype=None):
        if obj is None:
            return f'{self.owner.__name__}.{self.name}'
        return f'instance.{self.name}'

class OwnerRefClass:
    attr1 = OwnerRefDesc()
    attr2 = OwnerRefDesc()

print('owner ref class1', OwnerRefClass.attr1)
print('owner ref class2', OwnerRefClass.attr2)
orc = OwnerRefClass()
print('owner ref inst1', orc.attr1)
print('owner ref inst2', orc.attr2)

# descriptor with per-instance storage using WeakKeyDictionary pattern (manual)
class PerInstanceDesc:
    def __init__(self):
        self.storage = {}
    def __set_name__(self, owner, name):
        self.name = name
    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        return self.storage.get(id(obj), {}).get(self.name)
    def __set__(self, obj, value):
        if id(obj) not in self.storage:
            self.storage[id(obj)] = {}
        self.storage[id(obj)][self.name] = value

class PerInstanceClass:
    x = PerInstanceDesc()
    y = PerInstanceDesc()

pi1 = PerInstanceClass()
pi2 = PerInstanceClass()
pi1.x = 10
pi1.y = 20
pi2.x = 30
pi2.y = 40
print('per inst 1 x', pi1.x)
print('per inst 1 y', pi1.y)
print('per inst 2 x', pi2.x)
print('per inst 2 y', pi2.y)

# descriptor with __delete__ support
class FullDesc2:
    def __set_name__(self, owner, name):
        self.name = name
    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        return obj.__dict__.get(self.name, 'default')
    def __set__(self, obj, value):
        obj.__dict__[self.name] = value
    def __delete__(self, obj):
        obj.__dict__.pop(self.name, None)

class FullDescClass:
    attr = FullDesc2()

fdc2 = FullDescClass()
print('full desc default', fdc2.attr)
fdc2.attr = 'value'
print('full desc set', fdc2.attr)
del fdc2.attr
print('full desc deleted', fdc2.attr)

# descriptor that counts accesses
class CountingDesc2:
    def __init__(self):
        self.get_count = 0
        self.set_count = 0
    def __set_name__(self, owner, name):
        self.name = name
    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        self.get_count += 1
        return obj.__dict__.get(self.name)
    def __set__(self, obj, value):
        self.set_count += 1
        obj.__dict__[self.name] = value

class CountingClass:
    attr = CountingDesc2()

cc = CountingClass()
cc.attr = 1
cc.attr = 2
_ = cc.attr
_ = cc.attr
_ = cc.attr
print('counting gets', CountingClass.attr.get_count)
print('counting sets', CountingClass.attr.set_count)

# descriptor with lazy computation
class LazyDesc:
    def __init__(self, computer):
        self.computer = computer
    def __set_name__(self, owner, name):
        self.name = name
        self.cache_name = '_lazy_' + name
    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        if self.cache_name not in obj.__dict__:
            obj.__dict__[self.cache_name] = self.computer(obj)
        return obj.__dict__[self.cache_name]

class LazyClass:
    def __init__(self, x):
        self.x = x
        self.compute_count = 0
    @LazyDesc
    def computed(self):
        self.compute_count += 1
        return self.x * 10

lc = LazyClass(5)
print('lazy 1', lc.computed)
print('lazy 2', lc.computed)
print('lazy count', lc.compute_count)

# descriptor with read-only behavior
class ReadOnlyDesc:
    def __set_name__(self, owner, name):
        self.name = name
    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        return obj.__dict__.get('_' + self.name)
    def __set__(self, obj, value):
        raise AttributeError(f'{self.name} is read-only')

class ReadOnlyClass:
    def __init__(self, val):
        self._value = val
    value = ReadOnlyDesc()

roc = ReadOnlyClass(42)
print('readonly get', roc.value)
err('readonly set', lambda: setattr(roc, 'value', 99))

# descriptor with write-only behavior
class WriteOnlyDesc:
    def __set_name__(self, owner, name):
        self.name = name
    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        raise AttributeError(f'{self.name} is write-only')
    def __set__(self, obj, value):
        obj.__dict__['_' + self.name] = value

class WriteOnlyClass:
    secret = WriteOnlyDesc()

woc = WriteOnlyClass()
woc.secret = 'hidden'
print('writeonly stored', woc._secret)
err('writeonly get', lambda: woc.secret)

# descriptor final comprehensive
class ComprehensiveDesc:
    def __init__(self, default=None, validator=None, transform=None):
        self.default = default
        self.validator = validator
        self.transform = transform
    def __set_name__(self, owner, name):
        self.name = name
        self.storage_name = '_' + name
    def __get__(self, obj, objtype=None):
        if obj is None:
            return self
        return getattr(obj, self.storage_name, self.default)
    def __set__(self, obj, value):
        if self.validator and not self.validator(value):
            raise ValueError(f'invalid {self.name}')
        if self.transform:
            value = self.transform(value)
        setattr(obj, self.storage_name, value)
    def __delete__(self, obj):
        if hasattr(obj, self.storage_name):
            delattr(obj, self.storage_name)

class ComprehensiveClass:
    name = ComprehensiveDesc(default='unknown', validator=lambda x: len(x) > 0, transform=str.strip)
    age = ComprehensiveDesc(default=0, validator=lambda x: 0 <= x <= 150)
    score = ComprehensiveDesc(default=0.0, transform=float)

cc2 = ComprehensiveClass()
print('comp name default', cc2.name)
print('comp age default', cc2.age)
print('comp score default', cc2.score)
cc2.name = '  Alice  '
cc2.age = 30
cc2.score = '95.5'
print('comp name set', cc2.name)
print('comp age set', cc2.age)
print('comp score set', cc2.score)
err('comp bad name', lambda: setattr(cc2, 'name', ''))
err('comp bad age', lambda: setattr(cc2, 'age', 200))
del cc2.name
print('comp name deleted', cc2.name)
