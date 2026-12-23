{ The definitions of Lib/dataclasses.py of CPython 3.12.13 that the object model
  runs, written by src/dataclasses_goldens.py }

const
  DATACLASSES_SOURCE =
    'import sys'#10#10#10'import functools'#10#10#10'import abc'#10 +
    #10#10'__all__ = [''dataclass'','#10'           ''field'','#10 +
    '           ''Field'','#10'           ''FrozenInstanceError'',' +
    #10'           ''InitVar'','#10'           ''KW_ONLY'','#10 +
    '           ''MISSING'','#10#10'           # Helper functions.' +
    #10'           ''fields'','#10'           ''asdict'','#10 +
    '           ''astuple'','#10'           ''make_dataclass'','#10 +
    '           ''replace'','#10'           ''is_dataclass'','#10 +
    '           ]'#10#10#10 +
    'class FrozenInstanceError(AttributeError): pass'#10#10#10 +
    'class _HAS_DEFAULT_FACTORY_CLASS:'#10'    def __repr__(self):' +
    #10'        return ''<factory>'''#10#10#10 +
    '_HAS_DEFAULT_FACTORY = _HAS_DEFAULT_FACTORY_CLASS()'#10#10#10 +
    'class _MISSING_TYPE:'#10'    pass'#10#10#10 +
    'MISSING = _MISSING_TYPE()'#10#10#10'class _KW_ONLY_TYPE:'#10 +
    '    pass'#10#10#10'KW_ONLY = _KW_ONLY_TYPE()'#10#10#10 +
    'class _FIELD_BASE:'#10'    def __init__(self, name):'#10 +
    '        self.name = name'#10'    def __repr__(self):'#10 +
    '        return self.name'#10#10#10 +
    '_FIELDS = ''__dataclass_fields__'''#10#10#10 +
    '_PARAMS = ''__dataclass_params__'''#10#10#10 +
    '_POST_INIT_NAME = ''__post_init__'''#10#10#10 +
    'def _recursive_repr(user_function):'#10 +
    '    # Decorator to make a repr function return "..." for a re' +
    'cursive'#10'    # call.'#10'    repr_running = set()'#10#10 +
    '    @functools.wraps(user_function)'#10'    def wrapper(self):' +
    #10'        key = id(self), _thread.get_ident()'#10 +
    '        if key in repr_running:'#10'            return ''...''' +
    #10'        repr_running.add(key)'#10'        try:'#10 +
    '            result = user_function(self)'#10'        finally:' +
    #10'            repr_running.discard(key)'#10 +
    '        return result'#10'    return wrapper'#10#10#10 +
    'class InitVar:'#10'    __slots__ = (''type'', )'#10#10 +
    '    def __init__(self, type):'#10'        self.type = type'#10 +
    #10'    def __repr__(self):'#10 +
    '        if isinstance(self.type, type):'#10 +
    '            type_name = self.type.__name__'#10'        else:' +
    #10'            # typing objects, e.g. List[int]'#10 +
    '            type_name = repr(self.type)'#10 +
    '        return f''dataclasses.InitVar[{type_name}]'''#10#10 +
    '    def __class_getitem__(cls, type):'#10 +
    '        return InitVar(type)'#10#10#10'class Field:'#10 +
    '    __slots__ = (''name'','#10'                 ''type'','#10 +
    '                 ''default'','#10 +
    '                 ''default_factory'','#10 +
    '                 ''repr'','#10'                 ''hash'','#10 +
    '                 ''init'','#10'                 ''compare'',' +
    #10'                 ''metadata'','#10 +
    '                 ''kw_only'','#10 +
    '                 ''_field_type'',  # Private: not to be used ' +
    'by user code.'#10'                 )'#10#10 +
    '    def __init__(self, default, default_factory, init, repr, ' +
    'hash, compare,'#10'                 metadata, kw_only):'#10 +
    '        self.name = None'#10'        self.type = None'#10 +
    '        self.default = default'#10 +
    '        self.default_factory = default_factory'#10 +
    '        self.init = init'#10'        self.repr = repr'#10 +
    '        self.hash = hash'#10'        self.compare = compare'#10 +
    '        self.metadata = (_EMPTY_METADATA'#10 +
    '                         if metadata is None else'#10 +
    '                         types.MappingProxyType(metadata))'#10 +
    '        self.kw_only = kw_only'#10 +
    '        self._field_type = None'#10#10'    def __repr__(self):' +
    #10'        return (''Field('''#10 +
    '                f''name={self.name!r},'''#10 +
    '                f''type={self.type!r},'''#10 +
    '                f''default={self.default!r},'''#10 +
    '                f''default_factory={self.default_factory!r},''' +
    #10'                f''init={self.init!r},'''#10 +
    '                f''repr={self.repr!r},'''#10 +
    '                f''hash={self.hash!r},'''#10 +
    '                f''compare={self.compare!r},'''#10 +
    '                f''metadata={self.metadata!r},'''#10 +
    '                f''kw_only={self.kw_only!r},'''#10 +
    '                f''_field_type={self._field_type}'''#10 +
    '                '')'')'#10#10 +
    '    # This is used to support the PEP 487 __set_name__ protoc' +
    'ol in the'#10 +
    '    # case where we''re using a field that contains a descrip' +
    'tor as a'#10 +
    '    # default value.  For details on __set_name__, see'#10 +
    '    # https://peps.python.org/pep-0487/#implementation-detail' +
    's.'#10'    #'#10 +
    '    # Note that in _process_class, this Field object is overw' +
    'ritten'#10 +
    '    # with the default value, so the end result is a descript' +
    'or that'#10 +
    '    # had __set_name__ called on it at the right time.'#10 +
    '    def __set_name__(self, owner, name):'#10 +
    '        func = getattr(type(self.default), ''__set_name__'', ' +
    'None)'#10'        if func:'#10 +
    '            # There is a __set_name__ method on the descripto' +
    'r, call'#10'            # it.'#10 +
    '            func(self.default, owner, name)'#10#10#10#10 +
    'class _DataclassParams:'#10'    __slots__ = (''init'','#10 +
    '                 ''repr'','#10'                 ''eq'','#10 +
    '                 ''order'','#10 +
    '                 ''unsafe_hash'','#10 +
    '                 ''frozen'','#10 +
    '                 ''match_args'','#10 +
    '                 ''kw_only'','#10'                 ''slots'',' +
    #10'                 ''weakref_slot'','#10'                 )' +
    #10#10'    def __init__(self,'#10 +
    '                 init, repr, eq, order, unsafe_hash, frozen,' +
    #10'                 match_args, kw_only, slots, weakref_slot):' +
    #10'        self.init = init'#10'        self.repr = repr'#10 +
    '        self.eq = eq'#10'        self.order = order'#10 +
    '        self.unsafe_hash = unsafe_hash'#10 +
    '        self.frozen = frozen'#10 +
    '        self.match_args = match_args'#10 +
    '        self.kw_only = kw_only'#10'        self.slots = slots' +
    #10'        self.weakref_slot = weakref_slot'#10#10 +
    '    def __repr__(self):'#10 +
    '        return (''_DataclassParams('''#10 +
    '                f''init={self.init!r},'''#10 +
    '                f''repr={self.repr!r},'''#10 +
    '                f''eq={self.eq!r},'''#10 +
    '                f''order={self.order!r},'''#10 +
    '                f''unsafe_hash={self.unsafe_hash!r},'''#10 +
    '                f''frozen={self.frozen!r},'''#10 +
    '                f''match_args={self.match_args!r},'''#10 +
    '                f''kw_only={self.kw_only!r},'''#10 +
    '                f''slots={self.slots!r},'''#10 +
    '                f''weakref_slot={self.weakref_slot!r}'''#10 +
    '                '')'')'#10#10#10 +
    'def field(*, default=MISSING, default_factory=MISSING, init=T' +
    'rue, repr=True,'#10 +
    '          hash=None, compare=True, metadata=None, kw_only=MIS' +
    'SING):'#10 +
    '    """Return an object to identify dataclass fields.'#10#10 +
    '    default is the default value of the field.  default_facto' +
    'ry is a'#10 +
    '    0-argument function called to initialize a field''s value' +
    '.  If init'#10 +
    '    is true, the field will be a parameter to the class''s __' +
    'init__()'#10 +
    '    function.  If repr is true, the field will be included in' +
    ' the'#10 +
    '    object''s repr().  If hash is true, the field will be inc' +
    'luded in the'#10 +
    '    object''s hash().  If compare is true, the field will be ' +
    'used in'#10 +
    '    comparison functions.  metadata, if specified, must be a ' +
    'mapping'#10 +
    '    which is stored but not otherwise examined by dataclass. ' +
    ' If kw_only'#10 +
    '    is true, the field will become a keyword-only parameter t' +
    'o'#10'    __init__().'#10#10 +
    '    It is an error to specify both default and default_factor' +
    'y.'#10'    """'#10#10 +
    '    if default is not MISSING and default_factory is not MISS' +
    'ING:'#10 +
    '        raise ValueError(''cannot specify both default and de' +
    'fault_factory'')'#10 +
    '    return Field(default, default_factory, init, repr, hash, ' +
    'compare,'#10'                 metadata, kw_only)'#10#10#10 +
    'def _dataclass_getstate(self):'#10 +
    '    return [getattr(self, f.name) for f in fields(self)]'#10#10 +
    #10'def _dataclass_setstate(self, state):'#10 +
    '    for field, value in zip(fields(self), state):'#10 +
    '        # use setattr because dataclass may be frozen'#10 +
    '        object.__setattr__(self, field.name, value)'#10#10#10 +
    'def dataclass(cls=None, /, *, init=True, repr=True, eq=True, ' +
    'order=False,'#10 +
    '              unsafe_hash=False, frozen=False, match_args=Tru' +
    'e,'#10 +
    '              kw_only=False, slots=False, weakref_slot=False)' +
    ':'#10 +
    '    """Add dunder methods based on the fields defined in the ' +
    'class.'#10#10 +
    '    Examines PEP 526 __annotations__ to determine fields.'#10 +
    #10 +
    '    If init is true, an __init__() method is added to the cla' +
    'ss. If repr'#10 +
    '    is true, a __repr__() method is added. If order is true, ' +
    'rich'#10 +
    '    comparison dunder methods are added. If unsafe_hash is tr' +
    'ue, a'#10 +
    '    __hash__() method is added. If frozen is true, fields may' +
    ' not be'#10 +
    '    assigned to after instance creation. If match_args is tru' +
    'e, the'#10 +
    '    __match_args__ tuple is added. If kw_only is true, then b' +
    'y default'#10 +
    '    all fields are keyword-only. If slots is true, a new clas' +
    's with a'#10'    __slots__ attribute is returned.'#10'    """' +
    #10#10'    def wrap(cls):'#10 +
    '        return _process_class(cls, init, repr, eq, order, uns' +
    'afe_hash,'#10 +
    '                              frozen, match_args, kw_only, sl' +
    'ots,'#10'                              weakref_slot)'#10#10 +
    '    # See if we''re being called as @dataclass or @dataclass(' +
    ').'#10'    if cls is None:'#10 +
    '        # We''re called with parens.'#10'        return wrap' +
    #10#10'    # We''re called as @dataclass without parens.'#10 +
    '    return wrap(cls)'#10#10#10'def fields(class_or_instance):' +
    #10 +
    '    """Return a tuple describing the fields of this dataclass' +
    '.'#10#10 +
    '    Accepts a dataclass or an instance of one. Tuple elements' +
    ' are of'#10'    type Field.'#10'    """'#10#10 +
    '    # Might it be worth caching this, per class?'#10'    try:' +
    #10'        fields = getattr(class_or_instance, _FIELDS)'#10 +
    '    except AttributeError:'#10 +
    '        raise TypeError(''must be called with a dataclass typ' +
    'e or instance'') from None'#10#10 +
    '    # Exclude pseudo-fields.  Note that fields is sorted by i' +
    'nsertion'#10 +
    '    # order, so the order of the tuple is as the fields were ' +
    'defined.'#10 +
    '    return tuple(f for f in fields.values() if f._field_type ' +
    'is _FIELD)'#10#10#10'def _is_dataclass_instance(obj):'#10 +
    '    """Returns True if obj is an instance of a dataclass."""' +
    #10'    return hasattr(type(obj), _FIELDS)'#10#10#10 +
    'def is_dataclass(obj):'#10 +
    '    """Returns True if obj is a dataclass or an instance of a' +
    #10'    dataclass."""'#10 +
    '    cls = obj if isinstance(obj, type) else type(obj)'#10 +
    '    return hasattr(cls, _FIELDS)'#10#10#10 +
    'def asdict(obj, *, dict_factory=dict):'#10 +
    '    """Return the fields of a dataclass instance as a new dic' +
    'tionary mapping'#10'    field names to field values.'#10#10 +
    '    Example usage::'#10#10'      @dataclass'#10'      class C:' +
    #10'          x: int'#10'          y: int'#10#10 +
    '      c = C(1, 2)'#10 +
    '      assert asdict(c) == {''x'': 1, ''y'': 2}'#10#10 +
    '    If given, ''dict_factory'' will be used instead of built-' +
    'in dict.'#10 +
    '    The function applies recursively to field values that are' +
    #10 +
    '    dataclass instances. This will also look into built-in co' +
    'ntainers:'#10 +
    '    tuples, lists, and dicts. Other objects are copied with ''c' +
    'opy.deepcopy()''.'#10'    """'#10 +
    '    if not _is_dataclass_instance(obj):'#10 +
    '        raise TypeError("asdict() should be called on datacla' +
    'ss instances")'#10'    return _asdict_inner(obj, dict_factory)' +
    #10#10#10'def astuple(obj, *, tuple_factory=tuple):'#10 +
    '    """Return the fields of a dataclass instance as a new tup' +
    'le of field values.'#10#10'    Example usage::'#10#10 +
    '      @dataclass'#10'      class C:'#10'          x: int'#10 +
    '          y: int'#10#10'      c = C(1, 2)'#10 +
    '      assert astuple(c) == (1, 2)'#10#10 +
    '    If given, ''tuple_factory'' will be used instead of built' +
    '-in tuple.'#10 +
    '    The function applies recursively to field values that are' +
    #10 +
    '    dataclass instances. This will also look into built-in co' +
    'ntainers:'#10 +
    '    tuples, lists, and dicts. Other objects are copied with ''c' +
    'opy.deepcopy()''.'#10'    """'#10#10 +
    '    if not _is_dataclass_instance(obj):'#10 +
    '        raise TypeError("astuple() should be called on datacl' +
    'ass instances")'#10 +
    '    return _astuple_inner(obj, tuple_factory)'#10#10#10 +
    'def make_dataclass(cls_name, fields, *, bases=(), namespace=N' +
    'one, init=True,'#10 +
    '                   repr=True, eq=True, order=False, unsafe_ha' +
    'sh=False,'#10 +
    '                   frozen=False, match_args=True, kw_only=Fal' +
    'se, slots=False,'#10 +
    '                   weakref_slot=False, module=None):'#10 +
    '    """Return a new dynamically created dataclass.'#10#10 +
    '    The dataclass name will be ''cls_name''.  ''fields'' is a' +
    'n iterable'#10 +
    '    of either (name), (name, type) or (name, type, Field) obj' +
    'ects. If type is'#10 +
    '    omitted, use the string ''typing.Any''.  Field objects ar' +
    'e created by'#10 +
    '    the equivalent of calling ''field(name, type [, Field-inf' +
    'o])''.::'#10#10 +
    '      C = make_dataclass(''C'', [''x'', (''y'', int), (''z'',' +
    ' int, field(init=False))], bases=(Base,))'#10#10 +
    '    is equivalent to::'#10#10'      @dataclass'#10 +
    '      class C(Base):'#10'          x: ''typing.Any'''#10 +
    '          y: int'#10'          z: int = field(init=False)'#10 +
    #10 +
    '    For the bases and namespace parameters, see the builtin t' +
    'ype() function.'#10#10 +
    '    The parameters init, repr, eq, order, unsafe_hash, frozen' +
    ', match_args, kw_only,'#10 +
    '    slots, and weakref_slot are passed to dataclass().'#10#10 +
    '    If module parameter is defined, the ''__module__'' attrib' +
    'ute of the dataclass is'#10'    set to that value.'#10'    """' +
    #10#10'    if namespace is None:'#10'        namespace = {}'#10 +
    #10 +
    '    # While we''re looking through the field names, validate ' +
    'that they'#10 +
    '    # are identifiers, are not keywords, and not duplicates.' +
    #10'    seen = set()'#10'    annotations = {}'#10 +
    '    defaults = {}'#10'    for item in fields:'#10 +
    '        if isinstance(item, str):'#10'            name = item' +
    #10'            tp = ''typing.Any'''#10 +
    '        elif len(item) == 2:'#10'            name, tp, = item' +
    #10'        elif len(item) == 3:'#10 +
    '            name, tp, spec = item'#10 +
    '            defaults[name] = spec'#10'        else:'#10 +
    '            raise TypeError(f''Invalid field: {item!r}'')'#10 +
    #10 +
    '        if not isinstance(name, str) or not name.isidentifier' +
    '():'#10 +
    '            raise TypeError(f''Field names must be valid iden' +
    'tifiers: {name!r}'')'#10'        if keyword.iskeyword(name):' +
    #10 +
    '            raise TypeError(f''Field names must not be keywor' +
    'ds: {name!r}'')'#10'        if name in seen:'#10 +
    '            raise TypeError(f''Field name duplicated: {name!r' +
    '}'')'#10#10'        seen.add(name)'#10 +
    '        annotations[name] = tp'#10#10 +
    '    # Update ''ns'' with the user-supplied namespace plus our' +
    ' calculated values.'#10'    def exec_body_callback(ns):'#10 +
    '        ns.update(namespace)'#10'        ns.update(defaults)' +
    #10'        ns[''__annotations__''] = annotations'#10#10 +
    '    # We use `types.new_class()` instead of simply `type()` t' +
    'o allow dynamic creation'#10'    # of generic dataclasses.'#10 +
    '    cls = types.new_class(cls_name, bases, {}, exec_body_call' +
    'back)'#10#10 +
    '    # For pickling to work, the __module__ variable needs to ' +
    'be set to the frame'#10'    # where the dataclass is created.' +
    #10'    if module is None:'#10'        try:'#10 +
    '            module = sys._getframemodulename(1) or ''__main__' +
    ''''#10'        except AttributeError:'#10'            try:'#10 +
    '                module = sys._getframe(1).f_globals.get(''__n' +
    'ame__'', ''__main__'')'#10 +
    '            except (AttributeError, ValueError):'#10 +
    '                pass'#10'    if module is not None:'#10 +
    '        cls.__module__ = module'#10#10 +
    '    # Apply the normal decorator.'#10 +
    '    return dataclass(cls, init=init, repr=repr, eq=eq, order=' +
    'order,'#10 +
    '                     unsafe_hash=unsafe_hash, frozen=frozen,' +
    #10 +
    '                     match_args=match_args, kw_only=kw_only, ' +
    'slots=slots,'#10 +
    '                     weakref_slot=weakref_slot)'#10#10#10 +
    'def replace(obj, /, **changes):'#10 +
    '    """Return a new object replacing specified fields with ne' +
    'w values.'#10#10 +
    '    This is especially useful for frozen classes.  Example us' +
    'age::'#10#10'      @dataclass(frozen=True)'#10'      class C:' +
    #10'          x: int'#10'          y: int'#10#10 +
    '      c = C(1, 2)'#10'      c1 = replace(c, x=3)'#10 +
    '      assert c1.x == 3 and c1.y == 2'#10'    """'#10#10 +
    '    # We''re going to mutate ''changes'', but that''s okay be' +
    'cause it''s a'#10 +
    '    # new dict, even if called with ''replace(obj, **my_chang' +
    'es)''.'#10#10'    if not _is_dataclass_instance(obj):'#10 +
    '        raise TypeError("replace() should be called on datacl' +
    'ass instances")'#10#10 +
    '    # It''s an error to have init=False fields in ''changes''.' +
    #10 +
    '    # If a field is not in ''changes'', read its value from t' +
    'he provided obj.'#10#10 +
    '    for f in getattr(obj, _FIELDS).values():'#10 +
    '        # Only consider normal fields or InitVars.'#10 +
    '        if f._field_type is _FIELD_CLASSVAR:'#10 +
    '            continue'#10#10'        if not f.init:'#10 +
    '            # Error if this field is specified in changes.'#10 +
    '            if f.name in changes:'#10 +
    '                raise ValueError(f''field {f.name} is declare' +
    'd with '''#10 +
    '                                 ''init=False, it cannot be s' +
    'pecified with '''#10 +
    '                                 ''replace()'')'#10 +
    '            continue'#10#10'        if f.name not in changes:' +
    #10 +
    '            if f._field_type is _FIELD_INITVAR and f.default ' +
    'is MISSING:'#10 +
    '                raise ValueError(f"InitVar {f.name!r} "'#10 +
    '                                 ''must be specified with rep' +
    'lace()'')'#10 +
    '            changes[f.name] = getattr(obj, f.name)'#10#10 +
    '    # Create the new object, which calls __init__() and'#10 +
    '    # __post_init__() (if defined), using all of the init fie' +
    'lds we''ve'#10 +
    '    # added and/or left in ''changes''.  If there are values ' +
    'supplied in'#10 +
    '    # changes that aren''t fields, this will correctly raise ' +
    'a'#10'    # TypeError.'#10'    return obj.__class__(**changes)' +
    #10;
