def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# list basics
print('empty', [])
print('simple', [1, 2, 3])
print('mixed', [1, 'a', 3.5, None])
print('nested', [[1, 2], [3, 4]])
print('len', len([1, 2, 3]))
print('len empty', len([]))
print('from tuple', list((1, 2, 3)))
print('from str', list('abc'))
print('from range', list(range(5)))
print('from dict', list({'a': 1, 'b': 2}))
print('from set', sorted(list({3, 1, 2})))
err('from int', list, 42)

# list indexing
l = [10, 20, 30, 40, 50]
print('index 0', l[0])
print('index 4', l[4])
print('index neg1', l[-1])
print('index neg5', l[-5])
err('index 5', lambda: l[5])
err('index neg6', lambda: l[-6])
err('index str', lambda: l['a'])
err('index float', lambda: l[1.5])

# list slicing
print('slice 1:4', l[1:4])
print('slice :3', l[:3])
print('slice 2:', l[2:])
print('slice :', l[:])
print('slice neg', l[:-1])
print('slice step', l[::2])
print('slice rev', l[::-1])
print('slice 1:4:2', l[1:4:2])
print('slice empty', l[10:20])
err('slice step zero', lambda: l[::0])

# list assignment
l2 = [1, 2, 3]
l2[0] = 10
print('set index', l2)
l2[1:3] = [20, 30, 40]
print('set slice extend', l2)
l2[1:3] = [99]
print('set slice shrink', l2)
l2[1:1] = [77, 88]
print('insert via slice', l2)
del l2[0]
print('del index', l2)
del l2[1:3]
print('del slice', l2)
err('set index range', lambda: l2.__setitem__(100, 1))

# list concatenation and repetition
print('concat', [1, 2] + [3, 4])
print('concat empty', [] + [1])
print('repeat', [1, 2] * 3)
print('repeat zero', [1, 2] * 0)
print('repeat neg', [1, 2] * -1)
print('rmul', 3 * [1, 2])
err('concat tuple', lambda: [1] + (2,))
err('repeat float', lambda: [1] * 2.5)
err('repeat str', lambda: [1] * 'a')

# list methods - adding
l3 = []
l3.append(1)
print('append', l3)
l3.append(2)
print('append2', l3)
l3.extend([3, 4])
print('extend', l3)
l3.extend('ab')
print('extend str', l3)
l3.insert(0, 0)
print('insert', l3)
l3.insert(100, 99)
print('insert far', l3)
l3.insert(-100, -1)
print('insert neg far', l3)
err('insert no arg', lambda: l3.insert(0))

# list methods - removing
l4 = [1, 2, 3, 2, 1]
print('remove', l4.remove(2) or l4)
print('after remove', l4)
err('remove missing', l4.remove, 99)
print('pop', l4.pop())
print('after pop', l4)
print('pop index', l4.pop(0))
print('after pop index', l4)
err('pop empty', [].pop)
err('pop range', lambda: [1, 2].pop(5))
l4.clear()
print('clear', l4)

# list methods - searching
l5 = [1, 2, 3, 2, 1]
print('index', l5.index(2))
print('index start', l5.index(2, 2))
print('index start end', l5.index(2, 0, 3))
err('index missing', l5.index, 99)
err('index range', l5.index, 2, 4)
print('count', l5.count(2))
print('count missing', l5.count(99))
err('count no arg', l5.count)

# list methods - sorting and reversing
l6 = [3, 1, 4, 1, 5, 9, 2, 6]
l6.sort()
print('sort', l6)
l6.sort(reverse=True)
print('sort reverse', l6)
l6.reverse()
print('reverse', l6)
l7 = [3, 1, 2]
print('sorted ret', sorted(l7))
print('original unchanged', l7)
print('sorted reverse', sorted(l7, reverse=True))
print('sorted key', sorted(['a', 'BBB', 'cc'], key=len))

# list copy
l8 = [1, 2, [3, 4]]
l9 = l8.copy()
print('copy eq', l8 == l9)
l9[0] = 99
print('copy shallow', l8[0], l9[0])
l9[2][0] = 99
print('copy nested shared', l8[2][0])
l10 = list(l8)
print('list() copy', l10 == l8)
l11 = l8[:]
print('slice copy', l11 == l8)

# list comparison
print('eq', [1, 2] == [1, 2])
print('ne', [1, 2] != [1, 3])
print('lt', [1, 2] < [1, 3])
print('lt len', [1, 2] < [1, 2, 3])
print('gt', [1, 3] > [1, 2])
print('le', [1, 2] <= [1, 2])
print('ge', [1, 2] >= [1, 2])
print('empty lt', [] < [1])
err('lt mixed', lambda: [1] < ['a'])
print('eq tuple', [1, 2] == (1, 2))
print('ne tuple', [1, 2] != (1, 2))

# list membership
print('in', 2 in [1, 2, 3])
print('not in', 5 in [1, 2, 3])
print('in empty', 1 in [])
print('in nested', [2] in [[1], [2]])

# list iteration
print('iter', [x for x in [1, 2, 3]])
print('enumerate', list(enumerate(['a', 'b'])))
print('reversed', list(reversed([1, 2, 3])))
print('sorted', sorted([3, 1, 2]))
print('min', min([3, 1, 2]))
print('max', max([3, 1, 2]))
print('sum', sum([1, 2, 3]))
err('min empty', min, [])
err('max empty', max, [])
print('sum empty', sum([]))
print('sum start', sum([1, 2], 10))

# list hash (unhashable)
err('hash', hash, [1, 2])

# list bool
print('bool empty', bool([]))
print('bool nonempty', bool([1]))
print('bool zero', bool([0]))

# list contains None
print('none in', None in [1, None, 3])
print('none count', [None, None, 1].count(None))

# list of lists
l12 = [[1, 2], [3, 4]]
print('nested index', l12[0][1])
l12[0].append(5)
print('nested mutate', l12)
print('nested eq', [[1, 2]] == [[1, 2]])
print('nested lt', [[1]] < [[2]])

# list * with nested (shallow)
l13 = [[0]] * 3
print('mul nested', l13)
l13[0][0] = 99
print('mul nested shared', l13)

# list comprehension
print('comp', [x * 2 for x in range(5)])
print('comp filter', [x for x in range(10) if x % 2 == 0])
print('comp nested', [[x, y] for x in range(2) for y in range(2)])

# list del statement
l14 = [1, 2, 3, 4, 5]
del l14[1]
print('del index', l14)
del l14[1:3]
print('del slice', l14)
del l14[:]
print('del all', l14)

# list += and *=
l15 = [1, 2]
l15 += [3, 4]
print('iadd', l15)
l15 += 'ab'
print('iadd str', l15)
l15 *= 2
print('imul', l15)

# list sort with key
l16 = ['aaa', 'b', 'cc']
l16.sort(key=len)
print('sort key len', l16)
l16.sort(key=lambda s: s[0])
print('sort key first', l16)

# list sort stability
l17 = [(1, 'a'), (0, 'b'), (1, 'c'), (0, 'd')]
l17.sort(key=lambda x: x[0])
print('sort stable', l17)

# list reverse methods
l18 = [1, 2, 3]
print('reversed iter', list(reversed(l18)))
l18.reverse()
print('reverse method', l18)

# list as stack
stack = []
stack.append(1)
stack.append(2)
stack.append(3)
print('stack pop', stack.pop())
print('stack pop2', stack.pop())
print('stack remaining', stack)

# list as queue (using pop(0))
queue = [1, 2, 3]
print('queue pop0', queue.pop(0))
print('queue remaining', queue)

# list insert edge cases
l19 = [1, 2, 3]
l19.insert(0, 0)
print('insert front', l19)
l19.insert(len(l19), 4)
print('insert back', l19)
l19.insert(-1, 99)
print('insert neg', l19)

# list extend with various iterables
l20 = [1]
l20.extend((2, 3))
print('extend tuple', l20)
l20.extend(range(4, 6))
print('extend range', l20)
l20.extend({'a': 1, 'b': 2})
print('extend dict', l20)
l20.extend({7, 8})
print('extend set', sorted(l20[-2:]))

# list remove all occurrences
l21 = [1, 2, 1, 3, 1]
while 1 in l21:
    l21.remove(1)
print('remove all', l21)

# list index with start/stop
l22 = [1, 2, 3, 2, 1]
print('index start', l22.index(2, 1))
print('index stop', l22.index(2, 0, 3))
err('index start stop miss', l22.index, 2, 3, 4)

# list count edge
print('count none', [1, None, None].count(None))
print('count bool', [True, 1, False, 0].count(True))
print('count float int', [1, 1.0, 2].count(1))

# list comparison with different types
print('eq empty tuple', [] == ())
print('ne empty tuple', [] != ())
err('lt tuple', lambda: [] < ())

# list contains unhashable
print('list in list', [1] in [[1], [2]])
print('list count', [[1], [1], [2]].count([1]))

# list min/max with key
print('min key', min(['aaa', 'b', 'cc'], key=len))
print('max key', max(['aaa', 'b', 'cc'], key=len))

# list sort with reverse and key
l23 = ['aaa', 'b', 'cc']
l23.sort(key=len, reverse=True)
print('sort key reverse', l23)

# list clear vs del
l24 = [1, 2, 3]
l24.clear()
print('clear method', l24)
l25 = [1, 2, 3]
del l25[:]
print('del slice all', l25)

# list copy methods comparison
l26 = [[1, 2], [3, 4]]
import_copy = l26.copy()
slice_copy = l26[:]
list_copy = list(l26)
print('all copies eq', import_copy == slice_copy == list_copy == l26)
import_copy[0].append(99)
print('shallow share', l26[0])

# list concatenation with different types
err('concat str', lambda: [1] + 'ab')
err('concat int', lambda: [1] + 2)
err('concat dict', lambda: [1] + {'a': 1})

# list repetition with nested
l27 = [0] * 5
print('repeat simple', l27)
l27[0] = 99
print('repeat independent', l27)

# list sort empty and single
l28 = []
l28.sort()
print('sort empty', l28)
l29 = [1]
l29.sort()
print('sort single', l29)

# list reverse empty and single
l30 = []
l30.reverse()
print('reverse empty', l30)
l31 = [1]
l31.reverse()
print('reverse single', l31)

# list pop from empty after clear
l32 = [1]
l32.clear()
err('pop after clear', l32.pop)

# list contains itself (indirect)
l33 = []
l33.append(l33)
print('self ref len', len(l33))
print('self ref eq', l33[0] is l33)

# list comparison deep
print('deep eq', [[1, [2]]] == [[1, [2]]])
print('deep ne', [[1, [2]]] != [[1, [3]]])
print('deep lt', [[1]] < [[1, 2]])

# list iteration with index
l34 = ['a', 'b', 'c']
print('iter index', [(i, v) for i, v in enumerate(l34)])

# list reversed iterator
l35 = [1, 2, 3]
rev = reversed(l35)
print('reversed next', next(rev))
print('reversed next2', next(rev))
print('reversed rest', list(rev))

# list sorted with multiple keys
l36 = [(2, 'b'), (1, 'a'), (2, 'a'), (1, 'b')]
print('sorted tuple', sorted(l36))
print('sorted key0', sorted(l36, key=lambda x: x[0]))

# list as dict value
print('dict of lists', {'a': [1, 2], 'b': [3]})

# list mutation during iteration (safe pattern)
l37 = [1, 2, 3, 4, 5]
for x in l37[:]:
    if x % 2 == 0:
        l37.remove(x)
print('remove during iter', l37)

# list slice assignment with step
l38 = [1, 2, 3, 4, 5]
l38[::2] = [10, 20, 30]
print('slice step assign', l38)
err('slice step assign wrong', lambda: l38.__setitem__(slice(None, None, 2), [1, 2]))

# list extend with generator
l39 = [0]
l39.extend(x for x in range(1, 4))
print('extend gen', l39)

# list insert with negative index
l40 = [1, 2, 3]
l40.insert(-1, 99)
print('insert neg1', l40)
l40.insert(-100, 0)
print('insert neg100', l40)

# list remove with equality
l41 = [1, 1.0, True]
print('remove 1', l41.remove(1) or l41)
print('after remove 1', l41)

# list index with bool
l42 = [0, 1, False, True]
print('index True', l42.index(True))
print('index 1', l42.index(1))

# list count with eq
l43 = [1, 1.0, True, '1']
print('count 1', l43.count(1))
print('count True', l43.count(True))
print('count 1.0', l43.count(1.0))

# list min/max with default
print('min default', min([], default=99))
print('max default', max([], default=99))
err('min no default', min, [])

# list sum with start
print('sum start str', sum([[1], [2]], []))

# list any/all
print('any', any([0, 1, 2]))
print('any empty', any([]))
print('all', all([1, 2, 3]))
print('all empty', all([]))
print('all false', all([1, 0, 3]))

# list zip
print('zip', list(zip([1, 2], ['a', 'b'])))
print('zip unequal', list(zip([1, 2, 3], ['a', 'b'])))
print('zip empty', list(zip([], [])))

# list map/filter
print('map', list(map(lambda x: x * 2, [1, 2, 3])))
print('filter', list(filter(lambda x: x > 1, [1, 2, 3])))
print('filter none', list(filter(None, [0, 1, '', 'a'])))

# list enumerate start
print('enumerate start', list(enumerate(['a', 'b'], 1)))

# list range conversion
print('range to list', list(range(3)))
print('range step', list(range(0, 10, 2)))
print('range neg', list(range(5, 0, -1)))

# list from enumerate
print('from enumerate', [x for i, x in enumerate(['a', 'b'])])

# list unpacking
l44 = [1, 2, 3]
a, b, c = l44
print('unpack', a, b, c)
a, *rest = l44
print('unpack star', a, rest)
*start, z = l44
print('unpack star end', start, z)
err('unpack too many', lambda: (lambda x, y: None)(*l44))

# list nesting depth
l45 = [[[[1]]]]
print('deep nest', l45[0][0][0][0])

# list equality with different numeric types
print('eq int float', [1] == [1.0])
print('eq bool int', [True] == [1])
print('ne int str', [1] != ['1'])

# list sort with None (error in py3)
err('sort None', lambda: [1, None, 2].sort())

# list comparison with None
err('lt None', lambda: [1] < [None])
print('eq None', [None] == [None])

# list contains with eq
print('in float int', 1.0 in [1])
print('in bool int', True in [1])

# list identity vs equality
l46 = [1, 2]
l47 = [1, 2]
print('eq not is', l46 == l47, l46 is l47)
l48 = l46
print('is same', l46 is l48)

# list copy independence
l49 = [1, 2, 3]
l50 = l49.copy()
l50.append(4)
print('copy independent', l49, l50)

# list clear independence
l51 = [1, 2]
l52 = l51
l51.clear()
print('clear affects alias', l52)

# more list tests
l53 = [5, 4, 3, 2, 1]
l53.sort()
print('sort asc', l53)
l53.sort(reverse=True)
print('sort desc', l53)

# list of strings operations
l54 = ['hello', 'world']
print('join list', ' '.join(l54))
print('list upper', [s.upper() for s in l54])

# list with None values
l55 = [1, None, 2, None]
print('none count', l55.count(None))
print('none index', l55.index(None))
l55.remove(None)
print('none removed', l55)

# list slice assignment complex
l56 = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]
l56[2:5] = [20, 30]
print('slice replace', l56)
l56[2:4] = [200, 300, 400]
print('slice expand', l56)
l56[2:5] = []
print('slice delete', l56)

# list insert at various positions
l57 = [1, 3]
l57.insert(1, 2)
print('insert middle', l57)
l57.insert(-1, 99)
print('insert before last', l57)

# list pop various
l58 = [10, 20, 30, 40]
print('pop last', l58.pop())
print('pop first', l58.pop(0))
print('pop middle', l58.pop(1))
print('pop remaining', l58)

# list extend with self
l59 = [1, 2]
l59.extend(l59)
print('extend self', l59)

# list multiplication with self reference
l60 = [1, 2]
l61 = [l60] * 2
print('mul ref', l61)
l60.append(3)
print('mul ref shared', l61)

# list comparison chains
print('chain eq', [1] == [1] == [1])
print('chain lt', [1] < [2] < [3])

# list contains with complex eq
l62 = [[1, 2], [3, 4]]
print('contains list', [1, 2] in l62)
print('not contains list', [1, 3] in l62)

# list index with complex eq
l63 = [[1], [2], [1]]
print('index list', l63.index([1]))
print('index list start', l63.index([1], 1))

# list count with complex eq
l64 = [[1], [2], [1], [1]]
print('count list', l64.count([1]))

# list remove with complex eq
l65 = [[1], [2], [1]]
l65.remove([1])
print('remove list', l65)

# list min/max with complex
print('min lists', min([[2], [1], [3]]))
print('max lists', max([[2], [1], [3]]))

# list sorted with complex
print('sorted lists', sorted([[2], [1], [3]]))

# list reverse with complex
l66 = [[1], [2], [3]]
l66.reverse()
print('reverse lists', l66)

# list as dict key (error)
err('list as dict key', lambda: {[1, 2]: 'a'})

# list as set element (error)
err('list in set', lambda: {[1, 2]})

# list of tuples
l67 = [(1, 'a'), (2, 'b')]
print('list tuples', l67)
print('list tuples index', l67[0][1])

# list of dicts
l68 = [{'a': 1}, {'b': 2}]
print('list dicts', l68)
print('list dicts index', l68[0]['a'])

# list of sets
l69 = [{1, 2}, {3, 4}]
print('list sets len', len(l69))

# list flatten
l70 = [[1, 2], [3, 4], [5]]
flat = [x for sub in l70 for x in sub]
print('flatten', flat)

# list filter with none
l71 = [0, 1, '', 'a', None, [], [1]]
print('filter truthy', list(filter(None, l71)))

# list map with multiple
print('map multi', list(map(lambda x, y: x + y, [1, 2], [10, 20])))

# list zip longest (manual)
l72 = [1, 2, 3]
l73 = ['a', 'b']
print('zip stop shortest', list(zip(l72, l73)))

# list enumerate with start
print('enum start 10', list(enumerate(['x', 'y'], 10)))

# list reversed with enumerate
print('rev enum', list(enumerate(reversed(['a', 'b', 'c']))))

# list sorted with reverse and key
l74 = ['bbb', 'a', 'cc']
print('sorted key rev', sorted(l74, key=len, reverse=True))

# list min max with key and default
print('min key default', min([], key=len, default='empty'))
print('max key default', max([], key=len, default='empty'))

# list sum with start value
print('sum lists start', sum([[1], [2], [3]], []))

# list any with generator
print('any gen', any(x > 2 for x in [1, 2, 3]))
print('all gen', all(x > 0 for x in [1, 2, 3]))

# list chained comparison
x = 5
print('chain cmp', 0 < x < 10)

# list identity comparison
l75 = []
l76 = []
print('empty eq', l75 == l76)
print('empty is', l75 is l76)

# list bool in context
if [1]:
    print('nonempty true', True)
if not []:
    print('empty false', True)

# list in condition
l77 = [1, 2, 3]
if 2 in l77:
    print('contains true', True)
if 5 not in l77:
    print('not contains true', True)

# list iteration with break
l78 = [1, 2, 3, 4, 5]
result = []
for x in l78:
    if x > 3:
        break
    result.append(x)
print('iter break', result)

# list iteration with continue
l79 = [1, 2, 3, 4, 5]
result2 = []
for x in l79:
    if x % 2 == 0:
        continue
    result2.append(x)
print('iter continue', result2)

# list nested iteration
l80 = [[1, 2], [3, 4]]
result3 = []
for sub in l80:
    for x in sub:
        result3.append(x)
print('nested iter', result3)

# list with range
l81 = list(range(5))
print('from range', l81)
l82 = list(range(1, 6))
print('from range start', l82)
l83 = list(range(0, 10, 2))
print('from range step', l83)
l84 = list(range(5, 0, -1))
print('from range neg', l84)

# list slice with range
l85 = list(range(10))
print('range slice', l85[2:5])
print('range slice step', l85[::2])
print('range slice neg', l85[::-1])

# list concatenation chains
l86 = [1] + [2] + [3]
print('concat chain', l86)

# list repetition chains
l87 = [0] * 2 * 2
print('repeat chain', l87)

# list mixed operations
l88 = [1, 2]
l88.append(3)
l88.extend([4, 5])
l88.insert(0, 0)
print('mixed ops', l88)
print('mixed pop', l88.pop())
print('mixed remove', l88.remove(0) or l88)
print('mixed final', l88)

# list sort then reverse
l89 = [3, 1, 2]
l89.sort()
l89.reverse()
print('sort then reverse', l89)

# list reverse then sort
l90 = [3, 1, 2]
l90.reverse()
l90.sort()
print('reverse then sort', l90)

# list copy then mutate original
l91 = [1, 2, 3]
l92 = l91.copy()
l91.append(4)
print('copy then mutate orig', l91, l92)

# list copy then mutate copy
l93 = [1, 2, 3]
l94 = l93.copy()
l94.append(4)
print('copy then mutate copy', l93, l94)

# list slice copy then mutate
l95 = [1, 2, 3]
l96 = l95[:]
l96[0] = 99
print('slice copy mutate', l95, l96)

# list nested copy shallow
l97 = [[1, 2], [3, 4]]
l98 = l97.copy()
l98[0].append(99)
print('nested shallow', l97)

# list deep copy manual
l99 = [[1, 2], [3, 4]]
l100 = [sub[:] for sub in l99]
l100[0].append(99)
print('nested deep manual', l99)

# list clear then reuse
l101 = [1, 2, 3]
l101.clear()
l101.append(1)
print('clear reuse', l101)

# list del then reuse
l102 = [1, 2, 3]
del l102[:]
l102.append(1)
print('del reuse', l102)

# list pop all
l103 = [1, 2, 3]
while l103:
    l103.pop()
print('pop all', l103)

# list remove all occurrences
l104 = [1, 2, 1, 3, 1, 2, 1]
while 1 in l104:
    l104.remove(1)
print('remove all 1s', l104)

# list filter in place
l105 = [1, 2, 3, 4, 5]
l105[:] = [x for x in l105 if x % 2 == 0]
print('filter inplace', l105)

# list map in place
l106 = [1, 2, 3]
l106[:] = [x * 2 for x in l106]
print('map inplace', l106)

# list reverse in place via slice
l107 = [1, 2, 3]
l107[:] = l107[::-1]
print('reverse inplace slice', l107)

# list sort in place via slice
l108 = [3, 1, 2]
l108[:] = sorted(l108)
print('sort inplace slice', l108)

# list extend from slice
l109 = [1, 2]
l109.extend(l109[:])
print('extend from slice', l109)

# list insert from slice
l110 = [1, 3]
l110[1:1] = [2]
print('insert via slice', l110)

# list delete via slice assignment
l111 = [1, 2, 3, 4]
l111[1:3] = []
print('delete via slice', l111)

# list replace via slice
l112 = [1, 2, 3, 4]
l112[1:3] = [20, 30, 40]
print('replace via slice', l112)

# list step slice assignment
l113 = [0, 0, 0, 0, 0]
l113[::2] = [1, 2, 3]
print('step slice assign', l113)

# list step slice delete
l114 = [1, 2, 3, 4, 5]
del l114[::2]
print('step slice delete', l114)

# list contains after mutation
l115 = [1, 2, 3]
l115.append(4)
print('contains after append', 4 in l115)
l115.remove(1)
print('contains after remove', 1 in l115)

# list index after mutation
l116 = [1, 2, 3]
l116.insert(0, 0)
print('index after insert', l116.index(1))

# list count after mutation
l117 = [1, 1, 2]
l117.append(1)
print('count after append', l117.count(1))

# list min max after sort
l118 = [3, 1, 2]
l118.sort()
print('min after sort', min(l118))
print('max after sort', max(l118))
print('first after sort', l118[0])
print('last after sort', l118[-1])

# list sum after filter
l119 = [1, 2, 3, 4, 5]
evens = [x for x in l119 if x % 2 == 0]
print('sum evens', sum(evens))

# list any all after filter
l120 = [0, 1, 2]
print('any after filter', any(x > 0 for x in l120))
print('all after filter', all(x >= 0 for x in l120))

# list zip after sort
l121 = [2, 1]
l122 = ['b', 'a']
pairs = sorted(zip(l121, l122))
print('zip sorted', pairs)

# list enumerate after reverse
l123 = ['a', 'b', 'c']
l123.reverse()
print('enum after reverse', list(enumerate(l123)))

# list final state
l124 = [5, 3, 1, 4, 2]
l124.sort()
l124.reverse()
l124.append(6)
l124.pop(0)
print('final state', l124)
