def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# match statement basics (3.10+)
def match_simple(x):
    match x:
        case 1:
            return 'one'
        case 2:
            return 'two'
        case _:
            return 'other'
print('match 1', match_simple(1))
print('match 2', match_simple(2))
print('match 3', match_simple(3))

# match with literal patterns
def match_literal(x):
    match x:
        case 0:
            return 'zero'
        case 1 | 2 | 3:
            return 'small'
        case 'hello':
            return 'greeting'
        case True:
            return 'true'
        case None:
            return 'none'
        case _:
            return 'other'
print('match lit 0', match_literal(0))
print('match lit 2', match_literal(2))
print('match lit hello', match_literal('hello'))
print('match lit True', match_literal(True))
print('match lit None', match_literal(None))
print('match lit other', match_literal(99))

# match with capture patterns
def match_capture(x):
    match x:
        case [a, b]:
            return f'pair:{a},{b}'
        case [a, b, c]:
            return f'triple:{a},{b},{c}'
        case _:
            return 'other'
print('match cap pair', match_capture([1, 2]))
print('match cap triple', match_capture([1, 2, 3]))
print('match cap other', match_capture([1]))

# match with wildcard
def match_wildcard(x):
    match x:
        case [_, 2]:
            return 'second is 2'
        case [1, _]:
            return 'first is 1'
        case _:
            return 'other'
print('match wild 1', match_wildcard([5, 2]))
print('match wild 2', match_wildcard([1, 5]))
print('match wild 3', match_wildcard([5, 5]))

# match with rest pattern
def match_rest(x):
    match x:
        case [first, *rest]:
            return f'first:{first},rest:{rest}'
        case _:
            return 'empty'
print('match rest 1', match_rest([1, 2, 3]))
print('match rest 2', match_rest([1]))
print('match rest 3', match_rest([]))

# match with rest at end
def match_rest_end(x):
    match x:
        case [*start, last]:
            return f'start:{start},last:{last}'
        case _:
            return 'empty'
print('match rest end 1', match_rest_end([1, 2, 3]))
print('match rest end 2', match_rest_end([1]))

# match with dict patterns
def match_dict(x):
    match x:
        case {'a': 1, 'b': 2}:
            return 'exact'
        case {'a': a}:
            return f'a is {a}'
        case {'b': b}:
            return f'b is {b}'
        case _:
            return 'other'
print('match dict exact', match_dict({'a': 1, 'b': 2}))
print('match dict a', match_dict({'a': 5}))
print('match dict b', match_dict({'b': 10}))
print('match dict other', match_dict({'c': 3}))

# match with dict rest
def match_dict_rest(x):
    match x:
        case {'a': a, **rest}:
            return f'a:{a},rest:{sorted(rest.keys())}'
        case _:
            return 'no a'
print('match dict rest 1', match_dict_rest({'a': 1, 'b': 2, 'c': 3}))
print('match dict rest 2', match_dict_rest({'b': 2}))

# match with class patterns
class Point:
    def __init__(self, x, y):
        self.x = x
        self.y = y
class Point3D:
    __match_args__ = ('x', 'y', 'z')
    def __init__(self, x, y, z):
        self.x = x
        self.y = y
        self.z = z

def match_class(x):
    match x:
        case Point(x=0, y=0):
            return 'origin'
        case Point(x=x, y=y):
            return f'point:{x},{y}'
        case Point3D(x, y, z):
            return f'3d:{x},{y},{z}'
        case _:
            return 'other'
print('match class origin', match_class(Point(0, 0)))
print('match class point', match_class(Point(3, 4)))
print('match class 3d', match_class(Point3D(1, 2, 3)))
print('match class other', match_class('not a point'))

# match with positional class patterns
def match_positional(x):
    match x:
        case Point3D(0, 0, 0):
            return 'origin3d'
        case Point3D(x, y, z):
            return f'pos:{x},{y},{z}'
        case _:
            return 'other'
print('match pos origin', match_positional(Point3D(0, 0, 0)))
print('match pos other', match_positional(Point3D(1, 2, 3)))

# match with guard
def match_guard(x):
    match x:
        case n if n > 0:
            return 'positive'
        case n if n < 0:
            return 'negative'
        case 0:
            return 'zero'
print('match guard pos', match_guard(5))
print('match guard neg', match_guard(-3))
print('match guard zero', match_guard(0))

# match with or patterns
def match_or(x):
    match x:
        case 1 | 2 | 3:
            return 'small int'
        case 'a' | 'b' | 'c':
            return 'small str'
        case _:
            return 'other'
print('match or 2', match_or(2))
print('match or b', match_or('b'))
print('match or other', match_or(99))

# match with as pattern
def match_as(x):
    match x:
        case [1, 2] as pair:
            return f'pair:{pair}'
        case {'a': 1} as d:
            return f'dict:{d}'
        case _:
            return 'other'
print('match as pair', match_as([1, 2]))
print('match as dict', match_as({'a': 1}))
print('match as other', match_as([3, 4]))

# match with nested patterns
def match_nested(x):
    match x:
        case {'point': Point(x=0, y=0)}:
            return 'nested origin'
        case {'point': Point(x=x, y=y)}:
            return f'nested:{x},{y}'
        case [Point(x=1, y=2)]:
            return 'list point'
        case _:
            return 'other'
print('match nested origin', match_nested({'point': Point(0, 0)}))
print('match nested point', match_nested({'point': Point(5, 6)}))
print('match nested list', match_nested([Point(1, 2)]))
print('match nested other', match_nested({'other': 1}))

# match with sequence patterns
def match_sequence(x):
    match x:
        case []:
            return 'empty'
        case [x]:
            return f'single:{x}'
        case [x, y]:
            return f'pair:{x},{y}'
        case [x, y, *rest]:
            return f'multi:{x},{y},{rest}'
print('match seq empty', match_sequence([]))
print('match seq single', match_sequence([1]))
print('match seq pair', match_sequence([1, 2]))
print('match seq multi', match_sequence([1, 2, 3, 4]))

# match with string patterns
def match_string(x):
    match x:
        case '':
            return 'empty str'
        case 'a':
            return 'a'
        case str() as s if len(s) > 5:
            return f'long:{s}'
        case str() as s:
            return f'short:{s}'
print('match str empty', match_string(''))
print('match str a', match_string('a'))
print('match str long', match_string('hello world'))
print('match str short', match_string('hi'))

# match with mapping patterns
def match_mapping(x):
    match x:
        case {**rest} if len(rest) == 0:
            return 'empty dict'
        case {'key': value}:
            return f'key:{value}'
        case {**rest}:
            return f'rest:{sorted(rest.keys())}'
print('match map empty', match_mapping({}))
print('match map key', match_mapping({'key': 'value'}))
print('match map rest', match_mapping({'a': 1, 'b': 2}))

# match with builtin type patterns
def match_builtin(x):
    match x:
        case int():
            return 'int'
        case str():
            return 'str'
        case list():
            return 'list'
        case dict():
            return 'dict'
        case _:
            return 'other'
print('match builtin int', match_builtin(42))
print('match builtin str', match_builtin('hello'))
print('match builtin list', match_builtin([1, 2]))
print('match builtin dict', match_builtin({'a': 1}))
print('match builtin other', match_builtin(3.14))

# match with value patterns (dotted names)
class Color:
    RED = 'red'
    GREEN = 'green'
    BLUE = 'blue'

def match_value(x):
    match x:
        case Color.RED:
            return 'red'
        case Color.GREEN:
            return 'green'
        case _:
            return 'other'
print('match value red', match_value(Color.RED))
print('match value green', match_value(Color.GREEN))
print('match value other', match_value('blue'))

# match with no default (may not match)
def match_no_default(x):
    match x:
        case 1:
            return 'one'
        case 2:
            return 'two'
    return 'no match'
print('match no default 1', match_no_default(1))
print('match no default 3', match_no_default(3))

# match with multiple cases same body
def match_multi(x):
    match x:
        case 1 | 2 | 3 | 4 | 5:
            return 'low'
        case 6 | 7 | 8 | 9 | 10:
            return 'high'
        case _:
            return 'other'
print('match multi 3', match_multi(3))
print('match multi 8', match_multi(8))
print('match multi 99', match_multi(99))

# match final comprehensive
def final_match(x):
    match x:
        case {'type': 'point', 'x': x, 'y': y} if x > 0 and y > 0:
            return f'positive point:{x},{y}'
        case {'type': 'point', 'x': x, 'y': y}:
            return f'point:{x},{y}'
        case [1, 2, *rest] as lst:
            return f'list:{lst}'
        case Point3D(x, y, z) if x == y == z:
            return f'equal3d:{x}'
        case Point3D(x, y, z):
            return f'3d:{x},{y},{z}'
        case int() as n if n % 2 == 0:
            return f'even:{n}'
        case int() as n:
            return f'odd:{n}'
        case str() as s:
            return f'str:{s}'
        case _:
            return 'unknown'
print('final match pos point', final_match({'type': 'point', 'x': 3, 'y': 4}))
print('final match neg point', final_match({'type': 'point', 'x': -1, 'y': 2}))
print('final match list', final_match([1, 2, 3, 4]))
print('final match equal3d', final_match(Point3D(5, 5, 5)))
print('final match 3d', final_match(Point3D(1, 2, 3)))
print('final match even', final_match(10))
print('final match odd', final_match(7))
print('final match str', final_match('hello'))
print('final match unknown', final_match(3.14))
# more match tests
def match_deep(x):
    match x:
        case {'a': {'b': {'c': 1}}}:
            return 'deep exact'
        case {'a': {'b': b}}:
            return f'deep b:{b}'
        case {'a': a}:
            return f'deep a:{a}'
        case _:
            return 'no match'
print('match deep exact', match_deep({'a': {'b': {'c': 1}}}))
print('match deep b', match_deep({'a': {'b': 42}}))
print('match deep a', match_deep({'a': 99}))
print('match deep none', match_deep({'z': 1}))

def match_seq_deep(x):
    match x:
        case [[1, 2], [3, 4]]:
            return 'nested seq exact'
        case [[a, b], [c, d]]:
            return f'nested seq:{a},{b},{c},{d}'
        case [a, [b, c]]:
            return f'mixed:{a},{b},{c}'
        case _:
            return 'no match'
print('match seq deep exact', match_seq_deep([[1, 2], [3, 4]]))
print('match seq deep vars', match_seq_deep([[5, 6], [7, 8]]))
print('match seq deep mixed', match_seq_deep([1, [2, 3]]))

def match_class_nested(x):
    match x:
        case Point3D(x=1, y=2, z=3):
            return 'class exact'
        case Point3D(x=x, y=y, z=z) if x + y + z > 10:
            return f'class sum:{x+y+z}'
        case Point3D(x, y, z):
            return f'class:{x},{y},{z}'
        case _:
            return 'no match'
print('match class nested exact', match_class_nested(Point3D(1, 2, 3)))
print('match class nested sum', match_class_nested(Point3D(5, 5, 5)))
print('match class nested vars', match_class_nested(Point3D(1, 1, 1)))

def match_or_deep(x):
    match x:
        case [1, 2] | [3, 4]:
            return 'or seq'
        case {'a': 1} | {'b': 2}:
            return 'or dict'
        case 1 | 2 | 3:
            return 'or int'
        case _:
            return 'no match'
print('match or deep seq1', match_or_deep([1, 2]))
print('match or deep seq2', match_or_deep([3, 4]))
print('match or deep dict1', match_or_deep({'a': 1}))
print('match or deep dict2', match_or_deep({'b': 2}))
print('match or deep int', match_or_deep(2))

def match_guard_complex(x):
    match x:
        case [a, b] if a > b:
            return f'desc:{a},{b}'
        case [a, b] if a < b:
            return f'asc:{a},{b}'
        case [a, b]:
            return f'eq:{a},{b}'
        case _:
            return 'no match'
print('match guard desc', match_guard_complex([5, 3]))
print('match guard asc', match_guard_complex([3, 5]))
print('match guard eq', match_guard_complex([3, 3]))

def match_final(x):
    match x:
        case {'type': 'circle', 'radius': r} if r > 0:
            return f'circle area:{3.14159 * r * r:.2f}'
        case {'type': 'rect', 'w': w, 'h': h}:
            return f'rect area:{w * h}'
        case [x1, y1, x2, y2]:
            return f'line len:{((x2-x1)**2 + (y2-y1)**2) ** 0.5:.2f}'
        case Point3D(x, y, z) if x == 0 and y == 0 and z == 0:
            return 'origin'
        case str() as s if s.isdigit():
            return f'num str:{int(s)}'
        case str() as s:
            return f'text:{s}'
        case int() as n if n < 0:
            return f'neg:{n}'
        case int() as n:
            return f'pos:{n}'
        case _:
            return 'unknown'
print('match final circle', match_final({'type': 'circle', 'radius': 5}))
print('match final rect', match_final({'type': 'rect', 'w': 3, 'h': 4}))
print('match final line', match_final([0, 0, 3, 4]))
print('match final origin', match_final(Point3D(0, 0, 0)))
print('match final numstr', match_final('42'))
print('match final text', match_final('hello'))
print('match final neg', match_final(-5))
print('match final pos', match_final(10))
print('match final unknown', match_final(3.14))

# === More match tests ===
def match_nested_dict(x):
    match x:
        case {'a': {'b': {'c': [1, 2, 3]}}}:
            return 'deep exact'
        case {'a': {'b': {'c': [a, b, c]}}}:
            return f'deep vars:{a},{b},{c}'
        case {'a': {'b': b}}:
            return f'mid:{b}'
        case _:
            return 'no'
print('match nested deep exact', match_nested_dict({'a': {'b': {'c': [1, 2, 3]}}}))
print('match nested deep vars', match_nested_dict({'a': {'b': {'c': [4, 5, 6]}}}))
print('match nested mid', match_nested_dict({'a': {'b': 42}}))

def match_tuple_unpack(x):
    match x:
        case (1, 2, 3):
            return 'exact tuple'
        case (a, b, *rest):
            return f'tuple:{a},{b},{rest}'
        case _:
            return 'no'
print('match tuple exact', match_tuple_unpack((1, 2, 3)))
print('match tuple vars', match_tuple_unpack((4, 5, 6, 7)))

def match_string_prefix(x):
    match x:
        case 'hello':
            return 'exact hello'
        case s if s.startswith('he'):
            return f'prefix:{s}'
        case str() as s:
            return f'str:{s}'
        case _:
            return 'no'
print('match str exact', match_string_prefix('hello'))
print('match str prefix', match_string_prefix('help'))
print('match str other', match_string_prefix('world'))

def match_bool(x):
    match x:
        case True:
            return 'true'
        case False:
            return 'false'
        case _:
            return 'other'
print('match bool true', match_bool(True))
print('match bool false', match_bool(False))
print('match bool other', match_bool(1))

def match_none(x):
    match x:
        case None:
            return 'none'
        case 0:
            return 'zero'
        case _:
            return 'other'
print('match none', match_none(None))
print('match none zero', match_none(0))
print('match none other', match_none(''))

print('matchstmt final2 done')
