"""The programs of multiprocessing_goldens.py, which reads this file."""
# flake8: noqa: F821

NAN = float('nan')


def program(title, main, **sections):
    PROGRAMS.append({'title': title, 'main': main, **sections})


def v(name):
    return {'v': name}


def t(*items):
    return {'t': list(items)}


def b(text):
    return {'b': text}


def d(**items):
    return {'d': [[k, x] for k, x in items.items()]}


# ---- processes ----

program('process', [
    ['method'], ['current'], ['parent'], ['children'],
    ['p=Process', 'w'], ['p.name'], ['p.daemon'], ['p.pid'], ['p.exitcode'],
    ['repr', 'p'], ['p.sentinel'], ['p.join'], ['p.is_alive'],
    ['p.terminate'], ['p.start'], ['p.start'], ['p.join'], ['p.exitcode'],
    ['p.is_alive'], ['repr', 'p'], ['children'], ['p.daemon!', True],
    ['p.close'], ['repr', 'p'], ['p.is_alive'], ['p.join'], ['p.exitcode'],
    ['p.pid'], ['p.sentinel'], ['p.start'], ['p.close']],
    w=[['current'], ['parent'], ['children'], ['log', 'hello']])
program('names and daemon', [
    ['p=Process', 'w', [], 'Bob', True], ['repr', 'p'], ['p.name!', 'Eve'],
    ['p.name'], ['p.daemon'], ['p.daemon!', False], ['p.daemon'],
    ['p.daemon!', True], ['p.start'], ['p.join'], ['p.exitcode'],
    ['repr', 'p'], ['q=Process', 'w'], ['q.name'], ['q.start'],
    ['q.join'], ['q.exitcode']],
    w=[['current'], ['p=Process', 'x'], ['p.name'], ['p.daemon'],
       ['p.start'], ['p.join'], ['p.exitcode']],
    x=[['current'], ['parent']])
program('exit codes', [
    ['a=Process', 'a'], ['b=Process', 'b'], ['c=Process', 'c'],
    ['d=Process', 'd'], ['e=Process', 'e'],
    ['a.start'], ['a.join'], ['a.exitcode'], ['repr', 'a'],
    ['b.start'], ['b.join'], ['b.exitcode'],
    ['c.start'], ['c.join'], ['c.exitcode'],
    ['d.start'], ['d.join'], ['d.exitcode'],
    ['e.start'], ['e.join'], ['e.exitcode']],
    a=[['exit', 3]], b=[['exit']], c=[['exit', 'a message']],
    d=[['!raise', 'ValueError', 'bad']], e=[['exit', 0]])
program('exceptions of a target', [
    ['a=Process', 'a'], ['a.start'], ['a.join'], ['a.exitcode'],
    ['b=Process', 'b', [], 'name'], ['b.start'], ['b.join'], ['b.exitcode'],
    ['c=Process', 'c'], ['c.start'], ['c.join'], ['c.exitcode']],
    a=[['!raise', 'KeyError', 'k']], b=[['!raise', 'OSError', 2, 'no']],
    c=[['!raise', 'RuntimeError']])
program('terminate and kill', [
    ['p=Process', 'w'], ['p.start'], ['p.is_alive'], ['repr', 'p'],
    ['p.join', 0.05], ['p.exitcode'], ['p.close'], ['p.terminate'],
    ['p.join'], ['p.exitcode'], ['p.terminate'], ['repr', 'p'],
    ['q=Process', 'w', [], None, True], ['q.start'], ['repr', 'q'],
    ['q.kill'], ['q.join']],
    w=[['sleep', 20]])
program('kill', [
    ['p=Process', 'w'], ['p.start'], ['p.kill'], ['p.join'], ['p.exitcode'],
    ['repr', 'p']], w=[['sleep', 20]], posix=1)
program('wait for processes', [
    ['a,b=Pipe'], ['p=Process', 'w', ['b'], 'x'],
    ['q=Process', 'w', ['b'], 'y'],
    ['p.start'], ['wait', ['p'], 0], ['a.send', 1], ['wait', ['p']],
    ['wait', ['p', 'a'], 0], ['q.start'], ['wait', ['q', 'p'], 5],
    ['a.send', 1], ['wait', ['q'], 5], ['wait', [], 0], ['p.join'],
    ['q.join']],
    w=[['b.recv']])
program('children are joined at the end', [
    ['p=Process', 'w'], ['p.start'], ['log', 'end']],
    w=[['sleep', 0.1], ['log', 'done']], keep=1)
program('daemons are stopped at the end', [
    ['e=Event'], ['p=Process', 'w', ['e'], None, True], ['p.start'],
    ['e.wait'], ['sleep', 0.2], ['log', 'end']],
    w=[['e.set'], ['sleep', 20], ['log', 'never']], keep=1)
program('freed processes run on', [
    ['q=Queue'], ['p=Process', 'w', ['q']], ['p.start'], ['free', 'p'],
    ['q.get']],
    w=[['sleep', 0.05], ['q.put', 'x']])
program('grandchildren', [
    ['q=Queue'], ['p=Process', 'a', ['q']], ['p.start'], ['q.get'],
    ['q.get'], ['p.join']],
    a=[['p=Process', 'b', ['q']], ['p.start'], ['p.join'], ['children'],
       ['q.put', 'a']],
    b=[['current'], ['parent'], ['q.put', 'b']])

# ---- pipes ----

VALUES = [
    None, True, 0, -1, 255, 256, 65536, 2**31, 2**63, -2**100, 1.5, 1e300,
    '', 'text', 'caf\xe9 \u4e2d \U0001f600', b(''), b('\x00\xffab'), [], [1, [2, 3]],
    t(), t(1), t(1, 2, 3, 4), {'d': []}, d(a=1, b=[None]),
    {'d': [[1, 2], [t(1, 'x'), b('y')]]}, 'x' * 300, b('z' * 70000)]
program('values through pipes', [
    ['a,b=Pipe'], ['p=Process', 'w', ['b']], ['p.start']] + [
    s for x in VALUES[:-1] for s in (['a.send', x], ['a.recv'])] + [
    ['a.send', VALUES[-1]], ['x=a.recv'], ['len', 'x'], ['a.close'],
    ['p.join'], ['p.exitcode']],
    w=[['repeat', len(VALUES), [['x=b.recv'], ['!b.send', v('x')]]]])
program('pickles', [['dumps', x] for x in VALUES[:-2]] + [
    ['loads', b('\x80\x04K\x05.')], ['loads', b('')], ['loads', b('N')]])
program('connections', [
    ['a,b=Pipe'], ['a.readable'], ['a.writable'], ['a.closed'], ['a.poll'],
    ['a.poll', 0.02], ['b.send', 'x'], ['a.poll'], ['a.poll', None],
    ['a.recv'], ['a.poll'],
    ['a.send_bytes', b('abcdef')], ['b.recv_bytes'],
    ['a.send_bytes', b('abcdef'), 2], ['b.recv_bytes'],
    ['a.send_bytes', b('abcdef'), 2, 3], ['b.recv_bytes'],
    ['a.send_bytes', b('abcdef'), -1], ['a.send_bytes', b('abcdef'), 7],
    ['a.send_bytes', b('abcdef'), 2, -1], ['a.send_bytes', b('abcdef'), 2, 5],
    ['a.send_bytes', b('abcdef'), 6], ['b.recv_bytes'],
    ['a.send_bytes', b('')], ['b.recv_bytes'], ['b.recv_bytes', -1],
    ['a.send_bytes', b('ab')], ['b.recv_bytes', 2],
    ['a.close'], ['a.closed'], ['a.close'], ['a.send', 1], ['a.recv'],
    ['a.poll'], ['a.fileno'], ['b.poll'], ['b.recv'], ['b.recv'],
    ['b.send', 1], ['b.recv_bytes']], posix=1)
program('one way', [
    ['r,w=Pipe', False], ['r.readable'], ['r.writable'], ['w.readable'],
    ['w.writable'], ['r.send', 1], ['w.recv'], ['w.poll'], ['r.send_bytes',
    b('a')], ['w.recv_bytes'], ['w.send', [1]], ['r.recv'], ['w.close'],
    ['r.recv']])
program('too long a message', [
    ['r,w=Pipe', False], ['w.send_bytes', b('abcdef')], ['r.recv_bytes', 3],
    ['r.readable'], ['r.closed'], ['r.recv_bytes']], posix=1)
program('too long a message, both ways', [
    ['a,b=Pipe'], ['a.send_bytes', b('abcdef')], ['b.recv_bytes', 3],
    ['b.readable'], ['b.writable'], ['b.recv'], ['b.send', 5], ['a.recv']],
    posix=1)
program('wait for connections', [
    ['a,b=Pipe'], ['c,d=Pipe'], ['wait', ['a', 'c'], 0],
    ['wait', ['a', 'c'], 0.05], ['b.send', 1], ['wait', ['a', 'c'], 1],
    ['d.send', 2], ['wait', ['c', 'a'], 1], ['a.recv'],
    ['wait', ['a', 'c']], ['c.recv'], ['wait', ['a', 'c'], 0],
    ['b.close'], ['wait', ['a', 'c'], 0]])
program('end of a pipe', [
    ['r,w=Pipe', False], ['p=Process', 'x', ['w']], ['p.start'],
    ['w.close'], ['r.recv'], ['r.recv'], ['r.recv'], ['p.join']],
    x=[['w.send', 1], ['w.send', 'two']])
program('listener', [
    ['l=Listener'], ['x=l.address'], ['p=Process', 'c', ['x']], ['p.start'],
    ['c=l.accept'], ['c.recv'], ['c.send', 'hello'], ['c.recv'],
    ['c.close'], ['p.join'], ['l.close'], ['l.close']],
    c=[['c=Client', v('x')], ['c.send', [1, 2]], ['c.recv'], ['c.close']])
program('listener on a port', [
    ['l=Listener', t('127.0.0.1', 0)], ['x=l.address'], ['len', 'x'],
    ['p=Process', 'c', ['x']], ['p.start'],
    ['c=l.accept'], ['y=l.last_accepted'], ['len', 'y'], ['c.recv'],
    ['c.send', 'hello'], ['c.recv'], ['c.close'], ['p.join'], ['l.close'],
    ['l.accept']],
    c=[['c=Client', v('x')], ['c.send', [1, 2]], ['c.recv'], ['c.close']])
program('listener with a key', [
    ['l=Listener', t('127.0.0.1', 0), 'secret'], ['x=l.address'],
    ['p=Process', 'c', ['x']], ['p.start'], ['c=l.accept'], ['c.recv'],
    ['c=l.accept'], ['p.join'], ['l.close']],
    c=[['c=Client', v('x'), 'secret'], ['c.send', 'ok'],
       ['c=Client', v('x'), 'wrong']])
program('listener errors', [
    ['Listener', 'a:b:c:d'], ['Listener', 5], ['Client', 5],
    ['Client', t('127.0.0.1', 1)], ['Client', '/nonexistent/socket']],
    posix=1)

# ---- queues ----

for kind in ('Queue', 'JoinableQueue'):
    program(kind, [
        ['q=' + kind, 2], ['q.empty'], ['q.full'], ['q.qsize'],
        ['q.get', False], ['q.get_nowait'], ['q.get', True, 0.05],
        ['q.put', 1], ['q.put_nowait', 'b'], ['q.full'], ['q.qsize'],
        ['q.put', 3, False], ['q.put_nowait', 3], ['q.put', 3, True, 0.05],
        ['q.get', True, 5], ['q.get'], ['sleep', 0.05], ['q.empty'],
        ['p=Process', 'w', ['q']],
        ['p.start'], ['q.get'], ['q.get'], ['q.get'], ['p.join'],
        ['q.close'], ['q.put', 1], ['q.get'], ['sleep', 0.1], ['q.empty'],
        ['q.close'], ['q.join_thread'], ['q.join_thread']],
        w=[['q.put', [1, 2]], ['q.put', d(a=None)], ['q.put', 'x' * 70]])
program('queue between processes', [
    ['q=Queue'], ['r=Queue'], ['a=Process', 'w', ['q', 'r']],
    ['b=Process', 'w', ['q', 'r']], ['a.start'], ['b.start'],
    ['repeat', 40, [['x=q.put', 3]]], ['s=Value', 'i', 0],
    ['repeat', 40, [['x=r.get'], ['x=add', 's', v('x')]]], ['s.value'],
    ['a.join'], ['b.join']],
    w=[['repeat', 20, [['x=q.get'], ['x=r.put', v('x')]]]])
program('join_thread needs close', [
    ['q=Queue'], ['q.put', 1], ['q.join_thread'], ['q.close'],
    ['q.join_thread']])
program('a queue that nobody reads', [
    ['q=Queue'], ['p=Process', 'w', ['q']], ['p.start'], ['p.join'],
    ['p.exitcode']],
    w=[['q.cancel_join_thread'], ['q.put', b('x' * 200000)]])
program('joinable queue', [
    ['q=JoinableQueue'], ['q.task_done'], ['p=Process', 'w', ['q'], None,
    True], ['p.start'], ['q.put', 1], ['q.put', 2], ['q.join'],
    ['log', 'joined'], ['sleep', 0.2], ['q.task_done'], ['repr', 'p']],
    w=[['repeat', 3, [['q.get'], ['sleep', 0.02], ['q.task_done']]]])
program('simple queue', [
    ['q=SimpleQueue'], ['q.empty'], ['p=Process', 'w', ['q']], ['p.start'],
    ['q.get'], ['q.get'], ['p.join'], ['q.empty'], ['q.put', [1]],
    ['q.empty'], ['q.get'], ['q.close'], ['q.empty']],
    w=[['q.put', 1], ['q.put', None]])

# ---- locks ----

program('lock', [
    ['l=Lock'], ['repr', 'l'], ['l.acquire'], ['repr', 'l'],
    ['l.acquire', False], ['l.acquire', True, 0.03],
    ['l.acquire', True, -1], ['p=Process', 'w', ['l']],
    ['p.start'], ['p.join'], ['repr', 'l'], ['l.acquire', False],
    ['l.release'], ['l.release']],
    w=[['repr', 'l'], ['l.acquire', False], ['l.release'], ['repr', 'l']])
program('lock of somebody else', [
    ['l=Lock'], ['a,b=Pipe'], ['p=Process', 'w', ['l', 'b'], 'Tom'],
    ['p.start'], ['a.recv'], ['repr', 'l'], ['l.acquire', False],
    ['l.acquire', True, 0.02], ['a.send', 1], ['l.acquire'], ['repr', 'l'],
    ['p.join']],
    w=[['l.acquire'], ['b.send', 1], ['b.recv'], ['l.release']])
program('rlock', [
    ['l=RLock'], ['repr', 'l'], ['l.release'], ['l.acquire'], ['l.acquire'],
    ['repr', 'l'], ['p=Process', 'w', ['l']], ['p.start'], ['p.join'],
    ['l.release'], ['repr', 'l'], ['l.release'], ['l.release'],
    ['repr', 'l']],
    w=[['l.acquire', False], ['l.release'], ['repr', 'l']])
program('semaphores', [
    ['s=Semaphore', 2], ['repr', 's'], ['s.acquire'], ['s.acquire'],
    ['s.acquire', False], ['s.acquire', True, 0.02], ['repr', 's'],
    ['p=Process', 'w', ['s']], ['p.start'], ['s.acquire'], ['p.join'],
    ['s.release'], ['s.release'], ['s.release'], ['repr', 's'],
    ['s=Semaphore'], ['repr', 's'], ['s=Semaphore', -1],
    ['s=BoundedSemaphore', 1], ['repr', 's'], ['s.release'],
    ['s.acquire'], ['s.release'], ['s.release']],
    w=[['sleep', 0.02], ['s.release']], posix=1)
program('event', [
    ['e=Event'], ['f=Event'], ['repr', 'e'], ['e.is_set'],
    ['e.wait', 0.02], ['e.wait', 0], ['p=Process', 'w', ['e', 'f']],
    ['p.start'], ['f.wait'], ['e.set'], ['p.join'], ['e.is_set'],
    ['repr', 'e'], ['e.wait'], ['e.clear'], ['e.is_set'], ['e.set'],
    ['e.set'], ['e.clear'], ['e.wait', 0]],
    w=[['e.is_set'], ['f.set'], ['e.wait'], ['e.is_set']])
program('condition', [
    ['c=Condition'], ['q=Queue'], ['repr', 'c'], ['c.notify'],
    ['c.notify_all'], ['c.wait', 0.01], ['c.release'],
    ['x=Process', 'w', ['c', 'q']], ['y=Process', 'w', ['c', 'q']],
    ['x.start'], ['y.start'], ['q.get'], ['q.get'], ['c.acquire'],
    ['repr', 'c'], ['c.notify'], ['c.release'], ['q.get'],
    ['q.get', True, 0.05], ['c.acquire'], ['c.notify_all'], ['c.notify', 0],
    ['c.wait', 0.02], ['c.release'], ['q.get'], ['x.join'], ['y.join']],
    w=[['c.acquire'], ['x=q.put', 'ready'], ['c.wait'],
       ['x=q.put', 'woken'], ['c.release']])
program('condition with a lock', [
    ['l=Lock'], ['c=Condition', 'l'], ['v=Value', 'i', 0], ['repr', 'c'],
    ['p=Process', 'w', ['c', 'v']], ['p.start'], ['c.acquire'],
    ['waitfor', 'c', 'v', 3], ['v.value'], ['waitfor', 'c', 'v', 9, 0.03],
    ['c.release'], ['p.join']],
    w=[['repeat', 3, [['c.acquire'], ['add', 'v', 1], ['c.notify'],
                      ['c.release'], ['sleep', 0.01]]]])
program('barrier', [
    ['b=Barrier', 3, None, True], ['b.parties'], ['b.n_waiting'],
    ['b.broken'], ['q=Queue'],
    ['x=Process', 'w', ['b', 'q'], None, None],
    ['y=Process', 'w', ['b', 'q']],
    ['x.start'], ['until', 'b.n_waiting', 1], ['y.start'],
    ['until', 'b.n_waiting', 2], ['b.wait'], ['q.get'], ['q.get'], ['x.join'],
    ['y.join'], ['b.n_waiting'], ['b.wait', 0.02], ['b.broken'],
    ['b.wait'], ['b.reset'], ['b.broken'], ['b.abort'], ['b.broken'],
    ['b.wait']],
    w=[['b.wait'], ['q.put', 1]])
program('barrier with a timeout', [
    ['b=Barrier', 2, 0.02], ['b.wait'], ['b.broken'], ['b=Barrier', 1],
    ['b.wait'], ['b.wait'], ['b.n_waiting']])
program('barrier that breaks', [
    ['b=Barrier', 2], ['p=Process', 'w', ['b']], ['p.start'],
    ['until', 'b.n_waiting', 1], ['b.n_waiting'], ['b.abort'], ['p.join'],
    ['b.reset'], ['b.broken'], ['p=Process', 'w', ['b']], ['p.start'],
    ['until', 'b.n_waiting', 1], ['b.reset'], ['p.join'], ['b.broken']],
    w=[['b.wait']])

# ---- shared values ----

SHARED = [
    ('i', 5), ('i', -2**31), ('i', 2**31), ('i', True), ('i', 1.5),
    ('i', 'x'), ('I', -1), ('b', 200), ('B', 300), ('h', 40000),
    ('H', -1), ('q', 2**63), ('Q', -1), ('l', 7), ('L', 8), ('d', 1.1),
    ('d', 3), ('d', 'x'), ('f', 1.1), ('f', 1e40), ('c', b('a')),
    ('c', b('ab')), ('c', 65), ('c', 'a'), ('u', 'a'), ('u', 'ab'),
    ('u', '\xe9'), ('z', 1)]
program('kinds of values', [
    s for code, x in SHARED
    for s in (['free', 'x'], ['x=Value', code, x], ['repr', 'x'],
              ['x.value'])], posix=1)
program('kinds of raw values', [
    s for code, x in SHARED[:12] + SHARED[-9:]
    for s in (['free', 'x'], ['x=RawValue', code, x], ['repr', 'x'],
              ['x.value'])], posix=1)
program('value between processes', [
    ['x=Value', 'i', 1], ['y=Value', 'd', 0.5], ['z=RawValue', 'q', 9],
    ['c=Value', 'c', b('m')], ['x.value!', 2], ['x.value!', 'a'],
    ['x.value'], ['p=Process', 'w', ['x', 'y', 'z', 'c']],
    ['q=Process', 'w', ['x', 'y', 'z', 'c'], 'other'],
    ['p.start'], ['p.join'], ['q.start'], ['q.join'], ['x.value'],
    ['y.value'], ['z.value'], ['c.value'], ['x.acquire'],
    ['x.release']],
    w=[['repeat', 50, [['x=add', 'x', 1], ['x=add', 'y', 0.5]]],
       ['x.value'], ['z.value!', -5], ['c.value!', b('n')]])
PROGRAMS[-1]['w'][0][2] = [['r=add', 'x', 1], ['r=add', 'y', 0.5]]
program('many processes add', [
    ['x=Value', 'i', 0], ['a=Process', 'w', ['x']],
    ['b=Process', 'w', ['x']], ['c=Process', 'w', ['x']], ['a.start'],
    ['b.start'], ['c.start'], ['a.join'], ['b.join'], ['c.join'],
    ['x.value']], w=[['repeat', 300, [['r=add', 'x', 1]]]])
program('array', [
    ['a=Array', 'i', [1, 2, 3, 4]], ['len', 'a'], ['a[]', 0], ['a[]', -1],
    ['a[]', 4], ['a[]', -5], ['a[]!', 1, 20], ['a[]!', 4, 1],
    ['a[]!', 0, 'x'], ['a[]!', 0, 2**40], ['a[:]', None, None],
    ['a[:]', 1, 3], ['a[:]', None, None, 2], ['a[:]', None, None, -1],
    ['a[:]!', 0, 2, None, [8, 9]], ['a[:]!', 0, 2, None, [8]],
    ['a[:]!', None, None, 2, [6, 7]], ['a[:]!', 0, 2, None, 5],
    ['a[:]', None, None], ['repr', 'a'],
    ['p=Process', 'w', ['a']], ['p.start'], ['p.join'], ['list', 'a'],
    ['a=Array', 'd', 3], ['list', 'a'], ['a=Array', 'i', 0], ['len', 'a'],
    ['a=Array', 'i', -1], ['a=Array', 'i', 'xy'], ['a=Array', 'i', 2.5],
    ['a=Array', 'c', b('hello')], ['a.value'], ['a.raw'], ['a[]', 1],
    ['a[:]', 1, 3], ['a.value!', b('ab')], ['a.value'], ['a.raw'],
    ['a.value!', b('toolong')], ['a.raw!', b('xy')], ['a.raw'],
    ['a.value!', 5], ['a[]!', 0, b('Z')], ['a.raw'],
    ['a=Array', 'u', 'abc'], ['a.value'], ['a[]', 1], ['a[:]', 0, 2],
    ['r=RawArray', 'h', [1, 2, 3]], ['list', 'r'], ['repr', 'r'],
    ['r=RawArray', 'c', 4], ['r.raw'], ['r.value!', b('q')],
    ['r.raw'], ['r=RawArray', 'z', 4]],
    w=[['len', 'a'], ['a[:]', None, None], ['a[]!', 0, -7]], posix=1)
program('shared memory', [
    ['m=SharedMemory', None, True, 100], ['n=m.name'],
    ['write', 'm', 0, b('hello')], ['bytes', 'm', 0, 7],
    ['p=Process', 'w', ['n']], ['p.start'], ['p.join'],
    ['bytes', 'm', 0, 8], ['o=SharedMemory', v('n'), False, 0],
    ['bytes', 'o', 0, 8], ['x=SharedMemory', v('n'), True, 10],
    ['o.close'], ['o.close'], ['m.close'], ['m.unlink'],
    ['x=SharedMemory', v('n'), False, 0],
    ['x=SharedMemory', None, True, 0], ['x=SharedMemory', None, True, -1],
    ['x=SharedMemory', None, False, 0]],
    w=[['m=SharedMemory', v('n'), False, 0], ['bytes', 'm', 0, 5],
       ['write', 'm', 5, b('!!')], ['m.close']], posix=1)
program('shared memory as an argument', [
    ['m=SharedMemory', None, True, 64], ['write', 'm', 0, b('abc')],
    ['p=Process', 'w', ['m']], ['p.start'], ['p.join'],
    ['bytes', 'm', 0, 4], ['m.close'], ['m.unlink']],
    w=[['bytes', 'm', 0, 4], ['write', 'm', 3, b('d')], ['m.close']],
    posix=1)
SL = [1, -5, 1.5, True, None, 'text', b('bytes'), 'caf\xe9', '',
      'x' * 20]
program('shareable list', [
    ['l=ShareableList', SL], ['len', 'l'], ['list', 'l'], ['l.format'],
    ['l[]', 0], ['l[]', -1], ['l[]', 10], ['l[]!', 0, 2**40],
    ['l[]!', 0, 2**70], ['l[]!', 1, 'short'], ['l[]!', 1, 'too long a'],
    ['l[]!', 5, 'abcdefg'], ['l[]!', 5, 'abcdefgh'], ['l[]!', 5, 'abcdefghi'],
    ['l[]!', 6, 7], ['l[]!', 4, b('12')], ['l[]!', 2, [1]],
    ['l[]!', 10, 1], ['l[]!', 7, 'caf\xe9caf\xe9'], ['list', 'l'], ['l.format'],
    ['l.count', None], ['l.count', 7], ['l.index', 7], ['l.index', 'no'],
    ['p=Process', 'w', ['l']], ['p.start'], ['p.join'], ['list', 'l'],
    ['s=l.shm'], ['s.close'], ['s.unlink'],
    ['l=ShareableList', []], ['list', 'l'], ['l.format'], ['s=l.shm'],
    ['s.close'], ['s.unlink'], ['l=ShareableList', [[1]]],
    ['l=ShareableList', None, 'nothing_here']],
    w=[['list', 'l'], ['l[]!', 0, 'w'], ['s=l.shm'], ['s.close']], posix=1)

# ---- pools ----

for kind in ('Pool', 'ThreadPool'):
    program(kind, [
        ['p=' + kind, 3], ['p.apply', 'sq', [5]], ['p.apply', 'div', [7, 2]],
        ['p.apply', 'div', [7, 0]], ['p.apply', 'fail', ['bad']],
        ['p.map', 'sq', [1, 2, 3, 4, 5, 6, 7]], ['p.map', 'sq', []],
        ['p.map', 'sq', [1, 2, 3], 2], ['p.map', 'fail', ['f', 'f'], 1],
        ['p.starmap', 'div', [t(6, 3), t(9, 2)]],
        ['p.starmap', 'div', [t(6, 3), t(9, 0), t(1, 1)]],
        ['r=p.imap', 'sq', [1, 2, 3, 4]], ['r.next'], ['r.next'], ['all', 'r'],
        ['r.next'], ['r=p.imap', 'sq', [1, 2, 3, 4, 5], 2], ['all', 'r'],
        ['p.imap', 'sq', [1, 2], 0],
        ['r=p.imap', 'fail', ['x', 'y']], ['r.next'], ['r.next'], ['r.next'],
        ['r=p.imap_unordered', 'sq', [3, 1, 2]], ['sorted', 'r'],
        ['r=p.imap_unordered', 'slow', [0.3, 0.01]], ['all', 'r'],
        ['r=p.apply_async', 'sq', [9]], ['r.get'], ['r.ready'],
        ['r.successful'], ['r.get', 1],
        ['r=p.apply_async', 'fail', ['x']], ['r.wait'], ['r.ready'],
        ['r.successful'], ['r.get'],
        ['r=p.apply_async', 'slow', [0.3, 7]], ['r.ready'],
        ['r.successful'], ['r.get', 0.02], ['r.wait', 0.01], ['r.get'],
        ['r=p.map_async', 'sq', [1, 2, 3]], ['r.get'], ['r.successful'],
        ['r=p.starmap_async', 'add', [t(1, 2, 3), t(4)]], ['r.get'],
        ['callback', 'p', 'sq', [4]], ['callback', 'p', 'fail', ['cb']],
        ['callback', 'p', 'sq', [1, 2, 3], 2],
        ['callback', 'p', 'fail', ['g', 'g'], 1],
        ['p.join'], ['p.close'], ['p.apply', 'sq', [1]],
        ['p.map', 'sq', [1]], ['p.join'], ['p.close'], ['p.terminate']])
    program(kind + ' sizes and initializers', [
        ['p=' + kind, 0], ['p=' + kind, 2, 'init', [42]],
        ['p.map', 'getinit', [1, 2, 3, 4]], ['p.terminate'], ['p.join']])
program('pool workers', [
    ['p=Pool', 1, None, [], 2], ['r=p.map', 'pid', [1, 2, 3, 4, 5, 6], 1],
    ['distinct', 'r'], ['p.apply', 'daemon', [1]],
    ['p.apply', 'nested', [1]], ['sleep', 0.5], ['repr', 'p'],
    ['p.close'], ['repr', 'p'],
    ['p.join']])
program('pool worker that dies', [
    ['p=Pool', 2], ['r=p.apply_async', 'quit', [3]], ['r.get', 0.5],
    ['p.apply', 'sq', [3]], ['p.terminate'], ['p.join']])
program('pool that is terminated', [
    ['p=Pool', 2], ['r=p.map_async', 'slow', [5, 5, 5, 5, 5], 1],
    ['p.terminate'], ['p.join'], ['r.ready']])
program('pool at the end of the program', [
    ['p=Pool', 2], ['p.apply', 'sq', [2]]], keep=1)
program('two pools', [
    ['p=Pool', 2], ['q=ThreadPool', 2], ['r=p.map_async', 'sq', [1, 2, 3]],
    ['s=q.map_async', 'sq', [4, 5]], ['r.get'], ['s.get'], ['q.close'],
    ['q.join'], ['p.close'], ['p.join']])

# ---- managers ----

program('manager', [
    ['m=Manager', None, None, False], ['m.address'], ['m.list'],
    ['m.start'], ['m.start'], ['m.get_server'], ['m._number_of_objects'],
    ['l=m.list', [1, 2]], ['m._number_of_objects'], ['repr', 'l'],
    ['str', 'l'], ['free', 'l'], ['m._number_of_objects'], ['m.shutdown'],
    ['m.shutdown'], ['m.start'], ['m.list'], ['m.get_server']])
program('manager and children', [
    ['m=Manager'], ['l=m.list'], ['d=m.dict'], ['n=m.Namespace'],
    ['k=m.Lock'], ['p=Process', 'w', ['l', 'd', 'n', 'k']],
    ['q=Process', 'w', ['l', 'd', 'n', 'k']], ['p.start'], ['p.join'],
    ['q.start'], ['q.join'], ['str', 'l'], ['str', 'd'], ['str', 'n'],
    ['m._number_of_objects'], ['free', 'l', 'd', 'n', 'k'],
    ['m._number_of_objects']],
    w=[['current'], ['k.acquire'], ['l.append', 1], ['d[]!', 'k', 2],
       ['str', 'n'], ['n.x!', 5], ['k.release'], ['repr', 'l'],
       ['l.extend', [7, 8]]])
program('nested proxies', [
    ['m=Manager'], ['a=m.list', [1]], ['b=m.list'], ['d=m.dict'],
    ['b.append', v('a')], ['b.append', v('d')], ['d[]!', 'a', v('a')],
    ['m._number_of_objects'], ['str', 'b'], ['x=b[]', 0], ['x.append', 2],
    ['str', 'a'], ['str', 'x'], ['y=b[]', 1], ['z=y[]', 'a'],
    ['z.append', 3], ['str', 'a'], ['p=Process', 'w', ['b']], ['p.start'],
    ['p.join'], ['str', 'a'], ['free', 'a', 'x', 'y', 'z'],
    ['x=b[]', 0], ['str', 'x']],
    w=[['x=b[]', 0], ['x.append', 4], ['len', 'b']])
program('list proxy', [
    ['m=Manager'], ['l=m.list', [3, 1, 2]], ['len', 'l'], ['in', 1, 'l'],
    ['in', 9, 'l'], ['l[]', 0], ['l[]', -1], ['l[]', 5], ['l[]', 'x'],
    ['l[]!', 0, 'zero'], ['l[]!', 9, 1], ['l[]~', 9], ['l[]~', 0],
    ['l.append', None], ['l.extend', [4, 5]], ['l.extend', 'xy'],
    ['l.extend', 5], ['str', 'l'], ['l[:]', 1, 3], ['l[:]', None, None, -1],
    ['l[:]!', 0, 2, None, [9, 9, 9]], ['l[:]!', None, None, 2, [1]],
    ['l[:]!', 0, 1, None, 5], ['l[:]!', None, None, 2, 5],
    ['l[:]~', 0, 1], ['l[:]~', None, None, 3], ['str', 'l'],
    ['l.insert', 1, 'i'], ['l.insert', -100, 'f'], ['l.insert', 100, 'e'],
    ['l.pop'], ['l.pop', 0], ['l.pop', 50], ['l.remove', 9],
    ['l.remove', 'gone'], ['l.index', 'i'], ['l.index', 'gone'],
    ['l.count', 9], ['l.reverse'], ['str', 'l'], ['l.sort'],
    ['l=m.list', [3, 1.5, -2, True]], ['l.sort'], ['str', 'l'],
    ['l.reverse'], ['str', 'l'], ['l.__mul__', 2], ['l.__mul__', 'x'],
    ['l.__add__', [1]], ['l.__add__', 1], ['l.__imul__', 2], ['len', 'l'],
    ['l.__imul__', 0], ['str', 'l'], ['l.pop'], ['l=m.list', 5],
    ['l=m.list', 'abc'], ['str', 'l'], ['l.sort'],
    ['l=m.list', ['b', 'B', '', 'a']], ['l.sort'], ['str', 'l']])
program('dict proxy', [
    ['m=Manager'], ['d=m.dict', d(a=1)], ['len', 'd'], ['d[]', 'a'],
    ['d[]', 'b'], ['d[]!', 'b', [2]], ['d[]!', t(1, 2), 'tuple'],
    ['d[]!', [1], 1], ['d[]', [1]], ['in', 'a', 'd'], ['in', 'z', 'd'],
    ['d.get', 'a'], ['d.get', 'z'], ['d.get', 'z', 5], ['d.keys'],
    ['d.values'], ['d.items'], ['d.copy'], ['str', 'd'],
    ['d.setdefault', 'a', 9], ['d.setdefault', 'n', 9],
    ['d.setdefault', 'o'], ['d.update', d(a=5, y=6)],
    ['d.update', [t('u', 1), ['v', 2]]], ['d.update', 5],
    ['d.update', [5]], ['d.update', [[1, 2, 3]]], ['str', 'd'],
    ['d.pop', 'a'], ['d.pop', 'a'], ['d.pop', 'a', 0], ['d[]~', 'y'],
    ['d[]~', 'y'], ['d.popitem'], ['list', 'd'], ['d.clear'],
    ['d.popitem'], ['str', 'd'], ['list', 'd'],
    ['d=m.dict', [t(1, 2)]], ['str', 'd'], ['d=m.dict', 5],
    ['d=m.dict', [5]], ['d[]!', 1.0, 'one'], ['str', 'd'], ['d[]', True]])
program('other proxies', [
    ['m=Manager'], ['n=m.Namespace'], ['n.x'], ['n.x!', 5], ['n.x'],
    ['str', 'n'], ['repr', 'n'], ['n.a!', 'z'], ['str', 'n'],
    ['x=m.Value', 'i', 5], ['x.value'], ['x.get'], ['x.set', 7], ['x.value'],
    ['x.value!', 'any'], ['str', 'x'], ['repr', 'x'],
    ['a=m.Array', 'i', [1, 2, 3]], ['len', 'a'], ['a[]', 1], ['a[]', 3],
    ['a[]!', 0, 9], ['a[]!', 3, 1], ['a[]!', 0, 'x'],
    ['str', 'a'], ['a=m.Array', 'd', [1, 2]], ['str', 'a'],
    ['a=m.Array', 'B', [1, 256]], ['a=m.Array', 'i', []], ['str', 'a']])
LIMITS = [0, True, -1, 127, 128, -128, -129, 255, 256, 32767, 32768, -32768,
          -32769, 65535, 65536, 2**31 - 1, 2**31, -2**31, -2**31 - 1,
          2**32 - 1, 2**32, 2**63 - 1, 2**63, -2**63, -2**63 - 1, 2**64 - 1,
          2**64, 1.5, 'a', 'ab', None]
program('limits of arrays', [['m=Manager']] + [
    s for c in 'bBhHiIlLqQfdu' for s in [['a=m.Array', c, []],
    ['a=m.Array', c, ['x'] if c == 'u' else [0]]] + [
    s for x in LIMITS for s in (['a[]!', 0, x], ['a[]', 0])]], posix=1)
program('queue proxy', [
    ['m=Manager'], ['q=m.Queue', 2], ['q.empty'], ['q.get_nowait'],
    ['q.get', True, 0.02], ['q.get', False], ['q.put', 1],
    ['q.put_nowait', 2], ['q.full'], ['q.qsize'], ['q.put', 3, False],
    ['q.put', 3, True, 0.02], ['q.put', 3, True, -1], ['q.get', True, -1],
    ['q.get'], ['q.get'], ['q.task_done'], ['q.task_done'], ['q.join'],
    ['q.task_done'], ['repr', 'q'], ['p=Process', 'w', ['q']],
    ['p.start'], ['q.get'], ['q.get'], ['q.get'], ['p.join'],
    ['j=m.JoinableQueue'], ['j.put', None], ['j.get'], ['j.task_done'],
    ['j.join']],
    w=[['q.put', 1], ['q.put', 'x'], ['q.put', [1]]])
program('lock proxies', [
    ['m=Manager'], ['l=m.Lock'], ['l.release'], ['l.acquire'],
    ['l.acquire', False], ['l.acquire', True, 0.02], ['l.release'],
    ['repr', 'l'], ['r=m.RLock'], ['r.release'], ['r.acquire'],
    ['r.acquire'], ['p=Process', 'w', ['r']], ['p.start'], ['p.join'],
    ['r.release'], ['r.release'], ['r.release'],
    ['s=m.Semaphore', 1], ['s.acquire'], ['s.acquire', False],
    ['s.release'], ['s.release'], ['s=m.BoundedSemaphore', 1],
    ['s.release'], ['s.acquire'], ['s.release'], ['s=m.Semaphore', -1],
    ['e=m.Event'], ['e.is_set'], ['e.wait', 0.02], ['e.set'], ['e.wait'],
    ['e.is_set'], ['e.clear'], ['e.is_set'],
    ['c=m.Condition'], ['c.notify'], ['c.wait', 0.01], ['c.notify_all'],
    ['c.acquire'], ['c.notify'], ['c.wait', 0.02], ['c.release'],
    ['b=m.Barrier', 1], ['b.wait'], ['b.parties'], ['b.n_waiting'],
    ['b.broken'], ['b.abort'], ['b.broken'], ['b.wait'], ['b.reset'],
    ['b.broken']],
    w=[['r.acquire', False], ['r.release']])
program('waiting with proxies', [
    ['m=Manager'], ['c=m.Condition'], ['v=m.Value', 'i', 0],
    ['b=m.Barrier', 2], ['p=Process', 'w', ['c', 'v', 'b']], ['p.start'],
    ['c.acquire'], ['waitfor', 'c', 'v', 3], ['v.value'],
    ['waitfor', 'c', 'v', 9, 0.05], ['c.release'], ['x=b.wait'],
    ['p.join']],
    w=[['repeat', 3, [['c.acquire'], ['x=v.value'], ['r=sum', 'x', 'v'], ['c.notify'], ['c.release']]],
       ['x=b.wait']])
program('own types', [
    ['m=Manager'], ['c=m.Counter', 5], ['c.step'], ['c.step', 10],
    ['c.fail', 'no'], ['str', 'c'], ['repr', 'c'], ['e=m.Counter'],
    ['e.step'], ['t=m.TheCounter'], ['t.step'], ['u=m.TheCounter'],
    ['u.step'], ['free', 't', 'u'], ['t=m.TheCounter'], ['t.step'],
    ['p=Process', 'w', ['c']], ['p.start'], ['p.join'], ['c.step']],
    w=[['c.step', 100], ['str', 'c']])
program('manager on a port', [
    ['m=Manager', t('127.0.0.1', 0), 'key'], ['a=m.address'], ['len', 'a'],
    ['t=m.TheCounter'], ['t.step'],
    ['p=Process', 'w', ['a']], ['p.start'], ['p.join'], ['t.step']],
    w=[['m=Manager', v('a'), 'key', False], ['m.connect'],
       ['c=m.TheCounter'], ['c.step', 50],
       ['n=Manager', v('a'), 'wrong', False], ['n.connect']])
program('no manager there', [
    ['m=Manager', t('127.0.0.1', 1), 'key', False], ['m.connect']],
    posix=1)
program('initializer of a manager', [
    ['m=Manager', None, None, 'init'], ['l=m.list', [1]], ['str', 'l']])
program('initializer of a manager that fails', [
    ['m=Manager', None, None, 'badinit'], ['log', 'end']])
program('manager after its end', [
    ['m=Manager'], ['l=m.list', [1]], ['m.shutdown'], ['str', 'l'],
    ['m._number_of_objects']], posix=1)
program('manager at the end of the program', [
    ['m=Manager'], ['l=m.list', [1]], ['l.append', 2], ['str', 'l']], keep=1)
program('pool with proxies', [
    ['m=Manager'], ['q=m.Queue'], ['p=Pool', 2],
    ['r=p.apply_async', 'sq', [3]], ['r.get'], ['q.put', 1], ['q.get'],
    ['p.close'], ['p.join']])

# ---- arguments ----

program('keyword arguments', [
    ['p=KwProcess', 'w', d(x=1, y=[2, None])], ['p.start'], ['p.join'],
    ['argv'], ['p=Process', 'a'], ['p.start'], ['p.join']],
    w=[['log', v('x'), v('y')]], a=[['argv']])
for kind in ('Pool', 'ThreadPool'):
    program('keyword arguments, ' + kind, [
        ['p=' + kind, 2], ['p.apply', 'kw', t(1, 2), d(b=3, a=[4])],
        ['p.apply', 'kw', t(), d(z=None)],
        ['r=p.apply_async', 'kw', t('x'), d(k='v')], ['r.get'],
        ['p.close'], ['p.join']])

# ---- connections and sockets on the way ----

program('a connection through a pipe', [
    ['a,b=Pipe'], ['p=Process', 'w', ['b']], ['p.start'], ['c,d=Pipe'],
    ['a.send', v('d')], ['d.close'], ['c.recv'], ['c.send', 'answer'],
    ['c.recv'], ['c.close'], ['r,w=Pipe', False], ['a.send', v('r')],
    ['w.send', 'one way'], ['a.recv'], ['p.join'], ['p.exitcode']],
    w=[['x=b.recv'], ['x.readable'], ['x.writable'], ['x.send', 'hello'],
       ['x.recv'], ['x.close'], ['y=b.recv'], ['y.readable'],
       ['y.writable'], ['y.recv'], ['b.send', 'end']])
program('a connection through a queue', [
    ['q=Queue'], ['s=SimpleQueue'], ['p=Process', 'w', ['q', 's']],
    ['p.start'], ['x=q.get'], ['x.recv'], ['x.send', 1], ['y=s.get'],
    ['y.recv'], ['p.join'], ['x.recv']],
    w=[['a,b=Pipe'], ['q.put', v('b')], ['a.send', 'from w'], ['a.recv'],
       ['s.put', v('b')], ['a.send', 'again'], ['sleep', 0.3],
       ['b.close'], ['a.close']])
program('a connection to itself', [
    ['a,b=Pipe'], ['c,d=Pipe'], ['a.send', v('c')], ['x=b.recv'],
    ['x.send', 5], ['d.recv'], ['stopsharer'], ['stopsharer'],
    ['a.send', v('c')], ['y=b.recv'], ['y.send', 6], ['d.recv']])
program('connections that nobody fetches', [
    ['a,b=Pipe'], ['c,d=Pipe'], ['a.send', v('c')], ['a.send', v('d')],
    ['c.close'], ['d.poll'], ['stopsharer'], ['d.poll'], ['d.recv']],
    posix=1)
program('a connection for a pool', [
    ['a,b=Pipe'], ['p=Pool', 1], ['p.apply', 'sendto', [v('b'), 'hi']],
    ['a.recv'], ['p.close'], ['p.join']])
program('sockets', [
    ['s,u=SocketPair'], ['p=Process', 'w', ['u']], ['p.start'],
    ['u.close'], ['s.send', b('hello')], ['s.recv', 10], ['s.recv', 10],
    ['p.join'], ['s.proto'], ['s.close']],
    w=[['u.recv', 10], ['u.send', b('answer')], ['u.close']])
program('sockets through a pipe', [
    ['a,b=Pipe'], ['p=Process', 'w', ['b']], ['p.start'],
    ['s,u=SocketPair'], ['a.send', v('u')], ['s.recv', 10], ['u.close'],
    ['s.send', b('x')], ['a.recv'], ['p.join'], ['s.recv', 10]],
    w=[['x=b.recv'], ['x.send', b('there')], ['y=x.recv', 10],
       ['x.close'], ['b.send', v('y')]])
program('handles', [
    ['a,b=Pipe'], ['p=Process', 'w', ['b']], ['p.start'], ['c,d=Pipe'],
    ['send_handle', 'a', 'd', 'p'], ['d.close'], ['c.recv'], ['p.join'],
    ['c.recv']],
    w=[['x=recv_handle', 'b'], ['x.send', [1]], ['x.close']], posix=1)

# ---- shared memory of a manager ----

program('shared memory manager', [
    ['m=SharedMemoryManager'], ['children'], ['segments', 'm'],
    ['x=m.SharedMemory', 20], ['l=m.ShareableList', [1, 'two', None, 2.5]],
    ['segments', 'm'], ['write', 'x', 0, b('hello')],
    ['p=Process', 'w', ['x', 'l']], ['p.start'], ['p.join'],
    ['bytes', 'x', 0, 6], ['list', 'l'], ['n=x.name'],
    ['y=SharedMemory', v('n'), False, 0], ['bytes', 'y', 0, 6],
    ['y.close'], ['release', 'm', v('n')], ['segments', 'm'],
    ['x.close'],
    ['s=l.shm'], ['s.close'], ['m.start'], ['m.get_server'],
    ['m.shutdown'], ['m.SharedMemory', 5], ['m.start'], ['m.get_server']],
    w=[['bytes', 'x', 0, 5], ['write', 'x', 5, b('!')], ['l[]!', 1, 'TWO'],
       ['list', 'l']], posix=1)
program('shared memory manager at the end', [
    ['m=SharedMemoryManager'], ['x=m.SharedMemory', 10], ['x.close'],
    ['m.SharedMemory', 0], ['m.SharedMemory', -1],
    ['m.ShareableList', [[1]]], ['segments', 'm']], posix=1)
program('shared memory manager before its start', [
    ['m=SharedMemoryManager', False], ['m.SharedMemory', 10],
    ['m.ShareableList', [1]], ['m.list'], ['m.Queue'],
    ['s=m.get_server'], ['children']], posix=1)

# ---- pools of a manager ----

program('pool of a manager', [
    ['m=Manager'], ['p=m.Pool', 2], ['p.apply', 'add', t(1, 2, 3)],
    ['p.apply', 'kw', t(1), d(a=2)], ['p.apply', 'div', t(1, 0)],
    ['p.map', 'sq', [1, 2, 3]], ['p.map', 'sq', [1, 2, 3, 4, 5], 2],
    ['p.starmap', 'div', [t(9, 2), t(8, 4)]], ['p.map', 'fail', ['x']],
    ['r=p.apply_async', 'sq', t(7)], ['r.get'], ['r.ready'],
    ['r.successful'], ['r.wait'], ['r.get', 1],
    ['r=p.apply_async', 'kw', t(), d(k=1)], ['r.get'],
    ['r=p.apply_async', 'slow', t(0.5, 'late')], ['r.ready'],
    ['r.successful'], ['r.get', 0.01], ['r.wait', 0.01], ['r.get'],
    ['r=p.map_async', 'sq', [3, 4]], ['r.get'],
    ['r=p.map_async', 'fail', ['y']], ['r.wait'], ['r.successful'],
    ['r.get'], ['r=p.starmap_async', 'div', [t(6, 3)], 1], ['r.get'],
    ['i=p.imap', 'sq', [1, 2, 3]], ['all', 'i'],
    ['i=p.imap', 'sq', [1, 2, 3], 2], ['all', 'i'],
    ['i=p.imap_unordered', 'sq', [1, 2, 3], 2], ['sorted', 'i'],
    ['i=p.imap', 'fail', ['z']], ['all', 'i'], ['children'],
    ['p.close'], ['p.join'], ['p.map', 'sq', [1]], ['free', 'p'],
    ['sleep', 0.2], ['m.shutdown']])
program('pool of a manager with an initializer', [
    ['m=Manager'], ['p=ManagerPool', 'm', 1, 'init', t(5)],
    ['p.apply', 'getinit', t(0)],
    ['q=ManagerPool', 'm', 1, None, [], 1], ['x=q.map', 'pid', [1, 2, 3], 1],
    ['distinct', 'x'], ['p.terminate'], ['p.join'],
    ['p.apply', 'sq', t(1)], ['m.Pool', 0]])

# ---- the other serializer ----

program('xmlrpclib', [
    ['m=Manager', None, None, None, 'xmlrpclib'],
    ['l=m.list', [1, 'two', None, 2.5, True]], ['l.append', 3],
    ['l.append', [4, [5]]], ['l[]', 1], ['l[]', -1], ['l[]!', 0, 'x'],
    ['len', 'l'], ['str', 'l'], ['l.pop'], ['l.append', t(1, 2)],
    ['l[]', -1],
    ['l.append', 2147483648], ['l.append', -2147483648],
    ['d=m.dict', d(a=1)], ['d.update', d(b=[2])], ['d.get', 'b'],
    ['d.copy'], ['d[]!', 'c', d(x=None)], ['d[]', 'c'],
    ['str', 'd'],
    ['n=m.Namespace'], ['n.x!', 5], ['n.x'],
    ['q=m.Queue'], ['q.put', 'a<b&c'], ['q.get'], ['q.empty'],
    ['k=m.Lock'], ['k.acquire'], ['k.release'],
    ['v=m.Value', 'i', 7], ['v.value!', 8], ['v.value'],
    ['p=Process', 'w', ['l', 'd']], ['p.start'], ['p.join'], ['l[]', 0],
    ['d.get', 'w'], ['children']],
    w=[['l[]!', 0, 'from w'], ['d[]!', 'w', [1]], ['len', 'l']])
program('a serializer that is not there', [
    ['Manager', None, None, None, 'json']])

# ---- structures ----

program('structures', [
    ['sizeof', 'Point'], ['sizeof', 'Mixed'], ['sizeof', 'Nested'],
    ['sizeof', 'Either'],
    ['s=Struct', 'Value', 'Point', [1, 2.5]], ['repr', 's'],
    ['s.x'], ['s.y'], ['s.x!', 7], ['s.x'], ['s.z'],
    ['s.x!', 'text'], ['s.acquire'], ['s.y!', -1], ['s.release'],
    ['field', 's', 'y'], ['p=Process', 'w', ['s']], ['p.start'],
    ['p.join'], ['s.x'],
    ['r=Struct', 'RawValue', 'Point', [3]], ['r.x'], ['r.y'],
    ['r.y!', None], ['r.nothing'],
    ['c=structcopy', 'r'], ['c.x!', 9], ['r.x'], ['c.x'],
    ['Struct', 'RawValue', 'Point', [1, 2, 3]],
    ['Struct', 'RawValue', 'Point', ['a']]],
    w=[['s.x'], ['s.x!', 100], ['field', 's', 'y']])
program('fields', [
    ['s=Struct', 'Value', 'Mixed', [b('q'), -5, 300, 2**40, t(1, 2),
                                   b('abc'), 0.1]],
    ['s.a'], ['s.b'], ['s.c'], ['s.d'], ['field', 's', 'e'],
    ['s.f'], ['s.g'], ['s.f!', b('12345')], ['s.f'],
    ['s.f!', b('123456')], ['s.f!', b('x')], ['s.f'], ['s.f!', 'text'],
    ['s.e!', t('a')], ['s.e!', 5], ['s.a!', b('ab')], ['s.a!', b('')], ['s.b!', 1.5], ['s.b!', 2**33 + 1],
    ['s.b'], ['s.e!', t(7, 8, 9)], ['field', 's', 'e'],
    ['s.e!', t(6)], ['field', 's', 'e'], ['s.e!', t(7, 8)],
    ['s.e!', t(1, 2, 3, 4)], ['field', 's', 'e', 1],
    ['n=Struct', 'RawValue', 'Nested', [1, t(2, 3), t(t(4, 5), t(6)), 7]],
    ['field', 'n'], ['setfield', 50, 'n', 'p', 'y'],
    ['setfield', 60, 'n', 'q', 1, 'x'], ['field', 'n'],
    ['p=Process', 'w', ['n', 's']], ['p.start'], ['p.join'],
    ['field', 'n'], ['s.b'],
    ['u=Struct', 'RawValue', 'Either', [0x01020304]],
    ['setfield', t(1, 2, 3), 'n', 'p'],
    ['setfield', t(t(1), 5), 'n', 'q'], ['setfield', 5, 'n', 'p'],
    ['setfield', t(t('a')), 'n', 'q'], ['field', 'n', 'q'],
    ['field', 'u', 'b'], ['u.h'], ['u.h!', -1], ['u.i']],
    w=[['field', 'n'], ['setfield', -1, 'n', 'n'],
       ['setfield', t(0.5, 0.25), 'n', 'p'], ['s.f'], ['s.b!', 77]])
program('arrays of structures', [
    ['l=StructArray', 'Array', 'Point', [t(1, 2), t(3), t()]],
    ['len', 'l'], ['structs', 'l'], ['field', 'l', 0, 'x'],
    ['setfield', 9, 'l', 2, 'y'], ['p=Process', 'w', ['l']], ['p.start'],
    ['p.join'], ['structs', 'l'],
    ['r=StructArray', 'RawArray', 'Mixed', 2], ['len', 'r'],
    ['structs', 'r'], ['setfield', b('z'), 'r', 1, 'f'],
    ['structs', 'r'], ['c=structcopy', 'r'],
    ['setfield', 5, 'c', 0, 'b'], ['structs', 'r'], ['structs', 'c'],
    ['field', 'r', 5], ['StructArray', 'RawArray', 'Point', [t(1, 2, 3)]]],
    w=[['repeat', 2, [['structs', 'l'], ['setfield', -4, 'l', 1, 'x']]]])

# ---- a program that dies ----

program('leaks', [
    ['l=Lock'], ['e=Event'], ['x=SharedMemory', None, True, 10], ['kill']],
    posix=1)


# ---- random programs ----

class Maker:
    def __init__(self, seed):
        self.r = random.Random(seed)

    def scalar(self):
        return self.r.choice([
            None, True, False, 0, 1, 2, -3, 77, 2**35, 0.5, -2.25, '', 'a',
            'bc', 'caf\xe9', b('xy'), t(1, 2), t()])

    def item(self):
        r = self.r.random()
        if r < 0.1:
            return [self.scalar() for _ in range(self.r.randrange(4))]
        if r < 0.15:
            return d(k=self.scalar())
        return self.scalar()

    def index(self):
        return self.r.randrange(-8, 9)

    def bound(self):
        return self.r.choice([None, self.r.randrange(-9, 10)])

    def slice(self):
        return [self.bound(), self.bound(),
                self.r.choice([None, 1, 1, 2, 3, -1, -2])]

    def m_list(self):
        c = self.r.choice
        yield ['m=Manager']
        yield ['l=m.list', [self.scalar() for _ in range(6)]]
        for _ in range(22):
            yield c([
                lambda: ['l[]', self.index()],
                lambda: ['l[]!', self.index(), self.item()],
                lambda: ['l[]~', self.index()],
                lambda: ['l[:]', *self.slice()],
                lambda: ['l[:]!', *self.slice(),
                         [self.scalar() for _ in range(self.r.randrange(4))]],
                lambda: ['l[:]~', *self.slice()],
                lambda: ['l.append', self.item()],
                lambda: ['l.extend', [self.item(), self.scalar()]],
                lambda: ['l.insert', self.index(), self.item()],
                lambda: ['l.pop'],
                lambda: ['l.pop', self.index()],
                lambda: ['l.remove', self.scalar()],
                lambda: ['l.index', self.scalar()],
                lambda: ['l.count', self.scalar()],
                lambda: ['l.reverse'],
                lambda: ['in', self.scalar(), 'l'],
                lambda: ['len', 'l']])()
            if self.r.random() < 0.4:
                yield ['str', 'l']
        yield ['str', 'l']

    def m_sort(self):
        yield ['m=Manager']
        for _ in range(8):
            kind = self.r.randrange(4)
            yield ['l=m.list', [
                [lambda: self.r.randrange(-9, 9),
                 lambda: self.r.choice([1.5, -2, True, 0, 2**70, 1e10]),
                 lambda: self.r.choice(['a', 'B', '', 'ab', '\xe9', 'z']),
                 lambda: t(self.r.randrange(3), self.r.choice('ab'))
                 ][kind]() for _ in range(self.r.randrange(12))]]
            yield ['l.sort']
            yield ['str', 'l']

    def m_dict(self):
        c = self.r.choice
        def key():
            return c(['a', 'b', 1, 2, True, 1.0, None, t(1), 'c', b('a')])
        yield ['m=Manager']
        yield ['d=m.dict', d(a=self.item(), z=self.item())]
        for _ in range(24):
            yield c([
                lambda: ['d[]', key()], lambda: ['d[]!', key(), self.item()],
                lambda: ['d[]!', key(), self.item()],
                lambda: ['d[]~', key()], lambda: ['d.get', key()],
                lambda: ['d.get', key(), self.item()],
                lambda: ['d.pop', key()],
                lambda: ['d.pop', key(), self.item()],
                lambda: ['d.popitem'],
                lambda: ['d.setdefault', key(), self.item()],
                lambda: ['d.update', {'d': [[key(), self.item()]]}],
                lambda: ['d.keys'], lambda: ['d.items'],
                lambda: ['d.values'], lambda: ['in', key(), 'd'],
                lambda: ['len', 'd']])()
            if self.r.random() < 0.4:
                yield ['str', 'd']
        yield ['str', 'd']

    def number(self, code):
        if code in 'fd':
            return self.r.choice([0, 1, -1.5, 0.1, 1e20, 3, True])
        return self.r.choice([0, 1, -1, 127, 128, 255, 256, -129, 32767,
                              65536, 2**31, 2**32, -2**31, 2**63, 5, True])

    def m_array(self):
        code = self.r.choice('bBhHiIlLqQfd')
        yield ['m=Manager']
        yield ['a=m.Array', code, [1, 2, 3, 4, 5]]
        for _ in range(16):
            yield self.r.choice([
                lambda: ['a[]', self.index()],
                lambda: ['a[]!', self.index(), self.number(code)],
                lambda: ['a[]!', self.index(), self.number(code)],
                lambda: ['str', 'a']])()

    def shared(self):
        for _ in range(4):
            code = self.r.choice('bBhHiIlLqQfd')
            kind = self.r.choice(['Array', 'RawArray'])
            yield ['a=' + kind, code, [self.number(code) for _ in range(6)]]
            yield ['a[:]', None, None]
            for _ in range(7):
                yield self.r.choice([
                    lambda: ['a[]', self.index()],
                    lambda: ['a[]!', self.index(), self.number(code)],
                    lambda: ['a[:]', *self.slice()],
                    lambda: ['a[:]!', *self.slice(), [
                        self.number(code)
                        for _ in range(self.r.randrange(4))]]])()
            yield ['a[:]', None, None]

    def shareable(self):
        def scalar():
            return self.r.choice([
                None, True, 0, -5, 2**62, 2**63, 0.5, '', 'abc', 'x' * 8,
                '\xe9' * 4, 'y' * 17, b(''), b('ab'), b('z' * 9)])
        yield ['l=ShareableList', [scalar() for _ in range(6)]]
        yield ['list', 'l']
        for _ in range(16):
            yield self.r.choice([
                lambda: ['l[]', self.r.randrange(-6, 9)],
                lambda: ['l[]!', self.r.randrange(-6, 9), scalar()],
                lambda: ['l[]!', self.r.randrange(-6, 9), scalar()],
                lambda: ['l.count', scalar()],
                lambda: ['l.index', scalar()], lambda: ['l.format']])()
        yield ['list', 'l']
        yield ['l.format']
        yield ['s=l.shm']
        yield ['s.close']
        yield ['s.unlink']

    def queue(self):
        kind = self.r.choice(['Queue', 'JoinableQueue'])
        yield ['m=Manager']
        yield ['q=m.' + kind, 3]
        for _ in range(20):
            yield self.r.choice([
                ['q.put', self.item(), False], ['q.put_nowait', self.item()],
                ['q.put', self.item(), True, 0.01], ['q.get', False],
                ['q.get_nowait'], ['q.get', True, 0.01], ['q.qsize'],
                ['q.empty'], ['q.full'], ['q.task_done']])

    def pool(self):
        yield ['p=' + self.r.choice(['Pool', 'ThreadPool']),
               self.r.randrange(1, 4)]
        for _ in range(10):
            items = [self.r.randrange(-9, 20)
                     for _ in range(self.r.randrange(9))]
            pairs = [t(i, self.r.randrange(0, 6)) for i in items]
            chunk = self.r.choice([None, 1, 2, 5])
            yield from self.r.choice([
                [['p.map', 'sq', items, chunk]],
                [['p.starmap', 'div', pairs, chunk or 1]],
                [['r=p.imap', 'sq', items, chunk or 1], ['all', 'r']],
                [['r=p.imap_unordered', 'sq', items, chunk or 1],
                 ['sorted', 'r']],
                [['r=p.map_async', 'fail', [str(i) for i in items[:1]], chunk], ['r.get']],
                [['p.apply', 'add', items]]])


def random_programs(count):
    kinds = [('m_list', 24), ('m_dict', 24), ('m_sort', 6), ('m_array', 12),
             ('shared', 18), ('shareable', 12), ('queue', 6), ('pool', 8)]
    assert sum(n for _, n in kinds) == count
    for kind, n in kinds:
        for seed in range(n):
            p = {'title': '%s %d' % (kind, seed),
                 'main': list(getattr(Maker(seed), kind)())}
            # a long has 32 bits on Windows
            codes = {s[1] for s in p['main'] if 'rray' in s[0]}
            if codes & {'l', 'L'} or kind == 'm_array' and \
                    not codes & {'q', 'Q', 'f', 'd'}:
                p['posix'] = 1
            yield p
