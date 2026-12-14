unit ArrayX;

{ ArrayX - Free Pascal port of Python's array module.

  Translated from CPython Modules/arraymodule.c (3.12 branch, SHA
  40533a4), per the Python_to_Pascal doctrine: translate the source as
  closely as possible; documented behaviour fills gaps. Items are stored
  as little-endian native-order bytes (matching CPython on this
  platform); item sizes follow the LP64 platform of the reference
  targets. See NOTICE.md for attribution and the change summary
  (PSF-2.0; full license text in LICENSE-PSF.txt).

  v0.1 scope / adaptations:
    - Typecodes b, B, h, H, i, I, l, L, q, Q, f, d ('u' deprecated in
      CPython 3.12 and omitted; 'l'/'L' are 8-byte on LP64, duplicating
      'q'/'Q' there).
    - Typed accessors replace Python's dynamic element typing:
      GetInt64/GetUInt64/GetDouble and matching setters/appends, each
      kind-checked; conversion helpers ToDoubles/ToInts/ToUInts bridge.
    - TArrayX is a record holding a dynamic byte array: assignment
      shares storage until mutation (FPC copy-on-write), whereas Python
      assignment aliases the same array object. Clone via
      ArrayFromBytes(NewArray(tc), ToBytes(a)) for a deep copy.
    - index() start/stop use explicit overloads (no sentinel stop).
    - Error messages follow arraymodule.c ('signed char is greater
      than maximum' etc., with macro-pattern names for the remaining
      types); ValueError/OverflowError/IndexError/TypeError all map to
      EArrayError.

  Layers: this unit is entirely portable core. The FPC veneer is deferred.
  Down-port seams:
    - open-array parameters -> pointer+count parameters
    - default parameter values -> explicit overloads
    - dynamic arrays (TByteArray/TDoubleArray) -> caller buffers + count
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EArrayError = class(EArgumentException);
  TByteArray = PyTypes.TByteArray;
  TDoubleArray = PyTypes.TDoubleArray;
  TInt64Array = PyTypes.TInt64Array;
  TUInt64Array = PyTypes.TUInt64Array;

  { CPython typecodes (sizes on LP64: b/B=1, h/H=2, i/I=4, l/L/q/Q=8,
    f=4, d=8). }
  TArrayTypeCode = (
    acSignedByte, acUnsignedByte,
    acShort, acUnsignedShort,
    acInt, acUnsignedInt,
    acLong, acUnsignedLong,
    acLongLong, acUnsignedLongLong,
    acFloat, acDouble);

  TArrayX = record
    TypeCode: TArrayTypeCode;
    Data: TByteArray;
  end;

function TypeCodeChar(TC: TArrayTypeCode): Char;
function ItemSizeOf(TC: TArrayTypeCode): Integer;
function IsFloatTypeCode(TC: TArrayTypeCode): Boolean;
function NewArray(TC: TArrayTypeCode): TArrayX;
function ArrayLength(const A: TArrayX): Integer;

function ArrayFromDoubles(TC: TArrayTypeCode;
  const Values: array of Double): TArrayX;
function ArrayFromInts(TC: TArrayTypeCode;
  const Values: array of Int64): TArrayX;
function ArrayFromUInts(TC: TArrayTypeCode;
  const Values: array of UInt64): TArrayX;

function ArrayGetInt64(const A: TArrayX; Index: Integer): Int64;
function ArrayGetUInt64(const A: TArrayX; Index: Integer): UInt64;
function ArrayGetDouble(const A: TArrayX; Index: Integer): Double;
procedure ArraySetInt64(var A: TArrayX; Index: Integer; V: Int64);
procedure ArraySetUInt64(var A: TArrayX; Index: Integer; V: UInt64);
procedure ArraySetDouble(var A: TArrayX; Index: Integer; V: Double);

procedure ArrayAppendInt64(var A: TArrayX; V: Int64);
procedure ArrayAppendUInt64(var A: TArrayX; V: UInt64);
procedure ArrayAppendDouble(var A: TArrayX; V: Double);
procedure ArrayExtendInts(var A: TArrayX; const Values: array of Int64);
procedure ArrayExtendUInts(var A: TArrayX; const Values: array of UInt64);
procedure ArrayExtendDoubles(var A: TArrayX;
  const Values: array of Double);

procedure ArrayInsertInt64(var A: TArrayX; Index: Integer; V: Int64);
procedure ArrayInsertUInt64(var A: TArrayX; Index: Integer; V: UInt64);
procedure ArrayInsertDouble(var A: TArrayX; Index: Integer; V: Double);

function ArrayPopInt64(var A: TArrayX; Index: Integer = -1): Int64;
function ArrayPopUInt64(var A: TArrayX; Index: Integer = -1): UInt64;
function ArrayPopDouble(var A: TArrayX; Index: Integer = -1): Double;

procedure ArrayRemoveInt64(var A: TArrayX; V: Int64);
procedure ArrayRemoveDouble(var A: TArrayX; V: Double);
function ArrayIndexInt64(const A: TArrayX; V: Int64): Integer;
function ArrayIndexInt64Range(const A: TArrayX; V: Int64;
  Start, Stop: Integer): Integer;
function ArrayIndexDouble(const A: TArrayX; V: Double): Integer;
function ArrayIndexDoubleRange(const A: TArrayX; V: Double;
  Start, Stop: Integer): Integer;
function ArrayCountInt64(const A: TArrayX; V: Int64): Integer;
function ArrayCountDouble(const A: TArrayX; V: Double): Integer;
procedure ArrayReverse(var A: TArrayX);

function ArrayToBytes(const A: TArrayX): TByteArray;
procedure ArrayFromBytes(var A: TArrayX; const Bytes: TByteArray);
procedure ArrayByteswap(var A: TArrayX);

function ArrayToDoubles(const A: TArrayX): TDoubleArray;
function ArrayToInts(const A: TArrayX): TInt64Array;
function ArrayToUInts(const A: TArrayX): TUInt64Array;

implementation

// ---- Private helpers --------------------------------------------------

function IsSignedTypeCode(TC: TArrayTypeCode): Boolean;
begin
  Result := TC in [acSignedByte, acShort, acInt, acLong, acLongLong];
end;

function IsUnsignedTypeCode(TC: TArrayTypeCode): Boolean;
begin
  Result := TC in [acUnsignedByte, acUnsignedShort, acUnsignedInt,
    acUnsignedLong, acUnsignedLongLong];
end;

function TypeNameForOverflow(TC: TArrayTypeCode): string;
begin
  case TC of
    acSignedByte: Result := 'signed char';
    acUnsignedByte: Result := 'unsigned byte integer';
    acShort: Result := 'short';
    acUnsignedShort: Result := 'unsigned short';
    acInt: Result := 'int';
    acUnsignedInt: Result := 'unsigned int';
    acLong: Result := 'long';
    acUnsignedLong: Result := 'unsigned long';
    acLongLong: Result := 'long long';
    acUnsignedLongLong: Result := 'unsigned long long';
    acFloat: Result := 'float';
    acDouble: Result := 'double';
  end;
end;

procedure RaiseOverflow(TC: TArrayTypeCode; Greater: Boolean);
begin
  if Greater then
    raise EArrayError.Create(
      TypeNameForOverflow(TC) + ' is greater than maximum')
  else
    raise EArrayError.Create(
      TypeNameForOverflow(TC) + ' is less than minimum');
end;

procedure CheckIndex(const A: TArrayX; Index: Integer);
begin
  if (Index < 0) or (Index >= ArrayLength(A)) then
    raise EArrayError.Create('array index out of range');
end;

function GetRawUInt64(const A: TArrayX; Index: Integer): UInt64;
var
  I, Base, Size: Integer;
begin
  Size := ItemSizeOf(A.TypeCode);
  Base := Index * Size;
  Result := 0;
  for I := Size - 1 downto 0 do
    Result := (Result shl 8) or A.Data[Base + I];
end;

procedure PutRawUInt64(var A: TArrayX; Index: Integer; V: UInt64);
var
  I, Base, Size: Integer;
begin
  Size := ItemSizeOf(A.TypeCode);
  Base := Index * Size;
  for I := 0 to Size - 1 do
  begin
    A.Data[Base + I] := Byte(V and $FF);
    V := V shr 8;
  end;
end;

function NumericDoubleAt(const A: TArrayX; Index: Integer): Double;
var
  U: UInt64;
  S: Single;
  D: Double;
begin
  if A.TypeCode = acDouble then
  begin
    U := GetRawUInt64(A, Index);
    Move(U, D, SizeOf(D));
    Result := D;
  end
  else if A.TypeCode = acFloat then
  begin
    U := GetRawUInt64(A, Index);
    Move(U, S, SizeOf(S));
    Result := S;
  end
  else if IsUnsignedTypeCode(A.TypeCode) then
    Result := GetRawUInt64(A, Index)
  else
    Result := ArrayGetInt64(A, Index);
end;

procedure CheckIntRange(TC: TArrayTypeCode; V: Int64);
var
  Bits: Integer;
  MinV, MaxV: Int64;
begin
  Bits := ItemSizeOf(TC) * 8;
  if Bits >= 64 then
    Exit;
  MaxV := (Int64(1) shl (Bits - 1)) - 1;
  MinV := -MaxV - 1;
  if V > MaxV then
    RaiseOverflow(TC, True);
  if V < MinV then
    RaiseOverflow(TC, False);
end;

procedure CheckUIntRange(TC: TArrayTypeCode; V: UInt64);
var
  Bits: Integer;
  MaxV: UInt64;
begin
  Bits := ItemSizeOf(TC) * 8;
  if Bits >= 64 then
    Exit;
  MaxV := (UInt64(1) shl Bits) - 1;
  if V > MaxV then
    RaiseOverflow(TC, True);
end;

procedure GrowBy(var A: TArrayX; Count: Integer);
var
  Size: Integer;
begin
  Size := ItemSizeOf(A.TypeCode);
  SetLength(A.Data, Length(A.Data) + Count * Size);
end;

procedure ShiftRightFrom(var A: TArrayX; Index: Integer;
  OldCount: Integer);
var
  I, Size: Integer;
begin
  Size := ItemSizeOf(A.TypeCode);
  for I := OldCount - 1 downto Index do
    Move(A.Data[I * Size], A.Data[(I + 1) * Size], Size);
end;

procedure ShiftLeftFrom(var A: TArrayX; Index: Integer);
var
  I, Size, N: Integer;
begin
  Size := ItemSizeOf(A.TypeCode);
  N := ArrayLength(A);
  for I := Index + 1 to N - 1 do
    Move(A.Data[I * Size], A.Data[(I - 1) * Size], Size);
end;

function ClampInsertIndex(const A: TArrayX; Index: Integer): Integer;
begin
  Result := Index;
  if Result < 0 then
    Inc(Result, ArrayLength(A));
  if Result < 0 then
    Result := 0;
  if Result > ArrayLength(A) then
    Result := ArrayLength(A);
end;

function ResolvePopIndex(const A: TArrayX; Index: Integer): Integer;
begin
  if ArrayLength(A) = 0 then
    raise EArrayError.Create('pop from empty array');
  Result := Index;
  if Result < 0 then
    Inc(Result, ArrayLength(A));
  if (Result < 0) or (Result >= ArrayLength(A)) then
    raise EArrayError.Create('pop index out of range');
end;

// ---- Typecode basics ------------------------------------------------------

function TypeCodeChar(TC: TArrayTypeCode): Char;
begin
  case TC of
    acSignedByte: Result := 'b';
    acUnsignedByte: Result := 'B';
    acShort: Result := 'h';
    acUnsignedShort: Result := 'H';
    acInt: Result := 'i';
    acUnsignedInt: Result := 'I';
    acLong: Result := 'l';
    acUnsignedLong: Result := 'L';
    acLongLong: Result := 'q';
    acUnsignedLongLong: Result := 'Q';
    acFloat: Result := 'f';
    acDouble: Result := 'd';
    else
      Result := '?';
  end;
end;

function ItemSizeOf(TC: TArrayTypeCode): Integer;
begin
  case TC of
    acSignedByte, acUnsignedByte: Result := 1;
    acShort, acUnsignedShort: Result := 2;
    acInt, acUnsignedInt, acFloat: Result := 4;
    else
      Result := 8;
  end;
end;

function IsFloatTypeCode(TC: TArrayTypeCode): Boolean;
begin
  Result := TC in [acFloat, acDouble];
end;

function NewArray(TC: TArrayTypeCode): TArrayX;
begin
  Result.TypeCode := TC;
  Result.Data := nil;
end;

function ArrayLength(const A: TArrayX): Integer;
begin
  Result := Length(A.Data) div ItemSizeOf(A.TypeCode);
end;

// ---- Constructors -----------------------------------------------------------

function ArrayFromDoubles(TC: TArrayTypeCode;
  const Values: array of Double): TArrayX;
var
  I: Integer;
begin
  if not IsFloatTypeCode(TC) then
    raise EArrayError.Create('array typecode is not a float type');
  Result := NewArray(TC);
  GrowBy(Result, Length(Values));
  for I := 0 to High(Values) do
    ArraySetDouble(Result, I, Values[I]);
end;

function ArrayFromInts(TC: TArrayTypeCode;
  const Values: array of Int64): TArrayX;
var
  I: Integer;
begin
  if IsFloatTypeCode(TC) then
    raise EArrayError.Create('array typecode is not an integer type');
  Result := NewArray(TC);
  GrowBy(Result, Length(Values));
  for I := 0 to High(Values) do
    ArraySetInt64(Result, I, Values[I]);
end;

function ArrayFromUInts(TC: TArrayTypeCode;
  const Values: array of UInt64): TArrayX;
var
  I: Integer;
begin
  if not IsUnsignedTypeCode(TC) then
    raise EArrayError.Create('array typecode is not an unsigned type');
  Result := NewArray(TC);
  GrowBy(Result, Length(Values));
  for I := 0 to High(Values) do
    ArraySetUInt64(Result, I, Values[I]);
end;

// ---- Accessors ---------------------------------------------------------------

function ArrayGetInt64(const A: TArrayX; Index: Integer): Int64;
var
  U: UInt64;
  I, Size: Integer;
begin
  if IsFloatTypeCode(A.TypeCode) then
    raise EArrayError.Create('array typecode is not an integer type');
  CheckIndex(A, Index);
  U := GetRawUInt64(A, Index);
  if IsSignedTypeCode(A.TypeCode) then
  begin
    Size := ItemSizeOf(A.TypeCode);
    if Size < 8 then
    begin
      I := Size * 8;
      if (U and (UInt64(1) shl (I - 1))) <> 0 then
        U := U or (UInt64($FFFFFFFFFFFFFFFF) shl I);
    end;
  end;
  Result := Int64(U);
end;

function ArrayGetUInt64(const A: TArrayX; Index: Integer): UInt64;
begin
  if IsFloatTypeCode(A.TypeCode) then
    raise EArrayError.Create('array typecode is not an integer type');
  CheckIndex(A, Index);
  Result := GetRawUInt64(A, Index);
end;

function ArrayGetDouble(const A: TArrayX; Index: Integer): Double;
begin
  CheckIndex(A, Index);
  Result := NumericDoubleAt(A, Index);
end;

procedure ArraySetInt64(var A: TArrayX; Index: Integer; V: Int64);
begin
  CheckIndex(A, Index);
  if IsFloatTypeCode(A.TypeCode) then
    raise EArrayError.Create('float object cannot be interpreted as an integer');
  if IsSignedTypeCode(A.TypeCode) then
    CheckIntRange(A.TypeCode, V)
  else
  begin
    if V < 0 then
      RaiseOverflow(A.TypeCode, False);
    CheckUIntRange(A.TypeCode, UInt64(V));
  end;
  PutRawUInt64(A, Index, UInt64(V));
end;

procedure ArraySetUInt64(var A: TArrayX; Index: Integer; V: UInt64);
begin
  CheckIndex(A, Index);
  if IsFloatTypeCode(A.TypeCode) then
    raise EArrayError.Create('float object cannot be interpreted as an integer');
  if IsUnsignedTypeCode(A.TypeCode) then
    CheckUIntRange(A.TypeCode, V)
  else
  begin
    if V > UInt64($7FFFFFFFFFFFFFFF) then
      RaiseOverflow(A.TypeCode, True);
    CheckIntRange(A.TypeCode, Int64(V));
  end;
  PutRawUInt64(A, Index, V);
end;

procedure ArraySetDouble(var A: TArrayX; Index: Integer; V: Double);
var
  U: UInt64;
  Bits32: UInt32;
  S: Single;
  D: Double;
begin
  CheckIndex(A, Index);
  if not IsFloatTypeCode(A.TypeCode) then
    raise EArrayError.Create('array typecode is not a float type');
  if A.TypeCode = acDouble then
  begin
    D := V;
    Move(D, U, SizeOf(U));
    PutRawUInt64(A, Index, U);
  end
  else
  begin
    { Manual overflow threshold (FLT_MAX + half ulp, the
      IEEE round-to-nearest overflow point): converting
      huge doubles with Single() faults on aarch64 FPC,
      so inf results are produced without conversion. }
    if V >= 3.4028235677973366e38 then
    begin
      Bits32 := $7F800000;
      Move(Bits32, S, SizeOf(S));
    end
    else if V <= -3.4028235677973366e38 then
    begin
      Bits32 := $FF800000;
      Move(Bits32, S, SizeOf(S));
    end
    else
    begin
      try
        S := Single(V);
      except
        on EOverflow do
        begin
          if V < 0 then
            Bits32 := $FF800000
          else
            Bits32 := $7F800000;
          Move(Bits32, S, SizeOf(S));
        end;
        on ERangeError do
        begin
          if V < 0 then
            Bits32 := $FF800000
          else
            Bits32 := $7F800000;
          Move(Bits32, S, SizeOf(S));
        end;
      end;
    end;
    Move(S, U, SizeOf(S));
    PutRawUInt64(A, Index, U);
  end;
end;

// ---- Append / extend -----------------------------------------------------------

procedure ArrayAppendInt64(var A: TArrayX; V: Int64);
var
  Idx: Integer;
begin
  if IsFloatTypeCode(A.TypeCode) then
    raise EArrayError.Create('float object cannot be interpreted as an integer');
  if IsSignedTypeCode(A.TypeCode) then
    CheckIntRange(A.TypeCode, V)
  else
  begin
    if V < 0 then
      RaiseOverflow(A.TypeCode, False);
    CheckUIntRange(A.TypeCode, UInt64(V));
  end;
  Idx := ArrayLength(A);
  GrowBy(A, 1);
  PutRawUInt64(A, Idx, UInt64(V));
end;

procedure ArrayAppendUInt64(var A: TArrayX; V: UInt64);
var
  Idx: Integer;
begin
  if IsFloatTypeCode(A.TypeCode) then
    raise EArrayError.Create('float object cannot be interpreted as an integer');
  if IsUnsignedTypeCode(A.TypeCode) then
    CheckUIntRange(A.TypeCode, V)
  else
  begin
    if V > UInt64($7FFFFFFFFFFFFFFF) then
      RaiseOverflow(A.TypeCode, True);
    CheckIntRange(A.TypeCode, Int64(V));
  end;
  Idx := ArrayLength(A);
  GrowBy(A, 1);
  PutRawUInt64(A, Idx, V);
end;

procedure ArrayAppendDouble(var A: TArrayX; V: Double);
var
  Idx: Integer;
begin
  if not IsFloatTypeCode(A.TypeCode) then
    raise EArrayError.Create('array typecode is not a float type');
  Idx := ArrayLength(A);
  GrowBy(A, 1);
  ArraySetDouble(A, Idx, V);
end;

procedure ArrayExtendInts(var A: TArrayX; const Values: array of Int64);
var
  I: Integer;
begin
  for I := 0 to High(Values) do
    ArrayAppendInt64(A, Values[I]);
end;

procedure ArrayExtendUInts(var A: TArrayX; const Values: array of UInt64);
var
  I: Integer;
begin
  for I := 0 to High(Values) do
    ArrayAppendUInt64(A, Values[I]);
end;

procedure ArrayExtendDoubles(var A: TArrayX;
  const Values: array of Double);
var
  I: Integer;
begin
  for I := 0 to High(Values) do
    ArrayAppendDouble(A, Values[I]);
end;

// ---- Insert / pop --------------------------------------------------------------

procedure ArrayInsertInt64(var A: TArrayX; Index: Integer; V: Int64);
var
  Idx: Integer;
begin
  if IsFloatTypeCode(A.TypeCode) then
    raise EArrayError.Create('float object cannot be interpreted as an integer');
  if IsSignedTypeCode(A.TypeCode) then
    CheckIntRange(A.TypeCode, V)
  else
  begin
    if V < 0 then
      RaiseOverflow(A.TypeCode, False);
    CheckUIntRange(A.TypeCode, UInt64(V));
  end;
  Idx := ClampInsertIndex(A, Index);
  GrowBy(A, 1);
  ShiftRightFrom(A, Idx, ArrayLength(A) - 1);
  PutRawUInt64(A, Idx, UInt64(V));
end;

procedure ArrayInsertUInt64(var A: TArrayX; Index: Integer; V: UInt64);
var
  Idx: Integer;
begin
  if IsFloatTypeCode(A.TypeCode) then
    raise EArrayError.Create('float object cannot be interpreted as an integer');
  if IsUnsignedTypeCode(A.TypeCode) then
    CheckUIntRange(A.TypeCode, V)
  else
  begin
    if V > UInt64($7FFFFFFFFFFFFFFF) then
      RaiseOverflow(A.TypeCode, True);
    CheckIntRange(A.TypeCode, Int64(V));
  end;
  Idx := ClampInsertIndex(A, Index);
  GrowBy(A, 1);
  ShiftRightFrom(A, Idx, ArrayLength(A) - 1);
  PutRawUInt64(A, Idx, V);
end;

procedure ArrayInsertDouble(var A: TArrayX; Index: Integer; V: Double);
var
  Idx: Integer;
begin
  if not IsFloatTypeCode(A.TypeCode) then
    raise EArrayError.Create('array typecode is not a float type');
  Idx := ClampInsertIndex(A, Index);
  GrowBy(A, 1);
  ShiftRightFrom(A, Idx, ArrayLength(A) - 1);
  ArraySetDouble(A, Idx, V);
end;

procedure RemoveAt(var A: TArrayX; Index: Integer);
var
  Size: Integer;
begin
  Size := ItemSizeOf(A.TypeCode);
  ShiftLeftFrom(A, Index);
  SetLength(A.Data, Length(A.Data) - Size);
end;

function ArrayPopInt64(var A: TArrayX; Index: Integer): Int64;
var
  Idx: Integer;
begin
  Idx := ResolvePopIndex(A, Index);
  Result := ArrayGetInt64(A, Idx);
  RemoveAt(A, Idx);
end;

function ArrayPopUInt64(var A: TArrayX; Index: Integer): UInt64;
var
  Idx: Integer;
begin
  Idx := ResolvePopIndex(A, Index);
  Result := ArrayGetUInt64(A, Idx);
  RemoveAt(A, Idx);
end;

function ArrayPopDouble(var A: TArrayX; Index: Integer): Double;
var
  Idx: Integer;
begin
  Idx := ResolvePopIndex(A, Index);
  Result := ArrayGetDouble(A, Idx);
  RemoveAt(A, Idx);
end;

// ---- Remove --------------------------------------------------------------------

procedure ArrayRemoveInt64(var A: TArrayX; V: Int64);
var
  Idx: Integer;
begin
  try
    Idx := ArrayIndexInt64(A, V);
  except
    on EArrayError do
      raise EArrayError.Create('array.remove(x): x not in array');
  end;
  RemoveAt(A, Idx);
end;

procedure ArrayRemoveDouble(var A: TArrayX; V: Double);
var
  Idx: Integer;
begin
  try
    Idx := ArrayIndexDouble(A, V);
  except
    on EArrayError do
      raise EArrayError.Create('array.remove(x): x not in array');
  end;
  RemoveAt(A, Idx);
end;

function ArrayIndexInt64Range(const A: TArrayX; V: Int64;
  Start, Stop: Integer): Integer;
var
  Lo, Hi, I: Integer;
begin
  Lo := Start;
  Hi := Stop;
  if Lo < 0 then
    Inc(Lo, ArrayLength(A));
  if Lo < 0 then
    Lo := 0;
  if Hi < 0 then
    Inc(Hi, ArrayLength(A));
  if Hi > ArrayLength(A) then
    Hi := ArrayLength(A);
  for I := Lo to Hi - 1 do
    if ArrayGetInt64(A, I) = V then
    begin
      Result := I;
      Exit;
    end;
  raise EArrayError.Create('array.index(x): x not in array');
end;

function ArrayIndexInt64(const A: TArrayX; V: Int64): Integer;
begin
  Result := ArrayIndexInt64Range(A, V, 0, ArrayLength(A));
end;

function ArrayIndexDoubleRange(const A: TArrayX; V: Double;
  Start, Stop: Integer): Integer;
var
  Lo, Hi, I: Integer;
begin
  Lo := Start;
  Hi := Stop;
  if Lo < 0 then
    Inc(Lo, ArrayLength(A));
  if Lo < 0 then
    Lo := 0;
  if Hi < 0 then
    Inc(Hi, ArrayLength(A));
  if Hi > ArrayLength(A) then
    Hi := ArrayLength(A);
  for I := Lo to Hi - 1 do
    if ArrayGetDouble(A, I) = V then
    begin
      Result := I;
      Exit;
    end;
  raise EArrayError.Create('array.index(x): x not in array');
end;

function ArrayIndexDouble(const A: TArrayX; V: Double): Integer;
begin
  Result := ArrayIndexDoubleRange(A, V, 0, ArrayLength(A));
end;

function ArrayCountInt64(const A: TArrayX; V: Int64): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to ArrayLength(A) - 1 do
    if ArrayGetInt64(A, I) = V then
      Inc(Result);
end;

function ArrayCountDouble(const A: TArrayX; V: Double): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to ArrayLength(A) - 1 do
    if ArrayGetDouble(A, I) = V then
      Inc(Result);
end;

procedure ArrayReverse(var A: TArrayX);
var
  I, J, K, Size: Integer;
  Tmp: Byte;
begin
  Size := ItemSizeOf(A.TypeCode);
  I := 0;
  J := ArrayLength(A) - 1;
  while I < J do
  begin
    for K := 0 to Size - 1 do
    begin
      Tmp := A.Data[I * Size + K];
      A.Data[I * Size + K] := A.Data[J * Size + K];
      A.Data[J * Size + K] := Tmp;
    end;
    Inc(I);
    Dec(J);
  end;
end;

// ---- Bytes ------------------------------------------------------------------------

function ArrayToBytes(const A: TArrayX): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A.Data));
  for I := 0 to High(A.Data) do
    Result[I] := A.Data[I];
end;

procedure ArrayFromBytes(var A: TArrayX; const Bytes: TByteArray);
var
  I, Base: Integer;
begin
  if (Length(Bytes) mod ItemSizeOf(A.TypeCode)) <> 0 then
    raise EArrayError.Create(
      'bytes length not a multiple of item size');
  Base := Length(A.Data);
  SetLength(A.Data, Base + Length(Bytes));
  for I := 0 to High(Bytes) do
    A.Data[Base + I] := Bytes[I];
end;

procedure ArrayByteswap(var A: TArrayX);
var
  I, J, Size: Integer;
  Tmp: Byte;
begin
  Size := ItemSizeOf(A.TypeCode);
  for I := 0 to ArrayLength(A) - 1 do
    for J := 0 to Size div 2 - 1 do
    begin
      Tmp := A.Data[I * Size + J];
      A.Data[I * Size + J] := A.Data[I * Size + (Size - 1 - J)];
      A.Data[I * Size + (Size - 1 - J)] := Tmp;
    end;
end;

// ---- Conversions ----------------------------------------------------------------------

function ArrayToDoubles(const A: TArrayX): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, ArrayLength(A));
  for I := 0 to ArrayLength(A) - 1 do
    Result[I] := NumericDoubleAt(A, I);
end;

function ArrayToInts(const A: TArrayX): TInt64Array;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, ArrayLength(A));
  for I := 0 to ArrayLength(A) - 1 do
    Result[I] := ArrayGetInt64(A, I);
end;

function ArrayToUInts(const A: TArrayX): TUInt64Array;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, ArrayLength(A));
  for I := 0 to ArrayLength(A) - 1 do
    Result[I] := ArrayGetUInt64(A, I);
end;

end.
