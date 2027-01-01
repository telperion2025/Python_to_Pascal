program test_PyCompile;

{ Console test runner for PyCompile. The cases of py_compile_goldens.inc are
  from real CPython 3.12 (src/py_compile_goldens.py). Exits 0 on success, 1
  on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, md5, PyTypes, PyErrors, PyIO, TestKit, Sys, Os, Importlib, ArgParse,
  PyCompile, CompileKit;

{$I py_compile_goldens.inc}

function HeaderOf(const Path: string): string;
var
  Loader: ILoader;
  Files: TSourceFileLoader;
  Data: TByteArray;
  I: Integer;
begin
  Files := TSourceFileLoader.Create('', Path);
  { it frees the loader }
  Loader := Files;
  Data := Files.GetData(Path);
  Loader := nil;
  Result := '';
  for I := 0 to 15 do
    Result := Result + LowerCase(HexStr(Data[I], 2));
  Result := Result + ' ' + MD5Print(MD5Buffer(Data[16], Length(Data) - 16));
end;

procedure TestCase(N: Integer);
var
  Err: TStringIO;
  Before: TTextIOBase;
  Got, Error, Header, What: string;
begin
  { links and modes are for Unix }
  {$IFDEF WINDOWS}
  if COMPILE_CASES[N][1] = 'link' then
    Exit;
  {$ENDIF}
  EnterScratch;
  WriteFileAt('m.py', SourceOf(COMPILE_CASES[N][0]), MTIME);
  if COMPILE_CASES[N][1] = 'link' then
    Os.OsSymlink('m.py', 'link');
  if COMPILE_CASES[N][1] = 'dir' then
    MkDir('dir');
  Os.OsEnviron.SetItem('SOURCE_DATE_EPOCH', '1');
  if COMPILE_CASES[N][7] = '0' then
    Os.OsEnviron.DelItem('SOURCE_DATE_EPOCH');
  Err := TStringIO.Create;
  Before := Sys.SysStderr;
  Sys.SysStderr := Err;
  Got := '';
  Error := '';
  Header := '';
  try
    Got := PyCompile.CompileFile('m.py', COMPILE_CASES[N][1],
      COMPILE_CASES[N][2], COMPILE_CASES[N][3] = '1',
      StrToInt(COMPILE_CASES[N][4]),
      TPycInvalidationMode(StrToInt(COMPILE_CASES[N][5])),
      StrToInt(COMPILE_CASES[N][6]));
    if Got = '' then
      Got := 'None';
  except
    on E: EPyError do
      Error := E.PyName + ': ' + E.Message;
  end;
  Sys.SysStderr := Before;
  What := IntToStr(N) + ' ' + COMPILE_CASES[N][0];
  CheckStr(COMPILE_CASES[N][8], Slashes(Got), What);
  CheckStr(COMPILE_CASES[N][9], Slashes(Err.GetValue), What + ' stderr');
  CheckStr(COMPILE_CASES[N][10], Slashes(Error), What + ' error');
  if (Got <> '') and (Got <> 'None') then
  begin
    Header := HeaderOf(Got);
    {$IFDEF UNIX}
    Header := Header + ' ' + OctStr(Os.OsStat(Got).st_mode and $1FF, 3);
    {$ELSE}
    Header := Header + Copy(COMPILE_CASES[N][11], 66, 10);
    {$ENDIF}
  end;
  CheckStr(COMPILE_CASES[N][11], Header, What + ' header');
  Err.Free;
  LeaveScratch;
end;

procedure TestCommand;
var
  ErrorText: string;
  E: EPyCompileError;
begin
  EnterScratch;
  WriteFileAt('a.py', SourceOf('good'), MTIME);
  WriteFileAt('b.py', SourceOf('indent'), MTIME);
  CheckInt(0, PyCompile.PyCompileCommand(['a.py'], '', ErrorText), 'main');
  Check(FileExists(Importlib.CacheFromSource('a.py')), 'the .pyc file');
  CheckInt(1, PyCompile.PyCompileCommand(['a.py', 'b.py'], '', ErrorText),
    'an error');
  CheckStr('Sorry: IndentationError: expected an indented block after ' +
    '''if'' statement on line 1 (b.py, line 2)', ErrorText, 'its text');
  CheckInt(1, PyCompile.PyCompileCommand(['-q', 'b.py'], '', ErrorText),
    'an error with -q');
  CheckStr('', ErrorText, 'quiet');
  CheckInt(1, PyCompile.PyCompileCommand(['-'], 'a.py'#10'gone.py',
    ErrorText), 'names of the input');
  CheckStr('[Errno 2] No such file or directory: ''gone.py''', ErrorText,
    'a file that is not there');
  E := EPyCompileError.CreateOf(EConvertError.Create('x'), 'f', 'my text');
  CheckStr('my text ConvertError x f', E.Message + ' ' + E.ExcTypeName +
    ' ' + E.ExcValue + ' ' + E.FileName, 'the fields of the error');
  E.Free;
  LeaveScratch;
end;

var
  I: Integer;
begin
  Os.OsUmask($12);
  for I := 0 to High(COMPILE_CASES) do
    TestCase(I);
  Os.OsEnviron.SetItem('SOURCE_DATE_EPOCH', '');
  TestCommand;
  Halt(TestFinish);
end.
