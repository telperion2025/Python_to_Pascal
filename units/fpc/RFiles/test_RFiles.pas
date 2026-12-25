program test_RFiles;

{ Tests of the unit RFiles against files that R wrote. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyTypes, Base64X, Json, Tempfile, Tables, RFiles,
  TestKit;

const
  cSep = #31;

var
  FileTitle: string;
  FileData: TByteArray;

procedure OpenFile(const Title, Data: string);
begin
  FileTitle := Title;
  FileData := Base64X.B64Decode(Data);
end;

function ColumnText(const C: TTableColumn; Count: Integer): string;
const
  cNames: array[TTableColumnKind] of string = ('float', 'text', 'int',
    'bool', 'date', 'duration', 'factor');
var
  R: Integer;
  Cell: string;
begin
  Result := 'column' + cSep + C.Name + cSep + cNames[C.Kind];
  if C.Kind = tckCategory then
  begin
    if C.Ordered then
      Result := 'column' + cSep + C.Name + cSep + 'ordered';
    Result := Result + cSep + string.Join('|', C.Categories);
  end;
  for R := 0 to Count - 1 do
  begin
    Cell := '~';
    case C.Kind of
      tckFloat:
        if not Tables.TableIsNaN(C.Data[R]) then
          Cell := LowerCase(Json.PythonFloatRepr(C.Data[R])).Replace(
            'infinity', 'inf');
      tckString:
        if (C.Null = nil) or not C.Null[R] then
          Cell := C.Text[R];
    else
      if C.Ints[R] <> cTableMissing then
        if C.Kind = tckCategory then
          Cell := C.Categories[C.Ints[R]]
        else
          Cell := IntToStr(C.Ints[R]);
    end;
    Result := Result + cSep + Cell;
  end;
end;

procedure CheckTable(const T: TTable; const Lines: TStringArray;
  var Next: Integer; const What: string);
var
  C: Integer;
begin
  for C := 0 to High(T.Columns) do
  begin
    if Next < Length(Lines) then
      TestKit.CheckStr(Lines[Next], ColumnText(T.Columns[C], T.RowCount),
        What)
    else
      TestKit.Check(False, What + ', one column too many');
    Inc(Next);
  end;
end;

{ files that are cut short or damaged give an error, never a crash }
procedure CheckDamage;
var
  Whole: TByteArray;
  I: Integer;
  Seed: LongWord;

  function Next(Limit: Integer): Integer;
  begin
    Seed := LongWord((QWord(Seed) * 1103515245 + 12345) and $7FFFFFFF);
    Result := (Seed shr 8) mod LongWord(Limit);
  end;

  procedure Attempt(const Data: TByteArray);
  var
    Source: TRFile;
    K: Integer;
  begin
    Source := nil;
    try
      try
        Source := TRFile.CreateBytes(Data);
        for K := 0 to Source.Count - 1 do
          RFiles.ToTable(Source[K]);
      except
        on ERFile do
          ;
      end;
    finally
      Source.Free;
    end;
  end;

begin
  Whole := FileData;
  Seed := Length(Whole);
  for I := 1 to 60 do
  begin
    Attempt(Copy(Whole, 0, Next(Length(Whole))));
    FileData := Copy(Whole, 0, Length(Whole));
    FileData[Next(Length(FileData))] := Next(256);
    Attempt(FileData);
  end;
  FileData := Whole;
  TestKit.Check(True, FileTitle + ' damaged');
end;

procedure CheckFile(const Expected: string);
var
  Source: TRFile;
  Value: TRValue;
  Lines, Head, Rows: TStringArray;
  Next, I: Integer;
  T: TTable;
  What: string;
begin
  Source := TRFile.CreateBytes(FileData);
  try
    Lines := Expected.Split([#10]);
    Next := 0;
    while Next < Length(Lines) do
    begin
      Head := Lines[Next].Split([cSep]);
      Inc(Next);
      What := FileTitle + ' ' + Head[1];
      Value := Source.Find(Head[1]);
      T := RFiles.ToTable(Value);
      TestKit.CheckInt(StrToInt(Head[2]), T.RowCount, What + ', rows');
      Rows := RFiles.RowNames(Value);
      TestKit.CheckInt(Length(Head) - 3, Length(Rows),
        What + ', names of rows');
      for I := 3 to High(Head) do
        TestKit.CheckStr(Head[I], Rows[I - 3], What + ', name of a row');
      CheckTable(T, Lines, Next, What);
      { and once more through a file of our own }
      Dec(Next, Length(T.Columns));
      with TRFile.CreateBytes(RFiles.RdsBytes(T, Next mod 2 = 0)) do
        try
          CheckTable(RFiles.ToTable(Values[0]), Lines, Next,
            What + ' written');
        finally
          Free;
        end;
    end;
  finally
    Source.Free;
  end;
  if FileTitle = 'plain.rds' then
    CheckDamage;
end;

{$I rfiles_goldens.inc}

procedure CheckWorkspace;
var
  Source: TRFile;
  Bag: TRValue;
begin
  { the last file of the goldens }
  Source := TRFile.CreateBytes(FileData);
  try
    TestKit.CheckInt(9, Source.Count, 'objects');
    TestKit.CheckStr('square', Source.Names[0], 'its first name');
    TestKit.Check(Source.Find('square').Kind = rkOther, 'a function');
    TestKit.Check(Source.Find('place').Kind = rkOther, 'an environment');
    Bag := Source.Find('bag');
    TestKit.Check(Bag.Kind = rkList, 'a list');
    TestKit.CheckInt(4, Bag.Count, 'its size');
    TestKit.CheckInt(1, Bag.Find('a').Ints[0], 'integer in a list');
    TestKit.CheckStr('two', Bag.Find('b').Items[0].Texts[0], 'list in list');
    TestKit.Check(Bag.Find('b').Items[1].Reals[1] = 4, 'complex');
    TestKit.CheckInt(1, Bag.Find('b').Items[1].Count, 'one complex number');
    TestKit.Check(Bag.Find('c').Kind = rkNull, 'NULL');
    TestKit.CheckInt(3, Bag.Find('d').Bytes[2], 'raw');
    TestKit.Check(Bag.Find('e') = nil, 'nothing by this name');
    TestKit.Check(Source.Find('fit').IsA('lm'), 'a class');
    TestKit.Check(Abs(Source.Find('fit').Find('coefficients').Reals[1] +
      5.344471572722676) < 1e-12, 'a coefficient');
    TestKit.CheckStr('wt',
      Source.Find('fit').Find('coefficients').Names[1], 'and its name');
    try
      RFiles.ToTable(Bag);
      TestKit.Check(False, 'a list is no table');
    except
      on E: ERFile do
        TestKit.CheckStr('This object is not a table', E.Message, 'a list');
    end;
    try
      Source.Find('other');
      TestKit.Check(False, 'no such object');
    except
      on E: ERFile do
        TestKit.CheckStr('There is no object other', E.Message, 'Find');
    end;
  finally
    Source.Free;
  end;
end;

procedure CheckOwnFiles;
var
  Folder, Path: string;
  T, U: TTable;
  Source: TRFile;
begin
  Folder := Tempfile.Mkdtemp;
  T := Tables.TableCreate;
  Tables.TableAddIntColumn(T, 'big', [1, 3000000000, cTableMissing]);
  U := Tables.TableCreate;
  Tables.TableAddStringColumn(U, 'word', ['a', 'b']);
  Path := Folder + DirectorySeparator + 'two.RData';
  RFiles.WriteRData([T, U], ['first', 'second'], Path);
  Source := TRFile.Create(Path);
  try
    TestKit.CheckInt(2, Source.Count, 'two tables');
    TestKit.CheckStr('second', Source.Names[1], 'name of the second');
  finally
    Source.Free;
  end;
  T := RFiles.ReadR(Path);
  TestKit.Check(T.Columns[0].Kind = tckFloat, 'too large for an integer');
  TestKit.Check(T.Columns[0].Data[1] = 3000000000, 'its value');
  U := RFiles.ReadR(Path, 'second');
  TestKit.CheckStr('b', U.Columns[0].Text[1], 'by name');
  DeleteFile(Path);
  Path := Folder + DirectorySeparator + 'one.rds';
  RFiles.WriteRds(U, Path, False);
  U := RFiles.ReadR(Path);
  TestKit.CheckInt(2, U.RowCount, 'rds');
  DeleteFile(Path);
  RemoveDir(Folder);
  try
    TRFile.CreateBytes(Base64X.B64Decode('UkRYMgpBCg==')).Free;
    TestKit.Check(False, 'text format');
  except
    on ERFile do
      TestKit.Check(True, 'text format');
  end;
end;

begin
  AllFiles;
  CheckWorkspace;
  CheckOwnFiles;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
