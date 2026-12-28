{ The docstring of Lib/typing.py of CPython 3.12.13 and the defs of the functions the Typing unit writes in Pascal, written by src/typing_goldens.py }

const
  TYPING_SOURCE =
    '"""'#10 +
    'The typing module: Support for gradual typing as defined by P' +
    'EP 484 and subsequent PEPs.'#10#10 +
    'Among other things, the module includes the following:'#10 +
    '* Generic, Protocol, and internal machinery to support generi' +
    'c aliases.'#10 +
    '  All subscripted types like X[int], Union[int, str] are gene' +
    'ric aliases.'#10 +
    '* Various "special forms" that have unique meanings in type a' +
    'nnotations:'#10 +
    '  NoReturn, Never, ClassVar, Self, Concatenate, Unpack, and o' +
    'thers.'#10 +
    '* Classes whose instances can be type arguments to generic cl' +
    'asses and functions:'#10'  TypeVar, ParamSpec, TypeVarTuple.' +
    #10 +
    '* Public helper functions: get_type_hints, overload, cast, fi' +
    'nal, and others.'#10 +
    '* Several protocols to support duck-typing:'#10 +
    '  SupportsFloat, SupportsIndex, SupportsAbs, and others.'#10 +
    '* Special types: NewType, NamedTuple, TypedDict.'#10 +
    '* Deprecated wrapper submodules for re and io related types.' +
    #10 +
    '* Deprecated aliases for builtin types and collections.abc AB' +
    'Cs.'#10#10 +
    'Any name not present in __all__ is an implementation detail'#10 +
    'that may be changed without notice. Use at your own risk!'#10 +
    '"""'#10#10'def runtime_checkable(cls):'#10 +
    '    """Mark a protocol class as a runtime protocol.'#10#10 +
    '    Such protocol can be used with isinstance() and issubclas' +
    's().'#10 +
    '    Raise TypeError if applied to a non-protocol class.'#10 +
    '    This allows a simple-minded structural check very similar' +
    ' to'#10 +
    '    one trick ponies in collections.abc such as Iterable.'#10 +
    #10'    For example::'#10#10'        @runtime_checkable'#10 +
    '        class Closable(Protocol):'#10 +
    '            def close(self): ...'#10#10 +
    '        assert isinstance(open(''/some/file''), Closable)'#10 +
    #10 +
    '    Warning: this will check only the presence of the require' +
    'd methods,'#10'    not their type signatures!'#10'    """'#10 +
    '    if not issubclass(cls, Generic) or not getattr(cls, ''_is' +
    '_protocol'', False):'#10 +
    '        raise TypeError(''@runtime_checkable can be only appl' +
    'ied to protocol classes,'''#10 +
    '                        '' got %r'' % cls)'#10 +
    '    cls._is_runtime_protocol = True'#10 +
    '    # PEP 544 prohibits using issubclass()'#10 +
    '    # with protocols that have non-method members.'#10 +
    '    # See gh-113320 for why we compute this attribute here,'#10 +
    '    # rather than in `_ProtocolMeta.__init__`'#10 +
    '    cls.__non_callable_proto_members__ = set()'#10 +
    '    for attr in cls.__protocol_attrs__:'#10'        try:'#10 +
    '            is_callable = callable(getattr(cls, attr, None))' +
    #10'        except Exception as e:'#10 +
    '            raise TypeError('#10 +
    '                f"Failed to determine whether protocol member' +
    ' {attr!r} "'#10'                "is a method member"'#10 +
    '            ) from e'#10'        else:'#10 +
    '            if not is_callable:'#10 +
    '                cls.__non_callable_proto_members__.add(attr)' +
    #10'    return cls'#10#10#10'def cast(typ, val):'#10 +
    '    """Cast a value to a type.'#10#10 +
    '    This returns the value unchanged.  To the type checker th' +
    'is'#10 +
    '    signals that the return value has the designated type, bu' +
    't at'#10 +
    '    runtime we intentionally don''t check anything (we want t' +
    'his'#10'    to be as fast as possible).'#10'    """'#10 +
    '    return val'#10#10#10'def assert_type(val, typ, /):'#10 +
    '    """Ask a static type checker to confirm that the value is' +
    ' of the given type.'#10#10 +
    '    At runtime this does nothing: it returns the first argume' +
    'nt unchanged with no'#10 +
    '    checks or side effects, no matter the actual type of the ' +
    'argument.'#10#10 +
    '    When a static type checker encounters a call to assert_ty' +
    'pe(), it'#10 +
    '    emits an error if the value is not of the specified type:' +
    ':'#10#10'        def greet(name: str) -> None:'#10 +
    '            assert_type(name, str)  # OK'#10 +
    '            assert_type(name, int)  # type checker error'#10 +
    '    """'#10'    return val'#10#10#10 +
    'def get_type_hints(obj, globalns=None, localns=None, include_' +
    'extras=False):'#10'    """Return type hints for an object.'#10 +
    #10 +
    '    This is often the same as obj.__annotations__, but it han' +
    'dles'#10 +
    '    forward references encoded as string literals and recursi' +
    'vely replaces all'#10 +
    '    ''Annotated[T, ...]'' with ''T'' (unless ''include_extras' +
    '=True'').'#10#10 +
    '    The argument may be a module, class, method, or function.' +
    ' The annotations'#10 +
    '    are returned as a dictionary. For classes, annotations in' +
    'clude also'#10'    inherited members.'#10#10 +
    '    TypeError is raised if the argument is not of a type that' +
    ' can contain'#10 +
    '    annotations, and an empty dictionary is returned if no an' +
    'notations are'#10'    present.'#10#10 +
    '    BEWARE -- the behavior of globalns and localns is counter' +
    'intuitive'#10 +
    '    (unless you are familiar with how eval() and exec() work)' +
    '.  The'#10'    search order is locals first, then globals.'#10 +
    #10 +
    '    - If no dict arguments are passed, an attempt is made to ' +
    'use the'#10 +
    '      globals from obj (or the respective module''s globals f' +
    'or classes),'#10 +
    '      and these are also used as the locals.  If the object d' +
    'oes not appear'#10 +
    '      to have globals, an empty dictionary is used.  For clas' +
    'ses, the search'#10'      order is globals first then locals.' +
    #10#10 +
    '    - If one dict argument is passed, it is used for both glo' +
    'bals and'#10'      locals.'#10#10 +
    '    - If two dict arguments are passed, they specify globals ' +
    'and'#10'      locals, respectively.'#10'    """'#10 +
    '    if getattr(obj, ''__no_type_check__'', None):'#10 +
    '        return {}'#10 +
    '    # Classes require a special treatment.'#10 +
    '    if isinstance(obj, type):'#10'        hints = {}'#10 +
    '        for base in reversed(obj.__mro__):'#10 +
    '            if globalns is None:'#10 +
    '                base_globals = getattr(sys.modules.get(base._' +
    '_module__, None), ''__dict__'', {})'#10'            else:'#10 +
    '                base_globals = globalns'#10 +
    '            ann = base.__dict__.get(''__annotations__'', {})' +
    #10'            if isinstance(ann, types.GetSetDescriptorType):' +
    #10'                ann = {}'#10 +
    '            base_locals = dict(vars(base)) if localns is None' +
    ' else localns'#10 +
    '            if localns is None and globalns is None:'#10 +
    '                # This is surprising, but required.  Before P' +
    'ython 3.10,'#10 +
    '                # get_type_hints only evaluated the globalns ' +
    'of'#10 +
    '                # a class.  To maintain backwards compatibili' +
    'ty, we reverse'#10 +
    '                # the globalns and localns order so that eval' +
    '() looks into'#10 +
    '                # *base_globals* first rather than *base_loca' +
    'ls*.'#10'                # This only affects ForwardRefs.'#10 +
    '                base_globals, base_locals = base_locals, base' +
    '_globals'#10'            for name, value in ann.items():'#10 +
    '                if value is None:'#10 +
    '                    value = type(None)'#10 +
    '                if isinstance(value, str):'#10 +
    '                    value = ForwardRef(value, is_argument=Fal' +
    'se, is_class=True)'#10 +
    '                value = _eval_type(value, base_globals, base_' +
    'locals, base.__type_params__)'#10 +
    '                hints[name] = value'#10 +
    '        return hints if include_extras else {k: _strip_annota' +
    'tions(t) for k, t in hints.items()}'#10#10 +
    '    if globalns is None:'#10 +
    '        if isinstance(obj, types.ModuleType):'#10 +
    '            globalns = obj.__dict__'#10'        else:'#10 +
    '            nsobj = obj'#10 +
    '            # Find globalns for the unwrapped object.'#10 +
    '            while hasattr(nsobj, ''__wrapped__''):'#10 +
    '                nsobj = nsobj.__wrapped__'#10 +
    '            globalns = getattr(nsobj, ''__globals__'', {})'#10 +
    '        if localns is None:'#10'            localns = globalns' +
    #10'    elif localns is None:'#10'        localns = globalns'#10 +
    '    hints = getattr(obj, ''__annotations__'', None)'#10 +
    '    if hints is None:'#10 +
    '        # Return empty annotations for something that _could_' +
    ' have them.'#10'        if isinstance(obj, _allowed_types):'#10 +
    '            return {}'#10'        else:'#10 +
    '            raise TypeError(''{!r} is not a module, class, me' +
    'thod, '''#10 +
    '                            ''or function.''.format(obj))'#10 +
    '    hints = dict(hints)'#10 +
    '    type_params = getattr(obj, "__type_params__", ())'#10 +
    '    for name, value in hints.items():'#10 +
    '        if value is None:'#10'            value = type(None)' +
    #10'        if isinstance(value, str):'#10 +
    '            # class-level forward refs were handled above, th' +
    'is must be either'#10 +
    '            # a module-level annotation or a function argumen' +
    't annotation'#10'            value = ForwardRef('#10 +
    '                value,'#10 +
    '                is_argument=not isinstance(obj, types.ModuleT' +
    'ype),'#10'                is_class=False,'#10'            )'#10 +
    '        hints[name] = _eval_type(value, globalns, localns, ty' +
    'pe_params)'#10 +
    '    return hints if include_extras else {k: _strip_annotation' +
    's(t) for k, t in hints.items()}'#10#10#10'def get_origin(tp):' +
    #10'    """Get the unsubscripted version of a type.'#10#10 +
    '    This supports generic types, Callable, Tuple, Union, Lite' +
    'ral, Final, ClassVar,'#10 +
    '    Annotated, and others. Return None for unsupported types.' +
    #10#10'    Examples::'#10#10'        >>> P = ParamSpec(''P'')' +
    #10'        >>> assert get_origin(Literal[42]) is Literal'#10 +
    '        >>> assert get_origin(int) is None'#10 +
    '        >>> assert get_origin(ClassVar[int]) is ClassVar'#10 +
    '        >>> assert get_origin(Generic) is Generic'#10 +
    '        >>> assert get_origin(Generic[T]) is Generic'#10 +
    '        >>> assert get_origin(Union[T, int]) is Union'#10 +
    '        >>> assert get_origin(List[Tuple[T, T]][int]) is list' +
    #10'        >>> assert get_origin(P.args) is P'#10'    """'#10 +
    '    if isinstance(tp, _AnnotatedAlias):'#10 +
    '        return Annotated'#10 +
    '    if isinstance(tp, (_BaseGenericAlias, GenericAlias,'#10 +
    '                       ParamSpecArgs, ParamSpecKwargs)):'#10 +
    '        return tp.__origin__'#10'    if tp is Generic:'#10 +
    '        return Generic'#10 +
    '    if isinstance(tp, types.UnionType):'#10 +
    '        return types.UnionType'#10'    return None'#10#10#10 +
    'def get_args(tp):'#10 +
    '    """Get type arguments with all substitutions performed.'#10 +
    #10 +
    '    For unions, basic simplifications used by Union construct' +
    'or are performed.'#10#10'    Examples::'#10#10 +
    '        >>> T = TypeVar(''T'')'#10 +
    '        >>> assert get_args(Dict[str, int]) == (str, int)'#10 +
    '        >>> assert get_args(int) == ()'#10 +
    '        >>> assert get_args(Union[int, Union[T, int], str][in' +
    't]) == (int, str)'#10 +
    '        >>> assert get_args(Union[int, Tuple[T, int]][str]) =' +
    '= (int, Tuple[str, int])'#10 +
    '        >>> assert get_args(Callable[[], T][int]) == ([], int' +
    ')'#10'    """'#10'    if isinstance(tp, _AnnotatedAlias):'#10 +
    '        return (tp.__origin__,) + tp.__metadata__'#10 +
    '    if isinstance(tp, (_GenericAlias, GenericAlias)):'#10 +
    '        res = tp.__args__'#10 +
    '        if _should_unflatten_callable_args(tp, res):'#10 +
    '            res = (list(res[:-1]), res[-1])'#10 +
    '        return res'#10'    if isinstance(tp, types.UnionType):' +
    #10'        return tp.__args__'#10'    return ()'#10#10#10 +
    'def is_typeddict(tp):'#10 +
    '    """Check if an annotation is a TypedDict class.'#10#10 +
    '    For example::'#10#10 +
    '        >>> from typing import TypedDict'#10 +
    '        >>> class Film(TypedDict):'#10 +
    '        ...     title: str'#10'        ...     year: int'#10 +
    '        ...'#10'        >>> is_typeddict(Film)'#10 +
    '        True'#10'        >>> is_typeddict(dict)'#10 +
    '        False'#10'    """'#10 +
    '    return isinstance(tp, _TypedDictMeta)'#10#10#10 +
    'def assert_never(arg, /):'#10 +
    '    """Statically assert that a line of code is unreachable.' +
    #10#10'    Example::'#10#10 +
    '        def int_or_str(arg: int | str) -> None:'#10 +
    '            match arg:'#10'                case int():'#10 +
    '                    print("It''s an int")'#10 +
    '                case str():'#10 +
    '                    print("It''s a str")'#10 +
    '                case _:'#10 +
    '                    assert_never(arg)'#10#10 +
    '    If a type checker finds that a call to assert_never() is' +
    #10'    reachable, it will emit an error.'#10#10 +
    '    At runtime, this throws an exception when called.'#10 +
    '    """'#10'    value = repr(arg)'#10 +
    '    if len(value) > _ASSERT_NEVER_REPR_MAX_LENGTH:'#10 +
    '        value = value[:_ASSERT_NEVER_REPR_MAX_LENGTH] + ''...' +
    ''''#10 +
    '    raise AssertionError(f"Expected code to be unreachable, b' +
    'ut got: {value}")'#10#10#10'def no_type_check(arg):'#10 +
    '    """Decorator to indicate that annotations are not type hi' +
    'nts.'#10#10 +
    '    The argument must be a class or function; if it is a clas' +
    's, it'#10 +
    '    applies recursively to all methods and classes defined in' +
    ' that class'#10 +
    '    (but not to methods defined in its superclasses or subcla' +
    'sses).'#10#10 +
    '    This mutates the function(s) or class(es) in place.'#10 +
    '    """'#10'    if isinstance(arg, type):'#10 +
    '        for key in dir(arg):'#10 +
    '            obj = getattr(arg, key)'#10'            if ('#10 +
    '                not hasattr(obj, ''__qualname__'')'#10 +
    '                or obj.__qualname__ != f''{arg.__qualname__}.' +
    '{obj.__name__}'''#10 +
    '                or getattr(obj, ''__module__'', None) != arg.' +
    '__module__'#10'            ):'#10 +
    '                # We only modify objects that are defined in ' +
    'this type directly.'#10 +
    '                # If classes / methods are nested in multiple' +
    ' layers,'#10 +
    '                # we will modify them when processing their d' +
    'irect holders.'#10'                continue'#10 +
    '            # Instance, class, and static methods:'#10 +
    '            if isinstance(obj, types.FunctionType):'#10 +
    '                obj.__no_type_check__ = True'#10 +
    '            if isinstance(obj, types.MethodType):'#10 +
    '                obj.__func__.__no_type_check__ = True'#10 +
    '            # Nested types:'#10 +
    '            if isinstance(obj, type):'#10 +
    '                no_type_check(obj)'#10'    try:'#10 +
    '        arg.__no_type_check__ = True'#10 +
    '    except TypeError:  # built-in classes'#10'        pass'#10 +
    '    return arg'#10#10#10 +
    'def no_type_check_decorator(decorator):'#10 +
    '    """Decorator to give another decorator the @no_type_check' +
    ' effect.'#10#10 +
    '    This wraps the decorator with something that wraps the de' +
    'corated'#10'    function in @no_type_check.'#10'    """'#10 +
    '    @functools.wraps(decorator)'#10 +
    '    def wrapped_decorator(*args, **kwds):'#10 +
    '        func = decorator(*args, **kwds)'#10 +
    '        func = no_type_check(func)'#10'        return func'#10 +
    #10'    return wrapped_decorator'#10#10#10 +
    'def _overload_dummy(*args, **kwds):'#10 +
    '    """Helper for @overload to raise when called."""'#10 +
    '    raise NotImplementedError('#10 +
    '        "You should not call an overloaded function. "'#10 +
    '        "A series of @overload-decorated functions "'#10 +
    '        "outside a stub module should always be followed "'#10 +
    '        "by an implementation that is not @overload-ed.")'#10 +
    #10#10'def overload(func):'#10 +
    '    """Decorator for overloaded functions/methods.'#10#10 +
    '    In a stub file, place two or more stub definitions for th' +
    'e same'#10 +
    '    function in a row, each decorated with @overload.'#10#10 +
    '    For example::'#10#10'        @overload'#10 +
    '        def utf8(value: None) -> None: ...'#10 +
    '        @overload'#10 +
    '        def utf8(value: bytes) -> bytes: ...'#10 +
    '        @overload'#10 +
    '        def utf8(value: str) -> bytes: ...'#10#10 +
    '    In a non-stub file (i.e. a regular .py file), do the same' +
    ' but'#10 +
    '    follow it with an implementation.  The implementation sho' +
    'uld *not*'#10'    be decorated with @overload::'#10#10 +
    '        @overload'#10 +
    '        def utf8(value: None) -> None: ...'#10 +
    '        @overload'#10 +
    '        def utf8(value: bytes) -> bytes: ...'#10 +
    '        @overload'#10 +
    '        def utf8(value: str) -> bytes: ...'#10 +
    '        def utf8(value):'#10 +
    '            ...  # implementation goes here'#10#10 +
    '    The overloads for a function can be retrieved at runtime ' +
    'using the'#10'    get_overloads() function.'#10'    """'#10 +
    '    # classmethod and staticmethod'#10 +
    '    f = getattr(func, "__func__", func)'#10'    try:'#10 +
    '        _overload_registry[f.__module__][f.__qualname__][f.__' +
    'code__.co_firstlineno] = func'#10'    except AttributeError:' +
    #10'        # Not a normal function; ignore.'#10'        pass' +
    #10'    return _overload_dummy'#10#10#10 +
    'def get_overloads(func):'#10 +
    '    """Return all defined overloads for *func* as a sequence.' +
    '"""'#10'    # classmethod and staticmethod'#10 +
    '    f = getattr(func, "__func__", func)'#10 +
    '    if f.__module__ not in _overload_registry:'#10 +
    '        return []'#10 +
    '    mod_dict = _overload_registry[f.__module__]'#10 +
    '    if f.__qualname__ not in mod_dict:'#10'        return []' +
    #10'    return list(mod_dict[f.__qualname__].values())'#10#10#10 +
    'def clear_overloads():'#10 +
    '    """Clear all overloads in the registry."""'#10 +
    '    _overload_registry.clear()'#10#10#10'def final(f):'#10 +
    '    """Decorator to indicate final methods and final classes.' +
    #10#10 +
    '    Use this decorator to indicate to type checkers that the ' +
    'decorated'#10 +
    '    method cannot be overridden, and decorated class cannot b' +
    'e subclassed.'#10#10'    For example::'#10#10 +
    '        class Base:'#10'            @final'#10 +
    '            def done(self) -> None:'#10'                ...'#10 +
    '        class Sub(Base):'#10 +
    '            def done(self) -> None:  # Error reported by type' +
    ' checker'#10'                ...'#10#10'        @final'#10 +
    '        class Leaf:'#10'            ...'#10 +
    '        class Other(Leaf):  # Error reported by type checker' +
    #10'            ...'#10#10 +
    '    There is no runtime checking of these properties. The dec' +
    'orator'#10 +
    '    attempts to set the ``__final__`` attribute to ``True`` o' +
    'n the decorated'#10'    object to allow runtime introspection.' +
    #10'    """'#10'    try:'#10'        f.__final__ = True'#10 +
    '    except (AttributeError, TypeError):'#10 +
    '        # Skip the attribute silently if it is not writable.' +
    #10 +
    '        # AttributeError happens if the object has __slots__ ' +
    'or a'#10 +
    '        # read-only property, TypeError if it''s a builtin cl' +
    'ass.'#10'        pass'#10'    return f'#10#10#10 +
    'def NamedTuple(typename, fields=None, /, **kwargs):'#10 +
    '    """Typed version of namedtuple.'#10#10'    Usage::'#10#10 +
    '        class Employee(NamedTuple):'#10'            name: str' +
    #10'            id: int'#10#10'    This is equivalent to::'#10 +
    #10 +
    '        Employee = collections.namedtuple(''Employee'', [''na' +
    'me'', ''id''])'#10#10 +
    '    The resulting class has an extra __annotations__ attribut' +
    'e, giving a'#10 +
    '    dict that maps field names to types.  (The field names ar' +
    'e also in'#10 +
    '    the _fields attribute, which is part of the namedtuple AP' +
    'I.)'#10 +
    '    An alternative equivalent functional syntax is also accep' +
    'ted::'#10#10 +
    '        Employee = NamedTuple(''Employee'', [(''name'', str),' +
    ' (''id'', int)])'#10'    """'#10'    if fields is None:'#10 +
    '        fields = kwargs.items()'#10'    elif kwargs:'#10 +
    '        raise TypeError("Either list of fields or keywords"'#10 +
    '                        " can be provided to NamedTuple, not ' +
    'both")'#10 +
    '    nt = _make_nmtuple(typename, fields, module=_caller())'#10 +
    '    nt.__orig_bases__ = (NamedTuple,)'#10'    return nt'#10#10 +
    #10 +
    'def TypedDict(typename, fields=None, /, *, total=True, **kwar' +
    'gs):'#10 +
    '    """A simple typed namespace. At runtime it is equivalent ' +
    'to a plain dict.'#10#10 +
    '    TypedDict creates a dictionary type such that a type chec' +
    'ker will expect all'#10 +
    '    instances to have a certain set of keys, where each key i' +
    's'#10 +
    '    associated with a value of a consistent type. This expect' +
    'ation'#10'    is not checked at runtime.'#10#10'    Usage::'#10 +
    #10'        >>> class Point2D(TypedDict):'#10 +
    '        ...     x: int'#10'        ...     y: int'#10 +
    '        ...     label: str'#10'        ...'#10 +
    '        >>> a: Point2D = {''x'': 1, ''y'': 2, ''label'': ''go' +
    'od''}  # OK'#10 +
    '        >>> b: Point2D = {''z'': 3, ''label'': ''bad''}      ' +
    '     # Fails type check'#10 +
    '        >>> Point2D(x=1, y=2, label=''first'') == dict(x=1, y' +
    '=2, label=''first'')'#10'        True'#10#10 +
    '    The type info can be accessed via the Point2D.__annotatio' +
    'ns__ dict, and'#10 +
    '    the Point2D.__required_keys__ and Point2D.__optional_keys' +
    '__ frozensets.'#10 +
    '    TypedDict supports an additional equivalent form::'#10#10 +
    '        Point2D = TypedDict(''Point2D'', {''x'': int, ''y'': ' +
    'int, ''label'': str})'#10#10 +
    '    By default, all keys must be present in a TypedDict. It i' +
    's possible'#10'    to override this by specifying totality::' +
    #10#10'        class Point2D(TypedDict, total=False):'#10 +
    '            x: int'#10'            y: int'#10#10 +
    '    This means that a Point2D TypedDict can have any of the k' +
    'eys omitted. A type'#10 +
    '    checker is only expected to support a literal False or Tr' +
    'ue as the value of'#10 +
    '    the total argument. True is the default, and makes all it' +
    'ems defined in the'#10'    class body be required.'#10#10 +
    '    The Required and NotRequired special forms can also be us' +
    'ed to mark'#10 +
    '    individual keys as being required or not required::'#10#10 +
    '        class Point2D(TypedDict):'#10 +
    '            x: int               # the "x" key must always be' +
    ' present (Required is the default)'#10 +
    '            y: NotRequired[int]  # the "y" key can be omitted' +
    #10#10 +
    '    See PEP 655 for more details on Required and NotRequired.' +
    #10'    """'#10'    if fields is None:'#10 +
    '        fields = kwargs'#10'    elif kwargs:'#10 +
    '        raise TypeError("TypedDict takes either a dict or key' +
    'word arguments,"'#10'                        " but not both")' +
    #10'    if kwargs:'#10'        warnings.warn('#10 +
    '            "The kwargs-based syntax for TypedDict definition' +
    's is deprecated "'#10 +
    '            "in Python 3.11, will be removed in Python 3.13, ' +
    'and may not be "'#10 +
    '            "understood by third-party type checkers.",'#10 +
    '            DeprecationWarning,'#10'            stacklevel=2,' +
    #10'        )'#10#10 +
    '    ns = {''__annotations__'': dict(fields)}'#10 +
    '    module = _caller()'#10'    if module is not None:'#10 +
    '        # Setting correct module is necessary to make typed d' +
    'ict classes pickleable.'#10 +
    '        ns[''__module__''] = module'#10#10 +
    '    td = _TypedDictMeta(typename, (), ns, total=total)'#10 +
    '    td.__orig_bases__ = (TypedDict,)'#10'    return td'#10#10 +
    #10'def reveal_type(obj, /):'#10 +
    '    """Ask a static type checker to reveal the inferred type ' +
    'of an expression.'#10#10 +
    '    When a static type checker encounters a call to ``reveal_' +
    'type()``,'#10 +
    '    it will emit the inferred type of the argument::'#10#10 +
    '        x: int = 1'#10'        reveal_type(x)'#10#10 +
    '    Running a static type checker (e.g., mypy) on this exampl' +
    'e'#10 +
    '    will produce output similar to ''Revealed type is "builti' +
    'ns.int"''.'#10#10 +
    '    At runtime, the function prints the runtime type of the'#10 +
    '    argument and returns the argument unchanged.'#10'    """' +
    #10 +
    '    print(f"Runtime type is {type(obj).__name__!r}", file=sys' +
    '.stderr)'#10'    return obj'#10#10#10 +
    'def dataclass_transform(*, eq_default=True, order_default=Fal' +
    'se,'#10 +
    '                        kw_only_default=False, frozen_default' +
    '=False,'#10 +
    '                        field_specifiers=(), **kwargs):'#10 +
    '    """Decorator to mark an object as providing dataclass-lik' +
    'e behaviour.'#10#10 +
    '    The decorator can be applied to a function, class, or met' +
    'aclass.'#10#10'    Example usage with a decorator function::' +
    #10#10'        @dataclass_transform()'#10 +
    '        def create_model[T](cls: type[T]) -> type[T]:'#10 +
    '            ...'#10'            return cls'#10#10 +
    '        @create_model'#10'        class CustomerModel:'#10 +
    '            id: int'#10'            name: str'#10#10 +
    '    On a base class::'#10#10'        @dataclass_transform()'#10 +
    '        class ModelBase: ...'#10#10 +
    '        class CustomerModel(ModelBase):'#10 +
    '            id: int'#10'            name: str'#10#10 +
    '    On a metaclass::'#10#10'        @dataclass_transform()'#10 +
    '        class ModelMeta(type): ...'#10#10 +
    '        class ModelBase(metaclass=ModelMeta): ...'#10#10 +
    '        class CustomerModel(ModelBase):'#10 +
    '            id: int'#10'            name: str'#10#10 +
    '    The ``CustomerModel`` classes defined above will'#10 +
    '    be treated by type checkers similarly to classes created ' +
    'with'#10'    ``@dataclasses.dataclass``.'#10 +
    '    For example, type checkers will assume these classes have' +
    #10'    ``__init__`` methods that accept ``id`` and ``name``.' +
    #10#10 +
    '    The arguments to this decorator can be used to customize ' +
    'this behavior:'#10 +
    '    - ``eq_default`` indicates whether the ``eq`` parameter i' +
    's assumed to be'#10 +
    '        ``True`` or ``False`` if it is omitted by the caller.' +
    #10 +
    '    - ``order_default`` indicates whether the ``order`` param' +
    'eter is'#10 +
    '        assumed to be True or False if it is omitted by the c' +
    'aller.'#10 +
    '    - ``kw_only_default`` indicates whether the ``kw_only`` p' +
    'arameter is'#10 +
    '        assumed to be True or False if it is omitted by the c' +
    'aller.'#10 +
    '    - ``frozen_default`` indicates whether the ``frozen`` par' +
    'ameter is'#10 +
    '        assumed to be True or False if it is omitted by the c' +
    'aller.'#10 +
    '    - ``field_specifiers`` specifies a static list of support' +
    'ed classes'#10 +
    '        or functions that describe fields, similar to ``datac' +
    'lasses.field()``.'#10 +
    '    - Arbitrary other keyword arguments are accepted in order' +
    ' to allow for'#10'        possible future extensions.'#10#10 +
    '    At runtime, this decorator records its arguments in the'#10 +
    '    ``__dataclass_transform__`` attribute on the decorated ob' +
    'ject.'#10'    It has no other runtime effect.'#10#10 +
    '    See PEP 681 for more details.'#10'    """'#10 +
    '    def decorator(cls_or_fn):'#10 +
    '        cls_or_fn.__dataclass_transform__ = {'#10 +
    '            "eq_default": eq_default,'#10 +
    '            "order_default": order_default,'#10 +
    '            "kw_only_default": kw_only_default,'#10 +
    '            "frozen_default": frozen_default,'#10 +
    '            "field_specifiers": field_specifiers,'#10 +
    '            "kwargs": kwargs,'#10'        }'#10 +
    '        return cls_or_fn'#10'    return decorator'#10#10#10 +
    'def override(method, /):'#10 +
    '    """Indicate that a method is intended to override a metho' +
    'd in a base class.'#10#10'    Usage::'#10#10 +
    '        class Base:'#10'            def method(self) -> None:' +
    #10'                pass'#10#10'        class Child(Base):'#10 +
    '            @override'#10 +
    '            def method(self) -> None:'#10 +
    '                super().method()'#10#10 +
    '    When this decorator is applied to a method, the type chec' +
    'ker will'#10 +
    '    validate that it overrides a method or attribute with the' +
    ' same name on a'#10 +
    '    base class.  This helps prevent bugs that may occur when ' +
    'a base class is'#10 +
    '    changed without an equivalent change to a child class.'#10 +
    #10 +
    '    There is no runtime checking of this property. The decora' +
    'tor attempts to'#10 +
    '    set the ``__override__`` attribute to ``True`` on the dec' +
    'orated object to'#10'    allow runtime introspection.'#10#10 +
    '    See PEP 698 for details.'#10'    """'#10'    try:'#10 +
    '        method.__override__ = True'#10 +
    '    except (AttributeError, TypeError):'#10 +
    '        # Skip the attribute silently if it is not writable.' +
    #10 +
    '        # AttributeError happens if the object has __slots__ ' +
    'or a'#10 +
    '        # read-only property, TypeError if it''s a builtin cl' +
    'ass.'#10'        pass'#10'    return method'#10#10#10 +
    'Text = str'#10#10'__all__ = ['#10 +
    '    # Super-special typing primitives.'#10'    ''Annotated'',' +
    #10'    ''Any'','#10'    ''Callable'','#10'    ''ClassVar'','#10 +
    '    ''Concatenate'','#10'    ''Final'','#10 +
    '    ''ForwardRef'','#10'    ''Generic'','#10'    ''Literal'',' +
    #10'    ''Optional'','#10'    ''ParamSpec'','#10 +
    '    ''Protocol'','#10'    ''Tuple'','#10'    ''Type'','#10 +
    '    ''TypeVar'','#10'    ''TypeVarTuple'','#10'    ''Union'',' +
    #10#10'    # ABCs (from collections.abc).'#10 +
    '    ''AbstractSet'',  # collections.abc.Set.'#10 +
    '    ''ByteString'','#10'    ''Container'','#10 +
    '    ''ContextManager'','#10'    ''Hashable'','#10 +
    '    ''ItemsView'','#10'    ''Iterable'','#10'    ''Iterator'',' +
    #10'    ''KeysView'','#10'    ''Mapping'','#10 +
    '    ''MappingView'','#10'    ''MutableMapping'','#10 +
    '    ''MutableSequence'','#10'    ''MutableSet'','#10 +
    '    ''Sequence'','#10'    ''Sized'','#10'    ''ValuesView'',' +
    #10'    ''Awaitable'','#10'    ''AsyncIterator'','#10 +
    '    ''AsyncIterable'','#10'    ''Coroutine'','#10 +
    '    ''Collection'','#10'    ''AsyncGenerator'','#10 +
    '    ''AsyncContextManager'','#10#10 +
    '    # Structural checks, a.k.a. protocols.'#10 +
    '    ''Reversible'','#10'    ''SupportsAbs'','#10 +
    '    ''SupportsBytes'','#10'    ''SupportsComplex'','#10 +
    '    ''SupportsFloat'','#10'    ''SupportsIndex'','#10 +
    '    ''SupportsInt'','#10'    ''SupportsRound'','#10#10 +
    '    # Concrete collection types.'#10'    ''ChainMap'','#10 +
    '    ''Counter'','#10'    ''Deque'','#10'    ''Dict'','#10 +
    '    ''DefaultDict'','#10'    ''List'','#10 +
    '    ''OrderedDict'','#10'    ''Set'','#10'    ''FrozenSet'',' +
    #10'    ''NamedTuple'',  # Not really a type.'#10 +
    '    ''TypedDict'',  # Not really a type.'#10 +
    '    ''Generator'','#10#10'    # Other concrete types.'#10 +
    '    ''BinaryIO'','#10'    ''IO'','#10'    ''Match'','#10 +
    '    ''Pattern'','#10'    ''TextIO'','#10#10 +
    '    # One-off things.'#10'    ''AnyStr'','#10 +
    '    ''assert_type'','#10'    ''assert_never'','#10 +
    '    ''cast'','#10'    ''clear_overloads'','#10 +
    '    ''dataclass_transform'','#10'    ''final'','#10 +
    '    ''get_args'','#10'    ''get_origin'','#10 +
    '    ''get_overloads'','#10'    ''get_type_hints'','#10 +
    '    ''is_typeddict'','#10'    ''LiteralString'','#10 +
    '    ''Never'','#10'    ''NewType'','#10'    ''no_type_check'',' +
    #10'    ''no_type_check_decorator'','#10'    ''NoReturn'','#10 +
    '    ''NotRequired'','#10'    ''overload'','#10 +
    '    ''override'','#10'    ''ParamSpecArgs'','#10 +
    '    ''ParamSpecKwargs'','#10'    ''Required'','#10 +
    '    ''reveal_type'','#10'    ''runtime_checkable'','#10 +
    '    ''Self'','#10'    ''Text'','#10'    ''TYPE_CHECKING'','#10 +
    '    ''TypeAlias'','#10'    ''TypeGuard'','#10 +
    '    ''TypeAliasType'','#10'    ''Unpack'','#10']'#10;
