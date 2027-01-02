import _heapq
import heapq


def t(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, repr(r))
    except Exception as e:
        print(label, type(e).__name__, str(e))


def show(label, h):
    print(label, repr(h))


print('name', repr(_heapq.__name__))
print('doc0', repr(_heapq.__doc__[:40]))
print('about', repr(_heapq.__about__))

# heapify
h = [3, 1, 2]
r = _heapq.heapify(h)
show('heapify_1', h)
print('heapify_ret', repr(r))
h = [5, 3, 8, 1, 9, 2, 7]
_heapq.heapify(h)
show('heapify_2', h)
h = []
_heapq.heapify(h)
show('heapify_empty', h)
h = [1]
_heapq.heapify(h)
show('heapify_one', h)
h = [2, 1]
_heapq.heapify(h)
show('heapify_two', h)
h = [1, 2, 3, 4, 5]
_heapq.heapify(h)
show('heapify_sorted', h)
h = [5, 4, 3, 2, 1]
_heapq.heapify(h)
show('heapify_rev', h)
h = [3.5, 1.5, 2.5, 0.5]
_heapq.heapify(h)
show('heapify_float', h)
h = ['b', 'a', 'c']
_heapq.heapify(h)
show('heapify_str', h)
h = [(2, 'b'), (1, 'a'), (3, 'c')]
_heapq.heapify(h)
show('heapify_tuple', h)

# heappush and heappop
h = []
for v in [5, 3, 8, 1, 9, 2]:
    _heapq.heappush(h, v)
    show('push_%d' % v, h)
print('pop_seq', repr([_heapq.heappop(h) for i in range(6)]))
show('after_pops', h)
t('pop_empty', _heapq.heappop, [])

# heapreplace
h = [1, 3, 5]
print('replace_1', repr(_heapq.heapreplace(h, 4)), repr(h))
print('replace_2', repr(_heapq.heapreplace(h, 0)), repr(h))
print('replace_3', repr(_heapq.heapreplace(h, 10)), repr(h))
t('replace_empty', _heapq.heapreplace, [], 1)

# heappushpop
h = [1, 3, 5]
print('pushpop_1', repr(_heapq.heappushpop(h, 4)), repr(h))
print('pushpop_2', repr(_heapq.heappushpop(h, 0)), repr(h))
print('pushpop_3', repr(_heapq.heappushpop(h, 10)), repr(h))
h = []
print('pushpop_empty', repr(_heapq.heappushpop(h, 7)), repr(h))

# the max variants
h = [3, 1, 2]
_heapq._heapify_max(h)
show('max_heapify', h)
print('max_pop', repr(_heapq._heappop_max(h)), repr(h))
h = [1, 3, 5]
_heapq._heapify_max(h)
print('max_replace', repr(_heapq._heapreplace_max(h, 4)), repr(h))
print('max_replace2', repr(_heapq._heapreplace_max(h, 0)), repr(h))
t('max_pop_empty', _heapq._heappop_max, [])
t('max_replace_empty', _heapq._heapreplace_max, [], 1)

# argument errors
t('e_push_1', _heapq.heappush, [1])
t('e_push_3', _heapq.heappush, [1], 2, 3)
t('e_push_notlist', _heapq.heappush, (1, 2), 3)
t('e_push_tuple', _heapq.heappush, (), 1)
t('e_pop_0', _heapq.heappop)
t('e_pop_2', _heapq.heappop, [1], [2])
t('e_pop_notlist', _heapq.heappop, (1, 2))
t('e_pop_str', _heapq.heappop, 'ab')
t('e_heapify_0', _heapq.heapify)
t('e_heapify_2', _heapq.heapify, [1], [2])
t('e_heapify_notlist', _heapq.heapify, (1, 2))
t('e_replace_1', _heapq.heapreplace, [1])
t('e_replace_notlist', _heapq.heapreplace, (1,), 2)
t('e_pushpop_1', _heapq.heappushpop, [1])
t('e_pushpop_notlist', _heapq.heappushpop, (1,), 2)
t('e_kw', _heapq.heappush, heap=[1], item=2)

# comparisons go through __lt__ of the items
class Item:
    def __init__(self, v):
        self.v = v

    def __lt__(self, other):
        return self.v < other.v

    def __repr__(self):
        return 'Item(%d)' % self.v


h = [Item(3), Item(1), Item(2)]
_heapq.heapify(h)
show('items', h)
print('items_pop', repr(_heapq.heappop(h)))

class Cmp:
    def __init__(self, v):
        self.v = v

    def __lt__(self, other):
        raise ValueError('no compare')

t('e_cmp', _heapq.heapify, [Cmp(1), Cmp(2)])

# a list that changes size during a comparison
class Growing:
    def __init__(self, h):
        self.h = h

    def __lt__(self, other):
        self.h.append(0)
        return True


h = [1, 2]
g = Growing(h)
h2 = [g, 1]
t('e_grow', _heapq.heapify, h2)

# the Lib module built on _heapq
print('lib_name', repr(heapq.__name__))
h = [4, 1, 3, 2]
heapq.heapify(h)
show('lib_heapify', h)
print('lib_push', repr(heapq.heappush(h, 0)), repr(h))
print('lib_pop', repr(heapq.heappop(h)), repr(h))
print('lib_replace', repr(heapq.heapreplace(h, 9)), repr(h))
print('lib_pushpop', repr(heapq.heappushpop(h, 5)), repr(h))
print('lib_nlargest', repr(heapq.nlargest(2, [1, 5, 2, 4, 3])))
print('lib_nsmallest', repr(heapq.nsmallest(2, [1, 5, 2, 4, 3])))
print('lib_merge', repr(list(heapq.merge([1, 3], [2, 4]))))
print('lib_heappushpop_mod', repr(heapq.heappushpop is _heapq.heappushpop))
print('lib_heapify_mod', repr(heapq.heapify is _heapq.heapify))

# longer deterministic sequences
for seed in range(10):
    h = [(seed * 7 + i * 13) % 17 for i in range(12)]
    _heapq.heapify(h)
    print('seq_%d' % seed, repr(h))
    print('seqpop_%d' % seed, repr([_heapq.heappop(h) for i in range(5)]))

h = []
for i in range(20):
    _heapq.heappush(h, (i * 37) % 23)
print('push20', repr(h))
print('pop20', repr([_heapq.heappop(h) for i in range(20)]))

h = list(range(30, 0, -1))
_heapq.heapify(h)
print('rev30', repr(h[:10]))
print('rev30pop', repr([_heapq.heappop(h) for i in range(10)]))

# duplicates and equal items
h = [2, 2, 1, 1, 3, 3]
_heapq.heapify(h)
print('dups', repr(h))
print('dups_pop', repr([_heapq.heappop(h) for i in range(6)]))

# negative numbers and zero
h = [0, -1, 5, -5, 3, -3]
_heapq.heapify(h)
print('neg', repr(h))
print('neg_pop', repr([_heapq.heappop(h) for i in range(6)]))

# floats with inf and nan-free values
h = [1.5, float('inf'), -1.5, 0.0, -0.0, 2.5]
_heapq.heapify(h)
print('floats', repr(h))
print('floats_pop', repr([_heapq.heappop(h) for i in range(6)]))

# max heap sequences
for seed in range(5):
    h = [(seed * 11 + i * 7) % 19 for i in range(10)]
    _heapq._heapify_max(h)
    print('maxseq_%d' % seed, repr(h))
    print('maxpop_%d' % seed, repr([_heapq._heappop_max(h) for i in range(4)]))

# replace and pushpop sequences
h = [1, 2, 3]
for v in [0, 5, -1, 4, 2]:
    print('rep_%d' % v, repr(_heapq.heapreplace(h, v)), repr(h))
h = [1, 2, 3]
for v in [0, 5, -1, 4, 2]:
    print('pp_%d' % v, repr(_heapq.heappushpop(h, v)), repr(h))

# more argument errors
t('e_maxheapify_0', _heapq._heapify_max)
t('e_maxheapify_2', _heapq._heapify_max, [1], [2])
t('e_maxheapify_notlist', _heapq._heapify_max, (1,))
t('e_maxpop_0', _heapq._heappop_max)
t('e_maxpop_2', _heapq._heappop_max, [1], [2])
t('e_maxpop_notlist', _heapq._heappop_max, (1,))
t('e_maxreplace_1', _heapq._heapreplace_max, [1])
t('e_maxreplace_3', _heapq._heapreplace_max, [1], 2, 3)
t('e_maxreplace_notlist', _heapq._heapreplace_max, (1,), 2)
t('e_push_str', _heapq.heappush, 'ab', 'c')
t('e_heapify_str', _heapq.heapify, 'ab')
t('e_heapify_dict', _heapq.heapify, {'a': 1})
t('e_pop_dict', _heapq.heappop, {'a': 1})
t('e_push_none', _heapq.heappush, None, 1)
t('e_pop_none', _heapq.heappop, None)

# the heap invariant holds after every operation
h = []
ok = True
for i in range(50):
    _heapq.heappush(h, (i * 29) % 31)
    ok = ok and all(h[k] <= h[2 * k + 1] for k in range((len(h) - 1) // 2))
    ok = ok and all(h[k] <= h[2 * k + 2] for k in range((len(h) - 2) // 2))
print('invariant_push', ok)
ok = True
while h:
    _heapq.heappop(h)
    ok = ok and all(h[k] <= h[2 * k + 1] for k in range((len(h) - 1) // 2))
    ok = ok and all(h[k] <= h[2 * k + 2] for k in range((len(h) - 2) // 2))
print('invariant_pop', ok)

# lib module more
print('lib_nlargest3', repr(heapq.nlargest(3, range(10))))
print('lib_nsmallest3', repr(heapq.nsmallest(3, range(10))))
print('lib_merge3', repr(list(heapq.merge([1, 4], [2, 5], [3, 6]))))
print('lib_heapreplace_ret', repr(heapq.heapreplace([1], 2)))
print('lib_doc0', repr(heapq.__doc__[:30]))

# final deterministic block
for seed in range(10, 20):
    h = [(seed * 5 + i * 3) % 13 for i in range(8)]
    _heapq.heapify(h)
    print('fin_%d' % seed, repr(h), repr(_heapq.heappop(h)))
h = [9, 4, 7, 1, 8]
_heapq.heapify(h)
print('fin_mix', repr([_heapq.heappop(h) for i in range(5)]))
print('fin_empty', repr(_heapq.heappushpop([], 3)))
print('fin_single', repr(_heapq.heappop([42])))
print('fin_maxsingle', repr(_heapq._heappop_max([42])))
