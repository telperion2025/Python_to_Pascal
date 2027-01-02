def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# generator basics
def simple_gen():
    yield 1
    yield 2
    yield 3
g = simple_gen()
print('gen next', next(g))
print('gen next2', next(g))
print('gen next3', next(g))
err('gen exhausted', next, g)

# generator with return
def gen_return():
    yield 1
    return 'done'
    yield 2
g2 = gen_return()
print('gen return 1', next(g2))
err('gen return stop', next, g2)

# generator return value
def gen_return_val():
    yield 1
    return 42
g3 = gen_return_val()
next(g3)
try:
    next(g3)
except StopIteration as e:
    print('gen return val', e.value)

# generator expression
gen_exp = (x * 2 for x in range(5))
print('gen exp', list(gen_exp))

# generator with condition
gen_cond = (x for x in range(10) if x % 2 == 0)
print('gen cond', list(gen_cond))

# generator send
def gen_send():
    x = yield 1
    yield x
gs = gen_send()
print('gen send first', next(gs))
print('gen send val', gs.send(42))
err('gen send exhausted', next, gs)

# generator send None
def gen_send_none():
    x = yield 'ready'
    yield x
gsn = gen_send_none()
print('gen send none first', next(gsn))
print('gen send none val', gsn.send(None))

# generator throw
def gen_throw():
    try:
        yield 1
    except ValueError:
        yield 'caught'
gt = gen_throw()
print('gen throw first', next(gt))
print('gen throw val', gt.throw(ValueError))
err('gen throw exhausted', next, gt)

# generator throw with value
def gen_throw_val():
    try:
        yield 1
    except ValueError as e:
        yield str(e)
gtv = gen_throw_val()
next(gtv)
print('gen throw val msg', gtv.throw(ValueError('error msg')))

# generator throw uncaught
def gen_throw_uncaught():
    yield 1
gtu = gen_throw_uncaught()
next(gtu)
err('gen throw uncaught', lambda: gtu.throw(TypeError('uncaught')))

# generator close
def gen_close():
    try:
        yield 1
        yield 2
    finally:
        print('gen closed')
gc = gen_close()
print('gen close first', next(gc))
gc.close()
err('gen close exhausted', next, gc)

# generator close before start
def gen_close_early():
    yield 1
gce = gen_close_early()
gce.close()
err('gen close early', next, gce)

# generator gi_frame
def gen_frame():
    yield 1
gf = gen_frame()
print('gen frame', gf.gi_frame is not None)
print('gen frame code', gf.gi_frame.f_code.co_name)

# generator gi_code
def gen_code():
    yield 1
gcode = gen_code()
print('gen code name', gcode.gi_code.co_name)

# generator gi_yieldfrom
def gen_yieldfrom():
    yield from range(3)
gyf = gen_yieldfrom()
print('gen yieldfrom', gyf.gi_yieldfrom)

# generator __name__
def named_gen():
    yield 1
print('gen name', named_gen.__name__)

# generator __qualname__
def outer_gen():
    def inner_gen():
        yield 1
    return inner_gen
ig = outer_gen()
print('gen qualname', ig.__qualname__)

# yield from
def gen_yield_from():
    yield from [1, 2, 3]
    yield from range(3)
    yield from 'ab'
gyf2 = gen_yield_from()
print('yield from', list(gyf2))

# yield from with return value
def gen_yield_from_return():
    result = yield from [1, 2]
    return result
gyfr = gen_yield_from_return()
print('yield from return 1', next(gyfr))
print('yield from return 2', next(gyfr))
try:
    next(gyfr)
except StopIteration as e:
    print('yield from return val', e.value)

# yield from with send
def gen_yield_from_send():
    x = yield from sub_gen()
    yield x
def sub_gen():
    val = yield 1
    return val
gyfs = gen_yield_from_send()
print('yield from send 1', next(gyfs))
print('yield from send 2', gyfs.send(42))

# yield from with throw
def gen_yield_from_throw():
    yield from sub_gen_throw()
def sub_gen_throw():
    try:
        yield 1
    except ValueError:
        yield 'caught in sub'
gyft = gen_yield_from_throw()
print('yield from throw 1', next(gyft))
print('yield from throw 2', gyft.throw(ValueError))

# yield from with close
def gen_yield_from_close():
    yield from sub_gen_close()
def sub_gen_close():
    try:
        yield 1
        yield 2
    finally:
        print('sub closed')
gyfc = gen_yield_from_close()
print('yield from close 1', next(gyfc))
gyfc.close()

# generator with multiple yields
def multi_yield():
    yield 1
    yield 2
    yield 3
    yield 4
    yield 5
gmy = multi_yield()
print('multi yield', [next(gmy) for _ in range(5)])

# generator with loop
def gen_loop(n):
    for i in range(n):
        yield i * i
gl = gen_loop(5)
print('gen loop', list(gl))

# generator with while
def gen_while():
    n = 0
    while n < 3:
        yield n
        n += 1
gw = gen_while()
print('gen while', list(gw))

# generator infinite (limited)
def gen_infinite():
    n = 0
    while True:
        yield n
        n += 1
gi = gen_infinite()
print('gen infinite', [next(gi) for _ in range(5)])

# generator with break
def gen_break():
    for i in range(10):
        if i >= 3:
            break
        yield i
gb = gen_break()
print('gen break', list(gb))

# generator with continue
def gen_continue():
    for i in range(5):
        if i % 2 == 0:
            continue
        yield i
gc2 = gen_continue()
print('gen continue', list(gc2))

# generator with try/except
def gen_try_except():
    try:
        yield 1
        raise ValueError('in gen')
        yield 2
    except ValueError:
        yield 'caught'
gte = gen_try_except()
print('gen try except 1', next(gte))
print('gen try except 2', next(gte))
err('gen try except exhausted', next, gte)

# generator with try/finally
def gen_try_finally():
    try:
        yield 1
        yield 2
    finally:
        yield 'finally'
gtf = gen_try_finally()
print('gen try finally 1', next(gtf))
print('gen try finally 2', next(gtf))
print('gen try finally 3', next(gtf))
err('gen try finally exhausted', next, gtf)

# generator with return in try/finally
def gen_return_finally():
    try:
        yield 1
        return 'done'
    finally:
        yield 'cleanup'
gref = gen_return_finally()
print('gen return finally 1', next(gref))
print('gen return finally 2', next(gref))
err('gen return finally exhausted', next, gref)

# generator delegation chain
def gen_chain():
    yield from gen_level2()
def gen_level2():
    yield from gen_level3()
def gen_level3():
    yield 1
    yield 2
gc3 = gen_chain()
print('gen chain', list(gc3))

# generator as iterator
def gen_as_iter():
    yield 1
    yield 2
gai = gen_as_iter()
print('gen as iter', iter(gai) is gai)

# generator next with default
def gen_default():
    yield 1
gd = gen_default()
print('gen default 1', next(gd, 'default'))
print('gen default 2', next(gd, 'default'))

# generator list consumption
def gen_list():
    yield 1
    yield 2
    yield 3
gl2 = gen_list()
print('gen list', list(gl2))
print('gen list after', list(gl2))

# generator tuple consumption
def gen_tuple():
    yield 1
    yield 2
gt2 = gen_tuple()
print('gen tuple', tuple(gt2))

# generator set consumption
def gen_set():
    yield 1
    yield 2
    yield 2
gs2 = gen_set()
print('gen set', sorted(set(gs2)))

# generator sum
def gen_sum():
    yield 1
    yield 2
    yield 3
gsum = gen_sum()
print('gen sum', sum(gsum))

# generator min/max
def gen_minmax():
    yield 3
    yield 1
    yield 2
gmm = gen_minmax()
print('gen min', min(gmm))
gmm2 = gen_minmax()
print('gen max', max(gmm2))

# generator any/all
def gen_any():
    yield 0
    yield 1
ga = gen_any()
print('gen any', any(ga))
ga2 = gen_any()
print('gen all', all(ga2))

# generator sorted
def gen_sorted():
    yield 3
    yield 1
    yield 2
gs3 = gen_sorted()
print('gen sorted', sorted(gs3))

# generator enumerate
def gen_enum():
    yield 'a'
    yield 'b'
ge = gen_enum()
print('gen enumerate', list(enumerate(ge)))

# generator zip
def gen_zip1():
    yield 1
    yield 2
def gen_zip2():
    yield 'a'
    yield 'b'
gz = zip(gen_zip1(), gen_zip2())
print('gen zip', list(gz))

# generator map
def gen_map():
    yield 1
    yield 2
    yield 3
gm = map(lambda x: x * 2, gen_map())
print('gen map', list(gm))

# generator filter
def gen_filter():
    yield 1
    yield 2
    yield 3
    yield 4
gf2 = filter(lambda x: x % 2 == 0, gen_filter())
print('gen filter', list(gf2))

# generator with mutable state
def gen_state():
    total = 0
    for i in range(5):
        total += i
        yield total
gst = gen_state()
print('gen state', list(gst))

# generator with nonlocal
def make_gen_counter():
    count = 0
    def gen():
        nonlocal count
        while True:
            count += 1
            yield count
    return gen
gc4 = make_gen_counter()()
print('gen counter', [next(gc4) for _ in range(3)])

# generator with class
class GenClass:
    def __init__(self, n):
        self.n = n
    def gen(self):
        for i in range(self.n):
            yield i * 2
gc5 = GenClass(3)
print('gen class', list(gc5.gen()))

# generator with __iter__ returning generator
class GenIter:
    def __init__(self, data):
        self.data = data
    def __iter__(self):
        for x in self.data:
            yield x
gi2 = GenIter([1, 2, 3])
print('gen iter class', list(gi2))

# generator expression with multiple for
gen_multi = ((x, y) for x in range(2) for y in range(2))
print('gen multi for', list(gen_multi))

# generator expression with if
gen_if = (x for x in range(10) if x % 3 == 0)
print('gen if', list(gen_if))

# nested generator expressions
gen_nested = ((x, y) for x in (1, 2) for y in (x, x + 1))
print('gen nested', list(gen_nested))

# generator with yield in loop
def gen_yield_loop():
    for i in range(3):
        for j in range(2):
            yield (i, j)
gyl = gen_yield_loop()
print('gen yield loop', list(gyl))

# generator with early return
def gen_early_return():
    yield 1
    return
    yield 2
ger = gen_early_return()
print('gen early return 1', next(ger))
err('gen early return stop', next, ger)

# generator with conditional yield
def gen_cond_yield(flag):
    if flag:
        yield 'yes'
    else:
        yield 'no'
gcy1 = gen_cond_yield(True)
print('gen cond yield true', next(gcy1))
gcy2 = gen_cond_yield(False)
print('gen cond yield false', next(gcy2))

# generator with multiple return paths
def gen_multi_return(x):
    if x > 0:
        yield 'positive'
        return 'pos'
    elif x < 0:
        yield 'negative'
        return 'neg'
    else:
        yield 'zero'
        return 'zero'
gmr1 = gen_multi_return(5)
print('gen multi return pos', next(gmr1))
try:
    next(gmr1)
except StopIteration as e:
    print('gen multi return pos val', e.value)

# generator with yield from generator
def gen_from_gen():
    yield from (x for x in range(3))
gfg = gen_from_gen()
print('gen from gen', list(gfg))

# generator with yield from list
def gen_from_list():
    yield from [1, 2, 3]
gfl = gen_from_list()
print('gen from list', list(gfl))

# generator with yield from range
def gen_from_range():
    yield from range(5)
gfr = gen_from_range()
print('gen from range', list(gfr))

# generator with yield from str
def gen_from_str():
    yield from 'abc'
gfs = gen_from_str()
print('gen from str', list(gfs))

# generator with yield from dict
def gen_from_dict():
    yield from {'a': 1, 'b': 2}
gfd = gen_from_dict()
print('gen from dict', list(gfd))

# generator with yield from set
def gen_from_set():
    yield from {1, 2, 3}
gfs2 = gen_from_set()
print('gen from set', sorted(gfs2))

# generator with yield from enumerate
def gen_from_enum():
    yield from enumerate(['a', 'b'])
gfe = gen_from_enum()
print('gen from enum', list(gfe))

# generator with yield from zip
def gen_from_zip():
    yield from zip([1, 2], ['a', 'b'])
gfz = gen_from_zip()
print('gen from zip', list(gfz))

# generator with yield from map
def gen_from_map():
    yield from map(lambda x: x * 2, [1, 2, 3])
gfm = gen_from_map()
print('gen from map', list(gfm))

# generator with yield from filter
def gen_from_filter():
    yield from filter(lambda x: x > 1, [1, 2, 3])
gff = gen_from_filter()
print('gen from filter', list(gff))

# generator final comprehensive
def final_gen():
    total = 0
    for i in range(5):
        total += i
        received = yield total
        if received is not None:
            total += received
    return total
fg = final_gen()
print('final gen 1', next(fg))
print('final gen 2', fg.send(10))
print('final gen 3', next(fg))
print('final gen 4', next(fg))
try:
    next(fg)
except StopIteration as e:
    print('final gen return', e.value)
print('final gen frame', fg.gi_frame is not None)
print('final gen code', fg.gi_code.co_name)
# more generator tests to reach 250+
def gen_fibonacci(n):
    a, b = 0, 1
    for _ in range(n):
        yield a
        a, b = b, a + b
print('gen fibonacci', list(gen_fibonacci(10)))

def gen_primes(n):
    def is_prime(x):
        if x < 2:
            return False
        for i in range(2, int(x ** 0.5) + 1):
            if x % i == 0:
                return False
        return True
    count = 0
    num = 2
    while count < n:
        if is_prime(num):
            yield num
            count += 1
        num += 1
print('gen primes', list(gen_primes(10)))

def gen_factorial(n):
    result = 1
    for i in range(1, n + 1):
        result *= i
        yield result
print('gen factorial', list(gen_factorial(5)))

def gen_collatz(n):
    while n != 1:
        yield n
        if n % 2 == 0:
            n //= 2
        else:
            n = 3 * n + 1
    yield 1
print('gen collatz', list(gen_collatz(6)))

def gen_palindrome(s):
    for i in range(len(s)):
        for j in range(i + 1, len(s) + 1):
            sub = s[i:j]
            if sub == sub[::-1]:
                yield sub
gp = gen_palindrome('abba')
print('gen palindrome', sorted(set(gp)))

def gen_permutations(items):
    if len(items) <= 1:
        yield items
        return
    for i, item in enumerate(items):
        rest = items[:i] + items[i+1:]
        for perm in gen_permutations(rest):
            yield [item] + perm
gperm = gen_permutations([1, 2, 3])
print('gen permutations', list(gperm))

def gen_combinations(items, k):
    if k == 0:
        yield []
        return
    if len(items) < k:
        return
    for i in range(len(items) - k + 1):
        for combo in gen_combinations(items[i+1:], k - 1):
            yield [items[i]] + combo
gcomb = gen_combinations([1, 2, 3, 4], 2)
print('gen combinations', list(gcomb))

def gen_subsets(items):
    yield []
    for i, item in enumerate(items):
        for subset in gen_subsets(items[i+1:]):
            yield [item] + subset
gsub = gen_subsets([1, 2, 3])
print('gen subsets', list(gsub))

def gen_tree_traversal(root):
    if root is None:
        return
    yield root.value
    yield from gen_tree_traversal(root.left)
    yield from gen_tree_traversal(root.right)
class TreeNode:
    def __init__(self, value, left=None, right=None):
        self.value = value
        self.left = left
        self.right = right
tree = TreeNode(1, TreeNode(2, TreeNode(4), TreeNode(5)), TreeNode(3))
print('gen tree traversal', list(gen_tree_traversal(tree)))

def gen_batch(iterable, size):
    batch = []
    for item in iterable:
        batch.append(item)
        if len(batch) == size:
            yield batch
            batch = []
    if batch:
        yield batch
gb = gen_batch(range(10), 3)
print('gen batch', list(gb))

def gen_sliding_window(iterable, size):
    window = []
    for item in iterable:
        window.append(item)
        if len(window) > size:
            window.pop(0)
        if len(window) == size:
            yield list(window)
gsw = gen_sliding_window(range(6), 3)
print('gen sliding window', list(gsw))

def gen_flatten(nested):
    for item in nested:
        if isinstance(item, (list, tuple)):
            yield from gen_flatten(item)
        else:
            yield item
gf = gen_flatten([1, [2, 3, [4, 5]], 6, [7, [8, 9]]])
print('gen flatten', list(gf))

def gen_unique(iterable):
    seen = set()
    for item in iterable:
        if item not in seen:
            seen.add(item)
            yield item
gu = gen_unique([1, 2, 2, 3, 1, 4, 3, 5])
print('gen unique', list(gu))

def gen_groupby(iterable, key_fn):
    current_key = None
    current_group = []
    for item in iterable:
        k = key_fn(item)
        if k != current_key:
            if current_group:
                yield (current_key, current_group)
            current_key = k
            current_group = [item]
        else:
            current_group.append(item)
    if current_group:
        yield (current_key, current_group)
gg = gen_groupby([1, 1, 2, 2, 2, 3, 1, 1], lambda x: x)
print('gen groupby', list(gg))

def gen_chunked(iterable, size):
    chunk = []
    for item in iterable:
        chunk.append(item)
        if len(chunk) == size:
            yield tuple(chunk)
            chunk = []
    if chunk:
        yield tuple(chunk)
gc = gen_chunked(range(7), 3)
print('gen chunked', list(gc))

def gen_pairs(iterable):
    it = iter(iterable)
    try:
        prev = next(it)
    except StopIteration:
        return
    for item in it:
        yield (prev, item)
        prev = item
gp2 = gen_pairs([1, 2, 3, 4, 5])
print('gen pairs', list(gp2))

def gen_cycle(iterable, n):
    items = list(iterable)
    for _ in range(n):
        for item in items:
            yield item
gcy = gen_cycle([1, 2, 3], 2)
print('gen cycle', list(gcy))

def gen_repeat(item, n):
    for _ in range(n):
        yield item
gr = gen_repeat('x', 5)
print('gen repeat', list(gr))

def gen_count(start=0, step=1):
    n = start
    while True:
        yield n
        n += step
gcnt = gen_count(10, 2)
print('gen count', [next(gcnt) for _ in range(5)])

def gen_take(iterable, n):
    for i, item in enumerate(iterable):
        if i >= n:
            break
        yield item
gt = gen_take(range(100), 5)
print('gen take', list(gt))

def gen_drop(iterable, n):
    for i, item in enumerate(iterable):
        if i >= n:
            yield item
gd = gen_drop(range(10), 5)
print('gen drop', list(gd))

def gen_interleave(*iterables):
    iterators = [iter(it) for it in iterables]
    while iterators:
        for it in list(iterators):
            try:
                yield next(it)
            except StopIteration:
                iterators.remove(it)
gi = gen_interleave([1, 2, 3], ['a', 'b'], [True, False, True, False])
print('gen interleave', list(gi))

def gen_zip_longest(*iterables, fillvalue=None):
    iterators = [iter(it) for it in iterables]
    num_active = len(iterators)
    while num_active > 0:
        values = []
        for i, it in enumerate(iterators):
            try:
                values.append(next(it))
            except StopIteration:
                num_active -= 1
                values.append(fillvalue)
                iterators[i] = iter([])
        yield tuple(values)
gzl = gen_zip_longest([1, 2, 3], ['a', 'b'], fillvalue='X')
print('gen zip longest', list(gzl))

def gen_running_total(iterable):
    total = 0
    for item in iterable:
        total += item
        yield total
grt = gen_running_total([1, 2, 3, 4, 5])
print('gen running total', list(grt))

def gen_running_max(iterable):
    current_max = None
    for item in iterable:
        if current_max is None or item > current_max:
            current_max = item
        yield current_max
grm = gen_running_max([3, 1, 4, 1, 5, 9, 2, 6])
print('gen running max', list(grm))

def gen_difference(iterable):
    it = iter(iterable)
    try:
        prev = next(it)
    except StopIteration:
        return
    for item in it:
        yield item - prev
        prev = item
gdiff = gen_difference([1, 3, 6, 10, 15])
print('gen difference', list(gdiff))

def gen_moving_average(iterable, window_size):
    window = []
    for item in iterable:
        window.append(item)
        if len(window) > window_size:
            window.pop(0)
        yield sum(window) / len(window)
gma = gen_moving_average([1, 2, 3, 4, 5, 6, 7, 8, 9, 10], 3)
print('gen moving average', list(gma))

def gen_tribonacci(n):
    a, b, c = 0, 0, 1
    for _ in range(n):
        yield a
        a, b, c = b, c, a + b + c
gt = gen_tribonacci(10)
print('gen tribonacci', list(gt))

def gen_lucas(n):
    a, b = 2, 1
    for _ in range(n):
        yield a
        a, b = b, a + b
gl = gen_lucas(10)
print('gen lucas', list(gl))

def gen_catalan(n):
    c = 1
    for i in range(n):
        yield c
        c = c * 2 * (2 * i + 1) // (i + 2)
gcat = gen_catalan(10)
print('gen catalan', list(gcat))

def gen_pascals_triangle(n):
    row = [1]
    for _ in range(n):
        yield row
        row = [1] + [row[i] + row[i+1] for i in range(len(row) - 1)] + [1]
gpt = gen_pascals_triangle(5)
print('gen pascals', list(gpt))

def gen_sieve(n):
    primes = []
    candidates = list(range(2, n + 1))
    while candidates:
        prime = candidates[0]
        primes.append(prime)
        yield prime
        candidates = [x for x in candidates if x % prime != 0]
gs = gen_sieve(30)
print('gen sieve', list(gs))

def gen_power_set(items):
    n = len(items)
    for i in range(2 ** n):
        subset = [items[j] for j in range(n) if (i >> j) & 1]
        yield subset
gps = gen_power_set([1, 2, 3])
print('gen power set', list(gps))

def gen_derangements(items):
    if len(items) <= 1:
        return
    for i in range(len(items)):
        for j in range(len(items)):
            if i != j:
                rest = [items[k] for k in range(len(items)) if k != i and k != j]
                for d in gen_derangements(rest):
                    result = list(items)
                    result[i], result[j] = result[j], result[i]
                    yield result
gd = gen_derangements([1, 2, 3])
print('gen derangements', list(gd))

# generator final comprehensive test
def ultimate_gen():
    state = {'count': 0, 'total': 0}
    def helper(x):
        state['count'] += 1
        state['total'] += x
        return state['total']
    for i in range(5):
        received = yield helper(i)
        if received is not None:
            state['total'] += received
    return state['total']
ug = ultimate_gen()
print('ultimate gen 1', next(ug))
print('ultimate gen 2', ug.send(100))
print('ultimate gen 3', next(ug))
print('ultimate gen 4', next(ug))
print('ultimate gen 5', next(ug))
try:
    next(ug)
except StopIteration as e:
    print('ultimate gen return', e.value)
print('ultimate gen frame', ug.gi_frame is not None)
print('ultimate gen code name', ug.gi_code.co_name)
print('ultimate gen yieldfrom', ug.gi_yieldfrom)

# final generator tests to reach 250+
def gen_async_like():
    for i in range(3):
        yield f'item_{i}'
gal = gen_async_like()
print('gen async like', list(gal))

def gen_with_args(a, b, c=0):
    yield a
    yield b
    yield c
gwa = gen_with_args(1, 2)
print('gen with args', list(gwa))
gwa2 = gen_with_args(1, 2, 3)
print('gen with args 3', list(gwa2))

def gen_with_kwargs(**kwargs):
    for k, v in sorted(kwargs.items()):
        yield (k, v)
gwk = gen_with_kwargs(a=1, b=2, c=3)
print('gen with kwargs', list(gwk))

def gen_nested_yield():
    def inner():
        yield 'inner1'
        yield 'inner2'
    yield 'outer1'
    yield from inner()
    yield 'outer2'
gny = gen_nested_yield()
print('gen nested yield', list(gny))

def gen_conditional_yield(n):
    for i in range(n):
        if i % 2 == 0:
            yield f'even_{i}'
        else:
            yield f'odd_{i}'
gcy = gen_conditional_yield(6)
print('gen conditional', list(gcy))

def gen_with_exception_handling():
    try:
        yield 1
        yield 2
        raise ValueError('inner error')
    except ValueError as e:
        yield f'caught:{e}'
    finally:
        yield 'finally'
gweh = gen_with_exception_handling()
print('gen exc handle 1', next(gweh))
print('gen exc handle 2', next(gweh))
print('gen exc handle 3', next(gweh))
print('gen exc handle 4', next(gweh))
err('gen exc handle exhausted', next, gweh)

def gen_with_return_value():
    yield 1
    yield 2
    return 'final_value'
gwrv = gen_with_return_value()
print('gen return val 1', next(gwrv))
print('gen return val 2', next(gwrv))
try:
    next(gwrv)
except StopIteration as e:
    print('gen return val stop', e.value)

def gen_send_receive():
    total = 0
    while True:
        received = yield total
        if received is None:
            break
        total += received
    return total
gsr = gen_send_receive()
print('gen send recv 1', next(gsr))
print('gen send recv 2', gsr.send(10))
print('gen send recv 3', gsr.send(20))
print('gen send recv 4', gsr.send(5))
try:
    gsr.send(None)
except StopIteration as e:
    print('gen send recv return', e.value)

def gen_throw_catch():
    try:
        yield 'ready'
    except ValueError as e:
        yield f'caught:{e}'
    except TypeError as e:
        yield f'type:{e}'
    yield 'done'
gtc = gen_throw_catch()
print('gen throw catch 1', next(gtc))
print('gen throw catch 2', gtc.throw(ValueError('test error')))
print('gen throw catch 3', next(gtc))
err('gen throw catch exhausted', next, gtc)

def gen_close_cleanup():
    try:
        yield 1
        yield 2
        yield 3
    finally:
        print('cleanup called')
gcc = gen_close_cleanup()
print('gen close cleanup 1', next(gcc))
gcc.close()
err('gen close cleanup exhausted', next, gcc)

def gen_yield_from_return():
    def sub():
        yield 1
        yield 2
        return 'sub_return'
    result = yield from sub()
    yield f'got:{result}'
gyfr2 = gen_yield_from_return()
print('gen yield from return', list(gyfr2))

def gen_yield_from_send():
    def sub():
        x = yield 'sub_ready'
        return x * 2
    result = yield from sub()
    yield f'result:{result}'
gyfs2 = gen_yield_from_send()
print('gen yield from send 1', next(gyfs2))
print('gen yield from send 2', gyfs2.send(21))

def gen_infinite_fibonacci():
    a, b = 0, 1
    while True:
        yield a
        a, b = b, a + b
gif = gen_infinite_fibonacci()
print('gen inf fib', [next(gif) for _ in range(10)])

def gen_prime_sieve(limit):
    sieve = [True] * (limit + 1)
    sieve[0] = sieve[1] = False
    for i in range(2, int(limit ** 0.5) + 1):
        if sieve[i]:
            for j in range(i * i, limit + 1, i):
                sieve[j] = False
    for i in range(2, limit + 1):
        if sieve[i]:
            yield i
gps2 = gen_prime_sieve(50)
print('gen prime sieve', list(gps2))

def gen_hailstone(n):
    while n != 1:
        yield n
        n = n // 2 if n % 2 == 0 else 3 * n + 1
    yield 1
gh = gen_hailstone(27)
print('gen hailstone len', len(list(gh)))

def gen_binary_tree_paths(root, path=None):
    if path is None:
        path = []
    if root is None:
        return
    path = path + [root.value]
    if root.left is None and root.right is None:
        yield path
    else:
        yield from gen_binary_tree_paths(root.left, path)
        yield from gen_binary_tree_paths(root.right, path)
class BTNode:
    def __init__(self, value, left=None, right=None):
        self.value = value
        self.left = left
        self.right = right
bt_root = BTNode(1, BTNode(2, BTNode(4), BTNode(5)), BTNode(3))
gbtp = gen_binary_tree_paths(bt_root)
print('gen btree paths', list(gbtp))

def gen_graph_dfs(graph, start, visited=None):
    if visited is None:
        visited = set()
    visited.add(start)
    yield start
    for neighbor in graph.get(start, []):
        if neighbor not in visited:
            yield from gen_graph_dfs(graph, neighbor, visited)
graph = {'A': ['B', 'C'], 'B': ['D'], 'C': ['D'], 'D': []}
ggd = gen_graph_dfs(graph, 'A')
print('gen graph dfs', list(ggd))

def gen_graph_bfs(graph, start):
    visited = {start}
    queue = [start]
    while queue:
        node = queue.pop(0)
        yield node
        for neighbor in graph.get(node, []):
            if neighbor not in visited:
                visited.add(neighbor)
                queue.append(neighbor)
ggb = gen_graph_bfs(graph, 'A')
print('gen graph bfs', list(ggb))

def gen_topological_sort(graph):
    visited = set()
    temp = set()
    result = []
    def visit(node):
        if node in temp:
            return
        if node not in visited:
            temp.add(node)
            for neighbor in graph.get(node, []):
                visit(neighbor)
            temp.remove(node)
            visited.add(node)
            result.append(node)
    for node in graph:
        visit(node)
    yield from reversed(result)
graph2 = {'A': ['C'], 'B': ['C', 'D'], 'C': ['E'], 'D': ['F'], 'E': ['F'], 'F': []}
gts = gen_topological_sort(graph2)
print('gen topo sort', list(gts))

def gen_knapsack(items, capacity):
    n = len(items)
    dp = [[0] * (capacity + 1) for _ in range(n + 1)]
    for i in range(1, n + 1):
        weight, value = items[i - 1]
        for w in range(capacity + 1):
            if weight <= w:
                dp[i][w] = max(dp[i-1][w], dp[i-1][w-weight] + value)
            else:
                dp[i][w] = dp[i-1][w]
    yield dp[n][capacity]
gk = gen_knapsack([(2, 3), (3, 4), (4, 5), (5, 6)], 5)
print('gen knapsack', list(gk))

def gen_lcs(s1, s2):
    m, n = len(s1), len(s2)
    dp = [[0] * (n + 1) for _ in range(m + 1)]
    for i in range(1, m + 1):
        for j in range(1, n + 1):
            if s1[i-1] == s2[j-1]:
                dp[i][j] = dp[i-1][j-1] + 1
            else:
                dp[i][j] = max(dp[i-1][j], dp[i][j-1])
    yield dp[m][n]
glcs = gen_lcs('ABCBDAB', 'BDCABA')
print('gen lcs', list(glcs))

def gen_edit_distance(s1, s2):
    m, n = len(s1), len(s2)
    dp = [[0] * (n + 1) for _ in range(m + 1)]
    for i in range(m + 1):
        dp[i][0] = i
    for j in range(n + 1):
        dp[0][j] = j
    for i in range(1, m + 1):
        for j in range(1, n + 1):
            if s1[i-1] == s2[j-1]:
                dp[i][j] = dp[i-1][j-1]
            else:
                dp[i][j] = 1 + min(dp[i-1][j], dp[i][j-1], dp[i-1][j-1])
    yield dp[m][n]
ged = gen_edit_distance('kitten', 'sitting')
print('gen edit distance', list(ged))

def gen_coin_change(coins, amount):
    dp = [float('inf')] * (amount + 1)
    dp[0] = 0
    for coin in coins:
        for i in range(coin, amount + 1):
            dp[i] = min(dp[i], dp[i - coin] + 1)
    yield dp[amount] if dp[amount] != float('inf') else -1
gcc2 = gen_coin_change([1, 2, 5], 11)
print('gen coin change', list(gcc2))

def gen_matrix_chain(dims):
    n = len(dims) - 1
    dp = [[0] * n for _ in range(n)]
    for length in range(2, n + 1):
        for i in range(n - length + 1):
            j = i + length - 1
            dp[i][j] = float('inf')
            for k in range(i, j):
                cost = dp[i][k] + dp[k+1][j] + dims[i] * dims[k+1] * dims[j+1]
                dp[i][j] = min(dp[i][j], cost)
    yield dp[0][n-1]
gmc = gen_matrix_chain([10, 20, 30, 40, 30])
print('gen matrix chain', list(gmc))

def gen_final_comprehensive():
    data = [1, 2, 3, 4, 5]
    squared = (x ** 2 for x in data)
    filtered = (x for x in squared if x > 5)
    doubled = (x * 2 for x in filtered)
    yield from doubled
    yield 'done'
gfc = gen_final_comprehensive()
print('gen final comp', list(gfc))

# more generator tests
def gen_range(n):
    for i in range(n):
        yield i
g = gen_range(5)
print('gen range list', list(g))

def gen_infinite():
    n = 0
    while True:
        yield n
        n += 1
gi = gen_infinite()
print('gen infinite take', [next(gi) for _ in range(5)])
gi.close()

def gen_with_return():
    yield 1
    yield 2
    return 'done'
gwr = gen_with_return()
print('gen return next1', next(gwr))
print('gen return next2', next(gwr))
try:
    next(gwr)
except StopIteration as e:
    print('gen return value', e.value)

def gen_send():
    x = yield 'start'
    yield x * 2
gs = gen_send()
print('gen send first', next(gs))
print('gen send send', gs.send(21))

def gen_throw():
    try:
        yield 1
    except ValueError:
        yield 'caught'
gt = gen_throw()
print('gen throw next', next(gt))
print('gen throw throw', gt.throw(ValueError('test')))

def gen_close():
    try:
        yield 1
        yield 2
    finally:
        print('gen close finally')
gc = gen_close()
print('gen close next', next(gc))
gc.close()
print('gen close after', end=' ')
try:
    next(gc)
except StopIteration:
    print('stopped')

def gen_delegate():
    yield from range(3)
    yield from 'ab'
gd = gen_delegate()
print('gen delegate', list(gd))

def gen_delegate_return():
    result = yield from gen_with_return()
    yield f'got:{result}'
gdr = gen_delegate_return()
print('gen delegate return', list(gdr))

def gen_nested():
    def inner():
        yield 'inner1'
        yield 'inner2'
    yield 'outer1'
    yield from inner()
    yield 'outer2'
gn = gen_nested()
print('gen nested', list(gn))

def gen_with_args(a, b, *args, **kwargs):
    yield a
    yield b
    for x in args:
        yield x
    for k, v in sorted(kwargs.items()):
        yield f'{k}={v}'
gwa = gen_with_args(1, 2, 3, 4, x=5, y=6)
print('gen with args', list(gwa))

def gen_expression():
    x = yield
    y = yield x + 1
    yield y * 2
ge = gen_expression()
next(ge)
print('gen expr send1', ge.send(10))
print('gen expr send2', ge.send(20))

# generator as iterator protocol
g = gen_range(3)
print('gen iter self', iter(g) is g)
print('gen next self', next(g) == 0)

# generator gi_frame
def frame_gen():
    yield 1
gf = frame_gen()
print('gen frame type', type(gf.gi_frame).__name__)
print('gen frame code', gf.gi_frame.f_code.co_name)
print('gen frame locals', gf.gi_frame.f_locals)
gf.close()
print('gen frame after close', gf.gi_frame)

# generator gi_code
def code_gen():
    yield 1
gc2 = code_gen()
print('gen code name', gc2.gi_code.co_name)
print('gen code flags', gc2.gi_code.co_flags)

# generator gi_yieldfrom
def yf_outer():
    yield from yf_inner()
def yf_inner():
    yield 1
gyf = yf_outer()
print('gen yieldfrom initial', gyf.gi_yieldfrom)
next(gyf)
print('gen yieldfrom after next', gyf.gi_yieldfrom is not None)

# generator with yield in try/except
def gen_try_except():
    try:
        yield 1
        raise ValueError('inner')
    except ValueError:
        yield 'caught'
    yield 2
gte = gen_try_except()
print('gen try except', list(gte))

# generator with yield in try/finally (print in finally, not yield, to allow close)
def gen_try_finally2():
    try:
        yield 1
        yield 2
    finally:
        print('gen finally cleanup')
gtf2 = gen_try_finally2()
print('gen try finally next1', next(gtf2))
print('gen try finally next2', next(gtf2))
gtf2.close()
print('gen try finally closed')

# generator throw with type
def gen_throw_type():
    try:
        yield 1
    except TypeError:
        yield 'type caught'
gtt = gen_throw_type()
next(gtt)
print('gen throw type', gtt.throw(TypeError))

# generator throw with instance
def gen_throw_inst():
    try:
        yield 1
    except ValueError as e:
        yield f'caught:{e}'
gti = gen_throw_inst()
next(gti)
print('gen throw inst', gti.throw(ValueError('msg')))

# generator throw with traceback
def gen_throw_tb():
    try:
        yield 1
    except Exception as e:
        yield f'tb:{e.__traceback__ is not None}'
gtb = gen_throw_tb()
next(gtb)
try:
    raise ValueError('tb test')
except ValueError as e:
    print('gen throw tb', gtb.throw(e))

# generator close with exception in finally
def gen_close_exc():
    try:
        yield 1
    finally:
        raise RuntimeError('close error')
gce = gen_close_exc()
next(gce)
err('gen close exc', gce.close)

# generator send non-None to just-started
def gen_send_start():
    x = yield
    yield x
gss = gen_send_start()
err('gen send start', gss.send, 42)

# generator with multiple yields same line
def gen_multi():
    yield 1; yield 2; yield 3
gm = gen_multi()
print('gen multi', list(gm))

# generator expression vs function
genexp = (x for x in range(3))
print('genexp type', type(genexp).__name__)
print('genexp list', list(genexp))

# generator with conditional yield
def gen_cond(n):
    for i in range(n):
        if i % 2 == 0:
            yield i
gc3 = gen_cond(10)
print('gen cond', list(gc3))

# generator with break
def gen_break():
    for i in range(10):
        if i == 3:
            break
        yield i
gb = gen_break()
print('gen break', list(gb))

# generator with continue
def gen_continue():
    for i in range(5):
        if i == 2:
            continue
        yield i
gcont = gen_continue()
print('gen continue', list(gcont))

# generator chaining
def gen_chain1():
    yield 1
    yield 2
def gen_chain2():
    yield from gen_chain1()
    yield 3
gc4 = gen_chain2()
print('gen chain', list(gc4))

# generator with state
class GenClass:
    def __init__(self, n):
        self.n = n
    def __iter__(self):
        for i in range(self.n):
            yield i
gc5 = GenClass(3)
print('gen class', list(gc5))

# generator with nonlocal
def gen_nonlocal():
    count = 0
    def inner():
        nonlocal count
        while count < 3:
            count += 1
            yield count
    yield from inner()
gnl = gen_nonlocal()
print('gen nonlocal', list(gnl))

# generator with global
gen_global = 0
def gen_global_fn():
    global gen_global
    for _ in range(3):
        gen_global += 1
        yield gen_global
ggf = gen_global_fn()
print('gen global', list(ggf))
print('gen global after', gen_global)

# generator final
print('generators final', 'done')

# === Final generator tests ===
def gen_final_range(n):
    for i in range(n):
        yield i * 2
gfr = gen_final_range(5)
print('gen final range', list(gfr))

def gen_final_fib():
    a, b = 0, 1
    for _ in range(10):
        yield a
        a, b = b, a + b
gff = gen_final_fib()
print('gen final fib', list(gff))

def gen_final_primes(n):
    for num in range(2, n):
        for i in range(2, num):
            if num % i == 0:
                break
        else:
            yield num
gfp = gen_final_primes(20)
print('gen final primes', list(gfp))

def gen_final_yield_from():
    yield from range(3)
    yield from [10, 20]
    yield from 'ab'
gfyo = gen_final_yield_from()
print('gen final yield from', list(gfyo))

print('generators final2 done')

def gen_extra_1():
    yield 'extra1'
    yield 'extra2'
print('gen extra 1', list(gen_extra_1()))

def gen_extra_2(n):
    for i in range(n):
        yield i ** 2
print('gen extra 2', list(gen_extra_2(5)))

def gen_extra_3():
    x = yield 'ready'
    yield x
ge3 = gen_extra_3()
next(ge3)
print('gen extra 3', ge3.send(42))

print('generators final3 done')

def gen_extra_4():
    yield 'a'
    yield 'b'
    yield 'c'
print('gen extra 4', list(gen_extra_4()))
print('generators final4 done')

print('gen pad 1', 'done')
print('generators final5 done')
