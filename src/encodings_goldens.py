"""Record CPython behaviour of the codecs the Encodings unit registers.

Run with CPython 3.12 (the checked-in .inc was made with 3.12.13):

    python3.12 src/encodings_goldens.py

Writes units/fpc/Encodings/encodings_goldens.inc in the format of
src/codecs_goldens.py: an op and its arguments joined by #1, and the
expected hex result or 'ERR ' + message. Ops are 'lookup' (the
CodecInfo name of an encoding name), 'dec'/'enc' (one shot) and
'idec'/'ienc' (chunks joined by ',') over the 68 single-byte charmaps,
the CJK codecs, punycode and idna, with every standard error handler.
"""

import codecs
import encodings.aliases
import pkgutil
import random
import sys
import warnings
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import encodings_tables  # noqa: E402

OUT = (Path(__file__).resolve().parents[1] / 'units' / 'fpc' /
       'Encodings' / 'encodings_goldens.inc')

CHARMAPS = [codecs.lookup(m).name for m in encodings_tables.CHARMAPS]
CJK = ['euc_jp', 'shift_jis', 'cp932', 'iso2022_jp', 'euc_kr', 'gb2312',
       'gbk', 'big5', 'hz', 'johab', 'gb18030', 'cp949', 'cp950',
       'big5hkscs', 'shift_jis_2004', 'euc_jis_2004', 'shift_jisx0213',
       'euc_jisx0213', 'iso2022_kr', 'iso2022_jp_1', 'iso2022_jp_2',
       'iso2022_jp_2004', 'iso2022_jp_3', 'iso2022_jp_ext']
OTHER = ['punycode', 'idna']
DEC_ERRORS = ['strict', 'replace', 'ignore', 'backslashreplace',
              'surrogateescape', 'surrogatepass']
ENC_ERRORS = ['strict', 'replace', 'ignore', 'backslashreplace',
              'xmlcharrefreplace', 'surrogateescape', 'surrogatepass']

# the units call these codecs by the name in their error messages
PASCAL_NAMES = {'iso8859-1': 'latin-1', 'charmap': 'latin-1',
                'unicode-escape': 'unicode_escape'}

REPERTOIRE = {}


def repertoire(codec):
    """Characters the codec can encode (sampled for CJK)."""
    if codec not in REPERTOIRE:
        chars = []
        if codec in CHARMAPS:
            for b in range(256):
                try:
                    chars.append(bytes([b]).decode(codec))
                except UnicodeDecodeError:
                    pass
        elif codec in CJK:
            rng = random.Random(codec)
            for c in range(0x80, 0x10000):
                if 0xd800 <= c < 0xe000:
                    continue
                try:
                    chr(c).encode(codec)
                    chars.append(chr(c))
                except UnicodeEncodeError:
                    pass
            chars = rng.sample(chars, min(400, len(chars)))
        else:
            chars = [chr(c) for c in range(0x20, 0x7f)] + \
                ['\xe9', '\xfc', '\u4e2d', '\u0434', '-', '.']
        REPERTOIRE[codec] = chars
    return REPERTOIRE[codec]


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




def rand_text_for(rng, codec):
    n = rng.choice([0, 1, 2, 3, rng.randint(1, 12), rng.randint(1, 40)])
    rep = repertoire(codec)
    out = []
    for _ in range(n):
        r = rng.random()
        if r < 0.75 and rep:
            out.append(rng.choice(rep))
        elif r < 0.85:
            out.append(chr(rng.randint(0x20, 0x7e)))
        else:
            out.append(rand_char(rng))
    return ''.join(out)


def rand_bytes_for(rng, codec):
    r = rng.random()
    if r < 0.2:
        return bytes(rng.randrange(256) for _ in range(rng.randint(0, 12)))
    try:
        base = rand_text_for(rng, codec).encode(codec, 'ignore'
                                                 if codec != 'idna' else
                                                 'strict')
    except (UnicodeError, ValueError):
        base = rand_text_for(rng, codec).encode('utf-8', 'surrogatepass')
    if rng.random() < 0.5:
        base = mutate_bytes(rng, base)
    return base


def lookup_names(rng):
    names = []
    everything = {m.name for m in pkgutil.iter_modules(encodings.__path__)}
    for alias in sorted(set(encodings.aliases.aliases) | everything):
        try:
            codecs.lookup(alias)
        except LookupError:
            continue    # a module that is no codec, or one of Windows
        names.append(alias)
    names += sorted(set(CHARMAPS) | set(CJK) | set(OTHER))
    variants = []
    for n in names:
        variants.append(n)
        if rng.random() < 0.3:
            variants.append(n.upper())
        if rng.random() < 0.3:
            variants.append(n.replace('_', '-'))
        if rng.random() < 0.2:
            variants.append(' ' + n.replace('_', ' ') + ' ')
    variants += ['cp9999', 'nonexistent', 'mac-xyz', 'iso8859-12', '',
                 'koi8', 'cp', 'latin0x', 'big5-hkscx', 'cp1252x']
    return variants


def gen_case(rng):
    codec = rng.choice(CHARMAPS * 2 + CJK * 3 + OTHER * 2)
    k = rng.random()
    if k < 0.35:
        errors = rng.choice(DEC_ERRORS)
        data = rand_bytes_for(rng, codec)
        return ['dec', codec, errors, hexs(data)], \
            run(lambda: hexs(wtf8(codecs.decode(data, codec, errors))))
    if k < 0.7:
        errors = rng.choice(ENC_ERRORS)
        text = rand_text_for(rng, codec)
        return ['enc', codec, errors, hexs(wtf8(text))], \
            run(lambda: hexs(codecs.encode(text, codec, errors)))
    if k < 0.85:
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
    errors = rng.choice(ENC_ERRORS)
    text = rand_text_for(rng, codec)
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
    warnings.simplefilter('ignore', DeprecationWarning)
    rng = random.Random(20261220)
    cases = []
    seen = set()
    for name in lookup_names(rng):
        key = 'lookup\x01' + name
        if key in seen:
            continue
        seen.add(key)
        res = run(lambda: codecs.lookup(name).name)
        cases.append((key, PASCAL_NAMES.get(res, res)))
    while len(cases) < 7000:
        op, res = gen_case(rng)
        key = '\x01'.join(op)
        if key in seen:
            continue
        seen.add(key)
        cases.append((key, res))
    # idna in pieces: names with good and bad labels
    while len(cases) < 7400:
        labels = [rng.choice(['a', 'www', 'b\xfccher', 'B\xdcCHER', '\u4e2d',
                              'xn--bcher-kva', 'xn--fiqs8s', 'XN--FIQS8S',
                              'ex-1', 'x' * 63, 'x' * 64, '', 'a\u0300',
                              '\u05d0', 'xn--a'])
                  for _ in range(rng.randint(1, 4))]
        text = ''.join(x + rng.choice('...\u3002\uff0e\uff61') for x in labels)
        if rng.random() < 0.5:
            text = text[:-1]
        dec = rng.random() < 0.5
        if dec:
            parts = chunks_of(rng, text.replace('\u3002', '.').encode(
                'ascii', 'ignore' if rng.random() < 0.8 else
                'backslashreplace') + b'\xe9' * (rng.random() < 0.05))
            key = 'idec\x01idna\x01strict\x01' + ','.join(map(hexs, parts))
        else:
            parts = chunks_of(rng, text)
            key = 'ienc\x01idna\x01strict\x01' + ','.join(
                hexs(wtf8(p)) for p in parts)

        def pieces():
            obj = (codecs.getincrementaldecoder if dec else
                   codecs.getincrementalencoder)('idna')()
            call = obj.decode if dec else obj.encode
            out = [call(p) for p in parts] + [call(text[:0] if not dec
                                                   else b'', True)]
            return hexs(wtf8(''.join(out)) if dec else b''.join(out))
        if key not in seen:
            seen.add(key)
            cases.append((key, run(pieces)))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/encodings_goldens.py from CPython %s '
                'codecs. Do not edit.\n'
                '  Ops: name #1 codec #1 [errors #1] hex data; text is '
                'hex of UTF-8 with lone surrogates kept.\n'
                '  Expected: hex result, codec name or ERR message. }\n\n'
                % sys.version.split()[0])
        n = len(cases)
        f.write('const\n  EnGoldenCount = %d;\n' % n)
        for name, idx in (('EnGoldenOps', 0), ('EnGoldenExpected', 1)):
            f.write('  %s: array[0..%d] of string = (\n' % (name, n - 1))
            f.write(',\n'.join('    ' + lit(c[idx]) for c in cases) + ');\n')
    print(n, 'cases', sum(c[1].startswith('ERR') for c in cases), 'errors')


if __name__ == '__main__':
    main()
