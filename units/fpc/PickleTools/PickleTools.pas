unit PickleTools;

{ PickleTools - Pascal port of Python's pickletools module.

  Ported from CPython 3.12 Lib/pickletools.py: genops() (opcode /
  argument / position triples with the full opcode table and per-kind
  argument readers), dis() (symbolic disassembly with stack/memo sanity
  checks, MARK indentation and annotations) and optimize() (unused PUT
  removal through pickle._Pickler's put/get encodings and framer).
  The opcode table in opcodes.inc was generated from CPython's
  pickletools.opcodes; stacknames.inc (src/pickletools_stacknames.py)
  holds each opcode's stack_after names (PSF).

  Depth pass 2026-12-19, checked against goldens recorded from CPython
  3.12.13 (src/pickletools_goldens.py):
  - genops is lazy (TGenOpsIterator): a malformed pickle raises after
    the earlier items were delivered, and dis prints every line up to
    the offending opcode before raising, as CPython does.
  - dis takes indentlevel and a memo (TDisMemo) that can be shared
    across calls; its emulated stack holds the StackObject names, so
    'stack not empty after STOP: [...]' matches CPython, and an empty
    stack indexed after a MARK was popped raises IndexError.
  - Argument readers follow CPython: STRING / BINSTRING /
    SHORT_BINSTRING decode as latin-1 after codecs.escape_decode
    (Trailing \ and invalid \x escape errors with their positions);
    GLOBAL/INST names go through escape_decode and strict UTF-8; UNICODE
    is raw-unicode-escape and BINUNICODE* is UTF-8 with surrogatepass,
    both through the Codecs unit with CPython's UnicodeDecodeError
    messages; counted readers accept counts beyond the data; int()
    errors truncate the repr to 200 characters.
  - optimize raises 'pickle protocol must be <= 5', emits gNone for a
    protocol-0 GET of a never-stored key and raises the TypeError the
    binary pickler raises for it.
  - Reprs follow CPython: bytes choose their quote, bytearray8 args are
    bytearray(b'...'), lone surrogates are \udXXX, uint8 is unsigned,
    and annotation columns count code points.

  Adaptations:
  - Arguments are TJsonValue: ints beyond Int64 are decimal strings
    (rendered unquoted); bytes-family arguments are byte strings with
    ArgIsBytes set; str arguments are UTF-8 with lone surrogates kept
    as their 3-byte encoding.
  - Exceptions: ValueError is EPickleToolsError, IndexError
    EPickleToolsIndexError and TypeError EPickleToolsTypeError;
    decoding errors are the Codecs unit's ECodecsUnicodeDecodeError.
  - Pickles are byte arrays (no file objects); dis writes to a TStream
    (DisToStream) or returns a string (Disassemble). }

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

  { genops() as a lazy iterator: Next returns False once STOP has been
    delivered; a malformed pickle raises from the Next call that reaches
    it, after the earlier items were delivered, as CPython's generator
    does. }
  TGenOpsIterator = class
  private
    FCursor: TObject;
    FDone: Boolean;
  public
    constructor Create(const Data: TByteArray);
    destructor Destroy; override;
    function Next(out Item: TOpItem): Boolean;
  end;

  { dis()'s memo argument: survives across Dis calls so that pickles
    written by one pickler with one memo disassemble in sequence.
    Values are the names of the emulated stack objects. }
  TDisMemo = class
  public
    Keys: array of Int64;
    Values: TStringArray;
    function Find(K: Int64; out V: string): Boolean;
    procedure Put(K: Int64; const V: string);
    function Count: Integer;
  end;

  { IndexError raised where CPython's dis indexes an empty stack }
  EPickleToolsIndexError = class(EPickleToolsError);
  { TypeError (optimize() asking the pickler for memo index None) }
  EPickleToolsTypeError = class(EPickleToolsError);

function GenOps(const Data: TByteArray): TOpItemArray;
function OpcodeNameOf(const Item: TOpItem): string;
{ repr(arg) of a genops item ('None' when the opcode has no argument) }
function ArgRepr(const Item: TOpItem): string;
function Disassemble(const Data: TByteArray;
  Annotate: Integer = 0; IndentLevel: Integer = 4;
  Memo: TDisMemo = nil): string;
procedure DisToStream(const Data: TByteArray;
  OutStream: TStream; Annotate: Integer = 0; IndentLevel: Integer = 4;
  Memo: TDisMemo = nil);
function Optimize(const Data: TByteArray): TByteArray;
function BytesReprOf(const Data: TByteArray): string;

implementation

uses
  StrUtils, StringX, BigNum, Codecs;

{$I opcodes.inc}
{$I stacknames.inc}

function LowerHex2(V: Integer): string; forward;
function IsHexDigit(C: Char): Boolean; forward;
function HexVal(C: Char): Integer; forward;
function ByteArrayOf(B: Byte): TByteArray; forward;

function BytesReprOf(const Data: TByteArray): string;
var
  I: Integer;
  B: Byte;
  Quote: Char;
  HasSingle, HasDouble: Boolean;
begin
  { bytes.__repr__: single quotes unless the data has ' and no " }
  HasSingle := False;
  HasDouble := False;
  for I := 0 to High(Data) do
    if Data[I] = 39 then
      HasSingle := True
    else if Data[I] = 34 then
      HasDouble := True;
  if HasSingle and not HasDouble then
    Quote := '"'
  else
    Quote := Chr(39);
  Result := 'b' + Quote;
  for I := 0 to High(Data) do
  begin
    B := Data[I];
    { the quote itself and the backslash }
    if (B = Ord(Quote)) or (B = 92) then
      Result := Result + '\' + Chr(B)
    else if B = 9 then
      Result := Result + '\t'
    else if B = 10 then
      Result := Result + '\n'
    else if B = 13 then
      Result := Result + '\r'
    else if (B >= 32) and (B < 127) then
      Result := Result + Chr(B)
    { all others as a number }
    else
      Result := Result + '\x' + LowerHex2(B);
  end;
  Result := Result + Quote;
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
    { -1 means the end of the data }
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
  { give what is there, the caller looks at the length }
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
    { the line end belongs to the line }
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
    { also when the data ended without a line end }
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
  { the low byte comes first }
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
  { first signed with 32 bits, then larger }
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
  { from the highest byte down }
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
    { a normal character }
    if B <> 92 then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Byte(B);
      Inc(I);
      Continue;
    end;
    Inc(I);
    { nothing after the backslash }
    if I > High(Data) then
      PTError('Trailing \ in string');
    B := Data[I];
    { the letters a, b, f, n, r, t, v and the characters \, ' and " }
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
      { a line end is left out }
      10: V := -1;
    else
      { looked at below }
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
      { up to three octal digits }
      while (I <= High(Data)) and (Digits < 3) and
        (Data[I] >= 48) and (Data[I] <= 55) do
      begin
        V := V * 8 + (Data[I] - 48);
        Inc(I);
        Inc(Digits);
      end;
      SetLength(Result, Length(Result) + 1);
      { above 255 only the low byte stays }
      Result[High(Result)] := Byte(V and $FF);
    end
    else if B = Ord('x') then
    begin
      Inc(I);
      { bytesobject.c _PyBytes_DecodeEscape: two hex digits or
        'invalid \x escape at position <backslash index>' }
      if (I + 1 > High(Data)) or
        (not IsHexDigit(Chr(Data[I]))) or
        (not IsHexDigit(Chr(Data[I + 1]))) then
        PTError(Format('invalid \x escape at position %d', [I - 2]));
      V := HexVal(Chr(Data[I])) * 16 + HexVal(Chr(Data[I + 1]));
      Inc(I, 2);
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Byte(V);
    end
    else
    begin
      SetLength(Result, Length(Result) + 1);
      { not known, so the backslash stays }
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
  { without the line end }
  SetLength(Data, Length(Data) - 1);
  if StripQuotes then
  begin
    Q := nil;
    { first try ", then ' }
    for I := 0 to 1 do
    begin
      if I = 0 then
        Q := ByteArrayOf(34)
      else
        Q := ByteArrayOf(39);
      if (Length(Data) > 0) and (Data[0] = Q[0]) then
      begin
        if Data[High(Data)] <> Q[0] then
          { the word strinq is written like this in Python }
          PTError(Format(
            'strinq quote %s not found at both ends of %s',
            [BytesReprOf(Q), BytesReprOf(Data)]));
        if Length(Data) <= 2 then
          Data := nil
        else
          Data := System.Copy(Data, 1, Length(Data) - 2);
        { nil says that quotes were found }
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
  { f.read(n) returns what remains when n is larger }
  { ask for no more than there is }
  if N > C.Remaining then
    Result := C.ReadBytes(C.Remaining)
  else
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
  { blanks at both ends are fine }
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
  { True at the start, so a line in front is an error }
  PrevUnderscore := True;
  while I <= Stop do
  begin
    if (S[I] >= 48) and (S[I] <= 57) then
    begin
      Digits := Digits + Chr(S[I]);
      PrevUnderscore := False;
    end
    { one line between two digits is fine }
    else if (S[I] = 95) and (not PrevUnderscore) then
      PrevUnderscore := True
    else
      PTError(Format(
        'invalid literal for int() with base 10: %s',
        [Copy(BytesReprOf(S), 1, 200)]));  { %.200R }
    Inc(I);
  end;
  { no digit, or a line at the end }
  if (Digits = '') or PrevUnderscore then
    PTError(Format(
      'invalid literal for int() with base 10: %s',
      [Copy(BytesReprOf(S), 1, 200)]));  { %.200R }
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
  { too large for Int64, so keep it as text }
  else
    Result := JsonString(BigToString(B));
end;

function DecodeLongBytes(const Data: TByteArray): TBigNum;
var
  I: Integer;
  Acc: TBigNum;
begin
  Acc := BigZero;
  { from the highest byte down }
  for I := High(Data) downto 0 do
  begin
    Acc := BigShl(Acc, 8);
    Acc := BigAdd(Acc, BigFromInt64(Data[I]));
  end;
  { the highest bit is the sign, so take 2 to the power of all bits away }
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

function ParseFloatText(const S: TByteArray): Double;
var
  T, LC: string;
  FS: TFormatSettings;
  Bits: UInt64;
begin
  T := BytesToByteString(S);
  LC := LowerCase(Trim(T));
  { the words are made by hand, as FPC knows them only in part }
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
  { with a point on all systems }
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  FS.ThousandSeparator := #0;
  if not TryStrToFloat(T, Result, FS) then
    PTError(Format('could not convert string to float: %s',
      [BytesReprOf(S)]));
end;

function Latin1ToUtf8(const Data: TByteArray): string;
var
  Q: Integer;
begin
  Result := '';
  for Q := 0 to High(Data) do
    if Data[Q] < $80 then
      Result := Result + Chr(Data[Q])
    else
      Result := Result + Chr($C0 or (Data[Q] shr 6)) +
        Chr($80 or (Data[Q] and $3F));
end;

procedure ReadArgInto(C: TCursor; Kind: TPTArgKind;
  var Item: TOpItem);
var
  Data: TByteArray;
  N: Int64;
  U8: UInt64;
  Pair1: string;
  I: Integer;
  D: Double;
  Bits: UInt64;
begin
  { whether there is one, then what it is }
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
        { too large for Int64, so keep it as text }
        else
          Item.Arg := JsonString(IntToStr(U8));
      end;
    akFloat8:
      begin
        Data := C.ReadBytes(8);
        if Length(Data) <> 8 then
          PTError('not enough data in stream to read float8');
        Bits := 0;
        { the high byte comes first here }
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
        { 00 and 01 stand for False and True }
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
        { the L at the end is not a part of the number }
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
        { escape_decode, then .decode('latin-1') }
        Data := ReadLineStringNL(C, True, True);
        Item.Arg := JsonString(Latin1ToUtf8(Data));
      end;
    akStringNLNoEscape:
      begin
        { read_stringnl(f, stripquotes=False, encoding='utf-8') }
        Data := ReadLineStringNL(C, True, False);
        Item.Arg := JsonString(CodecDecodeBytes(Data, 'utf-8', 'strict'));
      end;
    akStringNLPair:
      begin
        Data := ReadLineStringNL(C, True, False);
        { the module, then the name }
        Pair1 := CodecDecodeBytes(Data, 'utf-8', 'strict');
        Data := ReadLineStringNL(C, True, False);
        Item.Arg := JsonString(Pair1 + ' ' +
          CodecDecodeBytes(Data, 'utf-8', 'strict'));
      end;
    akString1:
      begin
        N := ReadUint1(C);
        Data := ReadCounted(C, 'string1', N, 'string1');
        Item.Arg := JsonString(Latin1ToUtf8(Data));
      end;
    akString4:
      begin
        N := ReadInt4(C);
        Data := ReadCounted(C, 'string4', N, 'string4');
        Item.Arg := JsonString(Latin1ToUtf8(Data));
      end;
    akBytes1:
      begin
        N := ReadUint1(C);
        Data := ReadCounted(C, 'bytes1', N, 'bytes1');
        { kept as raw bytes, and marked as such }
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
        Item.Arg := JsonString(CodecDecodeBytes(Data,
          'raw-unicode-escape'));
      end;
    akUnicode1:
      begin
        N := ReadUint1(C);
        Data := ReadCounted(C, 'unicodestring1', N,
          'unicodestring1');
        Item.Arg := JsonString(CodecDecodeBytes(Data, 'utf-8',
          'surrogatepass'));
      end;
    akUnicode4:
      begin
        N := ReadUint4(C);
        Data := ReadCounted(C, 'unicodestring4', N,
          'unicodestring4');
        Item.Arg := JsonString(CodecDecodeBytes(Data, 'utf-8',
          'surrogatepass'));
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
        Item.Arg := JsonString(CodecDecodeBytes(Data, 'utf-8',
          'surrogatepass'));
      end;
  end;
end;

function FindOpcodeIdx(Code: Byte): Integer;
var
  I: Integer;
begin
  for I := 0 to High(PT_OPCODES) do
    if PT_OPCODES[I].Code = Code then
      { -1 means that it is not known }
      Exit(I);
  Result := -1;
end;

constructor TGenOpsIterator.Create(const Data: TByteArray);
begin
  inherited Create;
  FCursor := TCursor.Create(Data);
  FDone := False;
end;

destructor TGenOpsIterator.Destroy;
begin
  FCursor.Free;
  inherited Destroy;
end;

function TGenOpsIterator.Next(out Item: TOpItem): Boolean;
var
  C: TCursor;
  B, Idx, P: Integer;
begin
  Item := Default(TOpItem);
  { after the end, or after an error }
  if FDone then
    Exit(False);
  C := TCursor(FCursor);
  P := C.Pos;
  B := C.ReadByte;
  { the data ended too early }
  if B < 0 then
  begin
    FDone := True;
    PTError('pickle exhausted before seeing STOP');
  end;
  Idx := FindOpcodeIdx(Byte(B));
  if Idx < 0 then
  begin
    FDone := True;
    PTError(Format('at position %d, opcode %s unknown',
      [P, BytesReprOf(ByteArrayOf(Byte(B)))]));
  end;
  Item.InfoIndex := Idx;
  Item.Pos := P;
  try
    ReadArgInto(C, PT_OPCODES[Idx].ArgKind, Item);
  except
    { the place in the data is not known any more }
    FDone := True;
    raise;
  end;
  Item.EndPos := C.Pos;
  { STOP is the last one }
  if B = Ord('.') then
    FDone := True;
  Result := True;
end;

function GenOps(const Data: TByteArray): TOpItemArray;
var
  It: TGenOpsIterator;
  Item: TOpItem;
begin
  Result := nil;
  It := TGenOpsIterator.Create(Data);
  try
    while It.Next(Item) do
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Item;
    end;
  finally
    It.Free;
  end;
end;

function TDisMemo.Find(K: Int64; out V: string): Boolean;
var
  Q: Integer;
begin
  V := '';
  { the first entry with this number counts }
  for Q := 0 to High(Keys) do
    if Keys[Q] = K then
    begin
      V := Values[Q];
      Exit(True);
    end;
  Result := False;
end;

procedure TDisMemo.Put(K: Int64; const V: string);
begin
  SetLength(Keys, Length(Keys) + 1);
  SetLength(Values, Length(Values) + 1);
  Keys[High(Keys)] := K;
  Values[High(Values)] := V;
end;

function TDisMemo.Count: Integer;
begin
  Result := Length(Keys);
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
    { the backslash and the quote are shown as numbers }
    (Code <> 39) then
    Result := Chr(Code)
  else
    Result := '\x' + LowerHex2(Code);
end;

function ArgReprOf(const Item: TOpItem): string; forward;

function ArgRepr(const Item: TOpItem): string;
begin
  if not Item.HasArg then
    Exit('None');
  Result := ArgReprOf(Item);
end;

function ArgReprOf(const Item: TOpItem): string;
begin
  if Item.ArgIsBytes then
  begin
    Result := BytesReprOf(ByteStringToBytes(Item.Arg.StringValue));
    if PT_OPCODES[Item.InfoIndex].ArgKind = akByteArray8 then
      { the only one that is shown with its type }
      Result := 'bytearray(' + Result + ')';
    Exit;
  end;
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

function CpLength(const S: string): Integer;
var
  Q: Integer;
begin
  Result := 0;
  for Q := 1 to Length(S) do
    { not the bytes: following bytes do not count }
    if (Ord(S[Q]) and $C0) <> $80 then
      Inc(Result);
end;

procedure DisToStream(const Data: TByteArray;
  OutStream: TStream; Annotate: Integer; IndentLevel: Integer;
  Memo: TDisMemo);
const
  MarkObj = 'mark';  { markobject; no other StackObject has this name }
var
  It: TGenOpsIterator;
  Item: TOpItem;
  Stack: TStringArray;         { names of the emulated StackObjects }
  MarkStack: array of Int64;
  After: TStringArray;
  OwnMemo: Boolean;
  MaxProto, AnnoCol, J, NumToPop: Integer;
  MemoIdx: Int64;
  Info: TOpcodeInfo;
  Line, MarkMsg, ErrMsg, AName, IndentChunk, MemoVal: string;

  function Top: string;
  begin
    { stack[-1]; IndexError on an empty list, as in CPython }
    if Length(Stack) = 0 then
      raise EPickleToolsIndexError.Create('list index out of range');
    Result := Stack[High(Stack)];
  end;

  procedure SplitAfter(const S: string);
  var
    P, Q: Integer;
  begin
    After := nil;
    { leaves nothing on the stack }
    if S = '' then
      Exit;
    P := 1;
    while True do
    begin
      Q := PosEx(',', S, P);
      SetLength(After, Length(After) + 1);
      if Q = 0 then
      { the last one }
      begin
        After[High(After)] := Copy(S, P, MaxInt);
        Break;
      end;
      After[High(After)] := Copy(S, P, Q - P);
      P := Q + 1;
    end;
  end;

  function StackRepr: string;
  var
    Q: Integer;
  begin
    Result := '[';
    for Q := 0 to High(Stack) do
    begin
      if Q > 0 then
        Result := Result + ', ';
      Result := Result + Stack[Q];
    end;
    Result := Result + ']';
  end;

begin
  Stack := nil;
  MarkStack := nil;
  OwnMemo := Memo = nil;
  { one of its own, if the caller gave none }
  if OwnMemo then
    Memo := TDisMemo.Create;
  MaxProto := -1;
  IndentChunk := StringOfChar(' ', IndentLevel);
  AnnoCol := Annotate;
  It := TGenOpsIterator.Create(Data);
  try
    while It.Next(Item) do
    begin
      Info := PT_OPCODES[Item.InfoIndex];
      AName := Info.Name;
      { the place in the data }
      WriteStr(OutStream, Format('%5d: ', [Item.Pos]));
      { "%-4s %s%s" % (repr(code)[1:-1], indentchunk*len(markstack), name) }
      Line := CodeStrOf(Info.Code);
      while Length(Line) < 4 do
        Line := Line + ' ';
      Line := Line + ' ';
      { one step in for each open mark }
      for J := 1 to Length(MarkStack) do
        Line := Line + IndentChunk;
      Line := Line + AName;
      if Info.Proto > MaxProto then
        MaxProto := Info.Proto;
      { what the opcode leaves on the stack }
      SplitAfter(PT_STACK_AFTER[Item.InfoIndex]);
      NumToPop := Info.BeforeLen;
      MarkMsg := '';
      ErrMsg := '';
      { See whether a MARK should be popped. }
      if (Info.BeforeMarkIndex >= 0) or
        ((AName = 'POP') and (Length(Stack) > 0) and
         (Stack[High(Stack)] = MarkObj)) then
      begin
        if Length(MarkStack) > 0 then
        begin
          MarkMsg := Format('(MARK at %d)', [MarkStack[High(MarkStack)]]);
          { this mark is closed now }
          SetLength(MarkStack, Length(MarkStack) - 1);
          { Pop everything at and after the topmost markobject. }
          while Top <> MarkObj do
            SetLength(Stack, Length(Stack) - 1);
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
      { Check for correct memo usage. }
      if (AName = 'PUT') or (AName = 'BINPUT') or
        (AName = 'LONG_BINPUT') or (AName = 'MEMOIZE') then
      begin
        if AName = 'MEMOIZE' then
        { it counts by itself }
        begin
          MemoIdx := Memo.Count;
          MarkMsg := Format('(as %d)', [MemoIdx]);
        end
        else
          MemoIdx := Item.Arg.IntValue;
        if Memo.Find(MemoIdx, MemoVal) then
          ErrMsg := Format('memo key %s already defined', [ArgRepr(Item)])
        else if Length(Stack) = 0 then
          ErrMsg := 'stack is empty -- can''t store into memo'
        else if Stack[High(Stack)] = MarkObj then
          ErrMsg := 'can''t store markobject in the memo'
        else
          Memo.Put(MemoIdx, Stack[High(Stack)]);
      end
      else if (AName = 'GET') or (AName = 'BINGET') or
        (AName = 'LONG_BINGET') then
      begin
        if Memo.Find(Item.Arg.IntValue, MemoVal) then
        begin
          SetLength(After, 1);  { for better stack emulation }
          After[0] := MemoVal;
        end
        else
          ErrMsg := Format('memo key %s has never been stored into',
            [ArgRepr(Item)]);
      end;
      if Item.HasArg or (MarkMsg <> '') then
      begin
        { make a mild effort to align arguments }
        for J := 1 to 10 - Length(AName) do
          Line := Line + ' ';
        if Item.HasArg then
        begin
          if (AName = 'STRING') or (AName = 'BINSTRING') or
            (AName = 'SHORT_BINSTRING') then
            Line := Line + ' ' + PythonAsciiStr(Item.Arg.StringValue)
          else
            Line := Line + ' ' + ArgReprOf(Item);
        end;
        if MarkMsg <> '' then
          Line := Line + ' ' + MarkMsg;
      end;
      if Annotate <> 0 then
      begin
        { len(line) counts code points }
        for J := 1 to AnnoCol - CpLength(Line) do
          Line := Line + ' ';
        { make a mild effort to align annotations }
        { later lines keep to this column, if it is not too far right }
        AnnoCol := CpLength(Line);
        if AnnoCol > 50 then
          AnnoCol := Annotate;
        Line := Line + ' ' + Info.Doc;
      end;
      WriteStr(OutStream, Line + #10);
      { we delayed complaining until the offending opcode was printed }
      if ErrMsg <> '' then
        PTError(ErrMsg);
      { Emulate the stack effects. }
      { an opcode needs more than there is }
      if Length(Stack) < NumToPop then
        PTError(Format(
          'tries to pop %d items from stack with only %d items',
          [NumToPop, Length(Stack)]));
      if NumToPop > 0 then
        SetLength(Stack, Length(Stack) - NumToPop);
      { remember where the mark was }
      for J := 0 to High(After) do
        if After[J] = MarkObj then
        begin
          SetLength(MarkStack, Length(MarkStack) + 1);
          MarkStack[High(MarkStack)] := Item.Pos;
          Break;
        end;
      for J := 0 to High(After) do
      begin
        SetLength(Stack, Length(Stack) + 1);
        Stack[High(Stack)] := After[J];
      end;
    end;
    WriteStr(OutStream, Format(
      'highest protocol among opcodes = %d' + #10, [MaxProto]));
    if Length(Stack) > 0 then
      PTError('stack not empty after STOP: ' + StackRepr);
  finally
    { also after an error }
    It.Free;
    if OwnMemo then
      Memo.Free;
  end;
end;

function Disassemble(const Data: TByteArray;
  Annotate: Integer; IndentLevel: Integer; Memo: TDisMemo): string;
var
  MS: TStringStream;
begin
  MS := TStringStream.Create('');
  try
    { the text up to an error is lost, as the error goes on }
    DisToStream(Data, MS, Annotate, IndentLevel, Memo);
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
    { MEMOIZE has no number }
    Result[0] := $94;
  end
  else if Bin then
  begin
    { BINPUT, one byte }
    if Idx < 256 then
    begin
      SetLength(Result, 2);
      Result[0] := Ord('q');
      Result[1] := Byte(Idx);
    end
    else
    begin
      { LONG_BINPUT, four bytes }
      SetLength(Result, 5);
      Result[0] := Ord('r');
      for I := 0 to 3 do
        Result[1 + I] := Byte((UInt64(Idx) shr (8 * I)) and $FF);
    end;
  end
  else
  begin
    { PUT, as text }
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
    { BINGET, one byte }
    if Idx < 256 then
    begin
      SetLength(Result, 2);
      Result[0] := Ord('h');
      Result[1] := Byte(Idx);
    end
    else
    begin
      { LONG_BINGET, four bytes }
      SetLength(Result, 5);
      Result[0] := Ord('j');
      for I := 0 to 3 do
        Result[1 + I] := Byte((UInt64(Idx) shr (8 * I)) and $FF);
    end;
  end
  else
    { GET, as text }
    Result := ByteStringToBytes('g' + IntToStr(Idx) + #10);
end;

type
  { store, fetch, or copy as it is }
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
    { about 64 KB for one frame }
    if (Length(FrameBuf) >= 65536) or Force then
    begin
      { a very short frame would not pay for its head }
      if Length(FrameBuf) >= 4 then
      begin
        SetLength(Hdr, 9);
        Hdr[0] := $95;
        { the low byte of the length comes first }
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
    { collect it, as the length must be written first }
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
  { first pass: find out which values are fetched at all }
  for I := 0 to High(Items) do
  begin
    { PUT, BINPUT and LONG_BINPUT }
    if Pos('PUT', PT_OPCODES[Items[I].InfoIndex].Name) > 0 then
    begin
      { each number only once, as MEMOIZE counts them }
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
      { new frames are made later }
      begin
      end
    else if Pos('GET',
      PT_OPCODES[Items[I].InfoIndex].Name) > 0 then
    begin
      { the protocol of the result must know this opcode }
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
        { it gets its new number later }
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
      { the head of the data, which stays as it is }
      if Items[I].Pos = 0 then
        ProtoHeader := System.Copy(Data, 0,
          Integer(Items[I].EndPos))
      else
      begin
        { a second one is copied like all others }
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
  { pickle._Pickler(out, proto) }
  { second pass: write it, with new and smaller numbers }
  if Proto > 5 then
    PTError('pickle protocol must be <= 5');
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
        { is it ever fetched }
        Found := False;
        for J := 0 to High(NewKeys) do
          if NewKeys[J] = E.Arg then
            Found := True;
        { never fetched, so leave it out }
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
          begin
            { it was stored before }
            if NewVals[J] >= 0 then
              Chunk := PackGetIdx(NewVals[J], Bin)
            else if Bin then
              { pickler.get(None): None < 256 }
              raise EPickleToolsTypeError.Create(
                '''<'' not supported between instances of ''NoneType'' and ''int''')
            else
              Chunk := ByteStringToBytes('gNone' + #10);
          end;
      end
      else
      begin
        { straight from the old data }
        Chunk := System.Copy(Data, Integer(E.Pos),
          Integer(E.EndPos - E.Pos));
        { so large that it stands outside of the frame }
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
      { what is left goes into the last frame }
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
