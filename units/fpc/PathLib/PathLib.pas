unit PathLib;

{ PathLib - Free Pascal port of Python's pathlib module (subset).

  Translated from CPython Lib/pathlib/__init__.py documented
  behavior (3.12 branch, SHA 40533a4): pure flavour paths
  (PurePosixPath/PureWindowsPath parsing, normalization,
  parts/anchor/drive/root, name/stem/suffix(es), parent(s),
  with_name/with_stem/with_suffix, relative_to/is_relative_to,
  match, as_posix, joinpath) plus a concrete host Path subset
  (exists/is_file/is_dir/read/write bytes+text, iterdir, glob/
  rglob via the Glob unit, mkdir/rmdir/unlink/touch/rename/
  replace, current/home/absolute/resolve/expanduser).

  Adaptations: records instead of classes; equality/order are
  explicit functions (PurePathEqual); concrete operations raise
  EPathLibError with CPython-style "[Errno N] ..." messages on
  Unix (errno from the failing syscall); glob results are
  materialized sorted arrays of path strings; resolve() on
  Windows is lexical only. Symlink creation, hardlinks, chmod,
  owners/groups and stat-result objects are not ported. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EPathLibError = class(EArgumentException);

  TPurePathKind = (pkPosix, pkWindows);

  TPurePath = record
    Kind: TPurePathKind;
    Drv: string;
    Root: string;
    Parts: TStringArray;
  end;

  TPurePathArray = array of TPurePath;

  TPath = record
    Pure: TPurePath;
  end;

function PurePosixPath(const S: string): TPurePath;
function PureWindowsPath(const S: string): TPurePath;
function PurePathToString(const P: TPurePath): string;
function PurePathClassName(const P: TPurePath): string;
function PurePathSep(const P: TPurePath): Char;
function PurePathDrive(const P: TPurePath): string;
function PurePathRoot(const P: TPurePath): string;
function PurePathAnchor(const P: TPurePath): string;
function PurePathParts(const P: TPurePath): TStringArray;
function PurePathIsAbsolute(const P: TPurePath): Boolean;
function PurePathName(const P: TPurePath): string;
function PurePathStem(const P: TPurePath): string;
function PurePathSuffix(const P: TPurePath): string;
function PurePathSuffixes(const P: TPurePath): TStringArray;
function PurePathParent(const P: TPurePath): TPurePath;
function PurePathParents(const P: TPurePath): TPurePathArray;
function PurePathWithName(const P: TPurePath; const Name: string): TPurePath;
function PurePathWithStem(const P: TPurePath; const Stem: string): TPurePath;
function PurePathWithSuffix(const P: TPurePath; const Suffix: string): TPurePath;
function PurePathJoin(const P: TPurePath; const Other: string): TPurePath;
function PurePathJoinPath(const P: TPurePath; const Other: TPurePath): TPurePath;
function PurePathRelativeTo(const P, Other: TPurePath;
  WalkUp: Boolean = False): TPurePath;
function PurePathIsRelativeTo(const P, Other: TPurePath): Boolean;
function PurePathMatch(const P: TPurePath; const Pattern: string): Boolean;
function PurePathMatchCS(const P: TPurePath; const Pattern: string;
  CaseSensitive: Boolean): Boolean;
function PurePathAsPosix(const P: TPurePath): string;
function PurePathEqual(const A, B: TPurePath): Boolean;

function PathCreate(const S: string): TPath;
function PathFromPure(const P: TPurePath): TPath;
function PathStr(const P: TPath): string;
function PathJoin(const P: TPath; const Other: string): TPath;
function PathCurrentDir: TPath;
function PathHome: TPath;
function PathAbsolute(const P: TPath): TPath;
function PathResolve(const P: TPath; Strict: Boolean = False): TPath;
function PathExpandUser(const P: TPath): TPath;
function PathExists(const P: TPath): Boolean;
function PathIsFile(const P: TPath): Boolean;
function PathIsDir(const P: TPath): Boolean;
function PathIsSymlink(const P: TPath): Boolean;
function PathStatSize(const P: TPath): Int64;
function PathReadBytes(const P: TPath): TByteArray;
procedure PathWriteBytes(const P: TPath; const Data: TByteArray);
function PathReadText(const P: TPath): string;
procedure PathWriteText(const P: TPath; const Text: string);
function PathIterDir(const P: TPath): TStringArray;
function PathGlob(const P: TPath; const Pattern: string): TStringArray;
function PathRGlob(const P: TPath; const Pattern: string): TStringArray;
procedure PathMkDir(const P: TPath; Parents: Boolean = False;
  ExistOk: Boolean = False);
procedure PathRmDir(const P: TPath);
procedure PathUnlink(const P: TPath; MissingOk: Boolean = False);
procedure PathTouch(const P: TPath; ExistOk: Boolean = True);
function PathRename(const P: TPath; const Target: string): TPath;
function PathReplace(const P: TPath; const Target: string): TPath;

implementation

uses
  Classes, OsPath, FnMatch, Glob
  {$IFDEF UNIX}, BaseUnix{$ENDIF};

{ ---- helpers ---- }

function ReprStr(const S: string): string;
var
  I, B: Integer;
begin
  Result := '''';
  for I := 1 to Length(S) do
  begin
    B := Byte(Ord(S[I]));
    case B of
      39: Result := Result + '\''';
      92: Result := Result + '\\';
      10: Result := Result + '\n';
      13: Result := Result + '\r';
      9: Result := Result + '\t';
    else
      if (B < 32) or (B = 127) then
        Result := Result + Format('\x%.2x', [B])
      else
        Result := Result + S[I];
    end;
  end;
  Result := Result + '''';
end;

function LowerAsciiStr(const S: string): string;
var
  I: Integer;
  B: Byte;
begin
  Result := S;
  for I := 1 to Length(Result) do
  begin
    B := Byte(Ord(Result[I]));
    if (B >= Ord('A')) and (B <= Ord('Z')) then
      Result[I] := Chr(B + 32);
  end;
end;

function SplitOnSeps(const S: string; const Seps: string): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
  begin
    if (I > Length(S)) or (Pos(S[I], Seps) > 0) then
    begin
      if I > Start then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Copy(S, Start, I - Start);
      end;
      Start := I + 1;
    end;
  end;
end;

function ReplaceCharAll(const S: string; Old, New: Char): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    if Result[I] = Old then
      Result[I] := New;
end;

function MakePure(Kind: TPurePathKind; const Drv, Root: string;
  const Parts: TStringArray): TPurePath;
begin
  Result.Kind := Kind;
  Result.Drv := Drv;
  Result.Root := Root;
  Result.Parts := Parts;
end;

function AnchorOf(const P: TPurePath): string;
begin
  Result := P.Drv + P.Root;
end;

function FilterParts(const Raw: TStringArray): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(Raw) do
    if (Raw[I] <> '') and (Raw[I] <> '.') then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Raw[I];
    end;
end;

function ParsePosix(const S: string): TPurePath;
var
  Anchor, Rest: string;
begin
  if (Length(S) >= 2) and (S[1] = '/') and (S[2] = '/') and
    ((Length(S) = 2) or (S[3] <> '/')) then
  begin
    Anchor := '//';
    Rest := Copy(S, 3, Length(S) - 2);
  end
  else if (Length(S) >= 1) and (S[1] = '/') then
  begin
    Anchor := '/';
    Rest := Copy(S, 2, Length(S) - 1);
  end
  else
  begin
    Anchor := '';
    Rest := S;
  end;
  Result := MakePure(pkPosix, '', Anchor,
    FilterParts(SplitOnSeps(Rest, '/')));
end;

function RawSplitKeep(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

function FindCharFrom(const S: string; Ch: Char; FromPos: Integer): Integer;
var
  I: Integer;
begin
  for I := FromPos to Length(S) do
    if S[I] = Ch then
      Exit(I);
  Result := 0;
end;

procedure SplitRootWin(const S0: string; out Drv: string;
  out Root: string; out Tail: string);
{ Transliteration of ntpath.splitroot (str flavour). }
var
  S: string;
  StartPos, Index1, Index2: Integer;
begin
  S := ReplaceCharAll(S0, '/', '\');
  Drv := '';
  Root := '';
  Tail := S;
  if (Length(S) >= 1) and (S[1] = '\') then
  begin
    if (Length(S) >= 2) and (S[2] = '\') then
    begin
      if (Length(S) >= 7) and
        (LowerAsciiStr(Copy(S, 1, 7)) = '\?\unc\') then
        StartPos := 9
      else
        StartPos := 3;
      Index1 := FindCharFrom(S, '\', StartPos);
      if Index1 = 0 then
      begin
        Drv := S;
        Tail := '';
        Exit;
      end;
      Index2 := FindCharFrom(S, '\', Index1 + 1);
      if Index2 = 0 then
      begin
        Drv := S;
        Tail := '';
        Exit;
      end;
      Drv := Copy(S, 1, Index2 - 1);
      Root := Copy(S, Index2, 1);
      Tail := Copy(S, Index2 + 1, Length(S) - Index2);
    end
    else
    begin
      Root := Copy(S, 1, 1);
      Tail := Copy(S, 2, Length(S) - 1);
    end;
  end
  else if (Length(S) >= 2) and (S[2] = ':') and
    (((S[1] >= 'A') and (S[1] <= 'Z')) or ((S[1] >= 'a') and (S[1] <= 'z'))) then
  begin
    Drv := Copy(S, 1, 2);
    if (Length(S) >= 3) and (S[3] = '\') then
    begin
      Root := '\';
      Tail := Copy(S, 4, Length(S) - 3);
    end
    else
      Tail := Copy(S, 3, Length(S) - 2);
  end;
end;

function ParseWindows(const S0: string): TPurePath;
var
  S, Drv, Root, Rel: string;
  DrvParts: TStringArray;
begin
  S := ReplaceCharAll(S0, '/', '\');
  SplitRootWin(S, Drv, Root, Rel);
  { _parse_path root fixup for UNC drives without root }
  if (Root = '') and (Length(Drv) >= 1) and (Drv[1] = '\') and
    (Drv[Length(Drv)] <> '\') then
  begin
    DrvParts := RawSplitKeep(Drv, '\');
    if (Length(DrvParts) = 4) and (DrvParts[2] <> '?') and
      (DrvParts[2] <> '.') and (DrvParts[2] <> '') then
      Root := '\'
    else if Length(DrvParts) = 6 then
      Root := '\';
  end;
  Result := MakePure(pkWindows, Drv, Root,
    FilterParts(SplitOnSeps(Rel, '\')));
end;

function PurePosixPath(const S: string): TPurePath;
begin
  Result := ParsePosix(S);
end;

function PureWindowsPath(const S: string): TPurePath;
begin
  Result := ParseWindows(S);
end;

function PurePathSep(const P: TPurePath): Char;
begin
  if P.Kind = pkWindows then
    Result := '\'
  else
    Result := '/';
end;

function PurePathClassName(const P: TPurePath): string;
begin
  if P.Kind = pkWindows then
    Result := 'PureWindowsPath'
  else
    Result := 'PurePosixPath';
end;

function JoinPartsStr(const Parts: TStringArray; Sep: Char): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Parts) do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + Parts[I];
  end;
end;

function PurePathToString(const P: TPurePath): string;
begin
  if (AnchorOf(P) = '') and (Length(P.Parts) = 0) then
    Exit('.');
  Result := AnchorOf(P) + JoinPartsStr(P.Parts, PurePathSep(P));
  if (P.Kind = pkWindows) and (AnchorOf(P) = '') and
    (Length(P.Parts) > 0) and (Length(P.Parts[0]) >= 2) and
    (P.Parts[0][2] = ':') and
    (((P.Parts[0][1] >= 'A') and (P.Parts[0][1] <= 'Z')) or
     ((P.Parts[0][1] >= 'a') and (P.Parts[0][1] <= 'z'))) then
    Result := '.' + PurePathSep(P) + Result;
end;

function PurePathParts(const P: TPurePath): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  if AnchorOf(P) <> '' then
  begin
    SetLength(Result, 1);
    Result[0] := AnchorOf(P);
  end;
  for I := 0 to High(P.Parts) do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := P.Parts[I];
  end;
end;

function PurePathDrive(const P: TPurePath): string;
begin
  Result := P.Drv;
end;

function PurePathRoot(const P: TPurePath): string;
begin
  Result := P.Root;
end;

function PurePathAnchor(const P: TPurePath): string;
begin
  Result := AnchorOf(P);
end;

function PurePathIsAbsolute(const P: TPurePath): Boolean;
begin
  if P.Kind = pkPosix then
    Result := AnchorOf(P) <> ''
  else
    Result := (PurePathDrive(P) <> '') and (PurePathRoot(P) <> '');
end;

function PurePathName(const P: TPurePath): string;
begin
  if Length(P.Parts) = 0 then
    Result := ''
  else
    Result := P.Parts[High(P.Parts)];
end;

function SuffixOfName(const Name: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := Length(Name) downto 1 do
    if Name[I] = '.' then
    begin
      if (I > 1) and (I < Length(Name)) then
        Result := Copy(Name, I, Length(Name) - I + 1);
      Exit;
    end;
end;

function PurePathSuffix(const P: TPurePath): string;
begin
  Result := SuffixOfName(PurePathName(P));
end;

function PurePathStem(const P: TPurePath): string;
var
  Name, Suf: string;
begin
  Name := PurePathName(P);
  Suf := SuffixOfName(Name);
  if Suf = '' then
    Result := Name
  else
    Result := Copy(Name, 1, Length(Name) - Length(Suf));
end;

function PurePathSuffixes(const P: TPurePath): TStringArray;
var
  Name, Stripped: string;
  I, Start: Integer;
begin
  Result := nil;
  Name := PurePathName(P);
  if (Name = '.') or (Name = '..') then
    Exit;
  Stripped := Name;
  while (Length(Stripped) > 0) and (Stripped[1] = '.') do
    Stripped := Copy(Stripped, 2, Length(Stripped) - 1);
  Start := 1;
  for I := 1 to Length(Stripped) + 1 do
  begin
    if (I > Length(Stripped)) or (Stripped[I] = '.') then
    begin
      if Start > 1 then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := '.' + Copy(Stripped, Start, I - Start);
      end;
      Start := I + 1;
    end;
  end;
  if (Length(Result) > 0) and (Result[High(Result)] = '.') then
    SetLength(Result, Length(Result) - 1);
end;

function PurePathParent(const P: TPurePath): TPurePath;
var
  NP: TStringArray;
  I: Integer;
begin
  if Length(P.Parts) = 0 then
    Exit(P);
  SetLength(NP, Length(P.Parts) - 1);
  for I := 0 to High(NP) do
    NP[I] := P.Parts[I];
  Result := MakePure(P.Kind, P.Drv, P.Root, NP);
end;

function PurePathParents(const P: TPurePath): TPurePathArray;
var
  Cur: TPurePath;
begin
  Result := nil;
  Cur := P;
  while not ((Length(Cur.Parts) = 0) and
    ((AnchorOf(Cur) <> '') or (PurePathToString(Cur) = '.'))) do
  begin
    Cur := PurePathParent(Cur);
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Cur;
    if Length(Cur.Parts) = 0 then
      Break;
  end;
end;

{ ---- with_* ---- }

procedure CheckEmptyName(const P: TPurePath);
begin
  if PurePathName(P) = '' then
    raise EPathLibError.Create(Format('%s(%s) has an empty name',
      [PurePathClassName(P), ReprStr(PurePathToString(P))]));
end;

function HasSep(const P: TPurePath; const S: string): Boolean;
begin
  if P.Kind = pkWindows then
    Result := (Pos('\', S) > 0) or (Pos('/', S) > 0)
  else
    Result := Pos('/', S) > 0;
end;

function PurePathWithName(const P: TPurePath; const Name: string): TPurePath;
var
  NP: TStringArray;
  I: Integer;
begin
  CheckEmptyName(P);
  if (Name = '') or HasSep(P, Name) then
    raise EPathLibError.Create(Format('Invalid name %s', [ReprStr(Name)]));
  SetLength(NP, Length(P.Parts));
  for I := 0 to High(NP) do
    NP[I] := P.Parts[I];
  NP[High(NP)] := Name;
  Result := MakePure(P.Kind, P.Drv, P.Root, NP);
end;

function PurePathWithStem(const P: TPurePath; const Stem: string): TPurePath;
begin
  if (Stem = '') or HasSep(P, Stem) then
    raise EPathLibError.Create(Format('Invalid name %s', [ReprStr(Stem)]));
  Result := PurePathWithName(P, Stem + PurePathSuffix(P));
end;

function PurePathWithSuffix(const P: TPurePath; const Suffix: string): TPurePath;
var
  Name, Stem: string;
begin
  CheckEmptyName(P);
  if (Suffix <> '') and ((Suffix[1] <> '.') or HasSep(P, Suffix)) then
    raise EPathLibError.Create(
      Format('Invalid suffix %s', [ReprStr(Suffix)]));
  Stem := PurePathStem(P);
  Name := Stem + Suffix;
  Result := PurePathWithName(P, Name);
end;

function NtJoin(const A, B: string): string;
var
  ADrv, ARoot, APath, BDrv, BRoot, BPath: string;
begin
  SplitRootWin(A, ADrv, ARoot, APath);
  SplitRootWin(B, BDrv, BRoot, BPath);
  if BRoot <> '' then
  begin
    if (BDrv <> '') or (ADrv = '') then
      ADrv := BDrv;
    ARoot := BRoot;
    APath := BPath;
  end
  else
  begin
    if (BDrv <> '') and (LowerAsciiStr(BDrv) <> LowerAsciiStr(ADrv)) then
    begin
      ADrv := BDrv;
      ARoot := BRoot;
      APath := BPath;
    end
    else
    begin
      if BDrv <> '' then
        ADrv := BDrv;
      if (APath <> '') and (APath[Length(APath)] <> '\') and
        (APath[Length(APath)] <> '/') then
        APath := APath + '\';
      APath := APath + BPath;
    end;
  end;
  if (APath <> '') and (ARoot = '') and (ADrv <> '') and
    (ADrv[Length(ADrv)] <> ':') and (ADrv[Length(ADrv)] <> '\') and
    (ADrv[Length(ADrv)] <> '/') then
    Exit(ADrv + '\' + APath);
  Result := ADrv + ARoot + APath;
end;

function PosixJoin(const A, B: string): string;
begin
  if (Length(B) >= 1) and (B[1] = '/') then
    Exit(B);
  if (A = '') or (A[Length(A)] = '/') then
    Result := A + B
  else
    Result := A + '/' + B;
end;

function PurePathJoinPath(const P: TPurePath; const Other: TPurePath): TPurePath;
var
  Joined: string;
begin
  if P.Kind = pkWindows then
    Joined := NtJoin(PurePathToString(P), PurePathToString(Other))
  else
    Joined := PosixJoin(PurePathToString(P), PurePathToString(Other));
  if P.Kind = pkWindows then
    Result := ParseWindows(Joined)
  else
    Result := ParsePosix(Joined);
end;

function PurePathJoin(const P: TPurePath; const Other: string): TPurePath;
var
  Joined: string;
begin
  if P.Kind = pkWindows then
    Joined := NtJoin(PurePathToString(P), Other)
  else
    Joined := PosixJoin(PurePathToString(P), Other);
  if P.Kind = pkWindows then
    Result := ParseWindows(Joined)
  else
    Result := ParsePosix(Joined);
end;

function PartEqualish(const P: TPurePath; const A, B: string): Boolean;
begin
  if P.Kind = pkWindows then
    Result := LowerAsciiStr(A) = LowerAsciiStr(B)
  else
    Result := A = B;
end;

function AnchorCompat(const A, B: TPurePath): Boolean;
begin
  if A.Kind = pkWindows then
    Result := LowerAsciiStr(AnchorOf(A)) = LowerAsciiStr(AnchorOf(B))
  else
    Result := AnchorOf(A) = AnchorOf(B);
end;

function PurePathRelativeTo(const P, Other: TPurePath;
  WalkUp: Boolean = False): TPurePath;
var
  Common, I: Integer;
  NP: TStringArray;
begin
  if (P.Kind <> Other.Kind) or not AnchorCompat(P, Other) then
    raise EPathLibError.Create(Format('%s is not in the subpath of %s',
      [ReprStr(PurePathToString(P)), ReprStr(PurePathToString(Other))]));
  Common := 0;
  while (Common < Length(P.Parts)) and (Common < Length(Other.Parts)) and
    PartEqualish(P, P.Parts[Common], Other.Parts[Common]) do
    Inc(Common);
  if (not WalkUp) and (Common < Length(Other.Parts)) then
    raise EPathLibError.Create(Format('%s is not in the subpath of %s',
      [ReprStr(PurePathToString(P)), ReprStr(PurePathToString(Other))]));
  NP := nil;
  for I := Common to High(Other.Parts) do
  begin
    SetLength(NP, Length(NP) + 1);
    NP[High(NP)] := '..';
  end;
  for I := Common to High(P.Parts) do
  begin
    SetLength(NP, Length(NP) + 1);
    NP[High(NP)] := P.Parts[I];
  end;
  Result := MakePure(P.Kind, '', '', NP);
end;

function PurePathIsRelativeTo(const P, Other: TPurePath): Boolean;
begin
  try
    PurePathRelativeTo(P, Other, False);
    Result := True;
  except
    on E: EPathLibError do
      Result := False;
  end;
end;

function PurePathMatchCS(const P: TPurePath; const Pattern: string;
  CaseSensitive: Boolean): Boolean;
var
  Pat: TPurePath;
  PatParts, SelfParts: TStringArray;
  I, Offset: Integer;
  A, B: string;
begin
  if P.Kind = pkWindows then
    Pat := ParseWindows(Pattern)
  else
    Pat := ParsePosix(Pattern);
  PatParts := PurePathParts(Pat);
  if Length(PatParts) = 0 then
    raise EPathLibError.Create('empty pattern');
  SelfParts := PurePathParts(P);
  if Length(PatParts) > Length(SelfParts) then
    Exit(False);
  Offset := Length(SelfParts) - Length(PatParts);
  for I := 0 to High(PatParts) do
  begin
    A := SelfParts[Offset + I];
    B := PatParts[I];
    if CaseSensitive then
    begin
      if not FnMatchCase(A, B) then
        Exit(False);
    end
    else
    begin
      if not FnMatchCase(LowerAsciiStr(A), LowerAsciiStr(B)) then
        Exit(False);
    end;
  end;
  Result := True;
end;

function PurePathMatch(const P: TPurePath; const Pattern: string): Boolean;
begin
  Result := PurePathMatchCS(P, Pattern, P.Kind = pkPosix);
end;

function PurePathAsPosix(const P: TPurePath): string;
begin
  Result := ReplaceCharAll(PurePathToString(P), '\', '/');
end;

function PurePathEqual(const A, B: TPurePath): Boolean;
var
  I: Integer;
begin
  if A.Kind <> B.Kind then
    Exit(False);
  if A.Kind = pkWindows then
  begin
    if LowerAsciiStr(AnchorOf(A)) <> LowerAsciiStr(AnchorOf(B)) then
      Exit(False);
  end
  else if AnchorOf(A) <> AnchorOf(B) then
    Exit(False);
  if Length(A.Parts) <> Length(B.Parts) then
    Exit(False);
  for I := 0 to High(A.Parts) do
    if not PartEqualish(A, A.Parts[I], B.Parts[I]) then
      Exit(False);
  Result := True;
end;

{ ---- concrete host paths ---- }

function HostKind: TPurePathKind;
begin
  {$IFDEF WINDOWS}
  Result := pkWindows;
  {$ELSE}
  Result := pkPosix;
  {$ENDIF}
end;

function PathCreate(const S: string): TPath;
begin
  if HostKind = pkWindows then
    Result.Pure := ParseWindows(S)
  else
    Result.Pure := ParsePosix(S);
end;

function PathFromPure(const P: TPurePath): TPath;
begin
  Result.Pure := P;
end;

function PathStr(const P: TPath): string;
begin
  Result := PurePathToString(P.Pure);
end;

function PathJoin(const P: TPath; const Other: string): TPath;
begin
  Result.Pure := PurePathJoin(P.Pure, Other);
end;

function PathCurrentDir: TPath;
begin
  if HostKind = pkWindows then
    Result.Pure := ParseWindows(GetCurrentDir)
  else
    Result.Pure := ParsePosix(GetCurrentDir);
end;

function PathHome: TPath;
var
  H: string;
begin
  H := GetEnvironmentVariable('HOME');
  if H = '' then
    raise EPathLibError.Create('Could not determine home directory');
  Result := PathCreate(H);
end;

function LexicalNorm(const S: string): string;
begin
  if HostKind = pkWindows then
    Result := OsPath.NtPathLib.NormPath(S)
  else
    Result := OsPath.PosixPathLib.NormPath(S);
end;

function PathAbsolute(const P: TPath): TPath;
var
  S: string;
begin
  if PurePathIsAbsolute(P.Pure) then
    Exit(P);
  if HostKind = pkWindows then
    S := OsPath.NtPathLib.AbsPath(PathStr(P))
  else
    S := OsPath.PosixPathLib.AbsPath(PathStr(P));
  Result := PathCreate(S);
end;

function PathExpandUser(const P: TPath): TPath;
var
  S: string;
begin
  S := PathStr(P);
  if (Length(S) >= 1) and (S[1] = '~') then
  begin
    if (Length(S) = 1) or (S[2] = '/') or (S[2] = '\') then
      Result := PathCreate(PathStr(PathHome) + Copy(S, 2, Length(S) - 1))
    else
      raise EPathLibError.Create(
        Format('Could not determine home directory for user in %s',
          [ReprStr(S)]));
  end
  else
    Result := P;
end;

function ReadLinkText(const S: string): string;
{$IFNDEF WINDOWS}
var
  Buf: array[0..4095] of Byte;
  N, L: Integer;
begin
  Result := '';
  N := BaseUnix.FpReadlink(PChar(S), PChar(@Buf[0]), SizeOf(Buf));
  if N < 0 then
    Exit;
  L := N;
  SetLength(Result, L);
  Move(Buf[0], Result[1], L);
end;
{$ELSE}
begin
  Result := '';
end;
{$ENDIF}

function LongestSymlinkPrefix(const S: string): string;
var
  I: Integer;
  Cand: string;
begin
  Result := '';
  for I := Length(S) downto 2 do
    if S[I] = '/' then
    begin
      Cand := Copy(S, 1, I - 1);
      if Cand = '' then
        Continue;
      if PathIsSymlink(PathCreate(Cand)) then
        Exit(Cand);
    end;
  if PathIsSymlink(PathCreate(S)) then
    Result := S;
end;

function PathResolve(const P: TPath; Strict: Boolean = False): TPath;
var
  Iter, Prefix, Target, Rest, LinkDir: string;
  SepPos, Guard: Integer;
begin
  Iter := PathStr(PathAbsolute(P));
  Guard := 0;
  while True do
  begin
    Prefix := LongestSymlinkPrefix(Iter);
    if Prefix = '' then
      Break;
    Inc(Guard);
    if Guard > 40 then
      raise EPathLibError.Create(Format(
        '[Errno 40] Too many levels of symbolic links: %s', [ReprStr(Iter)]));
    Target := ReadLinkText(Prefix);
    if Target = '' then
      Break;
    Rest := Copy(Iter, Length(Prefix) + 1, Length(Iter) - Length(Prefix));
    if (Length(Target) > 0) and (Target[1] = '/') then
      Iter := Target + Rest
    else if (Length(Target) > 1) and (Target[2] = ':') then
      Iter := Target + Rest
    else
    begin
      SepPos := Length(Prefix);
      while (SepPos > 1) and (Prefix[SepPos] <> '/') and
        (Prefix[SepPos] <> '\') do
        Dec(SepPos);
      LinkDir := Copy(Prefix, 1, SepPos - 1);
      if LinkDir = '' then
        LinkDir := '/';
      Iter := LinkDir + '/' + Target + Rest;
    end;
    Iter := LexicalNorm(Iter);
  end;
  Iter := LexicalNorm(Iter);
  if Strict and not PathExists(PathCreate(Iter)) then
    raise EPathLibError.Create(Format(
      '[Errno 2] No such file or directory: %s', [ReprStr(Iter)]));
  Result := PathCreate(Iter);
end;

{ ---- filesystem probes ---- }

function StatMode(const S: string; Follow: Boolean): Integer;
{$IFNDEF WINDOWS}
var
  St: BaseUnix.Stat;
  R: Integer;
begin
  Result := -1;
  if Follow then
    R := BaseUnix.FpStat(S, St)
  else
    R := BaseUnix.FpLstat(S, St);
  if R <> 0 then
    Exit;
  Result := Integer(St.st_mode);
end;
{$ELSE}
begin
  Result := -1;
end;
{$ENDIF}

function PathExists(const P: TPath): Boolean;
begin
  {$IFDEF WINDOWS}
  Result := FileExists(PathStr(P)) or DirectoryExists(PathStr(P));
  {$ELSE}
  Result := StatMode(PathStr(P), True) >= 0;
  {$ENDIF}
end;

function PathIsFile(const P: TPath): Boolean;
var
  M: Integer;
begin
  M := StatMode(PathStr(P), True);
  if M >= 0 then
    Exit((M and $F000) = $8000);
  Result := FileExists(PathStr(P)) and not DirectoryExists(PathStr(P));
end;

function PathIsDir(const P: TPath): Boolean;
var
  M: Integer;
begin
  M := StatMode(PathStr(P), True);
  if M >= 0 then
    Exit((M and $F000) = $4000);
  Result := DirectoryExists(PathStr(P));
end;

function PathIsSymlink(const P: TPath): Boolean;
var
  M: Integer;
begin
  M := StatMode(PathStr(P), False);
  if M >= 0 then
    Exit((M and $F000) = $A000);
  Result := False;
end;

function PathStatSize(const P: TPath): Int64;
var
  SR: TSearchRec;
begin
  if FindFirst(PathStr(P), faAnyFile, SR) = 0 then
  begin
    Result := SR.Size;
    FindClose(SR);
  end
  else
    Result := -1;
end;

function ErrnoMessage(const Path: string): string;
var
  ErrNo: Integer;
begin
  {$IFDEF WINDOWS}
  ErrNo := GetLastOSError;
  {$ELSE}
  ErrNo := BaseUnix.FpGetErrno;
  {$ENDIF}
  Result := Format('[Errno %d] %s: %s',
    [ErrNo, SysErrorMessage(ErrNo), ReprStr(Path)]);
end;

function PathReadBytes(const P: TPath): TByteArray;
var
  FS: TFileStream;
  N: Int64;
begin
  Result := nil;
  FS := TFileStream.Create(PathStr(P), fmOpenRead or fmShareDenyNone);
  try
    N := FS.Size;
    SetLength(Result, N);
    if N > 0 then
      FS.ReadBuffer(Result[0], N);
  finally
    FS.Free;
  end;
end;

procedure PathWriteBytes(const P: TPath; const Data: TByteArray);
var
  FS: TFileStream;
begin
  FS := TFileStream.Create(PathStr(P), fmCreate);
  try
    if Length(Data) > 0 then
      FS.WriteBuffer(Data[0], Length(Data));
  finally
    FS.Free;
  end;
end;

function PathReadText(const P: TPath): string;
var
  B: TByteArray;
  I: Integer;
begin
  B := PathReadBytes(P);
  SetLength(Result, Length(B));
  for I := 0 to High(B) do
    Result[I + 1] := Chr(B[I]);
end;

procedure PathWriteText(const P: TPath; const Text: string);
var
  FS: TFileStream;
begin
  FS := TFileStream.Create(PathStr(P), fmCreate);
  try
    if Length(Text) > 0 then
      FS.WriteBuffer(Text[1], Length(Text));
  finally
    FS.Free;
  end;
end;

function PathIterDir(const P: TPath): TStringArray;
var
  SR: TSearchRec;
  Found: Integer;
begin
  Result := nil;
  Found := FindFirst(PathStr(P) + '/*', faAnyFile, SR);
  while Found = 0 do
  begin
    if (SR.Name <> '.') and (SR.Name <> '..') then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := SR.Name;
    end;
    Found := FindNext(SR);
  end;
  FindClose(SR);
end;

function PathGlob(const P: TPath; const Pattern: string): TStringArray;
var
  Rec: Boolean;
  Raw: TStringArray;
  I: Integer;
  Base, S: string;
  Sep: Char;
begin
  Rec := Pos('**', Pattern) > 0;
  Raw := Glob.Glob(Pattern, PathStr(P), Rec, False);
  Base := PathStr(P);
  Sep := PurePathSep(P.Pure);
  Result := nil;
  for I := 0 to High(Raw) do
  begin
    if (Raw[I] = Base) or
      (Copy(Raw[I], 1, Length(Base) + 1) = Base + Sep) or
      (Copy(Raw[I], 1, Length(Base) + 1) = Base + '/') then
      S := Raw[I]
    else
      S := Base + Sep + Raw[I];
    { Re-parse with the host flavour, as CPython yields Path objects:
      on Windows a pattern such as 'sub/*.txt' gives 'sub\file.txt'. }
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := PathStr(PathCreate(S));
  end;
end;

function PathRGlob(const P: TPath; const Pattern: string): TStringArray;
begin
  Result := PathGlob(P, '**/' + Pattern);
end;

procedure PathMkDir(const P: TPath; Parents: Boolean = False;
  ExistOk: Boolean = False);
var
  S: string;
  Parent: TPath;
begin
  S := PathStr(P);
  if PathExists(P) then
  begin
    if ExistOk and PathIsDir(P) then
      Exit;
    raise EPathLibError.Create(Format(
      '[Errno 17] File exists: %s', [ReprStr(S)]));
  end;
  if Parents then
  begin
    Parent := PathFromPure(PurePathParent(P.Pure));
    if (PurePathToString(Parent.Pure) <> '.') and
      (PurePathToString(Parent.Pure) <> S) and
      not PathExists(Parent) then
      PathMkDir(Parent, True, ExistOk);
  end;
  {$IFNDEF WINDOWS}
  if BaseUnix.FpMkDir(S, $1FF) <> 0 then
    raise EPathLibError.Create(ErrnoMessage(S));
  {$ELSE}
  if not SysUtils.CreateDir(S) then
    raise EPathLibError.Create(ErrnoMessage(S));
  {$ENDIF}
end;

procedure PathRmDir(const P: TPath);
var
  S: string;
begin
  S := PathStr(P);
  {$IFNDEF WINDOWS}
  if BaseUnix.FpRmDir(S) <> 0 then
    raise EPathLibError.Create(ErrnoMessage(S));
  {$ELSE}
  if not SysUtils.RemoveDir(S) then
    raise EPathLibError.Create(ErrnoMessage(S));
  {$ENDIF}
end;

procedure PathUnlink(const P: TPath; MissingOk: Boolean = False);
var
  S: string;
begin
  S := PathStr(P);
  {$IFNDEF WINDOWS}
  { Existence must be an lstat check: unlink removes the link
    itself, so a dangling symlink (target gone) is still present
    and unlinkable, matching CPython Path.unlink. }
  if StatMode(S, False) < 0 then
  begin
    if MissingOk then
      Exit;
    raise EPathLibError.Create(Format(
      '[Errno 2] No such file or directory: %s', [ReprStr(S)]));
  end;
  if BaseUnix.FpUnlink(S) <> 0 then
    raise EPathLibError.Create(ErrnoMessage(S));
  {$ELSE}
  if not PathExists(P) then
  begin
    if MissingOk then
      Exit;
    raise EPathLibError.Create(Format(
      '[Errno 2] No such file or directory: %s', [ReprStr(S)]));
  end;
  if not SysUtils.DeleteFile(S) then
    raise EPathLibError.Create(ErrnoMessage(S));
  {$ENDIF}
end;

procedure PathTouch(const P: TPath; ExistOk: Boolean = True);
var
  FS: TFileStream;
  S: string;
begin
  S := PathStr(P);
  if PathExists(P) then
  begin
    if not ExistOk then
      raise EPathLibError.Create(Format(
        '[Errno 17] File exists: %s', [ReprStr(S)]));
    FileSetDate(S, DateTimeToFileDate(Now));
    Exit;
  end;
  FS := TFileStream.Create(S, fmCreate);
  FS.Free;
end;

function PathRename(const P: TPath; const Target: string): TPath;
var
  Dest: TPath;
begin
  Dest := PathCreate(Target);
  if not PurePathIsAbsolute(Dest.Pure) then
    Dest := PathJoin(PathFromPure(PurePathParent(P.Pure)), Target);
  if not RenameFile(PathStr(P), PathStr(Dest)) then
    raise EPathLibError.Create(ErrnoMessage(PathStr(P)));
  Result := Dest;
end;

function PathReplace(const P: TPath; const Target: string): TPath;
begin
  Result := PathRename(P, Target);
end;

end.
