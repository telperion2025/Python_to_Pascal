# AGENTS.md — Working contract for coding agents (OpenCode etc.)

This repo ports Python standard-library functionality to Pascal, in four
dialect targets, principally toward a data-science-grade stack. If you are an
automated agent working here, follow this contract exactly.

## Your task shape

You are usually given one line like:

    Translate Lib/<module>.py into units/fpc/<Name>/ following the
    Statistics exemplar; all tests must pass; do not deviate from source
    structure.

Steps:

1. Read `docs/PORTING.md`, `docs/STYLE.md`, `docs/ARCHITECTURE.md`, and the
   exemplar in `units/fpc/Statistics/` before writing anything.
2. Fetch the named CPython source file (branch 3.12) and translate it as
   closely as the language allows: keep structure, names and control flow.
   Where a direct translation does not map (runtime magic, object model),
   the module's documented behaviour is the authority — and every such
   deviation MUST be noted in the unit header and in NOTICE.md.
3. Write `units/fpc/<Name>/<Name>.pas` + `test_<Name>.pas`. Golden values
   must come from REAL Python 3 output (run it; do not invent values).
4. Build and run: `fpc <Name>.pas && fpc test_<Name>.pas && ./test_<Name>`.
   The runner must exit 0. Do not weaken a test to make it pass; fix the unit.
5. Update `NOTICE.md` (attribution + change summary) and the `docs/PLAN.md`
   queue. Direct pushes to main are authorized (Andrew, 2026-12-06; see
   HANDOVER.md section 6.7) — do not squash or rebase pushed history. CI
   (GitHub Actions) runs the full FPC/tp/mac suites and the Lisa lint on
   every push and is the enforcement gate.

## Hard rules

- **Do not deviate from the source's structure.** No "improvements", no
  renaming beyond the documented name mapping (snake_case → PascalCase),
  no algorithm substitutions unless the module docs justify it — and then
  only with a header note + NOTICE.md entry.
- **Portable core only**: no generics, no RTTI, no FPC-isms inside core
  sections. If the unit has a veneer section, it contains no logic.
  (`Statistics` v0.1 is core-only; that is a valid shape.)
- **No OS-specific units** in data-plane code. Networking units use the
  backend seam described in ARCHITECTURE.md.
- **Tests are known-answer.** Edge cases required: empty input, one
  element, boundary indexes. Golden numbers cite the Python that produced
  them.
- **Exceptions**: raise `EStatisticsError`-style project exceptions at entry
  points; mark raise sites so down-ports can substitute error codes.
- **Scope discipline**: translate exactly the functions in the task. Do not
  add functions the Python module does not have. Deferred functionality
  goes in the unit header as a documented gap, never silently.
- **lisa_ sources** must stay inside the Clascal-era subset contract; run
  `python3 src/lisa_lint.py units/lisa_pascal` before pushing (CI enforces
  it).

## Current unit status

- `units/fpc/Statistics/` — M1 exemplar (float-only v0.1; NormalDist and
  Spearman correlation deferred with documented reasons). Written with
  golden values from CPython 3.12. **Compiled and tested green 2026-12-06**
  (FPC 3.2.2, warning-free, 47/47 tests pass) after fixing an unterminated
  header comment, two `DX, DY` initialized declarations, and the `FSum`
  compaction loop (see NOTICE.md). FPC 3.2.2 is installed natively on
  this Mac at `~/fpc` (official dmg payload, extracted admin-free;
  `~/.local/bin/fpc`, `~/.fpc.cfg -> ~/fpc/etc/fpc.cfg`) — see README
  "Building". See HANDOVER.md for the current all-units state; trust
  NOTICE.md over any summary when they diverge.

## Definition of done (from PLAN.md)

- Compiles warning-free in `{$mode objfpc}` + `{$H+}`
- Layers respected; down-port seams documented in the header
- Public API documented
- Known-answer tests pass, edge cases included
- NOTICE.md + PLAN.md updated
