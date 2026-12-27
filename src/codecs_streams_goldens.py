"""Record the streams of CPython's codecs module for the unit CodecStreams.

    python3.12 src/codecs_streams_goldens.py

Writes units/fpc/Codecs/codecs_streams_goldens.inc (the checked-in file was
made with 3.12.13). A case is a line of fields joined by '|': the kind, the
encodings, the error handler, the bytes of the stream, and the operations
with their arguments; then the results of all operations. Text and bytes
travel as hex, text in UTF-8 with lone surrogates kept.
"""

import codecs
import io
import random
import sys
import warnings
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from codecs_goldens import rand_char  # noqa: E402
from pascal_literals import pas  # noqa: E402

OUT = (Path(__file__).resolve().parents[1] / 'units' / 'fpc' /
       'Codecs' / 'codecs_streams_goldens.inc')

PLAIN = ['utf-8', 'utf-8-sig', 'utf-16', 'utf-16-le', 'utf-16-be', 'utf-32',
         'utf-32-le', 'utf-32-be', 'ascii', 'latin-1', 'cp1252',
         'unicode_escape', 'raw_unicode_escape', 'utf-7', 'koi8-r', 'idna',
         'punycode', 'rot13']
CJK = ['shift_jis', 'euc_jp', 'iso2022_jp', 'gb18030', 'hz', 'big5hkscs',
       'euc_jis_2004', 'iso2022_kr', 'cp949', 'euc_kr']
BYTES = ['hex', 'base64', 'quopri', 'uu']
ERRORS = ['strict', 'strict', 'replace', 'ignore', 'backslashreplace',
          'surrogateescape', 'xmlcharrefreplace']
CJK_TEXT = ('\u3042\u30a2\u4e2d\u6587\uac00\ud55c\u304b\u309a\xe9\xca'
            '\u0304\u20ac')
ENDS = ['\n', '\n', '\r\n', '\r', '\u2028', '\x85', '\x0b', '\x1c']


def text(rng, enc, n=None):
    """Lines of text that the codec can mostly write."""
    if n is None:
        n = rng.choice([0, 1, 5, 20, 90, 200])
    out = []
    for _ in range(n):
        r = rng.random()
        if r < 0.1:
            out.append(rng.choice(ENDS))
        elif r < 0.7:
            out.append(chr(rng.randint(0x20, 0x7e)))
        elif enc in CJK:
            out.append(rng.choice(CJK_TEXT))
        elif r < 0.8 and enc not in ('ascii', 'idna'):
            out.append(rng.choice('\xe9\xdf\u20ac\u0436'))
        elif r < 0.81:
            out.append(rand_char(rng))
    return ''.join(out)


def data_for(rng, enc):
    """The bytes of a stream in this encoding, sometimes damaged."""
    if enc in BYTES:
        raw = bytes(rng.choice(b'abc xyz=\r\n\xff\x00')
                    for _ in range(rng.choice([0, 3, 40, 150])))
        data = codecs.encode(raw, enc)
    elif enc == 'rot13':
        data = b'abc'
    else:
        t = text(rng, enc)
        if enc == 'idna':
            t = '.'.join(x[:20] for x in t.split() if x)[:60]
        try:
            data = t.encode(enc, 'ignore')
        except UnicodeError:
            data = b'abc.d\n'
    if data and rng.random() < 0.3:
        b = bytearray(data)
        r = rng.random()
        i = rng.randrange(len(b))
        if r < 0.4:
            b[i] = rng.randrange(256)
        elif r < 0.7:
            del b[i:]
        else:
            b.insert(i, rng.choice([0x80, 0xff, 0xc3, 0x1b, 0x0a]))
        data = bytes(b)
    return data


def show(x):
    if x is None:
        return '-'
    if isinstance(x, str):
        return x.encode('utf-8', 'surrogatepass').hex()
    if isinstance(x, (bytes, bytearray)):
        return bytes(x).hex()
    return '[' + ','.join(show(i) for i in x) + ']'


def err(e):
    return 'ERR %s %s' % (type(e).__name__, str(e).encode(
        'utf-8', 'backslashreplace').hex())


def opt(s):
    return None if s == 'N' else int(s)


def run(kind, enc, enc2, errors, data, ops):
    """Do the operations; this is what the Pascal test does too."""
    stream = io.BytesIO(data)
    if kind == 'R':
        o = codecs.getreader(enc)(stream, errors)
    elif kind == 'W':
        o = codecs.getwriter(enc)(stream, errors)
    elif kind == 'B':
        info = codecs.lookup(enc)
        o = codecs.StreamReaderWriter(stream, info.streamreader,
                                      info.streamwriter, errors)
    else:
        o = codecs.EncodedFile(stream, enc, enc2, errors)
    binary = kind == 'E' and enc != 'rot13' or enc in BYTES
    res = []
    for op in ops:
        k, *a = op.split(':')
        try:
            if k == 'read':
                r = show(o.read(*map(int, a)))
            elif k == 'readf':
                r = show(o.read(int(a[0]), int(a[1]), True))
            elif k == 'line':
                r = show(o.readline(opt(a[0])))
            elif k == 'linek':
                r = show(o.readline(opt(a[0]), False))
            elif k == 'lines':
                r = show(o.readlines())
            elif k == 'linesk':
                r = show(o.readlines(None, False))
            elif k == 'next':
                r = show(next(o, None))
            elif k in ('write', 'wlines'):
                a = [bytes.fromhex(x) for x in a]
                if not binary:
                    a = [x.decode('utf-8', 'surrogatepass') for x in a]
                if k == 'write':
                    r = show(o.write(a[0]) and None)
                else:
                    r = show(o.writelines(a) and None)
            elif k == 'reset':
                r = show(o.reset())
            elif k == 'seek':
                r = show(o.seek(int(a[0]), int(a[1])))
            elif k == 'tell':
                r = str(stream.tell())
            elif k == 'value':
                r = show(stream.getvalue())
        except Exception as e:
            r = err(e)
        res.append(r)
    return res


def read_ops(rng, enc, kind):
    ops = []
    for _ in range(rng.randint(1, 8)):
        r = rng.random()
        if r < 0.25:
            ops.append('read:%d' % rng.choice([-1, 0, 1, 2, 7, 40]))
        elif r < 0.35 and kind == 'R' and enc not in CJK:
            ops.append('read:%d:%d' % (rng.choice([-1, 1, 3, 30]),
                                       rng.choice([-1, 0, 1, 5, 12])))
        elif r < 0.4 and kind == 'R' and enc not in CJK:
            ops.append('readf:%d:%d' % (rng.choice([-1, 5, 30]),
                                        rng.choice([-1, 5])))
        elif r < 0.65:
            ops.append('line:%s' % rng.choice(['N', 'N', 'N', '0', '1', '10',
                                               '300']))
        elif r < 0.7 and kind == 'R' and enc not in CJK:
            ops.append('linek:%s' % rng.choice(['N', 'N', '10']))
        elif r < 0.75:
            ops.append('lines')
        elif r < 0.78 and kind == 'R' and enc not in CJK:
            ops.append('linesk')
        elif r < 0.9:
            ops.append('next')
        elif r < 0.93:
            ops.append('reset')
        elif r < 0.96:
            ops.append('seek:%d:%d' % rng.choice([(0, 0), (3, 0), (0, 2)]))
        else:
            ops.append('tell')
    return ops


def write_ops(rng, enc, enc2, kind):
    def one():
        if kind == 'E':
            if enc in BYTES:
                d = data_for(rng, enc)
            else:
                d = text(rng, enc2, rng.choice([0, 2, 10]))
                try:
                    d = d.encode(enc, 'ignore')
                except UnicodeError:
                    d = b'abc'
        elif enc in BYTES:
            d = bytes(rng.randrange(256) for _ in range(rng.randint(0, 9)))
        else:
            d = text(rng, enc, rng.choice([0, 1, 2, 10])).encode(
                'utf-8', 'surrogatepass')
        return d.hex()
    ops = []
    for _ in range(rng.randint(1, 7)):
        r = rng.random()
        if r < 0.7:
            ops.append('write:' + one())
        elif r < 0.8:
            ops.append('wlines:' + ':'.join(
                one() for _ in range(rng.randint(1, 3))))
        elif r < 0.9:
            ops.append('reset')
        elif r < 0.95:
            ops.append('seek:%d:%d' % rng.choice([(0, 0), (2, 0), (0, 2)]))
        else:
            ops.append('tell')
    return ops


def split_at(rng, x):
    cuts = sorted(rng.randint(0, len(x)) for _ in range(rng.randint(0, 5)))
    return [x[i:j] for i, j in zip([0] + cuts, cuts + [len(x)])]


def main():
    warnings.simplefilter('ignore')
    rng = random.Random(20261227)
    cases = []
    everything = PLAIN + PLAIN + CJK + BYTES
    for n in range(3600):
        kind = rng.choice('RRRWWBEI')
        enc = rng.choice(everything)
        enc2 = enc
        errors = rng.choice(ERRORS)
        if enc in BYTES and rng.random() < 0.9:
            errors = 'strict'
        data = b''
        if kind == 'I':
            # iterencode and iterdecode; those of codecs to bytes and of
            # rot13 have other types
            if enc in BYTES or enc == 'rot13':
                continue
            back = rng.random() < 0.5
            if back:
                items = split_at(rng, data_for(rng, enc))
            else:
                items = split_at(rng, text(rng, enc, 12))
            try:
                fn = codecs.iterdecode if back else codecs.iterencode
                res = [show(list(fn(items, enc, errors)))]
            except Exception as e:
                res = [err(e)]
            kind = 'D' if back else 'C'
            ops = [show(i) for i in items]
        else:
            if kind == 'E':
                if enc in BYTES or enc == 'rot13':
                    enc2 = enc = 'utf-8'
                enc2 = rng.choice([e for e in everything
                                   if e not in BYTES and e != 'rot13'])
                if errors == 'xmlcharrefreplace':
                    errors = 'replace'
            if kind in 'RBE':
                data = data_for(rng, enc2)
            if kind == 'R':
                ops = read_ops(rng, enc, kind)
            elif kind == 'W':
                ops = write_ops(rng, enc, enc2, kind) + ['value']
            else:
                ops = []
                for _ in range(2):
                    ops += (read_ops(rng, enc2, kind) if rng.random() < 0.5
                            else write_ops(rng, enc, enc2, kind))
                ops.append('value')
            res = run(kind, enc, enc2, errors, data, ops)
        cases.append(('|'.join([kind, enc, enc2, errors, data.hex(),
                                ';'.join(ops)]), ';'.join(res)))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ made by src/codecs_streams_goldens.py with CPython %s }\n'
                % sys.version.split()[0])
        f.write('const\n  cStreamCases: array[0..%d, 0..1] of string = (\n'
                % (len(cases) - 1))
        for i, (a, b) in enumerate(cases):
            f.write('    (%s,\n    %s)%s\n' % (
                pas(a), pas(b), ',' if i < len(cases) - 1 else ');'))
    print(len(cases), 'cases', sum('ERR' in b for _, b in cases),
          'with errors')


main()
