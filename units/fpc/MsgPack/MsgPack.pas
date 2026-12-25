unit MsgPack;

{ MsgPack - the binary form of JSON of the Python package msgpack. The same
  values take less room, and are read faster.

    Data := MsgPack.PackB(Json.JsonParse(Text));
    Value := MsgPack.UnpackB(Data);

  PackB and UnpackB work on the values of the unit Json. TMsgWriter and
  TMsgReader go through the data one item at a time; they also know bytes,
  extension types and points in time, which JSON does not have.

    Reader := MsgPack.TMsgReader.Create(Data);
    while Reader.Next do
      case Reader.Kind of
        mkInt: Sum := Sum + Reader.Int;
        mkArray: Reader.Count values follow
        mkMap: Reader.Count pairs of a key and a value follow

  Own code after the specification at msgpack.org; the bytes and the error
  messages are those of msgpack 1.2.

  Goldens: src/msgpack_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Json;

type
  EMsgPackError = class(Exception);

  { mkUInt: a whole number that does not fit into an Int64 }
  TMsgKind = (mkNil, mkBool, mkInt, mkUInt, mkFloat, mkText, mkBytes,
    mkArray, mkMap, mkExt);

  TMsgWriter = class
  private
    FData: TByteArray;
    FSize: Integer;
    procedure Reserve(Count: Integer);
    procedure PutByte(B: Byte);
    { the lowest bytes of V, the highest one first }
    procedure PutNumber(V: QWord; Size: Integer);
    procedure PutRaw(const Bytes: TByteArray);
  public
    procedure WriteNil;
    procedure WriteBool(Value: Boolean);
    procedure WriteInt(Value: Int64);
    procedure WriteUInt(Value: QWord);
    procedure WriteFloat(Value: Double);
    { four bytes instead of eight }
    procedure WriteSingle(Value: Single);
    procedure WriteText(const Value: string);
    procedure WriteBytes(const Value: TByteArray);
    { Count values are written next }
    procedure WriteArray(Count: Integer);
    { Count times a key and a value are written next }
    procedure WriteMap(Count: Integer);
    procedure WriteExt(Code: ShortInt; const Value: TByteArray);
    { seconds since 1970 }
    procedure WriteTime(Seconds: Int64; Nanoseconds: LongWord = 0);
    procedure WriteJson(const Value: TJsonValue);
    { all of it so far }
    function Bytes: TByteArray;
  end;

  TMsgReader = class
  private
    FData: TByteArray;
    FPos: Integer;
    FKind: TMsgKind;
    FInt: Int64;
    FUInt: QWord;
    FFloat: Double;
    FText: string;
    FBytes: TByteArray;
    FCount: Integer;
    FExtCode: ShortInt;
    function TakeNumber(Size: Integer): QWord;
    { the length of the text or bytes that follow }
    procedure TakeLength(Size: Integer);
    { the number of values that follow in an array or a map }
    procedure TakeCount(Size: Integer; const Name: string);
    function TakeBytes: TByteArray;
  public
    constructor Create(const Data: TByteArray);
    { False at the end of the data }
    function Next: Boolean;
    property Kind: TMsgKind read FKind;
    { mkBool: 0 or 1 }
    property Int: Int64 read FInt;
    property UInt: QWord read FUInt;
    property Float: Double read FFloat;
    property Text: string read FText;
    { mkBytes, mkExt }
    property Bytes: TByteArray read FBytes;
    { mkArray, mkMap }
    property Count: Integer read FCount;
    { mkExt }
    property ExtCode: ShortInt read FExtCode;
    { mkExt: whether it is a point in time, and which }
    function IsTime(out Seconds: Int64; out Nanoseconds: LongWord): Boolean;
    { the item that Next has read, with all that is in it }
    function ReadJson: TJsonValue;
    property Position: Integer read FPos;
  end;

function PackB(const Value: TJsonValue): TByteArray;
{ EMsgPackError for bytes, extension types, keys that are not texts, and
  anything after the value }
function UnpackB(const Data: TByteArray): TJsonValue;

implementation

procedure Error(const Message: string);
begin
  raise EMsgPackError.Create(Message);
end;

{ ---- TMsgWriter }

{ room for Count more bytes; it grows by doubling }
procedure TMsgWriter.Reserve(Count: Integer);
begin
  if Count > Length(FData) - FSize then
    SetLength(FData, 2 * Length(FData) + Count + 64);
end;

procedure TMsgWriter.PutByte(B: Byte);
begin
  Reserve(1);
  FData[FSize] := B;
  Inc(FSize);
end;

{ a number with the high byte first, as the format wants it }
procedure TMsgWriter.PutNumber(V: QWord; Size: Integer);
var
  I: Integer;
begin
  Reserve(Size);
  for I := Size - 1 downto 0 do
  begin
    FData[FSize + I] := V and $FF;
    V := V shr 8;
  end;
  Inc(FSize, Size);
end;

procedure TMsgWriter.PutRaw(const Bytes: TByteArray);
begin
  Reserve(Length(Bytes));
  if Bytes <> nil then
    Move(Bytes[0], FData[FSize], Length(Bytes));
  Inc(FSize, Length(Bytes));
end;

procedure TMsgWriter.WriteNil;
begin
  PutByte($C0);
end;

procedure TMsgWriter.WriteBool(Value: Boolean);
{ $C2 is false, $C3 true }
begin
  PutByte($C2 + Ord(Value));
end;

{ each number is written in the shortest form that holds it }
procedure TMsgWriter.WriteInt(Value: Int64);
begin
  if Value >= 0 then
    WriteUInt(QWord(Value))
  { -32 to -1 are a single byte, $E0 to $FF }
  else if Value >= -32 then
    PutByte(Byte(Value and $FF))
  else if Value >= Low(ShortInt) then
  begin
    PutByte($D0);
    PutNumber(QWord(Value), 1);
  end
  else if Value >= Low(SmallInt) then
  begin
    PutByte($D1);
    PutNumber(QWord(Value), 2);
  end
  else if Value >= Low(LongInt) then
  begin
    PutByte($D2);
    PutNumber(QWord(Value), 4);
  end
  else
  begin
    PutByte($D3);
    PutNumber(QWord(Value), 8);
  end;
end;

procedure TMsgWriter.WriteUInt(Value: QWord);
begin
  { 0 to 127 stand for themselves }
  if Value < 128 then
    PutByte(Value)
  else if Value <= $FF then
  begin
    PutByte($CC);
    PutNumber(Value, 1);
  end
  else if Value <= $FFFF then
  begin
    PutByte($CD);
    PutNumber(Value, 2);
  end
  else if Value <= $FFFFFFFF then
  begin
    PutByte($CE);
    PutNumber(Value, 4);
  end
  else
  begin
    PutByte($CF);
    PutNumber(Value, 8);
  end;
end;

{ always 8 bytes, as Python has only Double }
procedure TMsgWriter.WriteFloat(Value: Double);
var
  Bits: QWord;
begin
  Bits := 0;
  Move(Value, Bits, 8);
  { the bits go out as a whole number, which puts the high byte first }
  PutByte($CB);
  PutNumber(Bits, 8);
end;

procedure TMsgWriter.WriteSingle(Value: Single);
var
  Bits: LongWord;
begin
  Bits := 0;
  Move(Value, Bits, 4);
  PutByte($CA);
  PutNumber(Bits, 4);
end;

{ the length counts bytes, not letters }
procedure TMsgWriter.WriteText(const Value: string);
var
  N: Integer;
begin
  N := Length(Value);
  { up to 31 bytes the length is in the first byte }
  if N < 32 then
    PutByte($A0 or N)
  else if N <= $FF then
  begin
    PutByte($D9);
    PutNumber(N, 1);
  end
  else if N <= $FFFF then
  begin
    PutByte($DA);
    PutNumber(N, 2);
  end
  else
  begin
    PutByte($DB);
    PutNumber(N, 4);
  end;
  Reserve(N);
  if N > 0 then
    Move(Value[1], FData[FSize], N);
  Inc(FSize, N);
end;

procedure TMsgWriter.WriteBytes(const Value: TByteArray);
var
  N: Integer;
begin
  N := Length(Value);
  if N <= $FF then
  begin
    PutByte($C4);
    PutNumber(N, 1);
  end
  else if N <= $FFFF then
  begin
    PutByte($C5);
    PutNumber(N, 2);
  end
  else
  begin
    PutByte($C6);
    PutNumber(N, 4);
  end;
  PutRaw(Value);
end;

{ only the head: the caller writes Count values after it }
procedure TMsgWriter.WriteArray(Count: Integer);
begin
  if Count < 16 then
    PutByte($90 or Count)
  else if Count <= $FFFF then
  begin
    PutByte($DC);
    PutNumber(Count, 2);
  end
  else
  begin
    PutByte($DD);
    PutNumber(Count, 4);
  end;
end;

{ only the head: the caller writes Count pairs after it, key first }
procedure TMsgWriter.WriteMap(Count: Integer);
begin
  if Count < 16 then
    PutByte($80 or Count)
  else if Count <= $FFFF then
  begin
    PutByte($DE);
    PutNumber(Count, 2);
  end
  else
  begin
    PutByte($DF);
    PutNumber(Count, 4);
  end;
end;

{ a type of an application: its code and any bytes. Five sizes have a head of
  their own }
procedure TMsgWriter.WriteExt(Code: ShortInt; const Value: TByteArray);
var
  N: Integer;
begin
  N := Length(Value);
  case N of
    1: PutByte($D4);
    2: PutByte($D5);
    4: PutByte($D6);
    8: PutByte($D7);
    16: PutByte($D8);
  else
    if N <= $FF then
    begin
      PutByte($C7);
      PutNumber(N, 1);
    end
    else if N <= $FFFF then
    begin
      PutByte($C8);
      PutNumber(N, 2);
    end
    else
    begin
      PutByte($C9);
      PutNumber(N, 4);
    end;
  end;
  PutByte(Byte(Code));
  PutRaw(Value);
end;

{ the time since 1970 is the only type that the format itself defines, with
  the code -1 }
procedure TMsgWriter.WriteTime(Seconds: Int64; Nanoseconds: LongWord);
var
  Value: TByteArray;
  I, Size: Integer;
  V: QWord;
begin
  if Nanoseconds > 999999999 then
    Error('nanoseconds must be a non-negative integer less than 999999999.');
  Value := nil;
  { in 32 bits, in 30 + 34, or in 32 + 64 }
  V := QWord(Seconds);
  Size := 8;
  { seconds that fit into 32 bits, and no fraction }
  if (V shr 32 = 0) and (Nanoseconds = 0) then
    Size := 4
  else if V shr 34 = 0 then
    { the nanoseconds in the upper 30 bits, the seconds in the lower 34 }
    V := V or (QWord(Nanoseconds) shl 34)
  else
    Size := 12;
  SetLength(Value, Size);
  for I := Size - 1 downto 0 do
    { the last 8 bytes are V; in the longest form 4 bytes of nanoseconds stand
      in front of them }
    if I >= Size - 8 then
    begin
      Value[I] := V and $FF;
      V := V shr 8;
    end
    else
      Value[I] := (Nanoseconds shr (8 * (3 - I))) and $FF;
  WriteExt(-1, Value);
end;

{ a value of JSON with all that is in it }
procedure TMsgWriter.WriteJson(const Value: TJsonValue);
var
  I: Integer;
begin
  case Value.Kind of
    jkNull: WriteNil;
    jkBool: WriteBool(Value.BoolValue);
    jkNumber:
      if Value.IsInt then
        WriteInt(Value.IntValue)
      else
        WriteFloat(Value.NumberValue);
    jkString: WriteText(Value.StringValue);
    jkArray:
    begin
      WriteArray(Length(Value.Items));
      for I := 0 to High(Value.Items) do
        WriteJson(Value.Items[I]);
    end;
    jkObject:
    begin
      WriteMap(Length(Value.Keys));
      for I := 0 to High(Value.Keys) do
      begin
        WriteText(Value.Keys[I]);
        WriteJson(Value.Values[I]);
      end;
    end;
  end;
end;

function TMsgWriter.Bytes: TByteArray;
begin
  Result := Copy(FData, 0, FSize);
end;

{ ---- TMsgReader }

constructor TMsgReader.Create(const Data: TByteArray);
begin
  inherited Create;
  FData := Data;
end;

{ a number with the high byte first }
function TMsgReader.TakeNumber(Size: Integer): QWord;
var
  I: Integer;
begin
  if Size > Length(FData) - FPos then
    Error('Unpack failed: incomplete input');
  Result := 0;
  for I := 0 to Size - 1 do
    Result := (Result shl 8) or FData[FPos + I];
  Inc(FPos, Size);
end;

{ the length of a text or of bytes, which has to be in the data that follow }
procedure TMsgReader.TakeLength(Size: Integer);
var
  N: QWord;
begin
  N := TakeNumber(Size);
  if N > Length(FData) - FPos then
    Error('Unpack failed: incomplete input');
  FCount := N;
end;

procedure TMsgReader.TakeCount(Size: Integer; const Name: string);
var
  N: QWord;
  Limit: Integer;
begin
  N := TakeNumber(Size);
  { every item has at least one byte }
  Limit := Length(FData);
  if Name = 'map' then
    Limit := Limit div 2;
  { the message and the limit are those of msgpack for Python }
  if N > Limit then
    Error(Format('%u exceeds max_%s_len(%d)', [N, Name, Limit]));
  FCount := N;
end;

function TMsgReader.TakeBytes: TByteArray;
begin
  if FCount > Length(FData) - FPos then
    Error('Unpack failed: incomplete input');
  Result := Copy(FData, FPos, FCount);
  Inc(FPos, FCount);
end;

{ reads the head of the next value, and all of it unless it is a list or a
  map; their items come with the next calls. False at the end }
function TMsgReader.Next: Boolean;
var
  Code: Byte;
  Single_: Single;
  Bits: LongWord;

  { the length is in FCount already }
  procedure TakeText;
  begin
    FKind := mkText;
    if FCount > Length(FData) - FPos then
      Error('Unpack failed: incomplete input');
    SetLength(FText, FCount);
    if FCount > 0 then
      Move(FData[FPos], FText[1], FCount);
    Inc(FPos, FCount);
  end;

  procedure TakeExt;
  begin
    FKind := mkExt;
    FExtCode := ShortInt(TakeNumber(1));
    FBytes := TakeBytes;
  end;

begin
  Result := FPos < Length(FData);
  if not Result then
    Exit;
  Code := FData[FPos];
  Inc(FPos);
  FInt := 0;
  FKind := mkInt;
  { the first byte says what follows, and in small values also how much }
  case Code of
    $00..$7F: FInt := Code;
    $80..$8F:
    begin
      FKind := mkMap;
      FCount := Code and 15;
    end;
    $90..$9F:
    begin
      FKind := mkArray;
      FCount := Code and 15;
    end;
    $A0..$BF:
    begin
      FCount := Code and 31;
      TakeText;
    end;
    $C0: FKind := mkNil;
    $C1: Error('Unpack failed: unknown code');
    $C2, $C3:
    begin
      FKind := mkBool;
      FInt := Code - $C2;
    end;
    $C4, $C5, $C6:
    begin
      { 1, 2 or 4 bytes of length, one after the other in the table of codes }
      TakeLength(1 shl (Code - $C4));
      FKind := mkBytes;
      FBytes := TakeBytes;
    end;
    $C7, $C8, $C9:
    begin
      TakeLength(1 shl (Code - $C7));
      TakeExt;
    end;
    $CA:
    begin
      FKind := mkFloat;
      Bits := TakeNumber(4);
      Single_ := 0;
      Move(Bits, Single_, 4);
      FFloat := Single_;
    end;
    $CB:
    begin
      FKind := mkFloat;
      FUInt := TakeNumber(8);
      Move(FUInt, FFloat, 8);
    end;
    $CC..$CF:
    begin
      FUInt := TakeNumber(1 shl (Code - $CC));
      { only numbers beyond Int64 are kept apart }
      if FUInt > QWord(High(Int64)) then
        FKind := mkUInt
      else
        FInt := Int64(FUInt);
    end;
    $D0: FInt := ShortInt(TakeNumber(1));
    $D1: FInt := SmallInt(TakeNumber(2));
    $D2: FInt := LongInt(TakeNumber(4));
    $D3: FInt := Int64(TakeNumber(8));
    $D4..$D8:
    begin
      { the sizes 1, 2, 4, 8 and 16 }
      FCount := 1 shl (Code - $D4);
      TakeExt;
    end;
    $D9, $DA, $DB:
    begin
      TakeLength(1 shl (Code - $D9));
      TakeText;
    end;
    $DC, $DD:
    begin
      { there is no form with one byte here: 2 or 4 }
      TakeCount(2 shl (Code - $DC), 'array');
      FKind := mkArray;
    end;
    $DE, $DF:
    begin
      TakeCount(2 shl (Code - $DE), 'map');
      FKind := mkMap;
    end;
  else
    { $E0 to $FF are -32 to -1 }
    FInt := Integer(Code) - 256;
  end;
end;

{ whether the value just read is a point in time, and which one }
function TMsgReader.IsTime(out Seconds: Int64; out Nanoseconds: LongWord):
  Boolean;
var
  V: QWord;
  I: Integer;
begin
  Seconds := 0;
  Nanoseconds := 0;
  Result := (FKind = mkExt) and (FExtCode = -1) and
    (Length(FBytes) in [4, 8, 12]);
  if not Result then
    Exit;
  V := 0;
  for I := 0 to High(FBytes) do
  begin
    { in the longest form the first four bytes are the nanoseconds }
    if I = Length(FBytes) - 8 then
    begin
      Nanoseconds := V;
      V := 0;
    end;
    V := (V shl 8) or FBytes[I];
  end;
  { in the middle form both share the 8 bytes }
  if Length(FBytes) = 8 then
  begin
    Nanoseconds := V shr 34;
    V := V and ((QWord(1) shl 34) - 1);
  end;
  Seconds := Int64(V);
end;

{ the value just read, and for lists and maps all that belong to it }
function TMsgReader.ReadJson: TJsonValue;
const
  cNames: array[TMsgKind] of string = ('NoneType', 'bool', 'int', 'int',
    'float', 'str', 'bytes', 'list', 'dict', 'ExtType');
var
  I, N: Integer;
  { a map that repeats a key has its last value }
  K, Used: Integer;

  procedure Following;
  begin
    if not Next then
      Error('Unpack failed: incomplete input');
  end;

begin
  case FKind of
    mkNil: Result := Json.JsonNull;
    mkBool: Result := Json.JsonBool(FInt <> 0);
    mkInt: Result := Json.JsonInt(FInt);
    { as a real number, because JSON values have no whole ones beyond Int64 }
    mkUInt: Result := Json.JsonNumber(FUInt);
    mkFloat: Result := Json.JsonNumber(FFloat);
    mkText: Result := Json.JsonString(FText);
    mkArray:
    begin
      { FCount changes while the items are read }
      N := FCount;
      Result := Json.JsonArray([]);
      SetLength(Result.Items, N);
      for I := 0 to N - 1 do
      begin
        Following;
        Result.Items[I] := Self.ReadJson();
      end;
    end;
    mkMap:
    begin
      N := FCount;
      Result := Json.JsonObject(nil, []);
      SetLength(Result.Keys, N);
      SetLength(Result.Values, N);
      Used := 0;
      for I := 1 to N do
      begin
        Following;
        { JSON only knows texts as keys, and Python refuses others in the same
          way }
        if FKind <> mkText then
          Error(cNames[FKind] +
            ' is not allowed for map key when strict_map_key=True');
        { a key that came before keeps its place and gets the new value }
        K := 0;
        while (K < Used) and (Result.Keys[K] <> FText) do
          Inc(K);
        Result.Keys[K] := FText;
        if K = Used then
          Inc(Used);
        Following;
        Result.Values[K] := Self.ReadJson();
      end;
      SetLength(Result.Keys, Used);
      SetLength(Result.Values, Used);
    end;
  { bytes and types of applications }
  else
    Result := Json.JsonNull;
    Error('JSON has no ' + cNames[FKind] + '; use TMsgReader');
  end;
end;

{ ---- the short way }

function PackB(const Value: TJsonValue): TByteArray;
var
  Writer: TMsgWriter;
begin
  Writer := TMsgWriter.Create;
  try
    Writer.WriteJson(Value);
    Result := Writer.Bytes;
  finally
    Writer.Free;
  end;
end;

{ one value, and nothing behind it }
function UnpackB(const Data: TByteArray): TJsonValue;
var
  Reader: TMsgReader;
begin
  Reader := TMsgReader.Create(Data);
  try
    if not Reader.Next then
      Error('Unpack failed: incomplete input');
    Result := Reader.ReadJson;
    if Reader.Position < Length(Data) then
      Error('unpack(b) received extra data.');
  finally
    Reader.Free;
  end;
end;

end.
