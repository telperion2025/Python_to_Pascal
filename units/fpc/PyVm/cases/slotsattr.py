def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, 'OK', r)
    except Exception as e:
        print(label, type(e).__name__, str(e))

# __slots__ basics
class Slotted:
    __slots__ = ('x', 'y')
    def __init__(self, x, y):
        self.x = x
        self.y = y
s = Slotted(1, 2)
print('slots x', s.x)
print('slots y', s.y)
print('slots no dict', hasattr(s, '__dict__'))
err('slots new attr', lambda: setattr(s, 'z', 3))

# __slots__ with class variable
class SlottedClassVar:
    __slots__ = ('x',)
    class_var = 'shared'
    def __init__(self, x):
        self.x = x
scv = SlottedClassVar(10)
print('slots class var', scv.class_var)
print('slots x', scv.x)
scv2 = SlottedClassVar(20)
print('slots class var shared', scv2.class_var)

# __slots__ empty
class EmptySlots:
    __slots__ = ()
es = EmptySlots()
print('empty slots no dict', hasattr(es, '__dict__'))
err('empty slots set', lambda: setattr(es, 'a', 1))

# __slots__ with single string (not tuple)
class SingleSlot:
    __slots__ = 'x'
    def __init__(self, x):
        self.x = x
ss = SingleSlot(42)
print('single slot', ss.x)
print('single slot no dict', hasattr(ss, '__dict__'))

# __slots__ with inheritance
class BaseSlots:
    __slots__ = ('a',)
    def __init__(self, a):
        self.a = a
class DerivedSlots(BaseSlots):
    __slots__ = ('b',)
    def __init__(self, a, b):
        super().__init__(a)
        self.b = b
ds = DerivedSlots(1, 2)
print('derived slots a', ds.a)
print('derived slots b', ds.b)
print('derived slots no dict', hasattr(ds, '__dict__'))
err('derived slots new', lambda: setattr(ds, 'c', 3))

# __slots__ inheritance without slots in derived
class BaseSlots2:
    __slots__ = ('a',)
class DerivedNoSlots(BaseSlots2):
    pass
dns = DerivedNoSlots()
dns.a = 1
dns.b = 2
print('derived no slots a', dns.a)
print('derived no slots b', dns.b)
print('derived no slots has dict', hasattr(dns, '__dict__'))

# __slots__ with properties
class SlottedProperty:
    __slots__ = ('_x',)
    def __init__(self, x):
        self._x = x
    @property
    def x(self):
        return self._x
    @x.setter
    def x(self, value):
        self._x = value
sp = SlottedProperty(10)
print('slots prop get', sp.x)
sp.x = 20
print('slots prop set', sp.x)

# __slots__ with methods
class SlottedMethods:
    __slots__ = ('value',)
    def __init__(self, value):
        self.value = value
    def get(self):
        return self.value
    def set(self, v):
        self.value = v
sm = SlottedMethods(42)
print('slots method get', sm.get())
sm.set(99)
print('slots method set', sm.get())

# __slots__ with __slots__ in metaclass
class MetaSlots(type):
    pass
class SlottedMeta(metaclass=MetaSlots):
    __slots__ = ('x',)
sm2 = SlottedMeta()
sm2.x = 1
print('meta slots', sm2.x)

# __slots__ and __dict__ coexistence
class MixedSlots:
    __slots__ = ('a', '__dict__')
    def __init__(self):
        self.a = 1
        self.b = 2
ms = MixedSlots()
print('mixed slots a', ms.a)
print('mixed slots b', ms.b)
print('mixed has dict', hasattr(ms, '__dict__'))
print('mixed dict', ms.__dict__)

# __slots__ and __weakref__
class SlottedWeakref:
    __slots__ = ('x', '__weakref__')
    def __init__(self, x):
        self.x = x
sw = SlottedWeakref(42)
print('slots weakref x', sw.x)
print('slots weakref has', hasattr(sw, '__weakref__'))

# __slots__ with name mangling
class SlottedPrivate:
    __slots__ = ('__secret',)
    def __init__(self, secret):
        self.__secret = secret
    def get_secret(self):
        return self.__secret
sp2 = SlottedPrivate(42)
print('slots private', sp2.get_secret())
print('slots mangled', sp2._SlottedPrivate__secret)

# __slots__ with class attribute same name (error)
try:
    class ConflictSlots:
        __slots__ = ('x',)
        x = 'class'
    print('slots conflict ok')
except ValueError as e:
    print('slots conflict', type(e).__name__)

# __slots__ with iterable
class IterableSlots:
    __slots__ = ('data',)
    def __init__(self, data):
        self.data = data
    def __iter__(self):
        return iter(self.data)
    def __len__(self):
        return len(self.data)
is_ = IterableSlots([1, 2, 3])
print('slots iter', list(is_))
print('slots len', len(is_))

# __slots__ with descriptor
class SlottedDescriptor:
    def __get__(self, obj, objtype=None):
        return 'desc'
class SlottedWithDesc:
    __slots__ = ('x',)
    desc = SlottedDescriptor()
    def __init__(self, x):
        self.x = x
swd = SlottedWithDesc(10)
print('slots desc', swd.desc)
print('slots desc x', swd.x)

# __slots__ memory benefit (conceptual)
class NoSlots:
    pass
class WithSlots2:
    __slots__ = ('a', 'b', 'c')
ns = NoSlots()
ws = WithSlots2()
ns.a = 1
ns.b = 2
ns.c = 3
ws.a = 1
ws.b = 2
ws.c = 3
print('noslots dict', hasattr(ns, '__dict__'))
print('slots dict', hasattr(ws, '__dict__'))

# __slots__ with multiple inheritance (layout conflict)
class SlotA:
    __slots__ = ('a',)
class SlotB:
    __slots__ = ('b',)
err('multi slots conflict', lambda: type('SlotAB', (SlotA, SlotB), {'__slots__': ()}))

# __slots__ with __getattr__
class SlottedGetAttr:
    __slots__ = ('_data',)
    def __init__(self):
        object.__setattr__(self, '_data', {})
    def __getattr__(self, name):
        return self._data.get(name, f'fallback:{name}')
    def __setattr__(self, name, value):
        if name == '_data':
            object.__setattr__(self, name, value)
        else:
            self._data[name] = value
sga = SlottedGetAttr()
print('slots getattr fallback', sga.nonexistent)
sga.custom = 'value'
print('slots getattr custom', sga.custom)

# __slots__ with __setattr__
class SlottedSetAttr:
    __slots__ = ('_values',)
    def __init__(self):
        object.__setattr__(self, '_values', {})
    def __setattr__(self, name, value):
        if name == '_values':
            object.__setattr__(self, name, value)
        else:
            self._values[name] = value * 2
    def __getattr__(self, name):
        return self._values.get(name)
ssa = SlottedSetAttr()
ssa.x = 21
print('slots setattr', ssa.x)

# __slots__ with __delattr__
class SlottedDelAttr:
    __slots__ = ('_data',)
    def __init__(self):
        object.__setattr__(self, '_data', {'a': 1, 'b': 2})
    def __getattr__(self, name):
        return self._data[name]
    def __delattr__(self, name):
        if name == '_data':
            object.__delattr__(self, name)
        else:
            del self._data[name]
sda = SlottedDelAttr()
print('slots delattr before', sda.a)
del sda.a
err('slots delattr after', lambda: sda.a)

# __slots__ final test
class FinalSlotted:
    __slots__ = ('x', 'y', '_z')
    class_var = 'shared'
    def __init__(self, x, y, z):
        self.x = x
        self.y = y
        self._z = z
    def get_z(self):
        return self._z
    @property
    def z(self):
        return self._z
    @z.setter
    def z(self, value):
        self._z = value
    def method(self):
        return self.x + self.y + self._z
fs = FinalSlotted(1, 2, 3)
print('final slots x', fs.x)
print('final slots y', fs.y)
print('final slots z prop', fs.z)
print('final slots get_z', fs.get_z())
print('final slots method', fs.method())
print('final slots class var', fs.class_var)
print('final slots no dict', hasattr(fs, '__dict__'))
err('final slots new attr', lambda: setattr(fs, 'w', 4))
fs.z = 10
print('final slots z set', fs.z)
print('final slots method2', fs.method())
# more slots tests to reach 120+
class SlottedPoint:
    __slots__ = ('x', 'y', 'z')
    def __init__(self, x, y, z):
        self.x = x
        self.y = y
        self.z = z
    def __repr__(self):
        return f'Point({self.x},{self.y},{self.z})'
    def __eq__(self, other):
        return (self.x, self.y, self.z) == (other.x, other.y, other.z)
    def __hash__(self):
        return hash((self.x, self.y, self.z))
sp1 = SlottedPoint(1, 2, 3)
sp2 = SlottedPoint(1, 2, 3)
sp3 = SlottedPoint(4, 5, 6)
print('slotted point eq', sp1 == sp2)
print('slotted point ne', sp1 == sp3)
print('slotted point hash', hash(sp1) == hash(sp2))
print('slotted point set', len({sp1, sp2, sp3}))
print('slotted point repr', repr(sp1))

class SlottedCounter:
    __slots__ = ('count',)
    def __init__(self):
        self.count = 0
    def increment(self):
        self.count += 1
        return self.count
    def decrement(self):
        self.count -= 1
        return self.count
    def reset(self):
        self.count = 0
sc = SlottedCounter()
print('slotted counter 1', sc.increment())
print('slotted counter 2', sc.increment())
print('slotted counter dec', sc.decrement())
sc.reset()
print('slotted counter reset', sc.count)

class SlottedStack:
    __slots__ = ('_items',)
    def __init__(self):
        self._items = []
    def push(self, x):
        self._items.append(x)
    def pop(self):
        return self._items.pop()
    def peek(self):
        return self._items[-1] if self._items else None
    def __len__(self):
        return len(self._items)
    def __bool__(self):
        return len(self._items) > 0
ss = SlottedStack()
print('slotted stack empty', bool(ss))
ss.push(1)
ss.push(2)
ss.push(3)
print('slotted stack len', len(ss))
print('slotted stack peek', ss.peek())
print('slotted stack pop', ss.pop())
print('slotted stack len2', len(ss))

class SlottedCache:
    __slots__ = ('_data', '_maxsize')
    def __init__(self, maxsize=100):
        self._data = {}
        self._maxsize = maxsize
    def get(self, key, default=None):
        return self._data.get(key, default)
    def set(self, key, value):
        if len(self._data) >= self._maxsize:
            oldest = next(iter(self._data))
            del self._data[oldest]
        self._data[key] = value
    def __contains__(self, key):
        return key in self._data
    def __len__(self):
        return len(self._data)
sc2 = SlottedCache(3)
sc2.set('a', 1)
sc2.set('b', 2)
sc2.set('c', 3)
print('slotted cache len', len(sc2))
print('slotted cache has a', 'a' in sc2)
sc2.set('d', 4)
print('slotted cache len after', len(sc2))
print('slotted cache has a after', 'a' in sc2)

class SlottedObservable:
    __slots__ = ('_observers', '_value')
    def __init__(self):
        self._observers = []
        self._value = None
    def subscribe(self, fn):
        self._observers.append(fn)
    def set(self, value):
        self._value = value
        for fn in self._observers:
            fn(value)
    def get(self):
        return self._value
so = SlottedObservable()
log = []
so.subscribe(lambda v: log.append(f'obs:{v}'))
so.set(42)
print('slotted observable', log)
print('slotted observable get', so.get())

class SlottedBuilder:
    __slots__ = ('_parts',)
    def __init__(self):
        self._parts = []
    def add(self, part):
        self._parts.append(str(part))
        return self
    def build(self):
        return ''.join(self._parts)
sb = SlottedBuilder()
result = sb.add('Hello').add(' ').add('World').add('!').build()
print('slotted builder', result)

class SlottedValidator:
    __slots__ = ('_rules',)
    def __init__(self):
        self._rules = []
    def add_rule(self, fn, msg):
        self._rules.append((fn, msg))
        return self
    def validate(self, value):
        return [msg for fn, msg in self._rules if not fn(value)]
sv = SlottedValidator()
sv.add_rule(lambda x: x > 0, 'positive')
sv.add_rule(lambda x: x < 100, 'less than 100')
print('slotted validator ok', sv.validate(50))
print('slotted validator fail', sv.validate(-5))
print('slotted validator fail2', sv.validate(150))

class SlottedNode:
    __slots__ = ('value', 'next')
    def __init__(self, value, next=None):
        self.value = value
        self.next = next
    def __repr__(self):
        return f'Node({self.value})'
sn1 = SlottedNode(1)
sn2 = SlottedNode(2)
sn3 = SlottedNode(3)
sn1.next = sn2
sn2.next = sn3
print('slotted node chain', sn1.value, sn1.next.value, sn1.next.next.value)

class SlottedTree:
    __slots__ = ('value', 'left', 'right')
    def __init__(self, value):
        self.value = value
        self.left = None
        self.right = None
    def insert(self, value):
        if value < self.value:
            if self.left is None:
                self.left = SlottedTree(value)
            else:
                self.left.insert(value)
        else:
            if self.right is None:
                self.right = SlottedTree(value)
            else:
                self.right.insert(value)
    def inorder(self):
        result = []
        if self.left:
            result.extend(self.left.inorder())
        result.append(self.value)
        if self.right:
            result.extend(self.right.inorder())
        return result
st = SlottedTree(5)
st.insert(3)
st.insert(7)
st.insert(1)
st.insert(9)
print('slotted tree inorder', st.inorder())

class SlottedFinal:
    __slots__ = ('a', 'b', 'c', '_d')
    class_var = 'shared'
    def __init__(self, a, b, c, d):
        self.a = a
        self.b = b
        self.c = c
        self._d = d
    @property
    def d(self):
        return self._d
    @d.setter
    def d(self, value):
        self._d = value
    def sum_all(self):
        return self.a + self.b + self.c + self._d
    def __repr__(self):
        return f'Final({self.a},{self.b},{self.c},{self._d})'
    def __eq__(self, other):
        return (self.a, self.b, self.c, self._d) == (other.a, other.b, other.c, other._d)
sf = SlottedFinal(1, 2, 3, 4)
print('slotted final a', sf.a)
print('slotted final b', sf.b)
print('slotted final c', sf.c)
print('slotted final d', sf.d)
print('slotted final sum', sf.sum_all())
print('slotted final repr', repr(sf))
print('slotted final class var', sf.class_var)
print('slotted final no dict', hasattr(sf, '__dict__'))
sf.d = 10
print('slotted final d set', sf.d)
print('slotted final sum2', sf.sum_all())
sf2 = SlottedFinal(1, 2, 3, 10)
print('slotted final eq', sf == sf2)
err('slotted final new attr', lambda: setattr(sf, 'e', 5))
err('slotted final del attr', lambda: delattr(sf, 'a'))

# final slots tests to reach 120+
class SlottedMatrix:
    __slots__ = ('rows', 'cols', '_data')
    def __init__(self, rows, cols):
        self.rows = rows
        self.cols = cols
        self._data = [[0] * cols for _ in range(rows)]
    def set(self, r, c, v):
        self._data[r][c] = v
    def get(self, r, c):
        return self._data[r][c]
    def __repr__(self):
        return f'Matrix({self.rows}x{self.cols})'
sm = SlottedMatrix(2, 3)
sm.set(0, 0, 1)
sm.set(0, 1, 2)
sm.set(1, 0, 3)
print('slotted matrix 00', sm.get(0, 0))
print('slotted matrix 01', sm.get(0, 1))
print('slotted matrix 10', sm.get(1, 0))
print('slotted matrix repr', repr(sm))

class SlottedQueue:
    __slots__ = ('_items',)
    def __init__(self):
        self._items = []
    def enqueue(self, x):
        self._items.append(x)
    def dequeue(self):
        return self._items.pop(0)
    def __len__(self):
        return len(self._items)
    def __bool__(self):
        return len(self._items) > 0
sq = SlottedQueue()
print('slotted queue empty', bool(sq))
sq.enqueue(1)
sq.enqueue(2)
sq.enqueue(3)
print('slotted queue len', len(sq))
print('slotted queue dequeue', sq.dequeue())
print('slotted queue len2', len(sq))

class SlottedPriorityQueue:
    __slots__ = ('_items',)
    def __init__(self):
        self._items = []
    def push(self, priority, value):
        self._items.append((priority, value))
        self._items.sort(key=lambda x: x[0])
    def pop(self):
        return self._items.pop(0)[1]
    def __len__(self):
        return len(self._items)
spq = SlottedPriorityQueue()
spq.push(3, 'low')
spq.push(1, 'high')
spq.push(2, 'medium')
print('slotted pq pop1', spq.pop())
print('slotted pq pop2', spq.pop())
print('slotted pq pop3', spq.pop())

class SlottedGraph:
    __slots__ = ('_nodes',)
    def __init__(self):
        self._nodes = {}
    def add_node(self, name):
        self._nodes[name] = []
    def add_edge(self, a, b):
        self._nodes[a].append(b)
    def neighbors(self, name):
        return self._nodes.get(name, [])
sg = SlottedGraph()
sg.add_node('A')
sg.add_node('B')
sg.add_node('C')
sg.add_edge('A', 'B')
sg.add_edge('A', 'C')
print('slotted graph A', sg.neighbors('A'))
print('slotted graph B', sg.neighbors('B'))

class SlottedTrie:
    __slots__ = ('children', 'is_end')
    def __init__(self):
        self.children = {}
        self.is_end = False
    def insert(self, word):
        node = self
        for ch in word:
            if ch not in node.children:
                node.children[ch] = SlottedTrie()
            node = node.children[ch]
        node.is_end = True
    def search(self, word):
        node = self
        for ch in word:
            if ch not in node.children:
                return False
            node = node.children[ch]
        return node.is_end
stri = SlottedTrie()
stri.insert('hello')
stri.insert('help')
print('slotted trie hello', stri.search('hello'))
print('slotted trie help', stri.search('help'))
print('slotted trie hell', stri.search('hell'))

class SlottedUnionFind:
    __slots__ = ('parent',)
    def __init__(self, n):
        self.parent = list(range(n))
    def find(self, x):
        if self.parent[x] != x:
            self.parent[x] = self.find(self.parent[x])
        return self.parent[x]
    def union(self, x, y):
        px, py = self.find(x), self.find(y)
        if px != py:
            self.parent[px] = py
    def connected(self, x, y):
        return self.find(x) == self.find(y)
suf = SlottedUnionFind(5)
suf.union(0, 1)
suf.union(1, 2)
suf.union(3, 4)
print('slotted uf 0-2', suf.connected(0, 2))
print('slotted uf 0-3', suf.connected(0, 3))
print('slotted uf 3-4', suf.connected(3, 4))

class SlottedMinHeap:
    __slots__ = ('heap',)
    def __init__(self):
        self.heap = []
    def push(self, val):
        self.heap.append(val)
        idx = len(self.heap) - 1
        while idx > 0:
            parent = (idx - 1) // 2
            if self.heap[idx] < self.heap[parent]:
                self.heap[idx], self.heap[parent] = self.heap[parent], self.heap[idx]
                idx = parent
            else:
                break
    def pop(self):
        if not self.heap:
            return None
        self.heap[0], self.heap[-1] = self.heap[-1], self.heap[0]
        result = self.heap.pop()
        idx = 0
        n = len(self.heap)
        while True:
            smallest = idx
            left = 2 * idx + 1
            right = 2 * idx + 2
            if left < n and self.heap[left] < self.heap[smallest]:
                smallest = left
            if right < n and self.heap[right] < self.heap[smallest]:
                smallest = right
            if smallest == idx:
                break
            self.heap[idx], self.heap[smallest] = self.heap[smallest], self.heap[idx]
            idx = smallest
        return result
    def __len__(self):
        return len(self.heap)
smh = SlottedMinHeap()
smh.push(5)
smh.push(3)
smh.push(7)
smh.push(1)
print('slotted heap pop1', smh.pop())
print('slotted heap pop2', smh.pop())
print('slotted heap pop3', smh.pop())
print('slotted heap pop4', smh.pop())

class SlottedCircularBuffer:
    __slots__ = ('capacity', 'buffer', 'head', 'tail', 'size')
    def __init__(self, capacity):
        self.capacity = capacity
        self.buffer = [None] * capacity
        self.head = 0
        self.tail = 0
        self.size = 0
    def push(self, val):
        self.buffer[self.tail] = val
        self.tail = (self.tail + 1) % self.capacity
        if self.size < self.capacity:
            self.size += 1
        else:
            self.head = (self.head + 1) % self.capacity
    def pop(self):
        if self.size == 0:
            return None
        val = self.buffer[self.head]
        self.head = (self.head + 1) % self.capacity
        self.size -= 1
        return val
    def __len__(self):
        return self.size
scb = SlottedCircularBuffer(3)
scb.push(1)
scb.push(2)
scb.push(3)
scb.push(4)
print('slotted cb len', len(scb))
print('slotted cb pop1', scb.pop())
print('slotted cb pop2', scb.pop())
print('slotted cb pop3', scb.pop())

class SlottedLRUCache:
    __slots__ = ('capacity', 'cache', 'order')
    def __init__(self, capacity):
        self.capacity = capacity
        self.cache = {}
        self.order = []
    def get(self, key):
        if key in self.cache:
            self.order.remove(key)
            self.order.append(key)
            return self.cache[key]
        return None
    def put(self, key, value):
        if key in self.cache:
            self.order.remove(key)
        elif len(self.cache) >= self.capacity:
            oldest = self.order.pop(0)
            del self.cache[oldest]
        self.cache[key] = value
        self.order.append(key)
slru = SlottedLRUCache(2)
slru.put('a', 1)
slru.put('b', 2)
print('slotted lru get a', slru.get('a'))
slru.put('c', 3)
print('slotted lru get b', slru.get('b'))
print('slotted lru get c', slru.get('c'))

class SlottedBloomFilter:
    __slots__ = ('size', 'hash_count', 'bits')
    def __init__(self, size, hash_count):
        self.size = size
        self.hash_count = hash_count
        self.bits = [False] * size
    def _hashes(self, item):
        h1 = hash(item) % self.size
        h2 = hash(str(item)) % self.size
        return [(h1 + i * h2) % self.size for i in range(self.hash_count)]
    def add(self, item):
        for h in self._hashes(item):
            self.bits[h] = True
    def contains(self, item):
        return all(self.bits[h] for h in self._hashes(item))
sbf = SlottedBloomFilter(100, 3)
sbf.add('hello')
sbf.add('world')
print('slotted bf hello', sbf.contains('hello'))
print('slotted bf world', sbf.contains('world'))
print('slotted bf test', sbf.contains('test'))

class SlottedFinalFinal:
    __slots__ = ('x', 'y', 'z')
    '''A final slotted class for testing.'''
    class_value = 42
    def __init__(self, x, y, z):
        self.x = x
        self.y = y
        self.z = z
    def sum(self):
        return self.x + self.y + self.z
    def product(self):
        return self.x * self.y * self.z
    @classmethod
    def class_method(cls):
        return cls.class_value
    @staticmethod
    def static_method():
        return 'static'
    @property
    def total(self):
        return self.sum()
    def __repr__(self):
        return f'SFF({self.x},{self.y},{self.z})'
    def __eq__(self, other):
        return (self.x, self.y, self.z) == (other.x, other.y, other.z)
    def __hash__(self):
        return hash((self.x, self.y, self.z))
sff = SlottedFinalFinal(2, 3, 4)
print('sff sum', sff.sum())
print('sff product', sff.product())
print('sff class method', SlottedFinalFinal.class_method())
print('sff static', SlottedFinalFinal.static_method())
print('sff total', sff.total)
print('sff repr', repr(sff))
print('sff doc', SlottedFinalFinal.__doc__)
print('sff class value', sff.class_value)
print('sff no dict', hasattr(sff, '__dict__'))
print('sff slots', SlottedFinalFinal.__slots__)
sff2 = SlottedFinalFinal(2, 3, 4)
print('sff eq', sff == sff2)
print('sff hash', hash(sff) == hash(sff2))
print('sff set len', len({sff, sff2}))
err('sff new attr', lambda: setattr(sff, 'w', 1))
err('sff del attr', lambda: delattr(sff, 'x'))
