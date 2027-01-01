def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# positional args
def f1(a, b, c):
    return (a, b, c)
print('pos 3', f1(1, 2, 3))
err('pos too few', f1, 1, 2)
err('pos too many', f1, 1, 2, 3, 4)

# default args
def f2(a, b=10, c=20):
    return (a, b, c)
print('default 1', f2(1))
print('default 2', f2(1, 2))
print('default 3', f2(1, 2, 3))
print('default kw', f2(1, c=30))
print('default kw2', f2(1, b=5, c=6))

# keyword args
def f3(a, b, c):
    return (a, b, c)
print('kw all', f3(a=1, b=2, c=3))
print('kw mixed', f3(1, b=2, c=3))
print('kw order', f3(c=3, a=1, b=2))
err('kw missing', f3, a=1, b=2)
err('kw unexpected', f3, a=1, b=2, c=3, d=4)
err('kw duplicate', f3, 1, a=2, b=3)

# *args
def f4(*args):
    return args
print('args empty', f4())
print('args one', f4(1))
print('args many', f4(1, 2, 3, 4, 5))
print('args type', type(f4(1, 2)).__name__)

# **kwargs
def f5(**kwargs):
    return kwargs
print('kwargs empty', f5())
print('kwargs one', f5(a=1))
print('kwargs many', f5(a=1, b=2, c=3))
print('kwargs type', type(f5(a=1)).__name__)

# *args and **kwargs
def f6(*args, **kwargs):
    return (args, kwargs)
print('both empty', f6())
print('both args', f6(1, 2, 3))
print('both kwargs', f6(a=1, b=2))
print('both mixed', f6(1, 2, a=3, b=4))

# positional + *args
def f7(a, b, *args):
    return (a, b, args)
print('pos args 2', f7(1, 2))
print('pos args 3', f7(1, 2, 3))
print('pos args 5', f7(1, 2, 3, 4, 5))
err('pos args few', f7, 1)

# positional + **kwargs
def f8(a, b, **kwargs):
    return (a, b, kwargs)
print('pos kwargs 2', f8(1, 2))
print('pos kwargs 3', f8(1, 2, c=3))
print('pos kwargs many', f8(1, 2, c=3, d=4, e=5))
err('pos kwargs few', f8, 1)

# positional + *args + **kwargs
def f9(a, *args, **kwargs):
    return (a, args, kwargs)
print('full 1', f9(1))
print('full 2', f9(1, 2, 3))
print('full 3', f9(1, x=10))
print('full 4', f9(1, 2, 3, x=10, y=20))
err('full few', f9)

# keyword-only args
def f10(a, *, b, c):
    return (a, b, c)
print('kwonly', f10(1, b=2, c=3))
err('kwonly missing b', f10, 1, c=3)
err('kwonly missing c', f10, 1, b=2)
err('kwonly positional', f10, 1, 2, 3)

# keyword-only with defaults
def f11(a, *, b=10, c=20):
    return (a, b, c)
print('kwonly default 1', f11(1))
print('kwonly default 2', f11(1, b=5))
print('kwonly default 3', f11(1, c=6))
print('kwonly default 4', f11(1, b=5, c=6))

# keyword-only with *args
def f12(*args, b, c=0):
    return (args, b, c)
print('args kwonly', f12(1, 2, b=3))
print('args kwonly2', f12(1, 2, 3, b=4, c=5))
err('args kwonly missing', f12, 1, 2)

# positional-only args (3.8+)
def f13(a, b, /, c, d):
    return (a, b, c, d)
print('posonly', f13(1, 2, 3, 4))
print('posonly kw c', f13(1, 2, c=3, d=4))
print('posonly kw d', f13(1, 2, 3, d=4))
err('posonly kw a', f13, a=1, b=2, c=3, d=4)
err('posonly kw b', f13, 1, b=2, c=3, d=4)

# positional-only with defaults
def f14(a, b=10, /, c=20):
    return (a, b, c)
print('posonly default 1', f14(1))
print('posonly default 2', f14(1, 2))
print('posonly default 3', f14(1, 2, 3))
print('posonly default kw', f14(1, c=30))
err('posonly default kw a', f14, a=1)

# positional-only with *args
def f15(a, /, *args):
    return (a, args)
print('posonly args', f15(1, 2, 3))
err('posonly args kw', f15, a=1)

# positional-only with **kwargs
def f16(a, /, **kwargs):
    return (a, kwargs)
print('posonly kwargs', f16(1, b=2))
err('posonly kwargs a', f16, a=1)

# all combined
def f17(a, /, b, *args, c, **kwargs):
    return (a, b, args, c, kwargs)
print('all 1', f17(1, 2, c=3))
print('all 2', f17(1, 2, 4, 5, c=3))
print('all 3', f17(1, 2, 4, 5, c=3, d=6, e=7))
err('all few', f17, 1)
err('all missing c', f17, 1, 2)
err('all kw a', f17, a=1, b=2, c=3)

# argument unpacking with *
args = (1, 2, 3)
print('unpack *', f1(*args))
args2 = [1, 2]
print('unpack * list', f1(*args2, 3))
err('unpack * too many', f1, *[1, 2, 3, 4])
err('unpack * too few', f1, *[1])

# argument unpacking with **
kwargs = {'a': 1, 'b': 2, 'c': 3}
print('unpack **', f1(**kwargs))
kwargs2 = {'b': 2, 'c': 3}
print('unpack ** partial', f1(1, **kwargs2))
err('unpack ** extra', f1, **{'a': 1, 'b': 2, 'c': 3, 'd': 4})
err('unpack ** missing', f1, **{'a': 1})

# mixed unpacking
print('mixed unpack', f1(*[1, 2], **{'c': 3}))
print('mixed unpack2', f3(1, *[2], **{'c': 3}))

# duplicate via unpacking
err('dup unpack', f1, *[1], **{'a': 2, 'b': 3, 'c': 4})

# *args in call
def g(*args):
    return sum(args)
print('call args', g(*[1, 2, 3]))
print('call args range', g(*range(5)))

# **kwargs in call
def h(**kwargs):
    return sorted(kwargs.items())
print('call kwargs', h(**{'a': 1, 'b': 2}))

# default evaluation order
def f18(a, b=a if False else 0):
    return (a, b)
print('default order', f18(5))

# mutable default argument
def f19(x, lst=[]):
    lst.append(x)
    return lst
print('mutable default 1', f19(1))
print('mutable default 2', f19(2))
print('mutable default 3', f19(3, []))

# None as default sentinel
def f20(x, lst=None):
    if lst is None:
        lst = []
    lst.append(x)
    return lst
print('none default 1', f20(1))
print('none default 2', f20(2))

# argument name errors
def f21(alpha, beta):
    return (alpha, beta)
err('wrong name', f21, alpha=1, gamma=2)
err('wrong name2', f21, 1, gamma=2)

# too many positional
def f22(a):
    return a
err('too many pos', f22, 1, 2)
err('too many pos2', f22, 1, 2, 3, 4, 5)

# missing required
def f23(a, b, c):
    return (a, b, c)
err('missing all', f23)
err('missing one', f23, 1)
err('missing two', f23, 1, 2)

# keyword-only missing
def f24(*, a, b):
    return (a, b)
err('kwonly missing all', f24)
err('kwonly missing one', f24, a=1)

# positional-only passed as keyword
def f25(a, /):
    return a
err('posonly as kw', f25, a=1)

# duplicate argument
def f26(a, b):
    return (a, b)
err('dup pos kw', f26, 1, a=2)
err('dup kw kw', lambda: eval('f26(a=1, a=2)'))

# unexpected keyword
def f27(a):
    return a
err('unexpected kw', f27, a=1, b=2)
err('unexpected kw2', f27, 1, b=2)

# *args catches extra positional
def f28(a, *args):
    return (a, args)
print('args catches', f28(1, 2, 3, 4, 5))

# **kwargs catches extra keyword
def f29(a, **kwargs):
    return (a, kwargs)
print('kwargs catches', f29(1, b=2, c=3, d=4))

# argument order: positional, *args, keyword-only, **kwargs
def f30(a, b=0, *args, c, d=0, **kwargs):
    return (a, b, args, c, d, kwargs)
print('order 1', f30(1, c=3))
print('order 2', f30(1, 2, c=3))
print('order 3', f30(1, 2, 4, 5, c=3))
print('order 4', f30(1, 2, 4, 5, c=3, d=6))
print('order 5', f30(1, 2, 4, 5, c=3, d=6, e=7, f=8))
err('order missing c', f30, 1, 2)

# argument count validation
def f31(a, b, c, d, e):
    return (a, b, c, d, e)
err('count 0', f31)
err('count 1', f31, 1)
err('count 2', f31, 1, 2)
err('count 3', f31, 1, 2, 3)
err('count 4', f31, 1, 2, 3, 4)
print('count 5', f31(1, 2, 3, 4, 5))
err('count 6', f31, 1, 2, 3, 4, 5, 6)

# keyword argument order doesn't matter
def f32(a, b, c):
    return (a, b, c)
print('kw order 1', f32(a=1, b=2, c=3))
print('kw order 2', f32(c=3, b=2, a=1))
print('kw order 3', f32(b=2, c=3, a=1))

# mixing positional and keyword
def f33(a, b, c, d):
    return (a, b, c, d)
print('mix 1', f33(1, 2, c=3, d=4))
print('mix 2', f33(1, 2, 3, d=4))
print('mix 3', f33(1, b=2, c=3, d=4))
err('mix pos after kw', lambda: eval('f33(a=1, 2, 3, 4)'))

# *args with keyword-only after
def f34(*args, key):
    return (args, key)
print('args kwonly', f34(1, 2, 3, key='value'))
err('args kwonly missing', f34, 1, 2, 3)

# **kwargs with positional-only before
def f35(a, /, **kwargs):
    return (a, kwargs)
print('posonly kwargs', f35(1, b=2, c=3))
err('posonly kwargs a', f35, a=1, b=2)

# empty *args and **kwargs
def f36(a, *args, **kwargs):
    return (a, args, kwargs)
print('empty both', f36(1))
print('empty args', f36(1, x=2))
print('empty kwargs', f36(1, 2, 3))

# argument unpacking with generators
def f37(a, b, c):
    return (a, b, c)
print('unpack gen', f37(*[x for x in [1, 2, 3]]))
print('unpack range', f37(*range(1, 4)))

# nested unpacking
def f38(a, *args):
    return (a, args)
print('nested unpack', f38(*[1, *[2, 3]]))

# ** unpacking with dict merge
def f39(**kwargs):
    return kwargs
d1 = {'a': 1}
d2 = {'b': 2}
print('dict merge', f39(**d1, **d2))

# duplicate via ** merge
err('dup merge', lambda: f39(**{'a': 1}, **{'a': 2}))

# final argument tests
def final_fn(a, /, b, *args, c, d=0, **kwargs):
    return (a, b, args, c, d, sorted(kwargs.items()))
print('final 1', final_fn(1, 2, c=3))
print('final 2', final_fn(1, 2, 4, 5, c=3))
print('final 3', final_fn(1, 2, 4, 5, c=3, d=6))
print('final 4', final_fn(1, 2, 4, 5, c=3, d=6, e=7, f=8))
err('final missing', final_fn, 1)
err('final missing c', final_fn, 1, 2)
err('final kw a', final_fn, a=1, b=2, c=3)
# === More argument tests ===
def arg_pos_only(a, b, /, c, d):
    return (a, b, c, d)
print('posonly basic', arg_pos_only(1, 2, 3, 4))
print('posonly mixed', arg_pos_only(1, 2, c=3, d=4))
err('posonly as kw', lambda: arg_pos_only(a=1, b=2, c=3, d=4))

def arg_kw_only(a, *, b, c):
    return (a, b, c)
print('kwonly basic', arg_kw_only(1, b=2, c=3))
err('kwonly as pos', lambda: arg_kw_only(1, 2, 3))
err('kwonly missing', lambda: arg_kw_only(1, b=2))

def arg_both(a, /, b, *, c):
    return (a, b, c)
print('both basic', arg_both(1, 2, c=3))
print('both b as kw', arg_both(1, b=2, c=3))
err('both a as kw', lambda: arg_both(a=1, b=2, c=3))
err('both c as pos', lambda: arg_both(1, 2, 3))

def arg_defaults(a, b=2, c=3, d=4):
    return (a, b, c, d)
print('defaults none', arg_defaults(1))
print('defaults one', arg_defaults(1, 10))
print('defaults two', arg_defaults(1, 10, 20))
print('defaults all', arg_defaults(1, 10, 20, 30))
print('defaults kw', arg_defaults(1, c=20))
print('defaults kw mix', arg_defaults(1, d=40, b=10))

def arg_varargs(a, *args):
    return (a, args)
print('varargs none', arg_varargs(1))
print('varargs some', arg_varargs(1, 2, 3, 4))
print('varargs list', arg_varargs(1, *[5, 6, 7]))

def arg_varkw(a, **kwargs):
    return (a, sorted(kwargs.items()))
print('varkw none', arg_varkw(1))
print('varkw some', arg_varkw(1, x=2, y=3))
print('varkw dict', arg_varkw(1, **{'z': 4, 'w': 5}))

def arg_full(a, b=0, *args, c, d=0, **kwargs):
    return (a, b, args, c, d, sorted(kwargs.items()))
print('full minimal', arg_full(1, c=2))
print('full with b', arg_full(1, 10, c=2))
print('full with args', arg_full(1, 10, 20, 30, c=2))
print('full with d', arg_full(1, 10, 20, c=2, d=40))
print('full with kw', arg_full(1, c=2, x=5, y=6))
print('full everything', arg_full(1, 10, 20, 30, c=2, d=40, x=5, y=6))

err('full missing c', lambda: arg_full(1))
err('full missing a', lambda: arg_full(c=2))

def arg_unpack_call():
    return arg_full(*[1, 2, 3], **{'c': 4, 'd': 5, 'e': 6})
print('unpack call', arg_unpack_call())

def arg_lambda(a, b, *args, c=0, **kwargs):
    return (a, b, args, c, sorted(kwargs.items()))
lam = lambda x, y=0, *r, z, **kw: (x, y, r, z, sorted(kw.items()))
print('lambda full', lam(1, 2, 3, 4, z=5, a=6))
print('lambda minimal', lam(1, z=2))

# Argument mutation
def arg_mutable(b=[]):
    b.append(1)
    return b
print('mutable 1', arg_mutable())
print('mutable 2', arg_mutable())
print('mutable 3', arg_mutable())

def arg_mutable_fix(b=None):
    if b is None:
        b = []
    b.append(1)
    return b
print('mutable fix 1', arg_mutable_fix())
print('mutable fix 2', arg_mutable_fix())

# Argument type errors
def arg_typed(a, b):
    return a + b
print('typed int', arg_typed(1, 2))
print('typed str', arg_typed('a', 'b'))
print('typed list', arg_typed([1], [2]))
err('typed mix', lambda: arg_typed(1, 'a'))

# Nested function arguments
def outer_args(x):
    def inner_args(y, z=0):
        return x + y + z
    return inner_args
ia = outer_args(10)
print('nested args 1', ia(5))
print('nested args 2', ia(5, 3))

# Arguments with global
g_val = 100
def arg_global(a):
    return a + g_val
print('arg global', arg_global(5))

# Arguments with nonlocal
def make_adder(n):
    def adder(x, y=0):
        return x + y + n
    return adder
add5 = make_adder(5)
print('nonlocal adder 1', add5(10))
print('nonlocal adder 2', add5(10, 20))

# Recursive function arguments
def rec_args(n, acc=0):
    if n <= 0:
        return acc
    return rec_args(n - 1, acc + n)
print('rec args 10', rec_args(10))
print('rec args 100', rec_args(100))

# Arguments in class methods
class ArgClass:
    def __init__(self, x, y=0):
        self.x = x
        self.y = y
    def method(self, a, b=0, *args, **kwargs):
        return (self.x, self.y, a, b, args, sorted(kwargs.items()))
    @classmethod
    def cm(cls, a, b=0):
        return (cls.__name__, a, b)
    @staticmethod
    def sm(a, b, c=0):
        return (a, b, c)
ac = ArgClass(1, 2)
print('class method', ac.method(3, 4, 5, 6, z=7))
print('class cm', ArgClass.cm(10, 20))
print('class sm', ArgClass.sm(1, 2, 3))

# Arguments with docstring
def arg_doc(a, b):
    '''This function has args.'''
    return a + b
print('arg doc', arg_doc.__doc__)
print('arg doc result', arg_doc(1, 2))

# Arguments inspection
def arg_inspect(a, b=1, *args, c, d=2, **kwargs):
    pass
print('inspect args', arg_inspect.__code__.co_argcount)
print('inspect varnames', arg_inspect.__code__.co_varnames)
print('inspect flags has varargs', bool(arg_inspect.__code__.co_flags & 0x04))
print('inspect flags has varkw', bool(arg_inspect.__code__.co_flags & 0x08))
print('inspect defaults', arg_inspect.__defaults__)
print('inspect kwdefaults', arg_inspect.__kwdefaults__)

# Final argument tests
print('args final 1', arg_full(1, 2, 3, 4, c=5, d=6, e=7, f=8))
print('args final 2', arg_pos_only(1, 2, 3, d=4))
print('args final 3', arg_kw_only(1, b=2, c=3))

# === Final argument tests ===
def arg_final_1(a, b, c):
    return a + b + c
print('arg final 1 basic', arg_final_1(1, 2, 3))
print('arg final 1 kw', arg_final_1(a=1, b=2, c=3))
print('arg final 1 mixed', arg_final_1(1, b=2, c=3))

def arg_final_2(a, /, b, *, c):
    return (a, b, c)
print('arg final 2 pos', arg_final_2(1, 2, c=3))
print('arg final 2 mixed', arg_final_2(1, b=2, c=3))

def arg_final_3(*args):
    return len(args)
print('arg final 3 zero', arg_final_3())
print('arg final 3 one', arg_final_3(1))
print('arg final 3 many', arg_final_3(1, 2, 3, 4, 5))

def arg_final_4(**kwargs):
    return len(kwargs)
print('arg final 4 zero', arg_final_4())
print('arg final 4 one', arg_final_4(a=1))
print('arg final 4 many', arg_final_4(a=1, b=2, c=3))

def arg_final_5(a, b=0, *args, c, d=0, **kwargs):
    return (a, b, args, c, d, sorted(kwargs.items()))
print('arg final 5 min', arg_final_5(1, c=2))
print('arg final 5 max', arg_final_5(1, 2, 3, 4, c=5, d=6, e=7, f=8))

def arg_final_6():
    return 'no args'
print('arg final 6', arg_final_6())

def arg_final_7(a):
    return a
print('arg final 7', arg_final_7(42))

def arg_final_8(a, b):
    return a, b
print('arg final 8', arg_final_8(1, 2))

# Argument with side effects
def arg_side_effect(lst, val):
    lst.append(val)
    return lst
my_list = []
print('arg side effect 1', arg_side_effect(my_list, 1))
print('arg side effect 2', arg_side_effect(my_list, 2))
print('arg side effect list', my_list)

# Argument with type conversion
def arg_convert(a, b):
    return int(a) + int(b)
print('arg convert', arg_convert('3', '4'))

# Argument with validation
def arg_validate(x):
    if x < 0:
        raise ValueError('negative')
    return x * 2
print('arg validate pos', arg_validate(5))
err('arg validate neg', arg_validate, -1)

# Argument unpacking in call
def arg_unpack_target(a, b, c, d):
    return a + b + c + d
args_tuple = (1, 2, 3, 4)
print('arg unpack tuple', arg_unpack_target(*args_tuple))
args_list = [1, 2, 3, 4]
print('arg unpack list', arg_unpack_target(*args_list))
kwargs_dict = {'a': 1, 'b': 2, 'c': 3, 'd': 4}
print('arg unpack dict', arg_unpack_target(**kwargs_dict))

# Argument with lambda and defaults
lam_default = lambda x, y=10: x + y
print('arg lambda default 1', lam_default(5))
print('arg lambda default 2', lam_default(5, 20))

# Argument with nested calls
def arg_outer(x):
    def arg_inner(y):
        return x + y
    return arg_inner(10)
print('arg nested', arg_outer(5))

# Argument with recursion
def arg_recursive(n, acc=0):
    if n <= 0:
        return acc
    return arg_recursive(n - 1, acc + n)
print('arg recursive', arg_recursive(10))

print('arguments final2 done')

print('arg extra 1', arg_final_1(10, 20, 30))
print('arg extra 2', arg_final_2(10, 20, c=30))
print('arg extra 3', arg_final_3(1, 2, 3, 4, 5, 6, 7, 8, 9, 10))
print('arg extra 4', arg_final_4(a=1, b=2, c=3, d=4, e=5))
print('arg extra 5', arg_final_5(1, 2, 3, c=4, d=5, e=6, f=7, g=8))
print('arg extra 6', arg_final_6())
print('arg extra 7', arg_final_7(99))
print('arg extra 8', arg_final_8(100, 200))
print('arg extra 9', arg_unpack_target(*[5, 6, 7, 8]))
print('arg extra 10', arg_unpack_target(**{'a': 5, 'b': 6, 'c': 7, 'd': 8}))
print('arg extra 11', lam_default(100))
print('arg extra 12', arg_recursive(20))
print('arguments final3 done')
