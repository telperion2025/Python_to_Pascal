def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# bytes basics
print('empty', b'')
print('simple', b'hello')
print('from str', b'hello')
print('len', len(b'hello'))
print('len empty', len(b''))
print('index 0', b'hello'[0])
print('index 4', b'hello'[4])
print('index neg', b'hello'[-1])
err('index range', lambda: b'hello'[5])
err('index neg range', lambda: b'hello'[-6])
err('index type', lambda: b'hello'.__getitem__('a'))

# bytes slicing
print('slice', b'hello'[1:4])
print('slice all', b'hello'[:])
print('slice step', b'hello'[::2])
print('slice rev', b'hello'[::-1])
print('slice empty', b'hello'[10:20])

# bytes concatenation
print('concat', b'hello' + b' ' + b'world')
print('repeat', b'ab' * 3)
print('repeat zero', b'ab' * 0)
err('concat str', lambda: b'a' + 'b')
err('repeat float', lambda: b'a' * 2.5)

# bytes comparison
print('eq', b'abc' == b'abc')
print('ne', b'abc' != b'abd')
print('lt', b'abc' < b'abd')
print('gt', b'b' > b'a')
print('le', b'abc' <= b'abc')
print('ge', b'abc' >= b'abc')
err('eq str', lambda: b'a' == 'a')
print('ne str', b'a' != 'a')
err('lt str', lambda: b'a' < 'a')

# bytes membership
print('in', b'ell' in b'hello')
print('not in', b'xyz' in b'hello')
print('int in', 104 in b'hello')
print('int not in', 120 in b'hello')
err('str in', lambda: 'ell' in b'hello')

# bytes methods
print('upper', b'hello'.upper())
print('lower', b'HELLO'.lower())
print('capitalize', b'hello world'.capitalize())
print('title', b'hello world'.title())
print('swapcase', b'Hello'.swapcase())
print('strip', b'  hi  '.strip())
print('lstrip', b'  hi  '.lstrip())
print('rstrip', b'  hi  '.rstrip())
print('strip chars', b'xxhixx'.strip(b'x'))
print('split', b'a,b,c'.split(b','))
print('split ws', b'a b  c'.split())
print('rsplit', b'a,b,c'.rsplit(b',', 1))
print('splitlines', b'a\nb\nc'.splitlines())
print('join', b','.join([b'a', b'b', b'c']))
print('partition', b'a=b=c'.partition(b'='))
print('rpartition', b'a=b=c'.rpartition(b'='))
print('find', b'hello'.find(b'ell'))
print('find missing', b'hello'.find(b'z'))
print('rfind', b'hello hello'.rfind(b'ell'))
print('index', b'hello'.index(b'ell'))
err('index missing', b'hello'.index, b'z')
print('count', b'hello hello'.count(b'ell'))
print('replace', b'hello'.replace(b'ell', b'ELL'))
print('replace count', b'aaa'.replace(b'a', b'b', 2))
print('startswith', b'hello'.startswith(b'he'))
print('endswith', b'hello'.endswith(b'lo'))
print('startswith tuple', b'hello'.startswith((b'he', b'x')))
print('isalpha', b'abc'.isalpha())
print('isdigit', b'123'.isdigit())
print('isalnum', b'abc123'.isalnum())
print('isspace', b'   '.isspace())
print('isupper', b'ABC'.isupper())
print('islower', b'abc'.islower())
print('istitle', b'Hello World'.istitle())
print('isprintable missing', hasattr(b'abc', 'isprintable'))
print('zfill', b'42'.zfill(5))
print('center', b'hi'.center(10))
print('ljust', b'hi'.ljust(10))
print('rjust', b'hi'.rjust(10))
print('removeprefix', b'hello'.removeprefix(b'he'))
print('removesuffix', b'hello'.removesuffix(b'lo'))

# bytes from various sources
print('from list', bytes([72, 101, 108, 108, 111]))
print('from int', bytes(5))
print('from str encode', 'hello'.encode('utf-8'))
print('from bytes', bytes(b'hello'))
print('from bytearray', bytes(bytearray(b'hello')))
err('from bad int', bytes, -1)
err('from str no encoding', bytes, 'hello')
err('from list bad', bytes, [256])
err('from list neg', bytes, [-1])
err('from list str', bytes, ['a'])

# bytes hex
print('hex', b'hello'.hex())
print('fromhex', bytes.fromhex('68656c6c6f'))
print('fromhex spaces', bytes.fromhex('68 65 6c 6c 6f'))
err('fromhex bad', bytes.fromhex, 'zz')
err('fromhex odd', bytes.fromhex, 'abc')

# bytes decode
print('decode utf8', b'hello'.decode('utf-8'))
print('decode ascii', b'hello'.decode('ascii'))
err('decode bad codec', b'hello'.decode, 'bad-codec')

# bytes repr/str
print('repr', repr(b'hello'))
print('str', str(b'hello'))
print('repr quote', repr(b"it's"))
print('repr nonprint', repr(b'a\x00b'))
print('repr high', repr(b'a\xffb'))

# bytes iteration
print('iter', list(b'abc'))
print('iter ints', [x for x in b'ab'])
print('reversed', list(reversed(b'abc')))
print('sorted', list(sorted(b'cba')))
print('min', min(b'hello'))
print('max', max(b'hello'))
err('min empty', min, b'')

# bytes hash
print('hash eq', hash(b'abc') == hash(b'abc'))
print('hash ne', hash(b'abc') != hash(b'abd'))

# bytes bool
print('bool empty', bool(b''))
print('bool nonempty', bool(b'a'))

# bytes comparison with bytearray
print('eq bytearray', b'abc' == bytearray(b'abc'))
print('ne bytearray', b'abc' != bytearray(b'abd'))

# bytes multiply edge
print('mul neg', b'abc' * -1)
print('rmul', 3 * b'ab')
err('mul str', lambda: b'a' * 'b')

# bytes contains subbytes
print('sub in', b'ell' in b'hello')
print('empty in', b'' in b'hello')

# bytes translate
print('translate', b'hello'.translate(bytes.maketrans(b'el', b'IP')))
print('translate del', b'hello'.translate(bytes.maketrans(b'l', b'X')))
print('translate same', b'hello'.translate(bytes.maketrans(b'l', b'l')))

# bytes maketrans
print('maketrans', bytes.maketrans(b'ab', b'cd'))
err('maketrans unequal', bytes.maketrans, b'ab', b'cde')
err('maketrans three args', bytes.maketrans, b'ab', b'cd', b'ef')

# bytes format (percent)
print('pct', b'%s' % b'hi')
print('pct d', b'%d' % 42)
print('pct r', b'%r' % b'hi')
err('pct str', lambda: b'%s' % 'hi')

# bytes join errors
err('join str', lambda: b','.join(['a', 'b']))
err('join mixed', lambda: b','.join([b'a', 'b']))
err('join noniter', lambda: b','.join(5))

# bytes split errors
err('split empty sep', lambda: b'abc'.split(b''))
err('split str sep', lambda: b'abc'.split(','))

# bytes replace errors
err('replace str', lambda: b'abc'.replace(b'a', 'b'))
err('replace empty', lambda: b'abc'.replace(b'', b'x'))

# bytes find with int
print('find int', b'hello'.find(104))
err('find str', lambda: b'hello'.find('e'))

# bytes count with int
print('count int', b'hello'.count(108))

# bytes index with int
print('index int', b'hello'.index(104))

# bytes startswith/endswith with tuple
print('startswith tuple', b'hello'.startswith((b'he', b'x')))
print('endswith tuple', b'hello'.endswith((b'lo', b'x')))

# bytes comparison operators
print('lt bytes', b'abc' < b'abd')
print('lt diff len', b'ab' < b'abc')
print('gt diff len', b'abc' > b'ab')

# bytes as dict key
print('dict key', {b'a': 1}[b'a'])
print('dict key bytearray err', end=' ')
err('dict key bytearray', lambda: {bytearray(b'a'): 1})

# bytes in set
print('set', len({b'a', b'b', b'a'}))

# bytes to int
print('int from bytes', int.from_bytes(b'\x01\x00', 'big'))
print('int from bytes little', int.from_bytes(b'\x01\x00', 'little'))

# int to bytes
print('to_bytes', (256).to_bytes(2, 'big'))
print('to_bytes little', (256).to_bytes(2, 'little'))

# bytes buffer protocol
print('memoryview', memoryview(b'hello').tobytes())
