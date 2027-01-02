import sys

print('--- basic events')
ev = []


def tr(frame, event, arg):
    a = arg
    if event == 'exception':
        a = arg[0].__name__
    elif event in ('call', 'line', 'opcode'):
        a = None
    elif event == 'return':
        a = repr(arg)[:12]
    ev.append((event, frame.f_lineno, frame.f_code.co_name, a))
    return tr


def one():
    return 1


def loop():
    s = 0
    for i in range(3):
        s += i
    return s


def cond(x):
    if x:
        a = 1
    else:
        a = 2
    return a


sys.settrace(tr)
one()
loop()
cond(1)
cond(0)
sys.settrace(None)
for e in ev:
    print(e)

print('--- exception caught')
ev = []


def f():
    x = 1
    try:
        1 / 0
    except ZeroDivisionError:
        x = 2
    return x


sys.settrace(tr)
f()
sys.settrace(None)
for e in ev:
    print(e)

print('--- exception propagates')
ev = []


def inner():
    1 / 0


def outer():
    inner()
    return 5


sys.settrace(tr)
try:
    outer()
except ZeroDivisionError:
    pass
sys.settrace(None)
for e in ev:
    print(e)

print('--- generator')
ev = []


def g():
    yield 1
    yield 2


sys.settrace(tr)
gg = g()
next(gg)
next(gg)
sys.settrace(None)
for e in ev:
    print(e)

print('--- profile')
pev = []


def prof(frame, event, arg):
    a = arg
    if event in ('c_call', 'c_return', 'c_exception'):
        a = getattr(arg, '__name__', repr(arg)[:20])
    elif event == 'return':
        a = repr(arg)[:12]
    else:
        a = None
    pev.append((event, frame.f_lineno, frame.f_code.co_name, a))


def pf():
    x = len([1, 2])
    return x


sys.setprofile(prof)
pf()
try:
    outer()
except ZeroDivisionError:
    pass
sys.setprofile(None)
for e in pev:
    print(e)

print('--- no line events')
ev = []


def trn(frame, event, arg):
    if event == 'call':
        frame.f_trace_lines = False
    ev.append((event, frame.f_lineno, frame.f_code.co_name))
    return trn


sys.settrace(trn)
pf()
sys.settrace(None)
for e in ev:
    print(e)

print('--- opcode events')
ev = []


def tro(frame, event, arg):
    ev.append((event, frame.f_lineno))
    if event == 'call':
        frame.f_trace_opcodes = True
    return tro


def w():
    i = 0
    while i < 2:
        i = i + 1
    return i


sys.settrace(tro)
w()
sys.settrace(tro)
ev = []
w()
sys.settrace(None)
for e in ev:
    print(e)

print('--- current frame not traced')
ev = []


def trc(frame, event, arg):
    ev.append((event, frame.f_lineno, frame.f_code.co_name))
    return trc


def selftrace():
    sys.settrace(trc)
    x = 1
    return x


selftrace()
print(ev)
sys.settrace(None)

print('--- jump backward')
ev = []
jumped = []


def trj(frame, event, arg):
    ev.append((event, frame.f_lineno))
    if event == 'line' and frame.f_lineno == 214 and not jumped:
        jumped.append(1)
        frame.f_lineno = 213
    return trj


def j():
    a = 0
    b = 0
    a = 1
    b = 2
    return a + b


sys.settrace(trj)
r = j()
sys.settrace(None)
print(r)
for e in ev:
    print(e)

print('--- jump forward')
ev = []
jumped = []


def trk(frame, event, arg):
    ev.append((event, frame.f_lineno))
    if event == 'line' and frame.f_lineno == 243 and not jumped:
        jumped.append(1)
        frame.f_lineno = 245
    return trk


def k():
    a = 0
    b = 0
    c = 0
    a = 1
    b = 2
    c = 3
    return a + b + c


sys.settrace(trk)
r = k()
sys.settrace(None)
print(r)
for e in ev:
    print(e)

print('--- call tracing')


def foo(x):
    return x * 2


print(sys.call_tracing(foo, (21,)))
print(sys.gettrace())
print(sys.getprofile())
