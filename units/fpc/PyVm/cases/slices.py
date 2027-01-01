def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# slice basics
s = slice(1, 5, 2)
print('start', s.start)
print('stop', s.stop)
print('step', s.step)
print('slice repr', repr(s))

# slice with defaults
s2 = slice(5)
print('slice one arg start', s2.start)
print('slice one arg stop', s2.stop)
print('slice one arg step', s2.step)

s3 = slice(1, 5)
print('slice two args start', s3.start)
print('slice two args stop', s3.stop)
print('slice two args step', s3.step)

s4 = slice(None, None, None)
print('slice all none', s4.start, s4.stop, s4.step)

# slice indices method
print('indices 10', slice(1, 5, 2).indices(10))
print('indices 3', slice(1, 5, 2).indices(3))
print('indices 0', slice(1, 5, 2).indices(0))
print('indices neg', slice(-5, -1).indices(10))
print('indices step neg', slice(5, 1, -1).indices(10))
print('indices all', slice(None).indices(10))
print('indices step zero err', end=' ')
err('indices step zero', slice(1, 5, 0).indices, 10)

# slice equality
print('eq', slice(1, 5, 2) == slice(1, 5, 2))
print('ne', slice(1, 5, 2) != slice(1, 5, 3))
print('ne start', slice(1, 5) != slice(2, 5))
print('eq none', slice(None) == slice(None, None, None))

# slice hash
print('hash eq', hash(slice(1, 5, 2)) == hash(slice(1, 5, 2)))
print('hash ne', hash(slice(1, 5, 2)) != hash(slice(1, 5, 3)))

# slice repr
print('repr full', repr(slice(1, 5, 2)))
print('repr no step', repr(slice(1, 5)))
print('repr one arg', repr(slice(5)))
print('repr all none', repr(slice(None)))
print('repr neg', repr(slice(-5, -1, -1)))

# slice as index
l = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]
print('slice index', l[slice(2, 5)])
print('slice index step', l[slice(0, 10, 2)])
print('slice index neg', l[slice(-3, None)])
print('slice index rev', l[slice(None, None, -1)])

# slice on string
str_val = 'hello world'
print('str slice', str_val[slice(0, 5)])
print('str slice step', str_val[slice(0, 11, 2)])

# slice on tuple
t = (0, 1, 2, 3, 4)
print('tuple slice', t[slice(1, 4)])

# slice on range
r = range(10)
print('range slice', list(r[slice(2, 5)]))

# slice on bytes
b = b'hello'
print('bytes slice', b[slice(1, 4)])

# slice with None components
s5 = slice(None, 5)
print('none start', l[s5])
s6 = slice(5, None)
print('none stop', l[s6])
s7 = slice(None, None, 2)
print('none step start stop', l[s7])

# slice with negative indices
print('neg start', l[slice(-5, None)])
print('neg stop', l[slice(None, -5)])
print('neg both', l[slice(-8, -2)])
print('neg step', l[slice(None, None, -1)])
print('neg step range', l[slice(8, 2, -2)])

# slice with step > 1
print('step 3', l[slice(None, None, 3)])
print('step 5', l[slice(None, None, 5)])

# slice with negative step
print('neg step -2', l[slice(None, None, -2)])
print('neg step -3', l[slice(None, None, -3)])

# slice out of range
print('out of range start', l[slice(100, 200)])
print('out of range neg', l[slice(-100, -50)])

# slice empty result
print('empty slice', l[slice(5, 5)])
print('empty slice rev', l[slice(2, 5, -1)])

# slice indices with various lengths
print('indices len 0', slice(1, 5, 2).indices(0))
print('indices len 1', slice(1, 5, 2).indices(1))
print('indices len 5', slice(1, 5, 2).indices(5))
print('indices len 10', slice(1, 5, 2).indices(10))
print('indices len 100', slice(1, 5, 2).indices(100))

# slice indices with negative values
print('indices neg start', slice(-3, None).indices(10))
print('indices neg stop', slice(None, -3).indices(10))
print('indices neg both', slice(-8, -2).indices(10))
print('indices neg step', slice(None, None, -1).indices(10))
print('indices neg step range', slice(8, 2, -2).indices(10))

# slice indices clamping
print('indices clamp start', slice(100, 200).indices(10))
print('indices clamp neg', slice(-100, -50).indices(10))
print('indices clamp both', slice(-100, 100).indices(10))

# slice indices step zero error
err('indices step zero', slice(1, 5, 0).indices, 10)

# slice construction errors
err('slice no args', slice)
err('slice four args', slice, 1, 2, 3, 4)
err('slice bad type', slice, 'a', 'b')

# slice attributes are read-only
s8 = slice(1, 5, 2)
err('set start', lambda: setattr(s8, 'start', 0))
err('set stop', lambda: setattr(s8, 'stop', 0))
err('set step', lambda: setattr(s8, 'step', 1))

# slice comparison (only eq/ne)
err('slice lt', lambda: slice(1, 5) < slice(1, 6))
err('slice gt', lambda: slice(1, 5) > slice(1, 6))

# slice bool (always True)
print('bool slice', bool(slice(1, 5)))
print('bool slice none', bool(slice(None)))

# slice contains (not supported)
err('slice contains', lambda: 1 in slice(1, 5))

# slice iteration (not supported)
err('slice iter', lambda: list(slice(1, 5)))

# slice len (not supported)
err('slice len', len, slice(1, 5))

# slice getitem (not supported)
err('slice getitem', lambda: slice(1, 5)[0])

# slice as dict key
print('slice dict key', {slice(1, 5): 'a'}[slice(1, 5)])

# slice in set
print('slice in set', len({slice(1, 5), slice(1, 5), slice(1, 6)}))

# slice with Ellipsis
print('ellipsis slice', l[..., 0] if False else 'skip')

# slice with None step
s9 = slice(1, 5, None)
print('none step', s9.step)
print('none step indices', s9.indices(10))

# slice equality with different None patterns
print('eq none variants', slice(None, 5) == slice(None, 5, None))
print('ne none variants', slice(None, 5) != slice(0, 5, None))

# slice hash with None
print('hash none', hash(slice(None, 5)) == hash(slice(None, 5, None)))

# slice repr with None
print('repr none start', repr(slice(None, 5)))
print('repr none stop', repr(slice(1, None)))
print('repr none step', repr(slice(1, 5, None)))
print('repr all none', repr(slice(None, None, None)))

# slice indices return type
result = slice(1, 5, 2).indices(10)
print('indices type', type(result).__name__)
print('indices len', len(result))
print('indices values', result)

# slice indices unpacking
a, b, c = slice(1, 5, 2).indices(10)
print('indices unpack', a, b, c)

# slice used in custom class
class MySeq:
    def __getitem__(self, key):
        if isinstance(key, slice):
            return f'slice({key.start},{key.stop},{key.step})'
        return f'index({key})'
m = MySeq()
print('custom slice', m[1:5:2])
print('custom index', m[3])
print('custom slice none', m[:])
print('custom slice neg', m[::-1])

# slice with custom indices
class MyIndex:
    def __index__(self):
        return 3
print('custom index slice', l[slice(MyIndex(), 8)])

# slice start/stop/step types
s10 = slice(1, 5, 2)
print('start type', type(s10.start).__name__)
print('stop type', type(s10.stop).__name__)
print('step type', type(s10.step).__name__)

s11 = slice(None, None, None)
print('none start type', type(s11.start).__name__)
print('none stop type', type(s11.stop).__name__)
print('none step type', type(s11.step).__name__)

# slice with bool (bool is int)
s12 = slice(True, False)
print('bool start', s12.start)
print('bool stop', s12.stop)

# slice with float (error)
err('slice float', slice, 1.5, 5)

# slice with str (error)
err('slice str', slice, 'a', 'b')

# slice indices with negative length
err('indices neg len', slice(1, 5).indices, -1)

# slice indices with float length
err('indices float len', slice(1, 5).indices, 5.5)

# slice indices with str length
err('indices str len', slice(1, 5).indices, '10')

# slice used in numpy-style (manual)
def apply_slice(seq, s):
    start, stop, step = s.indices(len(seq))
    return seq[start:stop:step]
print('apply slice', apply_slice([0, 1, 2, 3, 4], slice(1, 4)))
print('apply slice step', apply_slice([0, 1, 2, 3, 4], slice(None, None, 2)))
print('apply slice neg', apply_slice([0, 1, 2, 3, 4], slice(None, None, -1)))

# slice equality deep
print('eq deep', slice(1, slice(2, 3), 4) == slice(1, slice(2, 3), 4))

# slice hash deep
print('hash deep', hash(slice(1, slice(2, 3), 4)) == hash(slice(1, slice(2, 3), 4)))

# slice repr deep
print('repr deep', repr(slice(1, slice(2, 3), 4)))

# slice final
s_final = slice(2, 8, 3)
print('final start', s_final.start)
print('final stop', s_final.stop)
print('final step', s_final.step)
print('final indices', s_final.indices(10))
print('final repr', repr(s_final))
print('final eq', s_final == slice(2, 8, 3))
print('final hash', hash(s_final) == hash(slice(2, 8, 3)))
print('final used', list(range(10))[s_final])