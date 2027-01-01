def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# list comprehensions
print('lc basic', [x for x in range(5)])
print('lc expr', [x * 2 for x in range(5)])
print('lc filter', [x for x in range(10) if x % 2 == 0])
print('lc nested', [[x, y] for x in range(2) for y in range(2)])
print('lc triple', [(x, y, z) for x in range(2) for y in range(2) for z in range(2)])
print('lc conditional expr', [x if x % 2 == 0 else -x for x in range(5)])
print('lc string', [c for c in 'hello'])
print('lc tuple unpack', [a + b for a, b in [(1, 2), (3, 4)]])
print('lc enumerate', [f'{i}:{v}' for i, v in enumerate(['a', 'b'])])
print('lc zip', [a + b for a, b in zip([1, 2], [10, 20])])
print('lc nested list', [[x * y for y in range(3)] for x in range(3)])
print('lc flatten', [x for sub in [[1, 2], [3, 4]] for x in sub])
print('lc with else', [x for x in range(5) if x > 2 if x < 4])

# set comprehensions
print('sc basic', sorted({x for x in range(5)}))
print('sc expr', sorted({x * 2 for x in range(5)}))
print('sc filter', sorted({x for x in range(10) if x % 3 == 0}))
print('sc unique', sorted({x % 3 for x in range(10)}))
print('sc string', sorted({c for c in 'hello'}))

# dict comprehensions
print('dc basic', {x: x * 2 for x in range(3)})
print('dc filter', {x: x for x in range(5) if x % 2 == 0})
print('dc from items', {v: k for k, v in {'a': 1, 'b': 2}.items()})
print('dc zip', {k: v for k, v in zip(['a', 'b'], [1, 2])})
print('dc enumerate', {i: v for i, v in enumerate(['x', 'y'])})
print('dc conditional', {x: 'even' if x % 2 == 0 else 'odd' for x in range(4)})

# generator expressions
ge = (x for x in range(5))
print('ge basic', list(ge))
ge2 = (x * 2 for x in range(5))
print('ge expr', list(ge2))
ge3 = (x for x in range(10) if x % 2 == 0)
print('ge filter', list(ge3))
ge4 = ((x, y) for x in range(2) for y in range(2))
print('ge nested', list(ge4))

# comprehension with multiple ifs
print('lc multi if', [x for x in range(10) if x > 2 if x < 8 if x % 2 == 0])

# comprehension scope
x = 'outer'
print('lc scope', [x for x in range(3)])
print('lc scope outer', x)

# nested comprehension scope
print('lc nested scope', [[x for x in range(2)] for _ in range(2)])

# comprehension with function call
print('lc func', [len(s) for s in ['a', 'bb', 'ccc']])
print('lc method', [s.upper() for s in ['a', 'b', 'c']])

# comprehension with lambda
print('lc lambda', [(lambda x: x * 2)(i) for i in range(3)])

# comprehension errors
err('lc undefined', lambda: [x for x in range(3) if y > 0])

# comprehension with assignment expression (walrus, 3.8+)
print('lc walrus', [y for x in range(5) if (y := x * 2) > 4])

# dict comprehension with duplicate keys
print('dc dup keys', {x % 2: x for x in range(5)})

# set comprehension with unhashable (error)
err('sc unhashable', lambda: {[x] for x in range(3)})

# nested dict comprehension
print('dc nested', {x: {y: x * y for y in range(2)} for x in range(2)})

# comprehension with try/except (not directly possible, use function)
def safe_square(x):
    try:
        return x * x
    except Exception:
        return None
print('lc safe', [safe_square(x) for x in [1, 2, 'a', 3]])

# comprehension performance pattern
print('lc join', ''.join([c for c in 'hello']))
print('lc sum', sum([x for x in range(5)]))
print('lc max', max([x for x in range(5)]))
print('lc min', min([x for x in range(5)]))
print('lc any', any([x > 2 for x in range(5)]))
print('lc all', all([x >= 0 for x in range(5)]))

# comprehension with sorted
print('lc sorted', sorted([x for x in [3, 1, 2]]))
print('lc sorted key', sorted([s for s in ['aaa', 'b', 'cc']], key=len))

# comprehension with reversed
print('lc reversed', list(reversed([x for x in range(5)])))

# comprehension with enumerate start
print('lc enum start', [f'{i}:{v}' for i, v in enumerate(['a', 'b'], 10)])

# comprehension with zip longest (manual)
print('lc zip strict', [(a, b) for a, b in zip([1, 2, 3], ['a', 'b'])])

# comprehension with filter function
print('lc filter fn', [x for x in filter(lambda x: x > 2, range(5))])

# comprehension with map function
print('lc map fn', [x for x in map(lambda x: x * 2, range(5))])

# comprehension final
result = [x ** 2 for x in range(10) if x % 2 == 0 if x > 2]
print('lc final', result)

# more comprehensions
print('lc range step', [x for x in range(0, 10, 2)])
print('lc neg', [x for x in range(5, 0, -1)])
print('lc str methods', [s.strip() for s in [' a ', ' b ', ' c ']])
print('lc str split', [word for s in ['a b', 'c d'] for word in s.split()])
print('lc dict items', [f'{k}={v}' for k, v in {'a': 1, 'b': 2}.items()])
print('lc tuple unpack 3', [a + b + c for a, b, c in [(1, 2, 3), (4, 5, 6)]])
print('lc nested cond', [x for x in range(10) if x > 3 if x < 7 if x % 2 == 1])
print('lc with enum', [(i, x) for i, x in enumerate('abc')])
print('lc with zip 3', [(a, b, c) for a, b, c in zip([1, 2], ['a', 'b'], [True, False])])
print('lc filter none', [x for x in [0, 1, '', 'a', None] if x])
print('lc map str', [str(x) for x in [1, 2, 3]])
print('lc map int', [int(x) for x in ['1', '2', '3']])
print('lc reversed range', [x for x in reversed(range(5))])
print('lc sorted input', [x for x in sorted([3, 1, 2])])
print('lc set input', sorted([x for x in {3, 1, 2}]))
print('lc dict keys', [k for k in {'a': 1, 'b': 2}])
print('lc dict values', [v for v in {'a': 1, 'b': 2}.values()])
print('lc with walrus 2', [(y := x * 2, y + 1) for x in range(3)])
print('sc from str', sorted({c for c in 'aabbcc'}))
print('sc expr', sorted({x ** 2 for x in range(5)}))
print('dc invert', {v: k for k, v in [('a', 1), ('b', 2)]})
print('dc from enum', {i: c for i, c in enumerate('abc')})
print('dc conditional key', {('even' if x % 2 == 0 else 'odd'): x for x in range(4)})
print('ge sum', sum(x for x in range(5)))
print('ge max', max(x for x in range(5)))
print('ge min', min(x for x in range(5)))
print('ge join', ''.join(c for c in 'hello'))
print('ge any', any(x > 2 for x in range(5)))
print('ge all', all(x >= 0 for x in range(5)))
print('lc final 2', [x ** 3 for x in range(5) if x > 1])

# === More comprehension tests ===
print('lc double iterate', [x for x in [1, 2] for x in [x, x]])
print('lc with if else expr', [x if x > 2 else -x for x in range(5)])
print('lc string iterate', [c for c in 'abc'])
print('lc bytes iterate', [b for b in b'ab'])
print('lc dict iterate', [k for k in {'a': 1, 'b': 2}])
print('lc set iterate', sorted([x for x in {3, 1, 2}]))
print('lc range neg step', [x for x in range(5, 0, -1)])
print('lc enumerate start', [(i, c) for i, c in enumerate('ab', 10)])
print('lc zip shortest', [(a, b) for a, b in zip([1, 2, 3], ['a', 'b'])])
print('lc reversed list', [x for x in reversed([1, 2, 3])])
print('lc sorted key', [x for x in sorted(['bb', 'a', 'ccc'], key=len)])
print('lc with walrus filter', [y for x in range(5) if (y := x * 2) > 4])
print('lc nested list comp', [[y for y in range(x)] for x in range(3)])
print('lc flatten', [y for x in [[1, 2], [3, 4]] for y in x])
print('lc conditional nested', [x for x in range(10) if x % 2 == 0 if x > 4])
print('lc tuple unpack', [a + b for a, b in [(1, 2), (3, 4)]])
print('lc triple unpack', [a + b + c for a, b, c in [(1, 2, 3)]])
print('lc star unpack', [first + sum(rest) for first, *rest in [(1, 2, 3), (4, 5)]])
print('lc dict items unpack', [k + str(v) for k, v in [('a', 1), ('b', 2)]])
print('lc with range step', [x for x in range(0, 10, 3)])
print('lc map with lambda', [(lambda y: y * 2)(x) for x in range(3)])
print('lc filter none values', [x for x in [0, 1, '', 'a', None, []] if x is not None])
print('lc type conversion', [int(x) for x in ['1', '2', '3']])
print('lc str conversion', [str(x) for x in [1, 2, 3]])
print('lc bool conversion', [bool(x) for x in [0, 1, '', 'a']])
print('lc list conversion', [list(x) for x in ['ab', 'cd']])
print('lc max of comp', max([x * x for x in range(5)]))
print('lc min of comp', min([x * x for x in range(1, 5)]))
print('lc sum of comp', sum([x for x in range(5)]))
print('lc join of comp', ''.join([c for c in 'hello']))
print('lc any of comp', any([x > 2 for x in range(5)]))
print('lc all of comp', all([x >= 0 for x in range(5)]))
print('lc len of comp', len([x for x in range(5)]))
print('lc sorted of comp', sorted([x for x in [3, 1, 2]]))
print('lc reversed of comp', list(reversed([x for x in range(3)])))
print('comprehensions final2 done')
