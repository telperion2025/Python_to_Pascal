program test_Arrow;

{ Tests of the unit Arrow against files that pyarrow and pandas wrote. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyTypes, Base64X, Json, Tempfile, Shutil, Tables, Zstandard,
  Arrow,
  TestKit;

{$I table_text.inc}

var
  FileTitle: string;
  FileData: TByteArray;

procedure OpenFile(const Title, Data: string);
begin
  FileTitle := Title;
  FileData := Base64X.B64Decode(Data);
end;

procedure CheckSchema(const Expected: string);
var
  Fields: TArrowFields;
  Lines: TStringArray;
  I: Integer;
begin
  Fields := Arrow.ArrowSchemaOf(FileData);
  Lines := Expected.Split([#10]);
  TestKit.CheckInt(Length(Lines), Length(Fields), FileTitle + ', fields');
  for I := 0 to High(Fields) do
    TestKit.CheckStr(Lines[I], Fields[I].Name + ': ' +
      Arrow.ArrowTypeText(Fields[I]), FileTitle + ', type');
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
      Arrow.ReadArrowBytes(Data, []);
    except
      on EArrowError do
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

procedure CheckFile(const Columns, Expected: string);
var
  T: TTable;
  Wanted: TStringArray;
  Packing: TArrowPacking;
begin
  Wanted := nil;
  if Columns <> '' then
    Wanted := Columns.Split([',']);
  T := Arrow.ReadArrowBytes(FileData, Wanted);
  CheckTable(T, Expected, FileTitle);
  { and once more through files of our own }
  for Packing in TArrowPacking do
  begin
    { this needs a library, but only for writing }
    if (Packing = apZstd) and not Zstandard.LibAvailable then
      Continue;
    CheckTable(Arrow.ReadArrowBytes(Arrow.ArrowBytes(T, Packing), []),
      Expected, FileTitle + ' written');
    CheckTable(Arrow.ReadArrowBytes(Arrow.ArrowBytes(T, Packing, True), []),
      Expected, FileTitle + ' as a stream');
  end;
  CheckDamage(40);
end;

{$I arrow_goldens.inc}

procedure CheckError(const Columns: array of string; const Expected: string);
begin
  try
    Arrow.ReadArrowBytes(FileData, Columns);
    TestKit.Check(False, 'no error: ' + Expected);
  except
    on E: EArrowError do
      TestKit.CheckStr(Expected, E.Message, 'error');
  end;
end;

procedure CheckErrors;
begin
  FileData := nil;
  CheckError([], 'This is not an Arrow file, or it is damaged');
  FileData := TByteArray.Create(Ord('F'), Ord('E'), Ord('A'), Ord('1'), 0);
  CheckError([], 'Files of the first version of Feather are not supported');
end;

procedure CheckOwnFiles;
var
  Folder, Path: string;
  T, Again: TTable;
  Words: TTableStringData;
  Numbers: TTableColumnData;
  I: Integer;
begin
  Folder := Tempfile.Mkdtemp;
  try
    Path := Folder + DirectorySeparator + 'long.ftr';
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
    Arrow.WriteFeather(T, Path);
    Again := Arrow.ReadFeather(Path);
    TestKit.CheckInt(150000, Again.RowCount, 'three batches');
    TestKit.CheckStr('word 999', Again.Columns[0].Text[149999], 'last word');
    TestKit.Check(Again.Columns[1].Data[149999] = 149999 / 8, 'last number');
    Again := Arrow.ReadFeather(Path, ['number']);
    TestKit.CheckInt(1, Length(Again.Columns), 'one column');
    TestKit.CheckStr('word: string',
      Arrow.ReadArrowSchema(Path)[0].Name + ': ' +
      Arrow.ArrowTypeText(Arrow.ReadArrowSchema(Path)[0]), 'schema');
    FileData := Arrow.ArrowBytes(Tables.TableHead(T, 3));
    CheckError(['other'], 'There is no column other');
  finally
    Shutil.RmTree(Folder);
  end;
end;

begin
  AllFiles;
  CheckErrors;
  CheckOwnFiles;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
