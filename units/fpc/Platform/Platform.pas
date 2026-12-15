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
  - On Windows the values follow CPython 3.12 there: system
    'Windows', release from CPython's client/server release
    tables (e.g. '11', '2025Server'), version 'major.minor.build'
    from RtlGetVersion, machine from PROCESSOR_ARCHITECTURE,
    processor from PROCESSOR_IDENTIFIER, node from the DNS host
    name, win32_ver() = (release, version, 'SP<n>', CurrentType)
    and platform() = 'Windows-<release>-<version>-SP<n>'.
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
  {$IFDEF UNIX}BaseUnix, UnixType,{$ENDIF} Process;

{$IFDEF WINDOWS}
type
  TOSVersionInfoExW = record
    dwOSVersionInfoSize, dwMajorVersion, dwMinorVersion,
    dwBuildNumber, dwPlatformId: Cardinal;
    szCSDVersion: array[0..127] of WideChar;
    wServicePackMajor, wServicePackMinor, wSuiteMask: Word;
    wProductType, wReserved: Byte;
  end;

const
  VER_NT_WORKSTATION = 1;
  ComputerNameDnsHostname = 1;
  RRF_RT_REG_SZ = 2;

{ RtlGetVersion reports the real version (GetVersionEx is shimmed by the
  application manifest), as CPython's sys.getwindowsversion relies on. }
function RtlGetVersion(var Info: TOSVersionInfoExW): LongInt;
  stdcall; external 'ntdll.dll' name 'RtlGetVersion';
function GetComputerNameExW(NameType: Integer; Buf: PWideChar;
  var Size: Cardinal): LongBool;
  stdcall; external 'kernel32.dll' name 'GetComputerNameExW';
function RegGetValueW(Key: PtrUInt; SubKey, Value: PWideChar;
  Flags: Cardinal; ValueType: Pointer; Data: Pointer;
  var Size: Cardinal): LongInt;
  stdcall; external 'advapi32.dll' name 'RegGetValueW';

function WinVersion(out V: TOSVersionInfoExW): Boolean;
begin
  FillChar(V, SizeOf(V), 0);
  V.dwOSVersionInfoSize := SizeOf(V);
  Result := RtlGetVersion(V) = 0;
end;

{ CPython 3.12 platform._WIN32_CLIENT_RELEASES / _WIN32_SERVER_RELEASES:
  the first entry whose (major, minor, build) the system reaches. }
function WinRelease: string;
type
  TRel = record Ma, Mi, B: Cardinal; Name: string; end;
const
  Client: array[0..6] of TRel = (
    (Ma: 10; Mi: 1; B: 0; Name: 'post11'),
    (Ma: 10; Mi: 0; B: 22000; Name: '11'),
    (Ma: 6; Mi: 4; B: 0; Name: '10'),
    (Ma: 6; Mi: 3; B: 0; Name: '8.1'),
    (Ma: 6; Mi: 2; B: 0; Name: '8'),
    (Ma: 6; Mi: 1; B: 0; Name: '7'),
    (Ma: 6; Mi: 0; B: 0; Name: 'Vista'));
  Server: array[0..8] of TRel = (
    (Ma: 10; Mi: 1; B: 0; Name: 'post2025Server'),
    (Ma: 10; Mi: 0; B: 26100; Name: '2025Server'),
    (Ma: 10; Mi: 0; B: 20348; Name: '2022Server'),
    (Ma: 10; Mi: 0; B: 17763; Name: '2019Server'),
    (Ma: 6; Mi: 4; B: 0; Name: '2016Server'),
    (Ma: 6; Mi: 3; B: 0; Name: '2012ServerR2'),
    (Ma: 6; Mi: 2; B: 0; Name: '2012Server'),
    (Ma: 6; Mi: 1; B: 0; Name: '2008ServerR2'),
    (Ma: 6; Mi: 0; B: 0; Name: '2008Server'));
var
  V: TOSVersionInfoExW;
  I: Integer;

  function Reached(const R: TRel): Boolean;
  begin
    if V.dwMajorVersion <> R.Ma then
      Exit(V.dwMajorVersion > R.Ma);
    if V.dwMinorVersion <> R.Mi then
      Exit(V.dwMinorVersion > R.Mi);
    Result := V.dwBuildNumber >= R.B;
  end;

begin
  Result := '';
  if not WinVersion(V) then
    Exit;
  if V.wProductType = VER_NT_WORKSTATION then
  begin
    for I := 0 to High(Client) do
      if Reached(Client[I]) then
        Exit(Client[I].Name);
  end
  else
    for I := 0 to High(Server) do
      if Reached(Server[I]) then
        Exit(Server[I].Name);
  { older than every table entry: CPython falls back to major.minor }
  Result := IntToStr(V.dwMajorVersion) + '.' + IntToStr(V.dwMinorVersion);
end;

function WinVersionString: string;
var
  V: TOSVersionInfoExW;
begin
  Result := '';
  if WinVersion(V) then
    Result := Format('%d.%d.%d',
      [V.dwMajorVersion, V.dwMinorVersion, V.dwBuildNumber]);
end;

function WinCsd: string;
var
  V: TOSVersionInfoExW;
begin
  Result := '';
  if WinVersion(V) then
    Result := 'SP' + IntToStr(V.wServicePackMajor);
end;

function WinNode: string;
var
  Buf: array[0..255] of WideChar;
  N: Cardinal;
begin
  N := Length(Buf);
  if GetComputerNameExW(ComputerNameDnsHostname, @Buf[0], N) then
    Result := UTF8Encode(UnicodeString(PWideChar(@Buf[0])))
  else
    Result := GetEnvironmentVariable('COMPUTERNAME');
end;

{ win32_ver ptype: the registry's CurrentType, e.g. 'Multiprocessor Free' }
function WinPType: string;
const
  HKLM = PtrUInt(PtrInt(LongInt($80000002)));
var
  Buf: array[0..127] of WideChar;
  N: Cardinal;
begin
  Result := '';
  N := SizeOf(Buf);
  if RegGetValueW(HKLM,
    PWideChar(UnicodeString('SOFTWARE\Microsoft\Windows NT\CurrentVersion')),
    PWideChar(UnicodeString('CurrentType')),
    RRF_RT_REG_SZ, nil, @Buf[0], N) = 0 then
    Result := UTF8Encode(UnicodeString(PWideChar(@Buf[0])));
end;

function WinMachine: string;
begin
  { CPython: PROCESSOR_ARCHITEW6432 wins for a 32-bit process on 64-bit }
  Result := GetEnvironmentVariable('PROCESSOR_ARCHITEW6432');
  if Result = '' then
    Result := GetEnvironmentVariable('PROCESSOR_ARCHITECTURE');
end;
{$ENDIF}


function GetUnameField(Field: Integer): string;
{$IFDEF UNIX}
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
{$ELSE}
begin
  Result := '';
  {$IFDEF WINDOWS}
  case Field of
    0: Result := 'Windows';
    1: Result := WinNode;
    2: Result := WinRelease;
    3: Result := WinVersionString;
    4: Result := WinMachine;
  end;
  {$ENDIF}
end;
{$ENDIF}

function UnameMinusP: string;
{$IFDEF WINDOWS}
begin
  { CPython's _Processor.get_win32 }
  Result := GetEnvironmentVariable('PROCESSOR_IDENTIFIER');
end;
{$ELSE}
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
{$ENDIF}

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
  {$IFDEF WINDOWS}
  { CPython on Windows: system-release-version-csd }
  Result := 'Windows-' + WinRelease + '-' + WinVersionString + '-' + WinCsd;
  Exit;
  {$ENDIF}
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
  {$IFDEF WINDOWS}
  Result[0] := WinRelease;
  Result[1] := WinVersionString;
  Result[2] := WinCsd;
  Result[3] := WinPType;
  {$ELSE}
  Result[0] := '';
  Result[1] := '';
  Result[2] := '';
  Result[3] := '';
  {$ENDIF}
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
