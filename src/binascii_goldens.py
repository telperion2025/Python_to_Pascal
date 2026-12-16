#!/usr/bin/env python3.12
"""Generate units/fpc/Binascii/binascii_goldens.inc from CPython 3.12.

Run with a real CPython 3.12 interpreter at the 3.12 branch tip (the
committed goldens come from 3.12.13; 3.12.3 lacks the strict_mode
"Excess padding not allowed" check added later in the 3.12 branch):

    python3.12 src/binascii_goldens.py > units/fpc/Binascii/binascii_goldens.inc

Every expected value is recorded from the C binascii module of the
interpreter running this script. Cases are deterministic (fixed seed)
and cover every function of the module, its keyword flags and its
error paths. Each case is one record:

  Func    a2b_uu, b2a_uu, a2b_base64, b2a_base64, crc_hqx, crc32,
          b2a_hex, hexlify, a2b_hex, unhexlify, a2b_qp, b2a_qp
  Arg     hex of the data argument (UTF-8 bytes of a str argument)
  IsStr   the data argument is a str, not bytes
  F1..F3  flags / integer options in the order of the Pascal API
          (b2a_uu backtick; a2b_base64 strict_mode; b2a_base64
          newline; crc_hqx/crc32 crc; b2a_hex bytes_per_sep;
          a2b_qp header; b2a_qp quotetabs, istext, header)
  SepKind 0 no sep, 1 bytes sep, 2 str sep (b2a_hex/hexlify)
  Sep     hex of the sep (UTF-8 bytes of a str sep)
  Expect  hex of the bytes result, decimal for crcs, or
          'E:<ExceptionName>:<message>'
"""

import binascii
import random
import sys

assert sys.version_info[:2] == (3, 12), sys.version

rng = random.Random(20261216)
CASES = []


def outcome(fn):
    try:
        r = fn()
    except binascii.Error as e:
        return 'E:Error:' + str(e)
    except ValueError as e:
        return 'E:ValueError:' + str(e)
    if isinstance(r, int):
        return str(r)
    return r.hex()


def add(func, arg, f=(0, 0, 0), sepkind=0, sep=b'', expect=None):
    is_str = isinstance(arg, str)
    raw = arg.encode('utf-8') if is_str else arg
    f = tuple(f) + (0,) * (3 - len(f))
    CASES.append((func, raw.hex(), is_str, f, sepkind, sep, expect))


def rbytes(n, alphabet=None):
    if alphabet is None:
        return bytes(rng.randrange(256) for _ in range(n))
    return bytes(rng.choice(alphabet) for _ in range(n))


# ---- uu ----------------------------------------------------------------
def uu_cases():
    for n in list(range(0, 47)) + [60]:
        data = rbytes(n)
        for bt in (False, True):
            add('b2a_uu', data, (int(bt),),
                expect=outcome(lambda: binascii.b2a_uu(data, backtick=bt)))
    lines = []
    for n in range(0, 46):
        d = rbytes(n)
        lines.append(binascii.b2a_uu(d))
        lines.append(binascii.b2a_uu(d, backtick=True))
    for line in lines:
        add('a2b_uu', line, expect=outcome(lambda: binascii.a2b_uu(line)))
    special = [b'', b' ', b'!', b'`', b'\n', b'\r\n', b'!!', b'#!!!!',
               b'"86)C\n', b'"86)C\r\n', b'"86)C   \n', b'"86)C````\n',
               b'"86)C  x\n', b'"86)C\x00', b'"8\x7f)C\n', b'"8\x1f)C\n',
               b'"8a)C\n', b'"8`)C\n', b'"8', b'"8\n', b'M' + b'!' * 10,
               b'\xff', b'\x80abc', b'#86)C', b'$86)C', b'D' * 80]
    for s in special:
        add('a2b_uu', s, expect=outcome(lambda: binascii.a2b_uu(s)))
    for s in ['"86)C\n', '', ' ', '"86)é', 'abc€']:
        add('a2b_uu', s, expect=outcome(lambda: binascii.a2b_uu(s)))
    alpha = b' !"#$%&\'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`\n\rab\x00\x7f'
    for _ in range(400):
        line = bytearray(rng.choice(lines))
        for _ in range(rng.randrange(1, 4)):
            op = rng.randrange(3)
            if op == 0 and line:
                line[rng.randrange(len(line))] = rng.choice(alpha)
            elif op == 1 and line:
                del line[rng.randrange(len(line))]
            else:
                line.insert(rng.randrange(len(line) + 1), rng.choice(alpha))
        s = bytes(line)
        add('a2b_uu', s, expect=outcome(lambda: binascii.a2b_uu(s)))


# ---- base64 ------------------------------------------------------------
def base64_cases():
    for n in list(range(0, 20)) + [57, 58, 100, 1000]:
        data = rbytes(n)
        for nl in (True, False):
            add('b2a_base64', data, (int(nl),),
                expect=outcome(lambda: binascii.b2a_base64(data, newline=nl)))
    special = [b'', b'=', b'==', b'===', b'A', b'AA', b'AAA', b'AAAA',
               b'AA=', b'AA==', b'AAA=', b'AA=A', b'A=AA', b'AA==AA==',
               b'YQ==YQ==', b'YQ=', b'YQ', b'Y', b'YWJj', b'YWJjZA',
               b'YWJjZA=', b'YWJjZA==', b'YWJjZA===', b'YWJjZA==\n',
               b' YWJj', b'YW Jj', b'YWJj\n', b'YW\x00Jj', b'YW\xffJj',
               b'=YWJj', b'YWJj=', b'YWJj==', b'YQ=\n=', b'YQ=x=',
               b'YQ==x', b'Y=Q==', b'YQ= =', b'!!!!', b'Y!Q!=!=',
               b'YWJjZGVmZ2hpamtsbW5vcHFyc3R1dnd4eXo=',
               b'AAAAA', b'AAAAAA', b'AAAAAAA', b'AAAAAAAAA', b'A' * 13,
               b'-_-_', b'++//', b'YQ===']
    for s in special:
        for st in (False, True):
            add('a2b_base64', s, (int(st),),
                expect=outcome(lambda: binascii.a2b_base64(s, strict_mode=st)))
    for s in ['YWJj', 'YWJjé', '€YWJj', '']:
        for st in (False, True):
            add('a2b_base64', s, (int(st),),
                expect=outcome(lambda: binascii.a2b_base64(s, strict_mode=st)))
    alpha = b'ABCDabcd0189+/==== \n\t!-_\x00\xff'
    for _ in range(600):
        if rng.random() < 0.5:
            s = rbytes(rng.randrange(0, 14), alpha)
        else:
            s = bytearray(binascii.b2a_base64(rbytes(rng.randrange(0, 10)),
                                              newline=rng.random() < 0.5))
            for _ in range(rng.randrange(0, 3)):
                op = rng.randrange(3)
                if op == 0 and s:
                    s[rng.randrange(len(s))] = rng.choice(alpha)
                elif op == 1 and s:
                    del s[rng.randrange(len(s))]
                else:
                    s.insert(rng.randrange(len(s) + 1), rng.choice(alpha))
            s = bytes(s)
        for st in (False, True):
            add('a2b_base64', s, (int(st),),
                expect=outcome(lambda: binascii.a2b_base64(s, strict_mode=st)))


# ---- crc ---------------------------------------------------------------
def crc_cases():
    datas = [b'', b'\x00', b'a', b'abc', b'123456789', bytes(range(256)),
             b'The quick brown fox jumps over the lazy dog']
    datas += [rbytes(rng.randrange(0, 64)) for _ in range(60)]
    crcs = [0, 1, 0xffff, 0x10000, 0x1234, 0xffffffff, 0x80000000,
            0xdeadbeef]
    for d in datas:
        for c in crcs + [rng.randrange(1 << 32)]:
            add('crc_hqx', d, (c,), expect=outcome(lambda: binascii.crc_hqx(d, c)))
            add('crc32', d, (c,), expect=outcome(lambda: binascii.crc32(d, c)))
    big = rbytes(6000)
    add('crc32', big, (0,), expect=outcome(lambda: binascii.crc32(big)))
    add('crc_hqx', big, (0,), expect=outcome(lambda: binascii.crc_hqx(big, 0)))
    # incremental chaining
    d = rbytes(300)
    c1 = binascii.crc32(d[:100])
    add('crc32', d[100:], (c1,), expect=outcome(lambda: binascii.crc32(d[100:], c1)))


# ---- hex ---------------------------------------------------------------
def hex_cases():
    for n in range(0, 12):
        d = rbytes(n)
        for func in ('b2a_hex', 'hexlify'):
            f = getattr(binascii, func)
            add(func, d, expect=outcome(lambda: f(d)))
            for bps in (-5, -3, -2, -1, 0, 1, 2, 3, 4, 11, 12, -12, 100):
                add(func, d, (bps,), 1, b':',
                    expect=outcome(lambda: f(d, b':', bps)))
                add(func, d, (bps,), 2, '_'.encode(),
                    expect=outcome(lambda: f(d, '_', bps)))
    d = bytes.fromhex('b901ef0042')
    seps_b = [b'', b'::', b'\xff', b'\x00', b' ']
    seps_s = ['', '::', 'é', '€', '\U0001f600', '-']
    for s in seps_b:
        add('b2a_hex', d, (1,), 1, s, expect=outcome(lambda: binascii.b2a_hex(d, s, 1)))
        add('b2a_hex', d, (-2,), 1, s, expect=outcome(lambda: binascii.b2a_hex(d, s, -2)))
    for s in seps_s:
        add('hexlify', d, (1,), 2, s.encode(), expect=outcome(lambda: binascii.hexlify(d, s, 1)))
        add('hexlify', d, (2,), 2, s.encode(), expect=outcome(lambda: binascii.hexlify(d, s, 2)))
    add('hexlify', bytes(range(256)), expect=outcome(lambda: binascii.hexlify(bytes(range(256)))))
    # a2b_hex / unhexlify
    specials = [b'', b'0', b'00', b'0g', b'g0', b'ff', b'FF', b'fF', b'0123456789abcdefABCDEF',
                b'0 ', b' 0', b'zz', b'\xff\xff', b'1', b'123', b'0x12', b'b901ef',
                bytes(range(256)).hex().encode(), bytes(range(256)).hex().upper().encode()]
    for s in specials:
        for func in ('a2b_hex', 'unhexlify'):
            f = getattr(binascii, func)
            add(func, s, expect=outcome(lambda: f(s)))
    for s in ['b901ef', '', 'b9é', 'b9g1', 'abc']:
        for func in ('a2b_hex', 'unhexlify'):
            f = getattr(binascii, func)
            add(func, s, expect=outcome(lambda: f(s)))
    alpha = b'0123456789abcdefABCDEFgGxz \n'
    for _ in range(200):
        s = rbytes(rng.randrange(0, 10), alpha)
        add('a2b_hex', s, expect=outcome(lambda: binascii.a2b_hex(s)))


# ---- quoted-printable --------------------------------------------------
def qp_cases():
    alpha = b'abc =_.\t\r\n\x00\x7f\x80\xff~!'
    texts = [b'', b'.', b'.\n', b'a.\n.', b' ', b'\t', b'a \n', b'a\t\r\n',
             b'=', b'_', b'hello world', b'\xe9t\xe9', b'a' * 75, b'a' * 76,
             b'a' * 77, b'a' * 200, b'=' * 30, b'a ' * 50, b'a\r\nb\nc',
             b'a\nb\r\nc', b'line1\r\nline2 \r\n', b'.\r\n', b'\r', b'\r\r\n',
             b'x' * 74 + b'\n', b'x' * 73 + b'=\n', b'x' * 75 + b' ',
             b'\x00.\x00', b'.\x00', bytes(range(256))]
    texts += [rbytes(rng.randrange(0, 90), alpha) for _ in range(80)]
    for t in texts:
        for qt in (False, True):
            for it in (False, True):
                for hd in (False, True):
                    add('b2a_qp', t, (int(qt), int(it), int(hd)),
                        expect=outcome(lambda: binascii.b2a_qp(
                            t, quotetabs=qt, istext=it, header=hd)))
    dalpha = b'=0189aAfFgG_ \t\r\n.x\xff'
    dtexts = [b'', b'=', b'==', b'=\n', b'=\r\n', b'=\r', b'=\rx\n', b'=4',
              b'=41', b'=4g', b'=g4', b'=aF', b'=Af=', b'a_b', b'=5F_',
              b'abc=\r\ndef', b'=\r\r\r', b'=3D=3d', b'=\x00', b'x=\n=\n=']
    dtexts += [rbytes(rng.randrange(0, 40), dalpha) for _ in range(300)]
    for t in dtexts:
        for hd in (False, True):
            add('a2b_qp', t, (int(hd),),
                expect=outcome(lambda: binascii.a2b_qp(t, header=hd)))
    for s in ['a=41_b', 'café', '']:
        for hd in (False, True):
            add('a2b_qp', s, (int(hd),),
                expect=outcome(lambda: binascii.a2b_qp(s, header=hd)))


def pas(s):
    s = s.replace("'", "''")
    if not s:
        return "''"
    parts = [s[i:i + 200] for i in range(0, len(s), 200)]
    return ' +\n      '.join("'" + p + "'" for p in parts)


def main():
    uu_cases()
    base64_cases()
    crc_cases()
    hex_cases()
    qp_cases()
    out = sys.stdout
    out.write('{ binascii_goldens.inc - generated by src/binascii_goldens.py\n'
              '  from CPython %s (C binascii module). Do not edit by hand. }\n\n'
              % sys.version.split()[0])
    out.write('type\n  TBinasciiCase = record\n'
              '    Func, Arg: string; IsStr: Boolean;\n'
              '    F1, F2, F3: Int64; SepKind: Integer; Sep, Expect: string;\n'
              '  end;\n\nconst\n')
    out.write('  BinasciiCaseCount = %d;\n' % len(CASES))
    out.write('  BinasciiCases: array[0..%d] of TBinasciiCase = (\n' % (len(CASES) - 1))
    rows = []
    for func, arg, is_str, f, sepkind, sep, expect in CASES:
        rows.append("    (Func: '%s'; Arg: %s; IsStr: %s;\n"
                    "     F1: %d; F2: %d; F3: %d; SepKind: %d; Sep: '%s';\n"
                    "     Expect: %s)" % (func, pas(arg), 'True' if is_str else 'False',
                                          f[0], f[1], f[2], sepkind, sep.hex(), pas(expect)))
    out.write(',\n'.join(rows))
    out.write('\n  );\n')


if __name__ == '__main__':
    main()
