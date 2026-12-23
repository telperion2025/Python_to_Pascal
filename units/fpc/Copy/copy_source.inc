{ The definitions of Lib/copy.py of CPython 3.12.13, written by src/copy_goldens.py }

const
  COPY_SOURCE =
    '"""Generic (shallow and deep) copying operations.'#10#10 +
    'Interface summary:'#10#10'        import copy'#10#10 +
    '        x = copy.copy(y)        # make a shallow copy of y'#10 +
    '        x = copy.deepcopy(y)    # make a deep copy of y'#10#10 +
    'For module specific errors, copy.Error is raised.'#10#10 +
    'The difference between shallow and deep copying is only relev' +
    'ant for'#10 +
    'compound objects (objects that contain other objects, like li' +
    'sts or'#10'class instances).'#10#10 +
    '- A shallow copy constructs a new compound object and then (t' +
    'o the'#10 +
    '  extent possible) inserts *the same objects* into it that th' +
    'e'#10'  original contains.'#10#10 +
    '- A deep copy constructs a new compound object and then, recu' +
    'rsively,'#10 +
    '  inserts *copies* into it of the objects found in the origin' +
    'al.'#10#10 +
    'Two problems often exist with deep copy operations that don''t' +
    ' exist'#10'with shallow copy operations:'#10#10 +
    ' a) recursive objects (compound objects that, directly or ind' +
    'irectly,'#10 +
    '    contain a reference to themselves) may cause a recursive ' +
    'loop'#10#10 +
    ' b) because deep copy copies *everything* it may copy too muc' +
    'h, e.g.'#10 +
    '    administrative data structures that should be shared even' +
    ' between'#10'    copies'#10#10 +
    'Python''s deep copy operation avoids these problems by:'#10#10 +
    ' a) keeping a table of objects already copied during the curr' +
    'ent'#10'    copying pass'#10#10 +
    ' b) letting user-defined classes override the copying operati' +
    'on or the'#10'    set of components copied'#10#10 +
    'This version does not copy types like module, class, function' +
    ', method,'#10 +
    'nor stack trace, stack frame, nor file, socket, window, nor a' +
    'ny'#10'similar types.'#10#10 +
    'Classes can use the same interfaces to control copying that t' +
    'hey use'#10 +
    'to control pickling: they can define methods called __getinit' +
    'args__(),'#10 +
    '__getstate__() and __setstate__().  See the documentation for' +
    ' module'#10'"pickle" for information on these methods.'#10'"""' +
    #10#10#10'class Error(Exception):'#10'    pass'#10#10#10 +
    'error = Error   # backward compatibility'#10#10#10 +
    '__all__ = ["Error", "copy", "deepcopy"]'#10#10#10'def copy(x):' +
    #10'    """Shallow copy operation on arbitrary Python objects.' +
    #10#10'    See the module''s __doc__ string for more info.'#10 +
    '    """'#10#10'    cls = type(x)'#10#10 +
    '    copier = _copy_dispatch.get(cls)'#10'    if copier:'#10 +
    '        return copier(x)'#10#10'    if issubclass(cls, type):' +
    #10'        # treat it as a regular class:'#10 +
    '        return _copy_immutable(x)'#10#10 +
    '    copier = getattr(cls, "__copy__", None)'#10 +
    '    if copier is not None:'#10'        return copier(x)'#10#10 +
    '    reductor = dispatch_table.get(cls)'#10 +
    '    if reductor is not None:'#10'        rv = reductor(x)'#10 +
    '    else:'#10 +
    '        reductor = getattr(x, "__reduce_ex__", None)'#10 +
    '        if reductor is not None:'#10 +
    '            rv = reductor(4)'#10'        else:'#10 +
    '            reductor = getattr(x, "__reduce__", None)'#10 +
    '            if reductor:'#10'                rv = reductor()' +
    #10'            else:'#10 +
    '                raise Error("un(shallow)copyable object of ty' +
    'pe %s" % cls)'#10#10'    if isinstance(rv, str):'#10 +
    '        return x'#10'    return _reconstruct(x, None, *rv)'#10 +
    #10#10'def _copy_immutable(x):'#10'    return x'#10#10#10 +
    'def deepcopy(x, memo=None, _nil=[]):'#10 +
    '    """Deep copy operation on arbitrary Python objects.'#10#10 +
    '    See the module''s __doc__ string for more info.'#10 +
    '    """'#10#10'    if memo is None:'#10'        memo = {}'#10 +
    #10'    d = id(x)'#10'    y = memo.get(d, _nil)'#10 +
    '    if y is not _nil:'#10'        return y'#10#10 +
    '    cls = type(x)'#10#10 +
    '    copier = _deepcopy_dispatch.get(cls)'#10 +
    '    if copier is not None:'#10'        y = copier(x, memo)'#10 +
    '    else:'#10'        if issubclass(cls, type):'#10 +
    '            y = _deepcopy_atomic(x, memo)'#10'        else:'#10 +
    '            copier = getattr(x, "__deepcopy__", None)'#10 +
    '            if copier is not None:'#10 +
    '                y = copier(memo)'#10'            else:'#10 +
    '                reductor = dispatch_table.get(cls)'#10 +
    '                if reductor:'#10 +
    '                    rv = reductor(x)'#10'                else:' +
    #10 +
    '                    reductor = getattr(x, "__reduce_ex__", No' +
    'ne)'#10'                    if reductor is not None:'#10 +
    '                        rv = reductor(4)'#10 +
    '                    else:'#10 +
    '                        reductor = getattr(x, "__reduce__", N' +
    'one)'#10'                        if reductor:'#10 +
    '                            rv = reductor()'#10 +
    '                        else:'#10 +
    '                            raise Error('#10 +
    '                                "un(deep)copyable object of t' +
    'ype %s" % cls)'#10'                if isinstance(rv, str):'#10 +
    '                    y = x'#10'                else:'#10 +
    '                    y = _reconstruct(x, memo, *rv)'#10#10 +
    '    # If is its own copy, don''t memoize.'#10 +
    '    if y is not x:'#10'        memo[d] = y'#10 +
    '        _keep_alive(x, memo) # Make sure x lives at least as ' +
    'long as d'#10'    return y'#10#10#10 +
    'def _deepcopy_atomic(x, memo):'#10'    return x'#10#10#10 +
    'def _deepcopy_list(x, memo, deepcopy=deepcopy):'#10'    y = []' +
    #10'    memo[id(x)] = y'#10'    append = y.append'#10 +
    '    for a in x:'#10'        append(deepcopy(a, memo))'#10 +
    '    return y'#10#10#10 +
    'def _deepcopy_tuple(x, memo, deepcopy=deepcopy):'#10 +
    '    y = [deepcopy(a, memo) for a in x]'#10 +
    '    # We''re not going to put the tuple in the memo, but it''s' +
    ' still important we'#10 +
    '    # check for it, in case the tuple contains recursive muta' +
    'ble structures.'#10'    try:'#10'        return memo[id(x)]'#10 +
    '    except KeyError:'#10'        pass'#10 +
    '    for k, j in zip(x, y):'#10'        if k is not j:'#10 +
    '            y = tuple(y)'#10'            break'#10'    else:' +
    #10'        y = x'#10'    return y'#10#10#10 +
    'def _deepcopy_dict(x, memo, deepcopy=deepcopy):'#10'    y = {}' +
    #10'    memo[id(x)] = y'#10'    for key, value in x.items():'#10 +
    '        y[deepcopy(key, memo)] = deepcopy(value, memo)'#10 +
    '    return y'#10#10#10 +
    'def _deepcopy_method(x, memo): # Copy instance methods'#10 +
    '    return type(x)(x.__func__, deepcopy(x.__self__, memo))'#10 +
    #10#10'def _keep_alive(x, memo):'#10 +
    '    """Keeps a reference to the object x in the memo.'#10#10 +
    '    Because we remember objects by their id, we have'#10 +
    '    to assure that possibly temporary objects are kept'#10 +
    '    alive by referencing them.'#10 +
    '    We store a reference at the id of the memo, which should' +
    #10'    normally not be used unless someone tries to deepcopy' +
    #10'    the memo itself...'#10'    """'#10'    try:'#10 +
    '        memo[id(memo)].append(x)'#10'    except KeyError:'#10 +
    '        # aha, this is the first one :-)'#10 +
    '        memo[id(memo)]=[x]'#10#10#10 +
    'def _reconstruct(x, memo, func, args,'#10 +
    '                 state=None, listiter=None, dictiter=None,'#10 +
    '                 *, deepcopy=deepcopy):'#10 +
    '    deep = memo is not None'#10'    if deep and args:'#10 +
    '        args = (deepcopy(arg, memo) for arg in args)'#10 +
    '    y = func(*args)'#10'    if deep:'#10 +
    '        memo[id(x)] = y'#10#10'    if state is not None:'#10 +
    '        if deep:'#10'            state = deepcopy(state, memo)' +
    #10'        if hasattr(y, ''__setstate__''):'#10 +
    '            y.__setstate__(state)'#10'        else:'#10 +
    '            if isinstance(state, tuple) and len(state) == 2:' +
    #10'                state, slotstate = state'#10 +
    '            else:'#10'                slotstate = None'#10 +
    '            if state is not None:'#10 +
    '                y.__dict__.update(state)'#10 +
    '            if slotstate is not None:'#10 +
    '                for key, value in slotstate.items():'#10 +
    '                    setattr(y, key, value)'#10#10 +
    '    if listiter is not None:'#10'        if deep:'#10 +
    '            for item in listiter:'#10 +
    '                item = deepcopy(item, memo)'#10 +
    '                y.append(item)'#10'        else:'#10 +
    '            for item in listiter:'#10 +
    '                y.append(item)'#10 +
    '    if dictiter is not None:'#10'        if deep:'#10 +
    '            for key, value in dictiter:'#10 +
    '                key = deepcopy(key, memo)'#10 +
    '                value = deepcopy(value, memo)'#10 +
    '                y[key] = value'#10'        else:'#10 +
    '            for key, value in dictiter:'#10 +
    '                y[key] = value'#10'    return y'#10;
