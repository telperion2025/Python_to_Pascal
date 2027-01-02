# boolean operations: and/or short-circuit, not, truthiness
vals = [0, 1, '', 'a', [], [1], {}, {1: 1}, (), (1,), set(), {1}, None, True, False]
for i, a in enumerate(vals):
    for j, b in enumerate(vals):
        print('and', i, j, bool(a and b), repr(a and b)[:20])
        print('or', i, j, bool(a or b), repr(a or b)[:20])
for i, a in enumerate(vals):
    print('not', i, bool(not a), repr(not a))
for n in range(0, 6):
    print('chain and', n, all([True] * n), all([False] * n))
    print('chain or', n, any([True] * n), any([False] * n))
for n in range(0, 6):
    r = True
    for i in range(n):
        r = r and (i % 2 == 0)
    print('and loop', n, r)
    r = False
    for i in range(n):
        r = r or (i % 2 == 0)
    print('or loop', n, r)
for n in range(0, 6):
    print('short and', n, end=' ')
    called = []
    def f(x):
        called.append(x)
        return x
    r = f(0) and f(1) and f(2)
    print(r, called)
for n in range(0, 6):
    print('short or', n, end=' ')
    called = []
    def f(x):
        called.append(x)
        return x
    r = f(0) or f(1) or f(2)
    print(r, called)
for a in [0, 1, 2]:
    for b in [0, 1, 2]:
        for c in [0, 1, 2]:
            print('and3', a, b, c, a and b and c)
            print('or3', a, b, c, a or b or c)
for n in range(0, 6):
    print('bool int', n, bool(n), bool(-n), bool(n * 0))
for n in range(0, 6):
    print('bool float', n, bool(float(n)), bool(float(-n)), bool(float(n) * 0.0))
for n in range(0, 6):
    print('bool str', n, bool('a' * n), bool('' * n))
for n in range(0, 6):
    print('bool list', n, bool([0] * n), bool([] * n))
for n in range(0, 6):
    print('bool dict', n, bool({i: i for i in range(n)}))
for n in range(0, 6):
    print('bool set', n, bool(set(range(n))))
for n in range(0, 6):
    print('bool tuple', n, bool(tuple(range(n))))
for n in range(0, 6):
    print('bool range', n, bool(range(n)))
for n in range(0, 6):
    print('if else', n, 'yes' if n else 'no', 'yes' if n % 2 else 'no')
for n in range(0, 6):
    x = n if n > 2 else -n
    print('ternary', n, x)
for n in range(0, 6):
    print('bool arith', n, bool(n + 1), bool(n - n), bool(n * 2))
for n in range(0, 6):
    print('cmp bool', n, bool(n < 3), bool(n > 3), bool(n == 3))
for n in range(0, 6):
    print('in bool', n, bool(n in range(5)), bool(n not in range(5)))
for n in range(0, 6):
    print('is bool', n, bool(n is n), bool(n is not n))
for n in range(0, 6):
    a = list(range(n))
    b = a
    c = list(range(n))
    print('identity', n, a is b, a is c, a == c)
for n in range(0, 6):
    print('none bool', n, bool(None), None or n, None and n)
for n in range(0, 6):
    print('bool sum', n, bool(sum(range(n))))
for n in range(0, 6):
    print('bool len', n, bool(len(range(n))))
for n in range(0, 6):
    print('bool min max', n, bool(min(range(n), default=0)), bool(max(range(n), default=0)))
for n in range(0, 6):
    print('bool any all', n, bool(any(range(n))), bool(all(range(n))))
for n in range(0, 6):
    print('bool sorted', n, bool(sorted(range(n), reverse=True)))
for n in range(0, 6):
    print('bool reversed', n, bool(list(reversed(range(n)))))
for n in range(0, 6):
    print('bool enumerate', n, bool(list(enumerate(range(n)))))
for n in range(0, 6):
    print('bool zip', n, bool(list(zip(range(n), range(n)))))
for n in range(0, 6):
    print('bool map', n, bool(list(map(str, range(n)))))
for n in range(0, 6):
    print('bool filter', n, bool(list(filter(None, range(n)))))
for n in range(0, 6):
    print('double not', n, bool(not not n), not not n)
for n in range(0, 6):
    print('bool xor', n, bool(n) != bool(n % 2))
for n in range(0, 6):
    print('nand', n, not (n and n + 1))
    print('nor', n, not (n or n + 1))
for n in range(0, 6):
    print('implies', n, (not n) or (n + 1))
for n in range(0, 6):
    print('bool eq', n, (n > 0) == (n >= 1))
for n in range(0, 6):
    print('bool ne', n, (n > 0) != (n >= 1))
for n in range(0, 6):
    print('assert bool', n, end=' ')
    try:
        assert n, 'fail'
        print('ok')
    except AssertionError as e:
        print('AE', e)
