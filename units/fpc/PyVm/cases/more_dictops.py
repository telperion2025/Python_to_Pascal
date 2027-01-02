# dict operations: setdefault, update edge cases, popitem, fromkeys
for n in range(0, 6):
    d = {}
    for i in range(n):
        d[i] = i * i
    print('build', n, sorted(d.items()))
for n in range(0, 6):
    d = {i: i for i in range(n)}
    print('keys', n, sorted(d.keys()))
    print('values', n, sorted(d.values()))
    print('items', n, sorted(d.items()))
for n in range(0, 6):
    d = {i: i for i in range(n)}
    print('get', n, [d.get(i, -1) for i in range(n + 2)])
for n in range(0, 6):
    d = {}
    for i in range(n):
        d.setdefault(i, []).append(i)
    print('setdefault', n, sorted(d.items()))
for n in range(0, 6):
    d = {i: i for i in range(n)}
    d2 = {i + 100: i for i in range(n)}
    d.update(d2)
    print('update', n, sorted(d.items()))
for n in range(0, 6):
    d = {i: i for i in range(n)}
    d2 = {i: i * 10 for i in range(n)}
    d.update(d2)
    print('update overlap', n, sorted(d.items()))
for n in range(1, 6):
    d = {i: i for i in range(n)}
    print('popitem', n, d.popitem(), sorted(d.items()))
for n in range(0, 6):
    d = dict.fromkeys(range(n), 0)
    print('fromkeys', n, sorted(d.items()))
for n in range(0, 6):
    d = dict.fromkeys(range(n))
    print('fromkeys none', n, sorted(d.items()))
for n in range(0, 6):
    d = {i: i for i in range(n)}
    print('del', n, end=' ')
    for i in range(n):
        del d[i]
    print(sorted(d.items()))
for n in range(0, 6):
    d = {i: i for i in range(n)}
    print('clear', n, end=' ')
    d.clear()
    print(sorted(d.items()), len(d))
for n in range(0, 6):
    d = {i: i for i in range(n)}
    c = d.copy()
    print('copy', n, c == d, c is d)
for n in range(0, 6):
    d = {i: i for i in range(n)}
    print('in', n, [i in d for i in range(n + 2)])
for n in range(0, 6):
    d = {i: i for i in range(n)}
    print('len bool', n, len(d), bool(d))
for n in range(0, 6):
    d = {i: i for i in range(n)}
    print('eq', n, d == {i: i for i in range(n)}, d != {i: i for i in range(n)})
for n in range(0, 6):
    d = {str(i): i for i in range(n)}
    print('strkeys', n, sorted(d.items()))
for n in range(0, 6):
    d = {(i, i): i for i in range(n)}
    print('tuplekeys', n, sorted(d.items()))
for n in range(0, 6):
    d = {i: str(i) for i in range(n)}
    print('strvals', n, sorted(d.items()))
for n in range(0, 6):
    d = {i: [i, i * 2] for i in range(n)}
    print('listvals', n, sorted(d.items()))
for n in range(0, 6):
    d = {i: {i: i} for i in range(n)}
    print('dictvals', n, sorted(d.items()))
for n in range(0, 6):
    d = {}
    for i in range(n):
        for j in range(n):
            d[(i, j)] = i + j
    print('nested keys', n, len(d))
for n in range(0, 6):
    d = {i: i for i in range(n)}
    print('iter keys', n, sorted(iter(d)))
    print('iter items', n, sorted(d.items()))
for n in range(0, 6):
    d = {i: i for i in range(n)}
    print('reversed', n, list(reversed(d)))
for n in range(0, 6):
    d = {i: i for i in range(n)}
    print('pop', n, end=' ')
    for i in range(n):
        d.pop(i, None)
    print(sorted(d.items()))
for n in range(0, 6):
    d = {i: i for i in range(n)}
    print('pop default', n, d.pop(99, -1), d.pop(0, -1) if n else -1)
for n in range(0, 6):
    d = {i: i for i in range(n)}
    print('setdefault exist', n, d.setdefault(0, 99) if n else 'empty')
for n in range(0, 6):
    d = {i: i for i in range(n)}
    print('setdefault new', n, d.setdefault(99, 99))
    print('  after', sorted(d.items()))
for n in range(0, 6):
    d1 = {i: i for i in range(n)}
    d2 = {i: i for i in range(n, n * 2)}
    d3 = {**d1, **d2}
    print('unpack', n, sorted(d3.items()))
for n in range(0, 6):
    d1 = {i: i for i in range(n)}
    d2 = {i: i * 10 for i in range(n)}
    d3 = {**d1, **d2}
    print('unpack overlap', n, sorted(d3.items()))
for n in range(0, 6):
    d = {i: i for i in range(n)}
    print('or', n, sorted((d | {99: 99}).items()))
for n in range(0, 6):
    d = {i: i for i in range(n)}
    d |= {99: 99}
    print('ior', n, sorted(d.items()))
for n in range(0, 6):
    d = {i: i for i in range(n)}
    print('keys view', n, sorted(d.keys()))
    print('items view', n, sorted(d.items()))
    print('values view', n, sorted(d.values()))
for n in range(0, 6):
    d = {i: i for i in range(n)}
    kv = d.keys()
    d[99] = 99
    print('view dynamic', n, 99 in kv, len(kv))
for n in range(0, 6):
    d = {i: i for i in range(n)}
    print('hash', n, end=' ')
    try:
        print(hash(d))
    except TypeError as e:
        print('TE', e)
for n in range(0, 6):
    d = {i: i for i in range(n)}
    print('repr', n, repr(d) if n < 3 else 'big')
for n in range(0, 6):
    d = {i: i for i in range(n)}
    print('str', n, str(d) if n < 3 else 'big')
for n in range(0, 6):
    print('dict comp', n, {i: i * 2 for i in range(n)})
    print('dict comp2', n, {str(i): i for i in range(n)})
for n in range(0, 6):
    print('dict from pairs', n, dict((i, i) for i in range(n)))
    print('dict from zip', n, dict(zip(range(n), range(n, n * 2))))
for n in range(0, 6):
    d = {i: i for i in range(n)}
    print('get default none', n, d.get(99))
for n in range(0, 6):
    d = {i: None for i in range(n)}
    print('none values', n, sorted(d.items()))
for n in range(0, 6):
    d = {i: i for i in range(n)}
    print('del missing', n, end=' ')
    try:
        del d[99]
        print('ok')
    except KeyError as e:
        print('KE', e)
