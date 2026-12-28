{ The classes of Lib/_collections_abc.py of CPython 3.12.13, without the __class_getitem__ and __abc_tpflags__ assignments, written by src/typing_goldens.py }

const
  COLLECTIONS_ABC_SOURCE =
    'from abc import ABCMeta, abstractmethod'#10#10#10 +
    'class Hashable(metaclass=ABCMeta):'#10#10'    __slots__ = ()' +
    #10#10'    @abstractmethod'#10'    def __hash__(self):'#10 +
    '        return 0'#10#10'    @classmethod'#10 +
    '    def __subclasshook__(cls, C):'#10 +
    '        if cls is Hashable:'#10 +
    '            return _check_methods(C, "__hash__")'#10 +
    '        return NotImplemented'#10#10#10 +
    'class Awaitable(metaclass=ABCMeta):'#10#10'    __slots__ = ()' +
    #10#10'    @abstractmethod'#10'    def __await__(self):'#10 +
    '        yield'#10#10'    @classmethod'#10 +
    '    def __subclasshook__(cls, C):'#10 +
    '        if cls is Awaitable:'#10 +
    '            return _check_methods(C, "__await__")'#10 +
    '        return NotImplemented'#10#10#10#10 +
    'class Coroutine(Awaitable):'#10#10'    __slots__ = ()'#10#10 +
    '    @abstractmethod'#10'    def send(self, value):'#10 +
    '        """Send a value into the coroutine.'#10 +
    '        Return next yielded value or raise StopIteration.'#10 +
    '        """'#10'        raise StopIteration'#10#10 +
    '    @abstractmethod'#10 +
    '    def throw(self, typ, val=None, tb=None):'#10 +
    '        """Raise an exception in the coroutine.'#10 +
    '        Return next yielded value or raise StopIteration.'#10 +
    '        """'#10'        if val is None:'#10 +
    '            if tb is None:'#10'                raise typ'#10 +
    '            val = typ()'#10'        if tb is not None:'#10 +
    '            val = val.with_traceback(tb)'#10'        raise val' +
    #10#10'    def close(self):'#10 +
    '        """Raise GeneratorExit inside coroutine.'#10 +
    '        """'#10'        try:'#10 +
    '            self.throw(GeneratorExit)'#10 +
    '        except (GeneratorExit, StopIteration):'#10 +
    '            pass'#10'        else:'#10 +
    '            raise RuntimeError("coroutine ignored GeneratorEx' +
    'it")'#10#10'    @classmethod'#10 +
    '    def __subclasshook__(cls, C):'#10 +
    '        if cls is Coroutine:'#10 +
    '            return _check_methods(C, ''__await__'', ''send'',' +
    ' ''throw'', ''close'')'#10'        return NotImplemented'#10#10 +
    #10'class AsyncIterable(metaclass=ABCMeta):'#10#10 +
    '    __slots__ = ()'#10#10'    @abstractmethod'#10 +
    '    def __aiter__(self):'#10'        return AsyncIterator()'#10 +
    #10'    @classmethod'#10'    def __subclasshook__(cls, C):'#10 +
    '        if cls is AsyncIterable:'#10 +
    '            return _check_methods(C, "__aiter__")'#10 +
    '        return NotImplemented'#10#10#10#10 +
    'class AsyncIterator(AsyncIterable):'#10#10'    __slots__ = ()' +
    #10#10'    @abstractmethod'#10'    async def __anext__(self):' +
    #10 +
    '        """Return the next item or raise StopAsyncIteration w' +
    'hen exhausted."""'#10'        raise StopAsyncIteration'#10#10 +
    '    def __aiter__(self):'#10'        return self'#10#10 +
    '    @classmethod'#10'    def __subclasshook__(cls, C):'#10 +
    '        if cls is AsyncIterator:'#10 +
    '            return _check_methods(C, "__anext__", "__aiter__"' +
    ')'#10'        return NotImplemented'#10#10#10 +
    'class AsyncGenerator(AsyncIterator):'#10#10'    __slots__ = ()' +
    #10#10'    async def __anext__(self):'#10 +
    '        """Return the next item from the asynchronous generat' +
    'or.'#10'        When exhausted, raise StopAsyncIteration.'#10 +
    '        """'#10'        return await self.asend(None)'#10#10 +
    '    @abstractmethod'#10'    async def asend(self, value):'#10 +
    '        """Send a value into the asynchronous generator.'#10 +
    '        Return next yielded value or raise StopAsyncIteration' +
    '.'#10'        """'#10'        raise StopAsyncIteration'#10#10 +
    '    @abstractmethod'#10 +
    '    async def athrow(self, typ, val=None, tb=None):'#10 +
    '        """Raise an exception in the asynchronous generator.' +
    #10 +
    '        Return next yielded value or raise StopAsyncIteration' +
    '.'#10'        """'#10'        if val is None:'#10 +
    '            if tb is None:'#10'                raise typ'#10 +
    '            val = typ()'#10'        if tb is not None:'#10 +
    '            val = val.with_traceback(tb)'#10'        raise val' +
    #10#10'    async def aclose(self):'#10 +
    '        """Raise GeneratorExit inside coroutine.'#10 +
    '        """'#10'        try:'#10 +
    '            await self.athrow(GeneratorExit)'#10 +
    '        except (GeneratorExit, StopAsyncIteration):'#10 +
    '            pass'#10'        else:'#10 +
    '            raise RuntimeError("asynchronous generator ignore' +
    'd GeneratorExit")'#10#10'    @classmethod'#10 +
    '    def __subclasshook__(cls, C):'#10 +
    '        if cls is AsyncGenerator:'#10 +
    '            return _check_methods(C, ''__aiter__'', ''__anext' +
    '__'','#10 +
    '                                  ''asend'', ''athrow'', ''ac' +
    'lose'')'#10'        return NotImplemented'#10#10#10 +
    'class Iterable(metaclass=ABCMeta):'#10#10'    __slots__ = ()' +
    #10#10'    @abstractmethod'#10'    def __iter__(self):'#10 +
    '        while False:'#10'            yield None'#10#10 +
    '    @classmethod'#10'    def __subclasshook__(cls, C):'#10 +
    '        if cls is Iterable:'#10 +
    '            return _check_methods(C, "__iter__")'#10 +
    '        return NotImplemented'#10#10#10#10 +
    'class Iterator(Iterable):'#10#10'    __slots__ = ()'#10#10 +
    '    @abstractmethod'#10'    def __next__(self):'#10 +
    '        ''Return the next item from the iterator. When exhaus' +
    'ted, raise StopIteration'''#10'        raise StopIteration'#10 +
    #10'    def __iter__(self):'#10'        return self'#10#10 +
    '    @classmethod'#10'    def __subclasshook__(cls, C):'#10 +
    '        if cls is Iterator:'#10 +
    '            return _check_methods(C, ''__iter__'', ''__next__' +
    ''')'#10'        return NotImplemented'#10#10#10 +
    'class Reversible(Iterable):'#10#10'    __slots__ = ()'#10#10 +
    '    @abstractmethod'#10'    def __reversed__(self):'#10 +
    '        while False:'#10'            yield None'#10#10 +
    '    @classmethod'#10'    def __subclasshook__(cls, C):'#10 +
    '        if cls is Reversible:'#10 +
    '            return _check_methods(C, "__reversed__", "__iter_' +
    '_")'#10'        return NotImplemented'#10#10#10 +
    'class Generator(Iterator):'#10#10'    __slots__ = ()'#10#10 +
    '    def __next__(self):'#10 +
    '        """Return the next item from the generator.'#10 +
    '        When exhausted, raise StopIteration.'#10'        """' +
    #10'        return self.send(None)'#10#10'    @abstractmethod' +
    #10'    def send(self, value):'#10 +
    '        """Send a value into the generator.'#10 +
    '        Return next yielded value or raise StopIteration.'#10 +
    '        """'#10'        raise StopIteration'#10#10 +
    '    @abstractmethod'#10 +
    '    def throw(self, typ, val=None, tb=None):'#10 +
    '        """Raise an exception in the generator.'#10 +
    '        Return next yielded value or raise StopIteration.'#10 +
    '        """'#10'        if val is None:'#10 +
    '            if tb is None:'#10'                raise typ'#10 +
    '            val = typ()'#10'        if tb is not None:'#10 +
    '            val = val.with_traceback(tb)'#10'        raise val' +
    #10#10'    def close(self):'#10 +
    '        """Raise GeneratorExit inside generator.'#10 +
    '        """'#10'        try:'#10 +
    '            self.throw(GeneratorExit)'#10 +
    '        except (GeneratorExit, StopIteration):'#10 +
    '            pass'#10'        else:'#10 +
    '            raise RuntimeError("generator ignored GeneratorEx' +
    'it")'#10#10'    @classmethod'#10 +
    '    def __subclasshook__(cls, C):'#10 +
    '        if cls is Generator:'#10 +
    '            return _check_methods(C, ''__iter__'', ''__next__' +
    ''','#10 +
    '                                  ''send'', ''throw'', ''clos' +
    'e'')'#10'        return NotImplemented'#10#10#10 +
    'class Sized(metaclass=ABCMeta):'#10#10'    __slots__ = ()'#10 +
    #10'    @abstractmethod'#10'    def __len__(self):'#10 +
    '        return 0'#10#10'    @classmethod'#10 +
    '    def __subclasshook__(cls, C):'#10'        if cls is Sized:' +
    #10'            return _check_methods(C, "__len__")'#10 +
    '        return NotImplemented'#10#10#10 +
    'class Container(metaclass=ABCMeta):'#10#10'    __slots__ = ()' +
    #10#10'    @abstractmethod'#10'    def __contains__(self, x):' +
    #10'        return False'#10#10'    @classmethod'#10 +
    '    def __subclasshook__(cls, C):'#10 +
    '        if cls is Container:'#10 +
    '            return _check_methods(C, "__contains__")'#10 +
    '        return NotImplemented'#10#10#10#10 +
    'class Collection(Sized, Iterable, Container):'#10#10 +
    '    __slots__ = ()'#10#10'    @classmethod'#10 +
    '    def __subclasshook__(cls, C):'#10 +
    '        if cls is Collection:'#10 +
    '            return _check_methods(C,  "__len__", "__iter__", ' +
    '"__contains__")'#10'        return NotImplemented'#10#10#10 +
    'class Buffer(metaclass=ABCMeta):'#10#10'    __slots__ = ()'#10 +
    #10'    @abstractmethod'#10 +
    '    def __buffer__(self, flags: int, /) -> memoryview:'#10 +
    '        raise NotImplementedError'#10#10'    @classmethod'#10 +
    '    def __subclasshook__(cls, C):'#10 +
    '        if cls is Buffer:'#10 +
    '            return _check_methods(C, "__buffer__")'#10 +
    '        return NotImplemented'#10#10#10 +
    'class Callable(metaclass=ABCMeta):'#10#10'    __slots__ = ()' +
    #10#10'    @abstractmethod'#10 +
    '    def __call__(self, *args, **kwds):'#10 +
    '        return False'#10#10'    @classmethod'#10 +
    '    def __subclasshook__(cls, C):'#10 +
    '        if cls is Callable:'#10 +
    '            return _check_methods(C, "__call__")'#10 +
    '        return NotImplemented'#10#10#10#10 +
    'class Set(Collection):'#10 +
    '    """A set is a finite, iterable container.'#10#10 +
    '    This class provides concrete generic implementations of a' +
    'll'#10 +
    '    methods except for __contains__, __iter__ and __len__.'#10 +
    #10 +
    '    To override the comparisons (presumably for speed, as the' +
    #10'    semantics are fixed), redefine __le__ and __ge__,'#10 +
    '    then the other operations will automatically follow suit.' +
    #10'    """'#10#10'    __slots__ = ()'#10#10 +
    '    def __le__(self, other):'#10 +
    '        if not isinstance(other, Set):'#10 +
    '            return NotImplemented'#10 +
    '        if len(self) > len(other):'#10 +
    '            return False'#10'        for elem in self:'#10 +
    '            if elem not in other:'#10 +
    '                return False'#10'        return True'#10#10 +
    '    def __lt__(self, other):'#10 +
    '        if not isinstance(other, Set):'#10 +
    '            return NotImplemented'#10 +
    '        return len(self) < len(other) and self.__le__(other)' +
    #10#10'    def __gt__(self, other):'#10 +
    '        if not isinstance(other, Set):'#10 +
    '            return NotImplemented'#10 +
    '        return len(self) > len(other) and self.__ge__(other)' +
    #10#10'    def __ge__(self, other):'#10 +
    '        if not isinstance(other, Set):'#10 +
    '            return NotImplemented'#10 +
    '        if len(self) < len(other):'#10 +
    '            return False'#10'        for elem in other:'#10 +
    '            if elem not in self:'#10 +
    '                return False'#10'        return True'#10#10 +
    '    def __eq__(self, other):'#10 +
    '        if not isinstance(other, Set):'#10 +
    '            return NotImplemented'#10 +
    '        return len(self) == len(other) and self.__le__(other)' +
    #10#10'    @classmethod'#10'    def _from_iterable(cls, it):'#10 +
    '        ''''''Construct an instance of the class from any ite' +
    'rable input.'#10#10 +
    '        Must override this method if the class constructor si' +
    'gnature'#10'        does not accept an iterable for an input.' +
    #10'        '''''''#10'        return cls(it)'#10#10 +
    '    def __and__(self, other):'#10 +
    '        if not isinstance(other, Iterable):'#10 +
    '            return NotImplemented'#10 +
    '        return self._from_iterable(value for value in other i' +
    'f value in self)'#10#10'    __rand__ = __and__'#10#10 +
    '    def isdisjoint(self, other):'#10 +
    '        ''Return True if two sets have a null intersection.''' +
    #10'        for value in other:'#10 +
    '            if value in self:'#10'                return False' +
    #10'        return True'#10#10'    def __or__(self, other):'#10 +
    '        if not isinstance(other, Iterable):'#10 +
    '            return NotImplemented'#10 +
    '        chain = (e for s in (self, other) for e in s)'#10 +
    '        return self._from_iterable(chain)'#10#10 +
    '    __ror__ = __or__'#10#10'    def __sub__(self, other):'#10 +
    '        if not isinstance(other, Set):'#10 +
    '            if not isinstance(other, Iterable):'#10 +
    '                return NotImplemented'#10 +
    '            other = self._from_iterable(other)'#10 +
    '        return self._from_iterable(value for value in self'#10 +
    '                                   if value not in other)'#10 +
    #10'    def __rsub__(self, other):'#10 +
    '        if not isinstance(other, Set):'#10 +
    '            if not isinstance(other, Iterable):'#10 +
    '                return NotImplemented'#10 +
    '            other = self._from_iterable(other)'#10 +
    '        return self._from_iterable(value for value in other'#10 +
    '                                   if value not in self)'#10#10 +
    '    def __xor__(self, other):'#10 +
    '        if not isinstance(other, Set):'#10 +
    '            if not isinstance(other, Iterable):'#10 +
    '                return NotImplemented'#10 +
    '            other = self._from_iterable(other)'#10 +
    '        return (self - other) | (other - self)'#10#10 +
    '    __rxor__ = __xor__'#10#10'    def _hash(self):'#10 +
    '        """Compute the hash value of a set.'#10#10 +
    '        Note that we don''t define __hash__: not all sets are' +
    ' hashable.'#10 +
    '        But if you define a hashable set type, its __hash__ s' +
    'hould'#10'        call this function.'#10#10 +
    '        This must be compatible __eq__.'#10#10 +
    '        All sets ought to compare equal if they contain the s' +
    'ame'#10 +
    '        elements, regardless of how they are implemented, and' +
    #10 +
    '        regardless of the order of the elements; so there''s ' +
    'not much'#10 +
    '        freedom for __eq__ or __hash__.  We match the algorit' +
    'hm used'#10'        by the built-in frozenset type.'#10 +
    '        """'#10'        MAX = sys.maxsize'#10 +
    '        MASK = 2 * MAX + 1'#10'        n = len(self)'#10 +
    '        h = 1927868237 * (n + 1)'#10'        h &= MASK'#10 +
    '        for x in self:'#10'            hx = hash(x)'#10 +
    '            h ^= (hx ^ (hx << 16) ^ 89869747)  * 3644798167'#10 +
    '            h &= MASK'#10'        h ^= (h >> 11) ^ (h >> 25)' +
    #10'        h = h * 69069 + 907133923'#10'        h &= MASK'#10 +
    '        if h > MAX:'#10'            h -= MASK + 1'#10 +
    '        if h == -1:'#10'            h = 590923713'#10 +
    '        return h'#10#10#10'class MutableSet(Set):'#10 +
    '    """A mutable set is a finite, iterable container.'#10#10 +
    '    This class provides concrete generic implementations of a' +
    'll'#10'    methods except for __contains__, __iter__, __len__,' +
    #10'    add(), and discard().'#10#10 +
    '    To override the comparisons (presumably for speed, as the' +
    #10 +
    '    semantics are fixed), all you have to do is redefine __le' +
    '__ and'#10 +
    '    then the other operations will automatically follow suit.' +
    #10'    """'#10#10'    __slots__ = ()'#10#10 +
    '    @abstractmethod'#10'    def add(self, value):'#10 +
    '        """Add an element."""'#10 +
    '        raise NotImplementedError'#10#10'    @abstractmethod' +
    #10'    def discard(self, value):'#10 +
    '        """Remove an element.  Do not raise an exception if a' +
    'bsent."""'#10'        raise NotImplementedError'#10#10 +
    '    def remove(self, value):'#10 +
    '        """Remove an element. If not a member, raise a KeyErr' +
    'or."""'#10'        if value not in self:'#10 +
    '            raise KeyError(value)'#10 +
    '        self.discard(value)'#10#10'    def pop(self):'#10 +
    '        """Return the popped value.  Raise KeyError if empty.' +
    '"""'#10'        it = iter(self)'#10'        try:'#10 +
    '            value = next(it)'#10'        except StopIteration:' +
    #10'            raise KeyError from None'#10 +
    '        self.discard(value)'#10'        return value'#10#10 +
    '    def clear(self):'#10 +
    '        """This is slow (creates N new iterators!) but effect' +
    'ive."""'#10'        try:'#10'            while True:'#10 +
    '                self.pop()'#10'        except KeyError:'#10 +
    '            pass'#10#10'    def __ior__(self, it):'#10 +
    '        for value in it:'#10'            self.add(value)'#10 +
    '        return self'#10#10'    def __iand__(self, it):'#10 +
    '        for value in (self - it):'#10 +
    '            self.discard(value)'#10'        return self'#10#10 +
    '    def __ixor__(self, it):'#10'        if it is self:'#10 +
    '            self.clear()'#10'        else:'#10 +
    '            if not isinstance(it, Set):'#10 +
    '                it = self._from_iterable(it)'#10 +
    '            for value in it:'#10 +
    '                if value in self:'#10 +
    '                    self.discard(value)'#10 +
    '                else:'#10'                    self.add(value)' +
    #10'        return self'#10#10'    def __isub__(self, it):'#10 +
    '        if it is self:'#10'            self.clear()'#10 +
    '        else:'#10'            for value in it:'#10 +
    '                self.discard(value)'#10'        return self'#10 +
    #10#10'class Mapping(Collection):'#10 +
    '    """A Mapping is a generic container for associating key/v' +
    'alue'#10'    pairs.'#10#10 +
    '    This class provides concrete generic implementations of a' +
    'll'#10 +
    '    methods except for __getitem__, __iter__, and __len__.'#10 +
    '    """'#10#10'    __slots__ = ()'#10#10 +
    '    # Tell ABCMeta.__new__ that this class should have TPFLAG' +
    'S_MAPPING set.'#10#10'    @abstractmethod'#10 +
    '    def __getitem__(self, key):'#10'        raise KeyError'#10 +
    #10'    def get(self, key, default=None):'#10 +
    '        ''D.get(k[,d]) -> D[k] if k in D, else d.  d defaults' +
    ' to None.'''#10'        try:'#10'            return self[key]' +
    #10'        except KeyError:'#10'            return default'#10 +
    #10'    def __contains__(self, key):'#10'        try:'#10 +
    '            self[key]'#10'        except KeyError:'#10 +
    '            return False'#10'        else:'#10 +
    '            return True'#10#10'    def keys(self):'#10 +
    '        "D.keys() -> a set-like object providing a view on D''s' +
    ' keys"'#10'        return KeysView(self)'#10#10 +
    '    def items(self):'#10 +
    '        "D.items() -> a set-like object providing a view on D' +
    '''s items"'#10'        return ItemsView(self)'#10#10 +
    '    def values(self):'#10 +
    '        "D.values() -> an object providing a view on D''s val' +
    'ues"'#10'        return ValuesView(self)'#10#10 +
    '    def __eq__(self, other):'#10 +
    '        if not isinstance(other, Mapping):'#10 +
    '            return NotImplemented'#10 +
    '        return dict(self.items()) == dict(other.items())'#10#10 +
    '    __reversed__ = None'#10#10#10'class MappingView(Sized):'#10 +
    #10'    __slots__ = ''_mapping'','#10#10 +
    '    def __init__(self, mapping):'#10 +
    '        self._mapping = mapping'#10#10'    def __len__(self):' +
    #10'        return len(self._mapping)'#10#10 +
    '    def __repr__(self):'#10 +
    '        return ''{0.__class__.__name__}({0._mapping!r})''.for' +
    'mat(self)'#10#10#10#10'class KeysView(MappingView, Set):'#10#10 +
    '    __slots__ = ()'#10#10'    @classmethod'#10 +
    '    def _from_iterable(cls, it):'#10'        return set(it)'#10 +
    #10'    def __contains__(self, key):'#10 +
    '        return key in self._mapping'#10#10 +
    '    def __iter__(self):'#10'        yield from self._mapping' +
    #10#10#10'class ItemsView(MappingView, Set):'#10#10 +
    '    __slots__ = ()'#10#10'    @classmethod'#10 +
    '    def _from_iterable(cls, it):'#10'        return set(it)'#10 +
    #10'    def __contains__(self, item):'#10 +
    '        key, value = item'#10'        try:'#10 +
    '            v = self._mapping[key]'#10 +
    '        except KeyError:'#10'            return False'#10 +
    '        else:'#10'            return v is value or v == value' +
    #10#10'    def __iter__(self):'#10 +
    '        for key in self._mapping:'#10 +
    '            yield (key, self._mapping[key])'#10#10#10 +
    'class ValuesView(MappingView, Collection):'#10#10 +
    '    __slots__ = ()'#10#10'    def __contains__(self, value):' +
    #10'        for key in self._mapping:'#10 +
    '            v = self._mapping[key]'#10 +
    '            if v is value or v == value:'#10 +
    '                return True'#10'        return False'#10#10 +
    '    def __iter__(self):'#10'        for key in self._mapping:' +
    #10'            yield self._mapping[key]'#10#10#10 +
    'class MutableMapping(Mapping):'#10 +
    '    """A MutableMapping is a generic container for associatin' +
    'g'#10'    key/value pairs.'#10#10 +
    '    This class provides concrete generic implementations of a' +
    'll'#10 +
    '    methods except for __getitem__, __setitem__, __delitem__,' +
    #10'    __iter__, and __len__.'#10'    """'#10#10 +
    '    __slots__ = ()'#10#10'    @abstractmethod'#10 +
    '    def __setitem__(self, key, value):'#10 +
    '        raise KeyError'#10#10'    @abstractmethod'#10 +
    '    def __delitem__(self, key):'#10'        raise KeyError'#10 +
    #10'    __marker = object()'#10#10 +
    '    def pop(self, key, default=__marker):'#10 +
    '        ''''''D.pop(k[,d]) -> v, remove specified key and ret' +
    'urn the corresponding value.'#10 +
    '          If key is not found, d is returned if given, otherw' +
    'ise KeyError is raised.'#10'        '''''''#10'        try:'#10 +
    '            value = self[key]'#10'        except KeyError:'#10 +
    '            if default is self.__marker:'#10 +
    '                raise'#10'            return default'#10 +
    '        else:'#10'            del self[key]'#10 +
    '            return value'#10#10'    def popitem(self):'#10 +
    '        ''''''D.popitem() -> (k, v), remove and return some (' +
    'key, value) pair'#10 +
    '           as a 2-tuple; but raise KeyError if D is empty.'#10 +
    '        '''''''#10'        try:'#10 +
    '            key = next(iter(self))'#10 +
    '        except StopIteration:'#10 +
    '            raise KeyError from None'#10 +
    '        value = self[key]'#10'        del self[key]'#10 +
    '        return key, value'#10#10'    def clear(self):'#10 +
    '        ''D.clear() -> None.  Remove all items from D.'''#10 +
    '        try:'#10'            while True:'#10 +
    '                self.popitem()'#10'        except KeyError:'#10 +
    '            pass'#10#10 +
    '    def update(self, other=(), /, **kwds):'#10 +
    '        '''''' D.update([E, ]**F) -> None.  Update D from map' +
    'ping/iterable E and F.'#10 +
    '            If E present and has a .keys() method, does:     ' +
    'for k in E.keys(): D[k] = E[k]'#10 +
    '            If E present and lacks .keys() method, does:     ' +
    'for (k, v) in E: D[k] = v'#10 +
    '            In either case, this is followed by: for k, v in ' +
    'F.items(): D[k] = v'#10'        '''''''#10 +
    '        if isinstance(other, Mapping):'#10 +
    '            for key in other:'#10 +
    '                self[key] = other[key]'#10 +
    '        elif hasattr(other, "keys"):'#10 +
    '            for key in other.keys():'#10 +
    '                self[key] = other[key]'#10'        else:'#10 +
    '            for key, value in other:'#10 +
    '                self[key] = value'#10 +
    '        for key, value in kwds.items():'#10 +
    '            self[key] = value'#10#10 +
    '    def setdefault(self, key, default=None):'#10 +
    '        ''D.setdefault(k[,d]) -> D.get(k,d), also set D[k]=d ' +
    'if k not in D'''#10'        try:'#10 +
    '            return self[key]'#10'        except KeyError:'#10 +
    '            self[key] = default'#10'        return default'#10 +
    #10#10'class Sequence(Reversible, Collection):'#10 +
    '    """All the operations on a read-only sequence.'#10#10 +
    '    Concrete subclasses must override __new__ or __init__,'#10 +
    '    __getitem__, and __len__.'#10'    """'#10#10 +
    '    __slots__ = ()'#10#10 +
    '    # Tell ABCMeta.__new__ that this class should have TPFLAG' +
    'S_SEQUENCE set.'#10#10'    @abstractmethod'#10 +
    '    def __getitem__(self, index):'#10'        raise IndexError' +
    #10#10'    def __iter__(self):'#10'        i = 0'#10 +
    '        try:'#10'            while True:'#10 +
    '                v = self[i]'#10'                yield v'#10 +
    '                i += 1'#10'        except IndexError:'#10 +
    '            return'#10#10'    def __contains__(self, value):' +
    #10'        for v in self:'#10 +
    '            if v is value or v == value:'#10 +
    '                return True'#10'        return False'#10#10 +
    '    def __reversed__(self):'#10 +
    '        for i in reversed(range(len(self))):'#10 +
    '            yield self[i]'#10#10 +
    '    def index(self, value, start=0, stop=None):'#10 +
    '        ''''''S.index(value, [start, [stop]]) -> integer -- r' +
    'eturn first index of value.'#10 +
    '           Raises ValueError if the value is not present.'#10 +
    #10 +
    '           Supporting start and stop arguments is optional, b' +
    'ut'#10'           recommended.'#10'        '''''''#10 +
    '        if start is not None and start < 0:'#10 +
    '            start = max(len(self) + start, 0)'#10 +
    '        if stop is not None and stop < 0:'#10 +
    '            stop += len(self)'#10#10'        i = start'#10 +
    '        while stop is None or i < stop:'#10'            try:' +
    #10'                v = self[i]'#10 +
    '            except IndexError:'#10'                break'#10 +
    '            if v is value or v == value:'#10 +
    '                return i'#10'            i += 1'#10 +
    '        raise ValueError'#10#10'    def count(self, value):'#10 +
    '        ''S.count(value) -> integer -- return number of occur' +
    'rences of value'''#10 +
    '        return sum(1 for v in self if v is value or v == valu' +
    'e)'#10#10#10'class _DeprecateByteStringMeta(ABCMeta):'#10 +
    '    def __new__(cls, name, bases, namespace, **kwargs):'#10 +
    '        if name != "ByteString":'#10 +
    '            import warnings'#10#10 +
    '            warnings._deprecated('#10 +
    '                "collections.abc.ByteString",'#10 +
    '                remove=(3, 14),'#10'            )'#10 +
    '        return super().__new__(cls, name, bases, namespace, *' +
    '*kwargs)'#10#10'    def __instancecheck__(cls, instance):'#10 +
    '        import warnings'#10#10'        warnings._deprecated(' +
    #10'            "collections.abc.ByteString",'#10 +
    '            remove=(3, 14),'#10'        )'#10 +
    '        return super().__instancecheck__(instance)'#10#10#10 +
    'class ByteString(Sequence, metaclass=_DeprecateByteStringMeta' +
    '):'#10'    """This unifies bytes and bytearray.'#10#10 +
    '    XXX Should add all their methods.'#10'    """'#10#10 +
    '    __slots__ = ()'#10#10#10'class MutableSequence(Sequence):' +
    #10'    """All the operations on a read-write sequence.'#10#10 +
    '    Concrete subclasses must provide __new__ or __init__,'#10 +
    '    __getitem__, __setitem__, __delitem__, __len__, and inser' +
    't().'#10'    """'#10#10'    __slots__ = ()'#10#10 +
    '    @abstractmethod'#10 +
    '    def __setitem__(self, index, value):'#10 +
    '        raise IndexError'#10#10'    @abstractmethod'#10 +
    '    def __delitem__(self, index):'#10'        raise IndexError' +
    #10#10'    @abstractmethod'#10 +
    '    def insert(self, index, value):'#10 +
    '        ''S.insert(index, value) -- insert value before index' +
    ''''#10'        raise IndexError'#10#10 +
    '    def append(self, value):'#10 +
    '        ''S.append(value) -- append value to the end of the s' +
    'equence'''#10'        self.insert(len(self), value)'#10#10 +
    '    def clear(self):'#10 +
    '        ''S.clear() -> None -- remove all items from S'''#10 +
    '        try:'#10'            while True:'#10 +
    '                self.pop()'#10'        except IndexError:'#10 +
    '            pass'#10#10'    def reverse(self):'#10 +
    '        ''S.reverse() -- reverse *IN PLACE*'''#10 +
    '        n = len(self)'#10'        for i in range(n//2):'#10 +
    '            self[i], self[n-i-1] = self[n-i-1], self[i]'#10#10 +
    '    def extend(self, values):'#10 +
    '        ''S.extend(iterable) -- extend sequence by appending ' +
    'elements from the iterable'''#10'        if values is self:'#10 +
    '            values = list(values)'#10'        for v in values:' +
    #10'            self.append(v)'#10#10 +
    '    def pop(self, index=-1):'#10 +
    '        ''''''S.pop([index]) -> item -- remove and return ite' +
    'm at index (default last).'#10 +
    '           Raise IndexError if list is empty or index is out ' +
    'of range.'#10'        '''''''#10'        v = self[index]'#10 +
    '        del self[index]'#10'        return v'#10#10 +
    '    def remove(self, value):'#10 +
    '        ''''''S.remove(value) -- remove first occurrence of v' +
    'alue.'#10 +
    '           Raise ValueError if the value is not present.'#10 +
    '        '''''''#10'        del self[self.index(value)]'#10#10 +
    '    def __iadd__(self, values):'#10 +
    '        self.extend(values)'#10'        return self'#10;
