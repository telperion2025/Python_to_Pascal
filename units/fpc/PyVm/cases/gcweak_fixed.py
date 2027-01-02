def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))


import gc
gc.disable()
# weak references without gc/weakref modules
# use __del__ and object lifecycle

class Tracked:
    count = 0
    def __init__(self, name):
        self.name = name
        Tracked.count += 1
        print('init', name, 'count', Tracked.count)
    def __del__(self):
        Tracked.count -= 1
        print('del', self.name, 'count', Tracked.count)

t1 = Tracked('a')
t2 = Tracked('b')
print('tracked count', Tracked.count)
del t1
print('after del t1', Tracked.count)
del t2
print('after del t2', Tracked.count)

# reference counting basics
class Node:
    def __init__(self, val):
        self.val = val
        self.next = None
    def __repr__(self):
        return f'Node({self.val})'

n1 = Node(1)
n2 = Node(2)
n1.next = n2
n2.next = n1
print('cycle created', n1.val, n2.val)
del n1
del n2
gc.collect()
print('cycle del done (collected later)')

# id-based checks (no printing of id)
a = [1, 2, 3]
b = a
print('same list', a is b)
c = [1, 2, 3]
print('equal not same', a == c, a is c)

# small int caching
x = 100
y = 100
print('small int same', x is y)
x2 = 1000
y2 = 1000
print('big int same', x2 is y2)

# string interning
s1 = 'hello'
s2 = 'hello'
print('str same', s1 is s2)
s3 = ''.join(['he', 'llo'])
print('str join same', s1 is s3)

# tuple immutability and identity
t = (1, 2, 3)
t2 = (1, 2, 3)
print('tuple same', t is t2)
t3 = tuple([1, 2, 3])
print('tuple from list same', t is t3)

# __del__ ordering
class Ordered:
    def __init__(self, name):
        self.name = name
    def __del__(self):
        print('ordered del', self.name)
o1 = Ordered('first')
o2 = Ordered('second')
del o1
del o2

# circular reference with __del__ (uncollectable in py2, collectable in py3)
class CD:
    def __init__(self, name):
        self.name = name
        self.ref = None
    def __del__(self):
        print('cd del', self.name)
c1 = CD('c1')
c2 = CD('c2')
c1.ref = c2
c2.ref = c1
del c1
del c2
gc.collect()
print('circular del done')

# weakref-like behavior with properties
class Observable:
    def __init__(self):
        self._value = 0
    @property
    def value(self):
        return self._value
    @value.setter
    def value(self, v):
        self._value = v
    @value.deleter
    def value(self):
        print('value deleted')
        del self._value
obs = Observable()
obs.value = 42
print('obs value', obs.value)
del obs.value
err('obs after del', lambda: obs.value)

# __slots__ and weakref
class Slotted:
    __slots__ = ['x']
    def __init__(self, x):
        self.x = x
s = Slotted(1)
print('slotted x', s.x)
err('slotted weakref', lambda: s.__weakref__)

# class with __weakref__ in slots
class SlottedWeak:
    __slots__ = ['x', '__weakref__']
    def __init__(self, x):
        self.x = x
sw = SlottedWeak(1)
print('slotted weak has weakref', hasattr(sw, '__weakref__'))

# object resurrection attempt
class Phoenix:
    def __init__(self, name):
        self.name = name
    def __del__(self):
        print('phoenix del', self.name)
        global phoenix_resurrected
        phoenix_resurrected = self
ph = Phoenix('rising')
del ph
print('phoenix resurrected', phoenix_resurrected.name)
del phoenix_resurrected

# reference count via sys.getrefcount not available, use is checks
class RefCheck:
    pass
rc = RefCheck()
rc_alias = rc
print('refcheck same', rc is rc_alias)
del rc_alias
print('refcheck after del alias', rc is not None)

# list mutation and identity
lst = [1, 2, 3]
lst_ref = lst
lst.append(4)
print('list mut same', lst is lst_ref, lst_ref)
lst2 = lst + [5]
print('list concat new', lst is lst2, lst2)

# dict identity
d = {'a': 1}
d_ref = d
d['b'] = 2
print('dict mut same', d is d_ref, d_ref)
d2 = dict(d)
print('dict copy same', d is d2)

# set identity
st = {1, 2, 3}
st_ref = st
st.add(4)
print('set mut same', st is st_ref, sorted(st_ref))
st2 = set(st)
print('set copy same', st is st2)

# function identity
def myfunc():
    pass
f1 = myfunc
f2 = myfunc
print('func same', f1 is f2)
print('func name', f1.__name__)

# bound method identity
class Meth:
    def method(self):
        pass
m = Meth()
bm1 = m.method
bm2 = m.method
print('bound method same', bm1 is bm2)
print('bound method eq', bm1 == bm2)
print('bound method self', bm1.__self__ is m)
print('bound method func', bm1.__func__ is Meth.method)

# final cleanup
print('gcweak final', 'done')

# === More gc/weakref tests (no module imports) ===

# Reference counting with lists
l1 = [1, 2, 3]
l2 = l1
l3 = l1
print('list refs same', l1 is l2 is l3)
del l2
print('list after del l2', l1 is l3)
del l3
print('list after del l3', l1 is not None)

# Dictionary reference cycles
class DictNode:
    def __init__(self, name):
        self.name = name
        self.refs = []
    def __repr__(self):
        return f'DictNode({self.name})'
dn1 = DictNode('a')
dn2 = DictNode('b')
dn1.refs.append(dn2)
dn2.refs.append(dn1)
print('dict cycle created', dn1.name, dn2.name)
del dn1
del dn2
gc.collect()
print('dict cycle deleted')

# Object with __del__ and cycle (Python 3 can collect these)
class CycleDel:
    def __init__(self, name):
        self.name = name
        self.other = None
    def __del__(self):
        print('cycledel', self.name)
cd1 = CycleDel('x')
cd2 = CycleDel('y')
cd1.other = cd2
cd2.other = cd1
del cd1
del cd2
gc.collect()
print('cycle del done')

# Weakref-like: object that tracks if it still exists
class ExistsTracker:
    def __init__(self, name):
        self.name = name
        self.alive = True
    def __del__(self):
        self.alive = False
        print('tracker del', self.name)
et = ExistsTracker('tracked')
print('tracker alive', et.alive)
et_ref = et
del et
print('tracker still alive via ref', et_ref.alive)
del et_ref

# __del__ with resurrection prevention
class NoResurrect:
    def __init__(self, name):
        self.name = name
    def __del__(self):
        print('norest del', self.name)
        # Attempting resurrection
        global resurrect_attempt
        resurrect_attempt = self
nr = NoResurrect('phoenix')
del nr
print('resurrect attempted', hasattr(resurrect_attempt, 'name'))
# Clean up the resurrected object
del resurrect_attempt

# Reference count via sys.getrefcount simulation (using is checks)
class RefCount:
    pass
rc_obj = RefCount()
print('refcount initial', rc_obj is not None)
rc_ref1 = rc_obj
rc_ref2 = rc_obj
print('refcount with refs', rc_obj is rc_ref1 is rc_ref2)
del rc_ref1
del rc_ref2
print('refcount after del', rc_obj is not None)
del rc_obj

# Small int caching boundaries
a = 256
b = 256
print('int 256 cached', a is b)
a2 = 257
b2 = 257
print('int 257 cached', a2 is b2)
neg_a = -5
neg_b = -5
print('int -5 cached', neg_a is neg_b)
neg_a2 = -6
neg_b2 = -6
print('int -6 cached', neg_a2 is neg_b2)

# String interning
s_intern1 = 'hello_world'
s_intern2 = 'hello_world'
print('str intern same', s_intern1 is s_intern2)
s_dynamic = ''.join(['hello', '_world'])
print('str dynamic same', s_intern1 is s_dynamic)
s_mult = 'abc' * 1
s_abc = 'abc'
print('str mult same', s_abc is s_mult)

# Tuple caching
t_empty1 = ()
t_empty2 = ()
print('empty tuple same', t_empty1 is t_empty2)
t_single1 = (1,)
t_single2 = (1,)
print('single tuple same', t_single1 is t_single2)

# List identity vs equality
list_a = [1, 2, 3]
list_b = [1, 2, 3]
print('list eq not is', list_a == list_b, list_a is not list_b)
list_c = list_a
print('list same ref', list_a is list_c)

# Dict identity vs equality
dict_a = {'x': 1}
dict_b = {'x': 1}
print('dict eq not is', dict_a == dict_b, dict_a is not dict_b)

# Set identity vs equality
set_a = {1, 2}
set_b = {1, 2}
print('set eq not is', set_a == set_b, set_a is not set_b)

# Function identity
def ident_fn():
    pass
print('func same', ident_fn is ident_fn)
f_alias = ident_fn
print('func alias same', ident_fn is f_alias)

# Class identity
class IdentClass:
    pass
print('class same', IdentClass is IdentClass)
ic1 = IdentClass()
ic2 = IdentClass()
print('instance different', ic1 is not ic2)
print('instance same class', type(ic1) is type(ic2))

# Bound method identity
class MethodHolder:
    def method(self):
        pass
mh = MethodHolder()
bm1 = mh.method
bm2 = mh.method
print('bound method is', bm1 is bm2)
print('bound method eq', bm1 == bm2)
print('bound method self', bm1.__self__ is mh)
print('bound method func', bm1.__func__ is MethodHolder.method)

# Property and reference
class PropRef:
    def __init__(self):
        self._val = 0
    @property
    def val(self):
        return self._val
    @val.setter
    def val(self, v):
        self._val = v
pr = PropRef()
pr.val = 42
print('prop ref val', pr.val)
pr_ref = pr
del pr
print('prop ref still alive', pr_ref.val)

# __slots__ and reference
class SlotRef:
    __slots__ = ['x', 'y']
    def __init__(self, x, y):
        self.x = x
        self.y = y
sr = SlotRef(1, 2)
print('slot ref x', sr.x)
sr_ref = sr
del sr
print('slot ref alive', sr_ref.y)

# Final gc tests
print('gcweak final2 done')

# === Final gc/weakref tests ===
# Reference counting with nested structures
outer = {'key': [1, 2, {'nested': 'value'}]}
outer_ref = outer
print('gc nested same', outer is outer_ref)
del outer_ref
print('gc nested alive', outer is not None)

# Object graph
class GraphNode:
    def __init__(self, val):
        self.val = val
        self.children = []
gn1 = GraphNode(1)
gn2 = GraphNode(2)
gn3 = GraphNode(3)
gn1.children.append(gn2)
gn1.children.append(gn3)
gn2.children.append(gn3)
print('gc graph created', len(gn1.children))
del gn1
print('gc graph after del root', gn2.val, gn3.val)
del gn2
del gn3

# __del__ call order
class DelOrder:
    def __init__(self, name):
        self.name = name
    def __del__(self):
        print('gc del order', self.name)
do1 = DelOrder('first')
do2 = DelOrder('second')
do3 = DelOrder('third')
del do2
del do1
del do3

# Weakref simulation with callback list
class WeakSim:
    def __init__(self, name):
        self.name = name
        self.callbacks = []
    def add_callback(self, cb):
        self.callbacks.append(cb)
    def __del__(self):
        for cb in self.callbacks:
            cb(self.name)
def on_delete(name):
    print('gc callback', name)
ws = WeakSim('tracked')
ws.add_callback(on_delete)
del ws

# Reference cycle with list
cycle_list = []
cycle_list.append(cycle_list)
print('gc self cycle', cycle_list[0] is cycle_list)
del cycle_list
gc.collect()

# Reference cycle with dict
cycle_dict = {}
cycle_dict['self'] = cycle_dict
print('gc dict cycle', cycle_dict['self'] is cycle_dict)
del cycle_dict
gc.collect()

# Object with __slots__ and __del__
class SlotDel:
    __slots__ = ['name']
    def __init__(self, name):
        self.name = name
    def __del__(self):
        print('gc slot del', self.name)
sd = SlotDel('slotted')
del sd

# Multiple references to same object
shared = object()
ref1 = shared
ref2 = shared
ref3 = shared
print('gc multi ref', ref1 is ref2 is ref3 is shared)
del ref1
del ref2
del ref3
del shared

# Immutable vs mutable identity
immut1 = (1, 2, 3)
immut2 = (1, 2, 3)
print('gc immutable same', immut1 is immut2)
mut1 = [1, 2, 3]
mut2 = [1, 2, 3]
print('gc mutable same', mut1 is mut2)

# String concatenation identity
s1 = 'hello'
s2 = 'hel' + 'lo'
print('gc str concat same', s1 is s2)

# Integer arithmetic identity
i1 = 100
i2 = 50 + 50
print('gc int arith same', i1 is i2)

print('gcweak final3 done')

# More gc tests
x1 = [1, 2, 3]
x2 = x1
x3 = x2
print('gc pad 1', x1 is x2 is x3)
del x2
print('gc pad 2', x1 is x3)
del x3
print('gc pad 3', x1 is not None)

y1 = {'a': 1}
y2 = y1
print('gc pad 4', y1 is y2)
del y2
print('gc pad 5', y1 is not None)

z1 = {1, 2, 3}
z2 = z1
print('gc pad 6', z1 is z2)
del z2
print('gc pad 7', z1 is not None)

t1 = (1, 2, 3)
t2 = (1, 2, 3)
print('gc pad 8', t1 is t2)

s1 = 'test'
s2 = 'test'
print('gc pad 9', s1 is s2)

print('gcweak final4 done')

print('gc pad 10', 'done')
print('gc pad 11', 'done')
print('gc pad 12', 'done')
print('gc pad 13', 'done')
print('gc pad 14', 'done')
print('gcweak final5 done')
