"""Generate units/fpc/Gc/gc_goldens.inc from real CPython 3.12.

    LIB=<Lib of the 3.12 branch> python3.12 src/gc_goldens.py

netscript.py explains the steps. They build graphs of nodes that have names;
units/fpc/Gc/test_Gc.pas has the same. Everything else in the interpreter is
frozen first, so that the generations have the nodes only."""

import gc
import re
import sys
import weakref

import _testcapi

import netscript

RUNNER = None


class Node:
    __slots__ = ('a', 'b', 'c', 'name', 'ref', '__weakref__')


class Printer(Node):
    """prints in __del__, with the name of a when it is there"""
    __slots__ = ()

    def __del__(self):
        a = getattr(self, 'a', None)
        print('__del__', self.name, a.name if a else 'None')


class Phoenix(Node):
    """comes back when it dies, for the first time"""
    __slots__ = ()

    def __del__(self):
        print('back', self.name)
        RUNNER.objs[self.name] = self


class Breaker(Node):
    __slots__ = ()

    def __del__(self):
        self.a = self.b = self.c = None
        print('broken', self.name)


class Failing(Node):
    __slots__ = ()

    def __del__(self):
        raise ValueError('boom')


@_testcapi.with_tp_del
class Stubborn(Node):
    __slots__ = ()

    def __tp_del__(self):
        pass


KINDS = {'node': Node, 'printer': Printer, 'phoenix': Phoenix,
         'breaker': Breaker, 'failing': Failing, 'stubborn': Stubborn}


def unraisable(u):
    print('unraisable %s: %s' % (type(u.exc_value).__name__, u.exc_value))


sys.unraisablehook = unraisable


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__('')
        self.objs = {}
        self.refs = {}
        self.base = None
        self.called = []

    def run(self, line):
        out = super().run(line)
        out = re.sub(r'<(\w+\.)*(\w+) 0x[0-9a-f]+>', r'<\2>', out)
        out = re.sub(r'\d\.\d{4}s', '<time>', out)
        return re.sub('(generation:)( \\d+)+', r'\1 <size>', out)

    def close(self):
        gc.set_debug(0)
        gc.callbacks.clear()
        gc.garbage.clear()
        self.refs.clear()
        nodes = [o for o in gc.get_objects() if isinstance(o, Node)]
        for o in nodes:
            o.a = o.b = o.c = o.ref = None
        o = None
        while nodes:
            nodes.pop()
        while self.objs:
            self.objs.clear()
        self.called.clear()
        gc.collect()
        gc.garbage.clear()
        self.base = None

    def names(self, objs):
        return ' '.join(o.name for o in objs if isinstance(o, Node))

    def do_new(self, *names):
        for n in names:
            name, _, kind = n.partition(':')
            o = KINDS[kind or 'node']()
            o.name = name
            o.a = o.b = o.c = o.ref = None
            self.objs[name] = o

    def do_link(self, *links):
        """x.slot=y"""
        for link in links:
            left, y = link.split('=')
            x, slot = left.split('.')
            setattr(self.objs[x], slot, self.objs.get(y))

    def do_del(self, *names):
        for n in names:
            del self.objs[n]

    def do_collect(self, gen='2'):
        return gc.collect(int(gen))

    def do_objects(self, gen=''):
        return self.names(gc.get_objects(int(gen)) if gen
                          else gc.get_objects())

    def do_alive(self):
        return ' '.join(self.objs)

    def do_referrers(self, *names):
        return self.names(gc.get_referrers(*[self.objs[n] for n in names]))

    def do_referents(self, *names):
        return self.names(gc.get_referents(*[self.objs[n] for n in names]))

    def do_tracked(self, name):
        return gc.is_tracked(self.objs[name])

    def do_finalized(self, name):
        return gc.is_finalized(self.objs[name])

    def do_garbage(self):
        return self.names(gc.garbage)

    def do_cleargarbage(self):
        gc.garbage.clear()

    def do_debug(self, flags=''):
        if flags:
            gc.set_debug(int(flags))
        return gc.get_debug()

    def do_threshold(self, *a):
        if a:
            gc.set_threshold(*map(int, a))
        return ' '.join(map(str, gc.get_threshold()))

    def do_enable(self, value=''):
        if value == '1':
            gc.enable()
        elif value == '0':
            gc.disable()
        return gc.isenabled()

    def do_stats(self):
        """since the last time"""
        now = [tuple(s.values()) for s in gc.get_stats()]
        old, self.base = self.base or now, now
        return ' '.join(str(n - o) for a, b in zip(now, old)
                        for n, o in zip(a, b))

    def do_freeze(self):
        before = gc.get_freeze_count()
        gc.freeze()
        return gc.get_freeze_count() - before > 0


    def do_callbacks(self, *what):
        """log, boom, remove (itself), or nothing"""
        gc.callbacks.clear()
        for w in what:
            gc.callbacks.append(getattr(self, w))

    def log(self, phase, info):
        print(phase, *info.values())

    def boom(self, phase, info):
        print('boom', phase)
        raise ValueError('boom')

    def remove(self, phase, info):
        print('remove', phase)
        gc.callbacks.remove(self.remove)

    def do_weak(self, r, name, what='', holder=''):
        """a weak reference; when holder has it nobody else does"""
        def called(ref):
            print('callback', what, ref() is None)
            if what == 'drop':
                del self.refs[r]
        # functions are garbage too, if only the reference has them
        self.called.append(called)
        ref = weakref.ref(self.objs[name], called if what else None)
        if holder:
            self.objs[holder].ref = ref
        else:
            self.refs[r] = ref

    def do_call(self, r):
        o = self.refs[r]()
        return o.name if o else 'None'

    def do_finalize(self, name, what):
        weakref.finalize(self.objs[name], print, 'finalize', what)

    def do_chain(self, n, kind, cyclic=''):
        """n nodes, each with the next one"""
        first = o = KINDS[kind]()
        o.name = 'n0'
        for i in range(1, int(n)):
            p = o
            o = KINDS[kind]()
            o.name = 'n%d' % i
            p.a = o
        if cyclic:
            o.a = first
        self.objs['chain'] = first

    def do_random(self, n, links, seed, kinds='node'):
        """a graph of n nodes, some of which are kept"""
        x = int(seed)

        def rnd(m):
            nonlocal x
            x = (x * 1103515245 + 12345) % 2147483648
            return (x >> 8) % m
        kinds = kinds.split(',')
        nodes = []
        for i in range(int(n)):
            o = KINDS[kinds[i % len(kinds)]]()
            o.name = 'n%d' % i
            nodes.append(o)
        for i in range(int(links)):
            o = nodes[rnd(len(nodes))]
            setattr(o, 'abc'[rnd(3)], nodes[rnd(len(nodes))])
        for i in range(int(n) // 8):
            o = nodes[rnd(len(nodes))]
            self.objs[o.name] = o
        o = None
        while nodes:
            nodes.pop()

    def do_auto(self, n, cyclic, keep, *threshold):
        """creates n nodes with automatic collection"""
        n = int(n)
        cyclic = cyclic == '1'
        keep = keep == '1'
        threshold = [int(t) for t in threshold]
        kept = [None] * n
        old = gc.get_threshold()
        log = []

        # neither this nor the loop may allocate anything with a gc head
        def called(phase, info):
            log.append(phase)
            log.append(info['generation'])
            log.append(info['collected'])
        gc.callbacks.append(called)
        gc.collect()
        gc.freeze()
        gc.collect()
        gc.set_threshold(*threshold)
        gc.collect(0)
        gc.collect(0)
        gc.collect(0)
        log.clear()
        gc.enable()
        for i in range(n):
            o = Node()
            if cyclic:
                o.a = o
            if keep:
                kept[i] = o
        gc.disable()
        gc.callbacks.clear()
        gc.set_threshold(*old)
        return ' '.join(map(str, log))


SCRIPT = r'''
= Collections
stats
new|a|b
link|a.a=b|b.a=a
collect
del|a
collect
del|b
objects
collect
objects
stats
collect
stats
end
new|a
link|a.a=a
del|a
collect|0
end
new|a|b|c
link|a.a=b|b.b=a|c.c=a
del|a|b
collect
objects
del|c
collect
end
collect|-1
collect|3
collect|0
collect|1
collect|2
stats
end
= Generations
stats
new|a|b|c
objects|0
objects|1
objects|2
collect|0
objects|0
objects|1
new|d
objects
collect|0
objects|1
objects|2
new|e
collect|1
objects|1
objects|2
objects|0
objects
objects|3
objects|-1
objects|-2
link|a.a=b|b.a=a|c.a=c
del|a|b|c
collect|0
collect|1
collect|2
objects
stats
end
new|a
collect|0
new|b
link|a.a=b|b.a=a
del|a|b
collect|0
objects|0
objects|1
collect|1
end
= Order after a scan
new|a|b|c|d|e
link|b.a=a|c.a=b|d.a=c|e.a=d
del|a|b|c|d
objects
collect
objects
collect
objects
del|e
objects
end
new|a|b|c|d|e|f
link|a.a=f|a.b=e|a.c=d|c.c=b|d.a=b
del|b|c|d|e|f
collect
objects
referents|a
end
= Referents and referrers
new|a|b|c|d
link|a.a=b|a.b=c|a.c=b|c.a=a|b.b=b
referents|a
referents|b
referents|c
referents|d
referents|a|c
referents
referrers|a
referrers|b
referrers|c
referrers|d
referrers|a|c
referrers
collect
referrers|a
referrers|b
tracked|a
finalized|a
end
= __del__
new|a:printer|b:printer
link|a.a=b
finalized|a
del|a
del|b
end
new|a:printer|b:printer|c|d:printer
link|a.a=b|b.a=c|c.a=a|b.b=d
del|a|b|c|d
collect
objects
end
new|a:breaker|b
link|a.a=b|b.a=a
del|a|b
collect
objects
end
new|a:breaker|b:breaker|c:printer
link|a.a=b|b.a=c|c.a=a
del|a|b|c
collect
objects
end
new|a:failing|b
link|a.a=b|b.a=a
del|a|b
collect
objects
new|c:failing
del|c
end
= Coming back
new|p:phoenix
del|p
alive
objects
finalized|p
del|p
alive
objects
end
new|p:phoenix|q|r
link|p.a=q|q.a=p|r.a=r
collect
del|p|q|r
collect
alive
objects
finalized|p
finalized|q
referents|p
referents|q
collect
del|p
collect
alive
objects
end
new|p:phoenix|q:printer|r
link|p.a=q|q.a=r|r.a=q
del|q|r
del|p
alive
del|p
objects
collect
end
new|a:printer|p:phoenix|z:printer
link|a.a=z|z.a=a|z.b=p|p.b=a
del|a|z|p
collect
alive
objects
del|p
collect
end
= Uncollectable
stats
new|a:stubborn|b|c|d
link|a.a=b|b.a=a|b.b=c|d.a=d|d.b=a
del|a|b|c|d
collect
garbage
objects
stats
collect
garbage
cleargarbage
collect
garbage
end
new|a:stubborn
del|a
collect
garbage
end
= Debugging
debug
debug|2
new|a|b
link|a.a=b|b.a=a
del|a|b
collect
debug|4
new|a|b
link|a.a=b|b.a=a
del|a|b
collect
new|a:stubborn|b
link|a.a=b|b.a=a
del|a|b
collect
end
debug|1
new|a|b
link|a.a=b|b.a=a
collect|0
new|c
collect|1
del|a|b
collect
end
debug|32
new|a|b
link|a.a=b|b.a=a
del|a|b
collect
garbage
objects
collect
cleargarbage
debug|0
collect
objects
end
debug|38
new|a:stubborn|b|c
link|a.a=b|b.a=a|c.a=c
del|a|b|c
collect
garbage
debug
end
= Callbacks
callbacks|log
new|a|b
link|a.a=b|b.a=a
del|a|b
collect
collect|0
collect|1
new|a:stubborn|b
link|a.a=b|b.a=a
del|a|b
collect
callbacks|log|boom|log
collect|1
callbacks|remove|log
collect|1
collect|1
callbacks|boom|remove|log
collect
callbacks
collect
end
callbacks|log
collect|5
end
= Weak references
new|a|b
link|a.a=b|b.a=a
weak|r|a
weak|s|b|cb
call|r
del|a|b
collect|1
call|r
call|s
end
new|a:printer|b
link|a.a=b|b.a=a
weak|r|a|one
weak|s|a|two
weak|t|b|three
del|a|b
collect
end
new|a|b
link|a.a=b|b.a=a
weak|r|a|drop
del|a|b
collect
end
new|a|b|c
link|a.a=b|b.a=a|c.a=c
weak|r|a|inside|b
del|a|b|c
collect
end
new|a|b
link|a.a=b|b.a=a
weak|r|a|outside|b
weak|r|b||a
del|a|b
collect
end
new|a|b|c
link|a.a=b|b.a=a
weak|r|a|outside|c
del|a|b
collect
referents|c
del|c
end
new|p:phoenix|q
link|p.a=q|q.a=p
weak|r|p|cb
weak|s|q
del|p|q
collect
alive
call|r
call|s
del|p
collect
end
new|a|b
link|a.a=b|b.a=a
finalize|a|one
finalize|b|two
del|a
collect
del|b
collect
end
= Thresholds
threshold
threshold|100
threshold
threshold|50|5
threshold|40|4|3
threshold|0
threshold|700|10|10
enable
enable|1
enable|0
end
auto|100|0|1|10
auto|100|1|0|10
auto|100|0|0|10
auto|100|1|1|10|2
auto|300|1|0|10|2|50
auto|300|1|1|10|2|2
auto|300|0|1|10|2|2
auto|300|0|1|10|2|0
auto|1500|0|1|700|10|10
auto|100|1|0|0
auto|50|1|0|49
auto|50|1|0|50
auto|60|1|0|20|0|0
auto|20|1|0|-1
end
= Freezing
new|a|b
link|a.a=b|b.a=a
collect
freeze
objects
del|a|b
collect
referrers
new|c
link|c.a=c
del|c
collect
end
= Long chains
chain|10|printer
del|chain
chain|130|printer
del|chain
chain|130|printer|1
del|chain
collect
chain|60|phoenix
del|chain
objects|0
end
chain|100000|node
del|chain
objects
chain|100000|node|1
del|chain
collect
end
= Random graphs
random|12|14|1
objects
collect
objects
alive
end
''' + '\n'.join('random|%d|%d|%d%s\ncollect|%d\nobjects\nalive\ncollect\n'
                'objects\nend' % (n, n * m // 10, s, k, s % 3)
                for n in (8, 20, 50)
                for m in (10, 13, 18)
                for s, k in ((7, ''), (23, '|printer,node'),
                             (77, '|printer,phoenix,breaker'),
                             (124, '|node,stubborn,node,node'),
                             (212, '|phoenix,node'))) + '\n'

if __name__ == '__main__':
    gc.disable()
    RUNNER = Runner()
    sys.modules['__main__'].RUNNER = RUNNER
    # a dictionary is tracked when it has got something
    RUNNER.objs[''] = RUNNER.refs[''] = Node()
    gc.collect()
    gc.freeze()
    RUNNER.objs.clear()
    RUNNER.refs.clear()
    netscript.generate('Gc', RUNNER, SCRIPT)
