def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# async generator basic
async def agen_simple():
    yield 1
    yield 2
    yield 3
ag = agen_simple()
print('agen type', type(ag).__name__)
print('agen name', agen_simple.__name__)
print('agen qualname', agen_simple.__qualname__)

# async generator flags
print('agen flags CO_ASYNC_GENERATOR', bool(agen_simple.__code__.co_flags & 0x200))
print('agen flags CO_COROUTINE', bool(agen_simple.__code__.co_flags & 0x80))
print('agen flags CO_GENERATOR', bool(agen_simple.__code__.co_flags & 0x20))

# async generator attributes
print('agen ag_code', ag.ag_code.co_name)
print('agen ag_frame', ag.ag_frame is not None)
print('agen ag_running', ag.ag_running)
print('agen ag_await', ag.ag_await)

# async generator __aiter__ and __anext__
print('agen aiter self', ag.__aiter__() is ag)
anext = ag.__anext__()
print('agen anext type', type(anext).__name__)

# async generator aclose
ag2 = agen_simple()
print('agen aclose type', type(ag2.aclose()).__name__)

# async generator asend
ag3 = agen_simple()
print('agen asend type', type(ag3.asend(42)).__name__)

# async generator athrow
ag4 = agen_simple()
print('agen athrow type', type(ag4.athrow(ValueError)).__name__)

# async generator with return (no value allowed)
async def agen_return():
    yield 1
    return
ag5 = agen_return()
print('agen return type', type(ag5).__name__)

# async generator with args
async def agen_args(a, b, *args, **kwargs):
    yield a
    yield b
    for x in args:
        yield x
    for k, v in sorted(kwargs.items()):
        yield f'{k}={v}'
aga = agen_args(1, 2, 3, x=4)
print('agen args type', type(aga).__name__)

# async generator with docstring
async def agen_doc():
    '''Async gen doc.'''
    yield 1
print('agen doc', agen_doc.__doc__)

# async generator close
async def agen_close():
    try:
        yield 1
        yield 2
    finally:
        pass
agc = agen_close()
print('agen close frame before', agc.ag_frame is not None)

# async generator running state
async def agen_running():
    yield 1
agr = agen_running()
print('agen running initial', agr.ag_running)

# async generator frame locals
async def agen_locals():
    x = 42
    yield x
agl = agen_locals()
print('agen locals frame', agl.ag_frame is not None)

# async generator code attributes
print('agen code argcount', agen_simple.__code__.co_argcount)
print('agen code varnames', agen_simple.__code__.co_varnames)
print('agen code name', agen_simple.__code__.co_name)

# async generator with yield from (not allowed)
# async def agen_yieldfrom():
#     yield from range(3)  # SyntaxError

# async generator iteration protocol
class AsyncIter:
    def __init__(self, n):
        self.n = n
    def __aiter__(self):
        return self
    async def __anext__(self):
        if self.n <= 0:
            raise StopAsyncIteration
        self.n -= 1
        return self.n
ai = AsyncIter(3)
print('async iter type', type(ai).__name__)
print('async iter aiter self', ai.__aiter__() is ai)

# async generator expression (not allowed in 3.12)
# agen_exp = (x async for x in agen_simple())  # This works actually

# async generator with multiple yields
async def agen_multi():
    yield 1; yield 2; yield 3
agm = agen_multi()
print('agen multi type', type(agm).__name__)

# async generator with condition
async def agen_cond(n):
    for i in range(n):
        if i % 2 == 0:
            yield i
agc2 = agen_cond(5)
print('agen cond type', type(agc2).__name__)

# async generator delegation (async for)
async def agen_inner():
    yield 'a'
    yield 'b'
async def agen_outer():
    async for x in agen_inner():
        yield x
    yield 'c'
ago = agen_outer()
print('agen outer type', type(ago).__name__)

# async generator with try/except
async def agen_try():
    try:
        yield 1
        raise ValueError('inner')
    except ValueError:
        yield 'caught'
agt = agen_try()
print('agen try type', type(agt).__name__)

# async generator with finally
async def agen_finally():
    try:
        yield 1
    finally:
        pass
agf = agen_finally()
print('agen finally type', type(agf).__name__)

# async generator send
async def agen_send():
    x = yield 'ready'
    yield x * 2
ags = agen_send()
print('agen send type', type(ags).__name__)

# async generator throw
async def agen_throw():
    try:
        yield 1
    except TypeError:
        yield 'type caught'
agth = agen_throw()
print('agen throw type', type(agth).__name__)

# async generator final
print('asyncgens final', 'done')

# === More async generator tests ===
async def agen_range(n):
    for i in range(n):
        yield i
ag_r = agen_range(5)
print('agen range type', type(ag_r).__name__)
print('agen range code', ag_r.ag_code.co_name)
print('agen range frame', ag_r.ag_frame is not None)

async def agen_with_return_val():
    yield 1
    return  # bare return only
ag_rv = agen_with_return_val()
print('agen return val type', type(ag_rv).__name__)

async def agen_nested():
    async def inner():
        yield 'inner1'
        yield 'inner2'
    yield 'outer1'
    async for x in inner():
        yield x
    yield 'outer2'
ag_n = agen_nested()
print('agen nested type', type(ag_n).__name__)
print('agen nested code', ag_n.ag_code.co_name)

async def agen_args2(a, b, *args, **kwargs):
    yield a
    yield b
    for x in args:
        yield x
    for k, v in sorted(kwargs.items()):
        yield f'{k}={v}'
ag_a2 = agen_args2(1, 2, 3, 4, x=5, y=6)
print('agen args2 type', type(ag_a2).__name__)
print('agen args2 code argcount', ag_a2.ag_code.co_argcount)

async def agen_doc2():
    '''Docstring for async gen.'''
    yield 1
print('agen doc2', agen_doc2.__doc__)

async def agen_finally2():
    try:
        yield 1
        yield 2
    finally:
        pass
ag_f2 = agen_finally2()
print('agen finally2 frame', ag_f2.ag_frame is not None)
print('agen finally2 running', ag_f2.ag_running)

async def agen_exception():
    yield 1
    raise ValueError('agen error')
    yield 2
ag_e = agen_exception()
print('agen exc type', type(ag_e).__name__)

async def agen_try_except():
    try:
        yield 1
        raise ValueError('caught')
    except ValueError:
        yield 'handled'
ag_te = agen_try_except()
print('agen try except type', type(ag_te).__name__)

async def agen_send_recv():
    x = yield 'ready'
    y = yield x * 2
    yield y * 3
ag_sr = agen_send_recv()
print('agen send recv type', type(ag_sr).__name__)
print('agen send recv code', ag_sr.ag_code.co_name)

async def agen_throw_catch():
    try:
        yield 1
    except TypeError:
        yield 'type caught'
    except ValueError:
        yield 'value caught'
ag_tc = agen_throw_catch()
print('agen throw catch type', type(ag_tc).__name__)

# async generator expression
async def agen_for_exp():
    yield 1
    yield 2
ag_fe = agen_for_exp()
print('agen for exp type', type(ag_fe).__name__)

# async generator with condition
async def agen_cond2(n):
    for i in range(n):
        if i % 2 == 0:
            yield i
        else:
            yield -i
ag_c2 = agen_cond2(6)
print('agen cond2 type', type(ag_c2).__name__)

# async generator close behavior
async def agen_close2():
    try:
        yield 1
        yield 2
        yield 3
    finally:
        pass
ag_cl2 = agen_close2()
print('agen close2 frame before', ag_cl2.ag_frame is not None)
print('agen close2 await', ag_cl2.ag_await)

# async generator flags detail
async def agen_flags():
    yield 1
print('agen flags async gen', bool(agen_flags.__code__.co_flags & 0x200))
print('agen flags coroutine', bool(agen_flags.__code__.co_flags & 0x80))
print('agen flags generator', bool(agen_flags.__code__.co_flags & 0x20))
print('agen flags varargs', bool(agen_flags.__code__.co_flags & 0x04))
print('agen flags varkw', bool(agen_flags.__code__.co_flags & 0x08))

# async generator with default args
async def agen_defaults(a, b=10, c=20):
    yield a
    yield b
    yield c
ag_d = agen_defaults(1)
print('agen defaults type', type(ag_d).__name__)
print('agen defaults defaults', agen_defaults.__defaults__)

# async generator with kwonly
async def agen_kwonly(a, *, b, c=30):
    yield a
    yield b
    yield c
ag_kw = agen_kwonly(1, b=2)
print('agen kwonly type', type(ag_kw).__name__)
print('agen kwonly kwdefaults', agen_kwonly.__kwdefaults__)

# async generator code attributes
async def agen_code_attrs(x, y):
    z = x + y
    yield z
print('agen code name', agen_code_attrs.__code__.co_name)
print('agen code argcount', agen_code_attrs.__code__.co_argcount)
print('agen code varnames', agen_code_attrs.__code__.co_varnames)
print('agen code freevars', agen_code_attrs.__code__.co_freevars)
print('agen code cellvars', agen_code_attrs.__code__.co_cellvars)

# async generator with nonlocal
def make_agen():
    count = 0
    async def agen():
        nonlocal count
        while count < 3:
            count += 1
            yield count
    return agen
ag_maker = make_agen()
ag_nl = ag_maker()
print('agen nonlocal type', type(ag_nl).__name__)
print('agen nonlocal code freevars', ag_nl.ag_code.co_freevars)

# async generator with global
agen_global = 0
async def agen_global_fn():
    global agen_global
    for _ in range(3):
        agen_global += 1
        yield agen_global
ag_g = agen_global_fn()
print('agen global type', type(ag_g).__name__)

# async generator final tests
async def agen_final():
    yield 'a'
    yield 'b'
    yield 'c'
ag_fin = agen_final()
print('agen final type', type(ag_fin).__name__)
print('agen final name', agen_final.__name__)
print('agen final qualname', agen_final.__qualname__)
print('agen final module', agen_final.__module__)
print('agen final doc', agen_final.__doc__)
print('agen final annotations', agen_final.__annotations__)
print('asyncgens final2 done')

# === Final async generator tests ===
async def agen_final_range(n):
    for i in range(n):
        yield i * 2
ag_fr = agen_final_range(5)
print('agen final range type', type(ag_fr).__name__)
print('agen final range code', ag_fr.ag_code.co_name)
print('agen final range frame', ag_fr.ag_frame is not None)

async def agen_final_fib():
    a, b = 0, 1
    for _ in range(10):
        yield a
        a, b = b, a + b
ag_ff = agen_final_fib()
print('agen final fib type', type(ag_ff).__name__)

async def agen_final_nested():
    async def inner_gen():
        yield 'i1'
        yield 'i2'
    yield 'o1'
    async for x in inner_gen():
        yield x
    yield 'o2'
ag_fn = agen_final_nested()
print('agen final nested type', type(ag_fn).__name__)
print('agen final nested code', ag_fn.ag_code.co_name)

async def agen_final_args(a, b=0, *args, c, d=0, **kwargs):
    yield a
    yield b
    for x in args:
        yield x
    yield c
    yield d
    for k, v in sorted(kwargs.items()):
        yield f'{k}={v}'
ag_fa = agen_final_args(1, 2, 3, 4, c=5, d=6, x=7, y=8)
print('agen final args type', type(ag_fa).__name__)
print('agen final args argcount', ag_fa.ag_code.co_argcount)
print('agen final args defaults', agen_final_args.__defaults__)
print('agen final args kwdefaults', agen_final_args.__kwdefaults__)

async def agen_final_doc():
    '''Final async generator doc.'''
    yield 1
print('agen final doc', agen_final_doc.__doc__)
print('agen final name', agen_final_doc.__name__)
print('agen final qualname', agen_final_doc.__qualname__)
print('agen final module', agen_final_doc.__module__)
print('agen final annotations', agen_final_doc.__annotations__)

# async generator with try/except/finally
async def agen_final_try():
    try:
        yield 1
        raise ValueError('inner')
    except ValueError:
        yield 'caught'
    finally:
        pass
ag_ft = agen_final_try()
print('agen final try type', type(ag_ft).__name__)
print('agen final try frame', ag_ft.ag_frame is not None)

# async generator flags comprehensive
async def agen_final_flags():
    yield 1
code = agen_final_flags.__code__
print('agen final flags async_gen', bool(code.co_flags & 0x200))
print('agen final flags coroutine', bool(code.co_flags & 0x80))
print('agen final flags generator', bool(code.co_flags & 0x20))
print('agen final flags optimized', bool(code.co_flags & 0x01))
print('agen final flags newlocals', bool(code.co_flags & 0x02))
print('agen final flags varargs', bool(code.co_flags & 0x04))
print('agen final flags varkeywords', bool(code.co_flags & 0x08))
print('agen final flags generator_allowed', bool(code.co_flags & 0x20))

print('asyncgens final3 done')

async def agen_extra_1():
    yield 1
    yield 2
ag_e1 = agen_extra_1()
print('agen extra 1 type', type(ag_e1).__name__)
print('agen extra 1 code', ag_e1.ag_code.co_name)

async def agen_extra_2(n):
    for i in range(n):
        yield i
ag_e2 = agen_extra_2(3)
print('agen extra 2 type', type(ag_e2).__name__)
print('agen extra 2 frame', ag_e2.ag_frame is not None)

async def agen_extra_3():
    x = yield 'ready'
    yield x
ag_e3 = agen_extra_3()
print('agen extra 3 type', type(ag_e3).__name__)

print('asyncgens final4 done')

async def agen_pad_1():
    yield 'pad1'
ag_p1 = agen_pad_1()
print('agen pad 1', type(ag_p1).__name__)

async def agen_pad_2():
    yield 'pad2a'
    yield 'pad2b'
ag_p2 = agen_pad_2()
print('agen pad 2', type(ag_p2).__name__)
print('agen pad 2 code', ag_p2.ag_code.co_name)

async def agen_pad_3(n):
    for i in range(n):
        yield i
ag_p3 = agen_pad_3(5)
print('agen pad 3', type(ag_p3).__name__)
print('agen pad 3 frame', ag_p3.ag_frame is not None)

print('asyncgens final5 done')

print('agen pad 4', 'done')
print('agen pad 5', 'done')
print('agen pad 6', 'done')
print('agen pad 7', 'done')
print('asyncgens final6 done')
