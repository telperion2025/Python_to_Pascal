def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# bytearray basics
print('empty', bytearray())
print('simple', bytearray(b'hello'))
print('from str', bytearray('hello', 'utf-8'))
print('from list', bytearray([72, 101, 108, 108, 111]))
print('from int', bytearray(5))
print('len', len(bytearray(b'hello')))
print('len empty', len(bytearray()))
err('from bad int', bytearray, -1)
err('from str no enc', bytearray, 'hello')
err('from list bad', bytearray, [256])

# bytearray mutable
ba = bytearray(b'hello')
print('before', ba)
ba[0] = 74
print('after index', ba)
ba[1:3] = b'XX'
print('after slice', ba)
ba.append(33)
print('after append', ba)
ba.extend(b'??')
print('after extend', ba)
ba.insert(0, 72)
print('after insert', ba)
ba.pop()
print('after pop', ba)
ba.remove(72)
print('after remove', ba)
ba.clear()
print('after clear', ba)

# bytearray indexing
ba = bytearray(b'hello')
print('index 0', ba[0])
print('index neg', ba[-1])
err('index range', lambda: ba[5])
ba[0] = 74
print('set index', ba)
err('set index range', lambda: ba.__setitem__(10, 65))
err('set index bad val', lambda: ba.__setitem__(0, 256))
err('set index neg val', lambda: ba.__setitem__(0, -1))
err('set index str', lambda: ba.__setitem__(0, 'a'))

# bytearray slicing
ba = bytearray(b'hello')
print('slice', ba[1:4])
print('slice all', ba[:])
print('slice step', ba[::2])
print('slice rev', ba[::-1])
ba[1:3] = b'XX'
print('set slice', ba)
ba[1:3] = b'YYYY'
print('set slice longer', ba)
ba[1:3] = b''
print('set slice shorter', ba)
err('set slice bad', lambda: ba.__setitem__(slice(0, 2), 'ab'))

# bytearray methods (mutating)
ba = bytearray(b'hello')
ba.reverse()
print('reverse', ba)
ba = bytearray(b'hello')
print('upper ret', ba.upper())
print('upper inplace?', ba)
ba = bytearray(b'hello world')
ba.capitalize()
print('capitalize ret', ba.capitalize())
print('capitalize inplace?', ba)

# bytearray non-mutating methods return bytearray
ba = bytearray(b'hello')
print('upper type', type(ba.upper()).__name__)
print('lower type', type(ba.lower()).__name__)
print('strip type', type(ba.strip()).__name__)
print('split type', type(ba.split(b'l')[0]).__name__)

# bytearray comparison
print('eq', bytearray(b'abc') == bytearray(b'abc'))
print('ne', bytearray(b'abc') != bytearray(b'abd'))
print('lt', bytearray(b'abc') < bytearray(b'abd'))
print('eq bytes', bytearray(b'abc') == b'abc')
print('ne bytes', bytearray(b'abc') != b'abd')
err('lt bytes', lambda: bytearray(b'abc') < b'abd')
print('eq str', bytearray(b'abc') == 'abc')
print('ne str', bytearray(b'abc') != 'abc')

# bytearray hash (unhashable)
err('hash', hash, bytearray(b'abc'))

# bytearray membership
print('in', b'ell' in bytearray(b'hello'))
print('int in', 104 in bytearray(b'hello'))
print('not in', b'xyz' in bytearray(b'hello'))

# bytearray concatenation
print('concat', bytearray(b'hello') + bytearray(b' world'))
print('concat bytes', bytearray(b'hello') + b' world')
print('repeat', bytearray(b'ab') * 3)
print('repeat zero', bytearray(b'ab') * 0)
err('concat str', lambda: bytearray(b'a') + 'b')

# bytearray methods
ba = bytearray(b'hello world')
print('upper', ba.upper())
print('lower', ba.lower())
print('capitalize', ba.capitalize())
print('title', ba.title())
print('swapcase', ba.swapcase())
print('strip', bytearray(b'  hi  ').strip())
print('lstrip', bytearray(b'  hi  ').lstrip())
print('rstrip', bytearray(b'  hi  ').rstrip())
print('split', ba.split(b' '))
print('rsplit', ba.rsplit(b' ', 1))
print('splitlines', bytearray(b'a\nb').splitlines())
print('join', bytearray(b',').join([bytearray(b'a'), bytearray(b'b')]))
print('partition', ba.partition(b' '))
print('rpartition', ba.rpartition(b' '))
print('find', ba.find(b'world'))
print('rfind', ba.rfind(b'o'))
print('index', ba.index(b'world'))
err('index missing', ba.index, b'xyz')
print('count', ba.count(b'o'))
print('replace', ba.replace(b'world', b'there'))
print('startswith', ba.startswith(b'hello'))
print('endswith', ba.endswith(b'world'))
print('isalpha', bytearray(b'abc').isalpha())
print('isdigit', bytearray(b'123').isdigit())
print('isalnum', bytearray(b'abc123').isalnum())
print('isspace', bytearray(b'   ').isspace())
print('isupper', bytearray(b'ABC').isupper())
print('islower', bytearray(b'abc').islower())
print('zfill', bytearray(b'42').zfill(5))
print('center', bytearray(b'hi').center(10))
print('ljust', bytearray(b'hi').ljust(10))
print('rjust', bytearray(b'hi').rjust(10))
print('removeprefix', bytearray(b'hello').removeprefix(b'he'))
print('removesuffix', bytearray(b'hello').removesuffix(b'lo'))

# bytearray hex
print('hex', bytearray(b'hello').hex())
print('fromhex', bytearray.fromhex('68656c6c6f'))
err('fromhex bad', bytearray.fromhex, 'zz')

# bytearray decode
print('decode', bytearray(b'hello').decode('utf-8'))
err('decode bad', bytearray(b'abc').decode, 'bad-codec')

# bytearray repr/str
print('repr', repr(bytearray(b'hello')))
print('str', str(bytearray(b'hello')))
print('repr empty', repr(bytearray()))

# bytearray iteration
print('iter', list(bytearray(b'abc')))
print('reversed', list(reversed(bytearray(b'abc'))))
print('sorted', list(sorted(bytearray(b'cba'))))
print('min', min(bytearray(b'hello')))
print('max', max(bytearray(b'hello')))

# bytearray bool
print('bool empty', bool(bytearray()))
print('bool nonempty', bool(bytearray(b'a')))

# bytearray copy
ba = bytearray(b'hello')
ba2 = ba.copy()
print('copy eq', ba == ba2)
ba2[0] = 74
print('copy independent', ba != ba2)

# bytearray del
ba = bytearray(b'hello')
del ba[0]
print('del index', ba)
del ba[1:3]
print('del slice', ba)

# bytearray extend with various
ba = bytearray(b'ab')
ba.extend(b'cd')
print('extend bytes', ba)
ba.extend(bytearray(b'ef'))
print('extend bytearray', ba)
ba.extend([103, 104])
print('extend list', ba)
err('extend str', lambda: ba.extend('ij'))
err('extend bad int', lambda: ba.extend([256]))

# bytearray insert
ba = bytearray(b'abd')
ba.insert(2, 99)
print('insert', ba)
err('insert bad', lambda: ba.insert(0, 256))

# bytearray pop
ba = bytearray(b'abc')
print('pop', ba.pop())
print('after pop', ba)
print('pop index', ba.pop(0))
print('after pop index', ba)
err('pop empty', bytearray().pop)
err('pop range', lambda: bytearray(b'ab').pop(5))

# bytearray remove
ba = bytearray(b'abcabc')
ba.remove(97)
print('remove', ba)
err('remove missing', lambda: bytearray(b'ab').remove(120))

# bytearray index method
ba = bytearray(b'hello')
print('index method', ba.index(104))
err('index method missing', ba.index, 120)

# bytearray count method
print('count method', bytearray(b'hello').count(108))

# bytearray reverse
ba = bytearray(b'abc')
ba.reverse()
print('reverse method', ba)

# bytearray as context (no hash)
err('dict key', lambda: {bytearray(b'a'): 1})
err('set add', lambda: {bytearray(b'a')})

# bytearray to bytes
print('to bytes', bytes(bytearray(b'hello')))

# bytes to bytearray
print('from bytes', bytearray(b'hello'))

# bytearray memoryview
print('memoryview', memoryview(bytearray(b'hello')).tobytes())

# bytearray += 
ba = bytearray(b'ab')
ba += b'cd'
print('iadd bytes', ba)
ba += bytearray(b'ef')
print('iadd bytearray', ba)
err('iadd str', lambda: ba.__iadd__('gh'))

# bytearray *= 
ba = bytearray(b'ab')
ba *= 3
print('imul', ba)
ba *= 0
print('imul zero', ba)

# bytearray comparison with memoryview
print('eq memview', bytearray(b'abc') == memoryview(b'abc'))
