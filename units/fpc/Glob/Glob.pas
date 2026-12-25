unit Glob;

{ Glob - Free Pascal port of Python's glob module (host subset).

  Translated from CPython Lib/glob.py (3.12 branch, SHA 40533a4):
  a line-by-line translation of _iglob/_glob0/_glob1/_glob2/_rlistdir
  (generators made eager, same yield order), with root_dir, recursive
  ('**'), include_hidden, the iglob empty-first-result skip, and
  escape() keeping the drive. Matching is fnmatch.filter (FnMatch,
  host normcase); split/join/splitdrive come from OsPath.

  Documented gaps:
    - Host filesystem only; no dir_fd, no bytes patterns.
    - Result order is directory-listing order (FindFirst/readdir, as
      CPython's scandir); callers needing determinism should sort.
    - _lexists uses OsPath.Lexists, so a dangling symlink is reported
      as missing (CPython's lstat would find it).

  See NOTICE.md. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, OsPath, FnMatch;

type
  EGlobError = class(EArgumentException);

function GlobEscape(const S: string): string;
function Glob(const Pattern: string; const RootDir: string = '';
  Recursive: Boolean = False; IncludeHidden: Boolean = False): TStringArray;

implementation

function HostLib: TPathLib;
begin
  { the rules for paths of this system }
  {$IFDEF WINDOWS}
  Result := NtPathLib;
  {$ELSE}
  Result := PosixPathLib;
  {$ENDIF}
end;

function HostFlavor: TPathFlavor;
begin
  {$IFDEF WINDOWS}
  Result := pfNt;
  {$ELSE}
  Result := pfPosix;
  {$ENDIF}
end;

{ magic_check = re.compile('([*?[])') }
function HasMagic(const S: string): Boolean;
{ one of the signs that stand for other text }
begin
  Result := (Pos('*', S) > 0) or (Pos('?', S) > 0) or (Pos('[', S) > 0);
end;

function IsHidden(const S: string): Boolean;
{ as in the shell, names with a dot in front are left out }
begin
  Result := (Length(S) > 0) and (S[1] = '.');
end;

function IsRecursive(const S: string): Boolean;
{ these two stand for any number of folders }
begin
  Result := S = '**';
end;

procedure Push(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

procedure PushAll(var A: TStringArray; const B: TStringArray);
var
  I: Integer;
begin
  for I := 0 to High(B) do
    Push(A, B[I]);
end;

{ _join: os.path.join unless either side is empty. }
function GJoin(Lib: TPathLib; const DirName, BaseName: string): string;
begin
  if (DirName = '') or (BaseName = '') then
  begin
    if DirName <> '' then
      Result := DirName
    else
      Result := BaseName;
  end
  else
    Result := Lib.Join([DirName, BaseName]);
end;

function GIsDir(const P: string): Boolean;
begin
  { as os.path.isdir }
  { os.path.isdir('') is False }
  Result := (P <> '') and DirectoryExists(P);
end;

function GLexists(Lib: TPathLib; const P: string): Boolean;
{ also for a link that points to nothing }
begin
  Result := (P <> '') and Lib.Lexists(P);
end;

{ _iterdir/_listdir: names in listing order; OSError -> empty. }
function ListDir(Lib: TPathLib; const Dir: string; DirOnly: Boolean): TStringArray;
var
  SR: TSearchRec;
  Arg, Pat: string;
begin
  { the current folder if there is no name }
  Result := nil;
  if Dir = '' then
    Arg := Lib.CurDirStr
  else
    Arg := Dir;
  if not DirectoryExists(Arg) then
    Exit;
  { the name may end with a separator }
  if (Arg[Length(Arg)] = Lib.Sep) or
     ((Lib.AltSep <> #0) and (Arg[Length(Arg)] = Lib.AltSep)) then
    Pat := Arg + '*'
  else
    Pat := Arg + Lib.Sep + '*';
  if FindFirst(Pat, faAnyFile, SR) = 0 then
  begin
    try
      repeat
        if (SR.Name <> '.') and (SR.Name <> '..') then
          { entry.is_dir() follows symlinks }
          if (not DirOnly) or DirectoryExists(GJoin(Lib, Arg, SR.Name)) then
            Push(Result, SR.Name);
      until FindNext(SR) <> 0;
    finally
      FindClose(SR);
    end;
  end;
end;

function Glob1(Lib: TPathLib; const DirName, Pattern: string;
  DirOnly, IncludeHidden: Boolean): TStringArray;
var
  Names, Kept: TStringArray;
  I: Integer;
begin
  { a folder that cannot be read has no names }
  Names := ListDir(Lib, DirName, DirOnly);
  { a pattern with a dot in front asks for hidden names }
  if IncludeHidden or not IsHidden(Pattern) then
  begin
    Kept := nil;
    for I := 0 to High(Names) do
      if IncludeHidden or not IsHidden(Names[I]) then
        Push(Kept, Names[I]);
    Names := Kept;
  end;
  Result := FnMatchFilter(Names, Pattern, HostFlavor);
end;

function Glob0(Lib: TPathLib; const DirName, BaseName: string): TStringArray;
begin
  Result := nil;
  if BaseName <> '' then
  { no signs in the name, so only look if it is there }
  begin
    if GLexists(Lib, GJoin(Lib, DirName, BaseName)) then
      Push(Result, BaseName);
  { a pattern with a separator at the end means a folder }
  end
  else if GIsDir(DirName) then
    Push(Result, BaseName);
end;

procedure RListDir(Lib: TPathLib; const DirName: string; DirOnly,
  IncludeHidden: Boolean; var Acc: TStringArray);
var
  Names, Sub: TStringArray;
  I, J: Integer;
  Path: string;
begin
  Names := ListDir(Lib, DirName, DirOnly);
  for I := 0 to High(Names) do
    if IncludeHidden or not IsHidden(Names[I]) then
    begin
      { the entry itself, then all that lies below it }
      Push(Acc, Names[I]);
      if DirName <> '' then
        Path := GJoin(Lib, DirName, Names[I])
      else
        Path := Names[I];
      Sub := nil;
      RListDir(Lib, Path, DirOnly, IncludeHidden, Sub);
      for J := 0 to High(Sub) do
        { the names count from the first folder }
        Push(Acc, GJoin(Lib, Names[I], Sub[J]));
    end;
end;

function Glob2(Lib: TPathLib; const DirName: string;
  DirOnly, IncludeHidden: Boolean): TStringArray;
begin
  Result := nil;
  if (DirName = '') or GIsDir(DirName) then
    { two stars also stand for no folder at all }
    Push(Result, '');
  RListDir(Lib, DirName, DirOnly, IncludeHidden, Result);
end;

function IGlob(Lib: TPathLib; const PathName, RootDir: string;
  Recursive, DirOnly, IncludeHidden: Boolean): TStringArray;
var
  SP: TStringPair;
  DirName, BaseName: string;
  Dirs, Names: TStringArray;
  I, J: Integer;
  Kind: Integer; { 0 = _glob0, 1 = _glob1, 2 = _glob2 }
begin
  Result := nil;
  SP := Lib.Split(PathName);
  DirName := SP.Head;
  BaseName := SP.Tail;
  { no signs at all, so there is one answer or none }
  if not HasMagic(PathName) then
  begin
    if BaseName <> '' then
    { the root counts only for the look, not for the answer }
    begin
      if GLexists(Lib, GJoin(Lib, RootDir, PathName)) then
        Push(Result, PathName);
    end
    else if GIsDir(GJoin(Lib, RootDir, DirName)) then
      Push(Result, PathName);
    Exit;
  end;
  { the pattern has no folder in front }
  if DirName = '' then
  begin
    if Recursive and IsRecursive(BaseName) then
      Result := Glob2(Lib, RootDir, DirOnly, IncludeHidden)
    else
      Result := Glob1(Lib, RootDir, BaseName, DirOnly, IncludeHidden);
    Exit;
  end;
  { the folder has signs too, so find all that fit first }
  if (DirName <> PathName) and HasMagic(DirName) then
    Dirs := IGlob(Lib, DirName, RootDir, Recursive, True, IncludeHidden)
  else
  begin
    Dirs := nil;
    Push(Dirs, DirName);
  end;
  if HasMagic(BaseName) then
  begin
    { this pattern has no other meaning than any depth }
    if Recursive and IsRecursive(BaseName) then
      Kind := 2
    else
      Kind := 1;
  end
  else
    Kind := 0;
  { look for the last part in each of these folders }
  for I := 0 to High(Dirs) do
  begin
    case Kind of
      2: Names := Glob2(Lib, GJoin(Lib, RootDir, Dirs[I]), DirOnly,
           IncludeHidden);
      1: Names := Glob1(Lib, GJoin(Lib, RootDir, Dirs[I]), BaseName,
           DirOnly, IncludeHidden);
    else
      Names := Glob0(Lib, GJoin(Lib, RootDir, Dirs[I]), BaseName);
    end;
    for J := 0 to High(Names) do
      { with the folder in front, as in the pattern }
      Push(Result, Lib.Join([Dirs[I], Names[J]]));
  end;
end;

function GlobEscape(const S: string): string;
var
  Lib: TPathLib;
  SP: TStringPair;
  I: Integer;
begin
  Lib := HostLib;
  try
    { the drive cannot hold signs }
    SP := Lib.SplitDrive(S);
  finally
    Lib.Free;
  end;
  Result := SP.Head;
  for I := 1 to Length(SP.Tail) do
    case SP.Tail[I] of
      { in brackets each of them stands for itself }
      '*', '?', '[': Result := Result + '[' + SP.Tail[I] + ']';
    else
      Result := Result + SP.Tail[I];
    end;
end;

function Glob(const Pattern: string; const RootDir: string;
  Recursive, IncludeHidden: Boolean): TStringArray;
var
  Lib: TPathLib;
  I: Integer;
begin
  Lib := HostLib;
  try
    Result := IGlob(Lib, Pattern, RootDir, Recursive, False, IncludeHidden);
  finally
    Lib.Free;
  end;
  { iglob: skip the leading empty string for '' and '**'-prefixed
    recursive patterns. }
  if ((Pattern = '') or (Recursive and IsRecursive(Copy(Pattern, 1, 2))))
     and (Length(Result) > 0) and (Result[0] = '') then
  begin
    { close the gap }
    for I := 1 to High(Result) do
      Result[I - 1] := Result[I];
    SetLength(Result, Length(Result) - 1);
  end;
end;

end.
