unit OsxSupport;

{ OsxSupport - Pascal port of Python's _osx_support module.

  Translated from CPython 3.12.13 Lib/_osx_support.py. See NOTICE.md for
  attribution (PSF-2.0; full license text in LICENSE-PSF.txt).

  The unit Sysconfig calls it for a Python on macOS: CustomizeConfigVars
  when the configuration variables are read, and GetPlatformOsx for the
  name of the platform. A program that compiles extension modules calls
  CustomizeCompiler and CompilerFixup.

  Like in Sysconfig, everything that Python asks the system goes through a
  hook, so another Mac can be described on any host. The environment is
  Sysconfig.ScEnvironHook and os.path.isfile is Sysconfig.ScIsFileHook.

  Adaptations:
    - What Python does by changing a dict happens to the TScDict given.
      The functions return nothing, as Python's return value is that dict.
    - The commands of the default hooks run on Unix only; elsewhere each
      command fails.
    - Values of the module that Python keeps after the first use are
      forgotten by ForgetSystem. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, Sysconfig;

type
  { os.system: the exit status, 0 for success }
  TOsxSystemFunc = function(const Command: string): Integer;
  { what a command writes to stdout, and to stderr too if CaptureStderr is
    set; False if it fails }
  TOsxReadOutputFunc = function(const Command: string;
    CaptureStderr: Boolean; out Output: string): Boolean;
  { the text of a file; False if it cannot be opened }
  TOsxReadFileFunc = function(const FileName: string;
    out Text: string): Boolean;
  TOsxTestFunc = function(const Path: string): Boolean;
  TOsxWarnProc = procedure(const Text: string);

var
  OsxSystemHook: TOsxSystemFunc;
  OsxReadOutputHook: TOsxReadOutputFunc;
  OsxReadFileHook: TOsxReadFileFunc;
  OsxExistsHook: TOsxTestFunc;
  OsxIsDirHook: TOsxTestFunc;
  { sys.stderr.write }
  OsxWarnHook: TOsxWarnProc;

{ compiler_fixup: the arguments CompilerSo without what CcArgs replaces }
function CompilerFixup(const CompilerSo,
  CcArgs: TStringArray): TStringArray;
procedure CustomizeConfigVars(Vars: TScDict);
procedure CustomizeCompiler(Vars: TScDict);
{ get_platform_osx; changes the last three arguments }
procedure GetPlatformOsx(Vars: TScDict; var OsName, Release,
  Machine: string);

{ _find_executable with os.environ['PATH'], or with Path; '' for None }
function FindExecutable(const Executable: string): string; overload;
function FindExecutable(const Executable, Path: string): string; overload;
{ _find_build_tool; '' if there is none }
function FindBuildTool(const ToolName: string): string;
{ _get_system_version, such as '14.2'; '' if it is not known }
function GetSystemVersion: string;
{ _default_sysroot }
function DefaultSysroot(const Cc: string): string;
{ _remove_original_values }
procedure RemoveOriginalValues(Vars: TScDict);
{ forgets the version of the system and the default sysroot }
procedure ForgetSystem;

implementation

uses
  {$IFDEF UNIX}
  Unix,
  {$ENDIF}
  Re, StringX, OsPath;

const
  { variables that may have flags of universal builds, like -arch or
    -isysroot, which may need a change for the system of the user }
  UniversalConfigVars: array[0..12] of string = ('CFLAGS', 'LDFLAGS',
    'CPPFLAGS', 'BASECFLAGS', 'BLDSHARED', 'LDSHARED', 'CC', 'CXX',
    'PY_CFLAGS', 'PY_LDFLAGS', 'PY_CPPFLAGS', 'PY_CORE_CFLAGS',
    'PY_CORE_LDFLAGS');
  { variables that may have calls of the compiler }
  CompilerConfigVars: array[0..3] of string = ('BLDSHARED', 'LDSHARED',
    'CC', 'CXX');
  { stands before the names of variables with their first values }
  INITPRE = '_OSX_SUPPORT_INITIAL_';
  VERSION_PLIST = '/System/Library/CoreServices/SystemVersion.plist';

type
  { a version as numbers }
  TVersion = array of Int64;

var
  FSystemVersionKnown: Boolean = False;
  FSystemVersion: string = '';
  { '' for a sysroot that is not known yet }
  FDefaultSysroot: string = '';

function HasEnv(const Name: string): Boolean;
var
  Value: string;
begin
  Result := Sysconfig.ScEnvironHook(Name, Value);
end;

{ S.strip() }
function PyStrip(const S: string): string;
begin
  Result := Re.ReSub('\A\s+|\s+\Z', '', S);
end;

{ os.environ[Name] }
function EnvItem(const Name: string): string;
begin
  if not Sysconfig.ScEnvironHook(Name, Result) then
    { DOWNPORT: raise -> error code }
    raise ESysconfigKeyError.Create('''' + Name + '''');
end;

{ the text of a variable that Python uses as a str }
function TextOf(const V: TScValue): string;
const
  Names: array[TScKind] of string = ('NoneType', 'int', 'str');
begin
  if V.Kind <> skStr then
    { DOWNPORT: raise -> error code }
    raise ESysconfigTypeError.Create('expected string or bytes-like ' +
      'object, got ''' + Names[V.Kind] + '''');
  Result := V.S;
end;

{ Vars.get(Name, '') }
function TextOrEmpty(Vars: TScDict; const Name: string): string;
var
  V: TScValue;
begin
  if Vars.Get(Name, V) then
    Result := TextOf(V)
  else
    Result := '';
end;

function FindExecutable(const Executable, Path: string): string;
var
  PL: TPathLib;
  Name: string;
  Dirs: TStringArray;
  I: Integer;
begin
  PL := OsPath.HostPathLib;
  if Sysconfig.ScOsName = 'posix' then
    PL := OsPath.PosixPathLib
  else if Sysconfig.ScOsName = 'nt' then
    PL := OsPath.NtPathLib;
  Name := Executable;
  if (Sysconfig.SysPlatform = 'win32') and
    (PL.SplitExt(Executable).Tail <> '.exe') then
    Name := Name + '.exe';
  if Sysconfig.ScIsFileHook(Name) then
    Exit(Name);
  Dirs := Path.Split([PL.PathSepStr]);
  { an empty PATH is one empty folder }
  if Dirs = nil then
    Dirs := TStringArray.Create('');
  for I := 0 to High(Dirs) do
  begin
    Result := PL.Join([Dirs[I], Name]);
    if Sysconfig.ScIsFileHook(Result) then
      Exit;
  end;
  Result := '';
end;

function FindExecutable(const Executable: string): string;
begin
  Result := FindExecutable(Executable, EnvItem('PATH'));
end;

{ _read_output; an empty Output also stands for None }
function ReadOutput(const Command: string; CaptureStderr: Boolean;
  out Output: string): Boolean;
begin
  Result := OsxReadOutputHook(Command, CaptureStderr, Output);
  if Result then
    Output := PyStrip(Output)
  else
    Output := '';
end;

function FindBuildTool(const ToolName: string): string;
begin
  Result := FindExecutable(ToolName);
  if Result = '' then
    ReadOutput('/usr/bin/xcrun -find ' + ToolName, False, Result);
end;

function GetSystemVersion: string;
var
  Text: string;
  M: TReMatch;
  Parts: TStringArray;
begin
  if not FSystemVersionKnown then
  begin
    FSystemVersionKnown := True;
    FSystemVersion := '';
    { a plain Darwin has no such file }
    if OsxReadFileHook(VERSION_PLIST, Text) then
    begin
      M := Re.ReSearch('<key>ProductUserVisibleVersion</key>\s*' +
        '<string>(.*?)</string>', Text);
      if M <> nil then
        try
          Parts := M.Group(1).Split(['.']);
          if Length(Parts) > 0 then
            FSystemVersion := Parts[0];
          if Length(Parts) > 1 then
            FSystemVersion := FSystemVersion + '.' + Parts[1];
        finally
          M.Free;
        end;
    end;
  end;
  Result := FSystemVersion;
end;

{ tuple(int(i) for i in S.split('.')), at most MaxParts of them; False
  for a ValueError }
function ParseVersion(const S: string; MaxParts: Integer;
  out Version: TVersion): Boolean;
var
  Parts: TStringArray;
  I: Integer;
  Digits: string;
begin
  Version := nil;
  Parts := S.Split(['.']);
  if Parts = nil then
    Exit(False);
  for I := 0 to High(Parts) do
  begin
    if I >= MaxParts then
      Break;
    SetLength(Version, I + 1);
    if not Sysconfig.PyIntParse(Parts[I], Digits) then
    begin
      Version := nil;
      Exit(False);
    end;
    { a number that is too big for this is bigger than all others }
    if not TryStrToInt64(Digits, Version[I]) then
      Version[I] := High(Int64);
  end;
  Result := True;
end;

{ A >= (Major, Minor) }
function AtLeast(const A: TVersion; Major, Minor: Int64): Boolean;
begin
  if Length(A) = 0 then
    Exit(False);
  if A[0] <> Major then
    Exit(A[0] > Major);
  Result := (Length(A) > 1) and (A[1] >= Minor);
end;

{ _get_system_version_tuple }
function SystemVersion: TVersion;
begin
  if (GetSystemVersion = '') or
    not ParseVersion(GetSystemVersion, MaxInt, Result) then
    Result := nil;
end;

procedure ForgetSystem;
begin
  FSystemVersionKnown := False;
  FSystemVersion := '';
  FDefaultSysroot := '';
end;

procedure RemoveOriginalValues(Vars: TScDict);
var
  I: Integer;
begin
  for I := Vars.Count - 1 downto 0 do
    if Copy(Vars.Keys[I], 1, Length(INITPRE)) = INITPRE then
      Vars.Delete(Vars.Keys[I]);
end;

{ _save_modified_value: the first value stays under another name }
procedure SaveModifiedValue(Vars: TScDict; const Name, NewValue: string);
var
  Old: TScValue;
begin
  if not Vars.Get(Name, Old) then
    Old := Sysconfig.ScStr('');
  if ((Old.Kind <> skStr) or (Old.S <> NewValue)) and
    not Vars.Has(INITPRE + Name) then
    Vars.Put(INITPRE + Name, Old);
  Vars.PutStr(Name, NewValue);
end;

function DefaultSysroot(const Cc: string): string;
var
  Contents, Line: string;
  Lines: TStringArray;
  I: Integer;
  InIncDirs: Boolean;
begin
  if FDefaultSysroot <> '' then
    Exit(FDefaultSysroot);
  if not ReadOutput(Cc + ' -c -E -v - </dev/null', True, Contents) then
    { DOWNPORT: raise -> error code }
    raise ESysconfigAttributeError.Create(
      '''NoneType'' object has no attribute ''splitlines''');
  InIncDirs := False;
  { all characters that end a line for splitlines(); empty lines do not
    matter here }
  Lines := Re.ReFindAll('[^\n\r\x0b\x0c\x1c-\x1e\x85\u2028\u2029]+',
    Contents);
  for I := 0 to High(Lines) do
  begin
    Line := Lines[I];
    if Copy(Line, 1, 14) = '#include <...>' then
      InIncDirs := True
    else if Copy(Line, 1, 18) = 'End of search list' then
      InIncDirs := False
    else if InIncDirs then
    begin
      Line := PyStrip(Line);
      if Line = '/usr/include' then
        FDefaultSysroot := '/'
      else if Line.EndsWith('.sdk/usr/include') then
        FDefaultSysroot := Copy(Line, 1, Length(Line) - 12);
    end;
  end;
  if FDefaultSysroot = '' then
    FDefaultSysroot := '/';
  Result := FDefaultSysroot;
end;

{ -isysroot and -arch, which came with Mac OS X 10.4 }
function SupportsUniversalBuilds: Boolean;
begin
  Result := AtLeast(SystemVersion, 10, 4);
end;

{ macOS 11 and later; 10.15 with Xcode 12.2 is left out }
function SupportsArm64Builds: Boolean;
begin
  Result := AtLeast(SystemVersion, 11, 0);
end;

{ a text in single quotes of the shell }
function ShellQuoted(const S: string): string;
begin
  Result := '''' + StringReplace(S, '''', '''"''"''', [rfReplaceAll]) +
    '''';
end;

{ _find_appropriate_compiler: gcc may be missing, or be an llvm-gcc that
  compiles Python wrongly; then clang takes its place }
procedure FindAppropriateCompiler(Vars: TScDict);
var
  Cc, OldCc, Data, Name: string;
  Words: TStringArray;
  I: Integer;
begin
  { the user has chosen a compiler }
  if HasEnv('CC') then
    Exit;
  { without the arguments that may stand there }
  Words := StringX.PythonSplit(TextOf(Vars.Item('CC')), True);
  if Words = nil then
    { DOWNPORT: raise -> error code }
    raise ESysconfigIndexError.Create('list index out of range');
  OldCc := Words[0];
  Cc := OldCc;
  if FindExecutable(Cc) = '' then
    Cc := FindBuildTool('clang')
  else if Copy(OsPath.PosixPathLib.BaseName(Cc), 1, 3) = 'gcc' then
  begin
    if ReadOutput(ShellQuoted(Cc) + ' --version', False, Data) and
      (Pos('llvm-gcc', Data) > 0) then
      Cc := FindBuildTool('clang');
  end;
  if Cc = '' then
    { DOWNPORT: raise -> error code }
    raise ESysconfigSystemError.Create('Cannot locate working compiler');
  if Cc = OldCc then
    Exit;
  for I := 0 to High(CompilerConfigVars) do
  begin
    Name := CompilerConfigVars[I];
    if not Vars.Has(Name) or HasEnv(Name) then
      Continue;
    Words := StringX.PythonSplit(TextOf(Vars.Item(Name)), True);
    if Words = nil then
      { DOWNPORT: raise -> error code }
      raise ESysconfigIndexError.Create(
        'list assignment index out of range');
    Words[0] := Cc;
    if Name = 'CXX' then
      Words[0] := Cc + '++';
    SaveModifiedValue(Vars, Name, string.Join(' ', Words));
  end;
end;

{ replaces a pattern by a blank in all variables with flags, but not in
  those that the environment sets }
procedure RemoveFlags(Vars: TScDict; const Pattern: string;
  Flags: Integer = 0);
var
  I: Integer;
  Name: string;
begin
  for I := 0 to High(UniversalConfigVars) do
  begin
    Name := UniversalConfigVars[I];
    if Vars.Has(Name) and not HasEnv(Name) then
      SaveModifiedValue(Vars, Name,
        Re.ReSub(Pattern, ' ', TextOf(Vars.Item(Name)), 0, Flags));
  end;
end;

{ _remove_universal_flags }
procedure RemoveUniversalFlags(Vars: TScDict);
var
  I: Integer;
  Name, Flags: string;
begin
  for I := 0 to High(UniversalConfigVars) do
  begin
    Name := UniversalConfigVars[I];
    if Vars.Has(Name) and not HasEnv(Name) then
    begin
      Flags := Re.ReSub('-arch\s+\w+\s', ' ', TextOf(Vars.Item(Name)), 0,
        Re.RE_ASCII);
      Flags := Re.ReSub('-isysroot\s*\S+', ' ', Flags);
      SaveModifiedValue(Vars, Name, Flags);
    end;
  end;
end;

{ True if the pattern is somewhere in S; Group1 is its first group }
function Found(const Pattern, S: string; out Group1: string): Boolean;
var
  M: TReMatch;
begin
  Group1 := '';
  M := Re.ReSearch(Pattern, S);
  Result := M <> nil;
  if not Result then
    Exit;
  try
    Group1 := M.Group(1);
  finally
    M.Free;
  end;
end;

{ _remove_unsupported_archs: newer compilers do not know PowerPC }
procedure RemoveUnsupportedArchs(Vars: TScDict);
var
  Ignored: string;
begin
  { the user has chosen a compiler }
  if HasEnv('CC') then
    Exit;
  if not Found('-arch\s+(ppc)', TextOf(Vars.Item('CFLAGS')), Ignored) then
    Exit;
  { there is no sure way to learn why this fails; an error of another
    kind will show again when a module is compiled }
  if OsxSystemHook('echo ''int main{};'' | ' +
    ShellQuoted(TextOf(Vars.Item('CC'))) +
    ' -c -arch ppc -x c -o /dev/null /dev/null 2>/dev/null') <> 0 then
    RemoveFlags(Vars, '-arch\s+ppc\w*\s');
end;

{ _override_all_archs: the variable ARCHFLAGS replaces all -arch flags }
procedure OverrideAllArchs(Vars: TScDict);
var
  Arch, Name, Flags: string;
  I: Integer;
begin
  if not Sysconfig.ScEnvironHook('ARCHFLAGS', Arch) then
    Exit;
  for I := 0 to High(UniversalConfigVars) do
  begin
    Name := UniversalConfigVars[I];
    if not Vars.Has(Name) then
      Continue;
    Flags := TextOf(Vars.Item(Name));
    if Pos('-arch', Flags) = 0 then
      Continue;
    Flags := Re.ReSub('-arch\s+\w+\s', ' ', Flags);
    SaveModifiedValue(Vars, Name, Flags + ' ' + Arch);
  end;
end;

{ _check_for_unavailable_sdk: no SDK is better than one that is not there,
  as the headers may be in /usr }
procedure CheckForUnavailableSdk(Vars: TScDict);
var
  Sdk: string;
begin
  if Found('-isysroot\s*(\S+)', TextOrEmpty(Vars, 'CFLAGS'), Sdk) and
    not OsxExistsHook(Sdk) then
    RemoveFlags(Vars, '-isysroot\s*\S+(?:\s|$)');
end;

procedure DeleteArgs(var Args: TStringArray; Index, Count: Integer);
begin
  { a slice may go over the end }
  if Index + Count > Length(Args) then
    Count := Length(Args) - Index;
  System.Delete(Args, Index, Count);
end;

{ the place of the first argument that starts with Prefix, or is Prefix
  if Whole is set; -1 if there is none }
function ArgIndex(const Args: TStringArray; const Prefix: string;
  Whole: Boolean): Integer;
begin
  for Result := 0 to High(Args) do
    if (Args[Result] = Prefix) or (not Whole and
      (Copy(Args[Result], 1, Length(Prefix)) = Prefix)) then
      Exit;
  Result := -1;
end;

function CompilerFixup(const CompilerSo,
  CcArgs: TStringArray): TStringArray;
const
  SYSROOT_FLAG = '-isysroot';
var
  StripArch, StripSysroot: Boolean;
  ArchFlags, Sysroot: string;
  Args: TStringArray;
  I: Integer;
begin
  Result := Copy(CompilerSo);
  { older systems know neither flag }
  StripArch := True;
  StripSysroot := True;
  if SupportsUniversalBuilds then
  begin
    StripArch := ArgIndex(CcArgs, '-arch', True) >= 0;
    StripSysroot := ArgIndex(CcArgs, SYSROOT_FLAG, False) >= 0;
  end;
  if StripArch or HasEnv('ARCHFLAGS') then
  begin
    { the flag and what comes after it }
    I := ArgIndex(Result, '-arch', True);
    while I >= 0 do
    begin
      DeleteArgs(Result, I, 2);
      I := ArgIndex(Result, '-arch', True);
    end;
  end
  else if not SupportsArm64Builds then
    for I := High(Result) downto 0 do
      if Result[I] = '-arch' then
      begin
        if I = High(Result) then
          { DOWNPORT: raise -> error code }
          raise ESysconfigIndexError.Create('list index out of range');
        if Result[I + 1] = 'arm64' then
          DeleteArgs(Result, I, 2);
      end;
  if not StripArch and Sysconfig.ScEnvironHook('ARCHFLAGS',
    ArchFlags) then
    Result := Concat(Result, StringX.PythonSplit(ArchFlags, True));
  if StripSysroot then
  begin
    I := ArgIndex(Result, SYSROOT_FLAG, False);
    while I >= 0 do
    begin
      { the path is the next argument, or a part of this one }
      DeleteArgs(Result, I, 1 + Ord(Result[I] = SYSROOT_FLAG));
      I := ArgIndex(Result, SYSROOT_FLAG, False);
    end;
  end;
  { not every user has the SDK that a universal build needs }
  Args := CcArgs;
  I := ArgIndex(Args, SYSROOT_FLAG, False);
  if I < 0 then
  begin
    Args := Result;
    I := ArgIndex(Args, SYSROOT_FLAG, False);
  end;
  Sysroot := '';
  if I >= 0 then
  begin
    Sysroot := Copy(Args[I], Length(SYSROOT_FLAG) + 1, MaxInt);
    if Args[I] = SYSROOT_FLAG then
    begin
      if I = High(Args) then
        { DOWNPORT: raise -> error code }
        raise ESysconfigIndexError.Create('list index out of range');
      Sysroot := Args[I + 1];
    end;
  end;
  if (Sysroot <> '') and not OsxIsDirHook(Sysroot) then
  begin
    OsxWarnHook('Compiling with an SDK that doesn''t seem to exist: ' +
      Sysroot + #10);
    OsxWarnHook('Please check your Xcode installation'#10);
  end;
end;

procedure CustomizeConfigVars(Vars: TScDict);
begin
  { Python may come from an installer that was made on another system }
  if not SupportsUniversalBuilds then
    RemoveUniversalFlags(Vars);
  OverrideAllArchs(Vars);
  CheckForUnavailableSdk(Vars);
end;

procedure CustomizeCompiler(Vars: TScDict);
begin
  FindAppropriateCompiler(Vars);
  RemoveUnsupportedArchs(Vars);
  OverrideAllArchs(Vars);
end;

{ the architectures of the -arch flags, sorted, each once, with commas
  between them }
function ArchsOf(const CFlags: string): TStringArray;
var
  Names: TStringArray;
  I, J: Integer;
begin
  Names := Re.ReFindAll('-arch\s+(\S+)', CFlags);
  Result := nil;
  for I := 0 to High(Names) do
  begin
    J := 0;
    while (J < Length(Result)) and (Result[J] < Names[I]) do
      Inc(J);
    if (J < Length(Result)) and (Result[J] = Names[I]) then
      Continue;
    System.Insert(Names[I], Result, J);
  end;
end;

{ the name of a universal build }
function MachineOf(const Archs: TStringArray): string;
var
  I: Integer;
begin
  if Length(Archs) = 1 then
    Exit(Archs[0]);
  case string.Join(',', Archs) of
    'arm64,x86_64': Result := 'universal2';
    'i386,ppc': Result := 'fat';
    'i386,x86_64': Result := 'intel';
    'i386,ppc,x86_64': Result := 'fat3';
    'ppc64,x86_64': Result := 'fat64';
    'i386,ppc,ppc64,x86_64': Result := 'universal';
  else
    Result := '';
    for I := 0 to High(Archs) do
    begin
      if I > 0 then
        Result := Result + ', ';
      Result := Result + Sysconfig.PyStrRepr(Archs[I]);
    end;
    { DOWNPORT: raise -> error code }
    raise ESysconfigValueError.Create(
      'Don''t know machine value for archs=(' + Result + ')');
  end;
end;

procedure GetPlatformOsx(Vars: TScDict; var OsName, Release,
  Machine: string);
var
  MacVer, MacRelease, CFlags: string;
  Version: TVersion;
begin
  { the version that the compiler will build for }
  MacVer := TextOrEmpty(Vars, 'MACOSX_DEPLOYMENT_TARGET');
  if (MacVer <> '') and (Pos('.', MacVer) = 0) then
    MacVer := MacVer + '.0';
  MacRelease := GetSystemVersion;
  if MacRelease = '' then
    MacRelease := MacVer;
  if MacVer = '' then
    MacVer := MacRelease;
  if MacVer = '' then
    Exit;
  Release := MacVer;
  OsName := 'macosx';
  { the first value of CFLAGS, so that a change of the flags does not
    look like another platform }
  if Vars.Has(INITPRE + 'CFLAGS') then
    CFlags := TextOf(Vars.Item(INITPRE + 'CFLAGS'))
  else
    CFlags := TextOrEmpty(Vars, 'CFLAGS');
  if not ParseVersion(MacRelease, 2, Version) then
    Version := TVersion.Create(10, 3);
  if AtLeast(Version, 10, 4) and (Pos('-arch', CFlags) > 0) then
    Machine := MachineOf(ArchsOf(CFlags))
  else if Machine = 'i386' then
  begin
    { uname always gives the name for 32 bits }
    if Sysconfig.SysMaxSize64 then
      Machine := 'x86_64';
  end
  else if (Machine = 'PowerPC') or (Machine = 'Power_Macintosh') then
  begin
    if Sysconfig.SysMaxSize64 then
      Machine := 'ppc64'
    else
      Machine := 'ppc';
  end;
end;

{ ---- the default hooks ---- }

function HostReadFile(const FileName: string; out Text: string): Boolean;
var
  F: TFileStream;
begin
  Text := '';
  if not FileExists(FileName) then
    Exit(False);
  try
    F := TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
  except
    on EFOpenError do
      Exit(False);
  end;
  try
    SetLength(Text, F.Size);
    if Text <> '' then
      F.ReadBuffer(Text[1], Length(Text));
  finally
    F.Free;
  end;
  Result := True;
end;

function HostSystem(const Command: string): Integer;
begin
{$IFDEF UNIX}
  Result := Unix.fpSystem(Command);
{$ELSE}
  { these are commands of a shell of Unix }
  Result := 1;
{$ENDIF}
end;

function HostReadOutput(const Command: string; CaptureStderr: Boolean;
  out Output: string): Boolean;
{$IFDEF UNIX}
var
  Name: string;
begin
  Output := '';
  Name := SysUtils.GetTempFileName('', '_osx_support' +
    IntToStr(GetProcessID));
  try
    if CaptureStderr then
      Result := HostSystem(Command + ' >''' + Name + ''' 2>&1') = 0
    else
      Result := HostSystem(Command + ' 2>/dev/null >''' + Name + '''') = 0;
    if Result then
      Result := HostReadFile(Name, Output);
  finally
    DeleteFile(Name);
  end;
end;
{$ELSE}
begin
  Output := '';
  Result := False;
end;
{$ENDIF}

function HostExists(const Path: string): Boolean;
begin
  Result := OsPath.HostPathLib.Exists(Path);
end;

function HostIsDir(const Path: string): Boolean;
begin
  Result := OsPath.HostPathLib.IsDir(Path);
end;

procedure HostWarn(const Text: string);
begin
  Write(StdErr, Text);
end;

initialization
  OsxSystemHook := @HostSystem;
  OsxReadOutputHook := @HostReadOutput;
  OsxReadFileHook := @HostReadFile;
  OsxExistsHook := @HostExists;
  OsxIsDirHook := @HostIsDir;
  OsxWarnHook := @HostWarn;

end.
