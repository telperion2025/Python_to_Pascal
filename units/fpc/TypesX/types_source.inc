{ The docstring, the functions and the classes of Lib/types.py of CPython 3.12.13,
  and its __all__, written by src/typesx_goldens.py }

const
  TYPES_SOURCE =
    '"""'#10 +
    'Define names for built-in types that aren''t directly accessi' +
    'ble as a builtin.'#10'"""'#10#10 +
    'def new_class(name, bases=(), kwds=None, exec_body=None):'#10 +
    '    """Create a class object dynamically using the appropriat' +
    'e metaclass."""'#10'    resolved_bases = resolve_bases(bases)' +
    #10 +
    '    meta, ns, kwds = prepare_class(name, resolved_bases, kwds' +
    ')'#10'    if exec_body is not None:'#10'        exec_body(ns)' +
    #10'    if resolved_bases is not bases:'#10 +
    '        ns[''__orig_bases__''] = bases'#10 +
    '    return meta(name, resolved_bases, ns, **kwds)'#10#10#10 +
    'def resolve_bases(bases):'#10 +
    '    """Resolve MRO entries dynamically as specified by PEP 56' +
    '0."""'#10'    new_bases = list(bases)'#10'    updated = False' +
    #10'    shift = 0'#10'    for i, base in enumerate(bases):'#10 +
    '        if isinstance(base, type):'#10'            continue'#10 +
    '        if not hasattr(base, "__mro_entries__"):'#10 +
    '            continue'#10 +
    '        new_base = base.__mro_entries__(bases)'#10 +
    '        updated = True'#10 +
    '        if not isinstance(new_base, tuple):'#10 +
    '            raise TypeError("__mro_entries__ must return a tu' +
    'ple")'#10'        else:'#10 +
    '            new_bases[i+shift:i+shift+1] = new_base'#10 +
    '            shift += len(new_base) - 1'#10'    if not updated:' +
    #10'        return bases'#10'    return tuple(new_bases)'#10#10 +
    #10'def prepare_class(name, bases=(), kwds=None):'#10 +
    '    """Call the __prepare__ method of the appropriate metacla' +
    'ss.'#10#10 +
    '    Returns (metaclass, namespace, kwds) as a 3-tuple'#10#10 +
    '    *metaclass* is the appropriate metaclass'#10 +
    '    *namespace* is the prepared class namespace'#10 +
    '    *kwds* is an updated copy of the passed in kwds argument ' +
    'with any'#10 +
    '    ''metaclass'' entry removed. If no kwds argument is passe' +
    'd in, this will'#10'    be an empty dict.'#10'    """'#10 +
    '    if kwds is None:'#10'        kwds = {}'#10'    else:'#10 +
    '        kwds = dict(kwds) # Don''t alter the provided mapping' +
    #10'    if ''metaclass'' in kwds:'#10 +
    '        meta = kwds.pop(''metaclass'')'#10'    else:'#10 +
    '        if bases:'#10'            meta = type(bases[0])'#10 +
    '        else:'#10'            meta = type'#10 +
    '    if isinstance(meta, type):'#10 +
    '        # when meta is a type, we first determine the most-de' +
    'rived metaclass'#10 +
    '        # instead of invoking the initial candidate directly' +
    #10'        meta = _calculate_meta(meta, bases)'#10 +
    '    if hasattr(meta, ''__prepare__''):'#10 +
    '        ns = meta.__prepare__(name, bases, **kwds)'#10 +
    '    else:'#10'        ns = {}'#10'    return meta, ns, kwds'#10 +
    #10#10'def _calculate_meta(meta, bases):'#10 +
    '    """Calculate the most derived metaclass."""'#10 +
    '    winner = meta'#10'    for base in bases:'#10 +
    '        base_meta = type(base)'#10 +
    '        if issubclass(winner, base_meta):'#10 +
    '            continue'#10 +
    '        if issubclass(base_meta, winner):'#10 +
    '            winner = base_meta'#10'            continue'#10 +
    '        # else:'#10 +
    '        raise TypeError("metaclass conflict: "'#10 +
    '                        "the metaclass of a derived class "'#10 +
    '                        "must be a (non-strict) subclass "'#10 +
    '                        "of the metaclasses of all its bases"' +
    ')'#10'    return winner'#10#10#10 +
    'def get_original_bases(cls, /):'#10 +
    '    """Return the class''s "original" bases prior to modifica' +
    'tion by `__mro_entries__`.'#10#10'    Examples::'#10#10 +
    '        from typing import TypeVar, Generic, NamedTuple, Type' +
    'dDict'#10#10'        T = TypeVar("T")'#10 +
    '        class Foo(Generic[T]): ...'#10 +
    '        class Bar(Foo[int], float): ...'#10 +
    '        class Baz(list[str]): ...'#10 +
    '        Eggs = NamedTuple("Eggs", [("a", int), ("b", str)])'#10 +
    '        Spam = TypedDict("Spam", {"a": int, "b": str})'#10#10 +
    '        assert get_original_bases(Bar) == (Foo[int], float)'#10 +
    '        assert get_original_bases(Baz) == (list[str],)'#10 +
    '        assert get_original_bases(Eggs) == (NamedTuple,)'#10 +
    '        assert get_original_bases(Spam) == (TypedDict,)'#10 +
    '        assert get_original_bases(int) == (object,)'#10 +
    '    """'#10'    try:'#10 +
    '        return cls.__dict__.get("__orig_bases__", cls.__bases' +
    '__)'#10'    except AttributeError:'#10 +
    '        raise TypeError('#10 +
    '            f"Expected an instance of type, not {type(cls).__' +
    'name__!r}"'#10'        ) from None'#10#10#10 +
    'class DynamicClassAttribute:'#10 +
    '    """Route attribute access on a class to __getattr__.'#10#10 +
    '    This is a descriptor, used to define attributes that act ' +
    'differently when'#10 +
    '    accessed through an instance and through a class.  Instan' +
    'ce access remains'#10 +
    '    normal, but access to an attribute through a class will b' +
    'e routed to the'#10 +
    '    class''s __getattr__ method; this is done by raising Attr' +
    'ibuteError.'#10#10 +
    '    This allows one to have properties active on an instance,' +
    ' and have virtual'#10 +
    '    attributes on the class with the same name.  (Enum used t' +
    'his between Python'#10'    versions 3.4 - 3.9 .)'#10#10 +
    '    Subclass from this to use a different method of accessing' +
    ' virtual attributes'#10 +
    '    and still be treated properly by the inspect module. (Enu' +
    'm uses this since'#10'    Python 3.10 .)'#10#10'    """'#10 +
    '    def __init__(self, fget=None, fset=None, fdel=None, doc=N' +
    'one):'#10'        self.fget = fget'#10 +
    '        self.fset = fset'#10'        self.fdel = fdel'#10 +
    '        # next two lines make DynamicClassAttribute act the s' +
    'ame as property'#10'        self.__doc__ = doc or fget.__doc__' +
    #10'        self.overwrite_doc = doc is None'#10 +
    '        # support for abstract methods'#10 +
    '        self.__isabstractmethod__ = bool(getattr(fget, ''__is' +
    'abstractmethod__'', False))'#10#10 +
    '    def __get__(self, instance, ownerclass=None):'#10 +
    '        if instance is None:'#10 +
    '            if self.__isabstractmethod__:'#10 +
    '                return self'#10 +
    '            raise AttributeError()'#10 +
    '        elif self.fget is None:'#10 +
    '            raise AttributeError("unreadable attribute")'#10 +
    '        return self.fget(instance)'#10#10 +
    '    def __set__(self, instance, value):'#10 +
    '        if self.fset is None:'#10 +
    '            raise AttributeError("can''t set attribute")'#10 +
    '        self.fset(instance, value)'#10#10 +
    '    def __delete__(self, instance):'#10 +
    '        if self.fdel is None:'#10 +
    '            raise AttributeError("can''t delete attribute")'#10 +
    '        self.fdel(instance)'#10#10'    def getter(self, fget):' +
    #10'        fdoc = fget.__doc__ if self.overwrite_doc else None' +
    #10 +
    '        result = type(self)(fget, self.fset, self.fdel, fdoc ' +
    'or self.__doc__)'#10 +
    '        result.overwrite_doc = self.overwrite_doc'#10 +
    '        return result'#10#10'    def setter(self, fset):'#10 +
    '        result = type(self)(self.fget, fset, self.fdel, self.' +
    '__doc__)'#10'        result.overwrite_doc = self.overwrite_doc' +
    #10'        return result'#10#10'    def deleter(self, fdel):' +
    #10 +
    '        result = type(self)(self.fget, self.fset, fdel, self.' +
    '__doc__)'#10'        result.overwrite_doc = self.overwrite_doc' +
    #10'        return result'#10#10#10'class _GeneratorWrapper:'#10 +
    '    # TODO: Implement this in C.'#10 +
    '    def __init__(self, gen):'#10'        self.__wrapped = gen' +
    #10'        self.__isgen = gen.__class__ is GeneratorType'#10 +
    '        self.__name__ = getattr(gen, ''__name__'', None)'#10 +
    '        self.__qualname__ = getattr(gen, ''__qualname__'', No' +
    'ne)'#10'    def send(self, val):'#10 +
    '        return self.__wrapped.send(val)'#10 +
    '    def throw(self, tp, *rest):'#10 +
    '        return self.__wrapped.throw(tp, *rest)'#10 +
    '    def close(self):'#10'        return self.__wrapped.close()' +
    #10'    @property'#10'    def gi_code(self):'#10 +
    '        return self.__wrapped.gi_code'#10'    @property'#10 +
    '    def gi_frame(self):'#10 +
    '        return self.__wrapped.gi_frame'#10'    @property'#10 +
    '    def gi_running(self):'#10 +
    '        return self.__wrapped.gi_running'#10'    @property'#10 +
    '    def gi_yieldfrom(self):'#10 +
    '        return self.__wrapped.gi_yieldfrom'#10 +
    '    cr_code = gi_code'#10'    cr_frame = gi_frame'#10 +
    '    cr_running = gi_running'#10'    cr_await = gi_yieldfrom'#10 +
    '    def __next__(self):'#10 +
    '        return next(self.__wrapped)'#10 +
    '    def __iter__(self):'#10'        if self.__isgen:'#10 +
    '            return self.__wrapped'#10'        return self'#10 +
    '    __await__ = __iter__'#10#10#10'def coroutine(func):'#10 +
    '    """Convert regular generator function to a coroutine."""' +
    #10#10'    if not callable(func):'#10 +
    '        raise TypeError(''types.coroutine() expects a callabl' +
    'e'')'#10#10'    if (func.__class__ is FunctionType and'#10 +
    '        getattr(func, ''__code__'', None).__class__ is CodeTy' +
    'pe):'#10#10'        co_flags = func.__code__.co_flags'#10#10 +
    '        # Check if ''func'' is a coroutine function.'#10 +
    '        # (0x180 == CO_COROUTINE | CO_ITERABLE_COROUTINE)'#10 +
    '        if co_flags & 0x180:'#10'            return func'#10#10 +
    '        # Check if ''func'' is a generator function.'#10 +
    '        # (0x20 == CO_GENERATOR)'#10 +
    '        if co_flags & 0x20:'#10 +
    '            # TODO: Implement this in C.'#10 +
    '            co = func.__code__'#10 +
    '            # 0x100 == CO_ITERABLE_COROUTINE'#10 +
    '            func.__code__ = co.replace(co_flags=co.co_flags |' +
    ' 0x100)'#10'            return func'#10#10 +
    '    # The following code is primarily to support functions th' +
    'at'#10 +
    '    # return generator-like objects (for instance generators' +
    #10'    # compiled with Cython).'#10#10 +
    '    # Delay functools and _collections_abc import for speedin' +
    'g up types import.'#10'    import functools'#10 +
    '    import _collections_abc'#10'    @functools.wraps(func)'#10 +
    '    def wrapped(*args, **kwargs):'#10 +
    '        coro = func(*args, **kwargs)'#10 +
    '        if (coro.__class__ is CoroutineType or'#10 +
    '            coro.__class__ is GeneratorType and coro.gi_code.' +
    'co_flags & 0x100):'#10 +
    '            # ''coro'' is a native coroutine object or an ite' +
    'rable coroutine'#10'            return coro'#10 +
    '        if (isinstance(coro, _collections_abc.Generator) and' +
    #10 +
    '            not isinstance(coro, _collections_abc.Coroutine))' +
    ':'#10 +
    '            # ''coro'' is either a pure Python generator iter' +
    'ator, or it'#10 +
    '            # implements collections.abc.Generator (and does ' +
    'not implement'#10'            # collections.abc.Coroutine).'#10 +
    '            return _GeneratorWrapper(coro)'#10 +
    '        # ''coro'' is either an instance of collections.abc.C' +
    'oroutine or'#10 +
    '        # some other object -- pass it through.'#10 +
    '        return coro'#10#10'    return wrapped'#10#10#10 +
    '__all__ = [''FunctionType'', ''LambdaType'', ''CodeType'', ''M' +
    'appingProxyType'', ''SimpleNamespace'', ''CellType'', ''Gener' +
    'atorType'', ''CoroutineType'', ''AsyncGeneratorType'', ''Meth' +
    'odType'', ''BuiltinFunctionType'', ''BuiltinMethodType'', ''W' +
    'rapperDescriptorType'', ''MethodWrapperType'', ''MethodDescri' +
    'ptorType'', ''ClassMethodDescriptorType'', ''ModuleType'', ''T' +
    'racebackType'', ''FrameType'', ''GetSetDescriptorType'', ''Me' +
    'mberDescriptorType'', ''new_class'', ''resolve_bases'', ''pre' +
    'pare_class'', ''get_original_bases'', ''DynamicClassAttribute' +
    ''', ''coroutine'', ''GenericAlias'', ''UnionType'', ''Ellipsi' +
    'sType'', ''NoneType'', ''NotImplementedType'']'#10;
  { the built-in classes without Py_TPFLAGS_BASETYPE }
  NO_BASE_TYPES: array[0..24] of string = (
    'NoneType',
    'function',
    'code',
    'method',
    'builtin_function_or_method',
    'wrapper_descriptor',
    'method-wrapper',
    'method_descriptor',
    'classmethod_descriptor',
    'getset_descriptor',
    'member_descriptor',
    'mappingproxy',
    'cell',
    'generator',
    'coroutine',
    'async_generator',
    'traceback',
    'frame',
    'ellipsis',
    'NotImplementedType',
    'UnionType',
    'bool',
    'memoryview',
    'range',
    'slice');
