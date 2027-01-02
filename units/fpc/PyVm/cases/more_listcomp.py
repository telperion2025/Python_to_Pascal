# comprehension edge cases: nested, conditional, multiple for
for n in range(0, 6):
    print('listcomp', n, [i for i in range(n)])
    print('listcomp2', n, [i * 2 for i in range(n)])
    print('listcomp3', n, [i for i in range(n) if i % 2 == 0])
for n in range(0, 5):
    print('nested', n, [(i, j) for i in range(n) for j in range(n)])
    print('nested2', n, [i + j for i in range(n) for j in range(n) if i < j])
for n in range(0, 5):
    print('dictcomp', n, {i: i * i for i in range(n)})
    print('dictcomp2', n, {i: j for i in range(n) for j in range(n) if i != j})
for n in range(0, 5):
    print('setcomp', n, {i % 3 for i in range(n * 2)})
    print('setcomp2', n, {i for i in range(n) if i > 1})
for n in range(0, 5):
    g = (i for i in range(n))
    print('genexp', n, list(g))
for n in range(0, 5):
    print('genexp2', n, list((i * i for i in range(n) if i % 2)))
for n in range(0, 5):
    print('sum gen', n, sum(i for i in range(n)))
    print('sum gen2', n, sum(i * i for i in range(n)))
for n in range(0, 5):
    print('any all', n, any(i > 2 for i in range(n)), all(i < 5 for i in range(n)))
for n in range(0, 5):
    print('max min gen', n, max((i for i in range(n)), default=-1), min((i for i in range(n)), default=-1))
for n in range(0, 5):
    print('sorted gen', n, sorted((i for i in range(n)), reverse=True))
for n in range(0, 5):
    print('enumerate comp', n, [f'{i}:{v}' for i, v in enumerate(range(n))])
for n in range(0, 5):
    print('zip comp', n, [a + b for a, b in zip(range(n), range(n, n * 2))])
for n in range(0, 5):
    print('zip strict', n, end=' ')
    try:
        print(list(zip(range(n), range(n + 1), strict=True)))
    except ValueError as e:
        print('VE', e)
for n in range(0, 5):
    print('flat', n, [x for sub in [[1, 2], [3, 4]][:n] for x in sub])
for n in range(0, 5):
    print('matrix', n, [[i * j for j in range(3)] for i in range(n)])
for n in range(0, 5):
    print('transpose', n, [list(row) for row in zip(*[[1, 2], [3, 4], [5, 6]][:n])] if n else [])
for n in range(0, 5):
    print('filter lambda', n, list(filter(lambda x: x % 2, range(n))))
    print('map lambda', n, list(map(lambda x: x * 2, range(n))))
for n in range(0, 5):
    print('map multi', n, list(map(lambda a, b: a + b, range(n), range(n))))
for n in range(0, 5):
    print('reduce', n, end=' ')
    r = 0
    for i in range(n):
        r += i
    print(r)
for n in range(0, 5):
    print('chain comp', n, [i for i in range(n) if i > 0 if i < 3])
for n in range(0, 5):
    print('walrus', n, [y for i in range(n) if (y := i * 2) > 2])
for n in range(0, 5):
    print('comp scope', n, [i for i in range(n)], i if n else 'none')
for n in range(0, 5):
    x = 99
    print('comp leak', n, [x for x in range(n)], x)
for n in range(0, 5):
    print('nested func', n, [(lambda: i)() for i in range(n)])
for n in range(0, 5):
    funcs = [(lambda i=i: i) for i in range(n)]
    print('closure fix', n, [f() for f in funcs])
for n in range(0, 5):
    print('dict from comp', n, dict((i, i * 2) for i in range(n)))
for n in range(0, 5):
    print('set from comp', n, set(i % 2 for i in range(n)))
for n in range(0, 5):
    print('tuple from comp', n, tuple(i for i in range(n)))
for n in range(0, 5):
    print('str join comp', n, ''.join(str(i) for i in range(n)))
for n in range(0, 5):
    print('max key', n, max(range(n), key=lambda x: -x, default=-1))
for n in range(0, 5):
    print('min key', n, min(range(n), key=lambda x: -x, default=-1))
for n in range(0, 5):
    print('sorted key', n, sorted(range(n), key=lambda x: -x))
for n in range(0, 5):
    print('groupby', n, end=' ')
    result = []
    for k in range(n % 3):
        result.append((k, [i for i in range(n) if i % 3 == k]))
    print(result)
for n in range(0, 5):
    print('takewhile', n, end=' ')
    result = []
    for i in range(n):
        if i >= 3:
            break
        result.append(i)
    print(result)
for n in range(0, 5):
    print('dropwhile', n, end=' ')
    result = []
    dropping = True
    for i in range(n):
        if dropping and i < 2:
            continue
        dropping = False
        result.append(i)
    print(result)
for n in range(0, 5):
    print('islice', n, list(range(n))[1:3])
for n in range(0, 5):
    print('compress', n, [i for i, f in zip(range(n), [True, False, True, False, True]) if f])
