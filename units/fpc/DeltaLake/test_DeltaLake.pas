program test_DeltaLake;

{ Tests of the unit DeltaLake against folders of the Python package. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyTypes, Base64X, Json, Tempfile, Shutil, Tables,
  DeltaLake, TestKit;

{$I ../Arrow/table_text.inc}

var
  Home, Folder: string;

procedure StartFolder(const Title: string);
begin
  Folder := Home + DirectorySeparator + Title;
end;

procedure SaveText(const FileName, Text: string);
var
  Stream: TFileStream;
begin
  ForceDirectories(ExtractFileDir(FileName));
  Stream := TFileStream.Create(FileName, fmCreate);
  try
    if Text <> '' then
      Stream.WriteBuffer(Text[1], Length(Text));
  finally
    Stream.Free;
  end;
end;

procedure AddFile(const Path, Data: string);
var
  Bytes: TByteArray;
  Text: string;
begin
  Bytes := Base64X.B64Decode(Data);
  SetString(Text, PChar(@Bytes[0]), Length(Bytes));
  SaveText(Folder + DirectorySeparator + StringReplace(Path, '/',
    DirectorySeparator, [rfReplaceAll]), Text);
end;

procedure CheckVersion(Version: Int64; const Expected: string);
begin
  CheckTable(Tables.TableSortBy(DeltaLake.ReadDeltaLake(Folder, Version),
    'n', True), Expected, Format('%s, version %d', [Folder, Version]));
end;

procedure CheckTypes(const Expected: string);
var
  Source: TDeltaTable;
  Got: string;
  I: Integer;
begin
  Source := TDeltaTable.Create(Folder);
  try
    Got := '';
    for I := 0 to High(Source.Names) do
    begin
      if I > 0 then
        Got := Got + ', ';
      Got := Got + Source.Names[I] + ': ' + Source.Types[I];
    end;
    TestKit.CheckStr(Expected, Got, 'types');
  finally
    Source.Free;
  end;
end;

procedure CheckHistory(const Expected: string);
var
  Source: TDeltaTable;
  Got: string;
  I: Integer;
begin
  Source := TDeltaTable.Create(Folder);
  try
    Got := '';
    for I := 0 to Source.CommitCount - 1 do
    begin
      if I > 0 then
        Got := Got + '; ';
      Got := Got + Source.History[I].Operation + ' ' +
        Source.History[I].Mode;
      TestKit.Check(Source.History[I].Version = Source.Version - I,
        'number');
      TestKit.Check(Source.History[I].Time > EncodeDate(2026, 12, 1),
        'time');
    end;
    TestKit.CheckStr(Expected, Got, 'history');
  finally
    Source.Free;
  end;
end;

{$I deltalake_goldens.inc}

procedure CheckError(const T: TTable; Mode: TDeltaMode;
  const Expected: string);
begin
  try
    DeltaLake.WriteDeltaLake(Folder, T, Mode);
    TestKit.Check(False, 'no error: ' + Expected);
  except
    on E: EDeltaError do
      TestKit.CheckStr(Expected, E.Message, 'error');
  end;
end;

procedure CheckOwn;
const
  cWords: array[0..1] of string = ('low', 'high');
var
  T, Again, Plain: TTable;
  Source: TDeltaTable;
  Time: TDateTime;
begin
  { an append to a folder that Python wrote }
  Folder := Home + DirectorySeparator + 'versions';
  T := DeltaLake.ReadDeltaLake(Folder, 0);
  CheckError(T, dmError, 'A table already exists at: ' + Folder);
  CheckError(T, dmAppend, 'Cannot cast schema, number of fields does not' +
    ' match: 5 vs 6');
  Source := TDeltaTable.Create(Folder);
  TestKit.CheckInt(4, Source.Version, 'the last version');
  Source.Free;
  DeltaLake.WriteDeltaLake(Folder, T, dmIgnore);
  DeltaLake.WriteDeltaLake(Folder, T, dmOverwrite);
  Again := DeltaLake.ReadDeltaLake(Folder);
  TestKit.CheckInt(5, Length(Again.Columns), 'columns of version 5');
  TestKit.CheckInt(3, Again.RowCount, 'rows of version 5');
  DeltaLake.WriteDeltaLake(Folder, T, dmAppend);
  TestKit.CheckInt(6, DeltaLake.ReadDeltaLake(Folder).RowCount,
    'rows of version 6');
  TestKit.CheckInt(3, DeltaLake.ReadDeltaLake(Folder, 5).RowCount,
    'rows of version 5');

  { a table of our own, as in the book }
  Folder := Home + DirectorySeparator + 'data' + DirectorySeparator +
    'temps_lake';
  TestKit.Check(not DeltaLake.IsDeltaTable(Folder), 'nothing yet');
  try
    DeltaLake.ReadDeltaLake(Folder);
    TestKit.Check(False, 'no table');
  except
    on E: EDeltaNotFound do
      TestKit.CheckStr('There is no Delta table in ' + Folder, E.Message,
        'no table');
  end;
  Tables.TableAddSelect(T, 'level', [Tables.TableWhere(T, 'n', tcLess, 2),
    Tables.TableWhere(T, 'n', tcEqual, 2)], cWords, 'high');
  Plain := Tables.TableCopy(T);
  Tables.TableConvert(T, 'level', tckCategory);
  DeltaLake.WriteDeltaLake(Folder, T);
  DeltaLake.WriteDeltaLake(Folder, Tables.TableHead(T, 1), dmOverwrite);
  DeltaLake.WriteDeltaLake(Folder, Tables.TableHead(T, 2), dmAppend);
  Again := DeltaLake.ReadDeltaLake(Folder, 0);
  TestKit.CheckInt(6, Length(Again.Columns), 'columns');
  TestKit.CheckStr(ColumnText(Plain.Columns[5], 3),
    ColumnText(Again.Columns[5], 3), 'a category as text');
  TestKit.CheckStr(ColumnText(Plain.Columns[3], 3),
    ColumnText(Again.Columns[3], 3), 'dates');
  TestKit.CheckInt(1, DeltaLake.ReadDeltaLake(Folder, 1).RowCount,
    'version 1');
  Again := DeltaLake.ReadDeltaLake(Folder);
  TestKit.CheckStr('1 1 2', Format('%d %d %d', [Again.Columns[0].Ints[0],
    Again.Columns[0].Ints[1], Again.Columns[0].Ints[2]]), 'version 2');
  CheckTypes('n: long, stationid: string, avgtemp: double, when:' +
    ' timestamp_ntz, ok: boolean, level: string');
  CheckHistory('WRITE Append; WRITE Overwrite; WRITE ErrorIfExists');

  Source := TDeltaTable.Create(Folder);
  Time := Source.History[0].Time;
  Source.Free;
  TestKit.Check(DeltaLake.DeltaVersionAt(Folder, Time) = 2, 'now');
  TestKit.Check(DeltaLake.DeltaVersionAt(Folder, Time - 1) = 0, 'before');

  Tables.TableRenameColumn(T, 'level', 'grade');
  CheckError(T, dmAppend, 'Column 6 of the table is level: string, and' +
    ' here grade: string');
  T.Columns[0].Kind := tckDuration;
  CheckError(T, dmOverwrite, 'Column n: a Delta table has no type for' +
    ' durations');
  try
    DeltaLake.ReadDeltaLake(Folder, 9);
    TestKit.Check(False, 'no version 9');
  except
    on E: EDeltaNotFound do
      TestKit.CheckStr('This Delta table has no version 9; the last one is 2',
        E.Message, 'no version 9');
  end;

  Folder := Home + DirectorySeparator + 'divided';
  T := DeltaLake.ReadDeltaLake(Folder);
  CheckError(T, dmAppend, 'Writing to a Delta table that is divided by' +
    ' word, year, cost, day, flag, real is not supported');
end;

procedure CheckLog(const Lines, Expected: string);
begin
  SaveText(Folder + DirectorySeparator + '_delta_log' + DirectorySeparator +
    '00000000000000000000.json', Lines);
  try
    DeltaLake.ReadDeltaLake(Folder);
    TestKit.Check(False, 'no error: ' + Expected);
  except
    on E: EDeltaError do
      TestKit.CheckStr(Expected, E.Message, 'error');
  end;
end;

begin
  Home := Tempfile.Mkdtemp;
  try
    AllFolders;
    CheckOwn;
    Folder := Home + DirectorySeparator + 'bad';
    CheckLog('', 'The log of this Delta table is damaged');
    CheckLog('{"add"', 'The log of this Delta table is damaged');
    CheckLog('{"protocol":{"minReaderVersion":2,"minWriterVersion":5}}',
      'This Delta table needs a reader of version 2');
    CheckLog('{"protocol":{"minReaderVersion":3,"minWriterVersion":7,' +
      '"readerFeatures":["deletionVectors"],"writerFeatures":' +
      '["deletionVectors"]}}', 'This Delta table needs a feature that is' +
      ' not supported: deletionVectors');
  finally
    Shutil.RmTree(Home);
  end;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
