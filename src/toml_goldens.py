"""Generate CPython 3.12 tomllib goldens for units/fpc/TomlLib.

Each case is a document and the answer of real CPython: repr() of the
result, with dates and times as <isoformat>, or the error with its place.
The documents are written by hand and then changed at random places. Writes
units/fpc/TomlLib/toml_goldens.inc.

Run: python3.12 -I src/toml_goldens.py
"""
import datetime
import os
import random
import tomllib

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'TomlLib', 'toml_goldens.inc')

RNG = random.Random(1200)


def lit(b):
    """a Pascal expression for the bytes b, in lines below 80 characters"""
    if isinstance(b, str):
        b = b.encode('utf-8', 'surrogatepass')
    if not b:
        return "''"
    parts, cur = [], ''
    for c in b:
        if 32 <= c < 127 and c != 39:
            cur += chr(c)
            if len(cur) >= 60:
                parts.append("'" + cur + "'")
                cur = ''
        else:
            if cur:
                parts.append("'" + cur + "'")
                cur = ''
            parts.append('#%d' % c)
    if cur:
        parts.append("'" + cur + "'")
    lines, line = [], ''
    for p in parts:
        # two texts side by side would make a quote between them
        if len(line) + len(p) > 66 or line[-1:] == p[0] == "'":
            lines.append(line)
            line = ''
        line += p
    lines.append(line)
    return ' +\n    '.join(lines)


def show(v):
    if isinstance(v, dict):
        return '{%s}' % ', '.join('%r: %s' % (k, show(x))
                                  for k, x in v.items())
    if isinstance(v, list):
        return '[%s]' % ', '.join(map(show, v))
    if isinstance(v, (datetime.date, datetime.time)):
        return '<%s>' % v.isoformat()
    return repr(v)


def answer(doc):
    """the result, and the one with parse_float=str"""
    try:
        return '%s|%s' % (show(tomllib.loads(doc)),
                          show(tomllib.loads(doc, parse_float=str)))
    except tomllib.TOMLDecodeError as e:
        return 'TOMLDecodeError: %s' % e
    except ValueError as e:
        return 'ValueError: %s' % e


VALUES = r'''
0 -0 +0 1 -1 +7 1_000 1__0 _1 1_ 01 -01 00 0x 0xFF 0xff_f 0x_f 0xf_ -0x1 0XFF
0b101 0b2 0b_1 0o17 0o8 0o 9223372036854775807 9223372036854775808
-9223372036854775808 -9223372036854775809 123456789012345678901234567890
0xffffffffffffffffffffffff 0b10101010101010101010101010101010101010101010101
0o7777777777777777777777777777 1.0 -1.5 +2.5 1. .5 1.e5 1e5 1E+5 1e-5 1e 1e+
1.5e3 1_0.0_1e1_0 1._5 1.5_ 1e_5 01.5 0.1 0e0 -0.0 1e400 -1e400 1e-400 5e-324
0.1000000000000000055511151231257827021181583404541015625 inf -inf +inf nan
+nan -nan infx in na i n true false True tru fals t f truex null
1979-05-27 1979-02-29 2000-02-29 1900-02-29 0000-01-01 0001-01-01 9999-12-31
1979-13-01 1979-00-01 1979-01-00 1979-01-32 1979-04-31 1979-5-27 1979-05-2
1979-05-27T07:32:00Z 1979-05-27t07:32:00z 1979-05-27T07:32:00
1979-05-27T00:32:00-07:00 1979-05-27T00:32:00.999999-07:00
1979-05-27T00:32:00.1234567+23:59 1979-05-27T00:32:00.5 1979-05-27T24:00:00
1979-05-27T07:32 1979-05-27T07:60:00 1979-05-27T07:32:60 1979-05-27T
1979-05-27T00:32:00+24:00 1979-05-27T00:32:00+00:60 1979-05-27T00:32:00+0000
1979-05-27T00:32:00.Z 1979-02-30T00:00:00Z 07:32:00 07:32:00.5 23:59:59.999999
24:00:00 07:32 07:32:0 07:32:00. 07:32:00.123456789 2:00:00 07:32:00Z
[] [1] [1,] [,] [1,,2] [1 [1,2 [1;2] [1,"a",2.5,[true]] [[],[[]]] {} {a=1}
{a=1,} {,} {a=1,b=2} {a=1,a=2} {a.b=1,a.c=2} {a.b=1,a=2} {a={b=1},a.c=2} {a=1
{a=[1],a.b=1} {a=1;b=2} {a} {a=} {a={b={c=[{d=1}]}}} {"x"=1,"y.z"=2}
"" "a" "a "a\n" "\b\t\n\f\r\"\\" "\u00e9" "\U0001F600" "\ud800" "\udfff"
"\U00110000" "\u12" "\u12g4" "\U0001F60" "\x41" "\e" "\é" "\ " "\ "é" "é" "😀"
"\" " "a"b """""" """a""" """a"b""" """a""b""" """a""\""b""" """"a""""
"""""a""""" """"""a"""""" """a"""" """a\""" """a """ """a = # ] } , é
'''.split() + ["''", "'a'", "'a", r"'\n'", "'é'", "'", "'a'b", "''''''",
               "'''a'''", "'''a'b'''", "''''a''''", "'''''a'''''",
               "''''''a''''''", "'''a", r"'''a\'''", '1979-05-27 07:32:00',
               '1979-05-27 7', '1979-05-27  07:32:00', "{'z' = 2 , }"]

DOCS = [
    '', '\n', ' \t\n\n', '# only a comment', '#\x01', '#\x7f\n', '# é\t\n',
    '\ufeffa = 1', 'a', 'a =', 'a = \n', '= 1', '.a = 1', 'a. = 1', 'a..b = 1',
    'a = 1 b = 2', 'a = 1 # c\nb = 2', 'a = 1\r\nb = 2\r\n', 'a = 1\rb = 2',
    'a = 1\na = 2', 'a.b = 1\na.c = 2\na.b = 3', 'a.b = 1\na = 2',
    'a = 1\na.b = 2', 'a = {b = 1}\na.c = 2', 'a = []\na.b = 1',
    'a = [{b = 1}]\na.b = 1', '"a" = 1\n\'a\' = 2', '"" = 1\n\'\' = 2',
    '"a.b" = 1\na.b = 2', 'a . b . c = 1', '1.2 = 3', '-_ = 1', 'é = 1',
    '"\\u00e9" = 1\n"é" = 2', '"a\nb" = 1', '"""a""" = 1', "'''a''' = 1",
    '[a]', '[a]\n[a]', '[a]\nb = 1\n[a.b]', '[a.b]\n[a]\nc = 1\n[a]',
    '[ a . "b" . \'c\' ]\nx = 1', '[a', '[a]]', '[]', '[a.]', '[.a]', '[a] x',
    '[a] # c', '[a b]', '[a\n]', '[[a]]', '[[a]]\n[[a]]\nx = 1', '[[a]',
    '[[a]] x', '[[a]]\n[a]', '[a]\n[[a]]', '[ [a]]', '[[a] ]', '[[]]',
    '[[a]]\n[a.b]\nx = 1\n[[a]]\n[a.b]\nx = 2', '[[a]]\n[[a.b]]\n[[a.b]]',
    '[[a]]\n[a.b]\n[a.b]', '[[a.b]]\n[a]\nb = 1', '[[a.b]]\n[a]\nc = 1',
    'a = 1\n[a]', 'a = 1\n[a.b]', 'a = 1\n[[a]]', 'a = []\n[[a]]',
    'a = []\n[a]', 'a = [{}]\n[[a]]', 'a = {}\n[a]', 'a = {}\n[a.b]',
    'a = {b = 1}\n[a.b]', 'a.b = 1\n[a]', 'a.b = 1\n[a.c]', 'a.b.c = 1\n[a.b]',
    '[a]\nb.c = 1\n[a.b]', '[a]\nb.c = 1\n[a.b.d]', '[a.b]\n[a]\nb.c = 1',
    '[a.b.c]\nx = 1\n[a]\nb.d = 1', '[a.b.c]\n[a]\nb.c.d = 1',
    '[x.y.z]\n[x]\n[x.y]\n[x.y.z]', '[a]\nb = 1\nb.c = 2',
    '[[a]]\nb.c = 1\n[[a]]\nb.c = 2\n[a.b]', "['a']\n[\"a\"]",
    'a = [ # one\n 1, # two\n\n 2 # three\n , 3\n]\n', 'a = [1 # ]\n]',
    'a = [\n1\n2]', 'a = {b = 1,\nc = 2}', 'a = {b = [1,\n2]}', 'a = { }',
    'a = {b.c = {d = 1}, b.c.e = 2}', 'a = {b.c = 1, b = {d = 1}}',
    'a = [1]\nb = {c = 1}\n[b.d]', 'a = """\nx\n  y"""', 'a = """x\\\n   y"""',
    'a = """x\\  \n \t\n  y"""', 'a = """x\\  y"""', 'a = """x\\',
    'a = """x\\  ', 'a = """x\\\n', 'a = """\r\nx\r\ny"""', "a = '''\nx\ny'''",
    'a = """\x01"""', "a = '\x01'", "a = '''\x7f'''", 'a = "\x01"', 'a = "\t"',
    'a = "\x00"', 'a\x00 = 1', 'a = \x00', '\x00', 'a = 1\x00', 'a = """é\n"é',
    'é"é\n', 'a = "é" é', 'a = 1\nb = "é\\q"', 'a = "\\', "a = '", 'a = "',
    'a = "\\é\x01"', "a = 'é\x01'",
    'a = ' + '9' * 4300, 'a = ' + '9' * 4301, 'a = -' + '9' * 4301,
    'a = 0x' + 'f' * 300, 'a = 1.' + '1' * 400, 'a = ' + '[' * 60 + ']' * 60,
    '.'.join('abcdefgh') + ' = 1', 'a = 1' + ' ' * 40 + 'x',
    'x = 1\n' * 3, '\n'.join('k%d = %d' % (i, i) for i in range(40)),
    '\n'.join('[t.k%d]\nx.y = %d' % (i % 23, i) for i in range(30)),
    '\n'.join('[[t.k%d]]\nx.y = %d' % (i % 5, i) for i in range(30)),
]

BIG = '''# a document
title = "TOML \\"x\\" é"
[owner]
name = 'Tom'
dob = 1979-05-27T07:32:00-08:00
[database]
ports = [ 8000, 8001, [1.5, "a"] ]
temp = { cpu = 79.5, case.x = 72.0 }
site."google.com" = true
[servers]
[servers.alpha]
ip = "10.0.0.1"
m = """one \\
   two"""
[[products]]
name = "Hammer"
[[products]]
[products.dim]
w = 0x1F
[[products.parts]]
id = 1
[[products.parts]]
id = 2
'''

SMALL = ['a', 'b', '.', '=', '[', ']', '[[', ']]', '{', '}', ',', '"', "'",
         '\n', ' ', '#', '1', '-', '_', 'a = 1\n', '[a]\n', '[[a]]\n',
         '[a.b]\n', 'a.b = 1\n', 'b.c = 2\n', '[[a.b]]\n', 'a = {b = 1}\n',
         'a = [1]\n', '[b]\n', 'b = {}\n', '[a.b.c]\n', '"""', "'''", '\\',
         'e', '0', ':', 'T', 'é', '1979-05-27', '07:32:00', 'true']


def main():
    docs = DOCS + [BIG]
    docs += ['v = ' + v for v in VALUES]
    docs += ['v = [%s, 1]\nw = {x = %s}' % (v, v) for v in VALUES]
    for _ in range(300):
        d = BIG
        for _ in range(RNG.randint(1, 3)):
            i = RNG.randrange(len(d))
            j = i + RNG.choice([0, 0, 1, 1, 2, 9])
            d = d[:i] + RNG.choice(SMALL + ['']) + d[j:]
        docs.append(d)
    lines = [x for x in SMALL if x.endswith('\n') and len(x) > 1]
    for _ in range(900):
        docs.append(''.join(RNG.choice(lines)
                            for _ in range(RNG.randint(2, 6))))
    for _ in range(300):
        docs.append(''.join(RNG.choice(SMALL)
                            for _ in range(RNG.randint(2, 7))))
    docs = list(dict.fromkeys(docs))
    with open(OUT, 'w', newline='\n') as f:
        f.write('{ Generated by src/toml_goldens.py from CPython 3.12. '
                'Do not edit. }\nconst\n')
        f.write('  TOML_CASES: array[0..%d] of string = (\n'
                % (2 * len(docs) - 1))
        f.write(',\n'.join('  %s,\n    %s' % (lit(d), lit(answer(d)))
                           for d in docs))
        f.write(');\n')
    print(len(docs), 'cases')


if __name__ == '__main__':
    main()
