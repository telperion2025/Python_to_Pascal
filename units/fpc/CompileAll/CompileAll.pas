unit CompileAll;

{ CompileAll - Free Pascal port of Python's compileall module: compiles all
  the .py files of a directory tree to .pyc files.

  Translated from CPython Lib/compileall.py (v3.12.13), per the
  Python_to_Pascal doctrine. See NOTICE.md for attribution and the change
  summary (PSF-2.0; full license text in LICENSE-PSF.txt).

  Adaptations:
  - The optional arguments are the fields of TCompileAllOptions, and
    DefaultOptions has Python's defaults. NONE_STR is None for a text, and
    MaxLevels -1 is None.
  - The files are compiled one after the other. Workers is only checked: the
    .pyc files are the same with any number of workers, and so is the output
    but for its order.
  - The output goes to Sys.SysStdout.
  - compile_path works on Importlib.SysPath. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, Re, PyCompile;

const
  { None }
  NONE_STR = #0'None'#0;

type
  TIntegerArray = array of Integer;

  TCompileAllOptions = record
    { maximum recursion level; -1 is that of sys.getrecursionlimit() }
    MaxLevels: Integer;
    { the directory that will be prepended to the path to the file as it is
      compiled into each byte-code file }
    DDir: string;
    { force compilation, even if timestamps are up-to-date }
    Force: Boolean;
    { files whose full name it finds are left out; nil is None }
    Rx: TRePattern;
    { full output with 0, errors only with 1, no output with 2 }
    Quiet: Integer;
    { produce legacy pyc paths instead of PEP 3147 paths }
    Legacy: Boolean;
    { the optimization levels, -1 for the level of the interpreter; each one
      gives a compiled file }
    Optimize: TIntegerArray;
    Workers: Integer;
    { how the up-to-dateness of the pyc will be checked }
    InvalidationMode: TPycInvalidationMode;
    { part of path to left-strip from source file path }
    StripDir: string;
    { path to prepend to beginning of original file path, applied after
      StripDir }
    PrependDir: string;
    { ignore symlinks if they are pointing outside of the defined path }
    LimitSlDest: string;
    { hardlink duplicated pyc files }
    HardlinkDupes: Boolean;
  end;

function DefaultOptions: TCompileAllOptions;

{ Byte-compile all modules in the given directory tree; False if there was an
  error in one of them }
function CompileDir(const Dir: string): Boolean; overload;
function CompileDir(const Dir: string; Options: TCompileAllOptions): Boolean;
  overload;
{ Byte-compile one file }
function CompileFile(const FullName: string): Boolean; overload;
function CompileFile(const FullName: string;
  const Options: TCompileAllOptions): Boolean; overload;
{ Byte-compile all modules on sys.path; SkipCurDir leaves out the current
  directory. Of the options Force, Quiet, Legacy, Optimize, InvalidationMode
  and MaxLevels count }
function CompilePath(SkipCurDir: Boolean = True; MaxLevels: Integer = 0):
  Boolean; overload;
function CompilePath(SkipCurDir: Boolean; Options: TCompileAllOptions):
  Boolean; overload;

{ main(), the command line: the result is the exit status. Input is what "-i
  -" reads. EArgParseHelp for -h, EArgumentError for a mistake in Args }
function CompileAllCommand(const Args: array of string;
  const Input: string = ''): Integer;

implementation

uses
  Classes, ArgParse, Ast, Code, Codecs, FileCmp, GenericPath, Importlib, Os,
  OsPath, PyIO, PyStr, StringX, Sys;

const
  DDIR_TEXT = 'Destination dir (ddir) cannot be used in combination with ' +
    'stripdir or prependdir';
  DUPES_TEXT = 'Hardlinking of duplicated bytecode makes sense only for ' +
    'more than one optimization level';

procedure Print(const S: string);
begin
  Sys.SysStdout.Write(S + #10);
end;

function DefaultOptions: TCompileAllOptions;
begin
  Result := Default(TCompileAllOptions);
  Result.MaxLevels := -1;
  Result.DDir := NONE_STR;
  SetLength(Result.Optimize, 1);
  Result.Optimize[0] := -1;
  Result.Workers := 1;
  Result.StripDir := NONE_STR;
  Result.PrependDir := NONE_STR;
  Result.LimitSlDest := NONE_STR;
end;

{ ---- the files ---- }

function CompareNames(List: TStringList; A, B: Integer): Integer;
begin
  Result := CompareStr(List[A], List[B]);
end;

{ _walk_dir: calls CompileFile for each file as it is found, as the files that
  Python's generator gives; False after an error }
function WalkDir(const Dir: string; MaxLevels: Integer;
  const Options: TCompileAllOptions): Boolean;
var
  Names: TStringList;
  Name, FullName: string;
begin
  Result := True;
  if Options.Quiet = 0 then
    Print('Listing ' + StringX.PythonReprStr(Dir) + '...');
  Names := TStringList.Create;
  try
    try
      for Name in Os.OsListDir(Dir) do
        Names.Add(Name);
    except
      on EPyOSError do
        if Options.Quiet < 2 then
          Print('Can''t list ' + StringX.PythonReprStr(Dir));
    end;
    Names.CustomSort(@CompareNames);
    for Name in Names do
    begin
      if Name = '__pycache__' then
        Continue;
      FullName := OsPath.HostPathLib.Join([Dir, Name]);
      if not GenericPath.GenericIsDir(FullName) then
      begin
        if not CompileFile(FullName, Options) then
          Result := False;
      end
      else if (MaxLevels > 0) and not GenericPath.GenericIsLink(FullName)
        then
        if not WalkDir(FullName, MaxLevels - 1, Options) then
          Result := False;
    end;
  finally
    Names.Free;
  end;
end;

function CompileDir(const Dir: string): Boolean;
begin
  Result := CompileDir(Dir, DefaultOptions);
end;

function CompileDir(const Dir: string; Options: TCompileAllOptions): Boolean;
begin
  if (Options.DDir <> NONE_STR) and ((Options.StripDir <> NONE_STR) or
    (Options.PrependDir <> NONE_STR)) then
    raise EPyValueError.Create(DDIR_TEXT);
  if Options.DDir <> NONE_STR then
  begin
    Options.StripDir := Dir;
    Options.PrependDir := Options.DDir;
    Options.DDir := NONE_STR;
  end;
  if Options.Workers < 0 then
    raise EPyValueError.Create('workers must be greater or equal to 0');
  if Options.MaxLevels = -1 then
    Options.MaxLevels := Sys.SysGetRecursionLimit;
  Result := WalkDir(Dir, Options.MaxLevels, Options);
end;

function CompileFile(const FullName: string): Boolean;
begin
  Result := CompileFile(FullName, DefaultOptions);
end;

{ the path without the parts that StripDir has in the same places }
function Stripped(const FullName, StripDir: string): string;
var
  Full, Strip, Parts: TStringArray;
  I, K, M: Integer;
begin
  Full := PyStr.Split(FullName, PathDelim);
  Strip := PyStr.Split(StripDir, PathDelim);
  Parts := Copy(Full);
  for I := 0 to High(Strip) do
  begin
    if I > High(Full) then
      Break;
    if Strip[I] <> Full[I] then
      Continue;
    { the first one that is equal goes, as with list.remove() }
    for K := 0 to High(Parts) do
      if Parts[K] = Strip[I] then
      begin
        for M := K to High(Parts) - 1 do
          Parts[M] := Parts[M + 1];
        SetLength(Parts, High(Parts));
        Break;
      end;
  end;
  if Length(Parts) = 0 then
    raise EPyTypeError.Create('join() missing 1 required positional ' +
      'argument: ''a''');
  Result := OsPath.HostPathLib.Join(Parts);
end;

{ sorted(set(optimize)) }
function LevelsOf(const Optimize: TIntegerArray): TIntegerArray;
var
  Level, I, K: Integer;
  Known: Boolean;
begin
  Result := nil;
  for Level in Optimize do
  begin
    I := 0;
    while (I <= High(Result)) and (Result[I] < Level) do
      Inc(I);
    Known := (I <= High(Result)) and (Result[I] = Level);
    if Known then
      Continue;
    SetLength(Result, Length(Result) + 1);
    for K := High(Result) downto I + 1 do
      Result[K] := Result[K - 1];
    Result[I] := Level;
  end;
end;

{ Path(Limit).resolve() in Path(FullName).resolve().parents }
function IsBelow(const FullName, Limit: string): Boolean;
var
  Place, Above, Wanted: string;
begin
  Wanted := OsPath.HostPathLib.NormCase(
    OsPath.HostPathLib.RealPath(Limit));
  Place := OsPath.HostPathLib.NormCase(
    OsPath.HostPathLib.RealPath(FullName));
  Result := False;
  while not Result do
  begin
    Above := OsPath.HostPathLib.DirName(Place);
    if Above = Place then
      Exit;
    Place := Above;
    Result := Place = Wanted;
  end;
end;

{ whether each .pyc file has the header for the time of the source }
function IsUpToDate(const FullName: string; const CFiles: TStringArray):
  Boolean;
var
  Expect, Actual: RawByteString;
  Mtime: LongWord;
  CFile: string;
  Stream: TBinaryIOBase;
  Data: TByteArray;
  I: Integer;
begin
  try
    Mtime := LongWord(Trunc(Os.OsStat(FullName).st_mtime) and $FFFFFFFF);
    Expect := '';
    for I := 0 to 3 do
      Expect := Expect + AnsiChar(Chr(Importlib.MagicNumber[I]));
    Expect := Expect + #0#0#0#0;
    for I := 0 to 3 do
      Expect := Expect + AnsiChar(Chr((Mtime shr (8 * I)) and $FF));
    for CFile in CFiles do
    begin
      Stream := PyIO.OpenBinary(CFile);
      try
        Data := Stream.Read(12);
      finally
        Stream.Free;
      end;
      Actual := '';
      SetString(Actual, PAnsiChar(Data), Length(Data));
      if Actual <> Expect then
        Exit(False);
    end;
    Result := True;
  except
    on EPyOSError do
      Result := False;
  end;
end;

{ prints the message of an error, with escapes for what the output cannot
  show }
procedure PrintMessage(const Msg: string);
var
  Encoding: string;
begin
  Encoding := Sys.SysStdout.Encoding;
  if Encoding = '' then
    Encoding := 'utf-8';
  Print(Codecs.CodecDecodeBytes(Codecs.CodecEncodeText(Msg, Encoding,
    'backslashreplace'), Encoding));
end;

{ a SyntaxError, a UnicodeError or an OSError as Python shows it; False for
  other errors }
function Describe(E: Exception; out Text: string): Boolean;
begin
  Result := True;
  if E is ESyntaxError then
    Text := Copy(E.ClassName, 2, MaxInt) + ': ' +
      Code.SyntaxErrorStr(ESyntaxError(E))
  else if E is ECodecsUnicodeError then
    Text := Copy(E.ClassName, 8, MaxInt) + ': ' + E.Message
  else if E is EPyOSError then
    Text := EPyOSError(E).PyName + ': ' + E.Message
  else
    Result := False;
end;

function CompileFile(const FullName: string;
  const Options: TCompileAllOptions): Boolean;
var
  Name, DFile, Level, Text: string;
  Levels: TIntegerArray;
  CFiles: TStringArray;
  M: TReMatch;
  I: Integer;
  Written: Boolean;

  procedure ShowStars;
  begin
    if Options.Quiet > 0 then
      Print('*** Error compiling ' + StringX.PythonReprStr(FullName) +
        '...')
    else
      Sys.SysStdout.Write('*** ');
  end;

begin
  if (Options.DDir <> NONE_STR) and ((Options.StripDir <> NONE_STR) or
    (Options.PrependDir <> NONE_STR)) then
    raise EPyValueError.Create(DDIR_TEXT);
  Result := True;
  Name := OsPath.HostPathLib.BaseName(FullName);
  DFile := NONE_STR;
  if Options.DDir <> NONE_STR then
    DFile := OsPath.HostPathLib.Join([Options.DDir, Name]);
  if Options.StripDir <> NONE_STR then
    DFile := Stripped(FullName, Options.StripDir);
  if Options.PrependDir <> NONE_STR then
    if DFile = NONE_STR then
      DFile := OsPath.HostPathLib.Join([Options.PrependDir, FullName])
    else
      DFile := OsPath.HostPathLib.Join([Options.PrependDir, DFile]);
  { py_compile takes the name of the file for None }
  if DFile = NONE_STR then
    DFile := '';
  Levels := LevelsOf(Options.Optimize);
  if Options.HardlinkDupes and (Length(Levels) < 2) then
    raise EPyValueError.Create(DUPES_TEXT);
  if Options.Rx <> nil then
  begin
    M := Options.Rx.Search(FullName);
    if M <> nil then
    begin
      M.Free;
      Exit;
    end;
  end;
  if (Options.LimitSlDest <> NONE_STR) and
    GenericPath.GenericIsLink(FullName) and
    not IsBelow(FullName, Options.LimitSlDest) then
    Exit;
  if not GenericPath.GenericIsFile(FullName) then
    Exit;
  CFiles := nil;
  SetLength(CFiles, Length(Levels));
  for I := 0 to High(Levels) do
    if Options.Legacy then
      CFiles[I] := FullName + 'c'
    else if Levels[I] >= 0 then
    begin
      Level := '';
      if Levels[I] >= 1 then
        Level := IntToStr(Levels[I]);
      CFiles[I] := Importlib.CacheFromSource(FullName, Level);
    end
    else
      CFiles[I] := Importlib.CacheFromSource(FullName);
  if Copy(Name, Length(Name) - 2, 3) <> '.py' then
    Exit;
  if not Options.Force and IsUpToDate(FullName, CFiles) then
    Exit;
  if Options.Quiet = 0 then
    Print('Compiling ' + StringX.PythonReprStr(FullName) + '...');
  try
    Written := True;
    for I := 0 to High(Levels) do
    begin
      Written := PyCompile.CompileFile(FullName, CFiles[I], DFile, True,
        Levels[I], Options.InvalidationMode) <> '';
      if (I > 0) and Options.HardlinkDupes and
        FileCmp.Cmp(CFiles[I], CFiles[I - 1], False) then
      begin
        Os.OsUnlink(CFiles[I]);
        Os.OsLink(CFiles[I - 1], CFiles[I]);
      end;
    end;
    if not Written then
      Result := False;
  except
    on E: EPyCompileError do
    begin
      Result := False;
      if Options.Quiet < 2 then
      begin
        ShowStars;
        PrintMessage(E.Message);
      end;
    end;
    on E: Exception do
    begin
      if not Describe(E, Text) then
        raise;
      Result := False;
      if Options.Quiet < 2 then
      begin
        ShowStars;
        Print(Text);
      end;
    end;
  end;
end;

function CompilePath(SkipCurDir: Boolean; MaxLevels: Integer): Boolean;
var
  Options: TCompileAllOptions;
begin
  Options := DefaultOptions;
  Options.MaxLevels := MaxLevels;
  Result := CompilePath(SkipCurDir, Options);
end;

function CompilePath(SkipCurDir: Boolean; Options: TCompileAllOptions):
  Boolean;
var
  Dir: string;
  Clean: TCompileAllOptions;
begin
  Clean := DefaultOptions;
  Clean.MaxLevels := Options.MaxLevels;
  Clean.Force := Options.Force;
  Clean.Quiet := Options.Quiet;
  Clean.Legacy := Options.Legacy;
  Clean.Optimize := Options.Optimize;
  Clean.InvalidationMode := Options.InvalidationMode;
  Result := True;
  for Dir in Importlib.SysPath do
    if ((Dir = '') or (Dir = '.')) and SkipCurDir then
    begin
      if Options.Quiet < 2 then
        Print('Skipping current directory');
    end
    else
      { after an error no other directory is looked at }
      Result := Result and CompileDir(Dir, Clean);
end;

{ ---- main() ---- }

function MakeParser: TArgumentParser;
var
  A: TArgument;
begin
  Result := TArgumentParser.Create('compileall.py');
  Result.Description := 'Utilities to support installing Python libraries.';
  A := Result.AddArgument('-l');
  A.Action := aaStoreConst;
  A.ConstValue := '0';
  A.ConstSet := True;
  A.Dest := 'maxlevels';
  A.HelpText := 'don''t recurse into subdirectories';
  A := Result.AddArgument('-r');
  A.ArgType := atInteger;
  A.Dest := 'recursion';
  A.HelpText := 'control the maximum recursion level. if `-l` and `-r` ' +
    'options are specified, then `-r` takes precedence.';
  A := Result.AddArgument('-f');
  A.Action := aaStoreTrue;
  A.Dest := 'force';
  A.HelpText := 'force rebuild even if timestamps are up to date';
  A := Result.AddArgument('-q');
  A.Action := aaCount;
  A.Dest := 'quiet';
  A.DefaultValue := '0';
  A.HelpText := 'output only error messages; -qq will suppress the error ' +
    'messages as well.';
  A := Result.AddArgument('-b');
  A.Action := aaStoreTrue;
  A.Dest := 'legacy';
  A.HelpText := 'use legacy (pre-PEP3147) compiled file locations';
  A := Result.AddArgument('-d');
  A.Metavar := 'DESTDIR';
  A.Dest := 'ddir';
  A.HelpText := 'directory to prepend to file paths for use in ' +
    'compile-time tracebacks and in runtime tracebacks in cases where the ' +
    'source file is unavailable';
  A := Result.AddArgument('-s');
  A.Metavar := 'STRIPDIR';
  A.Dest := 'stripdir';
  A.HelpText := 'part of path to left-strip from path to source file - for ' +
    'example buildroot. `-d` and `-s` options cannot be specified together.';
  A := Result.AddArgument('-p');
  A.Metavar := 'PREPENDDIR';
  A.Dest := 'prependdir';
  A.HelpText := 'path to add as prefix to path to source file - for ' +
    'example / to make it absolute when some part is removed by `-s` ' +
    'option. `-d` and `-p` options cannot be specified together.';
  A := Result.AddArgument('-x');
  A.Metavar := 'REGEXP';
  A.Dest := 'rx';
  A.HelpText := 'skip files matching the regular expression; the regexp is ' +
    'searched for in the full path of each file considered for compilation';
  A := Result.AddArgument('-i');
  A.Metavar := 'FILE';
  A.Dest := 'flist';
  A.HelpText := 'add all the files and directories listed in FILE to the ' +
    'list considered for compilation; if "-", names are read from stdin';
  A := Result.AddArgument('compile_dest');
  A.Metavar := 'FILE|DIR';
  A.Nargs := anZeroOrMore;
  A.HelpText := 'zero or more file and directory names to compile; if no ' +
    'arguments given, defaults to the equivalent of -l sys.path';
  A := Result.AddArgument(['-j', '--workers']);
  A.DefaultValue := '1';
  A.ArgType := atInteger;
  A.HelpText := 'Run compileall concurrently';
  A := Result.AddArgument('--invalidation-mode');
  A.Choices := ['checked-hash', 'timestamp', 'unchecked-hash'];
  A.HelpText := 'set .pyc invalidation mode; defaults to "checked-hash" if ' +
    'the SOURCE_DATE_EPOCH environment variable is set, and "timestamp" ' +
    'otherwise.';
  A := Result.AddArgument('-o');
  A.Action := aaAppend;
  A.ArgType := atInteger;
  A.Dest := 'opt_levels';
  A.HelpText := 'Optimization levels to run compilation with. Default is ' +
    '-1 which uses the optimization level of the Python interpreter itself ' +
    '(see -O).';
  A := Result.AddArgument('-e');
  A.Metavar := 'DIR';
  A.Dest := 'limit_sl_dest';
  A.HelpText := 'Ignore symlinks pointing outsite of the DIR';
  A := Result.AddArgument('--hardlink-dupes');
  A.Action := aaStoreTrue;
  A.Dest := 'hardlink_dupes';
  A.HelpText := 'Hardlink duplicated pyc files';
end;

{ str.strip() of each line }
function NamesOf(const Text: string): TStringArray;
var
  I: Integer;
begin
  Result := PyStr.SplitLines(Text);
  for I := 0 to High(Result) do
    Result[I] := PyStr.Strip(Result[I]);
end;

{ main() }
function Run(Parser: TArgumentParser; Args: TParsedArguments;
  const Input: string): Boolean;
var
  Options: TCompileAllOptions;
  Dests, Values, More: TStringArray;
  Dest: string;
  I: Integer;
  Stream: TTextIOBase;
  Missing: Boolean;
begin
  Options := DefaultOptions;
  Dests := Args.GetList('compile_dest');
  { the cache of Re owns it }
  if Args.GetString('rx') <> '' then
    Options.Rx := Re.ReCompile(Args.GetString('rx'));
  Options.LimitSlDest := Args.GetString('limit_sl_dest', NONE_STR);
  if Options.LimitSlDest = '' then
    Options.LimitSlDest := NONE_STR;
  Options.MaxLevels := Args.GetInteger('maxlevels', -1);
  Options.MaxLevels := Args.GetInteger('recursion', Options.MaxLevels);
  Values := Args.GetList('opt_levels');
  if Length(Values) > 0 then
    SetLength(Options.Optimize, Length(Values));
  for I := 0 to High(Values) do
    Options.Optimize[I] := StrToInt(Values[I]);
  Options.HardlinkDupes := Args.GetBoolean('hardlink_dupes');
  if (Length(Options.Optimize) = 1) and Options.HardlinkDupes then
    Parser.Error(DUPES_TEXT + '.');
  Options.DDir := Args.GetString('ddir', NONE_STR);
  Options.StripDir := Args.GetString('stripdir', NONE_STR);
  Options.PrependDir := Args.GetString('prependdir', NONE_STR);
  if (Options.DDir <> NONE_STR) and ((Options.StripDir <> NONE_STR) or
    (Options.PrependDir <> NONE_STR)) then
    Parser.Error('-d cannot be used in combination with -s or -p');
  Options.Quiet := Args.GetInteger('quiet');
  Options.Force := Args.GetBoolean('force');
  Options.Legacy := Args.GetBoolean('legacy');
  Options.Workers := Args.GetInteger('workers', 1);
  { if flist is provided then load it }
  if Args.GetString('flist') <> '' then
  begin
    Missing := False;
    if Args.GetString('flist') = '-' then
      More := NamesOf(Input)
    else
      try
        Stream := PyIO.OpenText(Args.GetString('flist'), 'r', 'utf-8');
        try
          More := NamesOf(Stream.Read);
        finally
          Stream.Free;
        end;
      except
        on EPyOSError do
          Missing := True;
      end;
    if Missing then
    begin
      if Options.Quiet < 2 then
        Print('Error reading file list ' + Args.GetString('flist'));
      Exit(False);
    end;
    Dests := Concat(Dests, More);
  end;
  case Args.GetString('invalidation_mode') of
    'checked-hash': Options.InvalidationMode := pimCheckedHash;
    'timestamp': Options.InvalidationMode := pimTimestamp;
    'unchecked-hash': Options.InvalidationMode := pimUncheckedHash;
  end;
  if Length(Dests) = 0 then
  begin
    Options.Optimize := DefaultOptions.Optimize;
    Options.MaxLevels := 0;
    Exit(CompilePath(True, Options));
  end;
  Result := True;
  for Dest in Dests do
    if GenericPath.GenericIsFile(Dest) then
    begin
      if not CompileFile(Dest, Options) then
        Result := False;
    end
    else if not CompileDir(Dest, Options) then
      Result := False;
end;

function CompileAllCommand(const Args: array of string;
  const Input: string): Integer;
var
  Parser: TArgumentParser;
  Parsed: TParsedArguments;
  List: TStringArray;
  I: Integer;
begin
  List := nil;
  SetLength(List, Length(Args));
  for I := 0 to High(Args) do
    List[I] := Args[I];
  Parsed := nil;
  Parser := MakeParser;
  try
    Parsed := Parser.ParseArgs(List);
    Result := Ord(not Run(Parser, Parsed, Input));
  finally
    Parsed.Free;
    Parser.Free;
  end;
end;

end.
