"""Reference data for units/fpc/Zstandard from python-zstandard 0.26.0.

    python3 src/zstandard_goldens.py [seed]

writes units/fpc/Zstandard/zstandard_goldens.inc. With a seed other than the
default the random part is another one, which is good for an extra test.

A row has fields with tabs between them. The first is the kind, the last is
what Python gives. Source data are given as seed:kind:length, and
make_data here and MakeData in the test make the same bytes from it.

The package has two backends. All is done with the C extension, its default,
but for three things in which that has slips and the cffi one does not:
tell() of a compression reader after readinto, allow_extra_data=False for a
frame that does not tell its size, and read_to_iter of bytes that zstd does
not take at once, which crashes.
"""

import base64
import io
import random
import sys
import zlib
from pathlib import Path

import zstandard as zstd
from zstandard import backend_cffi

from pascal_literals import pas

SEED = int(sys.argv[1]) if len(sys.argv) > 1 else 23
OUT = Path(__file__).parent.parent / (
    "units/fpc/Zstandard/zstandard_goldens.inc")

assert zstd.__version__ == "0.26.0" and zstd.ZSTD_VERSION == (1, 6, 0)

rnd = random.Random(SEED)
rows = []

WORDS = [b"alpha", b"beta", b"gamma", b"delta", b"one", b"two", b"three",
         b"{\"key\":", b"}", b"\r\n", b"Lorem", b"ipsum", b"dolor", b"0",
         b"12345", b"\xc3\xa9t\xc3\xa9"]


def make_data(spec):
    if not spec:
        return b""
    seed, kind, size = spec.split(":")
    state, size = int(seed), int(size)

    def step():
        nonlocal state
        state = (state * 1103515245 + 12345) & 0x7FFFFFFF
        return state >> 8

    out = bytearray()
    while len(out) < size:
        pick = {"r": 0, "o": 1, "w": 2}.get(kind)
        if pick is None:
            pick = step() % 4
        if pick == 0:
            out += bytes(step() & 255 for _ in range(20))
        elif pick == 1:
            n = step() % 300
            out += bytes([step() & 255]) * (n + 1)
        elif pick == 2:
            out += WORDS[step() % 16] + b" "
        elif out:
            at = step() % len(out)
            n = step() % 200
            out += out[at:at + n]
    return bytes(out[:size])


def spec(most=None):
    size = rnd.choice([0, 1, 7, 60, 900, 5000, 40000, 140000, 300000])
    if most:
        size = min(size, most)
    size = rnd.randint(size // 2, size)
    kind = rnd.choice("rowmmww")
    if kind == "r":
        size = min(size, 2000)
    return "%d:%s:%d" % (rnd.randrange(1 << 20), kind, size)


# the dictionaries: none, raw content, and one with tables
RAW_DICT = "77:w:600"
SAMPLES = [make_data("%d:w:%d" % (i, 100 + i % 50)) for i in range(500)]
DICTS = [b"", make_data(RAW_DICT),
         zstd.train_dictionary(2048, SAMPLES, dict_id=123456).as_bytes()]


def new_dict(index, module=zstd):
    if not index:
        return None
    return module.ZstdCompressionDict(DICTS[index])


def brief(data):
    return "%d:%08x" % (len(data), zlib.crc32(data))


def short(text):
    """Long texts as their checksum"""
    return text if len(text) <= 200 else "#%d:%08x" % (
        len(text), zlib.crc32(text.encode("utf-8")))


def attempt(function):
    try:
        return short(function())
    except Exception as error:
        return "%s: %s" % (type(error).__name__, error)


def add(*fields):
    rows.append("\t".join(str(f) for f in fields))


def b64(data):
    return base64.b64encode(data).decode("ascii")


def flag(value):
    return "1" if value else "0"


class Sink:
    """A destination that tells how it was called"""

    def __init__(self):
        self.calls = []

    def write(self, data):
        self.calls.append(brief(bytes(data)))
        return len(data)

    def flush(self):
        self.calls.append("flush")

    def close(self):
        self.calls.append("close")


# ---- decompressing ----

def decompressor(dict_index, window, fmt, module=zstd):
    return module.ZstdDecompressor(dict_data=new_dict(dict_index, module),
                                   max_window_size=window, format=fmt)


def run_decompress(d, frame, most, extra):
    return brief(d.decompress(frame, max_output_size=most,
                              allow_extra_data=extra))


def run_obj(d, frame, write_size, across, part):
    o = d.decompressobj(write_size=write_size, read_across_frames=across)
    out = []
    for i in range(0, len(frame), part):
        try:
            out.append(brief(o.decompress(frame[i:i + part])))
        except zstd.ZstdError as error:
            out.append(str(error))
            break
    out.append(flag(o.eof))
    out.append(brief(o.unused_data))
    return " ".join(out)


def run_ops(reader, ops):
    out = []
    for op in ops.split(","):
        arg = int(op[1:] or 0)
        try:
            if op[0] == "r":
                out.append(brief(reader.read(arg)))
            elif op[0] == "o":
                out.append(brief(reader.read1(arg)))
            elif op[0] in "ij":
                buf = bytearray(arg)
                n = (reader.readinto if op[0] == "i"
                     else reader.readinto1)(buf)
                out.append(brief(bytes(buf[:n])))
            elif op[0] == "s":
                out.append(str(reader.seek(arg)))
            elif op[0] == "c":
                out.append(str(reader.seek(arg, 1)))
            elif op[0] == "e":
                out.append(str(reader.seek(arg, 2)))
            elif op[0] == "x":
                reader.close()
                out.append(flag(reader.closed))
            else:
                out.append(str(reader.tell()))
        except Exception as error:
            out.append("%s: %s" % (type(error).__name__, error))
    return " ".join(out)


def run_reader(d, frame, as_file, read_size, across, ops):
    source = io.BytesIO(frame) if as_file else frame
    r = d.stream_reader(source, read_size=read_size,
                        read_across_frames=across)
    return run_ops(r, ops)


def run_writer(d, frame, write_size, returns_read, part):
    sink = Sink()
    w = d.stream_writer(sink, write_size=write_size,
                        write_return_read=returns_read)
    out = []
    for i in range(0, len(frame), part):
        out.append(str(w.write(frame[i:i + part])))
    w.flush()
    w.close()
    return " ".join(out + sink.calls)


def run_iter(d, frame, as_file, read_size, write_size, skip):
    source = io.BytesIO(frame) if as_file else frame
    return " ".join(brief(c) for c in d.read_to_iter(
        source, read_size=read_size, write_size=write_size,
        skip_bytes=skip))


def run_copy(d, frame, read_size, write_size):
    sink = Sink()
    counts = d.copy_stream(io.BytesIO(frame), sink, read_size=read_size,
                           write_size=write_size)
    return " ".join(["%d %d" % counts] + sink.calls)


def random_ops(reader_can_seek):
    kinds = "rrooijt" + ("sc" if reader_can_seek else "")
    out = []
    for _ in range(rnd.randint(2, 12)):
        k = rnd.choice(kinds)
        if k == "t":
            out.append("t")
        elif k in "sc":
            out.append(k + str(rnd.choice([0, 1, 100, 5000, 200000])))
        else:
            out.append(k + str(rnd.choice(
                [1, 10, 1000, 20000, 131072, 300000]
                + ([0, -1] if k in "ro" else []))))
    return ",".join(out)


def make_frame():
    """A frame or several, and what is needed to read them"""
    frame, fmt, index = b"", rnd.choice([0, 0, 0, 1]), rnd.choice(
        [0, 0, 0, 1, 2])
    for _ in range(rnd.choice([1, 1, 1, 1, 2, 3])):
        data = make_data(spec())
        params = zstd.ZstdCompressionParameters.from_level(
            rnd.choice([-3, 1, 2, 3, 4, 6, 9, 13, 18, 19, 22]), format=fmt,
            write_checksum=rnd.randrange(2),
            write_content_size=rnd.choice([0, 1, 1]), write_dict_id=1,
            window_log=rnd.randint(10, 21))
        c = zstd.ZstdCompressor(compression_params=params,
                                dict_data=new_dict(index))
        if rnd.random() < 0.5:
            frame += c.compress(data)
        else:
            o = c.compressobj()
            part = rnd.choice([500, 30000, 200000])
            for i in range(0, len(data), part):
                frame += o.compress(data[i:i + part])
                if rnd.random() < 0.3:
                    frame += o.flush(zstd.COMPRESSOBJ_FLUSH_BLOCK)
            frame += o.flush()
        if rnd.random() < 0.1 and not fmt:
            n = rnd.randrange(20)
            frame += (0x184D2A50 + rnd.randrange(16)).to_bytes(4, "little")
            frame += n.to_bytes(4, "little") + bytes(n)
    return frame, fmt, index


def spoil(frame):
    """Damages where the C library is as strict as the port: the header,
    the end, and missing or more bytes"""
    how = rnd.randrange(5)
    if how == 0:
        return frame[:rnd.randrange(len(frame) + 1)]
    if how == 1:
        return frame + rnd.randbytes(rnd.randint(1, 9))
    out = bytearray(frame)
    if out:
        at = rnd.randrange(min(len(out), 8)) if how < 4 else -1
        out[at] ^= 1 << rnd.randrange(8)
    return bytes(out)


def one_decompression(frame, fmt, index, window=0):
    head = [fmt, index, window, b64(frame)]
    d = decompressor(index, window, fmt)
    kind = rnd.choice(["dec", "dec", "obj", "read", "read", "write", "iter",
                       "copy"])
    few = len(frame) > 20000
    part = rnd.choice([1 << 30, 131075, 3000] + ([] if few else [37, 300]))
    size = rnd.choice([131072, 1000000, 5000] + ([] if few else [200]))
    if kind == "dec":
        args = [rnd.choice([0, 0, 1000, 400000]), rnd.choice([True, False])]
        if not args[1]:
            d = decompressor(index, window, fmt, backend_cffi)
        result = attempt(lambda: run_decompress(d, frame, *args))
    elif kind == "obj":
        args = [size, rnd.choice([True, False]), part]
        result = attempt(lambda: run_obj(d, frame, *args))
    elif kind == "read":
        args = [rnd.choice([True, False]), part, rnd.choice([True, False]),
                random_ops(True)]
        result = attempt(lambda: run_reader(d, frame, *args))
    elif kind == "write":
        args = [size, rnd.choice([True, False]), part]
        result = attempt(lambda: run_writer(d, frame, *args))
    elif kind == "iter":
        args = [rnd.choice([True, False]), part, size, 0]
        result = attempt(lambda: run_iter(d, frame, *args))
    else:
        args = [part, size]
        result = attempt(lambda: run_copy(d, frame, *args))
    add("d" + kind, *head, *[flag(a) if isinstance(a, bool) else a
                             for a in args], result)


def frame_rows(frame, fmt=0):
    def params():
        p = zstd.get_frame_parameters(frame, format=fmt)
        return "%d %d %d %s" % (p.content_size, p.window_size, p.dict_id,
                                flag(p.has_checksum))
    add("fparams", fmt, b64(frame), attempt(params))
    add("fsize", b64(frame),
        attempt(lambda: str(zstd.frame_content_size(frame))))
    add("fhead", b64(frame),
        attempt(lambda: str(zstd.frame_header_size(frame))))


def decompression_rows():
    add("dict", b64(DICTS[2]))
    add("dictid", 1, zstd.ZstdCompressionDict(DICTS[1]).dict_id())
    add("dictid", 2, zstd.ZstdCompressionDict(DICTS[2]).dict_id())
    size = 0
    while size < 420000:
        frame, fmt, index = make_frame()
        if len(frame) > 60000 or (len(frame) > 9000 and
                                  rnd.random() < 0.8):
            continue
        bad = rnd.random() < 0.3
        if bad:
            frame = spoil(frame)
        size += len(frame) + 20
        one_decompression(frame, fmt, index)
        if rnd.random() < 0.3:
            frame_rows(frame[:rnd.choice([3, 6, 9, 18])], fmt)
    # the wrong dictionary, or none
    good = zstd.ZstdCompressor(dict_data=new_dict(2)).compress(
        make_data("5:w:3000"))
    for index in (0, 1, 2):
        one_decompression(good, 0, index)
    # windows
    c = zstd.ZstdCompressor(compression_params=zstd.
                            ZstdCompressionParameters(
                                window_log=22, write_content_size=False))
    frame = c.compress(make_data("8:m:5000000"))[:4000]
    for window in (0, 1000, 1 << 20, (1 << 22) - 1, 1 << 22, 1 << 31,
                   1 << 32):
        add("window", window, b64(frame), attempt(
            lambda: run_iter(decompressor(0, window, 0), frame, False,
                             4000, 131072, 0)))
    # the arguments
    d = zstd.ZstdDecompressor()
    good = zstd.compress(make_data("9:w:900"))
    for n in (0, 1, 5, 9, 10, 900):
        add("diter", 0, 0, 0, b64(b"x" * n + good), "0", 10, 100, n,
            attempt(lambda: run_iter(d, b"x" * n + good, False, 10, 100,
                                     n)))
    add("dobj", 0, 0, 0, b64(good), 0, "0", 100,
        attempt(lambda: run_obj(d, good, 0, False, 100)))
    for ops in ("r-2", "o-2", "s-1", "c-1", "s10,s5", "e0,e-5", "r5,x,r5",
                "x,o1", "x,i5", "x,j5", "x,s0", "r0,o0", "r-1,t,r1",
                "o-1,t,o-1,t", "s500,r-1", "s5000,t"):
        for as_file in (False, True):
            add("dread", 0, 0, 0, b64(good), flag(as_file), 131075, "0",
                ops, attempt(lambda: run_reader(d, good, as_file, 131075,
                                                False, ops)))
    # headers
    for bits in range(256):
        frame_rows(zstd.FRAME_HEADER + bytes([bits]) + bytes(range(13)))
    for n in range(12):
        frame_rows((zstd.FRAME_HEADER + bytes([0xC3]) + bytes(20))[:n])
        frame_rows((b"\x55\x2a\x4d\x18\x07\0\0\0\0\0\0\0")[:n])
        frame_rows((b"\x55\x2a\x4d\x17\x07\0\0\0\0\0\0\0")[:n])
    # chains
    texts = [make_data("%d:w:%d" % (i % 3, 700 + 60 * i)) for i in range(5)]
    chain = [zstd.compress(texts[0])]
    for before, text in zip(texts, texts[1:]):
        chain.append(zstd.ZstdCompressor(dict_data=zstd.ZstdCompressionDict(
            before, dict_type=zstd.DICT_TYPE_RAWCONTENT)).compress(text))
    unsized = zstd.ZstdCompressor(write_content_size=False).compress(b"abc")
    for frames in ([], chain[:1], chain[:2], chain[:3], chain, chain[1:],
                   [b"foo" * 8], [chain[0][:4]], [unsized],
                   [chain[0], unsized], [chain[0], b"foo" * 8],
                   [chain[0], b""], [chain[0][:40]],
                   [chain[0], chain[1][:20]], [chain[0], chain[2]]):
        add("chain", ",".join(b64(f) for f in frames), attempt(
            lambda: brief(zstd.ZstdDecompressor().
                          decompress_content_dict_chain(list(frames)))))


# ---- compressing ----
# The compressed data are those of zstd 1.6.0; with another version the test
# looks only whether the source comes back.

def level_flags():
    return (rnd.choice([-5, -1, 0, 1, 2, 3, 4, 5, 7, 9, 12, 15, 17, 19, 22]),
            rnd.choice([0, 0, 0, 1, 2]), rnd.randrange(8))


def compressor(level, index, flags, module=zstd):
    return module.ZstdCompressor(
        level=level, dict_data=new_dict(index, module),
        write_checksum=bool(flags & 1), write_content_size=bool(flags & 2),
        write_dict_id=bool(flags & 4))


def run_cobj(c, data, size, part, flush_every):
    o = c.compressobj(size=size)
    out = []
    for n, i in enumerate(range(0, len(data), part)):
        out.append(brief(o.compress(data[i:i + part])))
        if flush_every and n % flush_every == 0:
            out.append(brief(o.flush(zstd.COMPRESSOBJ_FLUSH_BLOCK)))
    out.append(brief(o.flush()))
    return " ".join(out)


def run_chunker(c, data, chunk_size, part, flush_every):
    k = c.chunker(chunk_size=chunk_size)
    out = []
    for n, i in enumerate(range(0, len(data), part)):
        out += map(brief, k.compress(data[i:i + part]))
        if flush_every and n % flush_every == 0:
            out += map(brief, k.flush())
    out += map(brief, k.finish())
    return " ".join(out)


def run_creader(c, data, as_file, read_size, ops):
    if as_file:
        r = c.stream_reader(io.BytesIO(data), read_size=read_size)
    else:
        r = c.stream_reader(data)
    return run_ops(r, ops + ",r-1")


def run_cwriter(c, data, write_size, returns_read, part, flush_every):
    sink = Sink()
    w = c.stream_writer(sink, write_size=write_size,
                        write_return_read=returns_read)
    out = []
    for n, i in enumerate(range(0, len(data), part)):
        out.append(str(w.write(data[i:i + part])))
        if flush_every and n % flush_every == 0:
            out.append(str(w.flush(n % 2)))
        out.append(str(w.tell()))
    w.close()
    return " ".join(out + sink.calls)


def run_citer(c, data, as_file, read_size, write_size):
    source = io.BytesIO(data) if as_file else data
    return " ".join(brief(k) for k in c.read_to_iter(
        source, read_size=read_size, write_size=write_size))


def run_ccopy(c, data, read_size, write_size):
    sink = Sink()
    counts = c.copy_stream(io.BytesIO(data), sink, read_size=read_size,
                           write_size=write_size)
    return " ".join(["%d %d" % counts] + sink.calls)


def compression_rows():
    for n in range(900):
        level, index, flags = level_flags()
        source = spec(40000 if level > 9 else None)
        data = make_data(source)
        c = compressor(level, index, flags)
        many = len(data) > 20000
        part = rnd.choice([1 << 30, 100000, 7000] + ([] if many else
                                                     [50, 700]))
        size = rnd.choice([131591, 1000000, 3000] + ([] if many else [64]))
        every = rnd.choice([0, 0, 1, 2, 3])
        kind = rnd.choice(["all", "obj", "chunk", "read", "write", "iter",
                           "copy"])
        if kind == "all":
            args = []
            result = attempt(lambda: brief(c.compress(data)))
        elif kind == "obj":
            args = [rnd.choice([-1, len(data)]), part, every]
            result = attempt(lambda: run_cobj(c, data, *args))
        elif kind == "chunk":
            args = [size, part, every]
            result = attempt(lambda: run_chunker(c, data, *args))
        elif kind == "read":
            args = [rnd.choice([True, False]) if data else True, part,
                    random_ops(False)]
            c = compressor(level, index, flags, backend_cffi)
            result = attempt(lambda: run_creader(c, data, *args))
        elif kind == "write":
            args = [size, rnd.choice([True, False]), part, every]
            result = attempt(lambda: run_cwriter(c, data, *args))
        elif kind == "iter":
            args = [rnd.choice([True, False]), part, size]
            if not args[0]:
                c = compressor(level, index, flags, backend_cffi)
            result = attempt(lambda: run_citer(c, data, *args))
        else:
            args = [part, size]
            result = attempt(lambda: run_ccopy(c, data, *args))
        add("c" + kind, level, index, flags, source,
            *[flag(a) if isinstance(a, bool) else a for a in args], result)


NAMES = ["format", "compression_level", "window_log", "hash_log",
         "chain_log", "search_log", "min_match", "target_length",
         "strategy", "write_content_size", "write_checksum",
         "write_dict_id", "job_size", "overlap_log", "force_max_window",
         "enable_ldm", "ldm_hash_log", "ldm_min_match",
         "ldm_bucket_size_log", "ldm_hash_rate_log"]


def params_text(p):
    return " ".join("%d" % getattr(p, n) for n in NAMES)


def parameter_rows():
    add("params", "", attempt(
        lambda: params_text(zstd.ZstdCompressionParameters())))
    values = {
        "format": [1, 2], "compression_level": [-7, 5, 22, 100],
        "window_log": [9, 10, 20, 31, 32], "hash_log": [5, 6, 30, 31],
        "chain_log": [5, 6, 30, 31], "search_log": [1, 30, 31, -1],
        "min_match": [2, 3, 7, 8], "target_length": [1, 131072, 131073],
        "strategy": [-1, 1, 9, 10], "write_content_size": [0],
        "write_checksum": [1], "write_dict_id": [1],
        "job_size": [1000, 1 << 20], "overlap_log": [-1, 5, 9, 10],
        "force_max_window": [1], "enable_ldm": [1],
        "ldm_hash_log": [5, 6, 30, 31], "ldm_min_match": [3, 4, 4096, 4097],
        "ldm_bucket_size_log": [1, 8, 9],
        "ldm_hash_rate_log": [-1, 1, 25, 26]}
    for name in NAMES:
        for value in values[name]:
            add("params", "%s=%d" % (name, value), attempt(
                lambda: params_text(zstd.ZstdCompressionParameters(
                    **{name: value}))))
    for level in list(range(-3, 23)):
        for args in ((0, 0), (1000, 0), (100000, 0), (0, 2000),
                     (200000, 5000)):
            add("level", level, *args, "", attempt(
                lambda: params_text(
                    zstd.ZstdCompressionParameters.from_level(
                        level, source_size=args[0], dict_size=args[1]))))
        add("level", level, 0, 0, "window_log=15", attempt(
            lambda: params_text(zstd.ZstdCompressionParameters.from_level(
                level, window_log=15))))


def misuse(name):
    c = zstd.ZstdCompressor()
    if name == "level":
        zstd.ZstdCompressor(level=23)
    elif name == "short":
        c.compressobj(size=10).flush()
    elif name == "long":
        o = c.compressobj(size=3)
        o.compress(b"abcdefg")
        o.flush()
    elif name == "objtwice":
        o = c.compressobj()
        o.flush()
        o.flush()
    elif name == "objafter":
        o = c.compressobj()
        o.flush()
        o.compress(b"x")
    elif name == "objmode":
        c.compressobj().flush(7)
    elif name == "chunkafter":
        k = c.chunker()
        list(k.finish())
        list(k.compress(b"x"))
    elif name == "chunkflush":
        k = c.chunker()
        list(k.finish())
        list(k.flush())
    elif name == "chunktwice":
        k = c.chunker()
        list(k.finish())
        list(k.finish())
    elif name == "writeclosed":
        w = c.stream_writer(io.BytesIO())
        w.close()
        w.write(b"x")
    elif name == "flushclosed":
        w = c.stream_writer(io.BytesIO())
        w.close()
        w.flush()
    elif name == "flushmode":
        c.stream_writer(io.BytesIO()).flush(5)
    elif name == "writershort":
        c.stream_writer(io.BytesIO(), size=100).close()
    elif name == "readclosed":
        r = c.stream_reader(b"abc")
        r.close()
        r.read(1)
    elif name == "readnegative":
        c.stream_reader(b"abc").read(-5)
    elif name == "read1negative":
        c.stream_reader(b"abc").read1(-5)
    elif name == "copyshort":
        c.copy_stream(io.BytesIO(b"abc"), io.BytesIO(), size=100)
    elif name == "itershort":
        list(c.read_to_iter(io.BytesIO(b"abc"), size=100))
    elif name == "dictfull":
        zstd.ZstdCompressor(dict_data=zstd.ZstdCompressionDict(
            b"foo", dict_type=zstd.DICT_TYPE_FULLDICT)).compress(b"abc")
    elif name == "dictprecompute":
        zstd.ZstdCompressionDict(b"foo").precompute_compress(level=0)
    elif name == "train":
        zstd.train_dictionary(8192, [])
    elif name == "trainsmall":
        zstd.train_dictionary(10, SAMPLES)
    elif name == "dictwrong":
        zstd.ZstdDecompressor(dict_data=zstd.ZstdCompressionDict(
            b"foo" * 9, dict_type=zstd.DICT_TYPE_FULLDICT))
    elif name == "dformat":
        zstd.ZstdDecompressor(format=5)
    elif name == "openmode":
        zstd.open(io.BytesIO(), "rx")
    else:
        raise AssertionError(name)
    return "ok"


MISUSES = ["level", "short", "long", "objtwice", "objafter", "objmode",
           "chunkafter", "chunkflush", "chunktwice", "writeclosed",
           "flushclosed", "flushmode", "writershort", "readclosed",
           "readnegative", "read1negative", "copyshort", "itershort",
           "dictfull", "dictprecompute", "train", "trainsmall", "dictwrong",
           "dformat", "openmode"]


def dictionary_rows():
    for level in (0, 3, 9):
        for size in (500, 2048, 8192):
            for steps in (0, 6):
                d = zstd.train_dictionary(size, SAMPLES, dict_id=77 + level,
                                          level=level, steps=steps)
                add("train", size, level, 77 + level, steps, "%d %d %d %s"
                    % (d.dict_id(), d.k, d.d, brief(d.as_bytes())))
    for level in (1, 3, 12):
        for index in (1, 2):
            d = new_dict(index)
            d.precompute_compress(level=level)
            data = "%d:w:900" % (level + index)
            c = zstd.ZstdCompressor(level=5, dict_data=d)
            add("precompute", level, index, data,
                brief(c.compress(make_data(data))))


decompression_rows()
compression_rows()
parameter_rows()
for misused in MISUSES:
    add("misuse", misused, attempt(lambda: misuse(misused)))
dictionary_rows()

with OUT.open("w", encoding="utf-8", newline="\n") as f:
    f.write("{ made by src/zstandard_goldens.py; do not change by hand }\n\n"
            "const\n  ROWS: array[0..%d] of string = (\n    %s);\n"
            "  { make_data(\"9:w:900\") }\n  GOOD_FRAME =\n    %s;\n"
            % (len(rows) - 1, ",\n    ".join(map(pas, rows)),
               pas(b64(zstd.compress(make_data("9:w:900"))))))
print(len(rows), "rows")
