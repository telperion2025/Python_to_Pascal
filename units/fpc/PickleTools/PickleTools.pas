unit PickleTools;

{ PickleTools - Pascal port of Python's pickletools
  module (subset).

  Ported from CPython 3.12 Lib/pickletools.py: genops()
  (opcode/argument/position triples with the full opcode
  table and per-kind argument readers), dis()
  (symbolic disassembly with stack/memo sanity checks and
  annotations), and optimize() (unused PUT removal with
  re-framing). The opcode table in opcodes.inc was
  generated from CPython's pickletools.opcodes (PSF).

  Documented gaps and adaptations:
  - Arguments are TJsonValue: ints that exceed Int64 are
    represented by their decimal string; bytes-family
    arguments are byte strings (dis renders them with a
    b'' prefix like CPython).
  - STRING argument decoding mirrors codecs.escape_decode
    for the standard escapes; invalid \x escapes raise
    CPython's ValueError text approximately.
  - UNICODE (raw-unicode-escape) decoding covers the
    standard escapes including \u/\U; lone surrogates are
    preserved as CESU-8 bytes.
  - dis writes through DisToStream (incremental, raising
    after the offending line as CPython does); the Dis
    convenience wrapper collects into a string and loses
    partial output on error.
  - The 'stack not empty after STOP' diagnostic lists
    stack entry ids instead of CPython's placeholder
    objects. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, Json;

type
  EPickleToolsError = class(Exception);

  TOpItem = record
    InfoIndex: Integer;
    HasArg: Boolean;
    Arg: TJsonValue;
    ArgIsBytes: Boolean;
    Pos: Int64;
    EndPos: Int64;
  end;

  TOpItemArray = array of TOpItem;

function GenOps(const Data: TByteArray): TOpItemArray;
function OpcodeNameOf(const Item: TOpItem): string;
function Disassemble(const Data: TByteArray;
  Annotate: Integer = 0): string;
procedure DisToStream(const Data: TByteArray;
  OutStream: TStream; Annotate: Integer = 0);
function Optimize(const Data: TByteArray): TByteArray;
function BytesReprOf(const Data: TByteArray): string;

implementation

uses
  StringX, BigNum;

{$I opcodes.inc}

function LowerHex2(V: Integer): string; forward;
function IsHexDigit(C: Char): Boolean; forward;
function HexVal(C: Char): Integer; forward;
function ByteArrayOf(B: Byte): TByteArray; forward;

function BytesReprOf(const Data: TByteArray): string;
var
  I: Integer;
  B: Byte;
begin
  Result := 'b''';
  for I := 0 to High(Data) do
  begin
    B := Data[I];
    case B of
      92: Result := Result + '\\';
      39: Result := Result + '\\' + Chr(39);
      10: Result := Result + '\n';
      13: Result := Result + '\r';
      9: Result := Result + '\t';
    else
      if (B >= 32) and (B < 127) then
        Result := Result + Chr(B)
      else
        Result := Result + '\x' +
          LowerHex2(B);
    end;
  end;
  Result := Result + Chr(39);
end;

function LowerHex2(V: Integer): string;
const
  H: string = '0123456789abcdef';
begin
  Result := H[(V shr 4) and 15 + 1] + H[(V and 15) + 1];
end;

function BytesToByteString(const Data: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(Data));
  for I := 0 to High(Data) do
    Result[I + 1] := Chr(Data[I]);
end;

function ByteStringToBytes(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

type
  TCursor = class
  private
    FData: TByteArray;
    FPos: Integer;
  public
    constructor Create(const AData: TByteArray);
    function AtEnd: Boolean;
    function Pos: Integer;
    function ReadByte: Integer;
    function ReadBytes(N: Integer): TByteArray;
    function ReadLineRaw: TByteArray;
    function Remaining: Integer;
  end;

constructor TCursor.Create(const AData: TByteArray);
begin
  inherited Create;
  FData := AData;
  FPos := 0;
end;

function TCursor.AtEnd: Boolean;
begin
  Result := FPos >= Length(FData);
end;

function TCursor.Pos: Integer;
begin
  Result := FPos;
end;

function TCursor.Remaining: Integer;
begin
  Result := Length(FData) - FPos;
end;

function TCursor.ReadByte: Integer;
begin
  if FPos >= Length(FData) then
    Exit(-1);
  Result := FData[FPos];
  Inc(FPos);
end;

function TCursor.ReadBytes(N: Integer): TByteArray;
var
  Avail: Integer;
begin
  if N < 0 then
    N := 0;
  Avail := Length(FData) - FPos;
  if Avail < N then
    N := Avail;
  Result := nil;
  SetLength(Result, N);
  if N > 0 then
    Move(FData[FPos], Result[0], N);
  Inc(FPos, N);
end;

function TCursor.ReadLineRaw: TByteArray;
var
  Start: Integer;
begin
  Start := FPos;
  while FPos < Length(FData) do
  begin
    if FData[FPos] = 10 then
    begin
      Inc(FPos);
      Break;
    end;
    Inc(FPos);
  end;
  Result := nil;
  SetLength(Result, FPos - Start);
  if FPos > Start then
    Move(FData[Start], Result[0], FPos - Start);
end;

procedure PTError(const Msg: string);
begin
  raise EPickleToolsError.Create(Msg);
end;

function ReadUint1(C: TCursor): Int64;
var
  B: Integer;
begin
  B := C.ReadByte;
  if B < 0 then
    PTError('not enough data in stream to read uint1');
  Result := B;
end;

function ReadUint2(C: TCursor): Int64;
var
  D: TByteArray;
begin
  D := C.ReadBytes(2);
  if Length(D) <> 2 then
    PTError('not enough data in stream to read uint2');
  Result := D[0] or (D[1] shl 8);
end;

function ReadInt4(C: TCursor): Int64;
var
  D: TByteArray;
  U: UInt32;
begin
  D := C.ReadBytes(4);
  if Length(D) <> 4 then
    PTError('not enough data in stream to read int4');
  U := UInt32(D[0]) or (UInt32(D[1]) shl 8) or
    (UInt32(D[2]) shl 16) or (UInt32(D[3]) shl 24);
  Result := Int64(Integer(U));
end;

function ReadUint4(C: TCursor): Int64;
var
  D: TByteArray;
begin
  D := C.ReadBytes(4);
  if Length(D) <> 4 then
    PTError('not enough data in stream to read uint4');
  Result := Int64(UInt32(D[0]) or (UInt32(D[1]) shl 8) or
    (UInt32(D[2]) shl 16) or (UInt32(D[3]) shl 24));
end;

function ReadUint8(C: TCursor): UInt64;
var
  D: TByteArray;
  I: Integer;
begin
  D := C.ReadBytes(8);
  if Length(D) <> 8 then
    PTError('not enough data in stream to read uint8');
  Result := 0;
  for I := 7 downto 0 do
    Result := (Result shl 8) or D[I];
end;

function EscapeDecode(const Data: TByteArray): TByteArray;
var
  I, B, V, Digits: Integer;
begin
  Result := nil;
  I := 0;
  while I <= High(Data) do
  begin
    B := Data[I];
    if B <> 92 then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Byte(B);
      Inc(I);
      Continue;
    end;
    Inc(I);
    if I > High(Data) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := 92;
      Break;
    end;
    B := Data[I];
    case B of
      97: V := 7;
      98: V := 8;
      102: V := 12;
      110: V := 10;
      114: V := 13;
      116: V := 9;
      118: V := 11;
      92: V := 92;
      39: V := 39;
      34: V := 34;
      10: V := -1;
    else
      V := -2;
    end;
    if V >= 0 then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Byte(V);
      Inc(I);
    end
    else if V = -1 then
      Inc(I)
    else if (B >= 48) and (B <= 55) then
    begin
      V := 0;
      Digits := 0;
      while (I <= High(Data)) and (Digits < 3) and
        (Data[I] >= 48) and (Data[I] <= 55) do
      begin
        V := V * 8 + (Data[I] - 48);
        Inc(I);
        Inc(Digits);
      end;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Byte(V and $FF);
    end
    else if B = Ord('x') then
    begin
      Inc(I);
      if (I + 1 > High(Data)) or
        (not IsHexDigit(Chr(Data[I]))) or
        (not IsHexDigit(Chr(Data[I + 1]))) then
        PTError('unexpected end of hex escape');
      V := HexVal(Chr(Data[I])) * 16 + HexVal(Chr(Data[I + 1]));
      Inc(I, 2);
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Byte(V);
    end
    else
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := 92;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Byte(B);
      Inc(I);
    end;
  end;
end;

function IsHexDigit(C: Char): Boolean;
begin
  Result := ((C >= '0') and (C <= '9')) or
    ((C >= 'a') and (C <= 'f')) or
    ((C >= 'A') and (C <= 'F'));
end;

function HexVal(C: Char): Integer;
begin
  if C <= '9' then
    Result := Ord(C) - Ord('0')
  else if C <= 'F' then
    Result := Ord(C) - Ord('A') + 10
  else
    Result := Ord(C) - Ord('a') + 10;
end;


function ReadLineStringNL(C: TCursor;
  Decode, StripQuotes: Boolean): TByteArray;
var
  Data, Q: TByteArray;
  I: Integer;
begin
  Data := C.ReadLineRaw;
  if (Length(Data) = 0) or (Data[High(Data)] <> 10) then
    PTError('no newline found when trying to read stringnl');
  SetLength(Data, Length(Data) - 1);
  if StripQuotes then
  begin
    Q := nil;
    for I := 0 to 1 do
    begin
      if I = 0 then
        Q := ByteArrayOf(34)
      else
        Q := ByteArrayOf(39);
      if (Length(Data) > 0) and (Data[0] = Q[0]) then
      begin
        if Data[High(Data)] <> Q[0] then
          PTError(Format(
            'strinq quote %s not found at both ends of %s',
            [BytesReprOf(Q), BytesReprOf(Data)]));
        if Length(Data) <= 2 then
          Data := nil
        else
          Data := System.Copy(Data, 1, Length(Data) - 2);
        Q := nil;
        Break;
      end;
    end;
    if Q <> nil then
      PTError('no string quotes around ' + BytesReprOf(Data));
  end;
  if Decode then
    Result := EscapeDecode(Data)
  else
    Result := Data;
end;

function ReadCounted(C: TCursor; KindName: string;
  N: Int64; IsBytesName: string): TByteArray;
var
  Got: Integer;
begin
  if N < 0 then
    PTError(Format('%s byte count < 0: %d', [IsBytesName, N]));
  Result := C.ReadBytes(Integer(N));
  Got := Length(Result);
  if Got <> N then
    PTError(Format('expected %d bytes in a %s, but only %d remain',
      [N, KindName, Got]));
end;

function ParseDecimalToBig(const S: TByteArray): TBigNum;
var
  I, Start, Stop: Integer;
  Neg: Boolean;
  Digits: string;
  PrevUnderscore: Boolean;
begin
  Start := 0;
  Stop := High(S);
  while (Start <= Stop) and
    ((S[Start] = 32) or (S[Start] = 9) or (S[Start] = 10) or
     (S[Start] = 13) or (S[Start] = 11) or (S[Start] = 12)) do
    Inc(Start);
  while (Stop >= Start) and
    ((S[Stop] = 32) or (S[Stop] = 9) or (S[Stop] = 10) or
     (S[Stop] = 13) or (S[Stop] = 11) or (S[Stop] = 12)) do
    Dec(Stop);
  Neg := False;
  I := Start;
  if (I <= Stop) and (S[I] = 45) then
  begin
    Neg := True;
    Inc(I);
  end
  else if (I <= Stop) and (S[I] = 43) then
    Inc(I);
  Digits := '';
  PrevUnderscore := True;
  while I <= Stop do
  begin
    if (S[I] >= 48) and (S[I] <= 57) then
    begin
      Digits := Digits + Chr(S[I]);
      PrevUnderscore := False;
    end
    else if (S[I] = 95) and (not PrevUnderscore) then
      PrevUnderscore := True
    else
      PTError(Format(
        'invalid literal for int() with base 10: %s',
        [BytesReprOf(S)]));
    Inc(I);
  end;
  if (Digits = '') or PrevUnderscore then
    PTError(Format(
      'invalid literal for int() with base 10: %s',
      [BytesReprOf(S)]));
  Result := BigFromString(Digits);
  if Neg then
    Result := BigNeg(Result);
end;

function BigToArg(const B: TBigNum): TJsonValue;
var
  V: Int64;
begin
  if BigTryToInt64(B, V) then
    Result := JsonInt(V)
  else
    Result := JsonString(BigToString(B));
end;

function DecodeLongBytes(const Data: TByteArray): TBigNum;
var
  I: Integer;
  Acc: TBigNum;
begin
  Acc := BigZero;
  for I := High(Data) downto 0 do
  begin
    Acc := BigShl(Acc, 8);
    Acc := BigAdd(Acc, BigFromInt64(Data[I]));
  end;
  if (Length(Data) > 0) and
    ((Data[High(Data)] and $80) <> 0) then
    Acc := BigSub(Acc, BigPow(BigFromInt64(2),
      UInt64(Length(Data) * 8)));
  Result := Acc;
end;

procedure AppendCpBytes(var OutBytes: TByteArray; CpVal: Integer);
begin
  if CpVal < $80 then
  begin
    SetLength(OutBytes, Length(OutBytes) + 1);
    OutBytes[High(OutBytes)] := Byte(CpVal);
  end
  else if CpVal < $800 then
  begin
    SetLength(OutBytes, Length(OutBytes) + 2);
    OutBytes[High(OutBytes) - 1] := Byte($C0 or (CpVal shr 6));
    OutBytes[High(OutBytes)] := Byte($80 or (CpVal and $3F));
  end
  else if CpVal < $10000 then
  begin
    SetLength(OutBytes, Length(OutBytes) + 3);
    OutBytes[High(OutBytes) - 2] := Byte($E0 or (CpVal shr 12));
    OutBytes[High(OutBytes) - 1] :=
      Byte($80 or ((CpVal shr 6) and $3F));
    OutBytes[High(OutBytes)] := Byte($80 or (CpVal and $3F));
  end
  else
  begin
    SetLength(OutBytes, Length(OutBytes) + 4);
    OutBytes[High(OutBytes) - 3] := Byte($F0 or (CpVal shr 18));
    OutBytes[High(OutBytes) - 2] :=
      Byte($80 or ((CpVal shr 12) and $3F));
    OutBytes[High(OutBytes) - 1] :=
      Byte($80 or ((CpVal shr 6) and $3F));
    OutBytes[High(OutBytes)] := Byte($80 or (CpVal and $3F));
  end;
end;

function RawUnicodeEscapeDecode(const Data: TByteArray): string;
var
  I, B, V, Digits: Integer;
  OutBytes: TByteArray;
begin
  OutBytes := nil;
  I := 0;
  while I <= High(Data) do
  begin
    B := Data[I];
    if B <> 92 then
    begin
      AppendCpBytes(OutBytes, B);
      Inc(I);
      Continue;
    end;
    Inc(I);
    if I > High(Data) then
    begin
      AppendCpBytes(OutBytes, 92);
      Break;
    end;
    B := Data[I];
    case B of
      97: begin AppendCpBytes(OutBytes, 7); Inc(I); end;
      98: begin AppendCpBytes(OutBytes, 8); Inc(I); end;
      102: begin AppendCpBytes(OutBytes, 12); Inc(I); end;
      110: begin AppendCpBytes(OutBytes, 10); Inc(I); end;
      114: begin AppendCpBytes(OutBytes, 13); Inc(I); end;
      116: begin AppendCpBytes(OutBytes, 9); Inc(I); end;
      118: begin AppendCpBytes(OutBytes, 11); Inc(I); end;
      92: begin AppendCpBytes(OutBytes, 92); Inc(I); end;
      39: begin AppendCpBytes(OutBytes, 39); Inc(I); end;
      34: begin AppendCpBytes(OutBytes, 34); Inc(I); end;
      10: Inc(I);
    else
      if (B >= 48) and (B <= 55) then
      begin
        V := 0;
        Digits := 0;
        while (I <= High(Data)) and (Digits < 3) and
          (Data[I] >= 48) and (Data[I] <= 55) do
        begin
          V := V * 8 + (Data[I] - 48);
          Inc(I);
          Inc(Digits);
        end;
        AppendCpBytes(OutBytes, V and $FF);
      end
      else if B = Ord('x') then
      begin
        Inc(I);
        if (I + 1 > High(Data)) or
          (not IsHexDigit(Chr(Data[I]))) or
          (not IsHexDigit(Chr(Data[I + 1]))) then
          PTError('unexpected end of hex escape');
        AppendCpBytes(OutBytes, HexVal(Chr(Data[I])) * 16 +
          HexVal(Chr(Data[I + 1])));
        Inc(I, 2);
      end
      else if B = Ord('u') then
      begin
        Inc(I);
        V := 0;
        Digits := 0;
        while Digits < 4 do
        begin
          if (I > High(Data)) or
            (not IsHexDigit(Chr(Data[I]))) then
            PTError('truncated \uXXXX escape');
          V := V * 16 + HexVal(Chr(Data[I]));
          Inc(I);
          Inc(Digits);
        end;
        AppendCpBytes(OutBytes, V);
      end
      else if B = Ord('U') then
      begin
        Inc(I);
        V := 0;
        Digits := 0;
        while Digits < 8 do
        begin
          if (I > High(Data)) or
            (not IsHexDigit(Chr(Data[I]))) then
            PTError('truncated \UXXXXXXXX escape');
          V := V * 16 + HexVal(Chr(Data[I]));
          Inc(I);
          Inc(Digits);
        end;
        AppendCpBytes(OutBytes, V);
      end
      else
      begin
        AppendCpBytes(OutBytes, 92);
        AppendCpBytes(OutBytes, B);
        Inc(I);
      end;
    end;
  end;
  Result := BytesToByteString(OutBytes);
end;

function ParseFloatText(const S: TByteArray): Double;
var
  T, LC: string;
  FS: TFormatSettings;
  Bits: UInt64;
begin
  T := BytesToByteString(S);
  LC := LowerCase(Trim(T));
  if (LC = 'inf') or (LC = '+inf') or (LC = 'infinity') or
    (LC = '+infinity') then
  begin
    Bits := UInt64($7FF0000000000000);
    Move(Bits, Result, SizeOf(Result));
    Exit;
  end;
  if (LC = '-inf') or (LC = '-infinity') then
  begin
    Bits := UInt64($FFF0000000000000);
    Move(Bits, Result, SizeOf(Result));
    Exit;
  end;
  if (LC = 'nan') or (LC = '+nan') then
  begin
    Bits := UInt64($7FF8000000000000);
    Move(Bits, Result, SizeOf(Result));
    Exit;
  end;
  if LC = '-nan' then
  begin
    Bits := UInt64($FFF8000000000000);
    Move(Bits, Result, SizeOf(Result));
    Exit;
  end;
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  FS.ThousandSeparator := #0;
  if not TryStrToFloat(T, Result, FS) then
    PTError(Format('could not convert string to float: %s',
      [BytesReprOf(S)]));
end;

procedure ReadArgInto(C: TCursor; Kind: TPTArgKind;
  var Item: TOpItem);
var
  Data: TByteArray;
  N: Int64;
  U8: UInt64;
  I: Integer;
  D: Double;
  Bits: UInt64;
begin
  Item.HasArg := Kind <> akNone;
  Item.ArgIsBytes := False;
  Item.Arg := JsonNull;
  case Kind of
    akNone:
      ;
    akUint1:
      Item.Arg := JsonInt(ReadUint1(C));
    akUint2:
      Item.Arg := JsonInt(ReadUint2(C));
    akInt4:
      Item.Arg := JsonInt(ReadInt4(C));
    akUint4:
      Item.Arg := JsonInt(ReadUint4(C));
    akUint8:
      begin
        U8 := ReadUint8(C);
        if U8 <= UInt64(High(Int64)) then
          Item.Arg := JsonInt(Int64(U8))
        else
          Item.Arg := JsonString(IntToStr(Int64(U8)));
      end;
    akFloat8:
      begin
        Data := C.ReadBytes(8);
        if Length(Data) <> 8 then
          PTError('not enough data in stream to read float8');
        Bits := 0;
        for I := 0 to 7 do
          Bits := (Bits shl 8) or Data[I];
        Move(Bits, D, SizeOf(D));
        Item.Arg := JsonNumber(D);
      end;
    akFloatNL:
      begin
        Data := ReadLineStringNL(C, False, False);
        Item.Arg := JsonNumber(ParseFloatText(Data));
      end;
    akDecimalShort:
      begin
        Data := ReadLineStringNL(C, False, False);
        if (Length(Data) = 2) and (Data[0] = Ord('0')) and
          (Data[1] = Ord('0')) then
          Item.Arg := JsonBool(False)
        else if (Length(Data) = 2) and (Data[0] = Ord('0')) and
          (Data[1] = Ord('1')) then
          Item.Arg := JsonBool(True)
        else
          Item.Arg := BigToArg(ParseDecimalToBig(Data));
      end;
    akDecimalLong:
      begin
        Data := ReadLineStringNL(C, False, False);
        if (Length(Data) > 0) and
          (Data[High(Data)] = Ord('L')) then
          SetLength(Data, Length(Data) - 1);
        Item.Arg := BigToArg(ParseDecimalToBig(Data));
      end;
    akLong1:
      begin
        N := ReadUint1(C);
        Data := C.ReadBytes(Integer(N));
        if Length(Data) <> N then
          PTError('not enough data in stream to read long1');
        Item.Arg := BigToArg(DecodeLongBytes(Data));
      end;
    akLong4:
      begin
        N := ReadInt4(C);
        if N < 0 then
          PTError(Format('long4 byte count < 0: %d', [N]));
        Data := C.ReadBytes(Integer(N));
        if Length(Data) <> N then
          PTError('not enough data in stream to read long4');
        Item.Arg := BigToArg(DecodeLongBytes(Data));
      end;
    akStringNL:
      begin
        Data := ReadLineStringNL(C, True, True);
        Item.Arg := JsonString(BytesToByteString(Data));
      end;
    akStringNLNoEscape:
      begin
        Data := ReadLineStringNL(C, False, False);
        Item.Arg := JsonString(BytesToByteString(Data));
      end;
    akStringNLPair:
      begin
        Data := ReadLineStringNL(C, False, False);
        Item.Arg := JsonString(BytesToByteString(Data) + ' ' +
          BytesToByteString(ReadLineStringNL(C, False, False)));
      end;
    akString1:
      begin
        N := ReadUint1(C);
        Data := ReadCounted(C, 'string1', N, 'string1');
        Item.Arg := JsonString(BytesToByteString(Data));
      end;
    akString4:
      begin
        N := ReadInt4(C);
        Data := ReadCounted(C, 'string4', N, 'string4');
        Item.Arg := JsonString(BytesToByteString(Data));
      end;
    akBytes1:
      begin
        N := ReadUint1(C);
        Data := ReadCounted(C, 'bytes1', N, 'bytes1');
        Item.Arg := JsonString(BytesToByteString(Data));
        Item.ArgIsBytes := True;
      end;
    akBytes4:
      begin
        N := ReadUint4(C);
        Data := ReadCounted(C, 'bytes4', N, 'bytes4');
        Item.Arg := JsonString(BytesToByteString(Data));
        Item.ArgIsBytes := True;
      end;
    akBytes8:
      begin
        U8 := ReadUint8(C);
        if U8 > UInt64(High(Int64)) then
          PTError(Format(
            'bytes8 byte count > sys.maxsize: %d',
            [Int64(U8)]));
        Data := ReadCounted(C, 'bytes8', Int64(U8), 'bytes8');
        Item.Arg := JsonString(BytesToByteString(Data));
        Item.ArgIsBytes := True;
      end;
    akByteArray8:
      begin
        U8 := ReadUint8(C);
        if U8 > UInt64(High(Int64)) then
          PTError(Format(
            'bytearray8 byte count > sys.maxsize: %d',
            [Int64(U8)]));
        Data := ReadCounted(C, 'bytearray8', Int64(U8),
          'bytearray8');
        Item.Arg := JsonString(BytesToByteString(Data));
        Item.ArgIsBytes := True;
      end;
    akUnicodeNL:
      begin
        Data := C.ReadLineRaw;
        if (Length(Data) = 0) or (Data[High(Data)] <> 10) then
          PTError('no newline found when trying to read ' +
            'unicodestringnl');
        SetLength(Data, Length(Data) - 1);
        Item.Arg := JsonString(RawUnicodeEscapeDecode(Data));
      end;
    akUnicode1:
      begin
        N := ReadUint1(C);
        Data := ReadCounted(C, 'unicodestring1', N,
          'unicodestring1');
        Item.Arg := JsonString(BytesToByteString(Data));
      end;
    akUnicode4:
      begin
        N := ReadUint4(C);
        Data := ReadCounted(C, 'unicodestring4', N,
          'unicodestring4');
        Item.Arg := JsonString(BytesToByteString(Data));
      end;
    akUnicode8:
      begin
        U8 := ReadUint8(C);
        if U8 > UInt64(High(Int64)) then
          PTError(Format(
            'unicodestring8 byte count > sys.maxsize: %d',
            [Int64(U8)]));
        Data := ReadCounted(C, 'unicodestring8', Int64(U8),
          'unicodestring8');
        Item.Arg := JsonString(BytesToByteString(Data));
      end;
  end;
end;

function FindOpcodeIdx(Code: Byte): Integer;
var
  I: Integer;
begin
  for I := 0 to High(PT_OPCODES) do
    if PT_OPCODES[I].Code = Code then
      Exit(I);
  Result := -1;
end;

function GenOps(const Data: TByteArray): TOpItemArray;
var
  C: TCursor;
  B, Idx, P: Integer;
  Item: TOpItem;
begin
  Result := nil;
  C := TCursor.Create(Data);
  try
    while True do
    begin
      P := C.Pos;
      B := C.ReadByte;
      if B < 0 then
        PTError('pickle exhausted before seeing STOP');
      Idx := FindOpcodeIdx(Byte(B));
      if Idx < 0 then
        PTError(Format('at position %d, opcode %s unknown',
          [P, BytesReprOf(ByteArrayOf(Byte(B)))]));
      Item.InfoIndex := Idx;
      Item.Pos := P;
      ReadArgInto(C, PT_OPCODES[Idx].ArgKind, Item);
      Item.EndPos := C.Pos;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Item;
      if B = Ord('.') then
        Break;
    end;
  finally
    C.Free;
  end;
end;

function OpcodeNameOf(const Item: TOpItem): string;
begin
  Result := PT_OPCODES[Item.InfoIndex].Name;
end;

function ByteArrayOf(B: Byte): TByteArray;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0] := B;
end;


function CodeStrOf(Code: Byte): string;
begin
  if (Code >= 32) and (Code < 127) and (Code <> 92) and
    (Code <> 39) then
    Result := Chr(Code)
  else
    Result := '\x' + LowerHex2(Code);
end;

function ArgReprOf(const Item: TOpItem): string;
begin
  if Item.ArgIsBytes then
    Exit(BytesReprOf(ByteStringToBytes(Item.Arg.StringValue)));
  { Int64-overflow integers are stored as decimal strings;
    render them unquoted like CPython ints. }
  if (Item.Arg.Kind = jkString) and
    (PT_OPCODES[Item.InfoIndex].ArgKind in
     [akDecimalShort, akDecimalLong, akLong1, akLong4,
      akUint1, akUint2, akInt4, akUint4, akUint8]) then
    Exit(Item.Arg.StringValue);
  Exit(PythonReprOf(Item.Arg));
end;

procedure WriteStr(OutStream: TStream; const S: string);
begin
  if Length(S) > 0 then
    OutStream.Write(S[1], Length(S));
end;

procedure DisToStream(const Data: TByteArray;
  OutStream: TStream; Annotate: Integer);
var
  Items: TOpItemArray;
  Stack: array of Int64;
  MarkStack: array of Int64;
  MemoKeys, MemoVals: array of Int64;
  NextId: Int64;
  MaxProto: Integer;
  AnnoCol: Integer;
  I, J, Idx, NumToPop, MemoIdx: Integer;
  Info: TOpcodeInfo;
  Line, MarkMsg, ErrMsg, AName: string;
  AfterIds: array of Int64;
  IsGet: Boolean;
  MemoVal: Int64;

  function StackTopIsMark: Boolean;
  begin
    Result := (Length(Stack) > 0) and
      (Stack[High(Stack)] = -1);
  end;

  function FindMemo(K: Int64; out V: Int64): Boolean;
  var
    Q: Integer;
  begin
    Result := False;
    V := 0;
    for Q := 0 to High(MemoKeys) do
      if MemoKeys[Q] = K then
      begin
        V := MemoVals[Q];
        Exit(True);
      end;
  end;

begin
  Items := GenOps(Data);
  Stack := nil;
  MarkStack := nil;
  MemoKeys := nil;
  MemoVals := nil;
  NextId := 1;
  MaxProto := -1;
  AnnoCol := Annotate;
  for Idx := 0 to High(Items) do
  begin
    Info := PT_OPCODES[Items[Idx].InfoIndex];
    AName := Info.Name;
    if Info.Proto > MaxProto then
      MaxProto := Info.Proto;
    { pos prefix }
    Line := Format('%5d: ', [Items[Idx].Pos]);
    { "%-4s %s%s" % (code_str, indent*len(markstack), name) }
    MarkMsg := '';
    ErrMsg := '';
    Line := Line + CodeStrOf(Info.Code);
    while Length(Line) - 7 < 4 do
      Line := Line + ' ';
    Line := Line + ' ';
    for J := 1 to Length(MarkStack) * 4 do
      Line := Line + ' ';
    Line := Line + AName;
    NumToPop := Info.BeforeLen;
    IsGet := False;
    AfterIds := nil;
    { mark handling }
    if (Info.BeforeMarkIndex >= 0) or
      ((AName = 'POP') and StackTopIsMark) then
    begin
      if Length(MarkStack) > 0 then
      begin
        MarkMsg := Format('(MARK at %d)',
          [MarkStack[High(MarkStack)]]);
        SetLength(MarkStack, Length(MarkStack) - 1);
        while (Length(Stack) > 0) and
          (Stack[High(Stack)] <> -1) do
          SetLength(Stack, Length(Stack) - 1);
        if Length(Stack) > 0 then
          SetLength(Stack, Length(Stack) - 1);
        if Info.BeforeMarkIndex >= 0 then
          NumToPop := Info.BeforeMarkIndex
        else
          NumToPop := 0;
      end
      else
      begin
        ErrMsg := 'no MARK exists on stack';
        MarkMsg := ErrMsg;
      end;
    end;
    { memo handling }
    if (AName = 'PUT') or (AName = 'BINPUT') or
      (AName = 'LONG_BINPUT') or (AName = 'MEMOIZE') then
    begin
      if AName = 'MEMOIZE' then
      begin
        MemoIdx := Length(MemoKeys);
        MarkMsg := Format('(as %d)', [MemoIdx]);
      end
      else
        MemoIdx := Integer(Items[Idx].Arg.IntValue);
      if FindMemo(MemoIdx, MemoVal) then
      begin
        if AName = 'MEMOIZE' then
          ErrMsg := 'memo key None already defined'
        else
          ErrMsg := Format('memo key %s already defined',
            [ArgReprOf(Items[Idx])]);
      end
      else if Length(Stack) = 0 then
        ErrMsg := 'stack is empty -- can''t store into memo'
      else if StackTopIsMark then
        ErrMsg := 'can''t store markobject in the memo'
      else
      begin
        SetLength(MemoKeys, Length(MemoKeys) + 1);
        SetLength(MemoVals, Length(MemoVals) + 1);
        MemoKeys[High(MemoKeys)] := MemoIdx;
        MemoVals[High(MemoVals)] := Stack[High(Stack)];
      end;
    end
    else if (AName = 'GET') or (AName = 'BINGET') or
      (AName = 'LONG_BINGET') then
    begin
      IsGet := True;
      if FindMemo(Items[Idx].Arg.IntValue, MemoVal) then
      begin
        SetLength(AfterIds, 1);
        AfterIds[0] := MemoVal;
      end
      else
        ErrMsg := Format(
          'memo key %s has never been stored into',
          [ArgReprOf(Items[Idx])]);
    end;
    if Items[Idx].HasArg or (MarkMsg <> '') then
    begin
      for J := 1 to 10 - Length(AName) do
        Line := Line + ' ';
      if Items[Idx].HasArg then
      begin
        if (AName = 'STRING') or (AName = 'BINSTRING') or
          (AName = 'SHORT_BINSTRING') then
          Line := Line + ' ' +
            PythonAsciiStr(Items[Idx].Arg.StringValue)
        else
          Line := Line + ' ' + ArgReprOf(Items[Idx]);
      end;
      if MarkMsg <> '' then
        Line := Line + ' ' + MarkMsg;
    end;
    if Annotate <> 0 then
    begin
      for J := 1 to AnnoCol - Length(Line) do
        Line := Line + ' ';
      AnnoCol := Length(Line);
      if AnnoCol > 50 then
        AnnoCol := Annotate;
      Line := Line + ' ' + Info.Doc;
    end;
    WriteStr(OutStream, Line + #10);
    if ErrMsg <> '' then
      PTError(ErrMsg);
    { stack effects }
    if Length(Stack) < NumToPop then
      PTError(Format(
        'tries to pop %d items from stack with only %d items',
        [NumToPop, Length(Stack)]));
    if NumToPop > 0 then
      SetLength(Stack, Length(Stack) - NumToPop);
    if Info.AfterMark then
    begin
      SetLength(MarkStack, Length(MarkStack) + 1);
      MarkStack[High(MarkStack)] := Items[Idx].Pos;
    end;
    if IsGet and (Length(AfterIds) = 1) then
    begin
      SetLength(Stack, Length(Stack) + 1);
      Stack[High(Stack)] := AfterIds[0];
    end
    else
    begin
      for J := 1 to Info.AfterLen do
      begin
        SetLength(Stack, Length(Stack) + 1);
        if Info.AfterMark and (Info.AfterLen = 1) then
          Stack[High(Stack)] := -1
        else
        begin
          Stack[High(Stack)] := NextId;
          Inc(NextId);
        end;
      end;
    end;
  end;
  WriteStr(OutStream, Format(
    'highest protocol among opcodes = %d' + #10, [MaxProto]));
  if Length(Stack) > 0 then
  begin
    Line := 'stack not empty after STOP: [';
    for I := 0 to High(Stack) do
    begin
      if I > 0 then
        Line := Line + ', ';
      Line := Line + IntToStr(Stack[I]);
    end;
    PTError(Line + ']');
  end;
end;

function Disassemble(const Data: TByteArray;
  Annotate: Integer): string;
var
  MS: TStringStream;
begin
  MS := TStringStream.Create('');
  try
    DisToStream(Data, MS, Annotate);
    Result := MS.DataString;
  finally
    MS.Free;
  end;
end;

{ ---- optimize ---- }

function PackPutIdx(Idx: Int64; Proto: Integer;
  Bin: Boolean): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  if Proto >= 4 then
  begin
    SetLength(Result, 1);
    Result[0] := $94;
  end
  else if Bin then
  begin
    if Idx < 256 then
    begin
      SetLength(Result, 2);
      Result[0] := Ord('q');
      Result[1] := Byte(Idx);
    end
    else
    begin
      SetLength(Result, 5);
      Result[0] := Ord('r');
      for I := 0 to 3 do
        Result[1 + I] := Byte((UInt64(Idx) shr (8 * I)) and $FF);
    end;
  end
  else
  begin
    Result := ByteStringToBytes('p' + IntToStr(Idx) + #10);
  end;
end;

function PackGetIdx(Idx: Int64; Bin: Boolean): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  if Bin then
  begin
    if Idx < 256 then
    begin
      SetLength(Result, 2);
      Result[0] := Ord('h');
      Result[1] := Byte(Idx);
    end
    else
    begin
      SetLength(Result, 5);
      Result[0] := Ord('j');
      for I := 0 to 3 do
        Result[1 + I] := Byte((UInt64(Idx) shr (8 * I)) and $FF);
    end;
  end
  else
    Result := ByteStringToBytes('g' + IntToStr(Idx) + #10);
end;

type
  TOpEntryKind = (oePut, oeGet, oeRaw);
  TOpEntry = record
    Kind: TOpEntryKind;
    Arg: Int64;
    Pos: Int64;
    EndPos: Int64;
  end;

function IntSetContains(const SetArr: array of Int64;
  V: Int64): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(SetArr) do
    if SetArr[I] = V then
      Exit(True);
end;

function Optimize(const Data: TByteArray): TByteArray;
var
  Items: TOpItemArray;
  OldIds: array of Int64;
  NewKeys, NewVals: array of Int64;
  Entries: array of TOpEntry;
  Proto, I, Idx: Integer;
  ProtoHeader: TByteArray;
  OutStream: TMemoryStream;
  FrameBuf: TByteArray;
  Framing: Boolean;
  E: TOpEntry;
  Chunk: TByteArray;
  Frameless: Boolean;
  Bin: Boolean;
  J: Integer;
  Found: Boolean;

  procedure CommitFrame(Force: Boolean);
  var
    Hdr: TByteArray;
    K: Integer;
  begin
    if not Framing then
      Exit;
    if (Length(FrameBuf) >= 65536) or Force then
    begin
      if Length(FrameBuf) >= 4 then
      begin
        SetLength(Hdr, 9);
        Hdr[0] := $95;
        for K := 0 to 7 do
          Hdr[1 + K] :=
            Byte((UInt64(Length(FrameBuf)) shr (8 * K)) and $FF);
        OutStream.Write(Hdr[0], Length(Hdr));
      end;
      if Length(FrameBuf) > 0 then
        OutStream.Write(FrameBuf[0], Length(FrameBuf));
      FrameBuf := nil;
    end;
  end;

  procedure BufferWrite(const B: TByteArray);
  begin
    if Length(B) = 0 then
      Exit;
    if Framing then
    begin
      SetLength(FrameBuf, Length(FrameBuf) + Length(B));
      Move(B[0], FrameBuf[Length(FrameBuf) - Length(B)],
        Length(B));
    end
    else
      OutStream.Write(B[0], Length(B));
  end;

begin
  Result := nil;
  Items := GenOps(Data);
  OldIds := nil;
  NewKeys := nil;
  NewVals := nil;
  Entries := nil;
  Proto := 0;
  ProtoHeader := nil;
  for I := 0 to High(Items) do
  begin
    if Pos('PUT', PT_OPCODES[Items[I].InfoIndex].Name) > 0 then
    begin
      if not IntSetContains(OldIds, Items[I].Arg.IntValue) then
      begin
        SetLength(OldIds, Length(OldIds) + 1);
        OldIds[High(OldIds)] := Items[I].Arg.IntValue;
      end;
      SetLength(Entries, Length(Entries) + 1);
      Entries[High(Entries)].Kind := oePut;
      Entries[High(Entries)].Arg := Items[I].Arg.IntValue;
    end
    else if PT_OPCODES[Items[I].InfoIndex].Name = 'MEMOIZE' then
    begin
      Idx := Length(OldIds);
      SetLength(OldIds, Length(OldIds) + 1);
      OldIds[High(OldIds)] := Idx;
      SetLength(Entries, Length(Entries) + 1);
      Entries[High(Entries)].Kind := oePut;
      Entries[High(Entries)].Arg := Idx;
    end
    else if Pos('FRAME',
      PT_OPCODES[Items[I].InfoIndex].Name) > 0 then
      begin
      end
    else if Pos('GET',
      PT_OPCODES[Items[I].InfoIndex].Name) > 0 then
    begin
      if PT_OPCODES[Items[I].InfoIndex].Proto > Proto then
        Proto := PT_OPCODES[Items[I].InfoIndex].Proto;
      Found := False;
      for J := 0 to High(NewKeys) do
        if NewKeys[J] = Items[I].Arg.IntValue then
          Found := True;
      if not Found then
      begin
        SetLength(NewKeys, Length(NewKeys) + 1);
        SetLength(NewVals, Length(NewVals) + 1);
        NewKeys[High(NewKeys)] := Items[I].Arg.IntValue;
        NewVals[High(NewVals)] := -1;
      end;
      SetLength(Entries, Length(Entries) + 1);
      Entries[High(Entries)].Kind := oeGet;
      Entries[High(Entries)].Arg := Items[I].Arg.IntValue;
    end
    else if PT_OPCODES[Items[I].InfoIndex].Name = 'PROTO' then
    begin
      if Items[I].Arg.IntValue > Proto then
        Proto := Integer(Items[I].Arg.IntValue);
      if Items[I].Pos = 0 then
        ProtoHeader := System.Copy(Data, 0,
          Integer(Items[I].EndPos))
      else
      begin
        SetLength(Entries, Length(Entries) + 1);
        Entries[High(Entries)].Kind := oeRaw;
        Entries[High(Entries)].Pos := Items[I].Pos;
        Entries[High(Entries)].EndPos := Items[I].EndPos;
      end;
    end
    else
    begin
      SetLength(Entries, Length(Entries) + 1);
      Entries[High(Entries)].Kind := oeRaw;
      Entries[High(Entries)].Pos := Items[I].Pos;
      Entries[High(Entries)].EndPos := Items[I].EndPos;
    end;
  end;
  OutStream := TMemoryStream.Create;
  try
    if Length(ProtoHeader) > 0 then
      OutStream.Write(ProtoHeader[0], Length(ProtoHeader));
    Bin := Proto >= 1;
    Framing := Proto >= 4;
    FrameBuf := nil;
    Idx := 0;
    for I := 0 to High(Entries) do
    begin
      E := Entries[I];
      Frameless := False;
      if E.Kind = oePut then
      begin
        Found := False;
        for J := 0 to High(NewKeys) do
          if NewKeys[J] = E.Arg then
            Found := True;
        if not Found then
          Continue;
        Chunk := PackPutIdx(Idx, Proto, Bin);
        for J := 0 to High(NewKeys) do
          if NewKeys[J] = E.Arg then
            NewVals[J] := Idx;
        Inc(Idx);
      end
      else if E.Kind = oeGet then
      begin
        Chunk := nil;
        for J := 0 to High(NewKeys) do
          if NewKeys[J] = E.Arg then
            Chunk := PackGetIdx(NewVals[J], Bin);
      end
      else
      begin
        Chunk := System.Copy(Data, Integer(E.Pos),
          Integer(E.EndPos - E.Pos));
        Frameless := Length(Chunk) > 65536;
      end;
      CommitFrame(Frameless);
      if Frameless then
      begin
        if Length(Chunk) > 0 then
          OutStream.Write(Chunk[0], Length(Chunk));
      end
      else
        BufferWrite(Chunk);
    end;
    if Framing then
    begin
      if Length(FrameBuf) > 0 then
        CommitFrame(True);
    end;
    SetLength(Result, OutStream.Size);
    if OutStream.Size > 0 then
    begin
      OutStream.Position := 0;
      OutStream.Read(Result[0], OutStream.Size);
    end;
  finally
    OutStream.Free;
  end;
end;

end.
