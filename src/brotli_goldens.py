"""Reference data for units/fpc/Brotli from the Python package brotli 1.2.1.

    python3 src/brotli_goldens.py <folder of brotli-1.2.1> [seed]

writes units/fpc/Brotli/brotli_goldens.inc. The folder is the source package;
its samples (tests/testdata) are among the data. With a seed other than the
default the random part is another one, which is good for an extra test.

A row has fields with tabs between them. The first is the kind, the last is
what Python gives. Source data are given as seed:kind:length, and
make_data here and MakeData in the test make the same bytes from it.
"""

import base64
import random
import sys
import zlib
from pathlib import Path

import brotli

from pascal_literals import pas

SAMPLES = Path(sys.argv[1]) / "tests/testdata"
SEED = int(sys.argv[2]) if len(sys.argv) > 2 else 29
OUT = Path(__file__).parent.parent / "units/fpc/Brotli/brotli_goldens.inc"

assert brotli.__version__ == "1.2.1"

rnd = random.Random(SEED)
rows = []

WORDS = [b"alpha", b"beta", b"gamma", b"delta", b"one", b"two", b"three",
         b'{"key":', b"}", b"\r\n", b"Lorem", b"ipsum", b"dolor", b"0",
         b"12345", "\u00e9t\u00e9".encode(), b" the ", b" and ", b"The",
         b"information", b"</div>", b"government", b" of the ",
         "\u4e2d\u6587".encode(), "\u0440\u0430\u0437".encode()]


def make_data(text):
    seed, kind, size = text.split(":")
    state, size, out = int(seed), int(size), bytearray()

    def step():
        nonlocal state
        state = (state * 1103515245 + 12345) & 0x7FFFFFFF
        return state >> 8

    while len(out) < size:
        pick = "row".find(kind)
        if pick < 0:
            pick = step() % 4
        if pick == 1:
            for _ in range(20):
                out.append(step() & 255)
        elif pick == 0:
            n = step() % 300 + 1
            out += bytes([step() & 255]) * n
        elif pick == 2:
            out += WORDS[step() % len(WORDS)] + b" "
        elif out:
            at = step() % len(out)
            out += out[at:at + step() % 200]
    return bytes(out[:size])


def brief(data):
    return "%d:%08x" % (len(data), zlib.crc32(data))


def b64(data):
    return base64.b64encode(data).decode()


def attempt(function):
    try:
        text = function()
    except Exception as error:
        return "%s: %s" % (type(error).__name__, error)
    if len(text) > 200:
        text = "#" + brief(text.encode())
    return text


def add(*fields):
    row = "\t".join(str(f) for f in fields)
    assert "\n" not in row and row.count("\t") == len(fields) - 1
    rows.append(row)


def flag(value):
    return "1" if value else "0"


# ---- decompressing ----

def run_process(data, part, limit):
    """Every call of process, as a program with a limit calls it."""
    d = brotli.Decompressor()
    out, at, idle = [], 0, 0
    while idle < 2:
        chunk = b""
        if d.can_accept_more_data():
            chunk = data[at:at + part]
            at += len(chunk)
        if limit < 0:
            got = d.process(chunk)
        else:
            got = d.process(chunk, output_buffer_limit=limit)
        out.append(brief(got) + flag(d.is_finished())
                   + flag(d.can_accept_more_data()))
        idle = idle + 1 if not chunk and not got else 0
        if d.is_finished():
            break
    return " ".join(out)


def decompression(data):
    # "data" is for the rows after it
    add("data", b64(data))
    add("dec", attempt(lambda: brief(brotli.decompress(data))))
    n = max(len(data), 1)
    for _ in range(2):
        part = rnd.choice([1, 2, 7, n // 10 + 1, n // 3 + 1, n])
        if n // part > 1500:
            part = n // 1500 + 1
        limit = rnd.choice([-1, 0, 1, 30000, 32752, 32753, 100000])
        add("proc", part, limit,
            attempt(lambda: run_process(data, part, limit)))


def spec(most=60000):
    size = rnd.choice([0, 1, 5, 100, 1000, 5000, 40000, 70000, 300000])
    size = min(rnd.randint(size // 2, size), most)
    return "%d:%s:%d" % (rnd.randrange(1000000), rnd.choice("rowwwmmm"),
                         size)


def compressed():
    """A stream with random parameters and flushes, not too long."""
    while True:
        text = spec(300000)
        data = make_data(text)
        c = brotli.Compressor(mode=rnd.randrange(3),
                              quality=rnd.choice([0, 1, 2, 4, 5, 6, 9, 11]),
                              lgwin=rnd.randint(10, 24),
                              lgblock=rnd.choice([0, 0, 16, 18]))
        part = rnd.choice([300, 5000, 1000000])
        if len(data) > 100 * part:
            part = 1000000
        out = b""
        for i in range(0, len(data), part):
            out += c.process(data[i:i + part])
            if rnd.random() < 0.3:
                out += c.flush()
        out += c.finish()
        assert brotli.decompress(out) == data
        if len(out) < 6000:
            return out


class Bits:
    """Writes a stream by hand."""

    def __init__(self):
        self.value, self.count = 0, 0

    def put(self, value, count):
        self.value |= value << self.count
        self.count += count
        return self

    def align(self):
        self.count = (self.count + 7) // 8 * 8
        return self

    def bytes(self, data):
        self.align()
        for b in data:
            self.put(b, 8)
        return self

    def data(self):
        return self.value.to_bytes((self.count + 7) // 8, "little")


def hand_made():
    # window bits, empty last meta-block
    for n in range(256):
        yield bytes([n])
        yield bytes([n, 3])
    # metadata, and data that are not compressed
    for size in (0, 1, 5, 300):
        b = Bits().put(0, 1).put(0, 1).put(3, 2).put(0, 1)
        if size:
            b.put(1 if size < 257 else 2, 2)
            b.put(size - 1, 8 if size < 257 else 16)
        else:
            b.put(0, 2)
        b.bytes(b"m" * size)
        b.put(0, 1).put(0, 2).put(4, 16).put(1, 1).bytes(b"hello")
        yield b.put(3, 2).data()
    # errors of the header: a reserved bit, too many nibbles, a padding
    yield Bits().put(0, 1).put(0, 1).put(3, 2).put(1, 1).put(0, 9).data()
    yield Bits().put(0, 1).put(0, 1).put(1, 2).put(5, 20).put(0, 9).data()
    yield Bits().put(0, 1).put(0, 1).put(3, 2).put(0, 1).put(2, 2).put(
        5, 16).put(0, 9).data()
    yield Bits().put(0, 1).put(0, 1).put(0, 2).put(4, 16).put(1, 1).put(
        7, 3).bytes(b"hello").put(3, 2).data()
    yield Bits().put(0, 1).put(3, 2).put(3, 5).data()


def decompression_rows():
    for path in sorted(SAMPLES.glob("*.compressed*")):
        data = path.read_bytes()
        if len(data) < 6000:
            decompression(data)
    for data in hand_made():
        add("data", b64(data))
        add("dec", attempt(lambda: brief(brotli.decompress(data))))
    for _ in range(230):
        data = compressed()
        decompression(data)
        # what is broken, cut or too long
        if rnd.random() < 0.6:
            bad = bytearray(data)
            for _ in range(rnd.randint(1, 3)):
                bad[rnd.randrange(min(len(bad), rnd.choice([20, 6000])))] = (
                    rnd.randrange(256))
            decompression(bytes(bad))
        elif rnd.random() < 0.5:
            decompression(data[:rnd.randrange(len(data))])
        else:
            decompression(data + b"x")


def words_rows():
    """The dictionary of the format."""
    source = (Path(sys.argv[1]) / "c/common/dictionary_inc.h").read_text()
    body = source[source.index("{") + 1:source.rindex("}")]
    words = bytes(int(x) for x in body.replace("\n", "").split(",") if x)
    add("words", brief(words))


# ---- compressing ----

def run_compressor(data, mode, quality, lgwin, lgblock, part, every):
    c = brotli.Compressor(mode=mode, quality=quality, lgwin=lgwin,
                          lgblock=lgblock)
    out = []
    for n, i in enumerate(range(0, len(data), part)):
        out.append(brief(c.process(data[i:i + part])))
        if every and n % every == 0:
            out.append(brief(c.flush()))
    out.append(brief(c.finish()))
    return " ".join(out)


def compression_rows():
    for _ in range(300):
        source = spec(300000)
        data = make_data(source)
        args = [rnd.randrange(3), rnd.randrange(12), rnd.randint(10, 24),
                rnd.choice([0, 0, 16, 17, 20, 24])]
        if len(data) > 60000:
            args[1] = min(args[1], 9)
        if rnd.random() < 0.4:
            add("comp", source, *args, attempt(
                lambda: brief(brotli.compress(data, *args))))
        else:
            args += [rnd.choice([1000, 9000, 1000000]),
                     rnd.choice([0, 0, 1, 2, 3])]
            add("cobj", source, *args, attempt(
                lambda: run_compressor(data, *args)))


# ---- errors ----

def misuse(name):
    c, d = brotli.Compressor(), brotli.Decompressor()
    if name.startswith("args"):
        brotli.Compressor(*map(int, name.split(":")[1].split(",")))
    elif name == "processafter":
        c.finish()
        c.process(b"a")
    elif name == "emptyafter":
        c.finish()
        return brief(c.process(b""))
    elif name == "flushafter":
        c.finish()
        return brief(c.flush())
    elif name == "finishtwice":
        c.finish()
        return brief(c.finish())
    elif name == "unhealthy":
        c.finish()
        try:
            c.process(b"a")
        except brotli.error:
            c.flush()
    elif name == "garbage":
        d.process(HELLO + b"a")
    elif name == "finished":
        d.process(HELLO)
        d.process(b"a")
    elif name == "finishedempty":
        d.process(HELLO)
        return brief(d.process(b""))
    elif name in ("sick", "sickfinished", "sickaccept"):
        try:
            d.process(b"\x11")
        except brotli.error:
            if name == "sick":
                d.process(b"")
            elif name == "sickfinished":
                d.is_finished()
            else:
                d.can_accept_more_data()
    elif name in ("sink", "sinktwice"):
        d.process(ZEROS[:-1], output_buffer_limit=10240)
        try:
            d.process(ZEROS[-1:])
        except brotli.error:
            if name == "sink":
                raise
            d.process(b"")
    return "ok"


HELLO = brotli.compress(b"hello")
ZEROS = (SAMPLES / "zerosukkanooa.compressed").read_bytes()


def misuse_rows():
    for args in ("3,11,22,0", "0,12,22,0", "0,11,9,0", "0,11,25,0",
                 "0,11,22,15", "0,11,22,25", "0,11,22,1", "-1,11,22,0",
                 "0,256,22,0", "0,-1,22,0", "0,11,300,0", "0,11,22,-5",
                 "255,255,255,255", "2,0,10,16", "1,11,24,24"):
        name = "args:" + args
        add("misuse", name, attempt(lambda: misuse(name)))
    for name in ("processafter", "emptyafter", "flushafter", "finishtwice",
                 "unhealthy", "garbage", "finished", "finishedempty",
                 "sick", "sickfinished", "sickaccept", "sink", "sinktwice"):
        add("misuse", name, attempt(lambda: misuse(name)))


words_rows()
decompression_rows()
compression_rows()
misuse_rows()

with OUT.open("w", encoding="utf-8", newline="\n") as f:
    f.write("{ made by src/brotli_goldens.py; do not change by hand }\n\n"
            "const\n  HELLO =\n    %s;\n  ZEROS =\n    %s;\n"
            "  ROWS: array[0..%d] of string = (\n    %s);\n"
            % (pas(b64(HELLO)), pas(b64(ZEROS)), len(rows) - 1,
               ",\n    ".join(map(pas, rows))))
print(len(rows), "rows")
