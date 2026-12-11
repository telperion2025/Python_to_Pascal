unit Bisect;

{ Bisect - Free Pascal port of Python's bisect module.

  Translated from CPython Modules/_bisectmodule.c (the C implementation
  that Lib/bisect.py imports in place of its pure-Python fallback),
  3.12 branch, SHA 40533a4, per the Python_to_Pascal doctrine: translate
  the source as closely as possible; documented behaviour fills gaps.
  The C and Python implementations agree observably; the loop structure
  below follows internal_bisect_left/right, and insort's key(x) handling
  follows _bisect_insort_*_impl. See NOTICE.md for attribution and the
  change summary (PSF-2.0; full license text in LICENSE-PSF.txt).

  v0.1 scope:
    - Float-only core data (open arrays of Double), like Statistics.
      Python's arbitrary-element sequences become Double arrays in the
      core; TDoubleArray is PyTypes.TDoubleArray (identical type across
      units since the PyTypes refactor).
    - FPC generic veneer (original addition, 2026-12-10): BisectLeftG /
      BisectRightG / InsortLeftG / InsortRightG for any element type with
      a comparator (specialize at call site; full-array ranges).
    - key= is a plain function pointer (TKeyFunction, nil = no key).
      As in CPython, bisect_* does not apply the key to the search value,
      while insort_* searches for key(x) and inserts the raw x.
    - Error mapping: CPython raises ValueError for lo < 0 and IndexError
      when a probe lands at/after len(a) (possible with hi > len(a));
      both become EBisectError here. Probing faithfully reproduces which
      out-of-range hi values raise, rather than pre-validating hi.
    - Statistics' MedianGrouped delegates its bisection to this unit
      (refactored 2026-12-06); its private insertion sort remains.

  Layers: this unit is entirely portable core. The FPC veneer is deferred.
  Down-port seams:
    - open-array parameters -> pointer+count parameters
    - default parameter values -> explicit overloads
    - dynamic array (TDoubleArray, var A in insort) -> caller buffer + count
    - exceptions -> error codes (raise sites are marked)
    - TKeyFunction function pointer -> per-target equivalent or dropped }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  { Public dynamic-array type (same shape as Statistics.TDoubleArray).
    Down-level ports substitute caller buffers. }
  TDoubleArray = PyTypes.TDoubleArray;

  { Python raises ValueError (lo < 0) and IndexError (probe past the end
    of the sequence); both map to this project exception. }
  EBisectError = class(EArgumentException);

  { key= function: extracts the comparison key from one element. }
  TKeyFunction = function(const Value: Double): Double;

{ Index where x belongs in sorted A, to the left of any existing x.
  Optional Lo (default 0) and Hi (default Length(A); -1 also means
  Length(A), the CPython C sentinel) bound the slice searched. }
function BisectLeft(const A: array of Double; X: Double;
  Lo: Integer = 0; Hi: Integer = -1; Key: TKeyFunction = nil): Integer;

{ Index where x belongs in sorted A, to the right of any existing x. }
function BisectRight(const A: array of Double; X: Double;
  Lo: Integer = 0; Hi: Integer = -1; Key: TKeyFunction = nil): Integer;

{ Alias for BisectRight (Python: bisect = bisect_right). Outside this
  unit it must be called qualified, Bisect.Bisect(...), as it shares the
  unit name. }
function Bisect(const A: array of Double; X: Double;
  Lo: Integer = 0; Hi: Integer = -1; Key: TKeyFunction = nil): Integer;

procedure InsortLeft(var A: TDoubleArray; X: Double;
  Lo: Integer = 0; Hi: Integer = -1; Key: TKeyFunction = nil);
procedure InsortRight(var A: TDoubleArray; X: Double;
  Lo: Integer = 0; Hi: Integer = -1; Key: TKeyFunction = nil);

{ Alias for InsortRight (Python: insort = insort_right). }
procedure Insort(var A: TDoubleArray; X: Double;
  Lo: Integer = 0; Hi: Integer = -1; Key: TKeyFunction = nil);

{ --- FPC generic veneer (original addition, not CPython-derived) ---
  Type-parameterized bisect/insort for any element type, mirroring the
  core algorithms. Comparator returns <0/0/>0. Specialize at call site:
  `Bisect.BisectLeftG<string>(A, X, @Cmp)` via `specialize ...` in
  objfpc mode. Ranges are full-array only (Lo/Hi are 0..Length). }
type
  generic TCompareFunc<T> = function(constref A, B: T): Integer;
  { FPC 3.2.2 cannot parse a qualified generic specialization
    (specialize PyTypes.TGenArray<T>) in signatures, so this unit
    declares its generic array type locally. Specializations are
    structurally identical to PyTypes arrays (verified by the
    interop checks in test_Bisect). }
  generic TGenArray<T> = array of T;

generic function BisectLeftG<T>(const A: array of T; const X: T;
  Cmp: specialize TCompareFunc<T>): Integer;
generic function BisectRightG<T>(const A: array of T; const X: T;
  Cmp: specialize TCompareFunc<T>): Integer;
generic procedure InsortLeftG<T>(var A: specialize TGenArray<T>;
  const X: T; Cmp: specialize TCompareFunc<T>);
generic procedure InsortRightG<T>(var A: specialize TGenArray<T>;
  const X: T; Cmp: specialize TCompareFunc<T>);

implementation

// ---- Private helpers ------------------------------------------------

{ list.insert(index, x) on a growing dynamic array. CPython clamps an
  index past the end to an append; the bisect result can exceed
  Length(A) only via an explicit Lo > Length(A). }
procedure InsertAt(var A: TDoubleArray; Index: Integer; X: Double);
begin
  if Index > Length(A) then
    Index := Length(A);
  SetLength(A, Length(A) + 1);
  if Index < High(A) then
    Move(A[Index], A[Index + 1],
      (High(A) - Index) * SizeOf(Double));
  A[Index] := X;
end;

// ---- Bodies ---------------------------------------------------------

function BisectLeft(const A: array of Double; X: Double;
  Lo: Integer; Hi: Integer; Key: TKeyFunction): Integer;
var
  Mid: Integer;
  V: Double;
begin
  if Lo < 0 then
    raise EBisectError.Create('lo must be non-negative');
  if Hi = -1 then
    Hi := Length(A);
  { if key(A[mid]) < x: lo = mid + 1 else hi = mid }
  while Lo < Hi do
  begin
    { Overflow-safe midpoint, as in _bisectmodule.c issue 13496. }
    Mid := Lo + (Hi - Lo) div 2;
    if Mid >= Length(A) then
      raise EBisectError.Create('list index out of range');
    if Assigned(Key) then
      V := Key(A[Mid])
    else
      V := A[Mid];
    if V < X then
      Lo := Mid + 1
    else
      Hi := Mid;
  end;
  Result := Lo;
end;

function BisectRight(const A: array of Double; X: Double;
  Lo: Integer; Hi: Integer; Key: TKeyFunction): Integer;
var
  Mid: Integer;
  V: Double;
begin
  if Lo < 0 then
    raise EBisectError.Create('lo must be non-negative');
  if Hi = -1 then
    Hi := Length(A);
  { if x < key(A[mid]): hi = mid else lo = mid + 1 }
  while Lo < Hi do
  begin
    Mid := Lo + (Hi - Lo) div 2;
    if Mid >= Length(A) then
      raise EBisectError.Create('list index out of range');
    if Assigned(Key) then
      V := Key(A[Mid])
    else
      V := A[Mid];
    if X < V then
      Hi := Mid
    else
      Lo := Mid + 1;
  end;
  Result := Lo;
end;

function Bisect(const A: array of Double; X: Double;
  Lo: Integer; Hi: Integer; Key: TKeyFunction): Integer;
begin
  Result := BisectRight(A, X, Lo, Hi, Key);
end;

procedure InsortLeft(var A: TDoubleArray; X: Double;
  Lo: Integer; Hi: Integer; Key: TKeyFunction);
var
  Index: Integer;
  SearchValue: Double;
begin
  { insort applies the key to x itself (unlike bisect_*). }
  if Assigned(Key) then
    SearchValue := Key(X)
  else
    SearchValue := X;
  Index := BisectLeft(A, SearchValue, Lo, Hi, Key);
  InsertAt(A, Index, X);
end;

procedure InsortRight(var A: TDoubleArray; X: Double;
  Lo: Integer; Hi: Integer; Key: TKeyFunction);
var
  Index: Integer;
  SearchValue: Double;
begin
  if Assigned(Key) then
    SearchValue := Key(X)
  else
    SearchValue := X;
  Index := BisectRight(A, SearchValue, Lo, Hi, Key);
  InsertAt(A, Index, X);
end;

procedure Insort(var A: TDoubleArray; X: Double;
  Lo: Integer; Hi: Integer; Key: TKeyFunction);
begin
  InsortRight(A, X, Lo, Hi, Key);
end;

// ---- FPC generic veneer bodies (mirror core algorithms) ----

generic function BisectLeftG<T>(const A: array of T; const X: T;
  Cmp: specialize TCompareFunc<T>): Integer;
var
  Lo, Hi, Mid: Integer;
begin
  Lo := 0;
  Hi := Length(A);
  while Lo < Hi do
  begin
    Mid := Lo + (Hi - Lo) div 2;  { overflow-safe midpoint }
    if Cmp(A[Mid], X) < 0 then
      Lo := Mid + 1
    else
      Hi := Mid;
  end;
  Result := Lo;
end;

generic function BisectRightG<T>(const A: array of T; const X: T;
  Cmp: specialize TCompareFunc<T>): Integer;
var
  Lo, Hi, Mid: Integer;
begin
  Lo := 0;
  Hi := Length(A);
  while Lo < Hi do
  begin
    Mid := Lo + (Hi - Lo) div 2;
    if Cmp(X, A[Mid]) < 0 then
      Hi := Mid
    else
      Lo := Mid + 1;
  end;
  Result := Lo;
end;

generic procedure InsortLeftG<T>(var A: specialize TGenArray<T>;
  const X: T; Cmp: specialize TCompareFunc<T>);
var
  Index: Integer;
begin
  Index := specialize BisectLeftG<T>(A, X, Cmp);
  SetLength(A, Length(A) + 1);
  if Index < High(A) then
    Move(A[Index], A[Index + 1], (High(A) - Index) * SizeOf(T));
  A[Index] := X;
end;

generic procedure InsortRightG<T>(var A: specialize TGenArray<T>;
  const X: T; Cmp: specialize TCompareFunc<T>);
var
  Index: Integer;
begin
  Index := specialize BisectRightG<T>(A, X, Cmp);
  SetLength(A, Length(A) + 1);
  if Index < High(A) then
    Move(A[Index], A[Index + 1], (High(A) - Index) * SizeOf(T));
  A[Index] := X;
end;

end.
