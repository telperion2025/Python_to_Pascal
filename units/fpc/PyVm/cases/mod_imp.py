import _imp


def t(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, repr(r))
    except Exception as e:
        print(label, type(e).__name__, str(e))


print('name', repr(_imp.__name__))
print('doc0', repr(_imp.__doc__[:40]))

# the import lock
print('lock_0', _imp.lock_held())
_imp.acquire_lock()
print('lock_1', _imp.lock_held())
_imp.acquire_lock()
print('lock_2', _imp.lock_held())
_imp.release_lock()
print('lock_3', _imp.lock_held())
_imp.release_lock()
print('lock_4', _imp.lock_held())
t('lock_unheld', _imp.release_lock)
t('lock_kw', _imp.acquire_lock, x=1)
t('lockheld_1', _imp.lock_held, 1)

# builtin modules
for n in ['sys', 'builtins', 'math', '_struct', 'marshal', '_random',
          '_opcode', '_heapq', '_bisect', '_contextvars', '_imp',
          '_warnings', '_json', '_typing', 'nosuchmod', '', 'os']:
    print('builtin_%s' % n, _imp.is_builtin(n))
t('is_builtin_0', _imp.is_builtin)
t('is_builtin_2', _imp.is_builtin, 'sys', 'math')
t('is_builtin_int', _imp.is_builtin, 1)

# frozen modules: none in this machine (documented)
print('is_frozen_sys', _imp.is_frozen('sys'))
t('is_frozen_0', _imp.is_frozen)
t('is_frozen_int', _imp.is_frozen, 1)
t('is_frozen_pkg', _imp.is_frozen_package, 'sys')
t('find_frozen', _imp.find_frozen, 'sys')
t('find_frozen_0', _imp.find_frozen)
t('init_frozen', _imp.init_frozen, 'sys')
t('get_frozen', _imp.get_frozen_object, 'sys')

# source_hash: the keyed hash of import.c
print('hash_0', _imp.source_hash(0, b'data').hex())
print('hash_1', _imp.source_hash(0, b'').hex())
print('hash_2', _imp.source_hash(12345, b'hello world').hex())
print('hash_3', _imp.source_hash(1, b'').hex())
print('hash_4', _imp.source_hash(0, b'x').hex())
print('hash_5', _imp.source_hash(2 ** 32, b'abc').hex())
print('hash_6', _imp.source_hash(-1, b'abc').hex())
print('hash_7', _imp.source_hash(0, bytearray(b'ab')).hex())
print('hash_8', _imp.source_hash(0, memoryview(b'ab')).hex())
print('hash_9', _imp.source_hash(987654321, b'').hex())
print('hash_10', _imp.source_hash(0, b'a' * 100).hex())
t('hash_str', _imp.source_hash, 'key', b'data')
t('hash_0args', _imp.source_hash)
t('hash_1arg', _imp.source_hash, 1)
t('hash_3args', _imp.source_hash, 1, b'd', 1)
t('hash_big', _imp.source_hash, 2 ** 70, b'd')
t('hash_float', _imp.source_hash, 1.5, b'd')
t('hash_src_str', _imp.source_hash, 1, 'data')

# check_hash_based_pycs
print('check_hash', _imp.check_hash_based_pycs)
t('check_hash_1', _imp.check_hash_based_pycs, 1)

# _fix_co_filename needs a code object
t('fix_co_str', _imp._fix_co_filename, 'mod', 'file.py')
t('fix_co_0', _imp._fix_co_filename)
code = compile('1 + 1', 'orig.py', 'eval')
print('fix_co_ret', repr(_imp._fix_co_filename(code, 'new.py')))
print('fix_co_name', code.co_filename)
print('fix_co_code', code.co_code == compile('1 + 1', 'x', 'eval').co_code)
code2 = compile('def f():\n    return 1\n', 'orig.py', 'exec')
_imp._fix_co_filename(code2, 'new2.py')
print('fix_co_nested', code2.co_filename,
      code2.co_consts[0].co_filename)

# create_builtin and exec_builtin
t('create_builtin_str', _imp.create_builtin, 'sys')
t('create_builtin_0', _imp.create_builtin)
import importlib.machinery
spec = importlib.machinery.ModuleSpec('sys', None)
m = None
try:
    m = _imp.create_builtin(spec)
    print('create_builtin_spec', m.__name__)
except Exception as e:
    print('create_builtin_spec', type(e).__name__, str(e))

# more hash values
for i, (k, src) in enumerate([(0, b''), (1, b''), (2, b''), (255, b''),
                              (2 ** 31, b''), (2 ** 63 - 1, b''),
                              (0, b'a'), (0, b'ab'), (0, b'abc'),
                              (7, b'abc'), (7, b'abd'), (7, b''),
                              (123456789, b'importlib'),
                              (0, bytes(range(256)))]):
    print('h_%d' % i, _imp.source_hash(k, src).hex())

# more builtin names
for n in ['_abc', '_collections', '_functools', '_operator', '_thread',
          '_weakref', 'atexit', 'errno', 'faulthandler', 'gc', 'itertools',
          'posix', 'pwd', 'sys', 'time', '_sre', '_stat', '_socket']:
    print('b2_%s' % n, _imp.is_builtin(n))

# lock sequences
for i in range(3):
    _imp.acquire_lock()
print('lock_deep', _imp.lock_held())
for i in range(3):
    _imp.release_lock()
print('lock_empty', _imp.lock_held())
t('lock_over', _imp.release_lock)
_imp.acquire_lock()
t('lock_kw2', _imp.lock_held, x=1)
_imp.release_lock()

# more argument errors
t('is_frozen_2', _imp.is_frozen, 'a', 'b')
t('is_builtin_kw', _imp.is_builtin, name='sys')
t('source_hash_kw', _imp.source_hash, key=1, source=b'd')
t('acquire_1', _imp.acquire_lock, 1)
t('find_frozen_int', _imp.find_frozen, 1)
t('init_frozen_int', _imp.init_frozen, 1)
t('get_frozen_int', _imp.get_frozen_object, 1)
t('get_frozen_2', _imp.get_frozen_object, 'a', 'b')
t('fix_co_int', _imp._fix_co_filename, 1, 'x')
t('fix_co_1arg', _imp._fix_co_filename, code)
t('fix_co_3arg', _imp._fix_co_filename, code, 'a', 'b')
t('fix_co_path_int', _imp._fix_co_filename, code, 1)
t('create_builtin_2', _imp.create_builtin, spec, spec)
t('exec_builtin_2', _imp.exec_builtin, 1, 2)
t('check_hash_kw', _imp.check_hash_based_pycs, x=1)

# is_frozen on names that no build freezes (this machine has no
# frozen modules at all, which is documented and reported)
for n in ['sys', 'builtins', 'math', 'x', 'nosuch']:
    print('fr_%s' % n, _imp.is_frozen(n))

print('done imp', _imp.lock_held())

# final hash and lock block
for i in range(10):
    print('fh_%d' % i, _imp.source_hash(i * 1000, b'source%d' % i).hex())
for i in range(5):
    _imp.acquire_lock()
    print('fl_%d' % i, _imp.lock_held())
for i in range(5):
    _imp.release_lock()
    print('fu_%d' % i, _imp.lock_held())
for n in ['_json', '_typing', '_contextvars', '_warnings', 'marshal',
          'array', 'binascii', 'math']:
    print('fb_%s' % n, _imp.is_builtin(n))
print('final', _imp.source_hash(42, b'final').hex())
t('exec_builtin_0', _imp.exec_builtin)
t('exec_builtin_1', _imp.exec_builtin, 1)
t('exec_builtin_mod', _imp.exec_builtin, spec)

# the documented absences (no dynamic loading, no frozen modules) are
# reported with this run, not printed here, because CPython has them
