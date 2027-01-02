# set operations not covered: symmetric difference, subset/superset chains
for n in range(0, 8):
    a = set(range(n))
    b = set(range(n // 2, n + 3))
    print('union', n, sorted(a | b))
    print('inter', n, sorted(a & b))
    print('diff', n, sorted(a - b))
    print('rdiff', n, sorted(b - a))
    print('symdiff', n, sorted(a ^ b))
for n in range(0, 6):
    a = set(range(n))
    for m in range(0, 6):
        b = set(range(m))
        print('sub', n, m, a <= b, a < b, a >= b, a > b)
for n in range(0, 5):
    a = {i * 2 for i in range(n)}
    b = {i * 2 for i in range(n)}
    print('eq', n, a == b, a != b, a is b)
for n in range(0, 5):
    s = set(range(n))
    print('add', n, end=' ')
    s.add(99)
    print(sorted(s))
for n in range(1, 6):
    s = set(range(n))
    print('discard', n, end=' ')
    s.discard(0)
    s.discard(99)
    print(sorted(s))
for n in range(1, 6):
    s = set(range(n))
    v = s.pop()
    print('pop', n, v, sorted(s))
for n in range(0, 5):
    s = set(range(n))
    s.clear()
    print('clear', n, sorted(s), len(s))
for n in range(0, 5):
    a = set(range(n))
    b = a.copy()
    print('copy', n, a == b, a is b)
for n in range(0, 5):
    a = set(range(n))
    b = set(range(n, n * 2))
    a.update(b)
    print('update', n, sorted(a))
for n in range(0, 5):
    a = set(range(n * 2))
    b = set(range(n))
    a.intersection_update(b)
    print('iupdate', n, sorted(a))
for n in range(0, 5):
    a = set(range(n * 2))
    b = set(range(n))
    a.difference_update(b)
    print('dupdate', n, sorted(a))
for n in range(0, 5):
    a = set(range(n))
    b = set(range(n // 2, n + 2))
    a.symmetric_difference_update(b)
    print('supd', n, sorted(a))
for n in range(0, 6):
    s = frozenset(range(n))
    print('frozen', n, sorted(s), len(s), hash(s) == hash(frozenset(range(n))))
for n in range(0, 5):
    a = frozenset(range(n))
    b = frozenset(range(n, n * 2))
    print('frozop', n, sorted(a | b), sorted(a & b))
for n in range(0, 5):
    s = set(range(n))
    print('in', n, [x in s for x in range(n + 2)])
for n in range(0, 5):
    s = {i % 3 for i in range(n * 3)}
    print('mod', n, sorted(s))
for n in range(0, 5):
    a = {1, 2, 3}
    b = {2, 3, 4}
    print('chain', n, sorted(a | b | {5}), sorted(a & b & {2, 3}))
for n in range(0, 5):
    s = set()
    for i in range(n):
        s.add(i)
        s.add(i)
    print('dup', n, sorted(s), len(s))
for n in range(0, 5):
    s = {x for x in range(n) if x % 2 == 0}
    print('comp', n, sorted(s))
for n in range(0, 5):
    s = set(range(n))
    t = tuple(s)
    print('totuple', n, len(t), sorted(t))
for n in range(0, 5):
    s = set(range(n))
    print('len', n, len(s), bool(s))
for n in range(0, 5):
    a = set(range(n))
    b = set(range(n))
    a |= b
    print('ior', n, sorted(a))
for n in range(0, 5):
    a = set(range(n * 2))
    b = set(range(n))
    a &= b
    print('iand', n, sorted(a))
for n in range(0, 5):
    a = set(range(n * 2))
    b = set(range(n))
    a -= b
    print('isub', n, sorted(a))
for n in range(0, 5):
    a = set(range(n))
    b = set(range(n // 2, n + 2))
    a ^= b
    print('ixor', n, sorted(a))
for n in range(0, 5):
    s = {i: i * i for i in range(n)}
    print('dictkeys', n, sorted(set(s)))
for n in range(0, 5):
    print('strset', n, sorted(set('abc'[:n])))
for n in range(0, 5):
    print('listset', n, sorted(set([3, 1, 2, 1][:n + 1])))
