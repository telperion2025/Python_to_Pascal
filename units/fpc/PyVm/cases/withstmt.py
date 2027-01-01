def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# basic context manager
class Ctx:
    def __enter__(self):
        print('enter')
        return self
    def __exit__(self, exc_type, exc_val, exc_tb):
        print('exit', exc_type, exc_val)
        return False

with Ctx() as c:
    print('in with', c is not None)

# __exit__ returning True suppresses
class Suppress:
    def __enter__(self):
        return self
    def __exit__(self, *args):
        print('suppressing', args[0].__name__)
        return True
with Suppress():
    raise ValueError('suppressed')
print('after suppress')

# __exit__ returning False propagates
class NoSuppress:
    def __enter__(self):
        return self
    def __exit__(self, *args):
        print('not suppressing', args[0].__name__)
        return False
try:
    with NoSuppress():
        raise ValueError('propagated')
except ValueError as e:
    print('caught', e)

# multiple context managers
class CtxA:
    def __enter__(self):
        print('enter A')
        return 'A'
    def __exit__(self, *args):
        print('exit A')
        return False
class CtxB:
    def __enter__(self):
        print('enter B')
        return 'B'
    def __exit__(self, *args):
        print('exit B')
        return False
with CtxA() as a, CtxB() as b:
    print('in both', a, b)

# nested with
with CtxA() as a:
    with CtxB() as b:
        print('nested', a, b)

# context manager with exception in __enter__
class BadEnter:
    def __enter__(self):
        raise ValueError('enter error')
    def __exit__(self, *args):
        print('should not reach exit')
        return False
try:
    with BadEnter():
        pass
except ValueError as e:
    print('enter error caught', e)

# context manager with exception in __exit__
class BadExit:
    def __enter__(self):
        return self
    def __exit__(self, *args):
        raise RuntimeError('exit error')
try:
    with BadExit():
        pass
except RuntimeError as e:
    print('exit error caught', e)

# exception in body and __exit__ also raises
class BothBad:
    def __enter__(self):
        return self
    def __exit__(self, *args):
        raise RuntimeError('exit error during handling')
try:
    with BothBad():
        raise ValueError('body error')
except RuntimeError as e:
    print('both bad', e)
    print('context type', type(e.__context__).__name__)

# __exit__ args when no exception
class NoExc:
    def __enter__(self):
        return self
    def __exit__(self, exc_type, exc_val, exc_tb):
        print('no exc args', exc_type, exc_val, exc_tb)
        return False
with NoExc():
    pass

# __exit__ args with exception
class WithExc:
    def __enter__(self):
        return self
    def __exit__(self, exc_type, exc_val, exc_tb):
        print('exc args type', exc_type.__name__)
        print('exc args val', exc_val)
        print('exc args tb', exc_tb is not None)
        return False
try:
    with WithExc():
        raise KeyError('test')
except KeyError:
    pass

# context manager as generator (contextlib-like, manual)
class GenCtx:
    def __init__(self, gen):
        self.gen = gen
    def __enter__(self):
        return next(self.gen)
    def __exit__(self, *args):
        try:
            next(self.gen)
        except StopIteration:
            return False
        return False

def my_ctx():
    print('gen enter')
    yield 'gen_value'
    print('gen exit')
gc = GenCtx(my_ctx())
with gc as v:
    print('gen with', v)

# with statement and return
def with_return():
    with CtxA() as a:
        return a
print('with return', with_return())

# with statement and break
for i in range(3):
    with CtxA() as a:
        if i == 1:
            break
        print('loop', i)
print('after break')

# with statement and continue
for i in range(3):
    with CtxA() as a:
        if i == 1:
            continue
        print('cont loop', i)
print('after continue')

# reentrant context manager
class Reentrant:
    def __init__(self):
        self.depth = 0
    def __enter__(self):
        self.depth += 1
        print('enter depth', self.depth)
        return self
    def __exit__(self, *args):
        print('exit depth', self.depth)
        self.depth -= 1
        return False
r = Reentrant()
with r:
    with r:
        print('reentrant depth', r.depth)

# context manager storing state
class Counter:
    def __init__(self):
        self.count = 0
    def __enter__(self):
        self.count += 1
        return self.count
    def __exit__(self, *args):
        return False
c = Counter()
with c as v1:
    print('counter 1', v1)
with c as v2:
    print('counter 2', v2)

# with and exception chaining
class ChainCtx:
    def __enter__(self):
        return self
    def __exit__(self, exc_type, exc_val, exc_tb):
        if exc_type is not None:
            raise RuntimeError('wrapper') from exc_val
        return False
try:
    with ChainCtx():
        raise ValueError('inner')
except RuntimeError as e:
    print('chained cause', type(e.__cause__).__name__)

# with and multiple exceptions (ExceptionGroup in 3.11+)
class GroupCtx:
    def __enter__(self):
        return self
    def __exit__(self, *args):
        return False
try:
    with GroupCtx():
        raise ExceptionGroup('eg', [ValueError('v'), TypeError('t')])
except ExceptionGroup as e:
    print('group caught', len(e.exceptions))

# with and __exit__ receiving group
class GroupExit:
    def __enter__(self):
        return self
    def __exit__(self, exc_type, exc_val, exc_tb):
        print('group exit type', exc_type.__name__)
        return False
try:
    with GroupExit():
        raise ExceptionGroup('eg2', [ValueError('v')])
except ExceptionGroup:
    pass

# with statement final
print('withstmt final', 'done')

# === More with statement tests ===

# Context manager that modifies state
class StateCtx:
    def __init__(self):
        self.value = 0
    def __enter__(self):
        self.value = 42
        return self.value
    def __exit__(self, *args):
        self.value = 0
        return False
sc = StateCtx()
print('state before', sc.value)
with sc as v:
    print('state in with', v, sc.value)
print('state after', sc.value)

# Context manager that counts entries
class CountCtx:
    def __init__(self):
        self.count = 0
    def __enter__(self):
        self.count += 1
        return self.count
    def __exit__(self, *args):
        return False
cc = CountCtx()
with cc as v1:
    print('count 1', v1)
with cc as v2:
    print('count 2', v2)
with cc as v3:
    print('count 3', v3)

# Multiple context managers with same class
class MultiCtx:
    def __init__(self, name):
        self.name = name
    def __enter__(self):
        print(f'enter {self.name}')
        return self.name
    def __exit__(self, *args):
        print(f'exit {self.name}')
        return False
with MultiCtx('A') as a, MultiCtx('B') as b, MultiCtx('C') as c:
    print('multi with', a, b, c)

# Context manager with return value
class ReturnCtx:
    def __enter__(self):
        return 'returned_value'
    def __exit__(self, *args):
        return False
with ReturnCtx() as rv:
    print('return ctx', rv)

# Context manager without as
class NoAsCtx:
    def __enter__(self):
        print('noas enter')
        return self
    def __exit__(self, *args):
        print('noas exit')
        return False
with NoAsCtx():
    print('noas body')

# Context manager that suppresses specific exceptions
class SuppressValue:
    def __enter__(self):
        return self
    def __exit__(self, exc_type, exc_val, exc_tb):
        if exc_type is ValueError:
            print('suppressing ValueError')
            return True
        return False
with SuppressValue():
    raise ValueError('suppressed')
print('after suppress value')
try:
    with SuppressValue():
        raise TypeError('not suppressed')
except TypeError as e:
    print('type error propagated', e)

# Context manager with __exit__ receiving exception details
class DetailCtx:
    def __enter__(self):
        return self
    def __exit__(self, exc_type, exc_val, exc_tb):
        if exc_type is not None:
            print('detail type', exc_type.__name__)
            print('detail val', exc_val)
            print('detail tb', exc_tb is not None)
            print('detail tb frame', exc_tb.tb_frame.f_code.co_name if exc_tb else None)
        return False
try:
    with DetailCtx():
        raise KeyError('detail')
except KeyError:
    pass

# Nested with with exception
class NestCtx:
    def __init__(self, name):
        self.name = name
    def __enter__(self):
        print(f'nest enter {self.name}')
        return self.name
    def __exit__(self, *args):
        print(f'nest exit {self.name}')
        return False
try:
    with NestCtx('outer') as o:
        with NestCtx('inner') as i:
            print('nest body', o, i)
            raise ValueError('nest error')
except ValueError as e:
    print('nest caught', e)

# Context manager as a generator (manual implementation)
class GenCtxMgr:
    def __init__(self, func):
        self.func = func
        self.gen = None
    def __enter__(self):
        self.gen = self.func()
        return next(self.gen)
    def __exit__(self, exc_type, exc_val, exc_tb):
        if exc_type is not None:
            try:
                self.gen.throw(exc_val)
                # Generator yielded a value after catching - exception was handled
                return True
            except StopIteration:
                return True
            except Exception:
                return False
        try:
            next(self.gen)
        except StopIteration:
            return False
        return False

def gen_ctx_func():
    print('genctx enter')
    yield 'genctx_value'
    print('genctx exit')
gcm = GenCtxMgr(gen_ctx_func)
with gcm as v:
    print('genctx body', v)

# Context manager with exception in generator
def gen_ctx_exc():
    print('genctx2 enter')
    try:
        yield 'genctx2_value'
    except ValueError:
        print('genctx2 caught')
        yield 'genctx2_recovered'
gcm2 = GenCtxMgr(gen_ctx_exc)
with gcm2 as v:
    print('genctx2 body', v)
    raise ValueError('genctx2 error')

# With statement and loop variables
for i in range(3):
    with MultiCtx(f'loop{i}') as name:
        print('loop with', i, name)

# With statement and conditional
class CondCtx:
    def __init__(self, enabled):
        self.enabled = enabled
    def __enter__(self):
        if self.enabled:
            print('cond enter enabled')
        return self.enabled
    def __exit__(self, *args):
        if self.enabled:
            print('cond exit enabled')
        return False
with CondCtx(True) as e1:
    print('cond body 1', e1)
with CondCtx(False) as e2:
    print('cond body 2', e2)

# With statement final tests
print('withstmt final2 done')

# More with tests
class PadCtx:
    def __enter__(self):
        return 'pad'
    def __exit__(self, *args):
        return False
with PadCtx() as p1:
    print('with pad 1', p1)
with PadCtx() as p2:
    print('with pad 2', p2)
with PadCtx() as p3:
    print('with pad 3', p3)

class PadCtx2:
    def __init__(self, val):
        self.val = val
    def __enter__(self):
        return self.val
    def __exit__(self, *args):
        return False
with PadCtx2(42) as v:
    print('with pad 4', v)
with PadCtx2('hello') as v:
    print('with pad 5', v)

print('withstmt final3 done')

print('with pad 6', 'done')
print('with pad 7', 'done')
print('with pad 8', 'done')
print('with pad 9', 'done')
print('with pad 10', 'done')
print('with pad 11', 'done')
print('with pad 12', 'done')
print('withstmt final4 done')
