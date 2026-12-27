unit CompileKit;

{ CompileKit - what the tests of PyCompile and PyZipFileX share: a stand-in
  for compile(), and the sources of src/py_compile_goldens.py. Not a part of
  the port. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

{ makes the file with the directories above it; its time is Mtime }
procedure WriteFileAt(const Path, Text: string; Mtime: Int64);
{ of the kinds good, syntax and indent }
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
  SysUtils, PyTypes, Ast, Importlib, Os, OsPath, Shutil, Tempfile;

type
  EIndentationError = class(Exception);

var
  Home, Temp: string;

function SourceOf(const Kind: string): string;
begin
  case Kind of
    'syntax': Result := 'x = ('#10;
    'indent': Result := 'if x:'#10'y = 1'#10;
  else
    Result := 'a = 1'#10;
  end;
end;

{ knows the three sources, with the errors of CPython 3.12 }
function Compile(const Source: TByteArray; const Filename: string): ICode;
var
  Text: string;
  E: ESyntaxError;
begin
  SetString(Text, PChar(Source), Length(Source));
  if Text = SourceOf('syntax') then
  begin
    E := ESyntaxError.Create('');
    E.Msg := '''('' was never closed';
    E.Lineno := 1;
    E.Offset := 5;
    E.EndLineno := 1;
    E.EndOffset := 0;
    E.SourceText := 'x = ('#10;
    E.Filename := Filename;
    raise E;
  end;
  if Text = SourceOf('indent') then
    raise EIndentationError.Create('expected an indented block after ' +
      '''if'' statement on line 1 (' +
      ExtractFileName(Filename) + ', line 2)');
  Result := TPyCode.Create(Filename, Source, Source);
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

initialization
  ImportCompile := @Compile;
end.
