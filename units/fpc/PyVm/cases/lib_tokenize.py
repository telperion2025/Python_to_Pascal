def err(label, f, *a, **k):
    try:
        r = f(*a, **k)
        s = label + ' OK ' + repr(r)
    except Exception as e:
        s = label + ' ' + type(e).__name__ + ' ' + str(e)
    print(s)
    return s


import io
import tokenize

# === generate_tokens over small sources ===
SOURCES = [
    'x = 1\n',
    'x = 1 + 2\n',
    'def f(a, b=2):\n    return a + b\n',
    '# a comment\nx = "hi"  # trailing\n',
    'if x:\n    y()\nelse:\n    z()\n',
    's = """multi\nline"""\n',
    'l = [1, 2,\n     3]\n',
    'x: int = 5\n',
    '@dec\ndef f():\n    pass\n',
    '',
    '\n\n',
    'print(f"{x!r:>10}")\n',
    'async def g():\n    await h()\n',
    'class C(Base):\n    x = 1\n',
    'while True:\n    break\n',
    'try:\n    pass\nexcept E as e:\n    raise\n',
    'import os, sys\nfrom x import y as z\n',
    'a = b"bytes" r"raw" u"uni"\n',
    'x = 1 ; y = 2\n',
    'del x[0]\n',
]
for src in SOURCES:
    print('== source', repr(src))
    try:
        toks = list(tokenize.generate_tokens(io.StringIO(src).readline))
    except Exception as e:
        print('gen', type(e).__name__, str(e))
        continue
    for t in toks:
        print('tok', tokenize.tok_name[t.type], repr(t.string),
              t.start, t.end)

# === token attributes ===
print('== attributes')
toks = list(tokenize.generate_tokens(io.StringIO('x = 1\n').readline))
t0 = toks[0]
print('attr', t0.type, repr(t0.string), t0.start, t0.end, repr(t0.line))
print('exact', repr(t0.exact_type) if hasattr(t0, 'exact_type')
      else 'n/a')
print('tokname', tokenize.tok_name[tokenize.NAME],
      tokenize.tok_name[tokenize.NUMBER])
print('constants', tokenize.ENDMARKER, tokenize.NAME, tokenize.NUMBER,
      tokenize.STRING, tokenize.NEWLINE, tokenize.INDENT,
      tokenize.DEDENT, tokenize.OP, tokenize.COMMENT, tokenize.NL,
      tokenize.ENCODING)

# === untokenize ===
print('== untokenize')
src = 'x = 1 + 2\n'
toks = list(tokenize.generate_tokens(io.StringIO(src).readline))
print('untok', repr(tokenize.untokenize(toks)))
toks2 = [(t.type, t.string) for t in toks]
print('untok2', repr(tokenize.untokenize(toks2)))

# === errors ===
print('== errors')
err('e.eof', lambda: list(tokenize.generate_tokens(
    io.StringIO('x = (1\n').readline)))
err('e.indent', lambda: list(tokenize.generate_tokens(
    io.StringIO('  x = 1\n y = 2\n').readline)))
err('e.tokenerr', lambda: list(tokenize.generate_tokens(1)))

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
err('encbad', tokenize.detect_encoding, rl([b'# coding: bogus\n']))
print('done')
