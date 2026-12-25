unit StatFiles;

{ StatFiles - reads the files of three statistics programs into tables of
  the unit Tables: Stata (.dta), SPSS (.sav and .zsav) and SAS
  (.sas7bdat). For pandas.read_stata, read_spss, read_sas and the package
  pyreadstat.

    Nls := StatFiles.ReadSpss('nls97.sav', Meta);
    Nls := StatFiles.SetValueLabels(Nls, Meta);
    StatFiles.UseColumnLabels(Nls, Meta);

  A port of ReadStat 1.3.9 (Copyright (c) 2013-2016 Evan Miller and other
  contributors, MIT licence), as it comes with pyreadstat 1.3.9; which
  formats are dates follows pyreadstat (Apache-2.0) and pandas.

  What is read:
    - Stata formats 104 to 119, both byte orders, long texts (strL).
    - SPSS files with plain, bytecode and zlib data, both byte orders, long
      names, texts up to 32767 bytes, value labels for long texts.
    - SAS files of 32 and 64 bits, both byte orders, plain, COMPRESS=CHAR
      and COMPRESS=BINARY, deleted and moved rows.

  The meta record has the label, format and measure of each column and the
  sets of value labels. The set of a column has the name in LabelSet. Files
  of SAS have no value labels; LabelSet is empty.

  Texts come as UTF-8, without the blanks at the end (Stata keeps them).
  A date becomes tckDate, a time of the day tckDuration.

  Differences from pyreadstat:
    - Whole numbers of Stata stay whole (tckInt) in a column with missing
      cells.
    - A duration above 24 hours keeps its days; pyreadstat drops them.
    - Stata's weekly, monthly, quarterly, half-yearly and yearly dates are
      dates, as in pandas.
    - Special missing values (.a to .z) are missing; SPSS values that the
      user declared missing can be kept with KeepUserMissing.
    - A strL of format 117 that is not UTF-8 is decoded like the other
      texts.

  Not here: writing, SPSS .por, SAS transport files and catalogs, multiple
  response sets, notes.

  Goldens: src/statfiles_goldens.py. The big-endian branch for SAS has not
  been tried on a real file. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Tables;

type
  EStatFile = class(Exception);

  TStatKind = (skStata, skSpss, skSas);

  TStatColumn = record
    Name: string;
    { the longer description; '' for none }
    Caption: string;
    { as in the file: %9.0g, F8.2, DATE9. }
    Format: string;
    { the name of its set of value labels; '' for none }
    LabelSet: string;
    { SPSS: nominal, ordinal, scale; '' for unknown }
    Measure: string;
  end;

  TStatValueLabel = record
    IsText: Boolean;
    Number: Double;
    { the value if IsText; for Stata also a to z, the special missing ones }
    Text: string;
    Caption: string;
  end;

  TStatLabelSet = record
    Name: string;
    Items: array of TStatValueLabel;
  end;

  TStatMeta = record
    Kind: TStatKind;
    FileLabel: string;
    { SAS }
    TableName: string;
    { as the file says it; '' if it does not }
    Encoding: string;
    { the version of the format, for Stata }
    Version: Integer;
    { of the rows in the file }
    RowCount: Int64;
    Columns: array of TStatColumn;
    LabelSets: array of TStatLabelSet;
  end;

  TStatOptions = record
    { usecols; nil for all }
    Columns: TStringArray;
    SkipRows: Int64;
    { -1 for all }
    MaxRows: Int64;
    { SPSS: keep what was declared missing }
    KeepUserMissing: Boolean;
    { leave dates as the numbers in the file }
    PlainDates: Boolean;
    { overrules what the file says; '' for that }
    Encoding: string;
  end;

function StatOptions: TStatOptions;

function ReadStata(const FileName: string; out Meta: TStatMeta): TTable;
  overload;
function ReadStata(const FileName: string; out Meta: TStatMeta;
  const Options: TStatOptions): TTable; overload;
function ReadSpss(const FileName: string; out Meta: TStatMeta): TTable;
  overload;
function ReadSpss(const FileName: string; out Meta: TStatMeta;
  const Options: TStatOptions): TTable; overload;
function ReadSas(const FileName: string; out Meta: TStatMeta): TTable;
  overload;
function ReadSas(const FileName: string; out Meta: TStatMeta;
  const Options: TStatOptions): TTable; overload;
{ finds out itself which kind it is }
function ReadStatBytes(const Data: TByteArray; out Meta: TStatMeta;
  const Options: TStatOptions): TTable;

{ -1 without it }
function FindColumn(const Meta: TStatMeta; const Name: string): Integer;
{ the label of one value of a column; '' for none }
function ValueLabel(const Meta: TStatMeta; const Column: string;
  Value: Double): string; overload;
function ValueLabel(const Meta: TStatMeta; const Column, Value: string):
  string; overload;
{ a copy in which columns with value labels are categories with these;
  a value without a label stays as its text. The categories are sorted, the
  numbers first }
function SetValueLabels(const T: TTable; const Meta: TStatMeta): TTable;
{ names the columns after their captions }
procedure UseColumnLabels(var T: TTable; const Meta: TStatMeta);

implementation

uses
  Classes, zstream, Codecs, Encodings, HashMap;

const
  cDay = Int64(86400) * 1000000;
  { 1960-01-01 and 1582-10-14 as days since 1970 }
  cEpoch1960 = -3653;
  cEpochSpss = -141428;

  cBadFile = 'Invalid file, or file has unsupported features';
  cBadText = 'Unable to convert string to the requested encoding ' +
    '(invalid byte sequence)';
  cBadCharset = 'File has an unsupported character set';
  cBadRows = 'File did not contain the expected number of rows';
  cBadRowLength = 'A row in the file was not the expected length';
  cBadCompression = 'File has unsupported compression scheme';
  cReadError = 'Unable to read from file';

type
  TTimeKind = (tkNone, tkDate, tkDateTime, tkTime, tkWeek, tkMonth,
    tkQuarter, tkHalf, tkYear);

  TReader = class
  private
    FData: TByteArray;
    FPos: Int64;
    FBig: Boolean;
    FOptions: TStatOptions;
    FTable: TTable;
    FMeta: TStatMeta;
    { per column of the file: the one in the table or -1, how to read it }
    FTarget: array of Integer;
    FTimes: array of TTimeKind;
    { '' for texts that stay as they are }
    FCharset: string;
    FAsciiSafe: Boolean;
    FRow: Integer;
    FCapacity: Integer;
    FSkip, FLimit: Int64;
    procedure Fail(const Message: string);
    procedure Need(Pos, Count: Int64);
    function U8(Pos: Int64): Byte;
    function U16(Pos: Int64): Word;
    function U32(Pos: Int64): LongWord;
    function U64(Pos: Int64): QWord;
    function F64(Pos: Int64): Double;
    { move on }
    function Next16: Word;
    function Next32: LongWord;
    function Next64: QWord;
    function RawText(Pos, Count: Int64): string;
    { without zeros and, unless KeepBlanks, blanks at the end }
    function Decode(const Raw: string; KeepBlanks: Boolean = False): string;
    procedure SetCharset(const AName: string);
    procedure AddColumn(const Column: TStatColumn; Kind: TTableColumnKind;
      Time: TTimeKind);
    procedure SetRows(Total: Int64);
    procedure AddLabel(SetIndex: Integer; const Item: TStatValueLabel);
    function TimeValue(Time: TTimeKind; V: Double): Int64;
    procedure PutNumber(Column: Integer; V: Double);
    procedure PutText(Column: Integer; const S: string);
    procedure PutMissing(Column: Integer);
    procedure GrowRows;
    procedure Finish;
  public
    constructor Create(const Data: TByteArray; const Options: TStatOptions);
    procedure Read; virtual; abstract;
  end;

{ what the formats have in common }

function StatOptions: TStatOptions;
begin
  Result := Default(TStatOptions);
  Result.MaxRows := -1;
end;

constructor TReader.Create(const Data: TByteArray;
  const Options: TStatOptions);
begin
  inherited Create;
  FData := Data;
  FOptions := Options;
  FTable := Tables.TableCreate;
end;

procedure TReader.Fail(const Message: string);
begin
  raise EStatFile.Create(Message);
end;

procedure TReader.Need(Pos, Count: Int64);
begin
  if (Pos < 0) or (Count < 0) or (Count > Length(FData) - Pos) then
    Fail(cReadError);
end;

function TReader.U8(Pos: Int64): Byte;
begin
  Need(Pos, 1);
  Result := FData[Pos];
end;

function TReader.U16(Pos: Int64): Word;
begin
  Need(Pos, 2);
  if FBig then
    Result := (FData[Pos] shl 8) or FData[Pos + 1]
  else
    Result := FData[Pos] or (FData[Pos + 1] shl 8);
end;

function TReader.U32(Pos: Int64): LongWord;
var
  I: Integer;
begin
  Need(Pos, 4);
  Result := 0;
  for I := 0 to 3 do
    if FBig then
      Result := (Result shl 8) or FData[Pos + I]
    else
      Result := (Result shl 8) or FData[Pos + 3 - I];
end;

function TReader.U64(Pos: Int64): QWord;
var
  I: Integer;
begin
  Need(Pos, 8);
  Result := 0;
  for I := 0 to 7 do
    if FBig then
      Result := (Result shl 8) or FData[Pos + I]
    else
      Result := (Result shl 8) or FData[Pos + 7 - I];
end;

function BitsToDouble(Bits: QWord): Double;
begin
  Result := 0;
  Move(Bits, Result, 8);
end;

function TReader.F64(Pos: Int64): Double;
begin
  Result := BitsToDouble(U64(Pos));
end;

function TReader.Next16: Word;
begin
  Result := U16(FPos);
  Inc(FPos, 2);
end;

function TReader.Next32: LongWord;
begin
  Result := U32(FPos);
  Inc(FPos, 4);
end;

function TReader.Next64: QWord;
begin
  Result := U64(FPos);
  Inc(FPos, 8);
end;

function TReader.RawText(Pos, Count: Int64): string;
begin
  Need(Pos, Count);
  SetLength(Result, Count);
  if Count > 0 then
    Move(FData[Pos], Result[1], Count);
end;

function UpToZero(const S: string): string;
var
  P: SizeInt;
begin
  P := Pos(#0, S);
  if P > 0 then
    Result := System.Copy(S, 1, P - 1)
  else
    Result := S;
end;

function IsAscii(const S: string): Boolean;
var
  I: SizeInt;
begin
  for I := 1 to Length(S) do
    if S[I] >= #128 then
      Exit(False);
  Result := True;
end;

function IsUtf8(const S: string): Boolean;
var
  Bytes: TByteArray;
begin
  Bytes := nil;
  SetLength(Bytes, Length(S));
  if S <> '' then
    Move(S[1], Bytes[0], Length(S));
  try
    Codecs.CodecDecodeBytes(Bytes);
    Result := True;
  except
    on ECodecsUnicodeError do
      Result := False;
  end;
end;

function TReader.Decode(const Raw: string; KeepBlanks: Boolean): string;
var
  N, Dropped: SizeInt;
  Bytes: TByteArray;
begin
  N := Length(Raw);
  while (N > 0) and ((Raw[N] = #0) or (not KeepBlanks and (Raw[N] = ' '))) do
    Dec(N);
  Result := System.Copy(Raw, 1, N);
  if (FCharset = '') or (FAsciiSafe and IsAscii(Result)) then
    Exit(UpToZero(Result));
  { a program may have cut the text inside of its last character }
  Bytes := nil;
  for Dropped := 0 to 3 do
  begin
    if Dropped > N then
      Break;
    SetLength(Bytes, N - Dropped);
    if N > Dropped then
      Move(Raw[1], Bytes[0], N - Dropped);
    try
      Exit(UpToZero(Codecs.CodecDecodeBytes(Bytes, FCharset)));
    except
      on ECodecsUnicodeError do
        if (Dropped = 0) and FAsciiSafe and (N > 0) and
          (Raw[N] < #64) then
          Break;
    end;
  end;
  Result := '';
  Fail(cBadText);
end;

{ the names of iconv that the unit Encodings does not know }
function CharsetAlias(const Name: string): string;
const
  cAliases: array[0..8, 0..1] of string = (
    ('BIG-5', 'big5'), ('ASMO-708', 'iso8859-6'), ('WINDOWS-936', 'gbk'),
    ('MACICELAND', 'mac-iceland'), ('MACTURKISH', 'mac-turkish'),
    ('MACCROATIAN', 'mac-croatian'), ('MACROMANIA', 'mac-romanian'),
    ('MACGREEK', 'mac-greek'), ('MACCYRILLIC', 'mac-cyrillic'));
var
  I: Integer;
begin
  for I := 0 to High(cAliases) do
    if SameText(Name, cAliases[I, 0]) then
      Exit(cAliases[I, 1]);
  Result := Name;
end;

procedure TReader.SetCharset(const AName: string);
var
  Lower: string;
begin
  FMeta.Encoding := AName;
  FCharset := CharsetAlias(AName);
  if FCharset = '' then
    Exit;
  try
    Codecs.LookupCodec(FCharset);
  except
    on ECodecsLookupError do
      Fail(cBadCharset);
  end;
  Lower := LowerCase(FCharset);
  FAsciiSafe := (System.Pos('utf-16', Lower) = 0) and
    (System.Pos('utf-32', Lower) = 0) and (System.Pos('utf-7', Lower) = 0) and
    (System.Pos('037', Lower) = 0) and (System.Pos('2022', Lower) = 0) and
    (System.Pos('hz', Lower) <> 1);
end;

function Wanted(const Names: TStringArray; const Name: string): Boolean;
var
  I: Integer;
begin
  if Names = nil then
    Exit(True);
  for I := 0 to High(Names) do
    if Names[I] = Name then
      Exit(True);
  Result := False;
end;

procedure TReader.AddColumn(const Column: TStatColumn;
  Kind: TTableColumnKind; Time: TTimeKind);
var
  N, C, I: Integer;
  Info: TStatColumn;
begin
  N := Length(FTarget);
  SetLength(FTarget, N + 1);
  SetLength(FTimes, N + 1);
  FTarget[N] := -1;
  if FOptions.PlainDates then
    Time := tkNone;
  FTimes[N] := Time;
  if not Wanted(FOptions.Columns, Column.Name) then
    Exit;
  Info := Column;
  I := 0;
  while FindColumn(FMeta, Info.Name) >= 0 do
  begin
    Inc(I);
    Info.Name := Column.Name + '_duplicated' + IntToStr(I);
  end;
  C := Length(FTable.Columns);
  FTarget[N] := C;
  SetLength(FMeta.Columns, C + 1);
  FMeta.Columns[C] := Info;
  SetLength(FTable.Columns, C + 1);
  if (Kind <> tckString) and (Time <> tkNone) then
    if Time = tkTime then
      Kind := tckDuration
    else
      Kind := tckDate;
  FTable.Columns[C] := Default(TTableColumn);
  FTable.Columns[C].Name := Info.Name;
  FTable.Columns[C].Kind := Kind;
end;

procedure TReader.SetRows(Total: Int64);
begin
  FMeta.RowCount := Total;
  FSkip := FOptions.SkipRows;
  if FSkip < 0 then
    FSkip := 0;
  if FSkip > Total then
    FSkip := Total;
  FLimit := Total - FSkip;
  if (FOptions.MaxRows >= 0) and (FOptions.MaxRows < FLimit) then
    FLimit := FOptions.MaxRows;
end;

procedure TReader.GrowRows;
var
  C: Integer;
begin
  if FRow < FCapacity then
    Exit;
  FCapacity := 2 * FCapacity + 1024;
  if FCapacity > FLimit then
    FCapacity := FLimit;
  for C := 0 to High(FTable.Columns) do
    with FTable.Columns[C] do
      case Kind of
        tckFloat: SetLength(Data, FCapacity);
        tckString: SetLength(Text, FCapacity);
      else
        SetLength(Ints, FCapacity);
      end;
end;

procedure TReader.Finish;
var
  C: Integer;
begin
  for C := 0 to High(FTable.Columns) do
    with FTable.Columns[C] do
    begin
      case Kind of
        tckFloat: SetLength(Data, FRow);
        tckString: SetLength(Text, FRow);
      else
        SetLength(Ints, FRow);
      end;
      if Null <> nil then
        SetLength(Null, FRow);
    end;
  FTable.RowCount := FRow;
end;

procedure TReader.AddLabel(SetIndex: Integer; const Item: TStatValueLabel);
var
  N, I: Integer;
begin
  with FMeta.LabelSets[SetIndex] do
  begin
    N := Length(Items);
    { a later label for the same value counts }
    if N <= 64 then
      for I := 0 to N - 1 do
        if (Items[I].IsText = Item.IsText) and (Items[I].Text = Item.Text)
          and (Items[I].Number = Item.Number) then
        begin
          Items[I].Caption := Item.Caption;
          Exit;
        end;
    SetLength(Items, N + 1);
    Items[N] := Item;
  end;
end;

{ Python's floor for numbers that fit into an Int64 }
function FloorDiv(V: Double; Unit_: Int64): Int64;
var
  Q: Double;
begin
  Q := V / Unit_;
  Result := Trunc(Q);
  if Result > Q then
    Dec(Result);
end;

function MonthsToMicros(Months: Int64): Int64;
var
  Year, Month: Int64;
begin
  Year := Months div 12;
  Month := Months mod 12;
  if Month < 0 then
  begin
    Inc(Month, 12);
    Dec(Year);
  end;
  Result := Tables.TableDateMicros(1960 + Year, Month + 1, 1);
end;

function TReader.TimeValue(Time: TTimeKind; V: Double): Int64;
var
  Epoch, Days, Whole, W: Int64;
  Rest, Second, Limit: Double;
begin
  Epoch := cEpoch1960;
  if FMeta.Kind = skSpss then
    Epoch := cEpochSpss;
  { seconds, milliseconds for Stata, or a count of days and more }
  if (Time in [tkDateTime, tkTime]) or (FMeta.Kind = skSpss) then
    Limit := 9e12
  else if Time = tkDate then
    Limit := 1e8
  else
    Limit := 1e5;
  if FMeta.Kind = skStata then
    if Time in [tkDateTime, tkTime] then
      Limit := 9e15;
  if Abs(V) > Limit then
    Fail('A date is out of range');
  case Time of
    tkDate:
      if FMeta.Kind = skSpss then
        Days := FloorDiv(V, 86400)
      else
        Days := Trunc(V);
    tkWeek:
    begin
      { a year has 52 weeks here }
      W := Trunc(V);
      Days := W div 52;
      W := W mod 52;
      if W < 0 then
      begin
        Inc(W, 52);
        Dec(Days);
      end;
      Exit(MonthsToMicros(Days * 12) + W * 7 * cDay);
    end;
    tkMonth: Exit(MonthsToMicros(Trunc(V)));
    tkQuarter: Exit(MonthsToMicros(Trunc(V) * 3));
    tkHalf: Exit(MonthsToMicros(Trunc(V) * 6));
    tkYear: Exit(MonthsToMicros((Trunc(V) - 1960) * 12));
  else
    if FMeta.Kind = skStata then
    begin
      Days := FloorDiv(V, 86400000);
      Rest := V - Days * Double(86400000);
      Result := Days * cDay + Trunc(Rest * 1000);
    end
    else
    begin
      Days := FloorDiv(V, 86400);
      Rest := V - Days * Double(86400);
      Whole := Trunc(Rest);
      Second := V - FloorDiv(V, 1);
      Result := Days * cDay + Whole * 1000000 + Round(Second * 1e6);
    end;
    if Time = tkDateTime then
      Inc(Result, Epoch * cDay);
    Exit;
  end;
  Result := (Days + Epoch) * cDay;
end;

procedure TReader.PutNumber(Column: Integer; V: Double);
var
  C: Integer;
begin
  C := FTarget[Column];
  if FTimes[Column] <> tkNone then
    FTable.Columns[C].Ints[FRow] := TimeValue(FTimes[Column], V)
  else if FTable.Columns[C].Kind = tckInt then
    FTable.Columns[C].Ints[FRow] := Trunc(V)
  else
    FTable.Columns[C].Data[FRow] := V;
end;

procedure TReader.PutText(Column: Integer; const S: string);
begin
  FTable.Columns[FTarget[Column]].Text[FRow] := S;
end;

procedure TReader.PutMissing(Column: Integer);
begin
  with FTable.Columns[FTarget[Column]] do
    case Kind of
      tckFloat: Data[FRow] := Tables.TableNaN;
      tckString:
      begin
        if Length(Null) < FCapacity then
          SetLength(Null, FCapacity);
        Null[FRow] := True;
      end;
    else
      Ints[FRow] := cTableMissing;
    end;
end;

{ the name in DATE9. or YYMMDD10 when nothing else is in the format }
function FormatName(const Format: string): string;
var
  N, P: Integer;
begin
  N := 0;
  while (N < Length(Format)) and (Format[N + 1] in ['A'..'Z', '0'..'9']) do
    Inc(N);
  P := N;
  { the digits at the end are the width }
  while (P > 0) and (Format[P] in ['0'..'9']) do
    Dec(P);
  Result := System.Copy(Format, 1, P);
  if (Length(Result) < 3) or not (Result[1] in ['A'..'Z']) then
    Exit('');
  if N < Length(Format) then
  begin
    if Format[N + 1] <> '.' then
      Exit('');
    if (P = N) and (Length(Format) > N + 1) then
      Exit('');
    for P := N + 2 to Length(Format) do
      if not (Format[P] in ['0'..'9']) then
        Exit('');
  end;
end;

function InList(const Name: string; const List: array of string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(List) do
    if List[I] = Name then
      Exit(True);
  Result := False;
end;

function SasTime(const Format: string): TTimeKind;
var
  Name: string;
begin
  Name := FormatName(Format);
  if InList(Name, ['WEEKDATE', 'MMDDYY', 'DDMMYY', 'YYMMDD', 'DATE',
    'DDMMYYB', 'DDMMYYC', 'DDMMYYD', 'DDMMYYN', 'DDMMYYP', 'DDMMYYS',
    'MMDDYYB', 'MMDDYYC', 'MMDDYYD', 'MMDDYYN', 'MMDDYYP', 'MMDDYYS',
    'YYMMDDB', 'YYMMDDD', 'YYMMDDN', 'YYMMDDP', 'YYMMDDS', 'WEEKDATX',
    'DTDATE', 'IS8601DA', 'E8601DA', 'B8601DA']) then
    Result := tkDate
  else if InList(Name, ['DATETIME', 'E8601DT', 'DATEAMPM', 'MDYAMPM',
    'IS8601DT', 'B8601DT', 'B8601DN']) then
    Result := tkDateTime
  else if InList(Name, ['TIME', 'HHMM', 'TOD', 'TIMEAMPM', 'IS8601TM',
    'E8601TM', 'B8601TM']) then
    Result := tkTime
  else
    Result := tkNone;
end;

function SpssTime(const Format: string): TTimeKind;
var
  Name: string;
begin
  Name := FormatName(Format);
  if InList(Name, ['DATE', 'ADATE', 'EDATE', 'JDATE', 'SDATE']) then
    Result := tkDate
  else if InList(Name, ['DATETIME', 'YMDHMS']) then
    Result := tkDateTime
  else if InList(Name, ['TIME', 'DTIME']) then
    Result := tkTime
  else
    Result := tkNone;
end;

function StataTime(const Format: string): TTimeKind;
begin
  Result := tkNone;
  if (Format = '%tcHH:MM:SS') or (Format = '%tcHH:MM') then
    Exit(tkTime);
  if System.Copy(Format, 1, 2) = '%d' then
    Exit(tkDate);
  if (System.Copy(Format, 1, 2) = '%t') and (Length(Format) > 2) then
    case Format[3] of
      'c', 'C': Result := tkDateTime;
      'd': Result := tkDate;
      'w': Result := tkWeek;
      'm': Result := tkMonth;
      'q': Result := tkQuarter;
      'h': Result := tkHalf;
      'y': Result := tkYear;
    end;
end;

{ ---- Stata }

type
  TStataType = (stInt8, stInt16, stInt32, stFloat, stDouble, stText, stRef);

  TStataText = record
    O: QWord;
    V: LongWord;
    Pos, Size: Int64;
  end;

  TStataReader = class(TReader)
  private
    FVersion: Integer;
    FTagged: Boolean;
    FVars: Integer;
    FNameSize, FFormatSize, FCaptionSize: Integer;
    FTypes: array of TStataType;
    FSizes: array of Integer;
    FRecord: Int64;
    FTexts: array of TStataText;
    procedure Tag(const Text: string);
    procedure ReadTypes;
    procedure ReadColumns;
    procedure ReadTexts(Pos: Int64);
    function RefText(Pos: Int64): string;
    procedure ReadLabels(Pos: Int64);
    procedure ReadOldLabels(Pos: Int64);
    { False for a missing one }
    function GetNumber(Kind: TStataType; Pos: Int64; out V: Double;
      out Mark: Char): Boolean;
    procedure ReadRow(Pos: Int64);
  public
    procedure Read; override;
  end;

procedure TStataReader.Tag(const Text: string);
begin
  if FVersion < 117 then
    Exit;
  if RawText(FPos, Length(Text)) <> Text then
    Fail(cBadFile);
  Inc(FPos, Length(Text));
end;

procedure TStataReader.ReadTypes;
var
  I: Integer;
  Code: Word;
begin
  SetLength(FTypes, FVars);
  SetLength(FSizes, FVars);
  Tag('<variable_types>');
  for I := 0 to FVars - 1 do
  begin
    FTypes[I] := stText;
    if FVersion >= 117 then
    begin
      Code := Next16;
      FSizes[I] := Code;
      case Code of
        $FFFA: FTypes[I] := stInt8;
        $FFF9: FTypes[I] := stInt16;
        $FFF8: FTypes[I] := stInt32;
        $FFF7: FTypes[I] := stFloat;
        $FFF6: FTypes[I] := stDouble;
        $8000: FTypes[I] := stRef;
      end;
    end
    else
    begin
      Code := U8(FPos);
      Inc(FPos);
      FSizes[I] := Code;
      if FVersion >= 111 then
        case Code of
          $FB: FTypes[I] := stInt8;
          $FC: FTypes[I] := stInt16;
          $FD: FTypes[I] := stInt32;
          $FE: FTypes[I] := stFloat;
          $FF: FTypes[I] := stDouble;
        end
      else if Code >= $7F then
        FSizes[I] := Code - $7F
      else
        case Chr(Code) of
          'b': FTypes[I] := stInt8;
          'i': FTypes[I] := stInt16;
          'l': FTypes[I] := stInt32;
          'f': FTypes[I] := stFloat;
          'd': FTypes[I] := stDouble;
        else
          Fail(cBadFile);
        end;
    end;
    case FTypes[I] of
      stInt8: FSizes[I] := 1;
      stInt16: FSizes[I] := 2;
      stInt32, stFloat: FSizes[I] := 4;
      stDouble, stRef: FSizes[I] := 8;
    else
      if FSizes[I] = 0 then
        Fail(cBadFile);
    end;
    Inc(FRecord, FSizes[I]);
  end;
  Tag('</variable_types>');
end;

procedure TStataReader.ReadColumns;
const
  cKinds: array[TStataType] of TTableColumnKind = (tckInt, tckInt, tckInt,
    tckFloat, tckFloat, tckString, tckString);
var
  I: Integer;
  Infos: array of TStatColumn;

  function Field(Size: Integer): string;
  begin
    Result := Decode(UpToZero(RawText(FPos, Size)));
    Inc(FPos, Size);
  end;

begin
  Infos := nil;
  SetLength(Infos, FVars);
  Tag('<varnames>');
  for I := 0 to FVars - 1 do
    Infos[I].Name := Field(FNameSize);
  Tag('</varnames>');
  Tag('<sortlist>');
  if FVersion < 119 then
    Inc(FPos, 2 * (Int64(FVars) + 1))
  else
    Inc(FPos, 4 * (Int64(FVars) + 1));
  Tag('</sortlist>');
  Tag('<formats>');
  for I := 0 to FVars - 1 do
    Infos[I].Format := Field(FFormatSize);
  Tag('</formats>');
  Tag('<value_label_names>');
  for I := 0 to FVars - 1 do
    Infos[I].LabelSet := Field(FNameSize);
  Tag('</value_label_names>');
  Tag('<variable_labels>');
  for I := 0 to FVars - 1 do
    Infos[I].Caption := Field(FCaptionSize);
  Tag('</variable_labels>');
  for I := 0 to FVars - 1 do
    if cKinds[FTypes[I]] = tckString then
      AddColumn(Infos[I], tckString, tkNone)
    else
      AddColumn(Infos[I], cKinds[FTypes[I]], StataTime(Infos[I].Format));
end;

function CompareTexts(const A, B: TStataText): Integer;
begin
  if A.O <> B.O then
    Exit(Ord(A.O > B.O) - Ord(A.O < B.O));
  Result := Ord(A.V > B.V) - Ord(A.V < B.V);
end;

procedure TStataReader.ReadTexts(Pos: Int64);
var
  Mark: string;
  Item: TStataText;
  N, I: Integer;
  Sorted: Boolean;
  Kind: Byte;
begin
  FPos := Pos;
  Tag('<strls>');
  N := 0;
  Sorted := True;
  repeat
    Mark := RawText(FPos, 3);
    Inc(FPos, 3);
    if Mark = '</s' then
      Break;
    if Mark <> 'GSO' then
      Fail(cBadFile);
    Item.V := Next32;
    if FVersion >= 118 then
      Item.O := Next64
    else
      Item.O := Next32;
    Kind := U8(FPos);
    Inc(FPos);
    Item.Size := Next32;
    Item.Pos := FPos;
    Need(FPos, Item.Size);
    Inc(FPos, Item.Size);
    if not (Kind in [$81, $82]) then
      Continue;
    if N = Length(FTexts) then
      SetLength(FTexts, 2 * N + 64);
    if (N > 0) and (CompareTexts(FTexts[N - 1], Item) > 0) then
      Sorted := False;
    FTexts[N] := Item;
    Inc(N);
  until False;
  Tag('trls>');
  SetLength(FTexts, N);
  { Stata writes them in order; other programs may not }
  if not Sorted then
    for I := 1 to N - 1 do
    begin
      Item := FTexts[I];
      N := I;
      while (N > 0) and (CompareTexts(FTexts[N - 1], Item) > 0) do
      begin
        FTexts[N] := FTexts[N - 1];
        Dec(N);
      end;
      FTexts[N] := Item;
    end;
end;

function TStataReader.RefText(Pos: Int64): string;
var
  Key: TStataText;
  VSize, I, Lo, Hi, Mid, Order: Integer;
  B: Byte;
begin
  Need(Pos, 8);
  Key := Default(TStataText);
  case FVersion of
    117: VSize := 4;
    118: VSize := 2;
  else
    VSize := 3;
  end;
  for I := 0 to 7 do
    if FBig then
    begin
      B := FData[Pos + I];
      if I < VSize then
        Key.V := (Key.V shl 8) or B
      else
        Key.O := (Key.O shl 8) or B;
    end
    else
    begin
      B := FData[Pos + 7 - I];
      if 7 - I < VSize then
        Key.V := (Key.V shl 8) or B
      else
        Key.O := (Key.O shl 8) or B;
    end;
  Lo := 0;
  Hi := High(FTexts);
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    Order := CompareTexts(FTexts[Mid], Key);
    if Order = 0 then
    begin
      Result := UpToZero(RawText(FTexts[Mid].Pos, FTexts[Mid].Size));
      { UTF-8 also in format 117 when pandas wrote it }
      if (FVersion >= 118) or not IsUtf8(Result) then
        Result := Decode(Result, True);
      Exit;
    end;
    if Order < 0 then
      Lo := Mid + 1
    else
      Hi := Mid - 1;
  end;
  Result := '';
end;

function TStataReader.GetNumber(Kind: TStataType; Pos: Int64;
  out V: Double; out Mark: Char): Boolean;
var
  I, Top: Int64;
  F: Single;
  Bits: LongWord;
begin
  Mark := #0;
  V := 0;
  Result := True;
  case Kind of
    stInt8:
    begin
      I := ShortInt(U8(Pos));
      Top := $7E;
      if FTagged then
        Top := $64;
    end;
    stInt16:
    begin
      I := SmallInt(U16(Pos));
      Top := $7FFE;
      if FTagged then
        Top := $7FE4;
    end;
    stInt32:
    begin
      I := LongInt(U32(Pos));
      Top := $7FFFFFFE;
      if FTagged then
        Top := $7FFFFFE4;
    end;
    stFloat:
    begin
      Bits := U32(Pos);
      I := LongInt(Bits);
      if I > $7EFFFFFF then
      begin
        I := (I - $7F000800) div 2048;
        if FTagged and (LongInt(Bits) >= $7F000800) and (I <= 25) then
          Mark := Chr(Ord('a') + I);
        Exit(False);
      end;
      if (Bits and $7FFFFFFF) > $7F800000 then
        Exit(False);
      F := 0;
      Move(Bits, F, 4);
      if Bits = $FF800000 then
        V := BitsToDouble(QWord($FFF0000000000000))
      else
        V := F;
      Exit;
    end;
  else
    I := Int64(U64(Pos));
    if I > $7FDFFFFFFFFFFFFF then
    begin
      Top := (I - $7FE0010000000000) div (Int64(1) shl 40);
      if FTagged and (I >= $7FE0010000000000) and (Top <= 25) then
        Mark := Chr(Ord('a') + Top);
      Exit(False);
    end;
    if (I and $7FFFFFFFFFFFFFFF) > $7FF0000000000000 then
      Exit(False);
    Move(I, V, 8);
    Exit;
  end;
  if I > Top then
  begin
    if FTagged and (I > Top + 1) then
      Mark := Chr(Ord('a') + I - Top - 2);
    Exit(False);
  end;
  V := I;
end;

procedure TStataReader.ReadRow(Pos: Int64);
var
  C: Integer;
  V: Double;
  Mark: Char;
begin
  for C := 0 to FVars - 1 do
  begin
    if FTarget[C] >= 0 then
      case FTypes[C] of
        stText:
          PutText(C, Decode(UpToZero(RawText(Pos, FSizes[C])), True));
        stRef: PutText(C, RefText(Pos));
      else
        if GetNumber(FTypes[C], Pos, V, Mark) then
          PutNumber(C, V)
        else
          PutMissing(C);
      end;
    Inc(Pos, FSizes[C]);
  end;
end;

procedure TStataReader.ReadOldLabels(Pos: Int64);
var
  I, N, S: Integer;
  Item: TStatValueLabel;
begin
  { a count, the name, a filler, the numbers, the labels of 8 bytes }
  while Pos + 12 <= Length(FData) do
  begin
    N := U16(Pos);
    if Pos + 12 + 10 * Int64(N) > Length(FData) then
      Break;
    S := Length(FMeta.LabelSets);
    SetLength(FMeta.LabelSets, S + 1);
    FMeta.LabelSets[S].Name := Decode(UpToZero(RawText(Pos + 2, 9)));
    Inc(Pos, 12);
    for I := 0 to N - 1 do
    begin
      Item := Default(TStatValueLabel);
      Item.Number := SmallInt(U16(Pos + 2 * I));
      Item.Caption := Decode(UpToZero(RawText(Pos + 2 * N + 8 * I, 8)));
      if Item.Caption <> '' then
        AddLabel(S, Item);
    end;
    Inc(Pos, 10 * Int64(N));
  end;
end;

procedure TStataReader.ReadLabels(Pos: Int64);
var
  Size, N, I, TextSize, Offset, Start: Int64;
  S: Integer;
  Item: TStatValueLabel;
  Mark: Char;
  Name: string;
begin
  FPos := Pos;
  Tag('<value_labels>');
  repeat
    if FVersion >= 117 then
    begin
      if RawText(FPos, 5) <> '<lbl>' then
        Break;
      Inc(FPos, 5);
    end
    else if FPos + 4 + FNameSize + 3 > Length(FData) then
      Break;
    Size := Next32;
    Name := Decode(UpToZero(RawText(FPos, FNameSize)));
    Inc(FPos, FNameSize + 3);
    if Size = 0 then
      Continue;
    if Size > Length(FData) - FPos then
      Break;
    Start := FPos;
    Inc(FPos, Size);
    if Size < 8 then
      Continue;
    Tag('</lbl>');
    N := U32(Start);
    TextSize := U32(Start + 4);
    if (TextSize > Size - 8) or (N > (Size - 8 - TextSize) div 8) then
      Break;
    S := Length(FMeta.LabelSets);
    SetLength(FMeta.LabelSets, S + 1);
    FMeta.LabelSets[S].Name := Name;
    for I := 0 to N - 1 do
    begin
      Offset := U32(Start + 8 + 4 * I);
      if Offset >= TextSize then
        Fail(cBadFile);
      Item := Default(TStatValueLabel);
      if not GetNumber(stInt32, Start + 8 + 4 * (N + I), Item.Number, Mark)
        and (Mark <> #0) then
      begin
        Item.IsText := True;
        Item.Text := Mark;
      end;
      Item.Caption := Decode(UpToZero(RawText(Start + 8 + 8 * N + Offset,
        TextSize - Offset)));
      AddLabel(S, Item);
    end;
  until False;
end;

procedure TStataReader.Read;
var
  Order: string;
  Rows, I, DataPos, TextPos, LabelPos, Size: Int64;
  Kind: Byte;
begin
  FMeta.Kind := skStata;
  TextPos := 0;
  if RawText(0, 4) = '<sta' then
  begin
    FVersion := 117;
    Tag('<stata_dta>');
    Tag('<header>');
    Tag('<release>');
    I := StrToIntDef(RawText(FPos, 3), 0);
    Inc(FPos, 3);
    Tag('</release>');
    if (I < 117) or (I > 119) then
      Fail('This version of the file format is not supported');
    FVersion := I;
    Tag('<byteorder>');
    Order := RawText(FPos, 3);
    if (Order <> 'MSF') and (Order <> 'LSF') then
      Fail(cBadFile);
    FBig := Order = 'MSF';
    Inc(FPos, 3);
    Tag('</byteorder>');
    Tag('<K>');
    if FVersion >= 119 then
      FVars := Next32
    else
      FVars := Next16;
    Tag('</K>');
    Tag('<N>');
    if FVersion >= 118 then
      Rows := Int64(Next64)
    else
      Rows := Next32;
    Tag('</N>');
  end
  else
  begin
    FVersion := U8(0);
    if not (FVersion in [104, 105, 108, 110, 111, 113, 114, 115]) then
      Fail('This version of the file format is not supported');
    FBig := U8(1) <> 2;
    FVars := U16(4);
    Rows := U32(6);
    FPos := 10;
  end;
  FMeta.Version := FVersion;
  FTagged := FVersion >= 113;

  FNameSize := 9;
  if FVersion >= 118 then
    FNameSize := 129
  else if FVersion >= 110 then
    FNameSize := 33;
  if FVersion < 105 then
    FFormatSize := 7
  else if FVersion < 114 then
    FFormatSize := 12
  else if FVersion < 118 then
    FFormatSize := 49
  else
    FFormatSize := 57;
  if FVersion < 108 then
    FCaptionSize := 32
  else if FVersion < 118 then
    FCaptionSize := 81
  else
    FCaptionSize := 321;

  if FOptions.Encoding <> '' then
    SetCharset(FOptions.Encoding)
  else if FVersion < 118 then
    SetCharset('WINDOWS-1252');
  FMeta.Encoding := FOptions.Encoding;

  Tag('<label>');
  Size := FCaptionSize;
  if FVersion >= 118 then
    Size := Next16
  else if FVersion = 117 then
  begin
    Size := U8(FPos);
    Inc(FPos);
  end;
  FMeta.FileLabel := Decode(UpToZero(RawText(FPos, Size)));
  Inc(FPos, Size);
  Tag('</label>');
  Tag('<timestamp>');
  if FVersion >= 117 then
    Inc(FPos, 1 + U8(FPos))
  else if FVersion >= 105 then
    Inc(FPos, 18);
  Tag('</timestamp>');
  Tag('</header>');

  LabelPos := 0;
  DataPos := 0;
  if FVersion >= 117 then
  begin
    Tag('<map>');
    DataPos := Int64(U64(FPos + 9 * 8));
    TextPos := Int64(U64(FPos + 10 * 8));
    LabelPos := Int64(U64(FPos + 11 * 8));
    Inc(FPos, 14 * 8);
    Tag('</map>');
  end;

  if (FVars < 0) or (FVars > Length(FData) div 32) then
    Fail(cBadFile);
  ReadTypes;
  ReadColumns;

  if FVersion < 117 then
  begin
    { the characteristics }
    if FVersion >= 105 then
      repeat
        Kind := U8(FPos);
        Inc(FPos);
        if FVersion >= 110 then
          Size := Next32
        else
          Size := Next16;
        if (Kind = 0) and (Size = 0) then
          Break;
        Need(FPos, Size);
        Inc(FPos, Size);
      until False;
    DataPos := FPos;
  end
  else
  begin
    ReadTexts(TextPos);
    FPos := DataPos;
    Tag('<data>');
    DataPos := FPos;
  end;

  if (Rows < 0) or ((FRecord > 0) and
    (Rows > (Length(FData) - DataPos) div FRecord)) or
    (Rows > High(Integer)) then
    Fail(cReadError);
  SetRows(Rows);
  for I := 0 to FLimit - 1 do
  begin
    GrowRows;
    ReadRow(DataPos + (FSkip + I) * FRecord);
    Inc(FRow);
  end;

  FPos := DataPos + Rows * FRecord;
  Tag('</data>');
  if FVersion >= 117 then
    ReadLabels(LabelPos)
  else if FVersion >= 108 then
    ReadLabels(FPos)
  else
    ReadOldLabels(FPos);
end;

{ ---- SPSS }

type
  TSpssVar = record
    ShortName, LongName: string;
    IsText: Boolean;
    { bytes of a text }
    Size: Integer;
    { in units of 8 bytes: how many, and where it starts }
    Width, Offset: Integer;
    Segments: Integer;
    Caption: string;
    Format: string;
    LabelSet: Integer;
    Measure: string;
    { declared missing: a range first if HasRange }
    MissingCount: Integer;
    HasRange: Boolean;
    MissingLow, MissingHigh: array[0..2] of Double;
    MissingText: array[0..2] of string;
  end;

  TSpssReader = class(TReader)
  private
    FVars: array of TSpssVar;
    FUnits: Integer;
    FSysMissing, FLowest, FHighest: QWord;
    FBias: Double;
    FCharsetCode: LongWord;
    FCharsetName: string;
    FRowBytes: TByteArray;
    FColumnOf: array of Integer;
    FTotal: Int64;
    FSeen: Int64;
    function IsMissing(Bits: QWord): Boolean;
    { the two passes over the dictionary }
    procedure Scan(First: Boolean);
    procedure ReadVariable(First: Boolean);
    procedure ReadValueLabels(First: Boolean);
    procedure ReadExtra(First: Boolean);
    procedure ReadLongNames(const Text: string; Sizes: Boolean);
    procedure ReadLongLabels(Pos, Stop: Int64);
    procedure ReadLongMissing(Pos, Stop: Int64);
    procedure ReadDisplay(Pos, Count: Int64);
    function FindByLongName(const Name: string): Integer;
    procedure MakeColumns;
    procedure FindCharset;
    { False when no more rows are wanted }
    function TakeRow: Boolean;
    procedure ReadPlain;
    { bytecode; keeps its state from one block to the next }
    function ReadPacked(const Block: TByteArray; Start, Stop: Int64;
      var Filled: Integer; var Codes: QWord; var CodeIndex: Integer):
      Boolean;
    procedure ReadZip;
  public
    procedure Read; override;
  end;

const
  cSpssFormats: array[0..41] of string = ('', 'A', 'AHEX', 'COMMA',
    'DOLLAR', 'F', 'IB', 'PIBHEX', 'P', 'PIB', 'PK', 'RB', 'RBHEX', '', '',
    'Z', 'N', 'E', '', '', 'DATE', 'TIME', 'DATETIME', 'ADATE', 'JDATE',
    'DTIME', 'WKDAY', 'MONTH', 'MOYR', 'QYR', 'WKYR', 'PCT', 'DOT', 'CCA',
    'CCB', 'CCC', 'CCD', 'CCE', 'EDATE', 'SDATE', 'MTIME', 'YMDHMS');

function SpssFormat(Code: LongWord): string;
var
  Kind, Width, Decimals: Integer;
begin
  Decimals := Code and $FF;
  Width := (Code shr 8) and $FF;
  Kind := (Code shr 16) and $FF;
  if (Kind > High(cSpssFormats)) or (cSpssFormats[Kind] = '') then
    Exit('');
  Result := cSpssFormats[Kind];
  if (Decimals > 0) or (Kind = 5) then
    Result := Result + IntToStr(Width) + '.' + IntToStr(Decimals)
  else if Width > 0 then
    Result := Result + IntToStr(Width);
end;

function TSpssReader.IsMissing(Bits: QWord): Boolean;
begin
  Result := (Bits = FSysMissing) or (Bits = FLowest) or (Bits = FHighest) or
    ((Bits and QWord($7FFFFFFFFFFFFFFF)) > QWord($7FF0000000000000));
end;

procedure TSpssReader.ReadVariable(First: Boolean);
var
  V: TSpssVar;
  Kind, Missing, I, N, Needed: LongInt;
  HasCaption: Boolean;
  Print, Write, Size: LongWord;
  Bits: QWord;
  Name: string;
begin
  Kind := LongInt(Next32);
  HasCaption := Next32 <> 0;
  Missing := LongInt(Next32);
  Print := Next32;
  Write := Next32;
  Name := RawText(FPos, 8);
  Inc(FPos, 8);
  V := Default(TSpssVar);
  if HasCaption then
  begin
    Size := Next32;
    if not First then
      V.Caption := Decode(RawText(FPos, Size));
    Inc(FPos, (Int64(Size) + 3) div 4 * 4);
  end;
  if (Missing > 3) or (Missing < -3) or (Missing = -1) then
    Fail(cBadFile);
  V.HasRange := Missing < 0;
  Missing := Abs(Missing);
  V.IsText := (Kind > 0) or ((Print shr 16) and $FF = 1) or
    ((Write shr 16) and $FF = 1);
  for I := 0 to Missing - 1 do
  begin
    if not First and V.IsText then
      V.MissingText[I] := Decode(RawText(FPos, 8))
    else if not First then
    begin
      Bits := U64(FPos);
      if (Bits = FLowest) or (V.HasRange and (I = 0) and
        (Bits = FSysMissing)) then
        V.MissingLow[I] := BitsToDouble(QWord($FFF0000000000000))
      else if Bits = FHighest then
        V.MissingLow[I] := BitsToDouble($7FF0000000000000)
      else if Bits = FSysMissing then
        V.MissingLow[I] := Tables.TableNaN
      else
        V.MissingLow[I] := BitsToDouble(Bits);
    end;
    Inc(FPos, 8);
  end;
  if First then
    Exit;

  N := Length(FVars);
  if Kind < 0 then
  begin
    { the next 8 bytes of the text before }
    if (N = 0) or not FVars[N - 1].IsText then
      Fail(cBadFile);
    Inc(FUnits);
    Inc(FVars[N - 1].Width);
    Exit;
  end;
  { some programs leave the records for these bytes out }
  if (N > 0) and FVars[N - 1].IsText and (FVars[N - 1].Width = 1) and
    (FVars[N - 1].Size > 8) and (FVars[N - 1].Size <= 255) then
  begin
    Needed := (FVars[N - 1].Size + 7) div 8;
    Inc(FUnits, Needed - 1);
    FVars[N - 1].Width := Needed;
  end;
  V.MissingCount := Missing;
  if V.HasRange then
    V.MissingHigh[0] := V.MissingLow[1]
  else
    V.MissingHigh := V.MissingLow;
  if V.HasRange and (Missing = 3) then
  begin
    V.MissingLow[1] := V.MissingLow[2];
    V.MissingHigh[1] := V.MissingLow[2];
  end;
  if V.HasRange then
    V.MissingCount := Missing - 1;
  V.Width := 1;
  V.Segments := 1;
  V.Offset := FUnits;
  V.LabelSet := -1;
  V.ShortName := UpToZero(TrimRight(Name));
  V.LongName := V.ShortName;
  V.Format := SpssFormat(Print);
  if V.IsText then
    V.Size := Kind;
  SetLength(FVars, N + 1);
  FVars[N] := V;
  Inc(FUnits);
end;

procedure TSpssReader.ReadValueLabels(First: Boolean);
var
  N, Count, I, Offset: LongWord;
  Size, S, J: Integer;
  Raw, Captions: array of string;
  Item: TStatValueLabel;
  IsText: Boolean;
  Bits: QWord;
begin
  N := Next32;
  Need(FPos, Int64(N) * 16);
  Raw := nil;
  Captions := nil;
  SetLength(Raw, N);
  SetLength(Captions, N);
  for J := 0 to Int64(N) - 1 do
  begin
    Raw[J] := RawText(FPos, 8);
    Inc(FPos, 8);
    Size := U8(FPos);
    if not First then
      Captions[J] := Decode(RawText(FPos + 1, Size));
    Inc(FPos, (Size + 8) div 8 * 8);
  end;
  if Next32 <> 4 then
    Fail(cBadFile);
  Count := Next32;
  Need(FPos, Int64(Count) * 4);
  S := Length(FMeta.LabelSets);
  IsText := True;
  for I := 1 to Count do
  begin
    Offset := Next32;
    if not First then
      for J := 0 to High(FVars) do
        if Int64(FVars[J].Offset) + 1 = Offset then
        begin
          FVars[J].LabelSet := S;
          IsText := FVars[J].IsText;
        end;
  end;
  if First then
    Exit;
  SetLength(FMeta.LabelSets, S + 1);
  FMeta.LabelSets[S].Name := 'labels' + IntToStr(S);
  for J := 0 to Int64(N) - 1 do
  begin
    Item := Default(TStatValueLabel);
    Item.IsText := IsText;
    Item.Caption := Captions[J];
    if IsText then
      Item.Text := Decode(Raw[J])
    else
    begin
      Bits := 0;
      Move(Raw[J][1], Bits, 8);
      if FBig then
        Bits := BEtoN(Bits)
      else
        Bits := LEtoN(Bits);
      Item.Number := BitsToDouble(Bits);
    end;
    AddLabel(S, Item);
  end;
end;

procedure TSpssReader.ReadLongNames(const Text: string; Sizes: Boolean);
var
  Start, Stop, Equal, J: SizeInt;
  Key, Value: string;
begin
  { NAME=long name, parted by tabs; the sizes have a zero before the tab }
  Start := 1;
  while Start <= Length(Text) do
  begin
    Stop := Start;
    while (Stop <= Length(Text)) and (Text[Stop] <> #9) do
      Inc(Stop);
    Equal := Start;
    while (Equal < Stop) and (Text[Equal] <> '=') do
      Inc(Equal);
    if Equal = Stop then
      if Trim(UpToZero(System.Copy(Text, Start, Stop - Start))) = '' then
        Break
      else
        Fail(cBadFile);
    Key := System.Copy(Text, Start, Equal - Start);
    Value := UpToZero(System.Copy(Text, Equal + 1, Stop - Equal - 1));
    for J := 0 to High(FVars) do
      if SameText(FVars[J].ShortName, Key) then
        if Sizes then
        begin
          FVars[J].Size := StrToIntDef(Trim(Value), -1);
          if FVars[J].Size < 0 then
            Fail(cBadFile);
          if FVars[J].Format = 'A255' then
            FVars[J].Format := 'A' + IntToStr(FVars[J].Size);
          Break;
        end
        else
          FVars[J].LongName := Value;
    Start := Stop + 1;
  end;
end;

function TSpssReader.FindByLongName(const Name: string): Integer;
var
  J: Integer;
begin
  for J := 0 to High(FVars) do
    if FVars[J].LongName = Name then
      Exit(J);
  Result := -1;
end;

procedure TSpssReader.ReadLongLabels(Pos, Stop: Int64);
var
  J, S: Integer;
  N, I: LongWord;
  Item: TStatValueLabel;

  function Piece: string;
  var
    Size: Int64;
  begin
    if Pos + 4 > Stop then
      Fail(cBadFile);
    Size := U32(Pos);
    Inc(Pos, 4);
    if Pos + Size > Stop then
      Fail(cBadFile);
    Result := RawText(Pos, Size);
    Inc(Pos, Size);
  end;

begin
  while Pos < Stop do
  begin
    J := FindByLongName(Piece);
    S := Length(FMeta.LabelSets);
    if J >= 0 then
    begin
      FVars[J].LabelSet := S;
      SetLength(FMeta.LabelSets, S + 1);
      FMeta.LabelSets[S].Name := 'labels' + IntToStr(S);
    end;
    { the width of the text, then how many }
    Inc(Pos, 4);
    if Pos + 4 > Stop then
      Fail(cBadFile);
    N := U32(Pos);
    Inc(Pos, 4);
    for I := 1 to N do
    begin
      Item := Default(TStatValueLabel);
      Item.IsText := True;
      Item.Text := Decode(Piece);
      Item.Caption := Decode(Piece);
      if J >= 0 then
        AddLabel(S, Item);
    end;
  end;
end;

procedure TSpssReader.ReadLongMissing(Pos, Stop: Int64);
var
  J, I, N: Integer;
  Size: Int64;
begin
  while Pos < Stop do
  begin
    Size := U32(Pos);
    Inc(Pos, 4);
    if Pos + Size + 5 > Stop then
      Fail(cBadFile);
    J := FindByLongName(RawText(Pos, Size));
    Inc(Pos, Size);
    N := U8(Pos);
    Inc(Pos);
    if (N < 1) or (N > 3) then
      Fail(cBadFile);
    if (J >= 0) and not FVars[J].IsText then
      J := -1;
    Size := U32(Pos);
    Inc(Pos, 4);
    for I := 0 to N - 1 do
    begin
      { old versions of PSPP wrote the size before each value }
      if (Size = 8) and (Pos + 4 <= Stop) and (U32(Pos) = 8) then
        Inc(Pos, 4);
      if Pos + Size > Stop then
        Fail(cBadFile);
      if J >= 0 then
        FVars[J].MissingText[I] := Decode(RawText(Pos, Size));
      Inc(Pos, Size);
    end;
    if J >= 0 then
    begin
      FVars[J].MissingCount := N;
      FVars[J].HasRange := False;
    end;
  end;
end;

procedure TSpssReader.ReadDisplay(Pos, Count: Int64);
const
  cMeasures: array[0..3] of string = ('', 'nominal', 'ordinal', 'scale');
var
  J, Step: Integer;
  M: LongWord;
begin
  if (FVars = nil) or ((Count <> 2 * Length(FVars)) and
    (Count <> 3 * Length(FVars))) then
    Exit;
  Step := Count div Length(FVars);
  for J := 0 to High(FVars) do
  begin
    M := U32(Pos + 4 * Int64(Step) * J);
    if M <= High(cMeasures) then
      FVars[J].Measure := cMeasures[M];
  end;
end;

procedure TSpssReader.ReadExtra(First: Boolean);
var
  Kind: LongWord;
  Size, Count, Pos: Int64;
begin
  Kind := Next32;
  Size := Next32;
  Count := Next32;
  Pos := FPos;
  if (Size > 0) and (Count > Length(FData) div Size) then
    Fail(cBadFile);
  Need(Pos, Size * Count);
  Inc(FPos, Size * Count);
  if First then
    case Kind of
      3:
        if Size * Count >= 32 then
          FCharsetCode := U32(Pos + 28);
      4:
        if (Size = 8) and (Count = 3) then
        begin
          FSysMissing := U64(Pos);
          FHighest := U64(Pos + 8);
          FLowest := U64(Pos + 16);
        end;
      20:
        if (Size * Count > 0) and (Size * Count < 64) then
          FCharsetName := UpToZero(TrimRight(RawText(Pos, Size * Count)));
    end
  else
    case Kind of
      11:
        if Size = 4 then
          ReadDisplay(Pos, Count);
      13: ReadLongNames(RawText(Pos, Count), False);
      14: ReadLongNames(RawText(Pos, Count), True);
      21:
        if Size = 1 then
          ReadLongLabels(Pos, Pos + Count)
        else if Count > 0 then
          Fail(cBadFile);
      22:
        if Size = 1 then
          ReadLongMissing(Pos, Pos + Count)
        else if Count > 0 then
          Fail(cBadFile);
    end;
end;

procedure TSpssReader.Scan(First: Boolean);
begin
  FPos := 176;
  repeat
    case Next32 of
      2: ReadVariable(First);
      3: ReadValueLabels(First);
      6: Inc(FPos, 80 * Int64(Next32));
      7: ReadExtra(First);
      999:
      begin
        Inc(FPos, 4);
        Exit;
      end;
    else
      Fail(cBadFile);
    end;
  until False;
end;

procedure TSpssReader.FindCharset;
const
  cCodes: array[0..69] of record
    Code: Word;
    Name: string[16];
  end = (
    (Code: 1; Name: 'IBM037'), (Code: 2; Name: 'WINDOWS-1252'),
    (Code: 3; Name: 'WINDOWS-1252'), (Code: 4; Name: 'CP932'),
    (Code: 437; Name: 'CP437'), (Code: 708; Name: 'ASMO-708'),
    (Code: 737; Name: 'CP737'), (Code: 775; Name: 'CP775'),
    (Code: 850; Name: 'CP850'), (Code: 852; Name: 'CP852'),
    (Code: 855; Name: 'CP855'), (Code: 857; Name: 'CP857'),
    (Code: 858; Name: 'CP858'), (Code: 860; Name: 'CP860'),
    (Code: 861; Name: 'CP861'), (Code: 862; Name: 'CP862'),
    (Code: 863; Name: 'CP863'), (Code: 864; Name: 'CP864'),
    (Code: 865; Name: 'CP865'), (Code: 866; Name: 'CP866'),
    (Code: 869; Name: 'CP869'), (Code: 874; Name: 'CP874'),
    (Code: 932; Name: 'CP932'), (Code: 936; Name: 'CP936'),
    (Code: 949; Name: 'CP949'), (Code: 950; Name: 'BIG-5'),
    (Code: 1200; Name: 'UTF-16LE'), (Code: 1201; Name: 'UTF-16BE'),
    (Code: 1250; Name: 'WINDOWS-1250'), (Code: 1251; Name: 'WINDOWS-1251'),
    (Code: 1252; Name: 'WINDOWS-1252'), (Code: 1253; Name: 'WINDOWS-1253'),
    (Code: 1254; Name: 'WINDOWS-1254'), (Code: 1255; Name: 'WINDOWS-1255'),
    (Code: 1256; Name: 'WINDOWS-1256'), (Code: 1257; Name: 'WINDOWS-1257'),
    (Code: 1258; Name: 'WINDOWS-1258'), (Code: 1361; Name: 'CP1361'),
    (Code: 10000; Name: 'MACROMAN'), (Code: 10004; Name: 'MACARABIC'),
    (Code: 10006; Name: 'MACGREEK'), (Code: 10007; Name: 'MACCYRILLIC'),
    (Code: 10010; Name: 'MACROMANIA'),
    (Code: 10029; Name: 'MACCENTRALEUROPE'),
    (Code: 10079; Name: 'MACICELAND'), (Code: 10081; Name: 'MACTURKISH'),
    (Code: 10082; Name: 'MACCROATIAN'), (Code: 12000; Name: 'UTF-32LE'),
    (Code: 12001; Name: 'UTF-32BE'), (Code: 20127; Name: 'US-ASCII'),
    (Code: 20866; Name: 'KOI8-R'), (Code: 20932; Name: 'EUC-JP'),
    (Code: 21866; Name: 'KOI8-U'), (Code: 28591; Name: 'ISO-8859-1'),
    (Code: 28592; Name: 'ISO-8859-2'), (Code: 28593; Name: 'ISO-8859-3'),
    (Code: 28594; Name: 'ISO-8859-4'), (Code: 28595; Name: 'ISO-8859-5'),
    (Code: 28596; Name: 'ISO-8859-6'), (Code: 28597; Name: 'ISO-8859-7'),
    (Code: 28598; Name: 'ISO-8859-8'), (Code: 28599; Name: 'ISO-8859-9'),
    (Code: 28603; Name: 'ISO-8859-13'), (Code: 28605; Name: 'ISO-8859-15'),
    (Code: 51932; Name: 'EUC-JP'), (Code: 51936; Name: 'GBK'),
    (Code: 51949; Name: 'EUC-KR'), (Code: 54936; Name: 'GB18030'),
    (Code: 65000; Name: 'UTF-7'), (Code: 65001; Name: 'UTF-8'));
var
  I: Integer;
  ByCode: string;
begin
  if FOptions.Encoding <> '' then
  begin
    SetCharset(FOptions.Encoding);
    Exit;
  end;
  ByCode := '';
  for I := 0 to High(cCodes) do
    if cCodes[I].Code = FCharsetCode then
      ByCode := cCodes[I].Name;
  if FCharsetName <> '' then
    try
      SetCharset(FCharsetName);
    except
      on EStatFile do
      begin
        if ByCode = '' then
          raise;
        SetCharset(ByCode);
      end;
    end
  else if ByCode <> '' then
    SetCharset(ByCode)
  else if FCharsetCode <> 0 then
    Fail(cBadCharset);
end;

procedure TSpssReader.MakeColumns;
var
  J, C: Integer;
  Info: TStatColumn;
  Kept: array of TSpssVar;
begin
  { a long text takes several variables of 252 bytes }
  J := 0;
  C := 0;
  SetLength(FColumnOf, Length(FVars));
  Kept := nil;
  while J < Length(FVars) do
  begin
    if FVars[J].Size > 32767 then
      Fail(cBadFile);
    if FVars[J].Size > 255 then
      FVars[J].Segments := (FVars[J].Size + 251) div 252;
    FColumnOf[J] := C;
    Inc(C);
    Info := Default(TStatColumn);
    Info.Name := Decode(FVars[J].LongName);
    Info.Caption := FVars[J].Caption;
    Info.Format := FVars[J].Format;
    Info.Measure := FVars[J].Measure;
    if FVars[J].LabelSet >= 0 then
      Info.LabelSet := 'labels' + IntToStr(FVars[J].LabelSet);
    if FVars[J].IsText then
      AddColumn(Info, tckString, tkNone)
    else
      AddColumn(Info, tckFloat, SpssTime(Info.Format));
    Inc(J, FVars[J].Segments);
  end;
  if (C = 0) or (J > Length(FVars)) then
    Fail(cBadFile);
end;

function TSpssReader.TakeRow: Boolean;
var
  J, K, S, Pos, Used, Unit_, Take, C: Integer;
  Text: string;
  Bits: QWord;
  V: Double;
  Lost: Boolean;
begin
  Inc(FSeen);
  if FSeen <= FSkip then
    Exit(True);
  if FRow >= FLimit then
    Exit(False);
  GrowRows;
  J := 0;
  Pos := 0;
  while J < Length(FVars) do
  begin
    C := FColumnOf[J];
    if not FVars[J].IsText then
    begin
      if FTarget[C] >= 0 then
      begin
        Move(FRowBytes[Pos], Bits, 8);
        if FBig then
          Bits := BEtoN(Bits)
        else
          Bits := LEtoN(Bits);
        Lost := IsMissing(Bits);
        V := BitsToDouble(Bits);
        if not Lost and not FOptions.KeepUserMissing then
          for K := 0 to FVars[J].MissingCount - 1 do
            if (V >= FVars[J].MissingLow[K]) and
              (V <= FVars[J].MissingHigh[K]) then
              Lost := True;
        if Lost then
          PutMissing(C)
        else
          PutNumber(C, V);
      end;
      Inc(Pos, 8);
      Inc(J, FVars[J].Segments);
      Continue;
    end;
    SetLength(Text, FVars[J].Size);
    Used := 0;
    for S := J to J + FVars[J].Segments - 1 do
      for Unit_ := 0 to FVars[S].Width - 1 do
      begin
        { a segment has 255 bytes in room for 256 }
        Take := 8;
        if Unit_ = 31 then
          Take := 7;
        if Take > FVars[J].Size - Used then
          Take := FVars[J].Size - Used;
        if Take > 0 then
          Move(FRowBytes[Pos], Text[Used + 1], Take);
        Inc(Used, Take);
        Inc(Pos, 8);
      end;
    if FTarget[C] >= 0 then
    begin
      SetLength(Text, Used);
      if SameText(FCharset, 'UTF-8') and (System.Pos(#0, Text) > 0) then
        Text := StringReplace(Text, #0, '', [rfReplaceAll]);
      Text := Decode(Text);
      Lost := False;
      if not FOptions.KeepUserMissing then
        if FVars[J].HasRange then
          Lost := (Text >= FVars[J].MissingText[0]) and
            (Text <= FVars[J].MissingText[1])
        else
          for K := 0 to FVars[J].MissingCount - 1 do
            Lost := Lost or (Text = FVars[J].MissingText[K]);
      if Lost then
        PutMissing(C)
      else
        PutText(C, Text);
    end;
    Inc(J, FVars[J].Segments);
  end;
  Inc(FRow);
  Result := (FRow < FLimit);
end;

procedure TSpssReader.ReadPlain;
begin
  while (FRow < FLimit) and (Length(FData) - FPos >= Length(FRowBytes)) do
  begin
    Move(FData[FPos], FRowBytes[0], Length(FRowBytes));
    Inc(FPos, Length(FRowBytes));
    TakeRow;
  end;
end;

function TSpssReader.ReadPacked(const Block: TByteArray;
  Start, Stop: Int64; var Filled: Integer; var Codes: QWord;
  var CodeIndex: Integer): Boolean;
var
  Code: Byte;
  Bits: QWord;
  V: Double;
begin
  { eight codes, then the numbers and texts that some of them ask for }
  Result := True;
  repeat
    if CodeIndex = 8 then
    begin
      if Stop - Start < 8 then
        Exit;
      Move(Block[Start], Codes, 8);
      Inc(Start, 8);
      CodeIndex := 0;
    end;
    Code := PByte(@Codes)[CodeIndex];
    case Code of
      0: Bits := 0;
      252: Exit(False);
      253:
      begin
        if Stop - Start < 8 then
          Exit;
        Move(Block[Start], Bits, 8);
        Inc(Start, 8);
      end;
      254: Bits := QWord($2020202020202020);
      255: Bits := FSysMissing;
    else
      V := Code - FBias;
      Move(V, Bits, 8);
    end;
    Inc(CodeIndex);
    if Code = 0 then
      Continue;
    if Code in [1..251, 255] then
      if FBig then
        Bits := NtoBE(Bits)
      else
        Bits := NtoLE(Bits);
    Move(Bits, FRowBytes[Filled], 8);
    Inc(Filled, 8);
    if Filled = Length(FRowBytes) then
    begin
      Filled := 0;
      if not TakeRow then
        Exit(False);
    end;
  until False;
end;

procedure Inflate(const Data: TByteArray; Pos, Size: Int64;
  var Block: TByteArray);
var
  Source: TMemoryStream;
  Unpack: TDecompressionStream;
begin
  Source := TMemoryStream.Create;
  try
    Source.WriteBuffer(Data[Pos], Size);
    Source.Position := 0;
    Unpack := TDecompressionStream.Create(Source);
    try
      try
        Unpack.ReadBuffer(Block[0], Length(Block));
      except
        on EStreamError do
          raise EStatFile.Create(cBadFile);
      end;
    finally
      Unpack.Free;
    end;
  finally
    Source.Free;
  end;
end;

procedure TSpssReader.ReadZip;
var
  Trailer, TrailerSize, Entry: Int64;
  Blocks, I, Filled, CodeIndex: Integer;
  PackedPos, PackedSize, PlainSize: Int64;
  Codes: QWord;
  Block: TByteArray;
begin
  if Int64(U64(FPos)) <> FPos then
    Fail(cBadFile);
  Trailer := Int64(U64(FPos + 8));
  TrailerSize := Int64(U64(FPos + 16));
  Need(Trailer, TrailerSize);
  if TrailerSize < 24 then
    Fail(cBadFile);
  Blocks := U32(Trailer + 20);
  if Blocks <> (TrailerSize - 24) div 24 then
    Fail(cBadFile);
  Filled := 0;
  CodeIndex := 8;
  Codes := 0;
  Block := nil;
  for I := 0 to Blocks - 1 do
  begin
    Entry := Trailer + 24 + 24 * Int64(I);
    PackedPos := Int64(U64(Entry + 8));
    PlainSize := U32(Entry + 16);
    PackedSize := U32(Entry + 20);
    if PlainSize = 0 then
      Continue;
    Need(PackedPos, PackedSize);
    { zlib packs to a thousandth at best }
    if (PackedSize = 0) or (PlainSize div 1100 > PackedSize) then
      Fail(cBadFile);
    SetLength(Block, PlainSize);
    Inflate(FData, PackedPos, PackedSize, Block);
    if not ReadPacked(Block, 0, PlainSize, Filled, Codes, CodeIndex) then
      Break;
  end;
end;

procedure TSpssReader.Read;
var
  Layout, Packing: LongWord;
  Filled, CodeIndex: Integer;
  Codes: QWord;
begin
  FMeta.Kind := skSpss;
  if RawText(0, 3) <> '$FL' then
    Fail(cBadFile);
  Need(0, 176);
  Layout := U32(64);
  if (Layout <> 2) and (Layout <> 3) then
  begin
    FBig := True;
    Layout := U32(64);
    if (Layout <> 2) and (Layout <> 3) then
      Fail(cBadFile);
  end;
  Packing := U32(72);
  FTotal := LongInt(U32(80));
  FBias := F64(84);
  FSysMissing := QWord($FFEFFFFFFFFFFFFF);
  FHighest := QWord($7FEFFFFFFFFFFFFF);
  FLowest := QWord($FFEFFFFFFFFFFFFE);

  Scan(True);
  FindCharset;
  Scan(False);
  FMeta.FileLabel := Decode(RawText(109, 64));
  MakeColumns;

  { -1: the program did not know it }
  if FTotal >= 0 then
    SetRows(FTotal)
  else
    SetRows(High(Integer));
  SetLength(FRowBytes, 8 * FUnits);
  if FLimit > 0 then
    case Packing of
      0: ReadPlain;
      1:
      begin
        Filled := 0;
        CodeIndex := 8;
        Codes := 0;
        ReadPacked(FData, FPos, Length(FData), Filled, Codes, CodeIndex);
        if (Filled <> 0) and (FRow < FLimit) then
          Fail(cBadFile);
      end;
      2: ReadZip;
    else
      Fail(cBadCompression);
    end;
  if FTotal < 0 then
    FMeta.RowCount := FSeen
  else if FRow <> FLimit then
    Fail(cBadRows);
end;

{ ---- SAS }

type
  TSasRef = record
    Index, Offset, Size: Word;
  end;

  TSasVar = record
    Name, Format, Caption: TSasRef;
    Width, Digits: Word;
    Offset: Int64;
    Size: LongWord;
    IsText: Boolean;
  end;

  TSasPiece = record
    Offset, Size: Int64;
    Packing: Byte;
    IsData: Boolean;
  end;

  TSasPieceKind = (spRowSize, spColumnSize, spFormat, spAttributes, spText,
    spName, spData, spOther);

  TSasReader = class(TReader)
  private
    FWide: Boolean;
    FPageSize, FPageCount, FHeaderSize: Int64;
    FPageHead, FPointerSize, FSignSize: Integer;
    FTransfer: Boolean;
    { columns: declared, and how many of each kind of entry were read }
    FColumns, FNames, FAttributes, FFormats: Integer;
    FVars: array of TSasVar;
    FTexts: array of TSasPiece;
    FRowSize, FRowTotal, FDeleted, FPageRows, FRowsLeft: Int64;
    FRowBytes: TByteArray;
    FBinary: Boolean;
    FReady: Boolean;
    function UWide(Pos: Int64): Int64;
    procedure ReserveVars(Count: Int64);
    function GetRef(Pos: Int64): TSasRef;
    function RefText(const Ref: TSasRef): string;
    function GetPiece(Page: Int64; Index: Integer): TSasPiece;
    procedure CheckPiece(const Piece: TSasPiece; Count: Integer);
    function PieceKind(Pos: Int64): TSasPieceKind;
    procedure ReadPiece(Kind: TSasPieceKind; Pos, Size: Int64);
    procedure ReadRowSize(Pos, Size: Int64);
    procedure FindTexts(Page: Int64);
    procedure ReadPage(Page: Int64);
    procedure ReadMoved(PageIndex, Index: Int64);
    procedure ReadRows(Page, Pos: Int64; Bitmap: Boolean);
    procedure MakeColumns;
    procedure TakeRow(const Bytes: TByteArray; Pos: Int64);
    procedure TakePacked(Pos, Size: Int64);
    procedure Unpack(Pos, Stop: Int64);
    procedure UnpackBinary(Pos, Stop: Int64);
    procedure FindCharset(Code: Byte);
  public
    procedure Read; override;
  end;

function TSasReader.UWide(Pos: Int64): Int64;
begin
  if FWide then
    Result := Int64(U64(Pos))
  else
    Result := U32(Pos);
  if Result < 0 then
    Fail(cBadFile);
end;

procedure TSasReader.ReserveVars(Count: Int64);
begin
  if Count > Length(FData) then
    Fail(cBadFile);
  if Count > Length(FVars) then
    SetLength(FVars, Count);
end;

function TSasReader.GetRef(Pos: Int64): TSasRef;
begin
  Result.Index := U16(Pos);
  Result.Offset := U16(Pos + 2);
  Result.Size := U16(Pos + 4);
end;

function TSasReader.RefText(const Ref: TSasRef): string;
begin
  if Ref.Index >= Length(FTexts) then
    Fail(cBadFile);
  if Ref.Size = 0 then
    Exit('');
  if Int64(Ref.Offset) + Ref.Size > FTexts[Ref.Index].Size then
    Fail(cBadFile);
  Result := Decode(RawText(FTexts[Ref.Index].Offset + Ref.Offset,
    Ref.Size));
end;

function TSasReader.GetPiece(Page: Int64; Index: Integer): TSasPiece;
var
  Pos: Int64;
begin
  Pos := Page + FPageHead + Int64(Index) * FPointerSize;
  Result.Offset := UWide(Pos);
  if FWide then
  begin
    Result.Size := UWide(Pos + 8);
    Pos := Pos + 16;
  end
  else
  begin
    Result.Size := UWide(Pos + 4);
    Pos := Pos + 8;
  end;
  Result.Packing := U8(Pos);
  Result.IsData := U8(Pos + 1) <> 0;
end;

procedure TSasReader.CheckPiece(const Piece: TSasPiece; Count: Integer);
begin
  if (Piece.Offset > FPageSize) or (Piece.Size > FPageSize) or
    (Piece.Offset + Piece.Size > FPageSize) or
    (Piece.Offset < FPageHead + Int64(Count) * FPointerSize) then
    Fail(cBadFile);
  if (Piece.Packing in [0, 2]) and (Piece.Size < FSignSize) then
    Fail(cBadFile);
end;

function TSasReader.PieceKind(Pos: Int64): TSasPieceKind;
var
  Sign, Low: LongWord;
begin
  Sign := U32(Pos);
  if FWide then
  begin
    { the wide signature is FFFFFFFF and the narrow one, or F7F7F7F7 and
      zeros }
    if FBig then
      Low := U32(Pos + 4)
    else
    begin
      Low := Sign;
      Sign := U32(Pos + 4);
      if (Low = $F7F7F7F7) and (Sign = 0) then
        Exit(spRowSize);
      if (Low = $F6F6F6F6) and (Sign = 0) then
        Exit(spColumnSize);
    end;
    if Sign = $FFFFFFFF then
      Sign := Low
    else if not (FBig and ((Sign = $F7F7F7F7) or (Sign = $F6F6F6F6))) then
      Exit(spData);
  end;
  case Sign of
    $F7F7F7F7: Result := spRowSize;
    $F6F6F6F6: Result := spColumnSize;
    $FFFFFC00, $FFFFFFFE: Result := spOther;
    $FFFFFBFE: Result := spFormat;
    $FFFFFFFC: Result := spAttributes;
    $FFFFFFFD: Result := spText;
    $FFFFFFFF: Result := spName;
  else
    if (Sign and $FFFFFFF8) = $FFFFFFF8 then
      Result := spOther
    else
      Result := spData;
  end;
end;

procedure TSasReader.ReadRowSize(Pos, Size: Int64);
var
  Ref: TSasRef;
begin
  if (FWide and (Size < 250)) or (Size < 190) then
    Fail(cBadFile);
  if FWide then
  begin
    FRowSize := UWide(Pos + 40);
    FRowTotal := UWide(Pos + 48);
    FDeleted := UWide(Pos + 56);
    FPageRows := UWide(Pos + 120);
  end
  else
  begin
    FRowSize := UWide(Pos + 20);
    FRowTotal := UWide(Pos + 24);
    FDeleted := UWide(Pos + 28);
    FPageRows := UWide(Pos + 60);
  end;
  if (FDeleted > FRowTotal) or (FRowTotal > High(Integer)) or
    (FRowSize > 1 shl 30) then
    Fail(cBadFile);
  Ref := GetRef(Pos + Size - 130);
  if Ref.Size > 0 then
    FMeta.FileLabel := RefText(Ref);
  Ref := GetRef(Pos + Size - 118);
  if Ref.Size > 0 then
    FBinary := RefText(Ref) = 'SASYZCR2';
  SetLength(FRowBytes, FRowSize);
  SetRows(FRowTotal - FDeleted);
  FRowsLeft := FSkip;
end;

procedure TSasReader.ReadPiece(Kind: TSasPieceKind; Pos, Size: Int64);
var
  I, Count, Step: Integer;
  P: Int64;
begin
  if Size < 2 + FSignSize then
    Fail(cBadFile);
  if (Kind in [spName, spAttributes]) and
    (U16(Pos + FSignSize) <> Size - 4 - 2 * FSignSize) then
    Fail(cBadFile);
  P := Pos + FSignSize + 8;
  case Kind of
    spRowSize: ReadRowSize(Pos, Size);
    spColumnSize:
    begin
      if (FColumns > 0) or FReady or (Size < 2 * FSignSize) then
        Fail(cBadFile);
      ReserveVars(UWide(Pos + FSignSize));
      FColumns := UWide(Pos + FSignSize);
    end;
    spName:
    begin
      Count := (Size - 12 - 2 * FSignSize) div 8;
      if Count < 0 then
        Fail(cBadFile);
      ReserveVars(Int64(FNames) + Count);
      for I := FNames to FNames + Count - 1 do
      begin
        FVars[I].Name := GetRef(P);
        Inc(P, 8);
      end;
      Inc(FNames, Count);
    end;
    spAttributes:
    begin
      if FReady then
        Fail(cBadFile);
      Step := FSignSize + 8;
      Count := (Size - 12 - 2 * FSignSize) div Step;
      if Count < 0 then
        Fail(cBadFile);
      ReserveVars(Int64(FAttributes) + Count);
      for I := FAttributes to FAttributes + Count - 1 do
      begin
        FVars[I].Offset := UWide(P);
        FVars[I].Size := U32(P + FSignSize);
        case U8(P + FSignSize + 6) of
          1: FVars[I].IsText := False;
          2: FVars[I].IsText := True;
        else
          Fail(cBadFile);
        end;
        Inc(P, Step);
      end;
      Inc(FAttributes, Count);
    end;
    spFormat:
    begin
      if (Size < 46) or (FWide and (Size < 58)) then
        Fail(cBadFile);
      ReserveVars(Int64(FFormats) + 1);
      { the wide one has the same fields 12 bytes later }
      P := Pos;
      if FWide then
        P := Pos + 12;
      FVars[FFormats].Width := U16(P + 12);
      FVars[FFormats].Digits := U16(P + 14);
      FVars[FFormats].Format := GetRef(P + 34);
      FVars[FFormats].Caption := GetRef(P + 40);
      Inc(FFormats);
    end;
    spData: Fail(cBadFile);
  end;
end;

procedure TSasReader.FindTexts(Page: Int64);
var
  I, Count, N: Integer;
  Piece: TSasPiece;
begin
  Count := U16(Page + FPageHead - 4);
  if FPageHead + Int64(Count) * FPointerSize > FPageSize then
    Fail(cBadFile);
  for I := 0 to Count - 1 do
  begin
    Piece := GetPiece(Page, I);
    if (Piece.Size = 0) or (Piece.Packing in [1, 3]) then
      Continue;
    CheckPiece(Piece, Count);
    if not (Piece.Packing in [0, 2, 4, 5, 6, 9, 13]) then
      Fail(cBadCompression);
    if (Piece.Packing <> 0) or
      (PieceKind(Page + Piece.Offset) <> spText) then
      Continue;
    if U16(Page + Piece.Offset + FSignSize) <>
      Piece.Size - 4 - 2 * FSignSize then
      Fail(cBadFile);
    N := Length(FTexts);
    SetLength(FTexts, N + 1);
    FTexts[N].Offset := Page + Piece.Offset + FSignSize;
    FTexts[N].Size := Piece.Size - FSignSize;
  end;
end;

procedure TSasReader.MakeColumns;
var
  I: Integer;
  Info: TStatColumn;
begin
  if FReady then
    Exit;
  FReady := True;
  for I := 0 to FColumns - 1 do
  begin
    if (not FVars[I].IsText and ((FVars[I].Size < 3) or
      (FVars[I].Size > 8))) or (FVars[I].Size > 32767) or
      (FVars[I].Offset > FRowSize) or
      (FVars[I].Offset + FVars[I].Size > FRowSize) then
      Fail(cBadFile);
    Info := Default(TStatColumn);
    Info.Name := RefText(FVars[I].Name);
    Info.Format := RefText(FVars[I].Format);
    if (FVars[I].Width = 0) and (FVars[I].Digits > 0) then
      Fail(cBadFile);
    { a name with a dot is a whole format already }
    if System.Pos('.', Info.Format) = 0 then
      if FVars[I].Digits > 0 then
        Info.Format := Info.Format + IntToStr(FVars[I].Width) + '.' +
          IntToStr(FVars[I].Digits)
      else if FVars[I].Width > 0 then
        Info.Format := Info.Format + IntToStr(FVars[I].Width) + '.'
      else if Info.Format <> '' then
        Info.Format := Info.Format + '.';
    Info.Caption := RefText(FVars[I].Caption);
    if FVars[I].IsText then
      AddColumn(Info, tckString, tkNone)
    else
      AddColumn(Info, tckFloat, SasTime(Info.Format));
  end;
end;

procedure TSasReader.TakeRow(const Bytes: TByteArray; Pos: Int64);
var
  C, K, Size: Integer;
  At: Int64;
  Bits: QWord;
  Text: string;
begin
  if FRow >= FLimit then
    Exit;
  if FRowsLeft > 0 then
  begin
    Dec(FRowsLeft);
    Exit;
  end;
  GrowRows;
  for C := 0 to FColumns - 1 do
  begin
    if FTarget[C] < 0 then
      Continue;
    At := Pos + FVars[C].Offset;
    Size := FVars[C].Size;
    if FVars[C].IsText then
    begin
      SetLength(Text, Size);
      if Size > 0 then
        Move(Bytes[At], Text[1], Size);
      PutText(C, Decode(Text));
      Continue;
    end;
    { the last bytes of the fraction may be left out }
    Bits := 0;
    for K := 0 to Size - 1 do
      if FBig then
        Bits := (Bits shl 8) or Bytes[At + K]
      else
        Bits := (Bits shl 8) or Bytes[At + Size - 1 - K];
    Bits := Bits shl (8 * (8 - Size));
    if (Bits and QWord($7FFFFFFFFFFFFFFF)) > QWord($7FF0000000000000) then
      PutMissing(C)
    else
      PutNumber(C, BitsToDouble(Bits));
  end;
  Inc(FRow);
end;

{ run lengths: COMPRESS=CHAR }
procedure TSasReader.Unpack(Pos, Stop: Int64);
var
  Command, Count, Extra: Integer;
  Filler: Byte;
  Used: Int64;
  Literal: Boolean;

  function Take: Integer;
  begin
    if Pos >= Stop then
      Fail(cBadRowLength);
    Result := FData[Pos];
    Inc(Pos);
  end;

begin
  Used := 0;
  while Pos < Stop do
  begin
    Command := Take;
    Extra := Command and 15;
    Command := Command shr 4;
    Literal := False;
    Filler := 0;
    Count := 0;
    case Command of
      0, 1:
      begin
        Literal := True;
        Count := Take + 64 + Extra * 256 + Command * 4096;
      end;
      2:
      begin
        Literal := True;
        Count := Extra + 96;
      end;
      4:
      begin
        Count := Take + 18 + Extra * 256;
        Filler := Take;
      end;
      5, 6, 7: Count := Take + 17 + Extra * 256;
      8:
      begin
        Literal := True;
        Count := Extra + 1;
      end;
      9, 10, 11:
      begin
        Literal := True;
        Count := Extra + 17 + 16 * (Command - 9);
      end;
      12:
      begin
        Filler := Take;
        Count := Extra + 3;
      end;
      13, 14, 15: Count := Extra + 2;
    end;
    case Command of
      5, 13: Filler := Ord('@');
      6, 14: Filler := Ord(' ');
    end;
    if (Used + Count > FRowSize) or (Literal and (Pos + Count > Stop)) then
      Fail(cBadRowLength);
    if Count = 0 then
      Continue;
    if Literal then
    begin
      Move(FData[Pos], FRowBytes[Used], Count);
      Inc(Pos, Count);
    end
    else
      FillChar(FRowBytes[Used], Count, Filler);
    Inc(Used, Count);
  end;
  if Used <> FRowSize then
    Fail(cBadRowLength);
end;

{ Ross data compression: COMPRESS=BINARY }
procedure TSasReader.UnpackBinary(Pos, Stop: Int64);
var
  Flags, I, Mark, Low, Count, Back: Integer;
  Used: Int64;
  Filler: Byte;

  function Take: Integer;
  begin
    if Pos >= Stop then
      Fail(cBadRowLength);
    Result := FData[Pos];
    Inc(Pos);
  end;

begin
  Used := 0;
  while Pos + 2 <= Stop do
  begin
    Flags := Take shl 8;
    Flags := Flags or Take;
    for I := 15 downto 0 do
    begin
      if Flags and (1 shl I) = 0 then
      begin
        if Pos >= Stop then
          Break;
        if Used >= FRowSize then
          Fail(cBadRowLength);
        FRowBytes[Used] := FData[Pos];
        Inc(Pos);
        Inc(Used);
        Continue;
      end;
      Mark := Take;
      Low := Take;
      Back := 0;
      Filler := 0;
      case Mark shr 4 of
        0:
        begin
          Count := 3 + Mark;
          Filler := Low;
        end;
        1:
        begin
          Count := 19 + (Mark and 15) + Low * 16;
          Filler := Take;
        end;
        2:
        begin
          Back := 3 + (Mark and 15) + Low * 16;
          Count := 16 + Take;
        end;
      else
        Back := 3 + (Mark and 15) + Low * 16;
        Count := Mark shr 4;
      end;
      if (Used + Count > FRowSize) or (Back > Used) or
        ((Back > 0) and (Count > Back)) then
        Fail(cBadRowLength);
      if Back > 0 then
        Move(FRowBytes[Used - Back], FRowBytes[Used], Count)
      else
        FillChar(FRowBytes[Used], Count, Filler);
      Inc(Used, Count);
    end;
  end;
  if Used <> FRowSize then
    Fail(cBadRowLength);
end;

procedure TSasReader.TakePacked(Pos, Size: Int64);
begin
  if FRow >= FLimit then
    Exit;
  if FBinary then
    UnpackBinary(Pos, Pos + Size)
  else
    Unpack(Pos, Pos + Size);
  TakeRow(FRowBytes, 0);
end;

{ a row that was moved to another page when it got longer }
procedure TSasReader.ReadMoved(PageIndex, Index: Int64);
var
  Page: Int64;
  Kind, Count: Word;
  Piece: TSasPiece;
begin
  if (PageIndex < 0) or (PageIndex >= FPageCount) then
    Fail(cBadFile);
  Page := FHeaderSize + PageIndex * FPageSize;
  Need(Page, FPageSize);
  Kind := U16(Page + FPageHead - 8);
  Count := U16(Page + FPageHead - 4);
  if (Kind and $0F00 = $0100) or (Kind and $9000 <> 0) or (Index < 0) or
    (Index >= Count) or
    (FPageHead + (Index + 1) * FPointerSize > FPageSize) then
    Fail(cReadError);
  Piece := GetPiece(Page, Index);
  CheckPiece(Piece, Count);
  MakeColumns;
  case Piece.Packing of
    2:
    begin
      if not Piece.IsData or
        (PieceKind(Page + Piece.Offset) <> spData) then
        Fail(cReadError);
      if Piece.Size <> FRowSize then
        Fail(cBadRowLength);
      TakeRow(FData, Page + Piece.Offset);
    end;
    6: TakePacked(Page + Piece.Offset, Piece.Size);
  else
    Fail(cBadCompression);
  end;
end;

procedure TSasReader.ReadRows(Page, Pos: Int64; Bitmap: Boolean);
var
  I, Count, Unused, Bits: Int64;
begin
  Bits := 0;
  Count := 0;
  if Bitmap then
  begin
    { one bit for each row after the free space: is it deleted? }
    if FWide then
      Unused := UWide(Page + 24)
    else
      Unused := UWide(Page + 12);
    Count := FPageRows;
    if Count > FRowTotal then
      Count := FRowTotal;
    if (Unused > FPageSize) or (Count * FRowSize > FPageSize) then
      Fail(cBadFile);
    Bits := Pos + Count * FRowSize + Unused;
    if Bits + (Count + 7) div 8 > Page + FPageSize then
      Fail(cBadFile);
  end;
  for I := 0 to FPageRows - 1 do
  begin
    if FRow >= FLimit then
      Exit;
    if Pos + FRowSize > Page + FPageSize then
      Fail(cBadRowLength);
    if Bitmap and (I >= Count) then
      Fail(cBadFile);
    if not Bitmap or (FData[Bits + I div 8] and ($80 shr (I and 7)) = 0) then
      TakeRow(FData, Pos);
    Inc(Pos, FRowSize);
  end;
end;

procedure TSasReader.ReadPage(Page: Int64);
var
  Kind, Count: Word;
  I: Integer;
  Pos: Int64;
  Filler: LongWord;
  Piece: TSasPiece;
  Sort: TSasPieceKind;
begin
  Kind := U16(Page + FPageHead - 8);
  if Kind and $0F00 = $0100 then
  begin
    FPageRows := U16(Page + FPageHead - 6);
    MakeColumns;
    ReadRows(Page, Page + FPageHead, Kind and $80 <> 0);
    Exit;
  end;
  if Kind and $9000 <> 0 then
    Exit;
  Count := U16(Page + FPageHead - 4);
  if FPageHead + Int64(Count) * FPointerSize > FPageSize then
    Fail(cBadFile);
  for I := 0 to Count - 1 do
  begin
    Piece := GetPiece(Page, I);
    if (Piece.Size = 0) or (Piece.Packing = 1) then
      Continue;
    if Piece.Packing = 3 then
    begin
      ReadMoved(Piece.Offset - 1, Piece.Size - 1);
      Continue;
    end;
    CheckPiece(Piece, Count);
    case Piece.Packing of
      0:
      begin
        Sort := PieceKind(Page + Piece.Offset);
        if Piece.IsData and (Sort = spData) then
        begin
          if Piece.Size <> FRowSize then
            Fail(cBadRowLength);
          MakeColumns;
          TakeRow(FData, Page + Piece.Offset);
        end
        else if Sort <> spText then
          ReadPiece(Sort, Page + Piece.Offset, Piece.Size);
      end;
      4:
      begin
        MakeColumns;
        TakePacked(Page + Piece.Offset, Piece.Size);
      end;
      2, 5, 6, 9, 13: ;
    else
      Fail(cBadCompression);
    end;
  end;
  if Kind and $0F00 = $0200 then
  begin
    { rows after the pieces; Stat/Transfer does not align them }
    Pos := FPageHead + Int64(Count) * FPointerSize;
    if (Pos mod 8 = 4) and (Pos + 4 <= FPageSize) then
    begin
      Filler := U32(Page + Pos);
      if (Filler = 0) or (Filler = $20202020) or not FTransfer then
        Inc(Pos, 4);
    end;
    MakeColumns;
    ReadRows(Page, Page + Pos, Kind and $80 <> 0);
  end;
end;

procedure TSasReader.FindCharset(Code: Byte);
const
  cCodes: array[0..63] of record
    Code: Byte;
    Name: string[14];
  end = (
    (Code: 0; Name: 'WINDOWS-1252'), (Code: 20; Name: 'UTF-8'),
    (Code: 28; Name: 'US-ASCII'), (Code: 29; Name: 'ISO-8859-1'),
    (Code: 30; Name: 'ISO-8859-2'), (Code: 31; Name: 'ISO-8859-3'),
    (Code: 32; Name: 'ISO-8859-4'), (Code: 33; Name: 'ISO-8859-5'),
    (Code: 34; Name: 'ISO-8859-6'), (Code: 35; Name: 'ISO-8859-7'),
    (Code: 36; Name: 'ISO-8859-8'), (Code: 37; Name: 'ISO-8859-9'),
    (Code: 38; Name: 'ISO-8859-10'), (Code: 39; Name: 'ISO-8859-11'),
    (Code: 40; Name: 'ISO-8859-15'), (Code: 41; Name: 'CP437'),
    (Code: 42; Name: 'CP850'), (Code: 43; Name: 'CP852'),
    (Code: 44; Name: 'CP857'), (Code: 45; Name: 'CP858'),
    (Code: 46; Name: 'CP862'), (Code: 47; Name: 'CP864'),
    (Code: 48; Name: 'CP865'), (Code: 49; Name: 'CP866'),
    (Code: 50; Name: 'CP869'), (Code: 51; Name: 'CP874'),
    (Code: 55; Name: 'CP720'), (Code: 56; Name: 'CP737'),
    (Code: 57; Name: 'CP775'), (Code: 58; Name: 'CP860'),
    (Code: 59; Name: 'CP863'), (Code: 60; Name: 'WINDOWS-1250'),
    (Code: 61; Name: 'WINDOWS-1251'), (Code: 62; Name: 'WINDOWS-1252'),
    (Code: 63; Name: 'WINDOWS-1253'), (Code: 64; Name: 'WINDOWS-1254'),
    (Code: 65; Name: 'WINDOWS-1255'), (Code: 66; Name: 'WINDOWS-1256'),
    (Code: 67; Name: 'WINDOWS-1257'), (Code: 68; Name: 'WINDOWS-1258'),
    (Code: 69; Name: 'MACROMAN'), (Code: 70; Name: 'MACARABIC'),
    (Code: 72; Name: 'MACGREEK'), (Code: 75; Name: 'MACTURKISH'),
    (Code: 118; Name: 'CP950'), (Code: 123; Name: 'BIG-5'),
    (Code: 125; Name: 'GB18030'), (Code: 126; Name: 'WINDOWS-936'),
    (Code: 134; Name: 'EUC-JP'), (Code: 136; Name: 'CP932'),
    (Code: 138; Name: 'CP932'), (Code: 140; Name: 'EUC-KR'),
    (Code: 141; Name: 'CP949'), (Code: 142; Name: 'CP949'),
    (Code: 163; Name: 'MACICELAND'), (Code: 167; Name: 'ISO-2022-JP'),
    (Code: 168; Name: 'ISO-2022-KR'), (Code: 204; Name: 'WINDOWS-1252'),
    (Code: 205; Name: 'GB18030'), (Code: 227; Name: 'ISO-8859-14'),
    (Code: 242; Name: 'ISO-8859-13'), (Code: 245; Name: 'MACCROATIAN'),
    (Code: 246; Name: 'MACCYRILLIC'), (Code: 247; Name: 'MACROMANIA'));
var
  I: Integer;
begin
  if FOptions.Encoding <> '' then
  begin
    SetCharset(FOptions.Encoding);
    Exit;
  end;
  for I := 0 to High(cCodes) do
    if cCodes[I].Code = Code then
    begin
      SetCharset(cCodes[I].Name);
      if Code = 0 then
        FMeta.Encoding := '';
      Exit;
    end;
  Fail(cBadCharset);
end;

procedure TSasReader.Read;
var
  Pos, I, LastSeen, Extra: Int64;
  Kind: Word;
  Release: string;
begin
  FMeta.Kind := skSas;
  Need(0, 164);
  FWide := U8(32) = $33;
  case U8(37) of
    0: FBig := True;
    1: FBig := False;
  else
    Fail(cBadFile);
  end;
  FindCharset(U8(70));
  FMeta.TableName := Decode(RawText(92, 32));
  Pos := 164 + 32;
  if U8(35) = $33 then
    Inc(Pos, 4);
  FHeaderSize := U32(Pos);
  FPageSize := U32(Pos + 4);
  if (FHeaderSize < 1024) or (FHeaderSize > 1 shl 24) or
    (FPageSize < 1024) or (FPageSize > 1 shl 24) then
    Fail(cBadFile);
  FPageCount := UWide(Pos + 8);
  FPageHead := 24;
  FPointerSize := 12;
  FSignSize := 4;
  Inc(Pos, 12 + 8);
  if FWide then
  begin
    FPageHead := 40;
    FPointerSize := 24;
    FSignSize := 8;
    Inc(Pos, 4);
  end;
  if FPageCount > (Length(FData) - FHeaderSize) div FPageSize then
    Fail(cReadError);
  Release := RawText(Pos, 8);
  FTransfer := (Release[1] in ['8', '9']) and
    (System.Copy(Release, 2, 5) = '.0000') and (Release[8] in ['0', 'K']);

  { the texts first: names and labels point into them. They are on the
    pages before the first one with rows, and on some at the end }
  LastSeen := 0;
  while LastSeen < FPageCount do
  begin
    Pos := FHeaderSize + LastSeen * FPageSize;
    Kind := U16(Pos + FPageHead - 8);
    if Kind and $0F00 = $0100 then
      Break;
    if Kind and $9000 = 0 then
      FindTexts(Pos);
    Inc(LastSeen);
  end;
  Extra := 0;
  for I := FPageCount - 1 downto LastSeen + 1 do
  begin
    Pos := FHeaderSize + I * FPageSize;
    Kind := U16(Pos + FPageHead - 8);
    if Kind and $0F00 = $0100 then
      if Extra > 0 then
        Break
      else
        Continue;
    if Kind and $9000 <> 0 then
      Continue;
    FindTexts(Pos);
    Inc(Extra);
  end;

  for I := 0 to FPageCount - 1 do
  begin
    ReadPage(FHeaderSize + I * FPageSize);
    if (FLimit > 0) and (FRow >= FLimit) then
      Break;
  end;
  MakeColumns;
  if FRow <> FLimit then
    Fail(cBadRows);
end;

{ ---- the interface }

const
  cSasMagicEnd: array[0..3] of Byte = ($18, $1F, $10, $11);

function HasZeros(const Data: TByteArray): Boolean;
var
  I: Integer;
begin
  for I := 0 to 11 do
    if Data[I] <> 0 then
      Exit(False);
  Result := CompareByte(Data[28], cSasMagicEnd, 4) = 0;
end;

function ReadStatBytes(const Data: TByteArray; out Meta: TStatMeta;
  const Options: TStatOptions): TTable;
var
  Reader: TReader;
begin
  if (Length(Data) >= 164) and HasZeros(Data) then
    Reader := TSasReader.Create(Data, Options)
  else if (Length(Data) > 4) and (Data[0] = Ord('$')) then
    Reader := TSpssReader.Create(Data, Options)
  else if (Length(Data) > 10) and (((Data[0] >= 104) and (Data[0] <= 115)) or
    (Data[0] = Ord('<'))) then
    Reader := TStataReader.Create(Data, Options)
  else
    raise EStatFile.Create(cBadFile);
  try
    Reader.Read;
    Reader.Finish;
    Meta := Reader.FMeta;
    Result := Reader.FTable;
  finally
    Reader.Free;
  end;
end;

function ReadFileOf(const FileName: string; Kind: TStatKind;
  out Meta: TStatMeta; const Options: TStatOptions): TTable;
var
  Stream: TFileStream;
  Data: TByteArray;
begin
  Data := nil;
  Stream := TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
  try
    if Stream.Size > High(LongInt) then
      raise EStatFile.Create('The file is too large');
    SetLength(Data, Stream.Size);
    if Data <> nil then
      Stream.ReadBuffer(Data[0], Length(Data));
  finally
    Stream.Free;
  end;
  Result := ReadStatBytes(Data, Meta, Options);
  if Meta.Kind <> Kind then
    raise EStatFile.Create(cBadFile);
end;

function ReadStata(const FileName: string; out Meta: TStatMeta): TTable;
begin
  Result := ReadFileOf(FileName, skStata, Meta, StatOptions);
end;

function ReadStata(const FileName: string; out Meta: TStatMeta;
  const Options: TStatOptions): TTable;
begin
  Result := ReadFileOf(FileName, skStata, Meta, Options);
end;

function ReadSpss(const FileName: string; out Meta: TStatMeta): TTable;
begin
  Result := ReadFileOf(FileName, skSpss, Meta, StatOptions);
end;

function ReadSpss(const FileName: string; out Meta: TStatMeta;
  const Options: TStatOptions): TTable;
begin
  Result := ReadFileOf(FileName, skSpss, Meta, Options);
end;

function ReadSas(const FileName: string; out Meta: TStatMeta): TTable;
begin
  Result := ReadFileOf(FileName, skSas, Meta, StatOptions);
end;

function ReadSas(const FileName: string; out Meta: TStatMeta;
  const Options: TStatOptions): TTable;
begin
  Result := ReadFileOf(FileName, skSas, Meta, Options);
end;

function FindColumn(const Meta: TStatMeta; const Name: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(Meta.Columns) do
    if Meta.Columns[I].Name = Name then
      Exit(I);
  Result := -1;
end;

{ -1 for none }
function LabelSetOf(const Meta: TStatMeta; const Column: string): Integer;
var
  C, I: Integer;
begin
  C := FindColumn(Meta, Column);
  if (C >= 0) and (Meta.Columns[C].LabelSet <> '') then
    for I := 0 to High(Meta.LabelSets) do
      if Meta.LabelSets[I].Name = Meta.Columns[C].LabelSet then
        Exit(I);
  Result := -1;
end;

function ValueLabel(const Meta: TStatMeta; const Column: string;
  Value: Double): string;
var
  S, I: Integer;
begin
  S := LabelSetOf(Meta, Column);
  if S >= 0 then
    for I := 0 to High(Meta.LabelSets[S].Items) do
      with Meta.LabelSets[S].Items[I] do
        if not IsText and (Number = Value) then
          Exit(Caption);
  Result := '';
end;

function ValueLabel(const Meta: TStatMeta; const Column, Value: string):
  string;
var
  S, I: Integer;
begin
  S := LabelSetOf(Meta, Column);
  if S >= 0 then
    for I := 0 to High(Meta.LabelSets[S].Items) do
      with Meta.LabelSets[S].Items[I] do
        if IsText and (Text = Value) then
          Exit(Caption);
  Result := '';
end;

{ replaces the values of a column by the captions and makes categories }
procedure LabelColumn(var T: TTable; C: Integer; const Labels:
  TStatLabelSet);
var
  R, I, N, At: Integer;
  Old, New: TTableColumn;
  { the category of a value, and of a caption }
  ByValue, ByCaption: THashMap;
  Found: Double;
  Known, Labelled: Boolean;
  { of the categories: is it a number without a label, and which }
  Bare: array of Boolean;
  Numbers: TTableColumnData;
  Name: string;
  V: Double;
  Order, Place: TIntArray;

  { numbers before texts }
  function Before(A, B: Integer): Boolean;
  begin
    if Bare[A] <> Bare[B] then
      Result := Bare[A]
    else if Bare[A] then
      Result := Numbers[A] < Numbers[B]
    else
      Result := New.Categories[A] < New.Categories[B];
  end;

  procedure SortNames(Lo, Hi: Integer);
  var
    L, H, Swap, Pivot: Integer;
  begin
    L := Lo;
    H := Hi;
    Pivot := Order[(Lo + Hi) div 2];
    repeat
      while Before(Order[L], Pivot) do
        Inc(L);
      while Before(Pivot, Order[H]) do
        Dec(H);
      if L <= H then
      begin
        Swap := Order[L];
        Order[L] := Order[H];
        Order[H] := Swap;
        Inc(L);
        Dec(H);
      end;
    until L > H;
    if Lo < H then
      SortNames(Lo, H);
    if L < Hi then
      SortNames(L, Hi);
  end;

begin
  Old := T.Columns[C];
  New := Default(TTableColumn);
  New.Name := Old.Name;
  New.Kind := tckCategory;
  SetLength(New.Ints, T.RowCount);
  HashMap.HashMapInit(ByValue);
  HashMap.HashMapInit(ByCaption);
  N := 0;
  Bare := nil;
  Numbers := nil;
  V := 0;
  for R := 0 to T.RowCount - 1 do
  begin
    if Tables.TableIsMissing(T, R, Old.Name) then
    begin
      New.Ints[R] := cTableMissing;
      Continue;
    end;
    if Old.Kind = tckString then
      Known := HashMap.HashMapGetString(ByValue, Old.Text[R], Found)
    else
    begin
      if Old.Kind = tckFloat then
        V := Old.Data[R]
      else
        V := Old.Ints[R];
      Known := HashMap.HashMapGetDouble(ByValue, V, Found);
    end;
    if Known then
    begin
      New.Ints[R] := Trunc(Found);
      Continue;
    end;
    Labelled := False;
    for I := 0 to High(Labels.Items) do
      if Labels.Items[I].IsText <> (Old.Kind = tckString) then
        Continue
      else if ((Old.Kind = tckString) and
        (Labels.Items[I].Text = Old.Text[R])) or
        ((Old.Kind <> tckString) and (Labels.Items[I].Number = V)) then
      begin
        Name := Labels.Items[I].Caption;
        Labelled := True;
      end;
    if not Labelled then
      Name := Tables.TableCellText(T, R, Old.Name);
    if not HashMap.HashMapGetString(ByCaption, Name, Found) then
    begin
      Found := N;
      if N = Length(New.Categories) then
      begin
        SetLength(New.Categories, 2 * N + 8);
        SetLength(Bare, 2 * N + 8);
        SetLength(Numbers, 2 * N + 8);
      end;
      New.Categories[N] := Name;
      Bare[N] := not Labelled and (Old.Kind <> tckString);
      Numbers[N] := V;
      Inc(N);
      HashMap.HashMapPutString(ByCaption, Name, Found);
    end;
    if Old.Kind = tckString then
      HashMap.HashMapPutString(ByValue, Old.Text[R], Found)
    else
      HashMap.HashMapPutDouble(ByValue, V, Found);
    New.Ints[R] := Trunc(Found);
  end;
  SetLength(New.Categories, N);
  if N > 1 then
  begin
    Order := nil;
    Place := nil;
    SetLength(Order, N);
    SetLength(Place, N);
    for I := 0 to N - 1 do
      Order[I] := I;
    SortNames(0, N - 1);
    Old.Categories := New.Categories;
    New.Categories := nil;
    SetLength(New.Categories, N);
    for I := 0 to N - 1 do
    begin
      At := Order[I];
      New.Categories[I] := Old.Categories[At];
      Place[At] := I;
    end;
    for R := 0 to T.RowCount - 1 do
      if New.Ints[R] <> cTableMissing then
        New.Ints[R] := Place[New.Ints[R]];
  end;
  T.Columns[C] := New;
end;

function SetValueLabels(const T: TTable; const Meta: TStatMeta): TTable;
var
  C, S: Integer;
begin
  Result := Tables.TableCopy(T);
  for C := 0 to High(Result.Columns) do
  begin
    S := LabelSetOf(Meta, Result.Columns[C].Name);
    if (S >= 0) and (Length(Meta.LabelSets[S].Items) > 0) then
      LabelColumn(Result, C, Meta.LabelSets[S]);
  end;
end;

procedure UseColumnLabels(var T: TTable; const Meta: TStatMeta);
var
  I, C: Integer;
begin
  for I := 0 to High(T.Columns) do
  begin
    C := FindColumn(Meta, T.Columns[I].Name);
    if (C >= 0) and (Meta.Columns[C].Caption <> '') then
      T.Columns[I].Name := Meta.Columns[C].Caption;
  end;
end;

initialization
  Encodings.RegisterEncodings;

end.
