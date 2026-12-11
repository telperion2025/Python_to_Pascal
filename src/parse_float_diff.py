#!/usr/bin/env python3
"""Differential test for Json float parsing against CPython float().

Generates JSON-valid decimal tokens (random forms plus exact
halfway strings between adjacent doubles, where round-to-even
tie handling matters), drives a small Pascal program that
prints the bit pattern of JsonParse(token).NumberValue, and
compares with struct.pack of Python's float(token).

Usage: python3 src/parse_float_diff.py [count] [seed]
Defaults: 100000 random tokens, seed 424242. The 8000 exact
midpoint tokens and boundary literals are always included.
Requires fpc on PATH.
"""

import math
import random
import struct
import subprocess
import sys
import tempfile
import time
from decimal import Decimal, getcontext
from fractions import Fraction
from pathlib import Path

getcontext().prec = 2000

DRIVER = r"""
program parsedriver;
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses
  SysUtils, Classes, Json;
var
  SL: TStringList;
  I: Integer;
  V: TJsonValue;
  Bits: UInt64;
begin
  SL := TStringList.Create;
  SL.LoadFromFile(ParamStr(1));
  for I := 0 to SL.Count - 1 do
  begin
    V := JsonParse(SL.Strings[I]);
    Move(V.NumberValue, Bits, SizeOf(Bits));
    WriteLn(Bits);
  end;
  SL.Free;
end.
"""


def bits_of(v):
    return struct.unpack('<Q', struct.pack('<d', v))[0]


def gen_tokens(count, seed):
    rng = random.Random(seed)
    tokens = []

    def rand_token():
        sign = '-' if rng.random() < 0.4 else ''
        intlen = rng.randint(1, 25)
        intpart = str(rng.randint(1, 9)) + ''.join(
            rng.choice('0123456789') for _ in range(intlen - 1))
        if rng.random() < 0.15:
            intpart = '0'
        frac = ''
        if rng.random() < 0.8:
            fraclen = rng.randint(1, 25)
            frac = '.' + ''.join(
                rng.choice('0123456789') for _ in range(fraclen))
        exp = ''
        if rng.random() < 0.7 or not frac:
            e = rng.randint(-350, 350)
            if e >= 0 and rng.random() < 0.3:
                exp = rng.choice('eE') + '+' + str(e)
            else:
                exp = rng.choice('eE') + str(e)
        return sign + intpart + frac + exp

    for _ in range(count):
        tokens.append(rand_token())

    def midpoint_str(v, upward):
        nxt = math.nextafter(
            v, float('inf') if upward else float('-inf'))
        mid = (Fraction(v) + Fraction(nxt)) / 2
        d = Decimal(mid.numerator) / Decimal(mid.denominator)
        return format(d, 'f')

    made = 0
    while made < 4000:
        b = rng.getrandbits(64)
        if (b >> 52) & 0x7FF == 0x7FF:
            continue
        v = struct.unpack('<d', struct.pack('<Q', b))[0]
        if v == 0.0 or v != v or abs(v) == float('inf'):
            continue
        for up in (True, False):
            tokens.append(midpoint_str(v, up))
            made += 1

    maxv = struct.unpack('<d', struct.pack('<Q', 0x7FEFFFFFFFFFFFFF))[0]
    mid_over = (Fraction(maxv) + Fraction(2) ** 1024) / 2
    d = Decimal(mid_over.numerator) / Decimal(mid_over.denominator)
    tokens.append(format(d, 'f'))
    tokens.append('-' + format(d, 'f'))
    for s in ['5e-324', '2.5e-324', '7.5e-324', '1e308', '1e309',
              '-1e309', '1e-400', '-1e-400', '0.1',
              '2.2250738585072014e-308', '2.2250738585072009e-308',
              '4.9406564584124654e-324', '8.98846567431158e307',
              '1.7976931348623157e308', '1.7976931348623158e308',
              '1.7976931348623159e308']:
        tokens.append(s)
    return tokens


def main():
    count = int(sys.argv[1]) if len(sys.argv) > 1 else 100000
    seed = int(sys.argv[2]) if len(sys.argv) > 2 else 424242
    root = Path(__file__).resolve().parent.parent
    tokens = gen_tokens(count, seed)
    print(f'tokens: {len(tokens)} (random {count}, seed {seed})')
    with tempfile.TemporaryDirectory() as td:
        td = Path(td)
        (td / 'parsedriver.pas').write_text(DRIVER)
        (td / 'tokens.txt').write_text('\n'.join(tokens) + '\n')
        exe = td / 'parsedriver'
        cmd = ['fpc', '-O2', '-B', f'-Fu{root}/units/fpc/*/',
               str(td / 'parsedriver.pas')]
        subprocess.run(cmd, check=True, cwd=td,
                       stdout=subprocess.DEVNULL)
        t0 = time.time()
        out = subprocess.run([str(exe), str(td / 'tokens.txt')],
                             capture_output=True, text=True)
        if out.returncode != 0:
            print('driver failed:', out.returncode)
            print(out.stderr[:2000])
            return 1
        lines = out.stdout.splitlines()
        print(f'driver elapsed {time.time() - t0:.1f}s, '
              f'lines {len(lines)}')
    bad = 0
    for tok, got in zip(tokens, lines):
        exp = bits_of(float(tok))
        if int(got) != exp:
            bad += 1
            if bad <= 10:
                print(f'DIFF tok={tok[:80]} expbits={exp:x} '
                      f'gotbits={got}')
    print(f'mismatches {bad} of {len(tokens)}')
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
