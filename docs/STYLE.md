# Style Guide

## Compiler mode

Every unit begins with:

```pascal
{$mode objfpc}{$H+}
```

No OS-specific units in the interface section. Keep units pure.

## Naming

- Units: `PascalName`, no underscores, descriptive (IterUtils not itertools).
- Routines: `PascalCase` for public, lowercase for private helpers in implementation.
- Types: prefixed records (`TCounter`), classes (`TFoo`), enums (`TMonth`),
  with the bare name exported via a type alias where it reads better.
- Constants: `cDefaultFactor` or full-word consts in interface where public.

## Structure

One unit per Python module, laid out as:

```pascal
unit Foo;

{ Unit Foo - Pascal port of Python's foo module.
  Ported from documented behaviour; one-paragraph description here. }

{$mode objfpc}{$H+}

interface

// ---- Types ----
// ---- Public API ----

implementation

// ---- Private ----
// ---- Bodies ----

end.
```

## Idioms

- Prefer arrays + open array parameters over linked structures where possible.
- Use generics (`specialize`/`generic`) for containers; avoid COM-style interfaces.
- Exceptions: raise existing FPC exceptions (`EArgumentOutOfRangeException`, etc.).
  Do not invent exception hierarchies for a first pass.
- No goto, no typed-const-as-mutable-state tricks; initializers explicit.
- Strings are `AnsiString` (`{$H+}`); no short-string APIs in new units.

## Tests

- Each unit ships `test_<name>.pas`, a console program exiting non-zero on failure.
- Known-answer assertions with explicit expected values; no timing-dependent tests.
- Edge cases required: empty container, one element, boundary indexes.
