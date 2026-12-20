"""Record CPython codecs behaviour as goldens for the Codecs port.

Run with CPython 3.12 (the checked-in .inc was made with 3.12.13):

    python3.12 src/codecs_goldens.py

Writes units/fpc/Codecs/codecs_goldens.inc. Each case is an op and its
arguments joined by #1, and the expected text: hex of the result, or
'ERR ' + the exception message. Text travels as hex of its UTF-8 form
with lone surrogates kept (utf-8 'surrogatepass'), the port's str
model. Chunked (incremental) cases join their chunks with ','.
"""

import codecs
import random
import sys
import warnings
from pathlib import Path

OUT = (Path(__file__).resolve().parents[1] / 'units' / 'fpc' /
       'Codecs' / 'codecs_goldens.inc')

TEXT_CODECS = ['utf-8', 'utf-8-sig', 'utf-16', 'utf-16-le', 'utf-16-be',
               'utf-32', 'utf-32-le', 'utf-32-be', 'ascii', 'latin-1',
               'cp1252', 'unicode_escape', 'raw_unicode_escape', 'utf-7']
DEC_ERRORS = ['strict', 'replace', 'ignore', 'backslashreplace',
              'surrogateescape', 'surrogatepass']
ENC_ERRORS = ['strict', 'replace', 'ignore', 'backslashreplace',
              'xmlcharrefreplace', 'surrogateescape', 'surrogatepass']
BYTES_CODECS = ['base64', 'hex', 'quopri', 'uu', 'zlib', 'bz2']


def wtf8(s):
    return s.encode('utf-8', 'surrogatepass')


def rand_char(rng):
    r = rng.random()
    if r < 0.45:
        return chr(rng.randint(0x20, 0x7e))
    if r < 0.55:
        return rng.choice('\x00\t\n\r\\\'"+-/=~\x7f')
    if r < 0.7:
        return chr(rng.randint(0x80, 0xff))
    if r < 0.82:
        return chr(rng.choice([rng.randint(0x100, 0xd7ff),
                               rng.randint(0xe000, 0xfffd),
                               0x20ac, 0x2019, 0xfeff, 0xfffe]))
    if r < 0.9:
        return chr(rng.randint(0x10000, 0x10ffff))
    if r < 0.95:
        return chr(rng.randint(0xdc80, 0xdcff))
    return chr(rng.choice([rng.randint(0xd800, 0xdbff),
                           rng.randint(0xdc00, 0xdfff)]))


def rand_text(rng, n=None):
    if n is None:
        n = rng.choice([0, 1, 2, 3, rng.randint(1, 12), rng.randint(1, 40)])
    return ''.join(rand_char(rng) for _ in range(n))


def mutate_bytes(rng, b):
    b = bytearray(b)
    for _ in range(rng.choice([0, 1, 1, 2, 3])):
        if not b:
            b.append(rng.randrange(256))
            continue
        i = rng.randrange(len(b))
        op = rng.random()
        if op < 0.35:
            b[i] = rng.randrange(256)
        elif op < 0.6:
            del b[i]
        else:
            b.insert(i, rng.choice([rng.randrange(256), 0x80, 0xc0, 0xed,
                                    0xf4, 0xf8, 0xff, 0xfe, 0x5c, 0x2b,
                                    0x2d, 0x00, 0xd8, 0xdc]))
    return bytes(b)


def rand_escape_bytes(rng):
    parts = []
    for _ in range(rng.randint(0, 8)):
        r = rng.random()
        if r < 0.4:
            parts.append(bytes([rng.randint(0x20, 0x7e)]))
        elif r < 0.5:
            parts.append(bytes([rng.randint(0x80, 0xff)]))
        else:
            esc = rng.choice(['\\n', '\\t', '\\\\', "\\'", '\\x', '\\x4',
                              '\\x41', '\\xzz', '\\u', '\\u00e9',
                              '\\u12', '\\U0001f600', '\\U00110000',
                              '\\U0000004', '\\N{DIGIT ONE}', '\\N',
                              '\\101', '\\7', '\\8', '\\a', '\\q', '\\',
                              '\\ud800', '\\udc80'])
            parts.append(esc.encode('ascii'))
    return b''.join(parts)


def rand_bytes_for(rng, codec):
    r = rng.random()
    if codec in ('unicode_escape', 'raw_unicode_escape') and r < 0.7:
        return rand_escape_bytes(rng)
    if codec == 'utf-7' and r < 0.6:
        return mutate_bytes(rng, rand_text(rng).encode('utf-7'))
    if r < 0.25:
        return bytes(rng.randrange(256) for _ in range(rng.randint(0, 12)))
    try:
        base = rand_text(rng).encode(
            codec if codec not in ('unicode_escape',
                                   'raw_unicode_escape') else codec,
            'surrogatepass' if codec.startswith('utf') and
            codec != 'utf-7' else 'backslashreplace')
    except (UnicodeError, LookupError):
        base = rand_text(rng).encode('utf-8', 'surrogatepass')
    if codec in ('utf-16', 'utf-32', 'utf-8-sig') and rng.random() < 0.3:
        base = rng.choice([codecs.BOM_UTF16_LE, codecs.BOM_UTF16_BE,
                           codecs.BOM_UTF32_LE, codecs.BOM_UTF32_BE,
                           codecs.BOM_UTF8]) + base
    if rng.random() < 0.6:
        base = mutate_bytes(rng, base)
    return base


def chunks_of(rng, data):
    out = []
    i = 0
    while i < len(data):
        n = rng.choice([1, 1, 2, 3, rng.randint(1, 8)])
        out.append(data[i:i + n])
        i += n
    if rng.random() < 0.3:
        out.insert(rng.randint(0, len(out)), data[:0])
    return out


def run(thunk):
    try:
        return thunk()
    except Exception as e:  # recorded verbatim
        return 'ERR ' + str(e)


def hexs(b):
    return b.hex()


def gen_case(rng):
    k = rng.random()
    codec = rng.choice(TEXT_CODECS)
    if k < 0.35:
        errors = rng.choice(DEC_ERRORS)
        data = rand_bytes_for(rng, codec)
        return ['dec', codec, errors, hexs(data)], \
            run(lambda: hexs(wtf8(codecs.decode(data, codec, errors))))
    if k < 0.65:
        errors = rng.choice(ENC_ERRORS)
        text = rand_text(rng)
        return ['enc', codec, errors, hexs(wtf8(text))], \
            run(lambda: hexs(codecs.encode(text, codec, errors)))
    if k < 0.8:
        errors = rng.choice(DEC_ERRORS)
        data = rand_bytes_for(rng, codec)
        parts = chunks_of(rng, data)

        def idec():
            dec = codecs.getincrementaldecoder(codec)(errors)
            out = ''.join(dec.decode(p) for p in parts)
            out += dec.decode(b'', final=True)
            return hexs(wtf8(out))
        return ['idec', codec, errors, ','.join(hexs(p) for p in parts)], \
            run(idec)
    if k < 0.9:
        errors = rng.choice(ENC_ERRORS)
        text = rand_text(rng)
        pieces = []
        i = 0
        while i < len(text):
            n = rng.choice([1, 2, rng.randint(1, 6)])
            pieces.append(text[i:i + n])
            i += n

        def ienc():
            enc = codecs.getincrementalencoder(codec)(errors)
            out = b''.join(enc.encode(p) for p in pieces)
            out += enc.encode('', final=True)
            return hexs(out)
        return ['ienc', codec, errors,
                ','.join(hexs(wtf8(p)) for p in pieces)], run(ienc)
    bcodec = rng.choice(BYTES_CODECS)
    if rng.random() < 0.5:
        data = bytes(rng.randrange(256) for _ in range(rng.choice(
            [0, 1, 2, 3, rng.randint(1, 60)])))
        if rng.random() < 0.4:
            data = bytes(rng.choice(b'abc =\n\r.\t') for _ in data)
        return ['benc', bcodec, hexs(data)], \
            run(lambda: hexs(codecs.encode(data, bcodec)))
    src = bytes(rng.randrange(256) for _ in range(rng.randint(0, 40)))
    data = codecs.encode(src, bcodec)
    if bcodec in ('zlib', 'bz2'):
        if rng.random() < 0.4:
            data = mutate_bytes(rng, data)
    elif rng.random() < 0.6:
        data = mutate_bytes(rng, data)
    return ['bdec', bcodec, hexs(data)], \
        run(lambda: hexs(codecs.decode(data, bcodec)))


def lit(s):
    b = s.encode('utf-8')
    if not b:
        return "''"
    parts = []
    for i in range(0, len(b), 200):
        chunk = b[i:i + 200]
        out, inq = [], False
        for ch in chunk:
            if 32 <= ch < 127:
                if not inq:
                    out.append("'")
                    inq = True
                out.append("''" if ch == 39 else chr(ch))
            else:
                if inq:
                    out.append("'")
                    inq = False
                out.append('#%d' % ch)
        if inq:
            out.append("'")
        parts.append(''.join(out))
    return ' +\n    '.join(parts)


def main():
    # unicode_escape's invalid-escape DeprecationWarning is not modelled.
    warnings.simplefilter('ignore', DeprecationWarning)
    rng = random.Random(20261220)
    cases = []
    seen = set()
    while len(cases) < 4000:
        op, res = gen_case(rng)
        key = '\x01'.join(op)
        if key in seen:
            continue
        seen.add(key)
        cases.append((key, res))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/codecs_goldens.py from CPython %s '
                'codecs. Do not edit.\n'
                '  Ops: name #1 codec #1 [errors #1] hex data; text is '
                'hex of UTF-8 with lone surrogates kept.\n'
                '  Expected: hex result or ERR message. }\n\n'
                % sys.version.split()[0])
        n = len(cases)
        f.write('const\n  CdGoldenCount = %d;\n' % n)
        for name, idx in (('CdGoldenOps', 0), ('CdGoldenExpected', 1)):
            f.write('  %s: array[0..%d] of string = (\n' % (name, n - 1))
            f.write(',\n'.join('    ' + lit(c[idx]) for c in cases) + ');\n')
    print(n, 'cases', sum(c[1].startswith('ERR') for c in cases), 'errors')


if __name__ == '__main__':
    main()
