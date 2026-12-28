unit Parquet;

{ Parquet - files of Apache Parquet, as in the Python package pyarrow (and
  pandas.read_parquet, DataFrame.to_parquet).

    T := Parquet.ReadParquet('landtemps.parquet');
    T := Parquet.ReadParquet('landtemps.parquet', ['year', 'avgtemp']);
    Parquet.WriteParquet(T, 'again.parquet');

  What becomes of the types:

    whole numbers                       tckInt
    float, double, decimal, float16     tckFloat
    string, enum, json, bytes           tckString
    uuid                                tckString, with its dashes
    boolean                             tckBool
    date, timestamp, int96              tckDate, in UTC
    time                                tckDuration
    what pandas or pyarrow wrote from   tckCategory, tckDuration
      a category or a duration

  A group of columns gives one column for each member, called outer.inner.
  Repeated columns (lists and maps) do not fit into a table: a file with them
  is read only when Columns names others. Nanoseconds are cut to
  microseconds.

  Read are pages of both versions, all encodings of the format but the
  bit-packed levels of its first days, and the compressions Snappy, gzip,
  LZ4, Zstandard and Brotli. Not supported: LZO and encrypted files.

  Written are pages of version 1, plain, with a dictionary for categories,
  and a copy of the schema for pyarrow, which gives pandas the categories and
  durations back. For ppZstd and ppBrotli the libraries libzstd and
  libbrotlienc are needed (see the units Zstandard and Brotli); reading works
  without them.

  Own code after the public description (parquet.thrift, Encodings.md, and
  the compact protocol of Apache Thrift).

  Goldens: src/parquet_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Tables;

type
  EParquetError = class(Exception);

  TParquetPacking = (ppNone, ppSnappy, ppGzip, ppLz4, ppZstd,
    ppBrotli);

  TParquetColumn = record
    { outer.inner for one in a group }
    Name: string;
    { BOOLEAN, INT32, INT64, INT96, FLOAT, DOUBLE, BYTE_ARRAY,
      FIXED_LEN_BYTE_ARRAY }
    PhysicalType: string;
    { SNAPPY, GZIP, ZSTD, .. in the first group of rows }
    Compression: string;
    { in a list or a map }
    Repeated_: Boolean;
  end;

  TParquetInfo = record
    RowCount: Int64;
    RowGroups: Integer;
    CreatedBy: string;
    Columns: array of TParquetColumn;
    { what the writer added, such as 'pandas' }
    Keys, Values: TStringArray;
  end;

{ Columns: only these, in this order; [] for all }
function ReadParquet(const FileName: string): TTable; overload;
function ReadParquet(const FileName: string; const Columns: array of string):
  TTable; overload;
function ReadParquetBytes(const Data: TByteArray;
  const Columns: array of string): TTable;
function ReadParquetInfo(const FileName: string): TParquetInfo;
function ParquetInfoOf(const Data: TByteArray): TParquetInfo;

{ GroupRows: how many rows a group has at most }
procedure WriteParquet(const T: TTable; const FileName: string;
  Packing: TParquetPacking = ppSnappy; GroupRows: Integer = 1048576);
function ParquetBytes(const T: TTable; Packing: TParquetPacking = ppSnappy;
  GroupRows: Integer = 1048576): TByteArray;

implementation

uses
  Classes, HashMap, Base64X, SnappyX, Lz4X, GzipX, ZstdDecoder, Zstandard,
  BrotliDecoder, Brotli, Arrow, PyErrors;

{ the mark at both ends of a file }
const
  cMagic = 'PAR1';
  cDamaged = 'This is not a Parquet file, or it is damaged';
  { rows in one page when writing; a page is what is compressed as one piece }
  cPageRows = 65536;
  { the physical types and the compressions by their numbers in the format }
  cTypes: array[0..7] of string = ('BOOLEAN', 'INT32', 'INT64', 'INT96',
    'FLOAT', 'DOUBLE', 'BYTE_ARRAY', 'FIXED_LEN_BYTE_ARRAY');
  cCodecs: array[0..7] of string = ('UNCOMPRESSED', 'SNAPPY', 'GZIP', 'LZO',
    'BROTLI', 'LZ4', 'ZSTD', 'LZ4');
  { the key under which pyarrow keeps its own schema, for what Parquet cannot
    say }
  cArrowKey = 'ARROW:schema';

  { physical types }
  ptBoolean = 0;
  ptInt32 = 1;
  ptInt64 = 2;
  ptInt96 = 3;
  ptFloat = 4;
  ptDouble = 5;
  ptBytes = 6;
  ptFixed = 7;

procedure Error(const Message: string);
begin
  raise EParquetError.Create(Message);
end;

procedure Damaged;
begin
  Error(cDamaged);
end;

{ ---- Thrift, the compact protocol: read as a tree }

type
  TNode = record
    { 0 for a field that is not there }
    Kind: Byte;
    Int: Int64;
    Text: string;
    { of a struct: its fields; of a list: its items }
    Ids: array of Integer;
    Items: array of TNode;
  end;

  { the bytes of a file or a page, read from Pos to Stop }
  TSource = object
    Data: TByteArray;
    Pos, Stop: Int64;
    procedure Need(Count: Int64);
    function NextByte: Byte;
    function Varint: QWord;
    function Zigzag: Int64;
    function Text(Size: Int64): string;
    { Thrift }
    function Value(Kind: Byte; Depth: Integer): TNode;
    function Struct(Depth: Integer = 0): TNode;
  end;

{ the kinds of values in the compact protocol }
const
  tkTrue = 1;
  tkFalse = 2;
  tkByte = 3;
  tkInt16 = 4;
  tkInt32 = 5;
  tkInt64 = 6;
  tkDouble = 7;
  tkBinary = 8;
  tkList = 9;
  tkSet = 10;
  tkMap = 11;
  tkStruct = 12;
  tkUuid = 13;

{ every read goes through here, so that a damaged file cannot lead outside of
  its data }
procedure TSource.Need(Count: Int64);
begin
  if (Count < 0) or (Count > Stop - Pos) then
    Damaged;
end;

function TSource.NextByte: Byte;
begin
  Need(1);
  Result := Data[Pos];
  Inc(Pos);
end;

{ seven bits in each byte, the lowest first; the top bit says that more follow
  }
function TSource.Varint: QWord;
var
  Shift: Integer;
  B: Byte;
begin
  Result := 0;
  Shift := 0;
  repeat
    B := NextByte;
    if Shift > 63 then
      Damaged;
    Result := Result or (QWord(B and $7F) shl Shift);
    Inc(Shift, 7);
  until B < $80;
end;

{ the sign is in the lowest bit, so that small negative numbers stay short: 0,
  -1, 1, -2 }
function TSource.Zigzag: Int64;
var
  V: QWord;
begin
  V := Varint;
  Result := Int64(V shr 1);
  if Odd(V) then
    Result := not Result;
end;

function TSource.Text(Size: Int64): string;
begin
  Need(Size);
  Result := '';
  SetLength(Result, Size);
  if Size > 0 then
    Move(Data[Pos], Result[1], Size);
  Inc(Pos, Size);
end;

{ reads one value; the kind is known from the head of the field or the list }
function TSource.Value(Kind: Byte; Depth: Integer): TNode;
var
  Head, KeyKind: Byte;
  Count: QWord;
  I: Integer;

  { every item has at least one byte }
  { a count larger than the bytes that are left is refused before any room is
    made for it }
  procedure TakeCount;
  begin
    Count := Varint;
    if Count > QWord(Stop - Pos) then
      Damaged;
  end;

begin
  Result := Default(TNode);
  { a nesting this deep only occurs in files made to do harm }
  if Depth > 60 then
    Damaged;
  Result.Kind := Kind;
  case Kind of
    { a truth value in a field has no bytes: the kind is the value }
    tkTrue: Result.Int := 1;
    tkFalse: ;
    tkByte: Result.Int := ShortInt(NextByte);
    tkInt16, tkInt32, tkInt64: Result.Int := Zigzag;
    { real numbers and UUIDs are not needed for the metadata, only passed over
      }
    tkDouble: Text(8);
    tkUuid: Text(16);
    tkBinary:
    begin
      TakeCount;
      Result.Text := Text(Count);
    end;
    tkList, tkSet:
    begin
      { four bits for the count, or 15 if it follows, and four for the kind of
        the items }
      Head := NextByte;
      Count := Head shr 4;
      if Count = 15 then
        TakeCount;
      if Count > QWord(Stop - Pos) then
        Damaged;
      SetLength(Result.Items, Count);
      Head := Head and 15;
      { a boolean in a list has a byte of its own }
      if Head in [tkTrue, tkFalse] then
        Head := tkByte;
      for I := 0 to High(Result.Items) do
        Result.Items[I] := Self.Value(Head, Depth + 1);
    end;
    { no map in the metadata matters here either, so its pairs are read and
      dropped }
    tkMap:
    begin
      TakeCount;
      if Count > 0 then
      begin
        Head := NextByte;
        KeyKind := Head shr 4;
        for I := 1 to Count do
        begin
          Self.Value(KeyKind, Depth + 1);
          Self.Value(Head and 15, Depth + 1);
        end;
      end;
    end;
    tkStruct: Result := Struct(Depth + 1);
  else
    Damaged;
  end;
end;

{ reads fields until a 0. The head of each has the distance to the number of
  the field before, or 0 if the number itself follows }
function TSource.Struct(Depth: Integer): TNode;
var
  Head: Byte;
  Id: Int64;
  N: Integer;
begin
  Result := Default(TNode);
  Result.Kind := tkStruct;
  Id := 0;
  N := 0;
  while True do
  begin
    Head := NextByte;
    if Head = 0 then
      Break;
    if Head shr 4 = 0 then
      Id := Zigzag
    else
      Inc(Id, Head shr 4);
    if (Id < 0) or (Id > 32767) then
      Damaged;
    SetLength(Result.Ids, N + 1);
    SetLength(Result.Items, N + 1);
    Result.Ids[N] := Id;
    Result.Items[N] := Value(Head and 15, Depth + 1);
    Inc(N);
  end;
end;

{ a field of a struct; its Kind is 0 when it is not there }
function FieldOf(const Node: TNode; Id: Integer): TNode;
var
  I: Integer;
begin
  for I := 0 to High(Node.Ids) do
    if Node.Ids[I] = Id then
      Exit(Node.Items[I]);
  Result := Default(TNode);
end;

{ whether the field is in the file at all, which is not the same as being 0 }
function HasField(const Node: TNode; Id: Integer): Boolean;
begin
  Result := FieldOf(Node, Id).Kind <> 0;
end;

function IntOf(const Node: TNode; Id: Integer; Default_: Int64 = 0): Int64;
var
  Item: TNode;
begin
  Item := FieldOf(Node, Id);
  if Item.Kind = 0 then
    Result := Default_
  else
    Result := Item.Int;
end;

{ the same where the file must have a small number }
function SmallOf(const Node: TNode; Id: Integer): Integer;
var
  V: Int64;
begin
  V := IntOf(Node, Id);
  if (V < Low(LongInt)) or (V > MaxInt) then
    Damaged;
  Result := V;
end;

{ ---- the schema }

type
  TLogical = (loNone, loText, loInt, loDecimal, loDate, loTime, loTimestamp,
    loUuid, loHalf, loNull, loInterval);

  { a column with values }
  TLeaf = record
    Name: string;
    Physical: Integer;
    { of ptFixed }
    Width: Integer;
    Logical: TLogical;
    { loInt }
    Signed: Boolean;
    TimeUnit: TArrowUnit;
    Scale: Integer;
    { the level of a value that is there }
    MaxLevel: Integer;
    Repeated_: Boolean;
    { from the schema for pyarrow }
    IsCategory, Ordered: Boolean;
  end;
  TLeaves = array of TLeaf;

{ what the values of a column mean, from its element in the schema. Field 1 is
  the physical type, 2 the width, 7 the scale, 10 the logical type, and 6 the
  older form of it }
function LogicalOf(const Element: TNode): TLeaf;
var
  Kind, Inner, Member: TNode;

  procedure SetTime(Logical: TLogical; TimeUnit: TArrowUnit);
  begin
    Result.Logical := Logical;
    Result.TimeUnit := TimeUnit;
  end;

begin
  Result := Default(TLeaf);
  Result.Physical := SmallOf(Element, 1);
  Result.Width := SmallOf(Element, 2);
  Result.Scale := SmallOf(Element, 7);
  Kind := FieldOf(Element, 10);
  if Kind.Ids <> nil then
  begin
    Inner := Kind.Items[0];
    { the logical type is a union: exactly one field is set, and its number is
      the type }
    case Kind.Ids[0] of
      { text, enumeration, JSON and BSON }
      1, 4, 12, 13: Result.Logical := loText;
      5:
      begin
        Result.Logical := loDecimal;
        Result.Scale := SmallOf(Inner, 1);
      end;
      6: Result.Logical := loDate;
      { 7 is a time of day, 8 a point in time; field 2 names the unit }
      7, 8:
      begin
        Member := FieldOf(Inner, 2);
        if Length(Member.Ids) <> 1 then
          Damaged;
        { 1 milliseconds, 2 microseconds, 3 nanoseconds }
        if (Member.Ids[0] < 1) or (Member.Ids[0] > 3) then
          Damaged;
        if Kind.Ids[0] = 7 then
          SetTime(loTime, TArrowUnit(Member.Ids[0]))
        else
          SetTime(loTimestamp, TArrowUnit(Member.Ids[0]));
      end;
      10:
      begin
        Result.Logical := loInt;
        Result.Signed := IntOf(Inner, 2) = 1;
      end;
      11: Result.Logical := loNull;
      14: Result.Logical := loUuid;
      15: Result.Logical := loHalf;
    end;
  end
  { files from before the logical types only have the converted type }
  else if HasField(Element, 6) then
    case IntOf(Element, 6) of
      { text, enumeration, JSON and BSON again }
      0, 4, 19, 20: Result.Logical := loText;
      5: Result.Logical := loDecimal;
      6: Result.Logical := loDate;
      7: SetTime(loTime, auMilli);
      8: SetTime(loTime, auMicro);
      9: SetTime(loTimestamp, auMilli);
      10: SetTime(loTimestamp, auMicro);
      { 11 to 14 are without a sign, 15 to 18 with one }
      11..18:
      begin
        Result.Logical := loInt;
        Result.Signed := IntOf(Element, 6) >= 15;
      end;
      21: Result.Logical := loInterval;
    end;
  { types that do not go together come from a damaged file }
  if (Result.Physical < 0) or (Result.Physical > ptFixed) or
    (Result.Width < 0) or (Abs(Int64(Result.Scale)) > 1000) or
    ((Result.Logical in [loInt, loDate, loTime, loTimestamp]) and
    not (Result.Physical in [ptInt32, ptInt64])) or
    ((Result.Logical = loUuid) and ((Result.Physical <> ptFixed) or
    (Result.Width <> 16))) or
    ((Result.Logical = loHalf) and ((Result.Physical <> ptFixed) or
    (Result.Width <> 2))) or
    ((Result.Logical = loText) and (Result.Physical < ptBytes)) or
    ((Result.Logical = loDecimal) and
    not (Result.Physical in [ptInt32, ptInt64, ptBytes, ptFixed])) then
    Damaged;
end;

{ in their order in the file }
function ReadLeaves(const Schema: TNode): TLeaves;
var
  Leaves: TLeaves;
  Next: Integer;

  { the schema is a tree written as a flat list: each group says how many
    children follow. Level counts how many of the elements above may be
    missing }
  procedure Walk(const Path: string; Level, Depth: Integer;
    Repeated_: Boolean);
  var
    Element: TNode;
    Leaf: TLeaf;
    Name: string;
    I: Integer;
  begin
    if (Next > High(Schema.Items)) or (Depth > 100) then
      Damaged;
    Element := Schema.Items[Next];
    Inc(Next);
    Name := '';
    { the root is no part of a path }
    { the names of the groups are joined with points }
    if Depth > 0 then
    begin
      Name := FieldOf(Element, 4).Text;
      if Path <> '' then
        Name := Path + '.' + Name;
      { 0: always there }
      { 0 required, 1 optional, 2 repeated }
      if IntOf(Element, 3) <> 0 then
        Inc(Level);
      if IntOf(Element, 3) = 2 then
        Repeated_ := True;
    end;
    { without a physical type it is a group }
    if not HasField(Element, 1) then
    begin
      for I := 1 to SmallOf(Element, 5) do
        Walk(Name, Level, Depth + 1, Repeated_);
      Exit;
    end;
    Leaf := LogicalOf(Element);
    Leaf.Name := Name;
    Leaf.MaxLevel := Level;
    Leaf.Repeated_ := Repeated_;
    SetLength(Leaves, Length(Leaves) + 1);
    Leaves[High(Leaves)] := Leaf;
  end;

begin
  Leaves := nil;
  Next := 0;
  Walk('', 0, 0, False);
  { all elements must belong to the tree }
  if Next <> Length(Schema.Items) then
    Damaged;
  Result := Leaves;
end;

{ what pyarrow noted about the column with this path }
procedure AddArrowType(var Leaf: TLeaf; const Fields: array of TArrowField;
  const Path: string);
var
  I: Integer;
  Name: string;
begin
  for I := 0 to High(Fields) do
  begin
    Name := Path + Fields[I].Name;
    if Name = Leaf.Name then
    begin
      { a dictionary in Arrow is a category in a table }
      if Fields[I].IsDictionary and (Fields[I].Kind in [atString, atBinary])
        and (Leaf.Physical = ptBytes) then
      begin
        Leaf.IsCategory := True;
        Leaf.Ordered := Fields[I].Ordered;
      end;
      { Parquet has no durations, so pyarrow writes them as plain whole
        numbers }
      if (Fields[I].Kind = atDuration) and (Leaf.Physical = ptInt64) and
        (Leaf.Logical in [loNone, loInt]) then
      begin
        Leaf.Logical := loTime;
        Leaf.TimeUnit := Fields[I].TimeUnit;
      end;
      Exit;
    end;
    { deeper fields have the name of the group in front }
    if (Fields[I].Kind = atStruct) and not Fields[I].IsDictionary and
      Leaf.Name.StartsWith(Name + '.') then
      AddArrowType(Leaf, Fields[I].Children, Name + '.');
  end;
end;

{ ---- the encodings }

type
  TIntegers = array of LongInt;

  { what stands in a page, without the missing values; one of the three }
  TValues = record
    Ints: TTableIntData;
    Reals: TTableColumnData;
    Texts: TTableStringData;
    Count: Integer;
  end;

{ RLE: runs, and packed groups of numbers with Width bits }
{ the lowest bit of each head tells the two apart: 1 for packed groups, 0 for
  a run of one value }
function ReadRuns(var Page: TSource; Count, Width: Integer): TIntegers;
var
  Done, I, Bits: Integer;
  Head, Value, Mask, Store: QWord;
  Groups, Run, Size: Int64;
begin
  Result := nil;
  SetLength(Result, Count);
  if (Width < 0) or (Width > 32) then
    Damaged;
  { with a width of 0 all numbers are 0 and take no bytes }
  if Width = 0 then
    Exit;
  { numbers above MaxInt cannot be meant, since they are places in a list }
  Mask := (QWord(1) shl Width) - 1;
  if Mask > MaxInt then
    Mask := MaxInt;
  Done := 0;
  while Done < Count do
  begin
    Head := Page.Varint;
    { an empty run would never get any further }
    if (Head shr 1 = 0) or (Head shr 1 > MaxInt) then
      Damaged;
    Groups := Head shr 1;
    if Odd(Head) then
    begin
      { groups of eight; the last one may be cut }
      Run := Groups * 8;
      if Run > Count - Done then
        Run := Count - Done;
      Size := (Run * Width + 7) div 8;
      Page.Need(Size);
      { bits come in at the top of Store and leave at the bottom }
      Store := 0;
      Bits := 0;
      for I := 1 to Run do
      begin
        while Bits < Width do
        begin
          Store := Store or (QWord(Page.Data[Page.Pos]) shl Bits);
          Inc(Page.Pos);
          Inc(Bits, 8);
        end;
        Result[Done] := Store and Mask;
        Inc(Done);
        Store := Store shr Width;
        Dec(Bits, Width);
      end;
      { writers fill up the last group; some leave the filling out at the end
        of the page }
      { the rest of the groups }
      Size := Groups * Width - Size;
      if Size > Page.Stop - Page.Pos then
        Size := Page.Stop - Page.Pos;
      Inc(Page.Pos, Size);
    end
    else
    begin
      { the value of a run takes whole bytes, low byte first }
      Value := 0;
      for I := 0 to (Width + 7) div 8 - 1 do
        Value := Value or (QWord(Page.NextByte) shl (8 * I));
      if Value > Mask then
        Damaged;
      Run := Groups;
      if Run > Count - Done then
        Run := Count - Done;
      for I := Done to Done + Run - 1 do
        Result[I] := Value;
      Inc(Done, Run);
    end;
  end;
end;

{ DELTA_BINARY_PACKED; sums go around at 64 bits, as the format wants }
{$push}{$Q-}{$R-}
function ReadDeltas(var Page: TSource; Count: Integer): TTableIntData;
var
  Block, Parts, Total, PartSize, Value: QWord;
  Widths: TByteArray;
  Done, P, I, Got, Width: Integer;
  Least, Last, Bit, Size: Int64;
begin
  { the head: values in a block, parts of a block, values in all, and the
    first value }
  Result := nil;
  Block := Page.Varint;
  Parts := Page.Varint;
  Total := Page.Varint;
  Last := Page.Zigzag;
  if (Total <> QWord(Count)) or (Parts = 0) or (Parts > 65536) or
    (Block = 0) or (Block > MaxInt) or (Block mod Parts <> 0) then
    Damaged;
  SetLength(Result, Count);
  if Count = 0 then
    Exit;
  { each part has its own width in bits, which suits differences of changing
    size }
  PartSize := Block div Parts;
  Result[0] := Last;
  Done := 1;
  while Done < Count do
  begin
    { the least difference of the block, which was taken off all others }
    Least := Page.Zigzag;
    Page.Need(Parts);
    Widths := Copy(Page.Data, Page.Pos, Parts);
    Inc(Page.Pos, Parts);
    for P := 0 to High(Widths) do
    begin
      if Done >= Count then
        Break;
      { widths and packed differences, part by part }
      Width := Widths[P];
      if Width > 64 then
        Damaged;
      Size := (Int64(PartSize) * Width + 7) div 8;
      Page.Need(Size);
      { a place counted in bits }
      Bit := 8 * Page.Pos;
      for I := 1 to PartSize do
      begin
        if Done >= Count then
          Break;
        Value := 0;
        Got := 0;
        while Got < Width do
        begin
          { all that this byte still has }
          Value := Value or
            (QWord(Page.Data[Bit shr 3] shr (Bit and 7)) shl Got);
          Inc(Got, 8 - (Bit and 7));
          Inc(Bit, 8 - (Bit and 7));
        end;
        { the last byte may hold bits of the next number, so the place goes
          back }
        Dec(Bit, Got - Width);
        if Width < 64 then
          Value := Value and ((QWord(1) shl Width) - 1);
        { the value before, plus the least difference, plus what is on top of
          it }
        Last := Last + Least + Int64(Value);
        Result[Done] := Last;
        Inc(Done);
      end;
      Inc(Page.Pos, Size);
    end;
  end;
end;
{$pop}

{ bytes of one value in the plain encoding; 0 if they differ or are bits }
function SizeOfType(const Leaf: TLeaf): Integer;
begin
  case Leaf.Physical of
    ptInt32, ptFloat: Result := 4;
    ptInt64, ptDouble: Result := 8;
    ptInt96: Result := 12;
    ptFixed: Result := Leaf.Width;
  else
    Result := 0;
  end;
end;

{ makes room in the one of the three arrays that fits the type }
procedure SetSize(var V: TValues; const Leaf: TLeaf; Count: Integer);
begin
  V.Count := Count;
  case Leaf.Physical of
    ptFloat, ptDouble: SetLength(V.Reals, Count);
    ptBytes, ptFixed: SetLength(V.Texts, Count);
  else
    SetLength(V.Ints, Count);
  end;
end;

{ the old way to write a point in time: 8 bytes for the time of day, 4 for the
  day }
{ nanoseconds of a day, and its Julian number }
function Int96Micros(const Data: TByteArray; Pos: Int64): Int64;
var
  Rest: Int64;
begin
  { the day 2440588 is 1970-01-01 }
  Result := Arrow.ArrowMicros((Int64(PLongWord(@Data[Pos + 8])^) - 2440588)
    * 86400, auSecond);
  Rest := Arrow.ArrowMicros(PInt64(@Data[Pos])^, auNano);
  { the sum may leave the range of Int64 in a damaged file }
  if ((Rest > 0) and (Result > High(Int64) - Rest)) or
    ((Rest < 0) and (Result < Low(Int64) - Rest)) then
    Damaged;
  Inc(Result, Rest);
end;

{ the plain encoding: one value after the other, low byte first }
procedure ReadPlain(var Page: TSource; const Leaf: TLeaf; Count: Integer;
  var V: TValues);
var
  I: Integer;
  At: Int64;
  S: Single;
begin
  { the size is known before the room is made }
  if Leaf.Physical = ptBoolean then
    Page.Need((Int64(Count) + 7) div 8)
  else if Leaf.Physical = ptBytes then
    Page.Need(4 * Int64(Count))
  else
    Page.Need(Int64(Count) * SizeOfType(Leaf));
  SetSize(V, Leaf, Count);
  if Count = 0 then
    Exit;
  At := Page.Pos;
  case Leaf.Physical of
    ptBoolean:
      for I := 0 to Count - 1 do
        { one bit each, the lowest first }
        V.Ints[I] := (Page.Data[At + I shr 3] shr (I and 7)) and 1;
    ptInt32:
      for I := 0 to Count - 1 do
        V.Ints[I] := PLongInt(@Page.Data[At + 4 * Int64(I)])^;
    ptInt64: Move(Page.Data[At], V.Ints[0], 8 * Int64(Count));
    ptInt96:
      for I := 0 to Count - 1 do
        V.Ints[I] := Int96Micros(Page.Data, At + 12 * Int64(I));
    ptFloat:
      for I := 0 to Count - 1 do
        { all bits of the exponent and one more: no number }
        if PLongWord(@Page.Data[At + 4 * Int64(I)])^ and $7FFFFFFF >
          $7F800000 then
          V.Reals[I] := Tables.TableNaN
        else
        begin
          S := PSingle(@Page.Data[At + 4 * Int64(I)])^;
          V.Reals[I] := S;
        end;
    ptDouble: Move(Page.Data[At], V.Reals[0], 8 * Int64(Count));
    ptFixed:
      for I := 0 to Count - 1 do
        V.Texts[I] := Page.Text(Leaf.Width);
    ptBytes:
      for I := 0 to Count - 1 do
      begin
        { four bytes of length and then the text }
        Page.Need(4);
        Inc(Page.Pos, 4);
        V.Texts[I] := Page.Text(PLongWord(@Page.Data[Page.Pos - 4])^);
      end;
  end;
end;

{ BYTE_STREAM_SPLIT: all first bytes, then all second ones, and so on }
procedure ReadSplit(var Page: TSource; const Leaf: TLeaf; Count: Integer;
  var V: TValues);
var
  Size, I, K: Integer;
  Joined: TSource;
begin
  Size := SizeOfType(Leaf);
  if (Size = 0) or (Leaf.Physical = ptInt96) then
    Damaged;
  Page.Need(Int64(Count) * Size);
  Joined.Data := nil;
  { puts the bytes of each value together again, and the rest is as for plain
    values }
  SetLength(Joined.Data, Int64(Count) * Size);
  for K := 0 to Size - 1 do
    for I := 0 to Count - 1 do
      Joined.Data[Int64(I) * Size + K] :=
        Page.Data[Page.Pos + Int64(K) * Count + I];
  Joined.Pos := 0;
  Joined.Stop := Length(Joined.Data);
  ReadPlain(Joined, Leaf, Count, V);
end;

{ DELTA_LENGTH_BYTE_ARRAY, and DELTA_BYTE_ARRAY, where the start of a text is
  that of the one before }
procedure ReadDeltaTexts(var Page: TSource; const Leaf: TLeaf;
  Count: Integer; WithStart: Boolean; var V: TValues);
var
  Same, Sizes: TTableIntData;
  I: Integer;
begin
  if Leaf.Physical < ptBytes then
    Damaged;
  Same := nil;
  if WithStart then
    { how many bytes are taken over from the text before }
    Same := ReadDeltas(Page, Count);
  Sizes := ReadDeltas(Page, Count);
  SetSize(V, Leaf, Count);
  for I := 0 to Count - 1 do
  begin
    V.Texts[I] := Page.Text(Sizes[I]);
    if WithStart and (Same[I] <> 0) then
    begin
      if (I = 0) or (Same[I] < 0) or (Same[I] > Length(V.Texts[I - 1])) then
        Damaged;
      { the start of the text before, and what is new }
      V.Texts[I] := Copy(V.Texts[I - 1], 1, Same[I]) + V.Texts[I];
    end;
    if (Leaf.Physical = ptFixed) and (Length(V.Texts[I]) <> Leaf.Width) then
      Damaged;
  end;
end;

{ ---- a file }

type
  TReader = class
  private
    FData: TByteArray;
    FMeta: TNode;
    FLeaves: TLeaves;
    FRows: Integer;
    { of the column at hand }
    FLeaf: TLeaf;
    FCodec: Integer;
    { the categories so far, and their numbers }
    FMap: THashMap;
    FCategories: TTableStringData;
    FCategoryCount: Integer;
    { the values of the dictionary, and for a category their numbers }
    FDictionary: TValues;
    FHasDictionary: Boolean;
    FNumbers: TIntegers;
    FColumn: TTableColumn;
    procedure AddSchema(const Text: string);
    function Unpacked(First, Count, Size: Int64): TByteArray;
    function NumberOf(const Text: string): Integer;
    procedure MakeColumn;
    procedure StoreText(Row: Integer; const Text: string);
    procedure StoreInt(Row: Integer; Number: Int64);
    procedure Store(const V: TValues; const Codes: TIntegers;
      const Levels: TIntegers; First, Count: Integer);
    procedure ReadPage(const Head: TNode; First, Size: Int64;
      Start, Count: Integer);
    procedure ReadChunk(const Chunk: TNode; Start, Rows: Integer);
  public
    constructor Create(const Data: TByteArray);
    function ReadColumn(Index: Integer): TTableColumn;
    function ReadTable(const Columns: array of string): TTable;
    function Info: TParquetInfo;
  end;

{ reads the metadata at the end of the file: their size stands in front of the
  last mark }
constructor TReader.Create(const Data: TByteArray);
var
  Source: TSource;
  I, K, Size, N: Integer;
  Tail: string;
  Pairs, Groups, Chunks: TNode;
  Total, Rows: Int64;
begin
  inherited Create;
  FData := Data;
  N := Length(Data);
  { two marks, a size, and nothing else }
  if N < 12 then
    Damaged;
  Tail := '';
  for I := N - 4 to N - 1 do
    Tail := Tail + Chr(Data[I]);
  if Tail = 'PARE' then
    Error('Encrypted Parquet files are not supported');
  Size := PLongInt(@Data[N - 8])^;
  if (Tail <> cMagic) or (Size < 0) or (Size > N - 12) then
    Damaged;
  Source.Data := Data;
  Source.Pos := N - 8 - Size;
  Source.Stop := N - 8;
  FMeta := Source.Struct;
  { field 2 is the schema, 3 the number of rows, 4 the groups of rows, 5 pairs
    of key and value, 6 who wrote it }
  FLeaves := ReadLeaves(FieldOf(FMeta, 2));

  { the rows of all groups, and as many values in every column }
  Groups := FieldOf(FMeta, 4);
  Total := 0;
  for I := 0 to High(Groups.Items) do
  begin
    Rows := IntOf(Groups.Items[I], 3);
    if (Rows < 0) or (Rows > MaxInt) then
      Damaged;
    Inc(Total, Rows);
    { each group has one chunk for each column, in the order of the schema }
    Chunks := FieldOf(Groups.Items[I], 1);
    if Length(Chunks.Items) <> Length(FLeaves) then
      Damaged;
    for K := 0 to High(FLeaves) do
      { a column that is repeated has another number of values than rows }
      if not FLeaves[K].Repeated_ and
        (IntOf(FieldOf(Chunks.Items[K], 3), 5) <> Rows) then
        Damaged;
  end;
  { a limit that keeps the sizes of the arrays within Integer }
  if (Total <> IntOf(FMeta, 3)) or (Total > MaxInt div 16) then
    Damaged;
  FRows := Total;

  Pairs := FieldOf(FMeta, 5);
  for I := 0 to High(Pairs.Items) do
    if FieldOf(Pairs.Items[I], 1).Text = cArrowKey then
      AddSchema(FieldOf(Pairs.Items[I], 2).Text);
end;

{ the extra schema of pyarrow, in Base64 }
procedure TReader.AddSchema(const Text: string);
var
  Fields: TArrowFields;
  I: Integer;
begin
  Fields := nil;
  try
    Fields := Arrow.ArrowSchemaOf(Base64X.B64Decode(Text));
  except
    { the file can be read without it }
    on Exception do
      Exit;
  end;
  for I := 0 to High(FLeaves) do
    AddArrowType(FLeaves[I], Fields, '');
end;

{ what the file says about itself, without reading any values }
function TReader.Info: TParquetInfo;
var
  I: Integer;
  Pairs, Groups, Chunk: TNode;
  Codec: Int64;
begin
  Result := Default(TParquetInfo);
  Result.RowCount := FRows;
  Result.CreatedBy := FieldOf(FMeta, 6).Text;
  Groups := FieldOf(FMeta, 4);
  Result.RowGroups := Length(Groups.Items);
  SetLength(Result.Columns, Length(FLeaves));
  for I := 0 to High(FLeaves) do
  begin
    Result.Columns[I].Name := FLeaves[I].Name;
    Result.Columns[I].PhysicalType := cTypes[FLeaves[I].Physical];
    Result.Columns[I].Repeated_ := FLeaves[I].Repeated_;
    { the first group stands for all; writers use one compression for a column
      }
    if Groups.Items <> nil then
    begin
      Chunk := FieldOf(Groups.Items[0], 1).Items[I];
      Codec := IntOf(FieldOf(Chunk, 3), 4);
      if (Codec >= 0) and (Codec <= High(cCodecs)) then
        Result.Columns[I].Compression := cCodecs[Codec];
    end;
  end;
  Pairs := FieldOf(FMeta, 5);
  SetLength(Result.Keys, Length(Pairs.Items));
  SetLength(Result.Values, Length(Pairs.Items));
  for I := 0 to High(Pairs.Items) do
  begin
    Result.Keys[I] := FieldOf(Pairs.Items[I], 1).Text;
    Result.Values[I] := FieldOf(Pairs.Items[I], 2).Text;
  end;
end;

{ LZ4 blocks as Hadoop writes them: before each one its two sizes, with the
  high byte first }
function UnpackHadoop(const Data: TByteArray; Size: Int64): TByteArray;
var
  Pos, Done, Whole, Small: Int64;
  Part: TByteArray;

  { four bytes, high byte first }
  function Take: Int64;
  begin
    if Pos + 4 > Length(Data) then
      Damaged;
    Result := (Int64(Data[Pos]) shl 24) or (Data[Pos + 1] shl 16) or
      (Data[Pos + 2] shl 8) or Data[Pos + 3];
    Inc(Pos, 4);
  end;

begin
  Result := nil;
  SetLength(Result, Size);
  Pos := 0;
  Done := 0;
  while Pos < Length(Data) do
  begin
    { the size after and the size before decompression }
    Whole := Take;
    Small := Take;
    if (Small > Length(Data) - Pos) or (Whole > Size - Done) then
      Damaged;
    Part := Lz4X.Lz4DecompressBlock(Copy(Data, Pos, Small), Whole);
    if Length(Part) <> Whole then
      Damaged;
    if Whole > 0 then
      Move(Part[0], Result[Done], Whole);
    Inc(Done, Whole);
    Inc(Pos, Small);
  end;
  if Done <> Size then
    Damaged;
end;

{ Size: what the file says about the bytes after decompression }
function TReader.Unpacked(First, Count, Size: Int64): TByteArray;
var
  Pressed: TByteArray;
  Problem: string;
  Room: Int64;
begin
  if (Count < 0) or (Size < 0) or (Size > MaxInt) or
    (Count > Length(FData) - First) then
    Damaged;
  Result := Copy(FData, First, Count);
  if Count > 0 then
    { the numbers of the compressions in the format }
    case FCodec of
      0: ;
      1:
      begin
        if SnappyX.SnappyLength(Result) <> Size then
          Damaged;
        Result := SnappyX.SnappyDecompress(Result);
      end;
      2: Result := GzipX.GzipDecompressBytes(Result);
      4:
      begin
        { how much to begin with; the file can promise anything }
        Room := 1000 * Count;
        if Room > Size then
          Room := Size;
        Pressed := Result;
        if not BrotliDecoder.DecompressAll(Pressed, Result, Room) then
          Damaged;
      end;
      6:
      begin
        Pressed := Result;
        Result := ZstdDecoder.DecompressFrames(Pressed, Problem);
        if Problem <> '' then
          Damaged;
      end;
      5, 7:
      begin
        { one byte of LZ4 never gives more than 255, so a larger size is a lie
          }
        if Size > 255 * Count then
          Damaged;
        { 7 is a plain block; 5 is the older number, which Hadoop used for
          blocks with sizes in front }
        if FCodec = 7 then
          Result := Lz4X.Lz4DecompressBlock(Result, Size)
        else
          { some writers left the sizes out }
          try
            Result := UnpackHadoop(Result, Size);
          except
            on Exception do
              Result := Lz4X.Lz4DecompressBlock(Result, Size);
          end;
      end;
    else
      if (FCodec < 0) or (FCodec > High(cCodecs)) then
        Damaged;
      Error('Parquet files compressed with ' + cCodecs[FCodec] +
        ' are not supported');
    end;
  { whatever the compression, the size has to be the one that was promised }
  if Length(Result) <> Size then
    Damaged;
end;

{ the number of a category; a new text gets the next one }
function TReader.NumberOf(const Text: string): Integer;
var
  Place: Double;
begin
  if HashMap.HashMapGetString(FMap, Text, Place) then
    Exit(Round(Place));
  Result := FCategoryCount;
  HashMap.HashMapPutString(FMap, Text, Result);
  if Result = Length(FCategories) then
    SetLength(FCategories, 2 * Result + 16);
  FCategories[Result] := Text;
  Inc(FCategoryCount);
end;

{ the column with all values missing }
procedure TReader.MakeColumn;
var
  I: Integer;
begin
  FColumn := Default(TTableColumn);
  FColumn.Name := FLeaf.Name;
  FColumn.Ordered := FLeaf.Ordered;
  FColumn.Kind := tckString;
  { the kind of the column follows from what its values mean, and only without
    that from their physical type }
  if FLeaf.IsCategory then
    FColumn.Kind := tckCategory
  else
    case FLeaf.Logical of
      loDecimal, loHalf: FColumn.Kind := tckFloat;
      loDate, loTimestamp: FColumn.Kind := tckDate;
      loTime: FColumn.Kind := tckDuration;
      loNull: ;
    else
      case FLeaf.Physical of
        ptBoolean: FColumn.Kind := tckBool;
        ptInt32, ptInt64: FColumn.Kind := tckInt;
        ptInt96: FColumn.Kind := tckDate;
        ptFloat, ptDouble: FColumn.Kind := tckFloat;
      end;
    end;
  case FColumn.Kind of
    tckFloat:
    begin
      SetLength(FColumn.Data, FRows);
      for I := 0 to FRows - 1 do
        FColumn.Data[I] := Tables.TableNaN;
    end;
    tckString:
    begin
      SetLength(FColumn.Text, FRows);
      SetLength(FColumn.Null, FRows);
      for I := 0 to FRows - 1 do
        FColumn.Null[I] := True;
    end;
  else
    SetLength(FColumn.Ints, FRows);
    for I := 0 to FRows - 1 do
      FColumn.Ints[I] := cTableMissing;
  end;
end;

{ the 16 bytes in the usual groups of 8, 4, 4, 4 and 12 digits }
function UuidText(const Bytes: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(Bytes) do
  begin
    if I in [5, 7, 9, 11] then
      Result := Result + '-';
    Result := Result + LowerCase(IntToHex(Ord(Bytes[I]), 2));
  end;
end;

{ puts a text or raw bytes into the column, by what they mean }
procedure TReader.StoreText(Row: Integer; const Text: string);
var
  Bytes: TByteArray;
begin
  case FLeaf.Logical of
    loNull: ;
    loDecimal, loHalf:
    begin
      if (Length(Text) = 0) or (Length(Text) > 64) then
        Damaged;
      Bytes := nil;
      SetLength(Bytes, Length(Text));
      Move(Text[1], Bytes[0], Length(Text));
      { a real number of 16 bits, low byte first }
      if FLeaf.Logical = loHalf then
        FColumn.Data[Row] := Arrow.ArrowHalf(Bytes[0] or (Bytes[1] shl 8))
      else
        { a decimal number as whole number with the high byte first }
        FColumn.Data[Row] := Arrow.ArrowDecimal(Bytes, 0, Length(Bytes),
          FLeaf.Scale, True);
    end;
  else
    FColumn.Null[Row] := False;
    if FLeaf.Logical = loUuid then
      FColumn.Text[Row] := UuidText(Text)
    else
      FColumn.Text[Row] := Text;
  end;
end;

{ puts a whole number into the column, by what it means }
procedure TReader.StoreInt(Row: Integer; Number: Int64);
var
  Bytes: TByteArray;
begin
  case FLeaf.Logical of
    loNull: Exit;
    loInt:
      { the file has the bits; without a sign they mean something else }
      if not FLeaf.Signed then
        if FLeaf.Physical = ptInt32 then
          Number := Number and $FFFFFFFF
        else if Number < 0 then
          Error('A number in ' + FLeaf.Name + ' does not fit into 63 bits');
    loDate:
    begin
      if (Number > MaxInt) or (Number < Low(LongInt)) then
        Damaged;
      { days since 1970 }
      Number := Arrow.ArrowMicros(Number * 86400, auSecond);
    end;
    loTime, loTimestamp:
      if Number <> cTableMissing then
        Number := Arrow.ArrowMicros(Number, FLeaf.TimeUnit);
    { a decimal number that fits into 4 or 8 bytes }
    loDecimal:
    begin
      Bytes := nil;
      SetLength(Bytes, 8);
      Move(Number, Bytes[0], 8);
      FColumn.Data[Row] := Arrow.ArrowDecimal(Bytes, 0, 8, FLeaf.Scale,
        False);
      Exit;
    end;
  end;
  FColumn.Ints[Row] := Number;
end;

{ Codes: places in the dictionary, or nil when V has the values of the page.
  Levels: nil when no value is missing. }
{ spreads the values over the rows: a row whose level is below the highest is
  missing and has no value in the page }
procedure TReader.Store(const V: TValues; const Codes: TIntegers;
  const Levels: TIntegers; First, Count: Integer);
var
  I, Row, Next: Integer;
begin
  Next := 0;
  for Row := First to First + Count - 1 do
  begin
    if (Levels <> nil) and (Levels[Row - First] <> FLeaf.MaxLevel) then
      Continue;
    I := Next;
    Inc(Next);
    { with a dictionary the page only has places in it }
    if Codes <> nil then
      I := Codes[I];
    if I >= V.Count then
      Damaged;
    if FLeaf.IsCategory then
      if Codes <> nil then
        { the numbers of the dictionary were turned into those of the whole
          column }
        FColumn.Ints[Row] := FNumbers[I]
      else
        FColumn.Ints[Row] := NumberOf(V.Texts[I])
    else
      case FLeaf.Physical of
        ptFloat, ptDouble:
          if FLeaf.Logical <> loNull then
            FColumn.Data[Row] := V.Reals[I];
        ptBytes, ptFixed: StoreText(Row, V.Texts[I]);
      else
        StoreInt(Row, V.Ints[I]);
      end;
  end;
end;

{ reads one page of values. First and Size are its bytes in the file, Start
  and Count its rows in the column }
procedure TReader.ReadPage(const Head: TNode; First, Size: Int64;
  Start, Count: Integer);
var
  Inner: TNode;
  Page: TSource;
  Levels, Codes: TIntegers;
  V: TValues;
  Encoding, Present, I, Width: Integer;
  LevelSize, OtherSize, Whole: Int64;

  procedure TakeLevels(Bytes: Int64);
  begin
    Page.Need(Bytes);
    Page.Stop := Page.Pos + Bytes;
    Levels := ReadRuns(Page, Count, Width);
  end;

begin
  { the size after decompression }
  Whole := IntOf(Head, 2);
  Levels := nil;
  V := Default(TValues);
  Width := 0;
  { the bits that a level needs }
  while FLeaf.MaxLevel shr Width > 0 do
    Inc(Width);
  if IntOf(Head, 1) = 3 then
  begin
    { version 2: the levels stand before the part that is compressed }
    Inner := FieldOf(Head, 8);
    Encoding := SmallOf(Inner, 4);
    LevelSize := SmallOf(Inner, 5);
    { levels of repetition come first; tables have none, so they are passed
      over }
    OtherSize := SmallOf(Inner, 6);
    if (LevelSize < 0) or (OtherSize < 0) or
      (LevelSize + OtherSize > Size) or (LevelSize + OtherSize > Whole) then
      Damaged;
    Page.Data := FData;
    Page.Pos := First + OtherSize;
    Page.Stop := First + Size;
    if FLeaf.MaxLevel > 0 then
      TakeLevels(LevelSize);
    Inc(LevelSize, OtherSize);
    { the writer may say that this page is not compressed }
    if IntOf(Inner, 7, 1) = 1 then
      Page.Data := Unpacked(First + LevelSize, Size - LevelSize,
        Whole - LevelSize)
    else
      Page.Data := Copy(FData, First + LevelSize, Size - LevelSize);
    Page.Pos := 0;
  end
  else
  begin
    Inner := FieldOf(Head, 5);
    { in version 1 levels and values are compressed together, and the size of
      the levels stands in front of them }
    Encoding := SmallOf(Inner, 2);
    Page.Data := Unpacked(First, Size, Whole);
    Page.Pos := 0;
    Page.Stop := Length(Page.Data);
    if FLeaf.MaxLevel > 0 then
    begin
      if IntOf(Inner, 3) <> 3 then
        Error('Bit-packed levels are not supported');
      Page.Need(4);
      LevelSize := PLongWord(@Page.Data[0])^;
      Page.Pos := 4;
      TakeLevels(LevelSize);
      Page.Pos := 4 + LevelSize;
    end;
  end;
  Page.Stop := Length(Page.Data);
  { how many values the page really has }
  Present := Count;
  if Levels <> nil then
  begin
    Present := 0;
    for I := 0 to Count - 1 do
      if Levels[I] = FLeaf.MaxLevel then
        Inc(Present);
  end;
  if Present = 0 then
    Exit;

  { the numbers of the encodings in the format }
  case Encoding of
    0: ReadPlain(Page, FLeaf, Present, V);
    { 2 is the old number for places in a dictionary, 8 the new one }
    2, 8:
    begin
      if not FHasDictionary then
        Damaged;
      { the width of the places is the first byte }
      Width := Page.NextByte;
      Codes := ReadRuns(Page, Present, Width);
      Store(FDictionary, Codes, Levels, Start, Count);
      Exit;
    end;
    { truth values as runs, with their size in front }
    3:
    begin
      if FLeaf.Physical <> ptBoolean then
        Damaged;
      Page.Need(4);
      Inc(Page.Pos, 4);
      Codes := ReadRuns(Page, Present, 1);
      SetSize(V, FLeaf, Present);
      for I := 0 to Present - 1 do
        V.Ints[I] := Codes[I];
    end;
    { differences, which writers use for sorted numbers such as times }
    5:
    begin
      if not (FLeaf.Physical in [ptInt32, ptInt64]) then
        Damaged;
      V.Ints := ReadDeltas(Page, Present);
      V.Count := Present;
      if FLeaf.Physical = ptInt32 then
        for I := 0 to Present - 1 do
          { of 32 bits, with the sign put back }
          V.Ints[I] := LongInt(V.Ints[I] and $FFFFFFFF);
    end;
    6, 7: ReadDeltaTexts(Page, FLeaf, Present, Encoding = 7, V);
    9: ReadSplit(Page, FLeaf, Present, V);
  else
    Error('An encoding that is not supported: ' + IntToStr(Encoding));
  end;
  { Codes is nil: the values themselves are in the page }
  Store(V, nil, Levels, Start, Count);
end;

{ reads one column of one group of rows: perhaps a dictionary, and then pages
  until there are enough rows }
procedure TReader.ReadChunk(const Chunk: TNode; Start, Rows: Integer);
var
  Meta, Head: TNode;
  Source, Page: TSource;
  Size, Count: Int64;
  Done, I, Kind: Integer;
begin
  if FieldOf(Chunk, 1).Text <> '' then
    Error('The columns are in other files');
  Meta := FieldOf(Chunk, 3);
  FCodec := SmallOf(Meta, 4);
  FHasDictionary := False;
  FDictionary := Default(TValues);
  Source.Data := FData;
  { 9 is where the values begin, 11 where the dictionary does; it is in front
    if there is one }
  Source.Pos := IntOf(Meta, 9);
  Size := IntOf(Meta, 11);
  if (Size > 0) and (Size < Source.Pos) then
    Source.Pos := Size;
  Source.Stop := Length(FData);
  { the first four bytes are the mark }
  if (Rows > 0) and (Source.Pos < 4) then
    Damaged;
  Done := 0;
  while Done < Rows do
  begin
    Head := Source.Struct;
    Kind := SmallOf(Head, 1);
    Size := IntOf(Head, 3);
    Source.Need(Size);
    { 0 and 3 are pages with values, 1 an index, 2 a dictionary }
    case Kind of
      0, 3:
      begin
        { the head of such a page is field 5 in version 1 and field 8 in
          version 2 }
        Count := IntOf(FieldOf(Head, 5 + Kind), 1);
        if (Count < 0) or (Count > Rows - Done) then
          Damaged;
        ReadPage(Head, Source.Pos, Size, Start + Done, Count);
        Inc(Done, Count);
      end;
      1: ;
      2:
      begin
        Count := IntOf(FieldOf(Head, 7), 1);
        Page.Data := Unpacked(Source.Pos, Size, IntOf(Head, 2));
        Page.Pos := 0;
        Page.Stop := Length(Page.Data);
        { the smallest values have one bit }
        if (Count < 0) or (Count > 8 * Page.Stop) then
          Damaged;
        ReadPlain(Page, FLeaf, Count, FDictionary);
        FHasDictionary := True;
        if FLeaf.IsCategory then
        begin
          SetLength(FNumbers, Count);
          for I := 0 to Count - 1 do
            { a category has one list for the whole column, but the file one
              for each group }
            FNumbers[I] := NumberOf(FDictionary.Texts[I]);
        end;
      end;
    else
      Damaged;
    end;
    Inc(Source.Pos, Size);
  end;
end;

{ one column over all groups of rows }
function TReader.ReadColumn(Index: Integer): TTableColumn;
var
  Groups: TNode;
  I, Start, Rows: Integer;
  Missing: Boolean;
begin
  FLeaf := FLeaves[Index];
  { lists have several values in a row }
  if FLeaf.Repeated_ then
    Error(Format('The column %s is repeated, which a table cannot hold;' +
      ' name the columns you want', [FLeaf.Name]));
  if FLeaf.Logical = loInterval then
    Error(Format('The column %s holds intervals of months, which a table' +
      ' cannot hold; name the columns you want', [FLeaf.Name]));
  { the categories start anew for each column }
  FMap := Default(THashMap);
  HashMap.HashMapInit(FMap);
  FCategories := nil;
  FCategoryCount := 0;
  MakeColumn;
  Groups := FieldOf(FMeta, 4);
  Start := 0;
  for I := 0 to High(Groups.Items) do
  begin
    Rows := IntOf(Groups.Items[I], 3);
    ReadChunk(FieldOf(Groups.Items[I], 1).Items[Index], Start, Rows);
    Inc(Start, Rows);
  end;
  Result := FColumn;
  FColumn := Default(TTableColumn);
  if FLeaf.IsCategory then
    Result.Categories := Copy(FCategories, 0, FCategoryCount);
  if Result.Kind = tckString then
  begin
    { no mask when nothing is missing }
    Missing := False;
    for I := 0 to High(Result.Null) do
      Missing := Missing or Result.Null[I];
    if not Missing then
      Result.Null := nil;
  end;
end;

{ the columns that were asked for, in that order; a group stands for all in it
  }
function TReader.ReadTable(const Columns: array of string): TTable;
var
  I, K, N, Before: Integer;
begin
  Result := Tables.TableCreate;
  Result.RowCount := FRows;
  if Length(Columns) = 0 then
  begin
    SetLength(Result.Columns, Length(FLeaves));
    for I := 0 to High(FLeaves) do
      Result.Columns[I] := ReadColumn(I);
    Exit;
  end;
  N := 0;
  for K := 0 to High(Columns) do
  begin
    Before := N;
    for I := 0 to High(FLeaves) do
      if (FLeaves[I].Name = Columns[K]) or
        FLeaves[I].Name.StartsWith(Columns[K] + '.') then
      begin
        SetLength(Result.Columns, N + 1);
        Result.Columns[N] := ReadColumn(I);
        Inc(N);
      end;
    if N = Before then
      Error('There is no column ' + Columns[K]);
  end;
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

{ reads all columns, or those that are named }
function ReadParquetBytes(const Data: TByteArray;
  const Columns: array of string): TTable;
var
  Reader: TReader;
begin
  Reader := nil;
  Result := Default(TTable);
  try
    try
      Reader := TReader.Create(Data);
      Result := Reader.ReadTable(Columns);
    { one kind of exception for everything that can be wrong with the file }
    except
      on E: Exception do
        { of the units for the compressions, and of Arrow for a time that is
          too far away }
        if (E is ESnappyError) or (E is ELz4Error) or
          (E is EBadGzipFile) or (E is EZlibError) or (E is EPyEOFError) then
          Damaged
        else if E is EArrowError then
          Error(E.Message)
        else
          raise;
    end;
  finally
    Reader.Free;
  end;
end;

function ReadParquet(const FileName: string; const Columns: array of string):
  TTable;
begin
  Result := ReadParquetBytes(LoadFile(FileName), Columns);
end;

function ReadParquet(const FileName: string): TTable;
begin
  Result := ReadParquetBytes(LoadFile(FileName), []);
end;

function ParquetInfoOf(const Data: TByteArray): TParquetInfo;
var
  Reader: TReader;
begin
  Reader := TReader.Create(Data);
  try
    Result := Reader.Info;
  finally
    Reader.Free;
  end;
end;

function ReadParquetInfo(const FileName: string): TParquetInfo;
begin
  Result := ParquetInfoOf(LoadFile(FileName));
end;

{ ---- writing }

type
  { bytes that grow, with the compact protocol of Thrift }
  TOutput = class
  private
    FData: TByteArray;
    FSize: Int64;
    { the number of the last field, for each struct that is open }
    FLast: array of Integer;
  public
    procedure PutByte(B: Byte);
    procedure PutBytes(Bytes: Pointer; Count: Int64);
    procedure PutLong(V: LongWord);
    procedure PutText(const S: string);
    procedure Varint(V: QWord);
    procedure Zigzag(V: Int64);
    procedure Open;
    procedure Close;
    procedure Field(Id, Kind: Integer);
    procedure Int(Id: Integer; V: Int64; Kind: Integer = tkInt32);
    procedure Bool(Id: Integer; V: Boolean);
    procedure Item(const S: string);
    procedure Text(Id: Integer; const S: string);
    procedure List(Id, Count, Kind: Integer);
    { a struct in a field }
    procedure Inner(Id: Integer);
    function Take: TByteArray;
  end;

  TChunkPlace = record
    First, DictionaryAt, DataAt: Int64;
    Plain, Small: Int64;
    Count: Integer;
  end;

{ room grows by doubling }
procedure TOutput.PutBytes(Bytes: Pointer; Count: Int64);
begin
  if FSize + Count > Length(FData) then
    SetLength(FData, 2 * Int64(Length(FData)) + Count + 256);
  if Count > 0 then
    Move(Bytes^, FData[FSize], Count);
  Inc(FSize, Count);
end;

procedure TOutput.PutByte(B: Byte);
begin
  PutBytes(@B, 1);
end;

{ four bytes, low byte first, as in memory }
procedure TOutput.PutLong(V: LongWord);
begin
  PutBytes(@V, 4);
end;

{ a text in the plain encoding: length, then bytes }
procedure TOutput.PutText(const S: string);
begin
  PutLong(Length(S));
  PutBytes(Pointer(S), Length(S));
end;

procedure TOutput.Varint(V: QWord);
begin
  while V >= $80 do
  begin
    PutByte((V and $7F) or $80);
    V := V shr 7;
  end;
  PutByte(V);
end;

procedure TOutput.Zigzag(V: Int64);
begin
  if V >= 0 then
    Varint(QWord(V) shl 1)
  else
    Varint((QWord(not V) shl 1) or 1);
end;

{ opens a struct: the distances between its fields count from 0 }
procedure TOutput.Open;
begin
  SetLength(FLast, Length(FLast) + 1);
  FLast[High(FLast)] := 0;
end;

procedure TOutput.Close;
begin
  { a 0 ends the struct }
  PutByte(0);
  SetLength(FLast, High(FLast));
end;

procedure TOutput.Field(Id, Kind: Integer);
begin
  { the distance to the last field and the kind share a byte, so fields have
    to be written in order and less than 16 apart }
  PutByte(((Id - FLast[High(FLast)]) shl 4) or Kind);
  FLast[High(FLast)] := Id;
end;

procedure TOutput.Int(Id: Integer; V: Int64; Kind: Integer);
begin
  Field(Id, Kind);
  Zigzag(V);
end;

procedure TOutput.Bool(Id: Integer; V: Boolean);
begin
  { true is kind 1, false kind 2 }
  Field(Id, 2 - Ord(V));
end;

{ a text without a head, as an item of a list }
procedure TOutput.Item(const S: string);
begin
  Varint(Length(S));
  PutBytes(Pointer(S), Length(S));
end;

procedure TOutput.Text(Id: Integer; const S: string);
begin
  Field(Id, tkBinary);
  Item(S);
end;

procedure TOutput.List(Id, Count, Kind: Integer);
begin
  Field(Id, tkList);
  { a short count shares the byte with the kind }
  if Count < 15 then
    PutByte((Count shl 4) or Kind)
  else
  begin
    PutByte($F0 or Kind);
    Varint(Count);
  end;
end;

procedure TOutput.Inner(Id: Integer);
begin
  Field(Id, tkStruct);
  Open;
end;

function TOutput.Take: TByteArray;
begin
  Result := Copy(FData, 0, FSize);
end;

{ numbers of 64 bits for nearly everything, and texts for categories }
const
  cPhysical: array[TTableColumnKind] of Integer = (ptDouble, ptBytes,
    ptInt64, ptBoolean, ptInt64, ptInt64, ptBytes);

function IsMissing(const C: TTableColumn; Row: Integer): Boolean;
begin
  case C.Kind of
    tckFloat: Result := Tables.TableIsNaN(C.Data[Row]);
    tckString: Result := (C.Null <> nil) and C.Null[Row];
  else
    Result := C.Ints[Row] = cTableMissing;
  end;
end;

{ numbers with Width bits, in groups of eight }
procedure PutPacked(Output: TOutput; const Numbers: TIntegers;
  Count, Width: Integer);
var
  I, Bits, Groups: Integer;
  Store: QWord;
begin
  Groups := (Count + 7) div 8;
  if Groups = 0 then
    Exit;
  { how many groups, and a 1 for "packed" }
  Output.Varint((QWord(Groups) shl 1) or 1);
  Store := 0;
  Bits := 0;
  { the last group is filled up with zeros }
  for I := 0 to 8 * Groups - 1 do
  begin
    if I < Count then
      Store := Store or (QWord(Numbers[I]) shl Bits);
    Inc(Bits, Width);
    while Bits >= 8 do
    begin
      { whole bytes leave as soon as they are full }
      Output.PutByte(Store and $FF);
      Store := Store shr 8;
      Dec(Bits, 8);
    end;
  end;
end;

{ the levels and the values of some rows }
function PageOf(const C: TTableColumn; First, Count: Integer): TByteArray;
var
  Output, Part: TOutput;
  Levels, Codes: TIntegers;
  Row, Present, Width: Integer;
  Bits: Byte;
begin
  Levels := nil;
  Codes := nil;
  SetLength(Levels, Count);
  SetLength(Codes, Count);
  Present := 0;
  { a level of 1 says that the row has a value; missing rows have a level only
    }
  for Row := 0 to Count - 1 do
    if not IsMissing(C, First + Row) then
    begin
      Levels[Row] := 1;
      if C.Kind = tckCategory then
        Codes[Present] := C.Ints[First + Row];
      Inc(Present);
    end;
  Part := nil;
  Output := TOutput.Create;
  try
    Part := TOutput.Create;
    { mixed: one bit for each row }
    if (Present > 0) and (Present < Count) then
      PutPacked(Part, Levels, Count, 1)
    else
    begin
      { one run }
      { all the same: how often, and a 0 for "run" }
      Part.Varint(QWord(Count) shl 1);
      Part.PutByte(Ord(Present > 0));
    end;
    { the size of the levels, and then the levels }
    Output.PutLong(Part.FSize);
    Output.PutBytes(Pointer(Part.FData), Part.FSize);

    { the values that are there, one after the other }
    case C.Kind of
      tckFloat:
        for Row := 0 to Count - 1 do
          if Levels[Row] = 1 then
            Output.PutBytes(@C.Data[First + Row], 8);
      tckInt, tckDate, tckDuration:
        for Row := 0 to Count - 1 do
          if Levels[Row] = 1 then
            Output.PutBytes(@C.Ints[First + Row], 8);
      tckString:
        for Row := 0 to Count - 1 do
          if Levels[Row] = 1 then
            Output.PutText(C.Text[First + Row]);
      tckBool:
      begin
        Bits := 0;
        Present := 0;
        for Row := 0 to Count - 1 do
          if Levels[Row] = 1 then
          begin
            { eight truth values in a byte, the first in the lowest bit }
            Bits := Bits or (C.Ints[First + Row] shl (Present and 7));
            Inc(Present);
            if Present and 7 = 0 then
            begin
              Output.PutByte(Bits);
              Bits := 0;
            end;
          end;
        { the last byte may not be full }
        if Present and 7 <> 0 then
          Output.PutByte(Bits);
      end;
      tckCategory:
      begin
        Width := 1;
        { as many bits as the last place in the dictionary needs }
        while High(C.Categories) shr Width > 0 do
          Inc(Width);
        Output.PutByte(Width);
        PutPacked(Output, Codes, Present, Width);
      end;
    end;
    Result := Output.Take;
  finally
    Part.Free;
    Output.Free;
  end;
end;

function Compress(const Data: TByteArray; Packing: TParquetPacking):
  TByteArray;
begin
  case Packing of
    ppSnappy: Result := SnappyX.SnappyCompress(Data);
    ppGzip: Result := GzipX.GzipCompressBytes(Data);
    ppLz4: Result := Lz4X.Lz4CompressBlock(Data);
    { with the levels of pyarrow }
    ppZstd: Result := Zstandard.Compress(Data, 1);
    ppBrotli: Result := Brotli.Compress(Data, MODE_GENERIC, 8);
  else
    Result := Data;
  end;
end;

{ the head of a page, not compressed, and then its bytes }
procedure PutPage(Output: TOutput; const Data: TByteArray; Count: Integer;
  Packing: TParquetPacking; IsDictionary, WithCodes: Boolean;
  var Place: TChunkPlace);
var
  Small: TByteArray;
  Start: Int64;
begin
  Start := Output.FSize;
  Small := Compress(Data, Packing);
  Output.Open;
  { kind 0 for values and 2 for a dictionary; then the size before and after
    compression }
  Output.Int(1, 2 * Ord(IsDictionary));
  Output.Int(2, Length(Data));
  Output.Int(3, Length(Small));
  if IsDictionary then
  begin
    Output.Inner(7);
    Output.Int(1, Count);
    Output.Int(2, 0);
  end
  else
  begin
    Output.Inner(5);
    Output.Int(1, Count);
    { RLE_DICTIONARY or PLAIN, and RLE for both levels }
    Output.Int(2, 8 * Ord(WithCodes));
    Output.Int(3, 3);
    Output.Int(4, 3);
  end;
  Output.Close;
  Output.Close;
  { the metadata count the heads as well }
  Inc(Place.Plain, Output.FSize - Start + Length(Data));
  Inc(Place.Small, Output.FSize - Start + Length(Small));
  Output.PutBytes(Pointer(Small), Length(Small));
end;

{ all pages of a column for one group of rows, and where they are }
function PutChunk(Output: TOutput; const C: TTableColumn;
  First, Count: Integer; Packing: TParquetPacking): TChunkPlace;
var
  Names: TOutput;
  Name: string;
  Row, Rows: Integer;
begin
  Result := Default(TChunkPlace);
  Result.First := Output.FSize;
  Result.Count := Count;
  { the names of the categories come first, as a dictionary }
  if C.Kind = tckCategory then
  begin
    Result.DictionaryAt := Output.FSize;
    Names := TOutput.Create;
    try
      for Name in C.Categories do
        Names.PutText(Name);
      PutPage(Output, Names.Take, Length(C.Categories), Packing, True, False,
        Result);
    finally
      Names.Free;
    end;
  end;
  Result.DataAt := Output.FSize;
  { at least one page, even without rows }
  Row := 0;
  repeat
    Rows := Count - Row;
    if Rows > cPageRows then
      Rows := cPageRows;
    PutPage(Output, PageOf(C, First + Row, Rows), Rows, Packing, False,
      C.Kind = tckCategory, Result);
    Inc(Row, Rows);
  until Row >= Count;
end;

{ one element of the schema: type, "optional", name, and what it means }
procedure PutElement(Output: TOutput; const C: TTableColumn);
begin
  Output.Open;
  Output.Int(1, cPhysical[C.Kind]);
  { may be missing }
  Output.Int(3, 1);
  Output.Text(4, C.Name);
  if C.Kind in [tckString, tckCategory] then
  begin
    { text in the old way and in the new one }
    Output.Int(6, 0);
    Output.Inner(10);
    Output.Inner(1);
    Output.Close;
    Output.Close;
  end
  else if C.Kind = tckDate then
  begin
    { a timestamp in microseconds without a time zone }
    Output.Inner(10);
    Output.Inner(8);
    { not adjusted to UTC; then unit 2 for microseconds, which are all structs
      without fields }
    Output.Bool(1, False);
    Output.Inner(2);
    Output.Inner(2);
    Output.Close;
    Output.Close;
    Output.Close;
    Output.Close;
  end;
  Output.Close;
end;

{ the metadata of a column in a group: type, encodings, name, compression,
  counts, sizes and places }
procedure PutMeta(Output: TOutput; const C: TTableColumn;
  const Place: TChunkPlace; Packing: TParquetPacking);
const
  cCodec: array[TParquetPacking] of Integer = (0, 1, 2, 7, 6, 4);
begin
  Output.Open;
  Output.Int(2, Place.First, tkInt64);
  Output.Inner(3);
  Output.Int(1, cPhysical[C.Kind]);
  { which encodings occur: plain, runs, and places in a dictionary }
  Output.List(2, 2 + Ord(C.Kind = tckCategory), tkInt32);
  Output.Zigzag(0);
  Output.Zigzag(3);
  if C.Kind = tckCategory then
    Output.Zigzag(8);
  Output.List(3, 1, tkBinary);
  Output.Item(C.Name);
  Output.Int(4, cCodec[Packing]);
  Output.Int(5, Place.Count, tkInt64);
  Output.Int(6, Place.Plain, tkInt64);
  Output.Int(7, Place.Small, tkInt64);
  Output.Int(9, Place.DataAt, tkInt64);
  if C.Kind = tckCategory then
    Output.Int(11, Place.DictionaryAt, tkInt64);
  Output.Close;
  Output.Close;
end;

{ the whole file: mark, groups, metadata, their size, mark. The metadata come
  last because only then all places are known }
function ParquetBytes(const T: TTable; Packing: TParquetPacking;
  GroupRows: Integer): TByteArray;
var
  Output: TOutput;
  Places: array of array of TChunkPlace;
  Sizes: TIntegers;
  Row, G, I, Groups: Integer;
  Start, Plain, Small: Int64;
begin
  if GroupRows < 1 then
    Error('A group needs at least one row');
  Places := nil;
  Sizes := nil;
  Output := TOutput.Create;
  try
    Output.PutBytes(@cMagic[1], 4);
    Row := 0;
    Groups := 0;
    while Row < T.RowCount do
    begin
      SetLength(Places, Groups + 1);
      SetLength(Sizes, Groups + 1);
      Sizes[Groups] := T.RowCount - Row;
      if Sizes[Groups] > GroupRows then
        Sizes[Groups] := GroupRows;
      SetLength(Places[Groups], Length(T.Columns));
      for I := 0 to High(T.Columns) do
        Places[Groups][I] := PutChunk(Output, T.Columns[I], Row,
          Sizes[Groups], Packing);
      Inc(Row, Sizes[Groups]);
      Inc(Groups);
    end;

    Start := Output.FSize;
    Output.Open;
    { version 2 of the format; then the schema, whose first element is the
      root }
    Output.Int(1, 2);
    Output.List(2, 1 + Length(T.Columns), tkStruct);
    Output.Open;
    Output.Text(4, 'schema');
    Output.Int(5, Length(T.Columns));
    Output.Close;
    { one element for each column }
    for I := 0 to High(T.Columns) do
      PutElement(Output, T.Columns[I]);
    Output.Int(3, T.RowCount, tkInt64);
    Output.List(4, Groups, tkStruct);
    for G := 0 to Groups - 1 do
    begin
      Output.Open;
      Output.List(1, Length(T.Columns), tkStruct);
      Plain := 0;
      Small := 0;
      for I := 0 to High(T.Columns) do
      begin
        PutMeta(Output, T.Columns[I], Places[G][I], Packing);
        Inc(Plain, Places[G][I].Plain);
        Inc(Small, Places[G][I].Small);
      end;
      { for a group: size, rows, where it starts, and the size after
        compression }
      Output.Int(2, Plain, tkInt64);
      Output.Int(3, Sizes[G], tkInt64);
      if T.Columns <> nil then
        Output.Int(5, Places[G][0].First, tkInt64);
      Output.Int(6, Small, tkInt64);
      Output.Close;
    end;
    { the schema for pyarrow, so that categories and durations come back as
      such }
    Output.List(5, 1, tkStruct);
    Output.Open;
    Output.Text(1, cArrowKey);
    Output.Text(2, Base64X.B64Encode(Arrow.ArrowSchemaMessage(T)));
    Output.Close;
    Output.Text(6, 'Parquet for Free Pascal');
    Output.Close;
    { the size of the metadata, which a reader looks for first }
    Output.PutLong(Output.FSize - Start);
    Output.PutBytes(@cMagic[1], 4);
    Result := Output.Take;
  finally
    Output.Free;
  end;
end;

procedure WriteParquet(const T: TTable; const FileName: string;
  Packing: TParquetPacking; GroupRows: Integer);
var
  Data: TByteArray;
  Stream: TFileStream;
begin
  Data := ParquetBytes(T, Packing, GroupRows);
  Stream := TFileStream.Create(FileName, fmCreate);
  try
    Stream.WriteBuffer(Data[0], Length(Data));
  finally
    Stream.Free;
  end;
end;

end.
