program test_PyZipFileX;

{ Console test runner for PyZipFileX. The cases of pyzipfile_goldens.inc are
  from real CPython 3.12 (src/py_compile_goldens.py). Exits 0 on success, 1
  on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, PyErrors, PyIO, TestKit, Sys, ZipFileX, PyZipFileX,
  CompileKit;

{$I pyzipfile_goldens.inc}

type
  TFilter = class
    function Accept(const Path: string): Boolean;
  end;

function TFilter.Accept(const Path: string): Boolean;
begin
  Result := Pos('skip', Path) = 0;
end;

{ the files of a tree: see make_tree of the generator }
procedure Lay(const Tree: string);
var
  Items, Pair: TStringArray;
  I, J, Time: Integer;
  Path, Target, Mark: string;
begin
  Items := Tree.Split([' ']);
  for I := 0 to High(Items) do
  begin
    Pair := Items[I].Split([':']);
    Path := Pair[0];
    if ExtractFileName(Path) = 'bad.py' then
      WriteFileAt(Path, SourceOf('syntax'), MTIME)
    else
      WriteFileAt(Path, SourceOf('good'), MTIME);
    J := 1;
    while J <= Length(Pair[1]) do
    begin
      Mark := '';
      if Pair[1][J] in ['1', '2'] then
        Mark := '.opt-' + Pair[1][J];
      if Pair[1][J] = 'l' then
        Target := Path + 'c'
      else
        Target := ExtractFilePath(Path) + '__pycache__/' +
          ChangeFileExt(ExtractFileName(Path), '') + '.cpython-312' + Mark +
          '.pyc';
      Time := MTIME;
      { an x stands for an old one }
      if Copy(Pair[1], J + 1, 1) = 'x' then
        Dec(Time, 100);
      WriteFileAt(Target, 'cached ' + Pair[1][J], Time);
      Inc(J);
      if Time <> MTIME then
        Inc(J);
    end;
  end;
end;

{ the names with what kind of file each one is }
function Entries: string;
var
  Zip: TZipFile;
  Names: TStringArray;
  Data: TByteArray;
  Text: string;
  I: Integer;
begin
  Result := '';
  Zip := TZipFile.Create('t.zip');
  Zip.NameList(Names);
  for I := 0 to High(Names) do
  begin
    Data := Zip.Read(Names[I]);
    SetString(Text, PChar(Data), Length(Data));
    if Copy(Text, 1, 6) <> 'cached' then
    begin
      Text := 'compiled';
      if ExtractFileExt(Names[I]) = '.py' then
        Text := 'source';
    end;
    if I > 0 then
      Result := Result + ' ';
    Result := Result + Names[I] + '=' + Text;
  end;
  Zip.Free;
end;

procedure TestCase(N: Integer);
var
  Output: TStringIO;
  Before: TTextIOBase;
  Zip: TPyZipFile;
  Filter: TFilter;
  Accept: TPyZipFilter;
  Error, What: string;
begin
  EnterScratch;
  Lay(PYZIP_CASES[N][0]);
  Filter := TFilter.Create;
  Accept := nil;
  if PYZIP_CASES[N][5] = '1' then
    Accept := @Filter.Accept;
  Output := TStringIO.Create;
  Before := Sys.SysStdout;
  Sys.SysStdout := Output;
  Error := '';
  Zip := TPyZipFile.CreatePy('t.zip', 'w', ZIP_STORED, True,
    StrToInt(PYZIP_CASES[N][3]));
  Zip.Debug := StrToInt(PYZIP_CASES[N][4]);
  try
    Zip.WritePy(PYZIP_CASES[N][1], PYZIP_CASES[N][2], Accept);
  except
    on E: EZipError do
      Error := Copy(E.ClassName, 5, 100) + ': ' + E.Message;
    on E: EPyError do
      Error := E.PyName + ': ' + E.Message;
  end;
  Zip.Close;
  Zip.Free;
  Sys.SysStdout := Before;
  What := IntToStr(N) + ' ' + PYZIP_CASES[N][1];
  CheckStr(PYZIP_CASES[N][6], Entries, What);
  CheckStr(PYZIP_CASES[N][7], Slashes(Output.GetValue), What + ' output');
  CheckStr(PYZIP_CASES[N][8], Slashes(Error), What + ' error');
  Output.Free;
  Filter.Free;
  LeaveScratch;
end;

var
  I: Integer;
begin
  for I := 0 to High(PYZIP_CASES) do
    TestCase(I);
  Halt(TestFinish);
end.
