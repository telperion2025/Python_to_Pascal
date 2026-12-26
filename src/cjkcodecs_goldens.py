"""Goldens of units/fpc/CjkCodecs, from CPython 3.12.13.

    python3.12 -I src/cjkcodecs_goldens.py

Writes units/fpc/CjkCodecs/cjkcodecs_goldens.inc:

CkEncodeDigests    for each codec, the MD5 of code points with a line feed
                   behind each, encoded 1024 at a time with "ignore": all
                   below U+30000 and every 251st above, but no surrogates
CkDecodeDigests    the MD5 of the text of many byte sequences, each decoded
                   alone with "replace": all pairs that begin with $80 or
                   more, the longer ones of the codec, and for ISO 2022 all
                   pairs behind each escape sequence
CkGoldens          sessions with an incremental encoder or decoder:
                   codec #1 d or e #1 errors #1 steps #1 answers

Steps are divided by commas: "+" and hex for a call, "*" and hex for a call
with final, "s" for the state, "r" for reset, "b" to go back to the last
state that "s" gave, "z" to set the state 0. The state is the waiting input
in hex, ":", and the eight bytes of the codec as a number."""
import codecs
import hashlib
import os
import random
import sys

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(
    __file__))), 'units', 'fpc', 'CjkCodecs', 'cjkcodecs_goldens.inc')
NAMES = ('gb2312', 'gbk', 'gb18030', 'hz', 'big5', 'cp950', 'big5hkscs',
         'shift_jis', 'cp932', 'euc_jp', 'shift_jis_2004', 'euc_jis_2004',
         'euc_jisx0213', 'shift_jisx0213', 'euc_kr', 'cp949', 'johab',
         'iso2022_kr', 'iso2022_jp', 'iso2022_jp_1', 'iso2022_jp_2',
         'iso2022_jp_2004', 'iso2022_jp_3', 'iso2022_jp_ext')
ESCAPES = (b'\x1b(B', b'\x1b(J', b'\x1b(I', b'\x1b(A', b'\x1b$@', b'\x1b$A',
           b'\x1b$B', b'\x1b$(C', b'\x1b$(D', b'\x1b$(O', b'\x1b$(P',
           b'\x1b$(Q', b'\x1b$)C\x0e', b'\x1b&@\x1b$B', b'\x1b.A\x1bN',
           b'\x1b.F\x1bN', b'\x1bN')
PAIRS = ('\u304b\u309a', '\u304b', '\u30c8\u309a', '\xe6\u0300', '\xe6',
         '\u02e9\u02e5', '\u02e5\u02e9', '\u02e9', '\u31f7\u309a',
         '\xca\u0304', '\xca\u030c', '\xea\u0304', '\xea\u030c', '\xca',
         '\xea', '\u0304', '\u309a', '\u9b1c', '\u9b1d', '\u4ff1',
         '\U00020b9f', '\U0002000b', '\uff3c', '\uff5e', '\xa5', '\u203e',
         '\\', '~', '\u30fb', '\xb7', '\u2014', '\u2015', '\uff71',
         '\uac02', '\uac00', '\ud7a3', '\u3131', '\u3164', '\n', '\x1b',
         '\x0e', '\x0f')
ERRORS = ('strict', 'replace', 'ignore', 'backslashreplace',
          'xmlcharrefreplace', 'surrogateescape', 'cktext', 'ckbytes',
          'cknone')


def cktext(e):
    """a text that not every codec can write, and one character more"""
    return '<\u4e00>', min(e.end + 1, len(e.object))


def ckbytes(e):
    if isinstance(e, UnicodeDecodeError):
        return '?', e.end
    return b'\xff\x00', e.end


codecs.register_error('cktext', cktext)
codecs.register_error('ckbytes', ckbytes)


def encode_digest(name):
    md5 = hashlib.md5()
    points = [cp for cp in range(0x30000) if not 0xd800 <= cp < 0xe000]
    points += range(0x30000, 0x110000, 251)
    for i in range(0, len(points), 1024):
        md5.update(''.join(chr(cp) + '\n' for cp in points[i:i + 1024])
                   .encode(name, 'ignore'))
    return md5.hexdigest()


def sequences(name):
    """the byte sequences of CkDecodeDigests; the test makes the same"""
    if name.startswith('iso2022'):
        for esc in ESCAPES:
            for c1 in range(0x1e, 0x82):
                for c2 in range(0x1e, 0x82):
                    yield esc + bytes([c1, c2])
        return
    if name == 'hz':
        for c1 in range(0x1e, 0x82):
            for c2 in range(0x1e, 0x82):
                yield b'~{' + bytes([c1, c2])
        return
    for c1 in range(0x80, 0x100):
        for c2 in range(0x100):
            yield bytes([c1, c2])
    if name.startswith('euc_j'):
        for c1 in range(0x9e, 0x100):
            for c2 in range(0x9e, 0x100):
                yield bytes([0x8f, c1, c2])
    if name == 'gb18030':
        for n in range(0, 126 * 12600, 5):
            yield bytes([n // 12600 + 0x81, n // 1260 % 10 + 0x30,
                         n // 10 % 126 + 0x81, n % 10 + 0x30])
    if name == 'euc_kr':
        for c1 in range(0xa0, 0xc0):
            for c2 in range(0xbe, 0xd5):
                for c3 in range(0xa0, 0xd6):
                    yield bytes([0xa4, 0xd4, 0xa4, c1, 0xa4, c2, 0xa4, c3])


def decode_digest(name):
    md5 = hashlib.md5()
    for seq in sequences(name):
        md5.update((seq.decode(name, 'replace') + '\n')
                   .encode('utf-8', 'surrogatepass'))
    return md5.hexdigest()


def repertoire(rng, name):
    out = []
    while len(out) < 300:
        c = chr(rng.choice([rng.randrange(0x80, 0xd800),
                            rng.randrange(0x3000, 0x3400),
                            rng.randrange(0x4e00, 0xa000),
                            rng.randrange(0xac00, 0xd7a4),
                            rng.randrange(0x20000, 0x2a000)]))
        try:
            c.encode(name)
            out.append(c)
        except UnicodeEncodeError:
            pass
    return out


def rand_text(rng, rep):
    out = []
    for _ in range(rng.choice([1, 2, 3, 6, 12])):
        r = rng.random()
        if r < 0.45:
            out.append(rng.choice(rep))
        elif r < 0.75:
            out.append(rng.choice(PAIRS))
        elif r < 0.9:
            out.append(chr(rng.randrange(0x20, 0x7f)))
        elif r < 0.95:
            out.append(chr(rng.randrange(0x80, 0x3000)))
        else:
            out.append(chr(rng.choice([0xdc80, 0xd800, 0x1f600, 0x10ffff,
                                       0xffff])))
    return ''.join(out)


def rand_bytes(rng, name, rep):
    data = bytearray()
    for _ in range(rng.choice([1, 1, 2, 3])):
        if name.startswith('iso2022') and rng.random() < 0.5:
            data += rng.choice(ESCAPES)
            data += bytes(rng.randrange(0x20, 0x80)
                          for _ in range(rng.randrange(5)))
        elif rng.random() < 0.1 and name.startswith('iso2022'):
            data += b'\x1b$' + b' ' * rng.randrange(20)
        data += rand_text(rng, rep).encode(name, 'ignore')
        if rng.random() < 0.3 and data:
            data[rng.randrange(len(data))] = rng.randrange(256)
        if rng.random() < 0.2 and data:
            del data[rng.randrange(len(data))]
    return bytes(data)


def show_state(state):
    if isinstance(state, tuple):
        return '%s:%d' % (state[0].hex(), state[1])
    raw = state.to_bytes(17, 'little')
    n = raw[0]
    return '%s:%d' % (raw[1:n + 1].hex(),
                      int.from_bytes(raw[n + 1:n + 9], 'little'))


def session(rng, name, rep):
    kind = rng.choice('de')
    errors = rng.choice(ERRORS)
    if kind == 'd':
        data = rand_bytes(rng, name, rep)
        obj = codecs.getincrementaldecoder(name)(errors)
        saved = (b'', 0)
    else:
        data = rand_text(rng, rep)
        obj = codecs.getincrementalencoder(name)(errors)
        saved = 0
    first = saved = obj.getstate()
    zero = (b'', 0) if kind == 'd' else 0
    steps, answers = [], []
    i = 0
    ended = False
    while not ended:
        r = rng.random()
        if r < 0.15:
            steps.append('s')
            saved = obj.getstate()
            answers.append(show_state(saved))
            continue
        if r < 0.18:
            steps.append('r')
            obj.reset()
            continue
        if r < 0.21:
            steps.append('b')
            obj.setstate(saved)
            continue
        if r < 0.22 and kind == 'e':
            steps.append('z')
            obj.setstate(zero)
            continue
        n = rng.choice([1, 1, 2, 3, 8])
        part = data[i:i + n]
        i += n
        ended = i >= len(data)
        final = ended or rng.random() < 0.1
        raw = part if kind == 'd' else part.encode('utf-8', 'surrogatepass')
        steps.append(('*' if final else '+') + raw.hex())
        try:
            call = obj.decode if kind == 'd' else obj.encode
            res = call(part, final)
            if kind == 'd':
                res = res.encode('utf-8', 'surrogatepass')
            answers.append(res.hex())
        except Exception as e:
            answers.append('ERR ' + str(e))
    try:
        end = show_state(obj.getstate())
    except UnicodeEncodeError:
        return None     # a surrogate waits: Python cannot say its state
    steps.append('s')
    answers.append(end)
    del first
    return '\x01'.join([name, kind, errors, ','.join(steps),
                        '\x02'.join(answers)])


def lit(s):
    parts = []
    for i in range(0, len(s), 120):
        out = ''
        for ch in s[i:i + 120]:
            out += "''" if ch == "'" else "'#%d'" % ord(ch) \
                if not ' ' <= ch <= '~' else ch
        parts.append(("'" + out + "'").replace("''#", "#", 1)
                     if out.startswith("'#") else "'" + out + "'")
    return ' +\n      '.join(parts)


def main():
    rng = random.Random(20261226)
    rows = {'Encode': [], 'Decode': []}
    goldens = []
    for name in NAMES:
        rows['Encode'].append("    ('%s', '%s')" % (name, encode_digest(name)))
        rows['Decode'].append("    ('%s', '%s')" % (name, decode_digest(name)))
        rep = repertoire(rng, name)
        n = 0
        while n < (130 if name.startswith('iso2022') else 70):
            try:
                g = session(rng, name, rep)
            except UnicodeEncodeError:
                continue
            if g is not None:
                goldens.append(g)
                n += 1
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/cjkcodecs_goldens.py from CPython %s. '
                'Do not edit. }\n\nconst\n' % sys.version.split()[0])
        for kind, r in rows.items():
            f.write('  Ck%sDigests: array[0..%d, 0..1] of string = (\n%s);\n'
                    % (kind, len(r) - 1, ',\n'.join(r)))
        f.write('  CkGoldens: array[0..%d] of string = (\n%s);\n' % (
            len(goldens) - 1, ',\n'.join('    ' + lit(g) for g in goldens)))
    print(len(goldens), 'sessions,', sum('ERR ' in g for g in goldens),
          'with errors,', sum('overflow' in g for g in goldens), 'overflows')


if __name__ == '__main__':
    main()
