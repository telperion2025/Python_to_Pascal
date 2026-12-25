unit RFiles;

{ RFiles - reads and writes the files of the statistics language R: .rds
  with one object, .RData (.rda) with several. For the Python package
  pyreadr.

    Nls := RFiles.ReadR('nls97.rds');
    RFiles.WriteRds(Nls, 'clean.rds');

    Workspace := RFiles.TRFile.Create('study.RData');
    Cities := RFiles.ToTable(Workspace.Find('cities'));

  Own code after the file format (R Internals, "Serialization Formats").

  TRFile holds every object in the file as a tree of TRValue: vectors,
  lists, their attributes. ToTable makes a table of a data frame, a
  matrix, or a single vector:

    numeric                      tckFloat
    integer, integer64           tckInt
    logical                      tckBool
    character                    tckString
    factor, ordered              tckCategory
    Date, POSIXct                tckDate, in UTC
    difftime, hms                tckDuration
    complex, raw, list           an error

  RowNames gives the names of the rows, if they are not just numbers.

  Read are the versions 2 and 3 in R's binary format (XDR), plain or packed
  with gzip, bzip2 or xz. Functions, environments and S4 objects are
  skipped over: Kind is rkOther. Written is version 2, which every R since
  1.4 can read, packed with gzip or plain.

  Differences from pyreadr: a table has no names of rows; they are asked
  for. A difftime is a duration, not a number. NA and NaN are both missing.

  Goldens: src/rfiles_goldens.py, made with R itself. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Tables;

const
  { NA in Ints }
  cRMissing = Low(LongInt);

type
  ERFile = class(Exception);

  TRKind = (rkNull, rkLogical, rkInteger, rkReal, rkComplex, rkText, rkList,
    rkRaw, rkOther);

  TRValue = class
  private
    FKind: TRKind;
    FItemNames: TStringArray;
    FAttributeNames: TStringArray;
    FAttributes: array of TRValue;
    function GetNames: TStringArray;
  public
    { rkLogical, rkInteger }
    Ints: array of LongInt;
    { rkReal; rkComplex has two numbers for each }
    Reals: array of Double;
    { rkText; Missing is nil when none is NA }
    Texts: TStringArray;
    Missing: array of Boolean;
    { rkList }
    Items: array of TRValue;
    { rkRaw }
    Bytes: TByteArray;
    function Count: Integer;
    { nil without it }
    function Attribute(const Name: string): TRValue;
    { its class attribute has this name }
    function IsA(const ClassName_: string): Boolean;
    { an item of a list by its name; nil without it }
    function Find(const Name: string): TRValue;
    property Kind: TRKind read FKind;
    { nil without names }
    property Names: TStringArray read GetNames;
  end;

  TRFile = class
  private
    { every value in the file }
    FAll: array of TRValue;
    FAllCount: Integer;
    FNames: TStringArray;
    FValues: array of TRValue;
    function GetName(Index: Integer): string;
    function GetValue(Index: Integer): TRValue;
  public
    constructor Create(const FileName: string);
    constructor CreateBytes(const Data: TByteArray);
    destructor Destroy; override;
    { 1 for .rds; that object has the name '' }
    function Count: Integer;
    property Names[Index: Integer]: string read GetName;
    { they belong to the TRFile }
    property Values[Index: Integer]: TRValue read GetValue; default;
    { ERFile without it }
    function Find(const Name: string): TRValue;
  end;

{ a vector becomes the column value, a matrix without names 0, 1 .. }
function ToTable(Value: TRValue): TTable;
{ nil if the rows have no names }
function RowNames(Value: TRValue): TStringArray;
{ the table with this name; for '' the first object that is one }
function ReadR(const FileName: string; const Name: string = ''): TTable;

procedure WriteRds(const T: TTable; const FileName: string;
  Packed_: Boolean = True);
procedure WriteRData(const T: array of TTable; const Names: array of string;
  const FileName: string; Packed_: Boolean = True);
function RdsBytes(const T: TTable; Packed_: Boolean = True): TByteArray;

implementation

uses
  Classes, Codecs, Encodings, GzipX, Bz2X, Lzma;

const
  { microseconds in a day, the unit of dates in a table }
  cDay = Int64(86400) * 1000000;
  cBadFile = 'This is not a file of R, or it is damaged';

type
  TRealArray = array of Double;

  TParser = class
  private
    FOwner: TRFile;
    { the file, unpacked }
    FData: TByteArray;
    FPos: Int64;
    { symbols and environments that a later part of the file may point back to
      by their number }
    FRefs: array of TRValue;
    FRefNames: TStringArray;
    FRefCount: Integer;
    { of texts without a mark; '' for UTF-8 }
    FCharset: string;
    FDepth: Integer;
    procedure Fail;
    procedure Need(Count: Int64);
    function NextInt: LongInt;
    function NextReal: Double;
    function NextLength: Integer;
    function NewValue(Kind: TRKind): TRValue;
    procedure AddRef(Value: TRValue; const Name: string);
    procedure AddAttribute(Value: TRValue; const Name: string;
      Item: TRValue);
    function ReadText(Flags: LongInt; out IsMissing: Boolean): string;
    { a symbol gives its name }
    function ReadItem(out Symbol: string): TRValue;
    function ReadValue: TRValue;
    function ReadList(Flags: LongInt): TRValue;
    procedure ReadAttributes(Value: TRValue);
    function ReadAltRep: TRValue;
    { compiled functions: nothing is kept }
    procedure SkipCode;
    procedure SkipCodeItem(Kind: LongInt);
  public
    procedure Run(const Data: TByteArray);
  end;

procedure Error(const Message: string);
begin
  raise ERFile.Create(Message);
end;

{ ---- TRValue }

function TRValue.Count: Integer;
begin
  case FKind of
    rkLogical, rkInteger: Result := Length(Ints);
    rkReal: Result := Length(Reals);
    { the real and the imaginary part after each other }
    rkComplex: Result := Length(Reals) div 2;
    rkText: Result := Length(Texts);
    rkList: Result := Length(Items);
    rkRaw: Result := Length(Bytes);
  else
    { NULL, functions and the like hold nothing }
    Result := 0;
  end;
end;

function TRValue.Attribute(const Name: string): TRValue;
var
  I: Integer;
begin
  for I := 0 to High(FAttributeNames) do
    if FAttributeNames[I] = Name then
      Exit(FAttributes[I]);
  Result := nil;
end;

function TRValue.IsA(const ClassName_: string): Boolean;
var
  Classes_: TRValue;
  I: Integer;
begin
  { the class is an attribute like any other, and there may be several }
  Classes_ := Attribute('class');
  Result := False;
  if Classes_ <> nil then
    for I := 0 to High(Classes_.Texts) do
      if Classes_.Texts[I] = ClassName_ then
        Exit(True);
end;

function TRValue.GetNames: TStringArray;
var
  Given: TRValue;
begin
  { a list that was read as a chain has its names itself }
  Result := FItemNames;
  if Result <> nil then
    Exit;
  Given := Attribute('names');
  if Given <> nil then
    Result := Given.Texts;
end;

function TRValue.Find(const Name: string): TRValue;
var
  All: TStringArray;
  I: Integer;
begin
  All := GetNames;
  { a vector may have names too, but its parts are no values of their own }
  if FKind = rkList then
    for I := 0 to High(All) do
      if (All[I] = Name) and (I < Length(Items)) then
        Exit(Items[I]);
  Result := nil;
end;

{ ---- the format }

procedure TParser.Fail;
begin
  Error(cBadFile);
end;

procedure TParser.Need(Count: Int64);
begin
  { every read checks here first, so that a damaged file cannot lead outside
    of the data }
  if (Count < 0) or (Count > Length(FData) - FPos) then
    Fail;
end;

function TParser.NextInt: LongInt;
begin
  Need(4);
  { the higher byte first }
  Result := LongInt((LongWord(FData[FPos]) shl 24) or
    (LongWord(FData[FPos + 1]) shl 16) or (LongWord(FData[FPos + 2]) shl 8)
    or FData[FPos + 3]);
  Inc(FPos, 4);
end;

function TParser.NextReal: Double;
var
  Bits: QWord;
begin
  Need(8);
  Bits := 0;
  Move(FData[FPos], Bits, 8);
  Bits := BEtoN(Bits);
  Result := 0;
  Move(Bits, Result, 8);
  Inc(FPos, 8);
end;

function TParser.NextLength: Integer;
begin
  { a negative number that is not -1 is an error as well }
  Result := NextInt;
  { -1: a length above 2^31 follows }
  if Result < 0 then
    Error('A vector in the file is too long');
end;

function TParser.NewValue(Kind: TRKind): TRValue;
begin
  Result := TRValue.Create;
  Result.FKind := Kind;
  { all values belong to the file, which frees them; a value may be in several
    places }
  if FOwner.FAllCount = Length(FOwner.FAll) then
    SetLength(FOwner.FAll, 2 * FOwner.FAllCount + 64);
  FOwner.FAll[FOwner.FAllCount] := Result;
  Inc(FOwner.FAllCount);
end;

procedure TParser.AddRef(Value: TRValue; const Name: string);
begin
  if FRefCount = Length(FRefs) then
  begin
    SetLength(FRefs, 2 * FRefCount + 64);
    SetLength(FRefNames, Length(FRefs));
  end;
  { numbered in the order of the file, from 1 }
  FRefs[FRefCount] := Value;
  FRefNames[FRefCount] := Name;
  Inc(FRefCount);
end;

procedure TParser.AddAttribute(Value: TRValue; const Name: string;
  Item: TRValue);
var
  N: Integer;
begin
  N := Length(Value.FAttributes);
  SetLength(Value.FAttributes, N + 1);
  SetLength(Value.FAttributeNames, N + 1);
  Value.FAttributes[N] := Item;
  Value.FAttributeNames[N] := Name;
end;

function TParser.ReadText(Flags: LongInt; out IsMissing: Boolean): string;
const
  cLatin1 = 4;
  cUtf8 = 8;
var
  Size, I, Marks: LongInt;
  Bytes: TByteArray;
  Charset: string;
begin
  { only a text of its own kind can stand here }
  if Flags and $FF <> 9 then
    Fail;
  Size := NextInt;
  { the length -1 stands for NA }
  IsMissing := Size = -1;
  if IsMissing then
    Exit('');
  Need(Size);
  SetLength(Result, Size);
  if Size > 0 then
    Move(FData[FPos], Result[1], Size);
  Inc(FPos, Size);
  { the marks for the character set are in the upper bits }
  Marks := (Flags shr 12) and $FFFF;
  Charset := FCharset;
  if Marks and cLatin1 <> 0 then
    { R on Windows writes this for texts in code page 1252, too }
    Charset := 'latin1'
  else if Marks and cUtf8 <> 0 then
    Charset := '';
  if Charset = '' then
    Exit;
  for I := 1 to Size do
    { only a text that has other characters than ASCII needs to be decoded,
      and then as a whole }
    if Result[I] >= #128 then
    begin
      Bytes := nil;
      SetLength(Bytes, Size);
      Move(Result[1], Bytes[0], Size);
      try
        Result := Codecs.CodecDecodeBytes(Bytes, Charset);
      except
        on E: ECodecsError do
          Error('A text in the file cannot be decoded as ' + Charset);
      end;
      Exit;
    end;
end;

const
  { the kinds of items and the flags beside them, by their numbers in the
    format }
  cNil = 254;
  cPairs = 2;
  cHasAttributes = $200;
  cHasTag = $400;

function TParser.ReadValue: TRValue;
var
  Symbol: string;
begin
  Result := ReadItem(Symbol);
end;

procedure TParser.ReadAttributes(Value: TRValue);
var
  Pairs: TRValue;
  I: Integer;
begin
  { a chain of names and values }
  Pairs := ReadValue;
  if Pairs.FKind = rkNull then
    Exit;
  if (Pairs.FKind <> rkList) or
    (Length(Pairs.FItemNames) <> Length(Pairs.Items)) then
    Fail;
  for I := 0 to High(Pairs.Items) do
    AddAttribute(Value, Pairs.FItemNames[I], Pairs.Items[I]);
end;

{ a chain of pairs; the names are the tags }
function TParser.ReadList(Flags: LongInt): TRValue;
var
  N: Integer;
  Tag, Unused: string;
begin
  Result := NewValue(rkList);
  N := 0;
  repeat
    { only the first one can have attributes of the list }
    { the attributes stand before the tag and the value }
    if Flags and cHasAttributes <> 0 then
      ReadAttributes(Result);
    Tag := '';
    if Flags and cHasTag <> 0 then
      ReadItem(Tag);
    if N = Length(Result.Items) then
    begin
      SetLength(Result.Items, 2 * N + 4);
      SetLength(Result.FItemNames, 2 * N + 4);
    end;
    Result.Items[N] := ReadItem(Unused);
    Result.FItemNames[N] := Tag;
    Inc(N);
    Flags := NextInt;
  { the head that was read says whether the chain goes on }
  until Flags and $FF <> cPairs;
  if Flags and $FF <> cNil then
  begin
    { a pair may end in something else than NULL; R has no use for it }
    { back to the head, which belongs to that item }
    Dec(FPos, 4);
    ReadItem(Unused);
  end;
  SetLength(Result.Items, N);
  SetLength(Result.FItemNames, N);
end;

{ as numbers that were turned into texts look in R }
{ as.character in R: up to 15 digits, the shorter of 100000 and 1e+05 }
function RealToText(V: Double): string;
var
  Text, Digits, Best: string;
  N, Exponent, P: Integer;
  Plain, Science: string;
  Settings: TFormatSettings;
begin
  if Tables.TableIsNaN(V) then
    Exit('NaN');
  { larger than the largest real number: infinite }
  if Abs(V) > 1.7976931348623157e308 then
    if V > 0 then
      Exit('Inf')
    else
      Exit('-Inf');
  if V = 0 then
    Exit('0');
  Settings := DefaultFormatSettings;
  Settings.DecimalSeparator := '.';
  { 15 digits, of which those at the end that are 0 are dropped }
  Str(Abs(V):22, Text);
  { x.xxxxxxxxxxxxxxE+xxxx with 15 digits }
  Text := Trim(Text);
  P := Pos('E', Text);
  Exponent := StrToInt(Copy(Text, P + 1, MaxInt));
  Digits := StringReplace(Copy(Text, 1, P - 1), '.', '', []);
  N := Length(Digits);
  while (N > 1) and (Digits[N] = '0') do
    Dec(N);
  Digits := Copy(Digits, 1, N);
  { one digit, the others behind a point }
  Science := Digits[1];
  if N > 1 then
    Science := Science + '.' + Copy(Digits, 2, N);
  { the exponent has two digits at least }
  if Exponent < 0 then
    Science := Science + 'e-' + Format('%.2d', [-Exponent])
  else
    Science := Science + 'e+' + Format('%.2d', [Exponent]);
  { 0.00123, 12300 or 12.34 }
  if Exponent < 0 then
    Plain := '0.' + StringOfChar('0', -Exponent - 1) + Digits
  else if N <= Exponent + 1 then
    Plain := Digits + StringOfChar('0', Exponent + 1 - N)
  else
    Plain := Copy(Digits, 1, Exponent + 1) + '.' +
      Copy(Digits, Exponent + 2, N);
  { the plain form unless the other one is shorter }
  Best := Plain;
  if Length(Plain) > Length(Science) then
    Best := Science;
  if V < 0 then
    Best := '-' + Best;
  Result := Best;
end;

{ vectors that R keeps in a shorter form }
function TParser.ReadAltRep: TRValue;
var
  Info, State: TRValue;
  Name, Unused: string;
  Source: TRValue;
  I, N: Integer;
begin
  { the info is a chain whose first item is a symbol }
  I := NextInt;
  if I and $FF <> cPairs then
    Fail;
  { the name of the form, such as compact_intseq }
  ReadItem(Name);
  Info := ReadItem(Unused);
  if Info.FKind <> rkList then
    Fail;
  { what the vector is made from }
  State := ReadValue;
  Result := nil;
  if (Name = 'compact_intseq') or (Name = 'compact_realseq') then
  begin
    { 1:10 is kept as its length, its first value and the step }
    if (State.FKind <> rkReal) or (State.Count <> 3) then
      Fail;
    for I := 0 to 2 do
      if Tables.TableIsNaN(State.Reals[I]) then
        Fail;
    { the step is 1 or -1; other numbers are signs of a damaged file }
    if (Abs(State.Reals[1]) > 1e300) or (Abs(State.Reals[2]) > 1) or
      (State.Reals[0] < 0) or (State.Reals[0] > High(LongInt)) then
      Fail;
    N := Trunc(State.Reals[0]);
    if Name = 'compact_intseq' then
    begin
      { the last value must be a whole number too }
      if (Abs(State.Reals[1]) > High(LongInt)) or
        (Abs(State.Reals[2]) > 1) or
        (Abs(State.Reals[1] + N * State.Reals[2]) > 4294967296.0) then
        Fail;
      Result := NewValue(rkInteger);
      SetLength(Result.Ints, N);
      for I := 0 to N - 1 do
        Result.Ints[I] := Trunc(State.Reals[1]) +
          I * Trunc(State.Reals[2]);
    end
    else
    begin
      Result := NewValue(rkReal);
      SetLength(Result.Reals, N);
      for I := 0 to N - 1 do
        Result.Reals[I] := State.Reals[1] + I * State.Reals[2];
    end;
  end
  { numbers that were turned into texts, but are still kept as numbers }
  else if (Name = 'deferred_string') and (State.FKind = rkList) and
    (State.Count > 0) then
  begin
    Source := State.Items[0];
    N := Source.Count;
    Result := NewValue(rkText);
    SetLength(Result.Texts, N);
    SetLength(Result.Missing, N);
    for I := 0 to N - 1 do
      if Source.FKind = rkInteger then
      begin
        Result.Missing[I] := Source.Ints[I] = cRMissing;
        if not Result.Missing[I] then
          Result.Texts[I] := IntToStr(Source.Ints[I]);
      end
      else if Source.FKind = rkReal then
      begin
        { NA is the NaN with 1954 in its lower half }
        { the lower half comes first or last, depending on the processor }
        Result.Missing[I] := PLongWord(@Source.Reals[I])
          {$IFDEF ENDIAN_BIG}[1]{$ELSE}[0]{$ENDIF} = 1954;
        Result.Missing[I] := Result.Missing[I] and
          Tables.TableIsNaN(Source.Reals[I]);
        if not Result.Missing[I] then
          Result.Texts[I] := RealToText(Source.Reals[I]);
      end
      else
        Fail;
  end
  else if (Copy(Name, 1, 5) = 'wrap_') and (State.FKind = rkList) and
    (State.Count > 0) then
  begin
    { the vector itself, with a note on whether it is sorted }
    { the arrays are shared with the source, not copied }
    Source := State.Items[0];
    Result := NewValue(Source.FKind);
    Result.Ints := Source.Ints;
    Result.Reals := Source.Reals;
    Result.Texts := Source.Texts;
    Result.Missing := Source.Missing;
    Result.Items := Source.Items;
    Result.Bytes := Source.Bytes;
  end
  else
    Error('A vector in the form ' + Name + ' cannot be read');
  { the attributes belong to the vector as a whole }
  ReadAttributes(Result);
end;

{ compiled code has a format of its own, in which parts refer to each other }
procedure TParser.SkipCodeItem(Kind: LongInt);
const
  cCode = 21;
begin
  case Kind of
    cCode:
    begin
      { the code, the constants }
      ReadValue;
      for Kind := 1 to NextLength do
        SkipCodeItem(NextInt);
    end;
    { a mark for later: it points to something that was there }
    { the number of the part that it points to }
    243: NextInt;
    244, 6, 2, 240, 239:
    begin
      { a part that later ones can point to: its number and its true kind }
      if Kind = 244 then
      begin
        NextInt;
        Kind := NextInt;
      end;
      if Kind in [240, 239] then
        ReadValue;
      { the tag, the first, the rest }
      ReadValue;
      { such chains can be long, and a file made to do harm endless }
      Inc(FDepth);
      if FDepth > 20000 then
        Fail;
      { the added bit says that this kind stands inside of a call, where some
        numbers mean something else }
      SkipCodeItem(NextInt or $10000);
      SkipCodeItem(NextInt or $10000);
      Dec(FDepth);
    end;
  else
    if (Kind and $10000 <> 0) and ((Kind and $FFFF) in [243, 244, 6, 2, 240,
      239]) then
      SkipCodeItem(Kind and $FFFF)
    else
      { the kind was only announced: the whole item follows }
      ReadValue;
  end;
end;

procedure TParser.SkipCode;
begin
  { how many parts can be pointed to; the parts themselves are skipped }
  NextInt;
  SkipCodeItem(21);
end;

function TParser.ReadItem(out Symbol: string): TRValue;
var
  Flags, N, I: LongInt;
  IsMissing: Boolean;
  Kind: LongInt;
begin
  Symbol := '';
  Result := nil;
  { the kind is in the lowest byte, the flags above it }
  Flags := NextInt;
  Kind := Flags and $FF;
  Inc(FDepth);
  if FDepth > 20000 then
    Fail;
  case Kind of
    { NULL; the empty value; the environments of R; no argument }
    0, 254: Result := NewValue(rkNull);
    241, 242, 251, 252, 253, 250: Result := NewValue(rkOther);
    255:
    begin
      { the number of the earlier one is in the head, or follows if it is too
        large for that }
      N := Flags shr 8;
      if N = 0 then
        N := NextInt;
      if (N < 1) or (N > FRefCount) then
        Fail;
      { the same object again, not a copy }
      Result := FRefs[N - 1];
      Symbol := FRefNames[N - 1];
    end;
    1:
    begin
      { a symbol is its name; whether it is NA does not matter }
      Symbol := ReadText(NextInt, IsMissing);
      Result := NewValue(rkOther);
      AddRef(Result, Symbol);
    end;
    cPairs: Result := ReadList(Flags);
    { functions, promises, calls: attributes, tag, first, rest }
    3, 5, 6, 17:
    begin
      Result := NewValue(rkOther);
      if Flags and cHasAttributes <> 0 then
        ReadAttributes(Result);
      if Flags and cHasTag <> 0 then
        { the tag, which no caller asks for }
        ReadValue;
      ReadValue;
      ReadValue;
    end;
    { an environment: locked, the outer one, frame, table, attributes }
    4:
    begin
      Result := NewValue(rkOther);
      { before its parts, since these may point back to the environment itself
        }
      AddRef(Result, '');
      NextInt;
      for I := 1 to 4 do
        ReadValue;
    end;
    { special, builtin: the name }
    7, 8:
    begin
      N := NextLength;
      { only the length counts here, the name is passed over }
      Need(N);
      Inc(FPos, N);
      Result := NewValue(rkOther);
    end;
    9:
    begin
      Result := NewValue(rkText);
      SetLength(Result.Texts, 1);
      Result.Texts[0] := ReadText(Flags, IsMissing);
      { a text alone, which is missing }
      if IsMissing then
        Result.Missing := [True];
    end;
    10, 13:
    begin
      N := NextLength;
      { checked before the room is made, so a wrong length cannot take all the
        memory }
      Need(4 * Int64(N));
      Result := NewValue(rkInteger);
      { logical values are stored as whole numbers: 0, 1 or NA }
      if Kind = 10 then
        Result.FKind := rkLogical;
      SetLength(Result.Ints, N);
      for I := 0 to N - 1 do
        Result.Ints[I] := NextInt;
    end;
    14, 15:
    begin
      N := NextLength;
      Result := NewValue(rkReal);
      if Kind = 15 then
      begin
        Result.FKind := rkComplex;
        { so that twice the number still fits }
        if N > High(LongInt) div 2 then
          Fail;
        N := 2 * N;
      end;
      Need(8 * Int64(N));
      SetLength(Result.Reals, N);
      for I := 0 to N - 1 do
        Result.Reals[I] := NextReal;
    end;
    16:
    begin
      N := NextLength;
      { each text has at least a head and a length }
      Need(8 * Int64(N));
      Result := NewValue(rkText);
      SetLength(Result.Texts, N);
      for I := 0 to N - 1 do
      begin
        Result.Texts[I] := ReadText(NextInt, IsMissing);
        if IsMissing then
        begin
          { the array is only made if a text is missing }
          if Result.Missing = nil then
            SetLength(Result.Missing, N);
          Result.Missing[I] := True;
        end;
      end;
    end;
    19, 20:
    begin
      N := NextLength;
      { each item has at least a head }
      Need(4 * Int64(N));
      Result := NewValue(rkList);
      SetLength(Result.Items, N);
      for I := 0 to N - 1 do
        Result.Items[I] := ReadValue;
    end;
    21:
    begin
      Result := NewValue(rkOther);
      SkipCode;
    end;
    22, 23:
    begin
      Result := NewValue(rkOther);
      AddRef(Result, '');
      { a pointer from outside has a protected value and a tag, a weak
        reference has nothing here }
      if Kind = 22 then
      begin
        ReadValue;
        ReadValue;
      end;
    end;
    24:
    begin
      N := NextLength;
      Need(N);
      Result := NewValue(rkRaw);
      SetLength(Result.Bytes, N);
      if N > 0 then
        Move(FData[FPos], Result.Bytes[0], N);
      Inc(FPos, N);
    end;
    25: Result := NewValue(rkOther);
    238: Result := ReadAltRep;
    { a package, a namespace, something kept elsewhere: a few texts }
    247, 248, 249:
    begin
      Result := NewValue(rkOther);
      { always 0 in the files that R writes }
      if NextInt <> 0 then
        Fail;
      for I := 1 to NextLength do
        ReadText(NextInt, IsMissing);
      AddRef(Result, '');
    end;
  else
    Fail;
  end;
  { these kinds have their attributes behind the data }
  if (Kind in [10, 13..16, 19..25]) and (Flags and cHasAttributes <> 0) then
    ReadAttributes(Result);
  Dec(FDepth);
end;

function StartsWith(const Data: TByteArray; const Text: string): Boolean;
begin
  Result := (Length(Data) >= Length(Text)) and
    (CompareByte(Data[0], Text[1], Length(Text)) = 0);
end;

function Unpacked(const Data: TByteArray): TByteArray;
begin
  { a file that is not packed stays as it is }
  Result := Data;
  try
    { recognised by the first bytes, whatever the name of the file is }
    if StartsWith(Data, #$1F#$8B) then
      Result := GzipX.GzipDecompressBytes(Data)
    else if StartsWith(Data, 'BZh') then
      Result := Bz2X.Bz2Decompress(Data)
    else if StartsWith(Data, #$FD'7zXZ') then
      Result := Lzma.LzmaDecompress(Data);
  except
    on E: Exception do
      Error('The file cannot be unpacked: ' + E.Message);
  end;
end;

procedure TParser.Run(const Data: TByteArray);
var
  Version, N: LongInt;
  Workspace: Boolean;
  Top: TRValue;
begin
  FData := Data;
  { save() writes a line in front, saveRDS() does not }
  Workspace := StartsWith(FData, 'RDX2'#10) or StartsWith(FData, 'RDX3'#10);
  if Workspace then
    FPos := 5
  else if StartsWith(FData, 'RDA') or StartsWith(FData, 'RDB') then
    Error('Only the binary format of R that save() uses can be read');
  Need(2);
  { A is the text form and B the binary form of one kind of processor }
  if (FData[FPos] in [Ord('A'), Ord('B')]) and (FData[FPos + 1] = 10) then
    Error('Only the binary format of R that saveRDS() uses can be read');
  if (FData[FPos] <> Ord('X')) or (FData[FPos + 1] <> 10) then
    Fail;
  Inc(FPos, 2);
  Version := NextInt;
  if (Version <> 2) and (Version <> 3) then
    Error('Version ' + IntToStr(Version) +
      ' of the format of R cannot be read');
  { the R that wrote it, the oldest that can read it }
  NextInt;
  NextInt;
  { version 3 names the character set of the texts without a mark }
  if Version = 3 then
  begin
    N := NextLength;
    Need(N);
    SetLength(FCharset, N);
    if N > 0 then
      Move(FData[FPos], FCharset[1], N);
    Inc(FPos, N);
    { the second one is plain ASCII, which needs no change }
    if SameText(FCharset, 'UTF-8') or SameText(FCharset, 'ANSI_X3.4-1968')
      then
      FCharset := '';
  end;
  Top := ReadValue;
  if Workspace then
  begin
    { save() without any object }
    if Top.FKind = rkNull then
      Exit;
    if Top.FKind <> rkList then
      Fail;
    { the names of the chain are those of the objects }
    FOwner.FNames := Top.FItemNames;
    SetLength(FOwner.FValues, Length(Top.Items));
    for N := 0 to High(Top.Items) do
      FOwner.FValues[N] := Top.Items[N];
  end
  { saveRDS() stores one object without a name }
  else
  begin
    SetLength(FOwner.FNames, 1);
    SetLength(FOwner.FValues, 1);
    FOwner.FValues[0] := Top;
  end;
end;

{ ---- TRFile }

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

constructor TRFile.Create(const FileName: string);
begin
  CreateBytes(LoadFile(FileName));
end;

constructor TRFile.CreateBytes(const Data: TByteArray);
var
  Parser: TParser;
begin
  inherited Create;
  Parser := TParser.Create;
  try
    Parser.FOwner := Self;
    Parser.Run(Unpacked(Data));
  finally
    Parser.Free;
  end;
end;

destructor TRFile.Destroy;
var
  I: Integer;
begin
  { only here: values refer to each other, but do not own each other }
  for I := 0 to FAllCount - 1 do
    FAll[I].Free;
  inherited Destroy;
end;

function TRFile.Count: Integer;
begin
  Result := Length(FValues);
end;

function TRFile.GetName(Index: Integer): string;
begin
  Result := FNames[Index];
end;

function TRFile.GetValue(Index: Integer): TRValue;
begin
  if (Index < 0) or (Index >= Length(FValues)) then
    Error('There is no object ' + IntToStr(Index));
  Result := FValues[Index];
end;

function TRFile.Find(const Name: string): TRValue;
var
  I: Integer;
begin
  for I := 0 to High(FNames) do
    if FNames[I] = Name then
      Exit(FValues[I]);
  Result := nil;
  Error('There is no object ' + Name);
end;

{ ---- tables }

{ microseconds of one unit of a difftime }
function DurationUnit(Value: TRValue): Double;
var
  Units: TRValue;
begin
  Units := Value.Attribute('units');
  { seconds, if there is no unit }
  Result := 1e6;
  if (Units = nil) or (Units.Count <> 1) then
    Exit;
  case Units.Texts[0] of
    'mins': Result := 60e6;
    'hours': Result := 3600e6;
    'days': Result := 86400e6;
    'weeks': Result := 7 * 86400e6;
  end;
end;

function NumberAt(Value: TRValue; Index: Integer): Double;
begin
  if Value.FKind = rkReal then
    Result := Value.Reals[Index]
  { whole numbers have a value of their own for NA }
  else if Value.Ints[Index] = cRMissing then
    Result := Tables.TableNaN
  else
    Result := Value.Ints[Index];
end;

{ Count cells of the vector from First on }
function ColumnOf(Value: TRValue; const Name: string; First, Count: Integer):
  TTableColumn;
var
  I: Integer;
  Levels: TRValue;
  Scale, V: Double;
  Bits: Int64;
begin
  Result := Default(TTableColumn);
  Result.Name := Name;
  { a list inside of a data frame has no counterpart }
  if not (Value.FKind in [rkLogical, rkInteger, rkReal, rkText]) then
    Error('The column ' + Name + ' is not a vector that a table can hold');
  { a column that is shorter than the table }
  if (First < 0) or (First + Int64(Count) > Value.Count) then
    Error(cBadFile);
  if Value.FKind = rkText then
  begin
    Result.Kind := tckString;
    SetLength(Result.Text, Count);
    for I := 0 to Count - 1 do
      Result.Text[I] := Value.Texts[First + I];
    if Value.Missing <> nil then
    begin
      SetLength(Result.Null, Count);
      for I := 0 to Count - 1 do
        Result.Null[I] := Value.Missing[First + I];
    end;
    Exit;
  end;

  { a factor: numbers from 1 on that point to the levels }
  Levels := Value.Attribute('levels');
  if (Value.FKind = rkInteger) and (Levels <> nil) and Value.IsA('factor')
    then
  begin
    Result.Kind := tckCategory;
    Result.Categories := Copy(Levels.Texts);
    Result.Ordered := Value.IsA('ordered');
    SetLength(Result.Ints, Count);
    for I := 0 to Count - 1 do
      if Value.Ints[First + I] = cRMissing then
        Result.Ints[I] := cTableMissing
      { a number without a level }
      else if (Value.Ints[First + I] < 1) or
        (Value.Ints[First + I] > Length(Result.Categories)) then
        Error(cBadFile)
      else
        { categories count from 0 }
        Result.Ints[I] := Value.Ints[First + I] - 1;
    Exit;
  end;

  { above 0: a time, with so many microseconds in one unit }
  Scale := 0;
  if Value.IsA('Date') then
  begin
    Result.Kind := tckDate;
    { days since 1970 }
    Scale := cDay;
  end
  else if Value.IsA('POSIXct') then
  begin
    Result.Kind := tckDate;
    { seconds since 1970 }
    Scale := 1e6;
  end
  else if Value.IsA('difftime') then
  begin
    Result.Kind := tckDuration;
    Scale := DurationUnit(Value);
  end;
  if Scale > 0 then
  begin
    SetLength(Result.Ints, Count);
    for I := 0 to Count - 1 do
    begin
      V := NumberAt(Value, First + I);
      if Tables.TableIsNaN(V) then
      begin
        Result.Ints[I] := cTableMissing;
        Continue;
      end;
      { a date is a whole day }
      if (Scale = cDay) and (Result.Kind = tckDate) and
        (Abs(V) < 1e15) then
        { rounded down, also before 1970 }
        V := Int(V) - Ord((V < 0) and (Frac(V) <> 0));
      { beyond the range that a table can hold, which includes infinite times
        }
      if Abs(V) > 9.2e18 / Scale then
        Result.Ints[I] := cTableMissing
      else
        Result.Ints[I] := Round(V * Scale);
    end;
    Exit;
  end;

  { integer64 is a class whose numbers only look like real ones }
  if (Value.FKind = rkReal) and not Value.IsA('integer64') then
  begin
    Result.Kind := tckFloat;
    SetLength(Result.Data, Count);
    for I := 0 to Count - 1 do
      { NA and NaN become the one missing value of a table }
      if Tables.TableIsNaN(Value.Reals[First + I]) then
        Result.Data[I] := Tables.TableNaN
      else
        Result.Data[I] := Value.Reals[First + I];
    Exit;
  end;
  Result.Kind := tckInt;
  if Value.FKind = rkLogical then
    Result.Kind := tckBool;
  SetLength(Result.Ints, Count);
  for I := 0 to Count - 1 do
    if Value.FKind = rkReal then
    begin
      { the bits are a whole number of 64 bits }
      Bits := 0;
      Move(Value.Reals[First + I], Bits, 8);
      Result.Ints[I] := Bits;
      { the missing value of that class }
      if Bits = Low(Int64) then
        Result.Ints[I] := cTableMissing;
    end
    else if Value.Ints[First + I] = cRMissing then
      Result.Ints[I] := cTableMissing
    else
      Result.Ints[I] := Value.Ints[First + I];
end;

{ the names along one side of a matrix; nil without }
function SideNames(Value: TRValue; Side: Integer): TStringArray;
var
  All: TRValue;
begin
  Result := nil;
  All := Value.Attribute('dimnames');
  if (All <> nil) and (All.FKind = rkList) and (All.Count > Side) and
    (All.Items[Side].FKind = rkText) then
    Result := All.Items[Side].Texts;
end;

function ToTable(Value: TRValue): TTable;
var
  Sides, Rows: TRValue;
  Titles: TStringArray;
  I, RowCount, N: Integer;
  Title: string;
begin
  Result := Tables.TableCreate;
  if Value = nil then
    Error('There is no object');
  if (Value.FKind = rkList) and Value.IsA('data.frame') then
  begin
    Titles := Value.Names;
    { every column of a data frame has a name }
    if Length(Titles) <> Length(Value.Items) then
      Error(cBadFile);
    RowCount := 0;
    if Value.Items <> nil then
      { the length of the first column, or the number of names when there are
        no columns }
      RowCount := Value.Items[0].Count
    else
    begin
      Rows := Value.Attribute('row.names');
      if Rows <> nil then
        RowCount := Rows.Count;
    end;
    SetLength(Result.Columns, Length(Titles));
    for I := 0 to High(Titles) do
    begin
      { a matrix as a column }
      if Value.Items[I].Attribute('dim') <> nil then
        Error('The column ' + Titles[I] +
          ' is not a vector that a table can hold');
      { other kinds get their own message from ColumnOf }
      if Value.Items[I].Count <> RowCount then
        if Value.Items[I].FKind in [rkLogical, rkInteger, rkReal, rkText]
          then
          Error(cBadFile);
      Result.Columns[I] := ColumnOf(Value.Items[I], Titles[I], 0, RowCount);
    end;
    Result.RowCount := RowCount;
    Exit;
  end;

  { a matrix is one vector with two lengths }
  Sides := Value.Attribute('dim');
  if (Sides <> nil) and (Sides.FKind = rkInteger) and (Sides.Count = 2) then
  begin
    RowCount := Sides.Ints[0];
    N := Sides.Ints[1];
    if (RowCount < 0) or (N < 0) or
      (Int64(RowCount) * N <> Value.Count) then
      Error(cBadFile);
    Titles := SideNames(Value, 1);
    SetLength(Result.Columns, N);
    for I := 0 to N - 1 do
    begin
      { without names the columns are numbered from 0 }
      Title := IntToStr(I);
      if I < Length(Titles) then
        Title := Titles[I];
      { the columns lie one after the other in the vector }
      Result.Columns[I] := ColumnOf(Value, Title, I * RowCount, RowCount);
    end;
    Result.RowCount := RowCount;
    Exit;
  end;
  if (Sides <> nil) and (Sides.Count > 2) then
    Error('An array with more than two sides is not a table');
  if not (Value.FKind in [rkLogical, rkInteger, rkReal, rkText]) then
    Error('This object is not a table');
  SetLength(Result.Columns, 1);
  Result.RowCount := Value.Count;
  Result.Columns[0] := ColumnOf(Value, 'value', 0, Value.Count);
end;

function RowNames(Value: TRValue): TStringArray;
var
  Rows: TRValue;
begin
  Result := nil;
  if Value.IsA('data.frame') then
  begin
    Rows := Value.Attribute('row.names');
    { numbers in place of names are not worth keeping }
    if (Rows <> nil) and (Rows.FKind = rkText) then
      Result := Rows.Texts;
  end
  else if Value.Attribute('dim') <> nil then
    { a matrix: the names along its first side }
    Result := SideNames(Value, 0)
  else if Value.FKind <> rkList then
    Result := Value.Names;
end;

function ReadR(const FileName, Name: string): TTable;
var
  Source: TRFile;
  I: Integer;
begin
  Source := TRFile.Create(FileName);
  try
    { without a name, the first object that can be a table }
    if Name <> '' then
      Exit(ToTable(Source.Find(Name)));
    for I := 0 to Source.Count - 1 do
      if Source[I].IsA('data.frame') or
        (Source[I].Kind in [rkLogical, rkInteger, rkReal, rkText]) then
        Exit(ToTable(Source[I]));
    Error('There is no table in the file');
  finally
    Source.Free;
  end;
end;

{ ---- writing }

type
  TWriter = class
  private
    FData: TByteArray;
    FSize: Int64;
    FSymbols: TStringArray;
    procedure Reserve(Count: Int64);
    procedure PutInt(V: LongInt);
    procedure PutReal(V: Double);
    procedure PutText(const S: string);
    procedure PutTexts(const S: array of string);
    procedure PutSymbol(const Name: string);
    { a pair of a list of attributes; its value follows }
    procedure PutPair(const Name: string);
    procedure PutHead;
    procedure PutColumn(const C: TTableColumn; Count: Integer);
    procedure PutTable(const T: TTable);
    function Take(Packed_: Boolean): TByteArray;
  end;

const
  { the flag for a value with a class }
  cIsObject = $100;

procedure TWriter.Reserve(Count: Int64);
begin
  { twice the room, so that adding small pieces stays quick }
  if FSize + Count > Length(FData) then
    SetLength(FData, 2 * (FSize + Count) + 1024);
end;

procedure TWriter.PutInt(V: LongInt);
var
  Bits: LongWord;
begin
  Reserve(4);
  { the higher byte first, whatever the processor does }
  Bits := NtoBE(LongWord(V));
  Move(Bits, FData[FSize], 4);
  Inc(FSize, 4);
end;

procedure TWriter.PutReal(V: Double);
var
  Bits: QWord;
begin
  Reserve(8);
  if Tables.TableIsNaN(V) then
    { NA }
    { the pattern of bits that R knows as NA, among all those that are NaN }
    Bits := QWord($7FF00000000007A2)
  else
  begin
    Bits := 0;
    Move(V, Bits, 8);
  end;
  Bits := NtoBE(Bits);
  Move(Bits, FData[FSize], 8);
  Inc(FSize, 8);
end;

procedure TWriter.PutText(const S: string);
var
  I: Integer;
  Marks: LongInt;
begin
  { ASCII or UTF-8 }
  { the bits that say in which character set the text is }
  Marks := 64;
  for I := 1 to Length(S) do
    if S[I] >= #128 then
      Marks := 8;
  PutInt(9 or (Marks shl 12));
  PutInt(Length(S));
  Reserve(Length(S));
  if S <> '' then
    Move(S[1], FData[FSize], Length(S));
  Inc(FSize, Length(S));
end;

procedure TWriter.PutTexts(const S: array of string);
var
  I: Integer;
begin
  { a vector of texts is only a list of single ones }
  PutInt(16);
  PutInt(Length(S));
  for I := 0 to High(S) do
    PutText(S[I]);
end;

procedure TWriter.PutSymbol(const Name: string);
var
  I: Integer;
begin
  { a symbol that was written before is only pointed to, by its number }
  for I := 0 to High(FSymbols) do
    if FSymbols[I] = Name then
    begin
      PutInt(255 or ((I + 1) shl 8));
      Exit;
    end;
  SetLength(FSymbols, Length(FSymbols) + 1);
  FSymbols[High(FSymbols)] := Name;
  PutInt(1);
  PutText(Name);
end;

procedure TWriter.PutPair(const Name: string);
begin
  PutInt(cPairs or cHasTag);
  PutSymbol(Name);
end;

procedure TWriter.PutHead;
begin
  Reserve(2);
  FData[FSize] := Ord('X');
  FData[FSize + 1] := 10;
  Inc(FSize, 2);
  { version 2, which older versions of R read as well }
  PutInt(2);
  { as if by R 4.3.0, for R 2.3.0 and later }
  PutInt($040300);
  PutInt($020300);
end;

procedure TWriter.PutColumn(const C: TTableColumn; Count: Integer);
const
  cWithClass = cIsObject or cHasAttributes;
var
  I: Integer;
  Whole: Boolean;
begin
  case C.Kind of
    tckFloat:
    begin
      { the kind, the length, the values }
      PutInt(14);
      PutInt(Count);
      for I := 0 to Count - 1 do
        PutReal(C.Data[I]);
    end;
    tckString:
    begin
      PutInt(16);
      PutInt(Count);
      for I := 0 to Count - 1 do
        { NA is a text with the length -1 }
        if (I < Length(C.Null)) and C.Null[I] then
        begin
          PutInt(9);
          PutInt(-1);
        end
        else
          PutText(C.Text[I]);
    end;
    tckBool:
    begin
      PutInt(10);
      PutInt(Count);
      for I := 0 to Count - 1 do
        if C.Ints[I] = cTableMissing then
          PutInt(cRMissing)
        else
          { exactly 0 or 1 }
          PutInt(Ord(C.Ints[I] <> 0));
    end;
    tckInt:
    begin
      { an integer of R has 32 bits; larger ones become numeric }
      Whole := True;
      for I := 0 to Count - 1 do
        if (C.Ints[I] <> cTableMissing) and (Abs(C.Ints[I]) > High(LongInt))
          then
          Whole := False;
      if Whole then
        PutInt(13)
      else
        PutInt(14);
      PutInt(Count);
      for I := 0 to Count - 1 do
        if Whole then
          if C.Ints[I] = cTableMissing then
            PutInt(cRMissing)
          else
            PutInt(C.Ints[I])
        else if C.Ints[I] = cTableMissing then
          PutReal(Tables.TableNaN)
        else
          PutReal(C.Ints[I]);
    end;
    tckCategory:
    begin
      PutInt(13 or cWithClass);
      PutInt(Count);
      for I := 0 to Count - 1 do
        if C.Ints[I] = cTableMissing then
          PutInt(cRMissing)
        else
          { R counts the levels from 1 }
          PutInt(C.Ints[I] + 1);
      { attributes follow the values, as a chain that ends in NULL }
      PutPair('levels');
      PutTexts(C.Categories);
      PutPair('class');
      if C.Ordered then
        PutTexts(['ordered', 'factor'])
      else
        PutTexts(['factor']);
      PutInt(cNil);
    end;
    tckDate, tckDuration:
    begin
      { only days: Date }
      Whole := C.Kind = tckDate;
      for I := 0 to Count - 1 do
        { one time that is not midnight makes them all times }
        if (C.Ints[I] <> cTableMissing) and (C.Ints[I] mod cDay <> 0) then
          Whole := False;
      PutInt(14 or cWithClass);
      PutInt(Count);
      for I := 0 to Count - 1 do
        if C.Ints[I] = cTableMissing then
          PutReal(Tables.TableNaN)
        else if Whole then
          { a whole division, so a date has no fraction }
          PutReal(C.Ints[I] div cDay)
        else
          PutReal(C.Ints[I] / 1e6);
      PutPair('class');
      if Whole then
        PutTexts(['Date'])
      else if C.Kind = tckDate then
      begin
        PutTexts(['POSIXct', 'POSIXt']);
        { without a time zone R would show the time of its own place }
        PutPair('tzone');
        PutTexts(['UTC']);
      end
      else
      begin
        PutTexts(['difftime']);
        PutPair('units');
        PutTexts(['secs']);
      end;
      PutInt(cNil);
    end;
  end;
end;

procedure TWriter.PutTable(const T: TTable);
var
  I: Integer;
begin
  { a data frame is a list of columns with the class data.frame }
  PutInt(19 or cIsObject or cHasAttributes);
  PutInt(Length(T.Columns));
  for I := 0 to High(T.Columns) do
    PutColumn(T.Columns[I], T.RowCount);
  PutPair('names');
  PutTexts(Tables.TableColumnNames(T));
  PutPair('class');
  PutTexts(['data.frame']);
  { numbers from 1 on, in short }
  PutPair('row.names');
  PutInt(13);
  PutInt(2);
  { NA and the negative number of rows: the short form for the numbers from 1
    to that }
  PutInt(cRMissing);
  PutInt(-T.RowCount);
  PutInt(cNil);
end;

function TWriter.Take(Packed_: Boolean): TByteArray;
begin
  { the room that was not used is cut off }
  SetLength(FData, FSize);
  if Packed_ then
    Result := GzipX.GzipCompressBytes(FData)
  else
    Result := FData;
end;

procedure SaveFile(const FileName: string; const Data: TByteArray);
var
  Stream: TFileStream;
begin
  Stream := TFileStream.Create(FileName, fmCreate);
  try
    Stream.WriteBuffer(Data[0], Length(Data));
  finally
    Stream.Free;
  end;
end;

function RdsBytes(const T: TTable; Packed_: Boolean): TByteArray;
var
  Writer: TWriter;
begin
  Writer := TWriter.Create;
  try
    Writer.PutHead;
    Writer.PutTable(T);
    Result := Writer.Take(Packed_);
  finally
    Writer.Free;
  end;
end;

procedure WriteRds(const T: TTable; const FileName: string;
  Packed_: Boolean);
begin
  SaveFile(FileName, RdsBytes(T, Packed_));
end;

procedure WriteRData(const T: array of TTable; const Names: array of string;
  const FileName: string; Packed_: Boolean);
const
  { only save() writes this line }
  cMagic: string = 'RDX2'#10;
var
  Writer: TWriter;
  I: Integer;
begin
  if Length(T) <> Length(Names) then
    Error('Each table needs a name');
  Writer := TWriter.Create;
  try
    Writer.Reserve(5);
    Move(cMagic[1], Writer.FData[0], 5);
    Writer.FSize := 5;
    Writer.PutHead;
    { the objects form one chain, with their names as tags }
    for I := 0 to High(T) do
    begin
      Writer.PutPair(Names[I]);
      Writer.PutTable(T[I]);
    end;
    Writer.PutInt(cNil);
    SaveFile(FileName, Writer.Take(Packed_));
  finally
    Writer.Free;
  end;
end;

initialization
  Encodings.RegisterEncodings;

end.
