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
    - Item conversion follows each *_setitem of arraymodule.c and the
      PyArg_Parse / PyLong_As* routine it uses, so errors carry the
      same messages in the same order (b parses as 'h' first, H as
      'i'; I/L/Q report negative values the way PyLong_AsUnsignedLong
      and _PyLong_AsByteArray do). Values are Int64, or UInt64 up to
      2**64-1 through the *UInt64 routines; ints beyond that are not
      representable. ValueError/OverflowError/IndexError/TypeError all
      map to EArrayError.
    - Indices follow array_subscr/array_ass_subscr: negative indices
      count from the end; setitem checks the index before the value.
      index/count/remove compare items with the value numerically
      (unsigned items are never equal to a negative value).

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
procedure ArrayRemoveUInt64(var A: TArrayX; V: UInt64);
function ArrayIndexInt64(const A: TArrayX; V: Int64): Integer;
function ArrayIndexInt64Range(const A: TArrayX; V: Int64;
  Start, Stop: Integer): Integer;
function ArrayIndexDouble(const A: TArrayX; V: Double): Integer;
function ArrayIndexDoubleRange(const A: TArrayX; V: Double;
  Start, Stop: Integer): Integer;
function ArrayIndexUInt64(const A: TArrayX; V: UInt64): Integer;
function ArrayIndexUInt64Range(const A: TArrayX; V: UInt64;
  Start, Stop: Integer): Integer;
function ArrayCountInt64(const A: TArrayX; V: Int64): Integer;
function ArrayCountUInt64(const A: TArrayX; V: UInt64): Integer;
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

{ the bytes of one item as a number; the lowest byte comes first, whatever the
  computer uses }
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

{ any item as a floating point number }
function NumericDoubleAt(const A: TArrayX; Index: Integer): Double;
var
  U: UInt64;
  S: Single;
  D: Double;
begin
  if A.TypeCode = acDouble then
  begin
    { the bytes are the number itself, so they are only copied }
    U := GetRawUInt64(A, Index);
    Move(U, D, SizeOf(D));
    Result := D;
  end
  else if A.TypeCode = acFloat then
  begin
    U := GetRawUInt64(A, Index);
    { the lower four bytes hold a Single }
    Move(U, S, SizeOf(S));
    Result := S;
  end
  else if IsUnsignedTypeCode(A.TypeCode) then
    Result := GetRawUInt64(A, Index)
  else
    Result := ArrayGetInt64(A, Index);
end;

procedure RaiseItem(const Msg: string);
begin
  raise EArrayError.Create(Msg);
end;

{ The *_setitem value conversion of arraymodule.c, for a Python int
  that fits a C long (PyArg_Parse / PyLong_AsUnsignedLong[Long]
  succeeded at the long level). Returns the raw item bits. }
function ConvertLongItem(TC: TArrayTypeCode; X: Int64): UInt64;
begin
  case TC of
    acSignedByte:
      begin
        { b_setitem parses with 'h', then checks the char range }
        if X < -32768 then
          RaiseItem('signed short integer is less than minimum');
        if X > 32767 then
          RaiseItem('signed short integer is greater than maximum');
        if X < -128 then
          RaiseItem('signed char is less than minimum');
        if X > 127 then
          RaiseItem('signed char is greater than maximum');
      end;
    acUnsignedByte:
      begin
        { BB_setitem: PyArg_Parse 'b' }
        if X < 0 then
          RaiseItem('unsigned byte integer is less than minimum');
        if X > 255 then
          RaiseItem('unsigned byte integer is greater than maximum');
      end;
    acShort:
      begin
        if X < -32768 then
          RaiseItem('signed short integer is less than minimum');
        if X > 32767 then
          RaiseItem('signed short integer is greater than maximum');
      end;
    acUnsignedShort:
      begin
        { HH_setitem parses with 'i', then checks the ushort range }
        if X < -2147483648 then
          RaiseItem('signed integer is less than minimum');
        if X > 2147483647 then
          RaiseItem('signed integer is greater than maximum');
        if X < 0 then
          RaiseItem('unsigned short is less than minimum');
        if X > 65535 then
          RaiseItem('unsigned short is greater than maximum');
      end;
    acInt:
      begin
        if X < -2147483648 then
          RaiseItem('signed integer is less than minimum');
        if X > 2147483647 then
          RaiseItem('signed integer is greater than maximum');
      end;
    acUnsignedInt:
      begin
        { II_setitem: PyLong_AsUnsignedLong, then UINT_MAX }
        if X < 0 then
          RaiseItem('can''t convert negative value to unsigned int');
        if X > 4294967295 then
          RaiseItem('unsigned int is greater than maximum');
      end;
    acUnsignedLong:
      if X < 0 then
        RaiseItem('can''t convert negative value to unsigned int');
    acUnsignedLongLong:
      if X < 0 then
        RaiseItem('can''t convert negative int to unsigned');
    acFloat, acDouble:
      RaiseItem('array item must be float');
  end;
  Result := UInt64(X);
end;

{ The same for a Python int above LONG_MAX (2**63 <= U < 2**64) }
function ConvertBigItem(TC: TArrayTypeCode; U: UInt64): UInt64;
begin
  if U <= UInt64(High(Int64)) then
    Exit(ConvertLongItem(TC, Int64(U)));
  case TC of
    acUnsignedInt:
      RaiseItem('unsigned int is greater than maximum');
    acUnsignedLong, acUnsignedLongLong:
      ;
    acLongLong:
      RaiseItem('int too big to convert');
    acFloat, acDouble:
      RaiseItem('array item must be float');
  else
    RaiseItem('Python int too large to convert to C long');
  end;
  Result := U;
end;

{ Python int == item comparison (array_array_index/count/remove use
  PyObject_RichCompareBool on the item object) }
function ItemEqualsInt(const A: TArrayX; Index: Integer;
  V: Int64): Boolean;
begin
  { an integer can also be found in an array of floats: 1 = 1.0 }
  if IsFloatTypeCode(A.TypeCode) then
    Result := NumericDoubleAt(A, Index) = V
  else if IsUnsignedTypeCode(A.TypeCode) then
    { a negative number never equals an unsigned one }
    Result := (V >= 0) and (GetRawUInt64(A, Index) = UInt64(V))
  else
    Result := ArrayGetInt64(A, Index) = V;
end;

function ItemEqualsUInt(const A: TArrayX; Index: Integer;
  V: UInt64): Boolean;
begin
  { most numbers also fit into the signed type }
  if V <= UInt64(High(Int64)) then
    Result := ItemEqualsInt(A, Index, Int64(V))
  else if IsFloatTypeCode(A.TypeCode) then
    Result := NumericDoubleAt(A, Index) = V
  else if IsUnsignedTypeCode(A.TypeCode) then
    Result := GetRawUInt64(A, Index) = V
  else
    { too large for every signed type }
    Result := False;
end;

{ array_subscr / array_ass_subscr: negative indices count from the end }
function NormalizeIndex(const A: TArrayX; Index: Integer;
  const Msg: string): Integer;
begin
  Result := Index;
  if Result < 0 then
    { -1 is the last item }
    Inc(Result, ArrayLength(A));
  if (Result < 0) or (Result >= ArrayLength(A)) then
    RaiseItem(Msg);
end;

procedure GrowBy(var A: TArrayX; Count: Integer);
var
  Size: Integer;
begin
  Size := ItemSizeOf(A.TypeCode);
  SetLength(A.Data, Length(A.Data) + Count * Size);
end;

{ move the items from Index on by one place, starting at the end }
procedure ShiftRightFrom(var A: TArrayX; Index: Integer;
  OldCount: Integer);
var
  I, Size: Integer;
begin
  Size := ItemSizeOf(A.TypeCode);
  for I := OldCount - 1 downto Index do
    Move(A.Data[I * Size], A.Data[(I + 1) * Size], Size);
end;

{ close the gap at Index, starting at the front }
procedure ShiftLeftFrom(var A: TArrayX; Index: Integer);
var
  I, Size, N: Integer;
begin
  Size := ItemSizeOf(A.TypeCode);
  N := ArrayLength(A);
  for I := Index + 1 to N - 1 do
    Move(A.Data[I * Size], A.Data[(I - 1) * Size], Size);
end;

{ insert accepts any index; one outside the array means its start or its end }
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

{ pop does not: a wrong index is an error }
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

{ the letters of Python's array module }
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
    { long, long long and double; long has 8 bytes here on every system }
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
  { only the bytes are stored, so the length follows from them }
  Result := Length(A.Data) div ItemSizeOf(A.TypeCode);
end;

// ---- Constructors -----------------------------------------------------------

{ one constructor for each kind of number, because Pascal has no common type
  for them }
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
  { the message is the one of Python }
  Index := NormalizeIndex(A, Index, 'array index out of range');
  U := GetRawUInt64(A, Index);
  if IsSignedTypeCode(A.TypeCode) then
  begin
    { the sign bit of a smaller type must be copied into all higher bits }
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
  Index := NormalizeIndex(A, Index, 'array index out of range');
  Result := GetRawUInt64(A, Index);
end;

function ArrayGetDouble(const A: TArrayX; Index: Integer): Double;
begin
  Index := NormalizeIndex(A, Index, 'array index out of range');
  Result := NumericDoubleAt(A, Index);
end;

procedure ArraySetInt64(var A: TArrayX; Index: Integer; V: Int64);
begin
  Index := NormalizeIndex(A, Index, 'array assignment index out of range');
  if IsFloatTypeCode(A.TypeCode) then
    raise EArrayError.Create('float object cannot be interpreted as an integer');
  { the check of the range depends on the type of the array }
  PutRawUInt64(A, Index, ConvertLongItem(A.TypeCode, V));
end;

procedure ArraySetUInt64(var A: TArrayX; Index: Integer; V: UInt64);
begin
  Index := NormalizeIndex(A, Index, 'array assignment index out of range');
  if IsFloatTypeCode(A.TypeCode) then
    raise EArrayError.Create('float object cannot be interpreted as an integer');
  PutRawUInt64(A, Index, ConvertBigItem(A.TypeCode, V));
end;

procedure ArraySetDouble(var A: TArrayX; Index: Integer; V: Double);
var
  U: UInt64;
  Bits32: UInt32;
  S: Single;
  D: Double;
begin
  Index := NormalizeIndex(A, Index, 'array assignment index out of range');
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
      { the bits of infinity as a Single }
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
        { rounds to the nearest Single }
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
  Raw: UInt64;
begin
  if IsFloatTypeCode(A.TypeCode) then
    raise EArrayError.Create('float object cannot be interpreted as an integer');
  { convert first: when the value does not fit, the array stays as it was }
  Raw := ConvertLongItem(A.TypeCode, V);
  Idx := ArrayLength(A);
  GrowBy(A, 1);
  PutRawUInt64(A, Idx, Raw);
end;

procedure ArrayAppendUInt64(var A: TArrayX; V: UInt64);
var
  Idx: Integer;
  Raw: UInt64;
begin
  if IsFloatTypeCode(A.TypeCode) then
    raise EArrayError.Create('float object cannot be interpreted as an integer');
  Raw := ConvertBigItem(A.TypeCode, V);
  Idx := ArrayLength(A);
  GrowBy(A, 1);
  PutRawUInt64(A, Idx, Raw);
end;

procedure ArrayAppendDouble(var A: TArrayX; V: Double);
var
  Idx: Integer;
begin
  { a float needs no check of its range }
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
  { one by one, so that all values before a wrong one are added, as in Python
    }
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
  Raw: UInt64;
begin
  if IsFloatTypeCode(A.TypeCode) then
    raise EArrayError.Create('float object cannot be interpreted as an integer');
  Raw := ConvertLongItem(A.TypeCode, V);
  Idx := ClampInsertIndex(A, Index);
  GrowBy(A, 1);
  { the array has already grown, hence the minus 1 for the old number of items
    }
  ShiftRightFrom(A, Idx, ArrayLength(A) - 1);
  PutRawUInt64(A, Idx, Raw);
end;

procedure ArrayInsertUInt64(var A: TArrayX; Index: Integer; V: UInt64);
var
  Idx: Integer;
  Raw: UInt64;
begin
  if IsFloatTypeCode(A.TypeCode) then
    raise EArrayError.Create('float object cannot be interpreted as an integer');
  Raw := ConvertBigItem(A.TypeCode, V);
  Idx := ClampInsertIndex(A, Index);
  GrowBy(A, 1);
  ShiftRightFrom(A, Idx, ArrayLength(A) - 1);
  PutRawUInt64(A, Idx, Raw);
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

{ move the later items down and cut the last one off }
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
  { read the value before it is gone }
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

// ---- Remove / index / count ----------------------------------------------------

{ array_array_index_impl's start/stop clamping }
procedure ClampIndexRange(const A: TArrayX; var Lo, Hi: Integer);
begin
  if Lo < 0 then
  begin
    Inc(Lo, ArrayLength(A));
    if Lo < 0 then
      Lo := 0;
  end;
  { a negative end counts from the back }
  if Hi < 0 then
  begin
    Inc(Hi, ArrayLength(A));
    if Hi < 0 then
      Hi := 0;
  end
  else if Hi > ArrayLength(A) then
    Hi := ArrayLength(A);
end;

function ArrayIndexInt64Range(const A: TArrayX; V: Int64;
  Start, Stop: Integer): Integer;
var
  I: Integer;
begin
  { a range outside the array gives an empty search }
  ClampIndexRange(A, Start, Stop);
  for I := Start to Stop - 1 do
    if ItemEqualsInt(A, I, V) then
      Exit(I);
  raise EArrayError.Create('array.index(x): x not in array');
end;

function ArrayIndexInt64(const A: TArrayX; V: Int64): Integer;
begin
  Result := ArrayIndexInt64Range(A, V, 0, ArrayLength(A));
end;

function ArrayIndexUInt64Range(const A: TArrayX; V: UInt64;
  Start, Stop: Integer): Integer;
var
  I: Integer;
begin
  ClampIndexRange(A, Start, Stop);
  for I := Start to Stop - 1 do
    if ItemEqualsUInt(A, I, V) then
      Exit(I);
  raise EArrayError.Create('array.index(x): x not in array');
end;

function ArrayIndexUInt64(const A: TArrayX; V: UInt64): Integer;
begin
  Result := ArrayIndexUInt64Range(A, V, 0, ArrayLength(A));
end;

function ArrayIndexDoubleRange(const A: TArrayX; V: Double;
  Start, Stop: Integer): Integer;
var
  I: Integer;
begin
  ClampIndexRange(A, Start, Stop);
  for I := Start to Stop - 1 do
    if NumericDoubleAt(A, I) = V then
      Exit(I);
  raise EArrayError.Create('array.index(x): x not in array');
end;

function ArrayIndexDouble(const A: TArrayX; V: Double): Integer;
begin
  Result := ArrayIndexDoubleRange(A, V, 0, ArrayLength(A));
end;

procedure ArrayRemoveInt64(var A: TArrayX; V: Int64);
var
  I: Integer;
begin
  for I := 0 to ArrayLength(A) - 1 do
    { only the first one goes }
    if ItemEqualsInt(A, I, V) then
    begin
      RemoveAt(A, I);
      Exit;
    end;
  raise EArrayError.Create('array.remove(x): x not in array');
end;

procedure ArrayRemoveUInt64(var A: TArrayX; V: UInt64);
var
  I: Integer;
begin
  for I := 0 to ArrayLength(A) - 1 do
    if ItemEqualsUInt(A, I, V) then
    begin
      RemoveAt(A, I);
      Exit;
    end;
  raise EArrayError.Create('array.remove(x): x not in array');
end;

procedure ArrayRemoveDouble(var A: TArrayX; V: Double);
var
  I: Integer;
begin
  for I := 0 to ArrayLength(A) - 1 do
    if NumericDoubleAt(A, I) = V then
    begin
      RemoveAt(A, I);
      Exit;
    end;
  raise EArrayError.Create('array.remove(x): x not in array');
end;

function ArrayCountInt64(const A: TArrayX; V: Int64): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to ArrayLength(A) - 1 do
    if ItemEqualsInt(A, I, V) then
      Inc(Result);
end;

function ArrayCountUInt64(const A: TArrayX; V: UInt64): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to ArrayLength(A) - 1 do
    if ItemEqualsUInt(A, I, V) then
      Inc(Result);
end;

function ArrayCountDouble(const A: TArrayX; V: Double): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to ArrayLength(A) - 1 do
    if NumericDoubleAt(A, I) = V then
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
    { exchange two items byte by byte }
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

{ a copy, so that later changes do not reach the array }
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
  { a part of an item at the end is not allowed }
  if (Length(Bytes) mod ItemSizeOf(A.TypeCode)) <> 0 then
    raise EArrayError.Create(
      'bytes length not a multiple of item size');
  Base := Length(A.Data);
  SetLength(A.Data, Base + Length(Bytes));
  for I := 0 to High(Bytes) do
    A.Data[Base + I] := Bytes[I];
end;

{ turn the order of the bytes around in every item }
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
