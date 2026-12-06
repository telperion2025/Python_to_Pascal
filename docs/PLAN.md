# Project Plan

## Goal

Principally a **data-science-grade Pascal stack**: the portable heart of the
Python standard library, then our own infrastructure, working toward a
NumPy/Pandas-class stack in Pascal — in four dialect targets (FPC reference,
plus Lisa, Mac, and Turbo Pascal down-ports).

## Candidate assessment (scored 2026-12-06: usefulness × suitability)

| Priority | Python module | Pascal unit | Extent | Why |
| --- | --- | --- | --- | --- |
| 1 | statistics | Statistics | Full | the heart of the ask; pure Python |
| 1 | random | RandomX | Full | MT19937 core + distributions, bit-identical to CPython |
| 1 | heapq | Heap | Full | priority queues underpin sampling/scheduling; tiny |
| 1 | bisect | Bisect | Full | binary search; tiny |
| 2 | itertools | IterUtils | Full | iteration plumbing for everything downstream |
| 2 | functools | FunctUtils | Partial (reduce, partial, cmp_to_key) | key functions for sorting/grouping |
| 2 | json | Json | Partial (parse/dump core) | data interchange for tabular data |
| 2 | csv | Csv | Full | tabular I/O for the Pandas-class future |
| 3 | datetime (core) | DateTimeX | Partial (no tz database) | time series |
| 3 | collections | CollectionsX (+HashMap prereq) | Partial (Counter, deque, defaultdict) | needs HashMap unit first |
| 3 | fractions | Fractions (needs BigNum) | Full after BigNum | exact rational arithmetic |
| 3 | decimal | Decimal | Deferred | libmpdec port is a campaign of its own |
| 4 | textwrap, string | TextWrap, StringUtils | Partial | utility, not data science |

Off-limits: OS-bound, network, CPython-runtime-bound modules; `re` (a second
project; revisit last).

## Milestones

- **M0: Scaffold** (done 2026-12-06) - repo structure, doctrine, style guide,
  porting guide, template unit.
- **M1: First port end-to-end** - Statistics (translate `Lib/statistics.py`),
  proving the workflow incl. NOTICE.md.
- **M2: The numeric base** - Statistics, RandomX, Heap, Bisect shipped
  (the cheap data-science core).
- **M3: Golden-test harness** - `src/golddump`: Python 3 generates
  known-answer files; Pascal tests diff against them. RandomX should be
  bit-identical to CPython, making exact golden diffs possible.
- **M4: Iteration + interchange** - IterUtils, FunctUtils, Json, Csv.
- **M5: Data structures** - HashMap, then CollectionsX; BigNum, then Fractions.
- **M6: Time series base** - DateTimeX.
- **M7: Array/matrix infrastructure** - own Pascal ndarray-class unit
  (the NumPy-shaped keystone; not a Python port, our design).
- **M8: Down-ports begin** - first unit translated to each of lisa_, mac_,
  tp_ targets, proving the four-target flow.
- **M9+ (endgame)** - toward a NumPy/Pandas-class stack: ndarray + dataframe
  units, columnar ops, group-by, aggregation.

## Definition of done for a port

- [ ] Unit compiles warning-free in `{$mode objfpc}` + `{$H+}`
- [ ] Two layers respected: core portable, veneer FPC-only and logic-free
- [ ] Public API documented in header comments
- [ ] Known-answer tests pass, including edge cases (empty input, one element)
- [ ] Outputs cross-checked against CPython where feasible
- [ ] NOTICE.md entry added (attribution + change summary)
- [ ] PLAN.md queue updated
