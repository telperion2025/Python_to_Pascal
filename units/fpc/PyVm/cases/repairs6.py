import sys
import gc
import time
import errno
import atexit
import itertools
import builtins
import _thread
import _collections
import _functools
import _operator
import _weakref
import _abc

print('--- 1 module repr')
for m in (sys, gc, time, errno, atexit, itertools, builtins, _thread,
          _collections, _functools, _operator, _weakref, _abc):
    print(repr(m))

print('--- 2 weakref')


def tryref(o):
    try:
        r = _weakref.ref(o)
        return r() is o
    except TypeError:
        return False


objs = [('int', 1), ('float', 1.5), ('complex', 1j), ('str', 'a'),
        ('bytes', b'a'), ('bytearray', bytearray()), ('tuple', ()),
        ('list', []), ('dict', {}), ('set', set()),
        ('frozenset', frozenset()), ('bool', True), ('None', None),
        ('range', range(3)), ('slice', slice(1)), ('len', len),
        ('sys', sys), ('object', object()), ('type', int),
        ('function', tryref), ('lambda', lambda: 0),
        ('genexpr', (x for x in ())), ('Exception', Exception()),
        ('property', property()), ('staticmethod', staticmethod(len)),
        ('classmethod', classmethod(len)),
        ('memoryview', memoryview(b'')), ('enumerate', enumerate([])),
        ('zip', zip()), ('map', map(str, [])),
        ('filter', filter(None, [])), ('reversed', reversed([])),
        ('listiter', iter([])), ('dictkeys', {}.keys()),
        ('code', tryref.__code__)]
for name, o in objs:
    print(name, tryref(o))
s = {1, 2}
r = _weakref.ref(s)
print('setref', r() is s)
del s
gc.collect()
print('setdead', r() is None)
fs = frozenset({1})
r2 = _weakref.ref(fs)
print('fsref', r2() is fs)

print('--- 3 int max str digits')
print(sys.get_int_max_str_digits())
sys.set_int_max_str_digits(1000)
print(sys.get_int_max_str_digits())
sys.set_int_max_str_digits(0)
print(sys.get_int_max_str_digits())
sys.set_int_max_str_digits(4300)
print(sys.get_int_max_str_digits())
try:
    sys.set_int_max_str_digits(100)
except ValueError as e:
    print(e)
try:
    str(10 ** 5000)
except ValueError as e:
    print(e)
try:
    int('9' * 5000)
except ValueError as e:
    print(e)

print('--- 4 traverse')
print(gc.isenabled())
print(len(gc.get_referents([])))
print(len(gc.get_referents([1, 2])))
print(len(gc.get_referents([None])))
print(len(gc.get_referents((None, None))))
print(len(gc.get_referents({'a': 1})))
print(len(gc.get_referents({1, 2})))
print(len(gc.get_referents('abc')))
print(gc.get_referents({1: 2}))
print(gc.get_referents({'a': 1}))
print(gc.get_referents({'a': 1, 2: 3}))
d = {1: 2}
del d[1]
d[3] = 4
print(gc.get_referents(d))
print(gc.collect() >= 0)
gc.disable()
print(gc.isenabled())
gc.enable()
print(gc.isenabled())
l = [[1], [2, [3]], {'k': (4, 5)}]
print(len(gc.get_referents(l)))
print(len(gc.get_referents(l[1])))
dd = {'x': l}
print(len(gc.get_referents(dd)))
del l, d, dd
print(gc.collect() >= 0)

print('--- 5 keyword names')


def show(f, **kw):
    try:
        f(**kw)
    except TypeError as e:
        print(e)


show(len, x=1)
show(abs, x=1)
show(hash, x=1)
show(repr, x=1)
show(ord, x=1)
show(chr, x=1)
show(id, x=1)
show(callable, x=1)
show(isinstance, x=1)
show(issubclass, x=1)
show(sys.getsizeof, x=1)
show([].pop, i=1)
show([].index, x=1)
show([].count, x=1)
show((1,).index, x=1)
show((1,).count, x=1)
show({}.get, x=1)
show({}.setdefault, x=1)
show({}.pop, x=1)
show({}.fromkeys, x=1)
show('abc'.find, x=1)
show('abc'.index, x=1)
show('abc'.count, x=1)
show('abc'.startswith, x=1)
show('abc'.join, x=1)
show(time.clock_gettime, x=1)
show(time.clock_gettime_ns, x=1)
show(gc.get_referrers, x=1)
show(gc.get_referents, x=1)

print('--- 6 clocks')
print(time.CLOCK_MONOTONIC, time.CLOCK_REALTIME)
print(time.CLOCK_PROCESS_CPUTIME_ID, time.CLOCK_THREAD_CPUTIME_ID)
for name in ('monotonic', 'perf_counter', 'process_time', 'thread_time'):
    info = time.get_clock_info(name)
    print(name, info.implementation, info.monotonic,
          info.adjustable, repr(info.resolution))
for c in (time.CLOCK_MONOTONIC, time.CLOCK_REALTIME,
          time.CLOCK_PROCESS_CPUTIME_ID, time.CLOCK_THREAD_CPUTIME_ID):
    print(repr(time.clock_getres(c)))
print(time.monotonic() > 0, time.perf_counter() > 0)
print(time.process_time() >= 0, time.monotonic_ns() > 0)
print(time.perf_counter_ns() > 0, time.process_time_ns() >= 0)
print(time.clock_gettime(time.CLOCK_MONOTONIC) > 0)
print(time.clock_gettime_ns(time.CLOCK_MONOTONIC) > 0)

print('--- 7 getsizeof')
from sys import getsizeof as gs

sobjs = [([], 'list0'), ([1], 'list1'), ([1, 2, 3], 'list3'),
         ((), 'tuple0'), ((1,), 'tuple1'), ((1, 2, 3), 'tuple3'),
         ({}, 'dict0'), ({1: 2}, 'dict1'), ({'a': 1, 'b': 2}, 'dict2'),
         (set(), 'set0'), ({1}, 'set1'), ({1, 2, 3}, 'set3'),
         (frozenset(), 'fs0'), (frozenset({1}), 'fs1'),
         ('', 'str0'), ('abc', 'str3'), (b'', 'bytes0'),
         (b'abc', 'bytes3'), (bytearray(), 'ba0'),
         (bytearray(3), 'ba3'), (0, 'int0'), (1, 'int1'),
         (2 ** 70, 'intbig'), (1.5, 'float'), (1 + 2j, 'complex'),
         (True, 'bool'), (None, 'none'), (range(3), 'range'),
         (range(0), 'range0'), (slice(1), 'slice1'),
         (slice(1, 2, 3), 'slice3'), (iter([]), 'listiter'),
         (iter(()), 'tupleiter'), (len, 'len'), (sys, 'sys'),
         (object(), 'object'), (Exception(), 'exc0'),
         (ValueError('x'), 'exc1'), (lambda: 0, 'lambda'),
         ((x for x in ()), 'genexpr'), (memoryview(b''), 'memview'),
         ({}.keys(), 'dictkeys'), ({}.values(), 'dictvalues'),
         ({}.items(), 'ditems'), (enumerate([]), 'enumerate'),
         (zip(), 'zip0'), (zip([1]), 'zip1'), (map(str, []), 'map'),
         (filter(None, []), 'filter'), (reversed([]), 'reversed'),
         (property(), 'property'),
         (staticmethod(len), 'staticmethod'),
         (classmethod(len), 'classmethod'),
         (sys.float_info, 'float_info'), (sys.int_info, 'int_info'),
         (sys.hash_info, 'hash_info'),
         (sys.version_info, 'version_info'),
         (time.localtime(), 'struct_time')]
for o, name in sobjs:
    print(name, gs(o))

print('--- 8 int info')
print(sys.int_info.bits_per_digit)
print(sys.int_info.sizeof_digit)
print(str(sys.int_info))
print(sys.flags.int_max_str_digits)

print('--- 9 tracing')
ev = []


def tr9(frame, event, arg):
    ev.append(event)
    return tr9


def f9():
    x = 1
    return x


sys.settrace(tr9)
f9()
print(sys.gettrace() is tr9)
sys.settrace(None)
print(sys.gettrace() is None)
print(ev)
pev = []


def pr9(frame, event, arg):
    pev.append(event)


sys.setprofile(pr9)
len([1])
sys.setprofile(None)
print(sys.getprofile() is None)
print(pev)
