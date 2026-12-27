"""Generate CPython 3.12 goldens for struct.

Random formats, values and buffers, right ones and wrong ones. Each case is
a line: what to do, the format, the values, a buffer and an offset, and the
result: the bytes, the values, or the class and the text of the exception.
A value is a letter and its text: i a decimal int, f the bits of a float,
b the bytes, T and F a bool, n None.
Writes units/fpc/Struct/struct_goldens.inc.

Run: python3.12 -I src/struct_goldens.py
"""
import os
import random
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from pascal_literals import pas  # noqa: E402

OUT = os.path.join(HERE, '..', 'units', 'fpc', 'Struct',
                   'struct_goldens.inc')
SIZES = {'b': 1, 'h': 2, 'i': 4, 'l': 4, 'q': 8, 'n': 8}
CODES = 'xcbB?hHiIlLqQnNefdspP'
FLOATS = [0.0, -0.0, 1.0, -1.5, 0.1, 1e300, -1e300, 5e-324, 1e-40, -1e-46,
          65504.0, 65519.99, 65520.0, -65520.0, 6e-8, 2.9e-8, 3e-8, 1e-5,
          3.4028234663852886e38, 3.4028235677973362e38,
          3.4028235677973366e38, -3.4028235677973366e38, float('inf'),
          float('-inf'), float('nan'), 2.5, 1 / 3]


def text(value):
    if value is None:
        return 'n'
    if value is True or value is False:
        return 'TF'[not value]
    if isinstance(value, int):
        return 'i%d' % value
    if isinstance(value, float):
        return 'f' + struct.pack('>d', value).hex()
    return 'b' + value.hex()


def any_value(rnd):
    return rnd.choice([None, True, False, 0, -1, 1 << 63, -(1 << 63), 300,
                       2.5, 0.0, b'', b'a', b'xyz', float('nan')])


def value(rnd, code):
    if rnd.random() < 0.03:
        return any_value(rnd)
    if code in 'sp':
        return rnd.randbytes(rnd.choice([0, 1, 2, 5, 12]))
    if code == 'c':
        return rnd.randbytes(1)
    if code in 'efd':
        if rnd.random() < 0.1:
            return rnd.choice([True, 7, -70000, (1 << 64) - 1, 65519,
                               (1 << 53) + 1, (1 << 63) + 1025])
        if rnd.random() < 0.4:
            return rnd.uniform(-1000, 1000)
        return rnd.choice(FLOATS)
    if code == '?':
        return any_value(rnd)
    bits = 8 * SIZES.get(code.lower(), 8)
    if rnd.random() < 0.05:
        return rnd.choice([True, -1, (1 << bits) - 1, 1 << 63, 1 << bits - 1,
                           -(1 << bits - 1)])
    if code == 'P':
        return rnd.randrange(-1 << 63, 1 << 64)
    if code.isupper():
        return rnd.choice([0, (1 << bits) - 1, rnd.randrange(1 << bits)])
    half = 1 << bits - 1
    return rnd.choice([-half, half - 1, rnd.randrange(-half, half)])


def layout(rnd):
    """a format and the codes of its values"""
    prefix = rnd.choice(['', '@', '=', '<', '>', '!'])
    codes = CODES if prefix in ('', '@') else CODES.translate(
        {ord(c): None for c in 'nNP'})
    parts, values = [], []
    for _ in range(rnd.choice([0, 1, 1, 2, 3, 5])):
        code = rnd.choice(codes)
        count = rnd.choice(['', '', '', '0', '1', '2', '3', '07'])
        if code == 'p' and count == '0':
            # Python writes a byte behind this field, which has none
            count = '1'
        parts.append(count + code)
        if code in 'sp':
            values.append(code)
        elif code != 'x':
            values.extend(code * int(count or 1))
    return prefix + rnd.choice(['', ' ', '\t']).join(parts), values


def run(what, fmt, values, buffer, offset):
    try:
        s = struct.Struct(fmt)
        if what == 'size':
            return '%d' % s.size
        if what == 'pack':
            return s.pack(*values).hex()
        if what == 'pack_into':
            data = bytearray(buffer)
            s.pack_into(data, offset, *values)
            return data.hex()
        if what == 'unpack':
            return repr(s.unpack(buffer))
        if what == 'unpack_from':
            return repr(s.unpack_from(buffer, offset))
        records = s.iter_unpack(buffer)
        return ' '.join([str(records.__length_hint__()),
                         *map(repr, records)])
    except (struct.error, OverflowError) as e:
        return f'{type(e).__name__}: {e}'


def cases():
    rnd = random.Random(20261227)
    for fmt in ['', '@', '<', ' <i', '<<i', 'i@', 'z', '3', '<3', '3 i', '<n',
                '=N', '>P', '\0', 'i\0', '<i\0i', '9223372036854775807x',
                '9223372036854775808x', '9223372036854775807h',
                '9223372036854775807xx', '99999999999999999999s',
                'x9223372036854775807x', '9223372036854775807xi',
                '4611686018427387903h', '4611686018427387904h', 'b0i', 'b0q',
                '<b0i', 'xxh', '12ch', '-1i', '1.0f', '\x0bi\x0c', '\n\r',
                'bhilqnP', 'BHILQN', 'cxdxfxe', '5p3s0s0p', 'e', '?', 'O']:
        yield 'size', fmt, [], b'', 0
    for f in FLOATS:
        for code in 'efd':
            for prefix in '@<>':
                yield 'pack', prefix + code, [f], b'', 0
    for code in 'ef':
        for _ in range(60):
            exponent = rnd.randrange(-150, 130)
            yield 'pack', '<' + code, [rnd.uniform(1, 2) * 2 **
                                       (exponent if code == 'f' else
                                        exponent // 7)], b'', 0
    for code in 'bBhHiIlLqQnNP':
        bits = 8 * (8 if code in 'lL' else SIZES.get(code.lower(), 8))
        for n in [0, -1, (1 << bits - 1) - 1, 1 << bits - 1,
                  -(1 << bits - 1), -(1 << bits - 1) - 1, (1 << bits) - 1,
                  1 << bits, None, 1.0, b'1', True]:
            if not isinstance(n, int) or -(1 << 63) <= n < 1 << 64:
                yield 'pack', code, [n], b'', 0
                if code not in 'nNP':
                    yield 'pack', '>' + code, [n], b'', 0
    for code in 'cspefd?':
        for v in [None, 1, 1.0, b'', b'1', b'12', True]:
            yield 'pack', '<' + code, [v], b'', 0
    for n in (0, 254, 255, 256, 300):
        yield 'pack', '<258p', [rnd.randbytes(n)], b'', 0
    yield 'unpack', '<3p', [], b'\xffab', 0
    for _ in range(900):
        fmt, codes = layout(rnd)
        size = struct.calcsize(fmt)
        values = [value(rnd, c) for c in codes]
        yield 'size', fmt, [], b'', 0
        if rnd.random() < 0.05:
            values = values[1:] if rnd.random() < 0.5 else values + [1]
        yield 'pack', fmt, values, b'', 0
        length = size + rnd.choice([0, 0, 0, 0, 1, 7]) - (
            rnd.random() < 0.05 and size > 0)
        yield 'unpack', fmt, [], rnd.randbytes(length), 0
        length = size + rnd.randrange(6)
        offset = rnd.choice([0, 1, 3, 6, -size, -size - 1, -length, -1,
                             -length - 1, length, length + 1])
        yield 'pack_into', fmt, values, rnd.randbytes(length), offset
        yield 'unpack_from', fmt, [], rnd.randbytes(length), offset
        length = size * rnd.randrange(4) + (rnd.random() < 0.1)
        yield 'iter_unpack', fmt, [], rnd.randbytes(length), 0


def main():
    lines = []
    for what, fmt, values, buffer, offset in cases():
        lines.append('|'.join([
            what, fmt.encode().hex(), ' '.join(map(text, values)),
            buffer.hex(), str(offset),
            run(what, fmt, values, buffer, offset)]))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/struct_goldens.py. }\n\nconst\n'
                f'  CASES: array[0..{len(lines) - 1}] of string = (\n')
        f.write(',\n'.join('    ' + pas(line) for line in lines))
        f.write(');\n')
    print(len(lines), 'cases')


main()
