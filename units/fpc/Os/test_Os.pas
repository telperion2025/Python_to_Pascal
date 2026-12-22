program test_Os;

{ Console test runner for Os. Replays the sessions of src/os_goldens.py
  (recorded from CPython 3.12 os: os_goldens_posix.inc on Linux,
  os_goldens_nt.inc on a GitHub Windows runner) in a fresh directory
  per case and compares every op result. OSCASE=n runs case n alone.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, PyErrors, StringX, OsPath, Os;

{$IFDEF WINDOWS}
{$I os_goldens_nt.inc}
{$ELSE}
{$I os_goldens_posix.inc}
{$ENDIF}

const
  {$IFDEF WINDOWS}
  BIN = O_BINARY;
  {$ELSE}
  BIN = 0;
  {$ENDIF}

var
  Root: string;
  PassCount, FailCount: Integer;

function PL: TPathLib;
begin
  {$IFDEF WINDOWS}
  Result := NtPathLib;
  {$ELSE}
  Result := PosixPathLib;
  {$ENDIF}
end;

function Split(const S: string; C: Char): TStringArray;
var
  N, I, Start: Integer;
begin
  Result := nil;
  N := 0;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = C) then
    begin
      SetLength(Result, N + 1);
      Result[N] := Copy(S, Start, I - Start);
      Inc(N);
      Start := I + 1;
    end;
end;

function Oct(V: Int64): string;
begin
  if V = 0 then
    Exit('0');
  Result := '';
  while V > 0 do
  begin
    Result := Chr(Ord('0') + (V and 7)) + Result;
    V := V shr 3;
  end;
end;

function ParseOct(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    Result := Result * 8 + Ord(S[I]) - Ord('0');
end;

function B(X: Boolean): string;
begin
  if X then
    Result := '1'
  else
    Result := '0';
end;

function ErrText(E: Exception): string;
begin
  if E is EPyError then
    Result := 'ERR ' + EPyError(E).PyName + ': ' + E.Message
  else
    Result := 'ERR ' + E.ClassName + ': ' + E.Message;
end;

function ErrName(E: Exception): string;
begin
  if E is EPyError then
    Result := 'E:' + EPyError(E).PyName
  else
    Result := 'E:' + E.ClassName;
end;

procedure SortStrings(var A: TStringArray);
var
  I, J: Integer;
  T: string;
begin
  for I := 1 to High(A) do
  begin
    T := A[I];
    J := I - 1;
    while (J >= 0) and (A[J] > T) do
    begin
      A[J + 1] := A[J];
      Dec(J);
    end;
    A[J + 1] := T;
  end;
end;

function JoinS(const A: array of string; const Sep: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + A[I];
  end;
end;

function ToBytes(const S: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

function FromBytes(const A: TByteArray): string;
begin
  SetLength(Result, Length(A));
  if Length(A) > 0 then
    Move(A[0], Result[1], Length(A));
end;

function FlagsOf(const S: string): Integer;
var
  I: Integer;
begin
  Result := BIN;
  for I := 1 to Length(S) do
    case S[I] of
      'r': Result := Result or O_RDONLY;
      'w': Result := Result or O_WRONLY;
      '+': Result := Result or O_RDWR;
      'c': Result := Result or O_CREAT;
      't': Result := Result or O_TRUNC;
      'x': Result := Result or O_EXCL;
      'a': Result := Result or O_APPEND;
    end;
end;

function BitsToDouble(const S: string): Double;
var
  I: Int64;
begin
  I := StrToInt64(S);
  Move(I, Result, SizeOf(Result));
end;

{ the generator's rmtree }
procedure RmTree(const P: string);
var
  St: TOsStatResult;
  Names: TStringArray;
  N: string;
  IsDir: Boolean;
begin
  try
    St := OsLstat(P);
  except
    on EPyOSError do
      Exit;
  end;
  IsDir := (St.st_mode and $F000) = $4000;
  {$IFDEF WINDOWS}
  if (St.st_file_attributes and $400) <> 0 then
    IsDir := False;
  {$ENDIF}
  if IsDir then
  begin
    OsChmod(P, $1C0);
    Names := OsListdir(P);
    for N in Names do
      RmTree(PL.Join([P, N]));
    OsRmdir(P);
  end
  else
  begin
    if (St.st_mode and $F000) <> $A000 then
      OsChmod(P, $180);
    OsRemove(P);
  end;
end;

type
  TSession = class
    SlotNames: TStringList;
    SlotFds: array of Integer;
    WalkErrs: TStringList;
    constructor Create;
    destructor Destroy; override;
    function Fd(const Name: string): Integer;
    procedure SetFd(const Name: string; AFd: Integer);
    procedure CloseAll;
    procedure OnWalkError(E: EPyOSError);
    function Walk(const A: TStringArray): string;
    function Sd(const P: string): string;
    function Run(const Op: TStringArray): string;
    function DoOp(const K: string; const A: TStringArray): string;
  end;

constructor TSession.Create;
begin
  SlotNames := TStringList.Create;
  WalkErrs := TStringList.Create;
end;

destructor TSession.Destroy;
begin
  SlotNames.Free;
  WalkErrs.Free;
  inherited Destroy;
end;

function TSession.Fd(const Name: string): Integer;
var
  I: Integer;
begin
  I := SlotNames.IndexOf(Name);
  if I < 0 then
    raise EPyKeyError.Create(PythonReprStr(Name));
  Result := SlotFds[I];
end;

procedure TSession.SetFd(const Name: string; AFd: Integer);
var
  I: Integer;
begin
  I := SlotNames.IndexOf(Name);
  if I < 0 then
  begin
    SlotNames.Add(Name);
    SetLength(SlotFds, SlotNames.Count);
    I := SlotNames.Count - 1;
  end;
  SlotFds[I] := AFd;
end;

procedure TSession.CloseAll;
var
  I: Integer;
begin
  for I := 0 to SlotNames.Count - 1 do
    try
      OsClose(SlotFds[I]);
    except
      on EPyOSError do ;
    end;
  SlotNames.Clear;
  SlotFds := nil;
end;

procedure TSession.OnWalkError(E: EPyOSError);
begin
  WalkErrs.Add(ErrText(E));
end;

function TSession.Walk(const A: TStringArray): string;
var
  W: TOsWalk;
  TopDown, Prune, Ok: Boolean;
  DirPath, Parent: string;
  Dirs, Files: TStringList;
  Got, Paths, Errs, Dn, Fn: TStringArray;
  I, J, N: Integer;

  function Sorted(L: TStringList): string;
  var
    X: TStringArray;
    K: Integer;
  begin
    X := nil;
    SetLength(X, L.Count);
    for K := 0 to L.Count - 1 do
      X[K] := L[K];
    SortStrings(X);
    Result := JoinS(X, ',');
  end;

begin
  TopDown := A[1] = '1';
  Prune := A[2] = '1';
  WalkErrs.Clear;
  Got := nil;
  Paths := nil;
  N := 0;
  W := TOsWalk.Create(A[0], TopDown, @OnWalkError);
  try
    while W.Next(DirPath, Dirs, Files) do
    begin
      SetLength(Got, N + 1);
      SetLength(Paths, N + 1);
      Got[N] := DirPath + ':' + Sorted(Dirs) + ':' + Sorted(Files);
      Paths[N] := DirPath;
      Inc(N);
      if Prune then
        for I := Dirs.Count - 1 downto 0 do
          if Copy(Dirs[I], 1, 1) = 'x' then
            Dirs.Delete(I);
    end;
  finally
    W.Free;
  end;
  Ok := True;
  for I := 0 to N - 1 do
  begin
    Parent := PL.DirName(Paths[I]);
    J := -1;
    for J := 0 to N - 1 do
      if Paths[J] = Parent then
        Break;
    if (J < N) and (Paths[J] = Parent) then
      if (TopDown and (J > I)) or (not TopDown and (J < I)) then
        Ok := False;
  end;
  SortStrings(Got);
  Errs := nil;
  SetLength(Errs, WalkErrs.Count);
  for I := 0 to WalkErrs.Count - 1 do
    Errs[I] := WalkErrs[I];
  SortStrings(Errs);
  Dn := Got;
  Fn := Errs;
  Result := JoinS(Dn, ';');
  if Length(Fn) > 0 then
  begin
    if Result <> '' then
      Result := Result + ';';
    Result := Result + JoinS(Fn, ';');
  end;
  if N + Length(Fn) > 0 then
    Result := Result + ';ord=' + B(Ok)
  else
    Result := ';ord=' + B(Ok);
end;

function TSession.Sd(const P: string): string;
var
  E: TOsDirEntryArray;
  Names, Lines: TStringArray;
  I, J: Integer;
  LsV, FsV: string;
  Ent: TOsDirEntry;

  function CallB(K: Integer): string;
  begin
    try
      case K of
        0: Result := B(OsEntryIsDir(Ent));
        1: Result := B(OsEntryIsFile(Ent));
        2: Result := B(OsEntryIsSymlink(Ent));
        3: Result := B(OsEntryIsDir(Ent, False));
      else
        Result := B(OsEntryIsFile(Ent, False));
      end;
    except
      on X: Exception do
        Result := ErrName(X);
    end;
  end;

begin
  E := OsScandir(P);
  Names := nil;
  SetLength(Names, Length(E));
  for I := 0 to High(E) do
    Names[I] := E[I].Name;
  SortStrings(Names);
  Lines := nil;
  SetLength(Lines, Length(Names));
  for I := 0 to High(Names) do
  begin
    for J := 0 to High(E) do
      if E[J].Name = Names[I] then
        Ent := E[J];
    try
      LsV := Oct(OsEntryStat(Ent, False).st_mode and $F000);
    except
      on X: Exception do
        LsV := ErrName(X);
    end;
    try
      FsV := Oct(OsEntryStat(Ent).st_mode and $F000);
    except
      on X: Exception do
        FsV := ErrName(X);
    end;
    Lines[I] := Ent.Name + '|' + Ent.Path + '|' + CallB(0) + '|' +
      CallB(1) + '|' + CallB(2) + '|' + CallB(3) + '|' + CallB(4) + '|' +
      LsV + '|' + FsV + '|' + OsEntryRepr(Ent);
  end;
  Result := JoinS(Lines, ';');
end;

function TSession.Run(const Op: TStringArray): string;
var
  A: TStringArray;
begin
  A := Copy(Op, 1, Length(Op) - 1);
  try
    Result := DoOp(Op[0], A);
  except
    on E: Exception do
      Result := ErrText(E);
  end;
end;

function TSession.DoOp(const K: string; const A: TStringArray): string;
var
  F, F2, R: Integer;
  St: TOsStatResult;
  Names: TStringArray;
  V: string;
  L1, L2: TStringArray;
begin
  Result := 'ok';
  if K = 'w' then
  begin
    F := OsOpen(A[0], FlagsOf('wct'), $1B6);
    try
      Result := IntToStr(OsWrite(F, ToBytes(A[1])));
    finally
      OsClose(F);
    end;
  end
  else if K = 'cat' then
  begin
    F := OsOpen(A[0], FlagsOf('r'));
    try
      Result := FromBytes(OsRead(F, 1000));
    finally
      OsClose(F);
    end;
  end
  else if K = 'mkdir' then
  begin
    if Length(A) > 1 then
      OsMkdir(A[0], ParseOct(A[1]))
    else
      OsMkdir(A[0]);
  end
  else if K = 'makedirs' then
    OsMakedirs(A[0], $1FF, A[1] = '1')
  else if K = 'rmdir' then
    OsRmdir(A[0])
  else if K = 'removedirs' then
    OsRemovedirs(A[0])
  else if K = 'remove' then
    OsRemove(A[0])
  else if K = 'unlink' then
    OsUnlink(A[0])
  else if K = 'rename' then
    OsRename(A[0], A[1])
  else if K = 'replace' then
    OsReplace(A[0], A[1])
  else if K = 'renames' then
    OsRenames(A[0], A[1])
  else if K = 'link' then
    OsLink(A[0], A[1])
  else if K = 'symlink' then
    OsSymlink(A[0], A[1], A[2] = '1')
  else if K = 'readlink' then
    Result := OsReadlink(A[0])
  else if K = 'ls' then
  begin
    Names := OsListdir(A[0]);
    SortStrings(Names);
    Result := JoinS(Names, ',');
  end
  else if K = 'sd' then
    Result := Sd(A[0])
  else if K = 'st' then
  begin
    St := OsStat(A[0], A[1] = '1');
    Result := 'mode=' + Oct(St.st_mode);
    if (St.st_mode and $F000) <> $4000 then
      Result := Result + Format(' size=%d nlink=%d', [St.st_size,
        St.st_nlink]);
  end
  else if K = 'chmod' then
    OsChmod(A[0], ParseOct(A[1]))
  else if K = 'trunc' then
    OsTruncate(A[0], StrToInt64(A[1]))
  else if K = 'utime' then
    OsUtimeNs(A[0], StrToInt64(A[1]), StrToInt64(A[2]))
  else if K = 'utimef' then
    OsUtime(A[0], BitsToDouble(A[1]), BitsToDouble(A[2]))
  else if K = 'times' then
  begin
    St := OsStat(A[0]);
    Result := Format('a=%d m=%d mi=%d', [St.st_atime_ns, St.st_mtime_ns,
      St.st_mtime_i]);
  end
  else if K = 'access' then
    Result := B(OsAccess(A[0], StrToInt(A[1])))
  else if K = 'walk' then
    Result := Walk(A)
  else if K = 'exists' then
  begin
    try
      OsLstat(A[0]);
      Result := '1';
    except
      on EPyOSError do
        Result := '0';
    end;
  end
  else if K = 'env_set' then
    OsEnviron.SetItem(A[0], A[1])
  else if K = 'env_get' then
    Result := OsEnviron.GetItem(A[0])
  else if K = 'env_del' then
    OsEnviron.DelItem(A[0])
  else if K = 'env_has' then
    Result := B(OsEnviron.Contains(A[0]))
  else if K = 'env_default' then
    Result := OsEnviron.SetDefault(A[0], A[1])
  else if K = 'getenv' then
  begin
    if not OsGetenvHas(A[0], Result) then
      Result := 'None';
  end
  else if K = 'putenv' then
    OsPutenv(A[0], A[1])
  else if K = 'unsetenv' then
    OsUnsetenv(A[0])
  else if K = 'env_keys' then
  begin
    L1 := OsEnviron.Keys;
    L2 := nil;
    for V in L1 do
      if Copy(V, 1, 5) = 'PYOSG' then
      begin
        SetLength(L2, Length(L2) + 1);
        L2[High(L2)] := V;
      end;
    Result := JoinS(L2, ',');
  end
  else if K = 'xpath' then
  begin
    if A[0] = #0 then
      Result := JoinS(OsGetExecPath([], []), '|')
    else
      Result := JoinS(OsGetExecPath(['PATH'], [A[0]]), '|');
  end
  else if K = 'open' then
    SetFd(A[0], OsOpen(A[1], FlagsOf(A[2]), $1B6))
  else if K = 'wr' then
    Result := IntToStr(OsWrite(Fd(A[0]), ToBytes(A[1])))
  else if K = 'rd' then
    Result := FromBytes(OsRead(Fd(A[0]), StrToInt(A[1])))
  else if K = 'seek' then
    Result := IntToStr(OsLseek(Fd(A[0]), StrToInt64(A[1]), StrToInt(A[2])))
  else if K = 'close' then
    OsClose(Fd(A[0]))
  else if K = 'fsize' then
    Result := IntToStr(OsFstat(Fd(A[0])).st_size)
  else if K = 'fmode' then
    Result := Oct(OsFstat(Fd(A[0])).st_mode and $F000)
  else if K = 'ftrunc' then
    OsFtruncate(Fd(A[0]), StrToInt64(A[1]))
  else if K = 'inh' then
    Result := B(OsGetInheritable(Fd(A[0])))
  else if K = 'setinh' then
    OsSetInheritable(Fd(A[0]), A[1] = '1')
  else if K = 'dup' then
  begin
    F := Fd(A[1]);
    SetFd(A[0], OsDup(F));
    Result := B(OsGetInheritable(Fd(A[0])));
  end
  else if K = 'dup2' then
  begin
    F := Fd(A[0]);
    F2 := Fd(A[1]);
    R := OsDup2(F, F2, A[2] = '1');
    Result := B(R = F2) + B(OsGetInheritable(F2));
  end
  else if K = 'pipe' then
  begin
    OsPipe(F, F2);
    SetFd(A[0], F);
    SetFd(A[1], F2);
    Result := B(OsGetInheritable(F)) + B(OsGetInheritable(F2));
  end
  else if K = 'isatty' then
    Result := B(OsIsatty(Fd(A[0])))
  else if K = 'fsync' then
    OsFsync(Fd(A[0]))
  {$IFNDEF WINDOWS}
  else if K = 'blk' then
    Result := B(OsGetBlocking(Fd(A[0])))
  else if K = 'setblk' then
    OsSetBlocking(Fd(A[0]), A[1] = '1')
  {$ENDIF}
  else if K = 'umask' then
    Result := Oct(OsUmask(ParseOct(A[0])))
  else if K = 'const' then
  begin
    V := OsAltSep;
    if V = '' then
      V := 'None';
    Result := JoinS([OsName, OsSep, V, OsCurDir, OsParDir, OsExtSep,
      OsPathSep, PythonReprStr(OsLinesep), OsDefPath, OsDevNull], '|');
  end
  else if K = 'strerror' then
    Result := OsStrerror(StrToInt(A[0]))
  else if K = 'wsx' then
    Result := IntToStr(OsWaitstatusToExitcode(StrToInt(A[0])))
  else if K = 'system' then
    Result := IntToStr(OsSystem(A[0]))
  else if K = 'urandom' then
    Result := IntToStr(Length(OsUrandom(StrToInt(A[0]))))
  else if K = 'cpu' then
    Result := B(OsCpuCount > 0)
  else if K = 'getcwd' then
    Result := B(OsGetcwd = Root)
  else if K = 'chdir' then
    OsChdir(A[0])
  else if K = 'cdroot' then
    OsChdir(Root)
  else
    raise Exception.Create('unknown op ' + K);
end;

procedure DumpTree(const P: string);
var
  E: TOsDirEntry;
begin
  try
    for E in OsScandir(P) do
    begin
      WriteLn('  ', E.Path, ' attrs=', {$IFDEF WINDOWS}E.Attributes{$ELSE}E.DType{$ENDIF},
        ' dir=', B(OsEntryIsDir(E, False)));
      if OsEntryIsDir(E, False) then
        DumpTree(E.Path);
    end;
  except
    on X: Exception do
      WriteLn('  ', P, ': ', ErrText(X));
  end;
end;

procedure ResetCase;
var
  Keys: TStringArray;
  K: string;
begin
  OsUmask($12);
  OsChdir(ExcludeTrailingPathDelimiter(GetTempDir));
  try
    RmTree(Root);
  except
    on E: Exception do
    begin
      WriteLn('RESET FAILED: ', ErrText(E));
      DumpTree(Root);
      raise;
    end;
  end;
  OsMkdir(Root);
  OsChdir(Root);
  Keys := OsEnviron.Keys;
  for K in Keys do
    if UpperCase(Copy(K, 1, 5)) = 'PYOSG' then
      OsEnviron.DelItem(K);
end;

procedure RunCase(I: Integer);
var
  Ops, Exp: TStringArray;
  S: TSession;
  J: Integer;
  Got: string;
begin
  ResetCase;
  Ops := Split(OsGoldenOps[I], #2);
  Exp := Split(OsGoldenExpected[I], #2);
  S := TSession.Create;
  try
    for J := 0 to High(Ops) do
    begin
      Got := S.Run(Split(Ops[J], #1));
      if (J <= High(Exp)) and (Got = Exp[J]) then
        Inc(PassCount)
      else
      begin
        Inc(FailCount);
        WriteLn('FAIL case ', I, ' op ', J, ' [',
          StringReplace(Ops[J], #1, ' ', [rfReplaceAll]), ']');
        if J <= High(Exp) then
          WriteLn('  exp=[', Exp[J], ']');
        WriteLn('  got=[', Got, ']');
      end;
    end;
    S.CloseAll;
  finally
    S.Free;
  end;
end;

var
  I, Only: Integer;
  Saved: string;
begin
  Root := PL.Join([ExcludeTrailingPathDelimiter(GetTempDir), 'osgold']);
  Saved := OsGetcwd;
  Only := StrToIntDef(GetEnvironmentVariable('OSCASE'), -1);
  for I := 0 to OsGoldenCount - 1 do
    if (Only < 0) or (Only = I) then
      RunCase(I);
  OsChdir(Saved);
  RmTree(Root);
  OsUmask($12);
  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
