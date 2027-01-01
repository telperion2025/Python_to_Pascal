def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# function basics
def simple():
    return 42
print('simple', simple())

def add(a, b):
    return a + b
print('add', add(1, 2))

def greet(name='World'):
    return f'Hello {name}'
print('default', greet())
print('custom', greet('Alice'))

# function attributes
print('name', simple.__name__)
print('qualname', simple.__qualname__)
print('doc', simple.__doc__)
print('module', simple.__module__)
print('defaults', greet.__defaults__)
print('code name', simple.__code__.co_name)
print('code argcount', add.__code__.co_argcount)
print('code varnames', add.__code__.co_varnames)

# function with docstring
def documented():
    '''This is a docstring.'''
    return 1
print('docstring', documented.__doc__)

# lambda
sq = lambda x: x * x
print('lambda', sq(5))
print('lambda name', sq.__name__)

# nested functions
def outer():
    x = 10
    def inner():
        return x
    return inner
f = outer()
print('closure', f())

# function as argument
def apply(fn, x):
    return fn(x)
print('apply', apply(lambda x: x + 1, 5))
print('apply named', apply(add, 3) if False else apply(lambda x: x * 2, 3))

# function returning function
def multiplier(n):
    def mul(x):
        return x * n
    return mul
double = multiplier(2)
triple = multiplier(3)
print('multiplier', double(5), triple(5))

# *args
def sum_all(*args):
    return sum(args)
print('args', sum_all(1, 2, 3))
print('args empty', sum_all())
print('args one', sum_all(5))

# **kwargs
def show_kwargs(**kwargs):
    return sorted(kwargs.items())
print('kwargs', show_kwargs(a=1, b=2))
print('kwargs empty', show_kwargs())

# *args and **kwargs
def full(a, b=0, *args, **kwargs):
    return (a, b, args, sorted(kwargs.items()))
print('full', full(1))
print('full2', full(1, 2))
print('full3', full(1, 2, 3, 4))
print('full4', full(1, 2, 3, x=10, y=20))

# keyword-only args
def kwonly(a, *, b, c=0):
    return (a, b, c)
print('kwonly', kwonly(1, b=2))
print('kwonly2', kwonly(1, b=2, c=3))
err('kwonly missing', kwonly, 1)
err('kwonly positional', kwonly, 1, 2)

# positional-only args (3.8+)
def posonly(a, b, /, c):
    return (a, b, c)
print('posonly', posonly(1, 2, 3))
print('posonly kw', posonly(1, 2, c=3))
err('posonly kw err', posonly, a=1, b=2, c=3)

# function call errors
err('too few', add, 1)
err('too many', add, 1, 2, 3)
err('unexpected kw', add, 1, 2, c=3)
err('duplicate', add, 1, a=2)

# default evaluation
def append_to(element, target=None):
    if target is None:
        target = []
    target.append(element)
    return target
print('default none', append_to(1))
print('default none2', append_to(2))

# mutable default (gotcha)
def bad_append(element, target=[]):
    target.append(element)
    return target
print('bad default 1', bad_append(1))
print('bad default 2', bad_append(2))

# function annotations
def annotated(a: int, b: str = 'x') -> bool:
    return True
print('annotations', annotated.__annotations__)

# function dict
print('dict keys', sorted(simple.__dict__.keys()))

# function set attribute
simple.custom = 42
print('custom attr', simple.custom)

# del function attribute
del simple.custom
print('after del', hasattr(simple, 'custom'))

# function comparison
print('eq self', simple == simple)
print('ne other', simple == add)
print('is self', simple is simple)

# function hash
print('hash eq', hash(simple) == hash(simple))

# function bool
print('bool', bool(simple))

# function repr (avoid address)
print('repr type', type(repr(simple)).__name__)

# callable
print('callable func', callable(simple))
print('callable int', callable(42))
print('callable class', callable(int))

# function with *args unpacking
def foo(a, b, c):
    return (a, b, c)
args = (1, 2, 3)
print('unpack args', foo(*args))
kwargs = {'a': 1, 'b': 2, 'c': 3}
print('unpack kwargs', foo(**kwargs))

# mixed unpacking
def bar(a, b, c=0, d=0):
    return (a, b, c, d)
print('mixed unpack', bar(*[1, 2], **{'d': 4}))

# function with / and *
def mixed_params(a, /, b, *, c):
    return (a, b, c)
print('mixed params', mixed_params(1, 2, c=3))
err('mixed params err1', mixed_params, a=1, b=2, c=3)
err('mixed params err2', mixed_params, 1, 2, 3)

# recursion
def factorial(n):
    if n <= 1:
        return 1
    return n * factorial(n - 1)
print('factorial', factorial(5))

# mutual recursion
def is_even(n):
    if n == 0:
        return True
    return is_odd(n - 1)
def is_odd(n):
    if n == 0:
        return False
    return is_even(n - 1)
print('mutual even', is_even(4))
print('mutual odd', is_odd(4))

# function with global
counter = 0
def increment():
    global counter
    counter += 1
    return counter
print('global 1', increment())
print('global 2', increment())

# function with nonlocal
def make_counter():
    count = 0
    def inc():
        nonlocal count
        count += 1
        return count
    return inc
c = make_counter()
print('nonlocal 1', c())
print('nonlocal 2', c())

# function error messages
def err_func(a, b):
    pass
err('missing arg', err_func, 1)
err('extra arg', err_func, 1, 2, 3)
err('wrong kw', err_func, 1, 2, c=3)
err('dup arg', err_func, 1, a=2, b=3)

# function with too many levels
def deep(n):
    if n == 0:
        return 0
    return deep(n - 1) + 1
print('deep', deep(10))

# function as dict value
funcs = {'add': add, 'sq': sq}
print('func dict', funcs['add'](1, 2))
print('func dict2', funcs['sq'](4))

# function in list
func_list = [add, sq, simple]
print('func list', func_list[0](1, 2))
print('func list2', func_list[1](3))
print('func list3', func_list[2]())

# map with function
print('map func', list(map(add, [1, 2], [10, 20])))

# filter with function
print('filter func', list(filter(lambda x: x > 2, [1, 2, 3, 4])))

# sorted with function
print('sorted func', sorted(['a', 'bbb', 'cc'], key=len))

# function composition
def compose(f, g):
    def h(x):
        return f(g(x))
    return h
inc = lambda x: x + 1
dbl = lambda x: x * 2
inc_then_dbl = compose(dbl, inc)
print('compose', inc_then_dbl(5))

# partial application (manual)
def partial(fn, *fixed_args):
    def wrapper(*args, **kwargs):
        return fn(*fixed_args, *args, **kwargs)
    return wrapper
add5 = partial(add, 5)
print('partial', add5(3))

# function with variable scope
x = 'global'
def scope_test():
    x = 'local'
    return x
print('scope', scope_test())
print('scope global', x)

# function modifying global list
global_list = []
def add_to_global(x):
    global_list.append(x)
add_to_global(1)
add_to_global(2)
print('global list', global_list)

# function default with function call
def get_default():
    return []
def with_call_default(x, target=get_default()):
    target.append(x)
    return target
print('call default 1', with_call_default(1))
print('call default 2', with_call_default(2))

# function __call__
class Callable:
    def __call__(self, x):
        return x * 2
c = Callable()
print('callable class', c(5))
print('callable check', callable(c))

# function with __name__ override
def original():
    pass
original.__name__ = 'renamed'
print('renamed', original.__name__)

# function __qualname__
def outer_q():
    def inner_q():
        pass
    return inner_q
iq = outer_q()
print('qualname', iq.__qualname__)

# function __module__
print('module name', simple.__module__)

# function __doc__ None
def no_doc():
    pass
print('no doc', no_doc.__doc__)

# function __annotations__ empty
def no_annot(a, b):
    return a + b
print('no annot', no_annot.__annotations__)

# function __defaults__ None
def no_defaults(a, b):
    return a + b
print('no defaults', no_defaults.__defaults__)

# function __kwdefaults__
def kw_defaults(a, *, b=1, c=2):
    return (a, b, c)
print('kwdefaults', kw_defaults.__kwdefaults__)

# function __code__ attributes
code = add.__code__
print('code argcount', code.co_argcount)
print('code posonlyargcount', code.co_posonlyargcount)
print('code kwonlyargcount', code.co_kwonlyargcount)
print('code nlocals', code.co_nlocals)
print('code flags', code.co_flags)
print('code firstlineno', code.co_firstlineno)
print('code name', code.co_name)
print('code varnames', code.co_varnames)
print('code freevars', code.co_freevars)
print('code cellvars', code.co_cellvars)

# function with closure vars
def make_adder(n):
    def adder(x):
        return x + n
    return adder
adder5 = make_adder(5)
print('closure freevars', adder5.__code__.co_freevars)
print('closure cellvars', make_adder.__code__.co_cellvars)

# function final
print('final simple', simple())
print('final add', add(10, 20))
print('final greet', greet('Bob'))
# more function tests
def concat(a, b, sep=' '):
    return sep.join([str(a), str(b)])
print('concat default', concat(1, 2))
print('concat custom', concat(1, 2, '-'))

# function with *args and default
def flexible(a, b=0, *args):
    return (a, b, args)
print('flex 1', flexible(1))
print('flex 2', flexible(1, 2))
print('flex 3', flexible(1, 2, 3, 4))

# function with **kwargs and default
def flexible2(a, b=0, **kwargs):
    return (a, b, sorted(kwargs.items()))
print('flex2 1', flexible2(1))
print('flex2 2', flexible2(1, 2))
print('flex2 3', flexible2(1, 2, x=10, y=20))

# function returning multiple values
def minmax(numbers):
    return min(numbers), max(numbers)
lo, hi = minmax([3, 1, 4, 1, 5])
print('minmax', lo, hi)

# function with tuple unpacking in params (not allowed in py3)
# but can use single param and unpack inside
def unpack_inside(pair):
    a, b = pair
    return a + b
print('unpack inside', unpack_inside((3, 4)))

# function as decorator (manual)
def my_decorator(fn):
    def wrapper(*args, **kwargs):
        return fn(*args, **kwargs) * 2
    return wrapper
@my_decorator
def get_value():
    return 21
print('decorator', get_value())

# function with multiple decorators
def dec1(fn):
    def w(*a, **k):
        return fn(*a, **k) + 1
    return w
def dec2(fn):
    def w(*a, **k):
        return fn(*a, **k) * 2
    return w
@dec1
@dec2
def base_val():
    return 10
print('multi decorators', base_val())

# function attributes modification
def attr_func():
    return 1
attr_func.custom = 'value'
attr_func.another = 42
print('func attrs', attr_func.custom, attr_func.another)
print('func dict', sorted(attr_func.__dict__.keys()))

# del function attribute
del attr_func.custom
print('after del attr', hasattr(attr_func, 'custom'))
print('after del dict', sorted(attr_func.__dict__.keys()))

# function __qualname__ with nesting
def level1():
    def level2():
        def level3():
            pass
        return level3
    return level2
l3 = level1()()
print('deep qualname', l3.__qualname__)

# function __module__ in different context
print('module main', attr_func.__module__)

# function code object attributes
def sample(a, b, *args, c, **kwargs):
    x = a + b
    return x
code = sample.__code__
print('code argcount', code.co_argcount)
print('code posonly', code.co_posonlyargcount)
print('code kwonly', code.co_kwonlyargcount)
print('code flags', code.co_flags)
print('code stacksize', code.co_stacksize)
print('code nlocals', code.co_nlocals)
print('code name', code.co_name)
print('code qualname', code.co_qualname)
print('code varnames', code.co_varnames)
print('code freevars', code.co_freevars)
print('code cellvars', code.co_cellvars)
print('code consts len', len(code.co_consts))
print('code names', code.co_names)

# function with __annotations__
def annotated_func(a: int, b: str, c: float = 1.0) -> bool:
    return True
print('annot keys', sorted(annotated_func.__annotations__.keys()))
print('annot a', annotated_func.__annotations__['a'].__name__)
print('annot return', annotated_func.__annotations__['return'].__name__)

# function with string annotations
def str_annot(a: 'int', b: 'str') -> 'bool':
    return True
print('str annot a', str_annot.__annotations__['a'])

# function __type_params__ (3.12+)
def generic_func(a):
    return a
print('type params', hasattr(generic_func, '__type_params__'))

# function __defaults__ with multiple
def multi_defaults(a, b=1, c=2, d=3):
    return (a, b, c, d)
print('multi defaults', multi_defaults.__defaults__)

# function __kwdefaults__
def kw_defaults_func(a, *, x=10, y=20):
    return (a, x, y)
print('kw defaults', kw_defaults_func.__kwdefaults__)

# function with no defaults
def no_def(a, b):
    return a + b
print('no defaults val', no_def.__defaults__)
print('no kwdefaults val', no_def.__kwdefaults__)

# function call with all arg types
def all_args(a, /, b, *args, c, d=0, **kwargs):
    return (a, b, args, c, d, sorted(kwargs.items()))
print('all args 1', all_args(1, 2, c=3))
print('all args 2', all_args(1, 2, 4, 5, c=3))
print('all args 3', all_args(1, 2, 4, 5, c=3, d=6))
print('all args 4', all_args(1, 2, 4, 5, c=3, d=6, e=7))

# function recursion depth
def count_down(n):
    if n <= 0:
        return 'done'
    return count_down(n - 1)
print('recursion', count_down(5))

# function with mutable default (demonstration)
def mutable_default(x, lst=[]):
    lst.append(x)
    return lst
print('mutable 1', mutable_default(1))
print('mutable 2', mutable_default(2))
print('mutable 3', mutable_default(3, []))

# function with None sentinel
def none_sentinel(x, lst=None):
    if lst is None:
        lst = []
    lst.append(x)
    return lst
print('none 1', none_sentinel(1))
print('none 2', none_sentinel(2))

# function identity
print('func identity', attr_func is attr_func)
print('func eq', attr_func == attr_func)

# function hash consistency
print('func hash', hash(attr_func) == hash(attr_func))

# function bool
print('func bool', bool(attr_func))

# function in boolean context
if attr_func:
    print('func truthy', True)

# function as dict key
func_dict = {attr_func: 'value'}
print('func dict key', func_dict[attr_func])

# function in set
func_set = {attr_func, no_def}
print('func set len', len(func_set))

# function sorted (by name)
funcs_to_sort = [no_def, attr_func]
print('func sorted', [f.__name__ for f in sorted(funcs_to_sort, key=lambda f: f.__name__)])

# function final tests
def final_func(x, y=0, *args, z, **kwargs):
    return (x, y, args, z, sorted(kwargs.items()))
print('final 1', final_func(1, z=2))
print('final 2', final_func(1, 3, z=2))
print('final 3', final_func(1, 3, 4, 5, z=2))
print('final 4', final_func(1, 3, 4, 5, z=2, a=10, b=20))
