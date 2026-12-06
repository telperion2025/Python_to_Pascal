# How to Port a Python Module

1. **Read the spec, not the source.** Start with the Python docs for the module
   and write down the exact observable behaviour: signatures, edge cases,
   exceptions raised, iteration order guarantees. Only consult CPython source when
   the docs are ambiguous, and treat it as a reference for behaviour, not code to copy.

2. **Design the Pascal API first.** Write the unit's interface section as if the
   functionality had been born in Pascal. Decide:
   - records vs classes vs plain functions,
   - generics or monomorphic,
   - what Python runtime magic (duck typing, generators, optional args) becomes
     in Pascal (overloads, out-parameters, iterator records).

3. **Copy the template.** `cp -r units/_template units/<NewUnit>` and fill in.

4. **Implement against the RTL.** Use FPC's existing Math, SysUtils, Types;
   do not reimplement what the RTL already provides.

5. **Write the tests first where it helps.** Known-answer cases copied from
   Python REPL sessions make the best regression tests.

6. **Check the checklist** in PLAN.md ("Definition of done"), then update the
   PLAN.md queue table.

## Down-level doctrine

Units are written in a portable subset (no ansistring-only semantics in
algorithms, no RTTI, no exceptions in hot inner loops) so that the same source
is a plausible starting point for down-level targets (Turbo-era, Lisa-era Pascal)
later. Where a modern-only feature is unavoidable (generics, exceptions), isolate
it behind the smallest possible surface so a down-level port can substitute.
