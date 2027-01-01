def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# basic exceptions
try:
    raise ValueError('test')
except ValueError as e:
    print('value error', str(e))

try:
    raise TypeError('bad type')
except TypeError as e:
    print('type error', str(e))

try:
    raise KeyError('missing')
except KeyError as e:
    print('key error', str(e))

try:
    raise IndexError('out of range')
except IndexError as e:
    print('index error', str(e))

try:
    raise AttributeError('no attr')
except AttributeError as e:
    print('attr error', str(e))

try:
    raise RuntimeError('runtime')
except RuntimeError as e:
    print('runtime error', str(e))

try:
    raise StopIteration('stop')
except StopIteration as e:
    print('stop iteration', str(e))

# exception hierarchy
print('value is exception', issubclass(ValueError, Exception))
print('exception is base', issubclass(Exception, BaseException))
print('type is exception', issubclass(TypeError, Exception))
print('key is lookup', issubclass(KeyError, LookupError))
print('index is lookup', issubclass(IndexError, LookupError))
print('lookup is exception', issubclass(LookupError, Exception))
print('arith is exception', issubclass(ArithmeticError, Exception))
print('zero div is arith', issubclass(ZeroDivisionError, ArithmeticError))
print('overflow is arith', issubclass(OverflowError, ArithmeticError))

# catching multiple exceptions
try:
    raise ValueError('x')
except (ValueError, TypeError) as e:
    print('multi catch', type(e).__name__)

# exception args
try:
    raise ValueError('arg1', 'arg2', 42)
except ValueError as e:
    print('args', e.args)

# exception with no args
try:
    raise ValueError()
except ValueError as e:
    print('no args', e.args)

# exception str with no args
try:
    raise ValueError()
except ValueError as e:
    print('str no args', repr(str(e)))

# exception str with one arg
try:
    raise ValueError('message')
except ValueError as e:
    print('str one arg', str(e))

# exception str with multiple args
try:
    raise ValueError('a', 'b')
except ValueError as e:
    print('str multi args', str(e))

# exception repr
try:
    raise ValueError('msg')
except ValueError as e:
    print('repr', repr(e))

# exception attributes
e = ValueError('test')
print('args attr', e.args)
print('dict', hasattr(e, '__dict__'))

# custom exception
class MyError(Exception):
    pass
try:
    raise MyError('custom')
except MyError as e:
    print('custom', str(e))

# custom exception with init
class CustomError(Exception):
    def __init__(self, code, message):
        super().__init__(message)
        self.code = code
try:
    raise CustomError(404, 'not found')
except CustomError as e:
    print('custom code', e.code)
    print('custom msg', str(e))

# exception chaining (implicit)
try:
    try:
        raise ValueError('inner')
    except ValueError:
        raise TypeError('outer')
except TypeError as e:
    print('chained', str(e))
    print('chained context', type(e.__context__).__name__)

# exception chaining (explicit)
try:
    try:
        raise ValueError('inner')
    except ValueError as e:
        raise TypeError('outer') from e
except TypeError as e:
    print('explicit chain', str(e))
    print('explicit cause', type(e.__cause__).__name__)

# exception from None
try:
    try:
        raise ValueError('inner')
    except ValueError:
        raise TypeError('outer') from None
except TypeError as e:
    print('from none', str(e))
    print('from none cause', e.__cause__)
    print('from none suppress', e.__suppress_context__)

# __traceback__
try:
    raise ValueError('tb test')
except ValueError as e:
    tb = e.__traceback__
    print('tb not none', tb is not None)
    print('tb frame name', tb.tb_frame.f_code.co_name)
    print('tb lineno', tb.tb_lineno > 0)

# __context__
try:
    try:
        1 / 0
    except ZeroDivisionError:
        raise ValueError('after zero')
except ValueError as e:
    print('context type', type(e.__context__).__name__)

# __cause__
try:
    try:
        1 / 0
    except ZeroDivisionError as e:
        raise ValueError('caused') from e
except ValueError as e:
    print('cause type', type(e.__cause__).__name__)

# __suppress_context__
try:
    try:
        1 / 0
    except ZeroDivisionError:
        raise ValueError('suppressed') from None
except ValueError as e:
    print('suppress', e.__suppress_context__)

# __notes__ (3.11+)
try:
    raise ValueError('with note')
except ValueError as e:
    e.add_note('additional info')
    print('notes', e.__notes__)

# bare except
try:
    raise ValueError('bare')
except:
    print('bare except caught')

# except with as
try:
    raise KeyError('key')
except KeyError as e:
    print('except as', str(e))

# else clause
try:
    x = 1 + 1
except ValueError:
    print('should not happen')
else:
    print('else clause', x)

# finally clause
try:
    raise ValueError('finally test')
except ValueError:
    print('except block')
finally:
    print('finally block')

# finally without except
try:
    x = 42
finally:
    print('finally only', x)

# try-except-else-finally
try:
    result = 10 / 2
except ZeroDivisionError:
    print('except')
else:
    print('else', result)
finally:
    print('finally')

# nested try
try:
    try:
        raise ValueError('nested')
    except ValueError:
        print('inner caught')
        raise
except ValueError:
    print('outer caught')

# reraise
try:
    try:
        raise ValueError('reraise')
    except ValueError:
        print('first catch')
        raise
except ValueError:
    print('reraise caught')

# exception in finally
try:
    try:
        raise ValueError('original')
    finally:
        raise TypeError('from finally')
except TypeError as e:
    print('finally raises', str(e))

# return in finally (swallows exception)
def return_in_finally():
    try:
        raise ValueError('swallowed')
    finally:
        return 'returned'
print('return finally', return_in_finally())

# break in finally
def break_in_finally():
    for i in range(3):
        try:
            raise ValueError('loop')
        finally:
            break
    return 'after loop'
print('break finally', break_in_finally())

# continue in finally
def continue_in_finally():
    result = []
    for i in range(3):
        try:
            if i == 1:
                raise ValueError('skip')
            result.append(i)
        finally:
            continue
    return result
print('continue finally', continue_in_finally())

# exception groups (3.11+)
try:
    raise ExceptionGroup('group', [ValueError('v'), TypeError('t')])
except ExceptionGroup as eg:
    print('group message', eg.message)
    print('group exceptions len', len(eg.exceptions))

# exception group with nested
try:
    raise ExceptionGroup('outer', [
        ValueError('v1'),
        ExceptionGroup('inner', [TypeError('t1'), KeyError('k1')])
    ])
except ExceptionGroup as eg:
    print('nested group', eg.message)
    print('nested len', len(eg.exceptions))

# except* (3.11+)
try:
    raise ExceptionGroup('multi', [ValueError('v'), ValueError('v2'), TypeError('t')])
except* ValueError as eg:
    print('except star value', len(eg.exceptions))
except* TypeError as eg:
    print('except star type', len(eg.exceptions))

# BaseExceptionGroup
try:
    raise BaseExceptionGroup('base group', [ValueError('v'), KeyboardInterrupt()])
except BaseExceptionGroup as beg:
    print('base group', beg.message)

# ExceptionGroup derive
try:
    eg = ExceptionGroup('test', [ValueError('v')])
    print('eg derive', eg.derive([TypeError('t')]).message)
except Exception:
    pass

# ExceptionGroup subgroup
try:
    eg = ExceptionGroup('test', [ValueError('v'), TypeError('t')])
    sub = eg.subgroup(lambda e: isinstance(e, ValueError))
    print('subgroup', sub.message if sub else None)
except Exception:
    pass

# exception with custom str
class StrError(Exception):
    def __str__(self):
        return f'Custom: {self.args[0]}'
try:
    raise StrError('test')
except StrError as e:
    print('custom str', str(e))

# exception with custom repr
class ReprError(Exception):
    def __repr__(self):
        return f'ReprError({self.args[0]!r})'
try:
    raise ReprError('test')
except ReprError as e:
    print('custom repr', repr(e))

# warning (not exception but similar) - manual test
w = UserWarning('test warning')
print('warning type', type(w).__name__)
print('warning message', str(w))

# SystemExit
try:
    raise SystemExit(42)
except SystemExit as e:
    print('system exit', e.code)

# KeyboardInterrupt
try:
    raise KeyboardInterrupt()
except KeyboardInterrupt:
    print('keyboard interrupt')

# GeneratorExit
try:
    raise GeneratorExit()
except GeneratorExit:
    print('generator exit')

# MemoryError
try:
    raise MemoryError('out of memory')
except MemoryError as e:
    print('memory error', str(e))

# RecursionError
def recurse():
    return recurse()
try:
    recurse()
except RecursionError as e:
    print('recursion error', type(e).__name__)

# NotImplementedError
try:
    raise NotImplementedError('not done')
except NotImplementedError as e:
    print('not implemented', str(e))

# OSError
try:
    raise OSError('os error')
except OSError as e:
    print('os error', str(e))

# IOError (alias of OSError)
print('io is os', IOError is OSError)

# EnvironmentError (alias of OSError)
print('env is os', EnvironmentError is OSError)

# WindowsError (alias of OSError on Windows, may not exist)
print('windows error exists', hasattr(__builtins__, 'WindowsError') if isinstance(__builtins__, dict) else hasattr(__builtins__, 'WindowsError'))

# VMSError (may not exist)
print('vms error exists', 'VMSError' in dir(__builtins__))

# final exception tests
try:
    raise ValueError('final', 42, 'test')
except ValueError as e:
    print('final args', e.args)
    print('final str', str(e))
    print('final repr', repr(e))
    print('final class', type(e).__name__)
    print('final module', type(e).__module__)
# more exception tests to reach 250+
# ZeroDivisionError
try:
    1 / 0
except ZeroDivisionError as e:
    print('zero div', str(e))

try:
    1 // 0
except ZeroDivisionError as e:
    print('zero floordiv', str(e))

try:
    1 % 0
except ZeroDivisionError as e:
    print('zero mod', str(e))

# OverflowError
try:
    raise OverflowError('math range error')
except OverflowError as e:
    print('overflow', str(e))

# NameError
try:
    undefined_variable
except NameError as e:
    print('name error', str(e))

# UnboundLocalError
def unbound():
    print(x)
    x = 1
try:
    unbound()
except UnboundLocalError as e:
    print('unbound', str(e))

# FileNotFoundError
try:
    raise FileNotFoundError('no such file')
except FileNotFoundError as e:
    print('file not found', str(e))

# IsADirectoryError
try:
    raise IsADirectoryError('is a directory')
except IsADirectoryError as e:
    print('is directory', str(e))

# NotADirectoryError
try:
    raise NotADirectoryError('not a directory')
except NotADirectoryError as e:
    print('not directory', str(e))

# TimeoutError
try:
    raise TimeoutError('timed out')
except TimeoutError as e:
    print('timeout', str(e))

# ConnectionError
try:
    raise ConnectionError('conn error')
except ConnectionError as e:
    print('connection', str(e))

# BrokenPipeError
try:
    raise BrokenPipeError('broken pipe')
except BrokenPipeError as e:
    print('broken pipe', str(e))

# ConnectionRefusedError
try:
    raise ConnectionRefusedError('refused')
except ConnectionRefusedError as e:
    print('conn refused', str(e))

# ConnectionResetError
try:
    raise ConnectionResetError('reset')
except ConnectionResetError as e:
    print('conn reset', str(e))

# ConnectionAbortedError
try:
    raise ConnectionAbortedError('aborted')
except ConnectionAbortedError as e:
    print('conn aborted', str(e))

# BlockingIOError
try:
    raise BlockingIOError('blocking')
except BlockingIOError as e:
    print('blocking io', str(e))

# InterruptedError
try:
    raise InterruptedError('interrupted')
except InterruptedError as e:
    print('interrupted', str(e))

# ChildProcessError
try:
    raise ChildProcessError('child')
except ChildProcessError as e:
    print('child process', str(e))

# ProcessLookupError
try:
    raise ProcessLookupError('process')
except ProcessLookupError as e:
    print('process lookup', str(e))

# PermissionError
try:
    raise PermissionError('denied')
except PermissionError as e:
    print('permission', str(e))

# ReferenceError
try:
    raise ReferenceError('reference')
except ReferenceError as e:
    print('reference', str(e))

# SyntaxError
try:
    eval('1 +')
except SyntaxError as e:
    print('syntax', str(e))

# IndentationError
try:
    eval('if True:\npass')
except IndentationError as e:
    print('indentation', type(e).__name__)
except SyntaxError as e:
    print('indentation syntax', type(e).__name__)

# TabError
try:
    raise TabError('tab')
except TabError as e:
    print('tab error', str(e))

# UnicodeError
try:
    raise UnicodeError('unicode')
except UnicodeError as e:
    print('unicode', str(e))

# UnicodeDecodeError
try:
    raise UnicodeDecodeError('utf-8', b'abc', 0, 1, 'invalid start byte')
except UnicodeDecodeError as e:
    print('unicode decode', type(e).__name__)

# UnicodeEncodeError
try:
    raise UnicodeEncodeError('ascii', 'caf\u00e9', 3, 4, 'ordinal not in range')
except UnicodeEncodeError as e:
    print('unicode encode', str(e))

# UnicodeTranslateError
try:
    raise UnicodeTranslateError('unicode', 0, 1, 'reason')
except UnicodeTranslateError as e:
    print('unicode translate', str(e))

# AssertionError
try:
    assert False, 'assertion failed'
except AssertionError as e:
    print('assertion', str(e))

try:
    assert 1 == 2
except AssertionError as e:
    print('assertion no msg', repr(str(e)))

# FloatingPointError
try:
    raise FloatingPointError('fp error')
except FloatingPointError as e:
    print('floating point', str(e))

# EOFError
try:
    raise EOFError('eof')
except EOFError as e:
    print('eof', str(e))

# ImportError
try:
    raise ImportError('import')
except ImportError as e:
    print('import', str(e))

# ModuleNotFoundError
try:
    raise ModuleNotFoundError('module')
except ModuleNotFoundError as e:
    print('module not found', str(e))

# AttributeError variants
try:
    (1).nonexistent
except AttributeError as e:
    print('attr int', str(e))

try:
    'str'.nonexistent
except AttributeError as e:
    print('attr str', str(e))

# TypeError variants
try:
    len(42)
except TypeError as e:
    print('type len', str(e))

try:
    'a' + 1
except TypeError as e:
    print('type add', str(e))

try:
    [1, 2].__getitem__('a')
except TypeError as e:
    print('type index', str(e))

try:
    int('abc')
except ValueError as e:
    print('value int', str(e))

try:
    float('xyz')
except ValueError as e:
    print('value float', str(e))

try:
    int('10', 2)
except ValueError as e:
    print('value base', str(e))

# KeyError variants
try:
    {}['missing']
except KeyError as e:
    print('key dict', str(e))

try:
    {'a': 1}['b']
except KeyError as e:
    print('key missing', str(e))

# IndexError variants
try:
    [1, 2, 3][10]
except IndexError as e:
    print('index list', str(e))

try:
    'abc'[10]
except IndexError as e:
    print('index str', str(e))

try:
    (1, 2)[5]
except IndexError as e:
    print('index tuple', str(e))

# RuntimeError variants
try:
    raise RuntimeError('generic runtime')
except RuntimeError as e:
    print('runtime generic', str(e))

# StopIteration variants
try:
    next(iter([]))
except StopIteration as e:
    print('stop empty', repr(str(e)))

# StopAsyncIteration
try:
    raise StopAsyncIteration('async stop')
except StopAsyncIteration as e:
    print('stop async', str(e))

# Warning categories
try:
    raise UserWarning('user warning')
except UserWarning as e:
    print('user warning', str(e))

try:
    raise DeprecationWarning('deprecated')
except DeprecationWarning as e:
    print('deprecation', str(e))

try:
    raise PendingDeprecationWarning('pending')
except PendingDeprecationWarning as e:
    print('pending deprecation', str(e))

try:
    raise SyntaxWarning('syntax warning')
except SyntaxWarning as e:
    print('syntax warning', str(e))

try:
    raise RuntimeWarning('runtime warning')
except RuntimeWarning as e:
    print('runtime warning', str(e))

try:
    raise FutureWarning('future')
except FutureWarning as e:
    print('future warning', str(e))

try:
    raise ImportWarning('import warning')
except ImportWarning as e:
    print('import warning', str(e))

try:
    raise UnicodeWarning('unicode warning')
except UnicodeWarning as e:
    print('unicode warning', str(e))

try:
    raise BytesWarning('bytes warning')
except BytesWarning as e:
    print('bytes warning', str(e))

try:
    raise ResourceWarning('resource warning')
except ResourceWarning as e:
    print('resource warning', str(e))

# Exception with custom attributes
class DetailedError(Exception):
    def __init__(self, code, message, details=None):
        super().__init__(message)
        self.code = code
        self.details = details or {}
de = DetailedError(500, 'server error', {'retry': True})
print('detailed code', de.code)
print('detailed msg', str(de))
print('detailed details', de.details)

# Exception pickling (manual)
try:
    raise ValueError('pickle test')
except ValueError as e:
    print('pickle args', e.args)

# Exception with __reduce__
class ReducibleError(Exception):
    def __reduce__(self):
        return (ReducibleError, self.args)
try:
    raise ReducibleError('reduce')
except ReducibleError as e:
    print('reduce error', e.__reduce__())

# Multiple inheritance exception
class MyBaseError(Exception):
    pass
class MyMixin:
    pass
class MyCombinedError(MyBaseError, MyMixin):
    pass
try:
    raise MyCombinedError('combined')
except MyCombinedError as e:
    print('combined error', str(e))
print('combined mro', [c.__name__ for c in MyCombinedError.__mro__])

# Exception hierarchy depth
print('value mro', [c.__name__ for c in ValueError.__mro__])
print('type mro', [c.__name__ for c in TypeError.__mro__])
print('key mro', [c.__name__ for c in KeyError.__mro__])
print('os mro', [c.__name__ for c in OSError.__mro__])

# catch base exception
try:
    raise ValueError('base catch')
except Exception as e:
    print('base catch', type(e).__name__)

# catch BaseException
try:
    raise KeyboardInterrupt()
except BaseException as e:
    print('base exception catch', type(e).__name__)

# exception ordering (specific before general)
try:
    raise KeyError('ordered')
except Exception:
    print('general first')
except KeyError:
    print('specific second')

try:
    raise KeyError('ordered2')
except KeyError:
    print('specific first')
except Exception:
    print('general second')

# exception with multiple except clauses
try:
    raise TypeError('multi except')
except ValueError:
    print('value')
except TypeError:
    print('type')
except Exception:
    print('general')

# exception with tuple of types
try:
    raise OSError('tuple except')
except (ValueError, TypeError):
    print('value or type')
except OSError:
    print('os error')

# nested exception handling
def nested_exceptions():
    try:
        try:
            try:
                raise ValueError('deep')
            except ValueError:
                print('level 3')
                raise
        except ValueError:
            print('level 2')
            raise
    except ValueError:
        print('level 1')
nested_exceptions()

# exception in loop
for i in range(3):
    try:
        if i == 1:
            raise ValueError(f'error {i}')
        print('loop ok', i)
    except ValueError as e:
        print('loop error', str(e))

# exception with else in loop
for i in range(3):
    try:
        if i == 1:
            raise ValueError('skip')
    except ValueError:
        continue
    else:
        print('loop else', i)

# exception with finally in loop
for i in range(3):
    try:
        print('loop finally try', i)
    finally:
        print('loop finally', i)

# exception suppression context
e = ValueError('test')
print('suppress default', e.__suppress_context__)

# exception cause is None by default
e2 = ValueError('test2')
print('cause default', e2.__cause__)

# exception context is None by default
e3 = ValueError('test3')
print('context default', e3.__context__)

# exception traceback is None by default
e4 = ValueError('test4')
print('traceback default', e4.__traceback__)

# exception notes is None by default (or absent)
e5 = ValueError('test5')
print('notes default', hasattr(e5, '__notes__'))

# final exception comprehensive
try:
    raise ValueError('final', 'comprehensive', 42, [1, 2, 3])
except ValueError as e:
    print('final comp args', e.args)
    print('final comp str', str(e))
    print('final comp repr', repr(e))
    print('final comp class', type(e).__name__)
    print('final comp module', type(e).__module__)
    print('final comp mro', [c.__name__ for c in type(e).__mro__])
    print('final comp dict', hasattr(e, '__dict__'))
    print('final comp cause', e.__cause__)
    print('final comp context', e.__context__)
    print('final comp suppress', e.__suppress_context__)
    print('final comp traceback', e.__traceback__ is not None)

# even more exception tests to reach 250+
# ArithmeticError variants
try:
    raise ArithmeticError('arith')
except ArithmeticError as e:
    print('arith', str(e))

# LookupError variants
try:
    raise LookupError('lookup')
except LookupError as e:
    print('lookup', str(e))

# BufferError
try:
    raise BufferError('buffer')
except BufferError as e:
    print('buffer', str(e))

# EnvironmentError alias
print('env is os', EnvironmentError is OSError)

# IOError alias
print('io is os', IOError is OSError)

# WindowsError (may not exist on non-Windows)
try:
    WindowsError
except NameError:
    print('windows error not defined')

# VMSError (may not exist)
try:
    VMSError
except NameError:
    print('vms error not defined')

# exception with multiple args and str
try:
    raise ValueError(1, 2, 3, 'four')
except ValueError as e:
    print('multi arg str', str(e))
    print('multi arg repr', repr(e))

# exception with tuple arg
try:
    raise ValueError((1, 2, 3))
except ValueError as e:
    print('tuple arg', str(e))

# exception with dict arg
try:
    raise ValueError({'key': 'value'})
except ValueError as e:
    print('dict arg', str(e))

# exception with list arg
try:
    raise ValueError([1, 2, 3])
except ValueError as e:
    print('list arg', str(e))

# exception with None arg
try:
    raise ValueError(None)
except ValueError as e:
    print('none arg', str(e))

# exception with empty string arg
try:
    raise ValueError('')
except ValueError as e:
    print('empty str arg', repr(str(e)))

# exception with unicode arg
try:
    raise ValueError('héllo wörld')
except ValueError as e:
    print('unicode arg', str(e))

# exception with newline in arg
try:
    raise ValueError('line1\nline2')
except ValueError as e:
    print('newline arg', repr(str(e)))

# exception with tab in arg
try:
    raise ValueError('col1\tcol2')
except ValueError as e:
    print('tab arg', repr(str(e)))

# custom exception with class attribute
class ClassAttrError(Exception):
    default_code = 500
try:
    raise ClassAttrError('error')
except ClassAttrError as e:
    print('class attr error', e.default_code)

# custom exception with __str__ override
class StrOverrideError(Exception):
    def __str__(self):
        return f'OVERRIDE:{self.args[0]}'
try:
    raise StrOverrideError('test')
except StrOverrideError as e:
    print('str override', str(e))

# custom exception with __repr__ override
class ReprOverrideError(Exception):
    def __repr__(self):
        return f'REPR:{self.args[0]}'
try:
    raise ReprOverrideError('test')
except ReprOverrideError as e:
    print('repr override', repr(e))

# exception with __notes__ add multiple
try:
    raise ValueError('noted')
except ValueError as e:
    e.add_note('note 1')
    e.add_note('note 2')
    e.add_note('note 3')
    print('multi notes', len(e.__notes__))
    print('notes content', e.__notes__)

# exception with __notes__ on group
try:
    raise ExceptionGroup('noted group', [ValueError('v')])
except ExceptionGroup as eg:
    eg.add_note('group note 1')
    eg.add_note('group note 2')
    print('group notes', eg.__notes__)

# exception chaining depth
def chain_depth(n):
    try:
        if n <= 0:
            raise ValueError('bottom')
        chain_depth(n - 1)
    except ValueError as e:
        raise TypeError(f'level {n}') from e
try:
    chain_depth(3)
except TypeError as e:
    depth = 0
    current = e
    while current.__cause__ is not None:
        depth += 1
        current = current.__cause__
    print('chain depth', depth)

# exception context chain depth
def context_depth(n):
    try:
        if n <= 0:
            raise ValueError('bottom ctx')
        context_depth(n - 1)
    except ValueError:
        raise TypeError(f'ctx level {n}')
try:
    context_depth(3)
except TypeError as e:
    depth = 0
    current = e
    while current.__context__ is not None:
        depth += 1
        current = current.__context__
    print('context depth', depth)

# exception with __traceback__ manipulation
try:
    raise ValueError('tb manip')
except ValueError as e:
    tb = e.__traceback__
    print('tb manip not none', tb is not None)
    e.__traceback__ = None
    print('tb manip cleared', e.__traceback__)

# exception equality (identity)
e1 = ValueError('same')
e2 = ValueError('same')
print('exc eq identity', e1 == e2)
print('exc eq self', e1 == e1)

# exception hash (identity)
print('exc hash', hash(e1) == hash(e1))

# exception bool (always True)
print('exc bool', bool(e1))

# exception in set
exc_set = {ValueError('a'), ValueError('b')}
print('exc set len', len(exc_set))

# exception as dict key
exc_dict = {ValueError('key'): 'value'}
print('exc dict len', len(exc_dict))

# exception ordering (not supported)
err('exc lt', lambda: ValueError('a') < ValueError('b'))

# exception with __class__ assignment
e_class = ValueError('original')
print('exc class before', type(e_class).__name__)
# e_class.__class__ = TypeError  # This works in CPython
#print('exc class after', type(e_class).__name__)

# exception with args modification
e_args = ValueError('original')
print('exc args before', e_args.args)
e_args.args = ('modified',)
print('exc args after', e_args.args)
print('exc str after', str(e_args))

# exception with __dict__ modification
e_dict = ValueError('dict test')
e_dict.custom_attr = 'custom_value'
print('exc dict custom', e_dict.custom_attr)
print('exc dict keys', sorted(e_dict.__dict__.keys()))

# exception del attr
e_del = ValueError('del test')
e_del.temp = 'temporary'
print('exc del before', hasattr(e_del, 'temp'))
del e_del.temp
print('exc del after', hasattr(e_del, 'temp'))

# exception with __getattr__
class GetAttrError(Exception):
    def __getattr__(self, name):
        return f'fallback:{name}'
try:
    raise GetAttrError('test')
except GetAttrError as e:
    print('exc getattr', e.nonexistent)

# exception with __setattr__
class SetAttrError(Exception):
    def __setattr__(self, name, value):
        if name == 'args':
            super().__setattr__(name, value)
        else:
            super().__setattr__(name, value.upper() if isinstance(value, str) else value)
try:
    raise SetAttrError('test')
except SetAttrError as e:
    e.custom = 'hello'
    print('exc setattr', e.custom)

# exception final comprehensive test
class UltimateError(Exception):
    '''Ultimate error class for testing.'''
    error_code = 999
    def __init__(self, message, code=None, details=None):
        super().__init__(message)
        self.code = code or self.error_code
        self.details = details or {}
        self.timestamp = 'fixed'
    def __str__(self):
        return f'[{self.code}] {self.args[0]}'
    def __repr__(self):
        return f'UltimateError({self.args[0]!r}, code={self.code})'
    def to_dict(self):
        return {'code': self.code, 'message': str(self), 'details': self.details}
try:
    raise UltimateError('ultimate failure', code=500, details={'retry': True, 'timeout': 30})
except UltimateError as e:
    print('ultimate str', str(e))
    print('ultimate repr', repr(e))
    print('ultimate code', e.code)
    print('ultimate details', e.details)
    print('ultimate timestamp', e.timestamp)
    print('ultimate to_dict', e.to_dict())
    print('ultimate args', e.args)
    print('ultimate class', type(e).__name__)
    print('ultimate module', type(e).__module__)
    print('ultimate doc', type(e).__doc__)
    print('ultimate mro', [c.__name__ for c in type(e).__mro__])
    print('ultimate dict keys', sorted(e.__dict__.keys()))
    print('ultimate cause', e.__cause__)
    print('ultimate context', e.__context__)
    print('ultimate suppress', e.__suppress_context__)
    print('ultimate traceback', e.__traceback__ is not None)
    print('ultimate notes', hasattr(e, '__notes__'))
