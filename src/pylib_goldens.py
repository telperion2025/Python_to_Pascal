#!/usr/bin/env python3
"""Makes units/fpc/PyEngine/pylib*_goldens.inc for the tests of PyLibRe,
PyLibSqlite3 and PyLibDecimal.

Each statement of src/pylib_cases/*.py is run by this Python, and what it
prints is written down beside it. The tests run the same statements in the
embedded Python and compare. decimal is Lib/_pydecimal.py, which DecimalX is a
translation of. The cases print only what CPython 3.12 and later agree on.
"""

import ast
import contextlib
import io
import pathlib
import sys
import warnings

sys.path = [p for p in sys.path
            if p and pathlib.Path(p).resolve() != pathlib.Path(__file__).resolve().parent]
import _pydecimal  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "units" / "fpc" / "PyEngine"


def pascal(text):
    """text as a Pascal string expression, in lines of at most 79 letters"""
    pieces, quoted = [], ""
    for c in text.encode():
        if 32 <= c < 127:
            quoted += "''" if c == 39 else chr(c)
            if len(quoted) >= 58:
                pieces.append("'" + quoted + "'")
                quoted = ""
        else:
            if quoted:
                pieces.append("'" + quoted + "'")
                quoted = ""
            pieces.append("#%d" % c)
    if quoted or not pieces:
        pieces.append("'" + quoted + "'")
    lines, line = [], ""
    for p in pieces:
        if line and len(line) + len(p) > 61:
            lines.append(line)
            line = ""
        line += p if line and (p[0] == "#" or line[-1] != "'") else (
            " + " + p if line else p)
    lines.append(line)
    return " +\n      ".join(lines)


def statements(source):
    """the statements at the left margin; those on one line together"""
    lines = source.split("\n")
    spans = []
    for node in ast.parse(source).body:
        if spans and node.lineno <= spans[-1][1]:
            spans[-1][1] = max(spans[-1][1], node.end_lineno)
        else:
            spans.append([node.lineno, node.end_lineno])
    return ["\n".join(lines[a - 1:b]) for a, b in spans]


def main():
    warnings.simplefilter("ignore")
    sys.modules["decimal"] = _pydecimal
    for name in ("re", "sqlite3", "decimal"):
        source = (ROOT / "src" / "pylib_cases" / (name + ".py")).read_text()
        space = {"__name__": "__main__"}
        cases = []
        for code in statements(source):
            out = io.StringIO()
            with contextlib.redirect_stdout(out):
                exec(code, space)
            cases.append("    (Code: %s;\n    Prints: %s)" % (
                pascal(code), pascal(out.getvalue())))
        path = OUT / ("pylib%s_goldens.inc" % name)
        path.write_text(
            "{ Made by src/pylib_goldens.py from src/pylib_cases/%s.py: do not\n"
            "  edit. }\n\nconst\n  cCases: array[0..%d] of record\n"
            "    Code, Prints: string;\n  end = (\n%s);\n" % (
                name, len(cases) - 1, ",\n".join(cases)))
        print(path.name, len(cases))


if __name__ == "__main__":
    main()
