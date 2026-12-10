# src

Helper programs:

- **fpc_coverage.py**: generate `docs/FPC-COVERAGE.md`, CPython 3.12
  stdlib vs FPC repo + shipped FPC RTL/FCL inventory; review diffs after
  regenerating. Classifications are conservative planning labels.
- **lisa_lint.py**: check `lisa_` sources against Clascal-era subset;
  downports branch / shared Lisa changes.
- **golddump.py** (M3, done 2026-12-06): evaluates golden expressions
  in CPython and prints Pascal-ready values. Usage:
  `python3 src/golddump.py src/goldens/<module>.txt` (format:
  `name ::= python.expression` per line) or `-e "expr"`. Namespace:
  statistics/st, math/m, bisect, heapq, random, struct, array.
  Copy outputs into the unit's `test_<Name>.pas` expected arguments.
- **goldens/**: golden expression files per ported module
  (statistics, decimal, fractions, json, base64, textwrap so far;
  namespaces in golddump.py: statistics/math/bisect/heapq/random/
  struct/array/base64/decimal/fractions/json/textwrap; add others as
  their tests are regenerated, and spot-check regenerated values
  against the embedded test expectations).
