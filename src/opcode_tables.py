#!/usr/bin/env python3
"""Write units/fpc/Opcode/opcode_tables.inc from Python's own opcode module.

Run with CPython 3.12 from the root of the repository:
    python3 src/opcode_tables.py
"""
import opcode
import os

OUT = os.path.join("units", "fpc", "Opcode", "opcode_tables.inc")


def wrap(items, indent="    "):
    """The items with commas, in lines of at most 78 characters."""
    lines, line = [], indent
    for i, item in enumerate(items):
        text = item + ("," if i < len(items) - 1 else "")
        if len(line) + len(text) + 1 > 78 and line.strip():
            lines.append(line.rstrip())
            line = indent
        line += text + " "
    lines.append(line.rstrip())
    return "\n".join(lines)


def main():
    top = opcode.MAX_PSEUDO_OPCODE
    names = {number: name for name, number in opcode.opmap.items()}
    out = ["{ made by src/opcode_tables.py from CPython 3.12's opcode module;",
           "  do not edit }", "", "const"]
    for name, number in opcode.opmap.items():
        out.append(f"  op{name} = {number};")
    out.append("")
    out.append("  OpNames: array[0..MAX_PSEUDO_OPCODE] of string = (")
    out.append(wrap([f"'{opcode.opname[i]}'" if i < len(opcode.opname)
                     else f"'{names.get(i, '<%d>' % i)}'"
                     for i in range(top + 1)]) + ");")
    flags = [("ofArg", opcode.hasarg), ("ofConst", opcode.hasconst),
             ("ofName", opcode.hasname), ("ofJRel", opcode.hasjrel),
             ("ofJAbs", opcode.hasjabs), ("ofLocal", opcode.haslocal),
             ("ofCompare", opcode.hascompare), ("ofFree", opcode.hasfree),
             ("ofExc", opcode.hasexc)]
    out.append("")
    out.append("  OpFlags: array[0..MAX_PSEUDO_OPCODE] of TOpFlags = (")
    out.append(wrap(["[" + ", ".join(n for n, s in flags if i in s) + "]"
                     for i in range(top + 1)]) + ");")
    out.append("")
    out.append("  { _inline_cache_entries }")
    out.append("  OpCaches: array[0..255] of Byte = (")
    out.append(wrap([str(n) for n in opcode._inline_cache_entries]) + ");")
    nb = opcode._nb_ops
    out.append("")
    out.append("  { _nb_ops: what BINARY_OP does, by its argument }")
    out.append(f"  NbOpNames: array[0..{len(nb) - 1}] of string = (")
    out.append(wrap([f"'{a}'" for a, b in nb]) + ");")
    out.append(f"  NbOpSymbols: array[0..{len(nb) - 1}] of string = (")
    out.append(wrap([f"'{b}'" for a, b in nb]) + ");")
    for i, name in enumerate(a for a, b in nb):
        out.append(f"  {name} = {i};")
    for which, descs in ((1, opcode._intrinsic_1_descs),
                         (2, opcode._intrinsic_2_descs)):
        out.append("")
        out.append(f"  {{ _intrinsic_{which}_descs }}")
        out.append(f"  Intrinsic{which}Names: array[0..{len(descs) - 1}] "
                   "of string = (")
        out.append(wrap([f"'{d}'" for d in descs]) + ");")
        for i, name in enumerate(descs):
            out.append(f"  {name} = {i};")
    for title, table in (
            ("Specializations",
             {k: " ".join(v) for k, v in opcode._specializations.items()}),
            ("CacheFormats",
             {k: " ".join(f"{n}:{c}" for n, c in v.items())
              for k, v in opcode._cache_format.items()})):
        out.append("")
        out.append(f"  {title}Table: array[0..{len(table) - 1}] of string = (")
        rows = []
        for k, v in table.items():
            words = (k + "=" + v).split(" ")
            row, line = [], "    '"
            for i, word in enumerate(words):
                text = word + (" " if i < len(words) - 1 else "")
                if len(line) + len(text) > 72:
                    row.append(line + "' +")
                    line = "      '"
                line += text
            row.append(line + "'")
            rows.append("\n".join(row))
        out.append(",\n".join(rows) + ");")
    with open(OUT, "w", newline="\n") as f:
        f.write("\n".join(out) + "\n")


main()
