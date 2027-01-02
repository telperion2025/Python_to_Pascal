import _typing


def t(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, repr(r))
    except Exception as e:
        print(label, type(e).__name__, str(e))


print('name', repr(_typing.__name__))
print('attrs', sorted(x for x in dir(_typing) if not x.startswith('__')))
print('idfunc_1', repr(_typing._idfunc(5)))
print('idfunc_2', repr(_typing._idfunc('a')))
print('idfunc_3', repr(_typing._idfunc(None)))
print('idfunc_4', repr(_typing._idfunc([1, 2])))
t('idfunc_0', _typing._idfunc)
t('idfunc_2args', _typing._idfunc, 1, 2)

# the class objects
for n in ['TypeVar', 'ParamSpec', 'ParamSpecArgs', 'ParamSpecKwargs',
          'TypeVarTuple', 'Generic', 'TypeAliasType']:
    c = getattr(_typing, n)
    print('cls_%s' % n, c.__name__, c.__module__, c.__qualname__,
          repr(c))

# TypeVar
T = _typing.TypeVar('T')
print('T repr', repr(T))
print('T name', T.__name__)
print('T module', T.__module__)
print('T cov', T.__covariant__, T.__contravariant__, T.__infer_variance__)
print('T bound', T.__bound__)
print('T constraints', T.__constraints__)
print('T eq self', T == T, T != T)
U = _typing.TypeVar('T')
V = _typing.TypeVar('V')
print('T U eq', T == U, T != U)
print('T V eq', T == V, T != V)
print('T hash self', hash(T) == hash(T))
print('T U hash', hash(T) == hash(U))
print('T reduce', repr(T.__reduce__()))
T.foo = 1
print('T attr', T.foo)
del T.foo
print('T attr del', hasattr(T, 'foo'))
print('T mro entries', end=' ')
t('T mro', T.__mro_entries__, (int,))
for i, nm in enumerate(['A', 'B', 'T_co', 'x', 'TypeVar', '_T']):
    v = _typing.TypeVar(nm)
    print('tv_%d' % i, repr(v), v.__name__)
print('tv cov', repr(_typing.TypeVar('T', covariant=True)))
print('tv contra', repr(_typing.TypeVar('T', contravariant=True)))
print('tv infer', repr(_typing.TypeVar('T', infer_variance=True)))
print('tv cov int', repr(_typing.TypeVar('T', covariant=1)))
print('tv kw name', repr(_typing.TypeVar(name='T')))
t('tv_0', _typing.TypeVar)
t('tv_2', _typing.TypeVar, 'A', 'B')
t('tv_3', _typing.TypeVar, 'A', 'B', 'C')
t('tv_name_int', _typing.TypeVar, 1)
t('tv_name_bytes', _typing.TypeVar, b'a')
t('tv_name_none', _typing.TypeVar, None)
t('tv_bad_kw', _typing.TypeVar, 'T', bogus=1)
t('tv_cov_str', _typing.TypeVar, 'T', covariant='x', bogus=2)

# ParamSpec
P = _typing.ParamSpec('P')
print('P repr', repr(P))
print('P name', P.__name__)
print('P module', P.__module__)
print('P cov', P.__covariant__, P.__contravariant__, P.__infer_variance__)
print('P bound', P.__bound__)
print('P eq self', P == P)
Q = _typing.ParamSpec('P')
print('P Q eq', P == Q, hash(P) == hash(Q))
print('P reduce', repr(P.__reduce__()))
pa = P.args
pk = P.kwargs
print('pa repr', repr(pa))
print('pk repr', repr(pk))
print('pa origin', pa.__origin__ is P)
print('pk origin', pk.__origin__ is P)
print('pa eq', pa == P.args, pa == pk, pa != pk)
print('pa types', type(pa).__name__, type(pk).__name__)
print('pa module', type(pa).__module__, type(pk).__module__)
t('pa call', pa)
t('pk call', pk)
print('P args again', P.args == pa, P.kwargs == pk)
for i, nm in enumerate(['P', 'P2', '_P']):
    v = _typing.ParamSpec(nm)
    print('ps_%d' % i, repr(v), v.__name__)
print('ps cov', repr(_typing.ParamSpec('P', covariant=True)))
t('ps_0', _typing.ParamSpec)
t('ps_2', _typing.ParamSpec, 'A', 'B')
t('ps_name_int', _typing.ParamSpec, 1)
t('ps_bad_kw', _typing.ParamSpec, 'P', bogus=1)

# ParamSpecArgs and ParamSpecKwargs classes
print('pa cls', _typing.ParamSpecArgs.__name__,
      _typing.ParamSpecArgs.__module__)
print('pk cls', _typing.ParamSpecKwargs.__name__,
      _typing.ParamSpecKwargs.__module__)
t('pa cls call', _typing.ParamSpecArgs)
t('pk cls call', _typing.ParamSpecKwargs)

# TypeVarTuple
Ts = _typing.TypeVarTuple('Ts')
print('Ts repr', repr(Ts))
print('Ts name', Ts.__name__)
print('Ts module', Ts.__module__)
print('Ts eq self', Ts == Ts)
Us = _typing.TypeVarTuple('Ts')
print('Ts Us eq', Ts == Us, hash(Ts) == hash(Us))
print('Ts reduce', repr(Ts.__reduce__()))
for i, nm in enumerate(['Ts', 'Args', '_Ts']):
    v = _typing.TypeVarTuple(nm)
    print('tvt_%d' % i, repr(v), v.__name__)
t('tvt_0', _typing.TypeVarTuple)
t('tvt_2', _typing.TypeVarTuple, 'A', 'B')
t('tvt_name_int', _typing.TypeVarTuple, 1)
t('tvt_bad_kw', _typing.TypeVarTuple, 'Ts', bogus=1)

# Generic
G = _typing.Generic
print('G repr', repr(G))
print('G name', G.__name__, G.__module__)
G.foo = 1
print('G mut', G.foo)
del G.foo
print('G del', hasattr(G, 'foo'))
print('G inst type', type(G()).__name__)

# TypeAliasType
A = _typing.TypeAliasType('X', int)
print('A repr', repr(A))
print('A name', A.__name__)
print('A value', A.__value__)
print('A module', A.__module__)
print('A params', A.__type_params__)
print('A parameters', A.__parameters__)
print('A eq self', A == A)
B = _typing.TypeAliasType('X', int)
print('A B eq', A == B, A != B, hash(A) == hash(B))
print('A reduce', repr(A.__reduce__()))
C = _typing.TypeAliasType('Y', list[int])
print('C repr', repr(C))
print('C value', repr(C.__value__))
t('A sub', A.__getitem__, int)
t('ta_0', _typing.TypeAliasType)
t('ta_1', _typing.TypeAliasType, 'X')
t('ta_3', _typing.TypeAliasType, 'X', int, 1)
t('ta_name_int', _typing.TypeAliasType, 1, int)
print('ta value any', repr(_typing.TypeAliasType('Z', 1)))
for i, (nm, val) in enumerate([('X', int), ('Y', str), ('Z', bytes),
                               ('W', float)]):
    v = _typing.TypeAliasType(nm, val)
    print('ta_%d' % i, repr(v), v.__name__, repr(v.__value__))

# PEP 695 syntax
def f[T](x: T) -> T:
    return x

print('f name', f.__name__)
print('f params', f.__type_params__)
print('f params0', f.__type_params__[0].__name__)
print('f call', f(5), f('a'))

def h[T](x: T, y: T) -> T:
    return x

print('h params', h.__type_params__)
print('h call', h(1, 2))

type X = int
print('X repr', repr(X))
print('X name', X.__name__)
print('X value', X.__value__)
print('X module', X.__module__)
print('X params', X.__type_params__)

type Y[T] = list[T]
print('Y repr', repr(Y))
print('Y params', Y.__type_params__)
print('Y params0', Y.__type_params__[0].__name__)
print('Y value', repr(Y.__value__))

type Z = tuple[int, str]
print('Z value', repr(Z.__value__))

# more of each family
for i, nm in enumerate(['T1', 'T2', 'K', 'V', 'AnyStr']):
    v = _typing.TypeVar(nm)
    print('more_tv_%d' % i, repr(v), v.__name__, v.__covariant__)
for i, nm in enumerate(['P1', 'P2', 'Q']):
    v = _typing.ParamSpec(nm)
    print('more_ps_%d' % i, repr(v), v.__name__, v.args == v.args)
for i, nm in enumerate(['Ts1', 'Ts2']):
    v = _typing.TypeVarTuple(nm)
    print('more_tvt_%d' % i, repr(v), v.__name__)
for i, (nm, val) in enumerate([('A1', int), ('A2', str), ('A3', list),
                               ('A4', dict), ('A5', tuple)]):
    v = _typing.TypeAliasType(nm, val)
    print('more_ta_%d' % i, repr(v), v.__name__, repr(v.__value__))

def f2[T](x: T) -> T:
    return x

def f3[T](x: T) -> T:
    return x

print('f2 params', f2.__type_params__)
print('f3 params', f3.__type_params__)
print('f2 neq f3', f2.__type_params__[0] != f3.__type_params__[0])
print('f2 call', f2(1.5), f2(None), f2([1]))

type X2 = int
type X3 = str
print('X2 X3', repr(X2), repr(X3), X2 == X3, X2 != X3)
print('X2 value eq', X2.__value__ == int, X3.__value__ == str)

print('T class attrs', _typing.TypeVar.__name__,
      _typing.TypeVar.__module__, repr(_typing.TypeVar))
print('P class attrs', _typing.ParamSpec.__name__,
      _typing.ParamSpec.__module__, repr(_typing.ParamSpec))
print('Ts class attrs', _typing.TypeVarTuple.__name__,
      _typing.TypeVarTuple.__module__, repr(_typing.TypeVarTuple))
print('G class attrs', _typing.Generic.__name__,
      _typing.Generic.__module__, repr(_typing.Generic))
print('TA class attrs', _typing.TypeAliasType.__name__,
      _typing.TypeAliasType.__module__, repr(_typing.TypeAliasType))

t('tv mro bad', T.__mro_entries__, 1)
t('ps mro', P.__mro_entries__, (int,))
t('tvt mro', Ts.__mro_entries__, (int,))
t('tv mro ok', T.__mro_entries__, (int,))
print('done typing', repr(_typing.TypeVar('End')))
