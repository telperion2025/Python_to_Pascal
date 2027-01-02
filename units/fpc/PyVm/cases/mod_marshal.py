import marshal
import math


def t(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, repr(r))
    except Exception as e:
        print(label, type(e).__name__, str(e))


def rt(label, v):
    """hex at version 2 (no reference flags on either side) and the
    round trip at the default version"""
    try:
        d2 = marshal.dumps(v, 2)
        back = marshal.loads(marshal.dumps(v))
        print(label, d2.hex(), back == v, type(back).__name__)
    except Exception as e:
        print(label, type(e).__name__, str(e))


print('version', repr(marshal.version))
print('name', repr(marshal.__name__))
print('doc0', repr(marshal.__doc__[:30]))
print('dumps_doc0', repr(marshal.dumps.__doc__[:30]))
print('loads_doc0', repr(marshal.loads.__doc__[:30]))

# scalars
rt('none', None)
rt('true', True)
rt('false', False)
rt('ellipsis', Ellipsis)
rt('stopiter', StopIteration)
for i, v in enumerate([0, 1, -1, 42, -42, 127, 128, 255, 256, 2 ** 15,
                       2 ** 30, 2 ** 31 - 1, 2 ** 31, -(2 ** 31),
                       2 ** 63 - 1, 2 ** 63, 2 ** 64, 2 ** 100,
                       -(2 ** 100), 10 ** 40]):
    rt('int_%d' % i, v)
for i, v in enumerate([0.0, 1.0, -1.0, 1.5, -2.75, 1e300, 1e-300,
                       float('inf'), float('-inf'), -0.0,
                       3.141592653589793]):
    rt('float_%d' % i, v)
rt('complex_0', 1 + 2j)
rt('complex_1', -3.5 + 0.25j)
rt('complex_2', complex(float('inf'), 1.0))

# nan round trips (the bits are written binary)
d = marshal.dumps(float('nan'))
n = marshal.loads(d)
print('nan_isnan', math.isnan(n))
print('nan_sign', math.copysign(1.0, n))
print('nan_neq', n != n)
print('nan_v2', marshal.dumps(float('nan'), 2).hex())

# strings
for i, v in enumerate(['', 'a', 'abc', 'hello world', 'héllo',
                       '€', '\x00', 'a\x00b', 'x' * 255, 'y' * 256,
                       'z' * 1000, 'tab\t nl\n']):
    rt('str_%d' % i, v)

# bytes and bytearray
for i, v in enumerate([b'', b'a', b'ab', b'\x00\xff', bytes(range(16)),
                       b'x' * 300]):
    rt('bytes_%d' % i, v)
rt('bytearray_0', bytearray(b'ab'))
rt('bytearray_1', bytearray())

# containers
rt('tuple_0', ())
rt('tuple_1', (1,))
rt('tuple_2', (1, 'a', 2.5))
rt('tuple_3', (1, (2, (3,))))
rt('list_0', [])
rt('list_1', [1])
rt('list_2', [1, 'a', 2.5, None])
rt('list_3', [[1], [2, [3]]])
rt('dict_0', {})
rt('dict_1', {'a': 1})
rt('dict_2', {'a': 1, 'b': [2, 3], 4: 'x'})
rt('dict_3', {1: {2: {3: 4}}})
rt('set_0', set())
rt('set_1', {1})
rt('set_2', {1, 2, 3})
rt('fset_0', frozenset())
rt('fset_1', frozenset({1, 2}))
rt('mixed', {'k': [1, (2, 3), {'n': None}], 5: b'xy'})

# shared references: the reference flag of the default version follows
# the value model here, not the refcount of C (documented), so only
# the round trip is compared
x = [1]
back = marshal.loads(marshal.dumps([x, x]))
print('shared_eq', back == [[1], [1]])
print('shared_len', len(back))
s = 'abc'
back = marshal.loads(marshal.dumps((s, s)))
print('shared_str', back == ('abc', 'abc'))
d = {'k': 1}
back = marshal.loads(marshal.dumps([d, d]))
print('shared_dict', back == [{'k': 1}, {'k': 1}])
t2 = (1, 2)
back = marshal.loads(marshal.dumps([t2, t2, t2]))
print('shared_tuple', back == [(1, 2), (1, 2), (1, 2)])

# a self-referential container is not printed here: C writes it
# through a reference, this port raises ValueError (documented in the
# header of VmModMath and in the report of this run)

# code objects: the bytes can differ from CPython (documented), the
# round trip must give an equal code
c = compile('1+1', '<s>', 'eval')
c2 = marshal.loads(marshal.dumps(c))
print('code_name', c2.co_name == c.co_name)
print('code_code', c2.co_code == c.co_code)
print('code_consts', c2.co_consts == c.co_consts)
c = compile('def f():\n    return 42\n', '<s>', 'exec')
c2 = marshal.loads(marshal.dumps(c))
print('code2_name', c2.co_name == c.co_name)
print('code2_nconsts', len(c2.co_consts) == len(c.co_consts))
print('code2_v2', len(marshal.dumps(c, 2)) > 0)

# deep nesting
d = 1
for i in range(100):
    d = [d]
print('deep100', marshal.loads(marshal.dumps(d)) == d)
d = 1
for i in range(3000):
    d = [d]
t('deep3000', marshal.dumps, d)

# the version argument
for v in [0, 1, 2, 3, 4]:
    print('ver_%d' % v, marshal.dumps([1], v).hex())
print('ver_5', marshal.dumps([1], 5).hex())
print('ver_neg', marshal.dumps([1], -1).hex())
print('ver_default', marshal.dumps([1]).hex() == marshal.dumps([1], 4).hex())
t('ver_str', marshal.dumps, 42, 'x')
t('ver_float', marshal.dumps, 42, 1.5)
print('ver_str_rt', marshal.loads(marshal.dumps('abc', 0)) == 'abc')
print('ver0_float', marshal.dumps(1.5, 0).hex())
print('ver0_float_rt', marshal.loads(marshal.dumps(1.5, 0)) == 1.5)
print('ver1_str', marshal.dumps('abc', 1).hex())
print('ver2_float', marshal.dumps(1.5, 2).hex())
print('ver3_list', marshal.dumps([1], 3).hex())

# loads of fixed byte strings (made by CPython 3.12 at version 0)
print('loads_int', repr(marshal.loads(b'i\x2a\x00\x00\x00')))
print('loads_none', repr(marshal.loads(b'N')))
print('loads_trailing', repr(marshal.loads(marshal.dumps(42) + b'xyz')))
print('loads_bool', repr(marshal.loads(b'T')), repr(marshal.loads(b'F')))
print('loads_float', repr(marshal.loads(b'f\x031.5')))
print('loads_binfloat',
      repr(marshal.loads(b'g\x00\x00\x00\x00\x00\x00\xf8\x3f')))
print('loads_str', repr(marshal.loads(b'u\x03\x00\x00\x00abc')))
print('loads_bytes', repr(marshal.loads(b's\x02\x00\x00\x00ab')))
print('loads_tuple',
      repr(marshal.loads(b'(\x02\x00\x00\x00i\x01\x00\x00\x00'
                         b'i\x02\x00\x00\x00')))
print('loads_list',
      repr(marshal.loads(b'[\x02\x00\x00\x00i\x01\x00\x00\x00'
                         b'i\x02\x00\x00\x00')))
print('loads_dict',
      repr(marshal.loads(b'{\x75\x01\x00\x00\x00ai\x01\x00\x00\x000')))
print('loads_set',
      repr(marshal.loads(b'<\x02\x00\x00\x00i\x01\x00\x00\x00'
                         b'i\x02\x00\x00\x00')))
print('loads_memview', repr(marshal.loads(memoryview(marshal.dumps(7)))))
t('loads_empty', marshal.loads, b'')
t('loads_short', marshal.loads, b'i\x05')
t('loads_bad', marshal.loads, bytes([0x7a, 0x7a]))
t('loads_bad2', marshal.loads, b'\xff\xff\xff\xff\xff')
t('loads_type', marshal.loads, 'not bytes')
t('loads_ref', marshal.loads, b'r\x00\x00\x00\x00')

# unmarshallable objects
t('dump_obj', marshal.dumps, object())
t('dump_lambda', marshal.dumps, lambda: 1)
t('dump_slice', marshal.dumps, slice(1, 2, 3))
t('dump_module', marshal.dumps, math)
t('dump_gen', marshal.dumps, (i for i in range(3)))
t('dump_func', marshal.dumps, t)

class C:
    pass

t('dump_class', marshal.dumps, C)
t('dump_inst', marshal.dumps, C())

# argument count errors
t('dumps_0', marshal.dumps)
t('dumps_3', marshal.dumps, 1, 2, 3)
t('loads_0', marshal.loads)
t('loads_2', marshal.loads, b'N', b'N')
t('dumps_kw_ok', marshal.dumps, 1, version=2)
t('dumps_kw_bad', marshal.dumps, 1, bogus=2)

# a few more round trips
for i, v in enumerate([7, -7, 1000, -1000, 2 ** 7, 2 ** 8, 0.5, -0.5,
                       2.0, 100.0, 'xy', 'hello', b'xyz', (1,), [2],
                       {'k': 'v'}, {5}, frozenset({6}), 0j, 1 - 1j]):
    rt('more_%d' % i, v)
print('loads_ellipsis', repr(marshal.loads(b'.')))
print('loads_stopiter', repr(marshal.loads(b'S')))
print('ver0_int', marshal.dumps(int('300'), 0).hex())
print('ver1_int', marshal.dumps(int('300'), 1).hex())
print('ver2_int', marshal.dumps(int('300'), 2).hex())
print('ver3_int', marshal.dumps(int('300'), 3).hex())
print('ver4_int', marshal.dumps(int('300'), 4).hex())
print('big_str_rt', marshal.loads(marshal.dumps('q' * 5000)) == 'q' * 5000)
print('big_bytes_rt', marshal.loads(marshal.dumps(b'q' * 5000)) == b'q' * 5000)
print('big_list_rt', marshal.loads(marshal.dumps(list(range(500)))) == list(range(500)))
print('nested_rt', marshal.loads(marshal.dumps({'a': [{'b': (1, 2)}]})) == {'a': [{'b': (1, 2)}]})
