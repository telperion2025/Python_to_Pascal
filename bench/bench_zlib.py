"""zlib benchmark: compress and decompress 10 MB of log lines at three levels,
and the check sums of it, via CPython's zlib (the C library)."""
import time
import zlib

SIZE = 10000000
REPS = 5
WORDS = (b'error', b'warning', b'info', b'user', b'login', b'timeout',
         b'request', b'done')


def make_data():
    state = 42

    def rnd(n):
        nonlocal state
        state = (state * 1103515245 + 12345) & 0x7FFFFFFF
        return (state >> 8) % n

    out, size = [], 0
    while size < SIZE:
        part = WORDS[rnd(8)]
        part += b' id=%d\n' % rnd(100000) if rnd(4) == 0 else b' '
        out.append(part)
        size += len(part)
    return b''.join(out)[:SIZE]


def timed(name, fn, *args):
    t0 = time.perf_counter()
    for _ in range(REPS):
        r = fn(*args)
    ms = (time.perf_counter() - t0) / REPS * 1000
    check = r if isinstance(r, int) else zlib.crc32(r)
    print(f'zlib_python: {name} avg_ms={ms:.1f} checksum={check}')
    return r


data = make_data()
for level in (1, 6, 9):
    z = timed(f'compress level {level}', zlib.compress, data, level)
    timed(f'decompress level {level}', zlib.decompress, z)
timed('crc32', zlib.crc32, data)
timed('adler32', zlib.adler32, data)
