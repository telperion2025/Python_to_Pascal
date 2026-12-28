"""Generate CPython 3.12 goldens for units/fpc/ZlibX.

Each case is a line of words. The first tells what is done, and
test_ZlibX.pas does the same with ZlibX; the results are compared. Data is
made from a kind, a seed and a size by the same generator in both, so that
the file stays small, and results are shown as their length and CRC-32, or
as hex when they are short. An exception is its class and its text.

The bytes are those of zlib 1.3, whose output is that of the later versions
up to 1.3.2, too. Writes units/fpc/ZlibX/zlib_goldens.inc.

Run: python3.12 -I src/zlib_goldens.py
"""
import os
import random
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from pascal_literals import pas  # noqa: E402

OUT = os.path.join(HERE, '..', 'units', 'fpc', 'ZlibX', 'zlib_goldens.inc')


def make(spec):
    """kind:seed:size, or =hex"""
    if spec.startswith('='):
        return bytes.fromhex(spec[1:])
    kind, seed, size = (int(x) for x in spec.split(':'))
    state = seed

    def rnd(n):
        nonlocal state
        state = (state * 1103515245 + 12345) & 0x7FFFFFFF
        return (state >> 8) % n

    out = bytearray()
    while len(out) < size:
        if kind == 0:       # nothing to gain
            out.append(rnd(256))
        elif kind == 1:     # few letters
            out.append(97 + rnd(4))
        elif kind == 2:     # long runs
            out.extend([rnd(256)] * (1 + rnd(700)))
        elif kind == 3:     # copies from near and far
            if len(out) < 4 or rnd(3) == 0:
                out.append(rnd(200))
            else:
                dist = 1 + rnd(min(len(out), 40 if rnd(2) else 40000))
                for _ in range(3 + rnd(1 << rnd(9))):
                    out.append(out[-dist])
        else:               # words
            out.extend((b'the ', b'cat ', b'sat ', b'on ', b'a mat', b'.\n',
                        b'and then ', b'0123')[rnd(8)])
    return bytes(out[:size])


def show(data):
    if len(data) <= 24:
        return data.hex() or '-'
    return '%d:%08x' % (len(data), zlib.crc32(data))


def outcome(fn, *args):
    try:
        return fn(*args)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def damage(data, spec):
    """x<place>.<bits> changes a byte, t<size> cuts, a<hex> appends"""
    data = bytearray(data)
    if spec != '-':
        for part in spec.split(','):
            if part[0] == 'x':
                place, bits = part[1:].split('.')
                data[int(place)] ^= int(bits)
            elif part[0] == 't':
                del data[int(part[1:]):]
            else:
                data += bytes.fromhex(part[1:])
    return bytes(data)


def bits(value):
    return '1' if value else '0'


def compressor_steps(c, data, steps):
    out, pos = [], 0
    for step in steps.split(','):
        n = int(step[1:] or 0)
        if step[0] == 'c':
            r = outcome(lambda: show(c.compress(data[pos:pos + n])))
            pos += n
        elif step[0] == 'f':
            r = outcome(lambda: show(c.flush(n)))
        else:               # y: go on with a copy
            try:
                c = c.copy()
                r = 'copy'
            except Exception as e:
                r = '%s: %s' % (type(e).__name__, e)
        out.append(r)
    return ' | '.join(out)


def decompressor_steps(d, data, steps):
    out, pos = [], 0
    for step in steps.split(','):
        n, _, limit = step[1:].partition('.')
        n, limit = int(n or 0), int(limit or 0)
        if step[0] == 'd':
            r = outcome(lambda: show(d.decompress(data[pos:pos + n], limit)))
            pos += n
        elif step[0] == 't':    # the tail again
            r = outcome(lambda: show(d.decompress(d.unconsumed_tail, limit)))
        elif step[0] == 'f':
            r = outcome(lambda: show(d.flush(n)))
        else:
            try:
                d = d.copy()
                r = 'copy'
            except Exception as e:
                r = '%s: %s' % (type(e).__name__, e)
        out.append('%s %s %s %s' % (r, bits(d.eof), show(d.unused_data),
                                    show(d.unconsumed_tail)))
    return ' | '.join(out)


def keeping_steps(d, data, steps):
    out, pos = [], 0
    for step in steps.split(','):
        n, _, limit = step[1:].partition('.')
        n, limit = int(n or 0), int(limit or -1)
        r = outcome(lambda: show(d.decompress(data[pos:pos + n], limit)))
        pos += n
        out.append('%s %s %s %s' % (r, bits(d.eof), bits(d.needs_input),
                                    show(d.unused_data)))
    return ' | '.join(out)


def dictionary(spec):
    return () if spec == '-' else (make(spec),)


def run(line):
    word, *a = line.split(' ')
    if word == 'sum':       # data start
        data, start = make(a[0]), int(a[1])
        return '%08x %08x' % (zlib.adler32(data, start),
                              zlib.crc32(data, start))
    if word == 'pack':      # data level wbits
        return outcome(lambda: show(zlib.compress(
            make(a[0]), int(a[1]), wbits=int(a[2]))))
    if word == 'unpack':    # data level wbits damage wbits bufsize
        z = damage(zlib.compress(make(a[0]), int(a[1]), wbits=int(a[2])),
                   a[3])
        return outcome(lambda: show(zlib.decompress(
            z, int(a[4]), int(a[5]))))
    if word == 'raw':       # hex wbits
        return outcome(lambda: show(zlib.decompress(
            bytes.fromhex(a[0]), int(a[1]))))
    if word == 'cobj':      # data level method wbits memlevel strat dict steps
        def go():
            c = zlib.compressobj(*(int(x) for x in a[1:6]),
                                 *dictionary(a[6]))
            return compressor_steps(c, make(a[0]), a[7])
        return outcome(go)
    if word in ('dobj', 'keep'):
        # data level wbits dict damage wbits dict steps
        c = zlib.compressobj(int(a[1]), 8, int(a[2]), 8, 0,
                             *dictionary(a[3]))
        z = c.compress(make(a[0])) + c.flush()
        z = damage(z, a[4])

        def go():
            if word == 'dobj':
                d = zlib.decompressobj(int(a[5]), *dictionary(a[6]))
                return decompressor_steps(d, z, a[7])
            return keeping_steps(zlib._ZlibDecompressor(
                int(a[5]), *dictionary(a[6])), z, a[7])
        return outcome(go)
    raise ValueError(word)


def cases():
    rng = random.Random(20261228)

    def spec(top=17):
        return '%d:%d:%d' % (rng.randrange(5), rng.randrange(1, 10**6),
                             rng.randrange(1 << rng.randrange(top + 1)))

    def hurt(size):
        k = rng.random()
        if k < 0.2:
            return '-'
        if k < 0.35:
            return 't%d' % rng.randrange(size)
        if k < 0.45:
            return 'a' + bytes(rng.randrange(256) for _ in range(
                rng.randint(1, 30))).hex()
        return ','.join('x%d.%d' % (
            rng.randrange(min(size, rng.choice([4, 40, size]))),
            1 << rng.randrange(8)) for _ in range(rng.randint(1, 3)))

    def packed(data, level, wbits, zdict='-'):
        c = zlib.compressobj(level, 8, wbits, 8, 0, *dictionary(zdict))
        return len(c.compress(make(data)) + c.flush())

    for data in ('=', '=61', '=ff', '=0000000000', '1:5:5551', '0:5:5552',
                 '0:6:5553', '0:7:100000', '2:1:100000'):
        for start in (0, 1, 2**32 - 1, 123456789):
            yield 'sum %s %d' % (data, start)
    # every level and head, with sizes at the edges
    for size in (0, 1, 2, 3, 4, 257, 258, 259, 16383, 32768, 65535, 65536,
                 140000):
        for level in range(-1, 10):
            yield 'pack %d:%d:%d %d %d' % (
                1 + size % 4, 77 + size, size, level,
                rng.choice([15, -15, 31, 9, -9, 25, 12]))
    for level, wbits in ((10, 15), (-2, 15), (6, 8), (6, 7), (6, -8), (6, 16),
                         (6, 32), (6, -16), (6, 0)):
        yield 'pack =616263 %d %d' % (level, wbits)
    # more than the first buffer, stored
    yield 'pack 0:3:300000 0 15'
    yield 'pack 0:3:300000 6 15'
    for _ in range(300):
        yield 'pack %s %d %d' % (spec(), rng.randint(-1, 9), rng.choice(
            [15, 15, -15, 31, rng.randint(9, 15), -rng.randint(9, 15)]))
    for _ in range(1200):
        data = spec(rng.choice([6, 12, 16]))
        level = rng.randint(-1, 9)
        wbits = rng.choice([15, -15, 31, rng.randint(9, 15)])
        size = packed(data, level, wbits)
        back = wbits
        if rng.random() < 0.15:
            back = rng.choice([0, 47, 15, 8, 9, -15, 31, 32, 48, -8, -7, 7])
        yield 'unpack %s %d %d %s %d %d' % (
            data, level, wbits, hurt(size), back,
            rng.choice([16384, 16384, 0, 1, 100, 70000]))
    yield 'unpack =61 6 15 - 15 -1'
    # a distance before the begin of the data, which paszlib takes
    for text, wbits in (('4b042200', -15), ('789c4b04220000000001', 15),
                        ('02', -15), ('0300', -15), ('07', -15), ('00', -15),
                        ('010000ffff', -15), ('010000fffe', -15),
                        ('010100feff61', -15), ('', -15), ('', 15), ('', 0),
                        ('78', 15), ('7801', 15), ('7800', 15), ('8819', 15),
                        ('7901', 15), ('1f8b0800', 31), ('1f8b08e0', 31),
                        ('1f8b0700', 31), ('78bb00000000', 15),
                        ('63180500', -15), ('fb7f00', -15)):
        yield 'raw %s %d' % (text or '', wbits)
    # blocks with trees of their own, from random bits
    for _ in range(900):
        size = rng.choice([20, 60, 120])
        blob = bytearray(rng.randrange(256) for _ in range(size))
        blob[0] = blob[0] & 0xF8 | rng.choice([5, 5, 5, 3, 4])
        if rng.random() < 0.5:
            # few lengths, so that they more often make a code
            for i in range(2, 9):
                blob[i] &= rng.choice([0x92, 0x24, 0x49, 0xFF])
        yield 'raw %s -15' % bytes(blob).hex()
    # objects
    for _ in range(450):
        data = spec(rng.choice([8, 16, 17]))
        size = int(data.split(':')[2])
        steps, left = [], size
        while left > 0 and len(steps) < 12:
            n = min(left, rng.randrange(1, 1 + max(1, size)))
            if rng.random() < 0.2:
                n = left
            steps.append('c%d' % n)
            left -= n
            if rng.random() < 0.4:
                steps.append('f%d' % rng.choice([0, 1, 2, 2, 3, 3, 5]))
            if rng.random() < 0.1:
                steps.append('y')
        steps.append('f4')
        if rng.random() < 0.05:
            steps += [rng.choice(['c1', 'f4', 'f2', 'f0', 'y'])]
        wbits = rng.choice([15, -15, rng.randint(9, 15), 31])
        zdict = '-'
        if rng.random() < 0.3:
            zdict = rng.choice([data, spec(16)])
            if zdict.endswith(':0'):
                zdict = '=616263'
        yield 'cobj %s %d 8 %d %d %d %s %s' % (
            data, rng.randint(-1, 9), wbits,
            rng.choice([8, 8, rng.randint(1, 9)]),
            rng.choice([0, 0, 0, 1, 2, 3, 4]), zdict, ','.join(steps))
    for args in ('6 7 15 8 0', '6 8 15 0 0', '6 8 15 10 0', '6 8 15 8 5',
                 '6 8 8 8 0', '6 8 -8 8 0', '11 8 15 8 0', '6 8 15 8 -1'):
        yield 'cobj =616263 %s - c3,f4' % args
    yield 'cobj =616263 6 8 15 8 0 - c3,f6'
    yield 'cobj =616263 6 8 15 8 0 - c3,f-1'
    for word in ('dobj', 'keep'):
        for _ in range(500):
            data = spec(rng.choice([8, 15, 17]))
            level = rng.randint(-1, 9)
            wbits = rng.choice([15, -15, rng.randint(9, 15), 31])
            zdict = back = '-'
            if wbits <= 15 and rng.random() < 0.25:
                zdict = back = rng.choice([data, spec(16)])
                if zdict.endswith(':0'):
                    zdict = back = '=616263'
                # what CPython has no message for
                if word == 'dobj' and rng.random() < 0.2:
                    back = rng.choice(['-', '=616264'])
                if word == 'keep' and wbits > 0:
                    zdict = back = '-'
            size = packed(data, level, wbits, zdict)
            harm = hurt(size) if rng.random() < 0.5 else '-'
            if word == 'keep' and harm != '-' and wbits > 0:
                # a head that asks for a dictionary
                z = damage(zlib.compress(make(data), level, wbits=wbits),
                           harm)
                if len(z) > 1 and z[1] & 32:
                    harm = '-'
            steps, left = [], size + 40
            while left > 0 and len(steps) < 10:
                n = rng.choice([left, rng.randrange(1, left + 1)])
                limit = rng.choice(['', '', '.%d' % rng.choice(
                    [1, 10, 1000, 32768, 40000])])
                if word == 'keep' and rng.random() < 0.05:
                    limit = '.0'
                steps.append('d%d%s' % (n, limit))
                left -= n
                if word == 'dobj':
                    while limit and rng.random() < 0.6:
                        steps.append('t.%d' % rng.choice([0, 1, 500, 33000]))
                    if rng.random() < 0.06:
                        steps.append('y')
                else:
                    while limit and rng.random() < 0.6:
                        steps.append('d0.%d' % rng.choice([1, 500, 33000]))
            if word == 'dobj':
                steps.append('f%d' % rng.choice([1, 100, 16384]))
                if rng.random() < 0.1:
                    steps.append(rng.choice(['f16384', 'd1', 'y', 'f0']))
            yield '%s %s %d %d %s %s %d %s %s' % (
                word, data, level, wbits, zdict, harm, wbits, back,
                ','.join(steps))
    yield 'dobj =616263 6 15 - - 7 - d50'
    yield 'keep =616263 6 15 - - 7 - d50'
    yield 'dobj =616263 6 15 - - 15 - d50.-1'


def main():
    assert zlib.ZLIB_RUNTIME_VERSION.startswith('1.3')
    lines = list(cases())
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/zlib_goldens.py from CPython %s; do not '
                'edit. }\n' % sys.version.split()[0])
        f.write('const\n  ZLIB_CASES: array[0..%d] of TGoldenCase = (\n'
                % (len(lines) - 1))
        f.write(',\n'.join('    (Line: %s;\n    Result: %s)' % (
            pas(line), pas(run(line))) for line in lines))
        f.write(');\n')


main()
