# integer operations: divmod, pow, bit ops on negatives, shifts
for a in range(-5, 6):
    for b in range(1, 5):
        print('divmod', a, b, divmod(a, b))
for a in range(-5, 6):
    for b in range(-4, 0):
        print('divmod neg', a, b, divmod(a, b))
for a in range(0, 6):
    for b in range(0, 5):
        print('pow', a, b, pow(a, b))
for a in range(0, 5):
    for b in range(1, 4):
        for m in range(1, 6):
            print('powmod', a, b, m, pow(a, b, m))
for a in range(-8, 9):
    print('abs', a, abs(a))
for a in range(-8, 9):
    print('neg', a, -a, +a)
for a in range(0, 16):
    print('bitlen', a, a.bit_length())
for a in range(0, 16):
    print('bitcount', a, a.bit_count())
for a in range(-4, 5):
    for b in range(0, 4):
        print('shl', a, b, a << b)
        print('shr', a, b, a >> b)
for a in range(-4, 5):
    for b in range(-4, 5):
        print('and', a, b, a & b)
        print('or', a, b, a | b)
        print('xor', a, b, a ^ b)
for a in range(-4, 5):
    print('invert', a, ~a)
for a in range(0, 8):
    for b in range(0, 8):
        print('cmp', a, b, a < b, a <= b, a == b, a != b, a > b, a >= b)
for a in range(-3, 4):
    for b in range(-3, 4):
        if b != 0:
            print('floordiv', a, b, a // b)
            print('mod', a, b, a % b)
for a in range(0, 6):
    print('hex', a, hex(a))
    print('oct', a, oct(a))
    print('bin', a, bin(a))
for a in range(-4, 0):
    print('hexneg', a, hex(a))
    print('octneg', a, oct(a))
    print('binneg', a, bin(a))
for a in range(0, 256, 17):
    print('byte', a, a.to_bytes(1, 'big'), a.to_bytes(2, 'big'))
for a in range(0, 65536, 4097):
    print('tobytes', a, a.to_bytes(2, 'big'), a.to_bytes(2, 'little'))
for n in range(1, 5):
    for order in ['big', 'little']:
        b = bytes(range(n))
        print('frombytes', n, order, int.from_bytes(b, order))
for n in range(1, 5):
    for order in ['big', 'little']:
        b = bytes(range(256 - n, 256))
        print('frombytes2', n, order, int.from_bytes(b, order, signed=True))
for a in range(0, 5):
    for b in range(0, 5):
        print('gcd', a, b, 'skip')
for a in range(0, 10):
    print('bool', a, bool(a))
for a in range(-5, 0):
    print('boolneg', a, bool(a))
for a in range(0, 5):
    print('int bool', a, int(bool(a)), int(not bool(a)))
for a in range(0, 5):
    for b in range(0, 5):
        print('add', a, b, a + b)
        print('sub', a, b, a - b)
        print('mul', a, b, a * b)
for a in range(0, 5):
    print('sq', a, a * a, a ** 2, a ** 3)
for a in range(1, 6):
    print('fact', a, end=' ')
    r = 1
    for i in range(1, a + 1):
        r *= i
    print(r)
for a in range(0, 8):
    print('fib', a, end=' ')
    x, y = 0, 1
    for _ in range(a):
        x, y = y, x + y
    print(x)
for a in range(-3, 4):
    print('sign', a, (a > 0) - (a < 0))
for a in range(0, 10):
    print('digits', a, len(str(a)), str(a))
for a in range(0, 5):
    for b in range(0, 5):
        print('minmax', a, b, min(a, b), max(a, b))
for a in range(0, 5):
    print('clamp', a, min(max(a, 1), 3))
for a in range(0, 20, 3):
    print('range int', a, list(range(a)))
for a in range(0, 10):
    print('sum', a, sum(range(a)))
for a in range(0, 10):
    print('sum sq', a, sum(i * i for i in range(a)))
for a in range(0, 5):
    print('prod', a, end=' ')
    r = 1
    for i in range(1, a + 1):
        r *= i
    print(r)
for a in range(0, 8):
    print('bits', a, bin(a), a.bit_length(), a.bit_count())
for a in range(0, 5):
    for b in range(0, 5):
        print('divmod pos', a, b, divmod(a, b) if b else 'skip')
for a in range(0, 5):
    print('round', a, round(a * 1.5), round(a * 2.5), round(a * 3.5))
for a in range(0, 5):
    print('round nd', a, round(a * 1.234, 1), round(a * 1.234, 2))
for a in range(0, 5):
    print('trunc', a, int(a * 1.9), int(-a * 1.9))
for a in range(0, 5):
    print('floor ceil', a, a // 2, -(-a // 2))
for a in range(0, 5):
    for b in range(1, 4):
        print('pow neg', a, -b, pow(a, -b) if a else 'skip')
for a in range(0, 5):
    print('hash int', a, hash(a) == a)
for a in range(-3, 0):
    print('hash neg', a, hash(a) == a)
for a in range(0, 5):
    print('int str', a, int(str(a)), int(str(a), 10))
for base in range(2, 17):
    print('base', base, int('ff', base) if base > 15 else int('10', base))
for a in range(0, 5):
    print('complex', a, complex(a), complex(a, 1), complex(a, -1))
for a in range(0, 5):
    print('float from int', a, float(a))
for a in range(0, 5):
    print('div true', a, a / 2, a / 3)
for a in range(0, 5):
    for b in range(1, 4):
        print('truediv', a, b, a / b)
