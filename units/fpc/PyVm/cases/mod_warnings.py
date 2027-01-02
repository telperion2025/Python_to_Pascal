import _warnings
import warnings


def t(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, repr(r))
    except Exception as e:
        print(label, type(e).__name__, str(e))


print('name', repr(_warnings.__name__))
print('lib name', repr(warnings.__name__))
print('attrs', sorted(x for x in dir(_warnings)
                      if not x.startswith('__')))
print('defaultaction', _warnings._defaultaction)
print('onceregistry', _warnings._onceregistry)
print('filters_mutated', _warnings._filters_mutated())
print('filters0', warnings.filters)

# recording warnings
with warnings.catch_warnings(record=True) as w:
    warnings.simplefilter('always')
    warnings.warn('hello')
    warnings.warn('world', UserWarning)
    warnings.warn('dep', DeprecationWarning)
    warnings.warn('pen', PendingDeprecationWarning)
    warnings.warn('syn', SyntaxWarning)
    warnings.warn('run', RuntimeWarning)
    warnings.warn('fut', FutureWarning)
    warnings.warn('imp', ImportWarning)
    warnings.warn('uni', UnicodeWarning)
    warnings.warn('byt', BytesWarning)
    warnings.warn('res', ResourceWarning)
    print('recorded', [str(x.message) for x in w])
    print('cats', [x.category.__name__ for x in w])
    print('count', len(w))
print('filters after', len(warnings.filters))

# the filter list
warnings.resetwarnings()
print('filters reset', warnings.filters)
warnings.filterwarnings('ignore', category=DeprecationWarning)
print('filters ig', warnings.filters)
warnings.filterwarnings('error', category=UserWarning)
print('filters err', warnings.filters)
warnings.simplefilter('always')
print('filters always', warnings.filters)
warnings.simplefilter('default')
print('filters default', warnings.filters)
warnings.simplefilter('ignore')
print('filters ignore', warnings.filters)
warnings.simplefilter('module')
print('filters module', warnings.filters)
warnings.simplefilter('once')
print('filters once', warnings.filters)
warnings.resetwarnings()
print('filters final', warnings.filters)

# actions
for action in ['always', 'default', 'ignore', 'module', 'once', 'error']:
    with warnings.catch_warnings(record=True) as w:
        warnings.simplefilter(action)
        try:
            warnings.warn('msg_' + action)
            warnings.warn('msg_' + action)
            print('act_%s' % action, len(w),
                  [str(x.message) for x in w])
        except Warning as e:
            print('act_%s' % action, 'raised', type(e).__name__,
                  str(e))

# error action raises
with warnings.catch_warnings():
    warnings.simplefilter('error')
    t('warn error', warnings.warn, 'boom')
    t('warn error2', warnings.warn, 'boom2', UserWarning)

# warn with category and stacklevel
with warnings.catch_warnings(record=True) as w:
    warnings.simplefilter('always')
    warnings.warn('msg', UserWarning, stacklevel=1)
    warnings.warn('msg2', RuntimeWarning, stacklevel=2)
    print('sl', [str(x.message) for x in w])
    print('sl cats', [x.category.__name__ for x in w])

# warn with an instance
with warnings.catch_warnings(record=True) as w:
    warnings.simplefilter('always')
    warnings.warn(UserWarning('inst'))
    warnings.warn(ValueError('notawarning'))
    print('inst', [str(x.message) for x in w])
    print('inst cats', [x.category.__name__ for x in w])

# errors
t('warn_0', warnings.warn)
t('warn_4', warnings.warn, 'a', 'b', 'c', 'd')
t('warn_bad_cat', warnings.warn, 'x', category=1)
t('warn_bad_cat2', warnings.warn, 'x', category=ValueError)
t('warn_str_cat', warnings.warn, 'x', category='UserWarning')
t('filter_bad', warnings.filterwarnings, 'bogus')
t('filter_bad2', warnings.filterwarnings, 'ignore', category=1)
t('filter_bad3', warnings.filterwarnings, 'ignore', message=1)
t('simple_bad', warnings.simplefilter, 'bogus')
t('simple_1', warnings.simplefilter, 'always', 1)
t('reset_1', warnings.resetwarnings, 1)
t('catch_bad', warnings.catch_warnings, 1)

# filters mutated
print('mutated0', _warnings._filters_mutated())
warnings.filterwarnings('ignore')
print('mutated1', _warnings._filters_mutated())
warnings.resetwarnings()

# the registry of once warnings
with warnings.catch_warnings(record=True) as w:
    warnings.simplefilter('once')
    warnings.warn('reg1')
    warnings.warn('reg1')
    warnings.warn('reg2')
    print('once reg', len(w), sorted(str(x.message) for x in w))
print('onceregistry keys', len(_warnings._onceregistry))

# warn_explicit
t('warn_explicit_0', _warnings.warn_explicit)
with warnings.catch_warnings(record=True) as w:
    warnings.simplefilter('always')
    _warnings.warn_explicit('explicit', UserWarning, 'file.py', 10)
    print('explicit', [str(x.message) for x in w])
    print('explicit file', w[0].filename, w[0].lineno)
t('warn_explicit_bad', _warnings.warn_explicit, 'm', 1, 'f', 1)

# showwarning is replaceable
with warnings.catch_warnings(record=True) as w:
    warnings.simplefilter('always')
    old = warnings.showwarning
    warnings.showwarning = lambda *a: None
    warnings.warn('silent')
    print('silent count', len(w))
    warnings.showwarning = old

print('done warnings', len(warnings.filters))

# filter matching by message, category, module
with warnings.catch_warnings(record=True) as w:
    warnings.resetwarnings()
    warnings.filterwarnings('ignore', category=UserWarning)
    warnings.warn('u', UserWarning)
    warnings.warn('r', RuntimeWarning)
    print('cat filter', [str(x.message) for x in w])
with warnings.catch_warnings(record=True) as w:
    warnings.resetwarnings()
    warnings.filterwarnings('ignore', lineno=0)
    warnings.warn('l1')
    print('lineno filter', [str(x.message) for x in w])

# append vs prepend
with warnings.catch_warnings(record=True) as w:
    warnings.resetwarnings()
    warnings.filterwarnings('ignore', category=UserWarning, append=True)
    warnings.filterwarnings('error', category=RuntimeWarning)
    print('append order', [(f[0], f[2].__name__) for f in warnings.filters])
    warnings.warn('u', UserWarning)
    print('append warn', [str(x.message) for x in w])

# catch_warnings nesting
with warnings.catch_warnings(record=True) as w1:
    warnings.simplefilter('always')
    with warnings.catch_warnings(record=True) as w2:
        warnings.simplefilter('ignore')
        warnings.warn('inner')
        print('inner count', len(w2))
    warnings.warn('outer')
    print('outer count', len(w1), [str(x.message) for x in w1])
print('restored', len(warnings.filters))

# warning attributes
with warnings.catch_warnings(record=True) as w:
    warnings.simplefilter('always')
    warnings.warn('attr', UserWarning)
    x = w[0]
    print('attrs', x.message.args, x.category.__name__, x.lineno > 0)
    print('file ends', x.filename.endswith('mod_warnings.py'))
    print('source', hasattr(x, 'source'))

# registry effects on 'default' action across calls
def warn_at_line():
    warnings.warn('same line')
with warnings.catch_warnings(record=True) as w:
    warnings.resetwarnings()
    warnings.simplefilter('default')
    warn_at_line()
    warn_at_line()
    print('same line', len(w))
with warnings.catch_warnings(record=True) as w:
    warnings.resetwarnings()
    warnings.simplefilter('default')
    warnings.warn('line a')
    warnings.warn('line b')
    print('diff lines', len(w))

# module registry
with warnings.catch_warnings(record=True) as w:
    warnings.resetwarnings()
    warnings.simplefilter('module')
    warnings.warn('mod1')
    warnings.warn('mod1')
    print('module reg', len(w))

# once registry persists
with warnings.catch_warnings(record=True) as w:
    warnings.resetwarnings()
    warnings.simplefilter('once')
    warnings.warn('once1')
with warnings.catch_warnings(record=True) as w:
    warnings.simplefilter('once')
    warnings.warn('once1')
    print('once persists', len(w))

# more error cases
t('filter_lineno_bad', warnings.filterwarnings, 'ignore', lineno='x')
t('filter_module_bad', warnings.filterwarnings, 'ignore', module=1)
t('filter_append_bad', warnings.filterwarnings, 'ignore', append=1)
t('warn_stack_bad', warnings.warn, 'x', stacklevel='a')
t('warn_stack_neg', warnings.warn, 'x', stacklevel=-1)
t('warn_source_bad', warnings.warn, 'x', source=1)
t('simple_cat_bad', warnings.simplefilter, 'always', category=1)
t('catch_enter', warnings.catch_warnings().__enter__, 1)

# filters as data
warnings.resetwarnings()
warnings.filterwarnings('ignore', category=UserWarning, lineno=5,
                        append=True)
print('filter data', warnings.filters)
warnings.resetwarnings()
print('filters empty', warnings.filters)

# warning subclasses
class MyWarning(Warning):
    pass
with warnings.catch_warnings(record=True) as w:
    warnings.simplefilter('always')
    warnings.warn('mine', MyWarning)
    print('mywarn', [x.category.__name__ for x in w])

# more recorded warnings
with warnings.catch_warnings(record=True) as w:
    warnings.simplefilter('always')
    for i in range(10):
        warnings.warn('n%d' % i)
    print('many', len(w), [str(x.message) for x in w][:3])
with warnings.catch_warnings(record=True) as w:
    warnings.simplefilter('always')
    for cat in [UserWarning, DeprecationWarning, SyntaxWarning,
                RuntimeWarning, FutureWarning, PendingDeprecationWarning,
                ImportWarning, UnicodeWarning, BytesWarning,
                ResourceWarning]:
        warnings.warn('c', cat)
    print('allcats', [x.category.__name__ for x in w])

# stacklevel changes the recorded position
with warnings.catch_warnings(record=True) as w:
    warnings.simplefilter('always')
    warnings.warn('sl1', stacklevel=1)
    warnings.warn('sl2', stacklevel=2)
    warnings.warn('sl3', stacklevel=3)
    print('sl linenos', [x.lineno for x in w])
    print('sl files', [x.filename.endswith('mod_warnings.py')
                       for x in w])

# category hierarchy matching
with warnings.catch_warnings(record=True) as w:
    warnings.resetwarnings()
    warnings.filterwarnings('ignore', category=Warning)
    warnings.warn('w1', UserWarning)
    warnings.warn('w2', RuntimeWarning)
    print('hier ignore', len(w))
with warnings.catch_warnings(record=True) as w:
    warnings.resetwarnings()
    warnings.filterwarnings('error', category=UserWarning)
    t('hier err', warnings.warn, 'w3', UserWarning)
    warnings.warn('w4', RuntimeWarning)
    print('hier err2', [str(x.message) for x in w])

# filter order: first match wins
with warnings.catch_warnings(record=True) as w:
    warnings.resetwarnings()
    warnings.filterwarnings('ignore', category=UserWarning)
    warnings.filterwarnings('always', category=UserWarning)
    warnings.warn('order1', UserWarning)
    print('order1', len(w))
with warnings.catch_warnings(record=True) as w:
    warnings.resetwarnings()
    warnings.filterwarnings('always', category=UserWarning)
    warnings.filterwarnings('ignore', category=UserWarning)
    warnings.warn('order2', UserWarning)
    print('order2', len(w))

# lineno matching
with warnings.catch_warnings(record=True) as w:
    warnings.resetwarnings()
    warnings.filterwarnings('ignore', lineno=7)
    warnings.warn('lin7')
    print('lineno7', len(w))

# warn with source
with warnings.catch_warnings(record=True) as w:
    warnings.simplefilter('always')
    warnings.warn('src', source='srctext')
    print('source attr', w[0].source)

# message instances
with warnings.catch_warnings(record=True) as w:
    warnings.simplefilter('always')
    m = UserWarning('inst1')
    warnings.warn(m)
    print('inst same', w[0].message is m)

# filters survive catch_warnings
before = list(warnings.filters)
with warnings.catch_warnings():
    warnings.simplefilter('error')
print('filters restored', warnings.filters == before)

# done
print('done2', warnings.filters, _warnings._defaultaction)

# final block
with warnings.catch_warnings(record=True) as w:
    warnings.simplefilter('always')
    for i in range(20):
        warnings.warn('f%d' % i, UserWarning if i % 2 else RuntimeWarning)
    print('fin many', len(w))
    print('fin cats', [x.category.__name__ for x in w][:4])
    print('fin msgs', [str(x.message) for x in w][:4])
with warnings.catch_warnings(record=True) as w:
    warnings.resetwarnings()
    warnings.simplefilter('default')
    def repeated():
        warnings.warn('rep')
    repeated()
    repeated()
    print('fin rep', len(w))
with warnings.catch_warnings(record=True) as w:
    warnings.resetwarnings()
    warnings.simplefilter('always')
    warnings.warn_explicit('e1', UserWarning, 'f.py', 1)
    warnings.warn_explicit('e2', RuntimeWarning, 'f.py', 2,
                           module='mod', registry={})
    print('fin explicit', [str(x.message) for x in w])
    print('fin explicit pos', [(x.filename, x.lineno) for x in w])
for i in range(5):
    with warnings.catch_warnings(record=True) as w:
        warnings.simplefilter('always')
        warnings.warn('loop%d' % i)
        print('fin loop%d' % i, len(w), str(w[0].message))
print('fin filters', warnings.filters)
print('fin default', _warnings._defaultaction)
print('fin mutated', _warnings._filters_mutated())
print('fin registry', len(_warnings._onceregistry))
print('fin done', repr(warnings.catch_warnings))

# direct filter list manipulation
with warnings.catch_warnings(record=True) as w:
    saved = warnings.filters[:]
    warnings.filters[:] = [('always', None, Warning, None, 0)]
    warnings.warn('direct1')
    warnings.warn('direct2', RuntimeWarning)
    print('direct', len(w), [str(x.message) for x in w])
    warnings.filters[:] = saved
with warnings.catch_warnings(record=True) as w:
    warnings.filters[:] = [('ignore', None, Warning, None, 0)]
    warnings.warn('direct3')
    print('direct ig', len(w))
    warnings.filters[:] = []

# WarningMessage attributes
with warnings.catch_warnings(record=True) as w:
    warnings.simplefilter('always')
    warnings.warn('wm', UserWarning)
    x = w[0]
    print('wm attrs', str(x.message), x.category.__name__,
          isinstance(x.lineno, int))
    print('wm file', x.filename.endswith('mod_warnings.py'))
    print('wm line', x.line)

# category subclass chains
class W1(Warning):
    pass
class W2(W1):
    pass
with warnings.catch_warnings(record=True) as w:
    warnings.resetwarnings()
    warnings.filterwarnings('ignore', category=W1)
    warnings.warn('c1', W1)
    warnings.warn('c2', W2)
    warnings.warn('c3', UserWarning)
    print('chain', [str(x.message) for x in w])

# simplefilter combinations
for action in ['always', 'ignore', 'error', 'default', 'module', 'once']:
    with warnings.catch_warnings(record=True) as w:
        warnings.resetwarnings()
        warnings.simplefilter(action, UserWarning, 0, True)
        print('sf_%s' % action, warnings.filters[0][0],
              warnings.filters[0][2].__name__)

# append flag
with warnings.catch_warnings(record=True) as w:
    warnings.resetwarnings()
    warnings.simplefilter('ignore', UserWarning)
    warnings.simplefilter('always', RuntimeWarning, append=True)
    print('append len', len(warnings.filters))
    print('append first', warnings.filters[0][0],
          warnings.filters[0][2].__name__)
    print('append last', warnings.filters[-1][0],
          warnings.filters[-1][2].__name__)

# resetwarnings restores the defaults
with warnings.catch_warnings(record=True) as w:
    warnings.simplefilter('error')
    warnings.resetwarnings()
    print('reset in catch', len(warnings.filters))
print('reset out', len(warnings.filters))

# more warn_explicit forms
with warnings.catch_warnings(record=True) as w:
    warnings.simplefilter('always')
    reg = {}
    _warnings.warn_explicit('r1', UserWarning, 'f.py', 1, registry=reg)
    _warnings.warn_explicit('r1', UserWarning, 'f.py', 1, registry=reg)
    print('explicit reg', len(w), len(reg))
with warnings.catch_warnings(record=True) as w:
    warnings.simplefilter('always')
    _warnings.warn_explicit('r2', UserWarning, 'f.py', 1, module='m')
    print('explicit mod', len(w))
t('explicit bad registry', _warnings.warn_explicit, 'm', UserWarning,
  'f', 1, registry=1)
t('explicit bad lineno', _warnings.warn_explicit, 'm', UserWarning,
  'f', 'x')

# final
print('final filters', len(warnings.filters))
print('final action', _warnings._defaultaction)
print('final name', _warnings.__name__, warnings.__name__)

# last block
for i in range(8):
    with warnings.catch_warnings(record=True) as w:
        warnings.simplefilter('always')
        warnings.warn('last%d' % i, UserWarning)
        warnings.warn('lastb%d' % i, RuntimeWarning)
        print('last_%d' % i, len(w), str(w[0].message),
              w[1].category.__name__)
with warnings.catch_warnings(record=True) as w:
    warnings.resetwarnings()
    warnings.filterwarnings('always')
    warnings.warn('z1')
    warnings.warn('z2', DeprecationWarning)
    print('last z', len(w), [x.category.__name__ for x in w])
print('last filters', warnings.filters)
print('last done', _warnings._filters_mutated())
print('last more', len(warnings.filters))
with warnings.catch_warnings(record=True) as w:
    warnings.simplefilter('always')
    warnings.warn('extra1')
    warnings.warn('extra2')
    print('last extra', len(w))
print('last final', warnings.filters, _warnings._defaultaction)
print('last more2', len(warnings.filters))
with warnings.catch_warnings(record=True) as w:
    warnings.simplefilter('always')
    warnings.warn('tail1')
    warnings.warn('tail2')
    print('last tail', len(w))
print('last end', _warnings.__name__)
