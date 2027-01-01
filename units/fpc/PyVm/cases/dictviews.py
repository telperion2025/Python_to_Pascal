def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# dict views basics
d = {'a': 1, 'b': 2, 'c': 3}
keys = d.keys()
values = d.values()
items = d.items()

print('keys type', type(keys).__name__)
print('values type', type(values).__name__)
print('items type', type(items).__name__)

print('keys list', list(keys))
print('values list', list(values))
print('items list', list(items))

print('keys len', len(keys))
print('values len', len(values))
print('items len', len(items))

# views are dynamic
d2 = {'a': 1}
k2 = d2.keys()
v2 = d2.values()
i2 = d2.items()
print('before', list(k2), list(v2), list(i2))
d2['b'] = 2
print('after add', list(k2), list(v2), list(i2))
del d2['a']
print('after del', list(k2), list(v2), list(i2))
d2['a'] = 99
print('after readd', list(k2), list(v2), list(i2))

# keys view set operations (operators only)
d3 = {'a': 1, 'b': 2}
d4 = {'b': 2, 'c': 3}
k3 = d3.keys()
k4 = d4.keys()

print('and', sorted(k3 & k4))
print('or', sorted(k3 | k4))
print('sub', sorted(k3 - k4))
print('xor', sorted(k3 ^ k4))

# keys view subset/superset operators
print('subset', k3 <= k4)
print('subset2', k3 <= {'a': 1, 'b': 2, 'c': 3}.keys())
print('superset', k3 >= k4)
print('superset2', {'a': 1, 'b': 2, 'c': 3}.keys() >= k3)
print('proper subset', k3 < {'a': 1, 'b': 2, 'c': 3}.keys())
print('proper superset', {'a': 1, 'b': 2, 'c': 3}.keys() > k3)
print('not subset', k3 < k4)

# keys view isdisjoint method
print('isdisjoint', k3.isdisjoint(k4))
print('isdisjoint2', k3.isdisjoint({'x': 1}.keys()))
print('isdisjoint self', k3.isdisjoint(k3))
print('isdisjoint empty', k3.isdisjoint({}.keys()))

# keys view has no named set methods
print('has intersection', hasattr(k3, 'intersection'))
print('has union', hasattr(k3, 'union'))
print('has difference', hasattr(k3, 'difference'))
print('has symmetric_difference', hasattr(k3, 'symmetric_difference'))
print('has issubset', hasattr(k3, 'issubset'))
print('has issuperset', hasattr(k3, 'issuperset'))
print('has isdisjoint', hasattr(k3, 'isdisjoint'))

# items view set operations
d5 = {'a': 1, 'b': 2}
d6 = {'b': 2, 'c': 3}
i5 = d5.items()
i6 = d6.items()

print('items and', sorted(i5 & i6))
print('items or', sorted(i5 | i6))
print('items sub', sorted(i5 - i6))
print('items xor', sorted(i5 ^ i6))

# items view subset
print('items subset', i5 <= i6)
print('items subset2', i5 <= {'a': 1, 'b': 2, 'c': 3}.items())
print('items proper subset', i5 < {'a': 1, 'b': 2, 'c': 3}.items())
print('items superset', i5 >= i6)

# items view isdisjoint
print('items isdisjoint', i5.isdisjoint(i6))
print('items isdisjoint2', i5.isdisjoint({'x': 9}.items()))

# items view has no named set methods
print('items has intersection', hasattr(i5, 'intersection'))
print('items has union', hasattr(i5, 'union'))
print('items has isdisjoint', hasattr(i5, 'isdisjoint'))

# values view (no set operations)
v5 = d5.values()
v6 = d6.values()
err('values and', lambda: v5 & v6)
err('values or', lambda: v5 | v6)
err('values sub', lambda: v5 - v6)
err('values xor', lambda: v5 ^ v6)
err('values le', lambda: v5 <= v6)
err('values isdisjoint', lambda: v5.isdisjoint(v6))
print('values eq', v5 == v6)
print('values ne', v5 != v6)
print('values has isdisjoint', hasattr(v5, 'isdisjoint'))
print('values has intersection', hasattr(v5, 'intersection'))

# views equality
print('keys eq', {'a': 1}.keys() == {'a': 2}.keys())
print('keys ne', {'a': 1}.keys() != {'b': 1}.keys())
print('keys eq dict', {'a': 1}.keys() == {'a': 1})
print('items eq', {'a': 1}.items() == {'a': 1}.items())
print('items ne', {'a': 1}.items() != {'a': 2}.items())
print('values eq', {'a': 1}.values() == {'a': 1}.values())
print('values ne', {'a': 1}.values() != {'a': 2}.values())

# views contains
print('keys contains', 'a' in d.keys())
print('keys not contains', 'z' in d.keys())
print('values contains', 1 in d.values())
print('values not contains', 99 in d.values())
print('items contains', ('a', 1) in d.items())
print('items not contains', ('a', 2) in d.items())

# views iteration
print('keys iter', [k for k in d.keys()])
print('values iter', [v for v in d.values()])
print('items iter', [i for i in d.items()])

# views reversed
d7 = {'a': 1, 'b': 2, 'c': 3}
print('keys reversed', list(reversed(d7.keys())))
print('values reversed', list(reversed(d7.values())))
print('items reversed', list(reversed(d7.items())))

# views bool
print('keys bool', bool({}.keys()))
print('keys bool2', bool({'a': 1}.keys()))
print('values bool', bool({}.values()))
print('items bool', bool({}.items()))

# views repr
print('keys repr', repr({'a': 1}.keys()))
print('values repr', repr({'a': 1}.values()))
print('items repr', repr({'a': 1}.items()))

# views hash (unhashable)
err('keys hash', hash, {'a': 1}.keys())
print('values hashable', hasattr({'a': 1}.values(), '__hash__'))
err('items hash', hash, {'a': 1}.items())

# views indexing (not supported)
err('keys index', lambda: {'a': 1}.keys()[0])
err('values index', lambda: {'a': 1}.values()[0])
err('items index', lambda: {'a': 1}.items()[0])

# views slicing (not supported)
err('keys slice', lambda: {'a': 1}.keys()[0:1])

# views add (not supported)
err('keys add', lambda: {'a': 1}.keys() + {'b': 2}.keys())

# views mul (not supported)
err('keys mul', lambda: {'a': 1}.keys() * 2)

# empty views
e = {}
print('empty keys', list(e.keys()))
print('empty values', list(e.values()))
print('empty items', list(e.items()))
print('empty keys len', len(e.keys()))
print('empty keys bool', bool(e.keys()))

# empty keys set operations
e1 = {}.keys()
e2 = {}.keys()
print('empty and', list(e1 & e2))
print('empty or', list(e1 | e2))
print('empty sub', list(e1 - e2))
print('empty xor', list(e1 ^ e2))
print('empty subset', e1 <= e2)
print('empty proper subset', e1 < e2)
print('empty isdisjoint', e1.isdisjoint(e2))

# views from dict with various key types
d8 = {1: 'a', 'b': 2, (3,): 3}
print('mixed keys', sorted([k for k in d8.keys()], key=str))
print('mixed values', sorted([v for v in d8.values()], key=str))
print('mixed items len', len(list(d8.items())))

# views are iterable, not iterators
d9 = {'a': 1}
k9 = d9.keys()
print('keys iter type', type(iter(k9)).__name__)
print('keys is iterator', hasattr(k9, '__next__'))

# multiple iterations
print('iter1', list(k9))
print('iter2', list(k9))

# views after clear
d10 = {'a': 1}
k10 = d10.keys()
d10.clear()
print('after clear', list(k10))

# views after update
d11 = {'a': 1}
k11 = d11.keys()
d11.update({'b': 2, 'c': 3})
print('after update', sorted(k11))

# views after pop
d12 = {'a': 1, 'b': 2}
k12 = d12.keys()
d12.pop('a')
print('after pop', list(k12))

# views after popitem
d13 = {'a': 1, 'b': 2}
k13 = d13.keys()
d13.popitem()
print('after popitem', list(k13))

# views after setdefault
d14 = {'a': 1}
k14 = d14.keys()
d14.setdefault('b', 2)
print('after setdefault', sorted(k14))

# keys view with non-string keys
d15 = {1: 'a', 2.5: 'b', True: 'c', None: 'd', (1, 2): 'e'}
print('various keys len', len(d15.keys()))
print('various keys contains 1', 1 in d15.keys())
print('various keys contains 1.0', 1.0 in d15.keys())
print('various keys contains True', True in d15.keys())

# items view with tuple values
d16 = {'a': (1, 2), 'b': (3, 4)}
print('tuple values items', list(d16.items()))
print('tuple values contains', ('a', (1, 2)) in d16.items())

# items view with list values (unhashable in set ops)
d17 = {'a': [1, 2]}
err('items with list and', lambda: d17.items() & d17.items())
print('items with list contains', ('a', [1, 2]) in d17.items())

# values view with unhashable values
d18 = {'a': [1], 'b': [2]}
print('unhashable values', list(d18.values()))
print('unhashable values contains', [1] in d18.values())

# keys view set ops with mixed types
d19 = {1: 'a', 'b': 2}
d20 = {'b': 2, 3.0: 'c'}
print('mixed and', sorted(d19.keys() & d20.keys(), key=str))
print('mixed or', sorted(d19.keys() | d20.keys(), key=str))

# views comparison with non-view
print('keys eq set', {'a': 1}.keys() == {'a'})
print('keys eq list', {'a': 1}.keys() == ['a'])
print('keys eq dict', {'a': 1}.keys() == {'a': 1})

# items view comparison
print('items eq set', {'a': 1}.items() == {('a', 1)})
print('items eq list', {'a': 1}.items() == [('a', 1)])

# values view comparison (identity-based)
v19 = {'a': 1}.values()
v20 = {'a': 1}.values()
print('values eq identity', v19 == v20)

# views from same dict
d27 = {'a': 1, 'b': 2}
k27a = d27.keys()
k27b = d27.keys()
print('same dict keys eq', k27a == k27b)
print('same dict keys is', k27a is k27b)

# views from equal dicts
d28a = {'a': 1}
d28b = {'a': 1}
print('equal dicts keys eq', d28a.keys() == d28b.keys())
print('equal dicts values eq', d28a.values() == d28b.values())
print('equal dicts items eq', d28a.items() == d28b.items())

# views from unequal dicts
d29a = {'a': 1}
d29b = {'a': 2}
print('unequal dicts keys eq', d29a.keys() == d29b.keys())
print('unequal dicts values eq', d29a.values() == d29b.values())
print('unequal dicts items eq', d29a.items() == d29b.items())

# views from dicts with different keys
d30a = {'a': 1}
d30b = {'b': 1}
print('diff keys keys eq', d30a.keys() == d30b.keys())
print('diff keys values eq', d30a.values() == d30b.values())

# keys view subset of itself
k23 = {'a': 1, 'b': 2}.keys()
print('self subset', k23 <= k23)
print('self proper subset', k23 < k23)
print('self superset', k23 >= k23)
print('self proper superset', k23 > k23)
print('self isdisjoint', k23.isdisjoint(k23))

# keys view with dict (operators work with any set-like)
e3 = {'a': 1}.keys()
print('keys and set', sorted(e3 & {'a', 'b'}))
print('keys or set', sorted(e3 | {'b', 'c'}))
print('keys sub set', sorted(e3 - {'a'}))
print('keys and dict', sorted(e3 & {'a': 1, 'b': 2}))
print('keys or dict', sorted(e3 | {'b': 2}))

# items view with set
i19 = {'a': 1}.items()
print('items and set', sorted(i19 & {('a', 1), ('b', 2)}))

# views iteration order matches dict order
d21 = {}
d21['c'] = 3
d21['a'] = 1
d21['b'] = 2
print('order keys', list(d21.keys()))
print('order values', list(d21.values()))
print('order items', list(d21.items()))

# views after reorder
d22 = {'a': 1, 'b': 2}
k22 = d22.keys()
val = d22.pop('a')
d22['a'] = val
print('after reorder', list(k22))

# views len after operations
d23 = {'a': 1, 'b': 2, 'c': 3}
k23b = d23.keys()
print('len before', len(k23b))
del d23['a']
print('len after del', len(k23b))
d23['d'] = 4
print('len after add', len(k23b))

# views bool after operations
d24 = {'a': 1}
k24 = d24.keys()
print('bool before', bool(k24))
d24.clear()
print('bool after', bool(k24))

# views contains after operations
d25 = {'a': 1}
k25 = d25.keys()
print('contains before', 'a' in k25)
del d25['a']
print('contains after', 'a' in k25)

# views iteration after operations
d26 = {'a': 1, 'b': 2}
k26 = d26.keys()
print('iter before', list(k26))
d26['c'] = 3
print('iter after', list(k26))

# views repr shows dict
d31 = {'a': 1, 'b': 2}
print('keys repr', repr(d31.keys()))
print('values repr', repr(d31.values()))
print('items repr', repr(d31.items()))

# views str
print('keys str', str(d31.keys()))

# views type name
print('keys type name', type(d31.keys()).__name__)
print('values type name', type(d31.values()).__name__)
print('items type name', type(d31.items()).__name__)

# views mapping attribute
print('keys mapping', d31.keys().mapping is d31)
print('values mapping', d31.values().mapping is d31)
print('items mapping', d31.items().mapping is d31)

# keys view isdisjoint with various
d32 = {'a': 1, 'b': 2}
print('isdisjoint overlap', d32.keys().isdisjoint({'b': 2}.keys()))
print('isdisjoint no overlap', d32.keys().isdisjoint({'c': 3}.keys()))
print('isdisjoint with set', d32.keys().isdisjoint({'a', 'b'}))
print('isdisjoint with list', d32.keys().isdisjoint(['a', 'b']))

# items view isdisjoint
print('items isdisjoint overlap', d32.items().isdisjoint({'a': 1}.items()))
print('items isdisjoint no overlap', d32.items().isdisjoint({'c': 3}.items()))

# keys view operators with non-view iterables
k32 = d32.keys()
print('and with set', sorted(k32 & {'a', 'x'}))
print('or with set', sorted(k32 | {'x', 'y'}))
print('sub with set', sorted(k32 - {'a'}))
print('xor with set', sorted(k32 ^ {'b', 'x'}))
print('and with list', sorted(k32 & ['a', 'x']))
print('or with list', sorted(k32 | ['x', 'y']))

# keys view subset with non-view
print('subset with set', k32 <= {'a', 'b', 'c'})
err('subset with list', lambda: k32 <= ['a', 'b', 'c'])
print('superset with set', k32 >= {'a'})

# items view operators with non-view
i32 = d32.items()
print('items and with set', sorted(i32 & {('a', 1), ('x', 9)}))
print('items or with set', sorted(i32 | {('x', 9)}))

# keys view chained operations
k33 = {'a': 1, 'b': 2}.keys()
k34 = {'b': 2, 'c': 3}.keys()
k35 = {'c': 3, 'd': 4}.keys()
print('chain and', sorted(k33 & k34 & k35))
print('chain or', sorted(k33 | k34 | k35))

# views final
d36 = {'x': 10, 'y': 20, 'z': 30}
print('final keys', sorted(d36.keys()))
print('final values', sorted(d36.values()))
print('final items', sorted(d36.items()))
print('final keys len', len(d36.keys()))
print('final values len', len(d36.values()))
print('final items len', len(d36.items()))
print('final keys contains', 'x' in d36.keys())
print('final values contains', 10 in d36.values())
print('final items contains', ('x', 10) in d36.items())
print('final keys bool', bool(d36.keys()))
print('final keys repr', repr(d36.keys()))
print('final keys mapping', d36.keys().mapping is d36)