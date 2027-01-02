import _opcode
import opcode


def t(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, repr(r))
    except Exception as e:
        print(label, type(e).__name__, str(e))


print('name', repr(_opcode.__name__))
print('doc', repr(_opcode.__doc__))
print('has_se', repr(hasattr(_opcode, 'stack_effect')))
print('has_gss', repr(hasattr(_opcode, 'get_specialization_stats')))
print('gss', repr(_opcode.get_specialization_stats()))
t('gss_1', _opcode.get_specialization_stats, 1)

# stack_effect over the opmap of the opcode module
names = sorted(opcode.opmap)
print('opmap_len', len(names))
for n in names:
    op = opcode.opmap[n]
    if op in opcode.hasarg:
        t('se_%s' % n, _opcode.stack_effect, op, 0)
        t('sej_%s' % n, _opcode.stack_effect, op, 0, jump=True)
        t('sejn_%s' % n, _opcode.stack_effect, op, 0, jump=False)
    else:
        t('se_%s' % n, _opcode.stack_effect, op)
        t('sej_%s' % n, _opcode.stack_effect, op, jump=True)

# oparg changes the effect of some instructions
for op, arg in [(opcode.opmap['LOAD_CONST'], 1),
                (opcode.opmap['LOAD_CONST'], 255),
                (opcode.opmap['BUILD_LIST'], 0),
                (opcode.opmap['BUILD_LIST'], 5),
                (opcode.opmap['BUILD_TUPLE'], 3),
                (opcode.opmap['BUILD_MAP'], 4),
                (opcode.opmap['LIST_APPEND'], 2),
                (opcode.opmap['UNPACK_SEQUENCE'], 3),
                (opcode.opmap['FOR_ITER'], 10),
                (opcode.opmap['JUMP_BACKWARD'], 7)]:
    if op in opcode.opmap.values():
        t('sea_%d_%d' % (op, arg), _opcode.stack_effect, op, arg)
        t('seaj_%d_%d' % (op, arg), _opcode.stack_effect, op, arg,
          jump=True)

# errors with their exact messages
t('e_noarg', _opcode.stack_effect, opcode.opmap['LOAD_CONST'])
t('e_arg', _opcode.stack_effect, opcode.opmap['POP_TOP'], 1)
t('e_jump', _opcode.stack_effect, opcode.opmap['POP_TOP'], jump=1)
t('e_jump2', _opcode.stack_effect, opcode.opmap['POP_TOP'], jump='x')
t('e_oparg_type', _opcode.stack_effect, opcode.opmap['LOAD_CONST'], 'a')
t('e_oparg_float', _opcode.stack_effect, opcode.opmap['LOAD_CONST'], 1.5)
t('e_opcode_type', _opcode.stack_effect, 'a')
t('e_opcode_float', _opcode.stack_effect, 1.5)
t('e_opcode_big', _opcode.stack_effect, 10 ** 30)
t('e_opcode_neg', _opcode.stack_effect, -1)
t('e_opcode_300', _opcode.stack_effect, 300)
t('e_opcode_300a', _opcode.stack_effect, 300, 0)
t('e_0args', _opcode.stack_effect)
t('e_4args', _opcode.stack_effect, 1, 2, 3, 4)
t('e_kw_opcode', _opcode.stack_effect, opcode=1)
t('e_kw_oparg', _opcode.stack_effect, 100, oparg=0)
t('e_kw_jump_ok', _opcode.stack_effect, 100, 0, jump=None)
print('kw_jump_none', repr(_opcode.stack_effect(100, 0, jump=None)))
print('kw_jump_true', repr(_opcode.stack_effect(100, 0, jump=True)))
print('kw_jump_false', repr(_opcode.stack_effect(100, 0, jump=False)))

# the opcode module built on _opcode
print('op_opmap', opcode.opmap['LOAD_CONST'])
print('op_opname', opcode.opname[100])
print('op_hasconst', opcode.hasconst)
print('op_hasname', opcode.hasname[:5])
print('op_hasjrel', opcode.hasjrel[:5])
print('op_hasjabs', opcode.hasjabs[:5])
print('op_haslocal', opcode.haslocal[:5])
print('op_hasfree', opcode.hasfree[:5])
print('op_hascompare', opcode.hascompare)
print('op_hasarg', 100 in opcode.hasarg, 1 in opcode.hasarg)
print('op_HAVE_ARGUMENT', opcode.HAVE_ARGUMENT)
print('op_SE', opcode.stack_effect(100, 0))
print('op_cmp_op', opcode.cmp_op[:3])
print('op_min', min(opcode.opmap.values()))
print('op_max', max(opcode.opmap.values()))
print('op_count', len(opcode.opmap))
