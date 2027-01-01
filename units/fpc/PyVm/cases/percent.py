def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# percent basic types
print('pct s', '%s' % 'hello')
print('pct s int', '%s' % 42)
print('pct s float', '%s' % 3.14)
print('pct s list', '%s' % [1, 2])
print('pct s None', '%s' % None)
err('pct s tuple', lambda: '%s' % (1, 2))
print('pct d', '%d' % 42)
print('pct d neg', '%d' % -42)
print('pct d float', '%d' % 42.7)
print('pct d bool', '%d' % True)
print('pct i', '%i' % 42)
print('pct u', '%u' % 42)
print('pct f', '%f' % 3.14159)
print('pct f precision', '%.2f' % 3.14159)
print('pct e', '%e' % 12345.678)
print('pct E', '%E' % 12345.678)
print('pct g', '%g' % 12345.678)
print('pct G', '%G' % 12345.678)
print('pct x', '%x' % 255)
print('pct X', '%X' % 255)
print('pct o', '%o' % 8)
print('pct c', '%c' % 65)
print('pct c str', '%c' % 'A')
print('pct r', '%r' % 'hello')
print('pct a', '%a' % 'café')
print('pct pct', '%%' % ())
print('pct pct with arg', '%% %d' % 42)

# percent width and flags
print('pct width', '%10s' % 'hi')
print('pct width d', '%10d' % 42)
print('pct left', '%-10s' % 'hi')
print('pct left d', '%-10d' % 42)
print('pct zero', '%05d' % 42)
print('pct zero neg', '%05d' % -42)
print('pct plus', '%+d' % 42)
print('pct plus neg', '%+d' % -42)
print('pct space', '% d' % 42)
print('pct space neg', '% d' % -42)
print('pct hash x prefix', ('%#x' % 255).startswith('0x'))
print('pct hash o prefix', ('%#o' % 8).startswith('0o'))
print('pct hash f', '%#f' % 3.0)
print('pct width precision', '%10.2f' % 3.14159)
print('pct left precision', '%-10.2f' % 3.14159)
print('pct zero precision', '%010.2f' % 3.14159)
print('pct star width', '%*d' % (10, 42))
print('pct star precision', '%.*f' % (2, 3.14159))
print('pct star both', '%*.*f' % (10, 2, 3.14159))
print('pct star left', '%-*d' % (10, 42))

# percent with tuple
print('pct tuple2', '%s %s' % ('a', 'b'))
print('pct tuple3', '%d %d %d' % (1, 2, 3))
print('pct tuple mixed', '%s=%d' % ('x', 42))
print('pct tuple nested', '%s' % ((1, 2),))
print('pct single tuple', '%s' % ('a',))

# percent with dict
print('pct dict', '%(name)s' % {'name': 'Alice'})
print('pct dict multi', '%(a)s %(b)d' % {'a': 'x', 'b': 42})
print('pct dict width', '%(x)10s' % {'x': 'hi'})
print('pct dict precision', '%(x).2f' % {'x': 3.14159})
print('pct dict flags', '%(x)+d' % {'x': 42})

# percent errors
err('pct not enough', lambda: '%s %s' % 'a')
err('pct not enough tuple', lambda: '%s %s %s' % ('a', 'b'))
err('pct too many', lambda: '%s' % ('a', 'b'))
err('pct too many tuple', lambda: '%s' % ('a', 'b', 'c'))
err('pct bad type d', lambda: '%d' % 'abc')
err('pct bad type f', lambda: '%f' % 'abc')
err('pct bad type x', lambda: '%x' % 'abc')
err('pct bad type c', lambda: '%c' % 'abc')
err('pct bad format', lambda: '%' % 42)
err('pct key missing', lambda: '%(z)s' % {'x': 1})
err('pct dict with tuple', lambda: '%(x)s' % ('a', 'b'))
err('pct tuple with dict', lambda: '%s %s' % {'a': 1})
err('pct incomplete', lambda: '%' % 42)
err('pct incomplete2', lambda: '% ' % 42)
err('pct lone', lambda: 'abc%' % 42)
err('pct star not int', lambda: '%*d' % ('a', 42))
err('pct star missing', lambda: '%*d' % (42,))
err('pct mapping key', lambda: '%s' % {'a': 1})

# percent with special values
print('pct inf', '%f' % float('inf'))
print('pct -inf', '%f' % float('-inf'))
print('pct nan', '%f' % float('nan'))
print('pct inf e', '%e' % float('inf'))
print('pct nan g', '%g' % float('nan'))

# percent with bytes (3.5+)
print('pct bytes', b'%s' % b'hi')
print('pct bytes d', b'%d' % 42)
print('pct bytes r', b'%r' % b'hi')
err('pct bytes str', lambda: b'%s' % 'hi')
err('pct str bytes', lambda: '%s' % b'hi')

# percent with custom class
class Custom:
    def __str__(self):
        return 'CUSTOM'
    def __repr__(self):
        return 'CustomRepr'
c = Custom()
print('pct custom s', '%s' % c)
print('pct custom r', '%r' % c)

# percent edge cases
print('pct empty', '' % ())
print('pct no format', 'hello' % ())
err('pct no format args', lambda: 'hello' % 42)
print('pct 0 width', '%0d' % 42)
print('pct neg width', '%-5d' % 42)
print('pct big width', '%100d' % 42)
print('pct precision zero', '%.0f' % 3.14159)
print('pct precision str', '%.2s' % 'hello')
print('pct plus space', '%+ d' % 42)
print('pct zero plus', '%+05d' % 42)
print('pct zero left', '%-05d' % 42)

# percent with int subtypes
print('pct bool', '%d' % True)
print('pct bool s', '%s' % True)
print('pct bool r', '%r' % False)

# percent multiple same
print('pct same', '%s %s' % ('a', 'a'))
print('pct dict same', '%(x)s %(x)s' % {'x': 'a'})

# percent with newline
print('pct newline', 'a\n%s' % 'b')
print('pct tab', 'a\t%s' % 'b')

# percent float formatting details
print('pct f default', '%f' % 3.14159265358979)
print('pct f 0', '%.0f' % 3.14159)
print('pct f 10', '%.10f' % 3.14159)
print('pct e default', '%e' % 3.14159)
print('pct e 2', '%.2e' % 3.14159)
print('pct g default', '%g' % 3.14159)
print('pct g 3', '%.3g' % 3.14159)
print('pct g small', '%g' % 0.00001)
print('pct g big', '%g' % 1000000.0)

# percent int formatting details
print('pct d big', '%d' % 2**64)
print('pct x big', '%x' % 2**64)
print('pct o big', '%o' % 2**64)
print('pct d neg big', '%d' % -(2**64))

# percent mapping with non-string keys
err('pct map int key', lambda: '%(1)s' % {1: 'one'})
