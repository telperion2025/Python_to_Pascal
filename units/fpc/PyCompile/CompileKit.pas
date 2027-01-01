unit CompileKit;

{ CompileKit - what the tests of PyCompile and PyZipFileX share: the sources
  of src/py_compile_goldens.py. Not a part of
  the port. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

{ makes the file with the directories above it; its time is Mtime }
procedure WriteFileAt(const Path, Text: string; Mtime: Int64);
{ of the kinds of SOURCES in src/py_compile_goldens.py }
function SourceOf(const Kind: string): string;
{ goes into a new directory, and back }
procedure EnterScratch;
procedure LeaveScratch;
{ with / on Windows too }
function Slashes(const S: string): string;

const
  MTIME = 1700000000;

implementation

uses
  SysUtils, Os, OsPath, Shutil, Tempfile;

var
  Home, Temp: string;

function SourceOf(const Kind: string): string;
begin
  case Kind of
    'syntax': Result := 'x = ('#10;
    'indent': Result := 'if x:'#10'y = 1'#10;
    'null': Result := 'a = 1'#0#10;
    'latin': Result := '# coding: latin-1'#10'x = "'#$E9'"'#10;
    'bytes': Result := 'x = "'#$E9'"'#10;
    'coding': Result := '# coding: nothing'#10;
  else
    Result := '"Doc."'#10'def f(x=1):'#10'  "Inner."'#10 +
      '  assert x'#10'  return x + 1'#10;
  end;
end;

procedure WriteFileAt(const Path, Text: string; Mtime: Int64);
var
  Dir: string;
  F: file of Byte;
begin
  Dir := OsPath.HostPathLib.DirName(Path);
  if Dir <> '' then
    ForceDirectories(Dir);
  AssignFile(F, Path);
  Rewrite(F);
  if Text <> '' then
    BlockWrite(F, Text[1], Length(Text));
  CloseFile(F);
  Os.OsUtime(Path, Mtime, Mtime);
end;

procedure EnterScratch;
begin
  Home := GetCurrentDir;
  Temp := Tempfile.Mkdtemp;
  ChDir(Temp);
end;

procedure LeaveScratch;
begin
  ChDir(Home);
  Shutil.RmTree(Temp);
end;

function Slashes(const S: string): string;
begin
  Result := S;
  {$IFDEF WINDOWS}
  { repr() doubles them }
  Result := StringReplace(Result, '\\', '/', [rfReplaceAll]);
  Result := StringReplace(Result, '\', '/', [rfReplaceAll]);
  Result := StringReplace(Result, #13#10, #10, [rfReplaceAll]);
  {$ENDIF}
end;

end.
