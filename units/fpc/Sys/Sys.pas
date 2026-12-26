unit Sys;

{ Sys - Free Pascal port of Python's sys module.

  Translated from CPython Python/sysmodule.c, with the standard streams and
  the exit of Python/pylifecycle.c, the end by an exception of
  Python/pythonrun.c and the unraisable hook of Python/errors.c (v3.12.13),
  per the Python_to_Pascal doctrine. See NOTICE.md for attribution and the
  change summary (PSF-2.0; full license text in LICENSE-PSF.txt).

  Python's names have Sys in front, for many of them are common words:
  sys.argv is SysArgv, sys.exit(3) is SysExit(3), sys.stdout is SysStdout.

  A program that uses this unit ends as one of Python does:
  - SysExit raises ESystemExit, so finally blocks run. If nothing catches
    it, the program ends with its exit status. sys.exit('text') prints the
    text and ends with 1.
  - Any other exception that nothing catches goes to SysExceptHook, which
    prints a traceback as Python does, and the program ends with 1 (217
    without this unit). For names and lines in it, compile with -g.
  - At the end the standard streams are flushed. If that fails, the exit
    status is 120.

  The standard streams are those of the PyIO unit: text in UTF-8, stdout
  buffered unless it is a terminal. They do not share the buffer of Free
  Pascal's Input and Output, so do not mix SysStdout.Write and WriteLn, or
  flush between them. A program can put a stream of its own in SysStdin,
  SysStdout and SysStderr, which it frees itself after it has put the old
  one back; SysStdin0, SysStdout0 and SysStderr0 are __stdin__ and so on.
  nil stands for None, as when the program has no standard output.

  Adaptations:
  - ESystemExit is an Exception, for all exceptions are in Pascal, so
    "except on E: Exception" catches it. Exceptions of other units with the
    Python name SystemExit end the program too.
  - SysExcInfo and SysException are of the exception that an except block
    handles; the traceback is a TStackSummary of the Traceback unit.
    sys.last_exc and sys.tracebacklimit are LastExc and TracebackLimit
    there.
  - An exception that was raised in an except block and that nothing
    catches is printed without its context: Free Pascal has freed that one
    by then.
  - Exceptions of finalization sections and of threads do not come here.
    The Threading unit has threading.excepthook.
  - Audit events are those that the program raises with SysAudit, and
    sys.excepthook, sys.unraisablehook and sys.addaudithook. The ports of
    other modules raise none. The arguments are an array of const.
  - The recursion limit is only checked by SysEnterRecursiveCall, which a
    recursive procedure calls, with SysLeaveRecursiveCall at its end.
  - SysGetSizeOf has the sizes of Free Pascal. SysGetRefCount counts, like
    Python, one reference more than there are, except for constants.
  - SysImplementation is freepascal, with the version of the compiler.
    SysVersionInfo is the version of Python whose library this is.
  - SysFlags are those of a python that was started without options.
  - SysGetWindowsVersion reads platform_version with RtlGetVersion.

  Elsewhere: sys.path, meta_path, path_hooks, modules and
  dont_write_bytecode are in Importlib; prefix, abiflags and their kin in
  Sysconfig; ps1 and ps2 in Code; warnoptions in Warnings.

  Left out, because they are about the interpreter: settrace, setprofile,
  frames, monitoring, the switch interval, asyncgen hooks, displayhook and
  breakpointhook, memory statistics, dlopen flags, and the limit of digits
  in int(), which BigNum does not have. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, PyIO, Traceback;

type
  { SystemExit. HasCode is False for None. }
  ESystemExit = class(EPyError)
  public
    HasCode, IsText: Boolean;
    Code: Integer;
    { the text of sys.exit('text') }
    Text: string;
    constructor CreateNone;
    constructor CreateCode(ACode: Integer);
    constructor CreateText(const AText: string);
    function PyName: string; override;
  end;

  { RecursionError }
  ERecursionError = class(EPyRuntimeError)
  public
    function PyName: string; override;
  end;

  TVersionInfo = record
    Major, Minor, Micro: Integer;
    ReleaseLevel: string;       { alpha, beta, candidate or final }
    Serial: Integer;
    { tuple comparison: below 0, 0 or above 0 }
    function Compare(const Other: TVersionInfo): Integer;
    { version_info >= (AMajor, AMinor) }
    function AtLeast(AMajor, AMinor: Integer): Boolean;
    function Repr: string;
  end;

  TImplementation = record
    Name: string;
    HasCacheTag: Boolean;       { False: cache_tag is None }
    CacheTag: string;
    Version: TVersionInfo;
    HexVersion: LongWord;
    function Repr: string;
  end;

  TFloatInfo = record
    Max: Double;
    MaxExp, Max10Exp: Integer;
    Min: Double;
    MinExp, Min10Exp: Integer;
    Dig, MantDig: Integer;
    Epsilon: Double;
    Radix, Rounds: Integer;
    function Repr: string;
  end;

  TIntInfo = record
    BitsPerDigit, SizeofDigit: Integer;
    DefaultMaxStrDigits, StrDigitsCheckThreshold: Integer;
    function Repr: string;
  end;

  THashInfo = record
    Width: Integer;
    Modulus: Int64;
    Inf, Nan, Imag: Integer;
    Algorithm: string;
    HashBits, SeedBits, Cutoff: Integer;
    function Repr: string;
  end;

  TThreadInfo = record
    Name, Lock: string;
    HasVersion: Boolean;        { False: version is None }
    Version: string;
    function Repr: string;
  end;

  TSysFlags = record
    Debug, Inspect, Interactive, Optimize, DontWriteBytecode: Integer;
    NoUserSite, NoSite, IgnoreEnvironment, Verbose: Integer;
    BytesWarning, Quiet, HashRandomization, Isolated: Integer;
    DevMode: Boolean;
    Utf8Mode, WarnDefaultEncoding: Integer;
    SafePath: Boolean;
    IntMaxStrDigits: Integer;
    function Repr: string;
  end;

{$IFDEF WINDOWS}
  TWindowsVersion = record
    Major, Minor, Build, Platform: LongWord;
    ServicePack: string;
    ServicePackMajor, ServicePackMinor: Word;
    SuiteMask: Word;
    ProductType: Byte;
    PlatformVersion: array[0..2] of LongWord;
    function Repr: string;
  end;
{$ENDIF}

  { sys.exc_info(). Value is nil, and TypeName '', when no exception is
    being handled. }
  TExcInfo = record
    TypeName: string;
    Value: TObject;
    Traceback: TStackSummary;
  end;

  TExceptHook = procedure(const Exc: TExcInfo);

  { the argument of sys.unraisablehook; '' stands for None in ErrMsg and
    ObjectRepr }
  TUnraisableHookArgs = record
    Exc: TExcInfo;
    ErrMsg: string;
    ObjectRepr: string;
  end;
  TUnraisableHook = procedure(const Args: TUnraisableHookArgs);

  TAuditHook = procedure(const Event: string; const Args: array of const);
  TAuditMethod = procedure(const Event: string;
    const Args: array of const) of object;

const
  SysMaxSize = High(SizeInt);
  SysMaxUnicode = $10FFFF;
  SysFloatReprStyle = 'short';
  SysHexVersion = $030C0DF0;
  SysApiVersion = 1013;
{$IFDEF ENDIAN_LITTLE}
  SysByteOrder = 'little';
{$ELSE}
  SysByteOrder = 'big';
{$ENDIF}
{$IF DEFINED(WINDOWS)}
  SysPlatform = 'win32';
{$ELSEIF DEFINED(DARWIN)}
  SysPlatform = 'darwin';
{$ELSEIF DEFINED(LINUX)}
  SysPlatform = 'linux';
{$ELSE}
  SysPlatform = LowerCase({$I %FPCTARGETOS%});
{$ENDIF}

{ ---- the program ---- }

var
  { the name that the program was started with, then its arguments }
  SysArgv: TStringArray;
  { the same as they were at the start }
  SysOrigArgv: TStringArray;
  { the full path of the program, '' if not known }
  SysExecutable: string;
  SysFlags: TSysFlags;

{ sys.version and the others about Python and this library }
function SysVersion: string;
function SysCopyright: string;
function SysVersionInfo: TVersionInfo;
function SysImplementation: TImplementation;
function SysFloatInfo: TFloatInfo;
function SysIntInfo: TIntInfo;
function SysHashInfo: THashInfo;
function SysThreadInfo: TThreadInfo;
{$IFDEF WINDOWS}
function SysGetWindowsVersion: TWindowsVersion;
{$ENDIF}
{ the names of the standard library's modules, sorted }
function SysStdlibModuleNames: TStringArray;
function SysIsStdlibModule(const Name: string): Boolean;

function SysGetDefaultEncoding: string;
function SysGetFileSystemEncoding: string;
function SysGetFileSystemEncodeErrors: string;

{ ---- the standard streams ---- }

var
  SysStdin, SysStdout, SysStderr: TTextIOBase;

{ __stdin__, __stdout__, __stderr__ }
function SysStdin0: TTextIOWrapper;
function SysStdout0: TTextIOWrapper;
function SysStderr0: TTextIOWrapper;

{ ---- the end, and exceptions ---- }

procedure SysExit;
procedure SysExit(Code: Integer);
procedure SysExit(const Text: string);
{ True once the program has begun to shut down }
function SysIsFinalizing: Boolean;

{ the exception that is being handled, or nil }
function SysException: TObject;
function SysExcInfo: TExcInfo;

{ __excepthook__: prints the exception and its traceback to SysStderr }
procedure SysExceptHook0(const Exc: TExcInfo);
{ __unraisablehook__ }
procedure SysUnraisableHook0(const Args: TUnraisableHookArgs);

var
  SysExceptHook: TExceptHook = @SysExceptHook0;
  SysUnraisableHook: TUnraisableHook = @SysUnraisableHook0;

{ PyErr_WriteUnraisable: reports the exception that is being handled, where
  it cannot be raised any further, such as in a destructor. ObjectRepr says
  where that was; ErrMsg takes the place of "Exception ignored in". }
procedure SysWriteUnraisable(const ObjectRepr: string;
  const ErrMsg: string = '');

{ ---- audit events ---- }

procedure SysAddAuditHook(Hook: TAuditHook);
procedure SysAddAuditHook(Hook: TAuditMethod);
{ calls the hooks. An exception that a hook raises comes out of here and
  stops the operation. }
procedure SysAudit(const Event: string; const Args: array of const);

{ ---- recursion ---- }

function SysGetRecursionLimit: Integer;
procedure SysSetRecursionLimit(Limit: Integer);
{ counts a call of this thread, or raises RecursionError. Where goes into
  the message, such as ' in comparison'. }
procedure SysEnterRecursiveCall(const Where: string = '');
procedure SysLeaveRecursiveCall;

{ ---- memory ---- }

{ the one string with this text that all callers get, so that two interned
  strings can be compared by address }
function SysIntern(const S: string): string;
{ the bytes that a string or object takes, without what it refers to }
function SysGetSizeOf(const S: string): SizeInt;
function SysGetSizeOf(Obj: TObject): SizeInt;
{ constants have a very large count, as immortal objects do }
function SysGetRefCount(const S: string): SizeInt;
function SysGetRefCount(const Intf: IInterface): SizeInt;

implementation

uses
{$IFDEF WINDOWS}
  Windows,
{$ENDIF}
{$IFDEF UNIX}
  BaseUnix,
{$ENDIF}
  Json, StringX;

{$I sys_tables.inc}

{ the version of Python that this library follows }
const
  VERSION_MAJOR = 3;
  VERSION_MINOR = 12;
  VERSION_MICRO = 13;
  { _Py_IMMORTAL_REFCNT }
  IMMORTAL_REFCOUNT = $FFFFFFFF;

{ ---- SystemExit, RecursionError ---- }

{ sys.exit() without a code: status 0 and no message }
constructor ESystemExit.CreateNone;
begin
  inherited Create('');
end;

constructor ESystemExit.CreateCode(ACode: Integer);
begin
  inherited Create(IntToStr(ACode));
  HasCode := True;
  Code := ACode;
end;

constructor ESystemExit.CreateText(const AText: string);
begin
  inherited Create(AText);
  HasCode := True;
  IsText := True;
  Text := AText;
end;

{ the class name that Python would show }
function ESystemExit.PyName: string;
begin
  Result := 'SystemExit';
end;

function ERecursionError.PyName: string;
begin
  Result := 'RecursionError';
end;

{ the fields and values that Python shows as named tuples }
{ ---- the struct sequences ---- }

{ -1, 0 or 1 }
function CompareInt(A, B: Integer): Integer;
begin
  if A < B then
    Result := -1
  else
    Result := Ord(A > B);
end;

{ field by field, as Python compares tuples }
function TVersionInfo.Compare(const Other: TVersionInfo): Integer;
begin
  Result := CompareInt(Major, Other.Major);
  if Result = 0 then
    Result := CompareInt(Minor, Other.Minor);
  if Result = 0 then
    Result := CompareInt(Micro, Other.Micro);
  if Result = 0 then
    Result := CompareStr(ReleaseLevel, Other.ReleaseLevel);
  if Result = 0 then
    Result := CompareInt(Serial, Other.Serial);
end;

{ the usual test: sys.version_info >= (3, 12) }
function TVersionInfo.AtLeast(AMajor, AMinor: Integer): Boolean;
begin
  Result := (Major > AMajor) or ((Major = AMajor) and (Minor >= AMinor));
end;

function TVersionInfo.Repr: string;
begin
  Result := Format('sys.version_info(major=%d, minor=%d, micro=%d, ' +
    'releaselevel=%s, serial=%d)', [Major, Minor, Micro,
    PythonReprStr(ReleaseLevel), Serial]);
end;

function TImplementation.Repr: string;
var
  Tag: string;
begin
  { there is no cache tag here, as nothing is compiled to .pyc files }
  Tag := 'None';
  if HasCacheTag then
    Tag := PythonReprStr(CacheTag);
  Result := 'namespace(name=' + PythonReprStr(Name) + ', cache_tag=' + Tag +
    ', version=' + Version.Repr + ', hexversion=' + IntToStr(HexVersion) +
    ')';
end;

function TFloatInfo.Repr: string;
begin
  Result := 'sys.float_info(max=' + PythonFloatRepr(Max) +
    Format(', max_exp=%d, max_10_exp=%d, min=', [MaxExp, Max10Exp]) +
    PythonFloatRepr(Min) +
    Format(', min_exp=%d, min_10_exp=%d, dig=%d, mant_dig=%d, epsilon=',
    [MinExp, Min10Exp, Dig, MantDig]) + PythonFloatRepr(Epsilon) +
    Format(', radix=%d, rounds=%d)', [Radix, Rounds]);
end;

function TIntInfo.Repr: string;
begin
  Result := Format('sys.int_info(bits_per_digit=%d, sizeof_digit=%d, ' +
    'default_max_str_digits=%d, str_digits_check_threshold=%d)',
    [BitsPerDigit, SizeofDigit, DefaultMaxStrDigits,
    StrDigitsCheckThreshold]);
end;

function THashInfo.Repr: string;
begin
  Result := Format('sys.hash_info(width=%d, modulus=%d, inf=%d, nan=%d, ' +
    'imag=%d, algorithm=%s, hash_bits=%d, seed_bits=%d, cutoff=%d)',
    [Width, Modulus, Inf, Nan, Imag, PythonReprStr(Algorithm), HashBits,
    SeedBits, Cutoff]);
end;

function TThreadInfo.Repr: string;
var
  V: string;
begin
  V := 'None';
  if HasVersion then
    V := PythonReprStr(Version);
  Result := 'sys.thread_info(name=' + PythonReprStr(Name) + ', lock=' +
    PythonReprStr(Lock) + ', version=' + V + ')';
end;

{ the numbers and booleans are shown as Python shows them }
function TSysFlags.Repr: string;
const
  Bools: array[Boolean] of string = ('False', 'True');
begin
  Result := Format('sys.flags(debug=%d, inspect=%d, interactive=%d, ' +
    'optimize=%d, dont_write_bytecode=%d, no_user_site=%d, no_site=%d, ' +
    'ignore_environment=%d, verbose=%d, bytes_warning=%d, quiet=%d, ' +
    'hash_randomization=%d, isolated=%d, dev_mode=%s, utf8_mode=%d, ' +
    'warn_default_encoding=%d, safe_path=%s, int_max_str_digits=%d)',
    [Debug, Inspect, Interactive, Optimize, DontWriteBytecode, NoUserSite,
    NoSite, IgnoreEnvironment, Verbose, BytesWarning, Quiet,
    HashRandomization, Isolated, Bools[DevMode], Utf8Mode,
    WarnDefaultEncoding, Bools[SafePath], IntMaxStrDigits]);
end;

function SysVersion: string;
begin
  { the compiler takes the place of the C compiler in the text }
  Result := Format('%d.%d.%d (default) [Free Pascal ' +
    {$I %FPCVERSION%} + ']', [VERSION_MAJOR, VERSION_MINOR, VERSION_MICRO]);
end;

function SysCopyright: string;
begin
  Result := CopyrightText;
end;

{ the version of the Python language and library that is followed }
function SysVersionInfo: TVersionInfo;
begin
  Result.Major := VERSION_MAJOR;
  Result.Minor := VERSION_MINOR;
  Result.Micro := VERSION_MICRO;
  Result.ReleaseLevel := 'final';
  Result.Serial := 0;
end;

{ the implementation is Free Pascal, with the version of the compiler }
function SysImplementation: TImplementation;
const
  Text: string = {$I %FPCVERSION%};
var
  Parts: array of string;
begin
  Parts := Text.Split(['.']);
  Result.Name := 'freepascal';
  Result.HasCacheTag := False;
  Result.CacheTag := '';
  Result.Version.Major := StrToIntDef(Parts[0], 0);
  Result.Version.Minor := StrToIntDef(Parts[1], 0);
  Result.Version.Micro := StrToIntDef(Parts[2], 0);
  Result.Version.ReleaseLevel := 'final';
  Result.Version.Serial := 0;
  { PY_VERSION_HEX: 0xF is final }
  Result.HexVersion := LongWord(Result.Version.Major) shl 24 or
    LongWord(Result.Version.Minor) shl 16 or
    LongWord(Result.Version.Micro) shl 8 or $F0;
end;

{ the constants of float.h for a double }
function SysFloatInfo: TFloatInfo;
begin
  Result.Max := 1.7976931348623157e+308;
  Result.MaxExp := 1024;
  Result.Max10Exp := 308;
  Result.Min := 2.2250738585072014e-308;
  Result.MinExp := -1021;
  Result.Min10Exp := -307;
  Result.Dig := 15;
  Result.MantDig := 53;
  Result.Epsilon := 2.220446049250313e-16;
  Result.Radix := 2;
  Result.Rounds := 1;
end;

{ the values of a 64-bit build of CPython }
function SysIntInfo: TIntInfo;
begin
  Result.BitsPerDigit := 30;
  Result.SizeofDigit := 4;
  Result.DefaultMaxStrDigits := 4300;
  Result.StrDigitsCheckThreshold := 640;
end;

function SysHashInfo: THashInfo;
begin
  Result.Width := 64;
  { 2^61 - 1, the prime that hashes of numbers are taken by }
  Result.Modulus := (Int64(1) shl 61) - 1;
  Result.Inf := 314159;
  Result.Nan := 0;
  Result.Imag := 1000003;
  Result.Algorithm := 'siphash13';
  Result.HashBits := 64;
  Result.SeedBits := 128;
  Result.Cutoff := 0;
end;

{$IFDEF LINUX}
function c_confstr(Name: LongInt; Buf: PAnsiChar; Size: SizeUInt): SizeUInt;
  cdecl; external 'c' name 'confstr';
{$ENDIF}

{ PyThread_GetInfo }
function SysThreadInfo: TThreadInfo;
{$IFDEF LINUX}
const
  CS_GNU_LIBPTHREAD_VERSION = 3;
var
  Buf: array[0..254] of AnsiChar;
  Len: SizeUInt;
{$ENDIF}
begin
  Result.HasVersion := False;
  Result.Version := '';
{ the names that CPython gives to the threads of each system }
{$IF DEFINED(WINDOWS)}
  Result.Name := 'nt';
  Result.Lock := 'None';
{$ELSE}
  Result.Name := 'pthread';
  {$IFDEF DARWIN}
  Result.Lock := 'mutex+cond';
  {$ELSE}
  Result.Lock := 'semaphore';
  {$ENDIF}
{$ENDIF}
{$IFDEF LINUX}
  Buf[0] := #0;
  { the C library tells which thread library it has }
  Len := c_confstr(CS_GNU_LIBPTHREAD_VERSION, @Buf[0], SizeOf(Buf));
  if (Len > 1) and (Len < SizeOf(Buf)) then
  begin
    Result.HasVersion := True;
    Result.Version := PAnsiChar(@Buf[0]);
  end;
{$ENDIF}
end;

{$IFDEF WINDOWS}
type
  { the names and sizes must be those of the Windows header }
  { OSVERSIONINFOEXW }
  TOsVersion = record
    Size, Major, Minor, Build, Platform: LongWord;
    ServicePack: array[0..127] of WideChar;
    ServicePackMajor, ServicePackMinor, SuiteMask: Word;
    ProductType, Reserved: Byte;
  end;

function k_GetVersionEx(var Info: TOsVersion): LongBool; stdcall;
  external 'kernel32.dll' name 'GetVersionExW';
function n_RtlGetVersion(var Info: TOsVersion): LongInt; stdcall;
  external 'ntdll.dll' name 'RtlGetVersion';
function k_CommandLineToArgv(Line: PWideChar; out Count: LongInt):
  PPWideChar; stdcall; external 'shell32.dll' name 'CommandLineToArgvW';

function SysGetWindowsVersion: TWindowsVersion;
var
  V, Real: TOsVersion;
{ the version twice: what the program is told, and the real one }
begin
  V := Default(TOsVersion);
  V.Size := SizeOf(V);
  if not k_GetVersionEx(V) then
    { DOWNPORT: raise -> error code }
    raise PyWindowsError(GetLastError);
  Result.Major := V.Major;
  Result.Minor := V.Minor;
  Result.Build := V.Build;
  Result.Platform := V.Platform;
  Result.ServicePack := UTF8Encode(UnicodeString(
    PWideChar(@V.ServicePack[0])));
  Result.ServicePackMajor := V.ServicePackMajor;
  Result.ServicePackMinor := V.ServicePackMinor;
  Result.SuiteMask := V.SuiteMask;
  Result.ProductType := V.ProductType;
  { GetVersionEx says what the program was made for }
  Real := Default(TOsVersion);
  Real.Size := SizeOf(Real);
  if n_RtlGetVersion(Real) <> 0 then
    Real := V;
  Result.PlatformVersion[0] := Real.Major;
  Result.PlatformVersion[1] := Real.Minor;
  Result.PlatformVersion[2] := Real.Build;
end;

function TWindowsVersion.Repr: string;
begin
  { the fields after service_pack are not part of the sequence }
  Result := Format('sys.getwindowsversion(major=%d, minor=%d, build=%d, ' +
    'platform=%d, service_pack=%s)', [Major, Minor, Build, Platform,
    PythonReprStr(ServicePack)]);
end;
{$ENDIF}

{ a copy, so that the caller cannot change the table }
function SysStdlibModuleNames: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(StdlibNames));
  for I := 0 to High(StdlibNames) do
    Result[I] := StdlibNames[I];
end;

function SysIsStdlibModule(const Name: string): Boolean;
var
  Lo, Hi, Mid, C: Integer;
begin
  { a binary search, as the names are sorted }
  Lo := 0;
  Hi := High(StdlibNames);
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    C := CompareStr(StdlibNames[Mid], Name);
    if C = 0 then
      Exit(True);
    if C < 0 then
      Lo := Mid + 1
    else
      Hi := Mid - 1;
  end;
  Result := False;
end;

{ texts are UTF-8 everywhere in this library }
function SysGetDefaultEncoding: string;
begin
  Result := 'utf-8';
end;

function SysGetFileSystemEncoding: string;
begin
  Result := 'utf-8';
end;

function SysGetFileSystemEncodeErrors: string;
begin
{ the ways to keep names that are no valid text differ by system }
{$IFDEF WINDOWS}
  Result := 'surrogatepass';
{$ELSE}
  Result := 'surrogateescape';
{$ENDIF}
end;

{ text streams on the three descriptors, in place of the RTL's files }
{ ---- the standard streams ---- }

type
  { a FileIO with a name for its number }
  TStdFile = class(TFileIO)
  private
    FStdName: string;
  protected
    function TryName(out AName, ARepr: string): Boolean; override;
  end;

{ the streams made at the start: input, output, errors }
var
  Std: array[0..2] of TTextIOWrapper;
  Finalizing: Boolean = False;

{ the stream shows a name such as <stdin>, not its number }
function TStdFile.TryName(out AName, ARepr: string): Boolean;
begin
  AName := FStdName;
  ARepr := PythonReprStr(FStdName);
  Result := True;
end;

{ is_valid_fd }
{ a program can be started with a standard stream closed }
function IsValidFd(Fd: Integer): Boolean;
{$IFDEF WINDOWS}
const
  Numbers: array[0..2] of DWORD = (STD_INPUT_HANDLE, STD_OUTPUT_HANDLE,
    STD_ERROR_HANDLE);
var
  H: THandle;
begin
  { without a console Windows gives no handle }
  H := GetStdHandle(Numbers[Fd]);
  Result := (H <> 0) and (H <> INVALID_HANDLE_VALUE);
end;
{$ELSE}
begin
  Result := fpFcntl(Fd, F_GETFD) >= 0;
end;
{$ENDIF}

{ how input and output treat bytes that are no text }
{ config_get_stdio_errors }
function StdioErrors: string;
{$IFDEF WINDOWS}
begin
  Result := 'surrogateescape';
end;
{$ELSE}
var
  Loc: string;
begin
  { the first of these that is set names the locale }
  Loc := SysUtils.GetEnvironmentVariable('LC_ALL');
  if Loc = '' then
    Loc := SysUtils.GetEnvironmentVariable('LC_CTYPE');
  if Loc = '' then
    Loc := SysUtils.GetEnvironmentVariable('LANG');
  { without a real locale, bytes that are no text pass through unchanged }
  case Loc of
    '', 'C', 'POSIX', 'C.UTF-8', 'C.utf8', 'UTF-8':
      Result := 'surrogateescape';
  else
    Result := 'strict';
  end;
end;
{$ENDIF}

{ one standard stream: file, buffer and text layer; nil if it is not open }
{ create_stdio }
function CreateStdio(Fd: Integer; WriteMode: Boolean; const Name,
  Errors: string): TTextIOWrapper;
var
  Raw: TStdFile;
  Buf: TBinaryIOBase;
  Newline: string;
begin
  if not IsValidFd(Fd) then
    Exit(nil);
  Raw := nil;
  Buf := nil;
  try
    if WriteMode then
      Raw := TStdFile.CreateFd(Fd, 'wb', False)
    else
      Raw := TStdFile.CreateFd(Fd, 'rb', False);
    Raw.FStdName := Name;
    if WriteMode then
      Buf := TBufferedWriter.Create(Raw)
    else
      Buf := TBufferedReader.Create(Raw);
{$IFDEF WINDOWS}
    { stdin: universal newlines; stdout, stderr: '\n' becomes '\r\n' }
    Newline := NewlineNone;
{$ELSE}
    { stdin: lines end at '\n'; stdout, stderr: nothing is translated }
    Newline := #10;
{$ENDIF}
    { stderr always sends each line at once, the others only to a terminal }
    Result := TTextIOWrapper.Create(Buf, 'utf-8', Errors, Newline,
      (Fd = 2) or Raw.IsATTY);
  except
    on E: EPyOSError do
    begin
      { such as a directory: Python does not start then; here the program
        goes on without the stream }
      { the outer layer owns the inner one }
      if Buf <> nil then
        Buf.Free
      else
        Raw.Free;
      Exit(nil);
    end;
  end;
  if WriteMode then
    Result.SetMode('w')
  else
    Result.SetMode('r');
end;

{ the streams of the start, as sys.__stdin__ and the others }
function SysStdin0: TTextIOWrapper;
begin
  Result := Std[0];
end;

function SysStdout0: TTextIOWrapper;
begin
  Result := Std[1];
end;

function SysStderr0: TTextIOWrapper;
begin
  Result := Std[2];
end;

{ errors while reporting an error are of no use }
{ PySys_WriteStderr }
procedure WriteStderr(const S: string);
begin
  if SysStderr = nil then
    Exit;
  try
    SysStderr.Write(S);
  except
    { ignored, as there }
  end;
end;

{ False if something could not be written }
{ flush_std_files }
function FlushStdFiles: Boolean;
begin
  Result := True;
  if (Std[1] <> nil) and not Std[1].Closed then
    try
      Std[1].Flush;
    except
      Result := False;
      SysWriteUnraisable(Std[1].Repr);
    end;
  if (Std[2] <> nil) and not Std[2].Closed then
    try
      Std[2].Flush;
    except
      Result := False;
    end;
end;

{ the RTL keeps the exceptions being handled in RaiseList }
{ ---- the exception that is being handled ---- }

{ type name, object and traceback of one entry }
function ExcInfoOf(P: PExceptObject): TExcInfo;
var
  Value: TExcValue;
begin
  Result := Default(TExcInfo);
  if P = nil then
    Exit;
  Result.Value := TObject(P^.FObject);
  Value := ExcValueOf(Exception(Result.Value));
  try
    Result.TypeName := Value.TypeName;
    Result.Traceback := Value.Stack;
  finally
    Value.Free;
  end;
end;

{ the innermost exception that is being handled, or nil }
function SysException: TObject;
begin
  Result := nil;
  if RaiseList <> nil then
    Result := TObject(RaiseList^.FObject);
end;

function SysExcInfo: TExcInfo;
begin
  Result := ExcInfoOf(RaiseList);
end;

{ ---- exit ---- }

{ the exception unwinds the program, so that finally blocks run }
procedure SysExit;
begin
  { DOWNPORT: raise -> error code }
  raise ESystemExit.CreateNone;
end;

procedure SysExit(Code: Integer);
begin
  { DOWNPORT: raise -> error code }
  raise ESystemExit.CreateCode(Code);
end;

procedure SysExit(const Text: string);
begin
  { DOWNPORT: raise -> error code }
  raise ESystemExit.CreateText(Text);
end;

function SysIsFinalizing: Boolean;
begin
  Result := Finalizing;
end;

{ no code means 0, a number is the status, a text is printed and gives 1 }
{ _Py_HandleSystemExit: is it one, and with which status does it end }
function HandleSystemExit(Obj: TObject; out Status: Integer): Boolean;
var
  E: ESystemExit;
  Text: string;
begin
  Status := 0;
  { by name, as another unit may have a class of its own for it }
  if not (Obj is EPyError) or (EPyError(Obj).PyName <> 'SystemExit') then
    Exit(False);
  Result := True;
  { the RTL buffers WriteLn; flush it before the message }
  Flush(Output);
  if Obj is ESystemExit then
  begin
    E := ESystemExit(Obj);
    if not E.HasCode then
      Exit;
    if not E.IsText then
    begin
      Status := E.Code;
      Exit;
    end;
    Text := E.Text;
  end
  else
  begin
    { one of another unit: its message is the code }
    Text := EPyError(Obj).Message;
    if (Text = '') or TryStrToInt(Text, Status) then
      Exit;
  end;
  WriteStderr(Text);
  WriteStderr(#10);
  Status := 1;
end;

{ the default hook: the traceback on standard error }
procedure SysExceptHook0(const Exc: TExcInfo);
var
  Value: TExcValue;
begin
  if (SysStderr = nil) or (Exc.Value = nil) then
    Exit;
  Value := ExcValueOf(Exception(Exc.Value));
  try
    PrintException(Value, NoLimit, SysStderr);
    SysStderr.Flush;
  finally
    Value.Free;
  end;
end;

{ PyErr_DisplayException for the exception that is being handled, which was
  raised by a hook during the report of Reported: that one is no context in
  Python }
procedure DisplayHookError(Reported: PExceptObject);
var
  Value, Last: TExcValue;
  P: PExceptObject;
begin
  if SysStderr = nil then
    Exit;
  Value := ExcValueOf(Exception(SysException));
  try
    Last := Value;
    { the errors raised before the report stay as the context }
    P := RaiseList^.Next;
    while (P <> nil) and (P <> Reported) and (Last.Context <> nil) do
    begin
      Last := Last.Context;
      P := P^.Next;
    end;
    { cut the chain where the reported exception begins }
    Last.Context := nil;
    PrintException(Value, NoLimit, SysStderr);
    SysStderr.Flush;
  finally
    Value.Free;
  end;
end;

{ decides the exit status and calls the hook }
{ _PyErr_PrintEx for an exception that nothing has caught }
procedure PrintUnhandled(P: PExceptObject; out Status: Integer);
var
  Info: TExcInfo;
  Hook: TExceptHook;
  HookStatus: Integer;
begin
  if HandleSystemExit(TObject(P^.FObject), Status) then
    Exit;
  Status := 1;
  { as in Python, sys.last_exc keeps the exception }
  Info := ExcInfoOf(P);
  FreeAndNil(LastExc);
  LastExc := ExcValueOf(Exception(Info.Value));
  Hook := SysExceptHook;
  try
    { audit hooks may stop the report by raising RuntimeError }
    SysAudit('sys.excepthook', [CodePointer(Hook), Info.TypeName,
      Info.Value]);
  except
    on E: EPyRuntimeError do
      Exit;
    else
      SysWriteUnraisable('', 'Exception ignored in audit hook');
  end;
  Flush(Output);
  if not Assigned(Hook) then
  begin
    WriteStderr('sys.excepthook is missing'#10);
    SysExceptHook0(Info);
    Exit;
  end;
  try
    { a hook that fails is reported, then the first exception as usual }
    Hook(Info);
  except
    if HandleSystemExit(SysException, HookStatus) then
    begin
      Status := HookStatus;
      Exit;
    end;
    WriteStderr('Error in sys.excepthook:'#10);
    DisplayHookError(P);
    WriteStderr(#10'Original exception was:'#10);
    SysExceptHook0(Info);
  end;
end;

{ takes the place of the run-time library's report of an exception }
{ ExceptProc of System, called for what no handler has caught }
procedure UnhandledException(Obj: TObject; Addr: CodePointer;
  FrameCount: LongInt; Frames: PCodePointer);
var
  Status: Integer;
  Dummy: TExceptObject;
  P: PExceptObject;
begin
  P := RaiseList;
  { the list may lack the object, so make an entry for it }
  if (P = nil) or (TObject(P^.FObject) <> Obj) then
  begin
    Dummy := Default(TExceptObject);
    Dummy.FObject := Obj;
    Dummy.Addr := Addr;
    Dummy.FrameCount := FrameCount;
    Dummy.Frames := Frames;
    P := @Dummy;
  end;
  PrintUnhandled(P, Status);
  { ends the program; the finalizations still run }
  Halt(Status);
end;

{ ---- unraisable exceptions ---- }

{ for errors that cannot be raised, such as those in a destructor }
{ write_unraisable_exc_file }
procedure SysUnraisableHook0(const Args: TUnraisableHookArgs);
var
  Value: TExcValue;
  Text: string;
begin
  if SysStderr = nil then
    Exit;
  Text := '';
  { first the line that says where it happened }
  if Args.ObjectRepr <> '' then
  begin
    if Args.ErrMsg <> '' then
      Text := Args.ErrMsg + ': '
    else
      Text := 'Exception ignored in: ';
    Text := Text + Args.ObjectRepr + #10;
  end
  else if Args.ErrMsg <> '' then
    Text := Args.ErrMsg + ':'#10;
  WriteStderr(Text);
  if Args.Exc.Value = nil then
    Exit;
  Value := ExcValueOf(Exception(Args.Exc.Value));
  try
    if Args.Exc.Traceback <> nil then
    begin
      WriteStderr('Traceback (most recent call last):'#10);
      PrintList(Args.Exc.Traceback, SysStderr);
    end;
    WriteStderr(Args.Exc.TypeName + ': ' + Value.Text + #10);
    SysStderr.Flush;
  finally
    Value.Free;
  end;
end;

{ passes the exception being handled to the hook }
{ _PyErr_WriteUnraisableMsg }
procedure SysWriteUnraisable(const ObjectRepr, ErrMsg: string);
var
  Args: TUnraisableHookArgs;
  Hook: TUnraisableHook;
begin
  Args.Exc := SysExcInfo;
  Args.ErrMsg := ErrMsg;
  Args.ObjectRepr := ObjectRepr;
  Hook := SysUnraisableHook;
  try
    SysAudit('sys.unraisablehook', [CodePointer(Hook), @Args]);
  except
    { an audit hook failed: report its error with the default hook }
    Args.Exc := SysExcInfo;
    Args.ErrMsg := 'Exception ignored in audit hook';
    Args.ObjectRepr := '';
    SysUnraisableHook0(Args);
    Exit;
  end;
  if not Assigned(Hook) then
    Hook := @SysUnraisableHook0;
  try
    Hook(Args);
  except
    { sys.unraisablehook failed: log its error using the default hook }
    if Hook <> TUnraisableHook(@SysUnraisableHook0) then
    begin
      Args.Exc := SysExcInfo;
      Args.ErrMsg := 'Exception ignored in sys.unraisablehook';
      Args.ObjectRepr := '';
      SysUnraisableHook0(Args);
    end;
  end;
end;

{ programs can watch events by adding hooks }
{ ---- audit events ---- }

type
  TAuditEntry = record
    Proc: TAuditHook;
    Method: TAuditMethod;
  end;

var
  { guards the hooks and the interned strings }
  Lock: TRTLCriticalSection;
  AuditHooks: array of TAuditEntry;

{ calls all hooks; one that raises stops the event }
procedure SysAudit(const Event: string; const Args: array of const);
var
  Hooks: array of TAuditEntry;
  I: Integer;
begin
  if AuditHooks = nil then
    Exit;
  { only the reference to the array is copied; it is never changed in place }
  EnterCriticalSection(Lock);
  Hooks := AuditHooks;
  LeaveCriticalSection(Lock);
  for I := 0 to High(Hooks) do
    if Assigned(Hooks[I].Proc) then
      Hooks[I].Proc(Event, Args)
    else
      Hooks[I].Method(Event, Args);
end;

{ one entry holds a plain procedure or a method }
procedure AddAuditEntry(const Entry: TAuditEntry);
var
  Hooks: array of TAuditEntry;
  I: Integer;
begin
  { Invoke existing audit hooks to allow them an opportunity to abort. }
  try
    SysAudit('sys.addaudithook', []);
  except
    on E: Exception do
    begin
      { We do not report errors derived from Exception, and SystemExit is
        not one in Python }
      if (E is EPyError) and (EPyError(E).PyName = 'SystemExit') then
        raise;
      Exit;
    end;
  end;
  EnterCriticalSection(Lock);
  try
    { a new array, for SysAudit may be at work with the old one }
    Hooks := nil;
    SetLength(Hooks, Length(AuditHooks) + 1);
    for I := 0 to High(AuditHooks) do
      Hooks[I] := AuditHooks[I];
    Hooks[High(Hooks)] := Entry;
    AuditHooks := Hooks;
  finally
    LeaveCriticalSection(Lock);
  end;
end;

procedure SysAddAuditHook(Hook: TAuditHook);
var
  Entry: TAuditEntry;
begin
  Entry.Proc := Hook;
  Entry.Method := nil;
  AddAuditEntry(Entry);
end;

procedure SysAddAuditHook(Hook: TAuditMethod);
var
  Entry: TAuditEntry;
begin
  Entry.Proc := nil;
  Entry.Method := Hook;
  AddAuditEntry(Entry);
end;

{ only code that calls the two procedures below is counted }
{ ---- recursion ---- }

var
  RecursionLimit: Integer = 1000;

{ each thread has its own depth }
threadvar
  RecursionDepth: Integer;

function SysGetRecursionLimit: Integer;
begin
  Result := RecursionLimit;
end;

procedure SysSetRecursionLimit(Limit: Integer);
begin
  if Limit < 1 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(
      'recursion limit must be greater or equal than 1');
  { Reject too low new limit if the current recursion depth is higher than
    the new low-water mark. }
  if RecursionDepth >= Limit then
    { DOWNPORT: raise -> error code }
    raise ERecursionError.CreateFmt('cannot set the recursion limit to %d ' +
      'at the recursion depth %d: the limit is too low',
      [Limit, RecursionDepth]);
  RecursionLimit := Limit;
end;

{ raises before the depth is counted, so no Leave call is due then }
procedure SysEnterRecursiveCall(const Where: string);
begin
  if RecursionDepth >= RecursionLimit then
    { DOWNPORT: raise -> error code }
    raise ERecursionError.Create('maximum recursion depth exceeded' +
      Where);
  Inc(RecursionDepth);
end;

procedure SysLeaveRecursiveCall;
begin
  Dec(RecursionDepth);
end;

{ ---- memory ---- }

type
  PInternEntry = ^TInternEntry;
  TInternEntry = record
    Text: string;
    Hash: LongWord;
    Next: PInternEntry;
  end;

{ the table of interned strings }
var
  { a hash table with chains }
  Interned: array of PInternEntry;
  InternCount: Integer = 0;

procedure GrowInterned;
var
  Old: array of PInternEntry;
  P, Next: PInternEntry;
  I, Slot: Integer;
begin
  { a table twice as large; the entries move to their new slots }
  Old := Interned;
  Interned := nil;
  SetLength(Interned, 2 * Length(Old) + 256);
  for I := 0 to High(Old) do
  begin
    P := Old[I];
    while P <> nil do
    begin
      Next := P^.Next;
      Slot := P^.Hash mod LongWord(Length(Interned));
      P^.Next := Interned[Slot];
      Interned[Slot] := P;
      P := Next;
    end;
  end;
end;

procedure ClearInterned;
var
  P, Next: PInternEntry;
  I: Integer;
begin
  for I := 0 to High(Interned) do
  begin
    P := Interned[I];
    while P <> nil do
    begin
      Next := P^.Next;
      Dispose(P);
      P := Next;
    end;
  end;
  Interned := nil;
  InternCount := 0;
end;

{ a simple, fast hash with good spread }
{ FNV-1a }
function HashText(const S: string): LongWord;
var
  I: Integer;
begin
  Result := 2166136261;
  for I := 1 to Length(S) do
    Result := LongWord(QWord(Result xor Ord(S[I])) * 16777619 and
      $FFFFFFFF);
end;

{ the same string for equal texts, so that they share their memory }
function SysIntern(const S: string): string;
var
  H: LongWord;
  P: PInternEntry;
  Slot: Integer;
begin
  { empty strings use no memory at all }
  if S = '' then
    Exit('');
  H := HashText(S);
  EnterCriticalSection(Lock);
  try
    if InternCount >= Length(Interned) then
      GrowInterned;
    Slot := H mod LongWord(Length(Interned));
    P := Interned[Slot];
    while P <> nil do
    begin
      { comparing the hash first saves most text comparisons }
      if (P^.Hash = H) and (P^.Text = S) then
        Exit(P^.Text);
      P := P^.Next;
    end;
    New(P);
    P^.Text := S;
    P^.Hash := H;
    P^.Next := Interned[Slot];
    Interned[Slot] := P;
    Inc(InternCount);
    Result := P^.Text;
  finally
    LeaveCriticalSection(Lock);
  end;
end;

{ an estimate from how the compiler lays out strings and objects }
const
  { TAnsiRec before the characters: code page, element size, reference
    count, length }
  STRING_HEADER = 3 * SizeOf(SizeInt);

function SysGetSizeOf(const S: string): SizeInt;
begin
  if S = '' then
    Result := SizeOf(Pointer)
  else
    { the pointer, the header, the characters and the closing zero }
    Result := SizeOf(Pointer) + STRING_HEADER + Length(S) + 1;
end;

function SysGetSizeOf(Obj: TObject): SizeInt;
begin
  if Obj = nil then
    Result := SizeOf(Pointer)
  else
    Result := Obj.InstanceSize;
end;

function SysGetRefCount(const S: string): SizeInt;
begin
  { constants have a negative count and are never freed }
  Result := StringRefCount(S);
  if (S = '') or (Result < 0) then
    Result := IMMORTAL_REFCOUNT
  { one more for the parameter, as Python counts it }
  else
    Inc(Result);
end;

function SysGetRefCount(const Intf: IInterface): SizeInt;
begin
  if Intf = nil then
    Exit(IMMORTAL_REFCOUNT);
  { what _AddRef returns includes its own reference }
  Result := Intf._AddRef;
  Intf._Release;
end;

{ ---- start and end ---- }

{$IFDEF WINDOWS}
{ the wide command line, as the RTL's arguments may lose characters }
function GetArgv: TStringArray;
var
  Args: PPWideChar;
  Count, I: LongInt;
begin
  Result := nil;
  Args := k_CommandLineToArgv(GetCommandLineW, Count);
  if Args = nil then
    Exit;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Result[I] := UTF8Encode(UnicodeString(Args[I]));
  LocalFree(HLOCAL(Args));
end;

function GetExecutable: string;
var
  Buf: array[0..32767] of WideChar;
  Len: DWORD;
begin
  { 0 stands for the program itself }
  Len := GetModuleFileNameW(0, @Buf[0], Length(Buf));
  if Len > High(Buf) then
    Len := High(Buf);
  Buf[Len] := #0;
  Result := UTF8Encode(UnicodeString(PWideChar(@Buf[0])));
end;
{$ELSE}
function GetArgv: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, argc);
  for I := 0 to argc - 1 do
    Result[I] := argv[I];
end;

function GetExecutable: string;
begin
  { on Linux the name that the system has, elsewhere argv[0] }
  { a name without a path was found through PATH }
  Result := ParamStr(0);
  if (Result <> '') and (Result[1] <> '/') and (Pos('/', Result) = 0) then
    Result := ExeSearch(Result, SysUtils.GetEnvironmentVariable('PATH'));
  if Result <> '' then
    Result := ExpandFileName(Result);
end;
{$ENDIF}

{ sets up the unit when the program starts }
procedure Start;
var
  Errors: string;
begin
  InitCriticalSection(Lock);
  SysArgv := GetArgv;
  SysOrigArgv := System.Copy(SysArgv);
  SysExecutable := GetExecutable;
  SysFlags := Default(TSysFlags);
  SysFlags.HashRandomization := 1;
  SysFlags.IntMaxStrDigits := 4300;
  Errors := StdioErrors;
  Std[0] := CreateStdio(0, False, '<stdin>', Errors);
  Std[1] := CreateStdio(1, True, '<stdout>', Errors);
  Std[2] := CreateStdio(2, True, '<stderr>', 'backslashreplace');
  SysStdin := Std[0];
  SysStdout := Std[1];
  SysStderr := Std[2];
  { from here on this unit reports exceptions that nobody caught }
  ExceptProc := @UnhandledException;
end;

{ Py_FinalizeEx }
procedure Finish;
begin
  Finalizing := True;
  { status 120 says that the last output was lost }
  if not FlushStdFiles then
    ExitCode := 120;
  { the program may have put in its own streams; those are not freed here }
  SysStdin := nil;
  SysStdout := nil;
  SysStderr := nil;
  FreeAndNil(Std[0]);
  FreeAndNil(Std[1]);
  FreeAndNil(Std[2]);
  FreeAndNil(LastExc);
  AuditHooks := nil;
  ClearInterned;
  DoneCriticalSection(Lock);
end;

initialization
  Start;

finalization
  Finish;
end.
