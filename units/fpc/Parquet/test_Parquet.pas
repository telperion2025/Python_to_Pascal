program test_Parquet;

{ Tests of the unit Parquet against files that pyarrow and pandas wrote. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyTypes, Base64X, Json, Tempfile, Shutil, Tables, Zstandard,
  Brotli, Parquet,
  TestKit;

{$I ../Arrow/table_text.inc}

var
  FileTitle: string;
  FileData: TByteArray;

procedure OpenFile(const Title, Data: string);
begin
  FileTitle := Title;
  FileData := Base64X.B64Decode(Data);
end;

{ files that are cut short or damaged give an error, never a crash }
procedure CheckDamage(Rounds: Integer);
var
  Damaged: TByteArray;
  I: Integer;
  Seed: LongWord;

  function Next(Limit: Integer): Integer;
  begin
    Seed := LongWord((QWord(Seed) * 1103515245 + 12345) and $7FFFFFFF);
    Result := (Seed shr 8) mod LongWord(Limit);
  end;

  procedure Attempt(const Data: TByteArray);
  begin
    try
      Parquet.ReadParquetBytes(Data, []);
    except
      on EParquetError do
        ;
    end;
  end;

begin
  Seed := Length(FileData);
  for I := 1 to Rounds do
  begin
    Attempt(System.Copy(FileData, 0, Next(Length(FileData))));
    Damaged := System.Copy(FileData, 0, Length(FileData));
    Damaged[Next(Length(Damaged))] := Next(256);
    Attempt(Damaged);
  end;
  TestKit.Check(True, FileTitle + ' damaged');
end;

{ two compressions need a library, but only for writing }
function CanWrite(Packing: TParquetPacking): Boolean;
begin
  case Packing of
    ppZstd: Result := Zstandard.LibAvailable;
    ppBrotli: Result := Brotli.LibAvailable;
  else
    Result := True;
  end;
end;

procedure CheckFile(const Columns, Expected: string);
var
  T: TTable;
  Wanted: TStringArray;
  Packing: TParquetPacking;
begin
  Wanted := nil;
  if Columns <> '' then
    Wanted := Columns.Split([',']);
  T := Parquet.ReadParquetBytes(FileData, Wanted);
  CheckTable(T, Expected, FileTitle);
  { and once more through files of our own }
  for Packing in TParquetPacking do
    if (T.RowCount > 0) and CanWrite(Packing) then
      CheckTable(Parquet.ReadParquetBytes(Parquet.ParquetBytes(T, Packing),
        []), Expected, FileTitle + ' written');
  CheckDamage(40);
end;

procedure CheckError(const Columns: array of string; const Expected: string);
begin
  try
    Parquet.ReadParquetBytes(FileData, Columns);
    TestKit.Check(False, 'no error: ' + Expected);
  except
    on E: EParquetError do
      TestKit.CheckStr(Expected, E.Message, 'error');
  end;
end;

{$I parquet_goldens.inc}

procedure CheckOwnFiles;
var
  Folder, Path: string;
  T, Again: TTable;
  Words: TTableStringData;
  Numbers: TTableColumnData;
  Info: TParquetInfo;
  I: Integer;
begin
  Folder := Tempfile.Mkdtemp;
  try
    Path := Folder + DirectorySeparator + 'long.parquet';
    Words := nil;
    Numbers := nil;
    SetLength(Words, 150000);
    SetLength(Numbers, Length(Words));
    for I := 0 to High(Words) do
    begin
      Words[I] := 'word ' + IntToStr(I mod 1000);
      Numbers[I] := I / 8;
    end;
    T := Tables.TableCreate;
    Tables.TableAddStringColumn(T, 'word', Words);
    Tables.TableAddColumn(T, 'number', Numbers);
    Parquet.WriteParquet(T, Path, ppGzip, 100000);
    Again := Parquet.ReadParquet(Path);
    TestKit.CheckInt(150000, Again.RowCount, 'two groups');
    TestKit.CheckStr('word 999', Again.Columns[0].Text[149999], 'last word');
    TestKit.Check(Again.Columns[1].Data[149999] = 149999 / 8, 'last number');
    Again := Parquet.ReadParquet(Path, ['number']);
    TestKit.CheckInt(1, Length(Again.Columns), 'one column');
    Info := Parquet.ReadParquetInfo(Path);
    TestKit.Check(Info.RowCount = 150000, 'rows');
    TestKit.CheckInt(2, Info.RowGroups, 'groups');
    TestKit.CheckStr('Parquet for Free Pascal', Info.CreatedBy, 'writer');
    TestKit.CheckStr('word BYTE_ARRAY GZIP', Info.Columns[0].Name + ' ' +
      Info.Columns[0].PhysicalType + ' ' + Info.Columns[0].Compression,
      'first column');
    TestKit.CheckStr('ARROW:schema', Info.Keys[0], 'key');
    FileData := Parquet.ParquetBytes(Tables.TableHead(T, 3));
    CheckError(['other'], 'There is no column other');
    Again := Parquet.ReadParquetBytes(Parquet.ParquetBytes(
      Tables.TableHead(T, 0)), []);
    TestKit.CheckInt(2, Length(Again.Columns), 'columns without rows');
    TestKit.CheckInt(0, Again.RowCount, 'no rows');
    FileData := nil;
    CheckError([], 'This is not a Parquet file, or it is damaged');
  finally
    Shutil.RmTree(Folder);
  end;
end;

begin
  AllFiles;
  CheckOwnFiles;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
