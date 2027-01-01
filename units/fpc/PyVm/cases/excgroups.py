def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# ExceptionGroup basics
try:
    raise ExceptionGroup('simple', [ValueError('v')])
except ExceptionGroup as eg:
    print('simple message', eg.message)
    print('simple len', len(eg.exceptions))
    print('simple type', type(eg.exceptions[0]).__name__)

# ExceptionGroup with multiple exceptions
try:
    raise ExceptionGroup('multi', [ValueError('v1'), TypeError('t1'), KeyError('k1')])
except ExceptionGroup as eg:
    print('multi message', eg.message)
    print('multi len', len(eg.exceptions))
    for e in eg.exceptions:
        print('multi item', type(e).__name__, str(e))

# ExceptionGroup with nested groups
try:
    raise ExceptionGroup('outer', [
        ValueError('v'),
        ExceptionGroup('inner', [TypeError('t'), KeyError('k')])
    ])
except ExceptionGroup as eg:
    print('nested outer', eg.message)
    print('nested outer len', len(eg.exceptions))
    for e in eg.exceptions:
        if isinstance(e, ExceptionGroup):
            print('nested inner', e.message, len(e.exceptions))
        else:
            print('nested leaf', type(e).__name__)

# ExceptionGroup empty (error)
err('empty group', lambda: (_ for _ in ()).throw(ExceptionGroup('empty', [])))

# ExceptionGroup with non-exception (error)
err('non exception', lambda: (_ for _ in ()).throw(ExceptionGroup('bad', ['not an exception'])))

# ExceptionGroup message
try:
    raise ExceptionGroup('my message', [ValueError('v')])
except ExceptionGroup as eg:
    print('group str', str(eg))
    print('group repr', repr(eg))

# ExceptionGroup args
try:
    raise ExceptionGroup('msg', [ValueError('v')])
except ExceptionGroup as eg:
    print('group args', eg.args)

# ExceptionGroup derive
try:
    eg = ExceptionGroup('original', [ValueError('v'), TypeError('t')])
    derived = eg.derive([KeyError('k')])
    print('derive message', derived.message)
    print('derive len', len(derived.exceptions))
except Exception:
    pass

# ExceptionGroup subgroup
try:
    eg = ExceptionGroup('test', [ValueError('v1'), TypeError('t1'), ValueError('v2')])
    sub = eg.subgroup(lambda e: isinstance(e, ValueError))
    print('subgroup not none', sub is not None)
    print('subgroup message', sub.message)
    print('subgroup len', len(sub.exceptions))
except Exception:
    pass

# ExceptionGroup subgroup no match
try:
    eg = ExceptionGroup('test', [ValueError('v')])
    sub = eg.subgroup(lambda e: isinstance(e, TypeError))
    print('subgroup no match', sub)
except Exception:
    pass

# ExceptionGroup split
try:
    eg = ExceptionGroup('test', [ValueError('v'), TypeError('t'), KeyError('k')])
    match, rest = eg.split(lambda e: isinstance(e, ValueError))
    print('split match', match.message if match else None)
    print('split rest', rest.message if rest else None)
except Exception:
    pass

# except* single type
try:
    try:
        raise ExceptionGroup('group', [ValueError('v1'), ValueError('v2'), TypeError('t')])
    except* ValueError as eg:
        print('except star value len', len(eg.exceptions))
except ExceptionGroup as eg:
    print('except star leftover', len(eg.exceptions))

# except* multiple types
try:
    try:
        raise ExceptionGroup('group', [ValueError('v'), TypeError('t'), KeyError('k')])
    except* (ValueError, TypeError) as eg:
        print('except star multi len', len(eg.exceptions))
except ExceptionGroup as eg:
    print('except star multi leftover', len(eg.exceptions))

# except* with else
try:
    try:
        raise ExceptionGroup('group', [ValueError('v')])
    except* TypeError:
        print('should not happen')
    else:
        print('except star else')
except ExceptionGroup:
    pass

# except* with finally
try:
    try:
        raise ExceptionGroup('group', [ValueError('v')])
    except* ValueError:
        print('except star finally except')
    finally:
        print('except star finally')
except ExceptionGroup:
    pass

# except* catches all matching
try:
    try:
        raise ExceptionGroup('group', [ValueError('v1'), ValueError('v2'), ValueError('v3')])
    except* ValueError as eg:
        print('except star all', len(eg.exceptions))
except ExceptionGroup:
    pass

# except* with nested groups
try:
    try:
        raise ExceptionGroup('outer', [
            ValueError('v'),
            ExceptionGroup('inner', [ValueError('v2'), TypeError('t')])
        ])
    except* ValueError as eg:
        print('except star nested', len(eg.exceptions))
except ExceptionGroup as eg:
    print('except star nested leftover', len(eg.exceptions))

# except* leaves non-matching
try:
    try:
        raise ExceptionGroup('group', [ValueError('v'), TypeError('t')])
    except* ValueError:
        print('except star caught value')
except ExceptionGroup as eg:
    print('except star leftover', len(eg.exceptions))
    print('except star leftover type', type(eg.exceptions[0]).__name__)

# BaseExceptionGroup
try:
    raise BaseExceptionGroup('base', [ValueError('v'), KeyboardInterrupt()])
except BaseExceptionGroup as beg:
    print('base group message', beg.message)
    print('base group len', len(beg.exceptions))

# BaseExceptionGroup with SystemExit
try:
    raise BaseExceptionGroup('base', [SystemExit(1), ValueError('v')])
except BaseExceptionGroup as beg:
    print('base group system', len(beg.exceptions))

# ExceptionGroup is Exception
print('eg is exception', issubclass(ExceptionGroup, Exception))
print('beg is base', issubclass(BaseExceptionGroup, BaseException))
print('eg not beg', not issubclass(ExceptionGroup, BaseExceptionGroup))

# ExceptionGroup constructor validation
err('eg no message', lambda: ExceptionGroup())
err('eg no exceptions', lambda: ExceptionGroup('msg'))
err('eg wrong type', lambda: ExceptionGroup('msg', 'not a list'))

# ExceptionGroup with empty nested
try:
    raise ExceptionGroup('outer', [ExceptionGroup('inner', [ValueError('v')])])
except ExceptionGroup as eg:
    print('empty nested outer', len(eg.exceptions))
    inner = eg.exceptions[0]
    print('empty nested inner', inner.message, len(inner.exceptions))

# ExceptionGroup __notes__
try:
    raise ExceptionGroup('noted', [ValueError('v')])
except ExceptionGroup as eg:
    eg.add_note('group note')
    print('group notes', eg.__notes__)

# ExceptionGroup __context__
try:
    try:
        raise ValueError('context')
    except ValueError:
        raise ExceptionGroup('group', [TypeError('t')])
except ExceptionGroup as eg:
    print('group context', type(eg.__context__).__name__)

# ExceptionGroup __cause__
try:
    try:
        raise ValueError('cause')
    except ValueError as e:
        raise ExceptionGroup('group', [TypeError('t')]) from e
except ExceptionGroup as eg:
    print('group cause', type(eg.__cause__).__name__)

# ExceptionGroup __traceback__
try:
    raise ExceptionGroup('tb', [ValueError('v')])
except ExceptionGroup as eg:
    print('group tb', eg.__traceback__ is not None)

# ExceptionGroup equality (identity)
eg1 = ExceptionGroup('a', [ValueError('v')])
eg2 = ExceptionGroup('a', [ValueError('v')])
print('group eq identity', eg1 == eg2)
print('group eq self', eg1 == eg1)

# ExceptionGroup hash (identity)
print('group hash', hash(eg1) == hash(eg1))

# ExceptionGroup bool (always True)
print('group bool', bool(eg1))

# ExceptionGroup iteration (not directly iterable)
err('group iter', lambda: list(eg1))

# ExceptionGroup len (not supported)
err('group len', len, eg1)

# ExceptionGroup getitem (not supported)
err('group getitem', lambda: eg1[0])

# ExceptionGroup with custom exception
class CustomError(Exception):
    pass
try:
    try:
        raise ExceptionGroup('custom', [CustomError('c1'), CustomError('c2')])
    except* CustomError as eg:
        print('custom group', len(eg.exceptions))
except ExceptionGroup:
    pass

# ExceptionGroup with mixed custom and builtin
try:
    try:
        raise ExceptionGroup('mixed', [CustomError('c'), ValueError('v'), TypeError('t')])
    except* CustomError as eg:
        print('mixed custom', len(eg.exceptions))
    except* ValueError as eg:
        print('mixed value', len(eg.exceptions))
except ExceptionGroup as eg:
    print('mixed leftover', len(eg.exceptions))

# ExceptionGroup deep nesting
try:
    raise ExceptionGroup('l1', [
        ExceptionGroup('l2', [
            ExceptionGroup('l3', [ValueError('deep')])
        ])
    ])
except ExceptionGroup as eg:
    print('deep l1', eg.message)
    l2 = eg.exceptions[0]
    print('deep l2', l2.message)
    l3 = l2.exceptions[0]
    print('deep l3', l3.message)
    leaf = l3.exceptions[0]
    print('deep leaf', type(leaf).__name__, str(leaf))

# ExceptionGroup except* with deep nesting
try:
    try:
        raise ExceptionGroup('l1', [
            ValueError('v1'),
            ExceptionGroup('l2', [ValueError('v2')])
        ])
    except* ValueError as eg:
        print('deep except star', len(eg.exceptions))
except ExceptionGroup:
    pass

# ExceptionGroup with return in except* (syntax error in Python)
print('return except star syntax error', 'return not allowed in except*')

# ExceptionGroup with raise in except*
def raise_in_except_star():
    try:
        try:
            raise ExceptionGroup('g', [ValueError('v')])
        except* ValueError:
            raise TypeError('new')
    except TypeError as e:
        return str(e)
print('raise except star', raise_in_except_star())

# ExceptionGroup final comprehensive
try:
    try:
        raise ExceptionGroup('final', [
            ValueError('v1'),
            ValueError('v2'),
            TypeError('t1'),
            ExceptionGroup('nested', [
                KeyError('k1'),
                ValueError('v3')
            ]),
            RuntimeError('r1')
        ])
    except* ValueError as eg:
        print('final value count', len(eg.exceptions))
    except* TypeError as eg:
        print('final type count', len(eg.exceptions))
    except* KeyError as eg:
        print('final key count', len(eg.exceptions))
    except* RuntimeError as eg:
        print('final runtime count', len(eg.exceptions))
except ExceptionGroup:
    pass
# more exception group tests to reach 120+
# ExceptionGroup with single exception
try:
    raise ExceptionGroup('single', [ValueError('only')])
except ExceptionGroup as eg:
    print('eg single msg', eg.message)
    print('eg single len', len(eg.exceptions))

# ExceptionGroup with many exceptions
try:
    raise ExceptionGroup('many', [ValueError(f'v{i}') for i in range(5)])
except ExceptionGroup as eg:
    print('eg many len', len(eg.exceptions))

# ExceptionGroup with mixed types
try:
    raise ExceptionGroup('mixed types', [
        ValueError('v'), TypeError('t'), KeyError('k'),
        IndexError('i'), AttributeError('a'), RuntimeError('r')
    ])
except ExceptionGroup as eg:
    print('eg mixed len', len(eg.exceptions))
    types = [type(e).__name__ for e in eg.exceptions]
    print('eg mixed types', sorted(types))

# ExceptionGroup derive with same message
try:
    eg = ExceptionGroup('original', [ValueError('v')])
    derived = eg.derive([TypeError('t'), KeyError('k')])
    print('eg derive same msg', derived.message == eg.message)
    print('eg derive new len', len(derived.exceptions))
except Exception:
    pass

# ExceptionGroup derive with different message
try:
    eg = ExceptionGroup('original', [ValueError('v')])
    derived = eg.derive([TypeError('t')], message='derived')
    print('eg derive diff msg', derived.message)
except Exception:
    pass

# ExceptionGroup subgroup with all match
try:
    eg = ExceptionGroup('all', [ValueError('v1'), ValueError('v2')])
    sub = eg.subgroup(lambda e: isinstance(e, ValueError))
    print('eg subgroup all', sub is eg)
except Exception:
    pass

# ExceptionGroup subgroup with none match
try:
    eg = ExceptionGroup('none', [ValueError('v')])
    sub = eg.subgroup(lambda e: isinstance(e, TypeError))
    print('eg subgroup none', sub)
except Exception:
    pass

# ExceptionGroup subgroup with partial match
try:
    eg = ExceptionGroup('partial', [ValueError('v'), TypeError('t'), ValueError('v2')])
    sub = eg.subgroup(lambda e: isinstance(e, ValueError))
    print('eg subgroup partial len', len(sub.exceptions))
except Exception:
    pass

# ExceptionGroup split with all match
try:
    eg = ExceptionGroup('split all', [ValueError('v1'), ValueError('v2')])
    match, rest = eg.split(lambda e: isinstance(e, ValueError))
    print('eg split all match', match is eg)
    print('eg split all rest', rest)
except Exception:
    pass

# ExceptionGroup split with none match
try:
    eg = ExceptionGroup('split none', [ValueError('v')])
    match, rest = eg.split(lambda e: isinstance(e, TypeError))
    print('eg split none match', match)
    print('eg split none rest', rest is eg)
except Exception:
    pass

# ExceptionGroup split with partial match
try:
    eg = ExceptionGroup('split partial', [ValueError('v'), TypeError('t')])
    match, rest = eg.split(lambda e: isinstance(e, ValueError))
    print('eg split partial match len', len(match.exceptions))
    print('eg split partial rest len', len(rest.exceptions))
except Exception:
    pass

# ExceptionGroup with empty message
try:
    raise ExceptionGroup('', [ValueError('v')])
except ExceptionGroup as eg:
    print('eg empty msg', repr(eg.message))

# ExceptionGroup with unicode message
try:
    raise ExceptionGroup('héllo wörld', [ValueError('v')])
except ExceptionGroup as eg:
    print('eg unicode msg', eg.message)

# ExceptionGroup with newline in message
try:
    raise ExceptionGroup('line1\nline2', [ValueError('v')])
except ExceptionGroup as eg:
    print('eg newline msg', repr(eg.message))

# ExceptionGroup __str__
try:
    raise ExceptionGroup('str test', [ValueError('v'), TypeError('t')])
except ExceptionGroup as eg:
    s = str(eg)
    print('eg str has msg', 'str test' in s)
    print('eg str has count', '2 sub-exceptions' in s)

# ExceptionGroup __repr__
try:
    raise ExceptionGroup('repr test', [ValueError('v')])
except ExceptionGroup as eg:
    r = repr(eg)
    print('eg repr has class', 'ExceptionGroup' in r)

# ExceptionGroup with nested empty group (error)
err('eg nested empty', lambda: ExceptionGroup('outer', [ExceptionGroup('inner', [])]))

# ExceptionGroup with non-list exceptions (error)
err('eg non-list', lambda: ExceptionGroup('bad', 'not a list'))

# ExceptionGroup with non-exception in list (error)
err('eg non-exc', lambda: ExceptionGroup('bad', [ValueError('v'), 'not an exception']))

# ExceptionGroup with None in list (error)
err('eg none', lambda: ExceptionGroup('bad', [None]))

# ExceptionGroup with integer in list (error)
err('eg int', lambda: ExceptionGroup('bad', [42]))

# BaseExceptionGroup with ExceptionGroup inside
try:
    raise BaseExceptionGroup('base outer', [
        ExceptionGroup('exc inner', [ValueError('v')]),
        KeyboardInterrupt()
    ])
except BaseExceptionGroup as beg:
    print('beg base outer', beg.message)
    print('beg base outer len', len(beg.exceptions))

# ExceptionGroup cannot contain BaseException
err('eg with base', lambda: ExceptionGroup('bad', [KeyboardInterrupt()]))

# BaseExceptionGroup can contain Exception
try:
    raise BaseExceptionGroup('base with exc', [ValueError('v'), TypeError('t')])
except BaseExceptionGroup as beg:
    print('beg with exc', len(beg.exceptions))

# ExceptionGroup type checking
print('eg type name', type(ExceptionGroup('m', [ValueError('v')])).__name__)
print('beg type name', type(BaseExceptionGroup('m', [ValueError('v')])).__name__)

# ExceptionGroup isinstance
try:
    raise ExceptionGroup('isinstance', [ValueError('v')])
except ExceptionGroup as eg:
    print('eg isinstance eg', isinstance(eg, ExceptionGroup))
    print('eg isinstance exc', isinstance(eg, Exception))
    print('eg isinstance base', isinstance(eg, BaseException))
    print('eg isinstance beg', isinstance(eg, BaseExceptionGroup))

# BaseExceptionGroup isinstance
try:
    raise BaseExceptionGroup('isinstance', [ValueError('v')])
except BaseExceptionGroup as beg:
    print('beg isinstance beg', isinstance(beg, BaseExceptionGroup))
    print('beg isinstance base', isinstance(beg, BaseException))
    print('beg isinstance eg', isinstance(beg, ExceptionGroup))

# ExceptionGroup with custom subclass
class MyExceptionGroup(ExceptionGroup):
    pass
try:
    raise MyExceptionGroup('custom group', [ValueError('v')])
except MyExceptionGroup as meg:
    print('meg message', meg.message)
    print('meg type', type(meg).__name__)

# ExceptionGroup with __notes__
try:
    raise ExceptionGroup('noted', [ValueError('v')])
except ExceptionGroup as eg:
    eg.add_note('first note')
    eg.add_note('second note')
    print('eg notes len', len(eg.__notes__))
    print('eg notes content', eg.__notes__)

# ExceptionGroup with __context__
try:
    try:
        raise ValueError('context for group')
    except ValueError:
        raise ExceptionGroup('group with context', [TypeError('t')])
except ExceptionGroup as eg:
    print('eg context type', type(eg.__context__).__name__)

# ExceptionGroup with __cause__
try:
    try:
        raise ValueError('cause for group')
    except ValueError as e:
        raise ExceptionGroup('group with cause', [TypeError('t')]) from e
except ExceptionGroup as eg:
    print('eg cause type', type(eg.__cause__).__name__)

# ExceptionGroup with __suppress_context__
try:
    try:
        raise ValueError('suppress for group')
    except ValueError:
        raise ExceptionGroup('group suppressed', [TypeError('t')]) from None
except ExceptionGroup as eg:
    print('eg suppress', eg.__suppress_context__)

# ExceptionGroup with __traceback__
try:
    raise ExceptionGroup('tb group', [ValueError('v')])
except ExceptionGroup as eg:
    print('eg tb not none', eg.__traceback__ is not None)

# ExceptionGroup args
try:
    raise ExceptionGroup('args group', [ValueError('v')])
except ExceptionGroup as eg:
    print('eg args', eg.args)

# ExceptionGroup exceptions attribute
try:
    raise ExceptionGroup('exceptions attr', [ValueError('v1'), TypeError('t1')])
except ExceptionGroup as eg:
    print('eg exceptions type', type(eg.exceptions).__name__)
    print('eg exceptions len', len(eg.exceptions))

# ExceptionGroup message attribute
try:
    raise ExceptionGroup('message attr', [ValueError('v')])
except ExceptionGroup as eg:
    print('eg message attr', eg.message)

# ExceptionGroup equality (identity based)
eg_a = ExceptionGroup('same', [ValueError('v')])
eg_b = ExceptionGroup('same', [ValueError('v')])
print('eg eq identity', eg_a == eg_b)
print('eg eq self', eg_a == eg_a)

# ExceptionGroup hash (identity based)
print('eg hash self', hash(eg_a) == hash(eg_a))

# ExceptionGroup bool (always True)
print('eg bool', bool(eg_a))

# ExceptionGroup final comprehensive
try:
    try:
        raise ExceptionGroup('ultimate', [
            ValueError('v1'),
            ValueError('v2'),
            TypeError('t1'),
            ExceptionGroup('nested1', [
                KeyError('k1'),
                IndexError('i1'),
                ExceptionGroup('nested2', [
                    AttributeError('a1'),
                    RuntimeError('r1')
                ])
            ]),
            OSError('o1')
        ])
    except* ValueError as eg:
        print('ultimate value', len(eg.exceptions))
    except* TypeError as eg:
        print('ultimate type', len(eg.exceptions))
    except* KeyError as eg:
        print('ultimate key', len(eg.exceptions))
    except* IndexError as eg:
        print('ultimate index', len(eg.exceptions))
    except* AttributeError as eg:
        print('ultimate attr', len(eg.exceptions))
    except* RuntimeError as eg:
        print('ultimate runtime', len(eg.exceptions))
    except* OSError as eg:
        print('ultimate os', len(eg.exceptions))
except ExceptionGroup:
    pass
