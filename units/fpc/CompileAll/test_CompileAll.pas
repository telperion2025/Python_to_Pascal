program test_CompileAll;

{ Console test runner for CompileAll. The cases in compileall_goldens.inc are
  from real CPython 3.12 (src/compileall_goldens.py). Exits 0 on success, 1
  on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, md5, PyTypes, PyErrors, PyIO, Os, Shutil, Sys, Tempfile,
  ArgParse, GenericPath, Importlib, CompileAll, TestKit;

{$I compileall_goldens.inc}

const
  MTIME = 1700000000;

var
  Home: string;

procedure WriteFileAt(const Path, Text: string);
var
  F: file of Byte;
begin
  if ExtractFilePath(Path) <> '' then
    ForceDirectories(ExtractFilePath(Path));
  AssignFile(F, Path);
  Rewrite(F);
  if Text <> '' then
    BlockWrite(F, Text[1], Length(Text));
  CloseFile(F);
  Os.OsUtime(Path, MTIME, MTIME);
end;

{ the files of lay() in src/compileall_goldens.py }
procedure Lay;
begin
  ChDir(Tempfile.Mkdtemp);
  WriteFileAt('a.py', 'x = 1'#10);
  WriteFileAt('bad.py', 'x = ('#10);
  WriteFileAt('pkg/__init__.py', '');
  WriteFileAt('pkg/b.py', '"Doc."'#10'assert x'#10'def f(): "doc"'#10);
  WriteFileAt('pkg/note.txt', 'x');
  WriteFileAt('pkg/sub/c.py', '# coding: latin-1'#10'y = "'#$E9'"'#10);
  WriteFileAt('pkg/sub/deep/d.py', 'return'#10);
  WriteFileAt('list.txt', 'a.py'#10'  pkg/sub '#10);
  WriteFileAt('good/e.py', 'z = 2'#10);
  MkDir('linked');
  {$IFDEF UNIX}
  Os.OsSymlink('../good/e.py', 'linked/l.py');
  Os.OsSymlink('../pkg', 'linked/dir');
  {$ENDIF}
  Importlib.SysPath := ['', 'good', 'pkg'];
end;

procedure Leave;
var
  Temp: string;
begin
  Temp := GetCurrentDir;
  ChDir(Home);
  Shutil.RmTree(Temp);
end;

{ the .pyc files below Dir }
procedure Collect(const Dir: string; Found: TStringList);
var
  Name, Path, Head: string;
  Stream: TBinaryIOBase;
  Data: TByteArray;
  I: Integer;
begin
  for Name in Os.OsListDir(Dir) do
  begin
    Path := Dir + '/' + Name;
    if DirectoryExists(Path) and not GenericPath.GenericIsLink(Path) then
      Collect(Path, Found);
    if ExtractFileExt(Name) <> '.pyc' then
      Continue;
    Stream := PyIO.OpenBinary(Path);
    Data := Stream.Read;
    Stream.Free;
    Head := '';
    for I := 0 to 15 do
      Head := Head + LowerCase(IntToHex(Data[I], 2));
    Found.Add(Format('%s %d %s %s', [Path, Os.OsStat(Path).st_nlink, Head,
      MD5Print(MD5Buffer(Data[16], Length(Data) - 16))]));
  end;
end;

function CompareBytes(List: TStringList; A, B: Integer): Integer;
begin
  Result := CompareStr(List[A], List[B]);
end;

procedure TestRun(const Row: array of string);
var
  Args: TStringArray;
  Output: TStringIO;
  Before: TTextIOBase;
  Status, Error: string;
  Found: TStringList;
begin
  Args := nil;
  if Row[1] <> '' then
    Args := Row[1].Split(['|']);
  Output := TStringIO.Create;
  Before := Sys.SysStdout;
  Sys.SysStdout := Output;
  Error := '';
  try
    Status := IntToStr(CompileAll.CompileAllCommand(Args,
      'a.py'#13#10' pkg/sub/c.py'));
  except
    on E: EArgumentError do
    begin
      Status := 'exit 2';
      Error := E.StderrText;
    end;
    on E: EPyError do
      Status := E.PyName + ': ' + E.Message;
  end;
  Sys.SysStdout := Before;
  TestKit.CheckStr(Row[2], Status, Row[1] + ' status');
  TestKit.CheckStr(Row[3], Output.GetValue, Row[1] + ' output');
  TestKit.CheckStr(Row[4], Error, Row[1] + ' error');
  Output.Free;
  Found := TStringList.Create;
  Found.LineBreak := #10;
  Found.SkipLastLineBreak := True;
  Collect('.', Found);
  Found.CustomSort(@CompareBytes);
  TestKit.CheckStr(Row[5], Found.Text, Row[1] + ' files');
  Found.Free;
end;

procedure TestRuns;
var
  I: Integer;
begin
  for I := 0 to High(RUNS) do
  begin
    if (I = 0) or (RUNS[I, 0] <> RUNS[I - 1, 0]) then
      Lay;
    TestRun(RUNS[I]);
    if (I = High(RUNS)) or (RUNS[I, 0] <> RUNS[I + 1, 0]) then
      Leave;
  end;
end;

procedure TestFunctions;
var
  Options: TCompileAllOptions;
  Got: string;
  Output: TStringIO;
  Before: TTextIOBase;
begin
  Lay;
  Output := TStringIO.Create;
  Before := Sys.SysStdout;
  Sys.SysStdout := Output;
  TestKit.CheckBool(True, CompileAll.CompileDir('good'), 'compile_dir');
  TestKit.CheckBool(False, CompileAll.CompileFile('bad.py'), 'an error');
  TestKit.CheckBool(True, CompileAll.CompilePath(), 'compile_path');
  TestKit.CheckBool(True, FileExists(Importlib.CacheFromSource(
    'pkg/b.py')), 'a file of compile_path');
  TestKit.CheckInt(0, CompileAll.CompileAllCommand(['-j', '0', '-f',
    'good']), 'workers');
  Options := CompileAll.DefaultOptions;
  Options.DDir := 'a';
  Options.PrependDir := 'b';
  Got := '';
  try
    CompileAll.CompileFile('a.py', Options);
  except
    on E: EPyValueError do
      Got := E.Message;
  end;
  TestKit.CheckStr('Destination dir (ddir) cannot be used in combination ' +
    'with stripdir or prependdir', Got, 'two options');
  Got := '';
  try
    CompileAll.CompileDir('good', Options);
  except
    on E: EPyValueError do
      Got := E.Message;
  end;
  TestKit.CheckBool(True, Got <> '', 'the same with compile_dir');
  Os.OsEnviron.SetItem('COLUMNS', '80');
  Got := '';
  try
    CompileAll.CompileAllCommand(['-h']);
  except
    on E: EArgParseHelp do
      Got := E.Message;
  end;
  TestKit.CheckStr(HELP, Got, 'help');
  Sys.SysStdout := Before;
  Output.Free;
  Leave;
end;

begin
  Home := GetCurrentDir;
  {$IFDEF UNIX}
  Os.OsUmask($12);
  {$ENDIF}
  Os.OsEnviron.SetItem('SOURCE_DATE_EPOCH', '');
  {$IFDEF UNIX}
  { the paths in the output are those of Unix, and so are the links }
  TestRuns;
  {$ENDIF}
  TestFunctions;
  Halt(TestKit.TestFinish);
end.
