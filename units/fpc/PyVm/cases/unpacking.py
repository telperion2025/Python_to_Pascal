def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# basic unpacking
a, b = 1, 2
print('basic unpack', a, b)

a, b, c = 1, 2, 3
print('three unpack', a, b, c)

# unpacking with *rest
first, *rest = [1, 2, 3, 4, 5]
print('star rest', first, rest)

*start, last = [1, 2, 3, 4, 5]
print('star start', start, last)

first, *mid, last = [1, 2, 3, 4, 5]
print('star mid', first, mid, last)

# star with empty
first, *rest = [1]
print('star empty rest', first, rest)

*start, last = [1]
print('star empty start', start, last)

# star in function call
def sum3(a, b, c):
    return a + b + c
print('star call', sum3(*[1, 2, 3]))

# star in function def
def collect(*args):
    return args
print('star def', collect(1, 2, 3))

# double star in call
def show_kwargs(**kwargs):
    return sorted(kwargs.items())
print('dstar call', show_kwargs(**{'a': 1, 'b': 2}))

# double star in def
def collect_kwargs(**kwargs):
    return kwargs
print('dstar def', collect_kwargs(a=1, b=2))

# combined star and dstar
def combined(*args, **kwargs):
    return args, sorted(kwargs.items())
print('combined', combined(1, 2, x=3, y=4))

# unpacking in for loop
for a, b in [(1, 2), (3, 4)]:
    print('for unpack', a, b)

# unpacking with enumerate
for i, (a, b) in enumerate([(1, 2), (3, 4)]):
    print('enum unpack', i, a, b)

# nested unpacking
(a, (b, c)) = (1, (2, 3))
print('nested unpack', a, b, c)

((a, b), c) = ((1, 2), 3)
print('nested unpack 2', a, b, c)

# unpacking with star in nested
(a, (*b, c)) = (1, (2, 3, 4))
print('nested star', a, b, c)

# unpacking errors
err('too many', lambda: (lambda: exec('a, b = 1, 2, 3'))())
err('too few', lambda: (lambda: exec('a, b, c = 1, 2'))())

# unpacking with wrong type
err('unpack int', lambda: (lambda: exec('a, b = 42'))())

# unpacking string
a, b, c = 'abc'
print('unpack str', a, b, c)

# unpacking dict (keys)
d = {'x': 1, 'y': 2}
a, b = d
print('unpack dict keys', a, b)

# unpacking dict items
a, b = d.items()
print('unpack dict items type', type(a).__name__)

# swap with unpacking
x, y = 1, 2
x, y = y, x
print('swap', x, y)

# multiple assignment
a = b = c = 0
print('multi assign', a, b, c)

# augmented unpacking target
lst = [1, 2, 3]
lst[0], lst[1] = lst[1], lst[0]
print('swap list elements', lst)

# unpacking in return
def multi_return():
    return 1, 2, 3
x, y, z = multi_return()
print('return unpack', x, y, z)

# unpacking with _ convention
_, _, c = (1, 2, 3)
print('underscore unpack', c)

# star unpacking in list literal
print('star in list', [*range(3), *range(3, 6)])

# star unpacking in tuple literal
print('star in tuple', (*range(2), *range(2, 4)))

# star unpacking in set literal
print('star in set', sorted({*range(3), *range(2, 5)}))

# double star in dict literal
d1 = {'a': 1, 'b': 2}
d2 = {'c': 3, **d1, 'd': 4}
print('dstar in dict', sorted(d2.items()))

# star unpacking in function call with regular args
def f(a, b, c, d):
    return a + b + c + d
print('star call mixed', f(1, *[2, 3], 4))

# star unpacking with range
print('star range', [*range(5)])

# nested star
print('nested star list', [[*range(2)], [*range(2, 4)]])

# unpacking in assignment with different types
a, b = [1, 2]
print('list to vars', a, b)
a, b = (1, 2)
print('tuple to vars', a, b)
a, b = 'ab'
print('str to vars', a, b)

# unpacking with star and slicing-like
*_, last2 = range(10)
print('star discard', last2)

# chained unpacking
a, b = c, d = (1, 2), (3, 4)
print('chained unpack', a, b, c, d)

# unpacking with attribute target
class Holder:
    pass
h = Holder()
h.x, h.y = 1, 2
print('attr unpack', h.x, h.y)

# unpacking with subscript target
d = {}
d['a'], d['b'] = 1, 2
print('subscript unpack', d)

# star unpacking errors
err('two stars', lambda: (lambda: exec('a, *b, *c = [1,2,3]'))())

# unpacking with non-iterable at end
err('star noniter', lambda: (lambda: exec('a, *b = 1'))())

# extended unpacking in for
for first, *rest in [[1, 2, 3], [4, 5]]:
    print('for star', first, rest)

# unpacking final
print('unpacking final', 'done')

# === More unpacking tests ===
# Unpacking with different iterable types
a, b = 'ab'
print('unpack str 2', a, b)
a, b, c = 'abc'
print('unpack str 3', a, b, c)
a, b = b'ab'
print('unpack bytes', a, b)
a, b = [1, 2]
print('unpack list', a, b)
a, b = (1, 2)
print('unpack tuple', a, b)
a, b = {1, 2}
print('unpack set', sorted([a, b]))
a, b = {'x': 1, 'y': 2}
print('unpack dict keys', sorted([a, b]))
a, b = range(2)
print('unpack range', a, b)
a, b = iter([1, 2])
print('unpack iterator', a, b)
a, b = (x for x in [1, 2])
print('unpack genexp', a, b)
a, b = enumerate(['a', 'b'])
print('unpack enumerate type', type(a).__name__)
a, b = zip([1, 2], ['a', 'b'])
print('unpack zip type', type(a).__name__)

# Star unpacking with different types
first, *rest = 'hello'
print('star str', first, rest)
first, *rest = b'hello'
print('star bytes', first, rest)
first, *rest = range(5)
print('star range', first, rest)
first, *rest = iter([1, 2, 3])
print('star iterator', first, rest)

# Nested star unpacking
(a, (*b, c)) = (1, (2, 3, 4))
print('nested star 1', a, b, c)
((*a, b), c) = ((1, 2, 3), 4)
print('nested star 2', a, b, c)
(a, (b, (*c, d))) = (1, (2, (3, 4, 5)))
print('nested star 3', a, b, c, d)

# Star unpacking in function calls
def sum_all(*args):
    return sum(args)
print('star call list', sum_all(*[1, 2, 3]))
print('star call tuple', sum_all(*(1, 2, 3)))
print('star call range', sum_all(*range(4)))
print('star call genexp', sum_all(*(x for x in [1, 2, 3])))
print('star call mixed', sum_all(1, *[2, 3], 4))

# Double star unpacking in function calls
def show_kwargs(**kwargs):
    return sorted(kwargs.items())
print('dstar call dict', show_kwargs(**{'a': 1, 'b': 2}))
d1 = {'x': 1}
d2 = {'y': 2}
print('dstar call multi', show_kwargs(**d1, **d2))
print('dstar call mixed', show_kwargs(a=1, **{'b': 2}))

# Star and double star together
def full_unpack(*args, **kwargs):
    return (args, sorted(kwargs.items()))
print('full unpack', full_unpack(*[1, 2], **{'a': 3, 'b': 4}))
print('full unpack mixed', full_unpack(1, *[2, 3], x=4, **{'y': 5}))

# Unpacking in list/tuple/set/dict displays
print('unpack list display', [0, *[1, 2], 3])
print('unpack tuple display', (0, *[1, 2], 3))
print('unpack set display', sorted({0, *[1, 2], 3}))
print('unpack dict display', {**{'a': 1}, 'b': 2, **{'c': 3}})
print('unpack list multi', [*range(2), *range(2, 4), *range(4, 6)])
print('unpack dict multi', {**{'a': 1}, **{'b': 2}, **{'c': 3}})

# Unpacking in for loops
for a, b in [(1, 2), (3, 4), (5, 6)]:
    print('for unpack pair', a, b)
for a, *rest in [(1, 2, 3), (4, 5)]:
    print('for unpack star', a, rest)
for (a, b), c in [((1, 2), 3), ((4, 5), 6)]:
    print('for unpack nested', a, b, c)
for i, (a, b) in enumerate([(1, 2), (3, 4)]):
    print('for unpack enum', i, a, b)

# Unpacking with assignment targets
class UnpackTarget:
    pass
ut = UnpackTarget()
ut.a, ut.b = 1, 2
print('unpack attr', ut.a, ut.b)
d = {}
d['x'], d['y'] = 10, 20
print('unpack subscript', d['x'], d['y'])
lst = [0, 0, 0]
lst[0], lst[1], lst[2] = 1, 2, 3
print('unpack list index', lst)

# Chained unpacking
a, b = c, d = 1, 2
print('chained unpack 1', a, b, c, d)
(a, b) = (c, d) = (3, 4)
print('chained unpack 2', a, b, c, d)

# Unpacking errors
err('unpack too many values', lambda: (lambda: exec('a, b = 1, 2, 3'))())
err('unpack too few values', lambda: (lambda: exec('a, b, c = 1, 2'))())
err('unpack non-iterable', lambda: (lambda: exec('a, b = 42'))())
err('unpack None', lambda: (lambda: exec('a, b = None'))())
err('star non-iterable', lambda: (lambda: exec('a, *b = 42'))())
err('two stars', lambda: (lambda: exec('a, *b, *c = [1, 2, 3]'))())

# Unpacking with _ convention
_, x = (1, 2)
print('unpack underscore 1', x)
_, _, z = (1, 2, 3)
print('unpack underscore 2', z)
*_, last = range(5)
print('unpack underscore star', last)

# Extended unpacking with slicing-like behavior
first, *middle, last = [1, 2, 3, 4, 5]
print('unpack first mid last', first, middle, last)
first, second, *rest = [1, 2, 3, 4, 5]
print('unpack two first rest', first, second, rest)
*init, last_two, last_one = [1, 2, 3, 4, 5]
print('unpack init two last', init, last_two, last_one)

print('unpacking final2 done')

# Extra unpacking tests
a, b, c = 1, 2, 3
print('unpack extra 1', a, b, c)
first, *rest = [1, 2, 3, 4, 5]
print('unpack extra 2', first, rest)
*init, last = [1, 2, 3, 4, 5]
print('unpack extra 3', init, last)
a, (b, c) = (1, (2, 3))
print('unpack extra 4', a, b, c)
(x, y), z = ((1, 2), 3)
print('unpack extra 5', x, y, z)
print('unpacking final3 done')

print('unpack pad 1', 'done')
a, b = 10, 20
print('unpack pad 2', a, b)
print('unpacking final4 done')
