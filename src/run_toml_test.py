#!/usr/bin/env python3
"""Run the official BurntSushi toml-test suite against TomlLib.

Builds units/fpc/TomlLib/tomltest_driver.pas (TOML on stdin ->
tagged JSON on stdout) and feeds every tests/valid/*.toml (expecting
matching tagged JSON) and tests/invalid/*.toml (expecting failure).

By default only the TOML 1.0.0 test list (tests/files-toml-1.0.0 in
the suite) is run, matching TomlLib's documented scope; pass --all
to include TOML 1.1 tests as well (failures there are expected for
a 1.0 parser).

The suite is pinned to commit 96fd088448ec0f4d9f061c730ed7854399c46faf
(post-v2.2.0 snapshot the results were verified against) and cloned
to $TOML_TEST_DIR or /tmp/toml-test-96fd088 if not already present;
no network is needed afterwards. Set TOML_TEST_DIR to use a
different/local checkout.

Usage: python3 src/run_toml_test.py [substring ...] [--all]
"""

import json
import math
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DRIVER_SRC = ROOT / 'units/fpc/TomlLib/tomltest_driver.pas'
DRIVER_BIN = ROOT / 'units/fpc/TomlLib/tomltest_driver'


PINNED_COMMIT = '96fd088448ec0f4d9f061c730ed7854399c46faf'


def ensure_suite():
    override = os.environ.get('TOML_TEST_DIR')
    if override:
        return Path(override)
    dest = Path('/tmp') / ('toml-test-' + PINNED_COMMIT[:7])
    if (dest / 'tests').is_dir():
        return dest
    print(f'cloning toml-test@{PINNED_COMMIT[:7]} into {dest} ...',
          file=sys.stderr)
    dest.mkdir(parents=True, exist_ok=True)
    cmds = [
        ['git', '-C', str(dest), 'init', '-q'],
        ['git', '-C', str(dest), 'remote', 'add', 'origin',
         'https://github.com/BurntSushi/toml-test.git'],
        ['git', '-C', str(dest), 'fetch', '--depth', '1', 'origin',
         PINNED_COMMIT],
        ['git', '-C', str(dest), 'checkout', '-q', 'FETCH_HEAD'],
    ]
    for c in cmds:
        r = subprocess.run(c)
        if r.returncode != 0:
            raise SystemExit('failed to fetch pinned toml-test suite')
    return dest


def build_driver():
    args = ['fpc', '-B', '-O2',
            '-Fu' + str(ROOT / 'units/fpc/TomlLib'),
            '-Fu' + str(ROOT / 'units/fpc/Json'),
            '-Fu' + str(ROOT / 'units/fpc/MathX'),
            '-Fu' + str(ROOT / 'units/fpc/Bisect'),
            '-Fu' + str(ROOT / 'units/fpc/PyTypes'),
            '-Fu' + str(ROOT / 'units/fpc/DateTimeX'),
            '-Fu' + str(ROOT / 'units/fpc/BigNum'),
            '-Fu' + str(ROOT / 'units/fpc/Re'),
            str(DRIVER_SRC)]
    r = subprocess.run(args, capture_output=True, text=True)
    if r.returncode != 0:
        print(r.stdout[-3000:])
        print(r.stderr[-3000:], file=sys.stderr)
        raise SystemExit('driver build failed')
    return DRIVER_BIN


def norm_dt(s):
    s = s.replace(' ', 'T')
    if s.endswith('z'):
        s = s[:-1] + 'Z'
    m = re.match(r'^(.*?)(\.\d+)?([Zz]|[+-]\d{2}:\d{2})?$', s)
    if not m:
        return s
    base, frac, off = m.group(1), m.group(2) or '', m.group(3) or ''
    if frac:
        frac = frac.rstrip('0')
        if frac == '.':
            frac = ''
    return base + frac + off


def deep_eq(a, b):
    if isinstance(a, dict) and isinstance(b, dict):
        if set(a) != set(b):
            return False
        return all(deep_eq(a[k], b[k]) for k in a)
    if isinstance(a, list) and isinstance(b, list):
        return len(a) == len(b) and all(deep_eq(x, y) for x, y in zip(a, b))
    if isinstance(a, dict) and 'type' in a and 'value' in a:
        return deep_eq(a, b)
    if isinstance(a, dict) and isinstance(b, dict) and 'type' in a:
        pass
    # tagged value comparison
    if isinstance(a, str) and isinstance(b, str):
        return a == b
    return a == b


def tagged_eq(a, b):
    if isinstance(a, list) and isinstance(b, list):
        return len(a) == len(b) and all(tagged_eq(x, y) for x, y in zip(a, b))
    if not (isinstance(a, dict) and isinstance(b, dict)):
        return deep_eq(a, b)
    if set(a) == {'type', 'value'} or set(b) == {'type', 'value'}:
        if set(a) != {'type', 'value'} or set(b) != {'type', 'value'}:
            return False
        if a['type'] != b['type']:
            return False
        t, va, vb = a['type'], a['value'], b['value']
        if t == 'float':
            fa, fb = float(va), float(vb)
            return fa == fb or (math.isnan(fa) and math.isnan(fb))
        if t in ('datetime', 'datetime-local', 'date-local', 'time-local'):
            return norm_dt(va) == norm_dt(vb)
        return va == vb
    if set(a) != set(b):
        return False
    return all(tagged_eq(a[k], b[k]) for k in a)


def run_one(path):
    data = path.read_bytes()
    r = subprocess.run([str(DRIVER_BIN)], input=data, capture_output=True,
                       timeout=10)
    return r


def main():
    argv = sys.argv[1:]
    run_all = '--all' in argv
    filters = [a for a in argv if not a.startswith('--')]
    suite = ensure_suite()
    build_driver()
    tests_root = suite / 'tests'
    if run_all:
        valid = sorted(tests_root.glob('valid/**/*.toml'))
        invalid = sorted(tests_root.glob('invalid/**/*.toml'))
    else:
        listed = (tests_root / 'files-toml-1.0.0').read_text().splitlines()
        valid = sorted(tests_root / p for p in listed
                       if p.startswith('valid/') and p.endswith('.toml'))
        invalid = sorted(tests_root / p for p in listed
                         if p.startswith('invalid/') and p.endswith('.toml'))
    if filters:
        valid = [p for p in valid if any(f in str(p) for f in filters)]
        invalid = [p for p in invalid if any(f in str(p) for f in filters)]

    failures = []
    vpass = 0
    for p in valid:
        want_path = p.with_suffix('.json')
        if not want_path.exists():
            continue
        r = run_one(p)
        rel = str(p.relative_to(tests_root))
        if r.returncode != 0:
            failures.append((rel, 'exit %d: %s' % (
                r.returncode, r.stderr.decode('utf-8', 'replace').strip()[:200])))
            continue
        try:
            got = json.loads(r.stdout.decode('utf-8'))
            want = json.loads(want_path.read_text())
        except Exception as e:
            failures.append((rel, 'json decode: %s' % e))
            continue
        if tagged_eq(got, want):
            vpass += 1
        else:
            failures.append((rel, 'value mismatch'))

    ipass = 0
    for p in invalid:
        r = run_one(p)
        rel = str(p.relative_to(tests_root))
        if r.returncode != 0:
            ipass += 1
        else:
            failures.append((rel, 'accepted invalid TOML'))

    print(f'toml-test suite: {PINNED_COMMIT} (TOML 1.0.0 list)')
    print(f'valid:   {vpass} passed, {len(valid) - vpass} failed (of {len(valid)})')
    print(f'invalid: {ipass} passed, {len(invalid) - ipass} failed (of {len(invalid)})')
    for rel, msg in failures:
        print(f'FAIL {rel}: {msg}')
    return 1 if failures else 0


if __name__ == '__main__':
    raise SystemExit(main())
