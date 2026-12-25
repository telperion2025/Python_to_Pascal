program test_PascalModules;

{ Console test runner for PascalModules: the ported modules as built-in
  modules, and a Pascal library (pasdemo_lib.pas, built here with the same
  fpc) imported from sys.path. The messages are those of Importlib's
  translation of CPython 3.12 (ModuleNotFoundError, the repr of a built-in
  module and of ExtensionFileLoader) and of _imp.create_dynamic, with
  PascalInit_ for PyInit_. }

{$mode objfpc}{$H+}

uses
  cmem, SysUtils, PyTypes, PyErrors, TestKit, Importlib, PascalModules,
  PasDemoApi;

const
{$IFDEF WINDOWS}
  PIC = '';
{$ELSE}
  PIC = '-Cg ';
{$ENDIF}

var
  Dir, LibExt: string;

function Built(const Output: string; const Defines: string): Boolean;
var
  Args: string;
begin
  { the flags of the suite's build (-Px86_64 and the -Fu list on
    Windows), and position-independent code on Linux }
  Args := '-v0e -B ' + PIC + GetEnvironmentVariable('FPC_EXTRA_FLAGS') +
    ' ' + GetEnvironmentVariable('FPC_DEP_FLAGS') + ' ' + Defines +
    ' -Fu../*/ -FU' + Dir + PathDelim + 'u' + ExtractFileName(Output) +
    ' -o' + Output + ' pasdemo_lib.pas';
  ForceDirectories(Dir + PathDelim + 'u' + ExtractFileName(Output));
  try
    Result := ExecuteProcess(ExeSearch('fpc' + ExtractFileExt(ParamStr(0)),
      GetEnvironmentVariable('PATH')), Args) = 0;
  except
    on E: Exception do
    begin
      WriteLn('cannot run fpc: ', E.Message);
      Result := False;
    end;
  end;
end;

function ErrorOf(const Name: string; out E: Exception): string;
begin
  E := nil;
  Result := '';
  try
    ImportModule(Name);
  except
    on X: Exception do
    begin
      Result := X.ClassName + ': ' + X.Message;
      E := Exception(AcquireExceptionObject);
    end;
  end;
end;

procedure TestPorted;
var
  M: IModule;
  E: Exception;
  Names: TStringArray;
  I: Integer;
  Found: Boolean;
begin
  RegisterPortedModules;
  M := ImportModule('json');
  CheckStr('json', M.Name, 'json name');
  CheckStr('<module ''json'' (built-in)>', M.Repr, 'json repr');
  CheckStr('Json', M.GetAttr('__pascal_unit__').Str, 'json unit');
  Check(M.GetPath <> nil, 'json is a package');
  CheckStr('built-in', M.GetSpec.Origin, 'json origin');
  M := ImportModule('statistics');
  CheckStr('Statistics', M.GetAttr('__pascal_unit__').Str,
    'statistics unit');
  Check(M.GetPath = nil, 'statistics is no package');
  M := ImportModule('html.parser');
  CheckStr('HtmlParser', M.GetAttr('__pascal_unit__').Str,
    'html.parser unit');
  CheckStr('<module ''html.parser'' (built-in)>', M.Repr, 'html.parser');
  CheckStr('ElemTree', PortedModuleUnit('xml'), 'xml unit');
  CheckStr('', PortedModuleUnit('nosuch'), 'no unit');
  CheckInt(136, Length(PORTED_MODULES), 'ported modules');
  Names := BuiltinModuleNames;
  Found := False;
  for I := 0 to High(Names) do
    if Names[I] = 'zoneinfo' then
      Found := True;
  Check(Found, 'zoneinfo in builtin_module_names');
  CheckStr('EPyModuleNotFoundError: No module named ''nosuch''',
    ErrorOf('nosuch', E), 'nosuch');
  CheckStr('nosuch', EPyImportError(E).ImportName, 'nosuch name');
  E.Free;
  CheckStr('EPyModuleNotFoundError: No module named ''statistics.x''; ' +
    '''statistics'' is not a package', ErrorOf('statistics.x', E),
    'not a package');
  E.Free;
end;

procedure FillMine(const Module: IModule);
begin
  Module.SetAttr('version', ModuleStr('1.0'));
end;

procedure TestRegistered;
var
  M: IModule;
begin
  RegisterPascalModule('mylib', @FillMine);
  M := ImportModule('mylib');
  CheckStr('1.0', M.GetAttr('version').Str, 'mylib version');
  CheckStr('<module ''mylib'' (built-in)>', M.Repr, 'mylib repr');
  { a port's own filler replaces the default one }
  RegisterPascalModule('graphlib', @FillMine);
  M := ImportModule('graphlib');
  CheckStr('1.0', M.GetAttr('version').Str, 'graphlib filled');
  Check(not M.HasAttr('__pascal_unit__'), 'graphlib default replaced');
end;

procedure TestLibrary;
var
  M: IModule;
  G: IPasDemoGreeter;
  E: Exception;
  F: TextFile;
  Msg: string;
begin
  if not Built(Dir + PathDelim + 'pasdemo' + LibExt, '') or
    not Built(Dir + PathDelim + 'pasbad' + LibExt, '-dNOINIT') then
  begin
    Check(False, 'building pasdemo_lib with fpc');
    Exit;
  end;
  AssignFile(F, Dir + PathDelim + 'broken' + LibExt);
  Rewrite(F);
  Write(F, 'not a library');
  CloseFile(F);
  SetLength(SysPath, Length(SysPath) + 1);
  SysPath[High(SysPath)] := Dir;
  InvalidateCaches;
  { without the hook, importlib cannot load it; on Windows '.dll' is not
    an extension suffix until InstallPascalLibraries adds it }
{$IFDEF WINDOWS}
  CheckStr('EPyModuleNotFoundError: No module named ''pasdemo''',
    ErrorOf('pasdemo', E), 'no hook');
{$ELSE}
  CheckStr('EPyImportError: ImportCreateDynamic is not set: cannot load ' +
    'extension modules', ErrorOf('pasdemo', E), 'no hook');
{$ENDIF}
  E.Free;
  InstallPascalLibraries;
  M := ImportModule('pasdemo');
  CheckStr('pasdemo', M.Name, 'pasdemo name');
  CheckStr(Dir + PathDelim + 'pasdemo' + LibExt, M.GetSpec.Origin,
    'pasdemo origin');
  { the module repr shows the file as %r does: a backslash is doubled }
  CheckStr('<module ''pasdemo'' from ''' + StringReplace(Dir + PathDelim +
    'pasdemo' + LibExt, '\', '\\', [rfReplaceAll]) + '''>', M.Repr,
    'pasdemo repr');
  CheckStr('A module written in Pascal.', M.GetAttr('__doc__').Str, 'doc');
  CheckInt64(42, M.GetAttr('answer').Int, 'answer');
  CheckStrArray(['alpha', 'beta'], M.GetAttr('names').List, 'names');
  Check(Supports(M.GetAttr('greeter').Obj, IPasDemoGreeter, G),
    'greeter interface');
  if G <> nil then
  begin
    CheckStr('Hello, Andrew, from Pascal', G.Greet('Andrew'), 'Greet');
    CheckInt64(5, G.Add(2, 3), 'Add');
  end;
  G := nil;
  Check(ImportModule('pasdemo') = M, 'imported once');
  Check(Pos('<_frozen_importlib_external.ExtensionFileLoader object',
    M.GetLoader.Repr) = 1, 'loader repr');
  CheckStr('EPyImportError: dynamic module does not define module export ' +
    'function (PascalInit_pasbad)', ErrorOf('pasbad', E), 'no init');
  CheckStr('pasbad', EPyImportError(E).ImportName, 'no init name');
  CheckStr(Dir + PathDelim + 'pasbad' + LibExt, EPyImportError(E).ImportPath,
    'no init path');
  E.Free;
  Msg := ErrorOf('broken', E);
  CheckStr('EPyImportError', Copy(Msg, 1, 14), 'broken library');
  CheckStr('broken', EPyImportError(E).ImportName, 'broken name');
  E.Free;
end;

begin
{$IFDEF WINDOWS}
  LibExt := '.dll';
{$ELSE}
  LibExt := '.so';
{$ENDIF}
  Dir := IncludeTrailingPathDelimiter(GetTempDir(False)) + 'pascalmodules_' +
    IntToStr(GetProcessID);
  ForceDirectories(Dir);
  TestPorted;
  TestRegistered;
  TestLibrary;
  Halt(TestFinish);
end.
