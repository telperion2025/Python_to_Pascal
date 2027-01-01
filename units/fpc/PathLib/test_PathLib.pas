program test_PathLib;

{ Console test runner for PathLib.

  TestGoldens replays the scripted sessions recorded from CPython
  3.12.13 by src/pathlib_goldens.py (pathlib_goldens.inc). Pure-path
  cases ('P') run on every host; file-system cases ('U') build a tree
  in /tmp/plgold, run there as the working directory, and run on POSIX
  hosts only. PLCASE=<n> runs one case. TestHost then checks the host
  flavour structurally (Path is WindowsPath on Windows). Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, PathLib
  {$IFDEF UNIX}, BaseUnix{$ENDIF};

{$I pathlib_goldens.inc}

const
  NONE = #6;
  ROOT = '/tmp/plgold';

var
  P: TPurePath;
  HomeDir: string;

{$IFDEF UNIX}
function c_setenv(Name, Value: PChar; Overwrite: LongInt): LongInt; cdecl;
  external 'c' name 'setenv';
function c_unsetenv(Name: PChar): LongInt; cdecl;
  external 'c' name 'unsetenv';
function c_getenv(Name: PChar): PChar; cdecl; external 'c' name 'getenv';
function c_umask(Mask: LongWord): LongWord; cdecl; external 'c' name 'umask';
{$ENDIF}

function TSplit(const S: string; Sep: Char): TStringArray;
var
  I, Start, N: Integer;
begin
  Result := nil;
  N := 0;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, N + 1);
      Result[N] := Copy(S, Start, I - Start);
      Inc(N);
      Start := I + 1;
    end;
end;

function Rel(const S: string): string;
begin
  Result := StringReplace(S, ROOT, '<root>', [rfReplaceAll]);
end;

function Unroot(const S: string): string;
begin
  Result := StringReplace(S, '<root>', ROOT, [rfReplaceAll]);
end;

function PyBool(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function StrListRepr(const A: TStringArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PathPyRepr(A[I]);
  end;
  Result := Result + ']';
end;

function TupleRepr(const A: TStringArray): string;
var
  I: Integer;
begin
  Result := '(';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PathPyRepr(A[I]);
  end;
  if Length(A) = 1 then
    Result := Result + ',';
  Result := Result + ')';
end;

{ UTF-8 field -> the bytes of its latin-1 encoding }
function Latin1Bytes(const S: string): TByteArray;
var
  I, N: Integer;
  B: Byte;
begin
  Result := nil;
  SetLength(Result, Length(S));
  N := 0;
  I := 1;
  while I <= Length(S) do
  begin
    B := Ord(S[I]);
    if (B >= $C2) and (B <= $C3) and (I < Length(S)) then
    begin
      Result[N] := ((B and $1F) shl 6) or (Ord(S[I + 1]) and $3F);
      Inc(I, 2);
    end
    else
    begin
      Result[N] := B;
      Inc(I);
    end;
    Inc(N);
  end;
  SetLength(Result, N);
end;

function BytesRepr(const B: TByteArray): string;
var
  I: Integer;
  HasSingle, HasDouble: Boolean;
  Q: Char;
begin
  HasSingle := False;
  HasDouble := False;
  for I := 0 to High(B) do
  begin
    if B[I] = Ord('''') then HasSingle := True;
    if B[I] = Ord('"') then HasDouble := True;
  end;
  if HasSingle and not HasDouble then
    Q := '"'
  else
    Q := '''';
  Result := 'b' + Q;
  for I := 0 to High(B) do
    case B[I] of
      92: Result := Result + '\\';
      9: Result := Result + '\t';
      10: Result := Result + '\n';
      13: Result := Result + '\r';
      32..91, 93..126:
        if Chr(B[I]) = Q then
          Result := Result + '\' + Q
        else
          Result := Result + Chr(B[I]);
    else
      Result := Result + '\x' + LowerCase(IntToHex(B[I], 2));
    end;
  Result := Result + Q;
end;

function Octal(V: LongWord): string;
begin
  Result := '';
  repeat
    Result := Chr(Ord('0') + (V and 7)) + Result;
    V := V shr 3;
  until V = 0;
end;

function CaseArg(const S: string): TPathCase;
begin
  if S = NONE then
    Result := pcDefault
  else if S = '1' then
    Result := pcSensitive
  else
    Result := pcInsensitive;
end;

{ ---- pure ops ---- }

function ArgsFrom(const A: TStringArray; From: Integer): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  for I := From to High(A) do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := A[I];
  end;
end;

function KindOf(const S: string): TPurePathKind;
begin
  if S = 'nt' then
    Result := pkWindows
  else
    Result := pkPosix;
end;

function PureOp(const A: TStringArray): string;
var
  K: string;
  Q: TPurePath;
  Par: TPurePathArray;
  Names: TStringArray;
  I: Integer;
begin
  K := A[0];
  if K = 'new' then
  begin
    P := PurePathNew(KindOf(A[1]), ArgsFrom(A, 2));
    Exit(PurePathRepr(P));
  end;
  if K = 'str' then Exit(PathPyRepr(PurePathToString(P)));
  if K = 'parts' then Exit(TupleRepr(PurePathParts(P)));
  if K = 'drive' then Exit(PathPyRepr(PurePathDrive(P)));
  if K = 'root' then Exit(PathPyRepr(PurePathRoot(P)));
  if K = 'anchor' then Exit(PathPyRepr(PurePathAnchor(P)));
  if K = 'name' then Exit(PathPyRepr(PurePathName(P)));
  if K = 'suffix' then Exit(PathPyRepr(PurePathSuffix(P)));
  if K = 'stem' then Exit(PathPyRepr(PurePathStem(P)));
  if K = 'suffixes' then Exit(StrListRepr(PurePathSuffixes(P)));
  if K = 'parent' then Exit(PurePathRepr(PurePathParent(P)));
  if K = 'parents' then
  begin
    Par := PurePathParents(P);
    Names := nil;
    SetLength(Names, Length(Par));
    for I := 0 to High(Par) do
      Names[I] := PurePathToString(Par[I]);
    Exit(StrListRepr(Names));
  end;
  if K = 'parents_idx' then
    Exit(PurePathRepr(PurePathParentsItem(P, StrToInt(A[1]))));
  if K = 'is_absolute' then Exit(PyBool(PurePathIsAbsolute(P)));
  if K = 'is_reserved' then Exit(PyBool(PurePathIsReserved(P)));
  if K = 'as_posix' then Exit(PathPyRepr(PurePathAsPosix(P)));
  if K = 'as_uri' then Exit(PathPyRepr(PurePathAsUri(P)));
  if K = 'joinpath' then
    Exit(PurePathRepr(PurePathJoinMany(P, ArgsFrom(A, 1))));
  if K = 'rjoin' then Exit(PurePathRepr(PurePathRJoin(A[1], P)));
  if K = 'with_name' then Exit(PurePathRepr(PurePathWithName(P, A[1])));
  if K = 'with_stem' then Exit(PurePathRepr(PurePathWithStem(P, A[1])));
  if K = 'with_suffix' then Exit(PurePathRepr(PurePathWithSuffix(P, A[1])));
  if K = 'relative_to' then
    Exit(PurePathRepr(PurePathRelativeTo(P, A[1], A[2] = '1')));
  if K = 'is_relative_to' then Exit(PyBool(PurePathIsRelativeTo(P, A[1])));
  if K = 'match' then Exit(PyBool(PurePathMatch(P, A[1], CaseArg(A[2]))));
  if K = 'cmp' then
  begin
    Q := PurePathNew(P.Kind, ArgsFrom(A, 1));
    Exit('(' + PyBool(PurePathEqual(P, Q)) + ', ' +
      PyBool(PurePathLess(P, Q)) + ', ' +
      PyBool(PurePathLessEqual(P, Q)) + ', ' +
      PyBool(PurePathGreater(P, Q)) + ', ' +
      PyBool(PurePathGreaterEqual(P, Q)) + ', ' +
      PyBool(PurePathNormCase(P) = PurePathNormCase(Q)) + ')');
  end;
  if K = 'cmp_other' then
  begin
    if P.Kind = pkPosix then
      Q := PurePathNew(pkWindows, ArgsFrom(A, 1))
    else
      Q := PurePathNew(pkPosix, ArgsFrom(A, 1));
    Exit(PyBool(PurePathEqual(P, Q)));
  end;
  raise Exception.Create('unknown pure op ' + K);
end;

{ ---- file-system ops (POSIX) ---- }

{$IFDEF UNIX}
procedure SortPaths(var A: TPathArray);
var
  I, J: Integer;
  T: TPath;
begin
  for I := 1 to High(A) do
  begin
    T := A[I];
    J := I - 1;
    while (J >= 0) and PurePathLess(T.Pure, A[J].Pure) do
    begin
      A[J + 1] := A[J];
      Dec(J);
    end;
    A[J + 1] := T;
  end;
end;

procedure SortStrs(var A: TStringArray);
var
  I, J: Integer;
  T: string;
begin
  for I := 1 to High(A) do
  begin
    T := A[I];
    J := I - 1;
    while (J >= 0) and (CompareStr(A[J], T) > 0) do
    begin
      A[J + 1] := A[J];
      Dec(J);
    end;
    A[J + 1] := T;
  end;
end;

function PathListRepr(A: TPathArray): string;
var
  I: Integer;
begin
  SortPaths(A);
  Result := '[';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PathRepr(A[I]);
  end;
  Result := Result + ']';
end;

procedure SortHook(Data: Pointer; const DirPath: TPath;
  var DirNames: TStringArray);
begin
  SortStrs(DirNames);
end;

function WalkRepr(const E: TWalkEntries; TopDown: Boolean): string;
var
  Items: TStringArray;
  I: Integer;
  D, F: TStringArray;
begin
  Items := nil;
  SetLength(Items, Length(E));
  for I := 0 to High(E) do
  begin
    D := Copy(E[I].DirNames, 0, Length(E[I].DirNames));
    F := Copy(E[I].FileNames, 0, Length(E[I].FileNames));
    SortStrs(D);
    SortStrs(F);
    Items[I] := #0 + PathStr(E[I].DirPath) + #0 + '(' +
      PathPyRepr(PathStr(E[I].DirPath)) + ', ' + StrListRepr(D) + ', ' +
      StrListRepr(F) + ')';
  end;
  if not TopDown then
    SortStrs(Items);
  Result := '[';
  for I := 0 to High(Items) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + Copy(Items[I], Pos(#0, Copy(Items[I], 2, MaxInt)) + 2,
      MaxInt);
  end;
  Result := Result + ']';
end;

function StatRepr(const St: TStatResult): string;
begin
  if (St.Mode and $F000) = $4000 then
    Result := '(''0o' + Octal(St.Mode) + ''', -1, -1)'
  else
    Result := '(''0o' + Octal(St.Mode) + ''', ' + IntToStr(St.Size) + ', ' +
      IntToStr(St.NLink) + ')';
end;

procedure ListDir(const Dir, Prefix: string; var Out_: TStringArray);
var
  Names, Dirs: TStringArray;
  D: pDir;
  E: pDirent;
  N, Full: string;
  St: Stat;
  I: Integer;
begin
  Names := nil;
  D := FpOpendir(Dir);
  if D = nil then
    Exit;
  repeat
    E := FpReaddir(D^);
    if E <> nil then
    begin
      N := StrPas(PChar(@E^.d_name[0]));
      if (N <> '.') and (N <> '..') then
      begin
        SetLength(Names, Length(Names) + 1);
        Names[High(Names)] := N;
      end;
    end;
  until E = nil;
  FpClosedir(D^);
  SortStrs(Names);
  Dirs := nil;
  for I := 0 to High(Names) do
  begin
    Full := Prefix + Names[I];
    FpLstat(Dir + '/' + Names[I], St);
    if fpS_ISLNK(St.st_mode) then
    begin
      SetLength(Out_, Length(Out_) + 1);
      Out_[High(Out_)] := Full + ' l ' + FpReadLink(Dir + '/' + Names[I]);
    end
    else if fpS_ISDIR(St.st_mode) then
    begin
      SetLength(Out_, Length(Out_) + 1);
      Out_[High(Out_)] := Full + ' d ' + Octal(St.st_mode and $FFF);
      SetLength(Dirs, Length(Dirs) + 1);
      Dirs[High(Dirs)] := Names[I];
    end
    else if not fpS_ISREG(St.st_mode) then
    begin
      SetLength(Out_, Length(Out_) + 1);
      Out_[High(Out_)] := Full + ' p ' + Octal(St.st_mode and $FFF);
    end
    else
    begin
      SetLength(Out_, Length(Out_) + 1);
      Out_[High(Out_)] := Full + ' f ' + Octal(St.st_mode and $FFF) + ' ' +
        IntToStr(St.st_size);
    end;
  end;
  for I := 0 to High(Dirs) do
    ListDir(Dir + '/' + Dirs[I], Prefix + Dirs[I] + '/', Out_);
end;

procedure RemoveTree(const Dir: string);
var
  D: pDir;
  E: pDirent;
  N, Full: string;
  St: Stat;
begin
  D := FpOpendir(Dir);
  if D <> nil then
  begin
    repeat
      E := FpReaddir(D^);
      if E <> nil then
      begin
        N := StrPas(PChar(@E^.d_name[0]));
        if (N = '.') or (N = '..') then
          Continue;
        Full := Dir + '/' + N;
        if (FpLstat(Full, St) = 0) and fpS_ISDIR(St.st_mode) then
        begin
          FpChmod(Full, &755);
          RemoveTree(Full);
        end
        else
          FpUnlink(Full);
      end;
    until E = nil;
    FpClosedir(D^);
  end;
  FpRmdir(Dir);
end;

function UserName(Uid: LongWord): string;
begin
  if Uid = FpGetuid then
    Result := 'me'
  else
    Result := '?';
end;

function FsOp(const A0: TStringArray): string;
var
  A: TStringArray;
  K: string;
  I: Integer;
  X: TPath;
  B: TByteArray;
  Listing: TStringArray;
  Fd: LongInt;
begin
  K := A0[0];
  A := nil;
  SetLength(A, Length(A0) - 1);
  for I := 1 to High(A0) do
    A[I - 1] := Unroot(A0[I]);
  if K = 'mkfile' then
  begin
    B := Latin1Bytes(A[1]);
    Fd := FpOpen(A[0], O_WRONLY or O_CREAT or O_TRUNC, &644);
    if Length(B) > 0 then
      FpWrite(Fd, B[0], Length(B));
    FpClose(Fd);
    FpChmod(A[0], StrToInt('&' + A[2]));
    Exit('ok');
  end;
  if K = 'mkdirs' then
  begin
    ForceDirectories(A[0]);
    Exit('ok');
  end;
  if K = 'symlink' then
  begin
    FpSymlink(PChar(A[0]), PChar(A[1]));
    Exit('ok');
  end;
  if K = 'mkfifo' then
  begin
    FpMkfifo(A[0], &666);
    Exit('ok');
  end;
  if K = 'setenv' then
  begin
    if A[1] = NONE then
      c_unsetenv(PChar(A[0]))
    else
      c_setenv(PChar(A[0]), PChar(A[1]), 1);
    Exit('ok');
  end;
  if K = 'listing' then
  begin
    Listing := nil;
    ListDir('.', '', Listing);
    Exit(StrListRepr(Listing));
  end;
  if K = 'cwd' then Exit(Rel(PathRepr(PathCurrentDir)));
  if K = 'home' then Exit(Rel(PathRepr(PathHome)));
  X := PathCreate(A[0]);
  if K = 'exists' then
  begin
    if Length(A) > 1 then
      Exit(PyBool(PathExists(X, A[1] = '1')));
    Exit(PyBool(PathExists(X)));
  end;
  if K = 'is_dir' then Exit(PyBool(PathIsDir(X)));
  if K = 'is_file' then Exit(PyBool(PathIsFile(X)));
  if K = 'is_symlink' then Exit(PyBool(PathIsSymlink(X)));
  if K = 'is_mount' then Exit(PyBool(PathIsMount(X)));
  if K = 'is_junction' then Exit(PyBool(PathIsJunction(X)));
  if K = 'is_fifo' then Exit(PyBool(PathIsFifo(X)));
  if K = 'is_socket' then Exit(PyBool(PathIsSocket(X)));
  if K = 'is_block_device' then Exit(PyBool(PathIsBlockDevice(X)));
  if K = 'is_char_device' then Exit(PyBool(PathIsCharDevice(X)));
  if K = 'stat' then
  begin
    if Length(A) > 1 then
      Exit(StatRepr(PathStat(X, A[1] = '1')));
    Exit(StatRepr(PathStat(X)));
  end;
  if K = 'lstat' then Exit(StatRepr(PathLStat(X)));
  if K = 'samefile' then Exit(PyBool(PathSameFile(X, A[1])));
  if K = 'read_text' then Exit(PathPyRepr(PathReadText(X)));
  if K = 'read_bytes' then Exit(BytesRepr(PathReadBytes(X)));
  if K = 'open_read' then Exit(BytesRepr(PathReadBytes(X)));
  if K = 'write_text' then Exit(IntToStr(PathWriteText(X, A[1])));
  if K = 'write_bytes' then
    Exit(IntToStr(PathWriteBytes(X, Latin1Bytes(A[1]))));
  if K = 'iterdir' then Exit(Rel(PathListRepr(PathIterDir(X))));
  if K = 'glob' then
    Exit(Rel(PathListRepr(PathGlob(X, A[1], CaseArg(A[2])))));
  if K = 'rglob' then
    Exit(Rel(PathListRepr(PathRGlob(X, A[1], CaseArg(A[2])))));
  if K = 'walk' then
  begin
    if A[1] = '1' then
      Exit(Rel(WalkRepr(PathWalk(X, True, A[2] = '1', @SortHook), True)))
    else
      Exit(Rel(WalkRepr(PathWalk(X, False, A[2] = '1'), False)));
  end;
  if K = 'absolute' then Exit(Rel(PathRepr(PathAbsolute(X))));
  if K = 'resolve' then Exit(Rel(PathRepr(PathResolve(X, A[1] = '1'))));
  if K = 'readlink' then Exit(Rel(PathRepr(PathReadLink(X))));
  if K = 'owner' then
  begin
    PathOwner(X);
    Exit(PathPyRepr(UserName(PathStat(X).Uid)));
  end;
  if K = 'group' then
  begin
    PathGroup(X);
    if PathStat(X).Gid = FpGetgid then
      Exit(PathPyRepr('me'));
    Exit(PathPyRepr('?'));
  end;
  if K = 'touch' then
  begin
    PathTouch(X, A[1] = '1');
    Exit('ok');
  end;
  if K = 'mkdir' then
  begin
    PathMkDir(X, A[1] = '1', A[2] = '1');
    Exit('ok');
  end;
  if K = 'chmod' then
  begin
    PathChmod(X, StrToInt('&' + A[1]), A[2] = '1');
    Exit('ok');
  end;
  if K = 'lchmod' then
  begin
    PathLChmod(X, StrToInt('&' + A[1]));
    Exit('ok');
  end;
  if K = 'unlink' then
  begin
    PathUnlink(X, A[1] = '1');
    Exit('ok');
  end;
  if K = 'rmdir' then
  begin
    PathRmDir(X);
    Exit('ok');
  end;
  if K = 'rename' then Exit(Rel(PathRepr(PathRename(X, A[1]))));
  if K = 'replace' then Exit(Rel(PathRepr(PathReplace(X, A[1]))));
  if K = 'symlink_to' then
  begin
    PathSymlinkTo(X, A[1], A[2] = '1');
    Exit('ok');
  end;
  if K = 'hardlink_to' then
  begin
    PathHardlinkTo(X, A[1]);
    Exit('ok');
  end;
  if K = 'expanduser' then Exit(Rel(PathRepr(PathExpandUser(X))));
  raise Exception.Create('unknown fs op ' + K);
end;
{$ENDIF}

function Run(const A: TStringArray; Fs: Boolean): string;
begin
  try
    if A[0] = 'reset' then
      Exit('ok');
    {$IFDEF UNIX}
    if Fs then
      Exit(FsOp(A));
    {$ENDIF}
    Result := PureOp(A);
  except
    on E: EPathLibError do
      Result := 'ERR ' + E.PyName + ' ' + Rel(E.Message);
    on E: Exception do
    begin
      WriteLn('UNEXPECTED ', E.ClassName, ' in op [', String.Join(' ', A),
        ']');
      Flush(Output);
      raise;
    end;
  end;
end;

procedure TestGoldens;
var
  C, J, Ran: Integer;
  Ops, Exp, Got: TStringArray;
  Fs: Boolean;
  Here: string;
begin
  Ran := 0;
  Here := GetCurrentDir;
  {$IFDEF UNIX}
  c_umask(&022);
  {$ENDIF}
  for C := 0 to PlGoldenCount - 1 do
  begin
    if (GetEnvironmentVariable('PLCASE') <> '') and
      (IntToStr(C) <> GetEnvironmentVariable('PLCASE')) then
      Continue;
    Ops := TSplit(PlGoldenOps[C], #2);
    Fs := TSplit(Ops[0], #1)[1] = 'U';
    {$IFNDEF UNIX}
    if Fs then
      Continue;
    {$ENDIF}
    Inc(Ran);
    Exp := TSplit(PlGoldenExpected[C], #2);
    Got := nil;
    SetLength(Got, Length(Ops));
    {$IFDEF UNIX}
    if Fs then
    begin
      RemoveTree(ROOT);
      FpMkdir(ROOT, &755);
      SetCurrentDir(ROOT);
      if HomeDir <> '' then
        c_setenv('HOME', PChar(HomeDir), 1);
    end;
    {$ENDIF}
    for J := 0 to High(Ops) do
      Got[J] := Run(TSplit(Ops[J], #1), Fs);
    {$IFDEF UNIX}
    if Fs then
      SetCurrentDir(Here);
    {$ENDIF}
    for J := 0 to High(Ops) do
      if (J > High(Exp)) or (Got[J] <> Exp[J]) then
      begin
        if J <= High(Exp) then
          CheckStr(Exp[J], Got[J], Format('golden %d op %d [%s]',
            [C, J, StringReplace(Ops[J], #1, ' ', [rfReplaceAll])]))
        else
          Check(False, Format('golden %d op %d: no expected value', [C, J]));
        Break;
      end
      else
        Check(True, '');
  end;
  {$IFDEF UNIX}
  RemoveTree(ROOT);
  if HomeDir <> '' then
    c_setenv('HOME', PChar(HomeDir), 1);
  {$ENDIF}
  WriteLn('golden cases run: ', Ran);
end;

{ links, on Windows as elsewhere }
{ letters and line ends outside ASCII; the answers are from CPython 3.12.13 }
procedure TestLetters;
const
  { o with two dots, small and capital, and the line separator }
  OE = #$C3#$B6;
  OE_UP = #$C3#$96;
  LS = #$E2#$80#$A8;

  procedure Same(const A, B: string; Expected: Boolean);
  begin
    Check(PathLib.PurePathEqual(PathLib.PureWindowsPath(A),
      PathLib.PureWindowsPath(B)) = Expected, 'equal ' + A + ' ' + B);
  end;

  procedure Match(const Path, Pattern: string; Expected: Boolean);
  begin
    Check(PathLib.PurePathMatch(PathLib.PurePosixPath(Path), Pattern) =
      Expected, 'match ' + Path + ' ' + Pattern);
  end;

begin
  Same(OE_UP + 'L/X', OE + 'l/x', True);
  Same('GR' + OE_UP + 'SSE', 'gr' + OE + #$C3#$9F'e', False);
  { a sigma at the end of a word }
  Same(#$CE#$91#$CE#$A3, #$CE#$B1#$CF#$82, True);
  Check(PathLib.PurePathMatch(PathLib.PureWindowsPath(OE_UP + 'L'),
    OE + '*'), 'match capital');
  Check(PathLib.PurePathIsRelativeTo(PathLib.PureWindowsPath(
    OE_UP + 'L/x'), OE + 'l'), 'is_relative_to capital');
  { COM with a small 1, and NU with a long s }
  Check(PathLib.PurePathIsReserved(PathLib.PureWindowsPath('com'#$C2#$B9)),
    'is_reserved com1');
  Check(not PathLib.PurePathIsReserved(PathLib.PureWindowsPath(
    'nu'#$C5#$BF)), 'is_reserved nus');
  { a pattern is cut at every end of a line that Python knows }
  Match('a' + LS + 'b', 'a' + LS + '*', True);
  Match('a'#13'b', '*', True);
  Match('a'#13'b', 'a'#13'*', True);
  Match('x'#11, 'x'#11, True);
  Match('a/b'#13, '*', True);
  Match('b'#13, #13'*', False);
  Match('q' + LS, '?' + LS + '*', False);
end;

procedure TestLinks(const Tmp: TPath);
var
  Target, Link, DirLink, Hard, Full: TPath;
begin
  Target := PathJoin(Tmp, 'target.txt');
  Link := PathJoin(Tmp, 'link');
  DirLink := PathJoin(Tmp, 'dirlink');
  Hard := PathJoin(Tmp, 'hard');
  Full := PathResolve(Tmp);
  try
    PathSymlinkTo(Link, 'target.txt');
  except
    on E: EPathLibOSError do
    begin
      { ERROR_PRIVILEGE_NOT_HELD }
      if E.WinError <> 1314 then
        raise;
      WriteLn('note: this user may not make links; checks skipped');
      Exit;
    end;
  end;
  { it leads nowhere yet }
  Check(PathIsSymlink(Link) and not PathExists(Link), 'a link to nothing');
  CheckStr('target.txt', PathStr(PathReadLink(Link)), 'readlink');
  { through Full, as Windows leaves a short name in front of such a link }
  CheckStr(PathStr(PathJoin(Full, 'target.txt')),
    PathStr(PathResolve(PathJoin(Full, 'link'))), 'resolve a link to nothing');
  PathWriteText(Target, 'text');
  Check(PathIsFile(Link) and PathSameFile(Link, Target), 'the link is good');
  CheckInt64(4, PathStatSize(Link), 'the size behind it');
  CheckStr(PathStr(PathJoin(Full, 'target.txt')),
    PathStr(PathResolve(Link, True)), 'resolve');
  Check(not PathIsJunction(Link), 'it is no junction');
  PathHardlinkTo(Hard, PathStr(Target));
  Check(PathSameFile(Hard, Target) and not PathIsSymlink(Hard), 'hard link');
  CheckInt64(2, PathStat(Target).NLink, 'st_nlink');
  PathSymlinkTo(DirLink, PathStr(Tmp), True);
  Check(PathIsDir(DirLink) and PathIsSymlink(DirLink), 'link to a directory');
  CheckStr(PathStr(PathJoin(Full, 'hard')),
    PathStr(PathResolve(PathJoin(DirLink, 'hard'))), 'resolve through it');
  try
    PathReadLink(Target);
    Check(False, 'readlink of a file');
  except
    on E: EPathLibOSError do
      Check((E.Errno = 22) or (E.WinError = 4390), 'readlink of a file');
  end;
  PathUnlink(DirLink);
  PathUnlink(Link);
  PathUnlink(Hard);
  Check(PathExists(Target), 'only the links are gone');
  PathUnlink(Target);
end;

{ names that the code page of Windows may not have }
procedure TestOtherLetters(const Tmp: TPath);
const
  { the Greek letters Alpha and Sigma, and e with an acute accent }
  GREEK = #$CE#$91#$CE#$A3;
  ACUTE = #$C3#$A9;
var
  Dir, Sub, Moved: TPath;
  Names: TPathArray;
begin
  Dir := PathLib.PathJoin(Tmp, GREEK);
  PathLib.PathMkDir(Dir);
  TestKit.Check(PathLib.PathIsDir(Dir), 'other letters: mkdir');
  Sub := PathLib.PathJoin(Dir, ACUTE + '.txt');
  TestKit.CheckInt(5, PathLib.PathWriteText(Sub, 'hello'),
    'other letters: write_text');
  TestKit.CheckStr('hello', PathLib.PathReadText(Sub),
    'other letters: read_text');
  Names := PathLib.PathIterDir(Dir);
  TestKit.CheckInt(1, Length(Names), 'other letters: iterdir');
  TestKit.CheckStr(ACUTE + '.txt', PathLib.PurePathName(Names[0].Pure),
    'other letters: iterdir name');
  Names := PathLib.PathIterDir(Tmp);
  TestKit.CheckInt(1, Length(Names), 'other letters: one folder');
  TestKit.CheckStr(GREEK, PathLib.PurePathName(Names[0].Pure),
    'other letters: its name');
  PathLib.PathTouch(Sub);
  TestKit.CheckInt64(5, PathLib.PathStatSize(Sub), 'other letters: touch');
  PathLib.PathChmod(Sub, $124);
  TestKit.CheckInt(0, PathLib.PathStat(Sub).Mode and $80,
    'other letters: read-only');
  PathLib.PathChmod(Sub, $1B6);
  TestKit.CheckInt($80, PathLib.PathStat(Sub).Mode and $80,
    'other letters: writable again');
  Moved := PathLib.PathJoin(Dir, GREEK + '.txt');
  PathLib.PathRename(Sub, PathLib.PathStr(Moved));
  TestKit.Check(PathLib.PathExists(Moved), 'other letters: rename');
  PathLib.PathUnlink(Moved);
  PathLib.PathRmDir(Dir);
  TestKit.Check(not PathLib.PathExists(Dir), 'other letters: rmdir');
end;

procedure TestHost;
var
  Tmp, Sub: TPath;
  Names: TPathArray;
  B: TByteArray;
  Base: string;
begin
  Base := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'pl_host_' +
    IntToStr(GetProcessID);
  Tmp := PathCreate(Base);
  {$IFDEF WINDOWS}
  CheckStr('WindowsPath', Copy(PathRepr(Tmp), 1, 11), 'host flavour');
  {$ELSE}
  CheckStr('PosixPath', Copy(PathRepr(Tmp), 1, 9), 'host flavour');
  {$ENDIF}
  Check(PurePathIsAbsolute(Tmp.Pure), 'host tmp absolute');
  PathMkDir(Tmp, True, True);
  Check(PathIsDir(Tmp), 'host mkdir');
  Sub := PathJoin(Tmp, 'a.txt');
  CheckInt(5, PathWriteText(Sub, 'hello'), 'host write_text');
  CheckStr('hello', PathReadText(Sub), 'host read_text');
  Check(PathIsFile(Sub), 'host is_file');
  Check(not PathIsSymlink(Sub), 'host is_symlink');
  CheckInt64(5, PathStatSize(Sub), 'host size');
  B := PathReadBytes(Sub);
  CheckInt(5, Length(B), 'host read_bytes');
  Names := PathGlob(Tmp, '*.txt');
  CheckInt(1, Length(Names), 'host glob');
  CheckStr('a.txt', PurePathName(Names[0].Pure), 'host glob name');
  Names := PathIterDir(Tmp);
  CheckInt(1, Length(Names), 'host iterdir');
  Check(PathSameFile(Sub, PathStr(Sub)), 'host samefile');
  Check(PurePathIsAbsolute(PathResolve(Sub).Pure), 'host resolve');
  Check(PurePathIsAbsolute(PathCurrentDir.Pure), 'host cwd');
  PathRename(Sub, PathStr(PathJoin(Tmp, 'b.txt')));
  Check(not PathExists(Sub), 'host rename source gone');
  Check(PathExists(PathJoin(Tmp, 'b.txt')), 'host rename target');
  PathUnlink(PathJoin(Tmp, 'b.txt'));
  PathUnlink(PathJoin(Tmp, 'b.txt'), True);
  PathTouch(Sub);
  Check(PathExists(Sub), 'host touch');
  PathUnlink(Sub);
  TestOtherLetters(Tmp);
  TestLinks(Tmp);
  PathRmDir(Tmp);
  Check(not PathExists(Tmp), 'host rmdir');
end;

begin
  {$IFDEF UNIX}
  if c_getenv('HOME') <> nil then
    HomeDir := StrPas(c_getenv('HOME'))
  else
    HomeDir := '';
  {$ENDIF}
  P := PurePosixPath('');
  TestGoldens;
  TestLetters;
  TestHost;
  Halt(TestFinish);
end.
