unit Struct;

{ Struct - Free Pascal port of Python's struct module.

  Translated from CPython Modules/_struct.c (the format engine behind
  Lib/struct.py), 3.12 branch, SHA 40533a4, per the Python_to_Pascal
  doctrine: translate the source as closely as possible; documented
  behaviour fills gaps. See NOTICE.md for attribution and the change
  summary (PSF-2.0; full license text in LICENSE-PSF.txt).

    Struct                     TStruct
    pack, pack_into            Pack, PackInto
    unpack, unpack_from        Unpack, UnpackFrom
    iter_unpack                IterUnpack, for a for-in loop
    calcsize, error            CalcSize, EStructError

  Values are given as in Python, Struct.Pack('<ihd5s', [1, -2, 1.5, 'abc']):
  a string stands for bytes, a wide string for a str and nil for None, which
  no format takes. With bytes in an array use PackValues and Bytes(...).
  What comes back are TStructValue records.

  A native format has the sizes of the C of the system that this
  compiles for: long has 8 bytes on 64-bit UNIX (LP64) and 4 on
  64-bit Windows (LLP64) and on 32-bit systems, and n, N and P have
  the size of a pointer. The alignment of a native value is its size,
  which is what the C compilers of the 64-bit targets do (on a 32-bit
  target the alignment of double and long long can be smaller than
  their size; the machine this unit serves is 64-bit).
  OverflowError is
  EStructOverflow, which is an EStructError, too.

  Packing '0p' writes no byte; Python writes one behind the field.

  Pascal additions: PackInts, UnpackDoubles and the others like them take
  and give the numbers as an array of one type. They count the numbers and
  the bytes one by one in their errors.

  Down-port seams:
    - open-array parameters -> pointer+count parameters
    - default parameter values -> explicit overloads
    - dynamic arrays (TByteArray etc.) -> caller buffers + count
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EStructError = class(EArgumentException);
  { the OverflowError of a float that is too large }
  EStructOverflow = class(EStructError);
  TByteArray = PyTypes.TByteArray;
  TBytesArray = array of TByteArray;
  TInt64Array = PyTypes.TInt64Array;
  TUInt64Array = PyTypes.TUInt64Array;
  TDoubleArray = PyTypes.TDoubleArray;

  { int, float, bytes and bool; the last two are never packed or given }
  TStructKind = (skInt, skFloat, skBytes, skBool, skNone, skText);

  { one value of a record }
  TStructValue = record
    Kind: TStructKind;
    { of an int: below 0. Bits has its lowest 64 bits, that is Int64(Bits)
      if it is negative. For a bool Bits is 0 or 1. }
    Negative: Boolean;
    Bits: UInt64;
    Float: Double;
    Bytes: TByteArray;
  end;
  TStructValues = array of TStructValue;

  TStructIterator = class;

  { a field of a format: formatcode of C }
  TStructField = record
    Code: Char;
    Count: Int64;    { how many values; 1 for s and p }
    Size: Int64;     { of one value }
    Offset: Int64;
  end;

  { Struct: a compiled format }
  TStruct = class
  private
    FFormat: string;
    FFields: array of TStructField;
    FSize, FCount: Int64;
    FNative, FBigEndian: Boolean;
    procedure Parse;
    procedure PackOne(const F: TStructField; P: PByte;
      const V: TStructValue);
    procedure PackAt(P: PByte; const Values: array of TStructValue);
    function UnpackAt(P: PByte): TStructValues;
    { a pointer to the place in Buffer; What is the name of the routine }
    function Locate(const Buffer: TByteArray; Offset: Int64;
      Packing: Boolean): PByte;
  public
    constructor Create(const AFormat: string);
    function Pack(const Values: array of const): TByteArray;
    function PackValues(const Values: array of TStructValue): TByteArray;
    { a negative Offset counts from the end of Buffer }
    procedure PackInto(var Buffer: TByteArray; Offset: Int64;
      const Values: array of const);
    procedure PackValuesInto(var Buffer: TByteArray; Offset: Int64;
      const Values: array of TStructValue);
    function Unpack(const Data: TByteArray): TStructValues;
    function UnpackFrom(const Data: TByteArray; Offset: Int64 = 0):
      TStructValues;
    { for Values in S.IterUnpack(Data) do. Data without the loop is the
      caller's to free. }
    function IterUnpack(const Data: TByteArray): TStructIterator;
    property Format: string read FFormat;
    property Size: Int64 read FSize;
    { the number of values }
    property Count: Int64 read FCount;
  end;

  { unpack_iterator; its enumerator frees it }
  TStructIterator = class
  private
    FStruct: TStruct;
    FOwned: TStruct;
    FData: TByteArray;
    FIndex: Int64;
    FCurrent: TStructValues;
  public
    destructor Destroy; override;
    function GetEnumerator: TStructIterator;
    { next(): False at the end }
    function MoveNext: Boolean;
    { __length_hint__: how many records are left }
    function LengthHint: Int64;
    property Current: TStructValues read FCurrent;
  end;

function CalcSize(const Fmt: string): Int64;
function Pack(const Fmt: string; const Values: array of const): TByteArray;
function PackValues(const Fmt: string; const Values: array of TStructValue):
  TByteArray;
procedure PackInto(const Fmt: string; var Buffer: TByteArray;
  Offset: Int64; const Values: array of const);
function Unpack(const Fmt: string; const Data: TByteArray): TStructValues;
function UnpackFrom(const Fmt: string; const Data: TByteArray;
  Offset: Int64 = 0): TStructValues;
function IterUnpack(const Fmt: string; const Data: TByteArray):
  TStructIterator;

{ values for PackValues }
function Int(V: Int64): TStructValue;
function UInt(V: UInt64): TStructValue;
function Float(V: Double): TStructValue;
function Bytes(const V: TByteArray): TStructValue;
function Bool(V: Boolean): TStructValue;
{ from the item of an array of const }
function ValueOf(const V: TVarRec): TStructValue;

{ what a value holds; an EStructError if it has another kind, or if the
  number does not fit }
function AsInt64(const V: TStructValue): Int64;
function AsUInt64(const V: TStructValue): UInt64;
{ of a float or an int }
function AsDouble(const V: TStructValue): Double;
function AsBytes(const V: TStructValue): TByteArray;
function AsBool(const V: TStructValue): Boolean;
{ repr() of a value and of a tuple of them }
function ReprValue(const V: TStructValue): string;
function ReprValues(const Values: array of TStructValue): string;

procedure PackInts(const Fmt: string; const Values: array of Int64;
  const ByteFields: array of TByteArray; out Result: TByteArray);
procedure PackUInts(const Fmt: string; const Values: array of UInt64;
  const ByteFields: array of TByteArray; out Result: TByteArray);
procedure PackDoubles(const Fmt: string;
  const Values: array of Double;
  const ByteFields: array of TByteArray; out Result: TByteArray);

procedure UnpackInts(const Fmt: string; const Data: TByteArray;
  out Values: TInt64Array; out ByteFields: TBytesArray);
procedure UnpackUInts(const Fmt: string; const Data: TByteArray;
  out Values: TUInt64Array; out ByteFields: TBytesArray);
procedure UnpackDoubles(const Fmt: string; const Data: TByteArray;
  out Values: TDoubleArray; out ByteFields: TBytesArray);

procedure UnpackFromInts(const Fmt: string; const Data: TByteArray;
  Offset: Int64; out Values: TInt64Array; out ByteFields: TBytesArray);
procedure UnpackFromUInts(const Fmt: string; const Data: TByteArray;
  Offset: Int64; out Values: TUInt64Array; out ByteFields: TBytesArray);
procedure UnpackFromDoubles(const Fmt: string; const Data: TByteArray;
  Offset: Int64; out Values: TDoubleArray; out ByteFields: TBytesArray);

implementation

uses
  MathX, StringX, Json;

{ ---- Formats ---- }

function StructSpace(C: Char): Boolean;
begin
  Result := C in [' ', #9, #10, #11, #12, #13];
end;

const
  { sizeof(long) of the C of the system that this compiles for: 8 on
    LP64 (64-bit UNIX), 4 on LLP64 (64-bit Windows) and on 32-bit
    systems. sizeof(void *) and sizeof(size_t) are SizeOf(Pointer). }
  {$IF Defined(CPU64) and not Defined(WINDOWS)}
  CNativeLong = 8;
  {$ELSE}
  CNativeLong = 4;
  {$ENDIF}

{ the size of a value, or 0 for a letter that is none. Native has the
  sizes of the C of the system, and some codes of its own. }
function CodeSize(Code: Char; Native: Boolean): Integer;
begin
  case Code of
    'x', 'b', 'B', 'c', 's', 'p', '?': Result := 1;
    'h', 'H', 'e': Result := 2;
    'i', 'I', 'f': Result := 4;
    'l', 'L': if Native then Result := CNativeLong else Result := 4;
    'q', 'Q', 'd': Result := 8;
    'n', 'N', 'P':
      if Native then
        Result := SizeOf(Pointer)
      else
        Result := 0;
  else
    Result := 0;
  end;
end;

constructor TStruct.Create(const AFormat: string);
begin
  inherited Create;
  FFormat := AFormat;
  Parse;
end;

{ prepare_s, in one pass }
procedure TStruct.Parse;
var
  P, Item: Integer;
  Num: Int64;
  C: Char;
  F: TStructField;

  procedure Overflow;
  begin
    { DOWNPORT: raise -> error code }
    raise EStructError.Create('total struct size too long');
  end;

begin
  if Pos(#0, FFormat) > 0 then
    { DOWNPORT: raise -> error code }
    raise EStructError.Create('embedded null character');
  { whichtable }
  P := 1;
  FNative := True;
  if FFormat <> '' then
  begin
    FNative := not (FFormat[1] in ['<', '>', '!', '=']);
    FBigEndian := (FFormat[1] in ['>', '!'])
      {$IFDEF ENDIAN_BIG} or (FFormat[1] <> '<'){$ENDIF};
    if not FNative or (FFormat[1] = '@') then
      Inc(P);
  end;
  while P <= Length(FFormat) do
  begin
    C := FFormat[P];
    Inc(P);
    if StructSpace(C) then
      Continue;
    { no number means once }
    Num := 1;
    if C in ['0'..'9'] then
    begin
      Num := Ord(C) - Ord('0');
      while (P <= Length(FFormat)) and (FFormat[P] in ['0'..'9']) do
      begin
        Item := Ord(FFormat[P]) - Ord('0');
        if Num > (High(Int64) - Item) div 10 then
          Overflow;
        Num := Num * 10 + Item;
        Inc(P);
      end;
      if P > Length(FFormat) then
        { DOWNPORT: raise -> error code }
        raise EStructError.Create(
          'repeat count given without format specifier');
      C := FFormat[P];
      Inc(P);
    end;
    Item := CodeSize(C, FNative);
    if Item = 0 then
      { DOWNPORT: raise -> error code }
      raise EStructError.Create('bad char in struct format');
    { only native values begin at a multiple of their size }
    if FNative and (FSize mod Item > 0) then
    begin
      if Item - FSize mod Item > High(Int64) - FSize then
        Overflow;
      Inc(FSize, Item - FSize mod Item);
    end;
    if Num > (High(Int64) - FSize) div Item then
      Overflow;
    F.Code := C;
    F.Offset := FSize;
    F.Count := Num;
    F.Size := Item;
    Inc(FSize, Num * Item);
    case C of
      { bytes that are only skipped }
      'x': Continue;
      { the number is the length, not a repetition }
      's', 'p':
        begin
          F.Count := 1;
          F.Size := Num;
        end;
    else
      if Num = 0 then
        Continue;
    end;
    Inc(FCount, F.Count);
    SetLength(FFields, Length(FFields) + 1);
    FFields[High(FFields)] := F;
  end;
end;

{ ---- Half float conversion ---- }

function DoubleToHalfBits(V: Double): UInt32;
var
  Bits: UInt64;
  Sign, ExpF, Frac: UInt64;
  E: Integer;
  Half: UInt32;
  Shift: Integer;
  Dropped, Halfway: UInt64;
  Mant: UInt64;
begin
  { look at the bits of the number }
  Move(V, Bits, SizeOf(Bits));
  Sign := (Bits shr 63) and 1;
  ExpF := (Bits shr 52) and $7FF;
  Frac := Bits and UInt64($FFFFFFFFFFFFF);
  { infinity or NaN }
  if ExpF = $7FF then
  begin
    if Frac <> 0 then
      Result := UInt32((Sign shl 15) or $7E00)
    else
      Result := UInt32((Sign shl 15) or $7C00);
    Exit;
  end;
  { without the shift of the exponent }
  E := Integer(ExpF) - 1023;
  if E >= 16 then
  begin
    { overflow: caller converts finite->inf into a range error }
    Result := UInt32((Sign shl 15) or $7C00);
    Exit;
  end;
  if E >= -14 then
  begin
    Half := UInt32((Sign shl 15) or UInt64(E + 15) shl 10 or
      (Frac shr 42));
    { the bits that do not fit }
    Dropped := Frac and UInt64($3FFFFFFFFFF);
    Halfway := UInt64(1) shl 41;
    { round to the nearest, and to the even one in the middle }
    if (Dropped > Halfway) or
        ((Dropped = Halfway) and ((Half and 1) <> 0)) then
      Inc(Half);
    Result := Half;
    Exit;
  end;
  { too small: zero with its sign }
  if E < -25 then
  begin
    Result := UInt32(Sign shl 15);
    Exit;
  end;
  { subnormal half: value = Mant * 2^(E-52), Mant includes hidden bit }
  Mant := Frac or (UInt64(1) shl 52);
  Shift := 28 - E;
  Half := UInt32(Sign shl 15) or UInt32(Mant shr Shift);
  Dropped := Mant and ((UInt64(1) shl Shift) - 1);
  Halfway := UInt64(1) shl (Shift - 1);
  if (Dropped > Halfway) or
      ((Dropped = Halfway) and ((Half and 1) <> 0)) then
    Inc(Half);
  Result := Half;
end;

function HalfBitsToDouble(H: UInt32): Double;
var
  Sign, ExpF, Frac: UInt64;
  Bits: UInt64;
  D: Double;
begin
  Sign := (H shr 15) and 1;
  ExpF := (H shr 10) and $1F;
  Frac := H and $3FF;
  { infinity or NaN }
  if ExpF = $1F then
  begin
    if Frac = 0 then
      Bits := (Sign shl 63) or UInt64($7FF0000000000000)
    else
      { keep the bits of a NaN }
      Bits := (Sign shl 63) or UInt64($7FF0000000000000) or
        (Frac shl 42);
    Move(Bits, Result, SizeOf(Result));
    Exit;
  end;
  if ExpF = 0 then
  begin
    { subnormal (or zero): exact value Frac * 2^-24 }
    D := Frac;
    Result := D * 5.9604644775390625e-08;  { 2^-24 }
    if Sign <> 0 then
      Result := -Result;
    Exit;
  end;
  { 1008 changes the shift from 15 to 1023 }
  Bits := (Sign shl 63) or ((ExpF + 1008) shl 52) or (Frac shl 42);
  Move(Bits, Result, SizeOf(Result));
end;

{ ---- Byte order primitives ---- }

procedure PutUInt(Data: PByte; V: UInt64; Size: Integer; BigEndian: Boolean);
var
  I: Integer;
begin
  { the high byte first }
  if BigEndian then
  begin
    { begin with the low byte at the far end }
    for I := Size - 1 downto 0 do
    begin
      Data[I] := Byte(V and $FF);
      V := V shr 8;
    end;
  end
  else
  begin
    for I := 0 to Size - 1 do
    begin
      Data[I] := Byte(V and $FF);
      V := V shr 8;
    end;
  end;
end;

function GetUInt(Data: PByte; Size: Integer; BigEndian: Boolean): UInt64;
var
  I: Integer;
begin
  Result := 0;
  if BigEndian then
  begin
    for I := 0 to Size - 1 do
      { the high byte comes first in both loops }
      Result := (Result shl 8) or Data[I];
  end
  else
  begin
    for I := Size - 1 downto 0 do
      Result := (Result shl 8) or Data[I];
  end;
end;

function SignExtend(V: UInt64; Size: Integer): Int64;
var
  Bits: Integer;
begin
  Bits := Size * 8;
  if Bits < 64 then
  begin
    { the highest bit is the sign, so fill up with ones }
    if (V and (UInt64(1) shl (Bits - 1))) <> 0 then
      V := V or (UInt64($FFFFFFFFFFFFFFFF) shl Bits);
  end;
  Result := Int64(V);
end;

{ ---- Values ---- }

function Int(V: Int64): TStructValue;
begin
  Result := Default(TStructValue);
  Result.Negative := V < 0;
  Result.Bits := UInt64(V);
end;

function UInt(V: UInt64): TStructValue;
begin
  Result := Default(TStructValue);
  Result.Bits := V;
end;

function Float(V: Double): TStructValue;
begin
  Result := Default(TStructValue);
  Result.Kind := skFloat;
  Result.Float := V;
end;

function Bytes(const V: TByteArray): TStructValue;
begin
  Result := Default(TStructValue);
  Result.Kind := skBytes;
  Result.Bytes := V;
end;

function Bool(V: Boolean): TStructValue;
begin
  Result := Default(TStructValue);
  Result.Kind := skBool;
  Result.Bits := Ord(V);
end;

function BytesOfText(const S: RawByteString): TStructValue;
begin
  Result := Bytes(nil);
  SetLength(Result.Bytes, Length(S));
  if S <> '' then
    Move(S[1], Result.Bytes[0], Length(S));
end;

function ValueOf(const V: TVarRec): TStructValue;
begin
  case V.VType of
    vtInteger: Result := Int(V.VInteger);
    vtInt64: Result := Int(V.VInt64^);
    vtQWord: Result := UInt(V.VQWord^);
    vtBoolean: Result := Bool(V.VBoolean);
    vtExtended: Result := Float(V.VExtended^);
    vtChar: Result := BytesOfText(V.VChar);
    vtString: Result := BytesOfText(V.VString^);
    vtPChar: Result := BytesOfText(V.VPChar);
    vtAnsiString: Result := BytesOfText(RawByteString(V.VAnsiString));
  else
    { None, or a str if there is something }
    Result := Default(TStructValue);
    Result.Kind := skNone;
    if (V.VType <> vtPointer) or (V.VPointer <> nil) then
      Result.Kind := skText;
  end;
end;

function ValuesOf(const Values: array of const): TStructValues;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Values));
  for I := 0 to High(Values) do
    Result[I] := ValueOf(Values[I]);
end;

procedure NotInteger;
begin
  { DOWNPORT: raise -> error code }
  raise EStructError.Create('required argument is not an integer');
end;

function AsInt64(const V: TStructValue): Int64;
begin
  if not (V.Kind in [skInt, skBool]) then
    NotInteger;
  if not V.Negative and (V.Bits > UInt64(High(Int64))) then
    { DOWNPORT: raise -> error code }
    raise EStructError.Create('int too large to convert');
  Result := Int64(V.Bits);
end;

function AsUInt64(const V: TStructValue): UInt64;
begin
  if not (V.Kind in [skInt, skBool]) then
    NotInteger;
  if V.Negative then
    { DOWNPORT: raise -> error code }
    raise EStructError.Create('can''t convert negative int to unsigned');
  Result := V.Bits;
end;

{ PyFloat_AsDouble }
function AsDouble(const V: TStructValue): Double;
begin
  case V.Kind of
    skFloat: Result := V.Float;
    skInt, skBool:
      if V.Negative or (V.Bits <= UInt64(High(Int64))) then
        Result := Int64(V.Bits)
      else
      begin
        { half of it, where the lowest bit only says which way to round }
        Result := Int64((V.Bits shr 1) or (V.Bits and 1));
        Result := 2 * Result;
      end;
  else
    { DOWNPORT: raise -> error code }
    raise EStructError.Create('required argument is not a float');
  end;
end;

function AsBytes(const V: TStructValue): TByteArray;
begin
  if V.Kind <> skBytes then
    { DOWNPORT: raise -> error code }
    raise EStructError.Create('required argument is not a bytes object');
  Result := V.Bytes;
end;

{ PyObject_IsTrue }
function AsBool(const V: TStructValue): Boolean;
begin
  case V.Kind of
    skInt, skBool: Result := V.Bits <> 0;
    { a NaN is true }
    skFloat: Result := MathX.IsNan(V.Float) or (V.Float <> 0);
    skBytes: Result := V.Bytes <> nil;
  else
    Result := V.Kind = skText;
  end;
end;

function ReprValue(const V: TStructValue): string;
var
  S: RawByteString;
begin
  case V.Kind of
    skInt:
      if V.Negative then
        Result := IntToStr(Int64(V.Bits))
      else
        Result := UIntToStr(V.Bits);
    skFloat: Result := Json.PythonFloatRepr(V.Float);
    skBytes:
      begin
        S := '';
        SetLength(S, Length(V.Bytes));
        if V.Bytes <> nil then
          Move(V.Bytes[0], S[1], Length(V.Bytes));
        Result := StringX.PythonReprBytes(S);
      end;
    skBool:
      if V.Bits <> 0 then
        Result := 'True'
      else
        Result := 'False';
  else
    Result := 'None';
  end;
end;

function ReprValues(const Values: array of TStructValue): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Values) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + ReprValue(Values[I]);
  end;
  { a tuple of one value }
  if Length(Values) = 1 then
    Result := Result + ',';
  Result := '(' + Result + ')';
end;

{ ---- Packing ---- }

{ _range_error }
procedure RangeError(const F: TStructField; Unsigned: Boolean);
var
  Largest: UInt64;
begin
  Largest := High(UInt64) shr (64 - 8 * F.Size);
  if Unsigned then
    { DOWNPORT: raise -> error code }
    raise EStructError.CreateFmt('''%s'' format requires 0 <= number <= %u',
      [F.Code, Largest]);
  Largest := Largest shr 1;
  { DOWNPORT: raise -> error code }
  raise EStructError.CreateFmt('''%s'' format requires %d <= number <= %d',
    [F.Code, not Int64(Largest), Int64(Largest)]);
end;

procedure FloatTooLarge(Code: Char; Kind: TStructKind);
begin
  if Kind <> skFloat then
    { DOWNPORT: raise -> error code }
    raise EStructError.Create('int too large to convert');
  { DOWNPORT: raise -> error code }
  raise EStructOverflow.CreateFmt('float too large to pack with %s format',
    [Code]);
end;

{ the bits of the short form of a double; an infinity if it is too large.
  A NaN goes without the processor, which may raise an error. }
function SingleBits(V: Double): UInt32;
const
  { half way from the largest Single to the next power of 2 }
  TOO_LARGE = UInt64($47EFFFFFF0000000);
var
  S: Single;
  Raw, Number: UInt64;
begin
  Move(V, Raw, SizeOf(V));
  Number := Raw and UInt64($7FFFFFFFFFFFFFFF);
  Result := 0;
  if Number > UInt64($7FF0000000000000) then
    Result := $7FC00000 or UInt32((Number shr 29) and $3FFFFF)
  else if Number >= TOO_LARGE then
    Result := $7F800000
  else
  begin
    S := V;
    Move(S, Result, SizeOf(S));
  end;
  Result := (Result and $7FFFFFFF) or (UInt32(Raw shr 63) shl 31);
end;

function BitsToFloat(Bits: UInt32): TStructValue;
var
  S: Single;
  Raw: UInt64;
begin
  if Bits and $7FFFFFFF > $7F800000 then
  begin
    { a NaN, see above }
    Raw := (UInt64(Bits and $80000000) shl 32) or
      UInt64($7FF8000000000000) or (UInt64(Bits and $3FFFFF) shl 29);
    Result := Float(0);
    Move(Raw, Result.Float, SizeOf(Raw));
    Exit;
  end;
  Move(Bits, S, SizeOf(S));
  Result := Float(S);
end;

procedure TStruct.PackOne(const F: TStructField; P: PByte;
  const V: TStructValue);
var
  Limit, Bits: UInt64;
  D: Double;
  N: Int64;
begin
  case F.Code of
    'b', 'h', 'i', 'l', 'q', 'n':
      begin
        if not (V.Kind in [skInt, skBool]) then
          NotInteger;
        { the largest number, whose bits the smallest has turned round }
        Limit := High(UInt64) shr (65 - 8 * F.Size);
        if V.Negative then
          Bits := not V.Bits
        else
          Bits := V.Bits;
        if Bits > Limit then
          RangeError(F, False);
        PutUInt(P, V.Bits, F.Size, FBigEndian);
      end;
    'B', 'H', 'I', 'L', 'Q', 'N', 'P':
      begin
        if not (V.Kind in [skInt, skBool]) then
          NotInteger;
        { an address may be negative }
        if (F.Code <> 'P') and (V.Negative or
          (V.Bits > High(UInt64) shr (64 - 8 * F.Size))) then
          RangeError(F, True);
        PutUInt(P, V.Bits, F.Size, FBigEndian);
      end;
    'c':
      begin
        if (V.Kind <> skBytes) or (Length(V.Bytes) <> 1) then
          { DOWNPORT: raise -> error code }
          raise EStructError.Create(
            'char format requires a bytes object of length 1');
        P^ := V.Bytes[0];
      end;
    '?': P^ := Ord(AsBool(V));
    'e':
      begin
        D := AsDouble(V);
        Bits := DoubleToHalfBits(D);
        { a number must not become infinite }
        if (Bits and $7FFF = $7C00) and MathX.IsFinite(D) then
          FloatTooLarge('e', V.Kind);
        PutUInt(P, Bits, 2, FBigEndian);
      end;
    'f':
      begin
        D := AsDouble(V);
        Bits := SingleBits(D);
        { in a native format the C compiler does it, and nobody asks }
        if (Bits and $7FFFFFFF = $7F800000) and MathX.IsFinite(D) and
          not FNative then
          FloatTooLarge('f', V.Kind);
        PutUInt(P, Bits, 4, FBigEndian);
      end;
    'd':
      begin
        D := AsDouble(V);
        Move(D, Bits, SizeOf(D));
        PutUInt(P, Bits, 8, FBigEndian);
      end;
    's', 'p':
      begin
        if V.Kind <> skBytes then
          { DOWNPORT: raise -> error code }
          raise EStructError.CreateFmt(
            'argument for ''%s'' must be a bytes object', [F.Code]);
        { longer data is cut off, shorter data leaves zeros }
        N := Length(V.Bytes);
        if F.Code = 's' then
        begin
          if N > F.Size then
            N := F.Size;
          if N > 0 then
            Move(V.Bytes[0], P^, N);
        end
        else if F.Size > 0 then
        begin
          if N > F.Size - 1 then
            N := F.Size - 1;
          if N > 0 then
            Move(V.Bytes[0], P[1], N);
          { one byte cannot tell more, but all the data is kept }
          if N > 255 then
            N := 255;
          P^ := N;
        end;
      end;
  end;
end;

{ s_pack_internal }
procedure TStruct.PackAt(P: PByte; const Values: array of TStructValue);
var
  F: TStructField;
  I: Integer;
  J: Int64;
begin
  if FSize > 0 then
    FillChar(P^, FSize, 0);
  I := 0;
  for F in FFields do
  begin
    J := 0;
    while J < F.Count do
    begin
      PackOne(F, P + F.Offset + J * F.Size, Values[I]);
      Inc(I);
      Inc(J);
    end;
  end;
end;

function TStruct.PackValues(const Values: array of TStructValue): TByteArray;
begin
  if Length(Values) <> FCount then
    { DOWNPORT: raise -> error code }
    raise EStructError.CreateFmt(
      'pack expected %d items for packing (got %d)',
      [FCount, Length(Values)]);
  Result := nil;
  SetLength(Result, FSize);
  PackAt(PByte(Result), Values);
end;

function TStruct.Pack(const Values: array of const): TByteArray;
begin
  Result := PackValues(ValuesOf(Values));
end;

function TStruct.Locate(const Buffer: TByteArray; Offset: Int64;
  Packing: Boolean): PByte;
const
  SHORT: array[Boolean] of string = ('not enough data to unpack',
    'no space to pack');
  NAMES: array[Boolean] of string = ('unpack', 'pack');
  ROUTINES: array[Boolean] of string = ('unpack_from', 'pack_into');
var
  Len: Int64;
begin
  Len := Length(Buffer);
  if Offset < 0 then
  begin
    { Check that negative offset is low enough to fit data }
    if Offset + FSize > 0 then
      { DOWNPORT: raise -> error code }
      raise EStructError.CreateFmt('%s %d bytes at offset %d',
        [SHORT[Packing], FSize, Offset]);
    { Check that negative offset is not crossing buffer boundary }
    if Offset + Len < 0 then
      { DOWNPORT: raise -> error code }
      raise EStructError.CreateFmt(
        'offset %d out of range for %d-byte buffer', [Offset, Len]);
    Inc(Offset, Len);
  end;
  if Len - Offset < FSize then
    { DOWNPORT: raise -> error code }
    raise EStructError.CreateFmt('%s requires a buffer of at least %u ' +
      'bytes for %sing %d bytes at offset %d (actual buffer size is %d)',
      [ROUTINES[Packing], UInt64(FSize) + UInt64(Offset), NAMES[Packing],
      FSize, Offset, Len]);
  Result := PByte(Buffer) + Offset;
end;

procedure TStruct.PackValuesInto(var Buffer: TByteArray; Offset: Int64;
  const Values: array of TStructValue);
begin
  if Length(Values) <> FCount then
    { DOWNPORT: raise -> error code }
    raise EStructError.CreateFmt(
      'pack_into expected %d items for packing (got %d)',
      [FCount, Length(Values)]);
  { another array may share these bytes }
  SetLength(Buffer, Length(Buffer));
  PackAt(Locate(Buffer, Offset, True), Values);
end;

procedure TStruct.PackInto(var Buffer: TByteArray; Offset: Int64;
  const Values: array of const);
begin
  PackValuesInto(Buffer, Offset, ValuesOf(Values));
end;

{ ---- Unpacking ---- }

{ s_unpack_internal }
function TStruct.UnpackAt(P: PByte): TStructValues;
var
  F: TStructField;
  I: Integer;
  J, N: Int64;
  Q: PByte;
  Raw: UInt64;
  D: Double;
  Data: TByteArray;
begin
  Result := nil;
  SetLength(Result, FCount);
  I := 0;
  for F in FFields do
  begin
    J := 0;
    while J < F.Count do
    begin
      Q := P + F.Offset + J * F.Size;
      Raw := 0;
      if not (F.Code in ['s', 'p']) then
        Raw := GetUInt(Q, F.Size, FBigEndian);
      case F.Code of
        'b', 'h', 'i', 'l', 'q', 'n':
          Result[I] := Int(SignExtend(Raw, F.Size));
        '?': Result[I] := Bool(Raw <> 0);
        'e': Result[I] := Float(HalfBitsToDouble(UInt32(Raw)));
        'f': Result[I] := BitsToFloat(UInt32(Raw));
        'd':
          begin
            Move(Raw, D, SizeOf(D));
            Result[I] := Float(D);
          end;
        'c', 's', 'p':
          begin
            N := F.Size;
            if F.Code = 'p' then
            begin
              N := 0;
              if F.Size > 0 then
                N := Q^;
              { a wrong length must not lead out of the field }
              if N >= F.Size then
                N := F.Size - 1;
              if N < 0 then
                N := 0;
              Inc(Q);
            end;
            Data := nil;
            SetLength(Data, N);
            if N > 0 then
              Move(Q^, Data[0], N);
            Result[I] := Bytes(Data);
          end;
      else
        Result[I] := UInt(Raw);
      end;
      Inc(I);
      Inc(J);
    end;
  end;
end;

function TStruct.Unpack(const Data: TByteArray): TStructValues;
begin
  if Length(Data) <> FSize then
    { DOWNPORT: raise -> error code }
    raise EStructError.CreateFmt('unpack requires a buffer of %d bytes',
      [FSize]);
  Result := UnpackAt(PByte(Data));
end;

function TStruct.UnpackFrom(const Data: TByteArray; Offset: Int64):
  TStructValues;
begin
  Result := UnpackAt(Locate(Data, Offset, False));
end;

function TStruct.IterUnpack(const Data: TByteArray): TStructIterator;
begin
  if FSize = 0 then
    { DOWNPORT: raise -> error code }
    raise EStructError.Create(
      'cannot iteratively unpack with a struct of length 0');
  if Length(Data) mod FSize <> 0 then
    { DOWNPORT: raise -> error code }
    raise EStructError.CreateFmt('iterative unpacking requires a buffer ' +
      'of a multiple of %d bytes', [FSize]);
  Result := TStructIterator.Create;
  Result.FStruct := Self;
  Result.FData := Data;
end;

destructor TStructIterator.Destroy;
begin
  FOwned.Free;
  inherited Destroy;
end;

function TStructIterator.GetEnumerator: TStructIterator;
begin
  Result := Self;
end;

function TStructIterator.MoveNext: Boolean;
begin
  Result := FIndex < Length(FData);
  if not Result then
    Exit;
  FCurrent := FStruct.UnpackAt(PByte(FData) + FIndex);
  Inc(FIndex, FStruct.FSize);
end;

function TStructIterator.LengthHint: Int64;
begin
  Result := (Length(FData) - FIndex) div FStruct.FSize;
end;

{ ---- Functions of the module ---- }

function CalcSize(const Fmt: string): Int64;
var
  S: TStruct;
begin
  S := TStruct.Create(Fmt);
  Result := S.Size;
  S.Free;
end;

function PackValues(const Fmt: string; const Values: array of TStructValue):
  TByteArray;
var
  S: TStruct;
begin
  S := TStruct.Create(Fmt);
  try
    Result := S.PackValues(Values);
  finally
    S.Free;
  end;
end;

function Pack(const Fmt: string; const Values: array of const): TByteArray;
begin
  Result := PackValues(Fmt, ValuesOf(Values));
end;

procedure PackInto(const Fmt: string; var Buffer: TByteArray;
  Offset: Int64; const Values: array of const);
var
  S: TStruct;
begin
  S := TStruct.Create(Fmt);
  try
    S.PackInto(Buffer, Offset, Values);
  finally
    S.Free;
  end;
end;

function Unpack(const Fmt: string; const Data: TByteArray): TStructValues;
var
  S: TStruct;
begin
  S := TStruct.Create(Fmt);
  try
    Result := S.Unpack(Data);
  finally
    S.Free;
  end;
end;

function UnpackFrom(const Fmt: string; const Data: TByteArray;
  Offset: Int64): TStructValues;
var
  S: TStruct;
begin
  S := TStruct.Create(Fmt);
  try
    Result := S.UnpackFrom(Data, Offset);
  finally
    S.Free;
  end;
end;

function IterUnpack(const Fmt: string; const Data: TByteArray):
  TStructIterator;
var
  S: TStruct;
begin
  S := TStruct.Create(Fmt);
  try
    Result := S.IterUnpack(Data);
    Result.FOwned := S;
  except
    S.Free;
    raise;
  end;
end;

{ ---- Numbers of one type ---- }

type
  TNumberKind = (nkInts, nkUInts, nkDoubles);

{ the numbers and the bytes in the order of the format }
procedure Merge(const Fmt: string; Kind: TNumberKind;
  const Numbers: TStructValues; const ByteFields: array of TByteArray;
  out Data: TByteArray);
var
  S: TStruct;
  F: TStructField;
  Values: TStructValues;
  I, N, B: Integer;
  J, NumberCount, BytesCount: Int64;

  procedure CheckCount(Expected, Got: Int64);
  begin
    if Expected <> Got then
      { DOWNPORT: raise -> error code }
      raise EStructError.CreateFmt(
        'pack expected %d items for packing (got %d)', [Expected, Got]);
  end;

begin
  S := TStruct.Create(Fmt);
  try
    BytesCount := 0;
    for F in S.FFields do
      if F.Code in ['s', 'p', 'c'] then
        Inc(BytesCount, F.Count);
    NumberCount := S.FCount - BytesCount;
    CheckCount(NumberCount, Length(Numbers));
    CheckCount(BytesCount, Length(ByteFields));
    Values := nil;
    SetLength(Values, S.FCount);
    I := 0;
    N := 0;
    B := 0;
    for F in S.FFields do
    begin
      J := 0;
      while J < F.Count do
      begin
        if F.Code in ['s', 'p', 'c'] then
        begin
          Values[I] := Bytes(ByteFields[B]);
          Inc(B);
        end
        else
        begin
          if (F.Code in ['e', 'f', 'd']) and (Kind <> nkDoubles) then
            { DOWNPORT: raise -> error code }
            raise EStructError.Create(
              'float field in PackInts/PackUInts format');
          if not (F.Code in ['e', 'f', 'd']) and (Kind = nkDoubles) then
            { DOWNPORT: raise -> error code }
            raise EStructError.Create(
              'integer field in PackDoubles format');
          Values[I] := Numbers[N];
          Inc(N);
        end;
        Inc(I);
        Inc(J);
      end;
    end;
    Data := S.PackValues(Values);
  finally
    S.Free;
  end;
end;

{ the other way round }
procedure Split(Kind: TNumberKind;
  const Values: TStructValues; out Ints: TInt64Array;
  out UInts: TUInt64Array; out Doubles: TDoubleArray;
  out ByteFields: TBytesArray);
var
  V: TStructValue;
begin
  Ints := nil;
  UInts := nil;
  Doubles := nil;
  ByteFields := nil;
  for V in Values do
    case V.Kind of
      skBytes: Insert(V.Bytes, ByteFields, Length(ByteFields));
      skFloat:
        begin
          if Kind <> nkDoubles then
            { DOWNPORT: raise -> error code }
            raise EStructError.Create(
              'float field in UnpackInts/UnpackUInts format');
          Insert(V.Float, Doubles, Length(Doubles));
        end;
    else
      case Kind of
        { the bits as they are, also if the number needs all 64 }
        nkInts: Insert(Int64(V.Bits), Ints, Length(Ints));
        nkUInts: Insert(V.Bits, UInts, Length(UInts));
      else
        { DOWNPORT: raise -> error code }
        raise EStructError.Create(
          'integer field in UnpackDoubles format');
      end;
    end;
end;

procedure PackInts(const Fmt: string; const Values: array of Int64;
  const ByteFields: array of TByteArray; out Result: TByteArray);
var
  Numbers: TStructValues;
  I: Integer;
begin
  Numbers := nil;
  SetLength(Numbers, Length(Values));
  for I := 0 to High(Values) do
    Numbers[I] := Int(Values[I]);
  Merge(Fmt, nkInts, Numbers, ByteFields, Result);
end;

procedure PackUInts(const Fmt: string; const Values: array of UInt64;
  const ByteFields: array of TByteArray; out Result: TByteArray);
var
  Numbers: TStructValues;
  I: Integer;
begin
  Numbers := nil;
  SetLength(Numbers, Length(Values));
  for I := 0 to High(Values) do
    Numbers[I] := UInt(Values[I]);
  Merge(Fmt, nkUInts, Numbers, ByteFields, Result);
end;

procedure PackDoubles(const Fmt: string; const Values: array of Double;
  const ByteFields: array of TByteArray; out Result: TByteArray);
var
  Numbers: TStructValues;
  I: Integer;
begin
  Numbers := nil;
  SetLength(Numbers, Length(Values));
  for I := 0 to High(Values) do
    Numbers[I] := Float(Values[I]);
  Merge(Fmt, nkDoubles, Numbers, ByteFields, Result);
end;

procedure UnpackInts(const Fmt: string; const Data: TByteArray;
  out Values: TInt64Array; out ByteFields: TBytesArray);
var
  U: TUInt64Array;
  D: TDoubleArray;
begin
  Split(nkInts, Unpack(Fmt, Data), Values, U, D, ByteFields);
end;

procedure UnpackUInts(const Fmt: string; const Data: TByteArray;
  out Values: TUInt64Array; out ByteFields: TBytesArray);
var
  I: TInt64Array;
  D: TDoubleArray;
begin
  Split(nkUInts, Unpack(Fmt, Data), I, Values, D, ByteFields);
end;

procedure UnpackDoubles(const Fmt: string; const Data: TByteArray;
  out Values: TDoubleArray; out ByteFields: TBytesArray);
var
  I: TInt64Array;
  U: TUInt64Array;
begin
  Split(nkDoubles, Unpack(Fmt, Data), I, U, Values, ByteFields);
end;

procedure UnpackFromInts(const Fmt: string; const Data: TByteArray;
  Offset: Int64; out Values: TInt64Array; out ByteFields: TBytesArray);
var
  U: TUInt64Array;
  D: TDoubleArray;
begin
  Split(nkInts, UnpackFrom(Fmt, Data, Offset), Values, U, D,
    ByteFields);
end;

procedure UnpackFromUInts(const Fmt: string; const Data: TByteArray;
  Offset: Int64; out Values: TUInt64Array; out ByteFields: TBytesArray);
var
  I: TInt64Array;
  D: TDoubleArray;
begin
  Split(nkUInts, UnpackFrom(Fmt, Data, Offset), I, Values, D,
    ByteFields);
end;

procedure UnpackFromDoubles(const Fmt: string; const Data: TByteArray;
  Offset: Int64; out Values: TDoubleArray; out ByteFields: TBytesArray);
var
  I: TInt64Array;
  U: TUInt64Array;
begin
  Split(nkDoubles, UnpackFrom(Fmt, Data, Offset), I, U, Values,
    ByteFields);
end;

end.
