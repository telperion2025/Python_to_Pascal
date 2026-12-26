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
  Host queries (SysUtils-backed, host-decoded): exists, lexists,
  isfile, isdir, getsize, getmtime.

  Documented gaps:
    - No bytes paths; strings only.
    - POSIX '~user', and '~' when HOME is unset, need the users of the
      system: they expand in a program that uses the PwdX unit (or PathLib,
      which uses it), which sets UserHomeHook. Without it the path is
      returned unchanged, as Python does without its pwd module.
    - ismount/isjunction/samefile/sameopenfile/samestat/realpath are
      not ported (need stat dev/ino + symlink resolution backends).
    - Host queries decode with the host separator regardless of flavour.
    - expandvars treats an empty environment value as unset.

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

    { Host queries (host-decoded; SysUtils backend). }
    function Exists(const P: string): Boolean;
    function Lexists(const P: string): Boolean;
    function IsFile(const P: string): Boolean;
    function IsDir(const P: string): Boolean;
    function GetSize(const P: string): Int64;
    function GetMtime(const P: string): TDateTime;
  end;

{ the path rules of POSIX and of Windows. Each call gives the same object, which
  belongs to this unit; calling Free on it does nothing }
function PosixPathLib: TPathLib;
function NtPathLib: TPathLib;

var
  { set by the PwdX unit on Unix }
  UserHomeHook: TUserHomeHook = nil;

implementation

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
  { Windows cannot tell an empty value from a missing one here }
  Value := GetEnvironmentVariable(Name);
  Result := Value <> '';
end;
{$ENDIF}

function TPathLib.NormCase(const S: string): string;
begin
  if FFlavor = pfPosix then
    Result := S
  else
    { small letters and one kind of slash make paths equal }
    Result := AnsiLowerCase(ReplaceChar(S, '/', '\'));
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
         (AnsiUpperCase(Copy(NormP, 1, 8)) = '\\?\UNC\') then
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
      if AnsiLowerCase(PDrive) <> AnsiLowerCase(RDrive) then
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
  IsAbsAll: Boolean;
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
  Drive0 := NormCase(SplitRoot(P0).Drive);
  { the same checks as above, and the same drive }
  for I := 0 to High(Paths) do
  begin
    R := SplitRoot(ReplaceChar(Paths[I], '/', '\'));
    if I = 0 then
      RootAll := R.Root
    else if R.Root <> RootAll then
      raise EOsPathError.Create('Can''t mix absolute and relative paths');
    if NormCase(R.Drive) <> Drive0 then
      raise EOsPathError.Create('Paths don''t have the same drive');
    SplitPaths[I] := FilterEmpty(FilterDot(SplitOnChar(R.Tail, '\')));
  end;
  R := SplitRoot(P0);
  Common := FilterEmpty(FilterDot(SplitOnChar(R.Tail, '\')));
  S1 := MinStrArray(SplitPaths);
  S2 := MaxStrArray(SplitPaths);
  for Idx := 0 to High(S1) do
    if S1[Idx] <> S2[Idx] then
    begin
      SetLength(Common, Idx);
      Break;
    end;
  { not longer than the shortest one }
  if High(S1) < Length(Common) then
    SetLength(Common, Length(S1));
  { CPython: common = first path components truncated to common length }
  if Length(S1) = 0 then
    Common := nil
  else
  begin
    { recompute common prefix length from S1/S2 }
    Idx := 0;
    while (Idx <= High(S1)) and (Idx <= High(S2)) and (S1[Idx] = S2[Idx]) do
      Inc(Idx);
    if Idx < Length(Common) then
      SetLength(Common, Idx);
  end;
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
  Result := FileExists(P) or DirectoryExists(P);
end;

function TPathLib.Lexists(const P: string): Boolean;
begin
  { Approximation: broken symlinks report False on this backend. }
  Result := Exists(P);
end;

function TPathLib.IsFile(const P: string): Boolean;
begin
  Result := FileExists(P);
end;

function TPathLib.IsDir(const P: string): Boolean;
begin
  Result := DirectoryExists(P);
end;

function TPathLib.GetSize(const P: string): Int64;
var
  SR: TSearchRec;
begin
  if FindFirst(P, faAnyFile, SR) <> 0 then
    raise EOsPathError.Create('No such file or directory: ' + P);
  try
    Result := SR.Size;
  finally
    FindClose(SR);
  end;
end;

function TPathLib.GetMtime(const P: string): TDateTime;
begin
  Result := FileAge(P);
  if Result < 0 then
    raise EOsPathError.Create('No such file or directory: ' + P);
end;

initialization
  SharedPosix := TSharedPathLib.Create(pfPosix);
  SharedNt := TSharedPathLib.Create(pfNt);

finalization
  SharedMayGo := True;
  FreeAndNil(SharedPosix);
  FreeAndNil(SharedNt);

end.
