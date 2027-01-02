import _bisect
import bisect


def t(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, repr(r))
    except Exception as e:
        print(label, type(e).__name__, str(e))


print('name', repr(_bisect.__name__))
print('doc0', repr(_bisect.__doc__[:40]))
print('lib name', repr(bisect.__name__))

a = [1, 3, 5, 7, 9]
for x in [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10]:
    print('br_%d' % x, _bisect.bisect_right(a, x),
          _bisect.bisect_left(a, x))

b = []
for x in [1, 2, 3]:
    print('empty_%d' % x, _bisect.bisect_right(b, x),
          _bisect.bisect_left(b, x))

c = [2]
for x in [1, 2, 3]:
    print('one_%d' % x, _bisect.bisect_right(c, x),
          _bisect.bisect_left(c, x))

d = [1, 1, 1, 2, 2, 3]
for x in [1, 2, 3]:
    print('dup_%d' % x, _bisect.bisect_right(d, x),
          _bisect.bisect_left(d, x))

# lo and hi
print('lo_1', _bisect.bisect_right(a, 5, 1), _bisect.bisect_left(a, 5, 1))
print('lo_3', _bisect.bisect_right(a, 5, 3), _bisect.bisect_left(a, 5, 3))
print('hi_2', _bisect.bisect_right(a, 5, 0, 2),
      _bisect.bisect_left(a, 5, 0, 2))
print('lohi', _bisect.bisect_right(a, 5, 1, 3),
      _bisect.bisect_left(a, 5, 1, 3))
print('lo_eq_hi', _bisect.bisect_right(a, 5, 2, 2))
print('lo_gt_hi', _bisect.bisect_right(a, 5, 3, 2))
print('lo_neg', end=' ')
t('lo_neg', _bisect.bisect_right, a, 5, -1)
t('lo_big', _bisect.bisect_right, a, 5, 100)
t('hi_big', _bisect.bisect_right, a, 5, 0, 100)
print('hi_neg', end=' ')
t('hi_neg', _bisect.bisect_right, a, 5, 0, -1)

# insort
e = []
for x in [5, 1, 3, 2, 4]:
    _bisect.insort_right(e, x)
    print('ins_%d' % x, repr(e))
f = []
for x in [5, 1, 3, 2, 4]:
    _bisect.insort_left(f, x)
    print('insl_%d' % x, repr(f))
g = [1, 3, 5]
bisect.insort(g, 4)
print('ins_alias', repr(g))
print('no_bisect_attr', hasattr(_bisect, 'bisect'),
      hasattr(_bisect, 'insort'))
print('ins_ret', repr(_bisect.insort_right(g, 0)))
h = [1, 2, 3]
_bisect.insort_right(h, 2, 1)
print('ins_lo', repr(h))
_bisect.insort_right(h, 9, 0, 2)
print('ins_lohi', repr(h))
t('ins_lo_neg', _bisect.insort_right, h, 1, -1)

# floats and strings
fl = [1.5, 2.5, 3.5]
print('float', _bisect.bisect_right(fl, 2.0), _bisect.bisect_left(fl, 2.0))
print('float2', _bisect.bisect_right(fl, 2.5), _bisect.bisect_left(fl, 2.5))
st = ['a', 'c', 'e']
print('str', _bisect.bisect_right(st, 'b'), _bisect.bisect_left(st, 'b'))
print('str2', _bisect.bisect_right(st, 'c'), _bisect.bisect_left(st, 'c'))
tu = [(1, 'a'), (3, 'b')]
print('tuple', _bisect.bisect_right(tu, (2, 'x')))

# key argument
words = ['aaa', 'b', 'cc', 'dddd']
print('key_len', _bisect.bisect_right(words, 2, key=len),
      _bisect.bisect_left(words, 2, key=len))
print('key_len2', _bisect.bisect_right(words, 3, key=len))
kx = [1, 2, 3]
print('key_neg', _bisect.bisect_right(kx, -2, key=lambda v: -v))
t('key_bad', _bisect.bisect_right, a, 5, key=1)

# errors
t('br_0', _bisect.bisect_right)
t('br_1', _bisect.bisect_right, a)
t('br_4', _bisect.bisect_right, a, 1, 0, 1, 2)
t('br_notlist', _bisect.bisect_right, (1, 2), 1)
t('br_str', _bisect.bisect_right, 'abc', 'b')
t('br_dict', _bisect.bisect_right, {'a': 1}, 'a')
t('bl_0', _bisect.bisect_left)
t('ins_0', _bisect.insort_right)
t('ins_1', _bisect.insort_right, a)
t('ins_notlist', _bisect.insort_right, (1, 2), 3)
t('ins_str', _bisect.insort_right, 'abc', 'd')
t('kw_x', _bisect.bisect_right, a, x=5)
t('kw_lo', _bisect.bisect_right, a, 5, lo=1)
print('kw_lo_ok', _bisect.bisect_right(a, 5, lo=1))
print('kw_hi_ok', _bisect.bisect_right(a, 5, hi=3))
print('kw_key_ok', _bisect.bisect_right(words, 2, key=len))

# comparisons go through __lt__
class Item:
    def __init__(self, v):
        self.v = v

    def __lt__(self, other):
        return self.v < other.v

    def __repr__(self):
        return 'Item(%d)' % self.v


items = [Item(1), Item(3), Item(5)]
print('items', _bisect.bisect_right(items, Item(4)),
      _bisect.bisect_left(items, Item(4)))

class Bad:
    def __lt__(self, other):
        raise ValueError('no compare')

t('cmp_err', _bisect.bisect_right, [Bad(), Bad()], Bad())

# the Lib module built on _bisect
print('lib_br', bisect.bisect_right(a, 5))
print('lib_bl', bisect.bisect_left(a, 5))
print('lib_b', bisect.bisect(a, 5))
print('lib_insort', end=' ')
li = [1, 3]
bisect.insort(li, 2)
print(repr(li))
print('lib_same', bisect.bisect_right is _bisect.bisect_right)
print('lib_insort_same', bisect.insort_right is _bisect.insort_right)
print('lib_doc0', repr(bisect.bisect_right.__doc__[:40]))

# more searches
big = list(range(0, 100, 2))
for x in [0, 1, 50, 51, 98, 99, 100, -1]:
    print('big_%d' % x, _bisect.bisect_right(big, x),
          _bisect.bisect_left(big, x))
neg = [-5, -3, -1, 0, 2]
for x in [-6, -4, -2, 0, 1, 3]:
    print('neg_%d' % x, _bisect.bisect_right(neg, x),
          _bisect.bisect_left(neg, x))

# more lists and values
lists = [[], [1], [1, 2], [2, 1], [1, 1, 1], [5, 4, 3, 2, 1],
         [0, 0, 0], [10, 20, 30, 40], [-1, 1], [2, 2, 2, 2]]
vals = [0, 1, 2, 3, 5, 10, 20, 100, -1]
for i, lst in enumerate(lists):
    for j, x in enumerate(vals):
        if j % 3 == i % 3:
            print('m_%d_%d' % (i, j), _bisect.bisect_right(lst, x),
                  _bisect.bisect_left(lst, x))

# insort into many lists
for i, start in enumerate([[], [1], [2, 4], [5, 3, 1], [0, 0]]):
    h = list(start)
    for x in [3, 1, 4]:
        _bisect.insort_right(h, x)
    print('ins2_%d' % i, repr(h))
    h = list(start)
    for x in [3, 1, 4]:
        _bisect.insort_left(h, x)
    print('ins2l_%d' % i, repr(h))

# key with insort
w2 = ['bbb', 'a', 'cc']
_bisect.insort_right(w2, 'dd', key=len)
print('key_ins', repr(w2))
_bisect.insort_left(w2, 'e', key=len)
print('key_insl', repr(w2))

# lo/hi with insort and key
k2 = [1, 2, 3, 4, 5]
_bisect.insort_right(k2, 0, 2, 4)
print('ins_lohi2', repr(k2))
t('ins_key_bad', _bisect.insort_right, k2, 1, key=2)

# more error cases
t('br_lo_str', _bisect.bisect_right, a, 5, 'x')
t('br_hi_str', _bisect.bisect_right, a, 5, 0, 'x')
t('br_lo_float', _bisect.bisect_right, a, 5, 1.5)
t('br_x_missing', _bisect.bisect_left, a)
t('bl_3', _bisect.bisect_left, a, 1, 0, 1, 2)
t('ins_3', _bisect.insort_left, a, 1, 2)
t('br_none', _bisect.bisect_right, None, 1)
t('ins_none', _bisect.insort_right, None, 1)

# bool and int mixing
bl = [False, True, True]
print('bool', _bisect.bisect_right(bl, True), _bisect.bisect_left(bl, True))
print('bool0', _bisect.bisect_right(bl, 0), _bisect.bisect_left(bl, 0))
mi = [1, 2.5, 3]
print('mix', _bisect.bisect_right(mi, 2), _bisect.bisect_left(mi, 2))
print('mix2', _bisect.bisect_right(mi, 2.5), _bisect.bisect_left(mi, 2.5))

# the module doc and function docs
print('br doc', repr(_bisect.bisect_right.__doc__[:50]))
print('bl doc', repr(_bisect.bisect_left.__doc__[:50]))
print('ins doc', repr(_bisect.insort_right.__doc__[:50]))
print('insl doc', repr(_bisect.insort_left.__doc__[:50]))
print('lib doc', repr(bisect.__doc__[:40]))
print('done bisect', _bisect.bisect_right([1, 2, 3], 2))
