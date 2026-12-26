unit Struct;

{ Struct - Free Pascal port of Python's struct module.

  Translated from CPython Modules/_struct.c (the format engine behind
  Lib/struct.py), 3.12 branch, SHA 40533a4, per the Python_to_Pascal
  doctrine: translate the source as closely as possible; documented
  behaviour fills gaps. See NOTICE.md for attribution and the change
  summary (PSF-2.0; full license text in LICENSE-PSF.txt).

  v0.1 scope / adaptations:
    - Python's variadic pack(fmt, *values) becomes three kind-split
      routines (PackInts / PackUInts / PackDoubles, and the Unpack
      counterparts): integer fields consume the Int64 (or UInt64)
      array in format order, float fields (f/d/e) the Double array,
      and s/p fields consume ByteFields entries (one byte-array per
      s/p field, in order, zero-padded/truncated as in CPython).
      Count errors use CPython's 'pack expected %d items...' wording
      with per-kind counts (documented deviation).
    - Byte orders: '<' little, '>'/'!' big with standard sizes;
      '=' native order (little-endian on the reference targets) with
      standard sizes and no alignment; '@' native order with native
      (LP64) sizes and natural alignment padding. 'n'/'N'/'P' are
      native-only, as in CPython ('bad char in struct format'
      otherwise). 'u' is omitted (deprecated in 3.12).
    - struct.error / OverflowError / TypeError / ValueError from the
      CPython entry points all map to EStructError, with CPython 3.12
      message strings.

  Layers: this unit is entirely portable core. The FPC veneer is deferred.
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
  TByteArray = PyTypes.TByteArray;
  TBytesArray = array of TByteArray;
  TInt64Array = PyTypes.TInt64Array;
  TUInt64Array = PyTypes.TUInt64Array;
  TDoubleArray = PyTypes.TDoubleArray;

function CalcSize(const Fmt: string): Int64;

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
  Offset: Integer; out Values: TInt64Array; out ByteFields: TBytesArray);
procedure UnpackFromUInts(const Fmt: string; const Data: TByteArray;
  Offset: Integer; out Values: TUInt64Array; out ByteFields: TBytesArray);
procedure UnpackFromDoubles(const Fmt: string; const Data: TByteArray;
  Offset: Integer; out Values: TDoubleArray; out ByteFields: TBytesArray);

implementation

uses
  MathX;

// ---- Private types ----------------------------------------------------

type
  TMode = (smLittle, smBig, smNative, smNativeAlign);
  TKindMode = (kmInts, kmUInts, kmDoubles);

  TField = record
    Code: Char;
    Count: Int64;   { scalar repeat count (s/p/x use Size directly) }
    Size: Int64;    { total bytes occupied }
    Align: Int64;
    Offset: Int64;
  end;
  TFieldArray = array of TField;

// ---- Format parsing ----------------------------------------------------

function IsSpaceCh(C: Char): Boolean;
begin
  Result := C in [' ', #9, #10, #11, #12, #13];
end;

function IsDigitCh(C: Char): Boolean;
begin
  Result := (C >= '0') and (C <= '9');
end;

{ Item size for a scalar code under the mode's size rules, 0 if the
  code is not a scalar (x/s/p handled by caller, bad codes error). }
function ScalarSize(Code: Char; Mode: TMode): Integer;
begin
  case Code of
    'b', 'B': Result := 1;
    'h', 'H': Result := 2;
    'e': Result := 2;
    'f': Result := 4;
    'i', 'I': Result := 4;
    { only native mode has the larger size }
    'l', 'L': if Mode = smNativeAlign then Result := 8 else Result := 4;
    'q', 'Q', 'n', 'N', 'P': Result := 8;
    'd': Result := 8;
    else
      Result := 0;
  end;
end;

function IsScalarCode(Code: Char): Boolean;
begin
  Result := Code in ['b', 'B', 'h', 'H', 'i', 'I', 'l', 'L', 'q', 'Q',
    'n', 'N', 'P', 'e', 'f', 'd'];
end;

procedure ParseFormat(const Fmt: string; out Fields: TFieldArray;
  out Total: Int64; out Mode: TMode);
var
  Pos, L: Integer;
  Count: Int64;
  HasCount: Boolean;
  Code: Char;
  F: TField;
  ItemSize: Int64;
  Pad: Int64;
begin
  Fields := nil;
  Total := 0;
  { what counts without a sign in front }
  Mode := smNativeAlign;
  L := Length(Fmt);
  Pos := 1;
  if L >= 1 then
  begin
    case Fmt[1] of
      '<': begin Mode := smLittle; Inc(Pos); end;
      '>': begin Mode := smBig; Inc(Pos); end;
      '!': begin Mode := smBig; Inc(Pos); end;
      '=': begin Mode := smNative; Inc(Pos); end;
      '@': begin Mode := smNativeAlign; Inc(Pos); end;
    end;
  end;
  while Pos <= L do
  begin
    { blanks may stand between the items }
    while (Pos <= L) and IsSpaceCh(Fmt[Pos]) do
      Inc(Pos);
    if Pos > L then
      Break;
    Count := 0;
    HasCount := False;
    while (Pos <= L) and IsDigitCh(Fmt[Pos]) do
    begin
      { the next digit could make it too large }
      if Count > 100000000000000000 then
        raise EStructError.Create('total struct size too long');
      Count := Count * 10 + (Ord(Fmt[Pos]) - Ord('0'));
      HasCount := True;
      Inc(Pos);
    end;
    { no number means once }
    if not HasCount then
      Count := 1;
    if Pos > L then
    begin
      if HasCount then
        raise EStructError.Create(
          'repeat count given without format specifier');
      Break;
    end;
    Code := Fmt[Pos];
    Inc(Pos);
    F.Code := Code;
    F.Count := Count;
    F.Align := 1;
    { bytes that are only skipped }
    if Code = 'x' then
    begin
      F.Size := Count;
    end
    { the number is the length, not a repetition }
    else if Code = 's' then
    begin
      F.Size := Count;
    end
    else if Code = 'p' then
    begin
      F.Size := Count;
    end
    else if IsScalarCode(Code) then
    begin
      { sizes that differ between computers need native mode }
      if ((Code = 'n') or (Code = 'N') or (Code = 'P')) and
          (Mode <> smNativeAlign) then
        raise EStructError.Create('bad char in struct format');
      ItemSize := ScalarSize(Code, Mode);
      { the product would not fit }
      if (ItemSize > 0) and (Count > (High(Int64) div ItemSize)) then
        raise EStructError.Create('total struct size too long');
      F.Size := Count * ItemSize;
      { a value begins at a multiple of its size }
      F.Align := ItemSize;
    end
    else
      raise EStructError.Create('bad char in struct format');
    { only native mode leaves gaps }
    if Mode = smNativeAlign then
    begin
      Pad := (F.Align - (Total mod F.Align)) mod F.Align;
      Total := Total + Pad;
    end;
    F.Offset := Total;
    Total := Total + F.Size;
    { the sum ran over }
    if Total < 0 then
      raise EStructError.Create('total struct size too long');
    SetLength(Fields, Length(Fields) + 1);
    Fields[High(Fields)] := F;
  end;
end;

function IsIntFieldCode(Code: Char): Boolean;
begin
  Result := Code in ['b', 'B', 'h', 'H', 'i', 'I', 'l', 'L', 'q', 'Q',
    'n', 'N', 'P'];
end;

function IsFloatFieldCode(Code: Char): Boolean;
begin
  Result := Code in ['e', 'f', 'd'];
end;

function SignedMinStr(Size: Integer): string;
begin
  { the shift would run over }
  if Size >= 8 then
    Result := '-9223372036854775808'
  else
    Result := IntToStr(-(Int64(1) shl (Size * 8 - 1)));
end;

function SignedMaxStr(Size: Integer): string;
begin
  if Size >= 8 then
    Result := '9223372036854775807'
  else
    Result := IntToStr((Int64(1) shl (Size * 8 - 1)) - 1);
end;

function UnsignedMaxStr(Size: Integer): string;
begin
  if Size >= 8 then
    Result := '18446744073709551615'
  else
    Result := IntToStr((UInt64(1) shl (Size * 8)) - 1);
end;

function RangeMessage(Code: Char; MinS, MaxS: string): string;
begin
  Result := Format('''%s'' format requires %s <= number <= %s',
    [Code, MinS, MaxS]);
end;

procedure CheckIntRangeFor(Code: Char; Mode: TMode; V: Int64);
var
  Size: Integer;
  MinV, MaxV: Int64;
  MinS, MaxS: string;
begin
  Size := ScalarSize(Code, Mode);
  if Size >= 8 then
  begin
    { int64 range always fits }
    Exit;
  end;
  MaxV := (Int64(1) shl (Size * 8 - 1)) - 1;
  MinV := -MaxV - 1;
  MinS := IntToStr(MinV);
  MaxS := IntToStr(MaxV);
  if V > MaxV then
    raise EStructError.Create(RangeMessage(Code, MinS, MaxS));
  if V < MinV then
    raise EStructError.Create(RangeMessage(Code, MinS, MaxS));
end;

procedure CheckUIntRangeFor(Code: Char; Mode: TMode; V: UInt64);
var
  Size: Integer;
  MaxV: UInt64;
  MaxS: string;
begin
  Size := ScalarSize(Code, Mode);
  { all 64 bits are allowed }
  if Size >= 8 then
    Exit;
  MaxV := (UInt64(1) shl (Size * 8)) - 1;
  MaxS := IntToStr(MaxV);
  if V > MaxV then
    raise EStructError.Create(RangeMessage(Code, '0', MaxS));
end;

// ---- Half float conversion ---------------------------------------------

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

// ---- Byte order primitives ------------------------------------------------

procedure PutUIntEndian(var Data: TByteArray; Offset: Int64;
  V: UInt64; Size: Integer; BigEndian: Boolean);
var
  I: Integer;
begin
  { the high byte first }
  if BigEndian then
  begin
    { begin with the low byte at the far end }
    for I := Size - 1 downto 0 do
    begin
      Data[Offset + I] := Byte(V and $FF);
      V := V shr 8;
    end;
  end
  else
  begin
    for I := 0 to Size - 1 do
    begin
      Data[Offset + I] := Byte(V and $FF);
      V := V shr 8;
    end;
  end;
end;

function GetUIntEndian(const Data: TByteArray; Offset: Int64;
  Size: Integer; BigEndian: Boolean): UInt64;
var
  I: Integer;
begin
  Result := 0;
  if BigEndian then
  begin
    for I := 0 to Size - 1 do
      { the high byte comes first in both loops }
      Result := (Result shl 8) or Data[Offset + I];
  end
  else
  begin
    for I := Size - 1 downto 0 do
      Result := (Result shl 8) or Data[Offset + I];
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

// ---- Pack core -----------------------------------------------------------------

procedure PackCore(const Fmt: string; const Ints: array of Int64;
  const UInts: array of UInt64; const Doubles: array of Double;
  const ByteFields: array of TByteArray; KindMode: TKindMode;
  out Result: TByteArray);
var
  Fields: TFieldArray;
  Total: Int64;
  Mode: TMode;
  BigEndian: Boolean;
  I, J: Integer;
  F: TField;
  ExpectedInts, ExpectedBytes: Integer;
  IntIdx, ByteIdx: Integer;
  V64: UInt64;
  IV: Int64;
  DV: Double;
  Bits: UInt64;
  S: Single;
  Count: Int64;
  L: Int64;
begin
  ParseFormat(Fmt, Fields, Total, Mode);
  BigEndian := Mode = smBig;
  ExpectedInts := 0;
  ExpectedBytes := 0;
  { how many values the format needs }
  for I := 0 to High(Fields) do
  begin
    if IsIntFieldCode(Fields[I].Code) or
        IsFloatFieldCode(Fields[I].Code) then
      Inc(ExpectedInts, Integer(Fields[I].Count))
    else if (Fields[I].Code = 's') or (Fields[I].Code = 'p') then
      Inc(ExpectedBytes);
  end;
  { per-kind count checks (documented deviation from CPython totals) }
  if KindMode = kmInts then
  begin
    if Length(Ints) <> ExpectedInts then
      raise EStructError.Create(Format(
        'pack expected %d items for packing (got %d)',
        [ExpectedInts, Length(Ints)]));
  end
  else if KindMode = kmUInts then
  begin
    if Length(UInts) <> ExpectedInts then
      raise EStructError.Create(Format(
        'pack expected %d items for packing (got %d)',
        [ExpectedInts, Length(UInts)]));
  end
  else
  begin
    if Length(Doubles) <> ExpectedInts then
      raise EStructError.Create(Format(
        'pack expected %d items for packing (got %d)',
        [ExpectedInts, Length(Doubles)]));
  end;
  if Length(ByteFields) <> ExpectedBytes then
    raise EStructError.Create(Format(
      'pack expected %d items for packing (got %d)',
      [ExpectedBytes, Length(ByteFields)]));

  { more than an array can hold }
  if Total > 2000000000 then
    raise EStructError.Create('total struct size too long');
  SetLength(Result, Integer(Total));
  IntIdx := 0;
  ByteIdx := 0;
  for I := 0 to High(Fields) do
  { the place of each field was found by ParseFormat }
  begin
    F := Fields[I];
    if F.Code = 'x' then
      Continue;
    if F.Code = 's' then
    begin
      L := Length(ByteFields[ByteIdx]);
      { longer data is cut off, shorter data leaves zeros }
      if L > F.Size then
        L := F.Size;
      for J := 0 to Integer(L) - 1 do
        Result[F.Offset + J] := ByteFields[ByteIdx][J];
      Inc(ByteIdx);
      Continue;
    end;
    if F.Code = 'p' then
    { the length stands in the first byte }
    begin
      if F.Size > 0 then
      begin
        L := Length(ByteFields[ByteIdx]);
        if L > F.Size - 1 then
          L := F.Size - 1;
        { one byte cannot tell more than 255, but all the data is kept }
        if L > 255 then
          Result[F.Offset] := 255
        else
          Result[F.Offset] := Byte(L);
        for J := 0 to Integer(L) - 1 do
          Result[F.Offset + 1 + J] := ByteFields[ByteIdx][J];
      end;
      Inc(ByteIdx);
      Continue;
    end;
    { scalar fields }
    for Count := 0 to F.Count - 1 do
    begin
      if IsIntFieldCode(F.Code) then
      begin
        if KindMode = kmInts then
        begin
          IV := Ints[IntIdx];
          { small letters have a sign }
          if F.Code in ['b', 'h', 'i', 'l', 'q', 'n'] then
            CheckIntRangeFor(F.Code, Mode, IV)
          else
          begin
            if IV < 0 then
              raise EStructError.Create(RangeMessage(F.Code, '0',
                UnsignedMaxStr(ScalarSize(F.Code, Mode))));
            CheckUIntRangeFor(F.Code, Mode, UInt64(IV));
          end;
          V64 := UInt64(IV);
        end
        else if KindMode = kmUInts then
        begin
          V64 := UInts[IntIdx];
          { the value has none, but the field may have one }
          if F.Code in ['b', 'h', 'i', 'l', 'q', 'n'] then
          begin
            if V64 > UInt64($7FFFFFFFFFFFFFFF) then
              raise EStructError.Create(RangeMessage(F.Code,
                SignedMinStr(ScalarSize(F.Code, Mode)),
                SignedMaxStr(ScalarSize(F.Code, Mode))));
            CheckIntRangeFor(F.Code, Mode, Int64(V64));
          end
          else
            CheckUIntRangeFor(F.Code, Mode, V64);
        end
        else
          raise EStructError.Create(
            'integer field in PackDoubles format');
        PutUIntEndian(Result, F.Offset + Count * ScalarSize(F.Code, Mode),
          V64, ScalarSize(F.Code, Mode), BigEndian);
      end
      else
      begin
        { all kinds become a row of bits first }
        { float fields }
        if KindMode <> kmDoubles then
          raise EStructError.Create(
            'float field in PackInts/PackUInts format');
        DV := Doubles[IntIdx];
        if F.Code = 'd' then
        begin
          Move(DV, Bits, SizeOf(Bits));
          PutUIntEndian(Result, F.Offset + Count * 8, Bits, 8, BigEndian);
        end
        else if F.Code = 'f' then
        begin
          { too large for the short form }
          try
            S := Single(DV);
          except
            on EOverflow do
              raise EStructError.Create(
                'float too large to pack with f format');
            on ERangeError do
              raise EStructError.Create(
                'float too large to pack with f format');
          end;
          { the same when no error was raised: only infinity itself may
            become infinity }
          if MathX.IsInf(S) and not MathX.IsInf(DV) then
            raise EStructError.Create(
              'float too large to pack with f format');
          Bits := 0;
          Move(S, Bits, SizeOf(S));
          PutUIntEndian(Result, F.Offset + Count * 4, Bits, 4, BigEndian);
        end
        else { 'e' half }
        begin
          Bits := DoubleToHalfBits(DV);
          { the exponent for infinity }
          if (Bits and $7C00) = $7C00 then
          begin
            { infinite result from a finite input is a range error;
              genuine inf/nan inputs encode normally }
            if MathX.IsFinite(DV) and ((Bits and $03FF) = 0) then
              raise EStructError.Create(
                'float too large to pack with e format');
          end;
          PutUIntEndian(Result, F.Offset + Count * 2, Bits, 2, BigEndian);
        end;
      end;
      Inc(IntIdx);
    end;
  end;
end;

procedure PackInts(const Fmt: string; const Values: array of Int64;
  const ByteFields: array of TByteArray; out Result: TByteArray);
var
  EmptyU: TUInt64Array = nil;
  EmptyD: TDoubleArray = nil;
begin
  PackCore(Fmt, Values, EmptyU, EmptyD, ByteFields, kmInts, Result);
end;

procedure PackUInts(const Fmt: string; const Values: array of UInt64;
  const ByteFields: array of TByteArray; out Result: TByteArray);
var
  EmptyI: TInt64Array = nil;
  EmptyD: TDoubleArray = nil;
begin
  PackCore(Fmt, EmptyI, Values, EmptyD, ByteFields, kmUInts, Result);
end;

procedure PackDoubles(const Fmt: string;
  const Values: array of Double;
  const ByteFields: array of TByteArray; out Result: TByteArray);
var
  EmptyI: TInt64Array = nil;
  EmptyU: TUInt64Array = nil;
begin
  PackCore(Fmt, EmptyI, EmptyU, Values, ByteFields, kmDoubles, Result);
end;

// ---- Unpack core -----------------------------------------------------------------

procedure UnpackCore(const Fmt: string; const Data: TByteArray;
  Offset: Integer; Exact: Boolean; KindMode: TKindMode;
  out Ints: TInt64Array; out UInts: TUInt64Array;
  out Doubles: TDoubleArray; out ByteFields: TBytesArray);
var
  Fields: TFieldArray;
  Total: Int64;
  Mode: TMode;
  BigEndian: Boolean;
  I: Integer;
  F: TField;
  Count: Int64;
  Raw: UInt64;
  Size: Integer;
  BF: TByteArray;
  USingle: Single;
  J: Integer;
begin
  ParseFormat(Fmt, Fields, Total, Mode);
  BigEndian := Mode = smBig;
  { the data must fit exactly, or only be long enough }
  if Exact then
  begin
    if Int64(Length(Data)) <> Total then
      raise EStructError.Create(
        'unpack requires a buffer of ' + IntToStr(Total) + ' bytes');
  end
  else
  begin
    if Offset < 0 then
      raise EStructError.Create(
        'unpack_from requires a buffer of at least ' +
        IntToStr(Total) + ' bytes for unpacking ' +
        IntToStr(Total) + ' bytes at offset ' + IntToStr(Offset) +
        ' (actual buffer size is ' + IntToStr(Length(Data)) + ')');
    if Int64(Length(Data)) - Offset < Total then
      raise EStructError.Create(
        'unpack_from requires a buffer of at least ' +
        IntToStr(Offset + Total) + ' bytes for unpacking ' +
        IntToStr(Total) + ' bytes at offset ' + IntToStr(Offset) +
        ' (actual buffer size is ' + IntToStr(Length(Data)) + ')');
  end;
  Ints := nil;
  UInts := nil;
  Doubles := nil;
  ByteFields := nil;
  for I := 0 to High(Fields) do
  begin
    F := Fields[I];
    if F.Code = 'x' then
      Continue;
    if (F.Code = 's') or (F.Code = 'p') then
    begin
      SetLength(ByteFields, Length(ByteFields) + 1);
      BF := nil;
      if F.Code = 's' then
      begin
        SetLength(BF, Integer(F.Size));
        for J := 0 to Integer(F.Size) - 1 do
          BF[J] := Data[Offset + F.Offset + J];
      end
      else
      begin
        { the first byte is the length }
        if F.Size > 0 then
        begin
          Count := Data[Offset + F.Offset];
          { a wrong length must not lead out of the field }
          if Count > F.Size - 1 then
            Count := F.Size - 1;
          SetLength(BF, Integer(Count));
          for J := 0 to Integer(Count) - 1 do
            BF[J] := Data[Offset + F.Offset + 1 + J];
        end;
      end;
      ByteFields[High(ByteFields)] := BF;
      Continue;
    end;
    Size := ScalarSize(F.Code, Mode);
    for Count := 0 to F.Count - 1 do
    begin
      Raw := GetUIntEndian(Data, Offset + F.Offset + Count * Size,
        Size, BigEndian);
      if IsIntFieldCode(F.Code) then
      begin
        if KindMode = kmUInts then
        begin
          SetLength(UInts, Length(UInts) + 1);
          UInts[High(UInts)] := Raw;
        end
        else if KindMode = kmInts then
        begin
          SetLength(Ints, Length(Ints) + 1);
          if F.Code in ['B', 'H', 'I', 'L', 'Q', 'N'] then
            { no sign }
            Ints[High(Ints)] := Int64(Raw)
          else
            Ints[High(Ints)] := SignExtend(Raw, Size);
        end
        else
          raise EStructError.Create(
            'integer field in UnpackDoubles format');
      end
      else
      begin
        if KindMode <> kmDoubles then
          raise EStructError.Create(
            'float field in UnpackInts/UnpackUInts format');
        SetLength(Doubles, Length(Doubles) + 1);
        if F.Code = 'd' then
        begin
          Move(Raw, Doubles[High(Doubles)], SizeOf(Double));
        end
        else if F.Code = 'f' then
        begin
          Move(Raw, USingle, 4);
          { the short form becomes a long one }
          Doubles[High(Doubles)] := USingle;
        end
        else
          Doubles[High(Doubles)] := HalfBitsToDouble(UInt32(Raw));
      end;
    end;
  end;
end;

procedure UnpackInts(const Fmt: string; const Data: TByteArray;
  out Values: TInt64Array; out ByteFields: TBytesArray);
var
  DummyU: TUInt64Array;
  DummyD: TDoubleArray;
begin
  UnpackCore(Fmt, Data, 0, True, kmInts, Values, DummyU, DummyD,
    ByteFields);
end;

procedure UnpackUInts(const Fmt: string; const Data: TByteArray;
  out Values: TUInt64Array; out ByteFields: TBytesArray);
var
  DummyI: TInt64Array;
  DummyD: TDoubleArray;
begin
  UnpackCore(Fmt, Data, 0, True, kmUInts, DummyI, Values, DummyD,
    ByteFields);
end;

procedure UnpackDoubles(const Fmt: string; const Data: TByteArray;
  out Values: TDoubleArray; out ByteFields: TBytesArray);
var
  DummyI: TInt64Array;
  DummyU: TUInt64Array;
begin
  UnpackCore(Fmt, Data, 0, True, kmDoubles, DummyI, DummyU, Values,
    ByteFields);
end;

procedure UnpackFromInts(const Fmt: string; const Data: TByteArray;
  Offset: Integer; out Values: TInt64Array; out ByteFields: TBytesArray);
var
  DummyU: TUInt64Array;
  DummyD: TDoubleArray;
begin
  UnpackCore(Fmt, Data, Offset, False, kmInts, Values, DummyU, DummyD,
    ByteFields);
end;

procedure UnpackFromUInts(const Fmt: string; const Data: TByteArray;
  Offset: Integer; out Values: TUInt64Array; out ByteFields: TBytesArray);
var
  DummyI: TInt64Array;
  DummyD: TDoubleArray;
begin
  UnpackCore(Fmt, Data, Offset, False, kmUInts, DummyI, Values, DummyD,
    ByteFields);
end;

procedure UnpackFromDoubles(const Fmt: string; const Data: TByteArray;
  Offset: Integer; out Values: TDoubleArray; out ByteFields: TBytesArray);
var
  DummyI: TInt64Array;
  DummyU: TUInt64Array;
begin
  UnpackCore(Fmt, Data, Offset, False, kmDoubles, DummyI, DummyU, Values,
    ByteFields);
end;

function CalcSize(const Fmt: string): Int64;
var
  Fields: TFieldArray;
  Total: Int64;
  Mode: TMode;
begin
  ParseFormat(Fmt, Fields, Total, Mode);
  Result := Total;
end;

end.
