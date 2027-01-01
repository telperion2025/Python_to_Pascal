def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# metaclass basics
class Meta(type):
    pass
class WithMeta(metaclass=Meta):
    pass
print('meta type', type(WithMeta).__name__)
print('meta is Meta', type(WithMeta) is Meta)
print('meta instance', isinstance(WithMeta, Meta))

# default metaclass is type
class Normal:
    pass
print('default meta', type(Normal).__name__)
print('default is type', type(Normal) is type)

# metaclass __new__
class MetaNew(type):
    def __new__(mcs, name, bases, namespace):
        namespace['created_by'] = 'MetaNew'
        return super().__new__(mcs, name, bases, namespace)
class WithMetaNew(metaclass=MetaNew):
    pass
print('meta new attr', WithMetaNew.created_by)

# metaclass __init__
class MetaInit(type):
    def __init__(cls, name, bases, namespace):
        super().__init__(name, bases, namespace)
        cls.initialized = True
class WithMetaInit(metaclass=MetaInit):
    pass
print('meta init', WithMetaInit.initialized)

# metaclass __call__
class MetaCall(type):
    def __call__(cls, *args, **kwargs):
        instance = super().__call__(*args, **kwargs)
        instance.called = True
        return instance
class WithMetaCall(metaclass=MetaCall):
    pass
wm = WithMetaCall()
print('meta call', wm.called)

# metaclass modifying class attributes
class MetaAttr(type):
    def __new__(mcs, name, bases, namespace):
        for key, value in list(namespace.items()):
            if not key.startswith('_') and callable(value):
                namespace[key + '_wrapped'] = value
        return super().__new__(mcs, name, bases, namespace)
class WithMetaAttr(metaclass=MetaAttr):
    def method(self):
        return 'original'
print('meta attr original', WithMetaAttr().method())
print('meta attr wrapped', WithMetaAttr().method_wrapped())

# metaclass registry
class MetaRegistry(type):
    registry = {}
    def __new__(mcs, name, bases, namespace):
        cls = super().__new__(mcs, name, bases, namespace)
        if name != 'Base':
            mcs.registry[name] = cls
        return cls
class Base(metaclass=MetaRegistry):
    pass
class ImplA(Base):
    pass
class ImplB(Base):
    pass
print('registry', sorted(MetaRegistry.registry.keys()))

# metaclass with __prepare__
class MetaPrepare(type):
    @classmethod
    def __prepare__(mcs, name, bases, **kwargs):
        namespace = super().__prepare__(name, bases, **kwargs)
        namespace['prepared'] = True
        return namespace
class WithMetaPrepare(metaclass=MetaPrepare):
    pass
print('meta prepare', WithMetaPrepare.prepared)

# metaclass __instancecheck__
class MetaInstanceCheck(type):
    def __instancecheck__(cls, instance):
        return hasattr(instance, 'custom_method')
class CheckTarget(metaclass=MetaInstanceCheck):
    pass
class HasMethod:
    def custom_method(self):
        pass
class NoMethod:
    pass
print('instancecheck yes', isinstance(HasMethod(), CheckTarget))
print('instancecheck no', isinstance(NoMethod(), CheckTarget))

# metaclass __subclasscheck__
class MetaSubclassCheck(type):
    def __subclasscheck__(cls, subclass):
        return hasattr(subclass, 'required_attr')
class SubcheckTarget(metaclass=MetaSubclassCheck):
    pass
class HasAttr:
    required_attr = True
class NoAttr:
    pass
print('subclasscheck yes', issubclass(HasAttr, SubcheckTarget))
print('subclasscheck no', issubclass(NoAttr, SubcheckTarget))

# metaclass inheritance
class MetaA(type):
    def method_a(cls):
        return 'A'
class MetaB(MetaA):
    def method_b(cls):
        return 'B'
class WithMetaB(metaclass=MetaB):
    pass
print('meta inherit a', WithMetaB.method_a())
print('meta inherit b', WithMetaB.method_b())
print('meta inherit type', type(WithMetaB).__name__)

# metaclass conflict
try:
    class Meta1(type):
        pass
    class Meta2(type):
        pass
    class Conflict1(metaclass=Meta1):
        pass
    class Conflict2(Conflict1, metaclass=Meta2):
        pass
    print('meta conflict ok')
except TypeError as e:
    print('meta conflict', type(e).__name__)

# metaclass with class properties
class MetaProperty(type):
    @property
    def class_prop(cls):
        return f'prop:{cls.__name__}'
class WithMetaProperty(metaclass=MetaProperty):
    pass
print('meta property', WithMetaProperty.class_prop)

# metaclass singleton pattern
class MetaSingleton(type):
    _instances = {}
    def __call__(cls, *args, **kwargs):
        if cls not in cls._instances:
            cls._instances[cls] = super().__call__(*args, **kwargs)
        return cls._instances[cls]
class Singleton(metaclass=MetaSingleton):
    pass
s1 = Singleton()
s2 = Singleton()
print('meta singleton', s1 is s2)

# metaclass with __dir__
class MetaDir(type):
    def __dir__(cls):
        return ['a', 'b', 'c']
class WithMetaDir(metaclass=MetaDir):
    pass
print('meta dir', sorted(dir(WithMetaDir)))

# metaclass with __repr__
class MetaRepr(type):
    def __repr__(cls):
        return f'MetaClass:{cls.__name__}'
class WithMetaRepr(metaclass=MetaRepr):
    pass
print('meta repr', repr(WithMetaRepr))

# metaclass with __str__
class MetaStr(type):
    def __str__(cls):
        return f'Str:{cls.__name__}'
class WithMetaStr(metaclass=MetaStr):
    pass
print('meta str', str(WithMetaStr))

# metaclass with __contains__
class MetaContains(type):
    def __contains__(cls, item):
        return item == 'special'
class WithMetaContains(metaclass=MetaContains):
    pass
print('meta contains', 'special' in WithMetaContains)
print('meta not contains', 'other' in WithMetaContains)

# metaclass with __iter__
class MetaIter(type):
    def __iter__(cls):
        return iter([1, 2, 3])
class WithMetaIter(metaclass=MetaIter):
    pass
print('meta iter', list(WithMetaIter))

# metaclass with __len__
class MetaLen(type):
    def __len__(cls):
        return 42
class WithMetaLen(metaclass=MetaLen):
    pass
print('meta len', len(WithMetaLen))

# metaclass with __bool__
class MetaBool(type):
    def __bool__(cls):
        return False
class WithMetaBool(metaclass=MetaBool):
    pass
print('meta bool', bool(WithMetaBool))

# metaclass with __getattr__
class MetaGetAttr(type):
    def __getattr__(cls, name):
        return f'meta_fallback:{name}'
class WithMetaGetAttr(metaclass=MetaGetAttr):
    pass
print('meta getattr', WithMetaGetAttr.nonexistent)

# metaclass with __setattr__
class MetaSetAttr(type):
    def __setattr__(cls, name, value):
        super().__setattr__(name, value.upper() if isinstance(value, str) else value)
class WithMetaSetAttr(metaclass=MetaSetAttr):
    pass
WithMetaSetAttr.attr = 'hello'
print('meta setattr', WithMetaSetAttr.attr)

# metaclass with __delattr__
class MetaDelAttr(type):
    def __delattr__(cls, name):
        print(f'deleting:{name}')
        super().__delattr__(name)
class WithMetaDelAttr(metaclass=MetaDelAttr):
    temp = 1
del WithMetaDelAttr.temp
print('meta delattr done', hasattr(WithMetaDelAttr, 'temp'))

# metaclass with __hash__
class MetaHash(type):
    def __hash__(cls):
        return 42
class WithMetaHash(metaclass=MetaHash):
    pass
print('meta hash', hash(WithMetaHash))

# metaclass with __eq__
class MetaEq(type):
    def __eq__(cls, other):
        return cls.__name__ == other.__name__
class WithMetaEq1(metaclass=MetaEq):
    pass
class WithMetaEq2(metaclass=MetaEq):
    pass
print('meta eq', WithMetaEq1 == WithMetaEq2)

# metaclass with __lt__
class MetaLt(type):
    def __lt__(cls, other):
        return cls.__name__ < other.__name__
class WithMetaLt1(metaclass=MetaLt):
    pass
class WithMetaLt2(metaclass=MetaLt):
    pass
print('meta lt', WithMetaLt1 < WithMetaLt2)

# dynamic class creation with type()
Dynamic = type('Dynamic', (), {'x': 42, 'method': lambda self: self.x})
d = Dynamic()
print('dynamic x', d.x)
print('dynamic method', d.method())
print('dynamic type', type(Dynamic).__name__)

# dynamic class with metaclass
DynamicMeta = MetaNew('DynamicMeta', (), {})
print('dynamic meta attr', DynamicMeta.created_by)

# metaclass with keyword arguments
class MetaKwargs(type):
    def __new__(mcs, name, bases, namespace, **kwargs):
        cls = super().__new__(mcs, name, bases, namespace)
        cls.kwargs = kwargs
        return cls
    @classmethod
    def __prepare__(mcs, name, bases, **kwargs):
        return super().__prepare__(name, bases, **kwargs)
class WithKwargs(metaclass=MetaKwargs, extra='value', another=42):
    pass
print('meta kwargs', WithKwargs.kwargs)

# metaclass __init_subclass__ interaction
class MetaInitSub(type):
    pass
class BaseInitSub(metaclass=MetaInitSub):
    def __init_subclass__(cls, **kwargs):
        super().__init_subclass__(**kwargs)
        cls.sub_initialized = True
class SubInitSub(BaseInitSub):
    pass
print('meta init_sub', SubInitSub.sub_initialized)

# metaclass final test
class FinalMeta(type):
    registry = {}
    def __new__(mcs, name, bases, namespace, **kwargs):
        namespace['_meta_created'] = True
        cls = super().__new__(mcs, name, bases, namespace)
        if bases:
            mcs.registry[name] = cls
        return cls
    def __call__(cls, *args, **kwargs):
        instance = super().__call__(*args, **kwargs)
        instance._meta_instantiated = True
        return instance
class FinalBase(metaclass=FinalMeta):
    pass
class FinalImpl1(FinalBase):
    def method(self):
        return 'impl1'
class FinalImpl2(FinalBase):
    def method(self):
        return 'impl2'
print('final meta created', FinalBase._meta_created)
print('final meta registry', sorted(FinalMeta.registry.keys()))
fi = FinalImpl1()
print('final meta instantiated', fi._meta_instantiated)
print('final meta method', fi.method())
print('final meta type', type(FinalImpl1).__name__)
print('final meta is FinalMeta', type(FinalImpl1) is FinalMeta)
# more metaclass tests
class MetaTrack(type):
    created = []
    def __new__(mcs, name, bases, namespace):
        cls = super().__new__(mcs, name, bases, namespace)
        mcs.created.append(name)
        return cls
class TrackBase(metaclass=MetaTrack):
    pass
class TrackChild1(TrackBase):
    pass
class TrackChild2(TrackBase):
    pass
print('meta track', MetaTrack.created)

# metaclass with method injection
class MetaInject(type):
    def __new__(mcs, name, bases, namespace):
        if 'injected_method' not in namespace:
            namespace['injected_method'] = lambda self: 'injected'
        return super().__new__(mcs, name, bases, namespace)
class InjectTarget(metaclass=MetaInject):
    pass
it = InjectTarget()
print('meta inject', it.injected_method())

# metaclass with attribute validation
class MetaValidate(type):
    def __new__(mcs, name, bases, namespace):
        for key in namespace:
            if key.startswith('_') and not key.startswith('__'):
                raise ValueError(f'private attr {key} not allowed')
        return super().__new__(mcs, name, bases, namespace)
try:
    class BadValidate(metaclass=MetaValidate):
        _private = 1
    print('meta validate ok')
except ValueError as e:
    print('meta validate', type(e).__name__)

class GoodValidate(metaclass=MetaValidate):
    public = 1
print('meta validate good', GoodValidate.public)

# metaclass with class-level caching
class MetaCache(type):
    _cache = {}
    def __call__(cls, *args, **kwargs):
        key = (cls, args, tuple(sorted(kwargs.items())))
        if key not in cls._cache:
            cls._cache[key] = super().__call__(*args, **kwargs)
        return cls._cache[key]
class CachedClass(metaclass=MetaCache):
    def __init__(self, x):
        self.x = x
c1 = CachedClass(1)
c2 = CachedClass(1)
c3 = CachedClass(2)
print('meta cache same', c1 is c2)
print('meta cache diff', c1 is c3)

# metaclass with __prepare__ returning custom dict
class CustomDict(dict):
    def __setitem__(self, key, value):
        if not key.startswith('__'):
            print(f'setting:{key}')
        super().__setitem__(key, value)
class MetaCustomDict(type):
    @classmethod
    def __prepare__(mcs, name, bases, **kwargs):
        return CustomDict()
class WithCustomDict(metaclass=MetaCustomDict):
    a = 1
    b = 2
print('meta custom dict done', WithCustomDict.a, WithCustomDict.b)

# metaclass with __getattribute__
class MetaGetAttribute(type):
    def __getattribute__(cls, name):
        if name == 'secret':
            return 'intercepted'
        return super().__getattribute__(name)
class WithMetaGetAttribute(metaclass=MetaGetAttribute):
    secret = 'original'
    normal = 'normal'
print('meta getattribute secret', WithMetaGetAttribute.secret)
print('meta getattribute normal', WithMetaGetAttribute.normal)

# metaclass with __set_name__ support
class MetaSetName(type):
    def __new__(mcs, name, bases, namespace):
        cls = super().__new__(mcs, name, bases, namespace)
        for key, value in namespace.items():
            if hasattr(value, '__set_name__'):
                value.__set_name__(cls, key)
        return cls
class DescriptorWithSetName:
    def __set_name__(self, owner, name):
        self.name = name
        self.owner = owner
    def __get__(self, obj, objtype=None):
        return f'{self.owner.__name__}.{self.name}'
class WithMetaSetName(metaclass=MetaSetName):
    attr = DescriptorWithSetName()
print('meta set_name', WithMetaSetName.attr)

# metaclass chaining
class Meta1(type):
    def method1(cls):
        return 'M1'
class Meta2(Meta1):
    def method2(cls):
        return 'M2'
class Meta3(Meta2):
    def method3(cls):
        return 'M3'
class WithMeta3(metaclass=Meta3):
    pass
print('meta chain 1', WithMeta3.method1())
print('meta chain 2', WithMeta3.method2())
print('meta chain 3', WithMeta3.method3())
print('meta chain type', type(WithMeta3).__name__)
print('meta chain mro', [c.__name__ for c in type(WithMeta3).__mro__])

# metaclass with abstract method enforcement
class MetaAbstract(type):
    def __new__(mcs, name, bases, namespace):
        cls = super().__new__(mcs, name, bases, namespace)
        if bases and hasattr(bases[0], 'abstract_methods'):
            for method in bases[0].abstract_methods:
                if method not in namespace:
                    raise TypeError(f'{method} not implemented')
        return cls
class AbstractBase(metaclass=MetaAbstract):
    abstract_methods = ('method_a', 'method_b')
try:
    class IncompleteImpl(AbstractBase):
        def method_a(self):
            pass
    print('meta abstract ok')
except TypeError as e:
    print('meta abstract', type(e).__name__)
class CompleteImpl(AbstractBase):
    def method_a(self):
        pass
    def method_b(self):
        pass
print('meta abstract complete', CompleteImpl().method_a() is None)

# metaclass with singleton per subclass
class MetaSingletonPerClass(type):
    def __new__(mcs, name, bases, namespace):
        namespace['_instance'] = None
        return super().__new__(mcs, name, bases, namespace)
    def __call__(cls, *args, **kwargs):
        if cls._instance is None:
            cls._instance = super().__call__(*args, **kwargs)
        return cls._instance
class SingletonBase(metaclass=MetaSingletonPerClass):
    pass
class SingletonA(SingletonBase):
    pass
class SingletonB(SingletonBase):
    pass
sa1 = SingletonA()
sa2 = SingletonA()
sb1 = SingletonB()
print('meta singleton per class A', sa1 is sa2)
print('meta singleton per class B', sb1 is SingletonB())
print('meta singleton A vs B', sa1 is sb1)

# metaclass with plugin registration
class MetaPlugin(type):
    plugins = {}
    def __new__(mcs, name, bases, namespace, plugin_name=None):
        cls = super().__new__(mcs, name, bases, namespace)
        if plugin_name:
            mcs.plugins[plugin_name] = cls
        return cls
class PluginBase(metaclass=MetaPlugin):
    pass
class PluginA(PluginBase, plugin_name='alpha'):
    pass
class PluginB(PluginBase, plugin_name='beta'):
    pass
print('meta plugin', sorted(MetaPlugin.plugins.keys()))
print('meta plugin alpha', MetaPlugin.plugins['alpha'].__name__)

# metaclass with __call__ interception
class MetaCallIntercept(type):
    def __call__(cls, *args, **kwargs):
        print(f'calling:{cls.__name__}')
        return super().__call__(*args, **kwargs)
class CallTarget(metaclass=MetaCallIntercept):
    def __init__(self, x):
        self.x = x
ct = CallTarget(42)
print('meta call intercept', ct.x)

# metaclass with __instancecheck__ and __subclasscheck__ combined
class MetaDualCheck(type):
    def __instancecheck__(cls, instance):
        return type(instance).__name__.startswith('Valid')
    def __subclasscheck__(cls, subclass):
        return subclass.__name__.startswith('Valid')
class DualTarget(metaclass=MetaDualCheck):
    pass
class ValidClass:
    pass
class InvalidClass:
    pass
print('meta dual instance valid', isinstance(ValidClass(), DualTarget))
print('meta dual instance invalid', isinstance(InvalidClass(), DualTarget))
print('meta dual subclass valid', issubclass(ValidClass, DualTarget))
print('meta dual subclass invalid', issubclass(InvalidClass, DualTarget))

# metaclass final comprehensive
class ComprehensiveMeta(type):
    registry = {}
    def __new__(mcs, name, bases, namespace, **kwargs):
        namespace['_meta_id'] = len(mcs.registry)
        cls = super().__new__(mcs, name, bases, namespace)
        if bases:
            mcs.registry[name] = cls
        return cls
    @classmethod
    def __prepare__(mcs, name, bases, **kwargs):
        namespace = super().__prepare__(name, bases, **kwargs)
        namespace['_prepared'] = True
        return namespace
    def __call__(cls, *args, **kwargs):
        instance = super().__call__(*args, **kwargs)
        instance._instantiated = True
        return instance
    def __repr__(cls):
        return f'<Meta:{cls.__name__}>'
class CompBase(metaclass=ComprehensiveMeta):
    pass
class CompImpl1(CompBase):
    def method(self):
        return 'impl1'
class CompImpl2(CompBase):
    def method(self):
        return 'impl2'
print('comp meta prepared', CompBase._prepared)
print('comp meta id base', CompBase._meta_id)
print('comp meta id impl1', CompImpl1._meta_id)
print('comp meta registry', sorted(ComprehensiveMeta.registry.keys()))
ci = CompImpl1()
print('comp meta instantiated', ci._instantiated)
print('comp meta method', ci.method())
print('comp meta repr', repr(CompImpl1))
print('comp meta type', type(CompImpl1).__name__)
print('comp meta mro', [c.__name__ for c in type(CompImpl1).__mro__])

# even more metaclass tests to reach 120+
class MetaCounter(type):
    count = 0
    def __new__(mcs, name, bases, namespace):
        mcs.count += 1
        namespace['_class_number'] = mcs.count
        return super().__new__(mcs, name, bases, namespace)
class CounterBase(metaclass=MetaCounter):
    pass
class CounterA(CounterBase):
    pass
class CounterB(CounterBase):
    pass
class CounterC(CounterBase):
    pass
print('meta counter base', CounterBase._class_number)
print('meta counter a', CounterA._class_number)
print('meta counter b', CounterB._class_number)
print('meta counter c', CounterC._class_number)
print('meta counter total', MetaCounter.count)

# metaclass with automatic property creation
class MetaAutoProperty(type):
    def __new__(mcs, name, bases, namespace):
        for key, value in list(namespace.items()):
            if key.startswith('_') and not key.startswith('__') and not callable(value):
                prop_name = key[1:]
                namespace[prop_name] = property(
                    lambda self, k=key: getattr(self, k),
                    lambda self, v, k=key: setattr(self, k, v)
                )
        return super().__new__(mcs, name, bases, namespace)
class AutoPropClass(metaclass=MetaAutoProperty):
    _x = 10
    _y = 20
apc = AutoPropClass()
print('meta auto prop x', apc.x)
print('meta auto prop y', apc.y)
apc.x = 99
print('meta auto prop x set', apc.x)

# metaclass with method decorator application
class MetaDecorate(type):
    def __new__(mcs, name, bases, namespace):
        for key, value in list(namespace.items()):
            if callable(value) and not key.startswith('_'):
                def make_wrapper(fn):
                    def wrapper(*args, **kwargs):
                        return f'wrapped:{fn(*args, **kwargs)}'
                    return wrapper
                namespace[key] = make_wrapper(value)
        return super().__new__(mcs, name, bases, namespace)
class DecoratedClass(metaclass=MetaDecorate):
    def method(self):
        return 'original'
    def another(self):
        return 'another'
dc = DecoratedClass()
print('meta decorate method', dc.method())
print('meta decorate another', dc.another())

# metaclass with interface enforcement
class MetaInterface(type):
    def __new__(mcs, name, bases, namespace):
        cls = super().__new__(mcs, name, bases, namespace)
        if bases and hasattr(bases[0], '_interface_methods'):
            for method in bases[0]._interface_methods:
                if method not in namespace:
                    raise TypeError(f'{method} not implemented')
        return cls
class InterfaceBase(metaclass=MetaInterface):
    _interface_methods = ('draw', 'resize')
try:
    class BadInterface(InterfaceBase):
        def draw(self):
            pass
    print('meta interface ok')
except TypeError as e:
    print('meta interface', type(e).__name__)
class GoodInterface(InterfaceBase):
    def draw(self):
        return 'draw'
    def resize(self):
        return 'resize'
gi = GoodInterface()
print('meta interface draw', gi.draw())
print('meta interface resize', gi.resize())

# metaclass with __getattr__ for class-level fallback
class MetaClassFallback(type):
    def __getattr__(cls, name):
        return f'class_fallback:{name}'
class ClassFallback(metaclass=MetaClassFallback):
    real_attr = 'real'
print('meta class fallback real', ClassFallback.real_attr)
print('meta class fallback missing', ClassFallback.missing)

# metaclass with __setattr__ validation
class MetaSetValidate(type):
    def __setattr__(cls, name, value):
        if name.startswith('_') and not name.startswith('__'):
            raise AttributeError(f'cannot set private {name}')
        super().__setattr__(name, value)
class SetValidateClass(metaclass=MetaSetValidate):
    pass
SetValidateClass.public = 'ok'
print('meta set validate public', SetValidateClass.public)
err('meta set validate private', lambda: setattr(SetValidateClass, '_private', 1))

# metaclass with __delattr__ protection
class MetaDelProtect(type):
    def __delattr__(cls, name):
        if name in ('critical', 'important'):
            raise AttributeError(f'cannot delete {name}')
        super().__delattr__(name)
class DelProtectClass(metaclass=MetaDelProtect):
    critical = 1
    important = 2
    normal = 3
del DelProtectClass.normal
print('meta del protect normal deleted', hasattr(DelProtectClass, 'normal'))
err('meta del protect critical', lambda: delattr(DelProtectClass, 'critical'))

# metaclass with __dir__ customization
class MetaCustomDir(type):
    def __dir__(cls):
        default = super().__dir__()
        return sorted(set(default) | {'meta_attr1', 'meta_attr2'})
class CustomDirClass(metaclass=MetaCustomDir):
    pass
print('meta custom dir has meta_attr1', 'meta_attr1' in dir(CustomDirClass))

# metaclass with __reversed__
class MetaReversed(type):
    def __reversed__(cls):
        return reversed([1, 2, 3])
class ReversedClass(metaclass=MetaReversed):
    pass
print('meta reversed', list(reversed(ReversedClass)))

# metaclass with __contains__ for class attribute check
class MetaContainsCheck(type):
    def __contains__(cls, item):
        return hasattr(cls, item)
class ContainsCheckClass(metaclass=MetaContainsCheck):
    attr1 = 1
    attr2 = 2
print('meta contains attr1', 'attr1' in ContainsCheckClass)
print('meta contains missing', 'missing' in ContainsCheckClass)

# metaclass with comparison operators
class MetaComparable(type):
    def __lt__(cls, other):
        return cls.__name__ < other.__name__
    def __le__(cls, other):
        return cls.__name__ <= other.__name__
    def __gt__(cls, other):
        return cls.__name__ > other.__name__
    def __ge__(cls, other):
        return cls.__name__ >= other.__name__
class CompA(metaclass=MetaComparable):
    pass
class CompB(metaclass=MetaComparable):
    pass
print('meta comparable lt', CompA < CompB)
print('meta comparable gt', CompB > CompA)

# metaclass with __hash__ and __eq__
class MetaHashEq(type):
    def __hash__(cls):
        return hash(cls.__name__)
    def __eq__(cls, other):
        return cls.__name__ == other.__name__
class HashEqA(metaclass=MetaHashEq):
    pass
class HashEqB(metaclass=MetaHashEq):
    pass
print('meta hash eq', HashEqA == HashEqB)
print('meta hash ne', HashEqA != HashEqB)
print('meta hash value', hash(HashEqA) == hash('HashEqA'))

# metaclass with __bool__
class MetaBoolCustom(type):
    def __bool__(cls):
        return cls.__name__ != 'Falsy'
class TruthyClass(metaclass=MetaBoolCustom):
    pass
class Falsy(metaclass=MetaBoolCustom):
    pass
print('meta bool truthy', bool(TruthyClass))
print('meta bool falsy', bool(Falsy))

# metaclass with __int__
class MetaInt(type):
    def __int__(cls):
        return len(cls.__name__)
class IntClass(metaclass=MetaInt):
    pass
print('meta int', int(IntClass))

# metaclass with __index__
class MetaIndex(type):
    def __index__(cls):
        return 2
class IndexClass(metaclass=MetaIndex):
    pass
print('meta index', [0, 1, 2, 3, 4][IndexClass])

# metaclass with __call__ counting
class MetaCallCount(type):
    call_count = 0
    def __call__(cls, *args, **kwargs):
        type(cls).call_count += 1
        return super().__call__(*args, **kwargs)
class CallCountClass(metaclass=MetaCallCount):
    pass
cc1 = CallCountClass()
cc2 = CallCountClass()
cc3 = CallCountClass()
print('meta call count', MetaCallCount.call_count)

# metaclass with __new__ argument validation
class MetaNewValidate(type):
    def __call__(cls, *args, **kwargs):
        if args and args[0] < 0:
            raise ValueError('negative not allowed')
        return super().__call__(*args, **kwargs)
class NewValidateClass(metaclass=MetaNewValidate):
    def __init__(self, x):
        self.x = x
nv = NewValidateClass(42)
print('meta new validate ok', nv.x)
err('meta new validate fail', lambda: NewValidateClass(-1))

# metaclass final comprehensive test
class UltimateMeta(type):
    _registry = {}
    _counter = 0
    def __new__(mcs, name, bases, namespace, **kwargs):
        mcs._counter += 1
        namespace['_id'] = mcs._counter
        namespace['_registered'] = name
        cls = super().__new__(mcs, name, bases, namespace)
        if name != 'UltimateBase':
            mcs._registry[name] = cls
        return cls
    @classmethod
    def __prepare__(mcs, name, bases, **kwargs):
        ns = super().__prepare__(name, bases, **kwargs)
        ns['_prepared'] = True
        return ns
    def __call__(cls, *args, **kwargs):
        instance = super().__call__(*args, **kwargs)
        instance._created_by_meta = True
        return instance
    def __repr__(cls):
        return f'<{cls.__name__} id={cls._id}>'
    def __contains__(cls, item):
        return item in cls.__dict__
class UltimateBase(metaclass=UltimateMeta):
    pass
class UltimateImpl1(UltimateBase):
    def action(self):
        return 'action1'
class UltimateImpl2(UltimateBase):
    def action(self):
        return 'action2'
print('ultimate prepared', UltimateBase._prepared)
print('ultimate id base', UltimateBase._id)
print('ultimate id impl1', UltimateImpl1._id)
print('ultimate id impl2', UltimateImpl2._id)
print('ultimate registry', sorted(UltimateMeta._registry.keys()))
ui = UltimateImpl1()
print('ultimate created', ui._created_by_meta)
print('ultimate action', ui.action())
print('ultimate repr', repr(UltimateImpl1))
print('ultimate contains action', 'action' in UltimateImpl1)
print('ultimate contains missing', 'missing' in UltimateImpl1)
print('ultimate type name', type(UltimateImpl1).__name__)
print('ultimate is UltimateMeta', type(UltimateImpl1) is UltimateMeta)
print('ultimate counter', UltimateMeta._counter)
