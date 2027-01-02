def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# sort basics
l = [3, 1, 4, 1, 5, 9, 2, 6]
l.sort()
print('sort basic', l)

l = [3, 1, 4, 1, 5, 9, 2, 6]
l.sort(reverse=True)
print('sort reverse', l)

# sorted() function
print('sorted basic', sorted([3, 1, 2]))
print('sorted reverse', sorted([3, 1, 2], reverse=True))
print('sorted original', end=' ')
l = [3, 1, 2]
sorted(l)
print(l)

# sort with key
l = ['aaa', 'b', 'cc']
l.sort(key=len)
print('sort key len', l)

l = ['aaa', 'b', 'cc']
l.sort(key=len, reverse=True)
print('sort key len reverse', l)

print('sorted key', sorted(['aaa', 'b', 'cc'], key=len))
print('sorted key reverse', sorted(['aaa', 'b', 'cc'], key=len, reverse=True))

# sort stability
l = [(1, 'a'), (0, 'b'), (1, 'c'), (0, 'd')]
l.sort(key=lambda x: x[0])
print('sort stable', l)

l = [(1, 'a'), (0, 'b'), (1, 'c'), (0, 'd')]
l.sort()
print('sort tuple default', l)

# sort empty and single
l = []
l.sort()
print('sort empty', l)

l = [1]
l.sort()
print('sort single', l)

l = []
print('sorted empty', sorted(l))

# sort already sorted
l = [1, 2, 3]
l.sort()
print('sort already', l)

# sort reverse already
l = [3, 2, 1]
l.sort()
print('sort descending', l)

# sort with duplicates
l = [2, 1, 2, 1, 2]
l.sort()
print('sort duplicates', l)

# sort strings
l = ['banana', 'apple', 'cherry']
l.sort()
print('sort strings', l)

l = ['banana', 'apple', 'cherry']
l.sort(key=len)
print('sort strings by len', l)

# sort with custom key
l = [1, 2, 3, 4, 5]
l.sort(key=lambda x: -x)
print('sort neg key', l)

l = [1, 2, 3, 4, 5]
l.sort(key=lambda x: x % 2)
print('sort parity', l)

# sort tuples
l = [(2, 'b'), (1, 'a'), (2, 'a'), (1, 'b')]
l.sort()
print('sort tuples', l)

l = [(2, 'b'), (1, 'a'), (2, 'a'), (1, 'b')]
l.sort(key=lambda x: x[1])
print('sort tuples by second', l)

# sort with reverse and key
l = [(2, 'b'), (1, 'a'), (2, 'a'), (1, 'b')]
l.sort(key=lambda x: x[0], reverse=True)
print('sort key reverse', l)

# sort errors
err('sort mixed types', lambda: [1, 'a', 2].sort())
err('sort None', lambda: [1, None, 2].sort())
err('sort dicts', lambda: [{'a': 1}, {'b': 2}].sort())
err('sort lists', lambda: [[1], [2]].sort() if False else [1, [2]].sort())

# sort with key that raises
err('sort key raises', lambda: [1, 2, 3].sort(key=lambda x: 1/0))

# sorted with key that raises
err('sorted key raises', lambda: sorted([1, 2, 3], key=lambda x: 1/0))

# sort returns None
l = [2, 1]
print('sort returns', l.sort())

# sorted returns new list
l = [2, 1]
s = sorted(l)
print('sorted new list', s is not l)

# sort in place
l = [2, 1]
l.sort()
print('sort in place', l)

# reverse method
l = [1, 2, 3]
l.reverse()
print('reverse', l)

l = []
l.reverse()
print('reverse empty', l)

l = [1]
l.reverse()
print('reverse single', l)

# reversed() function
print('reversed list', list(reversed([1, 2, 3])))
print('reversed empty', list(reversed([])))
print('reversed str', list(reversed('abc')))
print('reversed tuple', list(reversed((1, 2, 3))))

# reversed returns iterator
r = reversed([1, 2, 3])
print('reversed type', type(r).__name__)
print('reversed next', next(r))
print('reversed rest', list(r))

# sort with key on strings
l = ['hello', 'world', 'hi']
l.sort(key=lambda s: s[0])
print('sort by first char', l)

# sort with multiple criteria
l = [(1, 2), (1, 1), (0, 3), (0, 1)]
l.sort(key=lambda x: (x[0], x[1]))
print('sort multi key', l)

# sort descending with key
l = [1, 2, 3, 4, 5]
l.sort(key=lambda x: x, reverse=True)
print('sort desc key', l)

# sort with abs key
l = [-3, 1, -2, 4, -1]
l.sort(key=abs)
print('sort abs key', l)

# sorted with abs key
print('sorted abs', sorted([-3, 1, -2, 4, -1], key=abs))

# sort stability with equal keys
l = [('a', 1), ('b', 1), ('c', 1)]
l.sort(key=lambda x: x[1])
print('sort stable equal', l)

# sort with None key
l = [3, 1, 2]
l.sort(key=None)
print('sort key None', l)

# sorted with None key
print('sorted key None', sorted([3, 1, 2], key=None))

# sort with reverse=True and key=None
l = [1, 3, 2]
l.sort(key=None, reverse=True)
print('sort None reverse', l)

# sort bool values
l = [True, False, True, False]
l.sort()
print('sort bools', l)

# sort mixed int float
l = [3.5, 1, 2.5, 2]
l.sort()
print('sort int float', l)

# sort with custom class
class Item:
    def __init__(self, val):
        self.val = val
    def __lt__(self, other):
        return self.val < other.val
    def __repr__(self):
        return f'Item({self.val})'

l = [Item(3), Item(1), Item(2)]
l.sort()
print('sort custom lt', l)

# sort with __lt__ only
class Item2:
    def __init__(self, val):
        self.val = val
    def __lt__(self, other):
        return self.val < other.val
    def __repr__(self):
        return f'Item2({self.val})'

l = [Item2(3), Item2(1), Item2(2)]
l.sort(key=lambda x: x.val)
print('sort custom key', l)

# sort with functools-like key (no import, use lambda)
l = ['a', 'bbb', 'cc']
l.sort(key=lambda s: (len(s), s))
print('sort len then alpha', l)

# sorted returns list even from tuple
print('sorted from tuple', sorted((3, 1, 2)))
print('sorted from set', sorted({3, 1, 2}))
print('sorted from str', sorted('cba'))
print('sorted from dict', sorted({'b': 1, 'a': 2}))
print('sorted from range', sorted(range(5, 0, -1)))

# sort with key=str.lower
l = ['Banana', 'apple', 'Cherry']
l.sort(key=str.lower)
print('sort case insensitive', l)

# sort with key=str.len (doesn't exist, use len)
l = ['aaa', 'b', 'cc']
l.sort(key=len)
print('sort by len again', l)

# reverse vs reversed
l = [1, 2, 3]
l.reverse()
print('reverse method', l)
print('reversed func', list(reversed([1, 2, 3])))

# sort with key that returns tuple
l = ['a', 'bbb', 'cc', 'dddd']
l.sort(key=lambda s: (len(s), s))
print('sort tuple key', l)

# sort nearly sorted
l = [1, 2, 3, 5, 4]
l.sort()
print('sort nearly', l)

# sort with many duplicates
l = [1, 1, 1, 2, 2, 1]
l.sort()
print('sort many dups', l)

# sort negative numbers
l = [-1, -5, 3, -2, 0]
l.sort()
print('sort negatives', l)

# sort floats
l = [3.14, 1.41, 2.71, 0.5]
l.sort()
print('sort floats', l)

# sort with infinity
l = [1.0, float('inf'), float('-inf'), 0.0]
l.sort()
print('sort infinity', l)

# sort with nan (undefined order but deterministic with same input)
l = [1.0, float('nan'), 0.0]
l.sort()
print('sort nan', l)

# sorted with reverse on strings
print('sorted str reverse', sorted(['a', 'c', 'b'], reverse=True))

# sort empty with key
l = []
l.sort(key=len)
print('sort empty key', l)

# sort single with key
l = ['a']
l.sort(key=len)
print('sort single key', l)

# sort with key and reverse on empty
l = []
l.sort(key=len, reverse=True)
print('sort empty key reverse', l)

# sort list of lists by first element
l = [[2, 'b'], [1, 'a'], [3, 'c']]
l.sort(key=lambda x: x[0])
print('sort lists by first', l)

# sort list of lists default (lexicographic)
l = [[2, 'b'], [1, 'z'], [1, 'a']]
l.sort()
print('sort lists default', l)

# sort with key extracting attribute
class Point:
    def __init__(self, x, y):
        self.x = x
        self.y = y
    def __repr__(self):
        return f'P({self.x},{self.y})'

l = [Point(2, 1), Point(1, 3), Point(1, 1)]
l.sort(key=lambda p: (p.x, p.y))
print('sort points', l)

# sort with reverse on custom class
l = [Point(2, 1), Point(1, 3), Point(1, 1)]
l.sort(key=lambda p: p.x, reverse=True)
print('sort points reverse', l)

# sort stability proof
l = [(0, 'first'), (1, 'a'), (0, 'second'), (1, 'b')]
l.sort(key=lambda x: x[0])
print('stability proof', l)

# sort with key called once per element
calls = []
def keyfunc(x):
    calls.append(x)
    return x
l = [3, 1, 2]
l.sort(key=keyfunc)
print('key call count', len(calls))
print('key call order', calls)

# sorted with key called once per element
calls2 = []
def keyfunc2(x):
    calls2.append(x)
    return x
s = sorted([3, 1, 2], key=keyfunc2)
print('sorted key call count', len(calls2))

# sort with reverse stability
l = [(0, 'a'), (1, 'b'), (0, 'c'), (1, 'd')]
l.sort(key=lambda x: x[0], reverse=True)
print('reverse stability', l)

# more sort tests
l = [5, 2, 8, 1, 9]
l.sort()
print('sort five', l)

# sort with key on dict values
l = [{'n': 3}, {'n': 1}, {'n': 2}]
l.sort(key=lambda d: d['n'])
print('sort dicts by key', l)

# sort with key on list elements
l = [[3], [1], [2]]
l.sort(key=lambda x: x[0])
print('sort lists by elem', l)

# sort with lambda returning multiple values
l = [(1, 'b'), (2, 'a'), (1, 'a')]
l.sort(key=lambda x: (x[0], x[1]))
print('sort multi lambda', l)

# sort with reverse on tuples
l = [(1, 2), (3, 1), (2, 3)]
l.sort(reverse=True)
print('sort tuples reverse', l)

# sort strings by last char
l = ['abc', 'xyz', 'def']
l.sort(key=lambda s: s[-1])
print('sort by last char', l)

# sort by length then reverse alphabetical
l = ['aa', 'b', 'ccc', 'dd']
l.sort(key=lambda s: (len(s), s), reverse=True)
print('sort len alpha reverse', l)

# sort with key=str
l = [3, 1, 2]
l.sort(key=str)
print('sort key str', l)

# sort with key=int on strings
l = ['10', '9', '100']
l.sort(key=int)
print('sort key int', l)

# sort with key=float on strings
l = ['1.5', '0.5', '2.5']
l.sort(key=float)
print('sort key float', l)

# sort with key=len on mixed
l = ['aaa', 12345, 'bb']
try:
    l.sort(key=len)
    print('sort mixed len', l)
except TypeError as e:
    print('sort mixed len', type(e).__name__, str(e))

# sort with key that returns constant
l = [3, 1, 2]
l.sort(key=lambda x: 0)
print('sort constant key', l)

# sort with key that returns same for all
l = ['c', 'a', 'b']
l.sort(key=lambda x: 1)
print('sort same key', l)

# sorted with key on generator
print('sorted gen key', sorted((x for x in [3, 1, 2]), key=lambda x: -x))

# sort with key on range
l = list(range(5))
l.sort(key=lambda x: -x)
print('sort range neg', l)

# sort with reverse on range
l = list(range(5))
l.sort(reverse=True)
print('sort range reverse', l)

# sort already reverse sorted
l = [5, 4, 3, 2, 1]
l.sort()
print('sort reverse sorted', l)

# sort with one out of place
l = [1, 2, 3, 5, 4]
l.sort()
print('sort one swap', l)

# sort with two out of place
l = [1, 3, 2, 5, 4]
l.sort()
print('sort two swaps', l)

# sort random order
l = [4, 1, 5, 2, 3]
l.sort()
print('sort random', l)

# sort with all equal
l = [1, 1, 1, 1]
l.sort()
print('sort all equal', l)

# sort with two values
l = [2, 1, 2, 1]
l.sort()
print('sort two values', l)

# sort descending input
l = [5, 4, 3, 2, 1]
l.sort(reverse=True)
print('sort desc input desc', l)

# sort ascending input reverse
l = [1, 2, 3, 4, 5]
l.sort(reverse=True)
print('sort asc input reverse', l)

# sort with key and reverse on duplicates
l = [(1, 'a'), (1, 'b'), (2, 'a'), (2, 'b')]
l.sort(key=lambda x: x[0], reverse=True)
print('sort dup key reverse', l)

# sort stability with three groups
l = [(0, 'a'), (1, 'b'), (0, 'c'), (2, 'd'), (1, 'e'), (0, 'f')]
l.sort(key=lambda x: x[0])
print('sort three groups', l)

# sort with key on string methods
l = ['Hello', 'WORLD', 'foo']
l.sort(key=str.lower)
print('sort lower method', l)

l = ['  a', 'b  ', ' c ']
l.sort(key=str.strip)
print('sort strip method', l)

# sort with key on bytes
l = [b'bbb', b'a', b'cc']
l.sort(key=len)
print('sort bytes len', l)

# sort with key on bytearray
l = [bytearray(b'bbb'), bytearray(b'a'), bytearray(b'cc')]
l.sort(key=len)
print('sort bytearray len', l)

# sort with key returning bool
l = [1, 2, 3, 4, 5]
l.sort(key=lambda x: x % 2 == 0)
print('sort bool key', l)

# sort with key returning negative
l = [1, 2, 3]
l.sort(key=lambda x: -x)
print('sort negative key', l)

# sorted with reverse and key on strings
print('sorted str key rev', sorted(['bbb', 'a', 'cc'], key=len, reverse=True))

# sort with key on tuple index
l = [(1, 2, 3), (4, 5, 6), (7, 8, 9)]
l.sort(key=lambda x: x[1])
print('sort tuple index 1', l)

# sort with key on nested
l = [((1,), (2,)), ((3,), (4,)), ((0,), (5,))]
l.sort(key=lambda x: x[0][0])
print('sort nested key', l)

# sort with custom class using __lt__
class Num:
    def __init__(self, v):
        self.v = v
    def __lt__(self, o):
        return self.v < o.v
    def __repr__(self):
        return f'N{self.v}'

l = [Num(3), Num(1), Num(2)]
l.sort()
print('sort custom class', l)

# sort with custom class reverse
l = [Num(3), Num(1), Num(2)]
l.sort(reverse=True)
print('sort custom reverse', l)

# sort with custom class key
l = [Num(3), Num(1), Num(2)]
l.sort(key=lambda n: n.v)
print('sort custom key attr', l)

# sort empty list multiple times
l = []
l.sort()
l.sort()
l.sort(reverse=True)
print('sort empty multi', l)

# sort single element multiple times
l = [42]
l.sort()
l.sort(reverse=True)
l.sort(key=lambda x: x)
print('sort single multi', l)

# reverse empty multiple times
l = []
l.reverse()
l.reverse()
print('reverse empty multi', l)

# reverse single multiple times
l = [1]
l.reverse()
l.reverse()
print('reverse single multi', l)

# sort then reverse equals sort reverse
l1 = [3, 1, 2]
l1.sort()
l1.reverse()
l2 = [3, 1, 2]
l2.sort(reverse=True)
print('sort rev eq sort reverse', l1 == l2)

# reverse then sort equals sort
l3 = [3, 1, 2]
l3.reverse()
l3.sort()
l4 = [3, 1, 2]
l4.sort()
print('rev sort eq sort', l3 == l4)

# sorted then reverse equals sorted reverse
s1 = sorted([3, 1, 2])
s1.reverse()
s2 = sorted([3, 1, 2], reverse=True)
print('sorted rev eq sorted reverse', s1 == s2)

# sort with key called in order
order = []
def key_order(x):
    order.append(x)
    return x
l = [2, 1, 3]
l.sort(key=key_order)
print('key order', order)

# sort with key called on original positions
order2 = []
def key_order2(x):
    order2.append(x)
    return -x
l = [1, 2, 3]
l.sort(key=key_order2)
print('key order2', order2)
print('key order2 result', l)

# sort with reverse stability equal keys
l = [('a', 1), ('b', 1), ('c', 1), ('d', 1)]
l.sort(key=lambda x: x[1], reverse=True)
print('reverse stable equal', l)

# sort with mixed int and float keys
l = [('a', 1), ('b', 1.5), ('c', 1.0)]
l.sort(key=lambda x: x[1])
print('sort mixed num keys', l)

# sort with bool and int keys
l = [('a', True), ('b', 1), ('c', False), ('d', 0)]
l.sort(key=lambda x: x[1])
print('sort bool int keys', l)

# sort with None in key (error)
err('sort key None val', lambda: [1, 2].sort(key=lambda x: None))

# sort with key returning list (error)
err('sort key list', lambda: [1, 2].sort(key=lambda x: [x]))

# sort with key returning dict (error)
err('sort key dict', lambda: [1, 2].sort(key=lambda x: {'v': x}))

# sorted with key returning unorderable
err('sorted key unorderable', lambda: sorted([1, 2], key=lambda x: {'a': x}))

# sort large list
l = list(range(100, 0, -1))
l.sort()
print('sort large first', l[0])
print('sort large last', l[-1])
print('sort large len', len(l))

# sort large with key
l = list(range(50))
l.sort(key=lambda x: -x)
print('sort large key first', l[0])
print('sort large key last', l[-1])

# sort with many duplicates large
l = [1, 2] * 50
l.sort()
print('sort many dups first', l[0])
print('sort many dups mid', l[50])
print('sort many dups last', l[-1])

# reverse large list
l = list(range(100))
l.reverse()
print('reverse large first', l[0])
print('reverse large last', l[-1])

# reversed large list
print('reversed large first', next(reversed(list(range(100)))))

# sort with key on enumerate
l = ['a', 'b', 'c']
l.sort(key=lambda x: list('abc').index(x))
print('sort by index', l)

# sort with key on count
l = ['a', 'b', 'a', 'c', 'b', 'a']
l.sort(key=lambda x: l.count(x))
print('sort by count', l)

# sort with key on sum
l = [[1, 2], [3], [1, 1, 1]]
l.sort(key=sum)
print('sort by sum', l)

# sort with key on min
l = [[3, 1], [2, 4], [5, 0]]
l.sort(key=min)
print('sort by min', l)

# sort with key on max
l = [[3, 1], [2, 4], [5, 0]]
l.sort(key=max)
print('sort by max', l)

# sort with key on abs
l = [-3, 1, -2, 4, -1]
l.sort(key=abs)
print('sort by abs', l)

# sort with key on len
l = ['aaaa', 'b', 'cc', 'ddd']
l.sort(key=len)
print('sort by len', l)

# sort with key on ord
l = ['c', 'a', 'b']
l.sort(key=ord)
print('sort by ord', l)

# sort with key on chr
l = [99, 97, 98]
l.sort(key=chr)
print('sort by chr', l)

# sort with key on str
l = [10, 9, 100]
l.sort(key=str)
print('sort by str', l)

# sort with key on int
l = ['10', '9', '100']
l.sort(key=int)
print('sort by int', l)

# sort with key on float
l = ['1.5', '0.5', '2.5']
l.sort(key=float)
print('sort by float', l)

# sort with key on bool
l = [0, 1, '', 'a', None, []]
l.sort(key=bool)
print('sort by bool', l)

# sort with key on tuple
l = [(2, 1), (1, 2), (1, 1)]
l.sort(key=tuple)
print('sort by tuple', l)

# sort with key on list
l = [(2, 1), (1, 2), (1, 1)]
l.sort(key=list)
print('sort by list', l)

# sort with key on set (error: unorderable)
err('sort by set', lambda: [1, 2].sort(key=lambda x: {x}))

# sort with key on frozenset (error: unorderable)
err('sort by frozenset', lambda: [1, 2].sort(key=lambda x: frozenset({x})))

# final sort test
l = [9, 3, 7, 1, 8, 2, 6, 4, 5]
l.sort()
print('final sort', l)

# final reverse test
l = [1, 2, 3, 4, 5]
l.reverse()
print('final reverse', l)

# final sorted test
print('final sorted', sorted([5, 3, 1, 4, 2]))

# final reversed test
print('final reversed', list(reversed([1, 2, 3, 4, 5])))
