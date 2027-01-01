unit PyCompile;

{ PyCompile - Free Pascal port of Python's py_compile module: compiles a .py
  file to a .pyc file.

  Translated from CPython Lib/py_compile.py (v3.12.13), per the
  Python_to_Pascal doctrine. See NOTICE.md for attribution and the change
  summary (PSF-2.0; full license text in LICENSE-PSF.txt).

  The compiler is the unit PyCompiler, and the .pyc files have the bytes that
  Python writes. A program that has a compile() of its own in ImportCompile
  of the unit Importlib gets that one; its code object must have its
  marshalled bytes. Without them NotImplementedError is raised.

  Adaptations:
  - A path of '' is None. CompileFile gives '' where compile() gives None.
  - The _optimize of compile() is the variable CompileOptimize while
    ImportCompile runs.
  - What doraise=False writes goes to Sys.SysStderr.
  - A SyntaxError is the ESyntaxError of the unit Ast; other errors are named
    by PyName, or by their class without the E. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, Importlib;

type
  { PyCompileError: an error occurred while attempting to compile the file }
  EPyCompileError = class(EPyError)
  public
    ExcTypeName: string;
    { the text of the error }
    ExcValue: string;
    FileName: string;
    { AMsg '' gives the text of py_compile }
    constructor CreateOf(Exc: Exception; const AFile: string;
      const AMsg: string = '');
    { the text that Create makes of the error }
    class function TextOf(Exc: Exception; const AFile: string): string;
    function PyName: string; override;
  end;

  { pimNone: checked hashes if SOURCE_DATE_EPOCH is set, else timestamps }
  TPycInvalidationMode = (pimNone, pimTimestamp, pimCheckedHash,
    pimUncheckedHash);

threadvar
  { for ImportCompile: the level that was asked for, or -1 for that of the
    interpreter }
  CompileOptimize: Integer;

{ Byte-compile one source file, and return the path of the .pyc file: CFile,
  or the PEP 3147 location. DFile is the name that shows up in error
  messages. Optimize is -1 for SysOptimize, or 0 to 2. After an error in the
  source, EPyCompileError is raised if DoRaise is set; if not, its text is
  written, unless Quiet is 2. FileExistsError if CFile is a link or no
  regular file, because the file that is written would take its place. }
function CompileFile(const FileName: string; const CFile: string = '';
  const DFile: string = ''; DoRaise: Boolean = False;
  Optimize: Integer = -1; InvalidationMode: TPycInvalidationMode = pimNone;
  Quiet: Integer = 0): string;
{ compile(source, path, 'exec', optimize=CompileOptimize): a TCompileHook.
  Importlib.ImportCompile := @PyCompile.SourceToCode lets the loaders of
  Importlib write .pyc files and find the errors in a source }
function SourceToCode(const Source: TByteArray; const Filename: string):
  ICode;
{ main(), the command line: the result is the exit status, and ErrorText what
  goes to standard error. A single '-' stands for the names in Input, one in
  each line. EArgParseHelp for -h, EArgumentError for a mistake in Args. }
function PyCompileCommand(const Args: array of string; const Input: string;
  out ErrorText: string): Integer;

implementation

uses
  Classes, Ast, ArgParse, Code, GenericPath, Marshal, Os, OsPath, PyCodes,
  PyCompiler, PyStr, Sys, Traceback;

{ exc_type.__name__ }
function ExcTypeNameOf(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName
  else
    Result := Copy(E.ClassName, 2, MaxInt);
end;

{ str(exc_value) }
function ExcText(E: Exception): string;
begin
  if E is ESyntaxError then
    Result := Code.SyntaxErrorStr(ESyntaxError(E))
  else
    Result := E.Message;
end;

constructor EPyCompileError.CreateOf(Exc: Exception; const AFile,
  AMsg: string);
begin
  if AMsg = '' then
    inherited Create(TextOf(Exc, AFile))
  else
    inherited Create(AMsg);
  ExcTypeName := ExcTypeNameOf(Exc);
  ExcValue := ExcText(Exc);
  FileName := AFile;
end;

class function EPyCompileError.TextOf(Exc: Exception; const AFile: string):
  string;
begin
  { an IndentationError is not enough }
  if ExcTypeNameOf(Exc) = 'SyntaxError' then
    Result := StringReplace(PyStr.Join('',
      Traceback.FormatExceptionOnly(Exc)), 'File "<string>"',
      'File "' + AFile + '"', [rfReplaceAll])
  else
    Result := 'Sorry: ' + ExcTypeNameOf(Exc) + ': ' + ExcText(Exc);
end;

function EPyCompileError.PyName: string;
begin
  Result := 'PyCompileError';
end;

function SourceToCode(const Source: TByteArray; const Filename: string):
  ICode;
var
  Text, Data: RawByteString;
  Code: PyCodes.TPyCode;
  Level: Integer;
begin
  Text := '';
  SetString(Text, PAnsiChar(Source), Length(Source));
  Level := CompileOptimize;
  if Level < 0 then
    Level := Importlib.SysOptimize;
  if Level > 2 then
    { compile() has this check }
    raise EPyValueError.Create('compile(): invalid optimize value');
  Code := PyCompiler.CompileBytes(Text, Filename, 'exec', 0, Level);
  try
    Data := Marshal.Dumps(Code);
  finally
    Code.Free;
  end;
  Result := Importlib.TPyCode.Create(Filename, Source, BytesOf(Data));
end;

{ loader.source_to_code(source_bytes, path, _optimize=optimize) }
function CodeOf(const Source: TByteArray; const Path: string;
  Optimize: Integer): ICode;
var
  Before: Integer;
begin
  Before := CompileOptimize;
  CompileOptimize := Optimize;
  try
    if Assigned(Importlib.ImportCompile) then
      Result := Importlib.CompileSource(Source, Path)
    else
      Result := SourceToCode(Source, Path);
  finally
    CompileOptimize := Before;
  end;
end;

procedure CheckTarget(const Path: string);
begin
  { DOWNPORT: raise -> error code }
  if GenericPath.GenericIsLink(Path) then
    raise EPyFileExistsError.Create(Path + ' is a symlink and will be ' +
      'changed into a regular file if import writes a byte-compiled file ' +
      'to it');
  if GenericPath.GenericExists(Path) and
    not GenericPath.GenericIsFile(Path) then
    raise EPyFileExistsError.Create(Path + ' is a non-regular file and ' +
      'will be changed into a regular one if import writes a byte-compiled ' +
      'file to it');
end;

function CompileFile(const FileName, CFile, DFile: string; DoRaise: Boolean;
  Optimize: Integer; InvalidationMode: TPycInvalidationMode;
  Quiet: Integer): string;
var
  Loader: ILoader;
  Files: TSourceFileLoader;
  Source, Data: TByteArray;
  Code: ICode;
  Shown, Target, Dir, Level: string;
  Stats: TPathStats;
begin
  Result := '';
  if InvalidationMode = pimNone then
  begin
    InvalidationMode := pimTimestamp;
    if Os.OsGetenv('SOURCE_DATE_EPOCH') <> '' then
      InvalidationMode := pimCheckedHash;
  end;
  Target := CFile;
  if Target = '' then
  begin
    if Optimize >= 0 then
    begin
      Level := '';
      if Optimize >= 1 then
        Level := IntToStr(Optimize);
      Target := Importlib.CacheFromSource(FileName, Level);
    end
    else
      Target := Importlib.CacheFromSource(FileName);
  end;
  CheckTarget(Target);
  Files := TSourceFileLoader.Create('<py_compile>', FileName);
  { it frees the loader }
  Loader := Files;
  Source := Files.GetData(FileName);
  Code := nil;
  Shown := DFile;
  if Shown = '' then
    Shown := FileName;
  try
    Code := CodeOf(Source, Shown, Optimize);
  except
    on E: Exception do
    begin
      if Quiet < 2 then
      begin
        if DoRaise then
          raise EPyCompileError.CreateOf(E, Shown);
        Sys.SysStderr.Write(EPyCompileError.TextOf(E, Shown) + #10);
      end;
      Code := nil;
    end;
  end;
  if Code = nil then
    Exit;
  if Length(Code.Marshalled) = 0 then
    raise EPyNotImplementedError.Create(
      'ImportCompile gave a code object without its marshalled bytes');
  Dir := OsPath.HostPathLib.DirName(Target);
  if Dir <> '' then
    try
      Os.OsMakedirs(Dir);
    except
      on EPyFileExistsError do ;
    end;
  if InvalidationMode = pimTimestamp then
  begin
    Stats := Files.PathStats(FileName);
    Data := Importlib.TimestampPyc(Code.Marshalled, Trunc(Stats.Mtime),
      Stats.Size);
  end
  else
    Data := Importlib.HashPyc(Code.Marshalled, Importlib.SourceHash(Source),
      InvalidationMode = pimCheckedHash);
  Importlib.WriteAtomic(Target, Data, Importlib.PycMode(FileName));
  Loader := nil;
  Result := Target;
end;

function PyCompileCommand(const Args: array of string; const Input: string;
  out ErrorText: string): Integer;
var
  Parser: TArgumentParser;
  Options: TParsedArguments;
  A: TArgument;
  List, Names: TStringArray;
  I: Integer;
begin
  Result := 0;
  ErrorText := '';
  List := nil;
  SetLength(List, Length(Args));
  for I := 0 to High(Args) do
    List[I] := Args[I];
  Options := nil;
  Parser := TArgumentParser.Create('py_compile.py');
  try
    Parser.Description :=
      'A simple command-line interface for py_compile module.';
    A := Parser.AddArgument(['-q', '--quiet']);
    A.Action := aaStoreTrue;
    A.HelpText := 'Suppress error output';
    A := Parser.AddArgument('filenames');
    A.Nargs := anOneOrMore;
    A.HelpText := 'Files to compile';
    Options := Parser.ParseArgs(List);
    Names := Options.GetList('filenames');
    if (Length(Names) = 1) and (Names[0] = '-') then
    begin
      Names := PyStr.Split(Input, #10);
      { what stands behind the last line end is no line }
      if Names[High(Names)] = '' then
        SetLength(Names, High(Names));
    end;
    for I := 0 to High(Names) do
      try
        CompileFile(Names[I], '', '', True);
      except
        on E: Exception do
        begin
          { the other errors end the program }
          if not ((E is EPyCompileError) or (E is EPyOSError)) then
            raise;
          if not Options.GetBoolean('quiet') then
            ErrorText := E.Message;
          Exit(1);
        end;
      end;
  finally
    Options.Free;
    Parser.Free;
  end;
end;

end.
