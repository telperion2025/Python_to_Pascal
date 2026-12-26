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
    - Every typecode of 3.12: b, B, u, h, H, i, I, l, L, q, Q, f, d
      ('l'/'L' are 8-byte on LP64, duplicating 'q'/'Q' there). An item
      of 'u' is a wchar_t, with 4 bytes and on Windows 2, and has the
      routines with Char in their names: a character is a UTF-8 text.
    - Pickling (__reduce_ex__, _array_reconstructor) is not here.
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
  SysUtils, Classes, PyTypes;

type
  EArrayError = class(EArgumentException);
  TByteArray = PyTypes.TByteArray;
  TDoubleArray = PyTypes.TDoubleArray;
  TInt64Array = PyTypes.TInt64Array;
  TUInt64Array = PyTypes.TUInt64Array;

  { CPython typecodes (sizes on LP64: b/B=1, h/H=2, i/I=4, l/L/q/Q=8,
    f=4, d=8; u is a wchar_t, 4 or on Windows 2). }
  TArrayTypeCode = (
    acSignedByte, acUnsignedByte,
    acShort, acUnsignedShort,
    acInt, acUnsignedInt,
    acLong, acUnsignedLong,
    acLongLong, acUnsignedLongLong,
    acFloat, acDouble,
    acUnicode);

  TArrayX = record
    TypeCode: TArrayTypeCode;
    Data: TByteArray;
  end;

const
  { None as the start or the stop of a slice }
  ARRAY_NONE = Low(Int64);

{ the typecode of a letter }
function TypeCodeOf(C: Char): TArrayTypeCode;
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

{ fromlist(): all of the values, or none when one of them is wrong }
procedure ArrayFromListInts(var A: TArrayX; const Values: array of Int64);
procedure ArrayFromListUInts(var A: TArrayX; const Values: array of UInt64);
procedure ArrayFromListDoubles(var A: TArrayX;
  const Values: array of Double);

{ x in a }
function ArrayContainsInt64(const A: TArrayX; V: Int64): Boolean;
function ArrayContainsUInt64(const A: TArrayX; V: UInt64): Boolean;
function ArrayContainsDouble(const A: TArrayX; V: Double): Boolean;
function ArrayContainsChar(const A: TArrayX; const C: string): Boolean;

{ the items of an array of the typecode u }
function ArrayFromText(const S: string): TArrayX;
function ArrayGetChar(const A: TArrayX; Index: Integer): string;
procedure ArraySetChar(var A: TArrayX; Index: Integer; const C: string);
procedure ArrayAppendChar(var A: TArrayX; const C: string);
procedure ArrayInsertChar(var A: TArrayX; Index: Integer; const C: string);
function ArrayPopChar(var A: TArrayX; Index: Integer = -1): string;
procedure ArrayRemoveChar(var A: TArrayX; const C: string);
function ArrayIndexChar(const A: TArrayX; const C: string;
  Start: Integer = 0; Stop: Integer = High(Integer)): Integer;
function ArrayCountChar(const A: TArrayX; const C: string): Integer;
{ fromunicode() and tounicode() }
procedure ArrayFromUnicode(var A: TArrayX; const S: string);
function ArrayToUnicode(const A: TArrayX): string;

{ a[Start:Stop:Step], a[Start:Stop:Step] = Values, and del of a slice or
  of one item }
function ArraySlice(const A: TArrayX; Start: Int64;
  Stop: Int64 = ARRAY_NONE; Step: Int64 = 1): TArrayX;
procedure ArraySetSlice(var A: TArrayX; Start, Stop, Step: Int64;
  const Values: TArrayX);
procedure ArrayDeleteSlice(var A: TArrayX; Start: Int64;
  Stop: Int64 = ARRAY_NONE; Step: Int64 = 1);
procedure ArrayDelete(var A: TArrayX; Index: Integer);

{ a + b, a * n, and extend() with an array, which is a += b too }
function ArrayConcat(const A, B: TArrayX): TArrayX;
function ArrayRepeat(const A: TArrayX; Count: Int64): TArrayX;
procedure ArrayExtend(var A: TArrayX; const B: TArrayX);

{ a = b, a < b, ... of any two typecodes; a <> b is not ArrayEqual }
function ArrayEqual(const A, B: TArrayX): Boolean;
function ArrayLess(const A, B: TArrayX): Boolean;
function ArrayLessEqual(const A, B: TArrayX): Boolean;
function ArrayGreater(const A, B: TArrayX): Boolean;
function ArrayGreaterEqual(const A, B: TArrayX): Boolean;

{ repr() }
function ArrayRepr(const A: TArrayX): string;

{ fromfile() and tofile() }
procedure ArrayFromFile(var A: TArrayX; F: TStream; Count: Int64);
procedure ArrayToFile(const A: TArrayX; F: TStream);

{ buffer_info(): the address holds until the array is changed }
procedure ArrayBufferInfo(const A: TArrayX; out Address: Pointer;
  out Count: Integer);

implementation

uses
  Math, Json, StringX;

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

procedure RaiseItem(const Msg: string);
begin
  { DOWNPORT: raise -> error code }
  raise EArrayError.Create(Msg);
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

{ an item as Python sees it: an int, below zero or not, or a float }
type
  TItemNumber = record
    IsFloat, Negative: Boolean;
    D: Double;
    U: UInt64;          { the bits of an int }
  end;

function DoubleNumber(V: Double): TItemNumber;
begin
  Result.IsFloat := True;
  Result.Negative := False;
  Result.D := V;
  Result.U := 0;
end;

function ItemNumber(const A: TArrayX; Index: Integer): TItemNumber;
begin
  if IsFloatTypeCode(A.TypeCode) then
    Exit(DoubleNumber(NumericDoubleAt(A, Index)));
  Result.IsFloat := False;
  Result.D := 0;
  Result.Negative := False;
  if IsSignedTypeCode(A.TypeCode) then
  begin
    Result.U := UInt64(ArrayGetInt64(A, Index));
    Result.Negative := (Result.U shr 63) <> 0;
  end
  else
    Result.U := GetRawUInt64(A, Index);
end;

function UIntNumber(V: UInt64): TItemNumber;
begin
  Result := DoubleNumber(0);
  Result.IsFloat := False;
  Result.U := V;
end;

function IntNumber(V: Int64): TItemNumber;
begin
  Result := UIntNumber(UInt64(V));
  Result.Negative := V < 0;
end;

function CompareBits(X, Y: UInt64): Integer;
begin
  Result := Ord(X > Y) - Ord(X < Y);
end;

{ -1, 0 or 1; 2 with a NaN. An int and a float are compared exactly, as in
  Python. }
function CompareNumbers(const X, Y: TItemNumber): Integer;
var
  D: Double;
  Part: Int64;
begin
  { the processor may stop the program when it compares a NaN }
  if (X.IsFloat and Math.IsNan(X.D)) or (Y.IsFloat and Math.IsNan(Y.D)) then
    Exit(2);
  if X.IsFloat and Y.IsFloat then
    Exit(Ord(X.D > Y.D) - Ord(X.D < Y.D));
  if X.IsFloat then
  begin
    Result := -CompareNumbers(Y, X);
    Exit;
  end;
  if not Y.IsFloat then
  begin
    if X.Negative <> Y.Negative then
      Exit(Ord(Y.Negative) - Ord(X.Negative));
    { of two negative numbers the bits have the same order }
    Exit(CompareBits(X.U, Y.U));
  end;
  { an int and a float }
  D := Y.D;
  if D >= 18446744073709551616.0 then
    Exit(-1);
  if D < -9223372036854775808.0 then
    Exit(1);
  if X.Negative then
  begin
    if D >= 0 then
      Exit(-1);
    Part := Trunc(D);
    Result := Ord(Int64(X.U) > Part) - Ord(Int64(X.U) < Part);
    { equal but for the digits after the point, which make D smaller }
    if (Result = 0) and (Frac(D) <> 0) then
      Result := 1;
    Exit;
  end;
  if D < 0 then
    Exit(1);
  { the upper half of the range does not go through Trunc }
  if D >= 9223372036854775808.0 then
    Exit(CompareBits(X.U, UInt64(Trunc(D - 9223372036854775808.0)) +
      (UInt64(1) shl 63)));
  Result := CompareBits(X.U, UInt64(Trunc(D)));
  if (Result = 0) and (Frac(D) <> 0) then
    Result := -1;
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
    acUnicode:
      RaiseItem('array item must be unicode character');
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
    acUnicode:
      RaiseItem('array item must be unicode character');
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
  { a character never equals a number }
  if A.TypeCode = acUnicode then
    Exit(False);
  { an integer can also be found in an array of floats: 1 = 1.0 }
  if IsFloatTypeCode(A.TypeCode) then
    Result := CompareNumbers(ItemNumber(A, Index), IntNumber(V)) = 0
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
    Result := CompareNumbers(ItemNumber(A, Index), UIntNumber(V)) = 0
  else if IsUnsignedTypeCode(A.TypeCode) then
    Result := GetRawUInt64(A, Index) = V
  else
    { too large for every signed type }
    Result := False;
end;

function ItemEqualsDouble(const A: TArrayX; Index: Integer;
  V: Double): Boolean;
begin
  Result := (A.TypeCode <> acUnicode) and (CompareNumbers(ItemNumber(A, Index),
    DoubleNumber(V)) = 0);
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
    acUnicode: Result := 'u';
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
    { sizeof(wchar_t) }
    acUnicode: Result := {$IFDEF WINDOWS} 2 {$ELSE} 4 {$ENDIF};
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

function TypeCodeOf(C: Char): TArrayTypeCode;
begin
  for Result := Low(TArrayTypeCode) to High(TArrayTypeCode) do
    if TypeCodeChar(Result) = C then
      Exit;
  Result := acSignedByte;
  RaiseItem('bad typecode (must be b, B, u, h, H, i, I, l, L, q, Q, f or d)');
end;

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
  if IsFloatTypeCode(TC) or (TC = acUnicode) then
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
  if IsFloatTypeCode(A.TypeCode) or (A.TypeCode = acUnicode) then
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
  if IsFloatTypeCode(A.TypeCode) or (A.TypeCode = acUnicode) then
    raise EArrayError.Create('array typecode is not an integer type');
  Index := NormalizeIndex(A, Index, 'array index out of range');
  Result := GetRawUInt64(A, Index);
end;

function ArrayGetDouble(const A: TArrayX; Index: Integer): Double;
begin
  if A.TypeCode = acUnicode then
    raise EArrayError.Create('array typecode is not a float type');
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
    if ItemEqualsDouble(A, I, V) then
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
    if ItemEqualsDouble(A, I, V) then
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
    if ItemEqualsDouble(A, I, V) then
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
  if A.TypeCode = acUnicode then
    raise EArrayError.Create('array typecode is not a float type');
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

// ---- fromlist / contains ----------------------------------------------------

procedure ArrayFromListInts(var A: TArrayX; const Values: array of Int64);
var
  Old: Integer;
begin
  Old := Length(A.Data);
  try
    ArrayExtendInts(A, Values);
  except
    { take back what was added }
    SetLength(A.Data, Old);
    raise;
  end;
end;

procedure ArrayFromListUInts(var A: TArrayX; const Values: array of UInt64);
var
  Old: Integer;
begin
  Old := Length(A.Data);
  try
    ArrayExtendUInts(A, Values);
  except
    SetLength(A.Data, Old);
    raise;
  end;
end;

procedure ArrayFromListDoubles(var A: TArrayX;
  const Values: array of Double);
begin
  { a wrong typecode shows at the first value, so nothing is added then }
  ArrayExtendDoubles(A, Values);
end;

function ArrayContainsInt64(const A: TArrayX; V: Int64): Boolean;
begin
  Result := ArrayCountInt64(A, V) > 0;
end;

function ArrayContainsUInt64(const A: TArrayX; V: UInt64): Boolean;
begin
  Result := ArrayCountUInt64(A, V) > 0;
end;

function ArrayContainsDouble(const A: TArrayX; V: Double): Boolean;
begin
  Result := ArrayCountDouble(A, V) > 0;
end;

function ArrayContainsChar(const A: TArrayX; const C: string): Boolean;
begin
  Result := ArrayCountChar(A, C) > 0;
end;

// ---- The typecode u ---------------------------------------------------------

{ PyUnicode_AsWideChar: the text as items of a wchar_t }
function WideItems(const S: string): TArrayX;
var
  I, Cp, Len: Integer;

  procedure Add(V: Integer);
  var
    At: Integer;
  begin
    At := ArrayLength(Result);
    GrowBy(Result, 1);
    PutRawUInt64(Result, At, UInt64(V));
  end;

begin
  Result := NewArray(acUnicode);
  I := 1;
  while I <= Length(S) do
  begin
    { a byte that is no UTF-8 stands for the character with its number }
    if not StringX.FmtUtf8Decode(S, I, Cp, Len) then
      Cp := Ord(S[I]);
    { a wchar_t of two bytes needs a surrogate pair here }
    if (Cp > $FFFF) and (ItemSizeOf(acUnicode) = 2) then
    begin
      Add($D800 + ((Cp - $10000) shr 10));
      Add($DC00 + ((Cp - $10000) and $3FF));
    end
    else
      Add(Cp);
    Inc(I, Len);
  end;
end;

{ one code point as UTF-8 }
function CodePointText(Cp: Integer): string;
begin
  if Cp < $80 then
    Result := Chr(Cp)
  else if Cp < $800 then
    Result := Chr($C0 or (Cp shr 6)) + Chr($80 or (Cp and $3F))
  else if Cp < $10000 then
    Result := Chr($E0 or (Cp shr 12)) + Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F))
  else
    Result := Chr($F0 or (Cp shr 18)) + Chr($80 or ((Cp shr 12) and $3F)) +
      Chr($80 or ((Cp shr 6) and $3F)) + Chr($80 or (Cp and $3F));
end;

{ the raw item of one character }
function CharItem(const C: string): UInt64;
var
  Items: TArrayX;
begin
  Items := WideItems(C);
  if ArrayLength(Items) <> 1 then
    RaiseItem('array item must be unicode character');
  Result := GetRawUInt64(Items, 0);
end;

procedure NeedUnicode(const A: TArrayX);
begin
  if A.TypeCode <> acUnicode then
    RaiseItem('array typecode is not the unicode type');
end;

function ArrayFromText(const S: string): TArrayX;
begin
  Result := WideItems(S);
end;

function ArrayGetChar(const A: TArrayX; Index: Integer): string;
var
  V: UInt64;
begin
  NeedUnicode(A);
  V := GetRawUInt64(A, NormalizeIndex(A, Index, 'array index out of range'));
  { byteswap() makes such items }
  if V > $10FFFF then
    RaiseItem('chr() arg not in range(0x110000)');
  Result := CodePointText(V);
end;

procedure ArraySetChar(var A: TArrayX; Index: Integer; const C: string);
begin
  NeedUnicode(A);
  Index := NormalizeIndex(A, Index, 'array assignment index out of range');
  PutRawUInt64(A, Index, CharItem(C));
end;

procedure ArrayAppendChar(var A: TArrayX; const C: string);
begin
  ArrayInsertChar(A, ArrayLength(A), C);
end;

procedure ArrayInsertChar(var A: TArrayX; Index: Integer; const C: string);
var
  Raw: UInt64;
begin
  NeedUnicode(A);
  { convert first: when it is no character, the array stays as it was }
  Raw := CharItem(C);
  Index := ClampInsertIndex(A, Index);
  GrowBy(A, 1);
  ShiftRightFrom(A, Index, ArrayLength(A) - 1);
  PutRawUInt64(A, Index, Raw);
end;

function ArrayPopChar(var A: TArrayX; Index: Integer): string;
begin
  NeedUnicode(A);
  Index := ResolvePopIndex(A, Index);
  Result := ArrayGetChar(A, Index);
  RemoveAt(A, Index);
end;

{ the place of C from Start on, or -1 }
function FindChar(const A: TArrayX; const C: string;
  Start, Stop: Integer): Integer;
var
  Items: TArrayX;
begin
  Result := Start;
  Items := WideItems(C);
  { a longer or an empty text equals no item, and no text equals a number }
  if (A.TypeCode = acUnicode) and (ArrayLength(Items) = 1) then
    while Result < Stop do
    begin
      if GetRawUInt64(A, Result) = GetRawUInt64(Items, 0) then
        Exit;
      Inc(Result);
    end;
  Result := -1;
end;

procedure ArrayRemoveChar(var A: TArrayX; const C: string);
var
  At: Integer;
begin
  At := FindChar(A, C, 0, ArrayLength(A));
  if At < 0 then
    RaiseItem('array.remove(x): x not in array');
  RemoveAt(A, At);
end;

function ArrayIndexChar(const A: TArrayX; const C: string;
  Start, Stop: Integer): Integer;
begin
  ClampIndexRange(A, Start, Stop);
  Result := FindChar(A, C, Start, Stop);
  if Result < 0 then
    RaiseItem('array.index(x): x not in array');
end;

function ArrayCountChar(const A: TArrayX; const C: string): Integer;
var
  At: Integer;
begin
  Result := 0;
  At := FindChar(A, C, 0, ArrayLength(A));
  while At >= 0 do
  begin
    Inc(Result);
    At := FindChar(A, C, At + 1, ArrayLength(A));
  end;
end;

procedure ArrayFromUnicode(var A: TArrayX; const S: string);
begin
  if A.TypeCode <> acUnicode then
    RaiseItem('fromunicode() may only be called on unicode type arrays');
  ArrayFromBytes(A, WideItems(S).Data);
end;

function ArrayToUnicode(const A: TArrayX): string;
var
  I: Integer;
  V, Next: UInt64;
begin
  if A.TypeCode <> acUnicode then
    RaiseItem('tounicode() may only be called on unicode type arrays');
  Result := '';
  I := 0;
  while I < ArrayLength(A) do
  begin
    V := GetRawUInt64(A, I);
    if V > $10FFFF then
      RaiseItem('character U+' + LowerCase(IntToHex(V, 1)) +
        ' is not in range [U+0000; U+10ffff]');
    { two items of two bytes may be one character }
    if (ItemSizeOf(acUnicode) = 2) and (V >= $D800) and (V <= $DBFF) and
      (I + 1 < ArrayLength(A)) then
    begin
      Next := GetRawUInt64(A, I + 1);
      if (Next >= $DC00) and (Next <= $DFFF) then
      begin
        V := $10000 + ((V - $D800) shl 10) + (Next - $DC00);
        Inc(I);
      end;
    end;
    Result := Result + CodePointText(V);
    Inc(I);
  end;
end;

// ---- Slices -----------------------------------------------------------------

{ PySlice_Unpack and PySlice_AdjustIndices; the result is the length }
function AdjustSlice(const A: TArrayX; var Start, Stop, Step: Int64): Int64;
var
  Size: Int64;

  procedure Clamp(var V: Int64);
  begin
    if V < 0 then
    begin
      Inc(V, Size);
      if V < 0 then
        V := -Ord(Step < 0);
    end
    else if V >= Size then
      V := Size - Ord(Step < 0);
  end;

begin
  if Step = 0 then
    RaiseItem('slice step cannot be zero');
  { the smallest number has no partner above zero }
  if Step < -High(Int64) then
    Step := -High(Int64);
  Size := ArrayLength(A);
  if Start = ARRAY_NONE then
    Start := Ord(Step < 0) * (Size - 1)
  else
    Clamp(Start);
  if Stop <> ARRAY_NONE then
    Clamp(Stop)
  else if Step < 0 then
    Stop := -1
  else
    Stop := Size;
  Result := 0;
  if Step < 0 then
  begin
    if Stop < Start then
      Result := (Start - Stop - 1) div -Step + 1;
  end
  else if Start < Stop then
    Result := (Stop - Start - 1) div Step + 1;
end;

function ArraySlice(const A: TArrayX; Start: Int64; Stop: Int64;
  Step: Int64): TArrayX;
var
  I, Count, Size: Int64;
begin
  Result := NewArray(A.TypeCode);
  Count := AdjustSlice(A, Start, Stop, Step);
  { past this, Start is a valid index }
  if Count = 0 then
    Exit;
  Size := ItemSizeOf(A.TypeCode);
  SetLength(Result.Data, Count * Size);
  if Step = 1 then
    Move(A.Data[Start * Size], Result.Data[0], Count * Size)
  else
    for I := 0 to Count - 1 do
      Move(A.Data[(Start + I * Step) * Size], Result.Data[I * Size], Size);
end;

{ the items from Start to Stop go, and those of Data come }
procedure ReplaceBytes(var A: TArrayX; Start, Stop: Int64;
  const Data: TByteArray);
var
  Fresh: TByteArray;
  Size, Tail: Int64;
begin
  Size := ItemSizeOf(A.TypeCode);
  Tail := Length(A.Data) - Stop * Size;
  Fresh := nil;
  SetLength(Fresh, Start * Size + Length(Data) + Tail);
  { a Move of nothing would still need a first element }
  if Start > 0 then
    Move(A.Data[0], Fresh[0], Start * Size);
  if Length(Data) > 0 then
    Move(Data[0], Fresh[Start * Size], Length(Data));
  if Tail > 0 then
    Move(A.Data[Stop * Size], Fresh[Start * Size + Length(Data)], Tail);
  A.Data := Fresh;
end;

{ take Count items away, from the valid index Start on in steps of Step }
procedure DeleteItems(var A: TArrayX; Start, Step, Count: Int64);
var
  I, J, Size: Int64;
  Fresh: TByteArray;
begin
  if Count = 0 then
    Exit;
  { the same items from the front }
  if Step < 0 then
  begin
    Start := Start + Step * (Count - 1);
    Step := -Step;
  end;
  Size := ItemSizeOf(A.TypeCode);
  Fresh := nil;
  SetLength(Fresh, Length(A.Data) - Count * Size);
  J := 0;
  for I := 0 to ArrayLength(A) - 1 do
    { keep what is before, after and between the items of the slice }
    if (I < Start) or ((I - Start) mod Step <> 0) or
      ((I - Start) div Step >= Count) then
    begin
      Move(A.Data[I * Size], Fresh[J * Size], Size);
      Inc(J);
    end;
  A.Data := Fresh;
end;

procedure ArrayDeleteSlice(var A: TArrayX; Start: Int64; Stop: Int64;
  Step: Int64);
var
  Count: Int64;
begin
  Count := AdjustSlice(A, Start, Stop, Step);
  DeleteItems(A, Start, Step, Count);
end;

procedure ArraySetSlice(var A: TArrayX; Start, Stop, Step: Int64;
  const Values: TArrayX);
var
  I, Count, Needed, Size: Int64;
  Data: TByteArray;
begin
  { AdjustSlice refuses a step of zero, which Python looks at first }
  Count := AdjustSlice(A, Start, Stop, Step);
  if Values.TypeCode <> A.TypeCode then
    RaiseItem('bad argument type for built-in operation');
  { Values may be A itself; the bytes are counted, so they stay as they are }
  Data := Values.Data;
  Needed := ArrayLength(Values);
  if Step = 1 then
  begin
    { for a[2:1] the new items go to 2 }
    if Stop < Start then
      Stop := Start;
    ReplaceBytes(A, Start, Stop, Data);
    Exit;
  end;
  { an empty array deletes, even here }
  if Needed = 0 then
  begin
    DeleteItems(A, Start, Step, Count);
    Exit;
  end;
  if Needed <> Count then
    RaiseItem('attempt to assign array of size ' + IntToStr(Needed) +
      ' to extended slice of size ' + IntToStr(Count));
  Size := ItemSizeOf(A.TypeCode);
  { a dynamic array has no copy on write for its elements }
  A.Data := Copy(A.Data);
  for I := 0 to Count - 1 do
    Move(Data[I * Size], A.Data[(Start + I * Step) * Size], Size);
end;

procedure ArrayDelete(var A: TArrayX; Index: Integer);
begin
  RemoveAt(A, NormalizeIndex(A, Index, 'array assignment index out of range'));
end;

// ---- Joining ----------------------------------------------------------------

function ArrayConcat(const A, B: TArrayX): TArrayX;
begin
  if A.TypeCode <> B.TypeCode then
    RaiseItem('bad argument type for built-in operation');
  Result := NewArray(A.TypeCode);
  Result.Data := ArrayToBytes(A);
  ArrayFromBytes(Result, B.Data);
end;

function ArrayRepeat(const A: TArrayX; Count: Int64): TArrayX;
var
  I: Int64;
  Size: Integer;
begin
  Result := NewArray(A.TypeCode);
  Size := Length(A.Data);
  if (Size = 0) or (Count <= 0) then
    Exit;
  if Count > High(SizeInt) div Size then
    { DOWNPORT: raise -> error code }
    raise EOutOfMemory.Create('array too long');
  SetLength(Result.Data, Size * Count);
  for I := 0 to Count - 1 do
    Move(A.Data[0], Result.Data[I * Size], Size);
end;

procedure ArrayExtend(var A: TArrayX; const B: TArrayX);
begin
  if A.TypeCode <> B.TypeCode then
    RaiseItem('can only extend with array of same kind');
  { a copy, because B may be A itself }
  ArrayFromBytes(A, ArrayToBytes(B));
end;

// ---- Comparing (array_richcompare) ------------------------------------------

{ the first two items that differ, as CompareNumbers has it, or 0; two
  characters are compared by their numbers }
function CompareArrays(const A, B: TArrayX; const Sign: string): Integer;
var
  I, Common: Integer;

  function TypeNameOf(const X: TArrayX): string;
  begin
    if X.TypeCode = acUnicode then
      Result := 'str'
    else if IsFloatTypeCode(X.TypeCode) then
      Result := 'float'
    else
      Result := 'int';
  end;

begin
  Common := ArrayLength(A);
  if ArrayLength(B) < Common then
    Common := ArrayLength(B);
  for I := 0 to Common - 1 do
  begin
    if (A.TypeCode = acUnicode) and (B.TypeCode = acUnicode) then
      Result := CompareBits(GetRawUInt64(A, I), GetRawUInt64(B, I))
    else if (A.TypeCode = acUnicode) or (B.TypeCode = acUnicode) then
    begin
      { a character and a number differ, but none is the smaller one }
      if Sign <> '=' then
        RaiseItem('''' + Sign + ''' not supported between instances of ''' +
          TypeNameOf(A) + ''' and ''' + TypeNameOf(B) + '''');
      Result := 2;
    end
    else
      Result := CompareNumbers(ItemNumber(A, I), ItemNumber(B, I));
    if Result <> 0 then
      Exit;
  end;
  { all the same as far as both go: the shorter one is smaller }
  Result := Ord(ArrayLength(A) > ArrayLength(B)) -
    Ord(ArrayLength(A) < ArrayLength(B));
end;

function ArrayEqual(const A, B: TArrayX): Boolean;
begin
  Result := (ArrayLength(A) = ArrayLength(B)) and
    (CompareArrays(A, B, '=') = 0);
end;

function ArrayLess(const A, B: TArrayX): Boolean;
begin
  Result := CompareArrays(A, B, '<') = -1;
end;

function ArrayLessEqual(const A, B: TArrayX): Boolean;
begin
  Result := CompareArrays(A, B, '<=') <= 0;
end;

function ArrayGreater(const A, B: TArrayX): Boolean;
begin
  Result := CompareArrays(A, B, '>') = 1;
end;

function ArrayGreaterEqual(const A, B: TArrayX): Boolean;
begin
  Result := CompareArrays(A, B, '>=') in [0, 1];
end;

// ---- repr -------------------------------------------------------------------

function ArrayRepr(const A: TArrayX): string;
var
  I: Integer;
begin
  Result := 'array(''' + TypeCodeChar(A.TypeCode) + '''';
  if ArrayLength(A) = 0 then
    Exit(Result + ')');
  if A.TypeCode = acUnicode then
    Exit(Result + ', ' + StringX.PythonReprStr(ArrayToUnicode(A)) + ')');
  Result := Result + ', [';
  for I := 0 to ArrayLength(A) - 1 do
  begin
    if I > 0 then
      Result := Result + ', ';
    if IsFloatTypeCode(A.TypeCode) then
      Result := Result + StringX.PythonReprOf(Json.JsonNumber(
        NumericDoubleAt(A, I)))
    else if IsUnsignedTypeCode(A.TypeCode) then
      Result := Result + UIntToStr(GetRawUInt64(A, I))
    else
      Result := Result + IntToStr(ArrayGetInt64(A, I));
  end;
  Result := Result + '])';
end;

// ---- Files ------------------------------------------------------------------

procedure ArrayFromFile(var A: TArrayX; F: TStream; Count: Int64);
var
  Data: TByteArray;
  Size, Got: Int64;
begin
  if Count < 0 then
    RaiseItem('negative count');
  Size := Count * ItemSizeOf(A.TypeCode);
  Data := nil;
  SetLength(Data, Size);
  Got := 0;
  if Size > 0 then
    Got := F.Read(Data[0], Size);
  SetLength(Data, Got);
  { what is there is added, before the end of the file is an error }
  ArrayFromBytes(A, Data);
  if Got <> Size then
    RaiseItem('read() didn''t return enough bytes');
end;

procedure ArrayToFile(const A: TArrayX; F: TStream);
begin
  if Length(A.Data) > 0 then
    F.WriteBuffer(A.Data[0], Length(A.Data));
end;

procedure ArrayBufferInfo(const A: TArrayX; out Address: Pointer;
  out Count: Integer);
begin
  Address := Pointer(A.Data);
  Count := ArrayLength(A);
end;

end.
