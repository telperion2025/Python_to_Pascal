def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        s = label + ' OK ' + repr(r)
    except Exception as e:
        s = label + ' ' + type(e).__name__ + ' ' + str(e)
    print(s)
    return s


import string

# === Template.substitute and safe_substitute ===
CASES = [
    ('$who likes $what', {'who': 'tim', 'what': 'kung pao'}),
    ('$who likes $what', {'who': 'tim'}),
    ('$$ $x $', {'x': '1'}),
    ('${x} ${y}', {'x': '1', 'y': '2'}),
    ('$x$y', {'x': '1', 'y': '2'}),
    ('$x _$y', {'x': '1', 'y': '2'}),
    ('no placeholders', {}),
    ('', {}),
    ('$1', {'1': 'a'}),
    ('$_x', {'_x': 'a'}),
    ('$x9', {'x9': 'a'}),
    ('${x}y', {'x': '1'}),
    ('a$b$c', {'b': 'B', 'c': 'C'}),
]
for t, mapping in CASES:
    print('== case', repr(t), repr(mapping))
    T = string.Template(t)
    print('sub', err('s', T.substitute, mapping))
    print('safe', err('f', T.safe_substitute, mapping))
    print('subkw', err('k', T.substitute, **mapping))
    print('safekw', err('kk', T.safe_substitute, **mapping))
    print('templ', repr(T.template))
    print('ids', repr(T.get_identifiers()))

# === errors ===
print('== errors')
for bad in ['$', '$ ', '${', '${x', '$1a', '$-', '${,}']:
    T = string.Template(bad)
    err('bad', T.substitute, {})
    err('badsafe', T.safe_substitute, {})
T = string.Template('$x $y')
err('missing', T.substitute, {'x': 1})
err('missingkw', T.substitute, x=1)
err('extra', T.substitute, {'x': 1, 'y': 2, 'z': 3})
err('extrakey', T.substitute, x=1, y=2, z=3)
err('notmapping', T.substitute, 1)
err('both', T.substitute, {'x': 1}, x=2)

# === subclass with a different delimiter ===
print('== subclass')


class MyTemp(string.Template):
    delimiter = '%'


M = MyTemp('%x and %%y')
print('my.sub', repr(M.substitute({'x': '1', 'y': '2'})))
print('my.safe', repr(M.safe_substitute({'x': '1'})))
print('my.idpattern', repr(MyTemp.idpattern)[:40])


class BraceTemp(string.Template):
    delimiter = ''
    pattern = r'\{(?P<braced>\w+)\}|\$(?P<named>\w+)'


B = BraceTemp('{x} $y')
print('brace.sub', repr(B.substitute({'x': '1', 'y': '2'})))

# === Template with bytes is not allowed at substitute time ===
try:
    tb = string.Template(b'$x')
    print('bytes made', type(tb).__name__)
    print('bytes sub', repr(tb.substitute({'x': 1})))
except Exception as e:
    print('bytes', type(e).__name__, str(e))
print('done')
