"""Record contextvars goldens from CPython 3.12 for units/fpc/ContextVars.

Run with CPython 3.12 (python3.12 -I src/contextvars_goldens.py). Each
case is a JSON object {"vars": [[name, has_default, default], ...],
"ops": [...]}, run in a fresh copy_context() so cases do not leak into
each other. The expected value is a JSON log with one entry per op
(nested "run" ops log their inner ops in place). Reprs drop CPython's
" at 0x..." addresses, which a port cannot reproduce. Errors are
"E:<Exception>:<message>".

Ops: get v | getd v d | set v x (-> token index) | reset v t | copy |
new | run c [ops] | cget c v | cgetd c v d | clen c | cin c v |
ckeys c (names, sorted: CPython's order is hash order) | cvals c
(reprs, sorted) | vrepr v | trepr t | told t | tvar t.
"""

import contextvars
import json
import os
import random
import re
import sys

assert sys.version_info[:2] == (3, 12), sys.version

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..",
                   "units", "fpc", "ContextVars", "contextvars_goldens.inc")

rnd = random.Random(20261219)
ADDR = re.compile(r" at 0x[0-9a-f]+")


def norm(s):
    return ADDR.sub("", s)


def err(e):
    return "E:%s:%s" % (type(e).__name__, norm(str(e)))


def rand_value():
    return rnd.choice([0, 1, -7, 2 ** 40, "s", "it's", "", None, True,
                       [1, "x"], {"k": 2}, 1.5])


def rand_ops(nv, depth, state):
    ops = []
    for _ in range(rnd.randint(1, 9 if depth == 0 else 4)):
        k = rnd.random()
        v = rnd.randrange(nv)
        nt, nc = state["t"], state["c"]
        if k < 0.15:
            ops.append(["get", v])
        elif k < 0.22:
            ops.append(["getd", v, rand_value()])
        elif k < 0.40:
            ops.append(["set", v, rand_value()])
            state["t"] += 1
        elif k < 0.50 and nt:
            ops.append(["reset", v if rnd.random() < 0.3 else None,
                        rnd.randrange(nt)])
        elif k < 0.56:
            ops.append(["copy"])
            state["c"] += 1
        elif k < 0.59:
            ops.append(["new"])
            state["c"] += 1
        elif k < 0.70 and nc and depth < 2:
            c = rnd.randrange(nc)
            ops.append(["run", c, rand_ops(nv, depth + 1, state)])
        elif k < 0.76 and nc:
            ops.append(["cget", rnd.randrange(nc), v])
        elif k < 0.80 and nc:
            ops.append(["cgetd", rnd.randrange(nc), v, rand_value()])
        elif k < 0.84 and nc:
            ops.append([rnd.choice(["clen", "ckeys", "cvals"]), rnd.randrange(nc)])
        elif k < 0.88 and nc:
            ops.append(["cin", rnd.randrange(nc), v])
        elif k < 0.92:
            ops.append(["vrepr", v])
        elif nt:
            ops.append([rnd.choice(["trepr", "told", "tvar"]), rnd.randrange(nt)])
        else:
            ops.append(["get", v])
    return ops


def run_case(case):
    vars_ = []
    for name, has_default, default in case["vars"]:
        if has_default:
            vars_.append(contextvars.ContextVar(name, default=default))
        else:
            vars_.append(contextvars.ContextVar(name))
    tokens, ctxs, log = [], [], []

    def do(ops):
        for op in ops:
            k = op[0]
            try:
                if k == "get":
                    log.append(norm(repr(vars_[op[1]].get())))
                elif k == "getd":
                    log.append(norm(repr(vars_[op[1]].get(op[2]))))
                elif k == "set":
                    tokens.append(vars_[op[1]].set(op[2]))
                    log.append(len(tokens) - 1)
                elif k == "reset":
                    t = tokens[op[2]]
                    var = vars_[op[1]] if op[1] is not None else t.var
                    var.reset(t)
                    log.append(None)
                elif k == "copy":
                    ctxs.append(contextvars.copy_context())
                    log.append(len(ctxs) - 1)
                elif k == "new":
                    ctxs.append(contextvars.Context())
                    log.append(len(ctxs) - 1)
                elif k == "run":
                    log.append("run>")
                    ctxs[op[1]].run(do, op[2])
                    log.append("<run")
                elif k == "cget":
                    log.append(norm(repr(ctxs[op[1]][vars_[op[2]]])))
                elif k == "cgetd":
                    log.append(norm(repr(ctxs[op[1]].get(vars_[op[2]], op[3]))))
                elif k == "clen":
                    log.append(len(ctxs[op[1]]))
                elif k == "cin":
                    log.append(vars_[op[2]] in ctxs[op[1]])
                elif k == "ckeys":
                    log.append(sorted(v.name for v in ctxs[op[1]].keys()))
                elif k == "cvals":
                    log.append(sorted(norm(repr(x)) for x in ctxs[op[1]].values()))
                elif k == "vrepr":
                    log.append(norm(repr(vars_[op[1]])))
                elif k == "trepr":
                    log.append(norm(repr(tokens[op[1]])))
                elif k == "told":
                    log.append(norm(repr(tokens[op[1]].old_value)))
                elif k == "tvar":
                    log.append(tokens[op[1]].var.name)
            except Exception as e:  # noqa: BLE001
                log.append(err(e))

    contextvars.copy_context().run(do, case["ops"])
    return log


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
    cases, expected = [], []
    for _ in range(1500):
        nv = rnd.randint(1, 4)
        names = rnd.sample(["a", "b", "c", "d", "it's", "caf\u00e9"], nv)
        vars_ = [[n, rnd.random() < 0.5, rand_value()] for n in names]
        case = {"vars": vars_, "ops": rand_ops(nv, 0, {"t": 0, "c": 0})}
        cases.append(json.dumps(case, ensure_ascii=False))
        expected.append(json.dumps(run_case(case), ensure_ascii=False))
    lines = ["{ Generated by src/contextvars_goldens.py from CPython %s; do not edit. }"
             % sys.version.split()[0],
             "const",
             "  CvCaseCount = %d;" % len(cases),
             "  CvCases: array[0..%d] of string = (" % (len(cases) - 1),
             ",\n".join("    " + lit(s) for s in cases),
             "  );",
             "  CvExpected: array[0..%d] of string = (" % (len(cases) - 1),
             ",\n".join("    " + lit(s) for s in expected),
             "  );"]
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("%d cases -> %s" % (len(cases), OUT))


if __name__ == "__main__":
    main()
