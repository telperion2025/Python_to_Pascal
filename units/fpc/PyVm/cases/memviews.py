def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# memoryview basics
m = memoryview(b'hello')
print('len', len(m))
print('itemsize', m.itemsize)
print('nbytes', m.nbytes)
print('ndim', m.ndim)
print('shape', m.shape)
print('strides', m.strides)
print('readonly', m.readonly)
print('format', m.format)
print('tobytes', m.tobytes())
print('tolist', m.tolist())

# memoryview indexing
print('index 0', m[0])
print('index 4', m[4])
print('index neg', m[-1])
err('index range', lambda: m[5])

# memoryview slicing
print('slice', m[1:4].tobytes())
print('slice all', m[:].tobytes())
print('slice step', m[::2].tobytes())
print('slice rev', m[::-1].tobytes())

# memoryview from bytearray
ba = bytearray(b'hello')
m2 = memoryview(ba)
print('from bytearray', m2.tobytes())
print('readonly ba', m2.readonly)
ba[0] = 74
print('after ba change', m2.tobytes())

# memoryview readonly from bytes
m3 = memoryview(b'hello')
print('readonly bytes', m3.readonly)
err('set item bytes', lambda: m3.__setitem__(0, 74))

# memoryview set item on bytearray
m4 = memoryview(bytearray(b'hello'))
m4[0] = 74
print('set item', m4.tobytes())
err('set item range', lambda: m4.__setitem__(0, 256))

# memoryview comparison
print('eq', memoryview(b'abc') == memoryview(b'abc'))
print('ne', memoryview(b'abc') != memoryview(b'abd'))
print('eq bytes', memoryview(b'abc') == b'abc')
print('eq bytearray', memoryview(b'abc') == bytearray(b'abc'))
print('eq str', memoryview(b'abc') == 'abc')

# memoryview hash
print('hash eq', hash(memoryview(b'abc')) == hash(memoryview(b'abc')))
print('hash bytes eq', hash(memoryview(b'abc')) == hash(b'abc'))

# memoryview bool
print('bool empty', bool(memoryview(b'')))
print('bool nonempty', bool(memoryview(b'a')))

# memoryview iteration
print('iter', list(memoryview(b'abc')))
print('reversed', list(reversed(memoryview(b'abc'))))

# memoryview contains
print('in', 104 in memoryview(b'hello'))
print('not in', 120 in memoryview(b'hello'))

# memoryview cast
m5 = memoryview(b'\x01\x00\x02\x00')
print('cast B', m5.cast('B').tolist())
print('cast b', m5.cast('b').tolist())
err('cast bad', lambda: m5.cast('x'))

# memoryview release
m6 = memoryview(b'hello')
m6.release()
err('after release tobytes', m6.tobytes)
err('after release len', len, m6)

# memoryview context manager
with memoryview(b'hello') as m7:
    print('with', m7.tobytes())
err('after with', m7.tobytes)

# memoryview hex
print('hex', memoryview(b'hello').hex())

# memoryview from array-like
print('from bytearray slice', memoryview(bytearray(b'hello'))[1:4].tobytes())

# memoryview multi-dimensional (from cast)
m8 = memoryview(b'\x01\x02\x03\x04').cast('B', shape=[2, 2])
print('ndim 2', m8.ndim)
print('shape 2', m8.shape)
print('tolist 2', m8.tolist())

# memoryview eq with different types
print('eq int', memoryview(b'abc') == 123)
print('ne int', memoryview(b'abc') != 123)

# memoryview str/repr (avoid addresses)
print('str type', type(str(memoryview(b'hello'))).__name__)
print('repr type', type(repr(memoryview(b'hello'))).__name__)

# memoryview obj attribute
print('obj type', type(memoryview(b'hello').obj).__name__)
print('obj bytearray', type(memoryview(bytearray(b'hi')).obj).__name__)

# memoryview c_contiguous
print('c_contig', memoryview(b'hello').c_contiguous)
print('f_contig', memoryview(b'hello').f_contiguous)
print('contiguous', memoryview(b'hello').contiguous)

# memoryview from non-buffer
err('from int', memoryview, 42)
err('from str', memoryview, 'hello')
err('from list', memoryview, [1, 2, 3])

# memoryview slicing with step
m9 = memoryview(b'abcdef')
print('step 2', m9[::2].tobytes())
print('step -1', m9[::-1].tobytes())
print('step 2 reverse', m9[::-2].tobytes())

# memoryview assignment via slice
ba2 = bytearray(b'abcdef')
m10 = memoryview(ba2)
m10[1:3] = b'XY'
print('slice assign', m10.tobytes())
err('slice assign wrong size', lambda: m10.__setitem__(slice(1, 3), b'XYZ'))

# memoryview tobytes after release
m11 = memoryview(b'test')
m11.release()
err('released tobytes', m11.tobytes)
err('released tolist', m11.tolist)
err('released hex', m11.hex)

# memoryview comparison operators
err('lt', lambda: memoryview(b'abc') < memoryview(b'abd'))
err('gt', lambda: memoryview(b'abc') > memoryview(b'abd'))

# memoryview add (not supported)
err('add', lambda: memoryview(b'ab') + memoryview(b'cd'))

# memoryview mul (not supported)
err('mul', lambda: memoryview(b'ab') * 2)

# memoryview contains sub-bytes
err('sub in', lambda: b'ell' in memoryview(b'hello'))

# memoryview from memoryview
m12 = memoryview(b'hello')
m13 = memoryview(m12)
print('from memoryview', m13.tobytes())

# memoryview empty
m14 = memoryview(b'')
print('empty len', len(m14))
print('empty tobytes', m14.tobytes())
print('empty tolist', m14.tolist())
print('empty bool', bool(m14))

# more memoryview tests
m15 = memoryview(b'abcdefgh')
print('len 8', len(m15))
print('nbytes 8', m15.nbytes)
print('slice 2:6', m15[2:6].tobytes())
print('slice neg', m15[-3:].tobytes())
print('index 7', m15[7])
print('index neg1', m15[-1])

# memoryview from bytearray mutation visible
ba3 = bytearray(b'xyz')
mv = memoryview(ba3)
print('before', mv.tobytes())
ba3[0] = 97
print('after ba change', mv.tobytes())
mv[1] = 98
print('after mv change', ba3)

# memoryview slice of slice
m16 = memoryview(b'abcdefgh')
s1 = m16[2:6]
print('slice len', len(s1))
print('slice tobytes', s1.tobytes())
s2 = s1[1:3]
print('slice of slice', s2.tobytes())

# memoryview readonly attribute
print('readonly bytes', memoryview(b'abc').readonly)
print('readonly bytearray', memoryview(bytearray(b'abc')).readonly)

# memoryview format attribute
print('format B', memoryview(b'abc').format)
m17 = memoryview(b'\x01\x00').cast('H')
print('format H', m17.format)
print('itemsize H', m17.itemsize)

# memoryview ndim and shape
print('ndim 1', memoryview(b'abc').ndim)
print('shape 1', memoryview(b'abc').shape)
m18 = memoryview(b'\x01\x02\x03\x04\x05\x06').cast('B', shape=[2, 3])
print('ndim 2d', m18.ndim)
print('shape 2d', m18.shape)
print('len 2d', len(m18))

# memoryview strides
print('strides 1d', memoryview(b'abc').strides)
m19 = memoryview(b'\x01\x02\x03\x04').cast('B', shape=[2, 2])
print('strides 2d', m19.strides)

# memoryview tolist on multi-dim
print('tolist 2d', m19.tolist())

# memoryview eq after mutation
ba4 = bytearray(b'abc')
m20 = memoryview(ba4)
m21 = memoryview(bytes(ba4))
print('eq before', m20 == m21)
ba4[0] = 120
print('eq after', m20 == m21)

# memoryview hash after mutation (bytearray-based is unhashable)
err('hash bytearray view', hash, memoryview(bytearray(b'abc')))
print('hash bytes view', hash(memoryview(b'abc')) == hash(b'abc'))

# memoryview contains int
print('contains', 97 in memoryview(b'abc'))
print('not contains', 120 in memoryview(b'abc'))

# memoryview iteration yields ints
print('iter ints', list(memoryview(b'ab')))

# memoryview reversed
print('reversed', list(reversed(memoryview(b'abc'))))

# memoryview min/max
print('min', min(memoryview(b'hello')))
print('max', max(memoryview(b'hello')))

# memoryview sum
print('sum', sum(memoryview(b'\x01\x02\x03')))

# memoryview bool conversion
print('bool nonempty', bool(memoryview(b'a')))
print('bool empty', bool(memoryview(b'')))

# memoryview slice assignment same size
ba5 = bytearray(b'abcdef')
m22 = memoryview(ba5)
m22[0:3] = b'XYZ'
print('assign same size', m22.tobytes())
m22[3:6] = b'123'
print('assign second half', m22.tobytes())

# memoryview slice assignment different size error
err('assign diff size', lambda: m22.__setitem__(slice(0, 3), b'AB'))

# memoryview index assignment
ba6 = bytearray(b'abc')
m23 = memoryview(ba6)
m23[0] = 120
print('index assign', m23.tobytes())
err('index assign range', lambda: m23.__setitem__(0, 300))
err('index assign negative', lambda: m23.__setitem__(0, -1))

# memoryview del (not supported)
err('del item', lambda: m23.__delitem__(0))

# memoryview from bytes is readonly
m24 = memoryview(b'abc')
err('setitem readonly', lambda: m24.__setitem__(0, 120))

# memoryview cast between formats
m25 = memoryview(b'\x01\x00\x00\x00')
print('cast I', m25.cast('I').tolist())
print('cast i', m25.cast('i').tolist())
print('cast H', m25.cast('H').tolist())
print('cast h', m25.cast('h').tolist())
print('cast B back', m25.cast('I').cast('B').tolist())

# memoryview cast non-contiguous error
m26 = memoryview(b'abcdef')[::2]
err('cast non-contig', lambda: m26.cast('I'))

# memoryview release then attributes
m27 = memoryview(b'test')
m27.release()
err('released nbytes', lambda: m27.nbytes)
err('released itemsize', lambda: m27.itemsize)
err('released shape', lambda: m27.shape)
err('released readonly', lambda: m27.readonly)

# memoryview context manager releases
with memoryview(b'hello') as m28:
    print('in with', len(m28))
print('after with released', end=' ')
err('after with len', len, m28)

# memoryview comparison with bytearray
print('eq bytearray', memoryview(b'abc') == bytearray(b'abc'))
print('eq bytes', memoryview(b'abc') == b'abc')
print('ne bytes', memoryview(b'abc') != b'abd')

# memoryview as dict key (bytes-based)
print('dict key', {memoryview(b'abc'): 1}[memoryview(b'abc')])

# memoryview in set (bytes-based)
print('in set', memoryview(b'abc') in {memoryview(b'abc')})

# memoryview obj is original
b_orig = b'hello'
m29 = memoryview(b_orig)
print('obj is orig', m29.obj is b_orig)

ba_orig = bytearray(b'hi')
m30 = memoryview(ba_orig)
print('obj is ba', m30.obj is ba_orig)

# memoryview nbytes vs len
m31 = memoryview(b'\x01\x00\x02\x00').cast('H')
print('len H', len(m31))
print('nbytes H', m31.nbytes)
print('itemsize H', m31.itemsize)

# memoryview empty slice
m32 = memoryview(b'abc')
print('empty slice', m32[5:10].tobytes())
print('empty slice len', len(m32[5:10]))

# memoryview negative indices
m33 = memoryview(b'abcde')
print('neg index', m33[-1])
print('neg slice', m33[-3:].tobytes())
print('neg step', m33[::-1].tobytes())

# memoryview step slice
m34 = memoryview(b'abcdef')
print('step 2', m34[::2].tobytes())
print('step 3', m34[::3].tobytes())
print('rev step 2', m34[::-2].tobytes())

# memoryview from bytearray slice
ba7 = bytearray(b'hello world')
m35 = memoryview(ba7)[6:]
print('ba slice', m35.tobytes())
ba7[6] = 87
print('ba slice after change', m35.tobytes())

# memoryview equality with different lengths
print('eq diff len', memoryview(b'ab') == memoryview(b'abc'))
print('ne diff len', memoryview(b'ab') != memoryview(b'abc'))

# memoryview hash consistency
print('hash consistent', hash(memoryview(b'abc')) == hash(memoryview(b'abc')))
print('hash differs', hash(memoryview(b'abc')) != hash(memoryview(b'abd')))

# memoryview contains uses eq
print('contains bytes', 97 in memoryview(b'abc'))
print('contains int eq', 97.0 in memoryview(b'abc'))

# memoryview iteration protocol
it = iter(memoryview(b'ab'))
print('iter next', next(it))
print('iter next2', next(it))
err('iter exhausted', next, it)

# memoryview reversed iterator
rit = reversed(memoryview(b'ab'))
print('rev next', next(rit))
print('rev next2', next(rit))
err('rev exhausted', next, rit)

# memoryview len of cast
m36 = memoryview(b'\x01\x02\x03\x04\x05\x06\x07\x08').cast('Q')
print('len Q', len(m36))
print('nbytes Q', m36.nbytes)
print('tolist Q', m36.tolist())

# memoryview shape of 1d
m37 = memoryview(b'abcd')
print('shape 1d', m37.shape)
print('strides 1d', m37.strides)

# memoryview suboffsets (usually empty or None)
print('suboffsets', memoryview(b'abc').suboffsets)

# memoryview readonly after cast from bytes
m38 = memoryview(b'\x01\x00').cast('H')
print('readonly cast', m38.readonly)
err('setitem cast readonly', lambda: m38.__setitem__(0, 5))

# memoryview from bytearray cast is writable
ba8 = bytearray(b'\x01\x00')
m39 = memoryview(ba8).cast('H')
print('readonly ba cast', m39.readonly)
m39[0] = 258
print('after setitem cast', m39.tolist())

# memoryview multi-dimensional indexing
m40 = memoryview(b'\x01\x02\x03\x04\x05\x06').cast('B', shape=[2, 3])
print('2d len', len(m40))
print('2d shape', m40.shape)
print('2d tolist', m40.tolist())
print('2d nbytes', m40.nbytes)
err('2d index', lambda: m40[0])

# memoryview tobytes on multi-dim
print('2d tobytes', m40.tobytes())

# memoryview hex on multi-dim
print('2d hex', m40.hex())

# memoryview eq multi-dim
m41 = memoryview(b'\x01\x02\x03\x04\x05\x06').cast('B', shape=[2, 3])
print('2d eq', m40 == m41)
print('2d eq bytes', m40 == b'\x01\x02\x03\x04\x05\x06')

# memoryview hash multi-dim (from bytes)
err('hash 2d bytes', hash, memoryview(b'\x01\x02\x03\x04').cast('B', shape=[2, 2]))

# memoryview release idempotent
m42 = memoryview(b'test')
m42.release()
m42.release()
print('double release ok', True)

# memoryview context manager nested
with memoryview(b'ab') as ma:
    with memoryview(b'cd') as mb:
        print('nested', ma.tobytes(), mb.tobytes())
print('nested done', True)

# memoryview from memoryview of bytearray
ba9 = bytearray(b'hello')
m43 = memoryview(ba9)
m44 = memoryview(m43)
print('mv of mv', m44.tobytes())
ba9[0] = 74
print('mv of mv after', m44.tobytes())

# memoryview slice keeps reference
ba10 = bytearray(b'abcdef')
m45 = memoryview(ba10)
s45 = m45[2:4]
print('slice ref', s45.tobytes())
ba10[2] = 88
print('slice ref after', s45.tobytes())

# memoryview format after cast
m46 = memoryview(b'\x01\x00\x00\x00').cast('I')
print('format I', m46.format)
print('itemsize I', m46.itemsize)
print('nbytes I', m46.nbytes)
print('len I', len(m46))

# memoryview contiguous flags
m47 = memoryview(b'abcdef')[::2]
print('c_contig slice', m47.c_contiguous)
print('f_contig slice', m47.f_contiguous)
print('contig slice', m47.contiguous)

m48 = memoryview(b'abcdef')
print('c_contig full', m48.c_contiguous)
print('contig full', m48.contiguous)

# memoryview from empty bytearray
ba11 = bytearray()
m49 = memoryview(ba11)
print('empty ba len', len(m49))
print('empty ba tobytes', m49.tobytes())
print('empty ba readonly', m49.readonly)

# memoryview comparison chaining
print('eq chain', memoryview(b'ab') == memoryview(b'ab') == b'ab')

# memoryview bool in condition
if memoryview(b'x'):
    print('bool true branch', True)
if not memoryview(b''):
    print('bool false branch', True)

# memoryview as function argument
def take_mv(m):
    return m.tobytes()
print('as arg', take_mv(memoryview(b'hello')))

# memoryview returned from function
def give_mv():
    return memoryview(b'world')
print('as return', give_mv().tobytes())

# memoryview in list
print('in list', [memoryview(b'a'), memoryview(b'b')][0].tobytes())

# memoryview in tuple
print('in tuple', (memoryview(b'x'),)[0].tobytes())

# memoryview attribute access
m50 = memoryview(b'test')
print('attr obj', type(m50.obj).__name__)
print('attr nbytes', m50.nbytes)
print('attr readonly', m50.readonly)
print('attr format', m50.format)
print('attr itemsize', m50.itemsize)
print('attr ndim', m50.ndim)
print('attr shape', m50.shape)
print('attr strides', m50.strides)
print('attr suboffsets', m50.suboffsets)
print('attr c_contiguous', m50.c_contiguous)
print('attr f_contiguous', m50.f_contiguous)
print('attr contiguous', m50.contiguous)

# memoryview method calls
m51 = memoryview(b'hello')
print('method tobytes', m51.tobytes())
print('method tolist', m51.tolist())
print('method hex', m51.hex())
print('method cast', m51.cast('B').tobytes())
m51.release()
print('method release done', True)

# memoryview special methods
m52 = memoryview(b'ab')
print('special len', len(m52))
print('special iter', list(iter(m52)))
print('special reversed', list(reversed(m52)))
print('special contains', 97 in m52)
print('special getitem', m52[0])
print('special bool', bool(m52))
print('special eq', m52 == m52)
print('special ne', m52 != memoryview(b'cd'))
print('special hash', hash(m52) == hash(memoryview(b'ab')))

# memoryview with bytearray special methods
ba12 = bytearray(b'xy')
m53 = memoryview(ba12)
print('ba special setitem', end=' ')
m53[0] = 122
print(m53.tobytes())
print('ba special getitem', m53[0])
print('ba special len', len(m53))
err('ba special hash', hash, m53)

# memoryview cast shape parameter
m54 = memoryview(b'\x01\x02\x03\x04\x05\x06\x07\x08')
m55 = m54.cast('B', shape=[4, 2])
print('cast shape', m55.shape)
print('cast shape ndim', m55.ndim)
print('cast shape len', len(m55))
print('cast shape tolist', m55.tolist())
err('cast bad shape', lambda: m54.cast('B', shape=[3, 3]))

# memoryview cast with shape on non-contiguous
m56 = memoryview(b'abcdef')[::2]
err('cast shape non-contig', lambda: m56.cast('B', shape=[3]))

# memoryview slice of multi-dim
m57 = memoryview(b'\x01\x02\x03\x04\x05\x06').cast('B', shape=[2, 3])
print('2d slice len', len(m57))
err('2d sub index', lambda: m57[0])

# memoryview iteration over multi-dim
m58 = memoryview(b'\x01\x02\x03\x04').cast('B', shape=[2, 2])
err('2d iter list', lambda: [x for x in m58])

# memoryview eq with different shape
m59 = memoryview(b'\x01\x02\x03\x04').cast('B', shape=[2, 2])
m60 = memoryview(b'\x01\x02\x03\x04').cast('B', shape=[4])
print('diff shape eq', m59 == m60)
print('diff shape eq bytes', m59 == b'\x01\x02\x03\x04')

# memoryview nbytes for multi-dim
print('2d nbytes', m59.nbytes)
print('1d nbytes', m60.nbytes)

# memoryview itemsize for multi-dim
print('2d itemsize', m59.itemsize)
print('1d itemsize', m60.itemsize)

# memoryview readonly for multi-dim from bytes
print('2d readonly', m59.readonly)

# memoryview from bytearray multi-dim writable
ba13 = bytearray(b'\x01\x02\x03\x04')
m61 = memoryview(ba13).cast('B', shape=[2, 2])
print('2d ba readonly', m61.readonly)
err('2d ba index', lambda: m61[0])

# memoryview tolist nested
m62 = memoryview(b'\x01\x02\x03\x04\x05\x06\x07\x08').cast('B', shape=[2, 2, 2])
print('3d tolist', m62.tolist())
print('3d shape', m62.shape)
print('3d ndim', m62.ndim)

# memoryview len of 3d
print('3d len', len(m62))
err('3d index', lambda: m62[0])

# memoryview iteration of 3d
err('3d iter lens', lambda: [len(x) for x in m62])

# memoryview tobytes of 3d
print('3d tobytes', m62.tobytes())

# memoryview hex of 3d
print('3d hex len', len(m62.hex()))

# memoryview cast to same format
m63 = memoryview(b'abcd')
print('cast same', m63.cast('B').tobytes())

# memoryview cast to larger itemsize
m64 = memoryview(b'\x01\x00\x00\x00\x00\x00\x00\x00')
print('cast Q', m64.cast('Q').tolist())
print('cast d', m64.cast('d').tolist())

# memoryview cast error on wrong size
m65 = memoryview(b'abc')
err('cast wrong size', lambda: m65.cast('I'))

# memoryview attributes after cast
m66 = memoryview(b'\x01\x00\x00\x00').cast('I')
print('cast attrs format', m66.format)
print('cast attrs itemsize', m66.itemsize)
print('cast attrs nbytes', m66.nbytes)
print('cast attrs len', len(m66))
print('cast attrs ndim', m66.ndim)
print('cast attrs shape', m66.shape)
print('cast attrs strides', m66.strides)

# memoryview equality after cast
m67 = memoryview(b'\x01\x00\x00\x00')
m68 = m67.cast('I')
print('cast eq orig', m68 == m67)
print('cast eq bytes', m68 == b'\x01\x00\x00\x00')

# memoryview hash after cast (from bytes)
err('cast hash', hash, m68)

# memoryview contains after cast
err('cast contains', lambda: 1 in m68)

# memoryview iteration after cast
print('cast iter', list(m68))

# memoryview indexing after cast
print('cast index', m68[0])

# memoryview slicing after cast
print('cast slice', m68[:].tolist())

# memoryview reversed after cast
print('cast reversed', list(reversed(m68)))

# memoryview min/max after cast
print('cast min', min(m68))
print('cast max', max(m68))

# memoryview sum after cast
print('cast sum', sum(m68))

# memoryview bool after cast
print('cast bool', bool(m68))

# memoryview release after cast
m69 = memoryview(b'\x01\x00').cast('H')
m69.release()
err('cast released tobytes', m69.tobytes)
err('cast released len', len, m69)

# memoryview context manager with cast
with memoryview(b'\x01\x00').cast('H') as m70:
    print('cast with', m70.tolist())
err('cast after with', m70.tobytes)

# memoryview from bytearray cast writable
ba14 = bytearray(b'\x01\x00')
m71 = memoryview(ba14).cast('H')
m71[0] = 513
print('cast ba writable', m71.tolist())
print('cast ba underlying', ba14)

# memoryview cast readonly from bytes
m72 = memoryview(b'\x01\x00').cast('H')
print('cast readonly', m72.readonly)
err('cast setitem readonly', lambda: m72.__setitem__(0, 5))

# memoryview multi-dim from bytearray
ba15 = bytearray(b'\x01\x02\x03\x04\x05\x06')
m73 = memoryview(ba15).cast('B', shape=[2, 3])
print('multi ba shape', m73.shape)
print('multi ba tolist', m73.tolist())
err('multi ba index', lambda: m73[0])

# memoryview multi-dim slice
m74 = memoryview(b'\x01\x02\x03\x04\x05\x06').cast('B', shape=[2, 3])
err('multi row index', lambda: m74[0])

# memoryview multi-dim iteration
m75 = memoryview(b'\x01\x02\x03\x04').cast('B', shape=[2, 2])
err('multi iter', lambda: list(m75))

# memoryview multi-dim eq
m76 = memoryview(b'\x01\x02\x03\x04').cast('B', shape=[2, 2])
m77 = memoryview(b'\x01\x02\x03\x04').cast('B', shape=[2, 2])
print('multi eq', m76 == m77)
m78 = memoryview(b'\x01\x02\x03\x05').cast('B', shape=[2, 2])
print('multi ne', m76 != m78)

# memoryview multi-dim hash (from bytes, should work)
err('multi hash', hash, m76)

# memoryview multi-dim contains
err('multi contains', lambda: 1 in m76)

# memoryview multi-dim bool
print('multi bool', bool(m76))

# memoryview empty multi-dim
err('empty multi cast', lambda: memoryview(b'').cast('B', shape=[0]))

# memoryview nbytes consistency
m80 = memoryview(b'abcdef')
print('nbytes eq len', m80.nbytes == len(m80) * m80.itemsize)

# memoryview cast preserves nbytes
m81 = memoryview(b'\x01\x00\x02\x00')
print('cast nbytes same', m81.cast('H').nbytes == m81.nbytes)

# memoryview shape product equals len for 1d
m82 = memoryview(b'abcd')
print('shape product', m82.shape[0] == len(m82))

# memoryview strides for contiguous
m83 = memoryview(b'abcd')
print('strides contiguous', m83.strides == (1,))

# memoryview c_contiguous for slice
m84 = memoryview(b'abcdef')[::2]
print('slice not c_contig', not m84.c_contiguous)

# memoryview f_contiguous for 1d
m85 = memoryview(b'abcd')
print('1d f_contig', m85.f_contiguous)

# memoryview suboffsets always empty for bytes
m86 = memoryview(b'abcd')
print('suboffsets empty', m86.suboffsets == ())

# memoryview from memoryview keeps attributes
m87 = memoryview(b'hello')
m88 = memoryview(m87)
print('mv mv nbytes', m88.nbytes == m87.nbytes)
print('mv mv readonly', m88.readonly == m87.readonly)
print('mv mv format', m88.format == m87.format)

# memoryview release propagates
m89 = memoryview(b'test')
m90 = memoryview(m89)
m89.release()
err('mv mv released', m90.tobytes)

# memoryview slice release independent
m91 = memoryview(b'abcdef')
s91 = m91[1:4]
m91.release()
err('slice after orig release', s91.tobytes)

# memoryview context manager with slice
with memoryview(b'abcdef') as m92:
    s92 = m92[1:4]
    print('ctx slice', s92.tobytes())
err('ctx slice after', s92.tobytes)

# memoryview equality with memoryview of same bytes
print('eq same bytes', memoryview(b'abc') == memoryview(b'abc'))
print('eq diff bytes', memoryview(b'abc') == memoryview(b'abd'))

# memoryview equality with bytes
print('eq bytes obj', memoryview(b'abc') == b'abc')
print('eq bytes obj ne', memoryview(b'abc') == b'abd')

# memoryview equality with bytearray
print('eq ba obj', memoryview(b'abc') == bytearray(b'abc'))

# memoryview hash equals bytes hash
print('hash eq bytes', hash(memoryview(b'abc')) == hash(b'abc'))

# memoryview in set with bytes
print('set with bytes', memoryview(b'abc') in {b'abc'})

# memoryview as dict key with bytes
print('dict with bytes', {b'abc': 1}[memoryview(b'abc')])

# memoryview comparison with int (always unequal)
print('eq int false', memoryview(b'abc') == 123)
print('ne int true', memoryview(b'abc') != 123)

# memoryview comparison with str (always unequal)
print('eq str false', memoryview(b'abc') == 'abc')
print('ne str true', memoryview(b'abc') != 'abc')

# memoryview comparison with list (always unequal)
print('eq list false', memoryview(b'abc') == [97, 98, 99])

# memoryview ordering not supported
err('lt not supported', lambda: memoryview(b'abc') < memoryview(b'abd'))
err('le not supported', lambda: memoryview(b'abc') <= memoryview(b'abd'))
err('gt not supported', lambda: memoryview(b'abc') > memoryview(b'abd'))
err('ge not supported', lambda: memoryview(b'abc') >= memoryview(b'abd'))

# memoryview arithmetic not supported
err('add not supported', lambda: memoryview(b'ab') + memoryview(b'cd'))
err('sub not supported', lambda: memoryview(b'ab') - memoryview(b'cd'))
err('mul not supported', lambda: memoryview(b'ab') * 2)
err('rmul not supported', lambda: 2 * memoryview(b'ab'))

# memoryview contains sub-bytes not supported
err('sub bytes in', lambda: b'ab' in memoryview(b'abc'))

# memoryview index with slice returns memoryview
m93 = memoryview(b'abcdef')
print('getitem slice type', type(m93[1:4]).__name__)

# memoryview index with int returns int
print('getitem int type', type(m93[0]).__name__)

# memoryview setitem with slice on writable
ba16 = bytearray(b'abcdef')
m94 = memoryview(ba16)
m94[1:4] = b'XYZ'
print('setitem slice', m94.tobytes())

# memoryview setitem with int on writable
m94[0] = 97
print('setitem int', m94.tobytes())

# memoryview delitem not supported
err('delitem not supported', lambda: m94.__delitem__(0))

# memoryview len after slice
m95 = memoryview(b'abcdef')
print('len after slice', len(m95[1:4]))

# memoryview nbytes after slice
print('nbytes after slice', m95[1:4].nbytes)

# memoryview readonly after slice from bytes
print('readonly slice bytes', m95[1:4].readonly)

# memoryview readonly after slice from bytearray
ba17 = bytearray(b'abcdef')
m96 = memoryview(ba17)
print('readonly slice ba', m96[1:4].readonly)

# memoryview format after slice
print('format slice', m95[1:4].format)

# memoryview itemsize after slice
print('itemsize slice', m95[1:4].itemsize)

# memoryview ndim after slice
print('ndim slice', m95[1:4].ndim)

# memoryview shape after slice
print('shape slice', m95[1:4].shape)

# memoryview iteration after slice
print('iter slice', list(m95[1:4]))

# memoryview contains after slice
print('contains slice', 98 in m95[1:4])

# memoryview eq after slice
print('eq slice', m95[1:4] == memoryview(b'bcd'))

# memoryview hash after slice (from bytes)
print('hash slice', hash(m95[1:4]) == hash(memoryview(b'bcd')))

# memoryview tobytes after slice
print('tobytes slice', m95[1:4].tobytes())

# memoryview tolist after slice
print('tolist slice', m95[1:4].tolist())

# memoryview hex after slice
print('hex slice', m95[1:4].hex())

# memoryview cast after slice (contiguous)
m97 = memoryview(b'\x01\x00\x02\x00\x03\x00\x04\x00')
print('cast slice contig', m97[0:4].cast('H').tolist())

# memoryview cast after slice (non-contiguous)
m98 = memoryview(b'\x01\x00\x02\x00\x03\x00\x04\x00')
err('cast slice non-contig', lambda: m98[::2].cast('H'))

# memoryview release on slice
m99 = memoryview(b'abcdef')
s99 = m99[1:4]
s99.release()
err('released slice tobytes', s99.tobytes)
print('orig still ok', m99.tobytes())

# memoryview context manager on slice
with memoryview(b'abcdef')[1:4] as s100:
    print('ctx slice direct', s100.tobytes())

# memoryview from bytes slice is readonly
m101 = memoryview(b'abcdef')[1:4]
print('bytes slice readonly', m101.readonly)
err('bytes slice setitem', lambda: m101.__setitem__(0, 120))

# memoryview from bytearray slice is writable
ba18 = bytearray(b'abcdef')
m102 = memoryview(ba18)[1:4]
print('ba slice readonly', m102.readonly)
m102[0] = 88
print('ba slice after set', m102.tobytes())
print('ba underlying', ba18)

# memoryview chained slicing
m103 = memoryview(b'abcdefgh')
print('chained slice', m103[1:7][2:5].tobytes())
print('chained slice len', len(m103[1:7][2:5]))

# memoryview negative step slicing
m104 = memoryview(b'abcdef')
print('neg step', m104[::-1].tobytes())
print('neg step 2', m104[::-2].tobytes())
print('neg start', m104[4:1:-1].tobytes())

# memoryview empty result slicing
m105 = memoryview(b'abc')
print('empty slice 1', m105[5:10].tobytes())
print('empty slice 2', m105[2:2].tobytes())
print('empty slice 3', m105[2:1].tobytes())

# memoryview bool of empty slice
print('bool empty slice', bool(m105[5:10]))

# memoryview len of empty slice
print('len empty slice', len(m105[5:10]))

# memoryview iteration of empty slice
print('iter empty slice', list(m105[5:10]))

# memoryview eq of empty slices
print('eq empty slices', m105[5:10] == m105[2:2])

# memoryview hash of empty slice
print('hash empty slice', hash(m105[5:10]) == hash(memoryview(b'')))

# memoryview from empty bytes
m106 = memoryview(b'')
print('empty all attrs', m106.nbytes, m106.readonly, m106.format, m106.itemsize, m106.ndim, m106.shape)

# memoryview from empty bytearray
ba19 = bytearray()
m107 = memoryview(ba19)
print('empty ba attrs', m107.nbytes, m107.readonly, m107.format, m107.itemsize, m107.ndim, m107.shape)

# memoryview cast empty
m108 = memoryview(b'')
print('cast empty', m108.cast('B').tobytes())
print('cast empty to H len', len(m108.cast('H')))

# memoryview multi-dim empty
err('multi empty cast', lambda: memoryview(b'').cast('B', shape=[0, 0]))

# memoryview attributes are read-only
m110 = memoryview(b'abc')
err('set nbytes', lambda: setattr(m110, 'nbytes', 10))
err('set readonly', lambda: setattr(m110, 'readonly', False))
err('set format', lambda: setattr(m110, 'format', 'x'))

# memoryview methods are read-only
err('set tobytes', lambda: setattr(m110, 'tobytes', None))

# memoryview dir
print('has tobytes', hasattr(m110, 'tobytes'))
print('has tolist', hasattr(m110, 'tolist'))
print('has hex', hasattr(m110, 'hex'))
print('has cast', hasattr(m110, 'cast'))
print('has release', hasattr(m110, 'release'))

# memoryview type
print('type name', type(m110).__name__)

# memoryview isinstance
print('isinstance', isinstance(m110, memoryview))

# memoryview repr type (no address)
print('repr starts', repr(m110).startswith('<memory'))

# memoryview str type (no address)
print('str starts', str(m110).startswith('<memory'))

# memoryview eq self
print('eq self', m110 == m110)

# memoryview ne self
print('ne self', m110 != m110)

# memoryview hash self
print('hash self', hash(m110) == hash(m110))

# memoryview bool self
print('bool self', bool(m110))

# memoryview len self
print('len self', len(m110))

# memoryview iter self
print('iter self', list(iter(m110)) == list(m110))

# memoryview reversed self
print('reversed self', list(reversed(m110)) == list(reversed(list(m110))))

# memoryview contains self
print('contains self', m110[0] in m110)

# memoryview getitem self
print('getitem self', m110[0] == list(m110)[0])

# memoryview final tests
m111 = memoryview(b'final')
print('final tobytes', m111.tobytes())
print('final tolist', m111.tolist())
print('final hex', m111.hex())
print('final len', len(m111))
print('final nbytes', m111.nbytes)
print('final readonly', m111.readonly)
m111.release()
print('final released', True)
err('final after release', m111.tobytes)
