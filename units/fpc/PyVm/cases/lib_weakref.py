import weakref
print('weakref name', weakref.__name__)
print('weakref ref', weakref.ref)
print('weakref proxy', weakref.proxy)
print('weakref ReferenceType', weakref.ReferenceType)
print('weakref ProxyType', weakref.ProxyType)
print('weakref CallableProxyType', weakref.CallableProxyType)
print('weakref getweakrefcount', hasattr(weakref, 'getweakrefcount'))
print('weakref getweakrefs', hasattr(weakref, 'getweakrefs'))
print('weakref finalize', hasattr(weakref, 'finalize'))
print('weakref WeakMethod', hasattr(weakref, 'WeakMethod'))
print('weakref WeakSet', hasattr(weakref, 'WeakSet'))
print('weakref WeakKeyDictionary', hasattr(weakref, 'WeakKeyDictionary'))
print('weakref WeakValueDictionary', hasattr(weakref, 'WeakValueDictionary'))
class W:
    pass
w = W()
r = weakref.ref(w)
print('weakref ref call', r() is w)
print('weakref ref hash', hash(r) == hash(w))
print('weakref ref eq', r == w)
print('weakref getweakrefcount', weakref.getweakrefcount(w))
print('weakref getweakrefs len', len(weakref.getweakrefs(w)))
del w
print('weakref ref dead', r() is None)
class C:
    def method(self):
        pass
c = C()
wm = weakref.WeakMethod(c.method)
print('weakref WeakMethod call', wm() is not None)
print('weakref WeakMethod self', wm().__self__ is c)
del c
print('weakref WeakMethod dead', wm() is None)
ws = weakref.WeakSet()
class S:
    pass
s1 = S()
ws.add(s1)
print('weakref WeakSet len', len(ws))
print('weakref WeakSet contains', s1 in ws)
del s1
import gc
gc.collect()
print('weakref WeakSet after del', len(ws))
