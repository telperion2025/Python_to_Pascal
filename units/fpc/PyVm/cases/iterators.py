def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# iterator basics
it = iter([1, 2, 3])
print('next 1', next(it))
print('next 2', next(it))
print('next 3', next(it))
err('next exhausted', next, it)

# next with default
it2 = iter([1, 2])
print('next default', next(it2, 'default'))
print('next default2', next(it2, 'default'))
print('next default3', next(it2, 'default'))

# iter on various types
print('iter list', list(iter([1, 2, 3])))
print('iter tuple', list(iter((1, 2, 3))))
print('iter str', list(iter('abc')))
print('iter dict', list(iter({'a': 1, 'b': 2})))
print('iter set', sorted(iter({1, 2, 3})))
print('iter range', list(iter(range(3))))
print('iter bytes', list(iter(b'abc')))
print('iter bytearray', list(iter(bytearray(b'ab'))))

# iter with sentinel (tested below with make_reader)
print('sentinel placeholder', 'skip')

# iter errors
err('iter int', iter, 42)
err('iter None', iter, None)
err('iter float', iter, 3.14)

# next errors
err('next no args', next)
err('next non-iterator', next, 42)
err('next non-iterator2', next, [1, 2])

# iter returns iterator
it3 = iter([1, 2])
print('iter returns self', iter(it3) is it3)

# iterator protocol
class MyIter:
    def __init__(self, data):
        self.data = data
        self.index = 0
    def __iter__(self):
        return self
    def __next__(self):
        if self.index >= len(self.data):
            raise StopIteration
        val = self.data[self.index]
        self.index += 1
        return val

mi = MyIter([10, 20, 30])
print('custom next', next(mi))
print('custom next2', next(mi))
print('custom next3', next(mi))
err('custom exhausted', next, mi)

# iterator with __length_hint__
class MyIterHint:
    def __init__(self, n):
        self.n = n
    def __iter__(self):
        return self
    def __next__(self):
        if self.n <= 0:
            raise StopIteration
        self.n -= 1
        return self.n
    def __length_hint__(self):
        return self.n

mh = MyIterHint(3)
print('hint iter', list(mh))

# enumerate
print('enumerate', list(enumerate(['a', 'b', 'c'])))
print('enumerate start', list(enumerate(['a', 'b'], 10)))
print('enumerate tuple', list(enumerate(('x', 'y'))))

# enumerate object
e = enumerate(['a', 'b'])
print('enum next', next(e))
print('enum next2', next(e))
err('enum exhausted', next, e)

# zip
print('zip', list(zip([1, 2], ['a', 'b'])))
print('zip 3', list(zip([1, 2], ['a', 'b'], [True, False])))
print('zip unequal', list(zip([1, 2, 3], ['a', 'b'])))
print('zip empty', list(zip([], [])))
print('zip one empty', list(zip([1, 2], [])))

# zip object
z = zip([1, 2], ['a', 'b'])
print('zip next', next(z))
print('zip next2', next(z))
err('zip exhausted', next, z)

# map
print('map', list(map(lambda x: x * 2, [1, 2, 3])))
print('map multi', list(map(lambda x, y: x + y, [1, 2], [10, 20])))
print('map unequal', list(map(lambda x, y: x + y, [1, 2, 3], [10, 20])))
print('map empty', list(map(lambda x: x, [])))

# map object
m = map(lambda x: x * 2, [1, 2])
print('map next', next(m))
print('map next2', next(m))
err('map exhausted', next, m)

# filter
print('filter', list(filter(lambda x: x > 1, [1, 2, 3])))
print('filter none', list(filter(None, [0, 1, '', 'a', None])))
print('filter empty', list(filter(lambda x: True, [])))

# filter object
f = filter(lambda x: x > 1, [1, 2, 3])
print('filter next', next(f))
print('filter next2', next(f))
err('filter exhausted', next, f)

# reversed
print('reversed list', list(reversed([1, 2, 3])))
print('reversed tuple', list(reversed((1, 2, 3))))
print('reversed str', list(reversed('abc')))
print('reversed range', list(reversed(range(5))))
err('reversed set', lambda: list(reversed({1, 2, 3})))
err('reversed dict', lambda: list(reversed({'a': 1})))

# reversed object
r = reversed([1, 2, 3])
print('rev next', next(r))
print('rev next2', next(r))
print('rev next3', next(r))
err('rev exhausted', next, r)

# reversed returns iterator
r2 = reversed([1, 2])
print('reversed returns self', iter(r2) is r2)

# iter with callable and sentinel
def make_reader(data):
    pos = [0]
    def read():
        if pos[0] >= len(data):
            return ''
        result = data[pos[0]]
        pos[0] += 1
        return result
    return read
reader = make_reader('abc')
print('sentinel', list(iter(reader, '')))

# iter callable errors
err('iter callable no sentinel', iter, lambda: 1)

# StopIteration
try:
    raise StopIteration
except StopIteration as e:
    print('stop iteration', type(e).__name__)

try:
    raise StopIteration('value')
except StopIteration as e:
    print('stop value', e.value)

# StopIteration value attribute
si = StopIteration(42)
print('stop value attr', si.value)
si2 = StopIteration()
print('stop value none', si2.value)

# generator as iterator
def gen():
    yield 1
    yield 2
    yield 3
g = gen()
print('gen next', next(g))
print('gen next2', next(g))
print('gen next3', next(g))
err('gen exhausted', next, g)

# generator returns iterator
g2 = gen()
print('gen returns self', iter(g2) is g2)

# range iterator
r = range(3)
ri = iter(r)
print('range iter next', next(ri))
print('range iter type', type(ri).__name__)

# list iterator
l = [1, 2, 3]
li = iter(l)
print('list iter next', next(li))
print('list iter type', type(li).__name__)

# tuple iterator
t = (1, 2, 3)
ti = iter(t)
print('tuple iter next', next(ti))
print('tuple iter type', type(ti).__name__)

# str iterator
s = 'abc'
si = iter(s)
print('str iter next', next(si))
print('str iter type', type(si).__name__)

# dict iterator
d = {'a': 1, 'b': 2}
di = iter(d)
print('dict iter next', next(di))
print('dict iter type', type(di).__name__)

# dict keys iterator
dk = iter(d.keys())
print('dict keys iter next', next(dk))
print('dict keys iter type', type(dk).__name__)

# dict values iterator
dv = iter(d.values())
print('dict values iter next', next(dv))
print('dict values iter type', type(dv).__name__)

# dict items iterator
dit = iter(d.items())
print('dict items iter next', next(dit))
print('dict items iter type', type(dit).__name__)

# set iterator
st = {1, 2, 3}
sti = iter(st)
print('set iter next', next(sti))
print('set iter type', type(sti).__name__)

# bytes iterator
b = b'abc'
bi = iter(b)
print('bytes iter next', next(bi))
print('bytes iter type', type(bi).__name__)

# bytearray iterator
ba = bytearray(b'ab')
bai = iter(ba)
print('bytearray iter next', next(bai))
print('bytearray iter type', type(bai).__name__)

# iterator exhaustion
it_ex = iter([1])
next(it_ex)
err('exhausted 1', next, it_ex)
err('exhausted 2', next, it_ex)

# iterator with default after exhaustion
it_def = iter([1])
next(it_def)
print('default after exhaust', next(it_def, 'done'))
print('default after exhaust2', next(it_def, 'done'))

# multiple iterators on same iterable
l_multi = [1, 2, 3]
it_a = iter(l_multi)
it_b = iter(l_multi)
print('multi a', next(it_a))
print('multi b', next(it_b))
print('multi a2', next(it_a))
print('multi b2', next(it_b))

# iterator independence
it_ind = iter([1, 2])
next(it_ind)
it_ind2 = iter([1, 2])
print('independent', next(it_ind), next(it_ind2))

# list iterator reflects changes
l_change = [1, 2, 3]
lit = iter(l_change)
print('before change', next(lit))
l_change.append(4)
print('after append', list(lit))

# iterator length hint
l_hint = [1, 2, 3]
lit_hint = iter(l_hint)
print('hint type', type(lit_hint).__name__)

# iter on iterator returns self
it_self = iter([1, 2])
print('iter self', iter(it_self) is it_self)

# next on non-iterator with __next__ but no __iter__
class BadIter:
    def __next__(self):
        return 1
err('next bad iter', next, BadIter())

# iter on object with __getitem__ (old-style)
class OldStyle:
    def __getitem__(self, idx):
        if idx >= 3:
            raise IndexError
        return idx * 10
old = OldStyle()
print('old style', list(iter(old)))

# iter on object with __getitem__ that raises wrong error
class BadOldStyle:
    def __getitem__(self, idx):
        raise ValueError('bad')
err('bad old style', lambda: list(iter(BadOldStyle())))

# infinite iterator (manual)
class Counter:
    def __init__(self):
        self.n = 0
    def __iter__(self):
        return self
    def __next__(self):
        self.n += 1
        return self.n
c = Counter()
print('counter', next(c), next(c), next(c))

# iterator with send (generator)
def gen_send():
    x = yield 1
    yield x
gs = gen_send()
print('gen send first', next(gs))
print('gen send', gs.send(42))
err('gen send exhausted', next, gs)

# iterator with throw (generator)
def gen_throw():
    try:
        yield 1
    except ValueError:
        yield 'caught'
gt = gen_throw()
print('gen throw first', next(gt))
print('gen throw', gt.throw(ValueError))
err('gen throw exhausted', next, gt)

# iterator with close (generator)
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

# chain iterators (manual)
def chain(*iterables):
    for it in iterables:
        for x in it:
            yield x
print('chain', list(chain([1, 2], [3, 4], [5])))
print('chain empty', list(chain([], [], [])))
print('chain mixed', list(chain([1], 'ab', (x for x in [2, 3]))))

# islice (manual)
def islice(iterable, start, stop=None, step=1):
    it = iter(iterable)
    if stop is None:
        start, stop = 0, start
    for i in range(stop):
        val = next(it, None)
        if i >= start and (i - start) % step == 0:
            yield val
print('islice', list(islice(range(10), 2, 8)))
print('islice step', list(islice(range(10), 0, 10, 2)))
print('islice single arg', list(islice(range(10), 5)))

# iterator with __length_hint__
class HintIter:
    def __init__(self, data):
        self.data = data
        self.idx = 0
    def __iter__(self):
        return self
    def __next__(self):
        if self.idx >= len(self.data):
            raise StopIteration
        val = self.data[self.idx]
        self.idx += 1
        return val
    def __length_hint__(self):
        return len(self.data) - self.idx
hi = HintIter([1, 2, 3, 4, 5])
print('hint next', next(hi))
print('hint next2', next(hi))
print('hint rest', list(hi))

# iterator exhaustion is permanent
it_perm = iter([1, 2])
next(it_perm)
next(it_perm)
err('perm exhausted 1', next, it_perm)
err('perm exhausted 2', next, it_perm)
err('perm exhausted 3', next, it_perm)

# list from iterator consumes it
it_consume = iter([1, 2, 3])
print('list consume', list(it_consume))
print('after consume', list(it_consume))

# tuple from iterator
it_tup = iter([1, 2, 3])
print('tuple consume', tuple(it_tup))
print('after tuple', list(it_tup))

# set from iterator
it_set = iter([1, 2, 2, 3])
print('set consume', sorted(set(it_set)))

# sum from iterator
it_sum = iter([1, 2, 3])
print('sum consume', sum(it_sum))

# max from iterator
it_max = iter([3, 1, 2])
print('max consume', max(it_max))

# min from iterator
it_min = iter([3, 1, 2])
print('min consume', min(it_min))

# any from iterator
it_any = iter([0, 1, 0])
print('any consume', any(it_any))

# all from iterator
it_all = iter([1, 1, 1])
print('all consume', all(it_all))

# sorted from iterator
it_sorted = iter([3, 1, 2])
print('sorted consume', sorted(it_sorted))

# reversed from iterator (error)
err('reversed iterator', lambda: list(reversed(iter([1, 2, 3]))))

# enumerate from iterator
it_enum = iter(['a', 'b'])
print('enum consume', list(enumerate(it_enum)))

# zip from iterators
it_z1 = iter([1, 2])
it_z2 = iter(['a', 'b'])
print('zip consume', list(zip(it_z1, it_z2)))

# map from iterator
it_map = iter([1, 2, 3])
print('map consume', list(map(lambda x: x * 2, it_map)))

# filter from iterator
it_filter = iter([1, 2, 3, 4])
print('filter consume', list(filter(lambda x: x % 2 == 0, it_filter)))

# final iterator test
final_it = iter(range(5))
print('final next', next(final_it))
print('final list', list(final_it))
print('final exhausted', list(final_it))