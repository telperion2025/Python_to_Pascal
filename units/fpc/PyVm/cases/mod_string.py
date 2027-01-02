def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        s = label + ' OK ' + repr(r)
    except Exception as e:
        s = label + ' ' + type(e).__name__ + ' ' + str(e)
    print(s)
    return s


import string

# === the constants ===
print('digits', repr(string.digits))
print('octdigits', repr(string.octdigits))
print('hexdigits', repr(string.hexdigits))
print('ascii-letters', repr(string.ascii_letters))
print('ascii-lowercase', repr(string.ascii_lowercase))
print('ascii-uppercase', repr(string.ascii_uppercase))
print('punctuation', repr(string.punctuation))
print('whitespace', repr(string.whitespace))
print('printable', repr(string.printable))
err('letters-gone', lambda: string.letters)
err('lowercase-gone', lambda: string.lowercase)

# === capwords ===
print('capwords', repr(string.capwords('a bc  d')))
print('capwords-sep', repr(string.capwords('a,b,c', ',')))
print('capwords-empty', repr(string.capwords('')))
print('capwords-one', repr(string.capwords('x')))
print('capwords-tabs', repr(string.capwords('a\tb\nc')))
err('capwords0', string.capwords)
err('capwords2', string.capwords, 'a', ' ', 'x')

# === Template ===
t = string.Template('$a and ${b} and $$')
print('tmpl', repr(t.template))
print('substitute', repr(t.substitute(a='1', b='2')))
print('substitute-map', repr(t.substitute({'a': '1', 'b': '2'})))
print('substitute-missing', repr(t.safe_substitute(a='1')))
err('substitute-missing-err', t.substitute, a='1')
print('safe', repr(t.safe_substitute(a='1')))
print('safe-missing', repr(t.safe_substitute()))
print('dollar', repr(string.Template('$$').substitute()))
print('brace', repr(string.Template('${x}').substitute(x='v')))
print('invalid', repr(string.Template('$').safe_substitute()))
print('invalid2', repr(string.Template('${').safe_substitute()))
print('invalid3', repr(string.Template('$1').safe_substitute()))
err('invalid-err', string.Template('$').substitute)
err('invalid-err2', string.Template('${x').substitute, x='1')
err('invalid-err3', string.Template('$1').substitute)
print('named', repr(string.Template('$a $a').substitute(a='z')))
print('adjacent', repr(string.Template('$a$b').substitute(a='1', b='2')))

class MyT(string.Template):
    delimiter = '%'
    idpattern = r'[a-z]+'

print('custom', repr(MyT('%a and %%').substitute(a='1')))
err('custom-bad', MyT('%A').substitute, A='1')

class BraceT(string.Template):
    braceidpattern = r'[a-z]+'

print('braceid', repr(BraceT('${ab}').substitute(ab='1')))
err('braceid-bad', BraceT('${A1}').substitute)

print('tmpl-flags', string.Template.flags)
print('tmpl-delim', repr(string.Template.delimiter))
print('tmpl-pattern', repr(string.Template.pattern.pattern[:30]))
err('tmpl0', string.Template)
print('tmpl-kw', repr(string.Template(template='x').template))
print('tmpl-sub-kw', repr(string.Template('$a').substitute(a='1')))
err('tmpl-sub-kw2', string.Template('$a').substitute, mapping={'a': '1'})

# === Formatter ===
f = string.Formatter()
print('fmt', repr(f.format('{0} {1}', 'a', 'b')))
print('fmt-name', repr(f.format('{x}', x='1')))
print('fmt-mixed', repr(f.format('{0} {x}', 'a', x='1')))
print('fmt-spec', repr(f.format('{0:>5}', 'a')))
print('fmt-spec-nested', repr(f.format('{0:>{w}}', 'a', w=3)))
print('fmt-conv', repr(f.format('{0!r}', 'a')))
print('fmt-conv-str', repr(f.format('{0!s}', 1)))
print('fmt-attr', repr(f.format('{0.real}', 3)))
print('fmt-index', repr(f.format('{0[1]}', 'xy')))
print('fmt-auto', repr(f.format('{} {}', 'a', 'b')))
print('fmt-escape', repr(f.format('{{}}')))
print('fmt-empty', repr(f.format('')))
print('fmt-nested-deep', repr(f.format('{0:{1}.{2}f}', 3.14159, 10, 2)))
print('parse', repr(list(f.parse('a{b!r:>{w}}c{}'))))
print('parse-empty', repr(list(f.parse(''))))
print('parse-only-text', repr(list(f.parse('abc'))))
print('get-field', repr(f.get_field('0', ('a', 'b'), {})))
print('get-field-attr', repr(f.get_field('0.real', (3,), {})))
print('get-field-index', repr(f.get_field('0[1]', ('xy',), {})))
print('get-field-name', repr(f.get_field('x', (), {'x': 5})))
err('get-field-bad', f.get_field, '9', ('a',), {})
print('convert', repr(f.convert_field('a', 'r')))
print('convert-s', repr(f.convert_field(1, 's')))
print('convert-a', repr(f.convert_field('é', 'a')))
err('convert-bad', f.convert_field, 'a', 'q')
print('format-field', repr(f.format_field('a', '>5')))
print('format-field-empty', repr(f.format_field('a', '')))
err('format-bad-spec', f.format, '{0:q}', 'a')
err('format-bad-field', f.format, '{9}', 'a')
err('format-bad-conv', f.format, '{0!q}', 'a')
err('format-unmatched', f.format, '{', 'a')
err('format-single-brace', f.format, '}', 'a')
err('format-mixed-auto', f.format, '{} {0}', 'a', 'b')
err('format-kw', f.format, '{}'.format)
print('vformat', repr(f.vformat('{0}', ('a',), {})))
print('formatter-class', repr(string.Formatter))

# === more format specs ===
print('spec-d', repr(f.format('{:d}', 42)))
print('spec-05d', repr(f.format('{:05d}', 42)))
print('spec-plus', repr(f.format('{:+d}', 42)))
print('spec-space', repr(f.format('{: d}', 42)))
print('spec-comma', repr(f.format('{:,}', 1234567)))
print('spec-underscore', repr(f.format('{:_}', 1234567)))
print('spec-f', repr(f.format('{:.2f}', 3.14159)))
print('spec-e', repr(f.format('{:.3e}', 3.14159)))
print('spec-percent', repr(f.format('{:.1%}', 0.25)))
print('spec-b', repr(f.format('{:b}', 10)))
print('spec-o', repr(f.format('{:o}', 10)))
print('spec-x', repr(f.format('{:x}', 255)))
print('spec-X', repr(f.format('{:X}', 255)))
print('spec-c', repr(f.format('{:c}', 65)))
print('spec-align-l', repr(f.format('{:<5}', 'a')))
print('spec-align-c', repr(f.format('{:^5}', 'a')))
print('spec-align-r', repr(f.format('{:>5}', 'a')))
print('spec-fill', repr(f.format('{:*>5}', 'a')))
print('spec-fill-nested', repr(f.format('{0:{1}{2}{3}}', 'a', '*', '^', 5)))
print('spec-width-nested', repr(f.format('{0:{1}}', 'a', 5)))
print('spec-precision-str', repr(f.format('{:.3}', 'abcdef')))
print('spec-str-type', repr(f.format('{!s:>5}', 'a')))
print('spec-num-sign', repr(f.format('{:=+6d}', 42)))
print('spec-zero-neg', repr(f.format('{:05d}', -42)))
print('spec-g', repr(f.format('{:g}', 3.14159)))
print('spec-none-type', repr(f.format('{}', 3.14159)))
print('spec-alternate', repr(f.format('{:#x}', 255)))
print('spec-alternate-b', repr(f.format('{:#b}', 10)))
err('spec-bad-type', f.format, '{:q}', 1)
err('spec-bad-float', f.format, '{:d}', 1.5)
err('spec-bad-str', f.format, '{:d}', 'a')

# === more get_field and parse ===
print('get-field-chain', repr(f.get_field('0[0][1]',
      ((('a', 'b'), ('c', 'd')),), {})))
print('get-field-kw-index', repr(f.get_field('x[0]', (), {'x': 'ab'})))
print('parse-nested', repr(list(f.parse('{0:{1}}'))))
print('parse-conv-only', repr(list(f.parse('{!r}'))))
print('parse-spec-only', repr(list(f.parse('{:{w}}'))))
print('vformat-kw', repr(f.vformat('{x}', (), {'x': 1})))
print('vformat-both', repr(f.vformat('{0}{x}', ('a',), {'x': 'b'})))
err('vformat-recursion', f.vformat, '{0:{0:{0}}}', (1,), {})
err('get-field-empty', f.get_field, '', (), {})
err('convert-none', f.convert_field, 'a', None)

# === more Template cases ===
print('t-map-kw', repr(string.Template('$a$b').substitute({'a': '1'}, b='2')))
print('t-escape-end', repr(string.Template('a$$').substitute()))
print('t-escape-mid', repr(string.Template('$$x$$').substitute(x='1')))
print('t-braced-escape', repr(string.Template('${a}$$').substitute(a='1')))
print('t-underscore', repr(string.Template('$a_b').substitute(a_b='1')))
print('t-digit', repr(string.Template('$a1').substitute(a1='1')))
err('t-digit-bad', string.Template('$1a').substitute)
print('t-safe-invalid', repr(string.Template('$a ${ b').safe_substitute(
    a='1')))
print('t-safe-dollar', repr(string.Template('$').safe_substitute()))
print('t-sub-kwonly', repr(string.Template('').substitute()))
print('t-pattern-groups', repr(string.Template.pattern.groupindex))
print('t-sub-missing-kw', repr(string.Template('$a').safe_substitute()))
err('t-sub-missing-kw-err', string.Template('$a').substitute)
print('t-empty', repr(string.Template('').substitute()))
print('t-only-text', repr(string.Template('abc').substitute()))
print('t-brace-empty', repr(string.Template('${}').safe_substitute()))
err('t-brace-empty-err', string.Template('${}').substitute)

# === more capwords ===
err('capwords-sep-empty', string.capwords, 'a b', '')
print('capwords-multi', repr(string.capwords('a  b   c')))
print('capwords-lead', repr(string.capwords('  a b')))
print('capwords-num', repr(string.capwords('1a 2b')))

# === a few more ===
print('fmt-pos-kw', repr(f.format('{0}{x}{1}', 'a', 'b', x='X')))
print('fmt-deep-attr', repr(f.format('{0.real}{0.imag}', 3)))
print('fmt-list-index', repr(f.format('{0[0]}{0[2]}', 'abc')))
err('fmt-neg-index', f.format, '{0[-1]}', 'abc')
err('fmt-neg-bad', f.format, '{0[-9]}', 'abc')
print('spec-sign-aware', repr(f.format('{:=+8.2f}', -3.14)))
print('spec-charr', repr(f.format('{:*^8.1f}', 3.14159)))
print('t-multi-missing', repr(string.Template('$a $b $c').safe_substitute(
    b='2')))
print('t-kw-over-map', repr(string.Template('$a').substitute({'a': '1'},
    a='2')))
print('capwords-sep-tab', repr(string.capwords('a\tb', '\t')))

# === the module surface ===
print('all', repr(sorted(string.__all__)))
print('doc', repr(string.__doc__[:40]))
print('formatter-doc', repr(string.Formatter.__init__.__doc__))
print('template-doc', repr(string.Template.__init__.__doc__))
