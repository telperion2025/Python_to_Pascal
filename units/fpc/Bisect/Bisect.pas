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
    - Float-only data (open arrays of Double), like Statistics. Python's
      arbitrary-element sequences become Double arrays; TDoubleArray here
      is structurally identical to Statistics.TDoubleArray.
    - key= is a plain function pointer (TKeyFunction, nil = no key).
      As in CPython, bisect_* does not apply the key to the search value,
      while insort_* searches for key(x) and inserts the raw x.
    - Error mapping: CPython raises ValueError for lo < 0 and IndexError
      when a probe lands at/after len(a) (possible with hi > len(a));
      both become EBisectError here. Probing faithfully reproduces which
      out-of-range hi values raise, rather than pre-validating hi.
    - Statistics still carries private copies of these two loops
      (Statistics.BisectLeft/BisectRight, insertion sort); replacing
      them with this unit is a follow-up refactor, out of scope here.

  Layers: this unit is entirely portable core. The FPC veneer is deferred.
  Down-port seams:
    - open-array parameters -> pointer+count parameters
    - default parameter values -> explicit overloads
    - dynamic array (TDoubleArray, var A in insort) -> caller buffer + count
    - exceptions -> error codes (raise sites are marked)
    - TKeyFunction function pointer -> per-target equivalent or dropped }

{$mode objfpc}{$H+}

interface

uses
  SysUtils;

type
  { Public dynamic-array type (same shape as Statistics.TDoubleArray).
    Down-level ports substitute caller buffers. }
  TDoubleArray = array of Double;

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

implementation

// ---- Private helpers ------------------------------------------------

{ list.insert(index, x) on a growing dynamic array. CPython clamps an
  index past the end to an append; the bisect result can exceed
  Length(A) only via an explicit Lo > Length(A). }
procedure InsertAt(var A: TDoubleArray; Index: Integer; X: Double);
var
  I: Integer;
begin
  if Index > Length(A) then
    Index := Length(A);
  SetLength(A, Length(A) + 1);
  for I := High(A) downto Index + 1 do
    A[I] := A[I - 1];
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

end.
