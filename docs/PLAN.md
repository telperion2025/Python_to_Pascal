# Project Plan

## Goal

Give Free Pascal a Python-grade standard library of portable utility units,
ported module by module, each with tests.

## Selection criteria (what makes a module worth porting)

1. Broad day-to-day utility (it should come up in real programs).
2. Portable core: the module's value is in pure logic, not OS or network plumbing.
3. Maps cleanly to Pascal (records, arrays, plain functions) without fighting the language.
4. Not already covered by FPC's RTL (e.g. basic `Math` exists; `statistics` does not).

## Porting queue (draft order)

| Priority | Python module | Pascal unit | Notes |
| --- | --- | --- | --- |
| 1 | itertools | IterUtils | iterator records / for-in support |
| 1 | functools.partial, reduce | FunctUtils | function/proc-of-object patterns |
| 2 | statistics | Statistics | mean, median, stdev, quantiles |
| 2 | collections.Counter, deque | CollectionsX | generics-based |
| 3 | datetime (core) | DateTimeX | date/timedelta arithmetic |
| 3 | random (core distributions) | RandomX | seeded LCG/Mersenne, own implementation |
| 4 | heapq | Heap | generic binary heap |
| 4 | bisect | Bisect | binary search on arrays |
| 5 | string helpers | StringUtils | Templates, formatting helpers |
| 5 | textwrap | TextWrap | indentation-aware wrapping |

Off-limits for now: anything whose value is CPython runtime integration
(`ctypes`, `inspect`, `asyncio`), OS-bound modules, and network stacks.

## Milestones

- **M0: Scaffold** (done) - repo structure, style guide, porting guide, template unit.
- **M1: First port end-to-end** - itertools (IterUtils) with tests, proving the workflow.
- **M2: Three units shipped** - IterUtils, FunctUtils, Statistics.
- **M3: Golden tests** - harness that generates known-answer tests by running
  Python 3 on the host and diffing against Pascal output.
- **M4: Packaging** - single umbrella `PyUnits` unit, build script, fpcunit integration.

## Definition of done for a port

- [ ] Unit compiles warning-free in `{$mode objfpc}` + `{$H+}`
- [ ] Public API documented in header comments
- [ ] Known-answer tests pass, including edge cases (empty input, single element)
- [ ] Where feasible, outputs cross-checked against CPython behaviour
- [ ] PLAN.md status table updated
