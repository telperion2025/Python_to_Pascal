{ Lib/copyreg.py of CPython 3.12.13 but the statements the object model cannot run,
  written by src/copyreg_model_goldens.py }

const
  COPYREG_SOURCE =
    '"""Helper to provide extensibility for pickle.'#10#10 +
    'This is only useful to add pickle support for extension types' +
    ' defined in'#10'C, not for instances of user-defined classes.' +
    #10'"""'#10#10#10'__all__ = ["pickle", "constructor",'#10 +
    '           "add_extension", "remove_extension", "clear_extens' +
    'ion_cache"]'#10#10#10'dispatch_table = {}'#10#10#10 +
    'def pickle(ob_type, pickle_function, constructor_ob=None):'#10 +
    '    if not callable(pickle_function):'#10 +
    '        raise TypeError("reduction functions must be callable' +
    '")'#10'    dispatch_table[ob_type] = pickle_function'#10#10 +
    '    # The constructor_ob function is a vestige of safe for un' +
    'pickling.'#10 +
    '    # There is no reason for the caller to pass it anymore.'#10 +
    '    if constructor_ob is not None:'#10 +
    '        constructor(constructor_ob)'#10#10#10 +
    'def constructor(object):'#10'    if not callable(object):'#10 +
    '        raise TypeError("constructors must be callable")'#10#10 +
    #10'def pickle_complex(c):'#10 +
    '    return complex, (c.real, c.imag)'#10#10#10 +
    'def pickle_union(obj):'#10'    import functools, operator'#10 +
    '    return functools.reduce, (operator.or_, obj.__args__)'#10 +
    #10#10'def _reconstructor(cls, base, state):'#10 +
    '    if base is object:'#10'        obj = object.__new__(cls)' +
    #10'    else:'#10'        obj = base.__new__(cls, state)'#10 +
    '        if base.__init__ != object.__init__:'#10 +
    '            base.__init__(obj, state)'#10'    return obj'#10#10 +
    #10'def _reduce_ex(self, proto):'#10'    assert proto < 2'#10 +
    '    cls = self.__class__'#10'    for base in cls.__mro__:'#10 +
    '        if hasattr(base, ''__flags__'') and not base.__flags_' +
    '_ & _HEAPTYPE:'#10'            break'#10 +
    '        new = base.__new__'#10 +
    '        if isinstance(new, _new_type) and new.__self__ is bas' +
    'e:'#10'            break'#10'    else:'#10 +
    '        base = object # not really reachable'#10 +
    '    if base is object:'#10'        state = None'#10'    else:' +
    #10'        if base is cls:'#10 +
    '            raise TypeError(f"cannot pickle {cls.__name__!r} ' +
    'object")'#10'        state = base(self)'#10 +
    '    args = (cls, base, state)'#10'    try:'#10 +
    '        getstate = self.__getstate__'#10 +
    '    except AttributeError:'#10 +
    '        if getattr(self, "__slots__", None):'#10 +
    '            raise TypeError(f"cannot pickle {cls.__name__!r} ' +
    'object: "'#10 +
    '                            f"a class that defines __slots__ ' +
    'without "'#10 +
    '                            f"defining __getstate__ cannot be' +
    ' pickled "'#10 +
    '                            f"with protocol {proto}") from No' +
    'ne'#10'        try:'#10'            dict = self.__dict__'#10 +
    '        except AttributeError:'#10'            dict = None'#10 +
    '    else:'#10 +
    '        if (type(self).__getstate__ is object.__getstate__ an' +
    'd'#10'            getattr(self, "__slots__", None)):'#10 +
    '            raise TypeError("a class that defines __slots__ w' +
    'ithout "'#10 +
    '                            "defining __getstate__ cannot be ' +
    'pickled")'#10'        dict = getstate()'#10'    if dict:'#10 +
    '        return _reconstructor, args, dict'#10'    else:'#10 +
    '        return _reconstructor, args'#10#10#10 +
    'def __newobj__(cls, *args):'#10 +
    '    return cls.__new__(cls, *args)'#10#10#10 +
    'def __newobj_ex__(cls, args, kwargs):'#10 +
    '    """Used by pickle protocol 4, instead of __newobj__ to al' +
    'low classes with'#10 +
    '    keyword-only arguments to be pickled correctly.'#10 +
    '    """'#10'    return cls.__new__(cls, *args, **kwargs)'#10#10 +
    #10'def _slotnames(cls):'#10 +
    '    """Return a list of slot names for a given class.'#10#10 +
    '    This needs to find slots defined by the class and its bas' +
    'es, so we'#10 +
    '    can''t simply return the __slots__ attribute.  We must wa' +
    'lk down'#10 +
    '    the Method Resolution Order and concatenate the __slots__' +
    ' of each'#10 +
    '    class found there.  (This assumes classes don''t modify t' +
    'heir'#10 +
    '    __slots__ attribute to misrepresent their slots after the' +
    ' class is'#10'    defined.)'#10'    """'#10#10 +
    '    # Get the value from a cache in the class if possible'#10 +
    '    names = cls.__dict__.get("__slotnames__")'#10 +
    '    if names is not None:'#10'        return names'#10#10 +
    '    # Not cached -- calculate the value'#10'    names = []'#10 +
    '    if not hasattr(cls, "__slots__"):'#10 +
    '        # This class has no slots'#10'        pass'#10 +
    '    else:'#10 +
    '        # Slots found -- gather slot names from all base clas' +
    'ses'#10'        for c in cls.__mro__:'#10 +
    '            if "__slots__" in c.__dict__:'#10 +
    '                slots = c.__dict__[''__slots__'']'#10 +
    '                # if class has a single slot, it can be given' +
    ' as a string'#10'                if isinstance(slots, str):'#10 +
    '                    slots = (slots,)'#10 +
    '                for name in slots:'#10 +
    '                    # special descriptors'#10 +
    '                    if name in ("__dict__", "__weakref__"):'#10 +
    '                        continue'#10 +
    '                    # mangled names'#10 +
    '                    elif name.startswith(''__'') and not name' +
    '.endswith(''__''):'#10 +
    '                        stripped = c.__name__.lstrip(''_'')'#10 +
    '                        if stripped:'#10 +
    '                            names.append(''_%s%s'' % (strippe' +
    'd, name))'#10'                        else:'#10 +
    '                            names.append(name)'#10 +
    '                    else:'#10 +
    '                        names.append(name)'#10#10 +
    '    # Cache the outcome in the class if at all possible'#10 +
    '    try:'#10'        cls.__slotnames__ = names'#10'    except:' +
    #10'        pass # But don''t die if we can''t'#10#10 +
    '    return names'#10#10#10 +
    '_extension_registry = {}                # key -> code'#10#10#10 +
    '_inverted_registry = {}                 # code -> key'#10#10#10 +
    '_extension_cache = {}                   # code -> object'#10#10 +
    #10'def add_extension(module, name, code):'#10 +
    '    """Register an extension code."""'#10'    code = int(code)' +
    #10'    if not 1 <= code <= 0x7fffffff:'#10 +
    '        raise ValueError("code out of range")'#10 +
    '    key = (module, name)'#10 +
    '    if (_extension_registry.get(key) == code and'#10 +
    '        _inverted_registry.get(code) == key):'#10 +
    '        return # Redundant registrations are benign'#10 +
    '    if key in _extension_registry:'#10 +
    '        raise ValueError("key %s is already registered with c' +
    'ode %s" %'#10 +
    '                         (key, _extension_registry[key]))'#10 +
    '    if code in _inverted_registry:'#10 +
    '        raise ValueError("code %s is already in use for key %' +
    's" %'#10 +
    '                         (code, _inverted_registry[code]))'#10 +
    '    _extension_registry[key] = code'#10 +
    '    _inverted_registry[code] = key'#10#10#10 +
    'def remove_extension(module, name, code):'#10 +
    '    """Unregister an extension code.  For testing only."""'#10 +
    '    key = (module, name)'#10 +
    '    if (_extension_registry.get(key) != code or'#10 +
    '        _inverted_registry.get(code) != key):'#10 +
    '        raise ValueError("key %s is not registered with code ' +
    '%s" %'#10'                         (key, code))'#10 +
    '    del _extension_registry[key]'#10 +
    '    del _inverted_registry[code]'#10 +
    '    if code in _extension_cache:'#10 +
    '        del _extension_cache[code]'#10#10#10 +
    'def clear_extension_cache():'#10'    _extension_cache.clear()' +
    #10;
