def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# string basics
print('empty', '')
print('simple', 'hello')
print('spaces', '  hi  ')
print('newline', 'a\nb')
print('tab', 'a\tb')
print('quote', "it's")
print('dquote', 'say "hi"')
print('backslash', 'a\\b')
print('unicode', 'héllo')
print('emoji', 'hi\U0001F600')
print('null char', 'a\x00b')
print('len empty', len(''))
print('len simple', len('hello'))
print('len unicode', len('héllo'))
print('len emoji', len('\U0001F600'))

# string indexing
s = 'hello'
print('index 0', s[0])
print('index 4', s[4])
print('index neg1', s[-1])
print('index neg5', s[-5])
err('index 5', lambda: s[5])
err('index neg6', lambda: s[-6])
err('index str', lambda: s['a'])

# string slicing
print('slice 0:2', s[0:2])
print('slice 1:4', s[1:4])
print('slice :3', s[:3])
print('slice 2:', s[2:])
print('slice :', s[:])
print('slice neg', s[:-1])
print('slice step', s[::2])
print('slice step neg', s[::-1])
print('slice 1:4:2', s[1:4:2])
print('slice empty', s[5:10])
print('slice rev empty', s[10:5])

# string concatenation and repetition
print('concat', 'hello' + ' ' + 'world')
print('repeat', 'ab' * 3)
print('repeat zero', 'ab' * 0)
print('repeat neg', 'ab' * -1)
print('repeat big', ('x' * 100)[:20])
err('concat int', lambda: 'a' + 1)
err('repeat str', lambda: 'a' * 'b')
err('repeat float', lambda: 'a' * 2.5)

# string comparison
print('eq', 'abc' == 'abc')
print('ne', 'abc' != 'abd')
print('lt', 'abc' < 'abd')
print('lt case', 'A' < 'a')
print('le', 'abc' <= 'abc')
print('gt', 'b' > 'a')
print('ge', 'b' >= 'b')
print('empty lt', '' < 'a')
print('prefix lt', 'ab' < 'abc')
print('unicode cmp', 'é' > 'z')

# string membership
print('in', 'ell' in 'hello')
print('not in', 'xyz' not in 'hello')
print('in empty', '' in 'hello')
print('in empty str', 'a' in '')
err('in int', lambda: 1 in 'hello')

# string methods - basic
print('upper', 'hello'.upper())
print('lower', 'HELLO'.lower())
print('capitalize', 'hello world'.capitalize())
print('title', 'hello world'.title())
print('swapcase', 'Hello World'.swapcase())
print('casefold', 'Straße'.casefold())
print('upper unicode', 'héllo'.upper())
print('lower unicode', 'HÉLLO'.lower())

# string strip methods
print('strip', '  hi  '.strip())
print('lstrip', '  hi  '.lstrip())
print('rstrip', '  hi  '.rstrip())
print('strip chars', 'xxhixx'.strip('x'))
print('lstrip chars', 'xxhixx'.lstrip('x'))
print('rstrip chars', 'xxhixx'.rstrip('x'))
print('strip none', 'hi'.strip())
print('strip empty', ''.strip())

# string split/join
print('split', 'a,b,c'.split(','))
print('split ws', 'a b  c'.split())
print('split max', 'a,b,c,d'.split(',', 2))
print('rsplit', 'a,b,c'.rsplit(',', 1))
print('splitlines', 'a\nb\nc'.splitlines())
print('splitlines keep', 'a\nb\n'.splitlines(True))
print('join', ','.join(['a', 'b', 'c']))
print('join empty', ','.join([]))
print('join one', ','.join(['a']))
print('partition', 'a=b=c'.partition('='))
print('rpartition', 'a=b=c'.rpartition('='))
print('partition not found', 'abc'.partition('x'))

# string find/replace
print('find', 'hello'.find('ell'))
print('find not', 'hello'.find('xyz'))
print('find start', 'hello hello'.find('ell', 1))
print('rfind', 'hello hello'.rfind('ell'))
print('index', 'hello'.index('ell'))
print('count', 'hello hello'.count('ell'))
print('count empty', 'hello'.count(''))
print('replace', 'hello'.replace('ell', 'ELL'))
print('replace count', 'aaa'.replace('a', 'b', 2))
print('replace not found', 'hello'.replace('x', 'y'))
err('index not found', 'hello'.index, 'xyz')

# string startswith/endswith
print('startswith', 'hello'.startswith('he'))
print('startswith neg', 'hello'.startswith('lo'))
print('endswith', 'hello'.endswith('lo'))
print('endswith neg', 'hello'.endswith('he'))
print('startswith tuple', 'hello'.startswith(('he', 'x')))
print('startswith start', 'hello'.startswith('ell', 1))
print('endswith end', 'hello'.endswith('ell', 0, 4))

# string is* methods
print('isalpha', 'abc'.isalpha())
print('isalpha neg', 'abc1'.isalpha())
print('isdigit', '123'.isdigit())
print('isdigit neg', '12a'.isdigit())
print('isnumeric', '123'.isnumeric())
print('isdecimal', '123'.isdecimal())
print('isalnum', 'abc123'.isalnum())
print('isalnum neg', 'abc 123'.isalnum())
print('isspace', '   '.isspace())
print('isspace neg', ' a '.isspace())
print('isupper', 'ABC'.isupper())
print('isupper neg', 'ABc'.isupper())
print('islower', 'abc'.islower())
print('islower neg', 'abC'.islower())
print('istitle', 'Hello World'.istitle())
print('istitle neg', 'hello world'.istitle())
print('isprintable', 'abc'.isprintable())
print('isprintable neg', 'a\nb'.isprintable())
print('isascii', 'abc'.isascii())
print('isascii neg', 'héllo'.isascii())
print('isempty alpha', ''.isalpha())
print('isempty digit', ''.isdigit())
print('isempty space', ''.isspace())

# string zfill, center, ljust, rjust
print('zfill', '42'.zfill(5))
print('zfill neg', '-42'.zfill(5))
print('zfill big', '42'.zfill(2))
print('center', 'hi'.center(10))
print('center char', 'hi'.center(10, '*'))
print('ljust', 'hi'.ljust(10))
print('rjust', 'hi'.rjust(10))
print('ljust char', 'hi'.ljust(10, '-'))
print('rjust char', 'hi'.rjust(10, '-'))

# string encode
print('encode utf8', 'héllo'.encode('utf-8'))
print('encode ascii', 'hello'.encode('ascii'))
print('encode latin1', 'héllo'.encode('latin-1'))
err('encode ascii fail', 'héllo'.encode, 'ascii')
err('encode bad', 'hello'.encode, 'bad-codec')

# string format method basics
print('format basic', '{} {}'.format('a', 'b'))
print('format indexed', '{1} {0}'.format('a', 'b'))
print('format named', '{x} {y}'.format(x='a', y='b'))
print('format spec', '{:.2f}'.format(3.14159))
print('format width', '{:>10}'.format('hi'))
print('format fill', '{:*^10}'.format('hi'))
err('format index error', '{2}'.format, 'a', 'b')
err('format key error', '{z}'.format, x='a')

# string multiplication edge
print('mul zero', 'abc' * 0)
print('mul one', 'abc' * 1)
print('rmul', 3 * 'ab')
print('mul neg', 'abc' * -1)

# string contains null
print('null in', '\x00' in 'a\x00b')
print('null count', 'a\x00b\x00'.count('\x00'))

# string comparison with non-str
err('eq int', lambda: 'a' == 1)
print('ne int', 'a' != 1)
err('lt int', lambda: 'a' < 1)

# string hash
print('hash eq', hash('abc') == hash('abc'))
print('hash ne', hash('abc') != hash('abd'))
print('hash empty', hash('') == hash(''))

# repr and str
print('str str', str('hello'))
print('repr str', repr('hello'))
print('repr quote', repr("it's"))
print('repr dquote', repr('say "hi"'))
print('repr newline', repr('a\nb'))
print('repr tab', repr('a\tb'))
print('repr unicode', repr('héllo'))
print('ascii', ascii('héllo'))

# string iteration
print('iter', [c for c in 'abc'])
print('iter enumerate', list(enumerate('ab')))

# string min/max
print('min', min('hello'))
print('max', max('hello'))
print('min empty err', end=' ')
err('min empty', min, '')

# string sum (error)
err('sum str', sum, ['a', 'b'])

# string reversed
print('reversed', ''.join(reversed('hello')))

# string sorted
print('sorted', ''.join(sorted('hello')))
print('sorted rev', ''.join(sorted('hello', reverse=True)))
