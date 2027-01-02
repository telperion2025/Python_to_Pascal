import functools
print('functools name', functools.__name__)
print('functools partial type', type(functools.partial).__name__)
print('functools reduce type', type(functools.reduce).__name__)
print('functools lru_cache type', type(functools.lru_cache).__name__)
print('functools cache type', type(functools.cache).__name__)
print('functools cached_property type', type(functools.cached_property).__name__)
print('functools total_ordering type', type(functools.total_ordering).__name__)
print('functools cmp_to_key type', type(functools.cmp_to_key).__name__)
print('functools singledispatch type', type(functools.singledispatch).__name__)
print('functools singledispatchmethod type', type(functools.singledispatchmethod).__name__)
print('functools wraps type', type(functools.wraps).__name__)
print('functools update_wrapper type', type(functools.update_wrapper).__name__)
def add(a, b):
    return a + b
p = functools.partial(add, 1)
print('functools partial call', p(2))
print('functools partial func', p.func.__name__)
print('functools partial args', p.args)
print('functools reduce sum', functools.reduce(lambda a,b: a+b, [1,2,3,4]))
print('functools reduce init', functools.reduce(lambda a,b: a+b, [1,2,3], 10))
@functools.lru_cache(maxsize=8)
def fib(n):
    if n < 2:
        return n
    return fib(n-1) + fib(n-2)
print('functools lru fib', fib(10))
print('functools lru info', fib.cache_info())
print('functools lru hits', fib.cache_info().hits >= 0)
fib.cache_clear()
print('functools lru cleared', fib.cache_info().currsize)
@functools.cache
def fact(n):
    return 1 if n <= 1 else n * fact(n-1)
print('functools cache fact', fact(5))
print('functools cache info', fact.cache_info())
def my_decorator(f):
    @functools.wraps(f)
    def wrapper(*args, **kwargs):
        return f(*args, **kwargs)
    return wrapper
@my_decorator
def my_func():
    '''docstring'''
    pass
print('functools wraps name', my_func.__name__)
print('functools wraps doc', my_func.__doc__)
@functools.total_ordering
class Cmp:
    def __init__(self, v):
        self.v = v
    def __eq__(self, other):
        return self.v == other.v
    def __lt__(self, other):
        return self.v < other.v
print('functools ordering lt', Cmp(1) < Cmp(2))
print('functools ordering le', Cmp(1) <= Cmp(2))
print('functools ordering gt', Cmp(2) > Cmp(1))
print('functools ordering ge', Cmp(2) >= Cmp(1))
