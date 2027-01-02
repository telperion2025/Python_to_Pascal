# tuple operations: packing, unpacking, named access, comparison
for n in range(0, 6):
    t = tuple(range(n))
    print('build', n, t)
    print('len', n, len(t))
    print('repr', n, repr(t))
for n in range(0, 6):
    t = tuple(range(n))
    print('index', n, [t[i] for i in range(n)])
    print('slice', n, t[:2], t[1:], t[::2], t[::-1])
for n in range(0, 6):
    t = tuple(range(n))
    print('count', n, t.count(0), t.count(99))
    print('index method', n, end=' ')
    try:
        print(t.index(0) if n else 'empty')
    except ValueError as e:
        print('VE', e)
for n in range(0, 6):
    t = tuple(range(n))
    print('in', n, [i in t for i in range(n + 2)])
for n in range(0, 6):
    a = tuple(range(n))
    b = tuple(range(n))
    print('eq', n, a == b, a != b, a is b)
for n in range(0, 6):
    a = tuple(range(n))
    b = tuple(range(n, n * 2))
    print('concat', n, a + b)
    print('mul', n, a * 2)
for n in range(0, 6):
    a = tuple(range(n))
    b = tuple(range(n))
    print('cmp', n, a < b, a <= b, a > b, a >= b)
for n in range(0, 6):
    a = tuple(range(n))
    b = tuple(range(n + 1))
    print('cmp len', n, a < b, a > b)
for n in range(0, 6):
    t = tuple(range(n))
    print('unpack', n, end=' ')
    if n == 0:
        print('empty')
    elif n == 1:
        a, = t
        print(a)
    elif n == 2:
        a, b = t
        print(a, b)
    else:
        a, *mid, z = t
        print(a, mid, z)
for n in range(0, 6):
    t = tuple(range(n))
    print('starred', n, end=' ')
    if n >= 1:
        first, *rest = t
        print(first, rest)
    else:
        print('empty')
for n in range(0, 6):
    print('nested unpack', n, end=' ')
    t = ((1, 2), (3, 4))[:n // 2]
    try:
        for a, b in t:
            print(a, b, end=' ')
        print()
    except Exception as e:
        print(type(e).__name__)
for n in range(0, 6):
    t = tuple(range(n))
    print('hash', n, hash(t) == hash(tuple(range(n))))
for n in range(0, 6):
    t = tuple(range(n))
    print('bool', n, bool(t))
for n in range(0, 6):
    t = (n, n * 2, n * 3)[:n % 3 + 1]
    print('mixed', n, t)
for n in range(0, 6):
    t = tuple(str(i) for i in range(n))
    print('str tuple', n, t)
for n in range(0, 6):
    t = tuple([i] for i in range(n))
    print('list tuple', n, t)
for n in range(0, 6):
    t = (i for i in range(n))
    print('gen to tuple', n, tuple(t))
for n in range(0, 6):
    print('tuple from list', n, tuple([i for i in range(n)]))
    print('list from tuple', n, list(tuple(range(n))))
for n in range(0, 6):
    t = tuple(range(n))
    print('iter', n, list(iter(t)))
    print('reversed', n, list(reversed(t)))
for n in range(0, 6):
    t = tuple(range(n))
    print('enumerate', n, list(enumerate(t)))
for n in range(0, 6):
    a = tuple(range(n))
    b = tuple(range(n, n * 2))
    print('zip', n, list(zip(a, b)))
for n in range(0, 6):
    t = tuple(range(n))
    print('min max', n, min(t, default=-1), max(t, default=-1))
for n in range(0, 6):
    t = tuple(range(n))
    print('sum', n, sum(t))
for n in range(0, 6):
    t = tuple(range(n))
    print('sorted', n, sorted(t, reverse=True))
for n in range(0, 6):
    t = (3, 1, 2, 1)[:n + 1]
    print('sorted mixed', n, sorted(t))
for n in range(0, 6):
    t = tuple(range(n))
    print('any all', n, any(t), all(t))
for n in range(0, 6):
    t = (i % 2 for i in range(n))
    print('any all gen', n, any(t), end=' ')
    t = (i % 2 for i in range(n))
    print(all(t))
for n in range(0, 6):
    t = tuple(range(n))
    print('contains sub', n, (0, 1) <= t if n >= 2 else 'short')
for n in range(0, 6):
    t = tuple(range(n))
    print('getitem neg', n, t[-1] if n else 'empty', t[-2] if n >= 2 else 'short')
for n in range(0, 6):
    t = tuple(range(n))
    print('slice step', n, t[::2], t[1::2], t[::-2])
for n in range(0, 6):
    t = tuple(range(n))
    print('slice neg', n, t[:-1], t[-2:], t[::-1])
for n in range(0, 6):
    t = (n, str(n), [n])[:n % 3 + 1]
    print('hetero', n, t)
for n in range(0, 6):
    t = tuple(range(n))
    print('mul add', n, t * 2 + t)
for n in range(0, 6):
    t = tuple(range(n))
    print('in nested', n, (0,) in [t] if n else 'empty')
for n in range(0, 6):
    print('tuple comp', n, tuple(i * i for i in range(n)))
for n in range(0, 6):
    t = tuple(range(n))
    print('unpack star', n, end=' ')
    if n >= 2:
        *init, last = t
        print(init, last)
    else:
        print('short')
for n in range(0, 6):
    t = tuple(range(n))
    print('slice assign', n, t[:1] + (99,) + t[2:])
for n in range(0, 6):
    t = tuple(range(n))
    print('repeat', n, (t * 3)[:n + 2])
for n in range(0, 6):
    t = tuple(range(n))
    print('cmp mixed', n, t < (99,) if n else 'empty')
for n in range(0, 6):
    t = tuple(range(n))
    print('eq prefix', n, t == t[:n])
for n in range(0, 6):
    t = (i for i in range(n))
    print('gen expr tuple', n, tuple(t))
for n in range(0, 6):
    print('empty tuple', n, (), len(()), bool(()))
    break
for n in range(0, 6):
    t = (n,)
    print('single', n, t, len(t), t[0])
for n in range(0, 6):
    t = tuple(range(n))
    print('str repr', n, str(t) if n < 4 else 'big')
for n in range(0, 6):
    t = tuple(range(n))
    print('format', n, '{}'.format(t) if n < 4 else 'big')
