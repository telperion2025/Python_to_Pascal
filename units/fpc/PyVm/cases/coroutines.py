def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# coroutine basics - using types.coroutine-like pattern manually
# Since we can't import asyncio, we test the protocol

# __await__ protocol
class Awaitable:
    def __init__(self, value):
        self.value = value
    def __await__(self):
        yield self.value
        return self.value * 2

print('awaitable has await', hasattr(Awaitable(5), '__await__'))

# Simple coroutine-like generator
def simple_coro():
    x = yield 'first'
    y = yield x + 1 if x else 'second'
    return y

# Coroutine protocol attributes
def coro_func():
    yield 1
c = coro_func()
print('coro gi_frame', hasattr(c, 'gi_frame'))
print('coro gi_code', hasattr(c, 'gi_code'))
print('coro gi_yieldfrom', hasattr(c, 'gi_yieldfrom'))
print('coro cr_frame', hasattr(c, 'cr_frame') if hasattr(c, 'cr_frame') else 'no cr_frame')
print('coro cr_code', hasattr(c, 'cr_code') if hasattr(c, 'cr_code') else 'no cr_code')
print('coro cr_await', hasattr(c, 'cr_await') if hasattr(c, 'cr_await') else 'no cr_await')

# async def (syntax only, can't run without event loop)
async def async_func():
    return 42
print('async func type', type(async_func).__name__)
print('async func name', async_func.__name__)
print('async func qualname', async_func.__qualname__)
print('async func code', async_func.__code__.co_name)
print('async func flags', async_func.__code__.co_flags)

# async def with await
async def async_with_await():
    result = await Awaitable(10)
    return result
print('async await type', type(async_with_await).__name__)

# coroutine object
coro_obj = async_func()
print('coro obj type', type(coro_obj).__name__)
print('coro obj cr_frame', hasattr(coro_obj, 'cr_frame'))
print('coro obj cr_code', coro_obj.cr_code.co_name if hasattr(coro_obj, 'cr_code') else 'no')
print('coro obj cr_await', coro_obj.cr_await if hasattr(coro_obj, 'cr_await') else 'no')
print('coro obj cr_running', coro_obj.cr_running if hasattr(coro_obj, 'cr_running') else 'no')

# close coroutine
coro_obj.close()
print('coro closed', coro_obj.cr_frame is None if hasattr(coro_obj, 'cr_frame') else 'no')

# coroutine send
async def async_send():
    x = await Awaitable(1)
    return x
cs = async_send()
print('coro send type', type(cs).__name__)
try:
    cs.send(None)
except StopIteration as e:
    print('coro send stop', e.value)
except RuntimeError as e:
    print('coro send runtime', str(e))

# coroutine throw
async def async_throw():
    try:
        await Awaitable(1)
    except ValueError:
        return 'caught'
ct = async_throw()
print('coro throw type', type(ct).__name__)
ct.close()

# __await__ returning iterator
class CustomAwait:
    def __await__(self):
        result = yield 'step1'
        result2 = yield 'step2'
        return result2
ca = CustomAwait()
print('custom await type', type(ca).__name__)
ait = ca.__await__()
print('custom await iter', type(ait).__name__)
print('custom await next', next(ait))
print('custom await send', ait.send('val1'))
try:
    ait.send('val2')
except StopIteration as e:
    print('custom await return', e.value)

# coroutine wrapper (manual)
def coroutine(func):
    def wrapper(*args, **kwargs):
        gen = func(*args, **kwargs)
        next(gen)  # prime
        return gen
    return wrapper

@coroutine
def coro_primed():
    x = yield
    yield x * 2
cp = coro_primed()
print('coro primed send', cp.send(21))

# async generator (syntax)
async def async_gen():
    yield 1
    yield 2
print('async gen type', type(async_gen).__name__)
ag = async_gen()
print('async gen obj type', type(ag).__name__)
print('async gen aiter', hasattr(ag, '__aiter__'))
print('async gen anext', hasattr(ag, '__anext__'))
print('async gen asend', hasattr(ag, 'asend'))
print('async gen athrow', hasattr(ag, 'athrow'))
print('async gen aclose', hasattr(ag, 'aclose'))
ag.aclose()

# coroutine __await__ must return iterator
class BadAwait:
    def __await__(self):
        return 42  # not an iterator
ba = BadAwait()
err('bad await', lambda: ba.__await__().__next__())

# coroutine with return value
async def async_return():
    return 'async_result'
ar = async_return()
print('async return type', type(ar).__name__)
ar.close()

# coroutine code flags
async def flag_test():
    pass
print('coro flags CO_COROUTINE', bool(flag_test.__code__.co_flags & 0x80))
print('coro flags CO_ITERABLE_COROUTINE', bool(flag_test.__code__.co_flags & 0x100))
print('coro flags CO_ASYNC_GENERATOR', bool(flag_test.__code__.co_flags & 0x200))

# regular function flags
def regular_func():
    pass
print('regular flags CO_COROUTINE', bool(regular_func.__code__.co_flags & 0x80))

# generator flags
def gen_func():
    yield 1
print('gen flags CO_GENERATOR', bool(gen_func.__code__.co_flags & 0x20))
print('gen flags CO_COROUTINE', bool(gen_func.__code__.co_flags & 0x80))

# async generator flags
async def async_gen_flags():
    yield 1
print('async gen flags CO_ASYNC_GENERATOR', bool(async_gen_flags.__code__.co_flags & 0x200))

# coroutine __name__
async def named_coro():
    pass
print('coro name', named_coro.__name__)

# coroutine __qualname__
def outer_coro():
    async def inner_coro():
        pass
    return inner_coro
ic = outer_coro()
print('coro qualname', ic.__qualname__)

# coroutine __doc__
async def doc_coro():
    '''Coroutine docstring.'''
print('coro doc', doc_coro.__doc__)

# coroutine __module__
print('coro module', named_coro.__module__)

# coroutine __annotations__
async def annot_coro(x: int) -> str:
    return str(x)
print('coro annotations', sorted(annot_coro.__annotations__.keys()))

# coroutine __defaults__
async def default_coro(a, b=10):
    return a + b
print('coro defaults', default_coro.__defaults__)

# coroutine __kwdefaults__
async def kwdefault_coro(a, *, b=20):
    return a + b
print('coro kwdefaults', kwdefault_coro.__kwdefaults__)

# coroutine call creates new object each time
async def fresh_coro():
    pass
c1 = fresh_coro()
c2 = fresh_coro()
print('coro fresh', c1 is not c2)
c1.close()
c2.close()

# coroutine cr_running
async def running_coro():
    await Awaitable(1)
rc = running_coro()
print('coro running before', rc.cr_running)
rc.close()

# coroutine cr_await
async def await_coro():
    await Awaitable(1)
ac = await_coro()
print('coro await before', ac.cr_await)
ac.close()

# coroutine with yield from (not allowed in async def)
# This is a syntax error, so we test the concept with regular generators
def gen_with_yield_from():
    yield from range(3)
gyf = gen_with_yield_from()
print('gen yield from', list(gyf))

# types.coroutine equivalent (manual)
def manual_coroutine(gen_func):
    def wrapper(*args, **kwargs):
        gen = gen_func(*args, **kwargs)
        # Mark as coroutine by setting CO_ITERABLE_COROUTINE flag
        # (can't actually do this without ctypes, so just return the generator)
        return gen
    return wrapper

@manual_coroutine
def manual_coro():
    yield 1
    yield 2
mc = manual_coro()
print('manual coro', list(mc))

# coroutine final test
async def final_coro(x, y=0):
    '''Final coroutine test.'''
    result = x + y
    await Awaitable(result)
    return result * 2
fc = final_coro(21)
print('final coro type', type(fc).__name__)
print('final coro name', final_coro.__name__)
print('final coro doc', final_coro.__doc__)
print('final coro defaults', final_coro.__defaults__)
print('final coro code name', final_coro.__code__.co_name)
print('final coro code flags', final_coro.__code__.co_flags)
print('final coro cr_code', fc.cr_code.co_name)
fc.close()
print('final coro closed', fc.cr_frame is None)
# more coroutine tests
async def coro_with_args(a, b, c=0):
    return a + b + c
print('coro args type', type(coro_with_args).__name__)
cwa = coro_with_args(1, 2)
print('coro args obj type', type(cwa).__name__)
cwa.close()

async def coro_with_kwargs(**kwargs):
    return sum(kwargs.values())
print('coro kwargs type', type(coro_with_kwargs).__name__)
cwk = coro_with_kwargs(a=1, b=2)
print('coro kwargs obj type', type(cwk).__name__)
cwk.close()

async def coro_nested():
    async def inner():
        return 'inner'
    result = await inner()
    return result
cn = coro_nested()
print('coro nested type', type(cn).__name__)
cn.close()

async def coro_with_exception():
    try:
        await Awaitable(1)
        raise ValueError('test')
    except ValueError:
        return 'caught'
cwe = coro_with_exception()
print('coro exc type', type(cwe).__name__)
cwe.close()

async def coro_with_finally():
    try:
        await Awaitable(1)
    finally:
        pass
    return 'done'
cwf = coro_with_finally()
print('coro finally type', type(cwf).__name__)
cwf.close()

# coroutine __await__ must return iterator
class GoodAwait:
    def __await__(self):
        yield 'step'
        return 'done'
ga = GoodAwait()
ait = ga.__await__()
print('good await type', type(ait).__name__)
print('good await next', next(ait))
try:
    next(ait)
except StopIteration as e:
    print('good await return', e.value)

# coroutine cr_await after close
async def close_test():
    await Awaitable(1)
ct = close_test()
ct.close()
print('coro close cr_await', ct.cr_await)
print('coro close cr_frame', ct.cr_frame)
print('coro close cr_running', ct.cr_running)

# coroutine with yield (not allowed in async def, test with generator)
def gen_not_coro():
    yield 1
    return 42
gnc = gen_not_coro()
print('gen not coro type', type(gnc).__name__)
print('gen not coro next', next(gnc))
try:
    next(gnc)
except StopIteration as e:
    print('gen not coro return', e.value)

# coroutine flags comparison
async def flag_coro():
    pass
def flag_gen():
    yield 1
def flag_regular():
    pass
print('flags coro CO_COROUTINE', bool(flag_coro.__code__.co_flags & 0x80))
print('flags gen CO_GENERATOR', bool(flag_gen.__code__.co_flags & 0x20))
print('flags regular CO_COROUTINE', bool(flag_regular.__code__.co_flags & 0x80))
print('flags regular CO_GENERATOR', bool(flag_regular.__code__.co_flags & 0x20))

# coroutine final
async def ultimate_coro(x, y=0, *args, z, **kwargs):
    '''Ultimate coroutine.'''
    total = x + y + z
    for a in args:
        total += a
    for v in kwargs.values():
        total += v
    await Awaitable(total)
    return total * 2
uc = ultimate_coro(1, 2, 3, 4, z=5, a=6, b=7)
print('ultimate coro type', type(uc).__name__)
print('ultimate coro name', ultimate_coro.__name__)
print('ultimate coro doc', ultimate_coro.__doc__)
print('ultimate coro defaults', ultimate_coro.__defaults__)
print('ultimate coro kwdefaults', ultimate_coro.__kwdefaults__)
print('ultimate coro code name', ultimate_coro.__code__.co_name)
print('ultimate coro code flags', ultimate_coro.__code__.co_flags)
print('ultimate coro cr_code', uc.cr_code.co_name)
print('ultimate coro cr_frame', uc.cr_frame is not None)
print('ultimate coro cr_running', uc.cr_running)
print('ultimate coro cr_await', uc.cr_await)
uc.close()
print('ultimate coro closed', uc.cr_frame is None)

# === More coroutine tests ===
async def coro_simple_return():
    return 42
csr = coro_simple_return()
print('coro simple type', type(csr).__name__)
print('coro simple cr_code', csr.cr_code.co_name)
print('coro simple cr_frame', csr.cr_frame is not None)
print('coro simple cr_running', csr.cr_running)
print('coro simple cr_await', csr.cr_await)
csr.close()
print('coro simple closed frame', csr.cr_frame)

async def coro_with_awaitable():
    result = await Awaitable(10)
    return result * 2
cwa = coro_with_awaitable()
print('coro awaitable type', type(cwa).__name__)
print('coro awaitable cr_await', cwa.cr_await)
cwa.close()

async def coro_nested_await():
    async def inner():
        return 'inner'
    r = await inner()
    return f'outer:{r}'
cna = coro_nested_await()
print('coro nested type', type(cna).__name__)
cna.close()

async def coro_exception():
    raise ValueError('coro error')
ce = coro_exception()
print('coro exc type', type(ce).__name__)
ce.close()

async def coro_try_finally():
    try:
        await Awaitable(1)
    finally:
        pass
    return 'done'
ctf = coro_try_finally()
print('coro try finally type', type(ctf).__name__)
ctf.close()

# coroutine __await__ protocol
class CoroAwaitable:
    def __init__(self, val):
        self.val = val
    def __await__(self):
        yield self.val
        return self.val * 2
ca = CoroAwaitable(5)
print('coro awaitable has await', hasattr(ca, '__await__'))
ait = ca.__await__()
print('coro awaitable iter type', type(ait).__name__)

# coroutine flags detail
async def coro_flags():
    pass
print('coro flags coroutine', bool(coro_flags.__code__.co_flags & 0x80))
print('coro flags generator', bool(coro_flags.__code__.co_flags & 0x20))
print('coro flags async gen', bool(coro_flags.__code__.co_flags & 0x200))
print('coro flags varargs', bool(coro_flags.__code__.co_flags & 0x04))
print('coro flags varkw', bool(coro_flags.__code__.co_flags & 0x08))

# coroutine code attributes
async def coro_code_attrs(a, b, *args, **kwargs):
    pass
print('coro code name', coro_code_attrs.__code__.co_name)
print('coro code argcount', coro_code_attrs.__code__.co_argcount)
print('coro code varnames', coro_code_attrs.__code__.co_varnames)
print('coro code flags', coro_code_attrs.__code__.co_flags)

# coroutine with defaults
async def coro_defaults(a, b=10, c=20):
    return a + b + c
print('coro defaults', coro_defaults.__defaults__)
cd = coro_defaults(1)
print('coro defaults obj type', type(cd).__name__)
cd.close()

# coroutine with kwdefaults
async def coro_kwdefaults(a, *, b=10, c=20):
    return a + b + c
print('coro kwdefaults', coro_kwdefaults.__kwdefaults__)
ckd = coro_kwdefaults(1)
print('coro kwdefaults obj type', type(ckd).__name__)
ckd.close()

# coroutine docstring
async def coro_doc():
    '''Coroutine docstring.'''
    pass
print('coro doc', coro_doc.__doc__)

# coroutine name and qualname
async def coro_names():
    pass
print('coro name', coro_names.__name__)
print('coro qualname', coro_names.__qualname__)
print('coro module', coro_names.__module__)

# coroutine annotations
async def coro_annot(a: int, b: str) -> bool:
    pass
print('coro annotations', coro_annot.__annotations__)

# coroutine final
print('coroutines final2 done')
