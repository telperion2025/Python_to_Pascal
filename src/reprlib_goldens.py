"""Record reprlib goldens from CPython 3.12 for units/fpc/ReprLib.

Run with CPython 3.12 (python3.12 -I src/reprlib_goldens.py; it re-runs
itself with PYTHONHASHSEED=0). Each case
is a JSON object: "p" is the value pickled with protocol 4 (hex), "c"
the eleven max* limits (maxlevel, maxtuple, maxlist, maxarray, maxdict,
maxset, maxfrozenset, maxdeque, maxstring, maxlong, maxother), "f" the
fillvalue and "i" the indent (null, a str, or an int). The expected
text is reprlib.Repr(...).repr(value), or "E:<Exception>:<message>".

Values cover every kind units/fpc/Pickle's TPickleValue holds except
globals: None, bool, int (big), float (inf, nan, -0.0), str (escapes,
quotes, non-ASCII, astral), bytes, bytearray, list, tuple, dict, set,
frozenset, datetime (naive and aware), timedelta and timezone. Dict
keys and set members are chosen so that sorted() sometimes succeeds,
sometimes fails part way (mixed types, naive vs aware datetimes) and
sometimes meets a partial order (frozenset subsets). NaN appears only
where no equality test can reach it (lists and dict values), since
CPython's identity shortcut for NaN is not representable once pickled.
"""

import datetime
import json
import os
import pickle
import random
import reprlib
import sys
import zoneinfo

# -P leaves this directory out
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from zoneinfo_goldens import tzif_footer_only

assert sys.version_info[:2] == (3, 12), sys.version

# Set iteration order (and so the pickled order of set members) depends
# on str/bytes hashing: pin the hash seed so the output is reproducible.
# -I ignores PYTHONHASHSEED, so re-run without -E but keep -s and -P.
if sys.flags.hash_randomization or os.environ.get("PYTHONHASHSEED") != "0":
    env = dict(os.environ, PYTHONHASHSEED="0")
    os.execve(sys.executable, [sys.executable, "-s", "-P",
                               os.path.abspath(__file__)], env)

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..",
                   "units", "fpc", "ReprLib", "reprlib_goldens.inc")

rnd = random.Random(20261219)

STR_POOL = ["", "a", "abc", "x" * 50, "it's", 'say "hi"', "both ' and \"",
            "tab\there", "line\nbreak", "back\\slash", "caf\u00e9",
            "\u65e5\u672c\u8a9e" * 5, "\U0001f600 smile", "\x00\x01\x7f",
            "\u2028sep", "\ud800lone", "long " * 20, "0123456789" * 6]


def rand_str():
    if rnd.random() < 0.5:
        return rnd.choice(STR_POOL)
    alphabet = "abcXYZ019 '\"\\\t\n\x07\u00e9\u03b1\u20ac\U0001f40d"
    return "".join(rnd.choice(alphabet) for _ in range(rnd.randint(0, 60)))


def rand_int():
    r = rnd.random()
    if r < 0.4:
        return rnd.randint(-20, 20)
    if r < 0.8:
        return rnd.randint(-10**12, 10**12)
    return rnd.randint(-10**rnd.randint(13, 200), 10**rnd.randint(13, 200))


def rand_float(allow_nan):
    r = rnd.random()
    if r < 0.15:
        pool = [float("inf"), float("-inf"), -0.0, 0.0, 1e300, 5e-324, 0.1]
        if allow_nan:
            pool.append(float("nan"))
        return rnd.choice(pool)
    if r < 0.5:
        return float(rnd.randint(-50, 50)) / rnd.choice([1, 2, 4, 3, 7])
    return rnd.uniform(-1e6, 1e6) * 10 ** rnd.randint(-30, 30)


def rand_bytes():
    if rnd.random() < 0.4:
        return rnd.choice([b"", b"abc", b"it's", b'q"', b"both'\"",
                           b"\x00\xff\n\t\r\\", b"x" * 40])
    return bytes(rnd.randrange(256) for _ in range(rnd.randint(0, 30)))


def rand_tz():
    return datetime.timezone(datetime.timedelta(
        minutes=rnd.randint(-23 * 60, 23 * 60),
        seconds=rnd.choice([0, 0, 0, 30]),
        microseconds=rnd.choice([0, 0, 0, 0, 5])))


def rand_datetime(aware=None):
    d = datetime.datetime(rnd.randint(1, 9999), rnd.randint(1, 12),
                          rnd.randint(1, 28), rnd.choice([0, rnd.randint(0, 23)]),
                          rnd.choice([0, rnd.randint(0, 59)]),
                          rnd.choice([0, 0, rnd.randint(0, 59)]),
                          rnd.choice([0, 0, 0, rnd.randint(0, 999999)]))
    if aware is None:
        aware = rnd.random() < 0.4
    if aware:
        d = d.replace(tzinfo=rnd.choice([datetime.timezone.utc, rand_tz()]))
    return d


def rand_timedelta():
    return datetime.timedelta(days=rnd.choice([0, rnd.randint(-999, 999)]),
                              seconds=rnd.choice([0, rnd.randint(0, 86399)]),
                              microseconds=rnd.choice([0, rnd.randint(0, 999999)]))


def rand_scalar(allow_nan):
    k = rnd.random()
    if k < 0.06:
        return None
    if k < 0.12:
        return rnd.random() < 0.5
    if k < 0.35:
        return rand_int()
    if k < 0.5:
        return rand_float(allow_nan)
    if k < 0.72:
        return rand_str()
    if k < 0.8:
        return rand_bytes()
    if k < 0.84:
        return bytearray(rand_bytes())
    if k < 0.91:
        return rand_datetime()
    if k < 0.97:
        return rand_timedelta()
    return rand_tz()


def hashable_family():
    """A generator of hashable values from one family, so that sorting
    tends to succeed, plus mixed families that make it fail."""
    fam = rnd.choice(["num", "num", "str", "str", "bytes", "tuple",
                      "frozenset", "datetime", "timedelta", "mixed",
                      "mixed_tuple"])
    if fam == "num":
        return lambda: rnd.choice([rand_int(), rand_float(False),
                                   rnd.random() < 0.5])
    if fam == "str":
        return rand_str
    if fam == "bytes":
        return rand_bytes
    if fam == "tuple":
        return lambda: tuple(rnd.randint(0, 3) for _ in range(rnd.randint(0, 3)))
    if fam == "frozenset":
        return lambda: frozenset(rnd.sample(range(5), rnd.randint(0, 4)))
    if fam == "datetime":
        aware = rnd.choice([True, False, None])
        return lambda: rand_datetime(aware)
    if fam == "timedelta":
        return rand_timedelta
    if fam == "mixed_tuple":
        return lambda: tuple(rnd.choice([rnd.randint(0, 2), "a", "b", None])
                             for _ in range(rnd.randint(1, 3)))
    return lambda: rnd.choice([rand_int(), rand_str(), None,
                               (1, rnd.choice(["x", 2])), rand_bytes(),
                               rnd.random() < 0.5])


def rand_value(depth):
    if depth <= 0 or rnd.random() < 0.3:
        return rand_scalar(True)
    k = rnd.choice(["list", "list", "tuple", "tuple", "dict", "dict",
                    "set", "frozenset"])
    n = rnd.choice([0, 1, 1, 2, 3, 4, 5, 6, 7, 9, 12])
    if k == "list":
        return [rand_value(depth - 1) for _ in range(n)]
    if k == "tuple":
        # tuples may become dict keys elsewhere only via hashable_family
        return tuple(rand_value(depth - 1) for _ in range(n))
    if k == "dict":
        gen = hashable_family()
        d = {}
        for _ in range(n):
            d[gen()] = rand_value(depth - 1)
        return d
    gen = hashable_family()
    items = [gen() for _ in range(n)]
    return set(items) if k == "set" else frozenset(items)


def has_nan_in_hashable(v, in_hash=False):
    if isinstance(v, float):
        return in_hash and v != v
    if isinstance(v, (list, tuple)):
        inner = in_hash or isinstance(v, tuple)
        return any(has_nan_in_hashable(x, inner) for x in v)
    if isinstance(v, dict):
        return any(has_nan_in_hashable(k, True) or has_nan_in_hashable(x, in_hash)
                   for k, x in v.items())
    if isinstance(v, (set, frozenset)):
        return any(has_nan_in_hashable(x, True) for x in v)
    return False


# the rules of these zones in 2024, for hosts that have no database
FOOTERS = {"Europe/London": "GMT0BST,M3.5.0/1,M10.5.0",
           "America/New_York": "EST5EDT,M3.2.0,M11.1.0",
           "Australia/Sydney": "AEST-10AEDT,M10.1.0,M4.1.0/3"}
KEYS = list(FOOTERS)


def rand_zone(keys):
    k = rnd.randrange(5)
    if k == 0:
        return datetime.timezone.utc
    if k == 1:
        return rand_tz()
    if k == 2:
        return datetime.timezone(rand_tz().utcoffset(None),
                                 rnd.choice(["CET", "", "it's"]))
    return zoneinfo.ZoneInfo(rnd.choice(keys))


def rand_clock(kind, aware, keys):
    """a date, time or datetime near to others, with a fold and a zone"""
    ymd = 2024, rnd.choice([3, 11]), rnd.choice([3, 10, 30])
    if kind == "date":
        return datetime.date(*ymd)
    more = (rnd.randint(0, 5), rnd.choice([0, 30]), rnd.choice([0, 0, 9]),
            rnd.choice([0, 0, 7]))
    opts = dict(fold=rnd.randrange(2),
                tzinfo=rand_zone(keys) if aware else None)
    if kind == "time":
        return datetime.time(*more, **opts)
    return datetime.datetime(2024, *rnd.choice([(3, 10), (11, 3), (3, 31),
                                                (10, 27)]), *more, **opts)


def rand_clocks():
    kinds = rnd.choice([["date"], ["time"], ["datetime"], ["datetime"],
                        ["date", "datetime", "time"]])
    aware = rnd.choice([True, True, False, None])
    keys = rnd.choice([KEYS, KEYS[:1]])
    items = [rand_clock(rnd.choice(kinds),
                        rnd.random() < .8 if aware is None else aware, keys)
             for _ in range(rnd.randint(1, 7))]
    k = rnd.randrange(4)
    if k == 0:
        return items + [rand_zone(KEYS)]
    if k == 1:
        return set(items)
    if k == 2:
        return {x: 0 for x in items}
    return set(rand_zone(KEYS) for _ in items)


def rand_config():
    def lim(hi):
        return rnd.choice([0, 1, 2, 3, rnd.randint(0, hi), rnd.randint(0, hi)])
    c = [rnd.choice([0, 1, 2, 3, 6, rnd.randint(0, 8)])]
    c += [lim(8) for _ in range(7)]
    c += [lim(60), lim(60), lim(60)]
    if rnd.random() < 0.3:
        defaults = reprlib.Repr()
        c = [defaults.maxlevel, defaults.maxtuple, defaults.maxlist,
             defaults.maxarray, defaults.maxdict, defaults.maxset,
             defaults.maxfrozenset, defaults.maxdeque, defaults.maxstring,
             defaults.maxlong, defaults.maxother]
    fill = rnd.choice(["...", "...", "...", "", "~", "\u2026", "<snip>"])
    r = rnd.random()
    if r < 0.55:
        indent = None
    elif r < 0.8:
        indent = rnd.choice(["", " ", "  ", "--", "\t", "\u00b7"])
    else:
        indent = rnd.choice([0, 1, 2, 4, -1, -3])
    return c, fill, indent


def run(value, c, fill, indent):
    r = reprlib.Repr(maxlevel=c[0], maxtuple=c[1], maxlist=c[2],
                     maxarray=c[3], maxdict=c[4], maxset=c[5],
                     maxfrozenset=c[6], maxdeque=c[7], maxstring=c[8],
                     maxlong=c[9], maxother=c[10], fillvalue=fill,
                     indent=indent)
    try:
        return r.repr(value)
    except Exception as e:  # noqa: BLE001 - recorded as a golden
        return "E:%s:%s" % (type(e).__name__, e)


FIXED = [
    {1: 'a', 'b': 2},                      # mixed keys: insertion order
    {(1, 'x'): 1, (1, 2): 2, (0, 'z'): 3},  # fails part way
    {frozenset({1}), frozenset({1, 2}), frozenset({3})},
    {frozenset({2}): 1, frozenset({1, 2}): 2, frozenset(): 3},
    (1,), ('only',), (), [(1,)], {(): ()},
    {datetime.datetime(2020, 1, 1),
     datetime.datetime(2020, 1, 1, tzinfo=datetime.timezone.utc)},
    {True: 'b', 0.5: 'f', -3: 'i', 2 ** 70: 'big', float('inf'): 'inf'},
    [float('nan'), float('inf'), -0.0, 1e16, 1.5e-7, 2 ** 100],
    b"it's", b'q"', bytearray(b"\x00\xff"), datetime.timedelta(0),
    datetime.timedelta(days=-1, seconds=5), datetime.timezone.utc,
    datetime.datetime(2001, 2, 3, 4, 5, 6, 7,
                      tzinfo=datetime.timezone(datetime.timedelta(hours=-5))),
    "\x00" * 3, "\x00\x01\x02\x03", 10 ** 50, -10 ** 50,
]


def main():
    cases = []
    for v in FIXED:
        for _ in range(4):
            cases.append((v,) + rand_config())
        cases.append((v, [6, 6, 6, 5, 4, 6, 6, 6, 30, 40, 30], "...", None))
    while len(cases) < 2000:
        v = rand_value(rnd.randint(0, 4))
        if has_nan_in_hashable(v):
            continue
        cases.append((v,) + rand_config())
    for _ in range(600):
        cases.append((rand_clocks(),) + rand_config())
    lines = []
    out_cases, out_expected = [], []
    for v, c, fill, indent in cases:
        data = pickle.dumps(v, protocol=4)
        case = json.dumps({"p": data.hex(), "c": c, "f": fill, "i": indent},
                          ensure_ascii=False)
        out_cases.append(case)
        out_expected.append(run(v, c, fill, indent))
    lines.append("{ Generated by src/reprlib_goldens.py from CPython %s; do not edit. }"
                 % sys.version.split()[0])
    lines.append("const")
    lines.append("  ReprCaseCount = %d;" % len(out_cases))
    lines.append("  ReprCases: array[0..%d] of string = (" % (len(out_cases) - 1))
    lines.append(",\n".join("    " + lit(s) for s in out_cases))
    lines.append("  );")
    lines.append("  ReprExpected: array[0..%d] of string = (" % (len(out_cases) - 1))
    lines.append(",\n".join("    " + lit(s) for s in out_expected))
    lines.append("  );")
    lines.append("  { zones as files of the database, in hex }")
    lines.append("  ReprZones: array[0..%d, 0..1] of string = ("
                 % (len(FOOTERS) - 1))
    lines.append(",\n".join("    (%s, %s)" % (lit(k), lit(
        tzif_footer_only(f).hex())) for k, f in FOOTERS.items()))
    lines.append("  );")
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("%d cases -> %s" % (len(out_cases), OUT))


def lit(s):
    """Pascal string expression for s (UTF-8 bytes; quoted runs and #nnn),
    split into 200-character chunks joined with +."""
    b = s.encode("utf-8", "surrogatepass")
    if not b:
        return "''"
    parts, cur, quoted = [], "", False
    for byte in b:
        if 32 <= byte < 127:
            ch = chr(byte)
            if not quoted:
                cur += "'"
                quoted = True
            cur += "''" if ch == "'" else ch
        else:
            if quoted:
                cur += "'"
                quoted = False
            cur += "#%d" % byte
        if len(cur) >= 200:
            if quoted:
                cur += "'"
                quoted = False
            parts.append(cur)
            cur = ""
    if quoted:
        cur += "'"
    if cur:
        parts.append(cur)
    return ("\n      + ").join(parts)


if __name__ == "__main__":
    main()
