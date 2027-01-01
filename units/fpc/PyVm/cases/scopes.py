def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# LEGB rule
x = 'global'
def outer():
    x = 'enclosing'
    def inner():
        x = 'local'
        print('inner x', x)
    inner()
    print('outer x', x)
outer()
print('global x', x)

# global keyword
g = 'original'
def set_global():
    global g
    g = 'modified'
set_global()
print('global modified', g)

# nonlocal keyword
def make_counter():
    count = 0
    def increment():
        nonlocal count
        count += 1
        return count
    return increment
c1 = make_counter()
print('counter 1', c1())
print('counter 2', c1())
print('counter 3', c1())
c2 = make_counter()
print('counter new 1', c2())

# nonlocal in nested
def outer_fn():
    a = 1
    b = 2
    def middle():
        c = 3
        def inner():
            nonlocal a, c
            a = 10
            c = 30
            print('inner a', a, 'c', c)
        inner()
        print('middle a', a, 'c', c)
    middle()
    print('outer a', a)
outer_fn()

# scope with default args
def default_scope(a, b=[]):
    b.append(a)
    return b
print('default scope 1', default_scope(1))
print('default scope 2', default_scope(2))
print('default scope 3', default_scope(3))

# scope with lambda
funcs = []
for i in range(3):
    funcs.append(lambda: i)
print('lambda closure 0', funcs[0]())
print('lambda closure 1', funcs[1]())
print('lambda closure 2', funcs[2]())

# fix with default arg
funcs2 = []
for i in range(3):
    funcs2.append(lambda i=i: i)
print('lambda fixed 0', funcs2[0]())
print('lambda fixed 1', funcs2[1]())
print('lambda fixed 2', funcs2[2]())

# class scope
class MyClass:
    x = 'class x'
    def method(self):
        x = 'method x'
        print('method x', x)
        print('class x via self', self.x)
        print('class x via class', MyClass.x)
mc = MyClass()
mc.method()

# class scope with same name
class ScopeTest:
    val = 1
    def get_val(self):
        val = 2
        return val
    def get_class_val(self):
        return ScopeTest.val
st = ScopeTest()
print('scope test method', st.get_val())
print('scope test class', st.get_class_val())

# globals() and locals()
def show_scopes():
    local_var = 'local'
    gl = globals()
    lc = locals()
    print('globals has global x', 'x' in gl)
    print('locals has local_var', 'local_var' in lc)
    print('locals keys', sorted(lc.keys()))
show_scopes()

# vars() builtin
class VarsTest:
    def __init__(self):
        self.a = 1
        self.b = 2
vt = VarsTest()
print('vars instance', vars(vt))
print('vars class keys', sorted(vars(VarsTest).keys()))

# dir() builtin
print('dir int has bit_length', 'bit_length' in dir(int))
print('dir list has append', 'append' in dir(list))
print('dir str has upper', 'upper' in dir(str))

# scope in comprehension (py3)
comp_var = 'outer'
result = [comp_var for comp_var in range(3)]
print('comp scope', result, comp_var)

# scope in genexp
gen_var = 'outer'
gen_result = list(gen_var for gen_var in range(3))
print('genexp scope', gen_result, gen_var)

# nested function scope chain
def level1():
    v1 = 'L1'
    def level2():
        v2 = 'L2'
        def level3():
            v3 = 'L3'
            print('L3 sees', v1, v2, v3)
        level3()
    level2()
level1()

# assignment makes local
def assignment_local():
    print('before assignment')
    try:
        print(undefined_var)
    except NameError as e:
        print('NameError', e)
    undefined_var = 'now defined'
    print('after', undefined_var)
assignment_local()

# global and nonlocal together
g_global = 0
def nonlocal_global_test():
    g_local = 0
    def inner():
        global g_global
        nonlocal g_local
        g_global += 1
        g_local += 1
        return g_global, g_local
    return inner
ng = nonlocal_global_test()
print('ng 1', ng())
print('ng 2', ng())
print('g_global final', g_global)

# scope final
print('scopes final', 'done')

# === More scope tests ===
# Scope with try/except
def scope_try():
    try:
        try_var = 'in try'
        raise ValueError('test')
    except ValueError:
        except_var = 'in except'
        print('scope try var', try_var)
        print('scope except var', except_var)
    print('scope after try', 'try_var' in dir())
scope_try()

# Scope with for loop
def scope_for():
    for loop_var in range(3):
        pass
    print('scope for var', loop_var)
    print('scope for in dir', 'loop_var' in dir())
scope_for()

# Scope with while loop
def scope_while():
    i = 0
    while i < 3:
        while_var = i
        i += 1
    print('scope while var', while_var)
scope_while()

# Scope with with statement
class ScopeCtx:
    def __enter__(self):
        return 'ctx_value'
    def __exit__(self, *args):
        return False
def scope_with():
    with ScopeCtx() as with_var:
        print('scope with var', with_var)
    print('scope with after', 'with_var' in dir())
scope_with()

# Scope with import (simulated with assignment)
def scope_import():
    import_var = 'imported'
    print('scope import var', import_var)
scope_import()

# Scope with class definition
def scope_class():
    class InnerClass:
        x = 42
    print('scope class', InnerClass.x)
    print('scope class in dir', 'InnerClass' in dir())
scope_class()

# Scope with function definition
def scope_func():
    def inner_func():
        return 'inner'
    print('scope func', inner_func())
    print('scope func in dir', 'inner_func' in dir())
scope_func()

# Scope with lambda
def scope_lambda():
    lambda_var = lambda: 'lambda_result'
    print('scope lambda', lambda_var())
scope_lambda()

# Scope with global and local same name
global_scope_var = 'global'
def scope_global_local():
    global_scope_var = 'local'
    print('scope gl local', global_scope_var)
    print('scope gl global', globals()['global_scope_var'])
scope_global_local()
print('scope gl after', global_scope_var)

# Scope with nonlocal chain
def scope_nonlocal_chain():
    a = 1
    def level1():
        b = 2
        def level2():
            c = 3
            def level3():
                nonlocal a, b, c
                a = 10
                b = 20
                c = 30
                print('scope chain L3', a, b, c)
            level3()
            print('scope chain L2', a, b, c)
        level2()
        print('scope chain L1', a, b)
    level1()
    print('scope chain L0', a)
scope_nonlocal_chain()

# Scope with default mutable arg
def scope_mutable_default(lst=[]):
    lst.append('x')
    return lst
print('scope mut def 1', scope_mutable_default())
print('scope mut def 2', scope_mutable_default())
print('scope mut def 3', scope_mutable_default())

# Scope with closure over loop variable (the classic bug)
def scope_closure_bug():
    funcs = []
    for i in range(3):
        funcs.append(lambda: i)
    return [f() for f in funcs]
print('scope closure bug', scope_closure_bug())

def scope_closure_fix():
    funcs = []
    for i in range(3):
        funcs.append(lambda i=i: i)
    return [f() for f in funcs]
print('scope closure fix', scope_closure_fix())

# Scope with comprehension variable leak (Python 3: no leak)
def scope_comp_leak():
    result = [comp_var for comp_var in range(3)]
    print('scope comp result', result)
    print('scope comp leaked', 'comp_var' in dir())
scope_comp_leak()

# Scope with generator expression variable
def scope_genexp_leak():
    result = list(gen_var for gen_var in range(3))
    print('scope genexp result', result)
    print('scope genexp leaked', 'gen_var' in dir())
scope_genexp_leak()

# Scope with nested comprehension
def scope_nested_comp():
    outer = 'outer_val'
    result = [[inner for inner in range(2)] for outer in range(2)]
    print('scope nested comp', result)
    print('scope nested outer', outer)
scope_nested_comp()

# Scope with exec (affects locals)
def scope_exec():
    exec('exec_var = 42')
    print('scope exec var', 'exec_var' in dir())
    try:
        print('scope exec direct', exec_var)
    except NameError:
        print('scope exec NameError')
scope_exec()

# Scope with eval
def scope_eval():
    eval_var = 10
    result = eval('eval_var * 2')
    print('scope eval result', result)
scope_eval()

# Scope with globals() modification
def scope_globals_mod():
    globals()['global_mod_var'] = 'modified'
    print('scope globals mod', global_mod_var)
scope_globals_mod()

# Scope with locals() modification attempt
def scope_locals_mod():
    x = 1
    loc = locals()
    loc['x'] = 999
    print('scope locals mod x', x)
    print('scope locals dict x', loc['x'])
scope_locals_mod()

# Scope with del
def scope_del():
    del_var = 'to_delete'
    print('scope del before', 'del_var' in dir())
    del del_var
    print('scope del after', 'del_var' in dir())
scope_del()

# Scope final
print('scopes final2 done')

# === Final scope tests ===
# Scope with multiple assignment
def scope_multi_assign():
    a = b = c = 42
    print('scope multi a', a)
    print('scope multi b', b)
    print('scope multi c', c)
    print('scope multi same', a is b is c)
scope_multi_assign()

# Scope with tuple unpacking
def scope_tuple_unpack():
    x, y, z = 1, 2, 3
    print('scope tuple x', x)
    print('scope tuple y', y)
    print('scope tuple z', z)
scope_tuple_unpack()

# Scope with starred assignment
def scope_starred():
    first, *rest = [1, 2, 3, 4]
    print('scope starred first', first)
    print('scope starred rest', rest)
scope_starred()

# Scope with augmented assignment
def scope_augmented():
    x = 10
    x += 5
    print('scope aug x', x)
    x *= 2
    print('scope aug x2', x)
scope_augmented()

# Scope with chained comparison
def scope_chained():
    a = 5
    result = 0 < a < 10
    print('scope chained', result)
scope_chained()

# Scope with conditional expression
def scope_conditional():
    x = 10
    result = 'big' if x > 5 else 'small'
    print('scope conditional', result)
scope_conditional()

# Scope with walrus operator
def scope_walrus():
    result = (y := 42) + 1
    print('scope walrus result', result)
    print('scope walrus y', y)
scope_walrus()

# Scope with assert
def scope_assert():
    x = 42
    assert x == 42, 'x should be 42'
    print('scope assert passed')
scope_assert()

# Scope with pass
def scope_pass():
    pass
    print('scope pass done')
scope_pass()

# Scope with break and continue
def scope_break_continue():
    for i in range(5):
        if i == 2:
            continue
        if i == 4:
            break
        loop_var = i
    print('scope break continue var', loop_var)
scope_break_continue()

# Scope with else on loop
def scope_loop_else():
    for i in range(3):
        pass
    else:
        else_var = 'loop completed'
    print('scope loop else', else_var)
scope_loop_else()

# Scope with else on try
def scope_try_else():
    try:
        try_else_var = 'no exception'
    except:
        pass
    else:
        else_result = 'try succeeded'
    print('scope try else', else_result)
scope_try_else()

# Scope with finally
def scope_finally():
    try:
        finally_var = 'in try'
    finally:
        finally_cleanup = 'in finally'
    print('scope finally var', finally_var)
    print('scope finally cleanup', finally_cleanup)
scope_finally()

# Scope with raise
def scope_raise():
    try:
        raise ValueError('test')
    except ValueError as raise_var:
        print('scope raise var', raise_var)
scope_raise()

# Scope with global statement
def scope_global_stmt():
    global global_stmt_var
    global_stmt_var = 'set by global'
    print('scope global stmt', global_stmt_var)
scope_global_stmt()
print('scope global after', global_stmt_var)

# Scope with nonlocal statement
def scope_nonlocal_stmt():
    outer_var = 'outer'
    def inner():
        nonlocal outer_var
        outer_var = 'modified by inner'
        print('scope nonlocal inner', outer_var)
    inner()
    print('scope nonlocal outer', outer_var)
scope_nonlocal_stmt()

# Scope with del statement
def scope_del_stmt():
    del_target = 'to be deleted'
    print('scope del before', 'del_target' in dir())
    del del_target
    print('scope del after', 'del_target' in dir())
scope_del_stmt()

# Scope with import simulation
def scope_import_sim():
    imported_name = 'fake_module'
    print('scope import sim', imported_name)
scope_import_sim()

# Scope with class body
def scope_class_body():
    class ScopeClass:
        class_var = 'class level'
        def method(self):
            method_var = 'method level'
            return method_var
    obj = ScopeClass()
    print('scope class var', ScopeClass.class_var)
    print('scope class method', obj.method())
scope_class_body()

# Scope with nested class
def scope_nested_class():
    class Outer:
        class Inner:
            x = 42
    print('scope nested class', Outer.Inner.x)
scope_nested_class()

# Scope with decorator
def scope_decorator():
    def my_decorator(func):
        def wrapper():
            return func() * 2
        return wrapper
    @my_decorator
    def decorated():
        return 21
    print('scope decorator', decorated())
scope_decorator()

# Scope final
print('scopes final3 done')

print('scope extra 1', 'done')
print('scopes final4 done')
