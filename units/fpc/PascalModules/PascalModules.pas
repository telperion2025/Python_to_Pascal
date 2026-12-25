unit PascalModules;

{ PascalModules - importing libraries written in Pascal through the port of
  importlib (an FPC addition; no CPython module of this name).

  Two kinds of module written in Pascal can be imported:

  - The ports of units/fpc. RegisterPortedModules makes each module of the
    standard library that a unit ports a built-in module of that name
    (AddBuiltinModule), so ImportModule('json') finds it, as CPython finds a
    module of its own built in. ported_modules.inc lists them (written by
    src/pascal_modules.py from src/fpc_coverage.py). The module is filled by
    a procedure that a program can give with RegisterPascalModule; the
    default one sets __pascal_unit__ to the name of the unit to use (an FPC
    addition), and __path__ to an empty list for a module that is a package
    in CPython, so that its submodules (html.parser) import. A function of
    a port is called through its unit: a module holds texts, integers,
    lists of texts and interfaces, not Pascal functions, so the module of a
    port has none of the port's functions until its unit fills it with
    interfaces.
  - A Pascal library compiled as a shared library (a .so, or a .dll on
    Windows), found on sys.path as CPython finds an extension module:
    InstallPascalLibraries sets Importlib's ImportCreateDynamic, so that
    ExtensionFileLoader.create_module loads it. Where CPython's
    _imp.create_dynamic calls the library's PyInit_<name>, this calls its
    exported procedure PascalInit_<name>(const Module: IModule), cdecl,
    which fills the new module, as a single-phase extension module's
    init function fills it; <name> is the last part of the module's name.
    A library without one raises ImportError as CPython does, with
    "dynamic module does not define module export function
    (PascalInit_<name>)"; one that cannot be loaded raises ImportError with
    the loader's message, and the name and path of the module. A library
    stays loaded until the end of the program, as in CPython. On Windows
    '.dll' is added to EXTENSION_SUFFIXES (and the FileFinder path hook
    made again with it).

  The program and every library it loads must be built with the same FPC
  and the same Importlib unit, and use the cmem unit first (one memory
  manager for the strings and interfaces they pass); pasdemo_lib.pas is
  such a library. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Importlib;

type
  TPortedModule = record
    Name, UnitName: string;
    IsPackage: Boolean;
  end;

  { what a Pascal library exports as PascalInit_<name> }
  TPascalInitProc = procedure(const Module: IModule); cdecl;

{$I ported_modules.inc}

const
  INIT_PREFIX = 'PascalInit_';

{ makes every ported module a built-in module (see the header) }
procedure RegisterPortedModules;
{ the module Name, written in Pascal, filled by Fill; a port's own
  filler replaces the default one }
procedure RegisterPascalModule(const Name: string; Fill: TModuleProc);
{ the unit that ports the module Name, '' for none }
function PortedModuleUnit(const Name: string): string;
{ lets importlib load Pascal libraries (see the header) }
procedure InstallPascalLibraries;
{ _imp.create_dynamic(spec) for a Pascal library }
function CreatePascalModule(const Spec: IModuleSpec): IModule;

implementation

uses
  dynlibs, PyTypes;

var
  { kept open, as their code is in use until the program ends }
  Libraries: array of TLibHandle = nil;

function PortedIndex(const Name: string): Integer;
begin
  for Result := 0 to High(PORTED_MODULES) do
    if PORTED_MODULES[Result].Name = Name then
      Exit;
  Result := -1;
end;

function PortedModuleUnit(const Name: string): string;
var
  I: Integer;
begin
  I := PortedIndex(Name);
  if I < 0 then
    Result := ''
  else
    Result := PORTED_MODULES[I].UnitName;
end;

procedure FillPorted(const Module: IModule);
var
  I: Integer;
begin
  I := PortedIndex(Module.Name);
  if I < 0 then
    Exit;
  { so that a program can see where it comes from }
  Module.SetAttr('__pascal_unit__', ModuleStr(PORTED_MODULES[I].UnitName));
  { a package has a path, here an empty one }
  if PORTED_MODULES[I].IsPackage then
    Module.SetAttr('__path__', ModuleList(nil));
end;

procedure RegisterPortedModules;
var
  I: Integer;
begin
  for I := 0 to High(PORTED_MODULES) do
    { the module is filled when it is imported }
    AddBuiltinModule(PORTED_MODULES[I].Name, @FillPorted);
end;

procedure RegisterPascalModule(const Name: string; Fill: TModuleProc);
begin
  AddBuiltinModule(Name, Fill);
end;

function ShortName(const Name: string): string;
var
  I: Integer;
begin
  Result := Name;
  { only the part after the last dot }
  for I := Length(Name) downto 1 do
    if Name[I] = '.' then
      Exit(Copy(Name, I + 1, MaxInt));
end;

function CreatePascalModule(const Spec: IModuleSpec): IModule;
var
  Lib: TLibHandle;
  Init: TPascalInitProc;
  Path, Export: string;
begin
  Path := Spec.Origin;
  { load the library into the program }
  Lib := LoadLibrary(Path);
  if Lib = NilHandle then
    raise NewImportError(GetLoadErrorStr, Spec.Name, Path);
  Export := INIT_PREFIX + ShortName(Spec.Name);
  { the routine has the name of the module at its end }
  Init := TPascalInitProc(GetProcedureAddress(Lib, Export));
  if not Assigned(Init) then
  begin
    UnloadLibrary(Lib);
    raise NewImportError('dynamic module does not define module export ' +
      'function (' + Export + ')', Spec.Name, Path);
  end;
  { remember it }
  SetLength(Libraries, Length(Libraries) + 1);
  Libraries[High(Libraries)] := Lib;
  Result := TModule.Create(Spec.Name);
  { the library fills the module itself }
  Init(Result);
end;

procedure InstallPascalLibraries;
{$IFDEF WINDOWS}
var
  I: Integer;
  Found: Boolean;
{$ENDIF}
begin
  { Importlib calls this for such files }
  ImportCreateDynamic := @CreatePascalModule;
{$IFDEF WINDOWS}
  Found := False;
  { Python knows only .pyd there, so add this one too }
  for I := 0 to High(ExtensionSuffixes) do
    if ExtensionSuffixes[I] = '.dll' then
      Found := True;
  if not Found then
  begin
    SetLength(ExtensionSuffixes, Length(ExtensionSuffixes) + 1);
    ExtensionSuffixes[High(ExtensionSuffixes)] := '.dll';
    { the FileFinder hook has the suffixes of when it was made }
    for I := 0 to High(SysPathHooks) do
      if (SysPathHooks[I] as TObject) is TFileFinderHook then
        SysPathHooks[I] := TFileFinderHook.Create(SupportedFileLoaders);
    SysPathImporterCache.Clear;
  end;
{$ENDIF}
end;

end.
