# range/star/comparison/float/bytes/class/gen/iter edge cases
for n in range(0, 10):
    for m in range(0, 5):
        r = range(n, n + m * 3, m + 1)
        print('range', n, m, list(r), len(r))
        print('range rev', n, m, list(reversed(r)))
        print('range contains', n, m, n in r, n + 1 in r, 99 in r)
        print('range index', n, m, end=' ')
        try:
            print(r.index(n) if len(r) else 'empty')
        except ValueError:
            print('VE')
        print('range count', n, m, r.count(n), r.count(99))
        print('range eq', n, m, r == range(n, n + m * 3, m + 1))
        print('range slice', n, m, list(r[:2]), list(r[1:]))
        print('range iter', n, m, list(iter(r)))
        print('range repr', n, m, repr(r) if len(r) < 5 else 'big')
        print('range bool', n, m, bool(r))
        print('range hash', n, m, hash(r) == hash(range(n, n + m * 3, m + 1)))
        print('range getitem', n, m, r[0] if len(r) else 'empty', r[-1] if len(r) else 'empty')
        print('range neg', n, m, list(range(n, -1, -1)))
        print('range step0', n, m, end=' ')
        try:
            print(list(range(n, m, 0)))
        except ValueError as e:
            print('VE', e)
        print('star', n, m, end=' ')
        def f(*args):
            return args
        print(f(*range(n)))
        print('star2', n, m, end=' ')
        def g(a, *rest):
            return (a, rest)
        print(g(*range(n + 1)) if n + 1 > 0 else 'empty')
        print('star3', n, m, [0, *range(n), 99])
        print('star4', n, m, (*range(n), *range(n)))
        print('chain', n, m, 0 < n < 10, n < m < n + 5, n == n == n)
        print('chain2', n, m, 1 < 2 < 3, 3 < 2 < 1, n < n + 1 < n + 2)
        print('short', n, m, end=' ')
        called = []
        def sf(x):
            called.append(x)
            return x
        r = sf(0) and sf(1) or sf(2)
        print(r, called)
        print('float', n, m, float(n) / (m + 1), float(n) * 1.5, float(n) ** 2)
        print('float2', n, m, n / (m + 1), n // (m + 1), n % (m + 1))
        print('float3', n, m, round(n * 1.234, m), int(n * 1.9), n ** (m + 1))
        print('bytes', n, m, bytes(range(n)), bytes([n, m]), bytes(n))
        print('bytes2', n, m, b'abc'[:n], b'abc'[n:], b'abc' * m)
        print('bytes3', n, m, b'abc'.find(b'b'), b'abc'.count(b'a'), b'abc'.replace(b'a', b'X'))
        print('bytes4', n, m, b'a,b,c'.split(b','), b'-'.join([b'a', b'b']))
        print('bytes5', n, m, bytes(range(n)).hex(), bytes.fromhex('61') if n else b'')
        print('bytearr', n, m, bytearray(range(n)), bytearray(b'abc')[:n])
        print('class', n, m, end=' ')
        class C:
            def __init__(self, x):
                self.x = x
            def meth(self):
                return self.x * 2
        c = C(n)
        print(c.x, c.meth())
        print('class2', n, m, C.__name__, type(c).__name__, isinstance(c, C))
        print('class3', n, m, hasattr(c, 'x'), hasattr(c, 'y'), getattr(c, 'x', -1))
        print('gen', n, m, end=' ')
        def gen():
            for i in range(n):
                yield i
        print(list(gen()))
        print('gen2', n, m, end=' ')
        g = (i * 2 for i in range(n))
        print(list(g))
        print('gen3', n, m, end=' ')
        def gen3():
            yield n
            yield m
        print(list(gen3()))
        print('iter', n, m, list(iter(range(n))))
        print('iter2', n, m, list(iter([n, m])))
        print('iter3', n, m, next(iter(range(n)), 'default'))
        print('iter4', n, m, list(zip(range(n), range(m))))
        print('iter5', n, m, list(enumerate(range(n))))
        print('iter6', n, m, list(map(str, range(n))))
        print('iter7', n, m, list(filter(lambda x: x % 2, range(n))))
        print('iter8', n, m, list(reversed(range(n))))
        print('iter9', n, m, sorted(range(n), reverse=True))
        print('iter10', n, m, sum(range(n)), min(range(n), default=-1), max(range(n), default=-1))
