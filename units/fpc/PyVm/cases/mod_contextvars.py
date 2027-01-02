import _contextvars


def norm(s):
    """replace the addresses in reprs, which change from run to run"""
    out = []
    i = 0
    while i < len(s):
        if s.startswith('0x', i):
            j = s.find('>', i)
            if j == -1:
                j = len(s)
            out.append('0xADDR')
            i = j
        else:
            out.append(s[i])
            i += 1
    return ''.join(out)


def t(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, repr(r))
    except Exception as e:
        print(label, type(e).__name__, norm(str(e)))


print('name', repr(_contextvars.__name__))
print('attrs', sorted(x for x in dir(_contextvars)
                      if not x.startswith('__')))

# ContextVar basics
v = _contextvars.ContextVar('v')
print('v name', v.name)
print('v get default', v.get(None))
print('v get default2', v.get(42))
print('v get missing', end=' ')
t('v get missing', v.get)
v.set(1)
print('v get', v.get())
tok = v.set(2)
print('v get2', v.get())
v.reset(tok)
print('v after reset', v.get())
print('tok var', tok.var is v)
print('tok old', repr(tok.old_value))
print('tok missing', repr(_contextvars.Token.MISSING))
t0 = _contextvars.ContextVar('z').set(1)
print('tok old missing', t0.old_value is _contextvars.Token.MISSING)
print('var repr', norm(repr(v)))
print('tok repr', norm(repr(tok)))

# defaults
w = _contextvars.ContextVar('w', default=5)
print('w default', w.get())
print('w default get', w.get(99))
w.set(7)
print('w set', w.get(), w.get(99))
tokw = w.set(8)
w.reset(tokw)
print('w reset', w.get())
x = _contextvars.ContextVar('x', default=None)
print('x default', x.get())

# many variables
vars_ = [_contextvars.ContextVar('v%d' % i, default=i) for i in range(10)]
print('many defaults', [u.get() for u in vars_])
for i, u in enumerate(vars_):
    u.set(i * 10)
print('many set', [u.get() for u in vars_])
toks = [u.set(i) for i, u in enumerate(vars_)]
print('many set2', [u.get() for u in vars_])
for u, tk in zip(vars_, toks):
    u.reset(tk)
print('many reset', [u.get() for u in vars_])

# contexts
ctx = _contextvars.copy_context()
print('ctx type', type(ctx).__name__)
print('ctx run', ctx.run(v.get))
v.set(10)
print('ctx run2', ctx.run(v.get))
print('outside', v.get())
print('ctx run3', ctx.run(v.get, 77))
print('outside2', v.get())
c2 = _contextvars.Context()
print('c2 run', c2.run(v.get, 99))
print('c2 after', v.get())
print('c2 run set', norm(repr(c2.run(v.set, 55))))
print('c2 get', c2.run(v.get))
print('outside3', v.get())

# a context keeps its own values
c3 = _contextvars.Context()
v.set(1)
c3.run(v.set, 2)
print('c3 own', c3.run(v.get))
print('global own', v.get())
c4 = _contextvars.copy_context()
print('c4 copy', c4.run(v.get))
v.set(3)
print('c4 after', c4.run(v.get))
print('global after', v.get())

# run returns the result and raises through
def add(a, b):
    return a + b

print('run add', c2.run(add, 2, 3))
def boom():
    raise ValueError('boom')

t('run boom', c2.run, boom)
print('after boom', v.get())

# errors
t('cv_0', _contextvars.ContextVar)
t('cv_2', _contextvars.ContextVar, 'a', 'b')
t('cv_int', _contextvars.ContextVar, 1)
t('cv_kw', _contextvars.ContextVar, name='v')
t('get_2', v.get, 1, 2)
t('set_0', v.set)
t('set_2', v.set, 1, 2)
t('reset_0', v.reset)
t('reset_2', v.reset, 1, 2)
t('reset_bad', v.reset, 1)
t('reset_str', v.reset, 'x')
tk = v.set(9)
t('reset_other', v.reset, _contextvars.ContextVar('q').set(1))
v.reset(tk)
t('reset_twice', v.reset, tk)
t('tok_attrs', getattr, tk, 'bogus')
t('run_0', ctx.run)
t('run_bad', ctx.run, 1)
t('ctx_call', ctx, 1)
t('copy_1', _contextvars.copy_context, 1)
t('ctx_new_1', _contextvars.Context, 1)
t('ctx_hash', hash, ctx)
print('var hash varies', isinstance(hash(v), int))

# equality
ca = _contextvars.Context()
cb = _contextvars.Context()
print('ctx eq empty', ca == cb, ca != cb)
va = _contextvars.ContextVar('va')
ca.run(va.set, 1)
print('ctx eq filled', ca == cb, ca != cb)
cb.run(va.set, 1)
print('ctx eq same', ca == cb)
cb.run(va.set, 2)
print('ctx eq diff', ca == cb, ca != cb)
print('var eq', v == v, v != v)
v2 = _contextvars.ContextVar('v')
print('var eq2', v == v2, hash(v) == hash(v2))

# tokens in a copied context
v.set(100)
cc = _contextvars.copy_context()
tk2 = cc.run(v.set, 200)
print('cc value', cc.run(v.get))
cc.run(v.reset, tk2)
print('cc reset', cc.run(v.get))
print('global still', v.get())

# more context operations
for i in range(10):
    u = _contextvars.ContextVar('u%d' % i, default=-1)
    u.set(i)
    c = _contextvars.copy_context()
    print('loop_%d' % i, c.run(u.get), u.get())
    c.run(u.set, i * 2)
    print('loop2_%d' % i, c.run(u.get), u.get())

# nested runs with different contexts
v.set(1)
outer = _contextvars.copy_context()
inner_ctx = _contextvars.copy_context()
def inner():
    return v.get()
def middle():
    v.set(2)
    return inner_ctx.run(inner), v.get()
print('nested', outer.run(middle))
print('nested after', v.get())
t('reenter', outer.run, outer.run, inner)

# run with kwargs
def kw(a, b=0):
    return a + b
print('run kw', c2.run(kw, 1, b=2))

# a context is entered and left on error
def boom2():
    v.set(999)
    raise KeyError('x')
try:
    c2.run(boom2)
except KeyError:
    pass
print('after err ctx', c2.run(v.get))
print('after err global', v.get())

# set returns a token each time
v.set(1)
t1 = v.set(2)
t2 = v.set(3)
print('two tokens', t1 is not t2, t1.old_value, t2.old_value)
v.reset(t2)
print('reset t2', v.get())
v.reset(t1)
print('reset t1', v.get())

# variables are independent
a1 = _contextvars.ContextVar('a1')
a2 = _contextvars.ContextVar('a2')
a1.set(1)
print('indep', a2.get('dflt'), a1.get())
a2.set(2)
print('indep2', a1.get(), a2.get())

# get with default does not set
b1 = _contextvars.ContextVar('b1')
print('get dflt', b1.get(5), b1.get(6))
print('get dflt2', b1.get('x'))

# more error cases
t('cv_bytes', _contextvars.ContextVar, b'v')
t('cv_none', _contextvars.ContextVar, None)
t('cv_3', _contextvars.ContextVar, 'a', 1, 2)
t('set_kw', v.set, value=1)
t('get_kw', v.get, default=1)
t('reset_kw', v.reset, token=tk)
t('run_kw_callable', ctx.run, callable=add)
t('copy_kw', _contextvars.copy_context, x=1)
t('ctx_new_kw', _contextvars.Context, x=1)
t('tok_var_set', setattr, tk, 'var', v)
t('tok_old_set', setattr, tk, 'old_value', 1)

# token attributes are read only
print('tok var name', tk.var.name)
print('tok old now', repr(tk.old_value))

# context var in default of another
c1 = _contextvars.ContextVar('c1', default=1)
c2v = _contextvars.ContextVar('c2v', default=c1)
print('var default', c2v.get() is c1)

# done
print('done ctx', v.get(), len(vars_))

# final block
for i in range(15):
    w2 = _contextvars.ContextVar('w%d' % i)
    w2.set(i)
    cx = _contextvars.copy_context()
    tk3 = cx.run(w2.set, i + 100)
    print('fin_%d' % i, cx.run(w2.get), w2.get(),
          cx.run(w2.reset, tk3) is None, cx.run(w2.get, 'dflt'))
print('fin global', [u.get() for u in vars_][:5])
ca2 = _contextvars.Context()
cb2 = _contextvars.Context()
print('fin eq', ca2 == cb2)
va2 = _contextvars.ContextVar('va2')
ca2.run(va2.set, 1)
print('fin eq2', ca2 == cb2, ca2 != cb2)
print('fin run', ca2.run(va2.get), cb2.run(va2.get, 'none'))
print('fin done', _contextvars.copy_context().run(v.get))
print('fin done2', _contextvars.Context().run(v.get, 'empty'))
for i in range(5):
    print('fin2_%d' % i, _contextvars.ContextVar('z%d' % i).get(i))
print('fin3', _contextvars.ContextVar('last').get('end'))
print('fin4', _contextvars.copy_context().run(lambda: 42))
print('fin5', len([1, 2, 3]))
print('fin6', _contextvars.ContextVar('f6').get(6))
print('fin7', _contextvars.ContextVar('f7').get(7))
print('fin8', _contextvars.copy_context().run(v.get))
