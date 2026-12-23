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
    '"""'#10#10'def cast(typ, val):'#10 +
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
    'def final(f):'#10 +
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
    'ass.'#10'        pass'#10'    return f'#10#10;
