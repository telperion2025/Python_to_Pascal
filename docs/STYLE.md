# Style Guide

## FPC-first; conditional downport discipline

Primary target is modern Free Pascal. FPC-only ergonomic APIs need not obey
restrictions reserved for Lisa/Mac/Turbo downports. Faithful CPython-derived
cores remain faithful; original Pascal-ergonomic conveniences are documented
additions. **Downports are separate;** conditional rules in
`docs/ARCHITECTURE.md`, not FPC requirements.

## Compiler mode

Every FPC unit begins with:

```pascal
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface
```
(with unit header before `{$mode}`; keep header `{ ... }` closed). Use
`{$H+}` AnsiString. `{$MINFPCONSTPREC 64}` is mandatory: without it FPC
folds real constant expressions (e.g. `2.0/3.0`, `86400000000.0 * 1e9`)
at Single precision with no warning (verified on FPC 3.2.2, 2026-12-11;
found via ColorSys HLS goldens). Note a bare literal in a comparison
(`A = 0.4`) can still fold to Single - compare via a Double variable.
On x86-64 Linux a literal that is not exact in binary is used in Extended,
so `X * 0.01` can differ from CPython in the last bit (found via PdfWriter,
where 3480 * 0.01 gave 34.8): write `X * Double(0.01)`.
Warning-free + `-Cr -Co`. No OS-specific units in
interface/core data plane; backend units declare backend APIs separately.

### AArch64: managed-record temporaries

FPC 3.2.2 on AArch64 (Apple-silicon macOS, Linux arm64) can give two
parameters of one call the same temporary when both arguments are function
results of a managed record type (a record holding a string or dynamic
array, e.g. `TJsonValue`). A six-line program using no repo code shows it
(2026-12-15): `Show(Mk(1), Mk(2))` prints `1 1 SAME` on ubuntu-24.04-arm and
`1 2 distinct` on x86_64. In the PyOperator test, Linux arm64 computed
`[1]+[2]` as `[1,1]`, and macOS crashed with an access violation (the shared
temporary is finalized twice). Not every such call misbehaves and the exact
trigger is not pinned down, so treat the pattern as unsafe on AArch64.
x86_64 is unaffected. Build such arguments in local
variables first:

```pascal
A := Json.JsonArray([Json.JsonInt(1)]);
B := Json.JsonArray([Json.JsonInt(2)]);
R := PyOperator.OpAdd(A, B);   { not OpAdd(JsonArray(..), JsonArray(..)) }
```

Declaring the parameters `const` avoids it too: the Tkinter test on arm64 had
the wrong second value only where both were passed by value (2026-12-23). So
pass managed records as `const` in new units.

No short-string APIs in new FPC units. FPC can use Unicode/AnsiString,
classes, generics, exceptions, overloads, operators, defaults, dynamic
arrays, procedural types. `RTTI` only where justified. Use FPC `SysUtils`,
`StrUtils`, `Math`, `Classes`, `Types`, etc. where appropriate. No goto;
initializers explicit; no typed-const-as-mutable-state.

## Naming

- Units `PascalName`, no underscores; `IterUtils` not `itertools`.
- Routines `PascalCase` public; lowercase private helpers.
- Types `TCounter`, `TFoo`, `TMonth`, `EFooError`, `IFoo`, `PFoo`; bare
  aliases where readability improves. Constants `cDefaultFactor` or
  full-word public constants. CPython `snake_case`→PascalCase when porting;
  other renames only documented.
- FPC prefix `mac_`, `tp_`, `lisa_` only on downports branch; FPC unprefixed.

## Calling library routines: unit name first

Call a routine of one of the library's units with the name of the unit in
front, `UnitName.Routine(...)` (approved by Andrew, 2026-12-23):

```pascal
uses
  SysUtils, Json, Statistics;

V := Json.JsonParse('[1, 2, 3]');
WriteLn(Json.PythonFloatRepr(Statistics.Mean(Data)));
```

Two units may have a routine of the same name. FPC reports no error: the
plain name means the one from the unit listed last in `uses`, so a change of
the order there can silently change which routine runs.

- The rule is for functions and procedures, also without parameters
  (`TablesText.TableCsvOptions`) and behind `@`.
- Not for methods, nor for routines of the program or unit itself or of the
  RTL (`SysUtils`, `Classes`, ...).
- Types and constants need the prefix only where names clash, as in
  `TkTtk.TLabel` against `Tkinter.TLabel`.
- The prefix is the unit that declares the routine: `TableFromCsv` is in
  `TablesText`, not `Tables`.
- The prefix cannot tell two units of the same name apart. That is why the
  port of base64 is called `Base64X`: FPC has a unit `Base64`.

`examples/` follows the rule. The library's own units, tests and benchmarks
from before it have not been converted.

## Structure

FPC unit skeleton:

```pascal
unit Foo;

{ Unit Foo - Pascal port of Python's foo module.
  Ported from documented behaviour; one-paragraph description here.
  Pascal-ergonomic additions and CPython deviations documented. }

{$mode objfpc}{$H+}

interface

{ ---- Types ---- }
{ ---- Public API ---- }

implementation

{ ---- Private helpers ---- }
{ ---- Bodies ---- }

end.
```

One FPC unit per Python module where practical. **Faithful portable core +
thin ergonomic FPC veneer** when intended for sharing/downporting; veneer
forwards only. FPC-only units can expose best FPC API. Public API +
documented gaps + source attribution in header; NOTICE + PLAN + COVERAGE
updated.

## API idioms

- Prefer arrays/open arrays where suitable; dynamic arrays + generic
  containers in FPC veneer; avoid COM interfaces unless needed.
- Choose `Result`, exceptions, output params, records, classes, overloads,
  iterator records, generic wrappers per FPC ergonomics + CPython fidelity;
  document trade-offs. Don't reduce FPC API to unselected old dialects.
- **Exceptions:** CPython-derived units raise project `E*Error` exceptions at
  entry points, mark raise sites for possible downport error codes; don't
  silently swallow. Pascal-only units may choose `Result`, exception, or
  output-param convention if documented. Portable cores isolate exceptions;
  FPC veneer cannot hide CPython-derived errors.
- Strings inside portable algorithms avoid AnsiString-only semantics; FPC
  APIs can use AnsiString/Unicode appropriately.
- Conditional downports replace exceptions with error codes, generics/RTTI
  with monomorphic routines, dynamic arrays/short-string bounds as
  documented, procedural types in TP with kind enums.

## Tests

- Every unit ships `test_<name>.pas`, console, exits non-zero on failure.
- Known-answer assertions + real CPython 3.12 goldens; don't invent.
- Empty, singleton, boundary, invalid, round-trip cases; no timing-dependent
  correctness tests. New FPC units don't require new `lisa_`/`mac_`/`tp_`
  (those live on the `downports` branch).
- **Performance benchmarks separate**, reproducible; baselines + hardware +
  build mode + workload + timing + memory. No blanket speed claims.
- Never weaken a test; correct only proven-wrong expectations, document why.
