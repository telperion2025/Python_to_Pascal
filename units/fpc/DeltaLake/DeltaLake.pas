unit DeltaLake;

{ DeltaLake - tables in a folder that keep all their versions, as in the
  Python package deltalake. Each write adds a Parquet file and a line in the
  log of the folder; what was there before can still be read.

    DeltaLake.WriteDeltaLake('data/temps_lake', T);
    DeltaLake.WriteDeltaLake('data/temps_lake', First, dmOverwrite);
    DeltaLake.WriteDeltaLake('data/temps_lake', More, dmAppend);
    Now_ := DeltaLake.ReadDeltaLake('data/temps_lake');
    Before := DeltaLake.ReadDeltaLake('data/temps_lake', 0);

  TDeltaTable gives the files, the types and the history of a version.

  Tables that are divided into folders by the value of a column are read but
  not written. Columns of the kind tckCategory are written as text;
  tckDuration cannot be written, for the format has no such type.
  Differences from the package: an append needs the same columns with the
  same types in the same order. The whole log must be there, that is, a table
  whose old entries were removed after a checkpoint is refused, and so are
  tables with features like deletion vectors and column mapping. The rows of
  a table with several files come in the order in which they were written.

  Own code after the public description (delta-io/delta, PROTOCOL.md).

  Goldens: src/deltalake_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Json, Tables;

type
  EDeltaError = class(Exception);
  EDeltaSchemaError = class(EDeltaError);
  EDeltaNotFound = class(EDeltaError);

  { dmError: only where no table is yet; dmIgnore: leave a table that is
    there as it is }
  TDeltaMode = (dmError, dmAppend, dmOverwrite, dmIgnore);

  TDeltaCommit = record
    Version: Int64;
    { UTC }
    Time: TDateTime;
    { WRITE, DELETE, .. }
    Operation: string;
    { Append, Overwrite, ..; '' when it was not noted }
    Mode: string;
    Engine: string;
  end;

  TDeltaFile = record
    { relative to the folder }
    Path: string;
    Size: Int64;
    { of a table that is divided: the columns and their values }
    Partition: TJsonValue;
  end;

  TDeltaTable = class
  private
    FFolder: string;
    FVersion: Int64;
    FFiles: array of TDeltaFile;
    FNames, FTypes: TStringArray;
    FPartitions: TStringArray;
    FHistory: array of TDeltaCommit;
    { the features that a writer must know, and whether rows may go }
    FWriterFeatures: string;
    FAppendOnly: Boolean;
    { dates without a time zone are allowed already }
    FHasNtz: Boolean;
    procedure ReadCommit(const FileName: string; Version: Int64);
    procedure SetProtocol(const Protocol: TJsonValue);
    procedure SetMeta(const Meta: TJsonValue);
    procedure Drop(const Path: string);
    function GetFile(Index: Integer): TDeltaFile;
    function GetCommit(Index: Integer): TDeltaCommit;
    function ReadFile(const Item: TDeltaFile): TTable;
  public
    { Version: -1 for the last one }
    constructor Create(const Folder: string; Version: Int64 = -1);
    function ToTable: TTable;
    function FileCount: Integer;
    property Files[Index: Integer]: TDeltaFile read GetFile;
    property Version: Int64 read FVersion;
    { of the columns: string, long, double, timestamp_ntz, .. }
    property Names: TStringArray read FNames;
    property Types: TStringArray read FTypes;
    { by which the table is divided }
    property PartitionColumns: TStringArray read FPartitions;
    { the last commit first }
    function CommitCount: Integer;
    property History[Index: Integer]: TDeltaCommit read GetCommit;
  end;

procedure WriteDeltaLake(const Folder: string; const T: TTable;
  Mode: TDeltaMode = dmError);
function ReadDeltaLake(const Folder: string; Version: Int64 = -1): TTable;
{ the last version that was there at a time (UTC) }
function DeltaVersionAt(const Folder: string; Time: TDateTime): Int64;
function IsDeltaTable(const Folder: string): Boolean;

implementation

uses
  {$IFDEF UNIX}BaseUnix,{$ENDIF}
  Classes, TimeX, UrlParser, Parquet;

{ the folder with one file for each version of the table }
const
  cLog = '_delta_log';
  cUnknown = 'The log of this Delta table is damaged';

procedure Error(const Message: string);
begin
  raise EDeltaError.Create(Message);
end;

{ the number of the version with 20 digits, so that names sort like numbers }
function LogName(const Folder: string; Version: Int64): string;
begin
  Result := IncludeTrailingPathDelimiter(Folder) + cLog +
    DirectorySeparator + Format('%.20d.json', [Version]);
end;

{ found by looking, because versions only ever go up }
{ the number of the last version, or -1 }
function LastVersion(const Folder: string): Int64;
var
  Search: TSearchRec;
  Version: Int64;
begin
  Result := -1;
  if FindFirst(IncludeTrailingPathDelimiter(Folder) + cLog +
    DirectorySeparator + '*.json', faAnyFile, Search) = 0 then
  begin
    repeat
      { 20 digits and .json; checkpoints have other names }
      if (Length(Search.Name) = 25) and
        TryStrToInt64(Copy(Search.Name, 1, 20), Version) and
        (Version > Result) then
        Result := Version;
    until FindNext(Search) <> 0;
    FindClose(Search);
  end;
end;

function IsDeltaTable(const Folder: string): Boolean;
begin
  Result := LastVersion(Folder) >= 0;
end;

{ other programs may read and write the table meanwhile }
function LoadText(const FileName: string): string;
var
  Stream: TFileStream;
begin
  Result := '';
  Stream := TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, Stream.Size);
    if Result <> '' then
      Stream.ReadBuffer(Result[1], Length(Result));
  finally
    Stream.Free;
  end;
end;

{ ---- a value of a JSON object; null when it is not there }

function Get(const V: TJsonValue; const Key: string): TJsonValue;
var
  I: Integer;
begin
  if V.Kind = jkObject then
    for I := 0 to High(V.Keys) do
      if V.Keys[I] = Key then
        Exit(V.Values[I]);
  Result := Json.JsonNull;
end;

function GetText(const V: TJsonValue; const Key: string): string;
begin
  Result := Get(V, Key).StringValue;
end;

function GetInt(const V: TJsonValue; const Key: string): Int64;
begin
  Result := Get(V, Key).IntValue;
end;

function GetTexts(const V: TJsonValue; const Key: string): TStringArray;
var
  List: TJsonValue;
  I: Integer;
begin
  Result := nil;
  List := Get(V, Key);
  SetLength(Result, Length(List.Items));
  for I := 0 to High(Result) do
    Result[I] := List.Items[I].StringValue;
end;

{ ---- reading }

{ the table as it was at a version: all changes from the start are applied in
  turn; a negative version means the last one }
constructor TDeltaTable.Create(const Folder: string; Version: Int64);
var
  Last, I: Int64;
begin
  inherited Create;
  FFolder := Folder;
  Last := LastVersion(Folder);
  if Last < 0 then
    raise EDeltaNotFound.CreateFmt('There is no Delta table in %s',
      [Folder]);
  if Version > Last then
    raise EDeltaNotFound.CreateFmt('This Delta table has no version %d; the' +
      ' last one is %d', [Version, Last]);
  FVersion := Version;
  if Version < 0 then
    FVersion := Last;
  for I := 0 to FVersion do
  begin
    { old versions may be deleted once their sum is in a checkpoint, a Parquet
      file that is not read here }
    if not FileExists(LogName(Folder, I)) then
      Error(Format('The log of this Delta table lacks version %d; tables' +
        ' whose log was cut after a checkpoint are not supported', [I]));
    ReadCommit(LogName(Folder, I), I);
  end;
  { no version said what columns there are }
  if FNames = nil then
    Error(cUnknown);
end;

{ takes a file out of the list; the order of the others stays }
procedure TDeltaTable.Drop(const Path: string);
var
  I, K: Integer;
begin
  K := 0;
  for I := 0 to High(FFiles) do
    if FFiles[I].Path <> Path then
    begin
      if K < I then
        FFiles[K] := FFiles[I];
      Inc(K);
    end;
  SetLength(FFiles, K);
end;

{ a table says what a program has to know to read it and to write it. Reading
  fails at once when something is missing; for writing the reason is kept
  until someone tries }
procedure TDeltaTable.SetProtocol(const Protocol: TJsonValue);
var
  Feature: string;
begin
  { version 3 names what it needs; 2 is column mapping }
  if (GetInt(Protocol, 'minReaderVersion') = 2) or
    (GetInt(Protocol, 'minReaderVersion') > 3) then
    Error('This Delta table needs a reader of version ' +
      IntToStr(GetInt(Protocol, 'minReaderVersion')));
  for Feature in GetTexts(Protocol, 'readerFeatures') do
    if (Feature <> 'timestampNtz') and (Feature <> 'vacuumProtocolCheck')
      then
      Error('This Delta table needs a feature that is not supported: ' +
        Feature);
  FWriterFeatures := '';
  FHasNtz := False;
  for Feature in GetTexts(Protocol, 'readerFeatures') do
    FHasNtz := FHasNtz or (Feature = 'timestampNtz');
  if GetInt(Protocol, 'minWriterVersion') = 7 then
  begin
    { these three are kept by the writer below, or concern others }
    for Feature in GetTexts(Protocol, 'writerFeatures') do
      if (Feature <> 'timestampNtz') and (Feature <> 'appendOnly') and
        (Feature <> 'invariants') then
        FWriterFeatures := Feature;
  end
  { from 3 on a writer has to check or keep more than is done here }
  else if GetInt(Protocol, 'minWriterVersion') > 2 then
    FWriterFeatures := 'version ' +
      IntToStr(GetInt(Protocol, 'minWriterVersion'));
end;

{ columns, partitions and settings; the newest version of them counts }
procedure TDeltaTable.SetMeta(const Meta: TJsonValue);
var
  Fields: TJsonValue;
  I: Integer;
begin
  FPartitions := GetTexts(Meta, 'partitionColumns');
  FAppendOnly := GetText(Get(Meta, 'configuration'), 'delta.appendOnly') =
    'true';
  { the columns are a JSON text inside of the JSON }
  Fields := Get(Json.JsonParse(GetText(Meta, 'schemaString')), 'fields');
  FNames := nil;
  FTypes := nil;
  SetLength(FNames, Length(Fields.Items));
  SetLength(FTypes, Length(Fields.Items));
  for I := 0 to High(Fields.Items) do
  begin
    FNames[I] := GetText(Fields.Items[I], 'name');
    FTypes[I] := GetText(Fields.Items[I], 'type');
    { struct, array, map }
    if FTypes[I] = '' then
      FTypes[I] := GetText(Get(Fields.Items[I], 'type'), 'type');
  end;
end;

{ applies one version: a line of JSON for each action }
procedure TDeltaTable.ReadCommit(const FileName: string; Version: Int64);
var
  Line: string;
  Action, Body: TJsonValue;
  Item: TDeltaFile;
  Commit: TDeltaCommit;
  I: Integer;
begin
  { what the history shows about the version }
  Commit := Default(TDeltaCommit);
  Commit.Version := Version;
  for Line in LoadText(FileName).Split([#10]) do
  begin
    if Trim(Line) = '' then
      Continue;
    try
      Action := Json.JsonParse(Line);
    except
      { a line that was cut short, for example }
      on EJsonError do
        Error(cUnknown);
    end;
    if (Action.Kind <> jkObject) or (Length(Action.Keys) = 0) then
      Error(cUnknown);
    for I := 0 to High(Action.Keys) do
    begin
      Body := Action.Values[I];
      case Action.Keys[I] of
        'protocol': SetProtocol(Body);
        'metaData': SetMeta(Body);
        { a file is only marked as gone; older versions still need it. Names
          are written as in web addresses }
        'remove': Drop(UrlParser.Unquote(GetText(Body, 'path')));
        'add':
        begin
          { lists rows of the file that do not count any more; without reading
            them the result would be wrong }
          if Get(Body, 'deletionVector').Kind = jkObject then
            Error('This Delta table needs a feature that is not' +
              ' supported: deletionVectors');
          Item.Path := UrlParser.Unquote(GetText(Body, 'path'));
          if Item.Path.Contains('://') then
            Error('Files outside the folder of a table are not supported');
          Item.Size := GetInt(Body, 'size');
          Item.Partition := Get(Body, 'partitionValues');
          { the same file again only has other notes }
          Drop(Item.Path);
          SetLength(FFiles, Length(FFiles) + 1);
          FFiles[High(FFiles)] := Item;
        end;
        { who wrote this version, when and how; the time is in milliseconds }
        'commitInfo':
        begin
          Commit.Time := Tables.TableMicrosToDateTime(
            GetInt(Body, 'timestamp') * 1000);
          Commit.Operation := GetText(Body, 'operation');
          Commit.Mode := GetText(Get(Body, 'operationParameters'), 'mode');
          Commit.Engine := GetText(Body, 'engineInfo');
        end;
      end;
    end;
  end;
  SetLength(FHistory, Length(FHistory) + 1);
  FHistory[High(FHistory)] := Commit;
end;

{ the kind of a column in a table for the type in the log }
function KindOfType(const Name: string): TTableColumnKind;
begin
  case Name of
    'byte', 'short', 'integer', 'long': Result := tckInt;
    'float', 'double': Result := tckFloat;
    'boolean': Result := tckBool;
    'date', 'timestamp', 'timestamp_ntz': Result := tckDate;
  else
    Result := tckString;
    { decimal(10,2) and the like lose their exact digits here }
    if Name.StartsWith('decimal') then
      Result := tckFloat;
  end;
end;

{ a column with the same value in all rows; without a text, or with an empty
  one, as the protocol says, all are missing }
function SameColumn(const Name: string; Kind: TTableColumnKind;
  const Value: TJsonValue; Rows: Integer): TTableColumn;
var
  Text: string;
  Missing, IsInt, Known: Boolean;
  Real: Double;
  Int: Int64;
  I: Integer;
begin
  Result := Default(TTableColumn);
  Result.Name := Name;
  Result.Kind := Kind;
  Text := Value.StringValue;
  Missing := Text = '';
  Real := Tables.TableNaN;
  Int := cTableMissing;
  Known := True;
  if not Missing then
    { the values of partitions are texts, whatever their type }
    case Kind of
      tckInt: Known := TryStrToInt64(Text, Int);
      tckFloat:
      begin
        Known := Tables.TableTryParseNumber(Text, Real, IsInt, Int);
        if Known and IsInt then
          Real := Int;
      end;
      { the protocol only knows true and false }
      tckBool: Int := Ord(Text = 'true');
      tckDate: Known := Tables.TableTryParseDate(Text, Int);
    end;
  if not Known then
    Error(Format('Column %s of this Delta table has a value that does not' +
      ' fit its type: %s', [Name, Text]));
  case Kind of
    tckFloat:
    begin
      SetLength(Result.Data, Rows);
      for I := 0 to Rows - 1 do
        Result.Data[I] := Real;
    end;
    tckString:
    begin
      SetLength(Result.Text, Rows);
      if Missing then
        SetLength(Result.Null, Rows);
      for I := 0 to Rows - 1 do
        if Missing then
          Result.Null[I] := True
        else
          Result.Text[I] := Text;
    end;
  { whole numbers, truth values and dates all keep Int64 }
  else
    SetLength(Result.Ints, Rows);
    for I := 0 to Rows - 1 do
      Result.Ints[I] := Int;
  end;
end;

{ one file with the columns of the table in their order; columns that it lacks
  are filled in }
function TDeltaTable.ReadFile(const Item: TDeltaFile): TTable;
var
  Content: TTable;
  I, K, N: Integer;
  Found: Boolean;
begin
  Content := Parquet.ReadParquet(IncludeTrailingPathDelimiter(FFolder) +
    StringReplace(Item.Path, '/', DirectorySeparator, [rfReplaceAll]));
  Result := Tables.TableCreate;
  Result.RowCount := Content.RowCount;
  N := 0;
  for I := 0 to High(FNames) do
  begin
    Found := False;
    for K := 0 to High(Content.Columns) do
      { a struct comes out of the Parquet file as several columns with a point
        in their names }
      if (Content.Columns[K].Name = FNames[I]) or
        Content.Columns[K].Name.StartsWith(FNames[I] + '.') then
      begin
        Found := True;
        SetLength(Result.Columns, N + 1);
        Result.Columns[N] := Content.Columns[K];
        Inc(N);
      end;
    if not Found then
    begin
      { it is in the name of the folder, or was added to the table later }
      SetLength(Result.Columns, N + 1);
      Result.Columns[N] := SameColumn(FNames[I], KindOfType(FTypes[I]),
        Get(Item.Partition, FNames[I]), Content.RowCount);
      Inc(N);
    end;
  end;
end;

{ the rows of all files, one below the other }
function TDeltaTable.ToTable: TTable;
var
  Parts: array of TTable;
  I: Integer;
begin
  Parts := nil;
  { an empty table still has its columns }
  if FFiles = nil then
  begin
    Result := Tables.TableCreate;
    SetLength(Result.Columns, Length(FNames));
    for I := 0 to High(FNames) do
      Result.Columns[I] := SameColumn(FNames[I], KindOfType(FTypes[I]),
        Json.JsonNull, 0);
    Exit;
  end;
  SetLength(Parts, Length(FFiles));
  for I := 0 to High(FFiles) do
    Parts[I] := ReadFile(FFiles[I]);
  if Length(Parts) = 1 then
    Result := Parts[0]
  else
    Result := Tables.TableConcat(Parts);
end;

function TDeltaTable.FileCount: Integer;
begin
  Result := Length(FFiles);
end;

function TDeltaTable.GetFile(Index: Integer): TDeltaFile;
begin
  Result := FFiles[Index];
end;

function TDeltaTable.CommitCount: Integer;
begin
  Result := Length(FHistory);
end;

{ 0 is the newest version }
function TDeltaTable.GetCommit(Index: Integer): TDeltaCommit;
begin
  Result := FHistory[High(FHistory) - Index];
end;

function ReadDeltaLake(const Folder: string; Version: Int64): TTable;
var
  Source: TDeltaTable;
begin
  Source := TDeltaTable.Create(Folder, Version);
  try
    Result := Source.ToTable;
  finally
    Source.Free;
  end;
end;

{ the last version that was there at that time; 0 if all are later }
function DeltaVersionAt(const Folder: string; Time: TDateTime): Int64;
var
  Source: TDeltaTable;
  I: Integer;
begin
  Source := TDeltaTable.Create(Folder);
  try
    for I := 0 to Source.CommitCount - 1 do
      if Source.History[I].Time <= Time then
        Exit(Source.History[I].Version);
    Result := 0;
  finally
    Source.Free;
  end;
end;

{ ---- writing }

{ a JSON object from names and values, written in one line }
function Pair(const Names: array of string;
  const Values: array of TJsonValue): TJsonValue;
var
  Keys: TStringArray;
  I: Integer;
begin
  Keys := nil;
  SetLength(Keys, Length(Names));
  for I := 0 to High(Names) do
    Keys[I] := Names[I];
  Result := Json.JsonObject(Keys, Values);
end;

{ a random id, without the braces around it }
function NewId: string;
var
  Guid: TGUID;
begin
  if CreateGUID(Guid) <> 0 then
    Error('No identifier could be made');
  Result := LowerCase(Copy(GUIDToString(Guid), 2, 36));
end;

{ the type in the log for the kind of a column }
function TypeOf_(const C: TTableColumn): string;
begin
  case C.Kind of
    tckFloat: Result := 'double';
    tckInt: Result := 'long';
    tckBool: Result := 'boolean';
    tckDate: Result := 'timestamp_ntz';
    tckString, tckCategory: Result := 'string';
  else
    Result := '';
    raise EDeltaSchemaError.CreateFmt('Column %s: a Delta table has no type' +
      ' for durations', [C.Name]);
  end;
end;

{ the columns as the JSON text that the metadata wants }
function SchemaText(const T: TTable): string;
var
  Fields: TJsonValue;
  I: Integer;
begin
  Fields := Json.JsonArray([]);
  SetLength(Fields.Items, Length(T.Columns));
  for I := 0 to High(T.Columns) do
    Fields.Items[I] := Pair(['name', 'type', 'nullable', 'metadata'],
      [Json.JsonString(T.Columns[I].Name),
      Json.JsonString(TypeOf_(T.Columns[I])), Json.JsonBool(True),
      Pair([], [])]);
  Result := Json.JsonDump(Pair(['type', 'fields'],
    [Json.JsonString('struct'), Fields]), -1, True, False);
end;

{ this is what keeps two writers apart: only one of them can take the number
  of the next version }
{ gives a file its final name, and fails when the name is taken }
function Publish(const Temporary, FileName: string): Boolean;
begin
  {$IFDEF UNIX}
  { a link fails if the name exists, and otherwise puts the finished file
    there in one step; a rename would replace the other's file }
  Result := fpLink(Temporary, FileName) = 0;
  DeleteFile(Temporary);
  {$ELSE}
  Result := not FileExists(FileName) and RenameFile(Temporary, FileName);
  if not Result then
    DeleteFile(Temporary);
  {$ENDIF}
end;

{ rows can only be added when names and types are the same, in the same order
  }
procedure CheckSchema(Source: TDeltaTable; const T: TTable);
var
  I: Integer;
begin
  if Length(T.Columns) <> Length(Source.Names) then
    raise EDeltaSchemaError.CreateFmt('Cannot cast schema, number of fields' +
      ' does not match: %d vs %d', [Length(T.Columns),
      Length(Source.Names)]);
  for I := 0 to High(T.Columns) do
    if (T.Columns[I].Name <> Source.Names[I]) or
      (TypeOf_(T.Columns[I]) <> Source.Types[I]) then
      raise EDeltaSchemaError.CreateFmt('Column %d of the table is %s: %s,' +
        ' and here %s: %s', [I + 1, Source.Names[I], Source.Types[I],
        T.Columns[I].Name, TypeOf_(T.Columns[I])]);
end;

{ writes the rows as one Parquet file, and then the version that makes it part
  of the table. Until then no reader sees anything of it }
procedure WriteDeltaLake(const Folder: string; const T: TTable;
  Mode: TDeltaMode);
const
  cModes: array[TDeltaMode] of string = ('ErrorIfExists', 'Append',
    'Overwrite', 'Ignore');
var
  Source: TDeltaTable;
  Path, Name, Lines, Schema, Temporary: string;
  Plain: TTable;
  Now_, Size: Int64;
  Version: Int64;
  I: Integer;
  Data: TByteArray;
  Stream: TFileStream;
  Ntz, SameSchema: Boolean;
  Features, AllFeatures: TJsonValue;

  procedure AddLine(const Kind: string; const Body: TJsonValue);
  begin
    { one action for each line }
    Lines := Lines + Json.JsonDump(Pair([Kind], [Body]), -1, True, False) +
      #10;
  end;

begin
  Path := IncludeTrailingPathDelimiter(Folder);
  if Length(T.Columns) = 0 then
    raise EDeltaSchemaError.Create('A Delta table needs a column');
  Schema := SchemaText(T);
  Now_ := TimeX.PyTimeNs div 1000000;
  Version := 0;
  Lines := '';
  SameSchema := False;
  Source := nil;
  try
    { the table exists already: what now depends on the mode }
    if IsDeltaTable(Folder) then
    begin
      case Mode of
        dmError: Error('A table already exists at: ' + Folder);
        dmIgnore: Exit;
      end;
      Source := TDeltaTable.Create(Folder);
      { the reasons that reading the protocol left behind }
      if Source.FWriterFeatures <> '' then
        Error('Writing to this Delta table needs a feature that is not' +
          ' supported: ' + Source.FWriterFeatures);
      if Length(Source.PartitionColumns) > 0 then
        Error('Writing to a Delta table that is divided by ' +
          string.Join(', ', Source.PartitionColumns) + ' is not supported');
      if Source.FAppendOnly and (Mode = dmOverwrite) then
        Error('This Delta table only allows appends');
      Version := Source.Version + 1;
      if Mode = dmAppend then
      begin
        CheckSchema(Source, T);
        SameSchema := True;
      end
      { an overwrite may change the columns; only then is new metadata needed
        }
      else if Length(Source.Names) = Length(T.Columns) then
      begin
        SameSchema := True;
        for I := 0 to High(T.Columns) do
          SameSchema := SameSchema and (T.Columns[I].Name = Source.Names[I])
            and (TypeOf_(T.Columns[I]) = Source.Types[I]);
      end;
    end;

    { the first line says who did what }
    AddLine('commitInfo', Pair(['timestamp', 'operation',
      'operationParameters', 'engineInfo'], [Json.JsonInt(Now_),
      Json.JsonString('WRITE'), Pair(['mode'],
      [Json.JsonString(cModes[Mode])]),
      Json.JsonString('DeltaLake for Free Pascal')]));
    if not SameSchema then
    begin
      Ntz := False;
      for I := 0 to High(T.Columns) do
        Ntz := Ntz or (T.Columns[I].Kind = tckDate);
      { times without a zone need a feature that older programs do not have,
        so the table has to ask for it }
      if Ntz and ((Source = nil) or not Source.FHasNtz) then
      begin
        Features := Json.JsonArray([Json.JsonString('timestampNtz')]);
        AllFeatures := Features;
        { what the older versions of the protocol always had }
        if Source <> nil then
          AllFeatures := Json.JsonArray([Json.JsonString('timestampNtz'),
            Json.JsonString('appendOnly'), Json.JsonString('invariants')]);
        AddLine('protocol', Pair(['minReaderVersion', 'minWriterVersion',
          'readerFeatures', 'writerFeatures'], [Json.JsonInt(3),
          Json.JsonInt(7), Features, AllFeatures]));
      end
      { otherwise the oldest protocol is enough, and every program can read
        the table }
      else if Source = nil then
        AddLine('protocol', Pair(['minReaderVersion', 'minWriterVersion'],
          [Json.JsonInt(1), Json.JsonInt(2)]));
      AddLine('metaData', Pair(['id', 'name', 'description', 'format',
        'schemaString', 'partitionColumns', 'createdTime', 'configuration'],
        [Json.JsonString(NewId), Json.JsonNull, Json.JsonNull,
        Pair(['provider', 'options'], [Json.JsonString('parquet'),
        Pair([], [])]), Json.JsonString(Schema), Json.JsonArray([]),
        Json.JsonInt(Now_), Pair([], [])]));
    end;
    { an overwrite marks all present files as gone; they stay in the folder
      for older versions }
    if Mode = dmOverwrite then
      if Source <> nil then
        for I := 0 to Source.FileCount - 1 do
          AddLine('remove', Pair(['path', 'dataChange',
            'deletionTimestamp', 'extendedFileMetadata', 'partitionValues',
            'size'], [Json.JsonString(UrlParser.Quote(Source.Files[I].Path)),
            Json.JsonBool(True), Json.JsonInt(Now_), Json.JsonBool(True),
            Pair([], []), Json.JsonInt(Source.Files[I].Size)]));
  finally
    Source.Free;
  end;

  if not ForceDirectories(Path + cLog) then
    Error('Cannot make the folder ' + Path + cLog);
  { a category would come back as one from the copy of the schema }
  Plain := T;
  for I := 0 to High(T.Columns) do
    if T.Columns[I].Kind = tckCategory then
    begin
      Plain := Tables.TableCopy(Plain);
      Tables.TableConvert(Plain, T.Columns[I].Name, tckString);
    end;
  { a random name, so that two writers never touch the same file }
  Name := 'part-00000-' + NewId + '-c000.snappy.parquet';
  { the rows go to disk before the log mentions them }
  Data := Parquet.ParquetBytes(Plain);
  Size := Length(Data);
  Stream := TFileStream.Create(Path + Name, fmCreate);
  try
    Stream.WriteBuffer(Data[0], Size);
  finally
    Stream.Free;
  end;
  AddLine('add', Pair(['path', 'partitionValues', 'size',
    'modificationTime', 'dataChange', 'stats'], [Json.JsonString(Name),
    Pair([], []), Json.JsonInt(Size), Json.JsonInt(Now_),
    Json.JsonBool(True), Json.JsonString(Json.JsonDump(Pair(['numRecords'],
    { the number of rows lets a reader count without opening the file }
    [Json.JsonInt(T.RowCount)]), -1, True, False))]));

  { the version is there at once and as a whole, or not at all }
  Temporary := Path + cLog + DirectorySeparator + '_' + NewId + '.tmp';
  Stream := TFileStream.Create(Temporary, fmCreate);
  try
    Stream.WriteBuffer(Lines[1], Length(Lines));
  finally
    Stream.Free;
  end;
  if not Publish(Temporary, LogName(Folder, Version)) then
  { without its version the file belongs to nobody }
  begin
    DeleteFile(Path + Name);
    Error(Format('Another program wrote version %d at the same time',
      [Version]));
  end;
end;

end.
