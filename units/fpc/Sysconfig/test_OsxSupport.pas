program test_OsxSupport;

{ Console test runner for OsxSupport and AixSupport. The expected values are
  from CPython 3.12.13 (src/osxsupport_goldens.py): each case describes a
  host, whose files and commands the hooks of the units play here. Exits 0
  on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, TestKit, Json, Sysconfig, OsxSupport, AixSupport;

{$I osxsupport_goldens.inc}

var
  { the case that runs }
  Host: TJsonValue;
  Errors: string;

{ the member Name of the member Table, if it is there and not null }
function Entry(const Table, Name: string; out Value: string): Boolean;
var
  T: TJsonValue;
  I: Integer;
begin
  Result := False;
  Value := '';
  T := Json.JsonGet(Host, Table);
  for I := 0 to High(T.Keys) do
    if (T.Keys[I] = Name) and (T.Values[I].Kind = jkString) then
    begin
      Value := T.Values[I].StringValue;
      Exit(True);
    end;
end;

function InList(const List, Name: string): Boolean;
var
  T: TJsonValue;
  I: Integer;
begin
  T := Json.JsonGet(Host, List);
  for I := 0 to High(T.Items) do
    if T.Items[I].StringValue = Name then
      Exit(True);
  Result := False;
end;

function HookEnv(const Name: string; out Value: string): Boolean;
begin
  Result := Entry('env', Name, Value);
end;

function HookIsFile(const Path: string): Boolean;
begin
  Result := InList('files', Path);
end;

function HookIsDir(const Path: string): Boolean;
begin
  Result := InList('dirs', Path);
end;

function HookSystem(const Command: string): Integer;
var
  T: TJsonValue;
  I: Integer;
begin
  T := Json.JsonGet(Host, 'system');
  for I := 0 to High(T.Keys) do
    if T.Keys[I] = Command then
      Exit(T.Values[I].IntValue);
  Result := 1;
end;

function HookReadOutput(const Command: string; CaptureStderr: Boolean;
  out Output: string): Boolean;
const
  Marks: array[Boolean] of string = ('O ', 'E ');
begin
  Result := Entry('output', Marks[CaptureStderr] + Command, Output);
end;

function HookReadFile(const FileName: string; out Text: string): Boolean;
begin
  TestKit.CheckStr('/System/Library/CoreServices/SystemVersion.plist',
    FileName, 'the file with the version');
  Text := Json.JsonGet(Host, 'plist').StringValue;
  Result := Json.JsonGet(Host, 'plist').Kind = jkString;
end;

procedure HookWarn(const Text: string);
begin
  Errors := Errors + Text;
end;

function HookLslpp(out Output: string): Boolean;
begin
  Result := Entry('output', '/usr/bin/lslpp -Lqc bos.rte', Output);
end;

function HookBuildVars(const ModuleName: string; Vars: TScDict): Boolean;
var
  T, V: TJsonValue;
  I: Integer;
begin
  { ModuleName does not matter: there is one table }
  Result := ModuleName <> '';
  T := Json.JsonGet(Host, 'vars');
  for I := 0 to High(T.Items) do
  begin
    V := T.Items[I].Items[1];
    case V.Kind of
      jkString: Vars.PutStr(T.Items[I].Items[0].StringValue, V.StringValue);
      jkNumber: Vars.Put(T.Items[I].Items[0].StringValue,
        Sysconfig.ScIntOf(V.IntValue));
    end;
  end;
end;

function Strings(const V: TJsonValue): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V.Items));
  for I := 0 to High(V.Items) do
    Result[I] := V.Items[I].StringValue;
end;

function List(const S: array of string): TJsonValue;
var
  I: Integer;
begin
  Result := Json.JsonArray([]);
  SetLength(Result.Items, Length(S));
  for I := 0 to High(S) do
    Result.Items[I] := Json.JsonString(S[I]);
end;

function Run(Vars: TScDict): TJsonValue;
var
  Args: TJsonValue;
  Parts: TStringArray;
  Name, Found: string;
begin
  Result := Json.JsonNull;
  Args := Json.JsonGet(Host, 'args');
  Name := Json.JsonGet(Host, 'fn').StringValue;
  Found := '';
  case Name of
    'customize_config_vars': OsxSupport.CustomizeConfigVars(Vars);
    'customize_compiler': OsxSupport.CustomizeCompiler(Vars);
    '_remove_original_values': OsxSupport.RemoveOriginalValues(Vars);
    'get_platform_osx':
      begin
        Parts := Strings(Args);
        OsxSupport.GetPlatformOsx(Vars, Parts[0], Parts[1], Parts[2]);
        Result := List(Parts);
      end;
    'compiler_fixup':
      Result := List(OsxSupport.CompilerFixup(Strings(Args.Items[0]),
        Strings(Args.Items[1])));
    '_default_sysroot':
      Result := List([OsxSupport.DefaultSysroot(
        Args.Items[0].StringValue)]);
    '_find_build_tool':
      Result := List([OsxSupport.FindBuildTool(
        Args.Items[0].StringValue)]);
    '_find_executable':
      Found := OsxSupport.FindExecutable(Args.Items[0].StringValue);
    'aix_platform': Result := List([AixSupport.AixPlatform]);
    'aix_buildtag': Result := List([AixSupport.AixBuildtag]);
  else
    TestKit.Check(False, 'unknown function ' + Name);
  end;
  if Found <> '' then
    Result := List([Found]);
end;

procedure RunCase(const Line: string);
var
  Vars: TScDict;
  Got, Pairs: TJsonValue;
  I: Integer;
begin
  Host := Json.JsonParse(Line);
  Errors := '';
  Sysconfig.SysMaxSize64 := Json.JsonGet(Host, '64').BoolValue;
  OsxSupport.ForgetSystem;
  Vars := TScDict.Create;
  try
    HookBuildVars('all', Vars);
    if Copy(Json.JsonGet(Host, 'fn').StringValue, 1, 4) = 'aix_' then
      Sysconfig.ReloadSysconfig;
    try
      Got := Run(Vars);
    except
      on E: ESysconfigError do
        Got := List([E.PyName, E.Message]);
    end;
    Pairs := Json.JsonArray([]);
    SetLength(Pairs.Items, Vars.Count);
    for I := 0 to Vars.Count - 1 do
      Pairs.Items[I] := List([Vars.Keys[I], Vars.Values[I].S]);
    { the values for AIX are not changed, and are not all texts }
    if Copy(Json.JsonGet(Host, 'fn').StringValue, 1, 4) = 'aix_' then
      Pairs := Json.JsonGet(Host, 'vars');
    TestKit.CheckStr(Json.JsonDump(Json.JsonGet(Host, 'result')),
      Json.JsonDump(Json.JsonArray([Got, Pairs, Json.JsonString(Errors)])),
      Copy(Line, 1, 900));
  finally
    Vars.Free;
  end;
end;

{ Sysconfig on a Mac and on an AIX machine }

function MacUname(out U: TScUname): Boolean;
begin
  U.SysName := 'Darwin';
  U.NodeName := 'mac';
  U.Release := '23.2.0';
  U.Version := 'x';
  U.Machine := 'arm64';
  Result := True;
end;

function AixUname(out U: TScUname): Boolean;
begin
  Result := MacUname(U);
  U.SysName := 'AIX';
end;

procedure TestSysconfig;
begin
  Host := Json.JsonParse('{"env":{"ARCHFLAGS":"-arch arm64"},"files":[],' +
    '"dirs":[],"plist":"<key>ProductUserVisibleVersion</key><string>14.2.1' +
    '</string>","vars":[["CFLAGS","-arch arm64 -arch x86_64 -g"],' +
    '["MACOSX_DEPLOYMENT_TARGET","10.9"],["srcdir","."]],"output":' +
    '{"/usr/bin/lslpp -Lqc bos.rte":"bos:bos.rte:7.2.5.0::1845"}}');
  OsxSupport.ForgetSystem;
  Sysconfig.SysMaxSize64 := True;
  Sysconfig.SysPlatform := 'darwin';
  Sysconfig.ScUnameHook := @MacUname;
  Sysconfig.ReloadSysconfig;
  { checked with a sysconfig of Python on such a scripted host }
  TestKit.CheckStr('macosx-10.9-universal2', Sysconfig.GetPlatform,
    'get_platform() on a Mac');
  TestKit.CheckStr('  -g -arch arm64',
    Sysconfig.GetConfigVar('CFLAGS').S, 'ARCHFLAGS replaces the flags');
  Sysconfig.SysPlatform := 'aix';
  Sysconfig.ScUnameHook := @AixUname;
  Sysconfig.ReloadSysconfig;
  TestKit.CheckStr('aix-7205-1845-64', Sysconfig.GetPlatform,
    'get_platform() on AIX');
end;

{ the hooks for the host itself }
procedure TestHost(ReadOutput: TOsxReadOutputFunc; Run: TOsxSystemFunc);
var
  Output: string;
begin
{$IFDEF UNIX}
  TestKit.Check(ReadOutput('(echo one; echo two >&2)', False, Output),
    'a command');
  TestKit.CheckStr('one'#10, Output, 'its output');
  TestKit.Check(ReadOutput('(echo one; echo two >&2)', True, Output),
    'a command with its errors');
  TestKit.CheckStr('one'#10'two'#10, Output, 'its output and errors');
  TestKit.Check(not ReadOutput('exit 3', False, Output),
    'a command that fails');
  TestKit.Check(Run('exit 3') <> 0, 'the status of a failure');
  TestKit.Check(Run('exit 0') = 0, 'the status of a success');
{$ELSE}
  TestKit.Check(not ReadOutput('echo one', False, Output),
    'no commands on this system');
  TestKit.Check(Run('echo one') <> 0, 'none at all');
{$ENDIF}
end;

var
  I: Integer;
begin
  TestHost(OsxSupport.OsxReadOutputHook, OsxSupport.OsxSystemHook);
  Sysconfig.ScOsName := 'posix';
  Sysconfig.SysPlatform := 'linux';
  Sysconfig.SysHasAbiflags := True;
  Sysconfig.ScEnvironHook := @HookEnv;
  Sysconfig.ScIsFileHook := @HookIsFile;
  Sysconfig.ScBuildVarsHook := @HookBuildVars;
  OsxSupport.OsxSystemHook := @HookSystem;
  OsxSupport.OsxReadOutputHook := @HookReadOutput;
  OsxSupport.OsxReadFileHook := @HookReadFile;
  OsxSupport.OsxExistsHook := @HookIsDir;
  OsxSupport.OsxIsDirHook := @HookIsDir;
  OsxSupport.OsxWarnHook := @HookWarn;
  AixSupport.AixLslppHook := @HookLslpp;
  for I := 0 to High(cOsxCases) do
    RunCase(cOsxCases[I]);
  TestSysconfig;
  Halt(TestKit.TestFinish);
end.
