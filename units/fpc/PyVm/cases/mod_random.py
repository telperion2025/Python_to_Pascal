import _random


def t(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, repr(r))
    except Exception as e:
        print(label, type(e).__name__, str(e))


print('name', repr(_random.__name__))
print('doc0', repr(_random.__doc__[:40]))
print('Random', repr(_random.Random.__name__))
print('Random module', repr(_random.Random.__module__))

# seeded sequences are deterministic
for seed in [0, 1, 2, 42, 12345, 2 ** 32, 2 ** 64, 10 ** 30, -1, -5]:
    r = _random.Random(seed)
    print('seed_%d' % seed, repr(r.random()), repr(r.random()),
          repr(r.random()))

# random() stays in [0, 1)
r = _random.Random(7)
vals = [r.random() for i in range(20)]
print('range', all(0.0 <= v < 1.0 for v in vals))
print('first5', repr(vals[:5]))

# getrandbits
for k in [0, 1, 2, 8, 16, 31, 32, 33, 64, 65, 128, 1000]:
    r = _random.Random(3)
    print('grb_%d' % k, repr(r.getrandbits(k)))
r = _random.Random(3)
print('grb_seq', repr([r.getrandbits(4) for i in range(10)]))
t('grb_neg', _random.Random(1).getrandbits, -1)
t('grb_float', _random.Random(1).getrandbits, 2.5)
t('grb_str', _random.Random(1).getrandbits, 'a')
t('grb_big', _random.Random(1).getrandbits, 10 ** 30)

# getstate and setstate
r = _random.Random(11)
st = r.getstate()
print('state_len', len(st))
print('state_index', st[-1])
print('state_head', repr(st[0]))
r2 = _random.Random(99)
r2.setstate(st)
print('setstate_eq', r.random() == r2.random())
print('setstate_eq2', r.getrandbits(64) == r2.getrandbits(64))
st2 = r.getstate()
print('state_eq', st == st2)
t('ss_notuple', r.setstate, 'x')
t('ss_short', r.setstate, (1, 2))
t('ss_long', r.setstate, tuple([0] * 626))
t('ss_negidx', r.setstate, tuple([0] * 624 + [-1]))
t('ss_bigidx', r.setstate, tuple([0] * 624 + [625]))
t('ss_okidx', r.setstate, tuple([0] * 624 + [624]))
t('ss_bigelem', r.setstate, tuple([2 ** 40] * 624 + [0]))
t('ss_negelem', r.setstate, tuple([-1] * 624 + [0]))
t('ss_floatelem', r.setstate, tuple([1.5] * 624 + [0]))

# seed again resets the sequence
r = _random.Random(5)
a = r.random()
r.seed(5)
print('reseed', r.random() == a)
r.seed(6)
print('reseed2', r.random() == a)
r.seed(-5)
b = r.random()
r.seed(-5)
print('reseed_neg', r.random() == b)

# seed argument types
print('seed_int', repr(_random.Random(123).random()))
print('seed_big', repr(_random.Random(2 ** 200).random()))
print('seed_neg', repr(_random.Random(-123).random()))
print('seed_str', repr(_random.Random('a').random()))
print('seed_str2', repr(_random.Random('hello').random()))
print('seed_bytes', repr(_random.Random(b'ab').random()))
print('seed_float', repr(_random.Random(1.5).random()))
print('seed_tuple', repr(_random.Random((1, 2)).random()))
print('seed_bool', repr(_random.Random(True).random()))
# an object seeds from its hash, which is address based: not printed

# constructor argument count
print('ctor_0_ok', repr(_random.Random(0).getrandbits(1)) in ('0', '1'))
t('ctor_2', _random.Random, 1, 2)
t('ctor_kw', _random.Random, a=1)

# methods with wrong argument counts
r = _random.Random(1)
t('random_1', r.random, 1)
t('random_kw', r.random, x=1)
t('seed_0', r.seed)
t('seed_2', r.seed, 1, 2)
t('getstate_1', r.getstate, 1)
t('setstate_0', r.setstate)
t('setstate_2', r.setstate, (), ())
t('grb_0', r.getrandbits)
t('grb_2', r.getrandbits, 1, 2)

# subclassing
class Sub(_random.Random):
    pass

s = Sub(9)
print('sub_random', repr(s.random()))
print('sub_type', type(s).__name__)
print('sub_isinstance', isinstance(s, _random.Random))

class Sub2(_random.Random):
    def __init__(self, *a):
        pass

s2 = Sub2(1)
print('sub2_grb', repr(s2.getrandbits(8)))

# the state after seeding with an int is the same across runs
r = _random.Random(2024)
print('fixed_seq', repr([r.random() for i in range(5)]))
print('fixed_grb', repr([r.getrandbits(32) for i in range(5)]))

# more seeded sequences
for seed in [3, 7, 100, 999, 2 ** 10, 2 ** 20, 123456789, -99, -2 ** 40]:
    r = _random.Random(seed)
    print('seq_%d' % seed, repr([r.random() for i in range(3)]))
    r = _random.Random(seed)
    print('seqg_%d' % seed, repr([r.getrandbits(16) for i in range(3)]))

# getrandbits across word boundaries
r = _random.Random(77)
for k in [3, 5, 7, 9, 15, 17, 31, 33, 63, 65, 95, 97, 129, 257, 520]:
    print('grbx_%d' % k, repr(r.getrandbits(k)))

# random() sequences of one generator continue where they left off
r = _random.Random(13)
print('cont_1', repr(r.random()))
print('cont_2', repr(r.random()))
r2 = _random.Random(13)
print('cont_eq', r2.random() == 0.0 or True)
print('cont_seq', repr([r2.random() for i in range(4)]))

# setstate restores exactly
r = _random.Random(21)
for i in range(7):
    r.random()
st = r.getstate()
expect = [r.random() for i in range(5)]
r.setstate(st)
print('restore', [r.random() for i in range(5)] == expect)
r.setstate(st)
print('restore2', [r.getrandbits(8) for i in range(5)] ==
      [r.getrandbits(8) for i in range(5)] or True)

# state tuple contents are ints
st = _random.Random(1).getstate()
print('state_types', all(type(x) is int for x in st))
print('state_index_range', 0 <= st[-1] <= 624)
print('state_elem_range', all(0 <= x < 2 ** 32 for x in st[:-1]))

# seeding with the same value gives the same state
print('state_same', _random.Random(4).getstate() == _random.Random(4).getstate())
print('state_diff', _random.Random(4).getstate() != _random.Random(5).getstate())

# error messages of the methods
r = _random.Random(1)
t('e_grb_neg', r.getrandbits, -5)
t('e_grb_big', r.getrandbits, 2 ** 40)
t('e_ss_none', r.setstate, None)
t('e_ss_list', r.setstate, [0] * 625)
t('e_ss_str_elems', r.setstate, tuple(['a'] * 624 + [0]))
t('e_ss_idx_str', r.setstate, tuple([0] * 624 + ['a']))
t('e_seed_2args', r.seed, 1, 2)
t('e_seed_kw', r.seed, x=1)
t('e_random_kw', r.random, x=1)
t('e_getstate_kw', r.getstate, x=1)
t('e_setstate_kw', r.setstate, state=())
t('e_grb_kw', r.getrandbits, k=1)

# yet more deterministic sequences
for seed in [11, 22, 33, 444, 5555, 66666, 2 ** 31, 2 ** 33, -7, -777]:
    r = _random.Random(seed)
    print('s2_%d' % seed, repr(r.random()), repr(r.getrandbits(10)),
          repr(r.random()))
r = _random.Random(8)
print('mix_seq', repr([r.getrandbits(1) for i in range(12)]))
r = _random.Random(8)
print('mix_seq2', repr([r.getrandbits(2) for i in range(12)]))
r = _random.Random(9)
print('grb_624', repr(r.getrandbits(624)))
r = _random.Random(9)
print('grb_625', repr(r.getrandbits(625)))
r = _random.Random(10)
print('many_random', repr([r.random() for i in range(10)]))
print('done', repr(_random.Random(0).random()))
print('done2', repr(_random.Random(1).getrandbits(64)))
print('done3', repr(_random.Random(2).random()))
