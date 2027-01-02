# Golden generator for units/fpc/PyVm/test_VmSeq.pas. Run with:
#   PYTHONHASHSEED=0 python3.12 src/pyvmseq_goldens.py
# Made and verified with python3.12 3.12.16 (python3.12 -V); the C sources
# translated in VmSeq are the 3.12 branch at 3.12.15.
# The Pascal test checks the same values; the str hash of CPython with
# PYTHONHASHSEED=0 is the zero-secret siphash that PyHash uses, so set and
# dict orders are comparable.

def show(label, value):
    print(label + '=' + repr(value))

# ---- sets ----
s = set(['a', 'b', 'c', 'd', 'e'])
show('set_order', list(s))
show('set_len', len(s))
show('set_has_a', 'a' in s)
show('set_has_z', 'z' in s)
show('set_repr', repr(s))
s2 = set(['c', 'd', 'e', 'f', 'g'])
show('set_or', list(s | s2))
show('set_and', list(s & s2))
show('set_sub', list(s - s2))
show('set_xor', list(s ^ s2))
show('set_union_m', list(s.union(s2)))
show('set_inter_m', list(s.intersection(s2)))
show('set_diff_m', list(s.difference(s2)))
show('set_symdiff_m', list(s.symmetric_difference(s2)))
show('set_issubset', s.issubset(s2))
show('set_issuperset', s.issuperset(s2))
show('set_isdisjoint', s.isdisjoint(s2))
show('set_eq', s == s2)
show('set_ne', s != s2)
show('set_lt', s < s2)
show('set_le', s <= set(['a', 'b', 'c', 'd', 'e', 'f']))
show('set_gt', s > set(['a', 'b']))
show('set_ge', s >= set(['a', 'b', 'c']))
t = set(s)
t.add('z')
show('set_add', list(t))
t.discard('a')
show('set_discard', list(t))
t.discard('qq')
show('set_discard_missing', list(t))
show('set_copy_eq', t.copy() == t)
show('set_pop', s.pop())
show('set_pop_repr', repr(s))
try:
    set().pop()
except KeyError as e:
    show('set_pop_empty', str(e))
try:
    s.remove('qq')
except KeyError as e:
    show('set_remove_missing', str(e))
# int keys: resize and merge order
big = set(range(20))
show('set_int_order', list(big))
big2 = set(range(10, 30))
show('set_int_or', list(big | big2))
show('set_int_and', list(big & big2))
show('set_int_sub', list(big - big2))
small = set(range(5))
bigupdate = set(small)
bigupdate.update(big)
show('set_int_update', list(bigupdate))
show('set_sizeof_empty', set().__sizeof__())
show('set_sizeof_9', set(range(9)).__sizeof__())
show('set_sizeof_20', set(range(20)).__sizeof__())
# frozenset
f = frozenset(['a', 'b', 'c'])
show('frozenset_repr', repr(f))
show('frozenset_hash', hash(f))
show('frozenset_hash_ints', hash(frozenset(range(10))))
show('frozenset_idem', frozenset(f) is f)
show('frozenset_or', list(f | frozenset(['c', 'd'])))
show('frozenset_eq_set', f == set(['a', 'b', 'c']))
# set iterator
it = iter(set(['a', 'b', 'c']))
show('setiter_list', list(it))
it2 = iter(set(['a', 'b', 'c']))
next(it2)
try:
    it2.__length_hint__()
    s3 = set(['a', 'b', 'c'])
    it3 = iter(s3)
    next(it3)
    s3.add('z')
    next(it3)
except RuntimeError as e:
    show('setiter_changed', str(e))
# unhashable
try:
    hash(set(['a']))
except TypeError as e:
    show('set_unhashable', str(e))
try:
    set([[1]])
except TypeError as e:
    show('set_unhashable_add', str(e))
# set contains a set (frozenset fallback)
show('set_contains_frozenset', frozenset(['a']) in set([frozenset(['a'])]))

# ---- dicts ----
d = {'a': 1, 'b': 2, 'c': 3}
show('dict_order', list(d))
show('dict_values', list(d.values()))
show('dict_items', list(d.items()))
show('dict_repr', repr(d))
show('dict_len', len(d))
show('dict_get_a', d['a'])
show('dict_get_z', d.get('z'))
show('dict_get_z9', d.get('z', 9))
show('dict_contains', 'a' in d)
show('dict_contains_z', 'z' in d)
d2 = {'b': 20, 'd': 4}
show('dict_or', dict(d) | d2)
show('dict_eq', d == {'a': 1, 'b': 2, 'c': 3})
show('dict_ne', d != d2)
d3 = dict(d)
d3['b'] = 20
d3['d'] = 4
show('dict_ior', d3)
d4 = dict(d)
d4.update({'x': 9})
show('dict_update_dict', d4)
d5 = dict(d)
d5.update([('x', 9), ('y', 8)])
show('dict_update_pairs', d5)
d6 = dict(d)
d6.update(x=9)
show('dict_update_kw', d6)
show('dict_fromkeys', dict.fromkeys(['a', 'b'], 7))
show('dict_fromkeys_none', dict.fromkeys(['a', 'b']))
dsd = dict(d)
show('dict_setdefault', dsd.setdefault('z', 5))
show('dict_setdefault_there', dsd.setdefault('a', 5))
dp = dict(d)
show('dict_pop', dp.pop('b'))
show('dict_pop_default', dp.pop('zz', 42))
try:
    dp.pop('zz')
except KeyError as e:
    show('dict_pop_missing', str(e))
d7 = {'a': 1, 'b': 2, 'c': 3}
show('dict_popitem', d7.popitem())
show('dict_popitem2', d7.popitem())
try:
    {}.popitem()
except KeyError as e:
    show('dict_popitem_empty', str(e))
try:
    dict(d)['zz']
except KeyError as e:
    show('dict_missing', str(e))
d8 = {'a': 1}
del d8['a']
show('dict_del', d8)
try:
    del d8['a']
except KeyError as e:
    show('dict_del_missing', str(e))
show('dict_sizeof_empty', {}.__sizeof__())
show('dict_sizeof_1str', {'a': 1}.__sizeof__())
show('dict_sizeof_5int', {i: i for i in range(5)}.__sizeof__())
show('dict_sizeof_10int', {i: i for i in range(10)}.__sizeof__())
show('dict_clear', dict(d).clear())
# dict views (on a fresh dict)
d = {'a': 1, 'b': 2, 'c': 3}
v = d.keys()
show('keys_list', list(v))
show('keys_repr', repr(v))
show('keys_len', len(v))
show('keys_contains', 'a' in v)
show('keys_eq_set', v == {'a', 'b', 'c'})
show('keys_and', v & {'a', 'x'})
show('keys_or', v | {'x'})
show('keys_sub', v - {'a'})
show('keys_xor', sorted(v ^ {'a', 'x'}))
show('keys_isdisjoint', v.isdisjoint({'x', 'y'}))
show('keys_reversed', list(reversed(v)))
show('keys_lt', v < {'a', 'b', 'c', 'x'})
show('keys_mapping', type(v.mapping).__name__)
iv = d.items()
show('items_list', list(iv))
show('items_repr', repr(iv))
show('items_contains', ('a', 1) in iv)
show('items_contains_no', ('a', 2) in iv)
show('items_eq_set', iv == {('a', 1), ('b', 2), ('c', 3)})
show('items_and', iv & {('a', 1), ('x', 9)})
show('items_reversed', list(reversed(iv)))
vv = d.values()
show('values_list', list(vv))
show('values_repr', repr(vv))
show('values_reversed', list(reversed(vv)))
# dict iterators
show('dict_iter', list(iter(d)))
di = iter(d)
next(di)
d['new'] = 9
try:
    next(di)
except RuntimeError as e:
    show('dictiter_changed', str(e))
del d['new']
d9 = {'a': 1, 'b': 2}
di9 = iter(d9)
show('dictiter_hint', di9.__length_hint__())
next(di9)
show('dictiter_hint2', di9.__length_hint__())
show('dict_reversed', list(reversed(d)))
# dict update errors
try:
    dict(d).update([('a', 1, 2)])
except ValueError as e:
    show('dict_update_len', str(e))
try:
    dict(d).update([7])
except TypeError as e:
    show('dict_update_seq', str(e))

# ---- enumerate ----
show('enum_list', list(enumerate(['a', 'b', 'c'])))
show('enum_start', list(enumerate(['a', 'b'], 5)))
show('enum_start_kw', list(enumerate(['a', 'b'], start=7)))
show('enum_tuple', list(enumerate('ab')))
try:
    enumerate()
except TypeError as e:
    show('enum_noargs', str(e))
try:
    enumerate([], 1, 2)
except TypeError as e:
    show('enum_toomany', str(e))
try:
    enumerate([], bad=1)
except TypeError as e:
    show('enum_badkw', str(e))

# ---- reversed ----
show('rev_list', list(reversed([1, 2, 3])))
show('rev_tuple', list(reversed(('a', 'b'))))
show('rev_str', list(reversed('abc')))
r = reversed([1, 2, 3])
show('rev_hint', r.__length_hint__())
next(r)
show('rev_hint2', r.__length_hint__())
try:
    reversed(1)
except TypeError as e:
    show('rev_notrev', str(e))
show('rev_range', list(reversed(range(4))))

# ---- map, filter, zip ----
show('map_list', list(map(lambda x: x + 1, [1, 2, 3])))
show('map_multi', list(map(lambda x, y: x + y, [1, 2], [10, 20])))
show('map_short', list(map(lambda x, y: x + y, [1, 2, 3], [10, 20])))
try:
    map(lambda x: x)
except TypeError as e:
    show('map_noargs', str(e))
show('filter_none', list(filter(None, [0, 1, '', 'a', 0.0, 2])))
show('filter_func', list(filter(lambda x: x > 1, [1, 2, 3])))
show('filter_bool', list(filter(bool, [0, 1, 2])))
show('zip_list', list(zip([1, 2], ['a', 'b'])))
show('zip_uneven', list(zip([1, 2, 3], ['a', 'b'])))
show('zip_empty', list(zip()))
show('zip_one', list(zip([1, 2])))
try:
    list(zip([1, 2], ['a'], strict=True))
except ValueError as e:
    show('zip_strict_short', str(e))
try:
    list(zip([1], ['a', 'b'], strict=True))
except ValueError as e:
    show('zip_strict_long', str(e))
try:
    list(zip([1, 2], ['a', 'b', 'c'], strict=True))
except ValueError as e:
    show('zip_strict_long2', str(e))
show('zip_strict_ok', list(zip([1, 2], ['a', 'b'], strict=True)))
try:
    zip([1], bad=1)
except TypeError as e:
    show('zip_badkw', str(e))
