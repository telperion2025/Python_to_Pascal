# string operations: find, rfind, count, replace, split edge cases
for n in range(0, 6):
    s = 'abcdef'[:n]
    print('len', n, len(s))
    print('repr', n, repr(s))
    print('str', n, str(s))
for sub in ['a', 'b', 'c', 'd', 'e', 'f', 'x', 'ab', 'bc', 'abc', '']:
    print('find', repr(sub), 'abcdef'.find(sub))
    print('rfind', repr(sub), 'abcdef'.rfind(sub))
    print('count', repr(sub), 'abcdef'.count(sub))
    print('index', repr(sub), end=' ')
    try:
        print('abcdef'.index(sub))
    except ValueError as e:
        print('VE', e)
for sub in ['a', 'x', 'ab', '']:
    print('in', repr(sub), sub in 'abcdef', sub not in 'abcdef')
for old in ['a', 'b', 'ab', 'abc', '']:
    for new in ['X', 'YZ', '']:
        print('replace', repr(old), repr(new), repr('abcdef'.replace(old, new)))
        print('replace n', repr(old), repr(new), repr('aaa'.replace(old, new, 1)))
for sep in [' ', ',', 'ab', 'abc']:
    print('split', repr(sep), 'a b c'.split(sep))
    print('rsplit', repr(sep), 'a b c'.rsplit(sep))
    print('splitlines', repr(sep), 'a\nb\nc'.splitlines())
for s in ['', 'a', 'ab', 'abc', 'a b', ' a ', 'a  b']:
    print('strip', repr(s), repr(s.strip()), repr(s.lstrip()), repr(s.rstrip()))
    print('strip chars', repr(s), repr(s.strip(' a')))
for s in ['abc', 'ABC', 'AbC', 'a1b2', '123', '', 'a']:
    print('upper', repr(s), repr(s.upper()), repr(s.lower()))
    print('case', repr(s), repr(s.capitalize()), repr(s.title()), repr(s.swapcase()))
    print('is', repr(s), s.isalpha(), s.isdigit(), s.isalnum(), s.isspace())
    print('is2', repr(s), s.isupper(), s.islower(), s.istitle())
for s in ['abc', 'a b c', 'a-b-c', '']:
    print('join', repr(s), repr('-'.join(s)), repr(''.join(s)))
for n in range(0, 6):
    print('mul', n, repr('ab' * n), repr('' * n))
for n in range(0, 6):
    s = 'abcdef'
    print('slice', n, repr(s[:n]), repr(s[n:]), repr(s[::2]), repr(s[::-1]))
for n in range(0, 6):
    print('center', n, repr('ab'.center(n)), repr('ab'.ljust(n)), repr('ab'.rjust(n)))
    print('zfill', n, repr('42'.zfill(n)), repr('-42'.zfill(n)))
for s in ['a\tb', 'a\nb', 'a\rb', 'a\x0bb', 'a\x0cb']:
    print('splitlines2', repr(s), s.splitlines())
    print('splitlines keep', repr(s), s.splitlines(True))
for s in ['hello', 'Hello World', 'hELLO']:
    print('startswith', repr(s), s.startswith('h'), s.startswith('H'), s.endswith('o'), s.endswith('O'))
for s in ['  abc  ', '\tabc\n', '\n\nabc\n\n']:
    print('strip2', repr(s), repr(s.strip()))
for n in range(0, 5):
    print('format spec', n, repr('{0}:{1}'.format(n, n * 2)))
    print('format named', n, repr('{a}:{b}'.format(a=n, b=n + 1)))
for s in ['%d', '%s', '%5.2f', '%%']:
    print('percent', repr(s), end=' ')
    try:
        if s == '%d':
            print(repr(s % 42))
        elif s == '%s':
            print(repr(s % 'ab'))
        elif s == '%5.2f':
            print(repr(s % 3.14159))
        else:
            print(repr(s % ()))
    except Exception as e:
        print(type(e).__name__, e)
for n in range(0, 5):
    print('translate', n, repr('abcdef'.translate({ord('a'): 'X', ord('b'): None})))
for n in range(0, 5):
    print('partition', n, repr('a=b=c'.partition('=')), repr('abc'.partition('x')))
    print('rpartition', n, repr('a=b=c'.rpartition('=')), repr('abc'.rpartition('x')))
for n in range(0, 5):
    print('removeprefix', n, repr('abcdef'.removeprefix('abc')), repr('abcdef'.removeprefix('x')))
    print('removesuffix', n, repr('abcdef'.removesuffix('def')), repr('abcdef'.removesuffix('x')))
for n in range(0, 5):
    s = 'a' * n + 'b' * n
    print('count2', n, s.count('a'), s.count('ab'), s.count(''))
for n in range(0, 5):
    print('expandtabs', n, repr('a\tb'.expandtabs(n)))
for n in range(0, 5):
    print('encode decode', n, 'abc'[:n].encode() == b'abc'[:n])
for n in range(0, 5):
    print('ascii', n, repr('abc'[:n].isascii()))
for n in range(0, 5):
    print('repr2', n, repr('a\nb\tc'[:n]))
for n in range(0, 5):
    print('ord chr', n, ord('a'[:1] or 'a'), chr(97 + n))
