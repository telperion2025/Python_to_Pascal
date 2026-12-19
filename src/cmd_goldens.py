"""Record cmd goldens from CPython 3.12 for units/fpc/Cmd.

Run with CPython 3.12 (python3.12 -I src/cmd_goldens.py). Each case is
a JSON object and the expected text is what CPython writes to stdout.

- {"k": "col", "l": [...], "w": n}: Cmd.columnize(list, displaywidth).
- {"k": "parse", "line": s, "sh": bool}: parseline(line) with or
  without a do_shell, written as JSON [cmd, arg, line] (null for None).
- {"k": "names", "cmds": [...], "t": text}: completenames(text).
- {"k": "loop", ...}: cmdloop() over a scripted stdin with commands
  drawn from a fixed pool (each writes "name[arg]" and stops on the
  arg "stop"; quit and EOF always stop), docstrings, help_ topics,
  prompt, intro, ruler, doc_leader, headers and nohelp.
"""

import cmd
import io
import json
import os
import random
import sys

assert sys.version_info[:2] == (3, 12), sys.version

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..",
                   "units", "fpc", "Cmd", "cmd_goldens.inc")

rnd = random.Random(20261219)

POOL = ["greet", "add", "quit", "EOF", "shell", "x_y", "a1",
        "longer_command_name", "z"]
WORDS = ["greet", "add", "quit", "x_y", "a1", "z", "zz", "help", "hel",
         "longer_command_name", "unknown", "?", "!", "-", "stop", "1",
         "caf\u00e9", "\u65e5\u672c", "a-b", "x.y", "%s", "%d"]
SPACES = ["", " ", "  ", "\t", "\x0c", "\x0b", "\x1c", "\x1f", "\xa0",
          "\u3000", "\x00", "\x07"]


def rand_line():
    k = rnd.random()
    if k < 0.08:
        return ""
    parts = []
    for _ in range(rnd.randint(1, 4)):
        parts.append(rnd.choice(SPACES))
        parts.append(rnd.choice(WORDS))
    parts.append(rnd.choice(SPACES))
    s = "".join(parts)
    if rnd.random() < 0.15:
        s = rnd.choice(["?", "!", "?help", "? greet", "!ls -l", "help ",
                        "help greet", "help help", "help zz"]) + rnd.choice(SPACES)
    return s


def make_class(cmds, docs, topics):
    ns = {}
    for name in cmds:
        def make(name):
            def f(self, arg):
                self.stdout.write("%s[%s]\n" % (name, arg))
                return arg == "stop" or name in ("quit", "EOF")
            f.__doc__ = docs.get(name) or None
            return f
        ns["do_" + name] = make(name)
    for name, text in topics.items():
        def make_help(text):
            def h(self):
                self.stdout.write(text)
            return h
        ns["help_" + name] = make_help(text)
    return type("C", (cmd.Cmd,), ns)


def loop_case():
    cmds = sorted(set(rnd.sample(POOL, rnd.randint(1, len(POOL)))) | {"quit"})
    docs = {}
    for c in cmds:
        if rnd.random() < 0.5:
            docs[c] = rnd.choice(["Greet someone.", "Add numbers.",
                                  "Leave.", "A multi\nline doc.",
                                  "caf\u00e9 doc"])
    topics = {}
    for t in rnd.sample(["greet", "add", "topic", "misc", "z", "caf\u00e9",
                         "x_y"], rnd.randint(0, 4)):
        topics[t] = rnd.choice(["Help on %s.\n" % t, "", "no newline",
                                "two\nlines\n"])
    settings = {
        "prompt": rnd.choice(["(Cmd) ", "> ", "", "\u00bb "]),
        "intro": rnd.choice([None, None, "Welcome!", "caf\u00e9 intro"]),
        "ruler": rnd.choice(["=", "=", "-", "", "~*"]),
        "doc_leader": rnd.choice(["", "", "Leader text."]),
        "doc_header": rnd.choice([cmd.Cmd.doc_header, "Docs:", "Ein\u00e9"]),
        "misc_header": rnd.choice([cmd.Cmd.misc_header, "Misc:"]),
        "undoc_header": rnd.choice([cmd.Cmd.undoc_header, "Undoc:"]),
        "nohelp": rnd.choice([cmd.Cmd.nohelp, "no help for %s!"]),
    }
    lines = [rand_line() for _ in range(rnd.randint(0, 10))]
    ends = rnd.choice(["\n", "\n", "\r\n", "\r\r\n"])
    text = "".join(line + ends for line in lines)
    if "EOF" not in cmds or rnd.random() < 0.5:
        text += "quit\n"
    elif rnd.random() < 0.5:
        text += "no newline at end"
    C = make_class(cmds, docs, topics)
    out = io.StringIO()
    c = C(stdin=io.StringIO(text), stdout=out)
    c.use_rawinput = False
    for k, v in settings.items():
        if k != "intro":
            setattr(c, k, v)
    if settings["intro"] is not None:
        c.intro = settings["intro"]
    c.cmdloop()
    case = {"k": "loop", "cmds": cmds, "docs": docs,
            "topics": [[k, v] for k, v in topics.items()],
            "in": text}
    case.update(settings)
    return case, out.getvalue()


def col_case():
    n = rnd.choice([0, 1, 2, 3, 5, 8, 13, 20, 40, rnd.randint(0, 80)])
    words = []
    for _ in range(n):
        w = "".join(rnd.choice("abcdefghij_\u00e9\u65e5")
                    for _ in range(rnd.choice([0, 1, 3, 5, 8, 12, rnd.randint(0, 30)])))
        words.append(w)
    width = rnd.choice([80, 79, 1, 10, 20, 40, rnd.randint(0, 120)])
    out = io.StringIO()
    c = cmd.Cmd(stdout=out)
    c.columnize(words, width)
    return {"k": "col", "l": words, "w": width}, out.getvalue()


def parse_case():
    line = rand_line()
    sh = rnd.random() < 0.5
    C = make_class(["shell"] if sh else [], {}, {})
    c = C(stdout=io.StringIO())
    return {"k": "parse", "line": line, "sh": sh}, json.dumps(list(c.parseline(line)))


def names_case():
    cmds = sorted(set(rnd.sample(POOL, rnd.randint(0, len(POOL)))))
    t = rnd.choice(["", "a", "g", "x", "q", "h", "E", "lo", "zz"])
    C = make_class(cmds, {}, {})
    c = C(stdout=io.StringIO())
    return {"k": "names", "cmds": cmds, "t": t}, json.dumps(c.completenames(t))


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
    for fn, n in ((loop_case, 900), (col_case, 700), (parse_case, 500),
                  (names_case, 200)):
        for _ in range(n):
            c, e = fn()
            cases.append(json.dumps(c, ensure_ascii=False))
            expected.append(e)
    lines = ["{ Generated by src/cmd_goldens.py from CPython %s; do not edit. }"
             % sys.version.split()[0],
             "const",
             "  CmdCaseCount = %d;" % len(cases),
             "  CmdCases: array[0..%d] of string = (" % (len(cases) - 1),
             ",\n".join("    " + lit(s) for s in cases),
             "  );",
             "  CmdExpected: array[0..%d] of string = (" % (len(cases) - 1),
             ",\n".join("    " + lit(s) for s in expected),
             "  );"]
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("%d cases -> %s" % (len(cases), OUT))


if __name__ == "__main__":
    main()
