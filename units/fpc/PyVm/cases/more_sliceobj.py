# slice objects as objects: attributes, repr, equality, indices
for n in range(0, 8):
    s = slice(n)
    print('slice1', n, s, s.start, s.stop, s.step)
for a in range(0, 5):
    for b in range(0, 5):
        s = slice(a, b)
        print('slice2', a, b, s.start, s.stop, s.step)
for a in range(0, 4):
    for b in range(0, 4):
        for c in range(-2, 3):
            if c != 0:
                s = slice(a, b, c)
                print('slice3', a, b, c, s.start, s.stop, s.step)
for n in range(0, 6):
    s = slice(None, n)
    print('slice none', n, s.start, s.stop, s.step)
for n in range(0, 6):
    s = slice(n, None)
    print('slice none2', n, s.start, s.stop, s.step)
for n in range(0, 6):
    s = slice(None, None, n if n else 1)
    print('slice step', n, s.start, s.stop, s.step)
for n in range(0, 6):
    s = slice(0, 10, 2)
    print('indices', n, s.indices(n))
for n in range(0, 6):
    s = slice(None, None, -1)
    print('indices neg', n, s.indices(n))
for n in range(0, 6):
    s = slice(-n, n)
    print('indices neg2', n, s.indices(10))
for n in range(0, 6):
    a = slice(0, n)
    b = slice(0, n)
    print('slice eq', n, a == b, a != b, hash(a) == hash(b))
for n in range(0, 6):
    a = slice(0, n)
    b = slice(0, n + 1)
    print('slice ne', n, a == b, a != b)
for n in range(0, 6):
    s = slice(0, n, 2)
    print('slice repr', n, repr(s))
for n in range(0, 6):
    s = slice(n)
    print('slice bool', n, bool(s))
for n in range(0, 6):
    s = slice(0, n)
    print('slice hash', n, end=' ')
    try:
        print(hash(s))
    except TypeError:
        print('unhashable')
for n in range(0, 6):
    lst = list(range(10))
    s = slice(0, n)
    print('slice use', n, lst[s])
for n in range(0, 6):
    lst = list(range(10))
    s = slice(n, None)
    print('slice use2', n, lst[s])
for n in range(0, 6):
    lst = list(range(10))
    s = slice(None, None, 2 if n % 2 else 3)
    print('slice use3', n, lst[s])
for n in range(0, 6):
    lst = list(range(10))
    s = slice(None, None, -1)
    print('slice rev', n, lst[s][:n])
for n in range(0, 6):
    s = slice(0, 10, 2)
    print('slice len', n, len(range(10)[s]))
for n in range(0, 6):
    s1 = slice(0, 5)
    s2 = slice(3, 8)
    print('slice overlap', n, list(range(10)[s1]), list(range(10)[s2]))
for n in range(0, 6):
    print('slice in tuple', n, (slice(0, n), slice(n, 10)))
for n in range(0, 6):
    d = {slice(0, n): 'val'}
    print('slice dict', n, d[slice(0, n)])
for n in range(0, 6):
    s = slice(0, n, 1)
    print('slice step1', n, s.step, s.indices(10))
for n in range(0, 6):
    s = slice(n, 0, -1)
    print('slice neg step', n, list(range(10)[s]))
for n in range(0, 6):
    s = slice(-n, -1)
    print('slice neg idx', n, list(range(10)[s]))
for n in range(0, 6):
    s = slice(0, n * 3, n + 1)
    print('slice var step', n, list(range(20)[s]))
for n in range(0, 6):
    print('slice cmp', n, slice(0, n) == slice(0, n), slice(0, n) == slice(0, n + 1))
for n in range(0, 6):
    s = slice(0, n)
    print('slice attrs', n, s.start, s.stop, s.step)
for n in range(0, 6):
    s = slice(None)
    print('slice all none', n, s.start, s.stop, s.step, list(range(5)[s]))
for n in range(0, 6):
    s = slice(n, n)
    print('slice empty', n, list(range(10)[s]))
for n in range(0, 6):
    s = slice(n, n + 1)
    print('slice one', n, list(range(10)[s]))
for n in range(0, 6):
    s = slice(0, 100, n + 1)
    print('slice big step', n, list(range(10)[s]))
for n in range(0, 6):
    s = slice(-100, 100)
    print('slice big range', n, len(list(range(10)[s])))
for n in range(0, 6):
    s = slice(0, n)
    t = slice(n, 10)
    print('slice concat', n, list(range(10)[s]) + list(range(10)[t]))
for n in range(0, 6):
    print('slice str', n, list('abcdefghij'[slice(0, n)]))
for n in range(0, 6):
    print('slice bytes', n, list(b'abcdefghij'[slice(0, n)]))
for n in range(0, 6):
    print('slice tuple', n, list(tuple(range(10))[slice(0, n)]))
for n in range(0, 6):
    s = slice(0, n, 2)
    print('slice indices2', n, s.indices(7))
for n in range(0, 6):
    s = slice(n, None, -1)
    print('slice indices3', n, s.indices(10))
