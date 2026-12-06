# How to Port a Python Module

First, classify the module:

**Case A: pure Python** (e.g. `functools`'s Python parts, `textwrap`,
`string`, `statistics`). Translate the Python source directly into Pascal —
as directly as the language allows. Keep structure, names and control flow
close to the original so future Python changes are easy to track. This is a
derivative work of PSF-licensed code: add the unit header note and register the
unit in NOTICE.md.

**Case B: implemented in C** (e.g. `itertools`, `collections` deque/Counter
kernels, `heapq`, `bisect`, `random`, `datetime`, `statistics`'s C paths).
Do not read or translate the C. Implement the documented behaviour from scratch
in idiomatic Pascal: the Python docs (and docstring examples) are the spec.
Cite the docs in the unit header; no PSF attribution needed for the code.

Then, either case:

1. **Read the spec.** Write down signatures, edge cases, exceptions, iteration
   order guarantees. Docstring examples make the best known-answer tests.
2. **Design the Pascal API.** Decide records vs classes vs plain functions,
   generics or monomorphic, and what Python runtime magic (duck typing,
   generators, optional args) becomes in Pascal (overloads, out-parameters,
   iterator records).
3. **Copy the template.** `cp -r units/_template units/<NewUnit>` and fill in.
4. **Implement against the RTL.** Use FPC's existing Math, SysUtils, Types;
   do not reimplement what the RTL already provides.
5. **Test.** Known-answer cases, edge cases (empty container, one element,
   boundary indexes), exit non-zero on failure.
6. **Check the checklist** in PLAN.md ("Definition of done"), then update the
   PLAN.md queue table and NOTICE.md (Case A only).

## Down-level doctrine

Keep algorithms in a portable subset (no RTTI, no ansistring-only semantics in
algorithms, exceptions isolated) so the same source is a plausible starting
point for down-level targets (Turbo-era, Lisa-era Pascal) later.
