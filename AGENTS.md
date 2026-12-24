# AGENTS.md — Working contract for coding agents (OpenCode etc.)

## Doctrine

This repo ports as much Python standard-library functionality as practical to
**modern Free Pascal (FPC)**. The goal is to revive Pascal as a serious,
capable language, not merely to reproduce narrow snippets. Primary value is:

1. breadth and correctness of FPC modules;
2. Python-compatible portable cores;
3. idiomatic FPC-only veneers and convenience APIs;
4. measured speed/memory/startup advantages, without claiming universal
   superiority over Python, NumPy, C extensions, or specialized Pascal
   libraries.

FPC is the first and primary target. **Lisa / Macintosh Pascal (`lisa_`,
`mac_`) and Turbo Pascal (`tp_`) down-ports live on the `downports` branch**
(removed from `main` 2026-12-10; branch tip preserves them), not a per-unit
or per-port gate for FPC work. On that branch, preserve the historical layout
(`units/fpc`, `units/lisa_pascal`, `units/mac_pascal`, `units/turbo_pascal`;
prefix rules in `docs/ARCHITECTURE.md` on that branch), add NOTICE rows per
dialect, and verify dialects explicitly. FPC-only additions do not need
dialect down-ports. Do not let portable-core restrictions for old dialects
dominate idiomatic FPC APIs; keep those restrictions in down-portable cores
on the downports branch.

Consult `docs/FPC-COVERAGE.md` for CPython 3.12 stdlib coverage and
`docs/PLAN.md` for queue/status. Regenerate coverage with
`python3 src/fpc_coverage.py`. Classify `full`, `subset`, `missing`,
`RTL already`, `needs backend`, `out of scope`; verify `RTL already` and
`full`, and prefer breadth + useful coverage over finishing downports.

## FPC coverage inventory

For each FPC unit added, compare CPython source, documented behaviour, FPC
RTL/FCL equivalents, implemented API, tested API, documented gaps, and
backend needs. Conservative status is `subset`, never silently `full`.
Original Pascal-ergonomic additions must be documented as such; they are not
false claims of CPython API.

## Your task shape

Usually: **Translate Lib/<module>.py into units/fpc/<Name>/ following the
Statistics exemplar; all tests must pass; do not deviate from source
structure.** FPC ports may add a thin idiomatic veneer only when it contains
no logic; Python-compatible core remains faithful. FPC-first scope discipline
still applies unless the task explicitly asks for FPC-ergonomic additions.

Steps:

1. Read `docs/PORTING.md`, `docs/STYLE.md`, `docs/ARCHITECTURE.md`, and the
   exemplar in `units/fpc/Statistics/` before writing anything.
2. Fetch the named CPython source file (branch 3.12) and translate it as
   closely as the language allows: keep structure, names and control flow.
   Where a direct translation does not map (runtime magic, object model),
   documented behaviour is authoritative — and every deviation MUST be noted
   in the unit header and `NOTICE.md`.
3. Write `units/fpc/<Name>/<Name>.pas` + `test_<Name>.pas`. Golden values
   must come from REAL Python 3.12 output (run it; do not invent values).
4. Build/run `fpc <Name>.pas && fpc test_<Name>.pas && ./test_<Name>`.
   Runner exits 0. Never weaken a test; fix the unit. Run normal + `-Cr -Co`
   and the FPC suite; run full `.github/scripts/run_all_suites.sh` (plain +
   checked) before pushing. (On the downports branch: also run the dialect
   suites and `python3 src/lisa_lint.py units/lisa_pascal`.)
5. Update `NOTICE.md` (attribution + change summary; per-dialect rows only
   for dialect versions added on the downports branch), `docs/PLAN.md`, and
   `docs/FPC-COVERAGE.md`. Performance claims require committed or documented
   benchmark methodology + baseline.
6. Keep per-unit NOTICE accuracy over summaries. Direct pushes to main are
   authorized (Andrew, 2026-12-06; see HANDOVER §6.7); do not squash/rebase
   pushed history. CI runs existing FPC/tp/mac/Lisa checks + lint.

## Hard rules

- **Faithful source translation for CPython-derived cores.** No improvements
  beyond task, renaming only documented snake_case→PascalCase, no algorithm
  substitutions without source justification + header + NOTICE. Pascal-
  ergonomic veneer additions are allowed only when separately documented;
  they never disguise incomplete CPython coverage.
- **FPC-first.** No dialect downport is required for FPC completion. On
  downports branch, portable core only in shared cores; FPC-isms belong in
  FPC veneer, not portable sections. If a unit has a veneer, it has no logic.
- **FPC veneer.** FPC-only layers may use generics, RTTI only where justified,
  AnsiString/Unicode, classes, exceptions, overloads, operators, iterators.
  Don't reduce FPC APIs merely to keep unselected downports simple.
- **Core discipline for downportable units:** no generics/RTTI in core; no
  AnsiString-only assumptions inside algorithms; plain records + arrays;
  pointers where needed; no OS-specific units in data plane. Networking uses
  backend seams in `docs/ARCHITECTURE.md`. Core-only FPC units are valid.
- **No OS-specific units in data-plane code.** Real transports / hardware
  backends are separate backend units; core never depends on which wire,
  process, filesystem, or OS is used.
- **Tests known-answer**; empty, singleton, boundary cases; CPython goldens
  cite actual Python 3.12 output; no timing-dependent tests. Performance
  benchmarks are separate, explicit, reproducible, and not correctness tests.
- **Exceptions at entry points** in FPC; project-specific `E*Error` exceptions
  (e.g. `EStatisticsError`); mark raise sites where downports can substitute
  error codes. Portable cores isolate exceptions to entry points. FPC veneer
  may expose richer exception/result ergonomics but cannot silently swallow
  CPython-derived core errors.
- **Unit name first.** Call routines of the library's units as
  `UnitName.Routine(...)` in new code, examples and documentation; see
  `docs/STYLE.md`, "Calling library routines".
- **Scope discipline.** Translate requested CPython functions; don't invent
  Python API. Deferred CPython functionality is a documented gap. Original
  FPC-ergonomic conveniences must be documented as additions. Never silently
  omit scope.
- **Downports branch only.** Dialect dirs (`lisa_`/`mac_`/`tp_`) live on
  `downports`, not `main`; `lisa_` sources there stay in the Clascal-era
  subset (`src/lisa_lint.py` there). Don't re-add dialect dirs to main.

## Current unit status

- **FPC:** 40 ported units + PyTypes infrastructure (41 runners), suites
  green (plain + checked CI jobs). Dialect down-ports are on `downports`.
  Shared array types live in `PyTypes`. Re-measure; don't trust summaries.
- `units/fpc/Statistics/` — M1 exemplar. Goldens from CPython 3.12.
  NormalDist + Spearman `cmRanked` implemented; scope per NOTICE. FPC 3.2.2
  warning-free + tested. Trust `NOTICE.md` over other summaries.

## Definition of done (FPC-first; PLAN.md)

- Compiles warning-free `{$mode objfpc}` + `{$H+}`; `-Cr -Co`
- FPC public API documented; layers respected; ergonomic FPC veneer separate
  from faithful portable core; backend seams documented
- Known-answer tests + edge cases + CPython cross-check; no weakened tests
- NOTICE.md + PLAN.md + FPC-COVERAGE.md updated; per-unit gaps documented
- Performance claims measured, if made
- Dialect checklist applies on downports branch, not as FPC gate
