program test_Sysconfig;

{ Console test runner for Sysconfig.

  TestGoldens replays the scripted sessions recorded from CPython
  3.12.13 by src/sysconfig_goldens.py (sysconfig_goldens.inc). Every
  interpreter value sysconfig reads is scripted there (sys attributes,
  os.name, os.environ, os.uname, os.getcwd, _imp.extension_suffixes,
  the _sysconfigdata module) and the same values go into the unit's
  host variables and hooks here before ReloadSysconfig, so each op's
  result must match CPython's on any host. Cases marked 'U' (a source
  build tree under the case root) run on POSIX only. SCCASE=<n> runs
  one case. TestHost then checks the real host defaults structurally.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, Sysconfig;

{$I sysconfig_goldens.inc}

const
  NONE = #6;

var
  Root: string;   { no trailing delimiter }

  { the scripted host }
  HEnv: TStringList;
  HUnameSet: Boolean;
  HUname: TScUname;
  HCwd: string;
  HExt: TStringArray;
  HBuild: TStringList;   { module name -> TScDict (Objects) }

  { the defaults, for TestHost }
  DefEnv: TScEnvironFunc;
  DefUname: TScUnameFunc;
  DefCwd: TScGetCwdFunc;
  DefExt: TScExtSuffixesFunc;
  DefBuild: TScBuildVarsFunc;
  DefOsName, DefPlatform, DefPrefix: string;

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

{ ---- hooks ---- }

function HookEnviron(const Name: string; out Value: string): Boolean;
var
  I: Integer;
begin
  I := HEnv.IndexOfName(Name);
  Result := I >= 0;
  if Result then
    Value := HEnv.ValueFromIndex[I]
  else
    Value := '';
end;

function HookUname(out U: TScUname): Boolean;
begin
  U := HUname;
  Result := HUnameSet;
end;

function HookCwd: string;
begin
  Result := HCwd;
end;

function HookExt: TStringArray;
begin
  Result := Copy(HExt, 0, Length(HExt));
end;

function HookBuild(const ModuleName: string; Vars: TScDict): Boolean;
var
  I, J: Integer;
  D: TScDict;
begin
  I := HBuild.IndexOf(ModuleName);
  Result := I >= 0;
  if not Result then
    Exit;
  D := TScDict(HBuild.Objects[I]);
  for J := 0 to D.Count - 1 do
    Vars.Put(D.Keys[J], D.Values[J]);
end;

{ ---- case state ---- }

procedure ClearBuild;
var
  I: Integer;
begin
  for I := 0 to HBuild.Count - 1 do
    HBuild.Objects[I].Free;
  HBuild.Clear;
end;

procedure RemoveTree(const Dir: string);
var
  SR: TSearchRec;
begin
  if FindFirst(Dir + PathDelim + '*', faAnyFile, SR) = 0 then
  begin
    repeat
      if (SR.Name = '.') or (SR.Name = '..') then
        Continue;
      if (SR.Attr and faDirectory) <> 0 then
        RemoveTree(Dir + PathDelim + SR.Name)
      else
        DeleteFile(Dir + PathDelim + SR.Name);
    until FindNext(SR) <> 0;
    FindClose(SR);
  end;
  RemoveDir(Dir);
end;

procedure ResetCase;
begin
  RemoveTree(Root);
  ForceDirectories(Root);
  HEnv.Clear;
  HUnameSet := False;
  HUname := Default(TScUname);
  HCwd := '/';
  HExt := nil;
  ClearBuild;
  ScEnvironHook := @HookEnviron;
  ScUnameHook := @HookUname;
  ScGetCwdHook := @HookCwd;
  ScExtSuffixesHook := @HookExt;
  ScBuildVarsHook := @HookBuild;
  ScOsName := 'posix';
end;

function Rel(const S: string): string;
begin
  Result := StringReplace(S, Root, '<root>', [rfReplaceAll]);
end;

function Unroot(const S: string): string;
begin
  Result := StringReplace(S, '<root>', Root, [rfReplaceAll]);
end;

function ParseVal(const S: string): TScValue;
begin
  if S = NONE then
    Result := ScNone
  else if Copy(S, 1, 2) = 'i:' then
    Result := ScInt(Copy(S, 3, MaxInt))
  else
    Result := ScStr(Copy(S, 3, MaxInt));
end;

{ the generator's dictarg: [NONE] -> nil, else key/value pairs }
function DictArg(const A: TStringArray; From: Integer): TScDict;
var
  I: Integer;
begin
  if (From <= High(A)) and (A[From] = NONE) then
    Exit(nil);
  Result := TScDict.Create;
  I := From;
  while I < High(A) do
  begin
    Result.Put(A[I], ParseVal(A[I + 1]));
    Inc(I, 2);
  end;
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
    Result := Result + PyStrRepr(A[I]);
  end;
  if Length(A) = 1 then
    Result := Result + ',';
  Result := Result + ')';
end;

function ListRepr(const A: TScValueArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + ScRepr(A[I]);
  end;
  Result := Result + ']';
end;

function DictReprFree(D: TScDict): string;
begin
  try
    Result := D.Repr;
  finally
    D.Free;
  end;
end;

procedure SetSys(const Name, V: string);
var
  Has: Boolean;
  Val: string;
begin
  Has := V <> NONE;
  Val := Unroot(V);
  if Name = 'prefix' then SysPrefix := Val
  else if Name = 'base_prefix' then SysBasePrefix := Val
  else if Name = 'exec_prefix' then SysExecPrefix := Val
  else if Name = 'base_exec_prefix' then SysBaseExecPrefix := Val
  else if Name = 'executable' then SysExecutable := Val
  else if Name = 'platlibdir' then SysPlatlibdir := Val
  else if Name = 'platform' then SysPlatform := Val
  else if Name = 'abiflags' then
  begin
    SysHasAbiflags := Has;
    SysAbiflags := Val;
  end
  else if Name = 'winver' then
  begin
    SysHasWinver := Has;
    SysWinver := Val;
  end
  else if Name = '_home' then
  begin
    SysHasHome := Has;
    SysHome := Val;
  end
  else if Name = '_vpath' then
  begin
    SysHasVpath := Has;
    SysVpath := Val;
  end
  else
    raise Exception.Create('unknown sys attribute ' + Name);
end;

function DoSet(const A: TStringArray): string;
var
  Key: string;
  I, J: Integer;
  D: TScDict;
begin
  Result := 'ok';
  Key := A[1];
  if Key = 'osname' then
    ScOsName := A[2]
  else if Key = 'sys' then
    SetSys(A[2], A[3])
  else if Key = 'version' then
  begin
    SysVersion := A[2];
    SysVersionMajor := StrToInt(A[3]);
    SysVersionMinor := StrToInt(A[4]);
  end
  else if Key = 'multiarch' then
  begin
    SysHasMultiarch := A[2] <> NONE;
    SysMultiarch := A[2];
  end
  else if Key = 'env' then
  begin
    I := HEnv.IndexOfName(A[2]);
    if I >= 0 then
      HEnv.Delete(I);
    if A[3] <> NONE then
      HEnv.Add(A[2] + HEnv.NameValueSeparator + Unroot(A[3]));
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
  else if Key = 'cwd' then
    HCwd := A[2]
  else if Key = 'extsuffixes' then
  begin
    HExt := nil;
    for I := 2 to High(A) do
      if A[I] <> '' then
      begin
        SetLength(HExt, Length(HExt) + 1);
        HExt[High(HExt)] := A[I];
      end;
  end
  else if Key = 'buildvars' then
  begin
    J := HBuild.IndexOf(A[2]);
    if J >= 0 then
    begin
      HBuild.Objects[J].Free;
      HBuild.Delete(J);
    end;
    if (Length(A) > 3) and (A[3] = NONE) then
      Exit;
    D := TScDict.Create;
    I := 3;
    while I < High(A) do
    begin
      D.Put(A[I], ParseVal(A[I + 1]));
      Inc(I, 2);
    end;
    HBuild.AddObject(A[2], D);
  end
  else
    raise Exception.Create('unknown set ' + Key);
end;

procedure MkFile(const Name, Content: string);
var
  P: string;
  FS: TFileStream;
begin
  P := Root + PathDelim + StringReplace(Name, '/', PathDelim, [rfReplaceAll]);
  ForceDirectories(ExtractFileDir(P));
  FS := TFileStream.Create(P, fmCreate);
  try
    if Content <> '' then
      FS.WriteBuffer(Content[1], Length(Content));
  finally
    FS.Free;
  end;
end;

function Call(const A: TStringArray): string;
var
  K, Scheme, Base: string;
  D: TScDict;
  Names: TStringArray;
begin
  K := A[0];
  if K = 'scheme_names' then
    Result := TupleRepr(GetSchemeNames)
  else if K = 'path_names' then
    Result := TupleRepr(GetPathNames)
  else if K = 'default_scheme' then
    Result := PyStrRepr(GetDefaultScheme)
  else if K = 'preferred_scheme' then
    Result := PyStrRepr(GetPreferredScheme(A[1]))
  else if K = 'paths' then
  begin
    if A[1] = NONE then
      Scheme := BoundDefaultScheme
    else
      Scheme := A[1];
    D := DictArg(A, 3);
    try
      Result := DictReprFree(GetPaths(Scheme, D, A[2] = '1'));
    finally
      D.Free;
    end;
  end
  else if K = 'path' then
  begin
    if A[2] = NONE then
      Scheme := BoundDefaultScheme
    else
      Scheme := A[2];
    D := DictArg(A, 3);
    try
      Result := PyStrRepr(GetPath(A[1], Scheme, D));
    finally
      D.Free;
    end;
  end
  else if K = 'config_vars' then
  begin
    if Length(A) = 1 then
      Result := DictReprFree(GetConfigVars)
    else
    begin
      Names := Copy(A, 1, Length(A) - 1);
      Result := ListRepr(GetConfigVars(Names));
    end;
  end
  else if K = 'config_var' then
    Result := ScRepr(GetConfigVar(A[1]))
  else if K = 'platform' then
    Result := PyStrRepr(GetPlatform)
  else if K = 'python_version' then
    Result := PyStrRepr(GetPythonVersion)
  else if K = 'makefile_filename' then
    Result := PyStrRepr(GetMakefileFilename)
  else if K = 'config_h_filename' then
    Result := PyStrRepr(GetConfigHFilename)
  else if K = 'is_python_build' then
  begin
    if IsPythonBuild then
      Result := 'True'
    else
      Result := 'False';
  end
  else if K = 'sysconfigdata_name' then
    Result := PyStrRepr(GetSysconfigdataName)
  else if K = 'userbase' then
  begin
    if GetUserBase(Base) then
      Result := PyStrRepr(Base)
    else
      Result := 'None';
  end
  else if K = 'parse_makefile' then
  begin
    D := DictArg(A, 3);
    if D = nil then
      Result := DictReprFree(ParseMakefile(Root + PathDelim + A[1], nil,
        A[2] = '1'))
    else
      Result := DictReprFree(ParseMakefile(Root + PathDelim + A[1], D,
        A[2] = '1'));
  end
  else if K = 'parse_config_h' then
  begin
    D := DictArg(A, 2);
    if D = nil then
      Result := DictReprFree(ParseConfigH(Root + PathDelim + A[1], nil))
    else
      Result := DictReprFree(ParseConfigH(Root + PathDelim + A[1], D));
  end
  else if K = 'expand_makefile_vars' then
  begin
    D := DictArg(A, 2);
    if D = nil then
      D := TScDict.Create;
    try
      Result := PyStrRepr(ExpandMakefileVars(A[1], D));
    finally
      D.Free;
    end;
  end
  else if K = 'subst_vars' then
  begin
    D := DictArg(A, 2);
    if D = nil then
      D := TScDict.Create;
    try
      Result := PyStrRepr(SubstVars(A[1], D));
    finally
      D.Free;
    end;
  end
  else
    raise Exception.Create('unknown op ' + K);
end;

function Run(const A: TStringArray): string;
begin
  try
    if A[0] = 'reset' then
      Exit('ok');
    if A[0] = 'mkfile' then
    begin
      MkFile(A[1], A[2]);
      Exit('ok');
    end;
    if A[0] = 'set' then
      Exit(DoSet(A));
    if A[0] = 'reload' then
    begin
      ReloadSysconfig;
      Exit('ok');
    end;
    Result := Rel(Call(A));
  except
    on E: ESysconfigError do
      Result := 'ERR ' + E.PyName + ' ' + Rel(E.Message);
  end;
end;

procedure TestGoldens;
var
  C, J, Ran: Integer;
  Ops, Exp, Got: TStringArray;
begin
  Ran := 0;
  for C := 0 to ScGoldenCount - 1 do
  begin
    if (GetEnvironmentVariable('SCCASE') <> '') and
      (IntToStr(C) <> GetEnvironmentVariable('SCCASE')) then
      Continue;
    Ops := TSplit(ScGoldenOps[C], #2);
    {$IFNDEF UNIX}
    if TSplit(Ops[0], #1)[1] <> 'P' then
      Continue;
    {$ENDIF}
    Inc(Ran);
    Exp := TSplit(ScGoldenExpected[C], #2);
    Got := nil;
    SetLength(Got, Length(Ops));
    ResetCase;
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
  RemoveTree(Root);
  WriteLn('golden cases run: ', Ran);
end;

{ the real host: hooks and host variables back to their defaults }
procedure TestHost;
var
  D: TScDict;
  P: string;
  V: TScValue;
  Names: TStringArray;
  I: Integer;
  Found: Boolean;
begin
  ScEnvironHook := DefEnv;
  ScUnameHook := DefUname;
  ScGetCwdHook := DefCwd;
  ScExtSuffixesHook := DefExt;
  ScBuildVarsHook := DefBuild;
  ScOsName := DefOsName;
  SysPlatform := DefPlatform;
  SysPrefix := DefPrefix;
  SysBasePrefix := DefPrefix;
  SysExecPrefix := DefPrefix;
  SysBaseExecPrefix := DefPrefix;
  SysExecutable := ExpandFileName(ParamStr(0));
  SysVersion := '3.12.13 (host) [Free Pascal]';
  SysVersionMajor := 3;
  SysVersionMinor := 12;
  SysHasHome := False;
  {$IFDEF WINDOWS}
  SysHasAbiflags := False;
  SysHasWinver := True;
  SysWinver := '3.12';
  SysHasVpath := True;
  SysVpath := '..\..';
  SysPlatlibdir := 'DLLs';
  {$ELSE}
  SysHasAbiflags := True;
  SysAbiflags := '';
  SysHasWinver := False;
  SysHasVpath := False;
  SysPlatlibdir := 'lib';
  {$ENDIF}
  SysHasMultiarch := False;
  ReloadSysconfig;

  P := GetPlatform;
  Check(P <> '', 'host platform');
  {$IFDEF LINUX}
  Check(Copy(P, 1, 6) = 'linux-', 'host platform linux');
  {$ENDIF}
  {$IFDEF WINDOWS}
  CheckStr('win32', P, 'host platform windows');
  CheckStr('nt', BoundDefaultScheme, 'host default scheme');
  {$ELSE}
  CheckStr('posix_prefix', BoundDefaultScheme, 'host default scheme');
  {$ENDIF}
  CheckStr('3.12', GetPythonVersion, 'host python version');
  Names := GetSchemeNames;
  Found := False;
  for I := 0 to High(Names) do
    if Names[I] = 'posix_prefix' then
      Found := True;
  Check(Found, 'host scheme names');
  D := GetPaths;
  try
    CheckInt(8, D.Count, 'host paths count');
    Check(D.Has('purelib'), 'host paths purelib');
  finally
    D.Free;
  end;
  V := GetConfigVar('prefix');
  Check(V.Kind = skStr, 'host prefix kind');
  Check(V.S <> '', 'host prefix');
  V := GetConfigVar('no_such_var');
  Check(V.Kind = skNone, 'host missing var');
  Check(GetPath('stdlib') <> '', 'host stdlib');
  Check(GetMakefileFilename <> '', 'host makefile');
  Check(not IsPythonBuild, 'host not a python build');
  CheckStr('''a\''b"''', PyStrRepr('a''b"'), 'repr both quotes');
  CheckStr('"it''s"', PyStrRepr('it''s'), 'repr single quote');
end;

begin
  Root := ExcludeTrailingPathDelimiter(GetTempDir(False)) + PathDelim +
    'scgold_' + IntToStr(GetProcessID);
  HEnv := TStringList.Create;
  HEnv.NameValueSeparator := #5;
  HEnv.CaseSensitive := True;
  HBuild := TStringList.Create;
  HBuild.CaseSensitive := True;
  DefEnv := ScEnvironHook;
  DefUname := ScUnameHook;
  DefCwd := ScGetCwdHook;
  DefExt := ScExtSuffixesHook;
  DefBuild := ScBuildVarsHook;
  DefOsName := ScOsName;
  DefPlatform := SysPlatform;
  DefPrefix := SysPrefix;
  try
    TestGoldens;
    TestHost;
  finally
    ClearBuild;
    HBuild.Free;
    HEnv.Free;
  end;
  Halt(TestFinish);
end.
