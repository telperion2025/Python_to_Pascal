unit Platform;

{ Platform - Pascal port of Python's platform module.

  Translated from CPython Lib/platform.py (v3.12.13), keeping its
  functions, their order and their control flow: _comparable_version,
  libc_ver, _norm_version, _syscmd_ver, win32_is_iot, win32_edition,
  _win32_ver, win32_ver, _mac_ver_xml, mac_ver, java_ver,
  system_alias, _platform, _node, _follow_symlinks, _syscmd_file,
  architecture, _get_machine_win32, _Processor, uname and its
  accessors, _sys_version and the python_* functions, platform,
  _parse_os_release and freedesktop_os_release. The regular
  expressions run on the Re unit (a port of CPython's re).

  Python -> Pascal names: uname() -> PlatformUname, system() ->
  PlatformSystem (likewise Node, Release, Version, Machine,
  Processor), platform() -> PlatformString, architecture() ->
  Architecture, libc_ver() -> LibcVer, win32_ver() -> Win32Ver,
  win32_edition() -> Win32Edition, win32_is_iot() -> Win32IsIot,
  mac_ver() -> MacVerInfo, java_ver() -> JavaVer, system_alias() ->
  SystemAlias, python_version() -> PythonVersion (and the other
  python_* functions), freedesktop_os_release() ->
  FreedesktopOsRelease; the private helpers keep their names in
  PascalCase (_norm_version -> NormVersion, _platform ->
  PlatformJoin, _sys_version -> SysVersionInfo, ...).

  The host: the module reads sys.platform, sys.executable,
  sys.version, sys._git, os.uname, os.confstr, os.environ,
  socket.gethostname, subprocess.check_output, sys.getwindowsversion
  and winreg. Here those are the variables SysPlatform,
  SysExecutable, SysVersion, SysGit*, and the hook variables
  OsUnameHook, ConfstrHook, EnvironHook, GetHostNameHook,
  CheckOutputHook, GetWindowsVersionHook, WinRegQueryHook and
  WmiQueryHook (_wmi.exec_query, from the Wmi unit), whose
  defaults read the real host. Tests replace them, as the goldens
  replace the Python sources. MacPlistPath (the path _mac_ver_xml
  reads) and OsReleaseCandidates are variables for the same reason.
  ClearCaches empties _uname_cache, _platform_cache,
  _sys_version_cache and _os_release_cache.

  Adaptations:
  - _wmi_query gives False for the OSError; the Windows values then come
    from the getwindowsversion/'ver'/registry fallback (RtlGetVersion
    stands for sys.getwindowsversion, platform_version included).
  - Windows has no os.uname, as in CPython, so uname() there takes
    the win32_ver() path.
  - SysVersion defaults to FpcSysVersion, the Free Pascal toolchain
    in sys.version's shape ('<FPC version> (default) [Free Pascal
    <FPC version>]'), which _sys_version parses as CPython's would.
    PythonImplementation returns SysImplementation ('Free Pascal' by
    default) when it is not empty, else the parsed name.
  - uname().processor is resolved on first use and cached in the
    uname cache, as CPython's cached_property; PlatformUname returns
    it resolved (as tuple(uname()) does).
  - None results: Win32Edition returns False for None; FreedesktopOs-
    Release returns a TStringList (insertion order, like the dict).
  - int() parsing covers ASCII digits, signs, whitespace and
    underscores; repr() of strings covers ASCII and Latin-1
    printability.
  - On Windows _follow_symlinks makes the path absolute only.
  - architecture()'s default executable is read at call time
    (CPython binds sys.executable when the module is imported).

  Pascal additions kept from the earlier port (no logic of their
  own): PlatformArchitecture (the pointer-size bits), MacVer (the
  release of MacVerInfo) and Win32Ver (Win32VerInfo as an array). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EPlatformError = class(Exception);
  EPlatformOSError = class(EPlatformError)
  public
    Errno: Integer;      { -1: None }
    constructor CreateErrno(AErrno: Integer; const Msg: string);
  end;
  EPlatformValueError = class(EPlatformError);
  EPlatformIndexError = class(EPlatformError);
  EPlatformKeyError = class(EPlatformError);
  EPlatformAttributeError = class(EPlatformError);

  TUnameResult = record
    System: string;
    Node: string;
    Release: string;
    Version: string;
    Machine: string;
    Processor: string;
  end;

  TOsUname = record
    SysName, NodeName, Release, Version, Machine: string;
  end;

  TWindowsVersion = record
    Major, Minor, Build, ProductType: Integer;
    PlatformVersion: array[0..2] of Integer;
    ServicePackMajor: Integer;
  end;

  TWinRegResult = (wrNoModule, wrOSError, wrOK);

  TArchitecture = record
    Bits, Linkage: string;
  end;

  TMacVer = record
    Release: string;
    VersionInfo: array[0..2] of string;
    Machine: string;
  end;

  TJavaVer = record
    Release, Vendor: string;
    VMInfo: array[0..2] of string;
    OSInfo: array[0..2] of string;
  end;

  TWin32Ver = record
    Release, Version, Csd, PType: string;
  end;

  TSysVersion = record
    Name, Version, Branch, Revision, BuildNo, BuildDate,
      Compiler: string;
  end;

  { _comparable_version items: (stage, int or str) pairs }
  TCVItem = record
    Stage: Integer;
    IsInt: Boolean;
    Value: string;   { the int's decimal digits, or the string }
  end;
  TComparableVersion = array of TCVItem;

  TOsUnameFunc = function(out U: TOsUname): Boolean;
  TConfstrFunc = function(out Value: string): Boolean;
  TEnvironFunc = function(const Name: string; out Value: string): Boolean;
  TGetHostNameFunc = function(out Name: string): Boolean;
  { subprocess.check_output: Args is the argv, or the one command line
    when Shell; False stands for OSError/CalledProcessError. Output is
    the raw bytes. }
  TCheckOutputFunc = function(const Args: array of string; Shell: Boolean;
    out Output: string): Boolean;
  TGetWindowsVersionFunc = function(out V: TWindowsVersion): Boolean;
  { winreg.QueryValueEx under HKLM\SOFTWARE\Microsoft\Windows NT\
    CurrentVersion }
  { _wmi.exec_query(Query); False: OSError, or no _wmi at all }
  TWmiQueryFunc = function(const Query: string; out Data: string): Boolean;
  TWinRegQueryFunc = function(const ValueName: string;
    out Value: string): TWinRegResult;

const
  { the default SysVersion: the Free Pascal toolchain in sys.version's
    shape }
  FpcSysVersion = {$I %FPCVERSION%} + ' (default) [Free Pascal ' +
    {$I %FPCVERSION%} + ']';

var
  SysImplementation: string;
  SysPlatform: string;
  SysExecutable: string;
  SysVersion: string;
  SysHasGit: Boolean;
  SysGitBranch, SysGitRevision: string;
  MacPlistPath: string;
  OsReleaseCandidates: TStringArray;

  OsUnameHook: TOsUnameFunc;
  ConfstrHook: TConfstrFunc;
  EnvironHook: TEnvironFunc;
  GetHostNameHook: TGetHostNameFunc;
  CheckOutputHook: TCheckOutputFunc;
  GetWindowsVersionHook: TGetWindowsVersionFunc;
  WinRegQueryHook: TWinRegQueryFunc;
  WmiQueryHook: TWmiQueryFunc;

function ComparableVersion(const Version: string): TComparableVersion;
{ -1, 0, 1 as Python compares the two lists }
function CompareComparableVersion(const A, B: TComparableVersion): Integer;
function ComparableVersionRepr(const V: TComparableVersion): string;
function LibcVer: TStringArray; overload;
function LibcVer(const Executable: string; const Lib: string = '';
  const Version: string = ''; ChunkSize: Integer = 16384): TStringArray;
  overload;
function NormVersion(const Version: string; const Build: string = ''): string;
procedure SyscmdVer(var System, Release, Version: string); overload;
procedure SyscmdVer(var System, Release, Version: string;
  const SupportedPlatforms: array of string); overload;
function Win32IsIot: Boolean;
function Win32Edition(out Edition: string): Boolean;
function Win32VerInfo(const Release: string = ''; const Version: string = '';
  const Csd: string = ''; const PType: string = ''): TWin32Ver;
function Win32Ver: TStringArray;
function MacVerInfo(const Release: string = '';
  const V0: string = ''; const V1: string = ''; const V2: string = '';
  const Machine: string = ''): TMacVer;
function MacVer: string;
function JavaVer(const Release, Vendor: string;
  const VMInfo, OSInfo: array of string): TJavaVer;
procedure SystemAlias(var System, Release, Version: string);
function PlatformJoin(const Args: array of string): string;
function FollowSymlinks(const FilePath: string): string;
function SyscmdFile(const Target: string; const Default: string = ''): string;
function Architecture: TArchitecture; overload;
function Architecture(const Executable: string; const Bits: string = '';
  const Linkage: string = ''): TArchitecture; overload;
function PlatformUname: TUnameResult;
function PlatformSystem: string;
function PlatformNode: string;
function PlatformRelease: string;
function PlatformVersion: string;
function PlatformMachine: string;
function PlatformProcessor: string;
function PlatformArchitecture: string;
function SysVersionInfo: TSysVersion; overload;
function SysVersionInfo(const AVersion: string): TSysVersion; overload;
function PythonImplementation: string;
function PythonVersion: string;
function PythonVersionTuple: TStringArray;
function PythonBranch: string;
function PythonRevision: string;
function PythonBuild: TStringArray;
function PythonCompiler: string;
function PlatformString(Aliased: Boolean = False;
  Terse: Boolean = False): string;
{ caller frees }
function ParseOsRelease(const Lines: array of string): TStringList;
function FreedesktopOsRelease: TStringList;
procedure ClearCaches;

{ Python helpers the unit uses (also for callers' messages) }
function PyStrRepr(const S: string): string;
function PyStrip(const S: string): string;
function PyIntStr(const S: string; out Digits: string): Boolean;

implementation

uses
  Math, Re, PlistLib, OsPath
  {$IFDEF UNIX}, BaseUnix, UnixType, Unix{$ENDIF}
  {$IFDEF WINDOWS}, PyErrors, Wmi{$ENDIF}, Process;

constructor EPlatformOSError.CreateErrno(AErrno: Integer; const Msg: string);
begin
  { below 0 means that there was no error of the system }
  if AErrno < 0 then
    inherited Create('[Errno None] ' + Msg)
  else
    inherited Create(Format('[Errno %d] %s', [AErrno, Msg]));
  Errno := AErrno;
end;

{ UTF-8 bytes of one code point, built by hand so the result stays
  byte-exact on hosts whose default code page is not UTF-8 (Windows) }
function CPToUTF8(CP: Cardinal): string;
begin
  if CP < $80 then
    Result := Chr(CP)
  else if CP < $800 then
    Result := Chr($C0 or (CP shr 6)) + Chr($80 or (CP and $3F))
  else if CP < $10000 then
    Result := Chr($E0 or (CP shr 12)) + Chr($80 or ((CP shr 6) and $3F)) +
      Chr($80 or (CP and $3F))
  else
    Result := Chr($F0 or (CP shr 18)) + Chr($80 or ((CP shr 12) and $3F)) +
      Chr($80 or ((CP shr 6) and $3F)) + Chr($80 or (CP and $3F));
end;

{ ---- Python string helpers ---- }

function DecodeCP(const S: string; var I: Integer): Integer;
var
  B: Byte;
  N, K: Integer;
begin
  B := Ord(S[I]);
  if B < $80 then
  begin
    Inc(I);
    Exit(B);
  end;
  { the first byte tells how many follow }
  if B >= $F0 then begin Result := B and 7; N := 3; end
  else if B >= $E0 then begin Result := B and 15; N := 2; end
  else if B >= $C0 then begin Result := B and 31; N := 1; end
  else
  begin
    { no first byte, so take it as it is }
    Inc(I);
    Exit(B);
  end;
  Inc(I);
  for K := 1 to N do
  begin
    { the character is cut off, so give what is there }
    if (I > Length(S)) or ((Ord(S[I]) and $C0) <> $80) then
      Exit;
    Result := (Result shl 6) or (Ord(S[I]) and $3F);
    Inc(I);
  end;
end;

function IsPySpace(CP: Integer): Boolean;
begin
  { all that Python calls a blank }
  case CP of
    9..13, $1C..$20, $85, $A0, $1680, $2000..$200A, $2028, $2029, $202F,
    $205F, $3000:
      Result := True;
  else
    Result := False;
  end;
end;

function PyStrip(const S: string): string;
var
  I, P, Start, Stop: Integer;
begin
  Start := 0;
  Stop := 0;
  I := 1;
  while I <= Length(S) do
  begin
    P := I;
    if not IsPySpace(DecodeCP(S, I)) then
    begin
      { the first character that is no blank }
      if Start = 0 then
        Start := P;
      Stop := I;   { just past this code point }
    end;
  end;
  if Start = 0 then
    Exit('');
  Result := Copy(S, Start, Stop - Start);
end;

function PyStrRepr(const S: string): string;
var
  Q: Char;
  I, CP: Integer;
  Body: string;
begin
  { as Python picks them }
  if (Pos('''', S) > 0) and (Pos('"', S) = 0) then
    Q := '"'
  else
    Q := '''';
  Body := '';
  I := 1;
  while I <= Length(S) do
  begin
    CP := DecodeCP(S, I);
    case CP of
      Ord('\'): Body := Body + '\\';
      9: Body := Body + '\t';
      10: Body := Body + '\n';
      13: Body := Body + '\r';
      0..8, 11, 12, 14..31, 127..160, 173:
        Body := Body + '\x' + LowerCase(IntToHex(CP, 2));
    else
      if CP = Ord(Q) then
        Body := Body + '\' + Q
      else if CP < $80 then
        Body := Body + Chr(CP)
      else
        Body := Body + CPToUTF8(CP);
    end;
  end;
  Result := Q + Body + Q;
end;

{ int(S) as Python parses a str: decimal digits with an optional sign,
  surrounding whitespace and single underscores between digits.
  Digits gets the normalised value. }
function PyIntStr(const S: string; out Digits: string): Boolean;
var
  T: string;
  I: Integer;
  Neg, PrevDigit: Boolean;
begin
  Digits := '';
  { blanks at both ends are fine }
  T := PyStrip(S);
  Neg := False;
  I := 1;
  if (T <> '') and (T[1] in ['+', '-']) then
  begin
    Neg := T[1] = '-';
    I := 2;
  end;
  if I > Length(T) then
    Exit(False);
  PrevDigit := False;
  while I <= Length(T) do
  begin
    if T[I] in ['0'..'9'] then
    begin
      Digits := Digits + T[I];
      PrevDigit := True;
    end
    { one line between two digits is fine }
    else if (T[I] = '_') and PrevDigit and (I < Length(T)) and
      (T[I + 1] in ['0'..'9']) then
      PrevDigit := False
    else
      Exit(False);
    Inc(I);
  end;
  { no zeros in front, so that texts can be compared }
  while (Length(Digits) > 1) and (Digits[1] = '0') do
    Delete(Digits, 1, 1);
  if Neg and (Digits <> '0') then
    Digits := '-' + Digits;
  Result := True;
end;

function PyInt(const S: string): string;
begin
  if not PyIntStr(S, Result) then
    raise EPlatformValueError.Create(
      'invalid literal for int() with base 10: ' + PyStrRepr(S));
end;

function PyIntVal(const S: string): Int64;
begin
  Result := StrToInt64(PyInt(S));
end;

{ str.split(sep) }
function SplitOn(const S: string; Sep: Char): TStringArray;
var
  I, Start, N: Integer;
begin
  Result := nil;
  N := 0;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    { one step behind the end, for the last part }
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, N + 1);
      Result[N] := Copy(S, Start, I - Start);
      Inc(N);
      Start := I + 1;
    end;
end;

function JoinStr(const A: array of string; const Sep: string;
  Count: Integer = MaxInt): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I >= Count then
      Break;
    if I > 0 then
      Result := Result + Sep;
    Result := Result + A[I];
  end;
end;

function InList(const S: string; const A: array of string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(A) do
    if A[I] = S then
      Exit(True);
  Result := False;
end;

function Latin1ToUTF8(const B: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(B) do
    if Ord(B[I]) < $80 then
      Result := Result + B[I]
    else
      Result := Result + CPToUTF8(Ord(B[I]));
end;

{ ---- host defaults ---- }

{$IFDEF UNIX}
function DefaultOsUname(out U: TOsUname): Boolean;
var
  N: TUtsName;
begin
  U := Default(TOsUname);
  if FpUname(N) <> 0 then
    Exit(False);
  U.SysName := StrPas(N.SysName);
  U.NodeName := StrPas(N.NodeName);
  U.Release := StrPas(N.Release);
  U.Version := StrPas(N.Version);
  U.Machine := StrPas(N.Machine);
  Result := True;
end;
{$ELSE}
function DefaultOsUname(out U: TOsUname): Boolean;
begin
  { no os.uname on Windows }
  U := Default(TOsUname);
  Result := False;
end;
{$ENDIF}

{$IFDEF LINUX}
function libc_confstr(Name: LongInt; Buf: PChar; Len: size_t): size_t;
  cdecl; external 'c' name 'confstr';

function DefaultConfstr(out Value: string): Boolean;
const
  CS_GNU_LIBC_VERSION = 2;
var
  Buf: array[0..255] of Char;
  N: size_t;
begin
  Value := '';
  { also a text if the call writes nothing }
  Buf[0] := #0;
  N := libc_confstr(CS_GNU_LIBC_VERSION, @Buf[0], SizeOf(Buf));
  { 0 is an error }
  if N = 0 then
    Exit(False);
  Value := StrPas(@Buf[0]);
  Result := True;
end;
{$ELSE}
function DefaultConfstr(out Value: string): Boolean;
begin
  Value := '';
  Result := False;
end;
{$ENDIF}

function DefaultWmiQuery(const Query: string; out Data: string): Boolean;
begin
  Data := '';
  {$IFDEF WINDOWS}
  try
    Data := Wmi.ExecQuery(Query);
    Result := True;
  except
    on EPyOSError do
      Result := False;
  end;
  {$ELSE}
  Result := Query = #0;
  {$ENDIF}
end;

function DefaultEnviron(const Name: string; out Value: string): Boolean;
begin
  { an empty value counts as not there }
  Value := SysUtils.GetEnvironmentVariable(Name);
  Result := Value <> '';
end;

{$IFDEF WINDOWS}
const
  ComputerNameDnsHostname = 1;
  RRF_RT_REG_SZ = 2;

type
  TOSVersionInfoExW = record
    dwOSVersionInfoSize, dwMajorVersion, dwMinorVersion,
    dwBuildNumber, dwPlatformId: Cardinal;
    szCSDVersion: array[0..127] of WideChar;
    wServicePackMajor, wServicePackMinor, wSuiteMask: Word;
    wProductType, wReserved: Byte;
  end;

{ RtlGetVersion reports the real version (GetVersionEx is shimmed by
  the application manifest). }
function RtlGetVersion(var Info: TOSVersionInfoExW): LongInt;
  stdcall; external 'ntdll.dll' name 'RtlGetVersion';
function GetComputerNameExW(NameType: Integer; Buf: PWideChar;
  var Size: Cardinal): LongBool;
  stdcall; external 'kernel32.dll' name 'GetComputerNameExW';
function RegGetValueW(Key: PtrUInt; SubKey, Value: PWideChar;
  Flags: Cardinal; ValueType: Pointer; Data: Pointer;
  var Size: Cardinal): LongInt;
  stdcall; external 'advapi32.dll' name 'RegGetValueW';

function DefaultGetHostName(out Name: string): Boolean;
var
  Buf: array[0..255] of WideChar;
  N: Cardinal;
begin
  N := Length(Buf);
  Result := GetComputerNameExW(ComputerNameDnsHostname, @Buf[0], N);
  if Result then
    Name := UTF8Encode(UnicodeString(PWideChar(@Buf[0])))
  else
    Name := '';
end;

function DefaultGetWindowsVersion(out V: TWindowsVersion): Boolean;
var
  I: TOSVersionInfoExW;
begin
  V := Default(TWindowsVersion);
  I := Default(TOSVersionInfoExW);
  I.dwOSVersionInfoSize := SizeOf(I);
  { 0 means that it worked }
  if RtlGetVersion(I) <> 0 then
    Exit(False);
  V.Major := I.dwMajorVersion;
  V.Minor := I.dwMinorVersion;
  V.Build := I.dwBuildNumber;
  V.ProductType := I.wProductType;
  V.PlatformVersion[0] := I.dwMajorVersion;
  V.PlatformVersion[1] := I.dwMinorVersion;
  V.PlatformVersion[2] := I.dwBuildNumber;
  V.ServicePackMajor := I.wServicePackMajor;
  Result := True;
end;

function DefaultWinRegQuery(const ValueName: string;
  out Value: string): TWinRegResult;
const
  HKLM = PtrUInt(PtrInt(LongInt($80000002)));
var
  Buf: array[0..255] of WideChar;
  N: Cardinal;
begin
  Value := '';
  N := SizeOf(Buf);
  { also gives an error if the value is no text }
  if RegGetValueW(HKLM,
    PWideChar(UnicodeString('SOFTWARE\Microsoft\Windows NT\CurrentVersion')),
    PWideChar(UnicodeString(ValueName)), RRF_RT_REG_SZ, nil, @Buf[0],
    N) <> 0 then
    Exit(wrOSError);
  Value := UTF8Encode(UnicodeString(PWideChar(@Buf[0])));
  Result := wrOK;
end;
{$ELSE}
function DefaultGetHostName(out Name: string): Boolean;
{$IFDEF UNIX}
var
  N: TUtsName;
{$ENDIF}
begin
  Name := '';
  {$IFDEF UNIX}
  if FpUname(N) <> 0 then
    Exit(False);
  Name := StrPas(N.NodeName);
  Result := True;
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

function DefaultGetWindowsVersion(out V: TWindowsVersion): Boolean;
begin
  { no sys.getwindowsversion off Windows }
  V := Default(TWindowsVersion);
  Result := False;
end;

function DefaultWinRegQuery(const ValueName: string;
  out Value: string): TWinRegResult;
begin
  { no winreg module off Windows }
  Value := '';
  Result := wrNoModule;
end;
{$ENDIF}

function DefaultCheckOutput(const Args: array of string; Shell: Boolean;
  out Output: string): Boolean;
var
  P: TProcess;
  I: Integer;
  Buf: array[0..4095] of Char;
  N: LongInt;
  Chunk: string;
begin
  Output := '';
  P := TProcess.Create(nil);
  try
    { let the shell take the command apart }
    if Shell then
    begin
      {$IFDEF WINDOWS}
      P.Executable := SysUtils.GetEnvironmentVariable('COMSPEC');
      if P.Executable = '' then
        P.Executable := 'cmd.exe';
      P.Parameters.Add('/c');
      {$ELSE}
      P.Executable := '/bin/sh';
      P.Parameters.Add('-c');
      {$ENDIF}
      P.Parameters.Add(Args[0]);
    end
    else
    begin
      P.Executable := Args[0];
      for I := 1 to High(Args) do
        P.Parameters.Add(Args[I]);
      if Args[0] = 'file' then
      begin
        { _syscmd_file: env = dict(os.environ, LC_ALL='C') }
        for I := 1 to GetEnvironmentVariableCount do
          if Pos('LC_ALL=', GetEnvironmentString(I)) <> 1 then
            P.Environment.Add(GetEnvironmentString(I));
        P.Environment.Add('LC_ALL=C');
      end;
    end;
    P.Options := [poUsePipes, poStderrToOutPut, poNoConsole];
    try
      { raises an error if there is no such program }
      P.Execute;
    except
      Exit(False);
    end;
    { stderr goes to DEVNULL in CPython; it is merged here and the
      exit status decides }
    repeat
      { read until the program closes its end }
      N := P.Output.Read(Buf[0], SizeOf(Buf));
      if N > 0 then
      begin
        SetString(Chunk, PChar(@Buf[0]), N);
        Output := Output + Chunk;
      end;
    until N <= 0;
    P.WaitOnExit;
    Result := P.ExitStatus = 0;
    if not Result then
      Output := '';
  finally
    P.Free;
  end;
end;

{ ---- Globals & Constants ---- }

type
  TStageRec = record
    Name: string;
    Stage: Integer;
  end;

const
  VerStages: array[0..10] of TStageRec = (
    (Name: 'dev'; Stage: 10),
    (Name: 'alpha'; Stage: 20), (Name: 'a'; Stage: 20),
    (Name: 'beta'; Stage: 30), (Name: 'b'; Stage: 30),
    (Name: 'c'; Stage: 40),
    (Name: 'RC'; Stage: 50), (Name: 'rc'; Stage: 50),
    (Name: 'pl'; Stage: 200), (Name: 'p'; Stage: 200),
    (Name: ''; Stage: 0));

function ComparableVersion(const Version: string): TComparableVersion;
var
  Parts: TStringArray;
  V, Digits: string;
  I, K, N: Integer;
  Item: TCVItem;
begin
  Result := nil;
  N := 0;
  { the parts in the brackets are given back too }
  Parts := ReSplit('([0-9]+|[._+-])', Version);
  for I := 0 to High(Parts) do
  begin
    V := Parts[I];
    if Pos(V, '._+-') > 0 then   { v in '._+-' (substring test) }
      Continue;
    if V = '' then
      Continue;
    Item := Default(TCVItem);
    if PyIntStr(V, Digits) then
    begin
      Item.IsInt := True;
      Item.Value := Digits;
      { a number comes after the letters of a test version }
      Item.Stage := 100;
    end
    else
    begin
      Item.Value := V;
      { 0 for words that are not known }
      Item.Stage := 0;
      for K := 0 to High(VerStages) - 1 do
        if VerStages[K].Name = V then
          Item.Stage := VerStages[K].Stage;
    end;
    SetLength(Result, N + 1);
    Result[N] := Item;
    Inc(N);
  end;
end;

function CompareIntStr(const A, B: string): Integer;
var
  NA, NB: Boolean;
  X, Y: string;
begin
  NA := (A <> '') and (A[1] = '-');
  NB := (B <> '') and (B[1] = '-');
  { a negative number is always smaller }
  if NA <> NB then
    if NA then Exit(-1) else Exit(1);
  X := A;
  Y := B;
  { both negative: the larger one without its sign is smaller }
  if NA then
  begin
    X := Copy(B, 2, MaxInt);
    Y := Copy(A, 2, MaxInt);
  end;
  { both without zeros in front, so the longer one is larger }
  if Length(X) <> Length(Y) then
    if Length(X) < Length(Y) then Exit(-1) else Exit(1);
  if X < Y then Exit(-1);
  if X > Y then Exit(1);
  Result := 0;
end;

function CompareComparableVersion(const A, B: TComparableVersion): Integer;
var
  I, C: Integer;
begin
  { [t0, v0, t1, v1, ...] compared element by element }
  for I := 0 to Min(High(A), High(B)) do
  begin
    { the stage counts before the value }
    if A[I].Stage <> B[I].Stage then
      if A[I].Stage < B[I].Stage then Exit(-1) else Exit(1);
    if A[I].IsInt then
      C := CompareIntStr(A[I].Value, B[I].Value)
    else if A[I].Value < B[I].Value then
      C := -1
    else if A[I].Value > B[I].Value then
      C := 1
    else
      C := 0;
    if C <> 0 then
      Exit(C);
  end;
  { all is equal so far: the longer one is larger }
  if Length(A) < Length(B) then Exit(-1);
  if Length(A) > Length(B) then Exit(1);
  Result := 0;
end;

function ComparableVersionRepr(const V: TComparableVersion): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(V) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + IntToStr(V[I].Stage) + ', ';
    if V[I].IsInt then
      Result := Result + V[I].Value
    else
      Result := Result + PyStrRepr(V[I].Value);
  end;
  Result := Result + ']';
end;

{ ---- Platform specific APIs ---- }

function BytesToCPString(const B: string): string;
begin
  { latin-1 decode, so code point positions are byte offsets }
  Result := Latin1ToUTF8(B);
end;

{$IFDEF UNIX}
function libc_realpath(Path: PChar; Resolved: PChar): PChar; cdecl;
  external 'c' name 'realpath';
{$ENDIF}

function RealPath(const P: string): string;
{$IFDEF UNIX}
var
  Buf: array[0..4095] of Char;
  R: PChar;
begin
  R := libc_realpath(PChar(P), @Buf[0]);
  { no such file, for example }
  if R = nil then
    Result := ExpandFileName(P)
  else
    Result := StrPas(R);
end;
{$ELSE}
begin
  Result := ExpandFileName(P);
end;
{$ENDIF}

function LibcVer: TStringArray;
begin
  Result := LibcVer('', '', '', 16384);
end;

function LibcVer(const Executable: string; const Lib: string;
  const Version: string; ChunkSize: Integer): TStringArray;
var
  Exe, Ver, L, V: string;
  Pat: TRePattern;
  M: TReMatch;
  FS: TFileStream;
  Binary, Chunk: string;
  P, Start: Integer;
  LibcInit, Glibc, GlibcVersion, So, Threads, SoVersion: string;

  function ReadChunk: string;
  var
    N: LongInt;
  begin
    Result := '';
    if ChunkSize <= 0 then
      Exit('');
    SetLength(Result, ChunkSize);
    { can be less at the end of the file }
    N := FS.Read(Result[1], ChunkSize);
    SetLength(Result, N);
  end;

  function V_(const S: string): TComparableVersion;
  begin
    Result := ComparableVersion(S);
  end;

  function HasM: Boolean;
  begin
    Result := M <> nil;
  end;

begin
  L := Lib;
  V := Version;
  Exe := Executable;
  { none given, so ask the system about this program }
  if Exe = '' then
  begin
    if ConfstrHook(Ver) then
    begin
      { parse 'glibc 2.28' as ('glibc', '2.28') }
      Ver := PyStrip(Ver);
      P := 1;
      while (P <= Length(Ver)) and not IsPySpace(Ord(Ver[P])) do
        Inc(P);
      if P <= Length(Ver) then
      begin
        Result := nil;
        SetLength(Result, 2);
        Result[0] := Copy(Ver, 1, P - 1);
        Result[1] := PyStrip(Copy(Ver, P, MaxInt));
        Exit;
      end;
    end;
    Exe := SysExecutable;
    { nobody knows the program, so give the defaults back }
    if Exe = '' then
    begin
      Result := nil;
      SetLength(Result, 2);
      Result[0] := L;
      Result[1] := V;
      Exit;
    end;
  end;

  Pat := ReCompile('(__libc_init)|(GLIBC_([0-9.]+))|' +
    '(libc(_\w+)?\.so(?:\.(\d[0-9.]*))?)', RE_ASCII);
  M := nil;
  try
    { follow links, as the file itself is needed }
    Exe := RealPath(Exe);
    FS := TFileStream.Create(Exe, fmOpenRead or fmShareDenyNone);
    try
      Binary := ReadChunk;
      P := 0;
      while P < Length(Binary) do
      begin
        FreeAndNil(M);
        { a quick test, as the search is slow }
        if (Pos('libc', Binary) > 0) or (Pos('GLIBC', Binary) > 0) then
          M := Pat.Search(BytesToCPString(Binary), P)
        else
          M := nil;
        { the match can go on in the next part of the file }
        if (not HasM) or (M.EndOf(0) = Length(Binary)) then
        begin
          Chunk := ReadChunk;
          if Chunk <> '' then
          begin
            { keep the last 1000 bytes, as a text can lie across the border }
            Start := Length(Binary) - 1000;
            if P > Start then
              Start := P;
            { from here on the places count from the new start }
            Binary := Copy(Binary, Start + 1, MaxInt) + Chunk;
            P := 0;
            Continue;
          end;
          if not HasM then
            Break;
        end;
        LibcInit := M.Group(1);
        Glibc := M.Group(2);
        GlibcVersion := M.Group(3);
        So := M.Group(4);
        Threads := M.Group(5);
        SoVersion := M.Group(6);
        { the C library of other systems }
        if (LibcInit <> '') and (L = '') then
          L := 'libc'
        else if Glibc <> '' then
        begin
          { the first one of this kind replaces what was found before }
          if L <> 'glibc' then
          begin
            L := 'glibc';
            V := GlibcVersion;
          end
          { the highest version that is needed }
          else if CompareComparableVersion(V_(GlibcVersion), V_(V)) > 0 then
            V := GlibcVersion;
        end
        else if So <> '' then
        begin
          { once it is glibc, other names do not count }
          if L <> 'glibc' then
          begin
            L := 'libc';
            if (SoVersion <> '') and ((V = '') or
              (CompareComparableVersion(V_(SoVersion), V_(V)) > 0)) then
              V := SoVersion;
            if (Threads <> '') and
              { add it only once }
              (Copy(V, Length(V) - Length(Threads) + 1, MaxInt) <> Threads)
            then
              V := V + Threads;
          end;
        end;
        P := M.EndOf(0);
      end;
    finally
      FS.Free;
    end;
  finally
    M.Free;   { the pattern belongs to Re's cache }
  end;
  Result := nil;
  SetLength(Result, 2);
  Result[0] := L;
  Result[1] := V;
end;

function NormVersion(const Version: string; const Build: string): string;
var
  L, Strings: TStringArray;
  I: Integer;
  D: string;
  Ok: Boolean;
begin
  L := SplitOn(Version, '.');
  if Build <> '' then
  begin
    { the build number comes as one more part }
    SetLength(L, Length(L) + 1);
    L[High(L)] := Build;
  end;
  Strings := nil;
  SetLength(Strings, Length(L));
  Ok := True;
  for I := 0 to High(L) do
    if PyIntStr(L[I], D) then
      Strings[I] := D
    else
    begin
      Ok := False;
      Break;
    end;
  { one part is no number, so take all as they were }
  if not Ok then
    Strings := L;
  { only the first three parts }
  Result := JoinStr(Strings, '.', 3);
end;

procedure SyscmdVer(var System, Release, Version: string);
begin
  SyscmdVer(System, Release, Version, ['win32', 'win16', 'dos']);
end;

procedure SyscmdVer(var System, Release, Version: string;
  const SupportedPlatforms: array of string);
const
  Cmds: array[0..2] of string = ('ver', 'command /c ver', 'cmd /c ver');
var
  Info: string;
  I: Integer;
  Found: Boolean;
  M: TReMatch;
begin
  if not InList(SysPlatform, SupportedPlatforms) then
    Exit;
  { Try some common cmd strings }
  Found := False;
  { the first command that works }
  for I := 0 to High(Cmds) do
    if CheckOutputHook([Cmds[I]], True, Info) then
    begin
      Found := True;
      Break;
    end;
  if not Found then
    Exit;
  { Parse the output }
  Info := PyStrip(Info);
  M := ReMatch('(?:([\w ]+) ([\w.]+) .*\[.* ([\d.]+)\])', Info);
  if M <> nil then
    try
      System := M.Group(1);
      Release := M.Group(2);
      Version := M.Group(3);
      { Strip trailing dots from version and release }
      if Release[Length(Release)] = '.' then
        SetLength(Release, Length(Release) - 1);
      if Version[Length(Version)] = '.' then
        SetLength(Version, Length(Version) - 1);
      { Normalize the version and build strings }
      Version := NormVersion(Version);
    finally
      M.Free;
    end;
end;

{ _wmi_query; False for an OSError }
function WmiQuery(const Table: string; const Keys: array of string;
  out Values: TStringArray): Boolean;
var
  Query, Data: string;
  Items: TStringArray;
  I, J, P: Integer;
  Found: Boolean;
begin
  Values := nil;
  Query := 'SELECT ';
  for I := 0 to High(Keys) do
  begin
    if I > 0 then
      Query := Query + ',';
    Query := Query + Keys[I];
  end;
  if Table = 'OS' then
    Query := Query + ' FROM Win32_OperatingSystem'
  else
    Query := Query + ' FROM Win32_Processor';
  Result := WmiQueryHook(Query, Data);
  if not Result then
    Exit;
  Items := SplitOn(Data, #0);
  SetLength(Values, Length(Keys));
  for I := 0 to High(Keys) do
  begin
    Found := False;
    { as in a dict, the last one of the same name counts }
    for J := High(Items) downto 0 do
    begin
      P := Pos('=', Items[J] + '=');
      if Copy(Items[J], 1, P - 1) = Keys[I] then
      begin
        Values[I] := Copy(Items[J], P + 1, MaxInt);
        Found := True;
        Break;
      end;
    end;
    if not Found then
      raise EPlatformKeyError.Create(PyStrRepr(Keys[I]));
  end;
end;

type
  TRelease = record
    V: array[0..2] of Integer;
    Name: string;
  end;

const
  WIN32_CLIENT_RELEASES: array[0..10] of TRelease = (
    (V: (10, 1, 0); Name: 'post11'),
    (V: (10, 0, 22000); Name: '11'),
    (V: (6, 4, 0); Name: '10'),
    (V: (6, 3, 0); Name: '8.1'),
    (V: (6, 2, 0); Name: '8'),
    (V: (6, 1, 0); Name: '7'),
    (V: (6, 0, 0); Name: 'Vista'),
    (V: (5, 2, 3790); Name: 'XP64'),
    (V: (5, 2, 0); Name: 'XPMedia'),
    (V: (5, 1, 0); Name: 'XP'),
    (V: (5, 0, 0); Name: '2000'));

  WIN32_SERVER_RELEASES: array[0..10] of TRelease = (
    (V: (10, 1, 0); Name: 'post2025Server'),
    (V: (10, 0, 26100); Name: '2025Server'),
    (V: (10, 0, 20348); Name: '2022Server'),
    (V: (10, 0, 17763); Name: '2019Server'),
    (V: (6, 4, 0); Name: '2016Server'),
    (V: (6, 3, 0); Name: '2012ServerR2'),
    (V: (6, 2, 0); Name: '2012Server'),
    (V: (6, 1, 0); Name: '2008ServerR2'),
    (V: (6, 0, 0); Name: '2008Server'),
    (V: (5, 2, 0); Name: '2003Server'),
    (V: (5, 0, 0); Name: '2000Server'));

function Win32IsIot: Boolean;
var
  E: string;
begin
  if not Win32Edition(E) then
    Exit(False);
  Result := InList(E, ['IoTUAP', 'NanoServer', 'WindowsCoreHeadless',
    'IoTEdgeOS']);
end;

function Win32Edition(out Edition: string): Boolean;
begin
  { from the registry }
  Result := WinRegQueryHook('EditionId', Edition) = wrOK;
  if not Result then
    Edition := '';
end;

procedure Win32VerInner(var Version, Csd, PType: string;
  out IsClient: Boolean);
var
  WinVer: TWindowsVersion;
  Parts: TStringArray;
  S, R, Rel, Ver: string;
  Major, Minor, Build: Int64;
  Ok: Boolean;
begin
  { try WMI first, as this is the canonical source of data }
  if WmiQuery('OS', ['Version', 'ProductType', 'BuildType',
    'ServicePackMajorVersion', 'ServicePackMinorVersion'], Parts) then
  begin
    IsClient := PyIntVal(Parts[1]) = 1;
    Csd := 'SP' + Parts[3];
    if (Parts[4] <> '') and (Parts[4] <> '0') then
      Csd := Csd + '.' + Parts[4];
    Version := Parts[0];
    PType := Parts[2];
    Exit;
  end;
  { fall back to getwindowsversion and "ver" }
  { not on Windows }
  if not GetWindowsVersionHook(WinVer) then
  begin
    IsClient := True;
    Exit;
  end;
  { 1 stands for a workstation }
  IsClient := WinVer.ProductType = 1;
  S := '';
  Rel := '';
  Ver := '';
  { this shows the version without the compatibility mode }
  SyscmdVer(S, Rel, Ver);
  Version := Ver;
  Parts := SplitOn(Version, '.');
  Ok := Length(Parts) = 3;
  Major := 0;
  Minor := 0;
  Build := 0;
  if Ok then
  try
    Major := PyIntVal(Parts[0]);
    Minor := PyIntVal(Parts[1]);
    Build := PyIntVal(Parts[2]);
  except
    on EPlatformValueError do
      Ok := False;
  end;
  { no useful output, so use the numbers of the system }
  if not Ok then
  begin
    Major := WinVer.PlatformVersion[0];
    Minor := WinVer.PlatformVersion[1];
    Build := WinVer.PlatformVersion[2];
    Version := Format('%d.%d.%d', [Major, Minor, Build]);
  end;
  { getwindowsversion() reflects the compatibility mode, so the
    service pack value is only valid if the versions match }
  if (WinVer.Major = Major) and (WinVer.Minor = Minor) then
    Csd := 'SP' + IntToStr(WinVer.ServicePackMajor);
  if WinRegQueryHook('CurrentType', R) = wrOK then
    PType := R;
end;

function Win32VerInfo(const Release, Version, Csd, PType: string): TWin32Ver;
var
  IsClient: Boolean;
  Parts: TStringArray;
  IntVersion: array of Int64;
  I, K: Integer;
  Releases: array of TRelease;

  function LessEq(const V: array of Integer): Boolean;
  var
    J: Integer;
  begin
    { tuple v <= intversion }
    for J := 0 to Min(2, High(IntVersion)) do
      { the first part that differs decides }
      if V[J] <> IntVersion[J] then
        Exit(V[J] < IntVersion[J]);
    { all is equal: the shorter one is smaller }
    Result := 3 <= Length(IntVersion);
  end;

begin
  Result.Release := Release;
  Result.Version := Version;
  Result.Csd := Csd;
  Result.PType := PType;
  Win32VerInner(Result.Version, Result.Csd, Result.PType, IsClient);
  if Result.Version <> '' then
  begin
    Parts := SplitOn(Result.Version, '.');
    IntVersion := nil;
    SetLength(IntVersion, Length(Parts));
    for I := 0 to High(Parts) do
      IntVersion[I] := PyIntVal(Parts[I]);
    Releases := nil;
    { clients and servers have different names }
    if IsClient then
    begin
      SetLength(Releases, Length(WIN32_CLIENT_RELEASES));
      for K := 0 to High(WIN32_CLIENT_RELEASES) do
        Releases[K] := WIN32_CLIENT_RELEASES[K];
    end
    else
    begin
      SetLength(Releases, Length(WIN32_SERVER_RELEASES));
      for K := 0 to High(WIN32_SERVER_RELEASES) do
        Releases[K] := WIN32_SERVER_RELEASES[K];
    end;
    for K := 0 to High(Releases) do
      { from new to old, so the first one that is not newer }
      if LessEq(Releases[K].V) then
      begin
        Result.Release := Releases[K].Name;
        Break;
      end;
  end;
end;

function Win32Ver: TStringArray;
var
  W: TWin32Ver;
begin
  W := Win32VerInfo;
  Result := nil;
  SetLength(Result, 4);
  Result[0] := W.Release;
  Result[1] := W.Version;
  Result[2] := W.Csd;
  Result[3] := W.PType;
end;

function MacVerXml(out Info: TMacVer): Boolean;
var
  Pl, Val: TPlistValue;
  U: TOsUname;
begin
  Info := Default(TMacVer);
  { only a Mac has it }
  if not FileExists(MacPlistPath) then
    Exit(False);
  Pl := PlistLoadFromFile(MacPlistPath);
  if not PlistDictGet(Pl, 'ProductVersion', Val) then
    raise EPlatformKeyError.Create('''ProductVersion''');
  Info.Release := Val.StringValue;
  if not OsUnameHook(U) then
    raise EPlatformAttributeError.Create(
      'module ''os'' has no attribute ''uname''');
  Info.Machine := U.Machine;
  if (Info.Machine = 'ppc') or (Info.Machine = 'Power Macintosh') then
    Info.Machine := 'PowerPC';
  Result := True;
end;

function MacVerInfo(const Release, V0, V1, V2, Machine: string): TMacVer;
begin
  { First try reading the information from an XML file }
  if MacVerXml(Result) then
    Exit;
  Result.Release := Release;
  Result.VersionInfo[0] := V0;
  Result.VersionInfo[1] := V1;
  Result.VersionInfo[2] := V2;
  Result.Machine := Machine;
end;

function MacVer: string;
begin
  Result := MacVerInfo.Release;
end;

function JavaVer(const Release, Vendor: string;
  const VMInfo, OSInfo: array of string): TJavaVer;
var
  I: Integer;
begin
  { import java.lang fails: the defaults come back }
  Result.Release := Release;
  Result.Vendor := Vendor;
  for I := 0 to 2 do
  begin
    Result.VMInfo[I] := VMInfo[I];
    Result.OSInfo[I] := OSInfo[I];
  end;
end;

{ ---- System name aliasing ---- }

procedure SystemAlias(var System, Release, Version: string);
var
  L: TStringArray;
  D: string;
begin
  if System = 'SunOS' then
  begin
    { Sun's OS }
    { the first versions had another name }
    if Release < '5' then
      Exit;
    { Modify release (marketing release = SunOS release - 3) }
    L := SplitOn(Release, '.');
    if Length(L) > 0 then
      if PyIntStr(L[0], D) then
      begin
        { SunOS 5.8 is Solaris 2.8 }
        L[0] := IntToStr(StrToInt64(D) - 3);
        Release := JoinStr(L, '.');
      end;
    if Release < '6' then
      System := 'Solaris'
    else
      System := 'Solaris';
  end
  else if (System = 'win32') or (System = 'win16') then
    System := 'Windows';
end;

{ ---- Various internal helpers ---- }

function PlatformJoin(const Args: array of string): string;
var
  Parts: TStringArray;
  I, N: Integer;
  Cleaned: string;
begin
  Parts := nil;
  N := 0;
  for I := 0 to High(Args) do
    if Args[I] <> '' then
    begin
      SetLength(Parts, N + 1);
      Parts[N] := PyStrip(Args[I]);
      Inc(N);
    end;
  Result := JoinStr(Parts, '-');
  { Cleanup some possible filename obstacles... }
  Result := StringReplace(Result, ' ', '_', [rfReplaceAll]);
  Result := StringReplace(Result, '/', '-', [rfReplaceAll]);
  Result := StringReplace(Result, '\', '-', [rfReplaceAll]);
  Result := StringReplace(Result, ':', '-', [rfReplaceAll]);
  Result := StringReplace(Result, ';', '-', [rfReplaceAll]);
  Result := StringReplace(Result, '"', '-', [rfReplaceAll]);
  Result := StringReplace(Result, '(', '-', [rfReplaceAll]);
  Result := StringReplace(Result, ')', '-', [rfReplaceAll]);
  { No need to report 'unknown' information... }
  Result := StringReplace(Result, 'unknown', '', [rfReplaceAll]);
  { Fold '--'s and remove trailing '-' }
  while True do
  begin
    Cleaned := StringReplace(Result, '--', '-', [rfReplaceAll]);
    if Cleaned = Result then
      Break;
    Result := Cleaned;
  end;
  while True do
  begin
    if Result = '' then
      raise EPlatformIndexError.Create('string index out of range');
    { all characters behind the last word are gone }
    if Result[Length(Result)] <> '-' then
      Break;
    SetLength(Result, Length(Result) - 1);
  end;
end;

function NodeName(const Default: string = ''): string;
begin
  if not GetHostNameHook(Result) then
    Result := Default;
end;

function FollowSymlinks(const FilePath: string): string;
{$IFDEF UNIX}
var
  PL: TPathLib;
  Target: string;
  St: BaseUnix.Stat;
begin
  PL := PosixPathLib;
  try
    Result := PL.AbsPath(FilePath);
    St := Default(BaseUnix.Stat);
    { one link can lead to the next }
    while (FpLstat(Result, St) = 0) and fpS_ISLNK(St.st_mode) do
    begin
      Target := FpReadLink(Result);
      { it can be relative to the place of the link }
      Result := PL.NormPath(PL.Join([PL.DirName(Result), Target]));
    end;
  finally
    PL.Free;
  end;
end;
{$ELSE}
begin
  Result := ExpandFileName(FilePath);
end;
{$ENDIF}

function SyscmdFile(const Target: string; const Default: string): string;
var
  T, Output: string;
begin
  { no such program there }
  if InList(SysPlatform, ['dos', 'win32', 'win16']) then
    Exit(Default);
  T := FollowSymlinks(Target);
  { "file" output is locale dependent: the C locale is forced }
  if not CheckOutputHook(['file', '-b', T], False, Output) then
    Exit(Default);
  if Output = '' then
    Exit(Default);
  Result := Latin1ToUTF8(Output);
end;

{ ---- Information about the used architecture ---- }

function Architecture: TArchitecture;
begin
  Result := Architecture(SysExecutable, '', '');
end;

function Architecture(const Executable: string; const Bits: string;
  const Linkage: string): TArchitecture;
var
  FileOut: string;
begin
  Result.Bits := Bits;
  Result.Linkage := Linkage;
  { the sizeof(pointer) as default number of bits }
  if Result.Bits = '' then
    Result.Bits := IntToStr(SizeOf(Pointer) * 8) + 'bit';
  { Get data from the 'file' system command }
  if Executable <> '' then
    FileOut := SyscmdFile(Executable, '')
  else
    FileOut := '';
  { the program file is only a help here }
  if (FileOut = '') and (Executable = SysExecutable) then
  begin
    { _default_architecture }
    if SysPlatform = 'win32' then
      Result.Linkage := 'WindowsPE'
    else if SysPlatform = 'win16' then
      Result.Linkage := 'Windows'
    else if SysPlatform = 'dos' then
      Result.Linkage := 'MSDOS';
    Exit;
  end;
  if (Pos('executable', FileOut) = 0) and
    (Pos('shared object', FileOut) = 0) then
    Exit; { Format not supported }
  { Bits }
  if Pos('32-bit', FileOut) > 0 then
    Result.Bits := '32bit'
  else if Pos('64-bit', FileOut) > 0 then
    Result.Bits := '64bit';
  { Linkage }
  if Pos('ELF', FileOut) > 0 then
    Result.Linkage := 'ELF'
  else if Pos('PE', FileOut) > 0 then
  begin
    if Pos('Windows', FileOut) > 0 then
      Result.Linkage := 'WindowsPE'
    else
      Result.Linkage := 'PE';
  end
  else if Pos('COFF', FileOut) > 0 then
    Result.Linkage := 'COFF'
  else if Pos('MS-DOS', FileOut) > 0 then
    Result.Linkage := 'MSDOS';
end;

function PlatformArchitecture: string;
begin
  Result := IntToStr(SizeOf(Pointer) * 8) + 'bit';
end;

function EnvGet(const Name, Default: string): string;
begin
  if not EnvironHook(Name, Result) then
    Result := Default;
end;

function GetMachineWin32: string;
const
  { '' is None }
  Names: array[0..12] of string = ('x86', 'MIPS', 'Alpha', 'PowerPC', '',
    'ARM', 'ia64', '', '', 'AMD64', '', '', 'ARM64');
var
  Values: TStringArray;
  I: Int64;
begin
  { WOW64 processes mask the native architecture }
  if WmiQuery('CPU', ['Architecture'], Values) then
  begin
    try
      I := PyIntVal(Values[0]);
      { a negative index counts from the end }
      if I < 0 then
        I := I + Length(Names);
      if (I >= 0) and (I <= High(Names)) and (Names[I] <> '') then
        Exit(Names[I]);
    except
      on EPlatformValueError do
        { go on with the variables } ;
    end;
  end;
  Result := EnvGet('PROCESSOR_ARCHITEW6432', '');
  if Result = '' then
    Result := EnvGet('PROCESSOR_ARCHITECTURE', '');
end;

{ _Processor.get }
function ProcessorGet: string;
var
  Output: string;
  Values: TStringArray;
begin
  if SysPlatform = 'win32' then
  begin
    { get_win32 }
    if WmiQuery('CPU', ['Manufacturer', 'Caption'], Values) then
      Result := Values[1] + ', ' + Values[0]
    else
      Result := EnvGet('PROCESSOR_IDENTIFIER', GetMachineWin32);
  end
  else if SysPlatform = 'OpenVMS' then
    { get_OpenVMS: no vms_lib, so None }
    Result := ''
  else if CheckOutputHook(['uname', '-p'], False, Output) then
    { from_subprocess }
    Result := PyStrip(Output)
  else
    Result := '';
end;

function UnknownAsBlank(const Val: string): string;
begin
  if Val = 'unknown' then
    Result := ''
  else
    Result := Val;
end;

{ ---- Portable uname() interface ---- }

var
  UnameCache: TUnameResult;
  UnameCached: Boolean = False;
  UnameProcessorSet: Boolean = False;

procedure UnameBase;
var
  Infos: TOsUname;
  System, Node, Release, Version, Machine: string;
  AnyInfo: Boolean;
  W: TWin32Ver;
  J: TJavaVer;
begin
  if UnameCached then
    Exit;
  { Get some infos from the builtin os.uname API... }
  { the usual way, on all but Windows }
  if OsUnameHook(Infos) then
  begin
    System := Infos.SysName;
    Node := Infos.NodeName;
    Release := Infos.Release;
    Version := Infos.Version;
    Machine := Infos.Machine;
    AnyInfo := (System <> '') or (Node <> '') or (Release <> '') or
      (Version <> '') or (Machine <> '');
  end
  else
  begin
    { only what this program knows about itself }
    System := SysPlatform;
    Node := NodeName;
    Release := '';
    Version := '';
    Machine := '';
    AnyInfo := False;
  end;

  if not AnyInfo then
  begin
    { uname is not available }
    { Try win32_ver() on win32 platforms }
    if System = 'win32' then
    begin
      W := Win32VerInfo;
      Release := W.Release;
      Version := W.Version;
      if Machine = '' then
        Machine := GetMachineWin32;
    end;
    { Try the 'ver' system command available on some platforms }
    { still not known }
    if not ((Release <> '') and (Version <> '')) then
    begin
      Release := '';
      Version := '';
      SyscmdVer(System, Release, Version);
      { Normalize system to what win32_ver() normally returns }
      if System = 'Microsoft Windows' then
        System := 'Windows'
      else if (System = 'Microsoft') and (Release = 'Windows') then
      begin
        { Vista and Server 2008 changed the ver output }
        System := 'Windows';
        if Copy(Version, 1, 3) = '6.0' then
          Release := 'Vista'
        else
          Release := '';
      end;
    end;
    { In case we still don't know anything useful }
    if (System = 'win32') or (System = 'win16') then
    begin
      if Version = '' then
        if System = 'win32' then
          Version := '32bit'
        else
          Version := '16bit';
      System := 'Windows';
    end
    else if Copy(System, 1, 4) = 'java' then
    begin
      J := JavaVer('', '', ['', '', ''], ['', '', '']);
      Release := J.Release;
      System := 'Java';
      Version := JoinStr(J.VMInfo, ', ');
      if Version = '' then
        Version := J.Vendor;
    end;
  end;

  { System specific extensions }
  if System = 'OpenVMS' then
    if (Release = '') or (Release = '0') then
    begin
      Release := Version;
      Version := '';
    end;

  { normalize name }
  if (System = 'Microsoft') and (Release = 'Windows') then
  begin
    System := 'Windows';
    Release := 'Vista';
  end;

  UnameCache.System := UnknownAsBlank(System);
  UnameCache.Node := UnknownAsBlank(Node);
  UnameCache.Release := UnknownAsBlank(Release);
  UnameCache.Version := UnknownAsBlank(Version);
  UnameCache.Machine := UnknownAsBlank(Machine);
  UnameCache.Processor := '';
  UnameProcessorSet := False;
  UnameCached := True;
end;

function PlatformProcessor: string;
begin
  UnameBase;
  { functools.cached_property }
  { only when it is asked for, as it starts a program }
  if not UnameProcessorSet then
  begin
    UnameCache.Processor := UnknownAsBlank(ProcessorGet);
    UnameProcessorSet := True;
  end;
  Result := UnameCache.Processor;
end;

function PlatformUname: TUnameResult;
begin
  UnameBase;
  { fill in the last field }
  PlatformProcessor;
  Result := UnameCache;
end;

function PlatformSystem: string;
begin
  UnameBase;
  Result := UnameCache.System;
end;

function PlatformNode: string;
begin
  UnameBase;
  Result := UnameCache.Node;
end;

function PlatformRelease: string;
begin
  UnameBase;
  Result := UnameCache.Release;
end;

function PlatformVersion: string;
begin
  UnameBase;
  Result := UnameCache.Version;
end;

function PlatformMachine: string;
begin
  UnameBase;
  Result := UnameCache.Machine;
end;

{ ---- Various APIs for extracting information from sys.version ---- }

var
  SysVersionCacheKeys: TStringArray;
  SysVersionCacheVals: array of TSysVersion;

function SysVersionInfo: TSysVersion;
begin
  Result := SysVersionInfo(SysVersion);
end;

function SysVersionInfo(const AVersion: string): TSysVersion;
const
  SysVersionParser = '([\w.+]+)\s*' +   { "version<space>" }
    '\(#?([^,]+)' +                      { "(#buildno" }
    '(?:,\s*([\w ]*)' +                  { ", builddate" }
    '(?:,\s*([\w :]*))?)?\)\s*' +        { ", buildtime)<space>" }
    '\[([^\]]+)\]?';                     { "[compiler]" }
var
  I: Integer;
  M: TReMatch;
  BuildTime: string;
  HasBuildDate: Boolean;
  L: TStringArray;
begin
  { Try the cache first }
  for I := 0 to High(SysVersionCacheKeys) do
    if SysVersionCacheKeys[I] = AVersion then
      Exit(SysVersionCacheVals[I]);
  Result := Default(TSysVersion);
  if Copy(SysPlatform, 1, 4) = 'java' then
  begin
    { Jython }
    Result.Name := 'Jython';
    M := ReMatch(SysVersionParser, AVersion, RE_ASCII);
    if M = nil then
      raise EPlatformValueError.Create(
        'failed to parse Jython sys.version: ' + PyStrRepr(AVersion));
    try
      Result.Version := M.Group(1);
      Result.BuildNo := M.Group(2);
      Result.BuildDate := M.Group(3);
    finally
      M.Free;
    end;
    Result.Compiler := SysPlatform;
  end
  else if Pos('PyPy', AVersion) > 0 then
  begin
    { PyPy }
    Result.Name := 'PyPy';
    M := ReMatch('([\w.+]+)\s*' +
      '\(#?([^,]+),\s*([\w ]+),\s*([\w :]+)\)\s*' +
      '\[PyPy [^\]]+\]?', AVersion);
    if M = nil then
      raise EPlatformValueError.Create(
        'failed to parse PyPy sys.version: ' + PyStrRepr(AVersion));
    try
      Result.Version := M.Group(1);
      Result.BuildNo := M.Group(2);
      Result.BuildDate := M.Group(3);
    finally
      M.Free;
    end;
    Result.Compiler := '';
  end
  else
  begin
    { CPython }
    M := ReMatch(SysVersionParser, AVersion, RE_ASCII);
    if M = nil then
      raise EPlatformValueError.Create(
        'failed to parse CPython sys.version: ' + PyStrRepr(AVersion));
    try
      Result.Version := M.Group(1);
      Result.BuildNo := M.Group(2);
      Result.BuildDate := M.Group(3);
      BuildTime := M.Group(4);
      Result.Compiler := M.Group(5);
      HasBuildDate := M.Start(3) >= 0;
    finally
      M.Free;
    end;
    Result.Name := 'CPython';
    if HasBuildDate and (BuildTime <> '') then
      Result.BuildDate := Result.BuildDate + ' ' + BuildTime;
  end;

  if SysHasGit then
  begin
    Result.Branch := SysGitBranch;
    Result.Revision := SysGitRevision;
  end
  else
  begin
    Result.Branch := '';
    Result.Revision := '';
  end;

  { Add the patchlevel version if missing }
  L := SplitOn(Result.Version, '.');
  { only two parts, like 3.12 }
  if Length(L) = 2 then
    Result.Version := Result.Version + '.0';

  { Build and cache the result }
  I := Length(SysVersionCacheKeys);
  SetLength(SysVersionCacheKeys, I + 1);
  SetLength(SysVersionCacheVals, I + 1);
  SysVersionCacheKeys[I] := AVersion;
  SysVersionCacheVals[I] := Result;
end;

function PythonImplementation: string;
begin
  { Pascal adaptation: SysImplementation, when set, names the
    implementation (the parser, like CPython's, says CPython) }
  if SysImplementation <> '' then
    Result := SysImplementation
  else
    Result := SysVersionInfo.Name;
end;

function PythonVersion: string;
begin
  Result := SysVersionInfo.Version;
end;

function PythonVersionTuple: TStringArray;
begin
  Result := SplitOn(SysVersionInfo.Version, '.');
end;

function PythonBranch: string;
begin
  Result := SysVersionInfo.Branch;
end;

function PythonRevision: string;
begin
  Result := SysVersionInfo.Revision;
end;

function PythonBuild: TStringArray;
var
  S: TSysVersion;
begin
  S := SysVersionInfo;
  Result := nil;
  SetLength(Result, 2);
  Result[0] := S.BuildNo;
  Result[1] := S.BuildDate;
end;

function PythonCompiler: string;
begin
  Result := SysVersionInfo.Compiler;
end;

{ ---- The Opus Magnum of platform strings :-) ---- }

var
  PlatformCache: array[Boolean, Boolean] of string;
  PlatformCached: array[Boolean, Boolean] of Boolean;

function PlatformString(Aliased: Boolean; Terse: Boolean): string;
var
  U: TUnameResult;
  System, Release, Version, Machine, Processor, MacRelease: string;
  W: TWin32Ver;
  Libc: TStringArray;
  J: TJavaVer;
  A: TArchitecture;
begin
  if PlatformCached[Aliased, Terse] then
    Exit(PlatformCache[Aliased, Terse]);
  { Get uname information and then apply platform specific cosmetics }
  U := PlatformUname;
  System := U.System;
  Release := U.Release;
  Version := U.Version;
  Machine := U.Machine;
  Processor := U.Processor;
  { do not say it twice }
  if Machine = Processor then
    Processor := '';
  if Aliased then
    { the names that the maker uses }
    SystemAlias(System, Release, Version);

  if System = 'Darwin' then
  begin
    { macOS (darwin kernel) }
    MacRelease := MacVerInfo.Release;
    if MacRelease <> '' then
    begin
      System := 'macOS';
      Release := MacRelease;
    end;
  end;

  if System = 'Windows' then
  begin
    { MS platforms }
    W := Win32VerInfo(Version);
    if Terse then
      Result := PlatformJoin([System, Release])
    else
      Result := PlatformJoin([System, Release, Version, W.Csd]);
  end
  else if System = 'Linux' then
  begin
    { check for libc vs. glibc }
    Libc := LibcVer;
    Result := PlatformJoin([System, Release, Machine, Processor, 'with',
      Libc[0] + Libc[1]]);
  end
  else if System = 'Java' then
  begin
    { Java platforms }
    J := JavaVer('', '', ['', '', ''], ['', '', '']);
    if Terse or (J.OSInfo[0] = '') then
      Result := PlatformJoin([System, Release, Version])
    else
      Result := PlatformJoin([System, Release, Version, 'on',
        J.OSInfo[0], J.OSInfo[1], J.OSInfo[2]]);
  end
  else
  begin
    { Generic handler }
    if Terse then
      Result := PlatformJoin([System, Release])
    else
    begin
      A := Architecture(SysExecutable);
      Result := PlatformJoin([System, Release, Machine, Processor, A.Bits,
        A.Linkage]);
    end;
  end;
  PlatformCache[Aliased, Terse] := Result;
  PlatformCached[Aliased, Terse] := True;
end;

{ ---- freedesktop.org os-release standard ---- }

var
  OsReleaseCache: TStringList = nil;

function ParseOsRelease(const Lines: array of string): TStringList;
var
  LinePat, Unescape: TRePattern;
  I, Idx: Integer;
  M: TReMatch;
  Name, Value: string;
begin
  Result := TStringList.Create;
  Result.CaseSensitive := True;
  { mandatory fields with well-known defaults }
  Result.Values['NAME'] := 'Linux';
  Result.Values['ID'] := 'linux';
  Result.Values['PRETTY_NAME'] := 'Linux';
  LinePat := ReCompile(
    '^(?P<name>[a-zA-Z0-9_]+)=(?P<quote>["'']?)(?P<value>.*)(?P=quote)$');
  Unescape := ReCompile('\\([\\\$"''`])');
  try
    for I := 0 to High(Lines) do
    begin
      M := LinePat.Match(Lines[I]);
      if M <> nil then
        try
          Name := M.Group('name');
          { a backslash in front of a special character goes away }
          Value := Unescape.Sub('\1', M.Group('value'));
          { info[name] = value: an existing key keeps its place }
          Idx := Result.IndexOfName(Name);
          if Idx >= 0 then
            Result[Idx] := Name + '=' + Value
          else
            Result.Add(Name + '=' + Value);
        finally
          M.Free;
        end;
    end;
  finally
    { the patterns belong to Re's cache }
  end;
end;

{ the lines of a UTF-8 text file, as Python's text-mode iteration gives
  them (universal newlines, line endings kept as '\n') }
function ReadTextLines(const Path: string): TStringArray;
var
  FS: TFileStream;
  Raw, Line: string;
  I, N: Integer;
begin
  FS := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
  try
    Raw := '';
    SetLength(Raw, FS.Size);
    if FS.Size > 0 then
      FS.ReadBuffer(Raw[1], FS.Size);
  finally
    FS.Free;
  end;
  Result := nil;
  N := 0;
  Line := '';
  I := 1;
  while I <= Length(Raw) do
  begin
    if (Raw[I] = #13) or (Raw[I] = #10) then
    begin
      { two characters, but one line end }
      if (Raw[I] = #13) and (I < Length(Raw)) and (Raw[I + 1] = #10) then
        Inc(I);
      SetLength(Result, N + 1);
      Result[N] := Line + #10;
      Inc(N);
      Line := '';
    end
    else
      Line := Line + Raw[I];
    Inc(I);
  end;
  { the last line has no line end }
  if Line <> '' then
  begin
    SetLength(Result, N + 1);
    Result[N] := Line;
  end;
end;

function FreedesktopOsRelease: TStringList;
var
  I, Err: Integer;
  Lines: TStringArray;
  Loaded: Boolean;
begin
  if OsReleaseCache = nil then
  begin
    Err := -1;
    Loaded := False;
    for I := 0 to High(OsReleaseCandidates) do
    begin
      { the first one that is there }
      if FileExists(OsReleaseCandidates[I]) then
      begin
        Lines := ReadTextLines(OsReleaseCandidates[I]);
        OsReleaseCache := ParseOsRelease(Lines);
        Loaded := True;
        Break;
      end;
      if DirectoryExists(OsReleaseCandidates[I]) then
        { the number of the error: a directory, or no such file }
        Err := 21
      else
        Err := 2;
    end;
    if not Loaded then
      raise EPlatformOSError.CreateErrno(Err, 'Unable to read files ' +
        JoinStr(OsReleaseCandidates, ', '));
  end;
  Result := TStringList.Create;
  { a copy, as the caller may change it }
  Result.Assign(OsReleaseCache);
end;

procedure ClearCaches;
begin
  UnameCached := False;
  UnameProcessorSet := False;
  UnameCache := Default(TUnameResult);
  PlatformCached[False, False] := False;
  PlatformCached[False, True] := False;
  PlatformCached[True, False] := False;
  PlatformCached[True, True] := False;
  SysVersionCacheKeys := nil;
  SysVersionCacheVals := nil;
  FreeAndNil(OsReleaseCache);
end;

initialization
  {$IFDEF WINDOWS}
  SysPlatform := 'win32';
  {$ELSE}
  {$IFDEF DARWIN}
  SysPlatform := 'darwin';
  {$ELSE}
  {$IFDEF LINUX}
  SysPlatform := 'linux';
  {$ELSE}
  SysPlatform := LowerCase({$I %FPCTARGETOS%});
  {$ENDIF}
  {$ENDIF}
  {$ENDIF}
  SysExecutable := ParamStr(0);
  SysVersion := FpcSysVersion;
  SysImplementation := 'Free Pascal';
  SysHasGit := False;
  SysGitBranch := '';
  SysGitRevision := '';
  MacPlistPath := '/System/Library/CoreServices/SystemVersion.plist';
  OsReleaseCandidates := nil;
  SetLength(OsReleaseCandidates, 2);
  OsReleaseCandidates[0] := '/etc/os-release';
  OsReleaseCandidates[1] := '/usr/lib/os-release';
  OsUnameHook := @DefaultOsUname;
  ConfstrHook := @DefaultConfstr;
  EnvironHook := @DefaultEnviron;
  GetHostNameHook := @DefaultGetHostName;
  CheckOutputHook := @DefaultCheckOutput;
  GetWindowsVersionHook := @DefaultGetWindowsVersion;
  WinRegQueryHook := @DefaultWinRegQuery;
  WmiQueryHook := @DefaultWmiQuery;

finalization
  FreeAndNil(OsReleaseCache);
end.
