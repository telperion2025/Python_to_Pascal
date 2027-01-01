def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# set basics
print('empty', set())
print('simple', {1, 2, 3})
print('from list', set([1, 2, 2, 3]))
print('from str', set('hello'))
print('from tuple', set((1, 2, 3)))
print('from range', set(range(5)))
print('from dict', set({'a': 1, 'b': 2}))
print('len', len({1, 2, 3}))
print('len empty', len(set()))
err('from int', set, 42)

# set add/remove
s = set()
s.add(1)
print('add', s)
s.add(2)
print('add2', s)
s.add(1)
print('add dup', s)
s.remove(1)
print('remove', s)
err('remove missing', s.remove, 99)
s.discard(99)
print('discard missing', s)
s.discard(2)
print('discard existing', s)
print('pop', {1, 2, 3}.pop() if len({1, 2, 3}) == 3 else 'skip')
err('pop empty', set().pop)
s.clear()
print('clear', s)

# set membership
print('in', 2 in {1, 2, 3})
print('not in', 5 in {1, 2, 3})
print('in empty', 1 in set())
err('in unhashable', lambda: [] in {1, 2})

# set operations
s1 = {1, 2, 3}
s2 = {2, 3, 4}
print('union', sorted(s1 | s2))
print('intersection', sorted(s1 & s2))
print('difference', sorted(s1 - s2))
print('symdiff', sorted(s1 ^ s2))
print('union method', sorted(s1.union(s2)))
print('intersection method', sorted(s1.intersection(s2)))
print('difference method', sorted(s1.difference(s2)))
print('symdiff method', sorted(s1.symmetric_difference(s2)))

# set comparisons
print('subset', {1, 2} <= {1, 2, 3})
print('subset eq', {1, 2} <= {1, 2})
print('proper subset', {1, 2} < {1, 2, 3})
print('not proper subset', {1, 2} < {1, 2})
print('superset', {1, 2, 3} >= {1, 2})
print('proper superset', {1, 2, 3} > {1, 2})
print('issubset', {1, 2}.issubset({1, 2, 3}))
print('issuperset', {1, 2, 3}.issuperset({1, 2}))
print('isdisjoint', {1, 2}.isdisjoint({3, 4}))
print('not disjoint', {1, 2}.isdisjoint({2, 3}))

# set equality
print('eq', {1, 2} == {1, 2})
print('ne', {1, 2} != {1, 3})
print('eq order', {1, 2, 3} == {3, 2, 1})
print('eq list', {1, 2} == [1, 2])
print('ne list', {1, 2} != [1, 2])
err('lt', lambda: {1, 2} < {1, 3})

# set update methods
s3 = {1, 2}
s3.update({3, 4})
print('update', sorted(s3))
s3.intersection_update({2, 3, 5})
print('intersection_update', sorted(s3))
s3.difference_update({3})
print('difference_update', sorted(s3))
s3.symmetric_difference_update({5, 6})
print('symdiff_update', sorted(s3))

# set with various types
s4 = {1, 'a', 3.5, None, (1, 2)}
print('mixed len', len(s4))
print('mixed contains', 1 in s4, 'a' in s4, None in s4)
err('add list', lambda: set().add([1]))
err('add dict', lambda: set().add({'a': 1}))
err('add set', lambda: set().add({1}))

# frozenset
fs = frozenset([1, 2, 3])
print('frozenset', sorted(fs))
print('frozenset len', len(fs))
print('frozenset in', 2 in fs)
print('frozenset hash', hash(fs) == hash(frozenset([1, 2, 3])))
print('frozenset eq', fs == frozenset([1, 2, 3]))
print('frozenset operations', sorted(fs | {4}))
err('frozenset add', lambda: fs.add(4))
err('frozenset remove', lambda: fs.remove(1))

# frozenset as dict key
print('frozenset key', {frozenset([1, 2]): 'a'}[frozenset([1, 2])])

# set as dict key (unhashable)
err('set as key', lambda: {{1, 2}: 'a'})

# set hash (unhashable)
err('hash set', hash, {1, 2})

# set bool
print('bool empty', bool(set()))
print('bool nonempty', bool({1}))

# set iteration
print('iter', sorted({3, 1, 2}))
print('iter str', sorted(set('abc')))

# set min/max
print('min', min({3, 1, 2}))
print('max', max({3, 1, 2}))
err('min empty', min, set())

# set sum
print('sum', sum({1, 2, 3}))
print('sum empty', sum(set()))

# set sorted
print('sorted', sorted({3, 1, 2}))
print('sorted reverse', sorted({3, 1, 2}, reverse=True))

# set reversed (not supported)
err('reversed', lambda: list(reversed({1, 2, 3})))

# set copy
s5 = {1, 2, 3}
s6 = s5.copy()
print('copy eq', s5 == s6)
s6.add(4)
print('copy independent', s5 != s6)

# set from various iterables
print('from gen', set(x for x in range(3)))
print('from enumerate', set(enumerate(['a', 'b'])))
print('from zip', set(zip([1, 2], ['a', 'b'])))
print('from map', set(map(lambda x: x * 2, [1, 2, 3])))
print('from filter', set(filter(lambda x: x > 1, [1, 2, 3])))

# set comprehension
print('comp', {x * 2 for x in range(5)})
print('comp filter', {x for x in range(10) if x % 2 == 0})

# set operations with multiple
s7 = {1, 2}
s8 = {2, 3}
s9 = {3, 4}
print('union multi', sorted(s7.union(s8, s9)))
print('intersection multi', sorted(s7.intersection(s8, s9)))
print('difference multi', sorted(s7.difference(s8, s9)))

# set operators with multiple (chained)
print('union chain', sorted(s7 | s8 | s9))
print('intersection chain', sorted(s7 & s8 & s9))

# set difference with multiple args
print('diff multi args', sorted({1, 2, 3, 4}.difference({1}, {2})))

# set update with multiple
s10 = {1}
s10.update({2}, {3}, [4, 5])
print('update multi', sorted(s10))

# set intersection_update with multiple
s11 = {1, 2, 3, 4}
s11.intersection_update({1, 2, 3}, {2, 3, 4})
print('inter_update multi', sorted(s11))

# set difference_update with multiple
s12 = {1, 2, 3, 4}
s12.difference_update({1}, {2})
print('diff_update multi', sorted(s12))

# set with bool and int
s13 = {True, 1, False, 0}
print('bool int set', len(s13))
print('bool int contains', True in s13, 1 in s13)

# set with int and float
s14 = {1, 1.0, 2, 2.5}
print('int float set', len(s14))
print('int float contains', 1 in s14, 1.0 in s14)

# set with None
s15 = {None, 1}
print('none in set', None in s15)
print('none len', len({None, None}))

# set with tuple
s16 = {(1, 2), (3, 4)}
print('tuple in set', (1, 2) in s16)
print('tuple len', len(s16))

# set with frozenset
s17 = {frozenset({1, 2}), frozenset({3, 4})}
print('frozenset in set', frozenset({1, 2}) in s17)

# set with string
s18 = {'hello', 'world'}
print('str in set', 'hello' in s18)

# set with bytes
s19 = {b'a', b'b'}
print('bytes in set', b'a' in s19)

# set with complex
try:
    s20 = {complex(1, 2), complex(3, 4)}
    print('complex in set', complex(1, 2) in s20)
except TypeError as e:
    print('complex in set', type(e).__name__, str(e))

# set pop deterministic order
s21 = {1}
print('pop single', s21.pop())
print('after pop', s21)

# set remove vs discard
s22 = {1, 2}
s22.discard(3)
print('discard no error', sorted(s22))
err('remove error', s22.remove, 3)

# set clear
s23 = {1, 2, 3}
s23.clear()
print('clear result', s23)
print('clear len', len(s23))

# set copy independence
s24 = {1, 2}
s25 = s24.copy()
s25.add(3)
print('copy independent', sorted(s24), sorted(s25))

# set union with self
s26 = {1, 2}
print('union self', sorted(s26 | s26))
print('intersection self', sorted(s26 & s26))
print('difference self', sorted(s26 - s26))
print('symdiff self', sorted(s26 ^ s26))

# set subset self
print('subset self', s26 <= s26)
print('proper subset self', s26 < s26)
print('superset self', s26 >= s26)
print('proper superset self', s26 > s26)

# set isdisjoint self
print('disjoint self', s26.isdisjoint(s26))

# empty set operations
e = set()
print('empty union', sorted(e | {1}))
print('empty intersection', sorted(e & {1}))
print('empty difference', sorted(e - {1}))
print('empty symdiff', sorted(e ^ {1}))
print('empty subset', e <= {1})
print('empty proper subset', e < {1})
print('empty superset', e >= {1})
print('empty disjoint', e.isdisjoint({1}))

# set with duplicate adds
s27 = set()
s27.add(1)
s27.add(1)
s27.add(1)
print('dup adds', len(s27))

# set from list with duplicates
print('from dup list', len(set([1, 1, 2, 2, 3])))

# set operations preserve type
s28 = {1, 2}
result = s28 | {3}
print('union type', type(result).__name__)
result2 = s28 & {2}
print('intersection type', type(result2).__name__)

# frozenset operations preserve type
fs2 = frozenset([1, 2])
result3 = fs2 | {3}
print('frozenset union type', type(result3).__name__)

# set with range
print('from range', sorted(set(range(5))))
print('from range step', sorted(set(range(0, 10, 2))))

# set with str
print('from str', sorted(set('hello')))
print('from empty str', set(''))

# set with bytes
print('from bytes', sorted(set(b'abc')))

# set with dict (keys)
print('from dict', sorted(set({'a': 1, 'b': 2})))

# set with enumerate
print('from enum', sorted(set(enumerate(['a', 'b']))))

# set with zip
print('from zip', sorted(set(zip([1, 2], ['a', 'b']))))

# set add return
s29 = set()
print('add returns', s29.add(1))

# set remove return
s30 = {1}
print('remove returns', s30.remove(1))

# set discard return
s31 = {1}
print('discard returns', s31.discard(1))

# set pop return
s32 = {1}
print('pop returns', s32.pop())

# set clear return
s33 = {1}
print('clear returns', s33.clear())

# set update return
s34 = {1}
print('update returns', s34.update({2}))

# set copy return
s35 = {1}
print('copy returns type', type(s35.copy()).__name__)

# set union return type
s36 = {1}
print('union returns type', type(s36.union({2})).__name__)

# set intersection return type
print('intersection returns type', type(s36.intersection({1})).__name__)

# set difference return type
print('difference returns type', type(s36.difference({1})).__name__)

# set symdiff return type
print('symdiff returns type', type(s36.symmetric_difference({1})).__name__)

# set issubset return
print('issubset returns', {1}.issubset({1, 2}))

# set issuperset return
print('issuperset returns', {1, 2}.issuperset({1}))

# set isdisjoint return
print('isdisjoint returns', {1}.isdisjoint({2}))

# set with nested tuples
s37 = {((1, 2), (3, 4))}
print('nested tuple', ((1, 2), (3, 4)) in s37)

# set with mixed hashable
s38 = {1, 'a', (2,), frozenset({3}), None, 4.5, b'x'}
print('mixed hashable len', len(s38))

# set operations with empty
e2 = set()
print('empty | empty', e2 | e2)
print('empty & empty', e2 & e2)
print('empty - empty', e2 - e2)
print('empty ^ empty', e2 ^ e2)

# set subset chain
print('chain subset', {1} <= {1, 2} <= {1, 2, 3})

# set equality chain
print('chain eq', {1, 2} == {2, 1} == {1, 2})

# set repr
print('repr', repr({1, 2}))
print('repr empty', repr(set()))

# set str
print('str', str({1, 2}))

# frozenset repr
print('frozenset repr', repr(frozenset([1, 2])))

# set in dict as value
d = {'s': {1, 2}}
print('set as value', d['s'])

# set of sets (using frozenset)
s39 = {frozenset({1}), frozenset({2})}
print('set of frozensets', len(s39))

# set operations with frozenset
fs3 = frozenset({1, 2})
s40 = {2, 3}
print('frozenset | set', sorted(fs3 | s40))
print('set | frozenset', sorted(s40 | fs3))
print('frozenset & set', sorted(fs3 & s40))
print('frozenset - set', sorted(fs3 - s40))
print('frozenset ^ set', sorted(fs3 ^ s40))

# frozenset methods with set
print('frozenset union set', sorted(fs3.union(s40)))
print('frozenset intersection set', sorted(fs3.intersection(s40)))

# set methods with frozenset
print('set union frozenset', sorted(s40.union(fs3)))
print('set intersection frozenset', sorted(s40.intersection(fs3)))

# frozenset subset with set
print('frozenset subset set', fs3 <= s40)
print('set subset frozenset', s40 <= fs3)

# frozenset hash
print('frozenset hash eq', hash(frozenset({1, 2})) == hash(frozenset({2, 1})))

# set hash error
err('set hash error', hash, {1, 2})

# frozenset in set
s41 = {frozenset({1, 2})}
print('frozenset in set', frozenset({1, 2}) in s41)

# set of frozensets operations
s42 = {frozenset({1}), frozenset({2})}
s43 = {frozenset({2}), frozenset({3})}
print('frozenset sets union', len(s42 | s43))
print('frozenset sets intersection', len(s42 & s43))

# set comprehensions with conditions
print('comp cond', {x for x in range(10) if x % 3 == 0})
print('comp expr', {x ** 2 for x in range(5)})

# set from filtered
print('from filter', set(filter(lambda x: x % 2 == 0, range(10))))

# set from mapped
print('from map', set(map(lambda x: x * x, range(5))))

# set operations chaining
s44 = {1, 2, 3}
s45 = {3, 4, 5}
s46 = {5, 6, 7}
print('chain union', sorted(s44 | s45 | s46))
print('chain inter', sorted(s44 & s45 & s46))
print('chain diff', sorted(s44 - s45 - s46))

# set update chaining
s47 = {1}
s47.update({2}).update if False else s47.update({2})
s47.update({3})
print('update chain', sorted(s47))

# set with range objects
s48 = set(range(3))
s49 = set(range(3, 6))
print('range sets union', sorted(s48 | s49))
print('range sets inter', sorted(s48 & s49))

# set with str methods
s50 = set('hello')
print('str set contains', 'h' in s50)
print('str set len', len(s50))

# set remove during iteration (safe pattern)
s51 = {1, 2, 3, 4, 5}
to_remove = {x for x in s51 if x % 2 == 0}
s51 -= to_remove
print('safe remove', sorted(s51))

# set intersection_update in place
s52 = {1, 2, 3, 4}
s52.intersection_update({2, 3, 4, 5})
print('inter Update inplace', sorted(s52))

# set difference_update in place
s53 = {1, 2, 3, 4}
s53.difference_update({1, 3})
print('diff update inplace', sorted(s53))

# set symmetric_difference_update in place
s54 = {1, 2, 3}
s54.symmetric_difference_update({3, 4})
print('symdiff update inplace', sorted(s54))

# set final
s55 = {5, 3, 1, 4, 2}
print('final sorted', sorted(s55))
print('final len', len(s55))
print('final min', min(s55))
print('final max', max(s55))
print('final sum', sum(s55))
print('final contains', 3 in s55)
print('final bool', bool(s55))
# === More set tests ===
print('set from range', sorted(set(range(5))))
print('set from str unique', sorted(set('hello')))
print('set from tuple', sorted(set((3, 1, 2, 1))))
print('set from dict', sorted(set({'a': 1, 'b': 2})))
print('set from enumerate', sorted(set(i for i, _ in enumerate('abc'))))
print('set add multiple', end=' ')
s = set()
s.add(1)
s.add(2)
s.add(1)
print(sorted(s))
print('set remove', end=' ')
s = {1, 2, 3}
s.remove(2)
print(sorted(s))
print('set discard missing', end=' ')
s = {1, 2, 3}
s.discard(99)
print(sorted(s))
print('set pop', end=' ')
s = {1, 2, 3}
popped = s.pop()
print('popped type', type(popped).__name__, 'remaining', sorted(s))
print('set clear', end=' ')
s = {1, 2, 3}
s.clear()
print(s)
print('set copy', end=' ')
s1 = {1, 2, 3}
s2 = s1.copy()
print(s1 is s2, sorted(s2))
print('set union op', sorted({1, 2} | {2, 3}))
print('set union method', sorted({1, 2}.union({2, 3})))
print('set union multi', sorted({1}.union({2}, {3}, {4})))
print('set intersection op', sorted({1, 2, 3} & {2, 3, 4}))
print('set intersection method', sorted({1, 2, 3}.intersection({2, 3, 4})))
print('set intersection multi', sorted({1, 2, 3, 4}.intersection({2, 3}, {3, 4})))
print('set difference op', sorted({1, 2, 3} - {2}))
print('set difference method', sorted({1, 2, 3}.difference({2})))
print('set difference multi', sorted({1, 2, 3, 4}.difference({2}, {4})))
print('set symmetric diff op', sorted({1, 2, 3} ^ {2, 3, 4}))
print('set symmetric diff method', sorted({1, 2, 3}.symmetric_difference({2, 3, 4})))
print('set issubset op', {1, 2} <= {1, 2, 3})
print('set issubset method', {1, 2}.issubset({1, 2, 3}))
print('set issubset strict', {1, 2} < {1, 2, 3})
print('set issuperset op', {1, 2, 3} >= {1, 2})
print('set issuperset method', {1, 2, 3}.issuperset({1, 2}))
print('set issuperset strict', {1, 2, 3} > {1, 2})
print('set isdisjoint op', {1, 2}.isdisjoint({3, 4}))
print('set isdisjoint false', {1, 2}.isdisjoint({2, 3}))
print('set update op', end=' ')
s = {1, 2}
s |= {3, 4}
print(sorted(s))
print('set update method', end=' ')
s = {1, 2}
s.update({3, 4}, {5})
print(sorted(s))
print('set intersection update', end=' ')
s = {1, 2, 3, 4}
s &= {2, 3, 4, 5}
print(sorted(s))
print('set intersection update method', end=' ')
s = {1, 2, 3, 4}
s.intersection_update({2, 3}, {3, 4})
print(sorted(s))
print('set difference update', end=' ')
s = {1, 2, 3, 4}
s -= {2, 4}
print(sorted(s))
print('set difference update method', end=' ')
s = {1, 2, 3, 4}
s.difference_update({2}, {4})
print(sorted(s))
print('set symmetric diff update', end=' ')
s = {1, 2, 3}
s ^= {3, 4}
print(sorted(s))
print('set symmetric diff update method', end=' ')
s = {1, 2, 3}
s.symmetric_difference_update({3, 4})
print(sorted(s))
print('set contains', 2 in {1, 2, 3})
print('set not contains', 5 in {1, 2, 3})
print('set len', len({1, 2, 3}))
print('set bool empty', bool(set()))
print('set bool nonempty', bool({1}))
print('set eq', {1, 2} == {2, 1})
print('set neq', {1, 2} != {1, 3})
print('set lt', {1} < {1, 2})
print('set le', {1, 2} <= {1, 2})
print('set gt', {1, 2} > {1})
print('set ge', {1, 2} >= {1, 2})
print('set iter', sorted([x for x in {3, 1, 2}]))
print('set min', min({3, 1, 2}))
print('set max', max({3, 1, 2}))
print('set sum', sum({1, 2, 3}))
print('set sorted', sorted({3, 1, 2}))
print('set reversed', list(reversed(sorted({3, 1, 2}))))
print('sets final2 done')
