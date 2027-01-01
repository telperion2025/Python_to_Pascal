def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# tuple basics
print('empty', ())
print('simple', (1, 2, 3))
print('single', (1,))
print('single no comma', (1))
print('mixed', (1, 'a', 3.5, None))
print('nested', ((1, 2), (3, 4)))
print('len', len((1, 2, 3)))
print('len empty', len(()))
print('len single', len((1,)))
print('from list', tuple([1, 2, 3]))
print('from str', tuple('abc'))
print('from range', tuple(range(3)))
print('from dict', tuple({'a': 1, 'b': 2}))
err('from int', tuple, 42)

# tuple indexing
t = (10, 20, 30, 40, 50)
print('index 0', t[0])
print('index 4', t[4])
print('index neg1', t[-1])
print('index neg5', t[-5])
err('index 5', lambda: t[5])
err('index neg6', lambda: t[-6])
err('index str', lambda: t['a'])

# tuple slicing
print('slice 1:4', t[1:4])
print('slice :3', t[:3])
print('slice 2:', t[2:])
print('slice :', t[:])
print('slice neg', t[:-1])
print('slice step', t[::2])
print('slice rev', t[::-1])
print('slice empty', t[10:20])
err('slice step zero', lambda: t[::0])

# tuple concatenation and repetition
print('concat', (1, 2) + (3, 4))
print('concat empty', () + (1,))
print('repeat', (1, 2) * 3)
print('repeat zero', (1, 2) * 0)
print('repeat neg', (1, 2) * -1)
print('rmul', 3 * (1, 2))
err('concat list', lambda: (1,) + [2])
err('repeat float', lambda: (1,) * 2.5)

# tuple comparison
print('eq', (1, 2) == (1, 2))
print('ne', (1, 2) != (1, 3))
print('lt', (1, 2) < (1, 3))
print('lt len', (1, 2) < (1, 2, 3))
print('gt', (1, 3) > (1, 2))
print('le', (1, 2) <= (1, 2))
print('ge', (1, 2) >= (1, 2))
print('empty lt', () < (1,))
print('eq list', (1, 2) == [1, 2])
print('ne list', (1, 2) != [1, 2])
err('lt list', lambda: (1,) < [1])

# tuple membership
print('in', 2 in (1, 2, 3))
print('not in', 5 in (1, 2, 3))
print('in empty', 1 in ())
print('in nested', (2,) in ((1,), (2,)))

# tuple iteration
print('iter', [x for x in (1, 2, 3)])
print('enumerate', list(enumerate(('a', 'b'))))
print('reversed', list(reversed((1, 2, 3))))
print('sorted', sorted((3, 1, 2)))
print('min', min((3, 1, 2)))
print('max', max((3, 1, 2)))
print('sum', sum((1, 2, 3)))
err('min empty', min, ())
print('sum empty', sum(()))

# tuple hash
print('hash eq', hash((1, 2)) == hash((1, 2)))
print('hash ne', hash((1, 2)) != hash((1, 3)))
print('hash empty', hash(()) == hash(()))
print('hash nested', hash(((1, 2),)) == hash(((1, 2),)))
err('hash with list', hash, ([1],))

# tuple bool
print('bool empty', bool(()))
print('bool nonempty', bool((1,)))
print('bool zero', bool((0,)))

# tuple immutability
t2 = (1, 2, 3)
err('set item', lambda: t2.__setitem__(0, 99))
err('del item', lambda: t2.__delitem__(0))
err('append', lambda: t2.append(4))

# tuple methods
t3 = (1, 2, 3, 2, 1)
print('count', t3.count(2))
print('count missing', t3.count(99))
print('index', t3.index(2))
print('index start', t3.index(2, 2))
err('index missing', t3.index, 99)

# tuple unpacking
t4 = (1, 2, 3)
a, b, c = t4
print('unpack', a, b, c)
a, *rest = t4
print('unpack star', a, rest)
*start, z = t4
print('unpack star end', start, z)
*a, = t4
print('unpack all star', a)
err('unpack too many', lambda: (lambda x, y: None)(*t4))
err('unpack too few', lambda: (lambda x, y, z, w: None)(*t4))

# tuple nesting
t5 = ((1, 2), (3, 4))
print('nested index', t5[0][1])
print('nested eq', ((1, 2),) == ((1, 2),))
print('nested lt', ((1,),) < ((2,),))

# tuple as dict key
print('dict key', {(1, 2): 'a'}[(1, 2)])
print('dict nested key', {((1, 2),): 'a'}[((1, 2),)])

# tuple in set
print('set', len({(1, 2), (1, 2), (3, 4)}))

# tuple contains mutable (unhashable inside)
err('set with list inside', lambda: {([1],)})

# tuple single element
t6 = (42,)
print('single', t6)
print('single len', len(t6))
print('single index', t6[0])
print('single iter', list(t6))

# tuple without comma is not tuple
t7 = (42)
print('not tuple', t7, type(t7).__name__)

# tuple from generator
print('from gen', tuple(x for x in range(3)))

# tuple multiplication with nested
t8 = ((0,),) * 3
print('mul nested', t8)

# tuple + with different types
err('concat str', lambda: (1,) + 'ab')
err('concat int', lambda: (1,) + 2)

# tuple comparison deep
print('deep eq', ((1, (2,)),) == ((1, (2,)),))
print('deep ne', ((1, (2,)),) != ((1, (3,)),))
print('deep lt', ((1,),) < ((1, 2),))

# tuple contains None
print('none in', None in (1, None, 3))
print('none count', (None, None, 1).count(None))

# tuple min/max with key
print('min key', min(('aaa', 'b', 'cc'), key=len))
print('max key', max(('aaa', 'b', 'cc'), key=len))

# tuple sorted with key
print('sorted key', sorted(('aaa', 'b', 'cc'), key=len))

# tuple reversed
print('reversed', tuple(reversed((1, 2, 3))))

# tuple enumerate
print('enumerate start', list(enumerate(('a', 'b'), 1)))

# tuple zip
print('zip', list(zip((1, 2), ('a', 'b'))))

# tuple any/all
print('any', any((0, 1, 2)))
print('all', all((1, 2, 3)))
print('any empty', any(()))
print('all empty', all(()))

# tuple identity vs equality
t9 = (1, 2)
t10 = (1, 2)
print('eq not is', t9 == t10, t9 is t10)
t11 = t9
print('is same', t9 is t11)

# tuple with bool and int
print('eq bool int', (True,) == (1,))
print('eq float int', (1.0,) == (1,))

# tuple contains with eq
print('in float int', 1.0 in (1,))
print('in bool int', True in (1,))

# tuple count with eq
t12 = (1, 1.0, True, '1')
print('count 1', t12.count(1))
print('count True', t12.count(True))

# tuple index with eq
t13 = (0, 1, False, True)
print('index True', t13.index(True))
print('index 1', t13.index(1))

# tuple slice creates new tuple
t14 = (1, 2, 3)
t15 = t14[:]
print('slice eq', t14 == t15)
print('slice same obj', t14 is t15)

# tuple concatenation creates new
t16 = (1,) + (2,)
print('concat new', t16)

# tuple repetition creates new
t17 = (1,) * 3
print('repeat new', t17)

# tuple empty operations
print('empty concat', () + ())
print('empty repeat', () * 5)
print('empty eq', () == ())
print('empty lt', () < (0,))

# tuple from string
print('from str', tuple('hello'))
print('from empty str', tuple(''))

# tuple of tuples
t18 = ((1,), (2,), (3,))
print('tuple of tuples', t18)
print('tuple of tuples index', t18[1][0])

# tuple unpacking nested
t19 = ((1, 2), (3, 4))
(a, b), (c, d) = t19
print('nested unpack', a, b, c, d)

# tuple as return value
def return_tuple():
    return (1, 2)
print('return tuple', return_tuple())

# tuple in function args
def sum_pair(a, b):
    return a + b
print('args unpack', sum_pair(*(1, 2)))

# tuple length variations
print('len 0', len(()))
print('len 1', len((1,)))
print('len 5', len((1, 2, 3, 4, 5)))

# tuple comparison with different lengths
print('lt shorter', (1,) < (1, 2))
print('gt longer', (1, 2) > (1,))
print('eq diff len', (1,) == (1, 2))

# tuple hash with None
print('hash none', hash((None,)) == hash((None,)))

# tuple hash with mixed
print('hash mixed', hash((1, 'a', None)) == hash((1, 'a', None)))

# tuple contains nested
print('nested in', (1, 2) in ((0,), (1, 2), (3,)))

# tuple max/min empty with default
print('min default', min((), default=99))
print('max default', max((), default=99))

# tuple sum with start
print('sum start', sum((1, 2), 10))

# tuple sorted reverse
print('sorted reverse', sorted((1, 3, 2), reverse=True))

# tuple reversed iterator
r = reversed((1, 2, 3))
print('reversed next', next(r))
print('reversed rest', list(r))

# tuple iteration with enumerate
t20 = ('a', 'b', 'c')
print('iter enum', [(i, v) for i, v in enumerate(t20)])

# tuple slice with negative step
t21 = (1, 2, 3, 4, 5)
print('neg step', t21[::-1])
print('neg step 2', t21[::-2])
print('neg slice', t21[3:0:-1])

# tuple contains itself (impossible directly)
# but can contain a list that contains the tuple
t22 = ([],)
t22[0].append(t22)
print('indirect self len', len(t22))
print('indirect self', t22[0][0] is t22)
