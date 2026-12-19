"""Record copyreg extension-registry goldens from CPython 3.12.

Run with CPython 3.12 (python3.12 -I src/copyreg_goldens.py). Writes
units/fpc/CopyReg/copyreg_goldens.inc. Each case is a JSON list of ops
run against empty registries (the module's _extension_registry,
_inverted_registry and _extension_cache are swapped for fresh dicts);
the expected value is a JSON log with one entry per op. Errors are
"E:<Exception>:<message>".

Ops: ["add", module, name, code] (code an int, or a str passed through
int() as add_extension does: ASCII whitespace, signs, underscores and
malformed literals) | ["remove", module, name, code] | ["codefor",
module, name] | ["keyfor", code] | ["count"] | ["cache", code, value] |
["cached", code] | ["cachecount"] | ["clearcache"].
"""

import copyreg
import json
import os
import random
import sys

assert sys.version_info[:2] == (3, 12), sys.version

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..",
                   "units", "fpc", "CopyReg", "copyreg_goldens.inc")

rnd = random.Random(20261219)

MODULES = ["m", "pkg.mod", "it's", 'q"', "caf\u00e9", ""]
NAMES = ["A", "f", "B.c", "x y", "\u00e9"]
INT_CODES = [1, 2, 3, 7, 255, 256, 65535, 0x7fffffff, 0, -1, 0x80000000,
             2 ** 40]
STR_CODES = ["5", " 7 ", "\t3\n", "+9", "-2", "1_0", "1__0", "_1", "1_",
             "0x10", "", " ", "12a", "007", "2147483647", "2147483648",
             "1e3", "3.0", "\x0b4\x0c"]


def rand_code():
    if rnd.random() < 0.75:
        return rnd.choice(INT_CODES[:7] + INT_CODES)
    return rnd.choice(STR_CODES)


def err(e):
    return "E:%s:%s" % (type(e).__name__, e)


def run(ops):
    copyreg._extension_registry = {}
    copyreg._inverted_registry = {}
    copyreg._extension_cache = {}
    log = []
    for op in ops:
        k = op[0]
        try:
            if k == "add":
                copyreg.add_extension(op[1], op[2], op[3])
                log.append(None)
            elif k == "remove":
                copyreg.remove_extension(op[1], op[2], op[3])
                log.append(None)
            elif k == "codefor":
                log.append(copyreg._extension_registry.get((op[1], op[2])))
            elif k == "keyfor":
                key = copyreg._inverted_registry.get(op[1])
                log.append(list(key) if key else None)
            elif k == "count":
                log.append(len(copyreg._extension_registry))
            elif k == "cache":
                copyreg._extension_cache[op[1]] = op[2]
                log.append(None)
            elif k == "cached":
                log.append(copyreg._extension_cache.get(op[1], "<missing>"))
            elif k == "cachecount":
                log.append(len(copyreg._extension_cache))
            else:
                copyreg.clear_extension_cache()
                log.append(None)
        except Exception as e:  # noqa: BLE001
            log.append(err(e))
    return log


def rand_ops():
    ops, added = [], []
    for _ in range(rnd.randint(1, 14)):
        k = rnd.random()
        if k < 0.4:
            if added and rnd.random() < 0.3:
                m, n, c = rnd.choice(added)
                m = m if rnd.random() < 0.6 else rnd.choice(MODULES)
                c = c if rnd.random() < 0.6 else rand_code()
                op = ["add", m, n, c]
            else:
                op = ["add", rnd.choice(MODULES), rnd.choice(NAMES), rand_code()]
            ops.append(op)
            if isinstance(op[3], int):
                added.append(tuple(op[1:]))
        elif k < 0.55:
            if added and rnd.random() < 0.7:
                m, n, c = rnd.choice(added)
                if rnd.random() < 0.3:
                    c = rnd.choice(INT_CODES)
                ops.append(["remove", m, n, c])
            else:
                ops.append(["remove", rnd.choice(MODULES), rnd.choice(NAMES),
                            rnd.choice(INT_CODES)])
        elif k < 0.65:
            if added and rnd.random() < 0.7:
                m, n, _ = rnd.choice(added)
            else:
                m, n = rnd.choice(MODULES), rnd.choice(NAMES)
            ops.append(["codefor", m, n])
        elif k < 0.73:
            ops.append(["keyfor", rnd.choice(INT_CODES[:8])])
        elif k < 0.78:
            ops.append(["count"])
        elif k < 0.88:
            ops.append(["cache", rnd.choice(INT_CODES[:6]),
                        rnd.choice([1, "v", None, [1, 2]])])
        elif k < 0.94:
            ops.append(["cached", rnd.choice(INT_CODES[:6])])
        elif k < 0.97:
            ops.append(["cachecount"])
        else:
            ops.append(["clearcache"])
    return ops


def lit(s):
    """Pascal string expression for s (UTF-8 bytes; quoted runs and #nnn),
    split into chunks of about 200 characters joined with +."""
    b = s.encode("utf-8")
    if not b:
        return "''"
    parts, cur, quoted = [], "", False
    for byte in b:
        if 32 <= byte < 127:
            if not quoted:
                cur += "'"
                quoted = True
            cur += "''" if byte == 39 else chr(byte)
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
    return "\n      + ".join(parts)


def main():
    saved = (copyreg._extension_registry, copyreg._inverted_registry,
             copyreg._extension_cache)
    cases, expected = [], []
    try:
        for _ in range(1500):
            ops = rand_ops()
            cases.append(json.dumps(ops, ensure_ascii=False))
            expected.append(json.dumps(run(ops), ensure_ascii=False))
    finally:
        (copyreg._extension_registry, copyreg._inverted_registry,
         copyreg._extension_cache) = saved
    lines = ["{ Generated by src/copyreg_goldens.py from CPython %s; do not edit. }"
             % sys.version.split()[0],
             "const",
             "  CrCaseCount = %d;" % len(cases),
             "  CrCases: array[0..%d] of string = (" % (len(cases) - 1),
             ",\n".join("    " + lit(s) for s in cases),
             "  );",
             "  CrExpected: array[0..%d] of string = (" % (len(cases) - 1),
             ",\n".join("    " + lit(s) for s in expected),
             "  );"]
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("%d cases -> %s" % (len(cases), OUT))


if __name__ == "__main__":
    main()
