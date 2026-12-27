"""Record what CPython's plistlib makes of whole files, good and bad ones, as
goldens for the unit PlistLib.

    python3.12 src/plistlib_files_goldens.py

Writes units/fpc/PlistLib/plistlib_files_goldens.inc (made with 3.12.13): rows
of a kind (x for XML, b for binary, a to let plistlib find out), the file and
the answer. The answer is the value, and for a value that can be written the
MD5 of the binary file that dumps() makes of it, which shows what containers
are shared.
"""

import datetime
import hashlib
import plistlib
import random
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pascal_literals import pas  # noqa: E402

OUT = (Path(__file__).resolve().parents[1] / 'units' / 'fpc' / 'PlistLib' /
       'plistlib_files_goldens.inc')
RNG = random.Random(20261227)


def show(v, depth=0):
    if v is None:
        return 'null'
    if v is True or v is False:
        return str(v)
    if isinstance(v, int):
        return 'i%d' % v
    if isinstance(v, float):
        return 'f' + struct.pack('>d', v).hex() if v == v else 'nan'
    if isinstance(v, str):
        return 's' + v.encode('utf-8').hex()
    if isinstance(v, bytes):
        return 'd' + v.hex()
    if isinstance(v, plistlib.UID):
        return 'u%d' % v.data
    if isinstance(v, datetime.datetime):
        micro = '.%06d' % v.microsecond if v.microsecond else ''
        return 't%04d%02d%02d%02d%02d%02d%s' % (
            v.year, v.month, v.day, v.hour, v.minute, v.second, micro)
    if isinstance(v, list):
        return '[' + ','.join(show(x) for x in v) + ']'
    if any(not isinstance(k, str) for k in v):
        raise KeyError
    return '{' + ','.join(show(k) + ':' + show(x) for k, x in v.items()) + '}'


def answer(kind, data):
    fmt = {'x': plistlib.FMT_XML, 'b': plistlib.FMT_BINARY, 'a': None}[kind]
    try:
        value = plistlib.loads(data, fmt=fmt)
    except RecursionError:
        return None
    except Exception as e:
        return 'E:%s: %s' % (type(e).__name__, e)
    try:
        text = show(value)
    except (KeyError, RecursionError):
        # keys that are no strings, or a container that holds itself
        return None
    try:
        out = plistlib.dumps(value, fmt=plistlib.FMT_BINARY, sort_keys=False)
    except OverflowError:
        return text + ' too large'
    return text + ' ' + hashlib.md5(out).hexdigest()


# ---- XML ----

SCALARS = ['<string>text</string>', '<string/>', '<true/>', '<false/>',
           '<true>x</true>', '<integer>12</integer>',
           '<integer> -3\n</integer>', '<integer>0xFf</integer>',
           '<integer>\u0661\u0662</integer>', '<integer>1.5</integer>',
           '<integer/>', '<real>1.5</real>', '<real> 1_0e3 </real>',
           '<real>nan</real>', '<real>-Infinity</real>', '<real>x</real>',
           '<real>\u0663</real>', '<data>YWJj</data>',
           '<data>\n\tYW Jj\n\tZGU=\n</data>', '<data>YWJ</data>',
           '<data>Y</data>', '<data/>', '<data>YW==Jj</data>',
           '<date>2024-02-29T12:30:59Z</date>', '<date>2024-02-29Z</date>',
           '<date>2024-02Z</date>', '<date>2024Z</date>', '<date>x</date>',
           '<date>2023-02-29Z</date>', '<date>2024-13-01Z</date>',
           '<date>2024-01-01T24Z</date>', '<date>2024-01-01T01:60Z</date>',
           '<date>2024-01-01T01:02:60Zmore</date>', '<date/>',
           '<date>0000-01-01Z</date>', '<date>2024-01-01T01:02:03Zz</date>',
           '<string>a&amp;b&#233;&lt;<![CDATA[<x>]]>\u20ac</string>',
           '<string>a<b>c</b>d</string>', '<string>a<!-- c -->b</string>',
           '<other>1</other>', '<string>a\r\nb</string>', '<null/>',
           '<string>&nosuch;</string>', '<string>\x01</string>']


def rand_xml(depth):
    kind = RNG.random()
    if depth == 0 or kind < 0.35:
        return RNG.choice(SCALARS)
    sep = RNG.choice(['', '\n', '\n\t', 'junk'])
    if kind < 0.6:
        parts = [rand_xml(depth - 1) for _ in range(RNG.randrange(4))]
        return '<array>' + sep + sep.join(parts) + sep + '</array>'
    parts = []
    for _ in range(RNG.randrange(4)):
        parts.append(RNG.choice(['<key>a</key>', '<key>b</key>', '<key/>',
                                 '<key>k\u00e9%d</key>' % depth,
                                 '<key>100%</key>']))
        parts.append(rand_xml(depth - 1))
    if parts and RNG.random() < 0.15:
        del parts[RNG.randrange(len(parts))]
    return '<dict>' + sep + sep.join(parts) + sep + '</dict>'


def xml_cases():
    head = ('<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE plist PUBLIC '
            '"-//Apple//DTD PLIST 1.0//EN" '
            '"http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n')
    for text in SCALARS:
        yield 'x', ('<plist>%s</plist>' % text).encode()
        yield 'x', text.encode()
    sample = '<plist version="1.0"><string>caf\u00e9 \u20ac</string></plist>'
    for enc in ['utf-8', 'iso-8859-15', 'cp1252', 'utf-16', 'us-ascii']:
        text = '<?xml version="1.0" encoding="%s"?>' % enc + sample
        yield 'a', text.encode(enc, 'replace')
    for enc in ['utf-16-le', 'utf-16-be', 'utf-8-sig', 'utf-32']:
        bom = {'utf-16-le': b'\xff\xfe', 'utf-16-be': b'\xfe\xff'}
        yield 'a', bom.get(enc, b'') + sample.encode(enc)
        yield 'x', sample.encode(enc)
    yield 'a', b'<?xml version="1.0" encoding="none"?><plist/>'
    yield 'a', b' <plist/>'
    yield 'x', b' <plist/>'
    yield 'x', b''
    yield 'x', b'text'
    yield 'a', b''
    for text in ['<plist>', '<plist><dict></plist>', '<plist/><plist/>',
                 '<plist/>x', '<plist><string>1</string><true/></plist>',
                 '<plist a="1" a="2"/>', '<plist a=1/>', '<plist>&#0;</plist>',
                 '<key>a</key>', '<array><key>a</key></array>',
                 '<dict><key/><key>a</key><true/></dict>',
                 '<dict><key>a</key><key>b</key></dict>',
                 '<dict><key>a</key></dict>', '<dict><key/></dict>',
                 '<array><dict><key/></dict><true/></array>',
                 '<plist><dict><key/></dict><true/></plist>',
                 '<dict><key>b</key><dict><key/></dict><true/></dict>',
                 '<dict><true/></dict>', '<dict>\n\n<true/></dict>',
                 '<dict><key>\n%d</key>\n</dict>', '<plist ><!-- -- --></plist>',
                 '<dict><key>a</key><array><true/></array></dict>',
                 '<dict><key>a</key><true/><key>b</key><true/><key>a</key>'
                 '<false/></dict>', '<Dict/>', '<x:dict/>']:
        yield 'x', text.encode()
    for decl in ['<!ENTITY a "b">', '<!ENTITY % a "b">', '<!ELEMENT a ANY>',
                 '<!ENTITY a SYSTEM "b">', '<!ATTLIST a b CDATA "<!ENTITY">',
                 '<!-- <!ENTITY a "b"> -->']:
        yield 'x', ('<!DOCTYPE plist [%s]><plist><true/></plist>'
                    % decl).encode()
    for _ in range(350):
        yield 'a', (head + '<plist version="1.0">\n' + rand_xml(3) +
                    '\n</plist>\n').encode()


# ---- binary ----

def build(objects, top=0, ref_size=1, off_size=1, extra=b'', count=None):
    data = b'bplist00'
    offsets = []
    for obj in objects:
        offsets.append(len(data))
        data += obj
    data += extra
    table = len(data)
    data += b''.join(o.to_bytes(max(off_size, 1), 'big') for o in offsets)
    return data + struct.pack('>6xBBQQQ', off_size, ref_size,
                              len(objects) if count is None else count,
                              top, table)


def rand_object(n):
    ref = lambda: RNG.randrange(n)
    k = RNG.randrange(14)
    if k < 4:
        size = RNG.randrange(4)
        return bytes([0xA0 + size] + [ref() for _ in range(size)])
    if k < 7:
        size = RNG.randrange(3)
        return bytes([0xD0 + size] + [ref() for _ in range(2 * size)])
    return RNG.choice([
        b'\x00', b'\x08', b'\x09', b'\x0f', b'\x10\x07', b'\x51a', b'\x52bc',
        b'\x51b', b'\x61\x20\xac', b'\x62\xd8\x3d\xde\x00', b'\x61\xd8\x3d',
        b'\x80\x05', b'\x23' + struct.pack('>d', 1.5), b'\x22?\x80\0\0',
        b'\x33' + struct.pack('>d', RNG.uniform(-1e9, 1e9)), b'\x41x',
        b'\x51\xe9', b'\x5f\x10\x03abc', b'\x8f' + b'\0' * 15 + b'\x09'])


def binary_cases():
    one = [b'\x33' + struct.pack('>d', x) for x in
           (0.0, 0.5, -0.0000005, 0.0000015, 1e300, float('nan'),
            float('inf'), -63113904000.0, -63113904000.5, 252423993599.0,
            252423993600.0, 123456789.123456, 700000000.9999995)]
    one += [b'\x80\xff', b'\x87' + b'\xff' * 8, b'\x88\x01' + b'\0' * 8,
            b'\x8f' + b'\0' * 14 + b'\x01\x02', b'\x70', b'\xb1\0', b'\xc0',
            b'\x01', b'\xa0', b'\xd0', b'\xa1\x00', b'\xa1\x01', b'\xaf\x10',
            b'\xaf\x12\xff\xff\xff\xff', b'\xaf\x13' + b'\xff' * 8,
            b'\x5f\x00\x01a', b'\x5f\x13' + b'\xff' * 8, b'\x5f\x20\x01a',
            b'\x4f\x11\x00\x02ab', b'\x64\x00a', b'\x45a']
    for obj in one:
        yield 'b', build([obj])
    for ref_size in (0, 1, 2, 3, 4, 8, 9, 16):
        for off_size in (0, 1, 2, 3, 5, 9):
            refs = b''.join(i.to_bytes(max(ref_size, 1), 'big')
                            for i in (1, 2, 1))
            yield 'a', build([b'\xa3' + refs, b'\xa0', b'\x10\x05'],
                             ref_size=ref_size, off_size=off_size)
    good = build([b'\xa2\x01\x01', b'\x51a'])
    for i in range(len(good)):
        yield 'a', good[:i]
        yield 'b', good[:i] + bytes([good[i] ^ 0xff]) + good[i + 1:]
        yield 'b', good[:i] + bytes([(good[i] + 1) & 0xff]) + good[i + 1:]
    yield 'b', build([b'\x09'], top=1)
    yield 'b', build([b'\x09'], count=0)
    yield 'b', build([b'\x09'], count=2)
    yield 'b', build([b'\x09'], count=1 << 62)
    # one container in several places, one that is only equal, and UIDs
    yield 'b', build([b'\xa6\x01\x01\x02\x03\x03\x04', b'\xa1\x05',
                      b'\xa1\x05', b'\x80\x07', b'\x80\x07', b'\x51a'])
    yield 'b', build([b'\xa3\x01\x01\x02', b'\xd1\x03\x02', b'\xa2\x04\x04',
                      b'\x51k', b'\xd0'])
    level = [bytes([0xa2, i + 1, i + 1]) for i in range(12)] + [b'\x51z']
    yield 'b', build(level)
    for _ in range(500):
        n = RNG.randint(2, 9)
        # refs point forward, so that nothing holds itself
        objects = []
        for i in range(n):
            obj = rand_object(n)
            if obj[0] >= 0xA0:
                obj = obj[:1] + bytes(
                    RNG.randrange(i + 1, n + (RNG.random() < 0.03))
                    if i + 1 < n else n for _ in obj[1:])
                if i + 1 >= n and len(obj) > 1:
                    obj = b'\x51q'
            objects.append(obj)
        yield 'b', build(objects)


def main():
    rows = []
    for kind, data in list(xml_cases()) + list(binary_cases()):
        text = answer(kind, data)
        if text is not None and len(text) < 20000:
            rows.append((kind, data, text))
    lines = ['{ made by src/plistlib_files_goldens.py; do not edit }',
             'const', '  PLIST_FILES: array[0..%d, 0..2] of string = ('
             % (len(rows) - 1)]
    for i, (kind, data, text) in enumerate(rows):
        lines.append('    (%s, %s,\n     %s)%s' % (
            pas(kind), pas(data.hex()), pas(text),
            ',' if i < len(rows) - 1 else ');'))
    OUT.write_text('\n'.join(lines) + '\n', encoding='ascii')
    print(len(rows), 'files')


if __name__ == '__main__':
    main()
