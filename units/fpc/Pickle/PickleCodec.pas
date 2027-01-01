unit PickleCodec;

{ PickleCodec - how the values of a pickle are written and read.

  The units Pickle and PickleObjects share these routines: numbers in two's
  complement, the escapes of protocol 0, int() and float() of a text, and
  the checks of ASCII and UTF-8, all with the messages that CPython's
  Modules/_pickle.c gives. The errors of both units are here too. Programs
  use the unit Pickle or PickleObjects instead. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, BigNum;

type
  { PickleError and its CPython subclasses; the non-pickle
    CPython exceptions the C unpickler raises (EOFError,
    ValueError, ...) are mapped to EPickle* subclasses so
    one handler for EPickleError still catches them all. }
  EPickleError = class(Exception);
  EPicklingError = class(EPickleError);
  EUnpicklingError = class(EPickleError);
  EPickleEOFError = class(EPickleError);
  EPickleValueError = class(EPickleError);
  EPickleUnicodeDecodeError = class(EPickleValueError);
  EPickleUnicodeEncodeError = class(EPickleValueError);
  EPickleTypeError = class(EPickleError);
  EPickleAttributeError = class(EPickleError);
  EPickleIndexError = class(EPickleError);
  EPickleOverflowError = class(EPickleError);

procedure AppendByte(var Arr: TByteArray; B: Byte);
procedure AppendBytesLocal(var Arr: TByteArray;
  const Data: TByteArray);
procedure AppendText(var Arr: TByteArray; const S: string);
function BytesToText(const Data: TByteArray): string;
function TextBytes(const S: string): TByteArray;
procedure AppendU8(var Arr: TByteArray; V: UInt32);
procedure AppendU16LE(var Arr: TByteArray; V: UInt32);
procedure AppendU32LE(var Arr: TByteArray; V: UInt32);
procedure AppendU64LE(var Arr: TByteArray; V: UInt64);
procedure AppendI32LE(var Arr: TByteArray; V: Int32);
function FloatBitsOf(V: Double): UInt64;
function DoubleOfBits(B: UInt64): Double;
function EncodeLong(const V: TBigNum): TByteArray;
function DecodeLong(const Data: TByteArray): TBigNum;
function DecodeUtf8Cp(const S: string; P: Integer;
  out Len: Integer): Integer;
function EncodeCpUtf8(CP: Integer): string;
function HexLower(V: Integer; Digits: Integer): string;
function Proto0EscapeStr(const S: string): string;
function Latin1StringOf(const Data: TByteArray): string;
function Latin1BytesOf(const S: string): TByteArray;
function PyIsSpace(C: Char): Boolean;
function PyDigitValue(C: Char): Integer;
function CStrOfBytes(const Data: TByteArray): string;
function TruncCodepoints(const S: string; MaxCp: Integer): string;
function PyStrRepr(const S: string): string;
procedure RaiseDecodeError(const Encoding: string;
  const Data: TByteArray; StartPos, EndPos: Integer;
  const Reason: string);
procedure CheckAscii(const Data: TByteArray);
function IsContByte(B: Integer): Boolean;
function Utf8NextError(const Data: TByteArray; From: Integer;
  SurrogatePass: Boolean; out StartPos, EndPos: Integer;
  out Msg: string): Boolean;
procedure CheckUtf8(const Data: TByteArray; SurrogatePass: Boolean);
function Utf8Replace(const S: string): string;
function RawUnicodeEscapeDecodeC(const Data: TByteArray): string;
function DecodeEscapeC(const Data: TByteArray): TByteArray;
function PyLongFromString(const S: string; Base: Integer): TBigNum;
function CStrtol(const S: string; out EndPos: Integer;
  out Overflow: Boolean): Int64;
function CaseMatch(const S: string; P: Integer;
  const Word: string): Boolean;
function PyOSStringToDouble(const S: string;
  out EndPos: Integer): Double;

implementation

uses
  MathX, Json;

{ ---- small helpers ---- }

procedure AppendByte(var Arr: TByteArray; B: Byte);
begin
  SetLength(Arr, Length(Arr) + 1);
  Arr[High(Arr)] := B;
end;

procedure AppendBytesLocal(var Arr: TByteArray;
  const Data: TByteArray);
var
  I, Base: Integer;
begin
  Base := Length(Arr);
  SetLength(Arr, Base + Length(Data));
  for I := 0 to High(Data) do
    Arr[Base + I] := Data[I];
end;

procedure AppendText(var Arr: TByteArray; const S: string);
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    AppendByte(Arr, Byte(S[I]));
end;

function BytesToText(const Data: TByteArray): string;
begin
  Result := '';
  SetLength(Result, Length(Data));
  if Length(Data) > 0 then
    Move(Data[0], Result[1], Length(Data));
end;

function TextBytes(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

procedure AppendU8(var Arr: TByteArray; V: UInt32);
begin
  AppendByte(Arr, Byte(V and $FF));
end;

procedure AppendU16LE(var Arr: TByteArray; V: UInt32);
begin
  { the low byte comes first }
  AppendByte(Arr, Byte(V and $FF));
  AppendByte(Arr, Byte((V shr 8) and $FF));
end;

procedure AppendU32LE(var Arr: TByteArray; V: UInt32);
begin
  AppendByte(Arr, Byte(V and $FF));
  AppendByte(Arr, Byte((V shr 8) and $FF));
  AppendByte(Arr, Byte((V shr 16) and $FF));
  AppendByte(Arr, Byte((V shr 24) and $FF));
end;

procedure AppendU64LE(var Arr: TByteArray; V: UInt64);
var
  I: Integer;
begin
  for I := 0 to 7 do
    AppendByte(Arr, Byte((V shr (I * 8)) and $FF));
end;

procedure AppendI32LE(var Arr: TByteArray; V: Int32);
begin
  AppendU32LE(Arr, UInt32(V));
end;

function FloatBitsOf(V: Double): UInt64;
begin
  { the same 64 bits, only seen as another type }
  Move(V, Result, SizeOf(Result));
end;

function DoubleOfBits(B: UInt64): Double;
begin
  Move(B, Result, SizeOf(Result));
end;

function EncodeLong(const V: TBigNum): TByteArray;

  function MagByte(const Mag: TBigNum; I: Integer): Byte;
  var
    LimbIdx, Shift: Integer;
  begin
    { a limb holds four bytes }
    LimbIdx := I div 4;
    Shift := (I mod 4) * 8;
    if LimbIdx >= Length(Mag.Limbs) then
      Exit(0);
    Result := Byte((Mag.Limbs[LimbIdx] shr Shift) and $FF);
  end;

var
  Mag: TBigNum;
  BitLen, NBytes, I: Integer;
  Carry, SumB: UInt32;
begin
  { 0 is written with no bytes at all }
  Result := nil;
  if BigIsZero(V) then
    Exit;
  Mag := BigAbs(V);
  BitLen := BigBitLength(Mag);
  if not V.Negative then
  begin
    NBytes := (BitLen + 7) div 8;
    SetLength(Result, NBytes);
    for I := 0 to NBytes - 1 do
      Result[I] := MagByte(Mag, I);
    { the highest bit would mean a negative number, so add a byte }
    if (Result[NBytes - 1] and $80) <> 0 then
      AppendByte(Result, 0);
  end
  else
  begin
    { the two's complement: turn all bits, then add 1 }
    NBytes := (BitLen div 8) + 1;
    SetLength(Result, NBytes);
    for I := 0 to NBytes - 1 do
      Result[I] := MagByte(Mag, I) xor $FF;
    Carry := 1;
    for I := 0 to NBytes - 1 do
    begin
      SumB := UInt32(Result[I]) + Carry;
      Result[I] := Byte(SumB and $FF);
      Carry := SumB shr 8;
      if Carry = 0 then
        { no carry, so nothing more can change }
        Break;
    end;
    { the highest byte says nothing new, so leave it out }
    if (NBytes > 1) and (Result[NBytes - 1] = $FF) and
      ((Result[NBytes - 2] and $80) <> 0) then
      SetLength(Result, NBytes - 1);
  end;
end;

function DecodeLong(const Data: TByteArray): TBigNum;
var
  I: Integer;
  Mag: TBigNum;
  Negative: Boolean;
begin
  if Length(Data) = 0 then
    { no bytes stand for 0 }
    Exit(BigZero);
  { the highest bit is the sign }
  Negative := (Data[High(Data)] and $80) <> 0;
  if not Negative then
  begin
    { from the highest byte down }
    Result := BigZero;
    for I := High(Data) downto 0 do
    begin
      Result := BigShl(Result, 8);
      Result := BigAdd(Result, BigFromUInt64(Data[I]));
    end;
    Exit;
  end;
  { turn all bits and add 1 to get the size }
  Mag := BigZero;
  for I := High(Data) downto 0 do
  begin
    Mag := BigShl(Mag, 8);
    Mag := BigAdd(Mag,
      BigFromUInt64(UInt64(Data[I] xor $FF)));
  end;
  Mag := BigAdd(Mag, BigFromInt64(1));
  Result := Mag;
  Result.Negative := not BigIsZero(Mag);
end;

{ ---- UTF-8 helpers for proto0 strings ---- }

function DecodeUtf8Cp(const S: string; P: Integer;
  out Len: Integer): Integer;
var
  B0, B1, B2, B3: Integer;
begin
  { for bad bytes: go on by one, with the mark for errors }
  Len := 1;
  Result := $FFFD;
  if P > Length(S) then
    Exit;
  B0 := Ord(S[P]);
  if B0 < $80 then
  begin
    Result := B0;
    Exit;
  end;
  { two bytes }
  if (B0 >= $C0) and (B0 <= $DF) and (P + 1 <= Length(S)) then
  begin
    B1 := Ord(S[P + 1]);
    if (B1 and $C0) = $80 then
    begin
      Result := ((B0 and $1F) shl 6) or (B1 and $3F);
      Len := 2;
    end;
    Exit;
  end;
  { three bytes }
  if (B0 >= $E0) and (B0 <= $EF) and (P + 2 <= Length(S)) then
  begin
    B1 := Ord(S[P + 1]);
    B2 := Ord(S[P + 2]);
    if ((B1 and $C0) = $80) and ((B2 and $C0) = $80) then
    begin
      Result := ((B0 and $0F) shl 12) or
        ((B1 and $3F) shl 6) or (B2 and $3F);
      Len := 3;
    end;
    Exit;
  end;
  { four bytes }
  if (B0 >= $F0) and (B0 <= $F7) and (P + 3 <= Length(S)) then
  begin
    B1 := Ord(S[P + 1]);
    B2 := Ord(S[P + 2]);
    B3 := Ord(S[P + 3]);
    if ((B1 and $C0) = $80) and ((B2 and $C0) = $80) and
      ((B3 and $C0) = $80) then
    begin
      Result := ((B0 and $07) shl 18) or
        ((B1 and $3F) shl 12) or ((B2 and $3F) shl 6) or
        (B3 and $3F);
      Len := 4;
    end;
  end;
end;

function EncodeCpUtf8(CP: Integer): string;
begin
  if CP < $80 then
    Result := Char(CP)
  else if CP < $800 then
    Result := Char($C0 or (CP shr 6)) + Char($80 or (CP and $3F))
  else if CP < $10000 then
    Result := Char($E0 or (CP shr 12)) +
      Char($80 or ((CP shr 6) and $3F)) +
      Char($80 or (CP and $3F))
  else
    Result := Char($F0 or (CP shr 18)) +
      Char($80 or ((CP shr 12) and $3F)) +
      Char($80 or ((CP shr 6) and $3F)) +
      Char($80 or (CP and $3F));
end;

function HexLower(V: Integer; Digits: Integer): string;
const
  HexD: array[0..15] of Char = '0123456789abcdef';
var
  I: Integer;
begin
  Result := '';
  for I := Digits - 1 downto 0 do
    Result := Result + HexD[(V shr (I * 4)) and $F];
end;

function Proto0EscapeStr(const S: string): string;
var
  I, CP, Len: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    CP := DecodeUtf8Cp(S, I, Len);
    Inc(I, Len);
    { characters that would break the line or the escape itself }
    case CP of
      92: Result := Result + '\u005c';
      0: Result := Result + '\u0000';
      10: Result := Result + '\u000a';
      13: Result := Result + '\u000d';
      26: Result := Result + '\u001a';
    else
      { the caller stores it as one byte for each character }
      if CP < $100 then
        Result := Result + Char(CP)
      else if CP < $10000 then
        Result := Result + '\u' + HexLower(CP, 4)
      else
        Result := Result + '\U' + HexLower(CP, 8);
    end;
  end;
end;

function Latin1StringOf(const Data: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Data) do
    Result := Result + EncodeCpUtf8(Data[I]);
end;

{ str.encode('latin1') with CPython's UnicodeEncodeError
  text: runs of unencodable characters are reported as one
  range, positions count code points. }
function Latin1BytesOf(const S: string): TByteArray;
var
  I, CP, Len, Index, StartIdx, EndIdx: Integer;
  FirstCp: Integer;
begin
  Result := nil;
  I := 1;
  Index := 0;
  while I <= Length(S) do
  begin
    CP := DecodeUtf8Cp(S, I, Len);
    Inc(I, Len);
    { it does not fit, so find all that follow and do not fit either }
    if CP > 255 then
    begin
      StartIdx := Index;
      FirstCp := CP;
      EndIdx := Index + 1;
      while I <= Length(S) do
      begin
        CP := DecodeUtf8Cp(S, I, Len);
        if CP <= 255 then
          Break;
        Inc(I, Len);
        Inc(EndIdx);
      end;
      if EndIdx - StartIdx = 1 then
      begin
        if FirstCp > $FFFF then
          raise EPickleUnicodeEncodeError.Create(Format(
            '''latin-1'' codec can''t encode character ''\U%s'' in ' +
            'position %d: ordinal not in range(256)',
            [HexLower(FirstCp, 8), StartIdx]))
        else
          raise EPickleUnicodeEncodeError.Create(Format(
            '''latin-1'' codec can''t encode character ''\u%s'' in ' +
            'position %d: ordinal not in range(256)',
            [HexLower(FirstCp, 4), StartIdx]));
      end;
      raise EPickleUnicodeEncodeError.Create(Format(
        '''latin-1'' codec can''t encode characters in position ' +
        '%d-%d: ordinal not in range(256)', [StartIdx, EndIdx - 1]));
    end;
    AppendByte(Result, Byte(CP));
    Inc(Index);
  end;
end;

function PyIsSpace(C: Char): Boolean;
begin
  Result := C in [' ', #9, #10, #11, #12, #13];
end;

function PyDigitValue(C: Char): Integer;
begin
  if C in ['0'..'9'] then
    Result := Ord(C) - Ord('0')
  else if C in ['a'..'z'] then
    Result := Ord(C) - Ord('a') + 10
  else if C in ['A'..'Z'] then
    Result := Ord(C) - Ord('A') + 10
  else
    { larger than any digit }
    Result := 37;
end;

{ C string view of an input line: everything up to the
  first NUL byte, as _pickle.c's char* parsers see it. }
function CStrOfBytes(const Data: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  I := 0;
  while (I < Length(Data)) and (Data[I] <> 0) do
    Inc(I);
  SetLength(Result, I);
  if I > 0 then
    Move(Data[0], Result[1], I);
end;

function TruncCodepoints(const S: string; MaxCp: Integer): string;
var
  I, Count, Len: Integer;
begin
  I := 1;
  Count := 0;
  while (I <= Length(S)) and (Count < MaxCp) do
  begin
    DecodeUtf8Cp(S, I, Len);
    Inc(I, Len);
    Inc(Count);
  end;
  Result := Copy(S, 1, I - 1);
end;

{ repr() of a str held as UTF-8 (ASCII, C0/C1 controls,
  U+00A0 and U+00AD escaped as CPython does; other
  non-ASCII characters are kept as printable). }
function PyStrRepr(const S: string): string;
var
  Q: Char;
  I, CP, Len: Integer;
begin
  { as Python picks them }
  if (Pos('''', S) > 0) and (Pos('"', S) = 0) then
    Q := '"'
  else
    Q := '''';
  Result := Q;
  I := 1;
  while I <= Length(S) do
  begin
    CP := DecodeUtf8Cp(S, I, Len);
    { a byte that is no UTF-8 }
    if (Len = 1) and (Ord(S[I]) >= $80) then
      Result := Result + '\x' + HexLower(Ord(S[I]), 2)
    else if CP = Ord('\') then
      Result := Result + '\\'
    else if CP = Ord(Q) then
      Result := Result + '\' + Q
    else if CP = 9 then
      Result := Result + '\t'
    else if CP = 10 then
      Result := Result + '\n'
    else if CP = 13 then
      Result := Result + '\r'
    else if (CP < 32) or (CP = 127) or
      ((CP >= $80) and (CP <= $A0)) or (CP = $AD) then
      Result := Result + '\x' + HexLower(CP, 2)
    else
      Result := Result + Copy(S, I, Len);
    Inc(I, Len);
  end;
  Result := Result + Q;
end;

procedure RaiseDecodeError(const Encoding: string;
  const Data: TByteArray; StartPos, EndPos: Integer;
  const Reason: string);
begin
  if EndPos - StartPos = 1 then
    raise EPickleUnicodeDecodeError.Create(Format(
      '''%s'' codec can''t decode byte 0x%s in position %d: %s',
      [Encoding, HexLower(Data[StartPos], 2), StartPos, Reason]))
  else
    raise EPickleUnicodeDecodeError.Create(Format(
      '''%s'' codec can''t decode bytes in position %d-%d: %s',
      [Encoding, StartPos, EndPos - 1, Reason]));
end;

procedure CheckAscii(const Data: TByteArray);
var
  I: Integer;
begin
  for I := 0 to High(Data) do
    if Data[I] >= $80 then
      RaiseDecodeError('ascii', Data, I, I + 1,
        'ordinal not in range(128)');
end;

{ of the form 10xxxxxx }
function IsContByte(B: Integer): Boolean;
begin
  Result := (B and $C0) = $80;
end;

{ Transliterates the error classification of CPython's
  stringlib utf8_decode + unicode_decode_utf8; with
  SurrogatePass, encoded surrogates (ED A0..BF xx) are
  accepted as the surrogatepass handler does. }
function Utf8NextError(const Data: TByteArray; From: Integer;
  SurrogatePass: Boolean; out StartPos, EndPos: Integer;
  out Msg: string): Boolean;
var
  I, N, Kind, Ch, Ch2, Ch3, Ch4: Integer;
begin
  Result := False;
  StartPos := 0;
  EndPos := 0;
  Msg := '';
  I := From;
  N := Length(Data);
  while I < N do
  begin
    Ch := Data[I];
    if Ch < $80 then
    begin
      Inc(I);
      Continue;
    end;
    { 0 for no error, 1 start byte, 5 end of data, 2 to 4 the bad byte }
    Kind := 0;
    if Ch < $E0 then
    begin
      { only a following byte, or a form that is too long }
      if Ch < $C2 then
        Kind := 1
      else if N - I < 2 then
        Kind := 5
      else if not IsContByte(Data[I + 1]) then
        Kind := 2;
      if Kind = 0 then
      begin
        Inc(I, 2);
        Continue;
      end;
    end
    else if Ch < $F0 then
    begin
      if N - I < 3 then
      begin
        if N - I < 2 then
          Kind := 5
        else
        begin
          Ch2 := Data[I + 1];
          if (not IsContByte(Ch2)) or
            { a form that is too long, or half of a pair }
            ((Ch2 < $A0) and (Ch = $E0)) or
            ((Ch2 >= $A0) and (Ch = $ED)) then
            Kind := 2
          else
            Kind := 5;
        end;
      end
      else
      begin
        Ch2 := Data[I + 1];
        Ch3 := Data[I + 2];
        if not IsContByte(Ch2) then
          Kind := 2
        else if (Ch = $E0) and (Ch2 < $A0) then
          Kind := 2
        else if (Ch = $ED) and (Ch2 >= $A0) then
          { half of a surrogate pair }
          Kind := 2
        else if not IsContByte(Ch3) then
          Kind := 3;
        if Kind = 0 then
        begin
          Inc(I, 3);
          Continue;
        end;
      end;
    end
    { four bytes }
    else if Ch < $F5 then
    begin
      if N - I < 4 then
      begin
        if N - I < 2 then
          Kind := 5
        else
        begin
          Ch2 := Data[I + 1];
          if (not IsContByte(Ch2)) or
            { a form that is too long, or above U+10FFFF }
            ((Ch2 < $90) and (Ch = $F0)) or
            ((Ch2 >= $90) and (Ch = $F4)) then
            Kind := 2
          else if N - I < 3 then
            Kind := 5
          else if not IsContByte(Data[I + 2]) then
            Kind := 3
          else
            Kind := 5;
        end;
      end
      else
      begin
        Ch2 := Data[I + 1];
        Ch3 := Data[I + 2];
        Ch4 := Data[I + 3];
        if not IsContByte(Ch2) then
          Kind := 2
        else if (Ch = $F0) and (Ch2 < $90) then
          Kind := 2
        else if (Ch = $F4) and (Ch2 >= $90) then
          Kind := 2
        else if not IsContByte(Ch3) then
          Kind := 3
        else if not IsContByte(Ch4) then
          Kind := 4;
        if Kind = 0 then
        begin
          Inc(I, 4);
          Continue;
        end;
      end;
    end
    else
      { no character starts with these }
      Kind := 1;
    case Kind of
      1:
      begin
        Msg := 'invalid start byte';
        EndPos := I + 1;
      end;
      5:
      begin
        Msg := 'unexpected end of data';
        { all that is left belongs to the error }
        EndPos := N;
      end;
    else
      begin
        Msg := 'invalid continuation byte';
        { the bytes before the bad one belong to the error }
        EndPos := I + Kind - 1;
      end;
    end;
    { one half of a pair, which the caller may allow }
    if SurrogatePass and (I + 3 <= N) and
      ((Data[I] and $F0) = $E0) and IsContByte(Data[I + 1]) and
      IsContByte(Data[I + 2]) then
    begin
      Ch := ((Data[I] and $0F) shl 12) or
        ((Data[I + 1] and $3F) shl 6) or (Data[I + 2] and $3F);
      if (Ch >= $D800) and (Ch <= $DFFF) then
      begin
        Inc(I, 3);
        Continue;
      end;
    end;
    StartPos := I;
    Exit(True);
  end;
end;

procedure CheckUtf8(const Data: TByteArray; SurrogatePass: Boolean);
var
  StartPos, EndPos: Integer;
  Msg: string;
begin
  if Utf8NextError(Data, 0, SurrogatePass, StartPos, EndPos, Msg) then
    RaiseDecodeError('utf-8', Data, StartPos, EndPos, Msg);
end;

{ PyUnicode_FromFormat's %s: UTF-8 with errors='replace'. }
function Utf8Replace(const S: string): string;
var
  Data: TByteArray;
  From, StartPos, EndPos: Integer;
  Msg: string;
begin
  Data := TextBytes(S);
  Result := '';
  From := 0;
  while Utf8NextError(Data, From, False, StartPos, EndPos, Msg) do
  begin
    { the mark U+FFFD in place of the bad bytes }
    Result := Result + Copy(S, From + 1, StartPos - From) +
      #$EF#$BF#$BD;
    From := EndPos;
  end;
  Result := Result + Copy(S, From + 1, Length(S) - From);
end;

{ PyUnicode_DecodeRawUnicodeEscape (3.12): only \uXXXX
  and \UXXXXXXXX are escapes; any other backslash pair is
  kept literally; bytes >= 0x80 are Latin-1 code points. }
function RawUnicodeEscapeDecodeC(const Data: TByteArray): string;
var
  I, N, Count, StartPos, D: Integer;
  C: Byte;
  Ch: Int64;
  Msg: string;
begin
  Result := '';
  I := 0;
  N := Length(Data);
  while I < N do
  begin
    C := Data[I];
    Inc(I);
    { a normal character, or a backslash at the end }
    if (C <> Ord('\')) or (I >= N) then
    begin
      Result := Result + EncodeCpUtf8(C);
      Continue;
    end;
    StartPos := I - 1;
    C := Data[I];
    Inc(I);
    if C = Ord('u') then
    begin
      Count := 4;
      Msg := 'truncated \uXXXX escape';
    end
    else if C = Ord('U') then
    begin
      Count := 8;
      Msg := 'truncated \UXXXXXXXX escape';
    end
    else
    begin
      { no escape: both characters stay }
      Result := Result + '\' + EncodeCpUtf8(C);
      Continue;
    end;
    Ch := 0;
    while Count > 0 do
    begin
      if I >= N then
        { the text ends too early }
        RaiseDecodeError('rawunicodeescape', Data, StartPos, I, Msg);
      D := PyDigitValue(Char(Data[I]));
      if D >= 16 then
        RaiseDecodeError('rawunicodeescape', Data, StartPos, I, Msg);
      Ch := Ch * 16 + D;
      Inc(I);
      Dec(Count);
    end;
    if Ch > $10FFFF then
      RaiseDecodeError('rawunicodeescape', Data, StartPos, I,
        '\Uxxxxxxxx out of range');
    Result := Result + EncodeCpUtf8(Integer(Ch));
  end;
end;

{ _PyBytes_DecodeEscape2 with errors=strict. }
function DecodeEscapeC(const Data: TByteArray): TByteArray;
var
  I, N, C, D1, D2: Integer;
begin
  Result := nil;
  I := 0;
  N := Length(Data);
  while I < N do
  begin
    if Data[I] <> Ord('\') then
    begin
      AppendByte(Result, Data[I]);
      Inc(I);
      Continue;
    end;
    Inc(I);
    if I = N then
      raise EPickleValueError.Create('Trailing \ in string');
    C := Data[I];
    Inc(I);
    case Chr(C) of
      { a backslash at the end of a line joins two lines }
      #10: ;
      '\': AppendByte(Result, Ord('\'));
      '''': AppendByte(Result, Ord(''''));
      '"': AppendByte(Result, Ord('"'));
      'b': AppendByte(Result, 8);
      'f': AppendByte(Result, 12);
      't': AppendByte(Result, 9);
      'n': AppendByte(Result, 10);
      'r': AppendByte(Result, 13);
      'v': AppendByte(Result, 11);
      'a': AppendByte(Result, 7);
      { up to three octal digits }
      '0'..'7':
      begin
        C := C - Ord('0');
        if (I < N) and (Data[I] >= Ord('0')) and (Data[I] <= Ord('7')) then
        begin
          C := (C shl 3) + Data[I] - Ord('0');
          Inc(I);
          if (I < N) and (Data[I] >= Ord('0')) and
            (Data[I] <= Ord('7')) then
          begin
            C := (C shl 3) + Data[I] - Ord('0');
            Inc(I);
          end;
        end;
        { above 255 only the low byte stays }
        AppendByte(Result, Byte(C and $FF));
      end;
      'x':
      begin
        { needs two digits }
        if I + 1 < N then
        begin
          D1 := PyDigitValue(Char(Data[I]));
          D2 := PyDigitValue(Char(Data[I + 1]));
          if (D1 < 16) and (D2 < 16) then
          begin
            AppendByte(Result, Byte((D1 shl 4) + D2));
            Inc(I, 2);
            Continue;
          end;
        end;
        raise EPickleValueError.Create(Format(
          'invalid \x escape at position %d', [I - 2]));
      end;
    else
      begin
        { not known, so the backslash stays }
        AppendByte(Result, Ord('\'));
        Dec(I);
      end;
    end;
  end;
end;

{ PyLong_FromString(str, NULL, base) for base 0 or 10 over
  a C string, raising CPython's ValueError text. }
function PyLongFromString(const S: string; Base: Integer): TBigNum;
var
  P, Start: Integer;
  Neg, ErrIfNonzero, Bad: Boolean;
  Prev: Char;
  Clean: string;

  function Ch(I: Integer): Char;
  begin
    if (I >= 1) and (I <= Length(S)) then
      Result := S[I]
    { a zero ends the text, as in C }
    else
      Result := #0;
  end;

begin
  Result := BigZero;
  P := 1;
  Neg := False;
  ErrIfNonzero := False;
  { blanks in front are fine }
  while (Ch(P) <> #0) and PyIsSpace(Ch(P)) do
    Inc(P);
  if Ch(P) = '+' then
    Inc(P)
  else if Ch(P) = '-' then
  begin
    Inc(P);
    Neg := True;
  end;
  { base 0 means: look at the start of the number }
  if Base = 0 then
  begin
    if Ch(P) <> '0' then
      Base := 10
    else if Ch(P + 1) in ['x', 'X'] then
      Base := 16
    else if Ch(P + 1) in ['o', 'O'] then
      Base := 8
    else if Ch(P + 1) in ['b', 'B'] then
      Base := 2
    else
    begin
      { a number that starts with 0 must be 0 }
      ErrIfNonzero := True;
      Base := 10;
    end;
  end;
  { skip the start that names the base }
  if (Ch(P) = '0') and (((Base = 16) and (Ch(P + 1) in ['x', 'X'])) or
    ((Base = 8) and (Ch(P + 1) in ['o', 'O'])) or
    ((Base = 2) and (Ch(P + 1) in ['b', 'B']))) then
  begin
    Inc(P, 2);
    if Ch(P) = '_' then
      Inc(P);
  end;
  Bad := False;
  Start := P;
  Clean := '';
  Prev := #0;
  if Ch(P) = '_' then
    Bad := True
  else
  begin
    while (PyDigitValue(Ch(P)) < Base) or (Ch(P) = '_') do
    begin
      if Ch(P) = '_' then
      begin
        { only one line at a time, between two digits }
        if Prev = '_' then
        begin
          Bad := True;
          Break;
        end;
      end
      else
        Clean := Clean + LowerCase(Ch(P));
      Prev := Ch(P);
      Inc(P);
    end;
    if not Bad then
    begin
      { a line at the end, or no digit at all }
      if (Prev = '_') or (P = Start) then
        Bad := True
      else
      begin
        { blanks at the end are fine, nothing else }
        while (Ch(P) <> #0) and PyIsSpace(Ch(P)) do
          Inc(P);
        if Ch(P) <> #0 then
          Bad := True;
      end;
    end;
  end;
  if not Bad then
  begin
    Result := BigFromStringBase(Clean, Base);
    if ErrIfNonzero then
    begin
      { the error names the base that was asked for }
      Base := 0;
      if not BigIsZero(Result) then
        Bad := True;
    end;
  end;
  if Bad then
  begin
    { the message holds the literal as a str: PyUnicode
      decoding of its first 200 bytes can fail first }
    CheckUtf8(TextBytes(Copy(S, 1, 200)), False);
    raise EPickleValueError.Create(Format(
      'invalid literal for int() with base %d: %s',
      [Base, TruncCodepoints(PyStrRepr(Copy(S, 1, 200)), 200)]));
  end;
  if Neg and not BigIsZero(Result) then
    Result := BigNeg(Result);
end;

{ strtol(s, &end, 0) as on LP64 C libraries (glibc, macOS):
  EndPos is the 1-based index of the first unparsed
  character, 1 when nothing was converted. }
function CStrtol(const S: string; out EndPos: Integer;
  out Overflow: Boolean): Int64;
var
  P, Base, D, Start: Integer;
  Neg: Boolean;
  Acc, Lim: UInt64;
begin
  Result := 0;
  Overflow := False;
  P := 1;
  { blanks in front are fine }
  while (P <= Length(S)) and PyIsSpace(S[P]) do
    Inc(P);
  Neg := False;
  if (P <= Length(S)) and (S[P] in ['+', '-']) then
  begin
    Neg := S[P] = '-';
    Inc(P);
  end;
  Base := 10;
  { the start tells the base, as in C }
  if (P <= Length(S)) and (S[P] = '0') then
  begin
    if (P + 2 <= Length(S)) and (S[P + 1] in ['x', 'X']) and
      (PyDigitValue(S[P + 2]) < 16) then
    begin
      Base := 16;
      Inc(P, 2);
    end
    else
      { the zero itself is a digit of the number }
      Base := 8;
  end;
  Start := P;
  Acc := 0;
  if Neg then
    { one more on the negative side }
    Lim := UInt64(High(Int64)) + 1
  else
    Lim := UInt64(High(Int64));
  while (P <= Length(S)) and (PyDigitValue(S[P]) < Base) do
  begin
    D := PyDigitValue(S[P]);
    if not Overflow then
    begin
      { look before the next digit is added }
      if Acc > (Lim - UInt64(D)) div UInt64(Base) then
        Overflow := True
      else
        Acc := Acc * UInt64(Base) + UInt64(D);
    end;
    { read on, so the end is known }
    Inc(P);
  end;
  { no digit at all }
  if P = Start then
  begin
    EndPos := 1;
    Exit;
  end;
  EndPos := P;
  { the caller looks at Overflow }
  if Overflow then
    Exit;
  if Neg then
  begin
    { it has no positive partner }
    if Acc = UInt64(High(Int64)) + 1 then
      Result := Low(Int64)
    else
      Result := -Int64(Acc);
  end
  else
    Result := Int64(Acc);
end;

function CaseMatch(const S: string; P: Integer;
  const Word: string): Boolean;
begin
  Result := LowerCase(Copy(S, P, Length(Word))) = Word;
end;

{ PyOS_string_to_double(s, &endptr, OverflowError): the
  dtoa grammar (no leading whitespace, no underscores),
  then inf/infinity/nan. }
function PyOSStringToDouble(const S: string;
  out EndPos: Integer): Double;
var
  P, IntStart, IntEnd, FracStart, FracEnd, Q: Integer;
  Neg: Boolean;
  IntPart, FracPart, ExpPart, Num: string;
  Bits: UInt64;
  Overflowed: Boolean;
begin
  Result := 0.0;
  P := 1;
  Neg := False;
  if (P <= Length(S)) and (S[P] in ['+', '-']) then
  begin
    Neg := S[P] = '-';
    Inc(P);
  end;
  IntStart := P;
  while (P <= Length(S)) and (S[P] in ['0'..'9']) do
    Inc(P);
  IntEnd := P;
  FracStart := P;
  FracEnd := P;
  if (P <= Length(S)) and (S[P] = '.') then
  begin
    Inc(P);
    FracStart := P;
    while (P <= Length(S)) and (S[P] in ['0'..'9']) do
      Inc(P);
    FracEnd := P;
  end;
  { no digits before or after the point }
  if (IntEnd = IntStart) and (FracEnd = FracStart) then
  begin
    { not a number: try inf/nan }
    P := 1;
    Neg := False;
    if (P <= Length(S)) and (S[P] in ['+', '-']) then
    begin
      Neg := S[P] = '-';
      Inc(P);
    end;
    if CaseMatch(S, P, 'inf') then
    begin
      Inc(P, 3);
      { the long form of the same word }
      if CaseMatch(S, P, 'inity') then
        Inc(P, 5);
      EndPos := P;
      if Neg then
        Exit(-MathX.Inf)
      else
        Exit(MathX.Inf);
    end;
    if CaseMatch(S, P, 'nan') then
    begin
      EndPos := P + 3;
      { the sign is only seen in the highest bit }
      if Neg then
        Bits := QWord($FFF8000000000000)
      else
        Bits := QWord($7FF8000000000000);
      Exit(DoubleOfBits(Bits));
    end;
    EndPos := 1;
    raise EPickleValueError.Create(Format(
      'could not convert string to float: ''%s''',
      [Utf8Replace(Copy(S, 1, 200))]));
  end;
  ExpPart := '';
  if (P <= Length(S)) and (S[P] in ['e', 'E']) then
  begin
    { an e without digits does not belong to the number }
    Q := P + 1;
    if (Q <= Length(S)) and (S[Q] in ['+', '-']) then
      Inc(Q);
    if (Q <= Length(S)) and (S[Q] in ['0'..'9']) then
    begin
      while (Q <= Length(S)) and (S[Q] in ['0'..'9']) do
        Inc(Q);
      ExpPart := 'e' + Copy(S, P + 1, Q - P - 1);
      P := Q;
    end;
  end;
  EndPos := P;
  IntPart := Copy(S, IntStart, IntEnd - IntStart);
  { Json does not want zeros in front }
  while (Length(IntPart) > 1) and (IntPart[1] = '0') do
    Delete(IntPart, 1, 1);
  { .5 is allowed here, but not in Json }
  if IntPart = '' then
    IntPart := '0';
  FracPart := Copy(S, FracStart, FracEnd - FracStart);
  Num := IntPart;
  if FracPart <> '' then
    Num := Num + '.' + FracPart;
  Num := Num + ExpPart;
  if Neg then
    Num := '-' + Num;
  Overflowed := False;
  try
    Result := JsonParse(Num).NumberValue;
    { all bits of the exponent and no fraction: infinity }
    if (FloatBitsOf(Result) and QWord($7FFFFFFFFFFFFFFF)) =
      QWord($7FF0000000000000) then
      Overflowed := True;
  except
    on Exception do
      Overflowed := True;
  end;
  if Overflowed then
    raise EPickleOverflowError.Create(Format(
      'value too large to convert to float: ''%s''',
      [Utf8Replace(Copy(S, 1, 200))]));
end;

end.
