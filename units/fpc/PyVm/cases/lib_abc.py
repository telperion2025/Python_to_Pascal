import abc
print('abc name', abc.__name__)
print('abc ABCMeta type', type(abc.ABCMeta).__name__)
print('abc ABC type', type(abc.ABC).__name__)
print('abc abstractmethod type', type(abc.abstractmethod).__name__)
print('abc abstractproperty type', type(abc.abstractproperty).__name__) if hasattr(abc, 'abstractproperty') else None
print('abc abstractclassmethod', hasattr(abc, 'abstractclassmethod'))
print('abc abstractstaticmethod', hasattr(abc, 'abstractstaticmethod'))
print('abc get_cache_token type', type(abc.get_cache_token()).__name__)
print('abc update_abstractmethods', hasattr(abc, 'update_abstractmethods'))
class MyABC(abc.ABC):
    @abc.abstractmethod
    def method(self):
        pass
print('abc MyABC abstract', MyABC.__abstractmethods__)
try:
    MyABC()
except TypeError as e:
    print('abc MyABC instantiation TypeError')
class Concrete(MyABC):
    def method(self):
        return 42
c = Concrete()
print('abc Concrete method', c.method())
print('abc Concrete abstract', Concrete.__abstractmethods__)
print('abc issubclass', issubclass(Concrete, MyABC))
print('abc isinstance', isinstance(c, MyABC))
print('abc register type', type(MyABC.register).__name__)
class Other:
    pass
MyABC.register(Other)
print('abc after register issubclass', issubclass(Other, MyABC))
print('abc after register isinstance', isinstance(Other(), MyABC))
print('abc ABCMeta register', hasattr(abc.ABCMeta, 'register'))
print('abc ABCMeta abstractmethod', hasattr(abc.ABCMeta, 'abstractmethod'))
print('abc _abc_init', hasattr(abc, '_abc_init'))
print('abc _get_dump', hasattr(abc, '_get_dump'))
