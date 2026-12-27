unit OsPath;

{ OsPath - Free Pascal port of Python's os.path (posixpath + ntpath).

  Translated from CPython Lib/posixpath.py, Lib/ntpath.py and the shared
  Lib/genericpath.py helpers (3.12 branch, SHA 40533a4), per the
  Python_to_Pascal doctrine. See NOTICE.md.

  FPC adaptation (documented): CPython ships two modules; this unit
  exposes one TPathLib object per flavour (pfPosix / pfNt) whose methods
  mirror the module functions (Join, Split, NormPath, ...). Bytes paths,
  os.fspath/PathLike handling, and CPython's C accelerators are not
  ported; the pure-Python fallback algorithms in the sources are
  transliterated instead.

  Implemented (pure string functions, both flavours):
    normcase, isabs, join, split, splitext, splitdrive, splitroot,
    basename, dirname, normpath, abspath (explicit-cwd core + host
    convenience), relpath (explicit-cwd core + host convenience),
    commonpath, commonprefix, expanduser, expandvars.
  Host queries, whose errors are those of PyErrors: exists, lexists,
  isfile, isdir, islink, ismount, realpath, getsize, getmtime, getatime,
  getctime, samefile, sameopenfile. samestat is in the unit GenericPath.

  Documented gaps:
    - No bytes paths; strings only.
    - POSIX '~user', and '~' when HOME is unset, need the users of the
      system: they expand in a program that uses the PwdX unit (or PathLib,
      which uses it), which sets UserHomeHook. Without it the path is
      returned unchanged, as Python does without its pwd module.
    - RealPath of the Windows rules follows the links on Windows only;
      elsewhere it is abspath(), as in Python.
    - An error of realpath(strict=True) is the EPyOSError of PyErrors.
    - Host queries decode with the host separator regardless of flavour.

  Layers: portable FPC core; SysUtils only for host queries + cwd/env. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EOsPathError = class(EArgumentException);

  TPathFlavor = (pfPosix, pfNt);

  { The home directory of a user, '' for the current one; False for none }
  TUserHomeHook = function(const User: string; out Home: string): Boolean;

  TStringPair = record
    Head, Tail: string;
  end;

  TStringTriple = record
    Drive, Root, Tail: string;
  end;

  TPathLib = class
  private
    FFlavor: TPathFlavor;
    function IsSepCh(C: Char): Boolean;
  public
    constructor Create(Flavor: TPathFlavor); reintroduce;
    property Flavor: TPathFlavor read FFlavor;

    function Sep: Char;
    function AltSep: Char;        { #0 when none (posix) }
    function CurDirStr: string;
    function ParDirStr: string;
    function PathSepStr: string;
    function ExtSepChar: Char;

    function NormCase(const S: string): string;
    function IsAbs(const S: string): Boolean;
    function Join(const Parts: array of string): string;
    function Split(const P: string): TStringPair;
    function SplitExt(const P: string): TStringPair;
    function SplitDrive(const P: string): TStringPair;
    function SplitRoot(const P: string): TStringTriple;
    function BaseName(const P: string): string;
    function DirName(const P: string): string;
    function NormPath(const P: string): string;
    function ExpandUser(const P: string): string;
    function ExpandVars(const P: string): string;
    function AbsPathCwd(const P, Cwd: string): string;
    function AbsPath(const P: string): string;
    function RelPathCwd(const Path, Start, Cwd: string): string;
    function RelPath(const Path, Start: string): string;
    function CommonPath(const Paths: array of string): string;
    function CommonPrefix(const Paths: array of string): string;

    { Host queries. }
    function Exists(const P: string): Boolean;
    { True also for a link that leads nowhere }
    function Lexists(const P: string): Boolean;
    function IsLink(const P: string): Boolean;
    { a junction of Windows; False on other systems }
    function IsJunction(const P: string): Boolean;
    function IsMount(const P: string): Boolean;
    { the path without links and dots; Strict raises an error for a file
      that is not there and for links in a circle }
    function RealPath(const P: string; Strict: Boolean = False): string;
    { realpath(P, strict=ALLOW_MISSING): what is not there is no error, but
      all else is }
    function RealPathAllowMissing(const P: string): string;
    function IsFile(const P: string): Boolean;
    function IsDir(const P: string): Boolean;
    function GetSize(const P: string): Int64;
    { seconds since 1970 }
    function GetMtime(const P: string): Double;
    function GetAtime(const P: string): Double;
    function GetCtime(const P: string): Double;
    function SameFile(const P1, P2: string): Boolean;
    { of two descriptors }
    function SameOpenFile(Fd1, Fd2: Integer): Boolean;
  end;

{ the path rules of POSIX and of Windows. Each call gives the same object, which
  belongs to this unit; calling Free on it does nothing }
function PosixPathLib: TPathLib;
function NtPathLib: TPathLib;
{ the one of this system: os.path }
function HostPathLib: TPathLib;

var
  { set by the PwdX unit on Unix }
  UserHomeHook: TUserHomeHook = nil;

implementation

uses
  Classes, PyErrors, PyStr, GenericPath{$IFDEF UNIX}, BaseUnix{$ENDIF}
  {$IFDEF WINDOWS}, Os, Windows{$ENDIF};

{ used before they are written }
function FilterEmpty(const A: array of string): TStringArray; forward;
function AppendStr(const A: array of string; const S: string): TStringArray; forward;
function FilterDot(const A: array of string): TStringArray; forward;
function CopyStrArray(const A: array of string): TStringArray; forward;
function MinStrArray(const A: array of TStringArray): TStringArray; forward;
function MaxStrArray(const A: array of TStringArray): TStringArray; forward;

type
  { the two objects that everybody shares. They keep no data between calls,
    so one of each kind is enough }
  TSharedPathLib = class(TPathLib)
  public
    procedure FreeInstance; override;
  end;

var
  SharedPosix: TPathLib = nil;
  SharedNt: TPathLib = nil;
  { set at the end of the program }
  SharedMayGo: Boolean = False;

{ a caller that calls Free does no harm to the others }
procedure TSharedPathLib.FreeInstance;
begin
  if SharedMayGo then
    inherited FreeInstance;
end;

function PosixPathLib: TPathLib;
begin
  Result := SharedPosix;
end;

function NtPathLib: TPathLib;
begin
  Result := SharedNt;
end;

function HostPathLib: TPathLib;
begin
  Result := {$IFDEF WINDOWS}NtPathLib{$ELSE}PosixPathLib{$ENDIF};
end;

constructor TPathLib.Create(Flavor: TPathFlavor);
begin
  inherited Create;
  FFlavor := Flavor;
end;

function TPathLib.IsSepCh(C: Char): Boolean;
begin
  if FFlavor = pfPosix then
    Result := C = '/'
  else
    Result := (C = '\') or (C = '/');
end;

function TPathLib.Sep: Char;
begin
  if FFlavor = pfPosix then
    Result := '/'
  else
    Result := '\';
end;

function TPathLib.AltSep: Char;
begin
  if FFlavor = pfPosix then
    { there is no other one }
    Result := #0
  else
    Result := '/';
end;

function TPathLib.CurDirStr: string;
begin
  Result := '.';
end;

function TPathLib.ParDirStr: string;
begin
  Result := '..';
end;

function TPathLib.PathSepStr: string;
begin
  if FFlavor = pfPosix then
    Result := ':'
  else
    Result := ';';
end;

function TPathLib.ExtSepChar: Char;
begin
  Result := '.';
end;

function ReplaceChar(const S: string; FromC, ToC: Char): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    { only this one sign changes }
    if Result[I] = FromC then
      Result[I] := ToC;
end;

function TrimSepRight(const S: string; Chars: string): string;
var
  E: Integer;
begin
  Result := S;
  E := Length(Result);
  while E > 0 do
  begin
    { this sign stays, so stop here }
    if Pos(Result[E], Chars) = 0 then
      Break;
    Dec(E);
  end;
  Result := Copy(Result, 1, E);
end;

function SplitOnChar(const S: string; C: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  { one step past the end, so that the last part is added too }
  for I := 1 to Length(S) + 1 do
  begin
    if (I > Length(S)) or (S[I] = C) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
  end;
end;

function JoinWithChar(const A: array of string; C: Char): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + C;
    Result := Result + A[I];
  end;
end;

{$IFDEF UNIX}
function c_getenv(Name: PAnsiChar): PAnsiChar;
  cdecl; external 'c' name 'getenv';
{$ENDIF}

function EnvValue(const Name: string; out Value: string): Boolean;
{$IFDEF UNIX}
var
  Pv: PAnsiChar;
begin
  { libc getenv (not SysUtils.GetEnvironmentVariable): on Linux the
    SysUtils version consults a startup snapshot and does not see
    runtime setenv calls; libc getenv is the process-environment
    semantics expandvars/expanduser intend. }
  Pv := c_getenv(PAnsiChar(AnsiString(Name)));
  if Pv <> nil then
    Value := string(Pv)
  else
    Value := '';
  { Python tests membership ('HOME' in os.environ), so a variable set
    to the empty string counts as present. }
  Result := Pv <> nil;
end;
{$ELSE}
begin
  Value := SysUtils.GetEnvironmentVariable(Name);
  Result := Value <> '';
  if not Result then
  begin
    { an empty value and a missing one differ in the error only }
    Windows.SetLastError(0);
    Result := (GetEnvironmentVariableW(PWideChar(UnicodeString(Name)), nil,
      0) <> 0) or (GetLastError = 0);
  end;
end;
{$ENDIF}

function TPathLib.NormCase(const S: string): string;
begin
  if FFlavor = pfPosix then
    Result := S
  else
    { small letters and one kind of slash make paths equal }
    Result := PyStr.Lower(ReplaceChar(S, '/', '\'));
end;

function TPathLib.IsAbs(const S: string): Boolean;
var
  T: string;
begin
  if FFlavor = pfPosix then
  begin
    Result := (Length(S) > 0) and (S[1] = '/');
    Exit;
  end;
  { only the start matters }
  T := Copy(S, 1, 3);
  T := ReplaceChar(T, '/', '\');
  { also without a drive a leading slash is enough here }
  Result := ((Length(T) > 0) and (T[1] = '\')) or
    ((Length(T) >= 3) and (T[2] = ':') and (T[3] = '\'));
end;

function TPathLib.SplitRoot(const P: string): TStringTriple;
var
  NormP: string;
  Start0, Idx1, Idx2, I: Integer;
begin
  Result.Drive := '';
  Result.Root := '';
  Result.Tail := P;
  if FFlavor = pfPosix then
  begin
    { nothing in front }
    if (Length(P) = 0) or (P[1] <> '/') then
      Exit;
    { two slashes have a meaning of their own, three or more have not }
    if (Length(P) < 2) or (P[2] <> '/') or
       ((Length(P) >= 3) and (P[3] = '/')) then
    begin
      Result.Root := '/';
      Result.Tail := Copy(P, 2, Length(P));
    end
    else
    begin
      Result.Root := Copy(P, 1, 2);
      Result.Tail := Copy(P, 3, Length(P));
    end;
    Exit;
  end;
  { ntpath.splitroot }
  NormP := ReplaceChar(P, '/', '\');
  if (Length(NormP) > 0) and (NormP[1] = '\') then
  begin
    { two slashes: the name of another machine or a device }
    if (Length(NormP) > 1) and (NormP[2] = '\') then
    begin
      if (Length(NormP) >= 8) and
         { the long form of the same thing }
         (PyStr.Upper(Copy(NormP, 1, 8)) = '\\?\UNC\') then
        Start0 := 8
      else
        Start0 := 2;
      { the end of the name of the machine }
      Idx1 := 0;
      Idx2 := 0;
      for I := Start0 + 1 to Length(NormP) do
        if NormP[I] = '\' then
        begin
          Idx1 := I;
          Break;
        end;
      { only a machine, no folder on it }
      if Idx1 = 0 then
      begin
        Result.Drive := P;
        Result.Root := '';
        Result.Tail := '';
        Exit;
      end;
      { the end of the name of the shared folder }
      for I := Idx1 + 1 to Length(NormP) do
        if NormP[I] = '\' then
        begin
          Idx2 := I;
          Break;
        end;
      if Idx2 = 0 then
      begin
        Result.Drive := P;
        Result.Root := '';
        Result.Tail := '';
        Exit;
      end;
      { machine and folder together act as the drive }
      Result.Drive := Copy(P, 1, Idx2 - 1);
      Result.Root := Copy(P, Idx2, 1);
      Result.Tail := Copy(P, Idx2 + 1, Length(P));
    end
    else
    begin
      Result.Root := Copy(P, 1, 1);
      Result.Tail := Copy(P, 2, Length(P));
    end;
  end
  else if (Length(NormP) > 1) and (NormP[2] = ':') then
  begin
    { a drive with a root, like C:\ }
    if (Length(NormP) > 2) and (NormP[3] = '\') then
    begin
      Result.Drive := Copy(P, 1, 2);
      Result.Root := Copy(P, 3, 1);
      Result.Tail := Copy(P, 4, Length(P));
    end
    else
    { a drive alone means its current folder }
    begin
      Result.Drive := Copy(P, 1, 2);
      Result.Root := '';
      Result.Tail := Copy(P, 3, Length(P));
    end;
  end;
end;

function TPathLib.SplitDrive(const P: string): TStringPair;
var
  R: TStringTriple;
begin
  R := SplitRoot(P);
  { the root goes to the tail here }
  Result.Head := R.Drive;
  Result.Tail := R.Root + R.Tail;
end;

function TPathLib.Join(const Parts: array of string): string;
var
  I: Integer;
  SepC: Char;
  B: string;
  RDrive, RRoot, RPath, PDrive, PRoot, PPath: string;
  TR: TStringTriple;
begin
  Result := '';
  if Length(Parts) = 0 then
    Exit;
  if FFlavor = pfPosix then
  begin
    SepC := '/';
    Result := Parts[0];
    for I := 1 to High(Parts) do
    begin
      B := Parts[I];
      { this part begins at the root, so forget all before }
      if (Length(B) > 0) and (B[1] = SepC) then
        Result := B
      { there is a slash already, or nothing at all }
      else if (Result = '') or
              ((Length(Result) > 0) and (Result[Length(Result)] = SepC)) then
        Result := Result + B
      else
        Result := Result + SepC + B;
    end;
    Exit;
  end;
  SepC := '\';
  TR := SplitRoot(Parts[0]);
  RDrive := TR.Drive;
  RRoot := TR.Root;
  RPath := TR.Tail;
  for I := 1 to High(Parts) do
  begin
    TR := SplitRoot(Parts[I]);
    PDrive := TR.Drive;
    PRoot := TR.Root;
    PPath := TR.Tail;
    { this part begins at the root }
    if PRoot <> '' then
    begin
      if (PDrive <> '') or (RDrive = '') then
        RDrive := PDrive;
      RRoot := PRoot;
      RPath := PPath;
      Continue;
    end
    { another drive }
    else if (PDrive <> '') and (PDrive <> RDrive) then
    begin
      { really another one, so forget all before }
      if PyStr.Lower(PDrive) <> PyStr.Lower(RDrive) then
      begin
        RDrive := PDrive;
        RRoot := PRoot;
        RPath := PPath;
        Continue;
      end;
      { the same one in other letters }
      RDrive := PDrive;
    end;
    { one slash between the parts }
    if (RPath <> '') and not IsSepCh(RPath[Length(RPath)]) then
      RPath := RPath + SepC;
    RPath := RPath + PPath;
  end;
  { a path on another machine needs a slash after its name }
  if (RPath <> '') and (RRoot = '') and (RDrive <> '') and
     not IsSepCh(RDrive[Length(RDrive)]) and
     (RDrive[Length(RDrive)] <> ':') then
    Result := RDrive + SepC + RPath
  else
    Result := RDrive + RRoot + RPath;
end;

function TPathLib.Split(const P: string): TStringPair;
var
  I, SepIdx: Integer;
  Head, Tail: string;
  R: TStringTriple;
  AllSeps: string;
begin
  if FFlavor = pfPosix then
  begin
    SepIdx := 0;
    for I := Length(P) downto 1 do
      if P[I] = '/' then
      begin
        SepIdx := I;
        Break;
      end;
    { the slash stays with the head for now }
    Head := Copy(P, 1, SepIdx);
    Tail := Copy(P, SepIdx + 1, Length(P));
    { cut it off, unless the head is only slashes }
    if (Head <> '') and (TrimSepRight(Head, '/') <> '') then
      Head := TrimSepRight(Head, '/');
    Result.Head := Head;
    Result.Tail := Tail;
    Exit;
  end;
  R := SplitRoot(P);
  AllSeps := '\/';
  I := Length(R.Tail);
  { back to the last slash }
  while (I > 0) and (Pos(R.Tail[I], AllSeps) = 0) do
    Dec(I);
  Head := Copy(R.Tail, 1, I);
  Tail := Copy(R.Tail, I + 1, Length(R.Tail));
  Result.Head := R.Drive + R.Root + TrimSepRight(Head, AllSeps);
  Result.Tail := Tail;
end;

function TPathLib.SplitExt(const P: string): TStringPair;
var
  SepIdx, DotIdx, FilenameIdx, I: Integer;
  SepChars: string;
begin
  SepChars := '/';
  if FFlavor = pfNt then
    SepChars := '\/';
  SepIdx := 0;
  DotIdx := 0;
  { the last slash }
  for I := Length(P) downto 1 do
    if Pos(P[I], SepChars) > 0 then
    begin
      SepIdx := I;
      Break;
    end;
  { the last dot }
  for I := Length(P) downto 1 do
    if P[I] = '.' then
    begin
      DotIdx := I;
      Break;
    end;
  { the dot must be in the name, not in a folder }
  if DotIdx > SepIdx then
  begin
    FilenameIdx := SepIdx + 1;
    while FilenameIdx < DotIdx do
    begin
      { names like .profile have no ending }
      if P[FilenameIdx] <> '.' then
      begin
        Result.Head := Copy(P, 1, DotIdx - 1);
        Result.Tail := Copy(P, DotIdx, Length(P) - DotIdx + 1);
        Exit;
      end;
      Inc(FilenameIdx);
    end;
  end;
  Result.Head := P;
  Result.Tail := '';
end;

function TPathLib.BaseName(const P: string): string;
begin
  Result := Split(P).Tail;
end;

function TPathLib.DirName(const P: string): string;
begin
  Result := Split(P).Head;
end;

function TPathLib.NormPath(const P: string): string;
var
  R: TStringTriple;
  Comps, NewComps: TStringArray;
  I: Integer;
  S, Prefix: string;
begin
  if FFlavor = pfPosix then
  begin
    if P = '' then
      Exit('.');
    R := SplitRoot(P);
    Comps := SplitOnChar(R.Tail, '/');
    NewComps := nil;
    for I := 0 to High(Comps) do
    begin
      { these two change nothing }
      if (Comps[I] = '') or (Comps[I] = '.') then
        Continue;
      { .. stays when there is nothing before it to go up from }
      if (Comps[I] <> '..') or
         ((R.Root = '') and (Length(NewComps) = 0)) or
         ((Length(NewComps) > 0) and (NewComps[High(NewComps)] = '..')) then
      begin
        SetLength(NewComps, Length(NewComps) + 1);
        NewComps[High(NewComps)] := Comps[I];
      end
      { go one up }
      else if Length(NewComps) > 0 then
        SetLength(NewComps, Length(NewComps) - 1);
    end;
    Result := R.Root + JoinWithChar(NewComps, '/');
    { nothing left means the current folder }
    if Result = '' then
      Result := '.';
    Exit;
  end;
  { ntpath.normpath: builder equivalent of CPython's in-place deletion }
  S := ReplaceChar(P, '/', '\');
  { the drive and the root stay as they are }
  R := SplitRoot(S);
  Prefix := R.Drive + R.Root;
  Comps := SplitOnChar(R.Tail, '\');
  NewComps := nil;
  for I := 0 to High(Comps) do
  begin
    if (Comps[I] = '') or (Comps[I] = '.') then
      Continue;
    if Comps[I] = '..' then
    begin
      if (Length(NewComps) > 0) and (NewComps[High(NewComps)] <> '..') then
        SetLength(NewComps, Length(NewComps) - 1)
      { nothing to go up from, so keep it }
      else if (Length(NewComps) = 0) and (R.Root = '') then
      begin
        SetLength(NewComps, Length(NewComps) + 1);
        NewComps[High(NewComps)] := '..';
      end
      else if Length(NewComps) > 0 then
      begin
        { previous is '..': keep }
        SetLength(NewComps, Length(NewComps) + 1);
        NewComps[High(NewComps)] := '..';
      end;
      { else: leading '..' at root is dropped }
    end
    else
    begin
      SetLength(NewComps, Length(NewComps) + 1);
      NewComps[High(NewComps)] := Comps[I];
    end;
  end;
  { nothing left means the current folder }
  if (Prefix = '') and (Length(NewComps) = 0) then
  begin
    SetLength(NewComps, 1);
    NewComps[0] := '.';
  end;
  Result := Prefix + JoinWithChar(NewComps, '\');
end;

function IsWordChar(C: Char): Boolean;
begin
  Result := (C in ['A'..'Z', 'a'..'z', '0'..'9', '_']);
end;

function TPathLib.ExpandUser(const P: string): string;
var
  I, SepPos: Integer;
  Home, TargetUser, CurrentUser, Drive: string;
begin
  Result := P;
  if (Length(P) = 0) or (P[1] <> '~') then
    Exit;
  if FFlavor = pfPosix then
  begin
    SepPos := 0;
    { the name of the user ends at the slash }
    for I := 2 to Length(P) do
      if P[I] = '/' then
      begin
        SepPos := I;
        Break;
      end;
    if SepPos = 0 then
      SepPos := Length(P) + 1;
    if SepPos = 2 then
    begin
      { bare '~' (or '~/...') }
      { without the variable ask the system }
      if not EnvValue('HOME', Home) then
        if not (Assigned(UserHomeHook) and UserHomeHook('', Home)) then
          Exit;
    end
    { the home of another user }
    else if not (Assigned(UserHomeHook) and
      UserHomeHook(Copy(P, 2, SepPos - 2), Home)) then
      Exit;
    Home := TrimSepRight(Home, '/');
    Result := Home + Copy(P, SepPos, Length(P));
    { the home can be the root }
    if Result = '' then
      Result := '/';
    Exit;
  end;
  { ntpath.expanduser }
  I := 2;
  while (I <= Length(P)) and not IsSepCh(P[I]) do
    Inc(I);
  SepPos := I;  { 1-based index of first sep, or len+1 }
  if EnvValue('USERPROFILE', Home) then
  begin
    { use it }
  end
  else if not EnvValue('HOMEPATH', Home) then
    Exit
  else
  begin
    Drive := '';
    { Windows can split the home in two parts }
    EnvValue('HOMEDRIVE', Drive);
    Home := Join([Drive, Home]);
  end;
  if SepPos <> 2 then
  begin
    { ~user }
    TargetUser := Copy(P, 2, SepPos - 2);
    EnvValue('USERNAME', CurrentUser);
    if TargetUser <> CurrentUser then
    begin
      { the homes of all users stand side by side }
      if CurrentUser <> BaseName(Home) then
        Exit;
      Home := Join([DirName(Home), TargetUser]);
    end;
  end;
  Result := Home + Copy(P, SepPos, Length(P) - SepPos + 1);
end;

function TPathLib.ExpandVars(const P: string): string;
var
  I, J, K, NameEnd: Integer;
  Name, Value, Raw: string;

  function Lookup(const N: string; out V: string): Boolean;
  begin
    Result := EnvValue(N, V);
  end;

begin
  Result := P;
  if FFlavor = pfPosix then
  begin
    Result := '';
    I := 1;
    while I <= Length(P) do
    begin
      if P[I] = '$' then
      begin
        { the name stands in braces }
        if (I < Length(P)) and (P[I + 1] = '{') then
        begin
          NameEnd := I + 2;
          while (NameEnd <= Length(P)) and (P[NameEnd] <> '}') do
            Inc(NameEnd);
          if NameEnd > Length(P) then
          begin
            { unterminated dollar-brace: unchanged to end }
            Result := Result + Copy(P, I, Length(P));
            Break;
          end;
          Name := Copy(P, I + 2, NameEnd - (I + 2));
          Raw := Copy(P, I, NameEnd - I + 1);
          { an unknown name stays as it is }
          if Lookup(Name, Value) then
            Result := Result + Value
          else
            Result := Result + Raw;
          I := NameEnd + 1;
          Continue;
        end
        else if (I < Length(P)) and IsWordChar(P[I + 1]) then
        begin
          { as far as letters, digits and underscores go }
          J := I + 1;
          while (J <= Length(P)) and IsWordChar(P[J]) do
            Inc(J);
          Name := Copy(P, I + 1, J - (I + 1));
          Raw := Copy(P, I, J - I);
          if Lookup(Name, Value) then
            Result := Result + Value
          else
            Result := Result + Raw;
          I := J;
          Continue;
        end;
      end;
      { all other signs stay }
      Result := Result + P[I];
      Inc(I);
    end;
    Exit;
  end;
  { ntpath.expandvars scanner }
  Result := '';
  I := 1;
  while I <= Length(P) do
  begin
    if P[I] = '''' then
    begin
      { quoted span verbatim (incl. closing quote if present) }
      J := I + 1;
      while (J <= Length(P)) and (P[J] <> '''') do
        Inc(J);
      if J <= Length(P) then
        Inc(J);  { include closing quote }
      Result := Result + Copy(P, I, J - I);
      I := J;
      Continue;
    end;
    if P[I] = '%' then
    begin
      { two of them stand for one }
      if (I < Length(P)) and (P[I + 1] = '%') then
      begin
        Result := Result + '%';
        Inc(I, 2);
        Continue;
      end;
      J := I + 1;
      while (J <= Length(P)) and (P[J] <> '%') do
        Inc(J);
      { no second one, so all the rest stays }
      if J > Length(P) then
      begin
        Result := Result + Copy(P, I, Length(P));
        Break;
      end;
      Name := Copy(P, I + 1, J - (I + 1));
      Raw := Copy(P, I, J - I + 1);
      if Lookup(Name, Value) then
        Result := Result + Value
      else
        Result := Result + Raw;
      I := J + 1;
      Continue;
    end;
    if P[I] = '$' then
    begin
      { two of them stand for one }
      if (I < Length(P)) and (P[I + 1] = '$') then
      begin
        Result := Result + '$';
        Inc(I, 2);
        Continue;
      end;
      if (I < Length(P)) and (P[I + 1] = '{') then
      begin
        K := I + 2;
        while (K <= Length(P)) and (P[K] <> '}') do
          Inc(K);
        { no closing brace, so all the rest stays }
        if K > Length(P) then
        begin
          Result := Result + Copy(P, I, Length(P));
          Break;
        end;
        Name := Copy(P, I + 2, K - (I + 2));
        Raw := Copy(P, I, K - I + 1);
        if Lookup(Name, Value) then
          Result := Result + Value
        else
          Result := Result + Raw;
        I := K + 1;
        Continue;
      end;
      if (I < Length(P)) and (IsWordChar(P[I + 1]) or (P[I + 1] = '-')) then
      begin
        J := I + 1;
        { here a dash can be in the name too }
        while (J <= Length(P)) and (IsWordChar(P[J]) or (P[J] = '-')) do
          Inc(J);
        Name := Copy(P, I + 1, J - (I + 1));
        Raw := Copy(P, I, J - I);
        if Lookup(Name, Value) then
          Result := Result + Value
        else
          Result := Result + Raw;
        I := J;
        Continue;
      end;
    end;
    Result := Result + P[I];
    Inc(I);
  end;
end;

function TPathLib.AbsPathCwd(const P, Cwd: string): string;
var
  Joined: string;
begin
  if IsAbs(P) then
    Joined := P
  else
    Joined := Join([Cwd, P]);
  { also makes it as short as possible }
  Result := NormPath(Joined);
end;

function TPathLib.AbsPath(const P: string): string;
begin
  Result := AbsPathCwd(P, GetCurrentDir);
end;

function TPathLib.RelPathCwd(const Path, Start, Cwd: string): string;
var
  StartList, PathList, RelList: TStringArray;
  S: string;
  I, Common: Integer;
  StartAbs, PathAbs: string;
  R1, R2: TStringTriple;
begin
  if Path = '' then
    { as in Python }
    raise EOsPathError.Create('no path specified');
  S := Start;
  if S = '' then
    S := '.';
  StartAbs := AbsPathCwd(S, Cwd);
  PathAbs := AbsPathCwd(Path, Cwd);
  if FFlavor = pfNt then
  begin
    R1 := SplitRoot(StartAbs);
    R2 := SplitRoot(PathAbs);
    { there is no way from one drive to another }
    if NormCase(R1.Drive) <> NormCase(R2.Drive) then
      raise EOsPathError.CreateFmt('path is on mount %s, start on mount %s',
        [R2.Drive, R1.Drive]);
    { component lists from tails (split on '\' after folding '/') }
    StartList := SplitOnChar(ReplaceChar(R1.Tail, '/', '\'), '\');
    PathList := SplitOnChar(ReplaceChar(R2.Tail, '/', '\'), '\');
    { drop empty components }
    StartList := FilterEmpty(StartList);
    PathList := FilterEmpty(PathList);
    Common := 0;
    { how many parts are the same }
    while (Common < Length(StartList)) and (Common < Length(PathList)) and
          (NormCase(StartList[Common]) = NormCase(PathList[Common])) do
      Inc(Common);
  end
  else
  begin
    StartList := FilterEmpty(SplitOnChar(StartAbs, '/'));
    PathList := FilterEmpty(SplitOnChar(PathAbs, '/'));
    Common := 0;
    while (Common < Length(StartList)) and (Common < Length(PathList)) and
          (StartList[Common] = PathList[Common]) do
      Inc(Common);
  end;
  RelList := nil;
  { one up for each part that is only in the start }
  for I := Common to High(StartList) do
    RelList := AppendStr(RelList, '..');
  { then down to the wanted place }
  for I := Common to High(PathList) do
    RelList := AppendStr(RelList, PathList[I]);
  { both are the same }
  if Length(RelList) = 0 then
    Result := '.'
  else
    Result := Join(RelList);
end;

function FilterEmpty(const A: array of string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(A) do
    if A[I] <> '' then
      Result := AppendStr(Result, A[I]);
end;

function AppendStr(const A: array of string; const S: string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A) + 1);
  for I := 0 to High(A) do
    Result[I] := A[I];
  Result[High(Result)] := S;
end;

function TPathLib.RelPath(const Path, Start: string): string;
begin
  Result := RelPathCwd(Path, Start, GetCurrentDir);
end;

function TPathLib.CommonPrefix(const Paths: array of string): string;
var
  S1, S2: string;
  I, J, N: Integer;
  MinS, MaxS: string;
begin
  if Length(Paths) = 0 then
    Exit('');
  MinS := Paths[0];
  MaxS := Paths[0];
  { what the smallest and the biggest share, all share }
  for I := 1 to High(Paths) do
  begin
    if Paths[I] < MinS then
      MinS := Paths[I];
    if Paths[I] > MaxS then
      MaxS := Paths[I];
  end;
  S1 := MinS;
  S2 := MaxS;
  for J := 1 to Length(S1) do
    if S1[J] <> S2[J] then
    begin
      N := J;
      { not in the middle of a UTF-8 character: go back to its first byte }
      while (N > 1) and (((Ord(S1[N]) and $C0) = $80) or
        ((Ord(S2[N]) and $C0) = $80)) do
        Dec(N);
      Result := Copy(S1, 1, N - 1);
      Exit;
    end;
  Result := S1;
end;

function TPathLib.CommonPath(const Paths: array of string): string;
var
  I, Idx: Integer;
  P0: string;
  SplitPaths: array of TStringArray;
  S1, S2, Common: TStringArray;
  IsAbsAll, SameDrive: Boolean;
  Drive0: string;
  RootAll: string;
  R: TStringTriple;
begin
  if Length(Paths) = 0 then
    raise EOsPathError.Create('commonpath() arg is an empty sequence');
  if FFlavor = pfPosix then
  begin
    IsAbsAll := (Length(Paths[0]) > 0) and (Paths[0][1] = '/');
    for I := 1 to High(Paths) do
      { either all begin at the root or none }
      if ((Length(Paths[I]) > 0) and (Paths[I][1] = '/')) <> IsAbsAll then
        raise EOsPathError.Create('Can''t mix absolute and relative paths');
    SetLength(SplitPaths, Length(Paths));
    for I := 0 to High(Paths) do
      { the parts without the empty ones and the dots }
      SplitPaths[I] := FilterEmpty(FilterDot(SplitOnChar(Paths[I], '/')));
    S1 := MinStrArray(SplitPaths);
    S2 := MaxStrArray(SplitPaths);
    Common := CopyStrArray(S1);
    for Idx := 0 to High(S1) do
      if S1[Idx] <> S2[Idx] then
      { up to the first part that differs }
      begin
        SetLength(Common, Idx);
        Break;
      end;
    if IsAbsAll then
      Result := '/' + JoinWithChar(Common, '/')
    else
      Result := JoinWithChar(Common, '/');
    Exit;
  end;
  { ntpath.commonpath }
  P0 := ReplaceChar(Paths[0], '/', '\');
  SetLength(SplitPaths, Length(Paths));
  RootAll := '';
  Drive0 := '';
  SameDrive := True;
  { small and capital letters are the same, and so are both slashes }
  for I := 0 to High(Paths) do
  begin
    R := SplitRoot(PyStr.Lower(ReplaceChar(Paths[I], '/', '\')));
    if I = 0 then
    begin
      RootAll := R.Root;
      Drive0 := R.Drive;
    end
    else if R.Root <> RootAll then
      raise EOsPathError.Create('Can''t mix absolute and relative paths');
    if R.Drive <> Drive0 then
      SameDrive := False;
    SplitPaths[I] := FilterEmpty(FilterDot(SplitOnChar(R.Tail, '\')));
  end;
  if not SameDrive then
    raise EOsPathError.Create('Paths don''t have the same drive');
  { the result has the letters of the first path }
  R := SplitRoot(P0);
  Common := FilterEmpty(FilterDot(SplitOnChar(R.Tail, '\')));
  S1 := MinStrArray(SplitPaths);
  S2 := MaxStrArray(SplitPaths);
  Idx := 0;
  while (Idx <= High(S1)) and (S1[Idx] = S2[Idx]) do
    Inc(Idx);
  SetLength(Common, Idx);
  Result := R.Drive + R.Root + JoinWithChar(Common, '\');
end;

function FilterDot(const A: array of string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(A) do
    if A[I] <> '.' then
      Result := AppendStr(Result, A[I]);
end;

function CopyStrArray(const A: array of string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
    Result[I] := A[I];
end;

function StrArrayLess(const A, B: TStringArray): Boolean;
var
  I, Lim: Integer;
begin
  Lim := High(A);
  if High(B) < Lim then
    Lim := High(B);
  { the first part that differs decides }
  for I := 0 to Lim do
  begin
    if A[I] < B[I] then
      Exit(True);
    if A[I] > B[I] then
      Exit(False);
  end;
  { else the shorter one is the smaller one }
  Result := Length(A) < Length(B);
end;

function MinStrArray(const A: array of TStringArray): TStringArray;
var
  I: Integer;
begin
  Result := A[0];
  for I := 1 to High(A) do
    if StrArrayLess(A[I], Result) then
      Result := A[I];
end;

function MaxStrArray(const A: array of TStringArray): TStringArray;
var
  I: Integer;
begin
  Result := A[0];
  for I := 1 to High(A) do
    if StrArrayLess(Result, A[I]) then
      Result := A[I];
end;

{ ---- Host queries ---- }

function TPathLib.Exists(const P: string): Boolean;
begin
  Result := GenericPath.GenericExists(P);
end;

{$IFDEF WINDOWS}
const
  OP_REPARSE_POINT = $400;
  OP_TAG_SYMLINK = $A000000C;
  OP_TAG_MOUNT_POINT = $A0000003;
  { GetLastError values that the walk to the real path steps over }
  OP_ALLOWED_ERRORS: array[0..14] of DWORD = (1, 2, 3, 5, 21, 32, 50, 53,
    65, 67, 87, 123, 161, 1920, 1921);

function OP_GetFileAttributesW(FileName: PWideChar): DWORD;
  stdcall; external 'kernel32.dll' name 'GetFileAttributesW';
function OP_FindFirstFileW(FileName: PWideChar;
  out FD: WIN32_FIND_DATAW): THandle;
  stdcall; external 'kernel32.dll' name 'FindFirstFileW';
function OP_GetFinalPathNameByHandleW(H: THandle; Buf: PWideChar;
  Size, Flags: DWORD): DWORD;
  stdcall; external 'kernel32.dll' name 'GetFinalPathNameByHandleW';
function OP_GetVolumePathNameW(FileName, Buf: PWideChar;
  Size: DWORD): LongBool;
  stdcall; external 'kernel32.dll' name 'GetVolumePathNameW';

{ the kind of a link, or 0 for all else }
function ReparseTag(const P: string): DWORD;
var
  FD: WIN32_FIND_DATAW;
  H: THandle;
  Attr: DWORD;
  Name: UnicodeString;
begin
  Name := UnicodeString(P);
  Attr := OP_GetFileAttributesW(PWideChar(Name));
  if (Attr = DWORD($FFFFFFFF)) or ((Attr and OP_REPARSE_POINT) = 0) then
    Exit(0);
  { FindFirstFile takes no separator at the end }
  while (Length(Name) > 1) and (Name[Length(Name)] in ['\', '/']) do
    SetLength(Name, Length(Name) - 1);
  H := OP_FindFirstFileW(PWideChar(Name), FD);
  if H = INVALID_HANDLE_VALUE then
    Exit(0);
  Windows.FindClose(H);
  Result := FD.dwReserved0;
end;

function TPathLib.Lexists(const P: string): Boolean;
begin
  Result := OP_GetFileAttributesW(PWideChar(UnicodeString(P))) <>
    DWORD($FFFFFFFF);
end;

function TPathLib.IsLink(const P: string): Boolean;
begin
  Result := ReparseTag(P) = OP_TAG_SYMLINK;
end;

function TPathLib.IsJunction(const P: string): Boolean;
begin
  Result := ReparseTag(P) = OP_TAG_MOUNT_POINT;
end;
{$ELSE}
function TPathLib.Lexists(const P: string): Boolean;
var
  St: BaseUnix.Stat;
begin
  Result := FpLstat(P, St) = 0;
end;

function TPathLib.IsLink(const P: string): Boolean;
var
  St: BaseUnix.Stat;
begin
  Result := (FpLstat(P, St) = 0) and FpS_ISLNK(St.st_mode);
end;

function TPathLib.IsJunction(const P: string): Boolean;
begin
  Result := False;
end;
{$ENDIF}

{ repr() of a path for a message }
function PathRepr(const P: string): string;
var
  Quote: Char;
begin
  Quote := '''';
  if (Pos('''', P) > 0) and (Pos('"', P) = 0) then
    Quote := '"';
  Result := StringReplace(P, '\', '\\', [rfReplaceAll]);
  if Quote = '''' then
    Result := StringReplace(Result, '''', '\''', [rfReplaceAll]);
  Result := Quote + Result + Quote;
end;

type
  { strict=False, True and ALLOW_MISSING }
  TStrictness = (stLoose, stStrict, stAllowMissing);

{ _joinrealpath: Path is without links already, Rest is to be added. Ok is
  False for a circle of links. Seen has each link with its place, or with
  #0 while that is not known }
function JoinRealPath(Lib: TPathLib; Path, Rest: string;
  Strict: TStrictness; Seen: TStringList; out Ok: Boolean): string;
var
  Name, NewPath, Target: string;
  P, I: Integer;
  Pair: TStringPair;
  Link: Boolean;
  {$IFDEF UNIX}
  Code: Integer;
  {$ENDIF}
begin
  Ok := True;
  if Lib.IsAbs(Rest) then
  begin
    { start again from the root }
    Rest := Copy(Rest, 2, MaxInt);
    Path := '/';
  end;
  while Rest <> '' do
  begin
    { take the next part }
    P := Pos('/', Rest);
    if P = 0 then
      P := Length(Rest) + 1;
    Name := Copy(Rest, 1, P - 1);
    Rest := Copy(Rest, P + 1, MaxInt);
    if (Name = '') or (Name = '.') then
      Continue;
    if Name = '..' then
    begin
      if Path = '' then
        Path := '..'
      else
      begin
        Pair := Lib.Split(Path);
        Path := Pair.Head;
        { there was nothing to go up from, so both stay }
        if Pair.Tail = '..' then
          Path := Lib.Join([Path, '..', '..']);
      end;
      Continue;
    end;
    NewPath := Lib.Join([Path, Name]);
    Link := Lib.IsLink(NewPath);
    { DOWNPORT: raise -> error code }
    {$IFDEF UNIX}
    if (Strict <> stLoose) and not Link and not Lib.Lexists(NewPath) then
    begin
      Code := FpGetErrno;
      if (Strict = stStrict) or (Code <> ESysENOENT) then
        raise PyErrors.PyOSError(Code, PathRepr(NewPath));
    end;
    {$ENDIF}
    if not Link then
    begin
      Path := NewPath;
      Continue;
    end;
    I := Seen.IndexOfName(NewPath);
    if I >= 0 then
    begin
      Path := Seen.ValueFromIndex[I];
      if Path <> #0 then
        Continue;
      { it leads to itself }
      if Strict <> stLoose then
        raise PyErrors.PyOSError({$IFDEF UNIX}ESysELOOP{$ELSE}40{$ENDIF},
          PathRepr(NewPath));
      Ok := False;
      Exit(Lib.Join([NewPath, Rest]));
    end;
    I := Seen.Add(NewPath + Seen.NameValueSeparator + #0);
    Target := '';
    {$IFDEF UNIX}
    Target := FpReadLink(NewPath);
    {$ENDIF}
    { what the link holds can be a path with links again }
    Path := JoinRealPath(Lib, Path, Target, Strict, Seen, Ok);
    if not Ok then
      Exit(Lib.Join([Path, Rest]));
    Seen[I] := NewPath + Seen.NameValueSeparator + Path;
  end;
  Result := Path;
end;

{$IFDEF WINDOWS}
{ nt._getfinalpathname; False with the Windows error }
function FinalPathName(const P: string; out Final: string;
  out Err: DWORD): Boolean;
var
  H: THandle;
  Buf: UnicodeString;
  Len: DWORD;
begin
  Final := '';
  Err := 0;
  { FILE_FLAG_BACKUP_SEMANTICS is needed to open a directory }
  H := CreateFileW(PWideChar(UnicodeString(P)), 0, 0, nil, OPEN_EXISTING,
    $02000000, 0);
  if H = INVALID_HANDLE_VALUE then
  begin
    Err := GetLastError;
    Exit(False);
  end;
  try
    Buf := '';
    SetLength(Buf, 32768);
    Len := OP_GetFinalPathNameByHandleW(H, PWideChar(Buf), Length(Buf), 0);
    Result := (Len > 0) and (Len < DWORD(Length(Buf)));
    if Result then
    begin
      SetLength(Buf, Len);
      Final := string(Buf);
    end
    else
      Err := GetLastError;
  finally
    CloseHandle(H);
  end;
end;

{ _readlink_deep: follows links that lead nowhere as far as they go }
function ReadLinkDeep(Lib: TPathLib; Path: string; Strict: TStrictness):
  string;
var
  Seen: TStringList;
  Old: string;
begin
  Seen := TStringList.Create;
  try
    Seen.CaseSensitive := True;
    while Seen.IndexOf(Lib.NormCase(Path)) < 0 do
    begin
      Seen.Add(Lib.NormCase(Path));
      Old := Path;
      try
        Path := Os.OsReadlink(Path);
      except
        on E: EPyOSError do
        begin
          if (Strict = stAllowMissing) and
            not (E is EPyFileNotFoundError) then
            raise;
          case E.WinError of
            1, 2, 3, 5, 21, 32, 50, 67, 87, 4390, 4392, 4393:
              Break;
          else
            raise;
          end;
        end;
        { no link at all }
        on EPyValueError do
          Break;
      end;
      { links may be relative, to their own directory }
      if not Lib.IsAbs(Path) then
      begin
        { for other things than links nobody knows to what }
        if not GenericPath.GenericIsLink(Old) then
          Exit(Old);
        Path := Lib.NormPath(Lib.Join([Lib.DirName(Old), Path]));
      end;
    end;
  finally
    Seen.Free;
  end;
  Result := Path;
end;

{ is it a FileNotFoundError? }
function Missing(Err: DWORD): Boolean;
var
  E: EPyOSError;
begin
  E := PyErrors.PyWindowsError(Err);
  Result := E is EPyFileNotFoundError;
  E.Free;
end;

{ _getfinalpathname_nonstrict: as much of the path as there is }
function FinalPathNonStrict(Lib: TPathLib; Path: string;
  Strict: TStrictness): string;
var
  Tail, Final: string;
  Pair: TStringPair;
  Err: DWORD;
  I: Integer;
  Allowed: Boolean;
begin
  Tail := '';
  while Path <> '' do
  begin
    if FinalPathName(Path, Final, Err) then
    begin
      if Tail = '' then
        Exit(Final);
      Exit(Lib.Join([Final, Tail]));
    end;
    Allowed := False;
    for I := 0 to High(OP_ALLOWED_ERRORS) do
      Allowed := Allowed or (OP_ALLOWED_ERRORS[I] = Err);
    if not Allowed or ((Strict = stAllowMissing) and not Missing(Err)) then
      raise PyErrors.PyWindowsError(Err, PathRepr(Path));
    { Windows could not follow it to the end, but perhaps we can }
    try
      Final := ReadLinkDeep(Lib, Path, Strict);
    except
      on E: EPyOSError do
      begin
        if (Strict = stAllowMissing) and not (E is EPyFileNotFoundError) then
          raise;
        Final := Path;
      end;
    end;
    if Final <> Path then
    begin
      if Tail = '' then
        Exit(Final);
      Exit(Lib.Join([Final, Tail]));
    end;
    Pair := Lib.Split(Path);
    Path := Pair.Head;
    if (Path <> '') and (Pair.Tail = '') then
      Exit(Path + Tail);
    if Tail = '' then
      Tail := Pair.Tail
    else
      Tail := Lib.Join([Pair.Tail, Tail]);
  end;
  Result := Tail;
end;

{ ntpath.realpath }
function WinRealPath(Lib: TPathLib; const FileName: string;
  Strict: TStrictness): string;
const
  PREFIX = '\\?\';
  UNC_PREFIX = '\\?\UNC\';
var
  Path, Short, Again: string;
  Err, FirstErr: DWORD;
  HadPrefix: Boolean;
begin
  Path := Lib.NormPath(FileName);
  if Lib.NormCase(Path) = 'nul' then
    Exit('\\.\NUL');
  HadPrefix := Copy(Path, 1, 4) = PREFIX;
  if not HadPrefix and not Lib.IsAbs(Path) then
    Path := Lib.Join([GetCurrentDir, Path]);
  Again := Path;
  FirstErr := 0;
  if not FinalPathName(Again, Path, FirstErr) then
  begin
    if (Strict = stStrict) or
      ((Strict = stAllowMissing) and not Missing(FirstErr)) then
      raise PyErrors.PyWindowsError(FirstErr, PathRepr(Again));
    Path := FinalPathNonStrict(Lib, Again, Strict);
  end;
  if HadPrefix or (Copy(Path, 1, 4) <> PREFIX) then
    Exit(Path);
  if Copy(Path, 1, 8) = UNC_PREFIX then
    Short := '\\' + Copy(Path, 9, MaxInt)
  else
    Short := Copy(Path, 5, MaxInt);
  { the path without the prefix must lead to the same place }
  if FinalPathName(Short, Again, Err) then
  begin
    if Again = Path then
      Path := Short;
  end
  else if Err = FirstErr then
    Path := Short;
  Result := Path;
end;
{$ENDIF}

function RealPathOf(Lib: TPathLib; const P: string; Strict: TStrictness):
  string;
var
  Seen: TStringList;
  Ok: Boolean;
begin
  if Lib.FFlavor = pfNt then
  begin
    {$IFDEF WINDOWS}
    Exit(WinRealPath(Lib, P, Strict));
    {$ELSE}
    Exit(Lib.AbsPath(P));
    {$ENDIF}
  end;
  Seen := TStringList.Create;
  try
    Seen.NameValueSeparator := #1;
    Seen.CaseSensitive := True;
    Result := JoinRealPath(Lib, '', P, Strict, Seen, Ok);
  finally
    Seen.Free;
  end;
  Result := Lib.AbsPath(Result);
end;

function TPathLib.RealPath(const P: string; Strict: Boolean): string;
begin
  if Strict then
    Result := RealPathOf(Self, P, stStrict)
  else
    Result := RealPathOf(Self, P, stLoose);
end;

function TPathLib.RealPathAllowMissing(const P: string): string;
begin
  Result := RealPathOf(Self, P, stAllowMissing);
end;

function TPathLib.IsMount(const P: string): Boolean;
var
  Full: string;
  Parts: TStringTriple;
  {$IFDEF UNIX}
  S1, S2: BaseUnix.Stat;
  {$ENDIF}
  {$IFDEF WINDOWS}
  Buf: UnicodeString;
  {$ENDIF}
begin
  if FFlavor = pfNt then
  begin
    { a drive root, the root of a share, or a mounted volume }
    Full := AbsPath(P);
    Parts := SplitRoot(Full);
    if (Parts.Drive <> '') and IsSepCh(Parts.Drive[1]) then
      Exit(Parts.Tail = '');
    if (Parts.Root <> '') and (Parts.Tail = '') then
      Exit(True);
    Result := False;
    {$IFDEF WINDOWS}
    Buf := '';
    SetLength(Buf, 32768);
    if not OP_GetVolumePathNameW(PWideChar(UnicodeString(Full)),
      PWideChar(Buf), Length(Buf)) then
      raise PyErrors.PyWindowsError(GetLastError, PathRepr(Full));
    Result := SameText(ExcludeTrailingPathDelimiter(Full),
      ExcludeTrailingPathDelimiter(string(PWideChar(Buf))));
    {$ENDIF}
    Exit;
  end;
  Result := False;
  {$IFDEF UNIX}
  { a link is never a mount point }
  if (FpLstat(P, S1) <> 0) or FpS_ISLNK(S1.st_mode) then
    Exit;
  Full := RealPath(Join([P, '..']));
  if FpLstat(Full, S2) <> 0 then
    Exit;
  { another disk than the directory above, or the root }
  Result := (S1.st_dev <> S2.st_dev) or (S1.st_ino = S2.st_ino);
  {$ENDIF}
end;

function TPathLib.IsFile(const P: string): Boolean;
begin
  Result := GenericPath.GenericIsFile(P);
end;

function TPathLib.IsDir(const P: string): Boolean;
begin
  Result := GenericPath.GenericIsDir(P);
end;

function TPathLib.GetSize(const P: string): Int64;
begin
  Result := GenericPath.GenericGetSize(P);
end;

function TPathLib.GetMtime(const P: string): Double;
begin
  Result := GenericPath.GenericGetMtime(P);
end;

function TPathLib.GetAtime(const P: string): Double;
begin
  Result := GenericPath.GenericGetAtime(P);
end;

function TPathLib.GetCtime(const P: string): Double;
begin
  Result := GenericPath.GenericGetCtime(P);
end;

function TPathLib.SameFile(const P1, P2: string): Boolean;
begin
  Result := GenericPath.GenericSameFile(P1, P2);
end;

function TPathLib.SameOpenFile(Fd1, Fd2: Integer): Boolean;
begin
  Result := GenericPath.GenericSameOpenFile(Fd1, Fd2);
end;

initialization
  SharedPosix := TSharedPathLib.Create(pfPosix);
  SharedNt := TSharedPathLib.Create(pfNt);

finalization
  SharedMayGo := True;
  FreeAndNil(SharedPosix);
  FreeAndNil(SharedNt);

end.
