def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# closure basics
def outer():
    x = 10
    def inner():
        return x
    return inner
f = outer()
print('closure', f())
print('closure type', type(f).__name__)

# closure with parameter
def make_adder(n):
    def adder(x):
        return x + n
    return adder
add5 = make_adder(5)
add10 = make_adder(10)
print('adder 5', add5(3))
print('adder 10', add10(3))
print('adders independent', add5(3), add10(3))

# closure cell vars
def make_counter():
    count = 0
    def inc():
        nonlocal count
        count += 1
        return count
    return inc
c1 = make_counter()
c2 = make_counter()
print('counter 1', c1())
print('counter 2', c1())
print('counter independent', c2())
print('counter 1 again', c1())

# closure freevars
print('freevars', make_adder(5).__code__.co_freevars)
print('cellvars', make_adder.__code__.co_cellvars)

# nested closures
def outer2():
    a = 1
    def middle():
        b = 2
        def inner():
            return (a, b)
        return inner
    return middle
m = outer2()
i = m()
print('nested closure', i())

# closure modification
def make_accumulator():
    total = 0
    def acc(x):
        nonlocal total
        total += x
        return total
    return acc
acc = make_accumulator()
print('acc 1', acc(10))
print('acc 2', acc(20))
print('acc 3', acc(5))

# closure with multiple cell vars
def make_multi():
    x = 1
    y = 2
    def inner():
        return (x, y)
    return inner
mm = make_multi()
print('multi closure', mm())

# closure late binding (gotcha)
funcs = []
for i in range(3):
    def f():
        return i
    funcs.append(f)
print('late binding', [f() for f in funcs])

# closure early binding (fix)
funcs2 = []
for i in range(3):
    def make_f(i=i):
        def f():
            return i
        return f
    funcs2.append(make_f())
print('early binding', [f() for f in funcs2])

# closure with default arg fix
funcs3 = []
for i in range(3):
    def f(i=i):
        return i
    funcs3.append(f)
print('default fix', [f() for f in funcs3])

# closure cell access
def make_cell():
    x = 42
    def get():
        return x
    def set_(v):
        nonlocal x
        x = v
    return (get, set_)
get, set_ = make_cell()
print('cell get', get())
set_(99)
print('cell set', get())

# closure __closure__ attribute
def outer3():
    x = 1
    def inner():
        return x
    return inner
in3 = outer3()
print('closure attr', in3.__closure__ is not None)
print('closure len', len(in3.__closure__))
print('closure cell type', type(in3.__closure__[0]).__name__)

# cell contents
print('cell contents', in3.__closure__[0].cell_contents)

# closure cell mutation via cell_contents
in3.__closure__[0].cell_contents = 99
print('cell mutated', in3())

# empty closure
def no_closure():
    def inner():
        return 1
    return inner
nc = no_closure()
print('no closure', nc.__closure__)

# closure with global (not a closure)
global_var = 100
def uses_global():
    def inner():
        return global_var
    return inner
ug = uses_global()
print('global not closure', ug.__closure__)
print('global value', ug())

# closure vs global
def make_closure():
    local_var = 200
    def inner():
        return local_var
    return inner
mc = make_closure()
print('closure freevars', mc.__code__.co_freevars)
print('global freevars', ug.__code__.co_freevars)

# multiple levels of closure
def level1():
    a = 'a'
    def level2():
        b = 'b'
        def level3():
            c = 'c'
            def level4():
                return (a, b, c)
            return level4
        return level3
    return level2
l2 = level1()
l3 = l2()
l4 = l3()
print('deep closure', l4())
print('deep freevars', l4.__code__.co_freevars)

# closure with class
class ClosureClass:
    def __init__(self, val):
        self.val = val
    def make_method(self):
        val = self.val
        def method():
            return val
        return method
cc = ClosureClass(42)
cm = cc.make_method()
print('class closure', cm())

# closure in loop with proper binding
def make_funcs():
    result = []
    for i in range(3):
        def make(i):
            def f():
                return i * i
            return f
        result.append(make(i))
    return result
funcs_sq = make_funcs()
print('loop closure', [f() for f in funcs_sq])

# closure with nonlocal in nested
def outer_nonlocal():
    x = 0
    def middle():
        nonlocal x
        x += 1
        def inner():
            nonlocal x
            x += 10
            return x
        return inner
    return middle
on = outer_nonlocal()
in_on = on()
print('nonlocal nested 1', in_on())
print('nonlocal nested 2', in_on())

# closure cell empty
def make_empty_cell():
    x = None
    def inner():
        return x
    return inner, lambda: x
ec, get_x = make_empty_cell()
print('empty cell', ec())

# closure with del
def make_del():
    x = 1
    def inner():
        return x
    def delete():
        nonlocal x
        del x
    return inner, delete
id_, del_ = make_del()
print('before del', id_())
del_()
err('after del', id_)

# closure identity
def make_id():
    x = []
    def inner():
        return x
    return inner, x
id_inner, id_x = make_id()
print('closure identity', id_inner() is id_x)

# closure with mutable cell
def make_mutable():
    lst = []
    def add(x):
        lst.append(x)
        return lst
    return add, lst
add_m, lst_m = make_mutable()
add_m(1)
add_m(2)
print('mutable closure', lst_m)
print('mutable same', add_m(3) is lst_m)

# closure __defaults__ vs __closure__
def with_both(a, b=2):
    c = 3
    def inner():
        return (a, b, c)
    return inner
wb = with_both(1)
print('both defaults', wb.__defaults__)
print('both closure', wb.__closure__ is not None)
print('both freevars', wb.__code__.co_freevars)

# closure cell var name
print('cell var name', wb.__code__.co_freevars[0])

# closure with multiple functions sharing cell
def make_shared():
    x = 0
    def get():
        return x
    def inc():
        nonlocal x
        x += 1
        return x
    def set_(v):
        nonlocal x
        x = v
    return get, inc, set_
g, i, s = make_shared()
print('shared 1', g())
print('shared inc', i())
print('shared 2', g())
s(100)
print('shared set', g())
print('shared same cell', g.__closure__[0] is i.__closure__[0])

# closure in class method
class Counter:
    def __init__(self):
        self.count = 0
    def get_counter(self):
        count = self.count
        def counter():
            nonlocal count
            count += 1
            return count
        return counter
c_obj = Counter()
counter_fn = c_obj.get_counter()
print('class counter 1', counter_fn())
print('class counter 2', counter_fn())

# closure with lambda
def make_lambda(n):
    return lambda x: x + n
lam = make_lambda(10)
print('lambda closure', lam(5))
print('lambda freevars', lam.__code__.co_freevars)

# closure final
def final_outer():
    x = 'final'
    def final_inner():
        return x
    return final_inner
ff = final_outer()
print('final closure', ff())
print('final freevars', ff.__code__.co_freevars)
print('final cellvars', final_outer.__code__.co_cellvars)
# more closure tests
def make_multiplier(factor):
    def multiplier(x):
        return x * factor
    return multiplier

double = make_multiplier(2)
triple = make_multiplier(3)
print('mult double', double(5))
print('mult triple', triple(5))

# closure with list
def make_list_closure():
    items = []
    def add(x):
        items.append(x)
        return len(items)
    def get():
        return list(items)
    return add, get
add_item, get_items = make_list_closure()
print('list closure 1', add_item('a'))
print('list closure 2', add_item('b'))
print('list closure get', get_items())

# closure with dict
def make_dict_closure():
    store = {}
    def set_(k, v):
        store[k] = v
    def get_(k):
        return store.get(k)
    return set_, get_
set_val, get_val = make_dict_closure()
set_val('x', 42)
print('dict closure', get_val('x'))
print('dict closure missing', get_val('y'))

# closure cell independence
def make_independent():
    x = 0
    def get():
        return x
    def set_(v):
        nonlocal x
        x = v
    return get, set_
g1, s1 = make_independent()
g2, s2 = make_independent()
s1(10)
s2(20)
print('independent 1', g1())
print('independent 2', g2())

# closure with multiple nonlocal
def make_multi_nonlocal():
    a = 1
    b = 2
    def update(x, y):
        nonlocal a, b
        a += x
        b += y
        return (a, b)
    return update
upd = make_multi_nonlocal()
print('multi nonlocal 1', upd(10, 20))
print('multi nonlocal 2', upd(1, 1))

# closure with __closure__ inspection
def inspect_closure():
    x = 42
    y = 'hello'
    def inner():
        return (x, y)
    return inner
ic = inspect_closure()
print('inspect closure len', len(ic.__closure__))
print('inspect cell 0', ic.__closure__[0].cell_contents)
print('inspect cell 1', ic.__closure__[1].cell_contents)

# closure cell empty after del
def make_del_cell():
    x = 1
    def get():
        return x
    def delete():
        nonlocal x
        del x
    return get, delete
dg, dd = make_del_cell()
print('del cell before', dg())
dd()
try:
    dg()
except NameError as e:
    print('del cell after', type(e).__name__)

# closure with class scope
class ClosureInClass:
    class_var = 'class'
    def make_closure(self):
        instance_var = 'instance'
        def closure():
            return (ClosureInClass.class_var, instance_var)
        return closure
cic = ClosureInClass()
cic_closure = cic.make_closure()
print('class closure', cic_closure())
print('class closure freevars', cic_closure.__code__.co_freevars)

# closure with lambda in loop (fixed)
lambdas = []
for i in range(3):
    lambdas.append(lambda i=i: i * 2)
print('lambda loop', [f() for f in lambdas])

# closure with generator
def make_gen_closure():
    total = 0
    def gen():
        nonlocal total
        for i in range(3):
            total += i
            yield total
    return gen, lambda: total
gen_fn, get_total = make_gen_closure()
g = gen_fn()
print('gen closure 1', next(g))
print('gen closure 2', next(g))
print('gen closure total', get_total())

# closure with exception handling
def make_safe_divider():
    last_error = None
    def divide(a, b):
        nonlocal last_error
        try:
            return a / b
        except ZeroDivisionError as e:
            last_error = str(e)
            return None
    def get_error():
        return last_error
    return divide, get_error
div, get_err = make_safe_divider()
print('safe div ok', div(10, 2))
print('safe div err', div(10, 0))
print('safe div error', get_err())

# closure with default arg (not a closure var)
def make_with_default(x, scale=2):
    def inner(y):
        return (x + y) * scale
    return inner
mwd = make_with_default(10)
print('default closure', mwd(5))
print('default freevars', mwd.__code__.co_freevars)
print('default defaults', mwd.__defaults__)

# closure chain
def make_chain():
    a = 1
    def level2():
        b = 2
        def level3():
            c = 3
            def level4():
                return a + b + c
            return level4
        return level3
    return level2
chain = make_chain()()()
print('chain closure', chain())
print('chain freevars', chain.__code__.co_freevars)

# closure with mutable default arg
def make_mutable_default(lst=[]):
    def add(x):
        lst.append(x)
        return lst
    return add
mda1 = make_mutable_default()
mda2 = make_mutable_default()
mda1(1)
print('mutable default shared', mda2(2))

# closure with proper mutable handling
def make_proper_mutable():
    lst = []
    def add(x):
        lst.append(x)
        return list(lst)
    return add
pm = make_proper_mutable()
pm(1)
print('proper mutable', pm(2))

# closure with nonlocal and global
global_var = 'global'
def make_mixed():
    local_var = 'local'
    def inner():
        return (global_var, local_var)
    return inner
mm = make_mixed()
print('mixed closure', mm())
print('mixed freevars', mm.__code__.co_freevars)

# closure with cell var sharing between siblings
def make_siblings():
    shared = 0
    def get():
        return shared
    def inc():
        nonlocal shared
        shared += 1
        return shared
    def dec():
        nonlocal shared
        shared -= 1
        return shared
    return get, inc, dec
sg, si, sd = make_siblings()
print('siblings init', sg())
si()
si()
print('siblings after inc', sg())
sd()
print('siblings after dec', sg())
print('siblings same cell', sg.__closure__[0] is si.__closure__[0])

# closure final
def final_closure():
    x = 'final'
    y = 42
    def inner():
        return (x, y)
    return inner
fc = final_closure()
print('final closure result', fc())
print('final closure freevars', fc.__code__.co_freevars)
print('final closure cellvars', final_closure.__code__.co_cellvars)
print('final closure cells', len(fc.__closure__))

# even more closure tests
def make_string_builder():
    parts = []
    def append(s):
        parts.append(s)
        return ''.join(parts)
    def clear():
        parts.clear()
    def get():
        return ''.join(parts)
    return append, clear, get
sb_append, sb_clear, sb_get = make_string_builder()
print('builder 1', sb_append('Hello'))
print('builder 2', sb_append(' World'))
print('builder get', sb_get())
sb_clear()
print('builder cleared', sb_get())

# closure with counter and reset
def make_counter_reset():
    count = 0
    def inc():
        nonlocal count
        count += 1
        return count
    def reset():
        nonlocal count
        count = 0
    def get():
        return count
    return inc, reset, get
cr_inc, cr_reset, cr_get = make_counter_reset()
print('counter reset 1', cr_inc())
print('counter reset 2', cr_inc())
print('counter reset get', cr_get())
cr_reset()
print('counter reset after', cr_get())

# closure with threshold
def make_threshold(limit):
    count = 0
    def check():
        nonlocal count
        count += 1
        return count >= limit
    def get_count():
        return count
    return check, get_count
th_check, th_get = make_threshold(3)
print('threshold 1', th_check())
print('threshold 2', th_check())
print('threshold 3', th_check())
print('threshold count', th_get())

# closure with history
def make_history(maxlen):
    items = []
    def add(x):
        items.append(x)
        if len(items) > maxlen:
            items.pop(0)
        return list(items)
    def get():
        return list(items)
    return add, get
h_add, h_get = make_history(3)
print('history 1', h_add(1))
print('history 2', h_add(2))
print('history 3', h_add(3))
print('history 4', h_add(4))
print('history get', h_get())

# closure with memoization
def make_memoized(fn):
    cache = {}
    def wrapper(x):
        if x not in cache:
            cache[x] = fn(x)
        return cache[x]
    def clear():
        cache.clear()
    def size():
        return len(cache)
    return wrapper, clear, size
def slow_square(x):
    return x * x
memo_sq, memo_clear, memo_size = make_memoized(slow_square)
print('memo 1', memo_sq(5))
print('memo 2', memo_sq(5))
print('memo size', memo_size())
print('memo 3', memo_sq(10))
print('memo size2', memo_size())

# closure with state machine
def make_state_machine():
    state = 'start'
    def transition(event):
        nonlocal state
        transitions = {
            ('start', 'go'): 'running',
            ('running', 'stop'): 'stopped',
            ('stopped', 'go'): 'running',
            ('running', 'pause'): 'paused',
            ('paused', 'go'): 'running',
        }
        key = (state, event)
        if key in transitions:
            state = transitions[key]
        return state
    def get_state():
        return state
    return transition, get_state
sm_trans, sm_get = make_state_machine()
print('state init', sm_get())
print('state go', sm_trans('go'))
print('state pause', sm_trans('pause'))
print('state go2', sm_trans('go'))
print('state stop', sm_trans('stop'))

# closure with accumulator and filter
def make_filtered_accumulator(predicate):
    total = 0
    def add(x):
        nonlocal total
        if predicate(x):
            total += x
        return total
    def get():
        return total
    def reset():
        nonlocal total
        total = 0
    return add, get, reset
fa_add, fa_get, fa_reset = make_filtered_accumulator(lambda x: x % 2 == 0)
print('filter acc 1', fa_add(1))
print('filter acc 2', fa_add(2))
print('filter acc 3', fa_add(3))
print('filter acc 4', fa_add(4))
print('filter acc get', fa_get())
fa_reset()
print('filter acc reset', fa_get())

# closure with lazy initialization
def make_lazy(init_fn):
    value = None
    initialized = False
    def get():
        nonlocal value, initialized
        if not initialized:
            value = init_fn()
            initialized = True
        return value
    def is_initialized():
        return initialized
    return get, is_initialized
def expensive_init():
    return 'computed'
lazy_get, lazy_init = make_lazy(expensive_init)
print('lazy before', lazy_init())
print('lazy value', lazy_get())
print('lazy after', lazy_init())
print('lazy value2', lazy_get())

# closure with event emitter
def make_emitter():
    listeners = {}
    def on(event, fn):
        if event not in listeners:
            listeners[event] = []
        listeners[event].append(fn)
    def emit(event, *args):
        results = []
        for fn in listeners.get(event, []):
            results.append(fn(*args))
        return results
    def off(event, fn):
        if event in listeners:
            listeners[event] = [f for f in listeners[event] if f != fn]
    return on, emit, off
em_on, em_emit, em_off = make_emitter()
def handler1(x):
    return f'h1:{x}'
def handler2(x):
    return f'h2:{x}'
em_on('data', handler1)
em_on('data', handler2)
print('emit 1', em_emit('data', 'test'))
em_off('data', handler1)
print('emit 2', em_emit('data', 'test'))

# closure with pipeline
def make_pipeline():
    stages = []
    def add_stage(fn):
        stages.append(fn)
    def run(x):
        result = x
        for fn in stages:
            result = fn(result)
        return result
    def clear():
        stages.clear()
    return add_stage, run, clear
p_add, p_run, p_clear = make_pipeline()
p_add(lambda x: x + 1)
p_add(lambda x: x * 2)
p_add(lambda x: x - 3)
print('pipeline', p_run(10))
p_clear()
print('pipeline cleared', p_run(10))

# closure final comprehensive
def final_closure_test():
    a = 1
    b = 2
    c = 3
    def inner(x):
        nonlocal a
        a += x
        return (a, b, c)
    def get_all():
        return (a, b, c)
    def reset():
        nonlocal a, b, c
        a = 1
        b = 2
        c = 3
    return inner, get_all, reset
fc_inner, fc_get, fc_reset = final_closure_test()
print('final closures 1', fc_inner(10))
print('final closures get', fc_get())
fc_reset()
print('final closures reset', fc_get())
print('final closures freevars', fc_inner.__code__.co_freevars)
print('final closures cellvars', final_closure_test.__code__.co_cellvars)
