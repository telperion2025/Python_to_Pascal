program test_Platform;

{ Console test runner for Platform.

  TestGoldens replays the 1200 scripted sessions recorded from
  CPython 3.12.13 by src/platform_goldens.py (platform_goldens.inc).
  Every host source of platform.py is scripted there, and the same
  values go into the unit's hook variables here (SysPlatform,
  SysExecutable, SysVersion, SysGit*, OsUnameHook, ConfstrHook,
  EnvironHook, GetHostNameHook, CheckOutputHook,
  GetWindowsVersionHook, WinRegQueryHook, MacPlistPath,
  OsReleaseCandidates), so every op's result must match CPython's on
  any host. Cases marked 'U' (symlinks) run on POSIX only. PLCASE=<n>
  runs one case. TestHost then checks the real host values
  structurally. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, Platform
  {$IFDEF UNIX}, BaseUnix{$ENDIF}
  {$IFDEF WINDOWS}, PyErrors, Wmi{$ENDIF};

{$I platform_goldens.inc}

const
  NONE = #6;
  DEL = #7;
  FIXED_VERSION = '3.12.13 (main, Jul 18 2026, 17:02:19) [Clang 22.1.3 ]';

var
  Root: string;   { no trailing delimiter }

  { the scripted host }
  HUnameSet: Boolean;
  HUname: TOsUname;
  HNodeOk: Boolean;
  HNode: string;
  HConfstrOk: Boolean;
  HConfstr: string;
  HCmds: TStringList;     { key -> output; NONE: CalledProcessError }
  HEnv: TStringList;
  HWinVerSet: Boolean;
  HWinVer: TWindowsVersion;
  HWinRegOn: Boolean;
  HWinReg: TStringList;
  HWmiOn: Boolean;
  HWmi: TStringList;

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

function KV(L: TStringList; const Key: string; out Value: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to L.Count - 1 do
    if L.Names[I] = Key then
    begin
      Value := L.ValueFromIndex[I];
      Exit(True);
    end;
  Value := '';
  Result := False;
end;

procedure KVSet(L: TStringList; const Key, Value: string);
var
  I: Integer;
begin
  for I := 0 to L.Count - 1 do
    if L.Names[I] = Key then
    begin
      L[I] := Key + L.NameValueSeparator + Value;
      Exit;
    end;
  L.Add(Key + L.NameValueSeparator + Value);
end;

procedure KVDel(L: TStringList; const Key: string);
var
  I: Integer;
begin
  for I := L.Count - 1 downto 0 do
    if L.Names[I] = Key then
      L.Delete(I);
end;

{ ---- hooks ---- }

function HookUname(out U: TOsUname): Boolean;
begin
  U := HUname;
  Result := HUnameSet;
end;

function HookConfstr(out Value: string): Boolean;
begin
  Value := HConfstr;
  Result := HConfstrOk;
end;

function HookEnviron(const Name: string; out Value: string): Boolean;
begin
  Result := KV(HEnv, Name, Value);
end;

function HookHostName(out Name: string): Boolean;
begin
  Name := HNode;
  Result := HNodeOk;
end;

function HookCheckOutput(const Args: array of string; Shell: Boolean;
  out Output: string): Boolean;
var
  Key: string;
begin
  if Shell then
    Key := Args[0]
  else
    Key := Args[0] + ' ' + Args[1];
  Output := '';
  if not KV(HCmds, Key, Output) then
    Exit(False);   { FileNotFoundError }
  if Output = NONE then
  begin
    Output := '';
    Exit(False);   { CalledProcessError }
  end;
  if Key = 'file -b' then
    Output := StringReplace(Output, '{base}', ExtractFileName(Args[2]),
      [rfReplaceAll]);
  Result := True;
end;

function HookWinVer(out V: TWindowsVersion): Boolean;
begin
  V := HWinVer;
  Result := HWinVerSet;
end;

function HookWinReg(const ValueName: string; out Value: string): TWinRegResult;
var
  Dummy: string;
begin
  Value := '';
  if not HWinRegOn then
    Exit(wrNoModule);
  if KV(HWinReg, '__nokey__', Dummy) then
    Exit(wrOSError);
  if not KV(HWinReg, ValueName, Value) then
    Exit(wrOSError);
  Result := wrOK;
end;

{ the answers have '|' for the zeros }
function HookWmi(const Query: string; out Data: string): Boolean;
begin
  Data := '';
  if not HWmiOn then
    Exit(False);
  Result := KV(HWmi, Query, Data);
  Data := StringReplace(Data, '|', #0, [rfReplaceAll]);
end;

{ ---- values as Python's repr ---- }

function R(const S: string): string;
begin
  Result := PyStrRepr(S);
end;

function Tup(const A: array of string): string;
var
  I: Integer;
begin
  Result := '(';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + A[I];
  end;
  if Length(A) = 1 then
    Result := Result + ',';
  Result := Result + ')';
end;

function StrTup(const A: array of string): string;
var
  B: array of string;
  I: Integer;
begin
  B := nil;
  SetLength(B, Length(A));
  for I := 0 to High(A) do
    B[I] := R(A[I]);
  Result := Tup(B);
end;

function DictRepr(L: TStringList): string;
var
  I: Integer;
begin
  Result := '{';
  for I := 0 to L.Count - 1 do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + R(L.Names[I]) + ': ' + R(L.ValueFromIndex[I]);
  end;
  Result := Result + '}';
end;

function BoolStr(B: Boolean): string;
begin
  if B then Result := 'True' else Result := 'False';
end;

function Rel(const S: string): string;
begin
  Result := StringReplace(S, Root + PathDelim, '<root>/', [rfReplaceAll]);
  Result := StringReplace(Result, Root, '<root>', [rfReplaceAll]);
end;

function ExcName(E: Exception): string;
begin
  if E is EPlatformOSError then
    case EPlatformOSError(E).Errno of
      2: Exit('FileNotFoundError');
      21: Exit('IsADirectoryError');
    else
      Exit('OSError');
    end;
  if E is EPlatformValueError then Exit('ValueError');
  if E is EPlatformIndexError then Exit('IndexError');
  if E is EPlatformKeyError then Exit('KeyError');
  if E is EPlatformAttributeError then Exit('AttributeError');
  Result := E.ClassName;
end;

{ the generator's LCG filler and blob specs }
function Filler(Seed: QWord; N: Integer): string;
var
  X: QWord;
  I: Integer;
begin
  Result := '';
  SetLength(Result, N);
  X := Seed;
  for I := 1 to N do
  begin
    X := (X * 1103515245 + 12345) mod 2147483648;
    Result[I] := Chr((X shr 16) and 255);
  end;
end;

function Blob(const Spec: string): string;
var
  Parts: TStringArray;
  I, J, P: Integer;
  H: string;
begin
  Result := '';
  Parts := TSplit(Spec, ',');
  for I := 0 to High(Parts) do
    if (Parts[I] <> '') and (Parts[I][1] = 'G') then
    begin
      P := Pos(':', Parts[I]);
      Result := Result + Filler(StrToQWord(Copy(Parts[I], 2, P - 2)),
        StrToInt(Copy(Parts[I], P + 1, MaxInt)));
    end
    else
    begin
      H := Parts[I];
      for J := 0 to Length(H) div 2 - 1 do
        Result := Result + Chr(StrToInt('$' + Copy(H, 2 * J + 1, 2)));
    end;
end;

procedure WriteFileStr(const Path, Data: string);
var
  FS: TFileStream;
begin
  FS := TFileStream.Create(Path, fmCreate);
  try
    if Data <> '' then
      FS.WriteBuffer(Data[1], Length(Data));
  finally
    FS.Free;
  end;
end;

function Opt(const S: string): string;
begin
  if S = NONE then Result := '' else Result := S;
end;

function RootPath(const Name: string): string;
begin
  Result := Root + PathDelim + Name;
end;

procedure ResetHost;
begin
  ClearCaches;
  SysImplementation := '';
  SysPlatform := 'linux';
  SysExecutable := '';
  SysVersion := FIXED_VERSION;
  SysHasGit := True;
  SysGitBranch := '';
  SysGitRevision := '';
  MacPlistPath := RootPath('none' + PathDelim + 'SystemVersion.plist');
  OsReleaseCandidates := nil;
  SetLength(OsReleaseCandidates, 2);
  OsReleaseCandidates[0] := RootPath('etc-os-release');
  OsReleaseCandidates[1] := RootPath('usr-lib-os-release');
  HUnameSet := False;
  HUname := Default(TOsUname);
  HNodeOk := True;
  HNode := 'host';
  HConfstrOk := False;
  HConfstr := '';
  HCmds.Clear;
  HEnv.Clear;
  HWinVerSet := False;
  HWinVer := Default(TWindowsVersion);
  HWinRegOn := False;
  HWinReg.Clear;
  HWmiOn := False;
  HWmi.Clear;
end;

function DoSet(const A: TStringArray): string;
var
  Key, Path: string;
  I: Integer;
begin
  Key := A[1];
  if Key = 'platform' then
    SysPlatform := A[2]
  else if Key = 'executable' then
  begin
    if A[2] = '' then SysExecutable := '' else SysExecutable := RootPath(A[2]);
  end
  else if Key = 'version' then
    SysVersion := A[2]
  else if Key = 'git' then
  begin
    SysHasGit := A[2] <> NONE;
    if SysHasGit then
    begin
      SysGitBranch := A[2];
      SysGitRevision := A[3];
    end;
  end
  else if Key = 'uname' then
  begin
    HUnameSet := A[2] <> NONE;
    if HUnameSet then
    begin
      HUname.SysName := A[2];
      HUname.NodeName := A[3];
      HUname.Release := A[4];
      HUname.Version := A[5];
      HUname.Machine := A[6];
    end;
  end
  else if Key = 'node' then
  begin
    HNodeOk := A[2] <> NONE;
    HNode := Opt(A[2]);
  end
  else if Key = 'confstr' then
  begin
    HConfstrOk := A[2] <> NONE;
    HConfstr := Opt(A[2]);
  end
  else if Key = 'cmd' then
  begin
    if A[3] = DEL then
      KVDel(HCmds, A[2])
    else
      KVSet(HCmds, A[2], A[3]);
  end
  else if Key = 'env' then
  begin
    if A[3] = NONE then
      KVDel(HEnv, A[2])
    else
      KVSet(HEnv, A[2], A[3]);
  end
  else if Key = 'winver' then
  begin
    HWinVerSet := A[2] <> NONE;
    if HWinVerSet then
    begin
      HWinVer.Major := StrToInt(A[2]);
      HWinVer.Minor := StrToInt(A[3]);
      HWinVer.Build := StrToInt(A[4]);
      HWinVer.ProductType := StrToInt(A[5]);
      HWinVer.PlatformVersion[0] := StrToInt(A[6]);
      HWinVer.PlatformVersion[1] := StrToInt(A[7]);
      HWinVer.PlatformVersion[2] := StrToInt(A[8]);
      HWinVer.ServicePackMajor := StrToInt(A[9]);
    end;
  end
  else if Key = 'wmi' then
  begin
    HWmiOn := True;
    if Length(A) > 2 then
      KVSet(HWmi, A[2], A[3]);
  end
  else if Key = 'winreg' then
  begin
    HWinRegOn := A[2] <> NONE;
    HWinReg.Clear;
  end
  else if Key = 'winregval' then
  begin
    if A[3] = NONE then
      KVDel(HWinReg, A[2])
    else
      KVSet(HWinReg, A[2], A[3]);
  end
  else if Key = 'plist' then
  begin
    Path := RootPath('SystemVersion.plist');
    MacPlistPath := Path;
    if A[2] = NONE then
      DeleteFile(Path)
    else if A[2] = DEL then
      WriteFileStr(Path, '<?xml version="1.0" encoding="UTF-8"?>' + #10 +
        '<plist version="1.0"><dict><key>ProductName</key>' +
        '<string>macOS</string></dict></plist>' + #10)
    else
      WriteFileStr(Path, '<?xml version="1.0" encoding="UTF-8"?>' + #10 +
        '<plist version="1.0"><dict><key>ProductName</key>' +
        '<string>macOS</string><key>ProductVersion</key><string>' +
        A[2] + '</string></dict></plist>' + #10);
  end
  else if Key = 'osrel' then
  begin
    OsReleaseCandidates := nil;
    SetLength(OsReleaseCandidates, Length(A) - 2);
    for I := 2 to High(A) do
      OsReleaseCandidates[I - 2] := RootPath(A[I]);
  end
  else
    raise Exception.Create('unknown set ' + Key);
  Result := 'ok';
end;

function Call(const A: TStringArray): string;
var
  K, S1, S2, S3: string;
  L: TStringArray;
  U: TUnameResult;
  W: TWin32Ver;
  M: TMacVer;
  J: TJavaVer;
  Ar: TArchitecture;
  SV: TSysVersion;
  D: TStringList;
  Args: array of string;
  I: Integer;
  Exe: string;
begin
  K := A[0];
  if K = 'cv' then
    Exit(ComparableVersionRepr(ComparableVersion(A[1])));
  if K = 'libc' then
  begin
    if A[1] = NONE then Exe := ''
    else if A[1] = '' then Exe := ''
    else Exe := RootPath(A[1]);
    if A[4] = NONE then
      L := LibcVer(Exe, Opt(A[2]), Opt(A[3]))
    else
      L := LibcVer(Exe, Opt(A[2]), Opt(A[3]), StrToInt(A[4]));
    Exit(StrTup(L));
  end;
  if K = 'norm' then
    Exit(R(NormVersion(A[1], Opt(A[2]))));
  if K = 'syscmdver' then
  begin
    S1 := A[1]; S2 := A[2]; S3 := A[3];
    if A[4] = NONE then
      SyscmdVer(S1, S2, S3)
    else
    begin
      Args := nil;
      SetLength(Args, Length(A) - 4);
      for I := 4 to High(A) do
        Args[I - 4] := A[I];
      SyscmdVer(S1, S2, S3, Args);
    end;
    Exit(StrTup([S1, S2, S3]));
  end;
  if K = 'win32ver' then
  begin
    W := Win32VerInfo(A[1], A[2], A[3], A[4]);
    Exit(StrTup([W.Release, W.Version, W.Csd, W.PType]));
  end;
  if K = 'edition' then
  begin
    if Win32Edition(S1) then Exit(R(S1));
    Exit('None');
  end;
  if K = 'iot' then
    Exit(BoolStr(Win32IsIot));
  if K = 'macver' then
  begin
    M := MacVerInfo(A[1], A[2], A[3], A[4], A[5]);
    Exit(Tup([R(M.Release), StrTup(M.VersionInfo), R(M.Machine)]));
  end;
  if K = 'javaver' then
  begin
    J := JavaVer(A[1], A[2], [A[3], A[4], A[5]], [A[6], A[7], A[8]]);
    Exit(Tup([R(J.Release), R(J.Vendor), StrTup(J.VMInfo),
      StrTup(J.OSInfo)]));
  end;
  if K = 'alias' then
  begin
    S1 := A[1]; S2 := A[2]; S3 := A[3];
    SystemAlias(S1, S2, S3);
    Exit(StrTup([S1, S2, S3]));
  end;
  if K = 'plat' then
  begin
    Args := nil;
    SetLength(Args, Length(A) - 1);
    for I := 1 to High(A) do
      Args[I - 1] := A[I];
    Exit(R(PlatformJoin(Args)));
  end;
  if K = 'follow' then
    Exit(R(Rel(FollowSymlinks(RootPath(A[1])))));
  if K = 'syscmdfile' then
    Exit(R(SyscmdFile(RootPath(A[1]), A[2])));
  if K = 'arch' then
  begin
    if A[1] = NONE then Exe := SysExecutable
    else if A[1] = '' then Exe := ''
    else Exe := RootPath(A[1]);
    Ar := Architecture(Exe, A[2], A[3]);
    Exit(StrTup([Ar.Bits, Ar.Linkage]));
  end;
  if K = 'uname' then
  begin
    U := PlatformUname;
    Exit(StrTup([U.System, U.Node, U.Release, U.Version, U.Machine,
      U.Processor]));
  end;
  if K = 'system' then Exit(R(PlatformSystem));
  if K = 'node' then Exit(R(PlatformNode));
  if K = 'release' then Exit(R(PlatformRelease));
  if K = 'version' then Exit(R(PlatformVersion));
  if K = 'machine' then Exit(R(PlatformMachine));
  if K = 'processor' then Exit(R(PlatformProcessor));
  if K = 'python_implementation' then Exit(R(PythonImplementation));
  if K = 'python_version' then Exit(R(PythonVersion));
  if K = 'python_version_tuple' then Exit(StrTup(PythonVersionTuple));
  if K = 'python_branch' then Exit(R(PythonBranch));
  if K = 'python_revision' then Exit(R(PythonRevision));
  if K = 'python_build' then Exit(StrTup(PythonBuild));
  if K = 'python_compiler' then Exit(R(PythonCompiler));
  if K = 'sysversion' then
  begin
    if A[1] = NONE then SV := SysVersionInfo else SV := SysVersionInfo(A[1]);
    Exit(StrTup([SV.Name, SV.Version, SV.Branch, SV.Revision, SV.BuildNo,
      SV.BuildDate, SV.Compiler]));
  end;
  if K = 'platform' then
    Exit(R(PlatformString(A[1] = '1', A[2] = '1')));
  if (K = 'osrelparse') or (K = 'freedesktop_os_release') then
  begin
    if K = 'osrelparse' then
    begin
      Args := nil;
      SetLength(Args, Length(A) - 1);
      for I := 1 to High(A) do
        Args[I - 1] := A[I];
      D := ParseOsRelease(Args);
    end
    else
      D := FreedesktopOsRelease;
    try
      Exit(DictRepr(D));
    finally
      D.Free;
    end;
  end;
  raise Exception.Create('unknown op ' + K);
end;

function Run(const A: TStringArray): string;
begin
  try
    if A[0] = 'reset' then
    begin
      ResetHost;
      Exit('ok');
    end;
    if A[0] = 'clear' then
    begin
      ClearCaches;
      Exit('ok');
    end;
    if A[0] = 'mkfile' then
    begin
      WriteFileStr(RootPath(A[1]), Blob(A[2]));
      Exit('ok');
    end;
    if A[0] = 'symlink' then
    begin
      {$IFDEF UNIX}
      if FpSymlink(PChar(A[2]), PChar(RootPath(A[1]))) <> 0 then
        raise Exception.Create('symlink failed');
      {$ENDIF}
      Exit('ok');
    end;
    if A[0] = 'set' then
      Exit(DoSet(A));
    Result := Rel(Call(A));
  except
    on E: Exception do
      Result := 'ERR ' + ExcName(E) + ' ' + Rel(E.Message);
  end;
end;

procedure ClearRoot;
var
  SR: TSearchRec;
begin
  { symlinks: FindFirst does not list them }
  DeleteFile(Root + PathDelim + 'l1');
  DeleteFile(Root + PathDelim + 'l2');
  DeleteFile(Root + PathDelim + 'l3');
  if FindFirst(Root + PathDelim + '*', faAnyFile, SR) = 0 then
  begin
    repeat
      if (SR.Name <> '.') and (SR.Name <> '..') then
        DeleteFile(Root + PathDelim + SR.Name);
    until FindNext(SR) <> 0;
    FindClose(SR);
  end;
end;

procedure TestGoldens;
var
  C, J, Ran: Integer;
  Ops, Exp, Got: TStringArray;
begin
  Ran := 0;
  for C := 0 to PlGoldenCount - 1 do
  begin
    if (GetEnvironmentVariable('PLCASE') <> '') and
      (IntToStr(C) <> GetEnvironmentVariable('PLCASE')) then
      Continue;
    Ops := TSplit(PlGoldenOps[C], #2);
    {$IFNDEF UNIX}
    if TSplit(Ops[0], #1)[1] <> 'P' then
      Continue;
    {$ENDIF}
    Inc(Ran);
    Exp := TSplit(PlGoldenExpected[C], #2);
    Got := nil;
    SetLength(Got, Length(Ops));
    ClearRoot;
    for J := 0 to High(Ops) do
      Got[J] := Run(TSplit(Ops[J], #1));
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
  ClearRoot;
  WriteLn('golden cases run: ', Ran);
end;

var
  { what the real _wmi has said, so that all the calls of the test see the
    same: a busy computer may answer too late }
  WmiReal: TWmiQueryFunc;
  WmiSaid: TStringList;

function CachedWmi(const Query: string; out Data: string): Boolean;
var
  I: Integer;
begin
  I := WmiSaid.IndexOf(Query);
  if I < 0 then
  begin
    WmiSaid.Add(Query);
    if not WmiReal(Query, Data) then
      Data := NONE;
    WmiSaid.Add(Data);
    I := WmiSaid.Count - 2;
  end;
  Data := WmiSaid[I + 1];
  Result := Data <> NONE;
end;

{$IFDEF WINDOWS}
{ the answer, or the message of the error }
function AskWmi(const Query: string): string;
var
  I: Integer;
begin
  { it may be too late with the first answers }
  for I := 1 to 20 do
  try
    Exit(Wmi.ExecQuery(Query));
  except
    on E: EPyOSError do
      begin
        Result := E.Message;
        if Pos('[WinError 258]', Result) = 0 then
          Exit;
      end;
    on E: EPyValueError do
      Exit(E.Message);
  end;
end;

procedure TestWmi;
var
  Text: string;
begin
  Text := AskWmi('SELECT Version FROM Win32_OperatingSystem');
  WriteLn('_wmi: ', StringReplace(Text, #0, '|', [rfReplaceAll]));
  if Pos('[WinError 258]', Text) = 0 then
  begin
    Check(Pos('Version=', Text) > 0, '_wmi knows the version');
    Text := AskWmi('SELECT * FROM NoSuchClassOfTheTest');
    { Wine gives no rows and no error }
    Check((Text = '') or (Pos('[WinError ', Text) = 1), 'an unknown class');
    Text := AskWmi('select Architecture,Name from Win32_Processor');
    Check(Pos('Architecture=', Text) > 0, '_wmi knows the processor');
  end;
  CheckStr('only SELECT queries are supported', AskWmi('DELETE x'),
    'no SELECT');
end;
{$ENDIF}

{ the real host: hooks back to their defaults }
procedure TestHost(const DefUname: TOsUnameFunc;
  const DefConfstr: TConfstrFunc; const DefEnv: TEnvironFunc;
  const DefHost: TGetHostNameFunc; const DefCheck: TCheckOutputFunc;
  const DefWinVer: TGetWindowsVersionFunc; const DefWinReg: TWinRegQueryFunc;
  const DefWmi: TWmiQueryFunc;
  const DefPlatform, DefVersion: string);
var
  U: TUnameResult;
  PS: string;
  W: TStringArray;
begin
  OsUnameHook := DefUname;
  ConfstrHook := DefConfstr;
  EnvironHook := DefEnv;
  GetHostNameHook := DefHost;
  CheckOutputHook := DefCheck;
  GetWindowsVersionHook := DefWinVer;
  WinRegQueryHook := DefWinReg;
  WmiReal := DefWmi;
  WmiSaid := TStringList.Create;
  WmiSaid.CaseSensitive := True;
  WmiQueryHook := @CachedWmi;
  SysPlatform := DefPlatform;
  SysVersion := DefVersion;
  SysImplementation := 'Free Pascal';
  SysExecutable := ParamStr(0);
  SysHasGit := False;
  MacPlistPath := '/System/Library/CoreServices/SystemVersion.plist';
  ClearCaches;
  U := PlatformUname;
  Check(U.System <> '', 'host uname system');
  Check(U.Release <> '', 'host uname release');
  Check(U.Version <> '', 'host uname version');
  Check(U.Machine <> '', 'host uname machine');
  CheckStr(U.System, PlatformSystem, 'host system');
  CheckStr(U.Machine, PlatformMachine, 'host machine');
  PS := PlatformString;
  Check(PS <> '', 'host platform string');
  {$IFDEF WINDOWS}
  CheckStr('Windows', U.System, 'host system windows');
  W := Win32Ver;
  CheckStr(U.Release, W[0], 'host win32_ver release');
  CheckStr(U.Version, W[1], 'host win32_ver version');
  Check(Pos('SP', W[2]) = 1, 'host win32_ver csd');
  TestWmi;
  Check(Pos('Windows-' + U.Release + '-' + U.Version, PS) = 1,
    'host platform windows');
  {$ELSE}
  W := Win32Ver;
  CheckStr('', W[0], 'host win32_ver empty off Windows');
  Check(Pos(U.Machine, PS) > 0, 'host platform machine');
  {$ENDIF}
  {$IFDEF LINUX}
  Check(Pos('Linux-', PS) = 1, 'host platform linux');
  Check(Pos('-with-', PS) > 0, 'host platform libc');
  CheckStr('glibc', LibcVer[0], 'host libc_ver');
  {$ENDIF}
  CheckStr('Free Pascal', PythonImplementation, 'host implementation');
  CheckStr({$I %FPCVERSION%}, PythonVersion, 'host version');
  CheckStr('Free Pascal ' + {$I %FPCVERSION%}, PythonCompiler,
    'host compiler');
  WmiQueryHook := DefWmi;
  WmiSaid.Free;
end;

var
  DefUname: TOsUnameFunc;
  DefConfstr: TConfstrFunc;
  DefEnv: TEnvironFunc;
  DefHost: TGetHostNameFunc;
  DefCheck: TCheckOutputFunc;
  DefWinVer: TGetWindowsVersionFunc;
  DefWinReg: TWinRegQueryFunc;
  DefWmi: TWmiQueryFunc;
  DefPlatform, DefVersion: string;

begin
  Root := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'fpc_plgold';
  ForceDirectories(Root);
  HCmds := TStringList.Create;
  HEnv := TStringList.Create;
  HWinReg := TStringList.Create;
  HWmi := TStringList.Create;
  HCmds.NameValueSeparator := #5;
  HEnv.NameValueSeparator := #5;
  HWinReg.NameValueSeparator := #5;
  HWmi.NameValueSeparator := #5;
  DefUname := OsUnameHook;
  DefConfstr := ConfstrHook;
  DefEnv := EnvironHook;
  DefHost := GetHostNameHook;
  DefCheck := CheckOutputHook;
  DefWinVer := GetWindowsVersionHook;
  DefWinReg := WinRegQueryHook;
  DefWmi := WmiQueryHook;
  DefPlatform := SysPlatform;
  DefVersion := SysVersion;
  OsUnameHook := @HookUname;
  ConfstrHook := @HookConfstr;
  EnvironHook := @HookEnviron;
  GetHostNameHook := @HookHostName;
  CheckOutputHook := @HookCheckOutput;
  GetWindowsVersionHook := @HookWinVer;
  WinRegQueryHook := @HookWinReg;
  WmiQueryHook := @HookWmi;
  TestGoldens;
  TestHost(DefUname, DefConfstr, DefEnv, DefHost, DefCheck, DefWinVer,
    DefWinReg, DefWmi, DefPlatform, DefVersion);
  RemoveDir(Root);
  HCmds.Free;
  HEnv.Free;
  HWinReg.Free;
  HWmi.Free;
  if TestFinish <> 0 then
    Halt(1);
end.
