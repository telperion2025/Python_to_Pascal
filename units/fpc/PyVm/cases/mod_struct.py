import struct
import _struct


def t(label, f, *a, **k):
    try:
        r = f(*a, **k)
        print(label, repr(r))
    except Exception as e:
        print(label, type(e).__name__, str(e))


def th(label, b):
    print(label, b.hex())


# calcsize with explicit byte order (same on every system)
fmts = ['<x', '<c', '<b', '<B', '<?', '<h', '<H', '<i', '<I', '<l',
        '<L', '<f', '<d', '<e', '<q', '<Q', '<s', '<p', '<2s', '<10s',
        '<3i', '<2d', '<ii', '<hhi', '<xcc', '<4x', '<0s', '<0i',
        '>x', '>c', '>b', '>B', '>?', '>h', '>H', '>i', '>I', '>l',
        '>L', '>f', '>d', '>e', '>q', '>Q', '>2s', '>3i', '>hhi',
        '=x', '=c', '=b', '=B', '=?', '=h', '=H', '=i', '=I', '=l',
        '=L', '=f', '=d', '=e', '=q', '=Q', '=2s', '=3i', '=hhi',
        '!i', '!d', '!2s', '!hhi']
for f in fmts:
    t('cs_' + f, struct.calcsize, f)

# native sizes: only facts that hold on every system
print('nat_l', struct.calcsize('@l') in (4, 8))
print('nat_p', struct.calcsize('@P') in (4, 8))
print('nat_n', struct.calcsize('@n') in (4, 8))
print('nat_i', struct.calcsize('@i') == 4)
print('nat_d', struct.calcsize('@d') == 8)
print('nat_align', struct.calcsize('@ci') >= struct.calcsize('@i'))
print('nat_bool', struct.calcsize('@?') == 1)

# pack and unpack round trips, little endian
cases = [('<i', (42,)), ('<i', (-42,)), ('<I', (4294967295,)),
         ('<h', (-32768,)), ('<H', (65535,)), ('<b', (-128,)),
         ('<B', (255,)), ('<?', (True,)), ('<?', (False,)),
         ('<q', (-2 ** 63,)), ('<Q', (2 ** 64 - 1,)),
         ('<f', (1.5,)), ('<d', (1.5,)), ('<d', (-2.75,)),
         ('<e', (1.5,)), ('<c', (b'a',)), ('<2s', (b'ab',)),
         ('<5s', (b'ab',)), ('<5s', (b'abcde',)), ('<p', (b'ab',)),
         ('<10p', (b'abc',)), ('<3i', (1, 2, 3)), ('<hhi', (1, 2, 3)),
         ('<xcc', (b'a', b'b')), ('<4x', ()), ('<0s', (b'',)),
         ('>i', (42,)), ('>d', (1.5,)), ('>2s', (b'ab',)),
         ('=i', (42,)), ('=d', (1.5,)), ('!i', (42,)), ('!hhi', (1, 2, 3))]
for i, (f, args) in enumerate(cases):
    try:
        b = struct.pack(f, *args)
        back = struct.unpack(f, b)
        print('rt_%d' % i, f, b.hex(), repr(back), back == args)
    except Exception as e:
        print('rt_%d' % i, f, type(e).__name__, str(e))

# unpack_from and pack_into
b = struct.pack('<4i', 1, 2, 3, 4)
print('uf_0', repr(struct.unpack_from('<i', b, 0)))
print('uf_1', repr(struct.unpack_from('<i', b, 4)))
print('uf_2', repr(struct.unpack_from('<2i', b, 4)))
print('uf_off', repr(struct.unpack_from('<i', b, offset=8)))
buf = bytearray(b'\xaa' * 16)
struct.pack_into('<i', buf, 0, 42)
print('pi_0', buf.hex())
struct.pack_into('<2h', buf, 4, 1, 2)
print('pi_1', buf.hex())
struct.pack_into('<i', buf, 8, -1)
print('pi_2', buf.hex())
t('pi_err', struct.pack_into, '<i', buf, 20, 1)

# iter_unpack
print('iu_1', repr(list(struct.iter_unpack('<i', b))))
print('iu_2', repr(list(struct.iter_unpack('<2h', b))))
t('iu_err', lambda: list(struct.iter_unpack('<3i', b)))

# the Struct type
s = struct.Struct('<i')
print('st_size', repr(s.size))
print('st_format', repr(s.format))
print('st_pack', s.pack(7).hex())
print('st_unpack', repr(s.unpack(s.pack(7))))
print('st_pack_into', end=' ')
b2 = bytearray(4)
s.pack_into(b2, 0, 9)
print(b2.hex())
print('st_unpack_from', repr(s.unpack_from(b2, 0)))
print('st_iter', repr(list(s.iter_unpack(b2 + b2))))
print('st_eq', repr(s == struct.Struct('<i')))
print('st_eq2', repr(s == struct.Struct('<d')))
print('st_hash', repr(hash(s) == hash(struct.Struct('<i'))))
print('st_repr', repr(s).startswith('<_struct.Struct object at 0x'))
print('st_module', repr(type(s).__module__))
print('st_name', repr(type(s).__name__))
t('st_err_fmt', struct.Struct, '<z')
t('st_err_args', struct.Struct)
s2 = struct.Struct('>d')
print('st_cache', repr(s2 is struct.Struct('>d')))

# module functions and cache
print('mod_name', repr(struct.__name__))
print('mod_error', repr(struct.error.__name__))
print('mod_emodule', repr(struct.error.__module__))
print('has_clearcache', repr(hasattr(struct, '_clearcache')))
struct._clearcache()
print('cleared', repr(struct.Struct('<i') == s))

# errors with their exact messages
t('e_size', struct.calcsize, '<z')
t('e_size2', struct.calcsize, '')
t('e_pack_count', struct.pack, '<2i', 1)
t('e_pack_count2', struct.pack, '<i', 1, 2)
t('e_pack_type', struct.pack, '<i', 'a')
t('e_pack_type2', struct.pack, '<s', 1)
t('e_pack_range', struct.pack, '<b', 200)
t('e_pack_range2', struct.pack, '<b', -200)
t('e_pack_range3', struct.pack, '<H', 70000)
t('e_pack_range4', struct.pack, '<q', 2 ** 63)
t('e_pack_range5', struct.pack, '<Q', -1)
t('e_pack_range6', struct.pack, '<i', 2 ** 31)
t('e_pack_float', struct.pack, '<f', 1e300)
t('e_pack_int', struct.pack, '<i', 1.5)
t('e_pack_bool', struct.pack, '<i', True)
t('e_pack_c', struct.pack, '<c', 'a')
t('e_pack_c2', struct.pack, '<c', b'ab')
t('e_pack_p', struct.pack, '<p', b'abcdefgh')
t('e_unpack_size', struct.unpack, '<i', b'\x01')
t('e_unpack_size2', struct.unpack, '<i', b'\x01' * 5)
t('e_unpack_type', struct.unpack, '<i', 'aaaa')
t('e_unpack_from', struct.unpack_from, '<i', b'\x01' * 4, 1)
t('e_unpack_from2', struct.unpack_from, '<i', b'\x01' * 4, -1)
t('e_pack_into_small', struct.pack_into, '<i', bytearray(2), 0, 1)
t('e_pack_into_off', struct.pack_into, '<i', bytearray(4), 1, 1)
t('e_pack_into_ro', struct.pack_into, '<i', b'\x00' * 4, 0, 1)
t('e_iter', struct.iter_unpack, '<i', b'\x01' * 3)
t('e_fmt_type', struct.calcsize, 1)
t('e_fmt_null', struct.calcsize, '<i\x00')
t('e_repeat', struct.calcsize, '<999999999999i')
t('e_bad_repeat', struct.calcsize, '<2.5i')
t('e_space', struct.calcsize, '< i')
t('e_space2', struct.calcsize, '<i i')

# whitespace in formats is ignored
print('ws_1', repr(struct.calcsize('< i')))
print('ws_2', repr(struct.calcsize('<i ')))
print('ws_3', repr(struct.pack('< i', 5).hex()))

# repeat count zero and large
print('rep_0', repr(struct.calcsize('<0i')))
print('rep_0s', repr(struct.pack('<0s', b'').hex()))
print('rep_big', repr(struct.calcsize('<1000i')))

# bool and int subclasses as values
class MyInt(int):
    pass


print('sub_int', struct.pack('<i', MyInt(5)).hex())
print('sub_bool', struct.pack('<?', 1).hex())
print('sub_bool2', struct.pack('<?', 0).hex())

# floats: inf, nan, -0.0
print('f_inf', struct.pack('<f', float('inf')).hex())
print('f_ninf', struct.pack('<f', float('-inf')).hex())
print('f_nan', struct.pack('<f', float('nan')).hex())
print('f_neg0', struct.pack('<f', -0.0).hex())
print('d_neg0', struct.pack('<d', -0.0).hex())
print('d_inf', struct.pack('<d', float('inf')).hex())
print('unf_inf', repr(struct.unpack('<f', struct.pack('<f', float('inf')))))
print('unf_neg0', repr(struct.unpack('<d', struct.pack('<d', -0.0))))

# half float
print('e_1', struct.pack('<e', 1.0).hex())
print('e_2', struct.pack('<e', 65504.0).hex())
t('e_over', struct.pack, '<e', 70000.0)
print('e_back', repr(struct.unpack('<e', struct.pack('<e', 1.5))))

# _struct module directly
print('_s_name', repr(_struct.__name__))
print('_s_calcsize', repr(_struct.calcsize('<i')))
print('_s_pack', _struct.pack('<i', 3).hex())
print('_s_unpack', repr(_struct.unpack('<i', _struct.pack('<i', 3))))
print('_s_Struct', repr(_struct.Struct.__name__))
print('_s_error', repr(_struct.error.__name__))
print('_s_same', repr(_struct.Struct is struct.Struct))
print('_serr_same', repr(_struct.error is struct.error))

# __sizeof__ counts the format groups, as _struct.c does
print('sz_i', struct.Struct('<i').__sizeof__())
print('sz_3i', struct.Struct('<3i').__sizeof__())
print('sz_iii', struct.Struct('<iii').__sizeof__())
print('sz_2s3i', struct.Struct('<2s3i').__sizeof__())
print('sz_10s', struct.Struct('<10s').__sizeof__())
print('sz_1000000i', struct.Struct('<1000000i').__sizeof__())
t('sz_err', struct.Struct('<i').__sizeof__, 1)

# a huge repeat count costs no memory, as in C
print('big_cs', struct.calcsize('<999999999999i'))
print('big_size', struct.Struct('<999999999999i').size)
t('big_pack', struct.pack, '<999999999999i', 1)
t('big_unpack', struct.unpack, '<999999999999i', b'')
t('big_overflow', struct.calcsize, '<999999999999999999999i')
t('big_overflow2', struct.calcsize, '<4611686018427387904i')
t('big_overflow3', struct.Struct, '<999999999999999999999i')
print('big_sz', struct.Struct('<999999999999i').__sizeof__())
t('big_pack2', struct.pack, '<1000000i', 1, 2, 3)
