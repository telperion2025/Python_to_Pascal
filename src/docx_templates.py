#!/usr/bin/env python3
"""The templates of python-docx 1.2.0, for units/fpc/WordX.

Writes units/fpc/WordX/word_templates.inc: the empty document that a new
document begins with, and the parts that a document gets when it needs them.

Run: python3 src/docx_templates.py (needs python-docx)
"""
import base64
from pathlib import Path

import docx

from pascal_literals import pas

FROM = Path(docx.__file__).parent / "templates"
OUT = Path(__file__).resolve().parents[1] / \
    "units/fpc/WordX/word_templates.inc"


def main():
    data = base64.b64encode((FROM / "default.docx").read_bytes()).decode()
    pieces = [data[i:i + 72] for i in range(0, len(data), 72)]
    out = ["{ Made by src/docx_templates.py from python-docx 1.2.0. }", "",
           "const",
           "  { default.docx, in base64 }",
           "  DEFAULT_DOCX: array[0..%d] of string[72] = (" %
           (len(pieces) - 1),
           ",\n".join("    '%s'" % p for p in pieces) + ");"]
    for name in ("comments", "footer", "header", "settings", "styles"):
        text = (FROM / ("default-%s.xml" % name)).read_text("utf-8")
        out += ["", "  DEFAULT_%s =" % name.upper(), "    %s;" % pas(text)]
    OUT.write_text("\n".join(out) + "\n")
    print(OUT.stat().st_size)


main()
