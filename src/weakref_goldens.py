"""Generate units/fpc/Weakref/weakref_goldens.inc from real CPython 3.12.

    LIB=<Lib of the 3.12 branch> python3.12 src/weakref_goldens.py

netscript.py explains the steps. They work on objects, references and
containers with names; units/fpc/Weakref/test_Weakref.pas has the same."""

import re
import sys

import netscript

weakref = netscript.module('weakref')


class TNode:
    def __init__(self, name):
        self.name = name

    def hello(self):
        return 'hello ' + self.name

    def bye(self):
        return 'bye ' + self.name


class TValue(TNode):
    """equal when the names have the same first letter"""
    def __eq__(self, other):
        return isinstance(other, TValue) and self.name[0] == other.name[0]

    def __hash__(self):
        return ord(self.name[0])


class TDying(TNode):
    runner = None

    def __del__(self):
        print('__del__', self.name, self.runner.alive(self.name))


KINDS = {'node': TNode, 'value': TValue, 'dying': TDying}


def unraisable(u):
    print('unraisable %s: %s' % (type(u.exc_value).__name__, u.exc_value))


sys.unraisablehook = unraisable
sys.excepthook = lambda t, e, tb: print('unraisable %s: %s' % (t.__name__, e))


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__('')
        self.objs = {}
        self.refs = {}
        self.boxes = {}
        self.fins = {}

    def run(self, line):
        return re.sub('0x[0-9a-fA-F]+', '<address>', super().run(line))

    def close(self):
        for d in self.fins, self.refs, self.boxes, self.objs:
            for k in list(d):
                del d[k]

    def alive(self, name):
        """whether the reference with the name of the object is alive"""
        r = self.refs.get('r' + name)
        return r is not None and r() is not None

    def callback(self, what):
        """label, or boom, or kill:object, or drop:reference, or
        new:object"""
        if not what:
            return None

        def called(ref):
            verb, _, arg = what.partition(':')
            print(what, 'proxy' if type(ref) in weakref.ProxyTypes else
                  ref() is None)
            if verb == 'boom':
                raise ValueError('boom')
            if verb == 'kill':
                self.objs.pop(arg, None)
            if verb == 'drop':
                self.refs.pop(arg, None)
        return called

    def name(self, obj):
        return 'None' if obj is None else obj.name

    def names(self, objs):
        return ' '.join(self.name(o) for o in objs)

    # ---- objects and references

    def do_new(self, name, kind='node'):
        obj = KINDS[kind](name)
        obj.runner = self
        self.objs[name] = obj

    def do_del(self, name):
        del self.objs[name]

    def obj(self, name):
        return self.objs.get(name)

    def do_ref(self, r, obj, cb=''):
        self.refs[r] = weakref.ref(self.obj(obj), self.callback(cb))

    def do_proxy(self, r, obj, cb=''):
        self.refs[r] = weakref.proxy(self.obj(obj), self.callback(cb))

    def do_method(self, r, obj, name, cb=''):
        self.refs[r] = weakref.WeakMethod(
            getattr(self.obj(obj), name), self.callback(cb))

    def do_drop(self, r):
        del self.refs[r]

    def do_call(self, r):
        return self.name(self.refs[r]())

    def do_mcall(self, r):
        m = self.refs[r]()
        return 'None' if m is None else m()

    def do_target(self, r):
        return self.refs[r].name

    def do_repr(self, r):
        return repr(self.refs[r])

    def do_same(self, a, b):
        return self.refs[a] is self.refs[b]

    def do_eq(self, a, b):
        return self.refs[a] == self.refs[b]

    def do_hash(self, r):
        hash(self.refs[r])

    def do_samehash(self, a, b):
        return hash(self.refs[a]) == hash(self.refs[b])

    def do_count(self, obj):
        return weakref.getweakrefcount(self.obj(obj))

    def do_refs(self, obj):
        """the references to an object, in their order"""
        res = []
        for r in weakref.getweakrefs(self.obj(obj)):
            res.append(' '.join(k for k in sorted(self.refs)
                                if self.refs[k] is r))
        return ', '.join(res)

    def do_hascallback(self, r):
        return self.refs[r].__callback__ is not None

    # ---- containers

    def do_keydict(self, d, other=''):
        self.boxes[d] = weakref.WeakKeyDictionary(self.boxes.get(other))

    def do_valuedict(self, d, other=''):
        self.boxes[d] = weakref.WeakValueDictionary(self.boxes.get(other, ()))

    def do_set(self, d, *objs):
        self.boxes[d] = weakref.WeakSet([self.obj(o) for o in objs])

    def do_dropbox(self, d):
        del self.boxes[d]

    def do_len(self, d):
        return len(self.boxes[d])

    def do_k(self, d, verb, *a):
        """a verb of a WeakKeyDictionary"""
        d = self.boxes[d]
        o = self.obj(a[0]) if a else None
        if verb == 'put':
            d[o] = a[1]
        elif verb == 'at':
            return d[o]
        elif verb == 'get':
            return d.get(o, 'default')
        elif verb == 'in':
            return o in d
        elif verb == 'del':
            del d[o]
        elif verb == 'pop':
            return d.pop(o)
        elif verb == 'popd':
            return d.pop(o, 'default')
        elif verb == 'popitem':
            o, v = d.popitem()
            return '%s %s' % (o.name, v)
        elif verb == 'setdefault':
            return d.setdefault(o, a[1])
        elif verb == 'update':
            d.update(self.boxes[a[0]])
        elif verb == 'clear':
            d.clear()
        elif verb == 'keys':
            return self.names(d.keys())
        elif verb == 'values':
            return ' '.join(d.values())
        elif verb == 'items':
            return ' '.join('%s=%s' % (k.name, v) for k, v in d.items())
        elif verb == 'keyrefs':
            return self.names(r() for r in d.keyrefs())
        elif verb == 'copy':
            self.boxes[a[0]] = d.copy()
        else:
            raise AssertionError(verb)

    def do_v(self, d, verb, *a):
        """a verb of a WeakValueDictionary"""
        d = self.boxes[d]
        k = a[0] if a else None
        o = self.obj(a[1]) if len(a) > 1 else None
        if verb == 'put':
            d[k] = o
        elif verb == 'at':
            return self.name(d[k])
        elif verb == 'get':
            return self.name(d.get(k))
        elif verb == 'getd':
            return self.name(d.get(k, o))
        elif verb == 'in':
            return k in d
        elif verb == 'del':
            del d[k]
        elif verb == 'pop':
            return self.name(d.pop(k))
        elif verb == 'popd':
            return self.name(d.pop(k, o))
        elif verb == 'popitem':
            k, o = d.popitem()
            return '%s %s' % (k, o.name)
        elif verb == 'setdefault':
            return self.name(d.setdefault(k, o))
        elif verb == 'update':
            d.update(self.boxes[k])
        elif verb == 'clear':
            d.clear()
        elif verb == 'keys':
            return ' '.join(d.keys())
        elif verb == 'values':
            return self.names(d.values())
        elif verb == 'valuerefs':
            return self.names(r() for r in d.valuerefs())
        elif verb == 'copy':
            self.boxes[k] = d.copy()
        else:
            raise AssertionError(verb)

    def do_s(self, s, verb, *a):
        """a verb of a WeakSet; the answers are sorted"""
        s = self.boxes[s]
        o = self.obj(a[0]) if a else None
        other = [self.obj(x) for x in a]

        def show(r):
            return ' '.join(sorted(x.name for x in r))
        if verb == 'add':
            s.add(o)
        elif verb == 'in':
            return o in s
        elif verb == 'remove':
            s.remove(o)
        elif verb == 'discard':
            s.discard(o)
        elif verb == 'pop':
            return s.pop().name
        elif verb == 'clear':
            s.clear()
        elif verb == 'show':
            return show(s)
        elif verb == 'copy':
            self.boxes[a[0]] = s.copy()
        elif verb == 'eq':
            return s == self.boxes[a[0]]
        elif verb == 'repr':
            return repr(s)
        elif verb.endswith('update'):
            getattr(s, verb)(other)
        elif verb.startswith('is'):
            return getattr(s, verb)(other)
        else:
            return show(getattr(s, verb)(other))

    def do_loop(self, d, *kills):
        """goes over a container; at each step the next object is deleted"""
        box, kills, out = self.boxes[d], list(kills), []
        for x in box:
            out.append(x if isinstance(x, str) else x.name)
            if kills:
                k = kills.pop(0)
                if k:
                    del self.objs[k]
        x = None
        return ' '.join(out)

    # ---- finalize

    def do_finalize(self, f, obj, what):
        def called(data):
            print('finalize', data)
            verb, _, arg = data.partition(':')
            if verb == 'boom':
                raise ValueError('boom')
            if verb == 'kill':
                self.objs.pop(arg, None)
            if verb == 'new':
                weakref.finalize(self.obj(arg), called, 'late')
        self.fins[f] = weakref.finalize(self.obj(obj), called, what)

    def do_f(self, f, verb, value=''):
        name, f = f, self.fins[f]
        if verb == 'call':
            alive = f.alive
            f()
            return alive
        if verb == 'alive':
            return f.alive
        if verb in ('peek', 'detach'):
            r = getattr(f, verb)()
            return '%s %s' % (r[0].name, r[2][0]) if r else 'None'
        if verb == 'atexit':
            if value:
                f.atexit = value == '1'
            return f.atexit
        if verb == 'repr':
            return repr(f)
        if verb == 'drop':
            del self.fins[name]

    def do_exit(self):
        weakref.finalize._exitfunc()


SCRIPT = r'''
= References
new|a
ref|r|a
call|r
repr|r
hascallback|r
del|a
call|r
repr|r
hascallback|r
end
new|a
ref|r|a
ref|s|a
same|r|s
eq|r|s
count|a
ref|t|a|t
ref|u|a|u
same|t|u
same|r|t
eq|r|t
hascallback|t
count|a
refs|a
drop|r
count|a
drop|s
count|a
ref|r|a
refs|a
del|a
call|t
hascallback|t
eq|r|r
eq|r|t
end
ref|r|none
proxy|p|none
count|none
refs|none
= Order of the callbacks
new|a
ref|r1|a|1
ref|r2|a|2
proxy|p1|a|p1
ref|r|a
ref|r3|a|3
proxy|p|a
proxy|p2|a|p2
ref|r4|a|4
refs|a
count|a
drop|r2
del|a
end
new|a|dying
ref|ra|a|cb
del|a
end
= Callbacks that do something
new|a
new|b
ref|r1|a|1
ref|r2|a|boom
ref|r3|a|3
del|a
end
new|a
new|b
ref|ra|a|kill:b
ref|rb|b|kill:c
del|a
call|rb
end
new|a
ref|r1|a|1
ref|r2|a|drop:r1
del|a
end
new|a
ref|r1|a|drop:r1
del|a
end
new|a
ref|r1|a|1
drop|r1
del|a
end
= Hash and equality
new|a1|value
new|a2|value
new|b|value
new|n
ref|r1|a1
ref|r2|a2
ref|r3|b
ref|r4|n
ref|r5|a1|x
eq|r1|r2
eq|r1|r3
eq|r1|r4
eq|r1|r5
samehash|r1|r2
del|a1
hash|r1
samehash|r1|r2
eq|r1|r2
eq|r1|r5
eq|r1|r1
del|b
hash|r3
end
= Proxies
new|a
proxy|p|a
target|p
proxy|q|a
same|p|q
eq|p|q
ref|z|a
eq|p|z
eq|z|p
drop|z
proxy|s|a|s
same|p|s
repr|p
hash|p
count|a
refs|a
ref|r|a
refs|a
del|a
target|p
repr|p
eq|p|q
end
= Methods
new|a|value
new|a2|value
new|n
method|m|a|hello
method|m2|a|hello
method|m3|a|bye
method|m4|a2|hello
method|m5|n|hello|cb
same|m|m2
eq|m|m2
eq|m|m3
eq|m|m4
eq|m|m5
ref|z|a
eq|m|z
eq|z|m
samehash|m|m2
mcall|m
mcall|m3
mcall|m5
del|a
mcall|m
eq|m|m2
eq|m|m
del|n
mcall|m5
end
= Key dictionary
new|a
new|b
new|c
keydict|d
len|d
k|d|put|a|1
k|d|put|b|2
k|d|put|c|3
k|d|put|a|4
len|d
k|d|items
k|d|keys
k|d|values
k|d|keyrefs
k|d|at|a
k|d|get|b
k|d|in|a
k|d|in|none
k|d|get|none
k|d|at|none
k|d|put|none|1
new|x
k|d|at|x
k|d|get|x
k|d|in|x
k|d|del|x
k|d|pop|x
k|d|popd|x
k|d|setdefault|x|9
k|d|setdefault|x|8
del|b
len|d
k|d|items
k|d|copy|e
k|e|items
k|e|pop|a
k|e|popd|c
k|e|items
k|e|popitem
k|e|popitem
k|d|items
k|e|update|d
k|e|items
k|d|popitem
k|d|del|a
k|d|items
k|d|clear
len|d
k|e|items
keydict|f|e
del|a
k|f|items
dropbox|f
del|c
del|x
len|e
end
= Equal keys
new|a1|value
new|a2|value
keydict|d
k|d|put|a1|1
k|d|put|a2|2
k|d|items
k|d|at|a1
del|a2
k|d|items
new|a2|value
k|d|at|a2
del|a1
k|d|items
len|d
end
= Value dictionary
new|a
new|b
new|c
valuedict|d
v|d|put|x|a
v|d|put|y|b
v|d|put|z|c
v|d|put|w|a
len|d
v|d|keys
v|d|values
v|d|valuerefs
v|d|at|x
v|d|at|nope
v|d|get|x
v|d|get|nope
v|d|getd|nope|a
v|d|in|x
v|d|in|nope
v|d|put|n|none
v|d|setdefault|x|b
v|d|setdefault|v|b
v|d|setdefault|u|none
v|d|keys
del|b
v|d|keys
len|d
v|d|at|y
v|d|in|y
v|d|del|y
v|d|pop|y
v|d|popd|y|a
v|d|popd|y|none
v|d|put|z|a
v|d|values
del|c
v|d|keys
v|d|copy|e
v|e|pop|x
v|e|keys
v|e|popitem
v|e|popitem
v|e|popitem
v|e|update|d
v|e|keys
v|d|del|x
v|d|clear
len|d
valuedict|f|e
v|f|keys
del|a
len|f
len|e
end
= Sets
new|a
new|b
new|c
new|d
set|s|a|b|a
len|s
s|s|show
s|s|in|a
s|s|in|c
s|s|in|none
s|s|add|c
s|s|add|none
s|s|show
s|s|remove|d
s|s|remove|none
s|s|discard|d
s|s|remove|c
s|s|discard|b
s|s|show
s|s|add|b
s|s|copy|t
s|s|eq|t
s|t|add|c
s|s|eq|t
s|s|union|c|d
s|s|intersection|b|c|d
s|s|difference|b|c
s|s|symmetric_difference|b|c|c
s|s|issubset|a|b|c
s|s|issubset|a
s|s|issuperset|a
s|s|issuperset|a|d
s|s|isdisjoint|c|d
s|s|isdisjoint|b|c
s|s|update|c|d
s|s|show
s|s|difference_update|a
s|s|show
s|s|intersection_update|b|c|a
s|s|show
s|s|symmetric_difference_update|b|a|d
s|s|show
del|a
s|s|show
len|s
s|t|show
s|t|clear
len|t
s|t|repr
s|t|pop
s|t|add|b
s|t|repr
s|t|pop
s|t|show
end
new|a1|value
new|a2|value
new|b|value
set|s|a1|a2|b
s|s|show
s|s|in|a2
s|s|remove|a2
s|s|show
end
= Objects that die during a loop
new|a
new|b
new|c
new|d
keydict|k
k|k|put|a|1
k|k|put|b|2
k|k|put|c|3
k|k|put|d|4
set|s|a|b|c|d
loop|k|b|
len|k
loop|k||a
k|k|items
loop|k
end
new|a
new|b
new|c
valuedict|k
v|k|put|1|a
v|k|put|2|b
v|k|put|3|c
loop|k|b
v|k|keys
loop|k
end
new|a
new|b
set|s|a
loop|s|a
loop|s
end
= Finalizers
new|a
finalize|f|a|one
f|f|alive
f|f|peek
f|f|repr
f|f|atexit
count|a
del|a
f|f|alive
f|f|peek
f|f|detach
f|f|repr
f|f|atexit
f|f|call
end
new|a
finalize|f|a|one
finalize|g|a|two
finalize|h|a|three
f|f|drop
f|g|detach
f|g|alive
f|h|call
f|h|call
del|a
end
new|a
new|b
finalize|f|a|kill:b
finalize|g|b|boom
finalize|h|b|last
f|g|call
del|a
end
finalize|f|none|x
end
= At exit
new|a
new|b
new|c
finalize|f1|a|1
finalize|f2|b|2
finalize|f3|a|boom
finalize|f4|c|new:a
finalize|f5|c|no
f|f5|atexit|0
f|f5|atexit
f|f2|atexit
exit
f|f1|alive
f|f5|alive
f|f5|call
finalize|g|a|after
del|a
end
'''

if __name__ == '__main__':
    netscript.generate('Weakref', Runner(), SCRIPT)
