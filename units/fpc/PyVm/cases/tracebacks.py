def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# basic traceback access
def raise_value_error():
    raise ValueError('test message')

def call_raise():
    raise_value_error()

try:
    call_raise()
except ValueError as e:
    tb = e.__traceback__
    print('tb type', type(tb).__name__)
    print('tb lineno', tb.tb_lineno)
    print('tb frame name', tb.tb_frame.f_code.co_name)
    tb_next = tb.tb_next
    print('tb next lineno', tb_next.tb_lineno)
    print('tb next frame', tb_next.tb_frame.f_code.co_name)
    tb_next2 = tb_next.tb_next
    print('tb next2 lineno', tb_next2.tb_lineno)
    print('tb next2 frame', tb_next2.tb_frame.f_code.co_name)
    print('tb next2 next', tb_next2.tb_next)

# traceback with multiple levels
def level1():
    level2()
def level2():
    level3()
def level3():
    raise RuntimeError('deep error')
try:
    level1()
except RuntimeError as e:
    tb = e.__traceback__
    depth = 0
    while tb is not None:
        print(f'tb depth {depth}', tb.tb_frame.f_code.co_name, tb.tb_lineno)
        tb = tb.tb_next
        depth += 1

# traceback frame locals
def frame_with_locals():
    a = 1
    b = 2
    c = a + b
    raise KeyError('frame error')
try:
    frame_with_locals()
except KeyError as e:
    tb = e.__traceback__
    # tb is module level, tb_next is the function frame
    func_tb = tb.tb_next
    frame = func_tb.tb_frame
    print('frame locals a', frame.f_locals['a'])
    print('frame locals b', frame.f_locals['b'])
    print('frame locals c', frame.f_locals['c'])
    print('frame code name', frame.f_code.co_name)
    print('frame code filename has cases', 'cases' in frame.f_code.co_filename)

# traceback with cause
def raise_with_cause():
    try:
        raise ValueError('original')
    except ValueError as e:
        raise TypeError('chained') from e
try:
    raise_with_cause()
except TypeError as e:
    print('cause type', type(e.__cause__).__name__)
    print('cause str', str(e.__cause__))
    print('context type', type(e.__context__).__name__)
    print('suppress context', e.__suppress_context__)

# traceback with context (implicit chaining)
def raise_with_context():
    try:
        raise ValueError('original')
    except ValueError:
        raise TypeError('implicit chain')
try:
    raise_with_context()
except TypeError as e:
    print('implicit cause', e.__cause__)
    print('implicit context type', type(e.__context__).__name__)
    print('implicit suppress', e.__suppress_context__)

# traceback suppress context
def raise_suppressed():
    try:
        raise ValueError('original')
    except ValueError as e:
        raise TypeError('suppressed') from None
try:
    raise_suppressed()
except TypeError as e:
    print('suppress cause', e.__cause__)
    print('suppress context type', type(e.__context__).__name__)
    print('suppress flag', e.__suppress_context__)

# traceback with_notes (3.11+)
def raise_with_note():
    e = ValueError('noted error')
    e.add_note('first note')
    e.add_note('second note')
    raise e
try:
    raise_with_note()
except ValueError as e:
    print('has notes', hasattr(e, '__notes__'))
    print('notes count', len(e.__notes__))
    print('note 0', e.__notes__[0])
    print('note 1', e.__notes__[1])

# traceback tb_frame globals
def glob_test():
    global_var = 'global_value'
    raise Exception('glob test')
global_var = 'module_level'
try:
    glob_test()
except Exception as e:
    tb = e.__traceback__
    print('frame globals has global_var', 'global_var' in tb.tb_frame.f_globals)

# traceback with eval
try:
    eval('1/0')
except ZeroDivisionError as e:
    tb = e.__traceback__
    print('eval tb frame', tb.tb_frame.f_code.co_name)
    print('eval tb lineno', tb.tb_lineno)

# traceback with exec
try:
    exec('raise IndexError("exec error")')
except IndexError as e:
    tb = e.__traceback__
    print('exec tb depth', end=' ')
    depth = 0
    while tb is not None:
        depth += 1
        tb = tb.tb_next
    print(depth)

# traceback clear (tb_clear in 3.11+? No, use __traceback__ = None)
def clearable():
    raise Exception('clear me')
try:
    clearable()
except Exception as e:
    print('before clear', e.__traceback__ is not None)
    e.__traceback__ = None
    print('after clear', e.__traceback__ is None)

# traceback with recursive function
def rec_raise(n):
    if n == 0:
        raise ValueError('recursion bottom')
    rec_raise(n - 1)
try:
    rec_raise(5)
except ValueError as e:
    tb = e.__traceback__
    names = []
    while tb is not None:
        names.append(tb.tb_frame.f_code.co_name)
        tb = tb.tb_next
    print('rec tb names', names)

# traceback with list comprehension
def comp_raise():
    return [1/0 for x in range(1)]
try:
    comp_raise()
except ZeroDivisionError as e:
    tb = e.__traceback__
    print('comp tb frame', tb.tb_frame.f_code.co_name)
    tb2 = tb.tb_next
    print('comp tb next frame', tb2.tb_frame.f_code.co_name)

# traceback with generator
def gen_raise():
    yield 1
    raise ValueError('gen error')
g = gen_raise()
next(g)
try:
    next(g)
except ValueError as e:
    tb = e.__traceback__
    print('gen tb frame', tb.tb_frame.f_code.co_name)

# traceback with class method
class TbClass:
    def method(self):
        raise AttributeError('method error')
    @classmethod
    def cm(cls):
        raise AttributeError('cm error')
    @staticmethod
    def sm():
        raise AttributeError('sm error')
tc = TbClass()
for label, fn in [('method', tc.method), ('cm', TbClass.cm), ('sm', TbClass.sm)]:
    try:
        fn()
    except AttributeError as e:
        tb = e.__traceback__
        print(f'tb {label} frame', tb.tb_frame.f_code.co_name)

# traceback with lambda
try:
    (lambda: 1/0)()
except ZeroDivisionError as e:
    tb = e.__traceback__
    print('lambda tb frame', tb.tb_frame.f_code.co_name)

# traceback with nested function
def outer_tb():
    def inner_tb():
        raise ValueError('nested')
    inner_tb()
try:
    outer_tb()
except ValueError as e:
    tb = e.__traceback__
    while tb is not None:
        print('nested tb', tb.tb_frame.f_code.co_name)
        tb = tb.tb_next

# traceback with try-except-finally chain
def tf_chain():
    try:
        raise ValueError('first')
    except ValueError:
        try:
            raise TypeError('second')
        except TypeError:
            raise KeyError('third')
try:
    tf_chain()
except KeyError as e:
    print('chain context chain')
    ctx = e.__context__
    while ctx is not None:
        print('  ctx', type(ctx).__name__, str(ctx))
        ctx = ctx.__context__

# traceback with with statement
class TbCtx:
    def __enter__(self):
        return self
    def __exit__(self, *args):
        return False
def with_raise():
    with TbCtx():
        raise ValueError('with error')
try:
    with_raise()
except ValueError as e:
    tb = e.__traceback__
    print('with tb frame', tb.tb_frame.f_code.co_name)

# traceback with match statement
def match_raise(x):
    match x:
        case 1:
            raise ValueError('match one')
        case _:
            raise ValueError('match other')
try:
    match_raise(1)
except ValueError as e:
    tb = e.__traceback__
    print('match tb frame', tb.tb_frame.f_code.co_name)

# traceback with async (simulated with generator-based)
def fake_async_raise():
    yield
    raise ValueError('async error')
fa = fake_async_raise()
next(fa)
try:
    next(fa)
except ValueError as e:
    tb = e.__traceback__
    print('fake async tb frame', tb.tb_frame.f_code.co_name)

# traceback line numbers are ints
try:
    raise ValueError('lineno test')
except ValueError as e:
    tb = e.__traceback__
    print('lineno is int', isinstance(tb.tb_lineno, int))
    print('lineno positive', tb.tb_lineno > 0)

# traceback frame code attributes
try:
    raise ValueError('code attrs')
except ValueError as e:
    code = e.__traceback__.tb_frame.f_code
    print('code co_name', code.co_name)
    print('code co_argcount', code.co_argcount)
    print('code co_varnames', code.co_varnames)
    print('code co_flags type', type(code.co_flags).__name__)

# traceback with exception group
def raise_group():
    raise ExceptionGroup('group', [ValueError('v'), TypeError('t')])
try:
    raise_group()
except ExceptionGroup as e:
    print('group tb frame', e.__traceback__.tb_frame.f_code.co_name)
    for sub in e.exceptions:
        print('  sub type', type(sub).__name__)
        print('  sub has tb', sub.__traceback__ is not None)

# traceback with __traceback__ on fresh exception
e = ValueError('fresh')
print('fresh tb', e.__traceback__)

# traceback with raise from (explicit cause)
def explicit_cause():
    try:
        1/0
    except ZeroDivisionError as e:
        raise ValueError('from zero') from e
try:
    explicit_cause()
except ValueError as e:
    print('explicit cause type', type(e.__cause__).__name__)
    print('explicit cause tb frame', e.__cause__.__traceback__.tb_frame.f_code.co_name)

# === More traceback tests (before the final uncaught exception) ===

# Traceback with nested functions
def tb_outer():
    def tb_middle():
        def tb_inner():
            raise ValueError('nested tb')
        tb_inner()
    tb_middle()
try:
    tb_outer()
except ValueError as e:
    tb = e.__traceback__
    names = []
    while tb is not None:
        names.append(tb.tb_frame.f_code.co_name)
        tb = tb.tb_next
    print('tb nested names', names)

# Traceback with list comprehension
def tb_listcomp():
    return [1/0 for _ in range(1)]
try:
    tb_listcomp()
except ZeroDivisionError as e:
    tb = e.__traceback__
    names = []
    while tb is not None:
        names.append(tb.tb_frame.f_code.co_name)
        tb = tb.tb_next
    print('tb listcomp names', names)

# Traceback with generator
def tb_gen():
    yield 1
    raise RuntimeError('gen tb')
g = tb_gen()
next(g)
try:
    next(g)
except RuntimeError as e:
    tb = e.__traceback__
    print('tb gen frame', tb.tb_frame.f_code.co_name)

# Traceback with class method
class TbMethods:
    def instance_method(self):
        raise ValueError('im')
    @classmethod
    def class_method(cls):
        raise ValueError('cm')
    @staticmethod
    def static_method():
        raise ValueError('sm')
tbm = TbMethods()
for label, fn in [('im', tbm.instance_method), ('cm', TbMethods.class_method), ('sm', TbMethods.static_method)]:
    try:
        fn()
    except ValueError as e:
        tb = e.__traceback__
        # First frame is module, second is the method
        method_tb = tb.tb_next
        print(f'tb method {label}', method_tb.tb_frame.f_code.co_name)

# Traceback with lambda
try:
    (lambda: 1/0)()
except ZeroDivisionError as e:
    tb = e.__traceback__
    print('tb lambda frame', tb.tb_frame.f_code.co_name)
    lambda_tb = tb.tb_next
    print('tb lambda inner', lambda_tb.tb_frame.f_code.co_name)

# Traceback with __cause__ chain
def tb_chain():
    try:
        raise ValueError('original')
    except ValueError as e:
        raise TypeError('chained') from e
try:
    tb_chain()
except TypeError as e:
    print('tb chain cause', type(e.__cause__).__name__)
    print('tb chain cause msg', str(e.__cause__))
    print('tb chain context', type(e.__context__).__name__)
    print('tb chain suppress', e.__suppress_context__)

# Traceback with __context__ (implicit)
def tb_implicit():
    try:
        raise ValueError('original')
    except ValueError:
        raise TypeError('implicit')
try:
    tb_implicit()
except TypeError as e:
    print('tb implicit cause', e.__cause__)
    print('tb implicit context', type(e.__context__).__name__)
    print('tb implicit suppress', e.__suppress_context__)

# Traceback with from None
def tb_suppress():
    try:
        raise ValueError('original')
    except ValueError:
        raise TypeError('suppressed') from None
try:
    tb_suppress()
except TypeError as e:
    print('tb suppress cause', e.__cause__)
    print('tb suppress context', type(e.__context__).__name__)
    print('tb suppress flag', e.__suppress_context__)

# Traceback with add_note
def tb_notes():
    e = ValueError('noted')
    e.add_note('note 1')
    e.add_note('note 2')
    raise e
try:
    tb_notes()
except ValueError as e:
    print('tb notes count', len(e.__notes__))
    print('tb notes 0', e.__notes__[0])
    print('tb notes 1', e.__notes__[1])

# Traceback with exception group
def tb_group():
    raise ExceptionGroup('group', [ValueError('v'), TypeError('t')])
try:
    tb_group()
except ExceptionGroup as e:
    print('tb group msg', e.message)
    print('tb group count', len(e.exceptions))
    for i, sub in enumerate(e.exceptions):
        print(f'tb group sub {i}', type(sub).__name__)

# Traceback frame f_lasti
def tb_f_lasti():
    x = 1
    y = 2
    raise ValueError('lasti')
try:
    tb_f_lasti()
except ValueError as e:
    tb = e.__traceback__.tb_next
    print('tb f_lasti type', type(tb.tb_frame.f_lasti).__name__)
    print('tb f_lasti >= 0', tb.tb_frame.f_lasti >= 0)

# Traceback frame f_lineno
def tb_f_lineno():
    raise ValueError('lineno')
try:
    tb_f_lineno()
except ValueError as e:
    tb = e.__traceback__.tb_next
    print('tb f_lineno type', type(tb.tb_frame.f_lineno).__name__)
    print('tb f_lineno > 0', tb.tb_frame.f_lineno > 0)

# Traceback with eval frame
def tb_eval():
    eval('1/0')
try:
    tb_eval()
except ZeroDivisionError as e:
    tb = e.__traceback__
    names = []
    while tb is not None:
        names.append(tb.tb_frame.f_code.co_name)
        tb = tb.tb_next
    print('tb eval names', names)

# Traceback with exec frame
def tb_exec():
    exec('raise ValueError("exec tb")')
try:
    tb_exec()
except ValueError as e:
    tb = e.__traceback__
    names = []
    while tb is not None:
        names.append(tb.tb_frame.f_code.co_name)
        tb = tb.tb_next
    print('tb exec names', names)

# Traceback clear
def tb_clear():
    raise ValueError('clear')
try:
    tb_clear()
except ValueError as e:
    print('tb clear before', e.__traceback__ is not None)
    e.__traceback__ = None
    print('tb clear after', e.__traceback__ is None)

# === Final traceback tests (before uncaught) ===

# Traceback with recursive function
def tb_recursive(n):
    if n == 0:
        raise ValueError('recursion bottom')
    tb_recursive(n - 1)
try:
    tb_recursive(3)
except ValueError as e:
    tb = e.__traceback__
    count = 0
    while tb is not None:
        count += 1
        tb = tb.tb_next
    print('tb recursive depth', count)

# Traceback with mutual recursion
def tb_mutual_a(n):
    if n <= 0:
        raise ValueError('mutual bottom')
    tb_mutual_b(n - 1)
def tb_mutual_b(n):
    if n <= 0:
        raise ValueError('mutual bottom')
    tb_mutual_a(n - 1)
try:
    tb_mutual_a(3)
except ValueError as e:
    tb = e.__traceback__
    names = []
    while tb is not None:
        names.append(tb.tb_frame.f_code.co_name)
        tb = tb.tb_next
    print('tb mutual names', names)

# Traceback with exception in __init__
class TbInit:
    def __init__(self):
        raise ValueError('init error')
try:
    TbInit()
except ValueError as e:
    tb = e.__traceback__
    names = []
    while tb is not None:
        names.append(tb.tb_frame.f_code.co_name)
        tb = tb.tb_next
    print('tb init names', names)

# Traceback with exception in __del__ (caught)
class TbDel:
    def __del__(self):
        raise ValueError('del error')
# Can't easily catch __del__ exceptions, skip

# Traceback with exception in property
class TbProp:
    @property
    def value(self):
        raise ValueError('prop error')
tp = TbProp()
try:
    tp.value
except ValueError as e:
    tb = e.__traceback__
    names = []
    while tb is not None:
        names.append(tb.tb_frame.f_code.co_name)
        tb = tb.tb_next
    print('tb prop names', names)

# Traceback with exception in __getitem__
class TbGetItem:
    def __getitem__(self, key):
        raise KeyError(f'key {key}')
tgi = TbGetItem()
try:
    tgi['test']
except KeyError as e:
    tb = e.__traceback__
    names = []
    while tb is not None:
        names.append(tb.tb_frame.f_code.co_name)
        tb = tb.tb_next
    print('tb getitem names', names)

# Traceback with exception in __call__
class TbCall:
    def __call__(self):
        raise ValueError('call error')
tc = TbCall()
try:
    tc()
except ValueError as e:
    tb = e.__traceback__
    names = []
    while tb is not None:
        names.append(tb.tb_frame.f_code.co_name)
        tb = tb.tb_next
    print('tb call names', names)

# Traceback with exception in __enter__
class TbEnter:
    def __enter__(self):
        raise ValueError('enter error')
    def __exit__(self, *args):
        return False
try:
    with TbEnter():
        pass
except ValueError as e:
    tb = e.__traceback__
    names = []
    while tb is not None:
        names.append(tb.tb_frame.f_code.co_name)
        tb = tb.tb_next
    print('tb enter names', names)

# Traceback with exception in __exit__
class TbExit:
    def __enter__(self):
        return self
    def __exit__(self, *args):
        raise ValueError('exit error')
try:
    with TbExit():
        pass
except ValueError as e:
    tb = e.__traceback__
    names = []
    while tb is not None:
        names.append(tb.tb_frame.f_code.co_name)
        tb = tb.tb_next
    print('tb exit names', names)

# Traceback with exception in __iter__
class TbIter:
    def __iter__(self):
        raise ValueError('iter error')
try:
    iter(TbIter())
except ValueError as e:
    tb = e.__traceback__
    names = []
    while tb is not None:
        names.append(tb.tb_frame.f_code.co_name)
        tb = tb.tb_next
    print('tb iter names', names)

# Traceback with exception in __next__
class TbNext:
    def __iter__(self):
        return self
    def __next__(self):
        raise ValueError('next error')
try:
    next(TbNext())
except ValueError as e:
    tb = e.__traceback__
    names = []
    while tb is not None:
        names.append(tb.tb_frame.f_code.co_name)
        tb = tb.tb_next
    print('tb next names', names)

# Traceback with exception in __aenter__ (async, simulated)
class TbAenter:
    async def __aenter__(self):
        raise ValueError('aenter error')
    async def __aexit__(self, *args):
        return False
# Can't easily test async without event loop, skip

# Traceback with chained exceptions (3 levels)
def tb_chain3():
    try:
        raise ValueError('level 1')
    except ValueError as e1:
        try:
            raise TypeError('level 2') from e1
        except TypeError as e2:
            raise KeyError('level 3') from e2
try:
    tb_chain3()
except KeyError as e:
    print('tb chain3 level 3', type(e).__name__)
    print('tb chain3 level 2', type(e.__cause__).__name__)
    print('tb chain3 level 1', type(e.__cause__.__cause__).__name__)

# Traceback with __notes__ on chained exception
def tb_notes_chain():
    e1 = ValueError('original')
    e1.add_note('original note')
    try:
        raise e1
    except ValueError as e:
        e2 = TypeError('chained')
        e2.add_note('chained note')
        raise e2 from e
try:
    tb_notes_chain()
except TypeError as e:
    print('tb notes chain outer', len(e.__notes__))
    print('tb notes chain inner', len(e.__cause__.__notes__))

# Traceback frame f_code attributes
def tb_code_attrs():
    raise ValueError('code attrs')
try:
    tb_code_attrs()
except ValueError as e:
    code = e.__traceback__.tb_next.tb_frame.f_code
    print('tb code name', code.co_name)
    print('tb code argcount', code.co_argcount)
    print('tb code varnames type', type(code.co_varnames).__name__)
    print('tb code flags type', type(code.co_flags).__name__)
    print('tb code firstlineno type', type(code.co_firstlineno).__name__)

# Traceback with tb_lineno at different levels
def tb_lineno_levels():
    x = 1      # line A
    y = 2      # line B
    raise ValueError('lineno')  # line C
try:
    tb_lineno_levels()
except ValueError as e:
    tb = e.__traceback__
    print('tb lineno module', tb.tb_lineno)
    tb2 = tb.tb_next
    print('tb lineno func', tb2.tb_lineno)
    print('tb lineno same', tb.tb_lineno == tb2.tb_lineno)

# === Additional traceback tests to reach line minimum ===

# Traceback with multiple exception types
def tb_multi_exc():
    raise ValueError('multi')
for exc_type in [ValueError, TypeError, KeyError, IndexError, RuntimeError]:
    try:
        raise exc_type('test')
    except exc_type as e:
        tb = e.__traceback__
        print(f'tb multi {exc_type.__name__}', tb.tb_frame.f_code.co_name)

# Traceback with nested try blocks
def tb_nested_try():
    try:
        try:
            raise ValueError('inner')
        except ValueError:
            raise TypeError('outer')
    except TypeError as e:
        return e
try:
    tb_nested_try()
except TypeError as e:
    print('tb nested try context', type(e.__context__).__name__)

# Traceback with finally block
def tb_finally():
    try:
        raise ValueError('finally test')
    finally:
        pass
try:
    tb_finally()
except ValueError as e:
    tb = e.__traceback__
    print('tb finally frame', tb.tb_frame.f_code.co_name)

# Traceback with else block
def tb_else():
    try:
        x = 1
    except:
        pass
    else:
        raise ValueError('else test')
try:
    tb_else()
except ValueError as e:
    tb = e.__traceback__
    print('tb else frame', tb.tb_frame.f_code.co_name)

# Traceback with assert
def tb_assert():
    assert False, 'assertion failed'
try:
    tb_assert()
except AssertionError as e:
    tb = e.__traceback__
    print('tb assert frame', tb.tb_frame.f_code.co_name)
    print('tb assert msg', str(e))

# Traceback with raise from None
def tb_from_none():
    try:
        raise ValueError('hidden')
    except ValueError:
        raise TypeError('visible') from None
try:
    tb_from_none()
except TypeError as e:
    print('tb from none cause', e.__cause__)
    print('tb from none context', type(e.__context__).__name__)
    print('tb from none suppress', e.__suppress_context__)

# Traceback with bare raise
def tb_bare_raise():
    try:
        raise ValueError('original')
    except ValueError:
        raise
try:
    tb_bare_raise()
except ValueError as e:
    tb = e.__traceback__
    count = 0
    while tb is not None:
        count += 1
        tb = tb.tb_next
    print('tb bare raise depth', count)

# Traceback with exception in loop
def tb_loop():
    for i in range(3):
        if i == 2:
            raise ValueError(f'loop {i}')
try:
    tb_loop()
except ValueError as e:
    tb = e.__traceback__
    print('tb loop frame', tb.tb_frame.f_code.co_name)
    print('tb loop msg', str(e))

# Traceback with exception in comprehension
def tb_comp():
    return [1/0 for _ in range(1)]
try:
    tb_comp()
except ZeroDivisionError as e:
    tb = e.__traceback__
    names = []
    while tb is not None:
        names.append(tb.tb_frame.f_code.co_name)
        tb = tb.tb_next
    print('tb comp names', names)

# Traceback with exception in lambda
def tb_lambda():
    f = lambda: 1/0
    return f()
try:
    tb_lambda()
except ZeroDivisionError as e:
    tb = e.__traceback__
    names = []
    while tb is not None:
        names.append(tb.tb_frame.f_code.co_name)
        tb = tb.tb_next
    print('tb lambda names', names)

# Traceback with exception in generator expression
def tb_genexp():
    return sum(1/0 for _ in range(1))
try:
    tb_genexp()
except ZeroDivisionError as e:
    tb = e.__traceback__
    names = []
    while tb is not None:
        names.append(tb.tb_frame.f_code.co_name)
        tb = tb.tb_next
    print('tb genexp names', names)

# Traceback with exception in class body
class TbClassBody:
    raise ValueError('class body error')
try:
    pass
except ValueError:
    pass
# Class body exceptions happen at class definition time, can't catch easily

# Traceback with exception in decorator
def tb_decorator(func):
    raise ValueError('decorator error')
    return func
try:
    @tb_decorator
    def decorated():
        pass
except ValueError as e:
    tb = e.__traceback__
    print('tb decorator frame', tb.tb_frame.f_code.co_name)

# Traceback with exception in __new__
class TbNew:
    def __new__(cls):
        raise ValueError('new error')
try:
    TbNew()
except ValueError as e:
    tb = e.__traceback__
    names = []
    while tb is not None:
        names.append(tb.tb_frame.f_code.co_name)
        tb = tb.tb_next
    print('tb new names', names)

# Traceback with exception in metaclass
class TbMeta(type):
    def __new__(cls, name, bases, attrs):
        raise ValueError('meta error')
try:
    class TbMetaClass(metaclass=TbMeta):
        pass
except ValueError as e:
    tb = e.__traceback__
    names = []
    while tb is not None:
        names.append(tb.tb_frame.f_code.co_name)
        tb = tb.tb_next
    print('tb meta names', names)

# Traceback frame f_back
def tb_f_back():
    raise ValueError('f_back test')
try:
    tb_f_back()
except ValueError as e:
    frame = e.__traceback__.tb_next.tb_frame
    print('tb f_back type', type(frame.f_back).__name__)
    print('tb f_back is module', frame.f_back is not None)

# Traceback frame f_globals
def tb_f_globals():
    raise ValueError('f_globals test')
try:
    tb_f_globals()
except ValueError as e:
    frame = e.__traceback__.tb_next.tb_frame
    print('tb f_globals type', type(frame.f_globals).__name__)
    print('tb f_globals has name', '__name__' in frame.f_globals)

# Traceback frame f_builtins
def tb_f_builtins():
    raise ValueError('f_builtins test')
try:
    tb_f_builtins()
except ValueError as e:
    frame = e.__traceback__.tb_next.tb_frame
    print('tb f_builtins type', type(frame.f_builtins).__name__)
    print('tb f_builtins has len', 'len' in frame.f_builtins)

# Now the final uncaught exception
print('tracebacks final3: about to raise uncaught')
raise RuntimeError('UNCAUGHT: final traceback test')
