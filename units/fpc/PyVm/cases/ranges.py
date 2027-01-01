def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# range basics
r = range(5)
print('range 5', list(r))
print('len', len(r))
print('start', r.start)
print('stop', r.stop)
print('step', r.step)

r2 = range(2, 8)
print('range 2,8', list(r2))
print('start2', r2.start)
print('stop2', r2.stop)
print('step2', r2.step)

r3 = range(0, 10, 2)
print('range 0,10,2', list(r3))
print('start3', r3.start)
print('stop3', r3.stop)
print('step3', r3.step)

r4 = range(10, 0, -1)
print('range 10,0,-1', list(r4))
print('start4', r4.start)
print('stop4', r4.stop)
print('step4', r4.step)

r5 = range(0)
print('range 0', list(r5))
print('len 0', len(r5))

# range indexing
r6 = range(10)
print('index 0', r6[0])
print('index 5', r6[5])
print('index 9', r6[9])
print('index neg1', r6[-1])
print('index neg10', r6[-10])
err('index 10', lambda: r6[10])
err('index neg11', lambda: r6[-11])
err('index str', lambda: r6['a'])
err('index float', lambda: r6[1.5])

# range slicing
print('slice 2:5', list(r6[2:5]))
print('slice :3', list(r6[:3]))
print('slice 7:', list(r6[7:]))
print('slice :', list(r6[:]))
print('slice step', list(r6[::2]))
print('slice rev', list(r6[::-1]))
print('slice neg', list(r6[-3:]))
print('slice type', type(r6[2:5]).__name__)

# range slicing returns range
r7 = r6[2:5]
print('slice start', r7.start)
print('slice stop', r7.stop)
print('slice step', r7.step)
print('slice len', len(r7))

# range membership
print('in', 5 in r6)
print('not in', 15 in r6)
print('in neg', -1 in r6)
print('in step', 3 in range(0, 10, 2))
print('not in step', 3 in range(0, 10, 3))
print('in empty', 1 in range(0))
err('in float', lambda: 1.5 in r6)
print('in bool', True in range(2))
print('in float eq', 2.0 in range(5))

# range iteration
print('iter', [x for x in range(5)])
print('iter step', [x for x in range(0, 10, 2)])
print('iter neg', [x for x in range(5, 0, -1)])

# range reversed
print('reversed', list(reversed(range(5))))
print('reversed step', list(reversed(range(0, 10, 2))))

# range len
print('len 5', len(range(5)))
print('len 2,8', len(range(2, 8)))
print('len 0,10,2', len(range(0, 10, 2)))
print('len 10,0,-1', len(range(10, 0, -1)))
print('len 0', len(range(0)))
print('len 5,0', len(range(5, 0)))
print('len 0,5,-1', len(range(0, 5, -1)))
print('len big', len(range(10**6)))

# range equality
print('eq', range(5) == range(5))
print('eq 2', range(0, 5) == range(5))
print('eq 3', range(0, 10, 2) == range(0, 10, 2))
print('ne', range(5) != range(6))
print('ne step', range(0, 10, 2) != range(0, 10, 3))
print('eq empty', range(0) == range(5, 0))
print('eq list', range(3) == [0, 1, 2])
print('ne list', range(3) != [0, 1, 2])

# range comparison (only eq/ne)
err('lt', lambda: range(5) < range(6))
err('gt', lambda: range(5) > range(6))

# range hash
print('hash eq', hash(range(5)) == hash(range(5)))
print('hash ne', hash(range(5)) != hash(range(6)))
print('hash eq2', hash(range(0, 5)) == hash(range(5)))

# range repr
print('repr', repr(range(5)))
print('repr 2', repr(range(2, 8)))
print('repr 3', repr(range(0, 10, 2)))
print('repr neg', repr(range(10, 0, -1)))
print('repr empty', repr(range(0)))

# range contains with eq
print('contains int float', 2.0 in range(5))
print('contains bool', True in range(2))
print('contains bool2', False in range(2))

# range index method
r8 = range(0, 20, 3)
print('index 0', r8.index(0))
print('index 3', r8.index(3))
print('index 18', r8.index(18))
err('index missing', r8.index, 1)
err('index out', r8.index, 21)

# range count method
print('count 0', r8.count(0))
print('count 3', r8.count(3))
print('count missing', r8.count(1))

# range with float args (error)
err('float start', range, 1.5)
err('float stop', range, 0, 5.5)
err('float step', range, 0, 10, 2.5)

# range with str args (error)
err('str start', range, 'a')
err('str stop', range, 0, 'b')

# range with no args (error)
err('no args', range)

# range with too many args (error)
err('too many', range, 1, 2, 3, 4)

# range with bool
print('bool start', list(range(True, 5)))
print('bool stop', list(range(0, True)))
print('bool step', list(range(0, 5, True)))

# range with negative step
r9 = range(10, 0, -2)
print('neg step', list(r9))
print('neg step len', len(r9))
print('neg step index', r9[0], r9[-1])
print('neg step contains', 4 in r9, 5 in r9)

# range with step > length
r10 = range(0, 5, 10)
print('big step', list(r10))
print('big step len', len(r10))

# range with negative step and negative range
r11 = range(0, -10, -2)
print('neg neg', list(r11))
print('neg neg len', len(r11))

# range empty variations
print('empty 5,5', list(range(5, 5)))
print('empty 5,0', list(range(5, 0)))
print('empty 0,5,-1', list(range(0, 5, -1)))
print('empty len', len(range(5, 5)))

# range slicing with step
r12 = range(0, 20, 2)
print('orig', list(r12))
sliced = r12[2:8]
print('sliced', list(sliced))
print('sliced start', sliced.start)
print('sliced stop', sliced.stop)
print('sliced step', sliced.step)

# range slicing with negative step
r13 = range(10)
sliced2 = r13[::-1]
print('rev slice', list(sliced2))
print('rev slice start', sliced2.start)
print('rev slice stop', sliced2.stop)
print('rev slice step', sliced2.step)

# range slicing with negative indices
r14 = range(10)
print('neg slice', list(r14[-3:]))
print('neg slice2', list(r14[:-3]))
print('neg slice3', list(r14[-8:-2]))

# range slicing out of range
r15 = range(5)
print('out slice', list(r15[10:20]))
print('out slice neg', list(r15[-20:-10]))

# range index with slice result
r16 = range(0, 100, 5)
sub = r16[2:6]
print('sub list', list(sub))
print('sub index 0', sub[0])
print('sub index -1', sub[-1])
print('sub len', len(sub))
print('sub contains', 10 in sub, 15 in sub, 5 in sub)

# range iteration multiple times
r17 = range(3)
print('iter1', list(r17))
print('iter2', list(r17))

# range as dict key
print('dict key', {range(3): 'a'}[range(3)])
print('dict key2', {range(0, 3): 'a'}[range(3)])

# range in set
print('in set', len({range(3), range(3), range(4)}))

# range bool
print('bool nonempty', bool(range(5)))
print('bool empty', bool(range(0)))

# range min/max
print('min', min(range(5)))
print('max', max(range(5)))
print('min step', min(range(0, 10, 2)))
print('max step', max(range(0, 10, 2)))
print('min neg', min(range(10, 0, -1)))
print('max neg', max(range(10, 0, -1)))
err('min empty', min, range(0))

# range sum
print('sum', sum(range(5)))
print('sum step', sum(range(0, 10, 2)))
print('sum empty', sum(range(0)))

# range any/all
print('any', any(range(5)))
print('any empty', any(range(0)))
print('all', all(range(1, 5)))
print('all with zero', all(range(5)))
print('all empty', all(range(0)))

# range sorted
print('sorted', sorted(range(5, 0, -1)))
print('sorted reverse', sorted(range(5), reverse=True))

# range enumerate
print('enumerate', list(enumerate(range(3))))

# range zip
print('zip', list(zip(range(3), range(3, 6))))

# range map
print('map', list(map(lambda x: x * 2, range(5))))

# range filter
print('filter', list(filter(lambda x: x % 2 == 0, range(10))))

# range with sys.maxsize-like large
r18 = range(10**10)
print('large len', len(r18))
print('large index', r18[0], r18[10**9], r18[-1])
print('large contains', 5 in r18, 10**10 in r18)

# range with very large step
r19 = range(0, 10**10, 10**9)
print('large step len', len(r19))
print('large step list', list(r19))

# range attributes read-only
r20 = range(5)
err('set start', lambda: setattr(r20, 'start', 0))
err('set stop', lambda: setattr(r20, 'stop', 0))
err('set step', lambda: setattr(r20, 'step', 1))

# range getitem with slice returns range
r21 = range(10)
result = r21[2:5]
print('getitem slice type', type(result).__name__)

# range getitem with int returns int
result2 = r21[0]
print('getitem int type', type(result2).__name__)

# range contains uses eq
print('contains float eq', 3.0 in range(5))
print('contains bool eq', True in range(2))

# range index uses eq
r22 = range(0, 10, 2)
print('index float', r22.index(4.0))
err('index float missing', r22.index, 3.0)

# range count uses eq
print('count float', r22.count(4.0))
print('count bool', r22.count(True))

# range equality with same sequence
print('eq same seq', range(0, 10, 2) == range(0, 10, 2))
print('eq diff seq', range(0, 10, 2) == range(0, 10, 3))
print('eq empty', range(0) == range(0))
print('eq empty2', range(5, 5) == range(0))

# range hash consistency
print('hash consistent', hash(range(5)) == hash(range(5)))
print('hash eq seq', hash(range(0, 5)) == hash(range(5)))

# range repr consistency
print('repr consistent', repr(range(5)) == repr(range(5)))

# range str
print('str', str(range(5)))

# range iteration protocol
r23 = range(3)
it = iter(r23)
print('iter next', next(it))
print('iter next2', next(it))
print('iter next3', next(it))
err('iter exhausted', next, it)

# range reversed protocol
r24 = range(3)
rit = reversed(r24)
print('rev next', next(rit))
print('rev next2', next(rit))
print('rev next3', next(rit))
err('rev exhausted', next, rit)

# range len protocol
print('len protocol', len(range(5)))

# range contains protocol
print('contains protocol', 3 in range(5))

# range getitem protocol
print('getitem protocol', range(5)[2])

# range iter protocol
print('iter protocol', list(iter(range(3))))

# range reversed protocol
print('reversed protocol', list(reversed(range(3))))

# range bool protocol
print('bool protocol', bool(range(3)))

# range eq protocol
print('eq protocol', range(3) == range(3))

# range ne protocol
print('ne protocol', range(3) != range(4))

# range hash protocol
print('hash protocol', hash(range(3)) == hash(range(3)))

# range final
r_final = range(2, 20, 3)
print('final list', list(r_final))
print('final len', len(r_final))
print('final start', r_final.start)
print('final stop', r_final.stop)
print('final step', r_final.step)
print('final index 0', r_final[0])
print('final index -1', r_final[-1])
print('final contains', 8 in r_final)
print('final slice', list(r_final[1:3]))
print('final reversed', list(reversed(r_final)))
print('final min', min(r_final))
print('final max', max(r_final))
print('final sum', sum(r_final))
print('final repr', repr(r_final))