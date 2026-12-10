# How to Port a Python Module

## FPC-first; downports separate

One rule for FPC: **translate source + provide honest FPC adaptations.**
Whether CPython implements a module in Python (`Lib/<module>.py`) or C
(`Modules/...`), find implementing file + documented behavior. Preserve
structure/names/control flow where practical. Port as much functionality as
practical; don't trim because FPC ships something similar unless explicitly
documented. `docs/FPC-COVERAGE.md` tracks `full`, `subset`, `missing`,
`RTL already`, `needs backend`, `out of scope`; `RTL already` and `full`
require verification; conservative default is `subset` + documented gaps.

FPC ergonomics are a separate layer, not a substitute for faithful coverage:
idiomatic FPC conveniences can be added if separately documented. Original
Pascal-only APIs are allowed; don't claim CPython source for them. Scope
discipline: implement requested module/functions, document deferred work,
don't silently expand or rename. Deviations from CPython source structure,
documented-behavior fills, runtime-magic/object-model adaptations,
Pascal-ergonomic additions: unit header + `NOTICE.md`.

**Downports (Lisa/Mac/Turbo + dialect variants) are a separate development
branch.** They are not required for FPC porting. On that branch, port only
FPC portable core, discard FPC veneer, apply bounded dialect deviations,
and add per-dialect NOTICE rows + tests. Conditional rules: no RTTI/
generics in core; no AnsiString-only assumptions; no OS-specific data
plane; error-code replacements for exceptions; kind enums instead of
function pointers in TP; fixed arrays/short strings; run Lisa lint; verify
on real toolchain where available. FPC need not satisfy old-dialect API
restrictions.

## Steps

1. **FPC coverage check.** Consult `docs/FPC-COVERAGE.md`, FPC RTL/FCL,
   `NOTICE.md`, `docs/PLAN.md`. Identify missing vs subset vs already-
   shipped; choose broadly useful, testable next tranche. Regenerate
   `python3 src/fpc_coverage.py` when adding a module, then review diff.
2. **Get CPython 3.12 source + spec.** CPython pinned branch 3.12 SHA
   `40533a4`. Signatures, edge cases, exceptions, iteration/order
   guarantees, exact messages where feasible; docstring examples make
   known-answer tests. Local interpreter may be 3.14; **CPython 3.12
   semantics + real CPython 3.12 output win.**
3. **Design FPC API.** Records/classes/plain functions; generics only in
   FPC veneer; AnsiString/Unicode; optional args→overloads/explicit variants;
   out-params/iterator records where appropriate. Faithful core API separate
   from ergonomic veneer when downportability matters; veneer forwards only.
   Check FPC naming + unit-name collision rules in `docs/STYLE.md` +
   `HANDOVER.md`.
4. **Translate.** `cp -r units/_template units/fpc/<NewUnit>` (or existing
   exemplar `units/fpc/Statistics/`). Work source top-down; fill unmappable
   spots from documented behavior. Check RTL before reimplementing; port
   anyway when Python-accurate semantics + downportability require it.
   Portable-core restrictions are optional unless downports sharing applies.
5. **Implement against FPC RTL.** Use `Math`, `SysUtils`, `StrUtils`,
   `Classes`, `Types`, etc. where source fidelity +
   portability permit; no OS-specific units in data-plane. Build sibling
   dependencies with `-Fu`. SysUtils availability doesn't imply API match.
6. **Test correctness.** Console `test_<Name>.pas`, exit non-zero on
   failure. Known-answer + empty + one + boundary + invalid + round trip.
   Goldens from actual CPython 3.12, never invented. Cross-check randomized
   cases + CPython 3.12 messages/ordering where feasible. Build/run normal
   **and `-Cr -Co`**; full FPC suite; full `run_all_suites.sh` before
   pushing (dialect suites run on the downports branch). Never weaken tests;
   correct a test only when its expectation about documented semantics is
   proven wrong, document why. Lisa not required on FPC branch.
7. **Test performance if claiming it.** Committed/reproducible benchmark;
   baseline CPython pure Python + NumPy/Pandas/C extensions where relevant;
   FPC build `-O3`, checked vs unchecked; timing/memory/startup; hardware;
   workload; no blanket speed claims.
8. **Checklist + docs.** PLAN FPC definition-of-done; NOTICE attribution +
   change summary + documented deviations + original Pascal additions;
   PLAN status + coverage; unit header public API + downport seams if any;
   HANDOVER if operational. FPC work doesn't require NOTICE per-dialect
   rows; on downports add them. Commit per unit on requested branch.
