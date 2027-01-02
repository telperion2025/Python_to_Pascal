def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# arithmetic operators
print('add', 3 + 5)
print('sub', 10 - 3)
print('mul', 4 * 5)
print('truediv', 10 / 3)
print('floordiv', 10 // 3)
print('mod', 10 % 3)
print('pow', 2 ** 8)
print('neg', -5)
print('pos', +5)
print('abs', abs(-5))

# int arithmetic
print('int add', 7 + 3)
print('int sub', 7 - 10)
print('int mul', 6 * 7)
print('int floordiv', 17 // 5)
print('int floordiv neg', -17 // 5)
print('int mod', 17 % 5)
print('int mod neg', -17 % 5)
print('int pow', 2 ** 10)
print('int divmod', divmod(17, 5))

# float arithmetic
print('float add', 1.5 + 2.5)
print('float sub', 5.5 - 2.0)
print('float mul', 2.5 * 4.0)
print('float div', 7.0 / 2.0)
print('float floordiv', 7.5 // 2.0)
print('float mod', 7.5 % 2.0)
print('float pow', 2.0 ** 0.5)

# complex arithmetic
print('complex add', complex(1, 2) + complex(3, 4))
print('complex sub', complex(5, 6) - complex(1, 2))
print('complex mul', complex(1, 2) * complex(3, 4))
print('complex div', complex(1, 2) / complex(3, 4))
print('complex pow', complex(1, 1) ** 2)
print('complex neg', -complex(3, 4))
print('complex abs', abs(complex(3, 4)))

# string operators
print('str add', 'hello' + ' ' + 'world')
print('str mul', 'ab' * 3)
print('str mul zero', 'ab' * 0)
print('str mul neg', 'ab' * -1)
print('str in', 'ell' in 'hello')
print('str not in', 'xyz' not in 'hello')

# list operators
print('list add', [1, 2] + [3, 4])
print('list mul', [1, 2] * 3)
print('list in', 2 in [1, 2, 3])
print('list not in', 5 not in [1, 2, 3])

# tuple operators
print('tuple add', (1, 2) + (3, 4))
print('tuple mul', (1, 2) * 3)
print('tuple in', 2 in (1, 2, 3))

# set operators
print('set union', sorted({1, 2} | {2, 3}))
print('set intersection', sorted({1, 2} & {2, 3}))
print('set difference', sorted({1, 2} - {2, 3}))
print('set symdiff', sorted({1, 2} ^ {2, 3}))
print('set subset', {1, 2} <= {1, 2, 3})
print('set superset', {1, 2, 3} >= {1, 2})
print('set in', 2 in {1, 2, 3})

# dict operators
print('dict in', 'a' in {'a': 1})
print('dict not in', 'b' not in {'a': 1})
print('dict or', {'a': 1} | {'b': 2})
d = {'a': 1}
d |= {'b': 2}
print('dict ior', d)

# comparison operators
print('eq', 5 == 5)
print('ne', 5 != 6)
print('lt', 5 < 6)
print('le', 5 <= 5)
print('gt', 6 > 5)
print('ge', 6 >= 6)
print('chain', 1 < 2 < 3)
print('chain2', 1 < 2 > 1)

# identity operators
print('is', [1] is [1])
a = [1]
b = a
print('is same', a is b)
print('is not', a is not b if isinstance(a, list) else 'skip')
print('is none', None is None)
x_val = 1
print('is not none', x_val is not None)

# membership operators
print('in list', 3 in [1, 2, 3])
print('not in list', 5 not in [1, 2, 3])
print('in str', 'a' in 'abc')
print('in dict', 'x' in {'x': 1})
print('in set', 1 in {1, 2})
print('in tuple', 2 in (1, 2, 3))
print('in range', 3 in range(5))

# bitwise operators
print('and', 12 & 10)
print('or', 12 | 10)
print('xor', 12 ^ 10)
print('not', ~12)
print('lshift', 1 << 4)
print('rshift', 16 >> 2)
print('and neg', -1 & 0xFF)

# boolean operators
print('and bool', True and False)
print('or bool', True or False)
print('not bool', not True)
print('and short circuit', 0 and 1/0)
print('or short circuit', 1 or 1/0)
print('and value', 3 and 5)
print('or value', 0 or 5)
print('not value', not 0)
print('not value2', not 1)

# operator precedence
print('prec 1', 2 + 3 * 4)
print('prec 2', (2 + 3) * 4)
print('prec 3', 2 ** 3 ** 2)
print('prec 4', (2 ** 3) ** 2)
print('prec 5', -2 ** 2)
print('prec 6', (-2) ** 2)
print('prec 7', 2 * 3 % 4)
print('prec 8', 2 + 3 << 1)
print('prec 9', 1 | 2 & 3)
print('prec 10', not 1 == 1)

# augmented assignment
x = 10
x += 5
print('iadd', x)
x -= 3
print('isub', x)
x *= 2
print('imul', x)
x /= 4
print('idiv', x)
x //= 2
print('ifloordiv', x)
x %= 3
print('imod', x)
x **= 2
print('ipow', x)
x = 12
x &= 10
print('iand', x)
x |= 5
print('ior', x)
x ^= 3
print('ixor', x)
x <<= 2
print('ilshift', x)
x >>= 1
print('irshift', x)

# string formatting operator
print('percent s', '%s' % 'hello')
print('percent d', '%d' % 42)
print('percent f', '%.2f' % 3.14159)
print('percent tuple', '%s %d' % ('x', 42))
print('percent dict', '%(name)s' % {'name': 'Alice'})

# comparison with different types
print('int float eq', 5 == 5.0)
print('int float lt', 5 < 5.5)
print('bool int eq', True == 1)
print('bool int lt', False < True)
print('str str lt', 'a' < 'b')
print('list list lt', [1] < [2])
print('tuple tuple lt', (1,) < (2,))

# chained comparisons
print('chain 3', 1 < 2 < 3)
print('chain eq', 1 == 1 == 1)
print('chain mixed', 1 < 2 == 2)
print('chain false', 3 < 2 < 1)

# is vs ==
a_list = [1, 2, 3]
b_list = [1, 2, 3]
print('eq vs is', a_list == b_list, a_list is b_list)
a_str = 'hello'
b_str = 'hello'
print('str eq vs is', a_str == b_str, a_str is b_str)
a_int = 256
b_int = 256
print('int eq vs is', a_int == b_int, a_int is b_int)

# in-place vs regular
l1 = [1, 2]
l2 = l1
l1 += [3]
print('iadd list', l1 is l2, l1)
l3 = [1, 2]
l4 = l3
l3 = l3 + [3]
print('add list', l3 is l4, l3)

# operator on custom class
class Vector:
    def __init__(self, x, y):
        self.x = x
        self.y = y
    def __add__(self, other):
        return Vector(self.x + other.x, self.y + other.y)
    def __sub__(self, other):
        return Vector(self.x - other.x, self.y - other.y)
    def __mul__(self, scalar):
        return Vector(self.x * scalar, self.y * scalar)
    def __rmul__(self, scalar):
        return self * scalar
    def __eq__(self, other):
        return self.x == other.x and self.y == other.y
    def __repr__(self):
        return f'V({self.x},{self.y})'
v1 = Vector(1, 2)
v2 = Vector(3, 4)
print('vec add', v1 + v2)
print('vec sub', v2 - v1)
print('vec mul', v1 * 3)
print('vec rmul', 3 * v1)
print('vec eq', v1 == Vector(1, 2))

# reflected operators
class Reflected:
    def __init__(self, value):
        self.value = value
    def __radd__(self, other):
        return f'RADD:{other}+{self.value}'
    def __rsub__(self, other):
        return f'RSUB:{other}-{self.value}'
    def __rmul__(self, other):
        return f'RMUL:{other}*{self.value}'
    def __repr__(self):
        return f'R({self.value})'
r = Reflected(5)
print('radd', 10 + r)
print('rsub', 10 - r)
print('rmul', 10 * r)

# operator errors
err('add str int', lambda: 'a' + 1)
err('sub str', lambda: 'a' - 'b')
err('mul list str', lambda: [1] * 'a')
err('div zero', lambda: 1 / 0)
err('mod zero', lambda: 1 % 0)
err('pow complex', lambda: 2 ** complex(1, 1))
err('lt mixed', lambda: 1 < 'a')
err('in int', lambda: 1 in 5)

# unary operators
print('neg int', -42)
print('pos int', +42)
print('abs int', abs(-42))
print('invert int', ~42)
print('neg float', -3.14)
print('neg complex', -complex(3, 4))
print('not bool', not True)
print('not int', not 0)
print('not empty', not [])

# divmod
print('divmod pos', divmod(17, 5))
print('divmod neg', divmod(-17, 5))
print('divmod float', divmod(7.5, 2.0))
err('divmod zero', divmod, 1, 0)

# pow with mod
print('pow mod', pow(2, 10, 100))
print('pow mod neg exp', pow(2, -1, 5))
err('pow mod zero', pow, 2, 3, 0)

# round
print('round', round(3.7))
print('round 2', round(3.14159, 2))
print('round neg', round(-3.7))
print('round half even', round(0.5))
print('round half even2', round(1.5))
print('round half even3', round(2.5))

# final operator tests
print('final add', 2 + 3)
print('final mul', 4 * 5)
print('final pow', 2 ** 10)
print('final mod', 17 % 5)
print('final and', 12 & 10)
print('final or', 12 | 10)
print('final xor', 12 ^ 10)
print('final lshift', 1 << 5)
print('final rshift', 32 >> 3)
print('final eq', 5 == 5)
print('final lt', 3 < 5)
print('final in', 2 in [1, 2, 3])
print('final is', None is None)