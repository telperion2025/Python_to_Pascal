# src

Helper programs:

- **golddump.py** (M3, done 2026-12-06): evaluates golden expressions
  in CPython and prints Pascal-ready values. Usage:
  `python3 src/golddump.py src/goldens/<module>.txt` (format:
  `name ::= python.expression` per line) or `-e "expr"`. Namespace:
  statistics/st, math/m, bisect, heapq, random, struct, array.
  Copy outputs into the unit's `test_<Name>.pas` expected arguments.
- **goldens/**: golden expression files per ported module
  (statistics.txt so far; add others as their tests are regenerated).
