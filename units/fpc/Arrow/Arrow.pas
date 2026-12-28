unit Arrow;

{ Arrow - Feather files and other files and streams of Apache Arrow, as in
  the Python package pyarrow (and pandas.read_feather, DataFrame.to_feather).

    T := Arrow.ReadFeather('landtemps.ftr');
    T := Arrow.ReadFeather('landtemps.ftr', ['year', 'avgtemp']);
    Arrow.WriteFeather(T, 'again.ftr');

  What becomes of the types:

    whole numbers                       tckInt
    float, decimal                      tckFloat
    string, binary                      tckString (binary: the bytes)
    bool                                tckBool
    date, timestamp                     tckDate; with a time zone in UTC
    time of day, duration               tckDuration
    dictionary                          tckCategory, its values as text
    struct                              one column for each field, called
                                        outer.inner

  Nanoseconds are cut to microseconds. Lists, maps and unions do not fit into
  a column: a file with them is read only when Columns names others. Not
  supported: files of the first version of Feather, and big-endian files.

  Written are whole numbers with 64 bits, double, string, bool, timestamp[us],
  duration[us] and dictionary, with LZ4 as pyarrow does it, with Zstandard,
  or plain. For apZstd the library libzstd is needed (see the unit
  Zstandard); reading works without it.

  Own code after the public descriptions (the Arrow columnar format,
  Schema.fbs, Message.fbs and File.fbs, and FlatBuffers).

  Goldens: src/arrow_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Tables;

type
  EArrowError = class(Exception);

  TArrowType = (atNull, atInt, atFloat, atBinary, atString, atBool,
    atDecimal, atDate, atTime, atTimestamp, atInterval, atList, atStruct,
    atUnion, atFixedBinary, atFixedList, atMap, atDuration, atRunEnd);
  TArrowUnit = (auSecond, auMilli, auMicro, auNano);

  TArrowField = record
    Name: string;
    Kind: TArrowType;
    Nullable: Boolean;
    { atInt, atFloat, atDecimal, atTime: the size of a value; atDate: 32
      for days and 64 for milliseconds; atBinary, atString, atList: that of
      the offsets, 0 for views }
    Bits: Integer;
    Signed: Boolean;
    TimeUnit: TArrowUnit;
    { atTimestamp; '' without one }
    Zone: string;
    { atDecimal }
    Precision, Scale: Integer;
    { atFixedBinary: bytes; atFixedList: items }
    Width: Integer;
    { a dictionary of values with the type above }
    IsDictionary: Boolean;
    DictionaryId: Int64;
    IndexBits: Integer;
    IndexSigned: Boolean;
    Ordered: Boolean;
    Children: array of TArrowField;
  end;
  TArrowFields = array of TArrowField;

  TArrowPacking = (apNone, apLz4, apZstd);

{ Columns: only these, in this order; [] for all }
function ReadFeather(const FileName: string): TTable; overload;
function ReadFeather(const FileName: string; const Columns: array of string):
  TTable; overload;
{ a Feather or Arrow file, or a stream }
function ReadArrowBytes(const Data: TByteArray;
  const Columns: array of string): TTable;
procedure WriteFeather(const T: TTable; const FileName: string;
  Packing: TArrowPacking = apLz4);
{ AsStream: without the parts that make it a file }
function ArrowBytes(const T: TTable; Packing: TArrowPacking = apLz4;
  AsStream: Boolean = False): TByteArray;

{ the columns of a file, without reading the values }
function ReadArrowSchema(const FileName: string): TArrowFields;
{ as pyarrow writes it, e.g. timestamp[us, tz=UTC] }
function ArrowTypeText(const Field: TArrowField): string;

{ ---- for the unit Parquet ---- }

function ArrowSchemaOf(const Message: TByteArray): TArrowFields;
function ArrowSchemaMessage(const T: TTable): TByteArray;
function ArrowMicros(Value: Int64; TimeUnit: TArrowUnit): Int64;
function ArrowHalf(Bits: Word): Double;
{ Count bytes from Pos, a number in two's complement }
function ArrowDecimal(const Data: TByteArray; Pos, Count, Scale: Integer;
  BigEndian: Boolean): Double;

implementation

uses
  Classes, HashMap, Lz4X, ZstdDecoder, Zstandard;

{ mark, rows in a batch when writing, and the number for version 5 of the
  metadata }
const
  cMagic = 'ARROW1';
  cDamaged = 'This is not an Arrow file, or it is damaged';
  cBatchRows = 65536;
  cVersion5 = 4;

procedure Error(const Message: string);
begin
  raise EArrowError.Create(Message);
end;

function LoadFile(const FileName: string): TByteArray;
var
  Stream: TFileStream;
begin
  Result := nil;
  Stream := TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, Stream.Size);
    if Result <> nil then
      Stream.ReadBuffer(Result[0], Length(Result));
  finally
    Stream.Free;
  end;
end;

{ ---- values }

{ a time in any unit as microseconds }
function ArrowMicros(Value: Int64; TimeUnit: TArrowUnit): Int64;
var
  Factor: Int64;
begin
  Result := Value;
  Factor := 1;
  case TimeUnit of
    auSecond: Factor := 1000000;
    auMilli: Factor := 1000;
    auNano:
    begin
      { rounds down also for negative numbers, as pyarrow does }
      Result := Value div 1000;
      if Value < Result * 1000 then
        Dec(Result);
    end;
  end;
  if Factor > 1 then
  begin
    { seconds reach much further than microseconds }
    if (Value > High(Int64) div Factor) or (Value < Low(Int64) div Factor)
      then
      Error('A point in time does not fit into microseconds');
    Result := Value * Factor;
  end;
end;

{ a real number of 16 bits: sign, 5 bits of exponent, 10 of fraction }
function ArrowHalf(Bits: Word): Double;
var
  Exponent, I: Integer;
  Whole: QWord;
begin
  Exponent := (Bits shr 10) and 31;
  Result := Bits and 1023;
  { the exponent 31 stands for infinity and for "no number"; the bits are set
    by hand, sign included }
  if Exponent = 31 then
  begin
    Whole := $7FF0000000000000;
    if Bits and 1023 <> 0 then
      Whole := $7FF8000000000000;
    Whole := Whole or (QWord(Bits shr 15) shl 63);
    Move(Whole, Result, 8);
    Exit;
  end;
  { a normal number has a 1 in front of its fraction, a tiny one does not }
  if Exponent > 0 then
    Result := Result + 1024
  else
    Exponent := 1;
  { the fraction counts in units of 2 to the power of -10, and the exponent
    has 15 added: together 25 }
  for I := Exponent to 24 do
    Result := Result / 2;
  for I := 26 to Exponent do
    Result := Result * 2;
  if Bits shr 15 <> 0 then
    Result := -Result;
end;

{ a decimal number of up to 256 bits as Double: the whole number divided by 10
  to the power of Scale }
function ArrowDecimal(const Data: TByteArray; Pos, Count, Scale: Integer;
  BigEndian: Boolean): Double;
var
  I: Integer;
  Negative: Boolean;
  B: Byte;
  Carry: Integer;
  Power: Double;
  Low_: QWord;

  { the byte with this weight }
  function At(Index: Integer): Byte;
  begin
    if BigEndian then
      Result := Data[Pos + Count - 1 - Index]
    else
      Result := Data[Pos + Index];
  end;

begin
  Result := 0;
  if Count = 0 then
    Exit;
  { the top bit is the sign }
  Negative := At(Count - 1) >= $80;
  Low_ := 0;
  { the size of a negative number: turn all bits around and add 1, which runs
    through the bytes as Carry }
  Carry := Ord(Negative);
  for I := 0 to Count - 1 do
  begin
    B := At(I);
    if Negative then
    begin
      Inc(Carry, 255 - B);
      B := Carry and $FF;
      Carry := Carry shr 8;
    end;
    Low_ := Low_ or (QWord(B) shl (8 * (I and 7)));
    { eight bytes at a time become one part of the sum, with its weight }
    if (I and 7 = 7) or (I = Count - 1) then
    begin
      if Low_ <> 0 then
      begin
        Power := 1;
        for Carry := 1 to I div 8 do
          Power := Power * 18446744073709551616.0;
        { Carry was only a counter just now. Nothing is lost: a carry would
          have left eight bytes of 0 }
        Carry := 0;
        Result := Result + Power * Low_;
      end;
      Low_ := 0;
    end;
  end;
  { powers of ten up to 22 are exact, so that short numbers come out as
    their digits say }
  while Scale > 0 do
  begin
    Power := 1;
    I := 0;
    while (I < 22) and (I < Scale) do
    begin
      Power := Power * 10;
      Inc(I);
    end;
    Result := Result / Power;
    Dec(Scale, I);
  end;
  { a negative scale means zeros at the end }
  while Scale < 0 do
  begin
    Result := Result * 10;
    Inc(Scale);
  end;
  if Negative then
    Result := -Result;
end;

{ ---- reading a FlatBuffer }

type
  { a view of the bytes of one message }
  TFlat = object
    Data: TByteArray;
    { the first byte and the one after the last }
    Base, Stop: Int64;
    function Get(Pos: Int64; Size: Integer): Int64;
    { where the table begins that an offset at Pos leads to }
    function Follow(Pos: Int64): Int64;
    { the place of a field; 0 when it is not there }
    function Field(Table: Int64; Index: Integer): Int64;
    function Number(Table: Int64; Index, Size: Integer; Default_: Int64):
      Int64;
    { 0 when it is not there }
    function SubTable(Table: Int64; Index: Integer): Int64;
    { the first item; Count 0 when it is not there }
    function Vector(Table: Int64; Index, ItemSize: Integer;
      out Count: Integer): Int64;
    function Text(Table: Int64; Index: Integer): string;
  end;

{ a number low byte first, with its sign; the ends are checked here for all
  reads }
function TFlat.Get(Pos: Int64; Size: Integer): Int64;
var
  I: Integer;
  V: QWord;
begin
  if (Pos < Base) or (Pos + Size > Stop) then
    Error(cDamaged);
  V := 0;
  for I := Size - 1 downto 0 do
    V := (V shl 8) or Data[Pos + I];
  case Size of
    1: Result := ShortInt(V);
    2: Result := SmallInt(V);
    4: Result := LongInt(V);
  else
    Result := Int64(V);
  end;
end;

{ offsets count from the place where they stand, and are without a sign }
function TFlat.Follow(Pos: Int64): Int64;
begin
  Result := Pos + (Get(Pos, 4) and $FFFFFFFF);
end;

{ each table points back to a list with the offsets of its fields; a field
  that is missing has 0 there, or lies behind the end of the list }
function TFlat.Field(Table: Int64; Index: Integer): Int64;
var
  Offsets: Int64;
begin
  Result := 0;
  Offsets := Table - Get(Table, 4);
  { the list begins with its own size and the size of the table }
  if 6 + 2 * Index <= Get(Offsets, 2) and $FFFF then
  begin
    Result := Get(Offsets + 4 + 2 * Index, 2) and $FFFF;
    if Result <> 0 then
      Inc(Result, Table);
  end;
end;

function TFlat.Number(Table: Int64; Index, Size: Integer; Default_: Int64):
  Int64;
var
  Pos: Int64;
begin
  Result := Default_;
  Pos := Field(Table, Index);
  if Pos <> 0 then
    Result := Get(Pos, Size);
end;

function TFlat.SubTable(Table: Int64; Index: Integer): Int64;
begin
  Result := Field(Table, Index);
  if Result <> 0 then
    Result := Follow(Result);
end;

{ a vector has its count in front of the items }
function TFlat.Vector(Table: Int64; Index, ItemSize: Integer;
  out Count: Integer): Int64;
begin
  Count := 0;
  Result := SubTable(Table, Index);
  if Result = 0 then
    Exit;
  Count := Get(Result, 4);
  Inc(Result, 4);
  if (Count < 0) or (Int64(Count) * ItemSize > Stop - Result) then
    Error(cDamaged);
end;

function TFlat.Text(Table: Int64; Index: Integer): string;
var
  Pos: Int64;
  Count: Integer;
begin
  Result := '';
  Pos := Vector(Table, Index, 1, Count);
  SetLength(Result, Count);
  if Count > 0 then
    Move(Data[Pos], Result[1], Count);
end;

{ ---- the schema }

{ seconds, milliseconds, microseconds, nanoseconds }
function UnitOf(Value: Int64): TArrowUnit;
begin
  if (Value < 0) or (Value > 3) then
    Error(cDamaged);
  Result := TArrowUnit(Value);
end;

{ one field of the schema: name, whether values may be missing, type,
  dictionary, and the fields inside }
function ReadField(var Flat: TFlat; At: Int64; Depth: Integer): TArrowField;
var
  Kind, Count, I: Integer;
  T, D, Items: Int64;
begin
  Result := Default(TArrowField);
  if Depth > 60 then
    Error(cDamaged);
  Result.Name := Flat.Text(At, 0);
  Result.Nullable := Flat.Number(At, 1, 1, 0) <> 0;
  Result.DictionaryId := -1;
  { the number of the type, and the table with what else belongs to it }
  Kind := Flat.Number(At, 2, 1, 0) and $FF;
  T := Flat.SubTable(At, 3);
  if (T = 0) or (Kind = 0) then
    Error(cDamaged);
  case Kind of
    1: Result.Kind := atNull;
    2:
    begin
      Result.Kind := atInt;
      Result.Bits := Flat.Number(T, 0, 4, 0);
      Result.Signed := Flat.Number(T, 1, 1, 0) <> 0;
    end;
    3:
    begin
      Result.Kind := atFloat;
      { half, single, double }
      I := Flat.Number(T, 0, 2, 0);
      if (I < 0) or (I > 2) then
        Error(cDamaged);
      Result.Bits := 16 shl I;
    end;
    { Bits tells the forms of the same kind apart: 32 or 64 for the size of
      the offsets, 0 for a view }
    4, 19, 23: Result.Kind := atBinary;
    5, 20, 24: Result.Kind := atString;
    6:
    begin
      Result.Kind := atBool;
      Result.Bits := 1;
    end;
    7:
    begin
      Result.Kind := atDecimal;
      Result.Precision := Flat.Number(T, 0, 4, 0);
      Result.Scale := Flat.Number(T, 1, 4, 0);
      { files from before the smaller ones have no entry here }
      Result.Bits := Flat.Number(T, 2, 4, 128);
      if Abs(Result.Scale) > 1000 then
        Error(cDamaged);
    end;
    8:
    begin
      Result.Kind := atDate;
      Result.Bits := 32;
      { 0 for days, 1 for milliseconds; missing means 1 }
      if Flat.Number(T, 0, 2, 1) <> 0 then
        Result.Bits := 64;
    end;
    9:
    begin
      Result.Kind := atTime;
      Result.TimeUnit := UnitOf(Flat.Number(T, 0, 2, 1));
      Result.Bits := Flat.Number(T, 1, 4, 32);
    end;
    10:
    begin
      Result.Kind := atTimestamp;
      Result.TimeUnit := UnitOf(Flat.Number(T, 0, 2, 0));
      Result.Zone := Flat.Text(T, 1);
      Result.Bits := 64;
    end;
    11:
    begin
      Result.Kind := atInterval;
      { months; days and milliseconds; months, days and nanoseconds }
      case Flat.Number(T, 0, 2, 0) of
        0: Result.Bits := 32;
        1: Result.Bits := 64;
      else
        Result.Bits := 128;
      end;
    end;
    12, 21, 25, 26: Result.Kind := atList;
    13: Result.Kind := atStruct;
    14:
    begin
      Result.Kind := atUnion;
      { 1: dense, with offsets }
      Result.Bits := 32 * Flat.Number(T, 0, 2, 0);
    end;
    15:
    begin
      Result.Kind := atFixedBinary;
      Result.Width := Flat.Number(T, 0, 4, 0);
    end;
    16:
    begin
      Result.Kind := atFixedList;
      Result.Width := Flat.Number(T, 0, 4, 0);
    end;
    17:
    begin
      Result.Kind := atMap;
      Result.Bits := 32;
    end;
    18:
    begin
      Result.Kind := atDuration;
      Result.TimeUnit := UnitOf(Flat.Number(T, 0, 2, 1));
      Result.Bits := 64;
    end;
    22: Result.Kind := atRunEnd;
  else
    Error('A type of a newer version of Arrow: ' + IntToStr(Kind));
  end;
  case Kind of
    4, 5, 12: Result.Bits := 32;
    19, 20, 21: Result.Bits := 64;
    { a list view has offsets and sizes, a plain list only offsets }
    { list views have sizes, too }
    25: Result.Width := 32;
    26:
    begin
      Result.Bits := 64;
      Result.Width := 64;
    end;
  end;
  if Kind = 25 then
    Result.Bits := 32;
  { sizes that no writer uses would lead to wrong reads later on }
  if (Result.Width < 0) or ((Result.Kind in [atInt, atTime]) and
    not (Result.Bits in [8, 16, 32, 64])) or
    ((Result.Kind = atDecimal) and
    (Result.Bits <> 32) and (Result.Bits <> 64) and (Result.Bits <> 128) and
    (Result.Bits <> 256)) then
    Error(cDamaged);

  { with a dictionary the column only has places, and the type above is that
    of the entries }
  D := Flat.SubTable(At, 4);
  if D <> 0 then
  begin
    Result.IsDictionary := True;
    Result.DictionaryId := Flat.Number(D, 0, 8, 0);
    Result.Ordered := Flat.Number(D, 2, 1, 0) <> 0;
    { places have 32 bits with a sign unless the file says otherwise }
    Result.IndexBits := 32;
    Result.IndexSigned := True;
    T := Flat.SubTable(D, 1);
    if T <> 0 then
    begin
      Result.IndexBits := Flat.Number(T, 0, 4, 0);
      Result.IndexSigned := Flat.Number(T, 1, 1, 0) <> 0;
    end;
    if not (Result.IndexBits in [8, 16, 32, 64]) then
      Error(cDamaged);
  end;
  Items := Flat.Vector(At, 5, 4, Count);
  SetLength(Result.Children, Count);
  for I := 0 to Count - 1 do
    Result.Children[I] := ReadField(Flat, Flat.Follow(Items + 4 * I),
      Depth + 1);
end;

function ReadSchema(var Flat: TFlat; At: Int64): TArrowFields;
var
  Items: Int64;
  Count, I: Integer;
begin
  Result := nil;
  { 0 is little-endian }
  if Flat.Number(At, 0, 2, 0) <> 0 then
    Error('Big-endian Arrow files are not supported');
  Items := Flat.Vector(At, 1, 4, Count);
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Result[I] := ReadField(Flat, Flat.Follow(Items + 4 * I), 0);
end;

{ the name of a type as pyarrow prints it }
function ArrowTypeText(const Field: TArrowField): string;
const
  cUnits: array[TArrowUnit] of string = ('s', 'ms', 'us', 'ns');
var
  I: Integer;
  Plain: TArrowField;
begin
  if Field.IsDictionary then
  { the type of the entries is that of the same field without the dictionary }
  begin
    Plain := Field;
    Plain.IsDictionary := False;
    Result := 'int';
    if not Field.IndexSigned then
      Result := 'uint';
    Exit(Format('dictionary<values=%s, indices=%s%d, ordered=%d>',
      [ArrowTypeText(Plain), Result, Field.IndexBits, Ord(Field.Ordered)]));
  end;
  Result := '';
  case Field.Kind of
    atNull: Result := 'null';
    atInt:
    begin
      Result := 'int';
      if not Field.Signed then
        Result := 'uint';
      Result := Result + IntToStr(Field.Bits);
    end;
    atFloat:
      case Field.Bits of
        16: Result := 'halffloat';
        32: Result := 'float';
      else
        Result := 'double';
      end;
    atBinary, atString:
    begin
      Result := 'binary';
      if Field.Kind = atString then
        Result := 'string';
      if Field.Bits = 64 then
        Result := 'large_' + Result
      else if Field.Bits = 0 then
        Result := Result + '_view';
    end;
    atBool: Result := 'bool';
    atDecimal: Result := Format('decimal%d(%d, %d)', [Field.Bits,
      Field.Precision, Field.Scale]);
    atDate:
    begin
      Result := 'date32[day]';
      if Field.Bits = 64 then
        Result := 'date64[ms]';
    end;
    atTime: Result := Format('time%d[%s]', [Field.Bits,
      cUnits[Field.TimeUnit]]);
    atTimestamp:
    begin
      Result := 'timestamp[' + cUnits[Field.TimeUnit];
      if Field.Zone <> '' then
        Result := Result + ', tz=' + Field.Zone;
      Result := Result + ']';
    end;
    atInterval:
      case Field.Bits of
        32: Result := 'month_interval';
        64: Result := 'day_time_interval';
      else
        Result := 'month_day_nano_interval';
      end;
    atDuration: Result := 'duration[' + cUnits[Field.TimeUnit] + ']';
    atFixedBinary: Result := Format('fixed_size_binary[%d]', [Field.Width]);
  else
    case Field.Kind of
      atList:
      begin
        Result := 'list';
        if Field.Width > 0 then
          Result := 'list_view';
        if Field.Bits = 64 then
          Result := 'large_' + Result;
      end;
      atStruct: Result := 'struct';
      atUnion:
      begin
        Result := 'sparse_union';
        if Field.Bits > 0 then
          Result := 'dense_union';
      end;
      atFixedList: Result := 'fixed_size_list';
      atMap: Result := 'map';
      atRunEnd: Result := 'run_end_encoded';
    end;
    Result := Result + '<';
    { types with others inside: name and type of each }
    for I := 0 to High(Field.Children) do
    begin
      if I > 0 then
        Result := Result + ', ';
      Result := Result + Field.Children[I].Name + ': ' +
        ArrowTypeText(Field.Children[I]);
    end;
    Result := Result + '>';
    if Field.Kind = atFixedList then
      Result := Result + Format('[%d]', [Field.Width]);
  end;
end;

{ ---- the messages of a file }

type
  TColumnArray = array of TTableColumn;
  TTableArray = array of TTable;

  TDictionary = record
    Id: Int64;
    Known: Boolean;
    Field: TArrowField;
    Values: TTableStringData;
    { a value that is missing }
    Null: TTableMask;
    Changed: Boolean;
  end;

  TReader = class
  private
    FData: TByteArray;
    FPos: Int64;
    FFlat: TFlat;
    { the header of the message at hand and its body }
    FKind: Integer;
    FHeader: Int64;
    FBody, FBodyEnd: Int64;
    FFields: TArrowFields;
    FDictionaries: array of TDictionary;
    FWanted: TStringArray;
    FBatches: TTableArray;
    FBatchCount: Integer;
    { while a batch is read }
    FNodes, FBuffers, FViews: Int64;
    FNodeCount, FBufferCount, FViewCount: Integer;
    FNode, FBuffer, FView: Integer;
    FPacked: Boolean;
    { with Zstandard, not LZ4 }
    FZstd: Boolean;
    function NextMessage: Boolean;
    procedure FindDictionaries(const Field: TArrowField);
    function DictionaryAt(Id: Int64): Integer;
    { a name or a part of it was asked for }
    function IsWanted(const Name: string): Boolean;
    procedure NextNode(out Count, Missing: Int64);
    function NextBuffer(Need: Int64; Wanted: Boolean): TByteArray;
    procedure ReadArray(const Field: TArrowField; const Name: string;
      Rows: Int64; const Outer: TTableMask; var Columns: TColumnArray);
    procedure SkipArray(const Field: TArrowField);
    function ReadValues(const Field: TArrowField; Count: Integer;
      const Null: TTableMask): TTableColumn;
    procedure StartBatch(At: Int64);
    procedure ReadBatch;
    procedure ReadDictionary;
    procedure JoinCategories;
    procedure AddEmpty(var T: TTable; const Field: TArrowField;
      const Name: string);
  public
    constructor Create(const Data: TByteArray);
    procedure ReadStart;
    procedure ReadAll(const Columns: array of string);
    function Take: TTable;
  end;

{ a file has the mark and starts with the stream at 8; without the mark it is
  a stream from the first byte }
constructor TReader.Create(const Data: TByteArray);
var
  I: Integer;
  IsFile: Boolean;
begin
  inherited Create;
  FData := Data;
  IsFile := Length(Data) >= 8;
  for I := 1 to Length(cMagic) do
    IsFile := IsFile and (Data[I - 1] = Ord(cMagic[I]));
  if IsFile then
    FPos := 8
  else if (Length(Data) > 4) and (Data[0] = Ord('F')) and
    (Data[1] = Ord('E')) and (Data[2] = Ord('A')) and
    { the old Feather starts with FEA1 }
    (Data[3] = Ord('1')) then
    Error('Files of the first version of Feather are not supported');
end;

{ goes to the next message: its head, and the body behind it. False at the end
  of the stream }
function TReader.NextMessage: Boolean;
var
  Size: Int64;
begin
  FFlat.Data := FData;
  FFlat.Base := 0;
  FFlat.Stop := Length(FData);
  Result := False;
  if FPos + 4 > Length(FData) then
    Exit;
  Size := FFlat.Get(FPos, 4);
  Inc(FPos, 4);
  { -1 in front of the size came with version 0.15; older files begin with the
    size }
  if Size = -1 then
  begin
    Size := FFlat.Get(FPos, 4);
    Inc(FPos, 4);
  end;
  { a size of 0 ends the stream }
  if Size = 0 then
    Exit;
  if (Size < 0) or (Size > Length(FData) - FPos) then
    Error(cDamaged);
  { offsets of the head must stay inside of it }
  FFlat.Base := FPos;
  FFlat.Stop := FPos + Size;
  FHeader := FFlat.Follow(FPos);
  { 1 schema, 2 dictionary, 3 batch of rows }
  FKind := FFlat.Number(FHeader, 1, 1, 0);
  FBody := FPos + Size;
  { the bytes of the body }
  Size := FFlat.Number(FHeader, 3, 8, 0);
  if (Size < 0) or (Size > Length(FData) - FBody) then
    Error(cDamaged);
  FBodyEnd := FBody + Size;
  FPos := FBodyEnd;
  FHeader := FFlat.SubTable(FHeader, 2);
  if FHeader = 0 then
    Error(cDamaged);
  Result := True;
end;

{ notes all dictionaries that a field uses, also deep inside }
procedure TReader.FindDictionaries(const Field: TArrowField);
var
  I: Integer;
begin
  { two columns may share one }
  if Field.IsDictionary and (DictionaryAt(Field.DictionaryId) < 0) then
  begin
    SetLength(FDictionaries, Length(FDictionaries) + 1);
    FDictionaries[High(FDictionaries)].Id := Field.DictionaryId;
    FDictionaries[High(FDictionaries)].Field := Field;
    FDictionaries[High(FDictionaries)].Field.IsDictionary := False;
  end;
  for I := 0 to High(Field.Children) do
    FindDictionaries(Field.Children[I]);
end;

{ the place of a dictionary in the list, or -1 }
function TReader.DictionaryAt(Id: Int64): Integer;
begin
  Result := High(FDictionaries);
  while (Result >= 0) and (FDictionaries[Result].Id <> Id) do
    Dec(Result);
end;

procedure TReader.ReadStart;
var
  I: Integer;
begin
  { the first message has to be the schema }
  if not NextMessage or (FKind <> 1) then
    Error(cDamaged);
  FFields := ReadSchema(FFlat, FHeader);
  for I := 0 to High(FFields) do
    FindDictionaries(FFields[I]);
end;

{ with a.b wanted, a has to be read as well, and with a wanted so do all
  fields in it }
function TReader.IsWanted(const Name: string): Boolean;
var
  S: string;
begin
  if FWanted = nil then
    Exit(True);
  for S in FWanted do
    if (S = Name) or S.StartsWith(Name + '.') or
      Name.StartsWith(S + '.') then
      Exit(True);
  Result := False;
end;

{ each array of a batch has a node: how many values, and how many of them are
  missing }
procedure TReader.NextNode(out Count, Missing: Int64);
begin
  if FNode >= FNodeCount then
    Error(cDamaged);
  Count := FFlat.Get(FNodes + 16 * FNode, 8);
  Missing := FFlat.Get(FNodes + 16 * FNode + 8, 8);
  if (Count < 0) or (Count > MaxInt) or (Missing < 0) or (Missing > Count)
    then
    Error(cDamaged);
  Inc(FNode);
end;

{ Need: the bytes that must be there, or 0 to take what there is }
{ the next piece of the body. All arrays use them in a fixed order, so pieces
  that are not wanted have to be passed over one by one }
function TReader.NextBuffer(Need: Int64; Wanted: Boolean): TByteArray;
var
  Offset, Size, Plain: Int64;
  Pressed: TByteArray;
  Problem: string;
  View: TFlat;
begin
  Result := nil;
  if FBuffer >= FBufferCount then
    Error(cDamaged);
  { where it is and its size, without the filling behind it }
  Offset := FFlat.Get(FBuffers + 16 * FBuffer, 8);
  Size := FFlat.Get(FBuffers + 16 * FBuffer + 8, 8);
  Inc(FBuffer);
  if not Wanted then
    Exit;
  if (Offset < 0) or (Size < 0) or (Offset > FBodyEnd - FBody) or
    (Size > FBodyEnd - FBody - Offset) then
    Error(cDamaged);
  Inc(Offset, FBody);
  { compressed pieces have their size in front, or -1 if they were left as
    they are }
  if FPacked and (Size > 0) then
  begin
    View.Data := FData;
    View.Base := Offset;
    View.Stop := Offset + Size;
    Plain := View.Get(Offset, 8);
    Pressed := Copy(FData, Offset + 8, Size - 8);
    if Plain < 0 then
      Result := Pressed
    else
    begin
      Problem := '';
      if FZstd then
        Result := ZstdDecoder.DecompressFrames(Pressed, Problem)
      else
        Result := Lz4X.Lz4Decompress(Pressed);
      if (Problem <> '') or (Length(Result) <> Plain) then
        Error(cDamaged);
    end;
  end
  else
    Result := Copy(FData, Offset, Size);
  if Length(Result) < Need then
    Error(cDamaged);
end;

{ the buffers and nodes of a column that is not wanted }
procedure TReader.SkipArray(const Field: TArrowField);
var
  Count, Missing: Int64;
  I, N: Integer;
begin
  NextNode(Count, Missing);
  { how many buffers each type has: one with bits for the missing values, and
    those with the values }
  N := 2;
  if not Field.IsDictionary then
    case Field.Kind of
      atNull, atRunEnd: N := 0;
      atBinary, atString:
      begin
        N := 3;
        if Field.Bits = 0 then
        begin
          { a view has as many buffers for long texts as the batch says }
          if FView >= FViewCount then
            Error(cDamaged);
          Missing := FFlat.Get(FViews + 8 * FView, 8);
          if (Missing < 0) or (Missing > FBufferCount) then
            Error(cDamaged);
          N := 2 + Missing;
          Inc(FView);
        end;
      end;
      atList: N := 2 + Ord(Field.Width > 0);
      atStruct, atFixedList: N := 1;
      atUnion: N := 1 + Ord(Field.Bits > 0);
    end;
  for I := 1 to N do
    NextBuffer(0, False);
  if not Field.IsDictionary then
    for I := 0 to High(Field.Children) do
      SkipArray(Field.Children[I]);
end;

{ bits count from the lowest of each byte }
function BitAt(const Data: TByteArray; Index: Integer): Boolean; inline;
begin
  Result := (Data[Index shr 3] shr (Index and 7)) and 1 <> 0;
end;

{ numbers with Bits bits as Int64 }
{ the count of bytes was checked by the caller }
function Widen(const Data: TByteArray; Count, Bits: Integer;
  Signed: Boolean): TTableIntData;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Count);
  case Bits of
    8:
      for I := 0 to Count - 1 do
        if Signed then
          Result[I] := ShortInt(Data[I])
        else
          Result[I] := Data[I];
    16:
      for I := 0 to Count - 1 do
        if Signed then
          Result[I] := PSmallInt(@Data[2 * I])^
        else
          Result[I] := PWord(@Data[2 * I])^;
    32:
      for I := 0 to Count - 1 do
        if Signed then
          Result[I] := PLongInt(@Data[4 * I])^
        else
          Result[I] := PLongWord(@Data[4 * I])^;
  else
    if Count > 0 then
      Move(Data[0], Result[0], 8 * Int64(Count));
  end;
end;

{ Null: the missing values, nil when there are none }
{ the values of one array as a column of a table }
function TReader.ReadValues(const Field: TArrowField; Count: Integer;
  const Null: TTableMask): TTableColumn;
var
  Data, Offsets, Bytes: TByteArray;
  Views: array of TByteArray;
  Starts: TTableIntData;
  I, K: Integer;
  First, Last: Int64;
  S: Single;

  { a text out of a larger buffer, with a check of both ends }
  procedure TakeText(const Source: TByteArray; From, Size: Int64);
  begin
    if (From < 0) or (Size < 0) or (From > Length(Source)) or
      (Size > Length(Source) - From) then
      Error(cDamaged);
    SetLength(Result.Text[I], Size);
    if Size > 0 then
      Move(Source[From], Result.Text[I][1], Size);
  end;

  function Missing: Boolean;
  begin
    Result := (Null <> nil) and Null[I];
  end;

begin
  Result := Default(TTableColumn);
  Views := nil;
  case Field.Kind of
    atInt, atDate, atTime, atTimestamp, atDuration:
    begin
      Data := NextBuffer(Int64(Count) * (Field.Bits div 8), True);
      Result.Ints := Widen(Data, Count, Field.Bits,
        { only whole numbers can be without a sign }
        (Field.Kind <> atInt) or Field.Signed);
      Result.Kind := tckInt;
      if Field.Kind in [atDate, atTimestamp] then
        Result.Kind := tckDate
      else if Field.Kind in [atTime, atDuration] then
        Result.Kind := tckDuration;
      { missing rows have any bytes at all in the file, so they are never
        looked at }
      for I := 0 to Count - 1 do
        if Missing then
          Result.Ints[I] := cTableMissing
        else if Field.Kind = atInt then
        begin
          if (Result.Ints[I] < 0) and not Field.Signed then
            Error('A number in ' + Field.Name +
              ' does not fit into 63 bits');
        end
        { days }
        else if (Field.Kind = atDate) and (Field.Bits = 32) then
          Result.Ints[I] := ArrowMicros(Result.Ints[I] * 86400, auSecond)
        { milliseconds }
        else if Field.Kind = atDate then
          Result.Ints[I] := ArrowMicros(Result.Ints[I], auMilli)
        else if Result.Ints[I] <> cTableMissing then
          Result.Ints[I] := ArrowMicros(Result.Ints[I], Field.TimeUnit);
    end;
    atBool:
    { one bit for each value }
    begin
      Data := NextBuffer((Int64(Count) + 7) div 8, True);
      Result.Kind := tckBool;
      SetLength(Result.Ints, Count);
      for I := 0 to Count - 1 do
        if Missing then
          Result.Ints[I] := cTableMissing
        else
          Result.Ints[I] := Ord(BitAt(Data, I));
    end;
    atFloat, atDecimal:
    begin
      Data := NextBuffer(Int64(Count) * (Field.Bits div 8), True);
      Result.Kind := tckFloat;
      SetLength(Result.Data, Count);
      if (Field.Bits = 64) and (Field.Kind = atFloat) and (Count > 0) then
        { the bytes are the same as in memory }
        Move(Data[0], Result.Data[0], 8 * Int64(Count));
      for I := 0 to Count - 1 do
        if Missing then
          Result.Data[I] := Tables.TableNaN
        else if Field.Kind = atDecimal then
          Result.Data[I] := ArrowDecimal(Data, I * (Field.Bits div 8),
            Field.Bits div 8, Field.Scale, False)
        else if Field.Bits = 16 then
          Result.Data[I] := ArrowHalf(PWord(@Data[2 * I])^)
        else if Field.Bits = 32 then
        begin
          { all bits of the exponent: infinite, or no number }
          if PLongWord(@Data[4 * I])^ and $7FFFFFFF > $7F800000 then
            Result.Data[I] := Tables.TableNaN
          else
          begin
            S := PSingle(@Data[4 * I])^;
            Result.Data[I] := S;
          end;
        end;
    end;
    atFixedBinary:
    begin
      { all texts have the same length, so there are no offsets }
      Data := NextBuffer(Int64(Count) * Field.Width, True);
      Result.Kind := tckString;
      SetLength(Result.Text, Count);
      Result.Null := Null;
      for I := 0 to Count - 1 do
        if not Missing then
          TakeText(Data, Int64(I) * Field.Width, Field.Width);
    end;
    atBinary, atString:
    begin
      Result.Kind := tckString;
      Result.Null := Null;
      { a view: 16 bytes for each text, with the length first }
      if Field.Bits = 0 then
      begin
        Offsets := NextBuffer(Int64(Count) * 16, True);
        if FView >= FViewCount then
          Error(cDamaged);
        First := FFlat.Get(FViews + 8 * FView, 8);
        Inc(FView);
        if (First < 0) or (First > FBufferCount) then
          Error(cDamaged);
        SetLength(Views, First);
        for K := 0 to High(Views) do
          Views[K] := NextBuffer(0, True);
        SetLength(Result.Text, Count);
        for I := 0 to Count - 1 do
          if not Missing then
          begin
            Last := PLongInt(@Offsets[16 * I])^;
            { a short text stands in the view itself }
            if Last <= 12 then
              TakeText(Offsets, 16 * Int64(I) + 4, Last)
            else
            begin
              { for a long one: 4 bytes of its start, the number of the
                buffer, and the place in it }
              K := PLongInt(@Offsets[16 * I + 8])^;
              if (K < 0) or (K > High(Views)) then
                Error(cDamaged);
              TakeText(Views[K], PLongInt(@Offsets[16 * I + 12])^, Last);
            end;
          end;
        Exit;
      end;
      { one offset more than there are texts, so that each has a start and an
        end }
      K := Field.Bits div 8;
      if Count > 0 then
        Offsets := NextBuffer((Int64(Count) + 1) * K, True)
      else
        Offsets := NextBuffer(0, True);
      Bytes := NextBuffer(0, True);
      SetLength(Result.Text, Count);
      if Count = 0 then
        Exit;
      Starts := Widen(Offsets, Count + 1, Field.Bits, True);
      for I := 0 to Count - 1 do
        if not Missing then
        begin
          if (Starts[I] < 0) or (Starts[I + 1] < Starts[I]) then
            Error(cDamaged);
          TakeText(Bytes, Starts[I], Starts[I + 1] - Starts[I]);
        end;
    end;
  else
    Error(Format('The column %s holds values of the type %s, which a table' +
      ' cannot hold; name the columns you want', [Field.Name,
      ArrowTypeText(Field)]));
  end;
end;

{ reads one field with all that is inside. Outer has the rows that are missing
  because the struct around them is }
procedure TReader.ReadArray(const Field: TArrowField; const Name: string;
  Rows: Int64; const Outer: TTableMask; var Columns: TColumnArray);
var
  Count, Missing: Int64;
  Bits: TByteArray;
  Null: TTableMask;
  Column: TTableColumn;
  Codes: TTableIntData;
  I, D: Integer;
begin
  if not IsWanted(Name) then
  begin
    SkipArray(Field);
    Exit;
  end;
  NextNode(Count, Missing);
  if Count <> Rows then
    Error(cDamaged);
  Null := Outer;
  { a column of nothing but missing values has no buffers }
  if (Field.Kind = atNull) and not Field.IsDictionary then
  begin
    Column := Default(TTableColumn);
    Column.Kind := tckString;
    SetLength(Column.Text, Count);
    SetLength(Column.Null, Count);
    for I := 0 to Count - 1 do
      Column.Null[I] := True;
  end
  else
  begin
    { unions and run ends have no bits for missing values }
    if Field.IsDictionary or not (Field.Kind in [atUnion, atRunEnd]) then
    begin
      { without missing values the buffer may be empty, whatever it says }
      if Missing > 0 then
        Bits := NextBuffer((Count + 7) div 8, True)
      else
        Bits := NextBuffer(0, False);
      if Missing > 0 then
      begin
        Null := nil;
        SetLength(Null, Count);
        for I := 0 to Count - 1 do
          { a 1 means that the value is there }
          Null[I] := not BitAt(Bits, I) or
            ((Outer <> nil) and Outer[I]);
      end;
    end;
    if Field.IsDictionary then
    begin
      { the dictionary has to come before the first batch that uses it }
      D := DictionaryAt(Field.DictionaryId);
      if (D < 0) or not FDictionaries[D].Known then
        Error(cDamaged);
      Codes := Widen(NextBuffer(Count * (Field.IndexBits div 8), True),
        Count, Field.IndexBits, Field.IndexSigned);
      Column := Default(TTableColumn);
      Column.Kind := tckCategory;
      Column.Ordered := Field.Ordered;
      Column.Categories := FDictionaries[D].Values;
      for I := 0 to Count - 1 do
        if (Null <> nil) and Null[I] then
          Codes[I] := cTableMissing
        { a place that is not in the dictionary }
        else if (Codes[I] < 0) or (Codes[I] > High(Column.Categories)) then
          Error(cDamaged)
        { the entry itself can stand for "missing" }
        else if (FDictionaries[D].Null <> nil) and
          FDictionaries[D].Null[Codes[I]] then
          Codes[I] := cTableMissing;
      Column.Ints := Codes;
    end
    { the fields of a struct become columns of their own }
    else if Field.Kind = atStruct then
    begin
      for I := 0 to High(Field.Children) do
        ReadArray(Field.Children[I], Name + '.' + Field.Children[I].Name,
          Rows, Null, Columns);
      Exit;
    end
    else
      Column := ReadValues(Field, Count, Null);
  end;
  Column.Name := Name;
  SetLength(Columns, Length(Columns) + 1);
  Columns[High(Columns)] := Column;
end;

{ At: the table RecordBatch }
{ the lists of a batch: nodes, buffers, and the counts for views }
procedure TReader.StartBatch(At: Int64);
var
  Packing: Int64;
begin
  FNodes := FFlat.Vector(At, 1, 16, FNodeCount);
  FBuffers := FFlat.Vector(At, 2, 16, FBufferCount);
  FViews := FFlat.Vector(At, 4, 8, FViewCount);
  FNode := 0;
  FBuffer := 0;
  FView := 0;
  Packing := FFlat.SubTable(At, 3);
  FPacked := Packing <> 0;
  { 0 is LZ4, 1 is Zstandard }
  if FPacked then
    case FFlat.Number(Packing, 0, 1, 0) of
      0: FZstd := False;
      1: FZstd := True;
    else
      Error(cDamaged);
    end;
end;

{ the rows of one batch as a table of its own; they are joined at the end }
procedure TReader.ReadBatch;
var
  Rows: Int64;
  Columns: TColumnArray;
  I: Integer;
begin
  Rows := FFlat.Number(FHeader, 0, 8, 0);
  if (Rows < 0) or (Rows > MaxInt) then
    Error(cDamaged);
  StartBatch(FHeader);
  Columns := nil;
  for I := 0 to High(FFields) do
    ReadArray(FFields[I], FFields[I].Name, Rows, nil, Columns);
  if FBatchCount = Length(FBatches) then
    SetLength(FBatches, 2 * FBatchCount + 4);
  FBatches[FBatchCount] := Tables.TableCreate;
  FBatches[FBatchCount].RowCount := Rows;
  SetLength(FBatches[FBatchCount].Columns, Length(Columns));
  for I := 0 to High(Columns) do
    FBatches[FBatchCount].Columns[I] := Columns[I];
  Inc(FBatchCount);
end;

{ the entries of a dictionary come as a batch with one column }
procedure TReader.ReadDictionary;
var
  D, I, Before: Integer;
  Batch, Rows: Int64;
  Values: TTable;
  Columns: TColumnArray;
  Name: string;
  Wanted: TStringArray;
begin
  D := DictionaryAt(FFlat.Number(FHeader, 0, 8, 0));
  Batch := FFlat.SubTable(FHeader, 1);
  if (D < 0) or (Batch = 0) then
    Error(cDamaged);
  Rows := FFlat.Number(Batch, 0, 8, 0);
  if (Rows < 0) or (Rows > MaxInt) then
    Error(cDamaged);
  StartBatch(Batch);
  Columns := nil;
  Name := FDictionaries[D].Field.Name;
  { names that are wanted belong to columns, not to dictionaries }
  Wanted := FWanted;
  FWanted := nil;
  { a dictionary of a type that a table cannot hold matters only when its
    column is wanted }
  if FDictionaries[D].Field.Kind in [atList, atMap, atUnion, atFixedList,
    atStruct, atRunEnd, atInterval] then
  begin
    FWanted := Wanted;
    Exit;
  end;
  ReadArray(FDictionaries[D].Field, Name, Rows, nil, Columns);
  FWanted := Wanted;
  Values := Tables.TableCreate;
  Values.RowCount := Rows;
  SetLength(Values.Columns, 1);
  Values.Columns[0] := Columns[0];

  { field 2 says that these entries are added to those before }
  Before := 0;
  if FDictionaries[D].Known and (FFlat.Number(FHeader, 2, 1, 0) <> 0) then
    Before := Length(FDictionaries[D].Values);
  { a second message for the same one changes it }
  FDictionaries[D].Changed := FDictionaries[D].Known;
  FDictionaries[D].Known := True;
  if Before = 0 then
  begin
    { not to change what the batches so far have }
    FDictionaries[D].Values := nil;
    FDictionaries[D].Null := nil;
  end;
  { all entries become texts, since categories of a table are texts }
  SetLength(FDictionaries[D].Values, Before + Rows);
  for I := 0 to Rows - 1 do
    if Tables.TableIsMissing(Values, I, Name) then
    begin
      SetLength(FDictionaries[D].Null, Before + Rows);
      FDictionaries[D].Null[Before + I] := True;
    end
    else
      FDictionaries[D].Values[Before + I] := Tables.TableCellText(Values, I,
        Name);
  if FDictionaries[D].Null <> nil then
    SetLength(FDictionaries[D].Null, Before + Rows);
end;

{ when a dictionary changed on the way, all batches get one list }
procedure TReader.JoinCategories;
var
  Map: THashMap;
  All: TTableStringData;
  Places: array of Integer;
  C, B, I, Count: Integer;
  Place: Double;
  Changed: Boolean;
begin
  Changed := False;
  for I := 0 to High(FDictionaries) do
    Changed := Changed or FDictionaries[I].Changed;
  if not Changed or (FBatchCount = 0) then
    Exit;
  { where each old place is in the common list }
  Places := nil;
  for C := 0 to High(FBatches[0].Columns) do
    if FBatches[0].Columns[C].Kind = tckCategory then
    begin
      { for each category column: one list of all names, in the order in which
        they first come up }
      Map := Default(THashMap);
      HashMap.HashMapInit(Map);
      All := nil;
      Count := 0;
      for B := 0 to FBatchCount - 1 do
        with FBatches[B].Columns[C] do
        begin
          SetLength(Places, Length(Categories));
          for I := 0 to High(Categories) do
          begin
            if not HashMap.HashMapGetString(Map, Categories[I], Place) then
            begin
              Place := Count;
              HashMap.HashMapPutString(Map, Categories[I], Place);
              if Count = Length(All) then
                SetLength(All, 2 * Count + 16);
              All[Count] := Categories[I];
              Inc(Count);
            end;
            Places[I] := Round(Place);
          end;
          { the numbers of the rows follow }
          for I := 0 to High(Ints) do
            if Ints[I] <> cTableMissing then
              Ints[I] := Places[Ints[I]];
        end;
      SetLength(All, Count);
      { now all batches can be joined }
      for B := 0 to FBatchCount - 1 do
        FBatches[B].Columns[C].Categories := All;
    end;
end;

{ all messages up to the end of the stream }
procedure TReader.ReadAll(const Columns: array of string);
var
  I: Integer;
begin
  SetLength(FWanted, Length(Columns));
  for I := 0 to High(Columns) do
    FWanted[I] := Columns[I];
  while NextMessage do
    case FKind of
      2: ReadDictionary;
      3: ReadBatch;
    else
      Error(cDamaged);
    end;
  if FBatchCount = 0 then
  begin
    { the columns without rows: a batch of nothing }
    SetLength(FBatches, 1);
    FBatches[0] := Tables.TableCreate;
  end
  else
    JoinCategories;
end;

{ the columns of a file without batches }
procedure TReader.AddEmpty(var T: TTable; const Field: TArrowField;
  const Name: string);
var
  I, D: Integer;
  C: TTableColumn;
begin
  C := Default(TTableColumn);
  C.Name := Name;
  { a category keeps its names even without rows }
  if Field.IsDictionary then
  begin
    C.Kind := tckCategory;
    C.Ordered := Field.Ordered;
    D := DictionaryAt(Field.DictionaryId);
    if D >= 0 then
      C.Categories := FDictionaries[D].Values;
  end
  else
    case Field.Kind of
      atStruct:
      begin
        for I := 0 to High(Field.Children) do
          AddEmpty(T, Field.Children[I], Name + '.' +
            Field.Children[I].Name);
        Exit;
      end;
      atInt: C.Kind := tckInt;
      atFloat, atDecimal: C.Kind := tckFloat;
      atBool: C.Kind := tckBool;
      atDate, atTimestamp: C.Kind := tckDate;
      atTime, atDuration: C.Kind := tckDuration;
    else
      C.Kind := tckString;
    end;
  SetLength(T.Columns, Length(T.Columns) + 1);
  T.Columns[High(T.Columns)] := C;
end;

{ the batches as one table, with the columns in the order that was asked for }
function TReader.Take: TTable;
var
  I, K: Integer;
  Names: TStringArray;
  Name: string;
begin
  if FBatchCount = 0 then
  begin
    Result := Tables.TableCreate;
    for I := 0 to High(FFields) do
      AddEmpty(Result, FFields[I], FFields[I].Name);
  end
  else if FBatchCount = 1 then
    Result := FBatches[0]
  else
  begin
    SetLength(FBatches, FBatchCount);
    Result := Tables.TableConcat(FBatches);
  end;
  if FWanted = nil then
    Exit;
  Names := nil;
  for Name in FWanted do
  begin
    K := Length(Names);
    { a name stands for the column itself or for all fields of a struct }
    for I := 0 to High(Result.Columns) do
      if (Result.Columns[I].Name = Name) or
        Result.Columns[I].Name.StartsWith(Name + '.') then
      begin
        SetLength(Names, Length(Names) + 1);
        Names[High(Names)] := Result.Columns[I].Name;
      end;
    if K = Length(Names) then
      Error('There is no column ' + Name);
  end;
  Result := Tables.TableSelectColumns(Result, Names);
end;

function ReadArrowBytes(const Data: TByteArray;
  const Columns: array of string): TTable;
var
  Reader: TReader;
begin
  Reader := TReader.Create(Data);
  try
    try
      Reader.ReadStart;
      Reader.ReadAll(Columns);
      Result := Reader.Take;
    except
      { damage inside of a compressed buffer }
      on E: ELz4Error do
        raise EArrowError.Create(cDamaged);
    end;
  finally
    Reader.Free;
  end;
end;

function ReadFeather(const FileName: string; const Columns: array of string):
  TTable;
begin
  Result := ReadArrowBytes(LoadFile(FileName), Columns);
end;

function ReadFeather(const FileName: string): TTable;
begin
  Result := ReadArrowBytes(LoadFile(FileName), []);
end;

{ only the schema, for example the one in a Parquet file }
function ArrowSchemaOf(const Message: TByteArray): TArrowFields;
var
  Reader: TReader;
begin
  Reader := TReader.Create(Message);
  try
    Reader.ReadStart;
    Result := Reader.FFields;
  finally
    Reader.Free;
  end;
end;

function ReadArrowSchema(const FileName: string): TArrowFields;
begin
  Result := ArrowSchemaOf(LoadFile(FileName));
end;

{ ---- writing }

type
  { a FlatBuffer, written from the front: a table first, then what its
    offsets lead to }
  TFlatWriter = class
  private
    FData: TByteArray;
    FSize: Integer;
    procedure Grow(Count: Integer);
  public
    constructor Create;
    procedure Put(Pos, Size: Integer; Value: Int64);
    { lets the offset at Pos lead to the end of the data }
    procedure Link(Pos: Integer);
    { Sizes: the bytes of the fields, 0 for one that is not there. Gives
      their places. }
    function Table(LinkPos: Integer; const Sizes: array of Integer):
      TTableRowIndex;
    { the place of the first item }
    function Vector(LinkPos, Count, ItemSize: Integer): Integer;
    procedure Text(LinkPos: Integer; const S: string);
    function Take: TByteArray;
  end;

  TPart = record
    Offset, Size: Int64;
  end;

  { where a message is, for the end of the file }
  TBlock = record
    Offset, Body: Int64;
    Head: Integer;
  end;

  TWriter = class
  private
    FData: TByteArray;
    FSize: Int64;
    FPacking: TArrowPacking;
    { of the batch at hand }
    FBody: TByteArray;
    FBodySize: Int64;
    FNodes, FParts: array of TPart;
    FNodeCount, FPartCount: Integer;
    FBlocks: array[0..1] of array of TBlock;
    procedure PutBytes(const Bytes: TByteArray; Count: Int64);
    procedure PutMessage(const Head: TByteArray);
    procedure AddNode(Count, Missing: Int64);
    procedure AddPart(const Bytes: TByteArray);
    procedure AddColumn(const C: TTableColumn; First, Count: Integer);
    procedure PutBatch(Rows: Integer; DictionaryId: Integer);
  public
    procedure Run(const T: TTable; Packing: TArrowPacking;
      AsStream: Boolean);
    function Take: TByteArray;
  end;

constructor TFlatWriter.Create;
begin
  inherited Create;
  { the offset of the root }
  Grow(4);
end;

{ the new bytes are 0, because SetLength clears them }
procedure TFlatWriter.Grow(Count: Integer);
begin
  if FSize + Count > Length(FData) then
    SetLength(FData, 2 * Length(FData) + Count + 256);
  Inc(FSize, Count);
end;

{ low byte first }
procedure TFlatWriter.Put(Pos, Size: Integer; Value: Int64);
var
  I: Integer;
begin
  for I := 0 to Size - 1 do
    FData[Pos + I] := (Value shr (8 * I)) and $FF;
end;

procedure TFlatWriter.Link(Pos: Integer);
begin
  { the distance from the offset to its goal }
  Put(Pos, 4, FSize - Pos);
end;

{ the list of offsets, then the table; fields go from large to small, so that
  each stands at a multiple of its size }
function TFlatWriter.Table(LinkPos: Integer; const Sizes: array of Integer):
  TTableRowIndex;
var
  Offsets, Start, I, Size, Head: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Sizes));
  Head := 4 + 2 * Length(Sizes);
  { the table begins 4 bytes after a multiple of 8, so that fields of 8
    bytes can follow its first number }
  while (FSize + Head) and 7 <> 4 do
    Grow(1);
  Offsets := FSize;
  Grow(Head);
  Link(LinkPos);
  Start := FSize;
  Grow(4);
  { how far back the list is from the table }
  Put(Start, 4, Head);
  Size := 8;
  while Size > 0 do
  begin
    for I := 0 to High(Sizes) do
      if Sizes[I] = Size then
      begin
        Result[I] := FSize;
        { the offset of the field in the table }
        Put(Offsets + 4 + 2 * I, 2, FSize - Start);
        Grow(Size);
      end;
    Size := Size div 2;
  end;
  { the size of the list and that of the table }
  Put(Offsets, 2, Head);
  Put(Offsets + 2, 2, FSize - Start);
end;

function TFlatWriter.Vector(LinkPos, Count, ItemSize: Integer): Integer;
begin
  { the count is 4 bytes, and the items start at a multiple of 8 }
  while FSize and 7 <> 4 do
    Grow(1);
  Link(LinkPos);
  Grow(4 + Count * ItemSize);
  Result := FSize - Count * ItemSize;
  Put(Result - 4, 4, Count);
end;

procedure TFlatWriter.Text(LinkPos: Integer; const S: string);
var
  First: Integer;
begin
  First := Vector(LinkPos, Length(S), 1);
  if S <> '' then
    Move(S[1], FData[First], Length(S));
  { texts end with a 0 that does not count }
  Grow(1);
  FData[FSize - 1] := 0;
end;

function TFlatWriter.Take: TByteArray;
begin
  { a multiple of 8, as Arrow wants it for each part }
  while FSize and 7 <> 0 do
    Grow(1);
  Result := Copy(FData, 0, FSize);
end;

{ describes one column. The places are name, nullable, number of the type,
  type, dictionary, children }
procedure PutField(Flat: TFlatWriter; LinkPos: Integer;
  const C: TTableColumn; Index: Integer);
const
  { Type of Schema.fbs }
  cTypes: array[TTableColumnKind] of Integer = (3, 5, 2, 6, 10, 18, 5);
var
  Places, Inner: TTableRowIndex;
begin
  if C.Kind = tckCategory then
    Places := Flat.Table(LinkPos, [4, 1, 1, 4, 4, 4])
  else
    Places := Flat.Table(LinkPos, [4, 1, 1, 4, 0, 4]);
  Flat.Text(Places[0], C.Name);
  { values may be missing }
  Flat.Put(Places[1], 1, 1);
  Flat.Put(Places[2], 1, cTypes[C.Kind]);
  case C.Kind of
    tckFloat, tckDate, tckDuration:
    begin
      { one field: precision 2 is double, and unit 2 is microseconds }
      Inner := Flat.Table(Places[3], [2]);
      { double; microseconds }
      Flat.Put(Inner[0], 2, 2);
    end;
    tckInt:
    begin
      { 64 bits, with a sign }
      Inner := Flat.Table(Places[3], [4, 1]);
      Flat.Put(Inner[0], 4, 64);
      Flat.Put(Inner[1], 1, 1);
    end;
  else
    Flat.Table(Places[3], []);
  end;
  { the number of the dictionary is that of the column; its places have 32
    bits with a sign }
  if C.Kind = tckCategory then
  begin
    Inner := Flat.Table(Places[4], [8, 4, 1]);
    Flat.Put(Inner[0], 8, Index);
    Flat.Put(Inner[2], 1, Ord(C.Ordered));
    Inner := Flat.Table(Inner[1], [4, 1]);
    Flat.Put(Inner[0], 4, 32);
    Flat.Put(Inner[1], 1, 1);
  end;
  { no fields inside, but the list has to be there }
  Flat.Vector(Places[5], 0, 4);
end;

{ the byte order, which is left at 0 for little-endian, and the fields }
procedure PutSchema(Flat: TFlatWriter; LinkPos: Integer; const T: TTable);
var
  Places: TTableRowIndex;
  First, I: Integer;
begin
  Places := Flat.Table(LinkPos, [2, 4]);
  First := Flat.Vector(Places[1], Length(T.Columns), 4);
  for I := 0 to High(T.Columns) do
    PutField(Flat, First + 4 * I, T.Columns[I], I);
end;

{ version, kind of the header, header, and size of the body. Gives the place
  where the header is linked in }
{ Kind: of the header }
function StartMessage(Flat: TFlatWriter; Kind: Integer; Body: Int64):
  Integer;
var
  Places: TTableRowIndex;
begin
  Places := Flat.Table(0, [2, 1, 4, 8]);
  Flat.Put(Places[0], 2, cVersion5);
  Flat.Put(Places[1], 1, Kind);
  Flat.Put(Places[3], 8, Body);
  Result := Places[2];
end;

function SchemaHead(const T: TTable): TByteArray;
var
  Flat: TFlatWriter;
begin
  Flat := TFlatWriter.Create;
  try
    PutSchema(Flat, StartMessage(Flat, 1, 0), T);
    Result := Flat.Take;
  finally
    Flat.Free;
  end;
end;

procedure TWriter.PutBytes(const Bytes: TByteArray; Count: Int64);
begin
  if FSize + Count > Length(FData) then
    SetLength(FData, 2 * Int64(Length(FData)) + Count + 1024);
  if Count > 0 then
    Move(Bytes[0], FData[FSize], Count);
  Inc(FSize, Count);
end;

{ -1, the size of the head, and the head; its size is a multiple of 8 already
  }
procedure TWriter.PutMessage(const Head: TByteArray);
var
  Prefix: TByteArray;
  I: Integer;
begin
  Prefix := nil;
  SetLength(Prefix, 8);
  for I := 0 to 3 do
  begin
    Prefix[I] := 255;
    Prefix[4 + I] := (Length(Head) shr (8 * I)) and $FF;
  end;
  PutBytes(Prefix, 8);
  PutBytes(Head, Length(Head));
end;

{ the pair is stored in a TPart to save another type: count and missing }
procedure TWriter.AddNode(Count, Missing: Int64);
begin
  if FNodeCount = Length(FNodes) then
    SetLength(FNodes, 2 * FNodeCount + 16);
  FNodes[FNodeCount].Offset := Count;
  FNodes[FNodeCount].Size := Missing;
  Inc(FNodeCount);
end;

{ adds a buffer to the body, compressed if that is wanted and helps }
procedure TWriter.AddPart(const Bytes: TByteArray);
var
  Small: TByteArray;
  Size, Plain: Int64;
begin
  if FPartCount = Length(FParts) then
    SetLength(FParts, 2 * FPartCount + 16);
  Size := Length(Bytes);
  Small := Bytes;
  { -1 in front says "not compressed" }
  Plain := -1;
  if (FPacking <> apNone) and (Size > 0) then
  begin
    if FPacking = apZstd then
      { with the level of pyarrow }
      Small := Zstandard.Compress(Bytes, 1)
    else
      Small := Lz4X.Lz4Compress(Bytes);
    if Length(Small) < Size then
      Plain := Size
    else
      Small := Bytes;
    { the 8 bytes for the size in front }
    Size := Length(Small) + 8;
  end;
  if FBodySize + Size + 8 > Length(FBody) then
    SetLength(FBody, 2 * Int64(Length(FBody)) + Size + 1024);
  FParts[FPartCount].Offset := FBodySize;
  FParts[FPartCount].Size := Size;
  Inc(FPartCount);
  { there is a size in front only for buffers that went through the
    compression }
  if Size > Length(Small) then
  begin
    Move(Plain, FBody[FBodySize], 8);
    Inc(FBodySize, 8);
  end;
  if Small <> nil then
    Move(Small[0], FBody[FBodySize], Length(Small));
  Inc(FBodySize, Length(Small));
  { filled up to a multiple of 8, which the size does not include }
  while FBodySize and 7 <> 0 do
  begin
    FBody[FBodySize] := 0;
    Inc(FBodySize);
  end;
end;

{ the buffers of one column for some rows }
procedure TWriter.AddColumn(const C: TTableColumn; First, Count: Integer);
var
  Bits, Data, Offsets: TByteArray;
  I, Missing: Integer;
  Size: Int64;
  Gone: Boolean;
begin
  Bits := nil;
  Data := nil;
  Offsets := nil;
  SetLength(Bits, (Count + 7) div 8);
  Missing := 0;
  for I := 0 to Count - 1 do
  begin
    case C.Kind of
      tckFloat: Gone := Tables.TableIsNaN(C.Data[First + I]);
      tckString: Gone := (C.Null <> nil) and C.Null[First + I];
    else
      Gone := C.Ints[First + I] = cTableMissing;
    end;
    { bits for the rows that are there }
    if Gone then
      Inc(Missing)
    else
      Bits[I shr 3] := Bits[I shr 3] or (1 shl (I and 7));
  end;
  AddNode(Count, Missing);
  if Missing = 0 then
    { no buffer is needed when nothing is missing }
    AddPart(nil)
  else
    AddPart(Bits);
  case C.Kind of
    tckFloat:
    begin
      SetLength(Data, 8 * Int64(Count));
      if Count > 0 then
        Move(C.Data[First], Data[0], Length(Data));
    end;
    tckInt, tckDate, tckDuration:
    begin
      SetLength(Data, 8 * Int64(Count));
      if Count > 0 then
        Move(C.Ints[First], Data[0], Length(Data));
    end;
    tckBool:
    begin
      SetLength(Data, (Count + 7) div 8);
      for I := 0 to Count - 1 do
        if C.Ints[First + I] = 1 then
          Data[I shr 3] := Data[I shr 3] or (1 shl (I and 7));
    end;
    tckCategory:
    begin
      SetLength(Data, 4 * Int64(Count));
      for I := 0 to Count - 1 do
        if C.Ints[First + I] <> cTableMissing then
          PLongInt(@Data[4 * I])^ := C.Ints[First + I];
    end;
    tckString:
    begin
      { texts: offsets and then all bytes in one buffer }
      Size := 0;
      for I := First to First + Count - 1 do
        if (C.Null = nil) or not C.Null[I] then
          Inc(Size, Length(C.Text[I]));
      { offsets of 32 bits reach up to 2 GB }
      if Size > MaxInt then
        Error('The texts of ' + C.Name + ' are too long for a batch');
      SetLength(Offsets, 4 * (Int64(Count) + 1));
      SetLength(Data, Size);
      Size := 0;
      for I := 0 to Count - 1 do
      begin
        PLongInt(@Offsets[4 * I])^ := Size;
        if ((C.Null = nil) or not C.Null[First + I]) and
          (C.Text[First + I] <> '') then
        begin
          Move(C.Text[First + I][1], Data[Size], Length(C.Text[First + I]));
          Inc(Size, Length(C.Text[First + I]));
        end;
      end;
      { the last offset is the end of the last text }
      PLongInt(@Offsets[4 * Count])^ := Size;
      AddPart(Offsets);
    end;
  end;
  AddPart(Data);
end;

{ writes what was gathered as a message: a dictionary, or a batch of rows if
  DictionaryId is negative }
procedure TWriter.PutBatch(Rows: Integer; DictionaryId: Integer);
var
  Flat: TFlatWriter;
  Places, Inner: TTableRowIndex;
  At, I, Kind: Integer;
  Head: TByteArray;
  Block: TBlock;
begin
  Kind := Ord(DictionaryId < 0);
  Flat := TFlatWriter.Create;
  try
    { DictionaryBatch 2, RecordBatch 3 }
    At := StartMessage(Flat, 2 + Kind, FBodySize);
    if Kind = 0 then
    begin
      Inner := Flat.Table(At, [8, 4]);
      Flat.Put(Inner[0], 8, DictionaryId);
      At := Inner[1];
    end;
    if FPacking = apNone then
      Places := Flat.Table(At, [8, 4, 4])
    else
      Places := Flat.Table(At, [8, 4, 4, 4]);
    Flat.Put(Places[0], 8, Rows);
    { one node for each array }
    At := Flat.Vector(Places[1], FNodeCount, 16);
    for I := 0 to FNodeCount - 1 do
    begin
      Flat.Put(At + 16 * I, 8, FNodes[I].Offset);
      Flat.Put(At + 16 * I + 8, 8, FNodes[I].Size);
    end;
    { one entry for each buffer, with offsets inside of the body }
    At := Flat.Vector(Places[2], FPartCount, 16);
    for I := 0 to FPartCount - 1 do
    begin
      Flat.Put(At + 16 * I, 8, FParts[I].Offset);
      Flat.Put(At + 16 * I + 8, 8, FParts[I].Size);
    end;
    { LZ4_FRAME and BUFFER are 0, ZSTD is 1. Both fields are written also
      when they are 0, since nothing needs them otherwise }
    if FPacking <> apNone then
    begin
      Places := Flat.Table(Places[3], [1, 1]);
      Flat.Put(Places[0], 1, Ord(FPacking = apZstd));
    end;
    Head := Flat.Take;
  finally
    Flat.Free;
  end;
  { the end of the file lists where all messages are }
  Block.Offset := FSize;
  Block.Head := Length(Head) + 8;
  Block.Body := FBodySize;
  SetLength(FBlocks[Kind], Length(FBlocks[Kind]) + 1);
  FBlocks[Kind][High(FBlocks[Kind])] := Block;
  PutMessage(Head);
  PutBytes(FBody, FBodySize);
  { empty for the next batch; the room is kept }
  FBodySize := 0;
  FNodeCount := 0;
  FPartCount := 0;
end;

procedure TWriter.Run(const T: TTable; Packing: TArrowPacking;
  AsStream: Boolean);
var
  I, First, Count, K, At: Integer;
  Values: TTableColumn;
  Flat: TFlatWriter;
  Places: TTableRowIndex;
  Mark, Foot: TByteArray;
begin
  FPacking := Packing;
  Mark := nil;
  SetLength(Mark, 8);
  for I := 1 to Length(cMagic) do
    Mark[I - 1] := Ord(cMagic[I]);
  if not AsStream then
    PutBytes(Mark, 8);
  PutMessage(SchemaHead(T));
  { the dictionaries come before the rows that use them }
  for I := 0 to High(T.Columns) do
    if T.Columns[I].Kind = tckCategory then
    begin
      Values := Default(TTableColumn);
      Values.Name := T.Columns[I].Name;
      Values.Kind := tckString;
      Values.Text := T.Columns[I].Categories;
      AddColumn(Values, 0, Length(Values.Text));
      PutBatch(Length(Values.Text), I);
    end;
  First := 0;
  { at least one batch, even without rows }
  repeat
    Count := T.RowCount - First;
    if Count > cBatchRows then
      Count := cBatchRows;
    for I := 0 to High(T.Columns) do
      AddColumn(T.Columns[I], First, Count);
    PutBatch(Count, -1);
    Inc(First, Count);
  until First >= T.RowCount;

  { the end of the stream }
  Foot := nil;
  SetLength(Foot, 8);
  for I := 0 to 3 do
    Foot[I] := 255;
  PutBytes(Foot, 8);
  if AsStream then
    Exit;
  { the end of a file: the schema again, and the places of dictionaries and
    batches, so that a reader can jump }
  Flat := TFlatWriter.Create;
  try
    Places := Flat.Table(0, [2, 4, 4, 4]);
    Flat.Put(Places[0], 2, cVersion5);
    PutSchema(Flat, Places[1], T);
    { each entry has 24 bytes: offset, size of the head with 4 bytes of
      filling, size of the body }
    for K := 0 to 1 do
    begin
      At := Flat.Vector(Places[2 + K], Length(FBlocks[K]), 24);
      for I := 0 to High(FBlocks[K]) do
      begin
        Flat.Put(At + 24 * I, 8, FBlocks[K][I].Offset);
        Flat.Put(At + 24 * I + 8, 4, FBlocks[K][I].Head);
        Flat.Put(At + 24 * I + 16, 8, FBlocks[K][I].Body);
      end;
    end;
    Foot := Flat.Take;
  finally
    Flat.Free;
  end;
  PutBytes(Foot, Length(Foot));
  { the size of this last part, low byte first, and the mark once more,
    without filling }
  First := Length(Foot);
  SetLength(Foot, 4);
  for I := 0 to 3 do
    Foot[I] := (First shr (8 * I)) and $FF;
  PutBytes(Foot, 4);
  PutBytes(Mark, 6);
end;

function TWriter.Take: TByteArray;
begin
  Result := Copy(FData, 0, FSize);
end;

{ the schema as a message alone, which is what Parquet files carry }
function ArrowSchemaMessage(const T: TTable): TByteArray;
var
  Writer: TWriter;
begin
  Writer := TWriter.Create;
  try
    Writer.PutMessage(SchemaHead(T));
    Result := Writer.Take;
  finally
    Writer.Free;
  end;
end;

function ArrowBytes(const T: TTable; Packing: TArrowPacking;
  AsStream: Boolean): TByteArray;
var
  Writer: TWriter;
begin
  Writer := TWriter.Create;
  try
    Writer.Run(T, Packing, AsStream);
    Result := Writer.Take;
  finally
    Writer.Free;
  end;
end;

procedure WriteFeather(const T: TTable; const FileName: string;
  Packing: TArrowPacking);
var
  Data: TByteArray;
  Stream: TFileStream;
begin
  Data := ArrowBytes(T, Packing);
  Stream := TFileStream.Create(FileName, fmCreate);
  try
    Stream.WriteBuffer(Data[0], Length(Data));
  finally
    Stream.Free;
  end;
end;

end.
