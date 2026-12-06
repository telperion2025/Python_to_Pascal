# How to Port a Python Module

One rule: **translate the source**. Whether CPython implements the module in
Python (e.g. `textwrap`, `string`) or in C (e.g. `itertools`, `heapq`,
`bisect`, `random`, `datetime`, `statistics`), translate that source into
Pascal as directly as the language allows — keep structure, names and control
flow close to the original so future upstream changes are easy to track.
Where a direct translation does not map cleanly, the documented behaviour of
the module (Python docs + docstring examples) is the authority for filling the
gap.

Steps:

1. **Get the source.** Identify the implementing file in the CPython tree
   (`Lib/<module>.py` or `Modules/<module>module.c`).
2. **Read the spec.** Write down signatures, edge cases, exceptions, iteration
   order guarantees. Docstring examples make the best known-answer tests.
3. **Design the Pascal API.** Decide records vs classes vs plain functions,
   generics or monomorphic, and what Python runtime magic (duck typing,
   generators, optional args) becomes in Pascal (overloads, out-parameters,
   iterator records).
4. **Translate.** `cp -r units/_template units/<NewUnit>` and fill in, working
   through the source top-down. Fill unmappable spots from documented behaviour.
5. **Implement against the RTL.** Use FPC's existing Math, SysUtils, Types;
   do not reimplement what the RTL already provides.
6. **Test.** Known-answer cases, edge cases (empty container, one element,
   boundary indexes), exit non-zero on failure.
7. **Check the checklist** in PLAN.md ("Definition of done"), then update the
   PLAN.md queue table and NOTICE.md (attribution + change summary).

## Down-level doctrine

Keep algorithms in a portable subset (no RTTI, no ansistring-only semantics in
algorithms, exceptions isolated) so the same source is a plausible starting
point for down-level targets (Turbo-era, Lisa-era Pascal) later.
