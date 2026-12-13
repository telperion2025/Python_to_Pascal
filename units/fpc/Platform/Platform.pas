unit Platform;

{ Platform - Pascal port of Python's platform module
  (subset).

  Ported from CPython 3.12 Lib/platform.py documented
  behaviour: uname() fields from libc uname(2) via
  BaseUnix FpUname, system/release/version/machine/node,
  processor (via /usr/bin/uname -p when available, as
  CPython does; falls back to the machine name), mac_ver
  (Darwin: /usr/bin/sw_vers product
  version), architecture() as (bits, ''), and the
  composite platform() string.

  Documented gaps and adaptations:
  - libc_ver() returns ('','') (CPython's glibc/musl
    probing is not ported); win32_ver() returns the
    empty tuple on non-Windows (CPython behaviour there).
  - python_version()/python_implementation()/
    python_compiler() report the Free Pascal toolchain
    ('3.2.2' style version, 'Free Pascal') instead of a
    Python build's identity; python_build() returns
    ('', ''). These are documented Pascal adaptations.
  - dist()/linux_distribution() (removed in 3.8 era
    compat shims) and java_ver()/win32_edition() are not
    ported. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EPlatformError = class(Exception);

  TUnameResult = record
    System: string;
    Node: string;
    Release: string;
    Version: string;
    Machine: string;
    Processor: string;
  end;

function PlatformUname: TUnameResult;
function PlatformSystem: string;
function PlatformRelease: string;
function PlatformVersion: string;
function PlatformMachine: string;
function PlatformNode: string;
function PlatformProcessor: string;
function PlatformArchitecture: string;
function PlatformString(Aliased: Boolean = False): string;
function MacVer: string;
function LibcVer: TStringArray;
function Win32Ver: TStringArray;
function PythonVersion: string;
function PythonImplementation: string;
function PythonCompiler: string;
function PythonBuild: TStringArray;

implementation

uses
  BaseUnix, UnixType, Process;


function GetUnameField(Field: Integer): string;
var
  U: TUtsName;
begin
  Result := '';
  if FpUname(U) <> 0 then
    Exit;
  case Field of
    0: Result := StrPas(U.SysName);
    1: Result := StrPas(U.NodeName);
    2: Result := StrPas(U.Release);
    3: Result := StrPas(U.Version);
    4: Result := StrPas(U.Machine);
  end;
end;

function UnameMinusP: string;
var
  P: TProcess;
  S: string;
begin
  Result := '';
  if FileExists('/usr/bin/uname') then
    S := '/usr/bin/uname'
  else if FileExists('/bin/uname') then
    S := '/bin/uname'
  else
    Exit;
  P := TProcess.Create(nil);
  try
    P.Executable := S;
    P.Parameters.Add('-p');
    P.Options := [poWaitOnExit, poUsePipes];
    P.Execute;
    if P.Output.NumBytesAvailable > 0 then
    begin
      SetLength(S, P.Output.NumBytesAvailable);
      P.Output.Read(S[1], Length(S));
      Result := Trim(S);
    end;
  finally
    P.Free;
  end;
end;

function PlatformProcessor: string;
begin
  Result := UnameMinusP;
  if Result = '' then
    Result := PlatformMachine;
end;

function PlatformUname: TUnameResult;
begin
  Result.System := GetUnameField(0);
  Result.Node := GetUnameField(1);
  Result.Release := GetUnameField(2);
  Result.Version := GetUnameField(3);
  Result.Machine := GetUnameField(4);
  Result.Processor := PlatformProcessor;
end;

function PlatformSystem: string;
begin
  Result := GetUnameField(0);
end;

function PlatformRelease: string;
begin
  Result := GetUnameField(2);
end;

function PlatformVersion: string;
begin
  Result := GetUnameField(3);
end;

function PlatformMachine: string;
begin
  Result := GetUnameField(4);
end;

function PlatformNode: string;
begin
  Result := GetUnameField(1);
end;

function PlatformArchitecture: string;
begin
  Result := IntToStr(SizeOf(Pointer) * 8) + 'bit';
end;

function MacVer: string;
var
  P: TProcess;
  OutLines: TStringArray;
  S: string;
begin
  Result := '';
{$ifdef darwin}
  if not FileExists('/usr/bin/sw_vers') then
    Exit;
  P := TProcess.Create(nil);
  try
    P.Executable := '/usr/bin/sw_vers';
    P.Parameters.Add('-productVersion');
    P.Options := [poWaitOnExit, poUsePipes];
    P.Execute;
    OutLines := nil;
    SetLength(OutLines, 1);
    if P.Output.NumBytesAvailable > 0 then
    begin
      SetLength(S, P.Output.NumBytesAvailable);
      P.Output.Read(S[1], Length(S));
      Result := Trim(S);
    end;
  finally
    P.Free;
  end;
{$endif}
end;

function PlatformString(Aliased: Boolean): string;
var
  SysName, Rel, Mach, Proc: string;
  MV: string;
begin
  SysName := PlatformSystem;
  Rel := PlatformRelease;
  Mach := PlatformMachine;
  Proc := PlatformProcessor;
  MV := MacVer;
  if MV <> '' then
  begin
    SysName := 'macOS';
    Rel := MV;
  end;
  Result := SysName;
  if Rel <> '' then
    Result := Result + '-' + Rel;
  if Mach <> '' then
    Result := Result + '-' + Mach;
  if Proc <> '' then
    Result := Result + '-' + Proc;
  Result := Result + '-' + PlatformArchitecture;
  Aliased := Aliased;
end;

function LibcVer: TStringArray;
begin
  Result := nil;
  SetLength(Result, 2);
  Result[0] := '';
  Result[1] := '';
end;

function Win32Ver: TStringArray;
begin
  Result := nil;
  SetLength(Result, 4);
  Result[0] := '';
  Result[1] := '';
  Result[2] := '';
  Result[3] := '';
end;

function PythonVersion: string;
begin
  Result := {$I %FPCVERSION%};
end;

function PythonImplementation: string;
begin
  Result := 'Free Pascal';
end;

function PythonCompiler: string;
begin
  Result := 'Free Pascal ' + PythonVersion;
end;

function PythonBuild: TStringArray;
begin
  Result := nil;
  SetLength(Result, 2);
  Result[0] := '';
  Result[1] := '';
end;

end.
