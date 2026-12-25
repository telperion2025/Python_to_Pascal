#!/usr/bin/env python3
"""DOT written by graphviz 0.21, for units/fpc/Graphviz.

Writes units/fpc/Graphviz/graphviz_goldens.inc.
Run: python3 src/graphviz_goldens.py
"""
import warnings
from pathlib import Path

import graphviz
from graphviz.quoting import quote, quote_edge

OUT = (Path(__file__).resolve().parents[1]
       / "units/fpc/Graphviz/graphviz_goldens.inc")
warnings.simplefilter("ignore")
rows = []


def add(kind, *fields):
    rows.append(" ".join([kind] + ["x" + f.encode().hex() for f in fields]))


TEXTS = ["", "spam", "spam spam", "-4.2", ".42", "42.", "4.2.1", "-", ".",
         "1a", "a1", "_", "r6-edge", "<<b>x</b>>", "<>", "<", ">", "a<b>",
         '"', '\\"', '\\\\"', '\\\\\\"', "\\", "a\\nb", "\\l", "Node", "EDGE",
         "strict", "caf\u00e9", "a\nb", "a:b", 'say "hi"', "-x", "<a\n>"]
for text in TEXTS:
    add("quote", text, quote(text), quote(graphviz.nohtml(text)),
        quote(graphviz.escape(text)))
for text in ["spam", "spam spam:eggs eggs", "spam:eggs:s", "spam:", ":x",
             "a:b:", "a:b:c:d", "Gi0/1:p-1:n", ""]:
    add("edge", text, quote_edge(text))

g = graphviz.Digraph(comment="My Network")
for name in ("core", "distribution", "access1", "access2"):
    g.node(name)
g.edge("core", "distribution")
g.edge("distribution", "access1")
g.edge("distribution", "access2")
add("network", g.source)

g = graphviz.Graph("cluster test", strict=True)
g.attr("node", shape="box")
g.attr("graph", _attributes=[("size", "50 30"), ("rankdir", "LR")])
g.attr(rank="same")
g.attr("edge", color="#ff0000")
g.node("a", "A label", _attributes=[("shape", "box"), ("fontsize", "10")])
g.node("b", _attributes=[("label", "")])
g.edge("a:p:n", "b", "2x10G", _attributes=[("style", "dashed")])
g.edges([("a", "b"), ("b", "r6-edge")])
s = graphviz.Graph("cluster_0", comment="inside")
s.node("c", graphviz.nohtml("<c>"))
g.subgraph(s)
s = graphviz.Graph()
s.attr(rank="same")
s.node("d")
g.subgraph(s)
add("all", g.source)

with OUT.open("w", newline="\n") as f:
    f.write("{ Recorded by src/graphviz_goldens.py from graphviz 0.21; do "
            "not edit. }\nconst\n  GOLDENS: array[0..%d] of string = (\n"
            % (len(rows) - 1))
    for i, row in enumerate(rows):
        parts = [row[j:j + 200] for j in range(0, len(row), 200)]
        f.write("    " + " +\n    ".join("'%s'" % p for p in parts)
                + (",\n" if i < len(rows) - 1 else ");\n"))
print(len(rows), "rows")
