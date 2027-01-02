def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# dict basics
print('empty', {})
print('simple', {'a': 1, 'b': 2})
print('mixed keys', {1: 'a', 'b': 2, (3,): 3})
print('len', len({'a': 1, 'b': 2}))
print('len empty', len({}))
print('from pairs', dict([('a', 1), ('b', 2)]))
print('from kwargs', dict(a=1, b=2))
print('from dict', dict({'a': 1}))
print('from iterable', dict([('x', 10)]))
err('from bad', dict, [1, 2])
err('from odd', dict, [('a', 1, 2)])

# dict access
d = {'a': 1, 'b': 2, 'c': 3}
print('get a', d['a'])
print('get missing', end=' ')
err('get missing', lambda: d['z'])
print('get method', d.get('a'))
print('get method missing', d.get('z'))
print('get method default', d.get('z', 99))
print('setdefault existing', d.setdefault('a', 99))
print('setdefault new', d.setdefault('z', 99))
print('after setdefault', d)

# dict assignment
d2 = {}
d2['a'] = 1
print('assign', d2)
d2['a'] = 2
print('reassign', d2)
d2['b'] = 3
print('add key', d2)
del d2['a']
print('del key', d2)
err('del missing', lambda: d2.__delitem__('z'))

# dict methods
print('keys', list(d.keys()))
print('values', list(d.values()))
print('items', list(d.items()))
print('keys type', type(d.keys()).__name__)
print('values type', type(d.values()).__name__)
print('items type', type(d.items()).__name__)

# dict iteration
print('iter keys', [k for k in d])
print('iter items', [(k, v) for k, v in d.items()])
print('iter values', [v for v in d.values()])

# dict membership
print('in key', 'a' in d)
print('not in key', 'z' in d)
print('in empty', 'a' in {})
err('in unhashable', lambda: [] in d)

# dict comparison
print('eq', {'a': 1} == {'a': 1})
print('ne', {'a': 1} != {'a': 2})
print('ne keys', {'a': 1} != {'b': 1})
print('eq order', {'a': 1, 'b': 2} == {'b': 2, 'a': 1})
err('lt', lambda: {'a': 1} < {'a': 2})

# dict copy
d3 = {'a': 1, 'b': [2, 3]}
d4 = d3.copy()
print('copy eq', d3 == d4)
d4['a'] = 99
print('copy independent', d3['a'])
d4['b'].append(4)
print('copy shallow', d3['b'])

# dict update
d5 = {'a': 1}
d5.update({'b': 2})
print('update dict', d5)
d5.update([('c', 3)])
print('update pairs', d5)
d5.update(d=4)
print('update kwargs', d5)
d5.update({'a': 99})
print('update overwrite', d5)

# dict pop
d6 = {'a': 1, 'b': 2}
print('pop', d6.pop('a'))
print('after pop', d6)
print('pop default', d6.pop('z', 99))
err('pop missing', d6.pop, 'z')
print('popitem', d6.popitem())
print('after popitem', d6)
err('popitem empty', {}.popitem)

# dict clear
d7 = {'a': 1}
d7.clear()
print('clear', d7)

# dict fromkeys
print('fromkeys', dict.fromkeys(['a', 'b', 'c']))
print('fromkeys value', dict.fromkeys(['a', 'b'], 0))
print('fromkeys tuple', dict.fromkeys(('x', 'y'), None))

# dict hash (unhashable)
err('hash dict', hash, {'a': 1})

# dict bool
print('bool empty', bool({}))
print('bool nonempty', bool({'a': 1}))

# dict with various key types
d8 = {1: 'int', 1.0: 'float', True: 'bool'}
print('numeric keys', d8)
print('numeric len', len(d8))
d9 = {(1, 2): 'tuple', 'str': 'string', frozenset({1}): 'frozenset'}
print('hashable keys', len(d9))
err('list key', lambda: {[1]: 'a'})
err('dict key', lambda: {{'a': 1}: 'b'})
err('set key', lambda: {{1, 2}: 'a'})

# dict nested
d10 = {'a': {'b': {'c': 1}}}
print('nested', d10['a']['b']['c'])
d10['a']['b']['c'] = 99
print('nested mutate', d10)

# dict get with default
d11 = {'a': 1}
print('get default none', d11.get('z'))
print('get default val', d11.get('z', 'default'))
print('get existing', d11.get('a', 'default'))

# dict setdefault
d12 = {}
print('setdefault new', d12.setdefault('x', 10))
print('setdefault existing', d12.setdefault('x', 20))
print('setdefault result', d12)

# dict pop with default
d13 = {'a': 1, 'b': 2}
print('pop existing', d13.pop('a'))
print('pop default', d13.pop('z', 'missing'))
print('after pops', d13)

# dict popitem
d14 = {'a': 1, 'b': 2, 'c': 3}
item = d14.popitem()
print('popitem', item)
print('after popitem len', len(d14))

# dict iteration order (insertion order in 3.7+)
d15 = {}
d15['c'] = 3
d15['a'] = 1
d15['b'] = 2
print('order', list(d15.keys()))
print('order values', list(d15.values()))
print('order items', list(d15.items()))

# dict order preserved after delete and reinsert
d16 = {'a': 1, 'b': 2, 'c': 3}
del d16['a']
d16['a'] = 1
print('order after del reinsert', list(d16.keys()))

# dict update preserves order
d17 = {'a': 1, 'b': 2}
d17.update({'c': 3, 'a': 99})
print('order after update', list(d17.keys()))

# dict move to end (del and reinsert)
d18 = {'a': 1, 'b': 2, 'c': 3}
val = d18.pop('a')
d18['a'] = val
print('move to end', list(d18.keys()))

# dict views are dynamic
d19 = {'a': 1}
keys = d19.keys()
print('view before', list(keys))
d19['b'] = 2
print('view after', list(keys))

# dict views support set operations
d20 = {'a': 1, 'b': 2}
d21 = {'b': 2, 'c': 3}
print('keys and', list(d20.keys() & d21.keys()))
print('keys or', sorted(d20.keys() | d21.keys()))
print('keys sub', list(d20.keys() - d21.keys()))
print('keys xor', sorted(d20.keys() ^ d21.keys()))

# dict items view set operations
print('items and', list(d20.items() & d21.items()))

# dict equality with different types
print('eq list', {'a': 1} == [('a', 1)])
print('ne list', {'a': 1} != [('a', 1)])

# dict contains with eq
print('contains int float', 1 in {1.0: 'a'})
print('contains bool int', True in {1: 'a'})

# dict get with eq
print('get int float', {1.0: 'a'}.get(1))
print('get bool int', {1: 'a'}.get(True))

# dict set with eq
d22 = {}
d22[1] = 'int'
d22[1.0] = 'float'
print('eq key overwrite', d22)
print('eq key len', len(d22))

# dict del with eq
d23 = {1: 'a', 2: 'b'}
del d23[1.0]
print('del eq key', d23)

# dict pop with eq
d24 = {1: 'a', 2: 'b'}
print('pop eq key', d24.pop(True))

# dict nested access
d25 = {'a': {'b': [1, 2, {'c': 3}]}}
print('deep access', d25['a']['b'][2]['c'])

# dict from zip
print('from zip', dict(zip(['a', 'b'], [1, 2])))

# dict from enumerate
print('from enum', dict(enumerate(['a', 'b'])))

# dict comprehension
print('comp', {x: x * 2 for x in range(3)})
print('comp filter', {x: x for x in range(5) if x % 2 == 0})
print('comp items', {v: k for k, v in {'a': 1, 'b': 2}.items()})

# dict merge (3.9+)
d26 = {'a': 1, 'b': 2}
d27 = {'b': 99, 'c': 3}
print('merge |', d26 | d27)
print('merge original', d26)
d26 |= d27
print('merge |=', d26)

# dict reverse (3.8+)
d28 = {'a': 1, 'b': 2, 'c': 3}
print('reversed', list(reversed(d28)))
print('reversed items', list(reversed(list(d28.items()))))

# dict max/min
print('max key', max({'a': 1, 'b': 2}))
print('min key', min({'a': 1, 'b': 2}))
print('max value', max({'a': 1, 'b': 2}.values()))
print('min value', min({'a': 1, 'b': 2}.values()))
err('max empty', max, {})

# dict sum
print('sum values', sum({'a': 1, 'b': 2}.values()))
print('sum empty', sum({}.values()))

# dict any/all
print('any values', any({'a': 0, 'b': 1}.values()))
print('all values', all({'a': 1, 'b': 2}.values()))
print('any empty', any({}.values()))
print('all empty', all({}.values()))

# dict sorted
print('sorted keys', sorted({'b': 1, 'a': 2}))
print('sorted items', sorted({'b': 1, 'a': 2}.items()))
print('sorted by value', sorted({'a': 2, 'b': 1}.items(), key=lambda x: x[1]))

# dict len after operations
d29 = {'a': 1, 'b': 2, 'c': 3}
print('len initial', len(d29))
d29['d'] = 4
print('len after add', len(d29))
del d29['a']
print('len after del', len(d29))
d29.clear()
print('len after clear', len(d29))

# dict bool after operations
d30 = {'a': 1}
print('bool before', bool(d30))
d30.clear()
print('bool after clear', bool(d30))

# dict with None
d31 = {None: 'none', 'a': None}
print('none key', d31[None])
print('none value', d31['a'])
print('none in', None in d31)

# dict with bool keys
d32 = {True: 'yes', False: 'no'}
print('bool keys', d32[True])
print('bool keys 1', d32[1])
print('bool len', len({True: 1, 1: 2}))

# dict with int and float keys
d33 = {1: 'int', 2.5: 'float'}
print('int key', d33[1])
print('float key', d33[2.5])
print('int as float', d33[1.0])

# dict with tuple keys
d34 = {(1, 2): 'a', (3, 4): 'b'}
print('tuple key', d34[(1, 2)])
print('tuple in', (1, 2) in d34)

# dict with frozenset keys
d35 = {frozenset({1, 2}): 'a'}
print('frozenset key', d35[frozenset({1, 2})])

# dict with string keys
d36 = {'hello': 'world'}
print('str key', d36['hello'])

# dict with bytes keys
d37 = {b'a': 1}
print('bytes key', d37[b'a'])

# dict with complex keys (if hashable)
try:
    d38 = {complex(1, 2): 'a'}
    print('complex key', d38[complex(1, 2)])
except TypeError as e:
    print('complex key', type(e).__name__, str(e))

# dict getitem errors
err('getitem missing', lambda: {}['a'])
err('getitem unhashable', lambda: {}[[]])

# dict setitem errors
err('setitem unhashable', lambda: {}.__setitem__([], 1))

# dict delitem errors
err('delitem missing', lambda: {}.__delitem__('a'))
err('delitem unhashable', lambda: {}.__delitem__([]))

# dict contains errors
err('contains unhashable', lambda: [] in {})

# dict pop errors
err('pop no default', {}.pop, 'a')

# dict popitem errors
err('popitem empty', {}.popitem)

# dict update errors
err('update bad', lambda: {}.update(1))
err('update bad pair', lambda: {}.update([(1, 2, 3)]))

# dict fromkeys errors
err('fromkeys unhashable', dict.fromkeys, [[1]])

# dict copy is shallow
d39 = {'a': [1, 2]}
d40 = d39.copy()
d40['a'].append(3)
print('shallow copy', d39['a'])

# dict equality deep
print('deep eq', {'a': {'b': 1}} == {'a': {'b': 1}})
print('deep ne', {'a': {'b': 1}} != {'a': {'b': 2}})

# dict with default factory pattern (manual)
d41 = {}
for k in ['a', 'b', 'a', 'c']:
    d41[k] = d41.get(k, 0) + 1
print('counting', d41)

# dict invert
d42 = {'a': 1, 'b': 2, 'c': 1}
inv = {}
for k, v in d42.items():
    inv.setdefault(v, []).append(k)
print('invert', inv)

# dict filter
d43 = {'a': 1, 'b': 2, 'c': 3, 'd': 4}
filtered = {k: v for k, v in d43.items() if v % 2 == 0}
print('filter', filtered)

# dict map
d44 = {'a': 1, 'b': 2}
mapped = {k: v * 10 for k, v in d44.items()}
print('map', mapped)

# dict merge multiple
d45 = {'a': 1}
d46 = {'b': 2}
d47 = {'c': 3}
merged = {**d45, **d46, **d47}
print('merge unpack', merged)

# dict with duplicate keys in literal
d48 = {'a': 1, 'a': 2}
print('dup keys', d48)

# dict order with duplicate
d49 = {}
d49['a'] = 1
d49['b'] = 2
d49['a'] = 3
print('order dup', list(d49.keys()))
print('value dup', d49['a'])

# dict views len
print('keys len', len({'a': 1, 'b': 2}.keys()))
print('values len', len({'a': 1, 'b': 2}.values()))
print('items len', len({'a': 1, 'b': 2}.items()))

# dict views contains
print('keys contains', 'a' in {'a': 1}.keys())
print('values contains', 1 in {'a': 1}.values())
print('items contains', ('a', 1) in {'a': 1}.items())

# dict views iteration
print('keys iter', [k for k in {'a': 1, 'b': 2}.keys()])
print('values iter', [v for v in {'a': 1, 'b': 2}.values()])
print('items iter', [i for i in {'a': 1, 'b': 2}.items()])

# dict views reversed
print('keys reversed', list(reversed({'a': 1, 'b': 2}.keys())))

# dict views equality
print('keys eq', {'a': 1}.keys() == {'a': 2}.keys())
print('keys ne', {'a': 1}.keys() != {'b': 1}.keys())
print('items eq', {'a': 1}.items() == {'a': 1}.items())
print('items ne', {'a': 1}.items() != {'a': 2}.items())

# dict views set operations
d50 = {'a': 1, 'b': 2}
d51 = {'b': 2, 'c': 3}
print('keys intersection', sorted(d50.keys() & d51.keys()))
print('keys union', sorted(d50.keys() | d51.keys()))
print('keys difference', sorted(d50.keys() - d51.keys()))
print('keys symdiff', sorted(d50.keys() ^ d51.keys()))
print('items intersection', list(d50.items() & d51.items()))

# dict views subset/superset
print('keys subset', d50.keys() <= d51.keys())
print('keys superset', d50.keys() >= d51.keys())
print('keys proper subset', d50.keys() < {'a': 1, 'b': 2, 'c': 3}.keys())

# dict get with complex default
d52 = {'a': [1, 2]}
print('get list default', d52.get('b', []))

# dict setdefault with mutable default
d53 = {}
d53.setdefault('a', []).append(1)
d53.setdefault('a', []).append(2)
print('setdefault mutable', d53)

# dict pop with mutable default
d54 = {'a': [1]}
print('pop mutable', d54.pop('a', []))

# dict nested get
d55 = {'a': {'b': {'c': 1}}}
print('nested get', d55.get('a', {}).get('b', {}).get('c'))
print('nested get missing', d55.get('x', {}).get('y', {}).get('z', 'default'))

# dict flatten
d56 = {'a': 1, 'b': {'c': 2, 'd': 3}}
def flatten(d, prefix=''):
    result = {}
    for k, v in d.items():
        key = prefix + k
        if isinstance(v, dict):
            result.update(flatten(v, key + '.'))
        else:
            result[key] = v
    return result
print('flatten', flatten(d56))

# dict group by
d57 = [('a', 1), ('b', 2), ('a', 3), ('c', 1)]
grouped = {}
for k, v in d57:
    grouped.setdefault(k, []).append(v)
print('grouped', grouped)

# dict counter pattern
d58 = {}
for x in [1, 2, 1, 3, 1, 2]:
    d58[x] = d58.get(x, 0) + 1
print('counter', d58)

# dict most common
d59 = {'a': 3, 'b': 1, 'c': 2}
most = max(d59.items(), key=lambda x: x[1])
print('most common', most)

# dict sort by value
d60 = {'a': 3, 'b': 1, 'c': 2}
sorted_by_val = sorted(d60.items(), key=lambda x: x[1])
print('sort by value', sorted_by_val)

# dict sort by key
d61 = {'c': 3, 'a': 1, 'b': 2}
sorted_by_key = sorted(d61.items())
print('sort by key', sorted_by_key)

# dict reverse sort
d62 = {'a': 1, 'b': 2, 'c': 3}
rev = sorted(d62.items(), reverse=True)
print('reverse sort', rev)

# dict with range keys
d63 = {i: i * i for i in range(5)}
print('range keys', d63)

# dict with enumerate
d64 = {i: v for i, v in enumerate(['a', 'b', 'c'])}
print('enum dict', d64)

# dict with zip
d65 = dict(zip('abc', range(3)))
print('zip dict', d65)

# dict swap keys values
d66 = {'a': 1, 'b': 2}
swapped = {v: k for k, v in d66.items()}
print('swapped', swapped)

# dict chain access
d67 = {'a': {'b': {'c': {'d': 42}}}}
print('chain', d67['a']['b']['c']['d'])

# dict safe get chain
d68 = {'a': {'b': 1}}
print('safe chain', d68.get('a', {}).get('b', 0))
print('safe chain missing', d68.get('x', {}).get('y', 0))

# dict default dict pattern
d69 = {}
for k in ['x', 'y', 'x']:
    if k not in d69:
        d69[k] = []
    d69[k].append(1)
print('default pattern', d69)

# dict with tuple values
d70 = {'a': (1, 2), 'b': (3, 4)}
print('tuple values', d70['a'])

# dict with list values
d71 = {'a': [1, 2], 'b': [3, 4]}
print('list values', d71['a'])
d71['a'].append(5)
print('list values mutated', d71)

# dict with set values
d72 = {'a': {1, 2}, 'b': {3, 4}}
print('set values', sorted(d72['a']))

# dict with dict values
d73 = {'a': {'x': 1}, 'b': {'y': 2}}
print('dict values', d73['a']['x'])

# dict update with self
d74 = {'a': 1}
d74.update(d74)
print('update self', d74)

# dict clear then reuse
d75 = {'a': 1}
d75.clear()
d75['b'] = 2
print('clear reuse', d75)

# dict pop all
d76 = {'a': 1, 'b': 2}
while d76:
    d76.popitem()
print('pop all', d76)

# dict del all
d77 = {'a': 1, 'b': 2}
for k in list(d77.keys()):
    del d77[k]
print('del all', d77)

# dict iteration during change (safe)
d78 = {'a': 1, 'b': 2, 'c': 3}
for k in list(d78.keys()):
    if d78[k] % 2 == 0:
        del d78[k]
print('safe del during iter', d78)

# dict values view changes
d79 = {'a': 1}
vals = d79.values()
d79['a'] = 99
print('values view dynamic', list(vals))

# dict items view changes
d80 = {'a': 1}
items = d80.items()
d80['a'] = 99
print('items view dynamic', list(items))

# dict keys view changes
d81 = {'a': 1}
keys = d81.keys()
d81['b'] = 2
print('keys view dynamic', list(keys))

# dict from list of tuples with duplicates
d82 = dict([('a', 1), ('b', 2), ('a', 3)])
print('from dup pairs', d82)

# dict with None key and value
d83 = {None: None}
print('none both', d83[None])

# dict equality with same items different order
print('eq diff order', {'a': 1, 'b': 2} == {'b': 2, 'a': 1})

# dict hash of keys
d84 = {'a': 1}
print('hash key', hash('a') == hash('a'))

# dict key must be hashable
err('unhashable key list', lambda: {[1, 2]: 'a'})
err('unhashable key dict', lambda: {{'x': 1}: 'a'})
err('unhashable key set', lambda: {{1, 2}: 'a'})
err('unhashable key bytearray', lambda: {bytearray(b'a'): 1})

# dict with frozenset (hashable)
d85 = {frozenset([1, 2]): 'fs'}
print('frozenset key ok', d85[frozenset([1, 2])])

# dict with tuple containing hashable
d86 = {(1, 'a', (2, 3)): 'nested'}
print('nested tuple key', d86[(1, 'a', (2, 3))])

# dict with tuple containing unhashable
err('tuple with list', lambda: {([1],): 'a'})

# dict repr
print('repr', repr({'a': 1, 'b': 2}))
print('repr empty', repr({}))
print('repr nested', repr({'a': {'b': 1}}))

# dict str
print('str', str({'a': 1}))

# dict bool conversion
print('bool nonempty', bool({'a': 1}))
print('bool empty', bool({}))

# dict len
print('len 0', len({}))
print('len 1', len({'a': 1}))
print('len 3', len({'a': 1, 'b': 2, 'c': 3}))

# dict contains
print('contains', 'a' in {'a': 1})
print('not contains', 'b' in {'a': 1})

# dict getitem
print('getitem', {'a': 1}['a'])

# dict setitem
d87 = {}
d87['x'] = 10
print('setitem', d87)

# dict delitem
d88 = {'x': 10}
del d88['x']
print('delitem', d88)

# dict iter
print('iter', list({'a': 1, 'b': 2}))

# dict reversed
d89 = {'a': 1, 'b': 2, 'c': 3}
print('reversed dict', list(reversed(d89)))

# dict final
d90 = {'x': 1, 'y': 2, 'z': 3}
print('final keys', sorted(d90.keys()))
print('final values', sorted(d90.values()))
print('final items', sorted(d90.items()))
print('final len', len(d90))
print('final bool', bool(d90))
print('final contains', 'x' in d90)
print('final get', d90.get('x'))
print('final get missing', d90.get('w', 'default'))