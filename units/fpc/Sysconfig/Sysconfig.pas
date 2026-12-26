unit Sysconfig;

{ Sysconfig - Pascal port of Python's sysconfig module.

  Retranslated from CPython 3.12.13 Lib/sysconfig.py. Everything
  sysconfig reads from the interpreter is a host variable or hook here,
  so a program (or the test harness) can describe any interpreter:

    sys.prefix and friends   SysPrefix, SysBasePrefix, SysExecPrefix,
                             SysBaseExecPrefix, SysExecutable,
                             SysPlatlibdir, SysAbiflags (SysHasAbiflags),
                             SysWinver (SysHasWinver), SysHome
                             (SysHasHome), SysVpath (SysHasVpath),
                             SysVersion, SysVersionMajor/Minor,
                             SysPlatform, SysFramework, SysMaxSize64
    sys.implementation._multiarch  SysMultiarch (SysHasMultiarch)
    os.name                  ScOsName ('posix' or 'nt'; os.path is
                             OsPath's posix or nt flavour to match)
    os.environ               ScEnvironHook
    os.uname()               ScUnameHook (False: no os.uname)
    os.getcwd()              ScGetCwdHook
    os.path.isfile()         ScIsFileHook
    _imp.extension_suffixes  ScExtSuffixesHook
    _sysconfigdata_<...>     ScBuildVarsHook (False: ModuleNotFoundError)

  Python computes part of its state when the module is imported;
  ReloadSysconfig recomputes it (importlib.reload), and the
  initialization section calls it once with the host defaults.

  Values of the config dictionaries are TScValue: None, a Python int
  (kept as its normalised decimal text, so no size limit) or a str.
  Functions that return a dictionary return a new TScDict the caller
  frees (Python hands out the module's own dict for get_config_vars()
  and get_paths(expand=False); changing it changed the module).

  Errors are raised as the Python exception: ESysconfigKeyError (the
  message is the key's repr, as str(KeyError) gives),
  ESysconfigAttributeError, ESysconfigValueError, ESysconfigTypeError,
  ESysconfigIndexError, ESysconfigModuleNotFoundError and
  ESysconfigOSError; PyName gives the Python name.

  Documented gaps and adaptations:
  - get_platform() on Darwin (_osx_support) and AIX (_aix_support)
    raise ESysconfigNotImplemented; _init_config_vars skips the Darwin
    _osx_support.customize_config_vars step.
  - os.path.realpath: the posix flavour is posixpath.realpath (symlinks
    are resolved through lstat/readlink on a UNIX host; elsewhere no
    component is a link); the nt flavour is ntpath's abspath fallback
    over ScGetCwdHook, as on a host without nt._getfinalpathname.
  - posixpath.expanduser without HOME and '~user' forms need the users of
    the system: they expand in a program that uses the PwdX unit, and are
    returned unchanged without it (as in OsPath).
  - str.format (used by _subst_vars) supports field names, the !r !s !a
    conversions and the fill/align/sign/zero/width/grouping/precision
    format spec for str and int with types '', 's' and 'd'; positional
    fields raise IndexError as Python does with no positional
    arguments; attribute/index field names, nested replacement fields
    in a spec and other presentation types raise
    ESysconfigNotImplemented.
  - Python's str.strip/lower/\s/\d handle Unicode; here they act on
    ASCII.
  - _parse_makefile and expand_makefile_vars never return on a
    reference cycle (A=$(B), B=$(A)), exactly as in CPython.
  - The default ScBuildVarsHook has no _sysconfigdata module (a Pascal
    program has no build-time Makefile); it supplies prefix,
    exec_prefix, VERSION, SIZEOF_VOID_P and EXT_SUFFIX so
    get_config_vars() works on a POSIX host. The default SysVersion
    names the ported CPython (3.12) and the compiler. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, OsPath;

type
  ESysconfigError = class(Exception)
  public
    function PyName: string; virtual;
  end;
  ESysconfigKeyError = class(ESysconfigError)
  public
    function PyName: string; override;
  end;
  ESysconfigAttributeError = class(ESysconfigError)
  public
    function PyName: string; override;
  end;
  ESysconfigValueError = class(ESysconfigError)
  public
    function PyName: string; override;
  end;
  ESysconfigTypeError = class(ESysconfigError)
  public
    function PyName: string; override;
  end;
  ESysconfigIndexError = class(ESysconfigError)
  public
    function PyName: string; override;
  end;
  ESysconfigModuleNotFoundError = class(ESysconfigError)
  public
    function PyName: string; override;
  end;
  ESysconfigOSError = class(ESysconfigError)
  public
    Errno: Integer;
    function PyName: string; override;
  end;
  ESysconfigNotImplemented = class(ESysconfigError)
  public
    function PyName: string; override;
  end;

  TScKind = (skNone, skInt, skStr);

  TScValue = record
    Kind: TScKind;
    S: string;   { skInt: normalised decimal digits; skStr: the text }
  end;
  TScValueArray = array of TScValue;

  { an insertion-ordered str -> value dict }
  TScDict = class
  private
    FKeys: TStringArray;
    FVals: TScValueArray;
    FCount: Integer;
    function GetKey(I: Integer): string;
    function GetVal(I: Integer): TScValue;
  public
    function IndexOf(const Key: string): Integer;
    function Has(const Key: string): Boolean;
    function Get(const Key: string; out V: TScValue): Boolean;
    { KeyError when missing }
    function Item(const Key: string): TScValue;
    procedure Put(const Key: string; const V: TScValue);
    procedure PutStr(const Key, S: string);
    procedure Delete(const Key: string);
    procedure Clear;
    procedure Assign(Src: TScDict);
    function Clone: TScDict;
    function Repr: string;
    property Count: Integer read FCount;
    property Keys[I: Integer]: string read GetKey;
    property Values[I: Integer]: TScValue read GetVal;
  end;

  TScUname = record
    SysName, NodeName, Release, Version, Machine: string;
  end;

  TScEnvironFunc = function(const Name: string; out Value: string): Boolean;
  TScUnameFunc = function(out U: TScUname): Boolean;
  TScGetCwdFunc = function: string;
  TScIsFileFunc = function(const Path: string): Boolean;
  TScExtSuffixesFunc = function: TStringArray;
  { fill Vars with the module's build_time_vars; False: no such module }
  TScBuildVarsFunc = function(const ModuleName: string;
    Vars: TScDict): Boolean;

var
  ScOsName: string;
  SysPrefix, SysBasePrefix, SysExecPrefix, SysBaseExecPrefix: string;
  SysExecutable: string;
  SysPlatlibdir: string;
  SysHasAbiflags: Boolean;
  SysAbiflags: string;
  SysHasWinver: Boolean;
  SysWinver: string;
  SysHasHome: Boolean;      { sys._home set and not None }
  SysHome: string;
  SysHasVpath: Boolean;
  SysVpath: string;
  SysVersion: string;
  SysVersionMajor, SysVersionMinor: Integer;
  SysHasMultiarch: Boolean;
  SysMultiarch: string;
  SysPlatform: string;
  SysFramework: string;     { sys._framework (Darwin); '' = none }
  SysMaxSize64: Boolean;

  ScEnvironHook: TScEnvironFunc;
  ScUnameHook: TScUnameFunc;
  ScGetCwdHook: TScGetCwdFunc;
  ScIsFileHook: TScIsFileFunc;
  ScExtSuffixesHook: TScExtSuffixesFunc;
  ScBuildVarsHook: TScBuildVarsFunc;

function ScNone: TScValue;
function ScInt(const Digits: string): TScValue;
function ScIntOf(N: Int64): TScValue;
function ScStr(const S: string): TScValue;
{ Python str() and repr() of a value }
function ScToStr(const V: TScValue): string;
function ScRepr(const V: TScValue): string;
function PyStrRepr(const S: string): string;
{ int(S) as Python parses a str; Digits gets the normalised value }
function PyIntParse(const S: string; out Digits: string): Boolean;

{ importlib.reload(sysconfig): recompute the import-time state }
procedure ReloadSysconfig;

function IsPythonBuild: Boolean;
function GetSchemeNames: TStringArray;
function GetPathNames: TStringArray;
function GetPreferredScheme(const Key: string): string;
function GetDefaultScheme: string;
{ the scheme get_paths/get_path use when none is passed: bound when the
  module was (re)loaded }
function BoundDefaultScheme: string;
{ caller frees; Vars may be nil and is extended in place like Python }
function GetPaths: TScDict; overload;
function GetPaths(const Scheme: string; Vars: TScDict = nil;
  Expand: Boolean = True): TScDict; overload;
function GetPath(const Name: string): string; overload;
function GetPath(const Name, Scheme: string; Vars: TScDict = nil;
  Expand: Boolean = True): string; overload;
{ caller frees }
function GetConfigVars: TScDict; overload;
function GetConfigVars(const Names: array of string): TScValueArray;
  overload;
function GetConfigVar(const Name: string): TScValue;
function GetPlatform: string;
function GetPythonVersion: string;
function GetMakefileFilename: string;
function GetConfigHFilename: string;
function GetSysconfigdataName: string;
{ _getuserbase(); False for None }
function GetUserBase(out Base: string): Boolean;
{ _parse_makefile: Vars nil gives a new dict (caller frees), else Vars
  is updated and returned }
function ParseMakefile(const FileName: string; Vars: TScDict = nil;
  KeepUnresolved: Boolean = True): TScDict;
{ parse_config_h over a file's text (lines end at #10) or a file }
function ParseConfigHText(const Text: string; Vars: TScDict = nil): TScDict;
function ParseConfigH(const FileName: string; Vars: TScDict = nil): TScDict;
function ExpandMakefileVars(const S: string; Vars: TScDict): string;
{ _subst_vars }
function SubstVars(const S: string; LocalVars: TScDict): string;

{ legacy helpers over the new API }
function GetPrefix: string;
function GetConfigVar(const Name: string; out Value: string): Boolean;
  overload;

implementation

{$IFDEF UNIX}
uses
  BaseUnix;
{$ENDIF}

{ variables that stay strings although they look like numbers }
const
  ALWAYS_STR: array[0..0] of string = ('MACOSX_DEPLOYMENT_TARGET');
  { the path names of a scheme }
  SCHEME_KEYS: array[0..6] of string = ('stdlib', 'platstdlib', 'purelib',
    'platlib', 'include', 'scripts', 'data');

{ a scheme is a set of path templates }
type
  TSchemeEntry = record
    Name: string;
    Dict: TScDict;
  end;

  { inside SubstVars only: a name without a value }
  EFmtKeyError = class(Exception)
  public
    Key: string;
  end;

{ the state of the module, made by ReloadSysconfig }
var
  FSchemes: array of TSchemeEntry;
  FHasUserBase: Boolean;
  FPyVersion, FPyVersionShort, FPyVersionShortNoDot: string;
  FBasePrefix, FBaseExecPrefix: string;
  FConfigVars: TScDict;          { nil: None }
  FConfigInitialized: Boolean;
  FRetired: TList;               { replaced config dicts }
  FProjectBase: string;
  FPythonBuild: Boolean;
  FDefaultScheme: string;
  FRealPathNt: Boolean;          { os.path.realpath bound at import }

{ the names that the exceptions have in Python }
{ ---- exceptions ---- }

function ESysconfigError.PyName: string;
begin
  Result := 'Exception';
end;

function ESysconfigKeyError.PyName: string;
begin
  Result := 'KeyError';
end;

function ESysconfigAttributeError.PyName: string;
begin
  Result := 'AttributeError';
end;

function ESysconfigValueError.PyName: string;
begin
  Result := 'ValueError';
end;

function ESysconfigTypeError.PyName: string;
begin
  Result := 'TypeError';
end;

function ESysconfigIndexError.PyName: string;
begin
  Result := 'IndexError';
end;

function ESysconfigModuleNotFoundError.PyName: string;
begin
  Result := 'ModuleNotFoundError';
end;

function ESysconfigOSError.PyName: string;
begin
  { 2 is ENOENT }
  if Errno = 2 then
    Result := 'FileNotFoundError'
  else
    Result := 'OSError';
end;

function ESysconfigNotImplemented.PyName: string;
begin
  Result := 'NotImplementedError';
end;

{ the message of a KeyError is the repr of the key }
procedure RaiseKey(const Key: string);
begin
  raise ESysconfigKeyError.Create(PyStrRepr(Key));
end;

{ ---- values ---- }

{ the three kinds of values: None, integers kept as digits, strings }
function ScNone: TScValue;
begin
  Result.Kind := skNone;
  Result.S := '';
end;

function ScInt(const Digits: string): TScValue;
begin
  Result.Kind := skInt;
  Result.S := Digits;
end;

function ScIntOf(N: Int64): TScValue;
begin
  Result := ScInt(IntToStr(N));
end;

function ScStr(const S: string): TScValue;
begin
  Result.Kind := skStr;
  Result.S := S;
end;

{ str() of a value }
function ScToStr(const V: TScValue): string;
begin
  case V.Kind of
    skNone: Result := 'None';
  else
    Result := V.S;
  end;
end;

{ repr() of a string; bytes above 127 are taken as printable }
function PyStrRepr(const S: string): string;
var
  Q: Char;
  I: Integer;
  C: Char;
  Body: string;
begin
  { double quotes only if the text has a single quote and no double one }
  if (Pos('''', S) > 0) and (Pos('"', S) = 0) then
    Q := '"'
  else
    Q := '''';
  Body := '';
  for I := 1 to Length(S) do
  begin
    C := S[I];
    case C of
      '\': Body := Body + '\\';
      #9: Body := Body + '\t';
      #10: Body := Body + '\n';
      #13: Body := Body + '\r';
      #0..#8, #11, #12, #14..#31, #127:
        Body := Body + '\x' + LowerCase(IntToHex(Ord(C), 2));
    else
      if C = Q then
        Body := Body + '\' + Q
      else
        Body := Body + C;
    end;
  end;
  Result := Q + Body + Q;
end;

function ScRepr(const V: TScValue): string;
begin
  case V.Kind of
    skNone: Result := 'None';
    skInt: Result := V.S;
  else
    Result := PyStrRepr(V.S);
  end;
end;

function TypeName(const V: TScValue): string;
begin
  case V.Kind of
    skNone: Result := 'NoneType';
    skInt: Result := 'int';
  else
    Result := 'str';
  end;
end;

{ ---- Python string helpers (ASCII) ---- }

{ the white space of str.strip(), ASCII part }
function IsPySpace(C: Char): Boolean;
begin
  Result := C in [' ', #9, #10, #11, #12, #13, #28..#31];
end;

function PyStrip(const S: string): string;
var
  A, B: Integer;
begin
  A := 1;
  B := Length(S);
  while (A <= B) and IsPySpace(S[A]) do
    Inc(A);
  while (B >= A) and IsPySpace(S[B]) do
    Dec(B);
  Result := Copy(S, A, B - A + 1);
end;

function PyRStripChars(const S, Chars: string): string;
var
  B: Integer;
begin
  B := Length(S);
  while (B >= 1) and (Pos(S[B], Chars) > 0) do
    Dec(B);
  Result := Copy(S, 1, B);
end;

{ the length test spares a copy when S is too short }
function StartsWith(const S, Prefix: string): Boolean;
begin
  Result := (Length(S) >= Length(Prefix)) and
    (Copy(S, 1, Length(Prefix)) = Prefix);
end;

{ int(S): False if the text is no integer; the digits have no limit }
function PyIntParse(const S: string; out Digits: string): Boolean;
var
  T: string;
  I: Integer;
  Neg: Boolean;
begin
  Digits := '';
  T := PyStrip(S);
  Neg := False;
  I := 1;
  if (I <= Length(T)) and (T[I] in ['+', '-']) then
  begin
    Neg := T[I] = '-';
    Inc(I);
  end;
  if (I > Length(T)) or not (T[I] in ['0'..'9']) then
    { a digit must follow the sign }
    Exit(False);
  while I <= Length(T) do
  begin
    if T[I] in ['0'..'9'] then
      Digits := Digits + T[I]
    else if (T[I] = '_') and (I < Length(T)) and (T[I + 1] in ['0'..'9'])
      then
      { a single underscore between digits }
    else
    begin
      Digits := '';
      Exit(False);
    end;
    Inc(I);
  end;
  { leading zeros do not count, and there is no -0 }
  I := 1;
  while (I < Length(Digits)) and (Digits[I] = '0') do
    Inc(I);
  Digits := Copy(Digits, I, MaxInt);
  if Neg and (Digits <> '0') then
    Digits := '-' + Digits;
  Result := True;
end;

{ the names in ALWAYS_STR }
function InAlwaysStr(const N: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(ALWAYS_STR) do
    if ALWAYS_STR[I] = N then
      Exit(True);
  Result := False;
end;

{ a small dict that keeps the order of its keys }
{ ---- TScDict ---- }

function TScDict.GetKey(I: Integer): string;
begin
  Result := FKeys[I];
end;

function TScDict.GetVal(I: Integer): TScValue;
begin
  Result := FVals[I];
end;

{ a linear search; the dicts have some hundred entries at most }
function TScDict.IndexOf(const Key: string): Integer;
var
  I: Integer;
begin
  for I := 0 to FCount - 1 do
    if FKeys[I] = Key then
      Exit(I);
  Result := -1;
end;

function TScDict.Has(const Key: string): Boolean;
begin
  Result := IndexOf(Key) >= 0;
end;

{ False and None if the key is missing }
function TScDict.Get(const Key: string; out V: TScValue): Boolean;
var
  I: Integer;
begin
  I := IndexOf(Key);
  Result := I >= 0;
  if Result then
    V := FVals[I]
  else
    V := ScNone;
end;

{ a missing key is an error here }
function TScDict.Item(const Key: string): TScValue;
begin
  if not Get(Key, Result) then
    RaiseKey(Key);
end;

{ replaces a value or adds one at the end }
procedure TScDict.Put(const Key: string; const V: TScValue);
var
  I: Integer;
begin
  I := IndexOf(Key);
  if I >= 0 then
  begin
    FVals[I] := V;
    Exit;
  end;
  { grow in large steps, as many entries are added one by one }
  if FCount = Length(FKeys) then
  begin
    SetLength(FKeys, FCount * 2 + 8);
    SetLength(FVals, FCount * 2 + 8);
  end;
  FKeys[FCount] := Key;
  FVals[FCount] := V;
  Inc(FCount);
end;

procedure TScDict.PutStr(const Key, S: string);
begin
  Put(Key, ScStr(S));
end;

procedure TScDict.Delete(const Key: string);
var
  I, J: Integer;
begin
  I := IndexOf(Key);
  if I < 0 then
    Exit;
  { close the gap, so that the order stays }
  for J := I to FCount - 2 do
  begin
    FKeys[J] := FKeys[J + 1];
    FVals[J] := FVals[J + 1];
  end;
  Dec(FCount);
  { let go of the strings in the free slot }
  FKeys[FCount] := '';
  FVals[FCount] := ScNone;
end;

procedure TScDict.Clear;
begin
  FKeys := nil;
  FVals := nil;
  FCount := 0;
end;

procedure TScDict.Assign(Src: TScDict);
var
  I: Integer;
begin
  Clear;
  for I := 0 to Src.Count - 1 do
    Put(Src.Keys[I], Src.Values[I]);
end;

{ the caller frees the copy }
function TScDict.Clone: TScDict;
begin
  Result := TScDict.Create;
  Result.Assign(Self);
end;

function TScDict.Repr: string;
var
  I: Integer;
begin
  Result := '{';
  for I := 0 to FCount - 1 do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PyStrRepr(FKeys[I]) + ': ' + ScRepr(FVals[I]);
  end;
  Result := Result + '}';
end;

{ the answers of the real system; tests put other functions in place }
{ ---- host defaults ---- }

function DefaultEnviron(const Name: string; out Value: string): Boolean;
var
  I, P: Integer;
  E: string;
begin
  { Windows also has names that start with =, which are skipped }
  for I := 1 to GetEnvironmentVariableCount do
  begin
    E := GetEnvironmentString(I);
    P := Pos('=', E);
    if (P > 1) and (Copy(E, 1, P - 1) = Name) then
    begin
      Value := Copy(E, P + 1, MaxInt);
      Exit(True);
    end;
  end;
  Value := '';
  Result := False;
end;

{$IFDEF UNIX}
{ os.uname() }
function DefaultUname(out U: TScUname): Boolean;
var
  N: UtsName;
begin
  U := Default(TScUname);
  if FpUname(N) <> 0 then
    Exit(False);
  U.SysName := StrPas(PChar(@N.Sysname[0]));
  U.NodeName := StrPas(PChar(@N.Nodename[0]));
  U.Release := StrPas(PChar(@N.Release[0]));
  U.Version := StrPas(PChar(@N.Version[0]));
  U.Machine := StrPas(PChar(@N.Machine[0]));
  Result := True;
end;
{$ELSE}
function DefaultUname(out U: TScUname): Boolean;
begin
  U := Default(TScUname);
  Result := False;
end;
{$ENDIF}

function DefaultGetCwd: string;
begin
  Result := GetCurrentDir;
end;

{ only plain files, not directories }
function DefaultIsFile(const Path: string): Boolean;
begin
  Result := FileExists(Path) and not DirectoryExists(Path);
end;

{ the endings of extension modules }
function DefaultExtSuffixes: TStringArray;
begin
  Result := nil;
  SetLength(Result, 1);
  {$IFDEF WINDOWS}
  Result[0] := '.pyd';
  {$ELSE}
  Result[0] := '.so';
  {$ENDIF}
end;

{ stands for the variables that a build of CPython leaves in a module }
function DefaultBuildVars(const ModuleName: string; Vars: TScDict): Boolean;
begin
  if ModuleName = '' then
    Exit(False);
  Vars.PutStr('prefix', PosixPathLib.NormPath(SysPrefix));
  Vars.PutStr('exec_prefix', PosixPathLib.NormPath(SysExecPrefix));
  Vars.PutStr('VERSION', Format('%d.%d', [SysVersionMajor, SysVersionMinor]));
  Vars.Put('SIZEOF_VOID_P', ScIntOf(SizeOf(Pointer)));
  Vars.PutStr('EXT_SUFFIX', '.so');
  Result := True;
end;

{ ---- os.path, as bound by os.name ---- }

{ the paths follow ScOsName, so any system can be asked about }
function PL: TPathLib;
begin
  if ScOsName = 'nt' then
    Result := NtPathLib
  else
    Result := PosixPathLib;
end;

{ the environment, through the hook }
function EnvGet(const Name: string; out Value: string): Boolean;
begin
  Result := ScEnvironHook(Name, Value);
end;

function EnvHas(const Name: string): Boolean;
var
  V: string;
begin
  Result := ScEnvironHook(Name, V);
end;

{ os.path.expanduser for POSIX, with the hooks for the environment }
function PosixExpandUser(const Path: string): string;
var
  I: Integer;
  UserHome: string;
begin
  if not StartsWith(Path, '~') then
    Exit(Path);
  I := 2;
  { the user name ends at the first slash }
  while (I <= Length(Path)) and (Path[I] <> '/') do
    Inc(I);
  { I is the index of the separator, or Length+1 }
  { ~name: look the user up; unknown ones leave the path as it is }
  if I <> 2 then
  begin
    if not (Assigned(OsPath.UserHomeHook) and
      OsPath.UserHomeHook(Copy(Path, 2, I - 2), UserHome)) then
      Exit(Path);
  end
  { ~ alone: HOME first, then the password database }
  else if not EnvGet('HOME', UserHome) then
    if not (Assigned(OsPath.UserHomeHook) and
      OsPath.UserHomeHook('', UserHome)) then
      Exit(Path);
  { no double slash where the parts meet }
  UserHome := PyRStripChars(UserHome, '/');
  Result := UserHome + Copy(Path, I, MaxInt);
  if Result = '' then
    Result := '/';
end;

{ the same for Windows, from USERPROFILE or HOMEDRIVE and HOMEPATH }
function NtExpandUser(const Path: string): string;
var
  I, N: Integer;
  UserHome, Drive, HomePath, Target, Current: string;
begin
  if not StartsWith(Path, '~') then
    Exit(Path);
  I := 2;
  N := Length(Path);
  while (I <= N) and not (Path[I] in ['\', '/']) do
    Inc(I);
  { USERPROFILE is enough by itself }
  if EnvGet('USERPROFILE', UserHome) then
  else if not EnvGet('HOMEPATH', HomePath) then
    Exit(Path)
  else
  begin
    if not EnvGet('HOMEDRIVE', Drive) then
      Drive := '';
    UserHome := NtPathLib.Join([Drive, HomePath]);
  end;
  { ~name: the directory beside the current user's }
  if I <> 2 then
  begin
    Target := Copy(Path, 2, I - 2);
    if not EnvGet('USERNAME', Current) then
      Current := #0'None';
    if Target <> Current then
    begin
      { only if the home directory ends with the name of the user }
      if Current <> NtPathLib.BaseName(UserHome) then
        Exit(Path);
      UserHome := NtPathLib.Join([NtPathLib.DirName(UserHome), Target]);
    end;
  end;
  Result := UserHome + Copy(Path, I, MaxInt);
end;

{ the form for the system that is asked about }
function ExpandUser(const Path: string): string;
begin
  if ScOsName = 'nt' then
    Result := NtExpandUser(Path)
  else
    Result := PosixExpandUser(Path);
end;

{ posixpath._joinrealpath (non-strict) }
{ follows links part by part; Seen knows the links on the way }
function PosixJoinRealPath(Path, Rest: string; Seen: TStringList;
  out Ok: Boolean): string;
var
  Name, NewPath, Target: string;
  P, Idx: Integer;
  IsLink: Boolean;
  Pair: TStringPair;
  {$IFDEF UNIX}
  St: Stat;
  {$ENDIF}
begin
  Ok := True;
  { an absolute rest starts again at the root }
  if PosixPathLib.IsAbs(Rest) then
  begin
    Rest := Copy(Rest, 2, MaxInt);
    Path := '/';
  end;
  while Rest <> '' do
  begin
    { take the next part of the path }
    P := Pos('/', Rest);
    if P = 0 then
    begin
      Name := Rest;
      Rest := '';
    end
    else
    begin
      Name := Copy(Rest, 1, P - 1);
      Rest := Copy(Rest, P + 1, MaxInt);
    end;
    { empty parts and dots change nothing }
    if (Name = '') or (Name = '.') then
      Continue;
    { one level up; at the start of a relative path it is kept }
    if Name = '..' then
    begin
      if Path <> '' then
      begin
        Pair := PosixPathLib.Split(Path);
        Path := Pair.Head;
        if Pair.Tail = '..' then
          Path := PosixPathLib.Join([Path, '..', '..']);
      end
      else
        Path := '..';
      Continue;
    end;
    NewPath := PosixPathLib.Join([Path, Name]);
    IsLink := False;
    {$IFDEF UNIX}
    { a file that is missing or cannot be read counts as no link }
    if FpLstat(NewPath, St) = 0 then
      IsLink := fpS_ISLNK(St.st_mode);
    {$ENDIF}
    if not IsLink then
    begin
      Path := NewPath;
      Continue;
    end;
    { a link that was seen before: use its target }
    Idx := Seen.IndexOfName(NewPath);
    if Idx >= 0 then
    begin
      Path := Seen.ValueFromIndex[Idx];
      { still being resolved, so the links form a circle }
      if Path <> #0 then
        Continue;
      Ok := False;
      Exit(PosixPathLib.Join([NewPath, Rest]));
    end;
    { #0 marks a link that is being resolved }
    Seen.Add(NewPath + Seen.NameValueSeparator + #0);
    Target := '';
    {$IFDEF UNIX}
    Target := FpReadLink(NewPath);
    {$ENDIF}
    { the target may hold links itself }
    Path := PosixJoinRealPath(Path, Target, Seen, Ok);
    if not Ok then
      Exit(PosixPathLib.Join([Path, Rest]));
    { now the target is known }
    Idx := Seen.IndexOfName(NewPath);
    Seen[Idx] := NewPath + Seen.NameValueSeparator + Path;
  end;
  Result := Path;
end;

function PosixRealPath(const FileName: string): string;
var
  Seen: TStringList;
  Ok: Boolean;
begin
  { the list maps links to targets, with #1 between them }
  Seen := TStringList.Create;
  try
    Seen.NameValueSeparator := #1;
    Seen.CaseSensitive := True;
    Result := PosixJoinRealPath('', FileName, Seen, Ok);
  finally
    Seen.Free;
  end;
  Result := PosixPathLib.AbsPathCwd(Result, ScGetCwdHook());
end;

{ os.path.realpath as bound at import; never raises OSError here }
function SafeRealPath(const P: string): string;
begin
  { the choice is made at load time, as in Python }
  if FRealPathNt then
    Result := NtPathLib.AbsPathCwd(P, ScGetCwdHook())
  else
    Result := PosixRealPath(P);
end;

{ ---- str.format (the subset _subst_vars needs) ---- }

{ the number of characters, not bytes }
function Utf8Len(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    if (Ord(S[I]) and $C0) <> $80 then
      Inc(Result);
end;

{ the first N characters }
function Utf8Head(const S: string; N: Integer): string;
var
  I, K: Integer;
begin
  K := 0;
  for I := 1 to Length(S) do
    if (Ord(S[I]) and $C0) <> $80 then
    begin
      if K = N then
        Exit(Copy(S, 1, I - 1));
      Inc(K);
    end;
  Result := S;
end;

{ the same with all bytes above 127 escaped }
function AsciiRepr(const S: string): string;
var
  R: string;
  I: Integer;
begin
  R := PyStrRepr(S);
  Result := '';
  for I := 1 to Length(R) do
    if Ord(R[I]) >= $80 then
      Result := Result + '\x' + LowerCase(IntToHex(Ord(R[I]), 2))
    else
      Result := Result + R[I];
end;

{ puts Sep after each three digits, counted from the right }
function GroupDigits(const D: string; Sep: Char): string;
var
  I, K: Integer;
begin
  Result := '';
  K := 0;
  for I := Length(D) downto 1 do
  begin
    if (K > 0) and (K mod 3 = 0) then
      Result := Sep + Result;
    Result := D[I] + Result;
    Inc(K);
  end;
end;

{ format(V, Spec); options no scheme can need raise an error }
function ApplySpec(const V: TScValue; const Spec: string): string;
var
  I: Integer;
  Fill, Align, Sign, Grouping, PType: Char;
  HasFill, ZeroPad, HasPrec: Boolean;
  Width, Prec, Pad, L: Integer;
  Body, SignStr, Digits, TName: string;
begin
  { no spec: just str() }
  if Spec = '' then
    Exit(ScToStr(V));
  TName := TypeName(V);
  if V.Kind = skNone then
    raise ESysconfigTypeError.Create(
      'unsupported format string passed to NoneType.__format__');
  I := 1;
  Fill := ' ';
  HasFill := False;
  Align := #0;
  { a fill character counts only when an align sign follows }
  if (Length(Spec) >= 2) and (Spec[2] in ['<', '>', '=', '^']) then
  begin
    Fill := Spec[1];
    HasFill := True;
    Align := Spec[2];
    I := 3;
  end
  else if Spec[1] in ['<', '>', '=', '^'] then
  begin
    Align := Spec[1];
    I := 2;
  end;
  { the parts follow in a fixed order, each may be missing }
  Sign := #0;
  if (I <= Length(Spec)) and (Spec[I] in ['+', '-', ' ']) then
  begin
    Sign := Spec[I];
    Inc(I);
  end;
  if (I <= Length(Spec)) and (Spec[I] in ['z', '#']) then
    raise ESysconfigNotImplemented.Create('format spec flag ' + Spec[I]);
  ZeroPad := False;
  if (I <= Length(Spec)) and (Spec[I] = '0') then
  begin
    ZeroPad := True;
    Inc(I);
  end;
  Width := -1;
  while (I <= Length(Spec)) and (Spec[I] in ['0'..'9']) do
  begin
    if Width < 0 then
      Width := 0;
    Width := Width * 10 + Ord(Spec[I]) - Ord('0');
    Inc(I);
  end;
  Grouping := #0;
  if (I <= Length(Spec)) and (Spec[I] in [',', '_']) then
  begin
    Grouping := Spec[I];
    Inc(I);
  end;
  HasPrec := False;
  Prec := 0;
  { a point needs digits after it }
  if (I <= Length(Spec)) and (Spec[I] = '.') then
  begin
    Inc(I);
    if (I > Length(Spec)) or not (Spec[I] in ['0'..'9']) then
      raise ESysconfigValueError.Create('Format specifier missing precision');
    HasPrec := True;
    while (I <= Length(Spec)) and (Spec[I] in ['0'..'9']) do
    begin
      Prec := Prec * 10 + Ord(Spec[I]) - Ord('0');
      Inc(I);
    end;
  end;
  PType := #0;
  { one letter at most may be left }
  if I <= Length(Spec) then
  begin
    if I < Length(Spec) then
      raise ESysconfigValueError.Create('Invalid format specifier ''' + Spec +
        ''' for object of type ''' + TName + '''');
    PType := Spec[I];
  end;
  { the 0 flag: zeros between the sign and the number }
  if ZeroPad and not HasFill then
  begin
    Fill := '0';
    if Align = #0 then
      Align := '=';
  end;
  { strings take fewer options than numbers }
  if V.Kind = skStr then
  begin
    if not (PType in [#0, 's']) then
      raise ESysconfigValueError.Create('Unknown format code ''' + PType +
        ''' for object of type ''str''');
    if Sign <> #0 then
      raise ESysconfigValueError.Create(
        'Sign not allowed in string format specifier');
    if Grouping <> #0 then
      raise ESysconfigValueError.Create('Cannot specify ''' + Grouping +
        ''' with ''s''.');
    if Align = '=' then
      raise ESysconfigValueError.Create(
        '''='' alignment not allowed in string format specifier');
    Body := V.S;
    { the precision cuts a string }
    if HasPrec then
      Body := Utf8Head(Body, Prec);
    SignStr := '';
    if Align = #0 then
      Align := '<';
  end
  { integers }
  else
  begin
    if PType in ['b', 'c', 'o', 'x', 'X', 'n', 'e', 'E', 'f', 'F', 'g', 'G',
      '%'] then
      raise ESysconfigNotImplemented.Create('format type ' + PType);
    if not (PType in [#0, 'd']) then
      raise ESysconfigValueError.Create('Unknown format code ''' + PType +
        ''' for object of type ''int''');
    if HasPrec then
      raise ESysconfigValueError.Create(
        'Precision not allowed in integer format specifier');
    { take the sign off, so that the padding can go after it }
    Digits := V.S;
    SignStr := '';
    if StartsWith(Digits, '-') then
    begin
      SignStr := '-';
      Digits := Copy(Digits, 2, MaxInt);
    end
    else if Sign = '+' then
      SignStr := '+'
    else if Sign = ' ' then
      SignStr := ' ';
    if Grouping <> #0 then
      Digits := GroupDigits(Digits, Grouping);
    Body := Digits;
    if Align = #0 then
      Align := '>';
  end;
  { no width, no padding }
  if Width < 0 then
    Width := 0;
  L := Utf8Len(SignStr + Body);
  Pad := Width - L;
  if Pad <= 0 then
    Exit(SignStr + Body);
  case Align of
    '<': Result := SignStr + Body + StringOfChar(Fill, Pad);
    '>': Result := StringOfChar(Fill, Pad) + SignStr + Body;
    '^': Result := StringOfChar(Fill, Pad div 2) + SignStr + Body +
      StringOfChar(Fill, Pad - Pad div 2);
  else
    { '=': padding after the sign }
    if (V.Kind = skInt) and (Fill = '0') and (Grouping <> #0) then
      raise ESysconfigNotImplemented.Create('zero padding with grouping');
    Result := SignStr + StringOfChar(Fill, Pad) + Body;
  end;
end;

{ s.format(**Vars) or s.format(**os.environ); a missing key raises
  EFmtKeyError }
{ replaces each field in braces by its value }
function FormatMap(const S: string; Vars: TScDict; UseEnv: Boolean): string;
var
  I, N, Depth, J: Integer;
  C: Char;
  Field, Name, Conv, Spec, EnvV: string;
  P: Integer;
  V: TScValue;
  E: EFmtKeyError;
begin
  Result := '';
  I := 1;
  N := Length(S);
  while I <= N do
  begin
    C := S[I];
    if C = '{' then
    begin
      { a doubled brace stands for one }
      if (I < N) and (S[I + 1] = '{') then
      begin
        Result := Result + '{';
        Inc(I, 2);
        Continue;
      end;
      { find the matching brace }
      { J stops at the brace that closes the field }
      Depth := 1;
      J := I + 1;
      while (J <= N) and (Depth > 0) do
      begin
        if S[J] = '{' then
          Inc(Depth)
        else if S[J] = '}' then
          Dec(Depth);
        if Depth > 0 then
          Inc(J);
      end;
      if Depth > 0 then
        raise ESysconfigValueError.Create(
          'expected ''}'' before end of string');
      { the text between the braces }
      Field := Copy(S, I + 1, J - I - 1);
      I := J + 1;
      { split name ! conv : spec }
      P := 1;
      while (P <= Length(Field)) and not (Field[P] in ['!', ':']) do
      begin
        if Field[P] in ['.', '['] then
          raise ESysconfigNotImplemented.Create(
            'attribute or index field names');
        Inc(P);
      end;
      Name := Copy(Field, 1, P - 1);
      Conv := '';
      Spec := '';
      { a conversion is a single letter after the ! }
      if (P <= Length(Field)) and (Field[P] = '!') then
      begin
        if P + 1 > Length(Field) then
          raise ESysconfigValueError.Create(
            'end of string while looking for conversion specifier');
        Conv := Field[P + 1];
        P := P + 2;
        if (P <= Length(Field)) and (Field[P] <> ':') then
          raise ESysconfigValueError.Create(
            'expected '':'' after conversion specifier');
      end;
      if (P <= Length(Field)) and (Field[P] = ':') then
        Spec := Copy(Field, P + 1, MaxInt);
      if (Pos('{', Spec) > 0) then
        raise ESysconfigNotImplemented.Create('nested replacement fields');
      { no positional arguments are ever given }
      if (Name = '') or (Name[1] in ['0'..'9']) then
        raise ESysconfigIndexError.Create('Replacement index ' +
          IntToStr(StrToIntDef(Name, 0)) +
          ' out of range for positional args tuple');
      { the values come from the environment or from the dict }
      if UseEnv then
      begin
        if not EnvGet(Name, EnvV) then
        begin
          E := EFmtKeyError.Create(Name);
          E.Key := Name;
          raise E;
        end;
        V := ScStr(EnvV);
      end
      else if not Vars.Get(Name, V) then
      begin
        E := EFmtKeyError.Create(Name);
        E.Key := Name;
        raise E;
      end;
      { the conversion comes before the format }
      if Conv <> '' then
        case Conv of
          'r': V := ScStr(ScRepr(V));
          's': V := ScStr(ScToStr(V));
          'a':
            if V.Kind = skStr then
              V := ScStr(AsciiRepr(V.S))
            else
              V := ScStr(ScRepr(V));
        else
          raise ESysconfigValueError.Create('Unknown conversion specifier ' +
            Conv);
        end;
      Result := Result + ApplySpec(V, Spec);
    end
    else if C = '}' then
    begin
      if (I < N) and (S[I + 1] = '}') then
      begin
        Result := Result + '}';
        Inc(I, 2);
        Continue;
      end;
      raise ESysconfigValueError.Create(
        'Single ''}'' encountered in format string');
    end
    else
    begin
      Result := Result + C;
      Inc(I);
    end;
  end;
end;

{ looks in the variables first, then in the environment as a whole }
function SubstVars(const S: string; LocalVars: TScDict): string;
var
  Missing: string;
begin
  try
    Exit(FormatMap(S, LocalVars, False));
  except
    on E: EFmtKeyError do
      Missing := E.Key;
  end;
  try
    Result := FormatMap(S, nil, True);
  except
    { the error names the variable that was missing first }
    on E: EFmtKeyError do
      raise ESysconfigAttributeError.Create(PyStrRepr(Missing));
  end;
end;

{ the lists of paths for each kind of installation }
{ ---- schemes ---- }

{ the arguments are keys and templates in turn }
function NewScheme(const Pairs: array of string): TScDict;
var
  I: Integer;
begin
  Result := TScDict.Create;
  I := 0;
  while I < High(Pairs) do
  begin
    Result.PutStr(Pairs[I], Pairs[I + 1]);
    Inc(I, 2);
  end;
end;

procedure AddScheme(const Name: string; D: TScDict);
var
  N: Integer;
begin
  N := Length(FSchemes);
  SetLength(FSchemes, N + 1);
  FSchemes[N].Name := Name;
  FSchemes[N].Dict := D;
end;

{ nil if there is no such scheme }
function FindScheme(const Name: string): TScDict;
var
  I: Integer;
begin
  for I := 0 to High(FSchemes) do
    if FSchemes[I].Name = Name then
      Exit(FSchemes[I].Dict);
  Result := nil;
end;

procedure FreeSchemes;
var
  I, J: Integer;
  Dup: Boolean;
begin
  for I := 0 to High(FSchemes) do
  begin
    { 'venv' shares its dict with posix_venv or nt_venv }
    Dup := False;
    for J := 0 to I - 1 do
      if FSchemes[J].Dict = FSchemes[I].Dict then
        Dup := True;
    if not Dup then
      FSchemes[I].Dict.Free;
  end;
  FSchemes := nil;
end;

function PosixPrefixScheme: TScDict;
begin
  Result := NewScheme([
    'stdlib', '{installed_base}/{platlibdir}/python{py_version_short}',
    'platstdlib', '{platbase}/{platlibdir}/python{py_version_short}',
    'purelib', '{base}/lib/python{py_version_short}/site-packages',
    'platlib', '{platbase}/{platlibdir}/python{py_version_short}/site-packages',
    'include', '{installed_base}/include/python{py_version_short}{abiflags}',
    'platinclude',
      '{installed_platbase}/include/python{py_version_short}{abiflags}',
    'scripts', '{base}/bin',
    'data', '{base}']);
end;

{ the names of the variables are those of InitConfigVars }
function NtScheme: TScDict;
begin
  Result := NewScheme([
    'stdlib', '{installed_base}/Lib',
    'platstdlib', '{base}/Lib',
    'purelib', '{base}/Lib/site-packages',
    'platlib', '{base}/Lib/site-packages',
    'include', '{installed_base}/Include',
    'platinclude', '{installed_base}/Include',
    'scripts', '{base}/Scripts',
    'data', '{base}']);
end;

{ the schemes that do not need a home directory }
procedure BuildSchemes;
begin
  FreeSchemes;
  AddScheme('posix_prefix', PosixPrefixScheme);
  AddScheme('posix_home', NewScheme([
    'stdlib', '{installed_base}/lib/python',
    'platstdlib', '{base}/lib/python',
    'purelib', '{base}/lib/python',
    'platlib', '{base}/lib/python',
    'include', '{installed_base}/include/python',
    'platinclude', '{installed_base}/include/python',
    'scripts', '{base}/bin',
    'data', '{base}']));
  AddScheme('nt', NtScheme);
  AddScheme('posix_venv', PosixPrefixScheme);
  AddScheme('nt_venv', NtScheme);
  { venv is the scheme for the present system }
  if ScOsName = 'nt' then
    AddScheme('venv', FindScheme('nt_venv'))
  else
    AddScheme('venv', FindScheme('posix_venv'));
end;

{ these need the user base, which some systems do not have }
procedure AddUserSchemes;
begin
  AddScheme('nt_user', NewScheme([
    'stdlib', '{userbase}/Python{py_version_nodot_plat}',
    'platstdlib', '{userbase}/Python{py_version_nodot_plat}',
    'purelib', '{userbase}/Python{py_version_nodot_plat}/site-packages',
    'platlib', '{userbase}/Python{py_version_nodot_plat}/site-packages',
    'include', '{userbase}/Python{py_version_nodot_plat}/Include',
    'scripts', '{userbase}/Python{py_version_nodot_plat}/Scripts',
    'data', '{userbase}']));
  AddScheme('posix_user', NewScheme([
    'stdlib', '{userbase}/{platlibdir}/python{py_version_short}',
    'platstdlib', '{userbase}/{platlibdir}/python{py_version_short}',
    'purelib', '{userbase}/lib/python{py_version_short}/site-packages',
    'platlib', '{userbase}/lib/python{py_version_short}/site-packages',
    'include', '{userbase}/include/python{py_version_short}',
    'scripts', '{userbase}/bin',
    'data', '{userbase}']));
  AddScheme('osx_framework_user', NewScheme([
    'stdlib', '{userbase}/lib/python',
    'platstdlib', '{userbase}/lib/python',
    'purelib', '{userbase}/lib/python/site-packages',
    'platlib', '{userbase}/lib/python/site-packages',
    'include', '{userbase}/include/python{py_version_short}',
    'scripts', '{userbase}/bin',
    'data', '{userbase}']));
end;

{ ---- _getuserbase ---- }

{ site.getuserbase(): where packages of the user go }
function GetUserBase(out Base: string): Boolean;
var
  EnvBase: string;

  function JoinUser(const Parts: array of string): string;
  begin
    Result := ExpandUser(PL.Join(Parts));
  end;

begin
  Base := '';
  { the environment can name it }
  if EnvGet('PYTHONUSERBASE', EnvBase) and (EnvBase <> '') then
  begin
    Base := EnvBase;
    Exit(True);
  end;
  { these systems have no home directories }
  if (SysPlatform = 'emscripten') or (SysPlatform = 'vxworks') or
    (SysPlatform = 'wasi') then
    Exit(False);
  Result := True;
  if ScOsName = 'nt' then
  begin
    if not EnvGet('APPDATA', EnvBase) or (EnvBase = '') then
      EnvBase := '~';
    Base := JoinUser([EnvBase, 'Python']);
    Exit;
  end;
  if (SysPlatform = 'darwin') and (SysFramework <> '') then
  begin
    Base := JoinUser(['~', 'Library', SysFramework,
      Format('%d.%d', [SysVersionMajor, SysVersionMinor])]);
    Exit;
  end;
  Base := JoinUser(['~', '.local']);
end;

{ ---- module (re)load ---- }

{ True in a source tree where Python was built, by its setup files }
function IsPythonBuild: Boolean;
const
  FNS: array[0..1] of string = ('Setup', 'Setup.local');
var
  I: Integer;
begin
  for I := 0 to High(FNS) do
    if ScIsFileHook(PL.Join([FProjectBase, 'Modules', FNS[I]])) then
      Exit(True);
  Result := False;
end;

{ the old dict may still be in use while a new one is made }
procedure RetireConfigVars;
begin
  if FConfigVars <> nil then
    FRetired.Add(FConfigVars);
  FConfigVars := nil;
end;

procedure FreeRetired;
var
  I: Integer;
begin
  for I := 0 to FRetired.Count - 1 do
    TScDict(FRetired[I]).Free;
  FRetired.Clear;
end;

{ does what importing sysconfig does }
procedure ReloadSysconfig;
var
  UB, Home, PB: string;
  P: Integer;
  S: TScDict;
  I: Integer;
const
  BUILD_SCHEMES: array[0..1] of string = ('posix_prefix', 'posix_home');
begin
  { os.path is chosen now and stays, even if ScOsName changes }
  FRealPathNt := ScOsName = 'nt';
  BuildSchemes;
  FHasUserBase := GetUserBase(UB);
  if FHasUserBase then
    AddUserSchemes;
  { the version is the first word of sys.version }
  P := Pos(' ', SysVersion);
  if P > 0 then
    FPyVersion := Copy(SysVersion, 1, P - 1)
  else
    FPyVersion := SysVersion;
  { str.split() splits on any whitespace run; versions use spaces }
  FPyVersion := PyStrip(FPyVersion);
  FPyVersionShort := Format('%d.%d', [SysVersionMajor, SysVersionMinor]);
  FPyVersionShortNoDot := Format('%d%d', [SysVersionMajor, SysVersionMinor]);
  FBasePrefix := PL.NormPath(SysBasePrefix);
  FBaseExecPrefix := PL.NormPath(SysBaseExecPrefix);
  { no dict of an earlier load is needed any more }
  RetireConfigVars;
  FreeRetired;
  FConfigInitialized := False;

  { the directory of the program, unless something else is set }
  if SysExecutable <> '' then
    FProjectBase := PL.DirName(SafeRealPath(SysExecutable))
  else
    FProjectBase := SafeRealPath(ScGetCwdHook());
  if SysHasHome and (SysHome <> '') then
    FProjectBase := SysHome;
  { a Windows build tree has its programs in PCbuild }
  if ScOsName = 'nt' then
    if StartsWith(SafeRealPath(FProjectBase),
      SafeRealPath(FBasePrefix + '\PCbuild')) then
      FProjectBase := FBasePrefix;
  if EnvGet('_PYTHON_PROJECT_BASE', PB) then
    FProjectBase := SafeRealPath(PB);

  FPythonBuild := IsPythonBuild;
  { in a build tree the headers come from the sources }
  if FPythonBuild then
    for I := 0 to High(BUILD_SCHEMES) do
    begin
      S := FindScheme(BUILD_SCHEMES[I]);
      S.Put('headers', S.Item('include'));
      S.PutStr('include', '{srcdir}/Include');
      S.PutStr('platinclude', '{projectbase}/.');
    end;
  Home := '';
  FDefaultScheme := GetDefaultScheme;
end;

{ ---- config vars ---- }

function ConfigVarsLive: TScDict; forward;

{ the paths of a scheme with all variables filled in }
function ExpandVarsInto(const Scheme: string; Vars: TScDict): TScDict;
var
  Local, Use, CV, Sch: TScDict;
  I: Integer;
  Value: string;
begin
  Result := nil;
  if Vars = nil then
    Local := TScDict.Create
  else
    Local := Vars;
  Use := nil;
  try
    { the given variables win over those of the configuration }
    CV := ConfigVarsLive;
    for I := 0 to CV.Count - 1 do
      if not Local.Has(CV.Keys[I]) then
        Local.Put(CV.Keys[I], CV.Values[I]);
    { on Windows platlibdir is always lib }
    if ScOsName = 'nt' then
    begin
      Use := Local.Clone;
      Use.PutStr('platlibdir', 'lib');
    end;
    { an unknown scheme is a KeyError }
    Sch := FindScheme(Scheme);
    if Sch = nil then
      RaiseKey(Scheme);
    Result := TScDict.Create;
    try
      for I := 0 to Sch.Count - 1 do
      begin
        Value := Sch.Values[I].S;
        Value := ExpandUser(Value);
        if Use <> nil then
          Result.PutStr(Sch.Keys[I], PL.NormPath(SubstVars(Value, Use)))
        else
          Result.PutStr(Sch.Keys[I], PL.NormPath(SubstVars(Value, Local)));
      end;
    except
      FreeAndNil(Result);
      raise;
    end;
  { a dict that the caller gave is not freed }
  finally
    Use.Free;
    if Vars = nil then
      Local.Free;
  end;
end;

{ the caller frees the result }
function GetPaths(const Scheme: string; Vars: TScDict;
  Expand: Boolean): TScDict;
var
  Sch: TScDict;
begin
  { without Expand the templates are returned as they are }
  if Expand then
    Exit(ExpandVarsInto(Scheme, Vars));
  Sch := FindScheme(Scheme);
  if Sch = nil then
    RaiseKey(Scheme);
  Result := Sch.Clone;
end;

function GetPaths: TScDict;
begin
  Result := GetPaths(FDefaultScheme);
end;

{ one path of a scheme }
function GetPath(const Name, Scheme: string; Vars: TScDict;
  Expand: Boolean): string;
var
  D: TScDict;
begin
  D := GetPaths(Scheme, Vars, Expand);
  try
    Result := D.Item(Name).S;
  finally
    D.Free;
  end;
end;

function GetPath(const Name: string): string;
begin
  Result := GetPath(Name, FDefaultScheme);
end;

{ the module in which a build of Python keeps its variables }
function GetSysconfigdataName: string;
var
  Multiarch, Def, V: string;
begin
  if SysHasMultiarch then
    Multiarch := SysMultiarch
  else
    Multiarch := '';
  { the default is built before os.environ.get runs }
  if not SysHasAbiflags then
    raise ESysconfigAttributeError.Create(
      'module ''sys'' has no attribute ''abiflags''');
  Def := '_sysconfigdata_' + SysAbiflags + '_' + SysPlatform + '_' +
    Multiarch;
  if EnvGet('_PYTHON_SYSCONFIGDATA_NAME', V) then
    Result := V
  else
    Result := Def;
end;

{ reads the variables of the build }
procedure InitPosix(Vars: TScDict);
var
  Name: string;
  BV: TScDict;
  I: Integer;
begin
  Name := GetSysconfigdataName;
  BV := TScDict.Create;
  try
    if not ScBuildVarsHook(Name, BV) then
      raise ESysconfigModuleNotFoundError.Create('No module named ' +
        PyStrRepr(Name));
    for I := 0 to BV.Count - 1 do
      Vars.Put(BV.Keys[I], BV.Values[I]);
  finally
    BV.Free;
  end;
end;

{ on Windows there is no such module; these are worked out }
procedure InitNonPosix(Vars: TScDict);
var
  Sfx: TStringArray;
begin
  Vars.PutStr('LIBDEST', GetPath('stdlib'));
  Vars.PutStr('BINLIBDEST', GetPath('platstdlib'));
  Vars.PutStr('INCLUDEPY', GetPath('include'));
  Sfx := ScExtSuffixesHook();
  if Length(Sfx) > 0 then
    Vars.PutStr('EXT_SUFFIX', Sfx[0]);
  Vars.PutStr('EXE', '.exe');
  Vars.PutStr('VERSION', FPyVersionShortNoDot);
  Vars.PutStr('BINDIR', PL.DirName(SafeRealPath(SysExecutable)));
  Vars.PutStr('TZPATH', '');
end;

{ fills the dict of all variables }
procedure InitConfigVars;
var
  CV: TScDict;
  Prefix, ExecPrefix, UB, Base: string;
  SrcV: TScValue;
  Src: string;
begin
  RetireConfigVars;
  CV := TScDict.Create;
  { stored at once, as GetPath below asks for it again }
  FConfigVars := CV;
  Prefix := PL.NormPath(SysPrefix);
  ExecPrefix := PL.NormPath(SysExecPrefix);
  CV.PutStr('prefix', Prefix);
  CV.PutStr('exec_prefix', ExecPrefix);
  CV.PutStr('py_version', FPyVersion);
  CV.PutStr('py_version_short', FPyVersionShort);
  CV.PutStr('py_version_nodot', FPyVersionShortNoDot);
  CV.PutStr('installed_base', FBasePrefix);
  CV.PutStr('base', Prefix);
  CV.PutStr('installed_platbase', FBaseExecPrefix);
  CV.PutStr('platbase', ExecPrefix);
  CV.PutStr('projectbase', FProjectBase);
  CV.PutStr('platlibdir', SysPlatlibdir);
  { some systems lack these attributes of sys }
  if SysHasAbiflags then
    CV.PutStr('abiflags', SysAbiflags)
  else
    CV.PutStr('abiflags', '');
  if SysHasWinver then
    CV.PutStr('py_version_nodot_plat',
      StringReplace(SysWinver, '.', '', [rfReplaceAll]))
  else
    CV.PutStr('py_version_nodot_plat', '');
  if ScOsName = 'nt' then
  begin
    InitNonPosix(CV);
    if not SysHasVpath then
      raise ESysconfigAttributeError.Create(
        'module ''sys'' has no attribute ''_vpath''');
    CV.PutStr('VPATH', SysVpath);
  end;
  if ScOsName = 'posix' then
    InitPosix(CV);
  if FHasUserBase then
  begin
    GetUserBase(UB);
    CV.PutStr('userbase', UB);
  end;
  { srcdir may come from the build, else it is the project's directory }
  if not CV.Get('srcdir', SrcV) then
    SrcV := ScStr(FProjectBase);
  { inside a build tree it is relative to the Makefile }
  if ScOsName = 'posix' then
  begin
    if FPythonBuild then
    begin
      Base := PL.DirName(GetMakefileFilename);
      if SrcV.Kind <> skStr then
        raise ESysconfigTypeError.Create('join() argument must be str, ' +
          'bytes, or os.PathLike object, not ''' + TypeName(SrcV) + '''');
      Src := PL.Join([Base, SrcV.S]);
    end
    else
      Src := PL.DirName(GetMakefileFilename);
  end
  else
  begin
    if SrcV.Kind <> skStr then
      raise ESysconfigTypeError.Create('expected str, bytes or ' +
        'os.PathLike object, not ' + TypeName(SrcV));
    Src := SrcV.S;
  end;
  CV.PutStr('srcdir', SafeRealPath(Src));
  { Darwin: _osx_support.customize_config_vars is not ported }
  FConfigInitialized := True;
end;

{ get_config_vars() without arguments: the module's own dict }
function ConfigVarsLive: TScDict;
var
  B: TScValue;
begin
  { not complete: make it, unless InitConfigVars is at work right now }
  if not FConfigInitialized then
  begin
    if FConfigVars = nil then
      InitConfigVars;
  end
  else
  begin
    { make it again when sys.prefix was changed, as a venv does }
    FConfigVars.Get('base', B);
    if ScToStr(B) <> PL.NormPath(SysPrefix) then
    begin
      FConfigInitialized := False;
      InitConfigVars;
    end;
  end;
  Result := FConfigVars;
end;

{ a copy, which the caller frees }
function GetConfigVars: TScDict;
begin
  Result := ConfigVarsLive.Clone;
end;

{ None for each name that is not known }
function GetConfigVars(const Names: array of string): TScValueArray;
var
  CV: TScDict;
  I: Integer;
begin
  CV := ConfigVarsLive;
  Result := nil;
  SetLength(Result, Length(Names));
  for I := 0 to High(Names) do
    CV.Get(Names[I], Result[I]);
end;

function GetConfigVar(const Name: string): TScValue;
begin
  ConfigVarsLive.Get(Name, Result);
end;

{ False for None; the text of the value otherwise }
function GetConfigVar(const Name: string; out Value: string): Boolean;
var
  V: TScValue;
begin
  V := GetConfigVar(Name);
  Result := V.Kind <> skNone;
  if Result then
    Value := V.S
  else
    Value := '';
end;

function GetPrefix: string;
begin
  Result := PL.NormPath(SysPrefix);
end;

{ ---- schemes ---- }

function GetSchemeNames: TStringArray;
var
  I, J: Integer;
  T: string;
begin
  Result := nil;
  SetLength(Result, Length(FSchemes));
  for I := 0 to High(FSchemes) do
    Result[I] := FSchemes[I].Name;
  { an insertion sort, as there are few names }
  for I := 1 to High(Result) do
  begin
    T := Result[I];
    J := I - 1;
    while (J >= 0) and (CompareStr(Result[J], T) > 0) do
    begin
      Result[J + 1] := Result[J];
      Dec(J);
    end;
    Result[J + 1] := T;
  end;
end;

function GetPathNames: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(SCHEME_KEYS));
  for I := 0 to High(SCHEME_KEYS) do
    Result[I] := SCHEME_KEYS[I];
end;

{ the scheme for prefix, home or user on this system }
function GetPreferredScheme(const Key: string): string;
var
  Scheme: string;
begin
  { inside a virtual environment }
  if (Key = 'prefix') and (SysPrefix <> SysBasePrefix) then
    Exit('venv');
  if ScOsName = 'nt' then
  begin
    if Key = 'prefix' then Scheme := 'nt'
    else if Key = 'home' then Scheme := 'posix_home'
    else if Key = 'user' then Scheme := 'nt_user'
    else RaiseKey(Key);
  end
  else if (SysPlatform = 'darwin') and (SysFramework <> '') then
  begin
    if Key = 'prefix' then Scheme := 'posix_prefix'
    else if Key = 'home' then Scheme := 'posix_home'
    else if Key = 'user' then Scheme := 'osx_framework_user'
    else RaiseKey(Key);
  end
  else
  begin
    if Key = 'prefix' then Scheme := 'posix_prefix'
    else if Key = 'home' then Scheme := 'posix_home'
    else if Key = 'user' then Scheme := 'posix_user'
    else RaiseKey(Key);
  end;
  { such as the user scheme where there is no user base }
  if FindScheme(Scheme) = nil then
    raise ESysconfigValueError.Create(PyStrRepr(Key) + ' returned ' +
      PyStrRepr(Scheme) + ', which is not a valid scheme on this platform');
  Result := Scheme;
end;

function GetDefaultScheme: string;
begin
  Result := GetPreferredScheme('prefix');
end;

{ the scheme as chosen when the module was loaded }
function BoundDefaultScheme: string;
begin
  Result := FDefaultScheme;
end;

{ ---- file names ---- }

{ where the Makefile of the build is }
function GetMakefileFilename: string;
var
  ConfigDirName: string;
begin
  if FPythonBuild then
    Exit(PL.Join([FProjectBase, 'Makefile']));
  if SysHasAbiflags then
    ConfigDirName := 'config-' + FPyVersionShort + SysAbiflags
  else
    ConfigDirName := 'config';
  if SysHasMultiarch then
    ConfigDirName := ConfigDirName + '-' + SysMultiarch;
  Result := PL.Join([GetPath('stdlib'), ConfigDirName, 'Makefile']);
end;

{ where pyconfig.h is }
function GetConfigHFilename: string;
var
  IncDir: string;
begin
  if FPythonBuild then
  begin
    if ScOsName = 'nt' then
      IncDir := PL.Join([FProjectBase, 'PC'])
    else
      IncDir := FProjectBase;
  end
  else
    IncDir := GetPath('platinclude');
  Result := PL.Join([IncDir, 'pyconfig.h']);
end;

function GetPythonVersion: string;
begin
  Result := FPyVersionShort;
end;

{ ---- get_platform ---- }

{ a name for system and machine, such as linux-x86_64 }
function GetPlatform: string;
var
  VL, OsName, Release, Machine, H: string;
  U: TScUname;
  I: Integer;
begin
  { on Windows the version text tells the machine }
  if ScOsName = 'nt' then
  begin
    VL := LowerCase(SysVersion);
    if Pos('amd64', VL) > 0 then
      Exit('win-amd64');
    if Pos('(arm)', VL) > 0 then
      Exit('win-arm32');
    if Pos('(arm64)', VL) > 0 then
      Exit('win-arm64');
    Exit(SysPlatform);
  end;
  if ScOsName <> 'posix' then
    Exit(SysPlatform);
  if not ScUnameHook(U) then
    Exit(SysPlatform);
  { a cross build sets the answer in the environment }
  if EnvGet('_PYTHON_HOST_PLATFORM', H) then
    Exit(H);
  { make the parts fit for file names }
  OsName := StringReplace(LowerCase(U.SysName), '/', '', [rfReplaceAll]);
  Release := U.Release;
  Machine := StringReplace(U.Machine, ' ', '_', [rfReplaceAll]);
  Machine := StringReplace(Machine, '/', '-', [rfReplaceAll]);
  if Copy(OsName, 1, 5) = 'linux' then
    Exit(OsName + '-' + Machine)
  { SunOS 5 and later is called Solaris, whose number is 3 lower }
  else if Copy(OsName, 1, 5) = 'sunos' then
  begin
    if Release = '' then
      raise ESysconfigIndexError.Create('string index out of range');
    if Release[1] >= '5' then
    begin
      OsName := 'solaris';
      if not (Release[1] in ['0'..'9']) then
        raise ESysconfigValueError.Create(
          'invalid literal for int() with base 10: ' +
          PyStrRepr(Release[1]));
      Release := IntToStr(Ord(Release[1]) - Ord('0') - 3) + '.' +
        Copy(Release, 3, MaxInt);
      if SysMaxSize64 then
        Machine := Machine + '.64bit'
      else
        Machine := Machine + '.32bit';
    end;
  end
  else if Copy(OsName, 1, 3) = 'aix' then
    raise ESysconfigNotImplemented.Create('_aix_support is not ported')
  { only the digits of the release }
  else if Copy(OsName, 1, 6) = 'cygwin' then
  begin
    OsName := 'cygwin';
    I := 1;
    while (I <= Length(Release)) and (Release[I] in ['0'..'9', '.']) do
      Inc(I);
    if I > 1 then
      Release := Copy(Release, 1, I - 1);
  end
  else if Copy(OsName, 1, 6) = 'darwin' then
    raise ESysconfigNotImplemented.Create('_osx_support is not ported');
  Result := OsName + '-' + Release + '-' + Machine;
end;

{ ---- Makefile parsing ---- }

function ReadFileText(const FileName: string): string;
var
  FS: TFileStream;
begin
  try
    FS := TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
  except
    { the exceptions of the RTL become those of Python }
    on E: EFOpenError do
    begin
      if not FileExists(FileName) then
        raise ESysconfigOSError.Create(
          '[Errno 2] No such file or directory: ' + PyStrRepr(FileName))
      else
        raise ESysconfigOSError.Create(E.Message);
    end;
  end;
  try
    Result := '';
    SetLength(Result, FS.Size);
    if FS.Size > 0 then
      FS.ReadBuffer(Result[1], FS.Size);
  finally
    FS.Free;
  end;
end;

{ readlines() of a universal-newline text file }
{ all three line ends become LF }
function UniversalLines(const Text: string): TStringArray;
var
  I, Start, N: Integer;

  procedure Add(const L: string);
  begin
    SetLength(Result, N + 1);
    Result[N] := L;
    Inc(N);
  end;

begin
  Result := nil;
  N := 0;
  Start := 1;
  I := 1;
  while I <= Length(Text) do
  begin
    if Text[I] = #10 then
    begin
      Add(Copy(Text, Start, I - Start) + #10);
      Start := I + 1;
    end
    else if Text[I] = #13 then
    begin
      Add(Copy(Text, Start, I - Start) + #10);
      { CR LF is one line end }
      if (I < Length(Text)) and (Text[I + 1] = #10) then
        Inc(I);
      Start := I + 1;
    end;
    Inc(I);
  end;
  { a last line without an end }
  if Start <= Length(Text) then
    Add(Copy(Text, Start, MaxInt));
end;

{ re.match(r"([a-zA-Z][a-zA-Z0-9_]+)\s*=\s*(.*)", line) }
function MatchVariable(const Line: string; out Name, Value: string): Boolean;
var
  I, J: Integer;
begin
  Result := False;
  if (Line = '') or not (Line[1] in ['a'..'z', 'A'..'Z']) then
    Exit;
  I := 2;
  while (I <= Length(Line)) and (Line[I] in ['a'..'z', 'A'..'Z', '0'..'9',
    '_']) do
    Inc(I);
  { the name has two characters at least }
  if I < 3 then
    Exit;
  Name := Copy(Line, 1, I - 1);
  while (I <= Length(Line)) and IsPySpace(Line[I]) do
    Inc(I);
  if (I > Length(Line)) or (Line[I] <> '=') then
    Exit;
  Inc(I);
  J := I;
  { the dot of the pattern does not match a line end }
  while (J <= Length(Line)) and (Line[J] <> #10) do
    Inc(J);
  Value := Copy(Line, I, J - I);
  Result := True;
end;

{ re.search of $(NAME) when Paren, else of the dollar-brace form }
function FindVar(const S: string; Paren: Boolean; out MStart, MEnd: Integer;
  out Name: string): Boolean;
var
  I, J: Integer;
  OpenC, CloseC: Char;
{ the pair of brackets to look for }
begin
  if Paren then
  begin
    OpenC := '(';
    CloseC := ')';
  end
  else
  begin
    OpenC := '{';
    CloseC := '}';
  end;
  for I := 1 to Length(S) - 3 do
    if (S[I] = '$') and (S[I + 1] = OpenC) and
      (S[I + 2] in ['A'..'Z', 'a'..'z']) then
    begin
      J := I + 3;
      while (J <= Length(S)) and (S[J] in ['A'..'Z', 'a'..'z', '0'..'9', '_'])
        do
        Inc(J);
      { no closing bracket: go on searching }
      if (J <= Length(S)) and (S[J] = CloseC) then
      begin
        MStart := I;          { 1-based index of '$' }
        MEnd := J + 1;        { 1-based index after the match }
        Name := Copy(S, I + 2, J - I - 2);
        Exit(True);
      end;
    end;
  MStart := 0;
  MEnd := 0;
  Name := '';
  Result := False;
end;

{ the variables of a Makefile, with references replaced }
function ParseMakefile(const FileName: string; Vars: TScDict;
  KeepUnresolved: Boolean): TScDict;
const
  RENAMED: array[0..2] of string = ('CFLAGS', 'LDFLAGS', 'CPPFLAGS');
var
  Done, NotDone: TScDict;
  Lines, Variables, Snapshot: TStringArray;
  I, K, S1, E1, S2, E2, MS, ME: Integer;
  Line, N, V, Digits, Name, Value, Item, After, EnvV: string;
  M1, M2, HasM, Found: Boolean;
  N1, N2, MN: string;
  DV: TScValue;
  Owned: Boolean;

  function IsRenamed(const X: string): Boolean;
  var
    R: Integer;
  begin
    for R := 0 to High(RENAMED) do
      if RENAMED[R] = X then
        Exit(True);
    Result := False;
  end;

  { takes a name off the list of open ones }
  procedure RemoveVariable(const X: string);
  var
    R, Q: Integer;
  begin
    for R := 0 to High(Variables) do
      if Variables[R] = X then
      begin
        for Q := R to High(Variables) - 1 do
          Variables[Q] := Variables[Q + 1];
        SetLength(Variables, Length(Variables) - 1);
        Exit;
      end;
  end;

  { a number if it looks like one }
  function ConvertValue(const NameX, ValueX: string): TScValue;
  var
    D: string;
  begin
    if (not InAlwaysStr(NameX)) and PyIntParse(ValueX, D) then
      Result := ScInt(D)
    else
      Result := ScStr(ValueX);
  end;

begin
  Owned := Vars = nil;
  if Owned then
    Vars := TScDict.Create;
  Done := TScDict.Create;
  NotDone := TScDict.Create;
  try
    try
      Lines := UniversalLines(ReadFileText(FileName));
      for I := 0 to High(Lines) do
      begin
        Line := Lines[I];
        { skip comments and empty lines }
        if StartsWith(Line, '#') or (PyStrip(Line) = '') then
          Continue;
        if not MatchVariable(Line, N, V) then
          Continue;
        V := PyStrip(V);
        { a value with a reference has to wait; $$ is a plain dollar }
        if Pos('$', StringReplace(V, '$$', '', [rfReplaceAll])) > 0 then
          NotDone.PutStr(N, V)
        else if (not InAlwaysStr(N)) and PyIntParse(V, Digits) then
          Done.Put(N, ScInt(Digits))
        else
          Done.PutStr(N, StringReplace(V, '$$', '$', [rfReplaceAll]));
      end;

      { the names still to be worked out }
      Variables := nil;
      SetLength(Variables, NotDone.Count);
      for I := 0 to NotDone.Count - 1 do
        Variables[I] := NotDone.Keys[I];

      while Length(Variables) > 0 do
      begin
        { a copy, as names are removed during the loop }
        Snapshot := Copy(Variables, 0, Length(Variables));
        for K := 0 to High(Snapshot) do
        begin
          Name := Snapshot[K];
          Value := NotDone.Item(Name).S;
          { the reference that comes first, in either form }
          M1 := FindVar(Value, True, S1, E1, N1);
          M2 := FindVar(Value, False, S2, E2, N2);
          HasM := M1 or M2;
          if M1 and M2 then
          begin
            if S1 < S2 then
            begin
              MS := S1; ME := E1; MN := N1;
            end
            else
            begin
              MS := S2; ME := E2; MN := N2;
            end;
          end
          else if M1 then
          begin
            MS := S1; ME := E1; MN := N1;
          end
          else
          begin
            MS := S2; ME := E2; MN := N2;
          end;
          { find what stands for it }
          if HasM then
          begin
            Found := True;
            Item := '';
            if Done.Get(MN, DV) then
              Item := ScToStr(DV)
            { not known yet: try again in the next round }
            else if NotDone.Has(MN) then
              Found := False
            else if EnvGet(MN, EnvV) then
              Item := EnvV
            { these three have a PY_ form in the Makefile }
            else if IsRenamed(MN) then
            begin
              if StartsWith(Name, 'PY_') and
                IsRenamed(Copy(Name, 4, MaxInt)) then
                Item := ''
              else if NotDone.Has('PY_' + MN) then
                Found := False
              else
                Item := ScToStr(Done.Item('PY_' + MN));
            end
            { an unknown name is empty }
            else
            begin
              Item := '';
              Done.PutStr(MN, '');
            end;
            if Found then
            begin
              After := Copy(Value, ME, MaxInt);
              Value := Copy(Value, 1, MS - 1) + Item + After;
              { more references may follow }
              if Pos('$', After) > 0 then
                NotDone.PutStr(Name, Value)
              else
              begin
                { complete: move it to the done ones }
                DV := ConvertValue(Name, Value);
                if DV.Kind = skStr then
                  Done.PutStr(Name, PyStrip(Value))
                else
                  Done.Put(Name, DV);
                RemoveVariable(Name);
                if StartsWith(Name, 'PY_') and
                  IsRenamed(Copy(Name, 4, MaxInt)) then
                { PY_CFLAGS also gives CFLAGS, if that is not there }
                begin
                  Name := Copy(Name, 4, MaxInt);
                  if not Done.Has(Name) then
                    Done.Put(Name, DV);
                end;
              end;
            end;
          end
          { a dollar that is no reference }
          else
          begin
            if KeepUnresolved then
              Done.PutStr(Name, Value);
            RemoveVariable(Name);
          end;
        end;
      end;

      { as the values may have blanks from the replaced parts }
      for I := 0 to Done.Count - 1 do
        if Done.Values[I].Kind = skStr then
          Done.PutStr(Done.Keys[I], PyStrip(Done.Values[I].S));
      { only a complete run changes the caller's dict }
      for I := 0 to Done.Count - 1 do
        Vars.Put(Done.Keys[I], Done.Values[I]);
      Result := Vars;
    except
      if Owned then
        Vars.Free;
      raise;
    end;
  finally
    Done.Free;
    NotDone.Free;
  end;
end;

{ ---- pyconfig.h ---- }

{ the #define lines of pyconfig.h }
function ParseConfigHText(const Text: string; Vars: TScDict): TScDict;
var
  Lines: TStringArray;
  I, J, N, Start: Integer;
  Line, Name, V, Digits: string;

  { [A-Z][A-Za-z0-9_]+ at position P; returns the index after it, 0 if none }
  function MatchName(const L: string; P: Integer): Integer;
  var
    Q: Integer;
  begin
    if (P > Length(L)) or not (L[P] in ['A'..'Z']) then
      Exit(0);
    Q := P + 1;
    while (Q <= Length(L)) and (L[Q] in ['A'..'Z', 'a'..'z', '0'..'9', '_'])
      do
      Inc(Q);
    if Q = P + 1 then
      Exit(0);
    Result := Q;
  end;

begin
  if Vars = nil then
    Vars := TScDict.Create;
  Result := Vars;
  { readline(): lines end at #10 }
  Lines := nil;
  N := 0;
  Start := 1;
  for I := 1 to Length(Text) do
    if Text[I] = #10 then
    begin
      SetLength(Lines, N + 1);
      Lines[N] := Copy(Text, Start, I - Start + 1);
      Inc(N);
      Start := I + 1;
    end;
  if Start <= Length(Text) then
  begin
    SetLength(Lines, N + 1);
    Lines[N] := Copy(Text, Start, MaxInt);
  end;
  for I := 0 to High(Lines) do
  begin
    Line := Lines[I];
    { "#define ([A-Z][A-Za-z0-9_]+) (.*)\n" }
    { a line without a line end does not match, as in Python }
    if StartsWith(Line, '#define ') then
    begin
      J := MatchName(Line, 9);
      if (J > 0) and (J <= Length(Line)) and (Line[J] = ' ') and
        (Line[Length(Line)] = #10) and
        (Pos(#10, Copy(Line, J + 1, Length(Line) - J - 1)) = 0) then
      begin
        Name := Copy(Line, 9, J - 9);
        V := Copy(Line, J + 1, Length(Line) - J - 1);
        if (not InAlwaysStr(Name)) and PyIntParse(V, Digits) then
          Vars.Put(Name, ScInt(Digits))
        else
          Vars.PutStr(Name, V);
        Continue;
      end;
    end;
    { what is not defined counts as 0 }
    { "/[*] #undef ([A-Z][A-Za-z0-9_]+) [*]/\n" }
    if StartsWith(Line, '/* #undef ') then
    begin
      J := MatchName(Line, 11);
      if (J > 0) and (Copy(Line, J, MaxInt) = ' */'#10) then
        Vars.Put(Copy(Line, 11, J - 11), ScInt('0'));
    end;
  end;
end;

function ParseConfigH(const FileName: string; Vars: TScDict): TScDict;
begin
  Result := ParseConfigHText(ReadFileText(FileName), Vars);
end;

{ replaces references until none is left }
function ExpandMakefileVars(const S: string; Vars: TScDict): string;
var
  MS, ME: Integer;
  Name: string;
  V: TScValue;
begin
  Result := S;
  while True do
  begin
    if not FindVar(Result, True, MS, ME, Name) then
      if not FindVar(Result, False, MS, ME, Name) then
        Break;
    Vars.Get(Name, V);
    if V.Kind <> skStr then
      raise ESysconfigTypeError.Create(
        'can only concatenate str (not "' + TypeName(V) + '") to str');
    Result := Copy(Result, 1, MS - 1) + V.S + Copy(Result, ME, MaxInt);
  end;
end;

{ ---- host defaults ---- }

{ what this program knows of itself, in place of a Python installation }
procedure SetHostDefaults;
var
  Exe, Dir: string;
begin
  {$IFDEF WINDOWS}
  ScOsName := 'nt';
  SysPlatform := 'win32';
  SysHasAbiflags := False;
  SysHasWinver := True;
  SysWinver := '3.12';
  SysHasVpath := True;
  SysVpath := '..\..';
  SysPlatlibdir := 'DLLs';
  {$ELSE}
  ScOsName := 'posix';
  {$IFDEF DARWIN}
  SysPlatform := 'darwin';
  {$ELSE}
  {$IFDEF LINUX}
  SysPlatform := 'linux';
  {$ELSE}
  SysPlatform := LowerCase({$I %FPCTARGETOS%});
  {$ENDIF}
  {$ENDIF}
  SysHasAbiflags := True;
  SysAbiflags := '';
  SysHasWinver := False;
  SysHasVpath := False;
  SysPlatlibdir := 'lib';
  {$ENDIF}
  Exe := ExpandFileName(ParamStr(0));
  SysExecutable := Exe;
  Dir := ExtractFileDir(Exe);
  {$IFNDEF WINDOWS}
  { <prefix>/bin/<program> }
  Dir := ExtractFileDir(Dir);
  {$ENDIF}
  { the program is in no virtual environment }
  SysPrefix := Dir;
  SysBasePrefix := Dir;
  SysExecPrefix := Dir;
  SysBaseExecPrefix := Dir;
  SysHasHome := False;
  SysHome := '';
  SysVersionMajor := 3;
  SysVersionMinor := 12;
  SysVersion := '3.12.13 (sysconfig port) [Free Pascal ' +
    {$I %FPCVERSION%} + ']';
  SysHasMultiarch := False;
  SysMultiarch := '';
  SysFramework := '';
  SysMaxSize64 := SizeOf(PtrInt) = 8;
  { the hooks ask the real system }
  ScEnvironHook := @DefaultEnviron;
  ScUnameHook := @DefaultUname;
  ScGetCwdHook := @DefaultGetCwd;
  ScIsFileHook := @DefaultIsFile;
  ScExtSuffixesHook := @DefaultExtSuffixes;
  ScBuildVarsHook := @DefaultBuildVars;
end;

initialization
  FRetired := TList.Create;
  SetHostDefaults;
  ReloadSysconfig;

finalization
  RetireConfigVars;
  FreeRetired;
  FRetired.Free;
  FreeSchemes;

end.
