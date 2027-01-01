# PyVm: a virtual machine for Python 3.12 bytecode in Pascal

`units/fpc/PyVm` runs the code objects that `PyCompiler` makes. It gives the
ports that need running Python code (`code`, `importlib`, `zipimport`,
`dataclasses`, `abc`, `copy`, `typing`, `inspect` and others) a real
interpreter. The model is CPython v3.12.13: each unit is a translation of the
C files named in its header, as far as a program can see them.

## Rules for every unit

- `{$mode objfpc}{$H+}{$MINFPCONSTPREC 64}`, lines of at most 80 characters,
  no warnings with plain `fpc` and none with `-Cr -Co -Sew`.
- A call of a routine of another unit of the library has the unit as prefix:
  `VmCore.NewInt(5)`, `BigNum.BigAdd(A, B)`.
- Messages of exceptions are CPython's, letter by letter. Read the C source;
  do not write them from memory.
- Nothing is left out silently. What cannot be done is in the header of the
  unit under "Adaptations".
- No stubs, no "TODO", no tests that are skipped or weakened.

## The object model (`VmCore`)

- `TVmObj` is an object, `TRef` (an interface) a counted reference. `Ob(R)` is
  the object of a reference; an object can be assigned to a `TRef` directly.
  A `TVmObj` parameter or local is *borrowed*: it is only good while somebody
  else holds the object. Keep what you get from a call in a `TRef` local:
  `R := VmCore.Call1(F, X)`, then use `Ob(R)`.
- An object that is made with `Create` must be assigned to a `TRef` before
  anything else can touch it. Call `Track` on containers after that. An object
  with references in its fields overrides `Traverse` and `ClearRefs`
  (`VmTypes.TVmBox` has six such fields, a number `N` and a flag `B`, and does
  this already).
- A type is a `TVmType` made with `VmCore.NewStatic`. Its behaviour is in the
  array `S` of slots (`T.S[VmCore.nbAdd] := @IntAdd`), whose function types are
  `TUnaryFn`, `TBinaryFn`, `TRichFn`, `TItemFn`, ... in `VmCore`. Methods are
  added with `AddMethod`, attributes with `AddGet`; then `ReadyType` makes the
  special methods from the slots, as `PyType_Ready` does.
- A binary slot returns `VmCore.NotImplO` when it does not know the types.
- `sNext` returns `nil` at the end; the value that `StopIteration` would carry
  goes into `VmCore.StopValue`.
- Exceptions are raised with `raise VmCore.TypeErr('...')`, `ValueErr`,
  `ErrOf(exSomething, '...')`; they travel as `EVmError` with the Python
  exception in `Val`.
- Arguments of a native function come as `const A: TArgs`: `A.N` by position,
  `A.Arg(I)`, and `ParseKw` for names. `mkNoArgs`, `mkOne`, `mkPos` (with Min
  and Max) and `mkAny` check the count with CPython's messages.
- Results of functions are never `nil`, except where nil is documented.

## The units

| Unit | Translates | State |
| --- | --- | --- |
| `VmCore` | object.c, typeobject.c (slots, MRO, type_new), abstract.c, call.c, dictobject.c (table), gcmodule.c | written |
| `VmTypes` | methods of object and type, descrobject.c, method, super, property, module, mappingproxy, namespace, GenericAlias, UnionType, weakref | written |
| `VmNum` | longobject.c, boolobject.c, floatobject.c, complexobject.c | open |
| `VmText` | unicodeobject.c, bytesobject.c, bytes_methods.c, bytearrayobject.c, memoryobject.c, formatter_unicode.c, unicode_format.h | open |
| `VmSeq` | tupleobject.c, listobject.c (with its sort), dictobject.c (methods, views), setobject.c (same table order), sliceobject.c, rangeobject.c, iterobject.c, enumobject.c, and map, filter, zip, reversed | written |
| `VmExc` | exceptions.c, traceback.c | open |
| `VmFunc` | codeobject.c, funcobject.c, frameobject.c, genobject.c | open |
| `VmEval` | ceval.c, bytecodes.c, bltinmodule.c, intrinsics.c, import.c | open |
| `VmMods` | sys, _abc, _collections, _functools, _operator, itertools, _weakref, _io, time, math, _struct, _thread, _typing, _sre, marshal, posix and the others that Lib needs | open |
| `PyVm` | the unit that programs use: run a source, a code object or a module | open |

The interfaces of the open units are fixed, as the units use each other
through them: a routine may be added, but none changed or removed. Until a
unit is written its routines only raise `SystemError('not written')`.

Each open unit has one `procedure Init...` that fills its types and calls
`ReadyType`, bases before subclasses. `PyVm` calls them in the order of the
table.

## Tests

The cases are Python scripts. CPython v3.12.13 runs them, and what they print
is the expected output; `test_PyVm` runs the same scripts on the machine and
compares the text. Beside these, the files of `Lib/test` of CPython are run
when `unittest` can be imported.
