"""Record wave goldens from CPython 3.12 for units/fpc/WaveX.

Run with CPython 3.12 (python3.12 -I src/wave_goldens.py). Two kinds of
case, each a JSON object, with the expected value a JSON list (a log):

- {"r": <hex file>, "ops": [...]}: wave.open(BytesIO(file), 'rb'); the
  log starts with the params (or the error), then one entry per op:
  ["read", n] -> hex, ["setpos", p] -> null or error, ["tell"] -> int,
  ["rewind"] -> null, ["mark"] -> error. Files are built from random
  chunk layouts: PCM and WAVE_FORMAT_EXTENSIBLE fmt chunks (PCM and
  other subformats), truncated fmt chunks, odd-sized and padded extra
  chunks, data before fmt, missing chunks, short data, bad RIFF/WAVE ids.
- {"w": [...]}: wave.open(BytesIO(), 'wb') driven by setter/getter,
  writeframes/writeframesraw, tell and close ops; the log has one entry
  per op and then the bytes written (hex).

Errors are "E:<Exception>:<message>".
"""

import io
import json
import os
import random
import struct
import sys
import wave

assert sys.version_info[:2] == (3, 12), sys.version

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..",
                   "units", "fpc", "WaveX", "wave_goldens.inc")

rnd = random.Random(20261219)

PCM_GUID = b'\x01\x00\x00\x00\x00\x00\x10\x00\x80\x00\x00\xaa\x00\x38\x9b\x71'


def err(e):
    return "E:%s:%s" % (type(e).__name__, e)


def chunk(name, body, size=None, pad=True):
    n = len(body) if size is None else size
    out = name + struct.pack('<L', n) + body
    if pad and len(body) % 2:
        out += b'\x00'
    return out


def fmt_chunk():
    nch = rnd.choice([1, 1, 2, 2, 3, 0, rnd.randint(1, 8)])
    rate = rnd.choice([8000, 11025, 44100, 48000, rnd.randint(1, 200000)])
    bits = rnd.choice([8, 16, 16, 24, 32, 12, 0, 1, 20])
    blk = nch * ((bits + 7) // 8)
    k = rnd.random()
    if k < 0.65:
        body = struct.pack('<HHLLHH', 1, nch, rate, rate * blk, blk, bits)
        if rnd.random() < 0.2:
            body += b'\x00\x00'
    elif k < 0.85:
        sub = PCM_GUID if rnd.random() < 0.7 else bytes(
            rnd.randrange(256) for _ in range(16))
        body = struct.pack('<HHLLHHHHL', 0xFFFE, nch, rate, rate * blk, blk,
                           bits, 22, bits, 3) + sub
        if rnd.random() < 0.2:
            body = body[:rnd.randint(16, len(body) - 1)]
    elif k < 0.93:
        body = struct.pack('<HHLLHH', rnd.choice([3, 6, 7, 0x55]), nch, rate,
                           rate * blk, blk, bits)
    else:
        body = struct.pack('<HHLLHH', 1, nch, rate, rate * blk, blk, bits)
        body = body[:rnd.randint(0, 15)]
    return chunk(b'fmt ', body)


def data_chunk():
    n = rnd.choice([0, 1, 2, 3, 4, 6, 8, 12, 16, 24, 31, 48, 64, 97, 128])
    body = bytes(rnd.randrange(256) for _ in range(n))
    size = None
    if rnd.random() < 0.2:
        size = n + rnd.randint(1, 40)  # claims more than is there
    return chunk(b'data', body, size)


def extra_chunk():
    name = rnd.choice([b'LIST', b'fact', b'JUNK', b'cue ', b'id3 '])
    body = bytes(rnd.randrange(256) for _ in range(rnd.randint(0, 9)))
    return chunk(name, body, pad=rnd.random() < 0.85)


def rand_file():
    parts = []
    layout = rnd.random()
    if layout < 0.6:
        seq = ['x'] * rnd.randint(0, 2) + ['f'] + ['x'] * rnd.randint(0, 2) + ['d']
    elif layout < 0.7:
        seq = ['d', 'f']
    elif layout < 0.8:
        seq = ['f'] + ['x'] * rnd.randint(0, 2)
    elif layout < 0.9:
        seq = ['x'] * rnd.randint(0, 3) + ['d']
    else:
        seq = ['f', 'd', 'x']
    for s in seq:
        parts.append({'f': fmt_chunk, 'd': data_chunk, 'x': extra_chunk}[s]())
    body = b'WAVE' + b''.join(parts)
    if rnd.random() < 0.05:
        body = b'WAVX' + body[4:]
    riff = b'RIFF' if rnd.random() > 0.04 else b'RIFX'
    size = len(body) if rnd.random() < 0.85 else rnd.randint(0, len(body) + 50)
    data = riff + struct.pack('<L', size) + body
    if rnd.random() < 0.05:
        data = data[:rnd.randint(0, len(data))]
    return data


def reader_case():
    data = rand_file()
    ops = []
    for _ in range(rnd.randint(0, 8)):
        k = rnd.random()
        if k < 0.45:
            ops.append(["read", rnd.choice([0, 1, 2, 3, 5, 100])])
        elif k < 0.7:
            ops.append(["setpos", rnd.randint(-1, 12)])
        elif k < 0.85:
            ops.append(["tell"])
        elif k < 0.95:
            ops.append(["rewind"])
        else:
            ops.append(["mark"])
    log = []
    try:
        w = wave.open(io.BytesIO(data), 'rb')
    except Exception as e:  # noqa: BLE001
        log.append(err(e))
        return {"r": data.hex(), "ops": ops}, log
    p = w.getparams()
    log.append([p.nchannels, p.sampwidth, p.framerate, p.nframes,
                p.comptype, p.compname])
    for op in ops:
        try:
            if op[0] == "read":
                log.append(w.readframes(op[1]).hex())
            elif op[0] == "setpos":
                w.setpos(op[1])
                log.append(None)
            elif op[0] == "tell":
                log.append(w.tell())
            elif op[0] == "rewind":
                w.rewind()
                log.append(None)
            else:
                w.getmark(1)
                log.append(None)
        except Exception as e:  # noqa: BLE001
            log.append(err(e))
    w.close()
    return {"r": data.hex(), "ops": ops}, log


def writer_case():
    ops = []
    if rnd.random() < 0.6:
        ops.append(["params", rnd.choice([1, 2, 3]), rnd.choice([1, 2, 3, 4]),
                    rnd.choice([8000, 44100]), rnd.choice([0, 0, 2, 5]),
                    "NONE", "not compressed"])
    for _ in range(rnd.randint(1, 10)):
        k = rnd.random()
        if k < 0.12:
            ops.append(["nchannels", rnd.choice([0, 1, 2, 3, -1])])
        elif k < 0.24:
            ops.append(["sampwidth", rnd.choice([0, 1, 2, 3, 4, 5])])
        elif k < 0.36:
            ops.append(["framerate", rnd.choice([0, 8000, 44100, 22050.5,
                                                 22051.5, 0.4, -3, 1.5])])
        elif k < 0.44:
            ops.append(["nframes", rnd.choice([0, 1, 4, 10])])
        elif k < 0.5:
            ops.append(["comptype", rnd.choice(["NONE", "ULAW"]),
                        rnd.choice(["not compressed", "x"])])
        elif k < 0.56:
            ops.append(["params", rnd.choice([1, 2]), rnd.choice([1, 2, 3]),
                        rnd.choice([8000, 11025]), rnd.choice([0, 3]),
                        "NONE", "not compressed"])
        elif k < 0.62:
            ops.append(["get", rnd.choice(["nchannels", "sampwidth",
                                           "framerate", "nframes",
                                           "comptype", "compname", "params",
                                           "mark", "markers", "setmark"])])
        elif k < 0.85:
            ops.append([rnd.choice(["frames", "frames", "raw"]),
                        bytes(rnd.randrange(256)
                              for _ in range(rnd.choice([0, 1, 2, 4, 6, 7, 12, 24]))).hex()])
        elif k < 0.93:
            ops.append(["tell"])
        else:
            ops.append(["close"])
    log = []
    buf = io.BytesIO()
    w = wave.open(buf, 'wb')
    for op in ops:
        try:
            k = op[0]
            if k == "nchannels":
                w.setnchannels(op[1])
                log.append(None)
            elif k == "sampwidth":
                w.setsampwidth(op[1])
                log.append(None)
            elif k == "framerate":
                w.setframerate(op[1])
                log.append(None)
            elif k == "nframes":
                w.setnframes(op[1])
                log.append(None)
            elif k == "comptype":
                w.setcomptype(op[1], op[2])
                log.append(None)
            elif k == "params":
                w.setparams(tuple(op[1:]))
                log.append(None)
            elif k == "get":
                g = op[1]
                if g == "params":
                    p = w.getparams()
                    log.append([p.nchannels, p.sampwidth, p.framerate,
                                p.nframes, p.comptype, p.compname])
                elif g == "mark":
                    log.append(w.getmark(1))
                elif g == "markers":
                    log.append(w.getmarkers())
                elif g == "setmark":
                    log.append(w.setmark(1, 0, "m"))
                else:
                    log.append(getattr(w, "get" + g)())
            elif k in ("frames", "raw"):
                data = bytes.fromhex(op[1])
                if k == "frames":
                    w.writeframes(data)
                else:
                    w.writeframesraw(data)
                log.append(None)
            elif k == "tell":
                log.append(w.tell())
            else:
                w.close()
                log.append(None)
        except Exception as e:  # noqa: BLE001
            log.append(err(e))
        if op[0] == "close":
            break
    if op[0] != "close":
        try:
            w.close()
            log.append(None)
        except Exception as e:  # noqa: BLE001
            log.append(err(e))
    log.append(buf.getvalue().hex())
    return {"w": ops}, log


def lit(s):
    """Pascal string expression for an ASCII string in 200-char chunks."""
    assert s.isascii()
    parts = []
    for i in range(0, max(len(s), 1), 200):
        parts.append("'" + s[i:i + 200].replace("'", "''") + "'")
    return "\n      + ".join(parts)


def main():
    cases, expected = [], []
    for _ in range(1400):
        c, log = reader_case()
        cases.append(json.dumps(c))
        expected.append(json.dumps(log))
    for _ in range(800):
        c, log = writer_case()
        cases.append(json.dumps(c))
        expected.append(json.dumps(log))
    lines = ["{ Generated by src/wave_goldens.py from CPython %s; do not edit. }"
             % sys.version.split()[0],
             "const",
             "  WaveCaseCount = %d;" % len(cases),
             "  WaveCases: array[0..%d] of string = (" % (len(cases) - 1),
             ",\n".join("    " + lit(s) for s in cases),
             "  );",
             "  WaveExpected: array[0..%d] of string = (" % (len(cases) - 1),
             ",\n".join("    " + lit(s) for s in expected),
             "  );"]
    with open(OUT, "w", encoding="ascii", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("%d cases -> %s" % (len(cases), OUT))


if __name__ == "__main__":
    main()
