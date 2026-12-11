#!/usr/bin/env python3
"""Differential test for Json.PythonFloatRepr against CPython repr().

Generates finite double bit patterns (uniform random plus structured
binade/subnormal edges), drives a small Pascal program that prints
PythonFloatRepr for each pattern, and compares byte-for-byte with
Python's repr() of the same doubles.

Usage: python3 src/float_repr_diff.py [count] [seed]
Defaults: 50000 patterns, seed 987654321.
Requires fpc on PATH.
"""

import random
import struct
import subprocess
import sys
import tempfile
import time
from pathlib import Path

DRIVER = r"""
program floatdriver;
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses
  SysUtils, Classes, Json;
var
  SL: TStringList;
  I: Integer;
  Bits: UInt64;
  V: Double;
begin
  SL := TStringList.Create;
  SL.LoadFromFile(ParamStr(1));
  for I := 0 to SL.Count - 1 do
  begin
    Bits := StrToUInt64(SL.Strings[I]);
    Move(Bits, V, SizeOf(V));
    WriteLn(PythonFloatRepr(V));
  end;
  SL.Free;
end.
"""


def gen_patterns(count, seed):
    rng = random.Random(seed)
    patterns = []
    while len(patterns) < count:
        b = rng.getrandbits(64)
        if (b >> 52) & 0x7FF == 0x7FF:
            continue
        patterns.append(b)
    mantissas = [0, 1, 2, 3, 0x8000000000000, 0xFFFFFFFFFFFFF,
                 0xFFFFFFFFFFFFE, 0x123456789ABCD]
    for e in range(0, 2047):
        for f in mantissas:
            for s in (0, 1):
                patterns.append((s << 63) | (e << 52) | f)
    for k in range(-323, 309):
        for s in (f'1e{k}', f'9.999999999999999e{k}', f'5e{k}'):
            try:
                v = float(s)
            except OverflowError:
                continue
            b = struct.unpack('<Q', struct.pack('<d', v))[0]
            for d in (-2, -1, 0, 1, 2):
                bb = b + d
                if 0 <= bb < (1 << 64) and (bb >> 52) & 0x7FF != 0x7FF:
                    patterns.append(bb)
    return patterns


def main():
    count = int(sys.argv[1]) if len(sys.argv) > 1 else 50000
    seed = int(sys.argv[2]) if len(sys.argv) > 2 else 987654321
    root = Path(__file__).resolve().parent.parent
    patterns = gen_patterns(count, seed)
    print(f'patterns: {len(patterns)} (random {count}, seed {seed})')
    with tempfile.TemporaryDirectory() as td:
        td = Path(td)
        (td / 'floatdriver.pas').write_text(DRIVER)
        (td / 'bits.txt').write_text(
            '\n'.join(str(b) for b in patterns) + '\n')
        exe = td / 'floatdriver'
        cmd = ['fpc', '-O2', '-B', f'-Fu{root}/units/fpc/*/',
               str(td / 'floatdriver.pas')]
        subprocess.run(cmd, check=True, cwd=td,
                       stdout=subprocess.DEVNULL)
        t0 = time.time()
        out = subprocess.run([str(exe), str(td / 'bits.txt')],
                             capture_output=True, text=True)
        if out.returncode != 0:
            print('driver failed:', out.returncode)
            print(out.stderr[:2000])
            return 1
        lines = out.stdout.splitlines()
        print(f'driver elapsed {time.time() - t0:.1f}s, '
              f'lines {len(lines)}')
    bad = 0
    wrongval = 0
    for b, got in zip(patterns, lines):
        v = struct.unpack('<d', struct.pack('<Q', b))[0]
        exp = repr(v)
        if got != exp:
            bad += 1
            back = struct.unpack(
                '<Q', struct.pack('<d', float(got)))[0]
            if back != b:
                wrongval += 1
            if bad <= 10:
                print(f'DIFF bits={b:x} exp={exp} got={got} '
                      f'parseback={back == b}')
    print(f'mismatches {bad} of {len(patterns)}, '
          f'value-changing {wrongval}')
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
