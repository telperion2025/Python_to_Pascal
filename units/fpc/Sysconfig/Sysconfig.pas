unit Sysconfig;

{ Sysconfig - Pascal port of Python's sysconfig module
  (subset).

  Ported from CPython 3.12 Lib/sysconfig.py documented
  behaviour for the portable core: get_platform()
  ('macosx-<major.minor>-<machine>' on Darwin from
  sw_vers via the Platform unit, 'linux-<machine>' on
  Linux), get_paths()/get_path() over the posix_prefix
  scheme derived from a configurable prefix, and a
  get_config_var() subset (VERSION as the toolchain
  major.minor, HOST_GNU_TYPE/BUILD_GNU_TYPE, EXT_SUFFIX
  '.so'; unknown names return not-found like CPython's
  None).

  Documented gaps and adaptations:
  - The prefix is taken from the PYPCONFIG_PREFIX
    environment variable when set, else the directory
    containing the executable (CPython derives it from
    the interpreter path with platform-specific rules).
  - Path scheme components use the toolchain version
    ('python3.2' style from the FPC version) in place of
    a Python version; only the posix_prefix scheme is
    computed (posix_user/posix_home/venv schemes return
    it too when requested by name, documented).
  - Project-specific config variables (CC, CFLAGS, ...)
    are not reported (not-found). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  ESysconfigError = class(Exception);

  TSysPathMap = record
    Stdlib: string;
    Platlib: string;
    Purelib: string;
    Platstdlib: string;
    Include: string;
    Platinclude: string;
    Scripts: string;
    Data: string;
  end;

function GetPlatform: string;
function GetPrefix: string;
function GetPaths(const Scheme: string = 'posix_prefix'):
  TSysPathMap;
function GetPath(const Name: string;
  const Scheme: string = 'posix_prefix'): string;
function GetPathOrDefault(const Name: string;
  const Scheme: string = 'posix_prefix';
  const DefaultValue: string = ''): string;
function GetConfigVar(const Name: string;
  out Value: string): Boolean;
function GetSchemeNames: TStringArray;

implementation

uses
  Platform;

function MajorMinorOf(const V: string): string;
var
  I, Dots: Integer;
begin
  Result := '';
  Dots := 0;
  for I := 1 to Length(V) do
  begin
    if V[I] = '.' then
    begin
      Inc(Dots);
      if Dots = 2 then
        Break;
    end;
    Result := Result + V[I];
  end;
end;

function GetPlatform: string;
var
  MV, Mach: string;
  I, Dots: Integer;
  MajMin: string;
begin
  Mach := PlatformMachine;
{$ifdef darwin}
  MV := MacVer;
  MajMin := '';
  Dots := 0;
  for I := 1 to Length(MV) do
  begin
    if MV[I] = '.' then
    begin
      Inc(Dots);
      if Dots = 2 then
        Break;
    end;
    MajMin := MajMin + MV[I];
  end;
  if MajMin = '' then
    MajMin := '0.0';
  if Pos('.', MajMin) = 0 then
    MajMin := MajMin + '.0';
  Result := 'macosx-' + MajMin + '-' + Mach;
{$else}
  Result := 'linux-' + Mach;
{$endif}
end;

function GetPrefix: string;
var
  Env: string;
  Exe: string;
begin
  Env := GetEnvironmentVariable('PYPCONFIG_PREFIX');
  if Env <> '' then
    Exit(Env);
  Exe := ExtractFilePath(ParamStr(0));
  Result := Exe;
  while (Length(Result) > 0) and
    (Result[Length(Result)] = '/') do
    SetLength(Result, Length(Result) - 1);
end;

function GetPaths(const Scheme: string): TSysPathMap;
var
  Prefix, Ver: string;
begin
  Prefix := GetPrefix;
  Ver := MajorMinorOf(PythonVersion);
  Result.Stdlib := Prefix + '/lib/python' + Ver;
  Result.Platstdlib := Result.Stdlib;
  Result.Purelib := Result.Stdlib;
  Result.Platlib := Result.Stdlib;
  Result.Include := Prefix + '/include/python' + Ver;
  Result.Platinclude := Result.Include;
  Result.Scripts := Prefix + '/bin';
  Result.Data := Prefix;
end;

function GetPath(const Name: string;
  const Scheme: string): string;
var
  Map: TSysPathMap;
begin
  Map := GetPaths(Scheme);
  if Name = 'stdlib' then
    Result := Map.Stdlib
  else if Name = 'platstdlib' then
    Result := Map.Platstdlib
  else if Name = 'purelib' then
    Result := Map.Purelib
  else if Name = 'platlib' then
    Result := Map.Platlib
  else if Name = 'include' then
    Result := Map.Include
  else if Name = 'platinclude' then
    Result := Map.Platinclude
  else if Name = 'scripts' then
    Result := Map.Scripts
  else if Name = 'data' then
    Result := Map.Data
  else
    raise ESysconfigError.Create(Format(
      'unknown path component: %s', [Name]));
end;

function GetPathOrDefault(const Name: string;
  const Scheme: string;
  const DefaultValue: string): string;
begin
  try
    Result := GetPath(Name, Scheme);
  except
    Result := DefaultValue;
  end;
end;

function GetConfigVar(const Name: string;
  out Value: string): Boolean;
begin
  Result := True;
  Value := '';
  if Name = 'VERSION' then
    Value := MajorMinorOf(PythonVersion)
  else if Name = 'HOST_GNU_TYPE' then
  begin
{$ifdef darwin}
    Value := PlatformMachine + '-apple-darwin';
{$else}
    Value := PlatformMachine + '-pc-linux-gnu';
{$endif}
  end
  else if Name = 'BUILD_GNU_TYPE' then
  begin
{$ifdef darwin}
    Value := PlatformMachine + '-apple-darwin';
{$else}
    Value := PlatformMachine + '-pc-linux-gnu';
{$endif}
  end
  else if Name = 'EXT_SUFFIX' then
    Value := '.so'
  else if Name = 'SOABI' then
    Value := ''
  else
    Result := False;
end;

function GetSchemeNames: TStringArray;
begin
  Result := nil;
  SetLength(Result, 4);
  Result[0] := 'posix_prefix';
  Result[1] := 'posix_user';
  Result[2] := 'posix_home';
  Result[3] := 'posix_venv';
end;

end.
