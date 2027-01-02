def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        s = label + ' OK ' + repr(r)
    except Exception as e:
        s = label + ' ' + type(e).__name__ + ' ' + str(e)
    print(s)
    return s


import tokenize


def readline_of(src):
    lines = src.splitlines(keepends=True)
    it = iter(lines)

    def readline():
        return next(it, '')
    return readline


def toks_of(src):
    return list(tokenize.generate_tokens(readline_of(src)))


# === generate_tokens over sources ===
SOURCES = [
    'x = 1\n',
    'x=1\n',
    'x = 1 + 2 * 3\n',
    'def f(a, b=2, *c, **d):\n    return a\n',
    '# comment only\n',
    'x = "hi"  # trailing\n',
    "s = 'single' t = \"double\"\n",
    's = """multi\nline\nstring"""\n',
    "s = '''multi\nline'''+\"x\"\n",
    'l = [1, 2,\n     3, 4]\n',
    'd = {"a": 1,\n     "b": 2}\n',
    't = (1,\n     2)\n',
    'if x:\n    y()\nelif z:\n    w()\nelse:\n    v()\n',
    'for i in range(3):\n    print(i)\n',
    'while True:\n    break\n    continue\n',
    'class C(Base, metaclass=M):\n    x: int = 1\n',
    '@dec\n@dec2(arg)\ndef f():\n    pass\n',
    'async def g():\n    await h()\n    async with x: pass\n',
    'try:\n    pass\nexcept E as e:\n    raise\nfinally:\n    pass\n',
    'import os, sys\nfrom x import y as z, w\n',
    'from . import rel\nfrom ..pkg import mod\n',
    'a = b"bytes" r"raw" u"uni" f"fmt"\n',
    'x = 1 ; y = 2 ; z = 3\n',
    'del x[0], y\n',
    'global g\nnonlocal n\n',
    'assert x, "msg"\n',
    'with open(f) as a, open(g) as b:\n    pass\n',
    'x = 1 if c else 2\n',
    'l = [x for x in y if x]\n',
    'd = {k: v for k, v in z}\n',
    's = {x for x in y}\n',
    'g = (x for x in y)\n',
    'lam = lambda a, b=1, *c: a\n',
    'x += 1\ny -= 2\nz *= 3\nw /= 4\n',
    'a @= b\nc //= d\ne %= f\n',
    'g <<= 1\nh >>= 2\ni &= 3\nj |= 4\nk ^= 5\n',
    'p = q **= r\n' if False else 'p = q ** r\n',
    'b = a and c or not d\n',
    'e = f is g is not h\n',
    'i = j in k not in l\n',
    'm = ~n\n',
    'o = -p + +q\n',
    'r = s[1:2, 3]\n',
    't = u[1:2:3, ..., 4]\n',
    'v = w.x.y(1, k=2, *a, **b)\n',
    'print(f"{x!r:>10} {y}")\n',
    'print(f"{x:{w}}")\n',
    'x: int\ny: List[str] = []\n',
    'def h() -> int:\n    return 1\n',
    'match cmd:\n    case 1 | 2:\n        pass\n',
    'x = 0x1F + 0o17 + 0b101 + 1_000 + 1.5e-3\n',
    'y = .5 + 5. + 1j + 2J\n',
    'z = ...\n',
]
for src in SOURCES:
    print('== source', repr(src))
    try:
        toks = toks_of(src)
    except Exception as e:
        print('gen', type(e).__name__, str(e))
        continue
    for t in toks:
        print('tok', tokenize.tok_name[t.type], repr(t.string),
              t.start, t.end)

# === token attributes ===
print('== attributes')
toks = toks_of('x = 1\n')
t0 = toks[0]
print('attr', t0.type, repr(t0.string), t0.start, t0.end, repr(t0.line))
print('exact', t0.exact_type)
print('tokname', tokenize.tok_name[tokenize.NAME],
      tokenize.tok_name[tokenize.NUMBER], tokenize.tok_name[tokenize.OP])
print('constants', tokenize.ENDMARKER, tokenize.NAME, tokenize.NUMBER,
      tokenize.STRING, tokenize.NEWLINE, tokenize.INDENT,
      tokenize.DEDENT, tokenize.OP, tokenize.COMMENT, tokenize.NL,
      tokenize.ENCODING, tokenize.TYPE_COMMENT, tokenize.TYPE_IGNORE,
      tokenize.SOFT_KEYWORD, tokenize.ERRORTOKEN, tokenize.N_TOKENS)
print('exact-types', repr(sorted(tokenize.EXACT_TOKEN_TYPES.items()))[:80])
print('tok-name-len', len(tokenize.tok_name))

# === TokenInfo ===
ti = tokenize.TokenInfo(tokenize.NAME, 'x', (1, 0), (1, 1), 'x = 1\n')
print('tokeninfo', repr(ti))
print('ti-fields', ti.type, repr(ti.string), ti.start, ti.end,
      repr(ti.line))
print('ti-tuple', tuple(ti) == (ti.type, ti.string, ti.start, ti.end,
                                ti.line))

# === untokenize ===
print('== untokenize')
for src in ['x = 1 + 2\n', 'def f():\n    pass\n', 'x=1\n',
            'if a:\n    b\nelse:\n    c\n']:
    toks = toks_of(src)
    print('untok', repr(src), repr(tokenize.untokenize(toks)))
    toks2 = [(t.type, t.string) for t in toks]
    print('untok2', repr(src), repr(tokenize.untokenize(toks2)))
    toks5 = [tuple(t) for t in toks]
    print('untok5', repr(src), repr(tokenize.untokenize(toks5)))

# === errors ===
print('== errors')
err('e.eof', lambda: toks_of('x = (1\n'))
err('e.eof2', lambda: toks_of('x = "abc\n'))
err('e.indent', lambda: toks_of('  x = 1\n y = 2\n'))
err('e.indent2', lambda: toks_of('if x:\npass\n'))
err('e.dedent', lambda: toks_of('if x:\n    a\n  b\n'))
err('e.tokenerr', lambda: list(tokenize.generate_tokens(1)))
err('e.badchar', lambda: toks_of('x = $\n'))

# === detect_encoding ===
print('== detect_encoding')


def rl(lines):
    it = iter(lines)

    def readline():
        return next(it, b'')
    return readline


print('enc1', tokenize.detect_encoding(rl([b'x = 1\n'])))
print('enc2', tokenize.detect_encoding(rl([b'# coding: latin-1\n',
                                           b'x = 1\n'])))
print('enc3', tokenize.detect_encoding(rl([b'\xef\xbb\xbf', b'x = 1\n'])))
print('enc4', tokenize.detect_encoding(rl([b'# coding=utf-8\n'])))
print('enc5', tokenize.detect_encoding(rl([b'#!/usr/bin/env python\n',
                                           b'# coding: ascii\n'])))
err('enc6', tokenize.detect_encoding, rl([b'\xef\xbb\xbf# coding: x\n']))
err('encbad', tokenize.detect_encoding, rl([b'# coding: bogus\n']))
err('encbad2', tokenize.detect_encoding,
    rl([b'\xef\xbb\xbf# coding: latin-1\n']))
err('encbad3', tokenize.detect_encoding, rl([b'x = 1\n# coding: x\n']))

# === tokenize.open and module surface ===
print('== surface')
print('all', repr(sorted(tokenize.__all__)))
print('doc', repr(tokenize.__doc__[:40]))
print('gen-doc', repr(tokenize.generate_tokens.__doc__[:30]))
print('compat', tokenize.COMMENT < tokenize.NL,
      tokenize.NL < tokenize.INDENT)
print('done')
