"""Goldens of dis from CPython 3.12.13.

    /opt/py312/bin/python3.12 src/dis_goldens.py

units/fpc/Dis/dis_goldens.inc: PROGRAMS has the output of dis() for programs,
INSTRUCTIONS the fields of the instructions, RAW bytecode without a code
object, and CODES what else the module finds in a code object. The addresses
in the output are left out."""

import dis
import io
import os
import random
import re
import sys
import warnings

from compiler_goldens import CASES
from pascal_literals import pas

PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                    '..', 'units', 'fpc', 'Dis', 'dis_goldens.inc')
PROGRAMS = [
    'def f(a):\n try: return f"{a!r:>{a}}" + a.b\n'
    ' except E as e: super().x\n finally: g(*a, b=1)',
    'a\n\n\nb; c\nif d: e\nelse: f\n[i for i in j if k < l]',
    'class A(B):\n "doc"\n def f(self, *, x: int = 1) -> str:\n'
    '  def g(): return self, x\n  return super().y(f"{x!s}{x!a:2}")',
    'async def f():\n async with a as b: await c\n async for d in e: yield d',
    'import a.b, c as d\nfrom .e import f, g\nfrom h import *\nglobal i\ni = 1',
    'def f():\n import a\n global b\n from c import d as b\nx, *y = z',
    'x = 1\n' * 260 + 'while a: pass\n',
    '\n' * 1100 + 'x = y\nz = 1',
    'a = ' + ' + '.join('v%d' % i for i in range(300)),
    'if a:\n' + ' f(b.c)\n' * 300 + 'else: d',
    'a + b', 'a and (b or c)', '-a @ ~b', '', 'x: int = 1', 'def f[T](): pass',
]


def plain(text):
    return re.sub(r' at 0x[0-9a-f]+', ' at 0x', text)


def shown(x, **options):
    out = io.StringIO()
    dis.dis(x, file=out, **options)
    return plain(out.getvalue())


def value(v):
    if isinstance(v, tuple) and len(v) == 2 and v[0] in (str, repr, ascii):
        v = (v[0].__name__, v[1])
    return plain(repr(v))


def fields(i):
    none = lambda v: '-' if v is None else str(v)
    return ' '.join([
        i.opname, str(i.opcode), none(i.arg), str(i.offset),
        none(i.starts_line), str(int(i.is_jump_target)),
        ','.join(map(none, i.positions)), value(i.argval), plain(i.argrepr)])


def raw_cases():
    rnd = random.Random(31)
    cases = [b'', b'\x97\0S\0', b'\x90\1\x90\2\x90\3\x64\4', b'\x90\xff' * 6,
             bytes([120, 1, 0, 0]), bytes(range(0, 250, 2)) + b'\0']
    for _ in range(60):
        cases.append(bytes(
            rnd.choice([rnd.randrange(256), rnd.randrange(90, 180), 0x90])
            if i % 2 == 0 else rnd.choice([0, 1, 2, rnd.randrange(256)])
            for i in range(2 * rnd.randrange(1, 12))))
    rows = []
    for case in cases:
        row = [case.hex()]
        for caches in (False, True):
            try:
                row.append(shown(case, show_caches=caches))
            except IndexError as e:
                row.append('IndexError: %s' % e)
        row.append(' '.join(map(str, dis.findlabels(case)))
                   if not len(case) % 2 else '')
        rows.append(row)
    return rows


def write(f, name, rows):
    f.write('  %s: array[0..%d, 0..%d] of string = (\n' % (
        name, len(rows) - 1, len(rows[0]) - 1))
    f.write(',\n'.join('  (' + ',\n   '.join(pas(x) for x in row) + ')'
                       for row in rows))
    f.write(');\n')


def main():
    warnings.simplefilter('ignore')
    sys.stdout.reconfigure(encoding='utf-8')
    texts = PROGRAMS + [case[0] for case in CASES
                        if case[1:] == ('exec', 0, 0)][::5]
    texts = [t for t in texts if 'frozenset' not in shown(t)]
    programs, instructions, codes = [], [], []
    for i, text in enumerate(texts):
        depth = [None, None, None, 0, 1][i % 5]
        caches = i % 3 == 1 and len(text) < 300
        programs.append((text, str(-1 if depth is None else depth),
                         str(int(caches)),
                         shown(text, depth=depth, show_caches=caches)))
        if len(text) > 300:
            continue
        code = dis._try_compile(text, 'dir/f.py')
        while code:
            first = [None, 0, 100][i % 3]
            instructions.append((text, code.co_name, str(
                -1 if first is None else first), str(int(i % 2)), '\n'.join(
                    fields(x) for x in dis.get_instructions(
                        code, first_line=first, show_caches=bool(i % 2)))))
            imports = ' '.join(
                '%s/%r/%s' % (n, level, value(names).replace(' ', ''))
                for n, level, names in dis._find_imports(code))
            last = code.co_consts and len(code.co_code) // 2 or -1
            last -= last % 2
            view = dis.Bytecode(code, current_offset=last,
                                first_line=first)
            codes.append((
                text, code.co_name, plain(dis.code_info(code)),
                ' '.join('%d:%d' % x for x in dis.findlinestarts(code)),
                imports, ' '.join(dis._find_store_names(code)), str(last),
                str(-1 if first is None else first), plain(view.dis())))
            inner = [c for c in code.co_consts if hasattr(c, 'co_code')]
            code = inner[0] if inner else None
    flags = [(str(f), dis.pretty_flags(f))
             for f in (0, 3, 0x2ff, 0x1000003, 0x80000000, 0x400)]
    with open(PATH, 'w', encoding='utf-8', newline='\n') as f:
        f.write('{ Generated by src/dis_goldens.py from CPython 3.12. '
                'Do not edit. }\n\nconst\n')
        write(f, 'PROGRAMS', programs)
        write(f, 'INSTRUCTIONS', instructions)
        write(f, 'RAW', raw_cases())
        write(f, 'CODES', codes)
        write(f, 'FLAGS', flags)


if __name__ == '__main__':
    main()
