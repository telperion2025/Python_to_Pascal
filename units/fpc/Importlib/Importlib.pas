unit Importlib;

{ Importlib - Pascal port of CPython 3.12's importlib: Lib/importlib/
  _bootstrap.py, _bootstrap_external.py, __init__.py, util.py and the Loader
  of _abc.py, with import_from of Python/ceval.c, the attribute errors of
  Objects/moduleobject.c and the source hash of Python/import.c.

  This is the import system: finders, loaders, specs, modules, the caches and
  the order in which all of it happens. What it cannot do on its own is to
  run a module, because there is no Python here:

  - compile() is ImportCompile and exec() is ImportExec. A program with an
    interpreter of its own sets them. Without them a module can be found and
    read, and importing it raises NotImplementedError.
  - A module written in Pascal is a built-in module: AddBuiltinModule gives
    it a name and a procedure that fills it. Source that is part of the
    program is a frozen module: AddFrozenModule.
  - The code in a .pyc file is not read, only its header; ImportExec gets the
    marshalled bytes. A .pyc file is written when the code object of
    ImportCompile has such bytes: PyCompile.SourceToCode is such a function.
  - An extension module of CPython cannot be loaded; ImportCreateDynamic and
    ImportExecDynamic are the place for something else. The PascalModules
    unit sets ImportCreateDynamic to load Pascal libraries (.so, .dll), and
    makes the ports of units/fpc built-in modules.

  - What is in the module sys in Python are the variables Sys... below. sys
    has no search path at the start of the program.
  - A module is an IModule. Its dictionary holds TModuleValue: None, texts,
    integers, lists of texts and interfaces.
  - hasattr() of a loader is Has. TLoader.Has is true for the methods that a
    class overrides.
  - __path__ and submodule_search_locations are an ISearchPath: a list, or
    the path of a namespace package, which looks again when its parent has
    changed.
  - Python's FileLoader and SourceLoader are two base classes of
    SourceFileLoader. Here SourceLoader descends from FileLoader; one that
    does not read files overrides GetFilename and GetData, and has no name,
    so that it takes any.
  - The code object of a .pyc file without a source has the path of the
    .pyc file as its filename, because co_filename is in the bytes that are
    not read.
  - Modules that refer to each other live until the end of the program, or
    until FinalizeModules.
  - A function __getattr__ of a module is not called.
  - Text is UTF-8.
  - Not ported: importlib.metadata, importlib.resources and the resource
    readers, WindowsRegistryFinder, _bless_my_loader, module_from_spec of
    objects that are not loaders, and what is only needed to start Python.

  Exceptions are those of PyErrors with Python's texts; the attributes name
  and path of ImportError are ImportName and ImportPath. SyntaxError comes
  from LineCache (ESourceEncoding) or from ImportCompile. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, Threading;

const
  { _RAW_MAGIC_NUMBER: of the bytecode of CPython 3.12 }
  RawMagicNumber = 3531 or $0A0D shl 16;

type
  IModule = interface;
  IModuleSpec = interface;
  ILoader = interface;

  { a list of texts that can be another one each time }
  ISearchPath = interface
    ['{3C1D0C52-6D1B-4B5E-9D0E-5B0A4C8A1F01}']
    function Items: TStringArray;
    procedure Append(const Item: string);
    function Repr: string;
  end;

  TModuleValueKind = (mvNone, mvStr, mvInt, mvList, mvObject);
  { a value in the dictionary of a module }
  TModuleValue = record
    Kind: TModuleValueKind;
    Str: string;
    Int: Int64;
    List: TStringArray;
    Obj: IUnknown;                 { of mvObject, never nil }
  end;

  { a code object }
  ICode = interface
    ['{3C1D0C52-6D1B-4B5E-9D0E-5B0A4C8A1F02}']
    { co_filename }
    function Filename: string;
    { what was compiled; empty when it comes from a .pyc file }
    function Source: TByteArray;
    { marshal.dumps(code); empty when there is none }
    function Marshalled: TByteArray;
  end;

  TPyCode = class(TInterfacedObject, ICode)
  private
    FFilename: string;
    FSource, FMarshalled: TByteArray;
  public
    constructor Create(const AFilename: string; const ASource,
      AMarshalled: TByteArray);
    function Filename: string;
    function Source: TByteArray;
    function Marshalled: TByteArray;
  end;

  { types.ModuleType }
  IModule = interface
    ['{3C1D0C52-6D1B-4B5E-9D0E-5B0A4C8A1F03}']
    { False: there is no such attribute }
    function TryGetAttr(const Name: string; out Value: TModuleValue):
      Boolean;
    { AttributeError without it }
    function GetAttr(const Name: string): TModuleValue;
    procedure SetAttr(const Name: string; const Value: TModuleValue);
    procedure DelAttr(const Name: string);
    function HasAttr(const Name: string): Boolean;
    { the keys of __dict__ }
    function Names: TStringArray;
    { _PyModule_Clear: drops all attributes }
    procedure Clear;
    function Repr: string;
    { __name__, __spec__, __loader__ and __path__; '' or nil when they are
      missing or None }
    function GetName: string;
    function GetSpec: IModuleSpec;
    function GetLoader: ILoader;
    function GetPath: ISearchPath;
    property Name: string read GetName;
    property Spec: IModuleSpec read GetSpec;
    property Loader: ILoader read GetLoader;
    property Path: ISearchPath read GetPath;
  end;

  { importlib.machinery.ModuleSpec }
  IModuleSpec = interface
    ['{3C1D0C52-6D1B-4B5E-9D0E-5B0A4C8A1F04}']
    function GetName: string;
    procedure SetName(const Value: string);
    function GetLoader: ILoader;
    procedure SetLoader(const Value: ILoader);
    function GetOrigin: string;
    procedure SetOrigin(const Value: string);
    function HasOrigin: Boolean;
    { origin = None }
    procedure ClearOrigin;
    function GetLoaderState: IUnknown;
    procedure SetLoaderState(const Value: IUnknown);
    function GetLocations: ISearchPath;
    procedure SetLocations(const Value: ISearchPath);
    function GetCached: string;
    procedure SetCached(const Value: string);
    function HasCached: Boolean;
    function GetHasLocation: Boolean;
    procedure SetHasLocation(Value: Boolean);
    function GetInitializing: Boolean;
    procedure SetInitializing(Value: Boolean);
    { _uninitialized_submodules }
    procedure PushSubmodule(const Child: string);
    procedure PopSubmodule;
    function IsUninitialized(const Child: string): Boolean;
    { the name of the module's parent }
    function Parent: string;
    function EqualTo(const Other: IModuleSpec): Boolean;
    function Repr: string;
    property Name: string read GetName write SetName;
    { nil for None, and so are SubmoduleSearchLocations }
    property Loader: ILoader read GetLoader write SetLoader;
    property Origin: string read GetOrigin write SetOrigin;
    property LoaderState: IUnknown read GetLoaderState write SetLoaderState;
    property SubmoduleSearchLocations: ISearchPath read GetLocations
      write SetLocations;
    property Cached: string read GetCached write SetCached;
    property HasLocation: Boolean read GetHasLocation write SetHasLocation;
    property Initializing: Boolean read GetInitializing
      write SetInitializing;
  end;

  TLoaderMethod = (lmCreateModule, lmExecModule, lmLoadModule, lmIsPackage,
    lmGetFilename, lmGetCode, lmGetSource, lmGetData);

  ILoader = interface
    ['{3C1D0C52-6D1B-4B5E-9D0E-5B0A4C8A1F05}']
    { hasattr }
    function Has(Method: TLoaderMethod): Boolean;
    { nil: the usual module }
    function CreateModule(const Spec: IModuleSpec): IModule;
    procedure ExecModule(const Module: IModule);
    function LoadModule(const Fullname: string): IModule;
    function IsPackage(const Fullname: string): Boolean;
    function GetFilename(const Fullname: string): string;
    { nil for None }
    function GetCode(const Fullname: string): ICode;
    { False for None }
    function GetSource(const Fullname: string; out Source: string): Boolean;
    function GetData(const Path: string): TByteArray;
    { _ORIGIN; '' without it }
    function Origin: string;
    function EqualTo(const Other: ILoader): Boolean;
    { the qualified name of the class }
    function TypeName: string;
    function Repr: string;
  end;

  { importlib.abc.MetaPathFinder }
  IMetaPathFinder = interface
    ['{3C1D0C52-6D1B-4B5E-9D0E-5B0A4C8A1F06}']
    { nil when it is not found. Path is nil for a module without parent. }
    function FindSpec(const Fullname: string; const Path: ISearchPath;
      const Target: IModule): IModuleSpec;
    procedure InvalidateCaches;
  end;

  { importlib.abc.PathEntryFinder }
  IPathEntryFinder = interface
    ['{3C1D0C52-6D1B-4B5E-9D0E-5B0A4C8A1F07}']
    function FindSpec(const Fullname: string; const Target: IModule):
      IModuleSpec;
    procedure InvalidateCaches;
    function Repr: string;
  end;

  { an entry of sys.path_hooks }
  IPathHook = interface
    ['{3C1D0C52-6D1B-4B5E-9D0E-5B0A4C8A1F08}']
    { raises ImportError when the path is not for it }
    function Hook(const Path: string): IPathEntryFinder;
  end;

  TModule = class(TInterfacedObject, IModule)
  private
    FNames: TStringArray;
    FValues: array of TModuleValue;
    { of _LazyModule: loader_state['__dict__'], ['lock'], ['is_loading'];
      no lock for any other module }
    FLazyNames: TStringArray;
    FLazyValues: array of TModuleValue;
    FLazyLock: TThrRLock;
    FIsLoading: Boolean;
    function IndexOf(const Name: string): Integer;
    procedure MakeLazy;
    function LoadLazy: Boolean;
    function Find(const Name: string; out Value: TModuleValue): Boolean;
  public
    constructor Create(const AName: string);
    destructor Destroy; override;
    function TryGetAttr(const Name: string; out Value: TModuleValue):
      Boolean;
    function GetAttr(const Name: string): TModuleValue;
    procedure SetAttr(const Name: string; const Value: TModuleValue);
    procedure DelAttr(const Name: string);
    function HasAttr(const Name: string): Boolean;
    function Names: TStringArray;
    procedure Clear;
    function Repr: string;
    function GetName: string;
    function GetSpec: IModuleSpec;
    function GetLoader: ILoader;
    function GetPath: ISearchPath;
  end;

  TModuleSpec = class(TInterfacedObject, IModuleSpec)
  private
    FName, FOrigin, FCached: string;
    FLoader: ILoader;
    FHasOrigin, FHasCached, FSetFileattr, FInitializing: Boolean;
    FLoaderState: IUnknown;
    FLocations: ISearchPath;
    FSubmodules: TStringArray;
  public
    { is_package makes an empty list of locations }
    constructor Create(const AName: string; const ALoader: ILoader;
      AIsPackage: Boolean = False);
    function GetName: string;
    procedure SetName(const Value: string);
    function GetLoader: ILoader;
    procedure SetLoader(const Value: ILoader);
    function GetOrigin: string;
    procedure SetOrigin(const Value: string);
    function HasOrigin: Boolean;
    procedure ClearOrigin;
    function GetLoaderState: IUnknown;
    procedure SetLoaderState(const Value: IUnknown);
    function GetLocations: ISearchPath;
    procedure SetLocations(const Value: ISearchPath);
    function GetCached: string;
    procedure SetCached(const Value: string);
    function HasCached: Boolean;
    function GetHasLocation: Boolean;
    procedure SetHasLocation(Value: Boolean);
    function GetInitializing: Boolean;
    procedure SetInitializing(Value: Boolean);
    procedure PushSubmodule(const Child: string);
    procedure PopSubmodule;
    function IsUninitialized(const Child: string): Boolean;
    function Parent: string;
    function EqualTo(const Other: IModuleSpec): Boolean;
    function Repr: string;
  end;

  { a plain list }
  TPathList = class(TInterfacedObject, ISearchPath)
  private
    FItems: TStringArray;
  public
    constructor Create(const AItems: array of string);
    function Items: TStringArray;
    procedure Append(const Item: string);
    function Repr: string;
  end;

  { Represents a namespace package's path. It uses the module name to find
    its parent module, and from there it looks up the parent's __path__.
    When this changes, the module's own path is recomputed. }
  TNamespacePath = class(TInterfacedObject, ISearchPath)
  private
    FName: string;
    FPath, FLastParentPath: TStringArray;
    FLastEpoch: Integer;
    function GetParentPath: TStringArray;
  public
    constructor Create(const AName: string; const APath: TStringArray);
    function Items: TStringArray;
    procedure Append(const Item: string);
    function Repr: string;
  end;

  { importlib.abc.Loader: a class overrides the methods that it has }
  TLoader = class(TInterfacedObject, ILoader)
  public
    function Has(Method: TLoaderMethod): Boolean; virtual;
    function CreateModule(const Spec: IModuleSpec): IModule; virtual;
    procedure ExecModule(const Module: IModule); virtual;
    function LoadModule(const Fullname: string): IModule; virtual;
    function IsPackage(const Fullname: string): Boolean; virtual;
    function GetFilename(const Fullname: string): string; virtual;
    function GetCode(const Fullname: string): ICode; virtual;
    function GetSource(const Fullname: string; out Source: string): Boolean;
      virtual;
    function GetData(const Path: string): TByteArray; virtual;
    function Origin: string; virtual;
    function EqualTo(const Other: ILoader): Boolean; virtual;
    { the name of the class without its T }
    function TypeName: string; virtual;
    function Repr: string; virtual;
  end;

  { Base class of common code needed by both SourceLoader and
    SourcelessFileLoader. }
  TLoaderBasics = class(TLoader)
  public
    { True when the last part of the file name is __init__ }
    function IsPackage(const Fullname: string): Boolean; override;
    procedure ExecModule(const Module: IModule); override;
    function LoadModule(const Fullname: string): IModule; override;
  end;

  { Base file loader class which implements the loader protocol methods that
    require file system usage. '' stands for the name of the loader. }
  TFileLoader = class(TLoaderBasics)
  private
    FName, FPath: string;
    procedure CheckName(const Fullname: string);
  public
    constructor Create(const AName, APath: string); virtual;
    function LoadModule(const Fullname: string): IModule; override;
    function GetFilename(const Fullname: string): string; override;
    function GetData(const APath: string): TByteArray; override;
    function EqualTo(const Other: ILoader): Boolean; override;
    function Repr: string; override;
    property Name: string read FName;
    property Path: string read FPath;
  end;
  TFileLoaderClass = class of TFileLoader;

  TPathStats = record
    Mtime: Double;
    HasSize: Boolean;
    Size: Int64;
  end;

  TSourceLoader = class(TFileLoader)
  protected
    { Optional method which writes bytecode to a file. }
    procedure CacheBytecode(const SourcePath, CachePath: string;
      const Data: TByteArray); virtual;
  public
    { Optional method that returns the modification time of the path; OSError
      when it cannot }
    function PathMtime(const APath: string): Double; virtual;
    function PathStats(const APath: string): TPathStats; virtual;
    { Optional method which writes data to a file path. }
    procedure SetData(const APath: string; const Data: TByteArray); virtual;
    function GetSource(const Fullname: string; out Source: string): Boolean;
      override;
    { the code object of ImportCompile }
    function SourceToCode(const Data: TByteArray; const APath: string):
      ICode; virtual;
    { reads and writes the bytecode as well }
    function GetCode(const Fullname: string): ICode; override;
  end;

  { SourceLoader using the file system }
  TSourceFileLoader = class(TSourceLoader)
  private
    procedure WriteData(const APath: string; const Data: TByteArray;
      Mode: Integer);
  protected
    procedure CacheBytecode(const SourcePath, CachePath: string;
      const Data: TByteArray); override;
  public
    function PathStats(const APath: string): TPathStats; override;
    procedure SetData(const APath: string; const Data: TByteArray); override;
  end;

  { Loader which handles sourceless file imports }
  TSourcelessFileLoader = class(TFileLoader)
  public
    function GetCode(const Fullname: string): ICode; override;
    { None as there is no source code }
    function GetSource(const Fullname: string; out Source: string): Boolean;
      override;
  end;

  { Loader for extension modules }
  TExtensionFileLoader = class(TFileLoader)
  public
    function CreateModule(const Spec: IModuleSpec): IModule; override;
    procedure ExecModule(const Module: IModule); override;
    function IsPackage(const Fullname: string): Boolean; override;
    function GetCode(const Fullname: string): ICode; override;
    function GetSource(const Fullname: string; out Source: string): Boolean;
      override;
  end;

  TNamespaceLoader = class(TLoader)
  private
    FPath: ISearchPath;
  public
    constructor Create(const APath: ISearchPath);
    procedure ExecModule(const Module: IModule); override;
    function LoadModule(const Fullname: string): IModule; override;
    function IsPackage(const Fullname: string): Boolean; override;
    function GetCode(const Fullname: string): ICode; override;
    function GetSource(const Fullname: string; out Source: string): Boolean;
      override;
    function Repr: string; override;
    property Path: ISearchPath read FPath;
  end;

  { Meta path import for built-in modules. In Python the class itself is the
    finder and the loader; here it is the object BuiltinImporter. }
  TBuiltinImporter = class(TLoader, IMetaPathFinder)
  private
    procedure Check(const Fullname: string);
  public
    function FindSpec(const Fullname: string; const Path: ISearchPath;
      const Target: IModule): IModuleSpec;
    procedure InvalidateCaches;
    function CreateModule(const Spec: IModuleSpec): IModule; override;
    procedure ExecModule(const Module: IModule); override;
    function IsPackage(const Fullname: string): Boolean; override;
    function GetCode(const Fullname: string): ICode; override;
    function GetSource(const Fullname: string; out Source: string): Boolean;
      override;
    function Origin: string; override;
    function Repr: string; override;
  end;

  { the loader_state of a frozen module; '' for None }
  IFrozenState = interface
    ['{3C1D0C52-6D1B-4B5E-9D0E-5B0A4C8A1F09}']
    function Filename: string;
    function OrigName: string;
  end;

  { Meta path import for frozen modules: the object FrozenImporter }
  TFrozenImporter = class(TLoader, IMetaPathFinder)
  private
    procedure Check(const Fullname: string);
    procedure FixUp(const Module: IModule);
  public
    function FindSpec(const Fullname: string; const Path: ISearchPath;
      const Target: IModule): IModuleSpec;
    procedure InvalidateCaches;
    function CreateModule(const Spec: IModuleSpec): IModule; override;
    procedure ExecModule(const Module: IModule); override;
    function LoadModule(const Fullname: string): IModule; override;
    function IsPackage(const Fullname: string): Boolean; override;
    function GetCode(const Fullname: string): ICode; override;
    function GetSource(const Fullname: string; out Source: string): Boolean;
      override;
    function Origin: string; override;
    function Repr: string; override;
  end;

  { Meta path finder for sys.path and package __path__ attributes: the object
    PathFinder }
  TPathFinder = class(TInterfacedObject, IMetaPathFinder)
  public
    { Call the invalidate_caches() method on all path entry finders stored in
      sys.path_importer_cache (where implemented). }
    procedure InvalidateCaches;
    function FindSpec(const Fullname: string; const Path: ISearchPath;
      const Target: IModule): IModuleSpec;
    { the same without the change to a namespace path }
    function GetSpec(const Fullname: string; const Path: TStringArray;
      const Target: IModule): IModuleSpec;
    { the finder for the path entry from sys.path_importer_cache, or a new
      one; nil without one }
    function GetFinder(Path: string): IPathEntryFinder;
  end;

  TLoaderDetails = record
    LoaderClass: TFileLoaderClass;
    { LazyLoader.factory(LoaderClass) }
    Lazy: Boolean;
    Suffixes: TStringArray;
  end;
  TLoaderDetailsArray = array of TLoaderDetails;

  { File-based finder. Interactions with the file system are cached for
    performance, being refreshed when the directory the finder is handling
    has been modified. }
  TFileFinder = class(TInterfacedObject, IPathEntryFinder)
  private
    FPath: string;
    FDetails: TLoaderDetailsArray;
    FPathMtime: Double;
    FCache, FRelaxedCache: TStringList;
    procedure FillCache;
  public
    constructor Create(const APath: string; const Details:
      TLoaderDetailsArray);
    destructor Destroy; override;
    procedure InvalidateCaches;
    function FindSpec(const Fullname: string; const Target: IModule):
      IModuleSpec;
    function Repr: string;
    property Path: string read FPath;
  end;

  { FileFinder.path_hook(*loader_details) }
  TFileFinderHook = class(TInterfacedObject, IPathHook)
  private
    FDetails: TLoaderDetailsArray;
  public
    constructor Create(const Details: TLoaderDetailsArray);
    function Hook(const Path: string): IPathEntryFinder;
  end;

  { A loader that creates a module which defers loading until attribute
    access. }
  TLazyLoader = class(TLoader)
  private
    FLoader: ILoader;
  public
    { TypeError when the loader does not define exec_module() }
    constructor Create(const ALoader: ILoader);
    function CreateModule(const Spec: IModuleSpec): IModule; override;
    procedure ExecModule(const Module: IModule); override;
  end;

  { sys.modules: a name can stand for None, which stops its import }
  TSysModules = class
  private
    FNames: TStringArray;
    FModules: array of IModule;
    function IndexOf(const Name: string): Integer;
  public
    { False: there is no such name; Module can be nil for None }
    function TryGet(const Name: string; out Module: IModule): Boolean;
    { nil for both }
    function Get(const Name: string): IModule;
    function Contains(const Name: string): Boolean;
    procedure SetItem(const Name: string; const Module: IModule);
    { KeyError without it }
    function Pop(const Name: string): IModule;
    { does nothing without it }
    procedure Remove(const Name: string);
    procedure Clear;
    function Names: TStringArray;
  end;

  { sys.path_importer_cache }
  TPathImporterCache = class
  private
    FPaths: TStringArray;
    FFinders: array of IPathEntryFinder;
    function IndexOf(const Path: string): Integer;
  public
    function TryGet(const Path: string; out Finder: IPathEntryFinder):
      Boolean;
    procedure SetItem(const Path: string; const Finder: IPathEntryFinder);
    procedure Remove(const Path: string);
    procedure Clear;
    function Paths: TStringArray;
  end;

  TModuleProc = procedure(const Module: IModule);
  TCompileHook = function(const Source: TByteArray; const Filename: string):
    ICode;
  TExecHook = procedure(const Code: ICode; const Module: IModule);
  TCreateDynamicHook = function(const Spec: IModuleSpec): IModule;
  TVerboseHook = procedure(const Line: string);

  TMetaPath = array of IMetaPathFinder;
  TPathHooks = array of IPathHook;

var
  { sys.modules, sys.path, sys.meta_path, sys.path_hooks,
    sys.path_importer_cache }
  SysModules: TSysModules;
  SysPath: TStringArray = nil;
  SysMetaPath: TMetaPath = nil;
  SysPathHooks: TPathHooks = nil;
  SysPathImporterCache: TPathImporterCache;
  { sys.dont_write_bytecode, sys.flags.optimize, .verbose and
    .ignore_environment }
  SysDontWriteBytecode: Boolean = False;
  SysOptimize: Integer = 0;
  SysVerbose: Integer = 0;
  SysIgnoreEnvironment: Boolean = False;
  { sys.pycache_prefix, sys.implementation.cache_tag, sys._stdlib_dir; '' for
    None }
  SysPycachePrefix: string = '';
  SysCacheTag: string = 'cpython-312';
  SysStdlibDir: string = '';
  { _imp.check_hash_based_pycs: 'default', 'always' or 'never' }
  CheckHashBasedPycs: string = 'default';
  { importlib.machinery.SOURCE_SUFFIXES, BYTECODE_SUFFIXES and
    EXTENSION_SUFFIXES }
  SourceSuffixes, BytecodeSuffixes, ExtensionSuffixes: TStringArray;

  { the entries of sys.meta_path at the start }
  BuiltinImporter: TBuiltinImporter;
  FrozenImporter: TFrozenImporter;
  PathFinder: TPathFinder;

  { compile(source, filename, 'exec'); nil: a code object that only has its
    source }
  ImportCompile: TCompileHook = nil;
  { exec(code, module.__dict__) }
  ImportExec: TExecHook = nil;
  ImportCreateDynamic: TCreateDynamicHook = nil;
  ImportExecDynamic: TModuleProc = nil;
  { gets the messages of python -v; nil: the standard error stream }
  ImportVerbose: TVerboseHook = nil;

function ModuleNone: TModuleValue;
function ModuleStr(const S: string): TModuleValue;
function ModuleInt(I: Int64): TModuleValue;
function ModuleList(const L: TStringArray): TModuleValue;
{ None for nil }
function ModuleObj(const Obj: IUnknown): TModuleValue;

{ sys.builtin_module_names; Fill may be nil }
procedure AddBuiltinModule(const Name: string; Fill: TModuleProc);
function BuiltinModuleNames: TStringArray;
{ _PyImport_FrozenModules: the module OrigName of the standard library as
  Name }
procedure AddFrozenModule(const Name, Source: string; IsPackage: Boolean;
  const OrigName: string);

{ ---- importlib ---- }

{ Import a module. Package is required when performing a relative import: the
  package to use as the anchor point. }
function ImportModule(const Name: string; const Package: string = ''):
  IModule;
{ Reload the module and return it. The module must have been successfully
  imported before. }
function ReloadModule(const Module: IModule): IModule;
{ Call the invalidate_caches() method on all meta path finders stored in
  sys.meta_path (where implemented). }
procedure InvalidateCaches;
{ __import__(name, globals, fromlist=fromlist, level=level): what the import
  statement calls. Globals is the module with the statement, or nil. }
function ImportName(const Name: string; const Globals: IModule;
  const FromList: TStringArray; Level: Integer = 0): IModule;
{ the value of "from module import name" }
function ImportFrom(const Module: IModule; const Name: string):
  TModuleValue;

{ ---- importlib.util ---- }

{ Find the spec for the module: of sys.modules, or of a finder; nil when no
  spec was found. A parent is imported. }
function FindSpec(const Name: string; const Package: string = ''):
  IModuleSpec;
function ModuleFromSpec(const Spec: IModuleSpec): IModule;
{ Resolve a relative module name to an absolute one. }
function ResolveName(const Name, Package: string): string;
{ Return a spec from a file location; nil when no loader is for the file.
  Without a location the loader is asked for it. }
function SpecFromFileLocation(const Name, Location: string): IModuleSpec;
function SpecFromFileLocation(const Name, Location: string;
  const Loader: ILoader): IModuleSpec; overload;
function SpecFromFileLocation(const Name, Location: string;
  const Loader: ILoader; const Locations: ISearchPath): IModuleSpec;
  overload;
function SpecFromFileLocation(const Name: string; const Loader: ILoader):
  IModuleSpec; overload;
{ Return a spec based on various loader methods. }
function SpecFromLoader(const Name: string; const Loader: ILoader):
  IModuleSpec;
function SpecFromLoader(const Name: string; const Loader: ILoader;
  const Origin: string): IModuleSpec; overload;
function SpecFromLoader(const Name: string; const Loader: ILoader;
  const Origin: string; IsPackage: Boolean): IModuleSpec; overload;
{ _bootstrap._load: a new module in sys.modules, loaded by the spec's
  loader }
function LoadSpec(const Spec: IModuleSpec): IModule;
{ Given the path to a .py file, return the path to its .pyc file.
  NotImplementedError when SysCacheTag is empty. }
function CacheFromSource(const Path: string): string;
{ '' for no optimization }
function CacheFromSource(const Path, Optimization: string): string;
  overload;
{ the deprecated parameter debug_override }
function CacheFromSourceDebug(const Path: string; DebugOverride: Boolean):
  string;
{ Given the path to a .pyc file, return the path to its .py file. }
function SourceFromCache(const Path: string): string;
{ Decode bytes representing source code and return the string. Universal
  newline support is used in the decoding. }
function DecodeSource(const Bytes: TByteArray): string;
{ Return the hash of *source_bytes* as used in hash-based pyc files. }
function SourceHash(const Bytes: TByteArray): TByteArray;
{ importlib.util.MAGIC_NUMBER }
function MagicNumber: TByteArray;

{ ---- for other loaders and finders ---- }

procedure VerboseMessage(const Message: string; Verbosity: Integer = 1);
{ ImportError(message, name=name, path=path) }
function NewImportError(const Msg, Name: string; const Path: string = ''):
  EPyImportError;
{ Perform basic validity checking of a pyc header and return the flags field,
  which determines how the pyc should be further validated against the
  source. }
function ClassifyPyc(const Data: TByteArray; const Name, Path: string):
  LongWord;
procedure ValidateHashPyc(const Data, Hash: TByteArray; const Name,
  Path: string);
{ marshal.loads() of Data, which has to be a code object; nil when it is
  something else }
function UnmarshalCode(const Data: TByteArray; const Filename: string): ICode;
{ Compile bytecode as found in a pyc: the data after the header. }
function CompileBytecode(const Data: TByteArray; const Name, BytecodePath,
  SourcePath: string): ICode;
{ compile() }
function CompileSource(const Source: TByteArray; const Filename: string):
  ICode;
{ exec(); NotImplementedError without ImportExec }
procedure ExecuteCode(const Code: ICode; const Module: IModule);
{ Load the specified module into sys.modules and return it: load_module() for
  a loader with exec_module() }
function LoadModuleShim(const Loader: ILoader; const Fullname: string):
  IModule;
procedure FixUpModule(const Module: IModule; const Name, Pathname: string;
  const CPathname: string = '');
{ _code_to_timestamp_pyc, _code_to_hash_pyc: the contents of a .pyc file,
  where Code is marshal.dumps() of the code object }
function TimestampPyc(const Code: TByteArray; Mtime, SourceSize: Int64):
  TByteArray;
function HashPyc(const Code, Hash: TByteArray; Checked: Boolean): TByteArray;
{ _calc_mode: the mode of the bytecode file of a source file }
function PycMode(const Path: string): Integer;
{ _write_atomic: other programs see the old file or the new one }
procedure WriteAtomic(const Path: string; const Data: TByteArray;
  Mode: Integer);
{ _path_join, _path_split: only the separators count }
function ImportPathJoin(const Parts: array of string): string;
procedure ImportPathSplit(const Path: string; out Head, Tail: string);
{ the details of the extension, source and bytecode loaders }
function SupportedFileLoaders: TLoaderDetailsArray;
{ Put a hook in front of sys.path_hooks, and there again with each
  ResetImportSystem. }
procedure AddStandardPathHook(const Hook: IPathHook);
{ sys.path_hooks and sys.meta_path as they are at the start }
procedure ResetImportSystem;
{ What happens to the modules at the end of Python, and of this program:
  sys.modules and all modules there are become empty. Modules that refer to
  each other, such as a package and what is in it, are not freed before
  that. }
procedure FinalizeModules;

implementation

uses
  StringX, OsPath, Os, Warnings, LineCache, Codecs;

type
  TBuiltinEntry = record
    Name: string;
    Fill: TModuleProc;
  end;

  TFrozenEntry = record
    Name, Source, OrigName: string;
    IsPackage: Boolean;
  end;

  TFrozenState = class(TInterfacedObject, IFrozenState)
  private
    FFilename, FOrigName: string;
  public
    constructor Create(const AFilename, AOrigName: string);
    function Filename: string;
    function OrigName: string;
  end;

  { _bootstrap._ModuleLock }
  TModuleLock = class
  private
    FWakeup: TThrLock;
    FName: string;
    FOwner: TThreadID;
    { how often the owner has it, and how many wait }
    FCount, FWaiters: Integer;
    FRefs: Integer;                { of the users of _get_module_lock }
  public
    constructor Create(const AName: string);
    destructor Destroy; override;
    procedure Acquire;
    procedure Release;
    function Repr: string;
  end;

  TBlockedThread = record
    Tid: TThreadID;
    { a thread can wait for a lock while it is about to wait for another }
    Locks: array of TModuleLock;
  end;

  TReloading = record
    Name: string;
    Module: IModule;
  end;

  TThreadIDArray = array of TThreadID;

const
  PathSep = {$IFDEF WINDOWS}'\'{$ELSE}'/'{$ENDIF};
  PathSeparators = {$IFDEF WINDOWS}['\', '/']{$ELSE}['/']{$ENDIF};
  PycacheDir = '__pycache__';
  OptPrefix = 'opt-';
  ErrMsgPrefix = 'No module named ';

var
  Builtins: array of TBuiltinEntry = nil;
  Frozens: array of TFrozenEntry = nil;
  { _module_locks and _blocking_on, which LockGuard protects }
  ModuleLocks: array of TModuleLock = nil;
  BlockingOn: array of TBlockedThread = nil;
  Reloading: array of TReloading = nil;
  StandardHooks: TPathHooks = nil;
  LockGuard: TRTLCriticalSection;
  { _imp.acquire_lock() }
  ImportLock: TRTLCriticalSection;
  { what the GIL does for the dictionaries }
  StateGuard: TRTLCriticalSection;
  { every TModule there is }
  AllModules: TFPList = nil;
  { needed to give up cycles of modules at the end }
  {$IFDEF WINDOWS}
  PathLib: TPathLib;
  {$ENDIF}
  { goes up when the caches are dropped, so that paths are looked at again }
  { _NamespacePath._epoch }
  NamespaceEpoch: Integer = 0;
  { these keep the three finders alive }
  KeepBuiltin, KeepFrozen, KeepPath: IUnknown;

{ ---- small helpers ---- }

function SameObject(const A, B: IUnknown): Boolean;
var
  X, Y: IUnknown;
begin
  if (A = nil) or (B = nil) then
    Exit((A = nil) and (B = nil));
  { one object can have many interfaces, but only one IUnknown }
  X := A as IUnknown;
  Y := B as IUnknown;
  Result := Pointer(X) = Pointer(Y);
end;

function RFind(const S: string; C: Char): Integer;
begin
  Result := Length(S);
  while (Result > 0) and (S[Result] <> C) do
    Dec(Result);
end;

{ s.rpartition('.')[0] and [2] }
function ParentName(const S: string): string;
var
  I: Integer;
begin
  I := RFind(S, '.');
  if I = 0 then
    Exit('');
  Result := Copy(S, 1, I - 1);
end;

function TailName(const S: string): string;
begin
  Result := Copy(S, RFind(S, '.') + 1, MaxInt);
end;

function EndsWithAny(const S: string; const Suffixes: TStringArray): Boolean;
var
  I, L: Integer;
begin
  for I := 0 to High(Suffixes) do
  begin
    L := Length(Suffixes[I]);
    if (Length(S) >= L) and
      { the end of the text }
      (Copy(S, Length(S) - L + 1, L) = Suffixes[I]) then
      Exit(True);
  end;
  Result := False;
end;

function StripSeps(const S: string): string;
var
  L: Integer;
begin
  L := Length(S);
  while (L > 0) and (S[L] in PathSeparators) do
    Dec(L);
  Result := Copy(S, 1, L);
end;

function IsAlnum(const S: string): Boolean;
var
  I: Integer;
begin
  Result := S <> '';
  for I := 1 to Length(S) do
    { every byte of a letter beyond ASCII counts as one }
    if not (S[I] in ['0'..'9', 'A'..'Z', 'a'..'z', #128..#255]) then
      Exit(False);
end;

function ListRepr(const L: TStringArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(L) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PythonReprStr(L[I]);
  end;
  Result := Result + ']';
end;

function SameStrings(const A, B: TStringArray): Boolean;
var
  I: Integer;
begin
  if Length(A) <> Length(B) then
    Exit(False);
  for I := 0 to High(A) do
    if A[I] <> B[I] then
      Exit(False);
  Result := True;
end;

procedure AddString(var L: TStringArray; const S: string);
begin
  { a copy, as others may still use the old array }
  L := Copy(L);
  SetLength(L, Length(L) + 1);
  L[High(L)] := S;
end;

function RawToBytes(const S: RawByteString): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  if S <> '' then
    Move(S[1], Result[0], Length(S));
end;

function BytesToRaw(const B: TByteArray; First, Count: Integer):
  RawByteString;
begin
  Result := '';
  { no more than there is }
  if First + Count > Length(B) then
    Count := Length(B) - First;
  if Count <= 0 then
    Exit;
  SetLength(Result, Count);
  Move(B[First], Result[1], Count);
end;

function UInt32At(const B: TByteArray; First: Integer): LongWord;
begin
  { the low byte comes first in these files }
  Result := LongWord(B[First]) or LongWord(B[First + 1]) shl 8 or
    LongWord(B[First + 2]) shl 16 or LongWord(B[First + 3]) shl 24;
end;

procedure AddUInt32(var B: TByteArray; V: Int64);
var
  L, I: Integer;
begin
  L := Length(B);
  SetLength(B, L + 4);
  for I := 0 to 3 do
    B[L + I] := Byte((V shr (8 * I)) and $FF);
end;

procedure AddBytes(var B: TByteArray; const Data: TByteArray);
var
  L: Integer;
begin
  if Data = nil then
    Exit;
  L := Length(B);
  SetLength(B, L + Length(Data));
  Move(Data[0], B[L], Length(Data));
end;

procedure SetImportAttrs(E: EPyImportError; const Name, Path: string);
begin
  E.ImportName := Name;
  E.ImportPath := Path;
end;

function NewImportError(const Msg, Name: string; const Path: string):
  EPyImportError;
begin
  Result := EPyImportError.Create(Msg);
  SetImportAttrs(Result, Name, Path);
end;

function NewModuleNotFound(const Msg, Name: string): EPyModuleNotFoundError;
begin
  Result := EPyModuleNotFoundError.Create(Msg);
  SetImportAttrs(Result, Name, '');
end;

procedure WarnImport(const Msg: string; Category: TClass);
begin
  DefaultWarnings.Warn(Msg, Category, '<frozen importlib._bootstrap>', 1,
    'importlib._bootstrap');
end;

procedure VerboseMessage(const Message: string; Verbosity: Integer);
var
  S: string;
begin
  if SysVerbose < Verbosity then
    Exit;
  S := Message;
  { all lines get a number sign, but not those with "import" }
  if (Copy(S, 1, 1) <> '#') and (Copy(S, 1, 7) <> 'import ') then
    S := '# ' + S;
  if Assigned(ImportVerbose) then
    ImportVerbose(S)
  else
    WriteLn(StdErr, S);
end;

{ ---- values ---- }

function ModuleNone: TModuleValue;
begin
  { all fields are set, as the result may hold old values }
  Result.Kind := mvNone;
  Result.Str := '';
  Result.Int := 0;
  Result.List := nil;
  Result.Obj := nil;
end;

function ModuleStr(const S: string): TModuleValue;
begin
  Result := ModuleNone;
  Result.Kind := mvStr;
  Result.Str := S;
end;

function ModuleInt(I: Int64): TModuleValue;
begin
  Result := ModuleNone;
  Result.Kind := mvInt;
  Result.Int := I;
end;

function ModuleList(const L: TStringArray): TModuleValue;
begin
  Result := ModuleNone;
  Result.Kind := mvList;
  Result.List := L;
end;

function ModuleObj(const Obj: IUnknown): TModuleValue;
begin
  Result := ModuleNone;
  if Obj = nil then
    Exit;
  Result.Kind := mvObject;
  Result.Obj := Obj;
end;

function SameValue(const A, B: TModuleValue): Boolean;
begin
  if A.Kind <> B.Kind then
    { True and 1 are the same here, but not 1 and '1' }
    Exit(False);
  case A.Kind of
    mvStr:
      Result := A.Str = B.Str;
    mvInt:
      Result := A.Int = B.Int;
    mvList:
      Result := SameStrings(A.List, B.List);
    mvObject:
      Result := SameObject(A.Obj, B.Obj);
  else
    Result := True;
  end;
end;

function ValueRepr(const V: TModuleValue): string;
var
  M: IModule;
  S: IModuleSpec;
  L: ILoader;
  P: ISearchPath;
begin
  case V.Kind of
    mvStr:
      Result := PythonReprStr(V.Str);
    mvInt:
      Result := IntToStr(V.Int);
    mvList:
      Result := ListRepr(V.List);
    mvObject:
      { ask the object what it can do }
      if Supports(V.Obj, IModule, M) then
        Result := M.Repr
      else if Supports(V.Obj, IModuleSpec, S) then
        Result := S.Repr
      else if Supports(V.Obj, ILoader, L) then
        Result := L.Repr
      else if Supports(V.Obj, ISearchPath, P) then
        Result := P.Repr
      else
        Result := '<object>';
  else
    Result := 'None';
  end;
end;

{ ---- TPyCode, TFrozenState, TPathList ---- }

constructor TPyCode.Create(const AFilename: string; const ASource,
  AMarshalled: TByteArray);
begin
  inherited Create;
  FFilename := AFilename;
  FSource := ASource;
  FMarshalled := AMarshalled;
end;

function TPyCode.Filename: string;
begin
  Result := FFilename;
end;

function TPyCode.Source: TByteArray;
begin
  Result := FSource;
end;

function TPyCode.Marshalled: TByteArray;
begin
  Result := FMarshalled;
end;

constructor TFrozenState.Create(const AFilename, AOrigName: string);
begin
  inherited Create;
  FFilename := AFilename;
  FOrigName := AOrigName;
end;

function TFrozenState.Filename: string;
begin
  Result := FFilename;
end;

function TFrozenState.OrigName: string;
begin
  Result := FOrigName;
end;

constructor TPathList.Create(const AItems: array of string);
var
  I: Integer;
begin
  inherited Create;
  SetLength(FItems, Length(AItems));
  for I := 0 to High(AItems) do
    FItems[I] := AItems[I];
end;

function TPathList.Items: TStringArray;
begin
  Result := FItems;
end;

procedure TPathList.Append(const Item: string);
begin
  AddString(FItems, Item);
end;

function TPathList.Repr: string;
begin
  Result := ListRepr(FItems);
end;

function SamePath(const A, B: ISearchPath): Boolean;
begin
  if SameObject(A, B) then
    Exit(True);
  if (A = nil) or (B = nil) or not (A is TPathList) or
    { only plain lists compare by what is in them }
    not (B is TPathList) then
    Exit(False);
  Result := SameStrings(A.Items, B.Items);
end;

{ ---- TNamespacePath ---- }

constructor TNamespacePath.Create(const AName: string;
  const APath: TStringArray);
begin
  inherited Create;
  FName := AName;
  FPath := APath;
  { later a change of this path tells to search again }
  FLastParentPath := GetParentPath;
  FLastEpoch := NamespaceEpoch;
end;

function TNamespacePath.GetParentPath: TStringArray;
var
  Parent: string;
  M: IModule;
  P: ISearchPath;
begin
  Parent := ParentName(FName);
  if RFind(FName, '.') = 0 then
    { This is a top-level module. sys.path contains the parent path. }
    Exit(SysPath);
  if not SysModules.TryGet(Parent, M) then
    raise EPyKeyError.Create(PythonReprStr(Parent));
  if M = nil then
    raise EPyAttributeError.Create(
      '''NoneType'' object has no attribute ''__path__''');
  { raises an error when the parent is no package }
  M.GetAttr('__path__');
  P := M.Path;
  if P = nil then
    raise EPyTypeError.Create('''NoneType'' object is not iterable');
  Result := P.Items;
end;

function TNamespacePath.Items: TStringArray;
var
  Parent, Found: TStringArray;
  Spec: IModuleSpec;
  Locations: ISearchPath;
begin
  { If the parent's path has changed, recalculate _path }
  Parent := GetParentPath;
  if not SameStrings(Parent, FLastParentPath) or
    (NamespaceEpoch <> FLastEpoch) then
  begin
    Spec := PathFinder.GetSpec(FName, Parent, nil);
    { Note that no changes are made if a loader is returned, but we do
      remember the new parent path }
    if (Spec <> nil) and (Spec.Loader = nil) then
    begin
      Locations := Spec.SubmoduleSearchLocations;
      Found := Locations.Items;
      if Found <> nil then
        FPath := Found;
    end;
    FLastParentPath := Parent;
    FLastEpoch := NamespaceEpoch;
  end;
  Result := FPath;
end;

procedure TNamespacePath.Append(const Item: string);
begin
  AddString(FPath, Item);
end;

function TNamespacePath.Repr: string;
begin
  Result := '_NamespacePath(' + ListRepr(FPath) + ')';
end;

{ ---- TModule ---- }

constructor TModule.Create(const AName: string);
begin
  inherited Create;
  EnterCriticalSection(StateGuard);
  { so that the end of the program can empty each one }
  AllModules.Add(Self);
  LeaveCriticalSection(StateGuard);
  { the five attributes that every module has }
  SetAttr('__name__', ModuleStr(AName));
  SetAttr('__doc__', ModuleNone);
  SetAttr('__package__', ModuleNone);
  SetAttr('__loader__', ModuleNone);
  SetAttr('__spec__', ModuleNone);
end;

destructor TModule.Destroy;
begin
  EnterCriticalSection(StateGuard);
  if AllModules <> nil then
    { the list is gone already at the end of the program }
    AllModules.Remove(Self);
  LeaveCriticalSection(StateGuard);
  FLazyLock.Free;
  inherited Destroy;
end;

function TModule.IndexOf(const Name: string): Integer;
begin
  for Result := 0 to High(FNames) do
    if FNames[Result] = Name then
      Exit;
  Result := -1;
end;

function TModule.Find(const Name: string; out Value: TModuleValue): Boolean;
var
  I: Integer;
begin
  Value := ModuleNone;
  EnterCriticalSection(StateGuard);
  try
    I := IndexOf(Name);
    Result := I >= 0;
    if Result then
      Value := FValues[I];
  finally
    LeaveCriticalSection(StateGuard);
  end;
end;

{ __class__ = _LazyModule }
procedure TModule.MakeLazy;
begin
  { remember all attributes, to see later which ones have changed }
  FLazyNames := Copy(FNames);
  FLazyValues := Copy(FValues);
  FIsLoading := False;
  if FLazyLock = nil then
    FLazyLock := TThrRLock.Create;
end;

{ Trigger the load of the module: _LazyModule.__getattribute__. True when the
  load is going on, so that the attribute is that of an object. }
function TModule.LoadLazy: Boolean;
var
  V: TModuleValue;
  Spec: IModuleSpec;
  Loader: ILoader;
  Me, Now: IModule;
  Name: string;
  NewNames: TStringArray;
  NewValues: array of TModuleValue;
  I, J, N: Integer;
  Changed: Boolean;
begin
  Result := False;
  { not a lazy module }
  if FLazyLock = nil then
    Exit;
  Me := Self;
  FLazyLock.Acquire;
  try
    { Only the first thread to get the lock should trigger the load and reset
      the module's class. The rest can now getattr(). }
    { another thread has done it while this one was waiting }
    if FLazyNames = nil then
      Exit;
    if FIsLoading then
      { Reentrant calls from the same thread must be allowed to proceed
        without triggering the load again. }
      Exit(True);
    FIsLoading := True;
    Find('__spec__', V);
    Spec := V.Obj as IModuleSpec;
    Name := Spec.Name;
    { Figure out exactly what attributes were mutated between the creation of
      the module and now. }
    NewNames := nil;
    NewValues := nil;
    for I := 0 to High(FNames) do
    begin
      { a name that was not there is new }
      Changed := True;
      for J := 0 to High(FLazyNames) do
        if FLazyNames[J] = FNames[I] then
          Changed := not SameValue(FLazyValues[J], FValues[I]);
      if not Changed then
        Continue;
      N := Length(NewNames);
      SetLength(NewNames, N + 1);
      SetLength(NewValues, N + 1);
      NewNames[N] := FNames[I];
      NewValues[N] := FValues[I];
    end;
    Loader := Spec.Loader;
    Loader.ExecModule(Me);
    { If exec_module() was used directly there is no guarantee the module
      object was put into sys.modules. }
    if SysModules.TryGet(Name, Now) and not SameObject(Now, Me) then
      raise EPyValueError.Create('module object for ' +
        PythonReprStr(Name) +
        ' substituted in sys.modules during a lazy load');
    { Update after loading since that's what would happen in an eager loading
      situation. }
    for I := 0 to High(NewNames) do
      SetAttr(NewNames[I], NewValues[I]);
    { Finally, stop triggering this method. }
    FLazyNames := nil;
    FLazyValues := nil;
  finally
    FLazyLock.Release;
  end;
end;

function TModule.TryGetAttr(const Name: string; out Value: TModuleValue):
  Boolean;
begin
  { any look at a lazy module loads it }
  LoadLazy;
  Result := Find(Name, Value);
end;

function TModule.HasAttr(const Name: string): Boolean;
var
  V: TModuleValue;
begin
  Result := TryGetAttr(Name, V);
end;

{ module_getattro of Objects/moduleobject.c }
function TModule.GetAttr(const Name: string): TModuleValue;
var
  V, S: TModuleValue;
  Spec: IModuleSpec;
  Quoted: string;
begin
  { the load is going on, so the module is not complete }
  if LoadLazy and not Find(Name, Result) then
    raise EPyAttributeError.Create(
      '''_LazyModule'' object has no attribute ''' + Name + '''');
  { the usual case }
  if Find(Name, Result) then
    Exit;
  Quoted := '''' + Name + '''';
  if not Find('__name__', V) or (V.Kind <> mvStr) then
    raise EPyAttributeError.Create('module has no attribute ' + Quoted);
  if Find('__spec__', S) and Supports(S.Obj, IModuleSpec, Spec) then
  begin
    { give a hint when the module is only half loaded }
    if Spec.Initializing then
      raise EPyAttributeError.Create('partially initialized module ''' +
        V.Str + ''' has no attribute ' + Quoted +
        ' (most likely due to a circular import)');
    if Spec.IsUninitialized(Name) then
      raise EPyAttributeError.Create('cannot access submodule ' + Quoted +
        ' of module ''' + V.Str +
        ''' (most likely due to a circular import)');
  end;
  raise EPyAttributeError.Create('module ''' + V.Str +
    ''' has no attribute ' + Quoted);
end;

procedure TModule.SetAttr(const Name: string; const Value: TModuleValue);
var
  I: Integer;
  Old: TModuleValue;
begin
  EnterCriticalSection(StateGuard);
  try
    I := IndexOf(Name);
    if I < 0 then
    begin
      I := Length(FNames);
      SetLength(FNames, I + 1);
      SetLength(FValues, I + 1);
      FNames[I] := Name;
    end;
    { the old value goes when the new one is in its place }
    Old := FValues[I];
    FValues[I] := Value;
  finally
    LeaveCriticalSection(StateGuard);
  end;
  { outside the lock, as this may run a destructor }
  Old := ModuleNone;
end;

procedure TModule.DelAttr(const Name: string);
var
  I, J: Integer;
  Old: TModuleValue;
begin
  if (FLazyLock <> nil) and (FLazyNames <> nil) then
    { To trigger the load and raise an exception if the attribute doesn't
      exist. }
    { loads the module first }
    GetAttr(Name);
  Old := ModuleNone;
  EnterCriticalSection(StateGuard);
  try
    I := IndexOf(Name);
    if I < 0 then
      raise EPyAttributeError.Create('''module'' object has no attribute ''' +
        Name + '''');
    Old := FValues[I];
    { close the gap, so that the order stays }
    for J := I + 1 to High(FNames) do
    begin
      FNames[J - 1] := FNames[J];
      FValues[J - 1] := FValues[J];
    end;
    SetLength(FNames, Length(FNames) - 1);
    SetLength(FValues, Length(FNames));
  finally
    LeaveCriticalSection(StateGuard);
  end;
end;

function TModule.Names: TStringArray;
begin
  LoadLazy;
  EnterCriticalSection(StateGuard);
  try
    Result := Copy(FNames);
  finally
    LeaveCriticalSection(StateGuard);
  end;
end;

procedure TModule.Clear;
var
  Old: array of TModuleValue;
begin
  EnterCriticalSection(StateGuard);
  try
    Old := FValues;
    FNames := nil;
    FValues := nil;
    FLazyNames := nil;
    FLazyValues := nil;
  finally
    LeaveCriticalSection(StateGuard);
  end;
  { the values die here, where no lock is held }
  Old := nil;
end;

{ _module_repr_from_spec }
function ReprFromSpec(const Spec: IModuleSpec): string;
var
  Loader: ILoader;
  Name: string;
begin
  Name := PythonReprStr(Spec.Name);
  if Spec.HasOrigin then
  begin
    { a file, or else a word such as built-in }
    if Spec.HasLocation then
      Exit('<module ' + Name + ' from ' + PythonReprStr(Spec.Origin) + '>');
    Exit('<module ' + Name + ' (' + Spec.Origin + ')>');
  end;
  Loader := Spec.Loader;
  if Loader = nil then
    Exit('<module ' + Name + '>');
  { a package without a file of its own }
  if Loader is TNamespaceLoader then
    Exit('<module ' + Name + ' (namespace) from ' +
      ListRepr((Loader as TNamespaceLoader).FPath.Items) + '>');
  Result := '<module ' + Name + ' (' + Loader.Repr + ')>';
end;

{ _module_repr: The implementation of ModuleType.__repr__(). }
function TModule.Repr: string;
var
  V: TModuleValue;
  AName: string;
  ASpec: IModuleSpec;
  ALoader: ILoader;
begin
  ALoader := GetLoader;
  ASpec := GetSpec;
  if ASpec <> nil then
    Exit(ReprFromSpec(ASpec));
  if TryGetAttr('__name__', V) then
    AName := ValueRepr(V)
  else
    AName := '''?''';
  if TryGetAttr('__file__', V) then
    Exit('<module ' + AName + ' from ' + ValueRepr(V) + '>');
  if ALoader = nil then
    Exit('<module ' + AName + '>');
  Result := '<module ' + AName + ' (' + ALoader.Repr + ')>';
end;

function TModule.GetName: string;
var
  V: TModuleValue;
begin
  TryGetAttr('__name__', V);
  Result := V.Str;
end;

function TModule.GetSpec: IModuleSpec;
var
  V: TModuleValue;
begin
  TryGetAttr('__spec__', V);
  if not Supports(V.Obj, IModuleSpec, Result) then
    Result := nil;
end;

function TModule.GetLoader: ILoader;
var
  V: TModuleValue;
begin
  TryGetAttr('__loader__', V);
  if not Supports(V.Obj, ILoader, Result) then
    Result := nil;
end;

function TModule.GetPath: ISearchPath;
var
  V: TModuleValue;
begin
  TryGetAttr('__path__', V);
  { the attribute can be a plain list }
  if V.Kind = mvList then
    Result := TPathList.Create(V.List)
  else if not Supports(V.Obj, ISearchPath, Result) then
    Result := nil;
end;

{ ---- TModuleSpec ---- }

constructor TModuleSpec.Create(const AName: string; const ALoader: ILoader;
  AIsPackage: Boolean);
begin
  inherited Create;
  FName := AName;
  FLoader := ALoader;
  if AIsPackage then
    { not nil, so that it counts as a package }
    FLocations := TPathList.Create([]);
end;

function TModuleSpec.GetName: string;
begin
  Result := FName;
end;

procedure TModuleSpec.SetName(const Value: string);
begin
  FName := Value;
end;

function TModuleSpec.GetLoader: ILoader;
begin
  Result := FLoader;
end;

procedure TModuleSpec.SetLoader(const Value: ILoader);
begin
  FLoader := Value;
end;

function TModuleSpec.GetOrigin: string;
begin
  Result := FOrigin;
end;

procedure TModuleSpec.SetOrigin(const Value: string);
begin
  FOrigin := Value;
  FHasOrigin := True;
end;

function TModuleSpec.HasOrigin: Boolean;
begin
  Result := FHasOrigin;
end;

procedure TModuleSpec.ClearOrigin;
begin
  FOrigin := '';
  FHasOrigin := False;
end;

function TModuleSpec.GetLoaderState: IUnknown;
begin
  Result := FLoaderState;
end;

procedure TModuleSpec.SetLoaderState(const Value: IUnknown);
begin
  FLoaderState := Value;
end;

function TModuleSpec.GetLocations: ISearchPath;
begin
  Result := FLocations;
end;

procedure TModuleSpec.SetLocations(const Value: ISearchPath);
begin
  FLocations := Value;
end;

{ _get_cached }
function CachedName(const Filename: string; out Cached: string): Boolean;
begin
  Cached := '';
  if EndsWithAny(Filename, SourceSuffixes) then
  begin
    Result := SysCacheTag <> '';
    { without a tag Python writes no .pyc files }
    if Result then
      Cached := CacheFromSource(Filename);
  end
  else
  begin
    { a .pyc file is its own cached file }
    Result := EndsWithAny(Filename, BytecodeSuffixes);
    if Result then
      Cached := Filename;
  end;
end;

function TModuleSpec.HasCached: Boolean;
begin
  { found out at the first question only }
  if not FHasCached and FHasOrigin and FSetFileattr then
    FHasCached := CachedName(FOrigin, FCached);
  Result := FHasCached;
end;

function TModuleSpec.GetCached: string;
begin
  if HasCached then
    Result := FCached
  else
    Result := '';
end;

procedure TModuleSpec.SetCached(const Value: string);
begin
  FCached := Value;
  FHasCached := Value <> '';
end;

{ the file name is a real place, not only a word }
function TModuleSpec.GetHasLocation: Boolean;
begin
  Result := FSetFileattr;
end;

procedure TModuleSpec.SetHasLocation(Value: Boolean);
begin
  FSetFileattr := Value;
end;

function TModuleSpec.GetInitializing: Boolean;
begin
  Result := FInitializing;
end;

procedure TModuleSpec.SetInitializing(Value: Boolean);
begin
  FInitializing := Value;
end;

procedure TModuleSpec.PushSubmodule(const Child: string);
begin
  EnterCriticalSection(StateGuard);
  try
    AddString(FSubmodules, Child);
  finally
    LeaveCriticalSection(StateGuard);
  end;
end;

procedure TModuleSpec.PopSubmodule;
{ only for a module that is being imported now }
begin
  EnterCriticalSection(StateGuard);
  try
    SetLength(FSubmodules, Length(FSubmodules) - 1);
  finally
    LeaveCriticalSection(StateGuard);
  end;
end;

function TModuleSpec.IsUninitialized(const Child: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  EnterCriticalSection(StateGuard);
  try
    for I := 0 to High(FSubmodules) do
      if FSubmodules[I] = Child then
        Exit(True);
  finally
    LeaveCriticalSection(StateGuard);
  end;
end;

function TModuleSpec.Parent: string;
begin
  { a package is its own parent, another module has the one above }
  if FLocations = nil then
    Result := ParentName(FName)
  else
    Result := FName;
end;

function TModuleSpec.EqualTo(const Other: IModuleSpec): Boolean;
var
  L: ILoader;
begin
  if Other = nil then
    Exit(False);
  L := Other.Loader;
  Result := (FName = Other.Name) and
    { two missing loaders are equal, or both must say so }
    (((FLoader = nil) and (L = nil)) or
    ((FLoader <> nil) and (L <> nil) and FLoader.EqualTo(L))) and
    (FHasOrigin = Other.HasOrigin) and (FOrigin = Other.Origin) and
    SamePath(FLocations, Other.SubmoduleSearchLocations) and
    (HasCached = Other.HasCached) and (GetCached = Other.Cached) and
    (FSetFileattr = Other.HasLocation);
end;

function TModuleSpec.Repr: string;
begin
  Result := 'ModuleSpec(name=' + PythonReprStr(FName) + ', loader=';
  if FLoader = nil then
    Result := Result + 'None'
  else
    Result := Result + FLoader.Repr;
  if FHasOrigin then
    Result := Result + ', origin=' + PythonReprStr(FOrigin);
  if FLocations <> nil then
    Result := Result + ', submodule_search_locations=' + FLocations.Repr;
  Result := Result + ')';
end;

{ ---- sys.modules and sys.path_importer_cache ---- }

function TSysModules.IndexOf(const Name: string): Integer;
begin
  { the newest names are asked for most often }
  for Result := High(FNames) downto 0 do
    if FNames[Result] = Name then
      Exit;
  Result := -1;
end;

function TSysModules.TryGet(const Name: string; out Module: IModule):
  Boolean;
var
  I: Integer;
begin
  Module := nil;
  EnterCriticalSection(StateGuard);
  try
    I := IndexOf(Name);
    Result := I >= 0;
    { nil can be the value, so the result tells whether the name is there }
    if Result then
      Module := FModules[I];
  finally
    LeaveCriticalSection(StateGuard);
  end;
end;

function TSysModules.Get(const Name: string): IModule;
begin
  TryGet(Name, Result);
end;

function TSysModules.Contains(const Name: string): Boolean;
var
  M: IModule;
begin
  Result := TryGet(Name, M);
end;

procedure TSysModules.SetItem(const Name: string; const Module: IModule);
var
  I: Integer;
  Old: IModule;
begin
  EnterCriticalSection(StateGuard);
  try
    I := IndexOf(Name);
    if I < 0 then
    begin
      I := Length(FNames);
      SetLength(FNames, I + 1);
      SetLength(FModules, I + 1);
      FNames[I] := Name;
    end;
    Old := FModules[I];
    FModules[I] := Module;
  finally
    LeaveCriticalSection(StateGuard);
  end;
  { outside the lock, as this may run a destructor }
  Old := nil;
end;

procedure TSysModules.Remove(const Name: string);
var
  I, J: Integer;
  Old: IModule;
begin
  EnterCriticalSection(StateGuard);
  try
    I := IndexOf(Name);
    if I < 0 then
      { no error, as other code may have taken it out }
      Exit;
    Old := FModules[I];
    for J := I + 1 to High(FNames) do
    begin
      FNames[J - 1] := FNames[J];
      FModules[J - 1] := FModules[J];
    end;
    SetLength(FNames, Length(FNames) - 1);
    SetLength(FModules, Length(FNames));
  finally
    LeaveCriticalSection(StateGuard);
  end;
  Old := nil;
end;

function TSysModules.Pop(const Name: string): IModule;
begin
  if not TryGet(Name, Result) then
    raise EPyKeyError.Create(PythonReprStr(Name));
  Remove(Name);
end;

procedure TSysModules.Clear;
var
  Old: array of IModule;
begin
  EnterCriticalSection(StateGuard);
  try
    Old := FModules;
    FModules := nil;
    FNames := nil;
  finally
    LeaveCriticalSection(StateGuard);
  end;
  Old := nil;
end;

function TSysModules.Names: TStringArray;
begin
  EnterCriticalSection(StateGuard);
  try
    Result := Copy(FNames);
  finally
    LeaveCriticalSection(StateGuard);
  end;
end;

function TPathImporterCache.IndexOf(const Path: string): Integer;
begin
  for Result := 0 to High(FPaths) do
    if FPaths[Result] = Path then
      Exit;
  Result := -1;
end;

function TPathImporterCache.TryGet(const Path: string;
  out Finder: IPathEntryFinder): Boolean;
var
  I: Integer;
begin
  Finder := nil;
  EnterCriticalSection(StateGuard);
  try
    I := IndexOf(Path);
    Result := I >= 0;
    if Result then
      Finder := FFinders[I];
  finally
    LeaveCriticalSection(StateGuard);
  end;
end;

procedure TPathImporterCache.SetItem(const Path: string;
  const Finder: IPathEntryFinder);
var
  I: Integer;
begin
  EnterCriticalSection(StateGuard);
  try
    I := IndexOf(Path);
    if I < 0 then
    begin
      I := Length(FPaths);
      SetLength(FPaths, I + 1);
      SetLength(FFinders, I + 1);
      FPaths[I] := Path;
    end;
    FFinders[I] := Finder;
  finally
    LeaveCriticalSection(StateGuard);
  end;
end;

procedure TPathImporterCache.Remove(const Path: string);
var
  I, J: Integer;
begin
  EnterCriticalSection(StateGuard);
  try
    I := IndexOf(Path);
    if I < 0 then
      Exit;
    for J := I + 1 to High(FPaths) do
    begin
      FPaths[J - 1] := FPaths[J];
      FFinders[J - 1] := FFinders[J];
    end;
    SetLength(FPaths, Length(FPaths) - 1);
    SetLength(FFinders, Length(FPaths));
  finally
    LeaveCriticalSection(StateGuard);
  end;
end;

procedure TPathImporterCache.Clear;
begin
  EnterCriticalSection(StateGuard);
  try
    FPaths := nil;
    FFinders := nil;
  finally
    LeaveCriticalSection(StateGuard);
  end;
end;

function TPathImporterCache.Paths: TStringArray;
begin
  EnterCriticalSection(StateGuard);
  try
    Result := Copy(FPaths);
  finally
    LeaveCriticalSection(StateGuard);
  end;
end;

{ ---- Module-level locking ---- }

{ Check if 'target_id' is holding the same lock as another thread(s). The
  search within the threads that are blocked on each lock that is held. }
function HasDeadlocked(Target: TThreadID; var Seen: TThreadIDArray;
  const Candidates: TThreadIDArray): Boolean;
var
  I, J, K: Integer;
  Edges: TThreadIDArray;
begin
  { If we have already reached the target_id, we're done }
  for I := 0 to High(Candidates) do
    if Candidates[I] = Target then
      Exit(True);
  { Otherwise, try to reach the target_id from each of the given
    candidate_ids. }
  for I := 0 to High(Candidates) do
  begin
    K := High(BlockingOn);
    while (K >= 0) and (BlockingOn[K].Tid <> Candidates[I]) do
      Dec(K);
    { this thread waits for nothing }
    if (K < 0) or (Length(BlockingOn[K].Locks) = 0) then
      Continue;
    for J := 0 to High(Seen) do
      if Seen[J] = Candidates[I] then
        { bpo 38091: the chain of tid's we encounter here eventually leads to
          a fixed point or a cycle, but does not reach 'me'. }
        Exit(False);
    SetLength(Seen, Length(Seen) + 1);
    Seen[High(Seen)] := Candidates[I];
    { Follow the edges out from this thread. }
    { the owners of the locks that it waits for }
    Edges := nil;
    for J := 0 to High(BlockingOn[K].Locks) do
      if BlockingOn[K].Locks[J].FCount > 0 then
      begin
        SetLength(Edges, Length(Edges) + 1);
        Edges[High(Edges)] := BlockingOn[K].Locks[J].FOwner;
      end;
    { go on from these owners }
    if HasDeadlocked(Target, Seen, Edges) then
      Exit(True);
  end;
  Result := False;
end;

{ _BlockingOnManager.__enter__ and __exit__, with LockGuard held }
procedure AddBlocking(Tid: TThreadID; Lock: TModuleLock);
var
  K: Integer;
begin
  K := High(BlockingOn);
  while (K >= 0) and (BlockingOn[K].Tid <> Tid) do
    Dec(K);
  if K < 0 then
  begin
    K := Length(BlockingOn);
    SetLength(BlockingOn, K + 1);
    BlockingOn[K].Tid := Tid;
  end;
  { one thread can wait for more than one lock }
  SetLength(BlockingOn[K].Locks, Length(BlockingOn[K].Locks) + 1);
  BlockingOn[K].Locks[High(BlockingOn[K].Locks)] := Lock;
end;

procedure RemoveBlocking(Tid: TThreadID; Lock: TModuleLock);
var
  K, I, J: Integer;
begin
  K := High(BlockingOn);
  while BlockingOn[K].Tid <> Tid do
    Dec(K);
  I := 0;
  while BlockingOn[K].Locks[I] <> Lock do
    Inc(I);
  for J := I + 1 to High(BlockingOn[K].Locks) do
    BlockingOn[K].Locks[J - 1] := BlockingOn[K].Locks[J];
  SetLength(BlockingOn[K].Locks, Length(BlockingOn[K].Locks) - 1);
  if Length(BlockingOn[K].Locks) > 0 then
    Exit;
  { the last one fills the gap, as the order does not matter }
  BlockingOn[K] := BlockingOn[High(BlockingOn)];
  SetLength(BlockingOn, Length(BlockingOn) - 1);
end;

type
  { _DeadlockError }
  EDeadlockError = class(EPyRuntimeError)
    function PyName: string; override;
  end;

function EDeadlockError.PyName: string;
begin
  Result := '_DeadlockError';
end;

constructor TModuleLock.Create(const AName: string);
begin
  inherited Create;
  FName := AName;
  FWakeup := TThrLock.Create;
end;

destructor TModuleLock.Destroy;
begin
  FWakeup.Free;
  inherited Destroy;
end;

{ Acquire the module lock. If a potential deadlock is detected, a
  _DeadlockError is raised. }
procedure TModuleLock.Acquire;
var
  Tid: TThreadID;
  Seen, Owners: TThreadIDArray;
begin
  Tid := GetCurrentThreadId;
  EnterCriticalSection(LockGuard);
  try
    { tell the others what this thread waits for }
    AddBlocking(Tid, Self);
    try
      while True do
      begin
        { the same thread may take it again }
        if (FCount = 0) or (FOwner = Tid) then
        begin
          { Either the lock is not owned or the current thread owns it. }
          FOwner := Tid;
          Inc(FCount);
          Exit;
        end;
        Seen := nil;
        Owners := nil;
        SetLength(Owners, 1);
        Owners[0] := FOwner;
        if HasDeadlocked(Tid, Seen, Owners) then
          raise EDeadlockError.Create('deadlock detected by ' + Repr);
        { Check to see if we're going to be able to acquire the lock. If we
          are going to have to wait, then increment the waiters so
          self.release will know to unblock us later on. }
        { the first who has to wait takes this one, so that all others block }
        if FWakeup.Acquire(False) then
          Inc(FWaiters);
        LeaveCriticalSection(LockGuard);
        try
          { Now take the lock in a blocking fashion. This won't complete
            until the thread holding this lock calls self.release. }
          FWakeup.Acquire;
          FWakeup.Release;
        finally
          EnterCriticalSection(LockGuard);
        end;
      end;
    finally
      RemoveBlocking(Tid, Self);
    end;
  finally
    LeaveCriticalSection(LockGuard);
  end;
end;

procedure TModuleLock.Release;
begin
  EnterCriticalSection(LockGuard);
  try
    { only the owner can give it back }
    if (FCount = 0) or (FOwner <> GetCurrentThreadId) then
      raise EPyRuntimeError.Create('cannot release un-acquired lock');
    Dec(FCount);
    { the last release of the owner wakes one that waits }
    if (FCount = 0) and (FWaiters > 0) then
    begin
      Dec(FWaiters);
      FWakeup.Release;
    end;
  finally
    LeaveCriticalSection(LockGuard);
  end;
end;

function TModuleLock.Repr: string;
begin
  Result := '_ModuleLock(' + PythonReprStr(FName) + ') at ' +
    IntToStr(PtrUInt(Self));
end;

{ Get or create the module lock for a given module name. }
function GetModuleLock(const Name: string): TModuleLock;
var
  I: Integer;
begin
  EnterCriticalSection(LockGuard);
  try
    for I := 0 to High(ModuleLocks) do
      { the lock exists, so count one more user }
      if ModuleLocks[I].FName = Name then
      begin
        Result := ModuleLocks[I];
        Inc(Result.FRefs);
        Exit;
      end;
    Result := TModuleLock.Create(Name);
    Result.FRefs := 1;
    SetLength(ModuleLocks, Length(ModuleLocks) + 1);
    ModuleLocks[High(ModuleLocks)] := Result;
  finally
    LeaveCriticalSection(LockGuard);
  end;
end;

procedure DropModuleLock(Lock: TModuleLock);
var
  I: Integer;
begin
  EnterCriticalSection(LockGuard);
  try
    Dec(Lock.FRefs);
    { somebody else still uses it }
    if Lock.FRefs > 0 then
      Exit;
    for I := 0 to High(ModuleLocks) do
      if ModuleLocks[I] = Lock then
      begin
        ModuleLocks[I] := ModuleLocks[High(ModuleLocks)];
        SetLength(ModuleLocks, Length(ModuleLocks) - 1);
        Break;
      end;
    Lock.Free;
  finally
    LeaveCriticalSection(LockGuard);
  end;
end;

{ _ModuleLockManager.__enter__ and __exit__ }
function EnterModuleLock(const Name: string): TModuleLock;
begin
  Result := GetModuleLock(Name);
  try
    Result.Acquire;
  except
    { no lock, so do not count as a user either }
    DropModuleLock(Result);
    raise;
  end;
end;

procedure LeaveModuleLock(Lock: TModuleLock);
begin
  Lock.Release;
  DropModuleLock(Lock);
end;

{ Acquires then releases the module lock for a given module name. This is used
  to ensure a module is completely initialized, in the event it is being
  imported by another thread. }
procedure LockUnlockModule(const Name: string);
var
  Lock: TModuleLock;
begin
  Lock := GetModuleLock(Name);
  try
    try
      { taking it means waiting until the other import is done }
      Lock.Acquire;
      Lock.Release;
    except
      { Concurrent circular import, we'll accept a partially initialized
        module object. }
      on EDeadlockError do ;
    end;
  finally
    DropModuleLock(Lock);
  end;
end;

{ ---- paths ---- }

{$IFDEF WINDOWS}
{ Replacement for os.path.join(). }
function ImportPathJoin(const Parts: array of string): string;
var
  Root, NewRoot, Tail, S: string;
  Path: TStringArray;
  T: TStringTriple;
  I, N: Integer;
begin
  if Length(Parts) = 0 then
    Exit('');
  if Length(Parts) = 1 then
    Exit(Parts[0]);
  Root := '';
  Path := nil;
  for I := 0 to High(Parts) do
  begin
    T := PathLib.SplitRoot(Parts[I]);
    NewRoot := T.Drive + T.Root;
    Tail := T.Tail;
    { a part with a root replaces all before it }
    if (NewRoot <> '') and ((NewRoot[1] in PathSeparators) or
      (NewRoot[Length(NewRoot)] in PathSeparators)) then
    begin
      S := StripSeps(NewRoot);
      if S <> '' then
        Root := S;
      Path := nil;
      AddString(Path, PathSep + Tail);
    end
    { a drive without a root }
    else if (NewRoot <> '') and (NewRoot[Length(NewRoot)] = ':') then
    begin
      if not SameText(Root, NewRoot) then
      begin
        { Drive relative paths have to be resolved by the OS, so we reset the
          tail but do not add a path_sep prefix. }
        Root := NewRoot;
        Path := nil;
      end;
      AddString(Path, Tail);
    end
    else
    begin
      if NewRoot <> '' then
        Root := NewRoot;
      AddString(Path, Tail);
    end;
  end;
  N := 0;
  for I := 0 to High(Path) do
    { close the gaps of empty parts }
    if Path[I] <> '' then
    begin
      Path[N] := StripSeps(Path[I]);
      Inc(N);
    end;
  if (N = 1) and (Path[0] = '') then
    { Avoid losing the root's trailing separator when joining with nothing }
    Exit(Root + PathSep);
  Result := Root;
  for I := 0 to N - 1 do
  begin
    if I > 0 then
      Result := Result + PathSep;
    Result := Result + Path[I];
  end;
end;
{$ELSE}
{ Replacement for os.path.join(). }
function ImportPathJoin(const Parts: array of string): string;
var
  I: Integer;
  First: Boolean;
begin
  Result := '';
  First := True;
  for I := 0 to High(Parts) do
  begin
    { empty parts leave no separator }
    if Parts[I] = '' then
      Continue;
    if not First then
      Result := Result + PathSep;
    First := False;
    { this drops a separator at the start of a path too, as in Python }
    Result := Result + StripSeps(Parts[I]);
  end;
end;
{$ENDIF}

{ Replacement for os.path.split(). }
procedure ImportPathSplit(const Path: string; out Head, Tail: string);
var
  I: Integer;
  S: string;
begin
  S := Path;
  I := Length(S);
  { back to the last separator }
  while (I > 0) and not (S[I] in PathSeparators) do
    Dec(I);
  Head := Copy(S, 1, I - 1);
  Tail := Copy(S, I + 1, MaxInt);
end;

function PathIsModeType(const Path: string; Mode: Integer): Boolean;
var
  St: TOsStatResult;
begin
  try
    St := OsStat(Path);
    { the bits that tell the kind of the file }
    Result := St.st_mode and $F000 = Mode;
  except
    on EPyOSError do
      Result := False;
  end;
end;

function PathIsFile(const Path: string): Boolean;
begin
  Result := PathIsModeType(Path, $8000);
end;

function PathIsDir(const Path: string): Boolean;
begin
  if Path = '' then
    { empty means the folder of the program }
    Result := PathIsModeType(OsGetcwd, $4000)
  else
    Result := PathIsModeType(Path, $4000);
end;

{ Replacement for os.path.isabs. }
function PathIsAbs(const Path: string): Boolean;
{$IFDEF WINDOWS}
var
  T: TStringTriple;
  Root: string;
begin
  if Path = '' then
    Exit(False);
  T := PathLib.SplitRoot(Path);
  Root := StringReplace(T.Drive + T.Root, '/', '\', [rfReplaceAll]);
  Result := (Length(Root) > 1) and ((Copy(Root, 1, 2) = '\\') or
    (Root[Length(Root)] = '\'));
end;
{$ELSE}
begin
  Result := (Path <> '') and (Path[1] in PathSeparators);
end;
{$ENDIF}

{ Replacement for os.path.abspath. }
function PathAbspath(const Path: string): string;
begin
  Result := Path;
  { nothing to do }
  if PathIsAbs(Result) then
    Exit;
  if Copy(Result, 1, 2) = '.' + PathSep then
    Delete(Result, 1, 2);
  {$IFDEF WINDOWS}
  if Copy(Result, 1, 2) = './' then
    Delete(Result, 1, 2);
  {$ENDIF}
  Result := ImportPathJoin([OsGetcwd, Result]);
end;

function ReadWholeFile(const Path: string): TByteArray;
var
  Fd, N: Integer;
  Part: TByteArray;
begin
  Result := nil;
  {$IFDEF UNIX}
  { opening a folder works on Unix, but reading it does not }
  if PathIsDir(Path) then
    raise PyOSError(21, PythonReprStr(Path));
  {$ENDIF}
  Fd := OsOpen(Path, O_RDONLY
    {$IFDEF WINDOWS} or O_BINARY or O_NOINHERIT{$ELSE} or O_CLOEXEC{$ENDIF});
  try
    repeat
      Part := OsRead(Fd, 65536);
      N := Length(Part);
      AddBytes(Result, Part);
    until N = 0;
  finally
    OsClose(Fd);
  end;
end;

{ Best-effort function to write data to a path atomically. Be prepared to
  handle a FileExistsError if concurrent writing of the temporary file is
  attempted. }
procedure WriteAtomic(const Path: string; const Data: TByteArray;
  Mode: Integer);
var
  Tmp: string;
  Fd, N: Integer;
begin
  { id() is used to generate a pseudo-random filename. }
  { the address of a variable, which differs between threads }
  Tmp := Path + '.' + IntToStr(PtrUInt(@Fd));
  { fails when the file exists, so two writers do not mix }
  Fd := OsOpen(Tmp, O_EXCL or O_CREAT or O_WRONLY
    { $1B6 is rw for all, so no right to run stays }
    {$IFDEF WINDOWS} or O_BINARY{$ENDIF}, Mode and $1B6);
  try
    try
      N := OsWrite(Fd, Data);
    finally
      OsClose(Fd);
    end;
    if N <> Length(Data) then
      { Raise an OSError so the 'except' below cleans up the partially
        written file. }
      raise EPyOSError.Create('os.write() didn''t write the full pyc file');
    { other programs see the old file or the new one, never half of it }
    OsReplace(Tmp, Path);
  except
    on EPyOSError do
    begin
      try
        { the file may not even exist }
        OsUnlink(Tmp);
      except
        on EPyOSError do ;
      end;
      raise;
    end;
  end;
end;

function PycMode(const Path: string): Integer;
var
  St: TOsStatResult;
begin
  try
    St := Os.OsStat(Path);
    Result := St.st_mode;
  except
    on EPyOSError do
      { rw for all when the source tells nothing }
      Result := $1B6;
  end;
  { We always ensure write access so we can update cached files later even
    when the source files are read-only on Windows (#6074) }
  Result := Result or $80;
end;

function RelaxCase: Boolean;
{$IFDEF WINDOWS}
var
  V: string;
begin
  { only Windows lets the user turn this on }
  Result := not SysIgnoreEnvironment and OsGetenvHas('PYTHONCASEOK', V);
end;
{$ELSE}
begin
  Result := False;
end;
{$ENDIF}

{ ---- the names of .pyc files ---- }

function MagicNumber: TByteArray;
begin
  Result := nil;
  AddUInt32(Result, RawMagicNumber);
end;

function TimestampPyc(const Code: TByteArray; Mtime, SourceSize: Int64):
  TByteArray;
begin
  Result := MagicNumber;
  { no flags: time and size follow }
  AddUInt32(Result, 0);
  AddUInt32(Result, Mtime);
  AddUInt32(Result, SourceSize);
  AddBytes(Result, Code);
end;

function HashPyc(const Code, Hash: TByteArray; Checked: Boolean): TByteArray;
begin
  Result := MagicNumber;
  { bit 0: a hash in place of the time; bit 1: check it }
  AddUInt32(Result, 1 or Ord(Checked) shl 1);
  AddBytes(Result, Hash);
  AddBytes(Result, Code);
end;

function DefaultOptimization: string;
begin
  if SysOptimize = 0 then
    Result := ''
  { level 0 leaves no mark in the name }
  else
    Result := IntToStr(SysOptimize);
end;

function CacheFromSource(const Path: string): string;
begin
  Result := CacheFromSource(Path, DefaultOptimization);
end;

function CacheFromSourceDebug(const Path: string; DebugOverride: Boolean):
  string;
begin
  WarnImport('the debug_override parameter is deprecated; use ' +
    '''optimization'' instead', EDeprecationWarning);
  if DebugOverride then
    Result := CacheFromSource(Path, '')
  else
    Result := CacheFromSource(Path, '1');
end;

function CacheFromSource(const Path, Optimization: string): string;
var
  Head, Tail, Name: string;
  I: Integer;
begin
  ImportPathSplit(Path, Head, Tail);
  { no tag, so there is no name to make }
  if SysCacheTag = '' then
    raise EPyNotImplementedError.Create(
      'sys.implementation.cache_tag is None');
  I := RFind(Tail, '.');
  { a name such as .bashrc has its only dot in front }
  if I > 1 then
    Name := Copy(Tail, 1, I - 1)
  else
    Name := Copy(Tail, I + 1, MaxInt);
  if I > 0 then
    Name := Name + '.';
  Name := Name + SysCacheTag;
  { the level is part of the name, so that both files can stay }
  if Optimization <> '' then
  begin
    if not IsAlnum(Optimization) then
      raise EPyValueError.Create(PythonReprStr(Optimization) +
        ' is not alphanumeric');
    Name := Name + '.' + OptPrefix + Optimization;
  end;
  Name := Name + BytecodeSuffixes[0];
  if SysPycachePrefix = '' then
    { the usual place, next to the source }
    Exit(ImportPathJoin([Head, PycacheDir, Name]));
  { We need an absolute path to the py file to avoid the possibility of
    collisions within sys.pycache_prefix, if someone has two different
    `foo/bar.py` on their system and they import both of them using the same
    sys.pycache_prefix. Let's say sys.pycache_prefix is `C:\Bytecode`; the
    idea here is that if we get `Foo\Bar`, we first make it absolute
    (`C:\Somewhere\Foo\Bar`), then make it root-relative
    (`Somewhere\Foo\Bar`), so we end up placing the bytecode file in an
    unambiguous `C:\Bytecode\Somewhere\Foo\Bar\`. }
  Head := PathAbspath(Head);
  { Strip initial drive from a Windows path. We know we have an absolute path
    here, so the second part of the check rules out a POSIX path that happens
    to contain a colon at the second character. }
  if Length(Head) < 2 then
    raise EPyIndexError.Create('string index out of range');
  if (Head[2] = ':') and not (Head[1] in PathSeparators) then
    Delete(Head, 1, 2);
  { Strip initial path separator from `head` to complete the conversion back
    to a root-relative path before joining. }
  while (Head <> '') and (Head[1] in PathSeparators) do
    Delete(Head, 1, 1);
  Result := ImportPathJoin([SysPycachePrefix, Head, Name]);
end;

function SourceFromCache(const Path: string): string;
var
  Head, Name, Dir, Prefix, Opt: string;
  InPrefix: Boolean;
  I, Dots: Integer;
begin
  if SysCacheTag = '' then
    raise EPyNotImplementedError.Create(
      'sys.implementation.cache_tag is None');
  ImportPathSplit(Path, Head, Name);
  InPrefix := False;
  if SysPycachePrefix <> '' then
  { the file may be in the common folder for all .pyc files }
  begin
    Prefix := StripSeps(SysPycachePrefix);
    if Copy(Head, 1, Length(Prefix) + 1) = Prefix + PathSep then
    begin
      Delete(Head, 1, Length(Prefix));
      InPrefix := True;
    end;
  end;
  if not InPrefix then
  begin
    { else it must be in a folder __pycache__ }
    ImportPathSplit(Head, Prefix, Dir);
    Head := Prefix;
    if Dir <> PycacheDir then
      raise EPyValueError.Create(PycacheDir +
        ' not bottom-level directory in ' + PythonReprStr(Path));
  end;
  Dots := 0;
  for I := 1 to Length(Name) do
    if Name[I] = '.' then
      Inc(Dots);
  { name.tag.pyc, or with the level between }
  if (Dots <> 2) and (Dots <> 3) then
    raise EPyValueError.Create('expected only 2 or 3 dots in ' +
      PythonReprStr(Name));
  if Dots = 3 then
  begin
    Opt := TailName(ParentName(Name));
    if Copy(Opt, 1, Length(OptPrefix)) <> OptPrefix then
      raise EPyValueError.Create('optimization portion of filename does ' +
        'not start with ' + PythonReprStr(OptPrefix));
    if not IsAlnum(Copy(Opt, Length(OptPrefix) + 1, MaxInt)) then
      raise EPyValueError.Create('optimization level ' +
        PythonReprStr(Opt) + ' is not an alphanumeric value');
  end;
  Result := ImportPathJoin([Head, Copy(Name, 1, Pos('.', Name) - 1) +
    SourceSuffixes[0]]);
end;

{ ---- the contents of .pyc files ---- }

{$PUSH}{$Q-}{$R-}
{ the sums must be able to go over 64 bits }
{ _Py_KeyedHash of Python/pyhash.c: siphash13 }
function SipHash13(Key: QWord; const Data: TByteArray): QWord;
var
  V0, V1, V2, V3, M: QWord;
  I, J, Blocks: Integer;

  procedure Round;
  begin
    V0 := V0 + V1;
    V2 := V2 + V3;
    V1 := RolQWord(V1, 13) xor V0;
    V3 := RolQWord(V3, 16) xor V2;
    V0 := RolQWord(V0, 32);
    V2 := V2 + V1;
    V0 := V0 + V3;
    V1 := RolQWord(V1, 17) xor V2;
    V3 := RolQWord(V3, 21) xor V0;
    V2 := RolQWord(V2, 32);
  end;

begin
  { the constants spell "somepseudorandomlygeneratedbytes" }
  V0 := Key xor QWord($736F6D6570736575);
  V1 := QWord($646F72616E646F6D);
  V2 := Key xor QWord($6C7967656E657261);
  V3 := QWord($7465646279746573);
  Blocks := Length(Data) div 8;
  { one round for each 8 bytes }
  for I := 0 to Blocks - 1 do
  begin
    M := 0;
    for J := 7 downto 0 do
      M := (M shl 8) or Data[I * 8 + J];
    V3 := V3 xor M;
    Round;
    V0 := V0 xor M;
  end;
  M := 0;
  { the rest, with the length in the highest byte }
  for J := High(Data) downto Blocks * 8 do
    M := (M shl 8) or Data[J];
  M := M or (QWord(Length(Data)) shl 56);
  V3 := V3 xor M;
  Round;
  V0 := V0 xor M;
  { marks the end, and three more rounds mix it }
  V2 := V2 xor $FF;
  Round;
  Round;
  Round;
  Result := V0 xor V1 xor V2 xor V3;
end;
{$POP}

function SourceHash(const Bytes: TByteArray): TByteArray;
var
  H: QWord;
  I: Integer;
begin
  H := SipHash13(RawMagicNumber, Bytes);
  Result := nil;
  SetLength(Result, 8);
  for I := 0 to 7 do
    Result[I] := Byte((H shr (8 * I)) and $FF);
end;

function ClassifyPyc(const Data: TByteArray; const Name, Path: string):
  LongWord;
var
  Magic: RawByteString;
  Msg: string;
begin
  Magic := BytesToRaw(Data, 0, 4);
  { bytecode of another version of Python }
  if Magic <> BytesToRaw(MagicNumber, 0, 4) then
  begin
    Msg := 'bad magic number in ' + PythonReprStr(Name) + ': ' +
      PythonReprBytes(Magic);
    VerboseMessage(Msg);
    raise NewImportError(Msg, Name, Path);
  end;
  { magic number, flags, and 8 bytes for time and size or hash }
  if Length(Data) < 16 then
  begin
    Msg := 'reached EOF while reading pyc header of ' + PythonReprStr(Name);
    VerboseMessage(Msg);
    raise EPyEOFError.Create(Msg);
  end;
  Result := UInt32At(Data, 4);
  { Only the first two flags are defined. }
  if Result and not LongWord(3) <> 0 then
    raise NewImportError('invalid flags ' + IntToStr(Result) + ' in ' +
      PythonReprStr(Name), Name, Path);
end;

{ Validate a pyc against the source last-modified time. }
procedure ValidateTimestampPyc(const Data: TByteArray; SourceMtime,
  SourceSize: Int64; const Name, Path: string);
var
  Msg: string;
begin
  Msg := 'bytecode is stale for ' + PythonReprStr(Name);
  { only the low 32 bits are in the file }
  if UInt32At(Data, 8) <> SourceMtime and $FFFFFFFF then
  begin
    VerboseMessage(Msg);
    raise NewImportError(Msg, Name, Path);
  end;
  if UInt32At(Data, 12) <> SourceSize and $FFFFFFFF then
    raise NewImportError(Msg, Name, Path);
end;

procedure ValidateHashPyc(const Data, Hash: TByteArray; const Name,
  Path: string);
begin
  if BytesToRaw(Data, 8, 8) <> BytesToRaw(Hash, 0, Length(Hash)) then
    raise NewImportError('hash in bytecode doesn''t match hash of source ' +
      PythonReprStr(Name), Name, Path);
end;

function UnmarshalCode(const Data: TByteArray; const Filename: string): ICode;
begin
  { only the type of the object is looked at }
  if Data = nil then
    raise EPyEOFError.Create('EOF read where object expected');
  { bit 7 is a flag of the format; c stands for code }
  if Chr(Data[0] and $7F) = 'c' then
    Exit(TPyCode.Create(Filename, nil, Data));
  { a good object, but no code }
  if not (Chr(Data[0] and $7F) in ['N', 'F', 'T', 'S', '.', 'i', 'I', 'f',
    'g', 'x', 'y', 'l', 's', 't', 'r', '(', '[', '{', 'u', '<', '>', 'a',
    'A', ')', 'z', 'Z']) then
    raise EPyValueError.Create('bad marshal data (unknown type code)');
  Result := nil;
end;

function CompileBytecode(const Data: TByteArray; const Name, BytecodePath,
  SourcePath: string): ICode;
begin
  { errors should show the name of the source }
  if SourcePath <> '' then
    Result := UnmarshalCode(Data, SourcePath)
  else
    Result := UnmarshalCode(Data, BytecodePath);
  if Result = nil then
    raise NewImportError('Non-code object in ' +
      PythonReprStr(BytecodePath), Name, BytecodePath);
  VerboseMessage('code object from ' + PythonReprStr(BytecodePath));
end;

function CompileSource(const Source: TByteArray; const Filename: string):
  ICode;
begin
  { without this hook the code is only the source }
  if Assigned(ImportCompile) then
    Result := ImportCompile(Source, Filename)
  else
    Result := TPyCode.Create(Filename, Source, nil);
end;

procedure ExecuteCode(const Code: ICode; const Module: IModule);
begin
  if not Assigned(ImportExec) then
    raise EPyNotImplementedError.Create('ImportExec is not set: ' +
      'there is no Python interpreter to run ' +
      PythonReprStr(Code.Filename));
  ImportExec(Code, Module);
end;

function DecodeSource(const Bytes: TByteArray): string;
begin
  { the text itself can name its encoding }
  Result := CodecDecodeBytes(Bytes,
    DetectEncoding(BytesToRaw(Bytes, 0, Length(Bytes))), 'strict');
  Result := StringReplace(Result, #13#10, #10, [rfReplaceAll]);
  Result := StringReplace(Result, #13, #10, [rfReplaceAll]);
end;

{ ---- Module specifications ---- }

type
  TOptBool = (obNone, obFalse, obTrue);

function LoaderHas(const Loader: ILoader; Method: TLoaderMethod): Boolean;
begin
  Result := (Loader <> nil) and Loader.Has(Method);
end;

function SupportedFileLoaders: TLoaderDetailsArray;
begin
  Result := nil;
  SetLength(Result, 3);
  { extensions first, then source, then bytecode alone }
  Result[0].LoaderClass := TExtensionFileLoader;
  Result[0].Suffixes := ExtensionSuffixes;
  Result[1].LoaderClass := TSourceFileLoader;
  Result[1].Suffixes := SourceSuffixes;
  Result[2].LoaderClass := TSourcelessFileLoader;
  Result[2].Suffixes := BytecodeSuffixes;
end;

{ spec_from_file_location: AskLoader for location=None, Populate for a call
  without submodule_search_locations }
function MakeFileSpec(const Name, ALocation: string; const ALoader: ILoader;
  AskLoader, Populate: Boolean; const Locations: ISearchPath): IModuleSpec;
var
  Location, Head, Tail: string;
  Loader: ILoader;
  Details: TLoaderDetailsArray;
  I: Integer;
  Path: ISearchPath;
begin
  Location := ALocation;
  Loader := ALoader;
  if AskLoader then
  begin
    { The caller may simply want a partially populated location-oriented
      spec. So we set the location to a bogus value and fill in as much as we
      can. }
    Location := '<unknown>';
    if LoaderHas(Loader, lmGetFilename) then
      try
        Head := Loader.GetFilename(Name);
        Location := Head;
      except
        { some loaders do not know the name before they have loaded }
        on EPyImportError do ;
      end;
  end
  else
    try
      Location := PathAbspath(Location);
    except
      { the current folder may be gone }
      on EPyOSError do ;
    end;
  { If the location is on the filesystem, but doesn't actually exist, we could
    return None here, indicating that the location is not valid. However, we
    don't have a good way of testing since an indirect location (e.g. a zip
    file or URL) will look like a non-existent file relative to the
    filesystem. }
  Result := TModuleSpec.Create(Name, Loader);
  Result.Origin := Location;
  Result.HasLocation := True;
  { Pick a loader if one wasn't provided. }
  if Loader = nil then
  begin
    Details := SupportedFileLoaders;
    for I := 0 to High(Details) do
      { the suffix tells which loader fits }
      if EndsWithAny(Location, Details[I].Suffixes) then
      begin
        Loader := Details[I].LoaderClass.Create(Name, Location);
        Result.Loader := Loader;
        Break;
      end;
    if Loader = nil then
      { no loader for such a file }
      Exit(nil);
  end;
  { Set submodule_search_paths appropriately. }
  if not Populate then
    Result.SubmoduleSearchLocations := Locations
  else if Loader.Has(lmIsPackage) then
    { Check the loader. }
    try
      if Loader.IsPackage(Name) then
        Result.SubmoduleSearchLocations := TPathList.Create([]);
    except
      on EPyImportError do ;
    end;
  Path := Result.SubmoduleSearchLocations;
  { an empty list means a package whose folder is not known yet }
  if (Path <> nil) and (Path is TPathList) and (Path.Items = nil) and
    (Location <> '') then
  begin
    ImportPathSplit(Location, Head, Tail);
    Path.Append(Head);
  end;
end;

function SpecFromFileLocation(const Name, Location: string): IModuleSpec;
begin
  Result := MakeFileSpec(Name, Location, nil, False, True, nil);
end;

function SpecFromFileLocation(const Name, Location: string;
  const Loader: ILoader): IModuleSpec;
begin
  Result := MakeFileSpec(Name, Location, Loader, False, True, nil);
end;

function SpecFromFileLocation(const Name, Location: string;
  const Loader: ILoader; const Locations: ISearchPath): IModuleSpec;
begin
  Result := MakeFileSpec(Name, Location, Loader, False, False, Locations);
end;

function SpecFromFileLocation(const Name: string; const Loader: ILoader):
  IModuleSpec;
begin
  Result := MakeFileSpec(Name, '', Loader, True, True, nil);
end;

{ spec_from_loader }
function MakeLoaderSpec(const Name: string; const Loader: ILoader;
  const AOrigin: string; AIsPackage: TOptBool): IModuleSpec;
var
  Origin: string;
  IsPackage: Boolean;
  Search: ISearchPath;
begin
  Origin := AOrigin;
  { some loaders, such as the built-in one, have a fixed text }
  if (Origin = '') and (Loader <> nil) then
    Origin := Loader.Origin;
  { a loader with files knows more than this unit can guess }
  if (Origin = '') and LoaderHas(Loader, lmGetFilename) then
  begin
    if AIsPackage = obTrue then
      Search := TPathList.Create([]);
    Exit(MakeFileSpec(Name, '', Loader, True, AIsPackage = obNone, Search));
  end;
  IsPackage := AIsPackage = obTrue;
  if (AIsPackage = obNone) and LoaderHas(Loader, lmIsPackage) then
    try
      IsPackage := Loader.IsPackage(Name);
    except
      on EPyImportError do
        IsPackage := False;         { aka, undefined }
    end;
  Result := TModuleSpec.Create(Name, Loader, IsPackage);
  if Origin <> '' then
    Result.Origin := Origin;
end;

function SpecFromLoader(const Name: string; const Loader: ILoader):
  IModuleSpec;
begin
  Result := MakeLoaderSpec(Name, Loader, '', obNone);
end;

function SpecFromLoader(const Name: string; const Loader: ILoader;
  const Origin: string): IModuleSpec;
begin
  Result := MakeLoaderSpec(Name, Loader, Origin, obNone);
end;

function SpecFromLoader(const Name: string; const Loader: ILoader;
  const Origin: string; IsPackage: Boolean): IModuleSpec;
begin
  if IsPackage then
    Result := MakeLoaderSpec(Name, Loader, Origin, obTrue)
  else
    Result := MakeLoaderSpec(Name, Loader, Origin, obFalse);
end;

{ getattr(module, name, None) is None }
function IsNoneAttr(const Module: IModule; const Name: string): Boolean;
var
  V: TModuleValue;
begin
  { a missing attribute counts as None too }
  Module.TryGetAttr(Name, V);
  Result := V.Kind = mvNone;
end;

procedure InitModuleAttrs(const Spec: IModuleSpec; const Module: IModule;
  Override_: Boolean);
var
  Loader: ILoader;
  Path: ISearchPath;
begin
  { __name__ }
  { a value that is there stays, unless all shall be written again }
  if Override_ or IsNoneAttr(Module, '__name__') then
    Module.SetAttr('__name__', ModuleStr(Spec.Name));
  { __loader__ }
  if Override_ or IsNoneAttr(Module, '__loader__') then
  begin
    Loader := Spec.Loader;
    Path := Spec.SubmoduleSearchLocations;
    if (Loader = nil) and (Path <> nil) then
    begin
      { A backward compatibility hack. }
      Loader := TNamespaceLoader.Create(Path);
      Spec.Loader := Loader;
      { While the docs say that module.__file__ is not set for built-in
        modules, and the code below will avoid setting it if spec.has_location
        is false, this is incorrect for namespace packages. Namespace packages
        have no location, but their __spec__.origin is None, and thus their
        module.__file__ should also be None for consistency. }
      Module.SetAttr('__file__', ModuleNone);
    end;
    Module.SetAttr('__loader__', ModuleObj(Loader));
  end;
  { __package__ }
  if Override_ or IsNoneAttr(Module, '__package__') then
    Module.SetAttr('__package__', ModuleStr(Spec.Parent));
  { __spec__ }
  Module.SetAttr('__spec__', ModuleObj(Spec));
  { __path__ }
  if Override_ or IsNoneAttr(Module, '__path__') then
  begin
    Path := Spec.SubmoduleSearchLocations;
    if Path <> nil then
      Module.SetAttr('__path__', ModuleObj(Path));
  end;
  { __file__/__cached__ }
  { the rest is only for modules that come from a file }
  if not Spec.HasLocation then
    Exit;
  if Override_ or IsNoneAttr(Module, '__file__') then
    Module.SetAttr('__file__', ModuleStr(Spec.Origin));
  if (Override_ or IsNoneAttr(Module, '__cached__')) and
    Spec.HasCached then
    Module.SetAttr('__cached__', ModuleStr(Spec.Cached));
end;

{ Create a module based on the provided spec. }
function ModuleFromSpec(const Spec: IModuleSpec): IModule;
var
  Loader: ILoader;
begin
  Result := nil;
  Loader := Spec.Loader;
  if LoaderHas(Loader, lmCreateModule) then
    { If create_module() returns `None` then it means default module creation
      should be used. }
    Result := Loader.CreateModule(Spec)
  else if LoaderHas(Loader, lmExecModule) then
    raise EPyImportError.Create('loaders that define exec_module() must ' +
      'also define create_module()');
  { the loader leaves it to this unit }
  if Result = nil then
    Result := TModule.Create(Spec.Name);
  InitModuleAttrs(Spec, Result, False);
end;

procedure WarnLoadModule(const Loader: ILoader);
begin
  WarnImport(Loader.TypeName + '.exec_module() not found; falling back to ' +
    'load_module()', EImportWarning);
end;

{ sys.modules.pop(name) and sys.modules[name] = module }
function MoveToEnd(const Name: string): IModule;
begin
  { it goes to the end of the table, as the table keeps the order }
  Result := SysModules.Pop(Name);
  SysModules.SetItem(Name, Result);
end;

{ Execute the spec's specified module in an existing module's namespace. }
function ExecSpec(const Spec: IModuleSpec; const Module: IModule): IModule;
var
  Name: string;
  Lock: TModuleLock;
  Loader: ILoader;
begin
  Name := Spec.Name;
  Lock := EnterModuleLock(Name);
  try
    { the table must have this very module }
    if (Module = nil) or not SameObject(SysModules.Get(Name), Module) then
      raise NewImportError('module ' + PythonReprStr(Name) +
        ' not in sys.modules', Name);
    try
      Loader := Spec.Loader;
      if Loader = nil then
      begin
        if Spec.SubmoduleSearchLocations = nil then
          raise NewImportError('missing loader', Spec.Name);
        { Namespace package. }
        InitModuleAttrs(Spec, Module, True);
      end
      else
      begin
        InitModuleAttrs(Spec, Module, True);
        { a loader of the old kind }
        if not Loader.Has(lmExecModule) then
        begin
          WarnLoadModule(Loader);
          Loader.LoadModule(Name);
        end
        else
          Loader.ExecModule(Module);
      end;
    finally
      { Update the order of insertion into sys.modules for module clean-up at
        shutdown. }
      { this may be another module now, as a module can replace itself }
      Result := MoveToEnd(Spec.Name);
    end;
  finally
    LeaveModuleLock(Lock);
  end;
end;

{ It is assumed that all callers have been warned about using load_module()
  appropriately before calling this function. }
function LoadBackwardCompatible(const Spec: IModuleSpec): IModule;
var
  Loader: ILoader;
  Name: string;
begin
  Loader := Spec.Loader;
  Name := Spec.Name;
  try
    Loader.LoadModule(Name);
  { also after an error, since the module may be in the table }
  except
    if SysModules.Contains(Name) then
      MoveToEnd(Name);
    raise;
  end;
  { The module must be in sys.modules at this point! Move it to the end of
    sys.modules. }
  Result := MoveToEnd(Name);
  if Result = nil then
    Exit;
  if IsNoneAttr(Result, '__loader__') then
    Result.SetAttr('__loader__', ModuleObj(Loader));
  if IsNoneAttr(Result, '__package__') then
  begin
    { Since module.__path__ may not line up with
      spec.submodule_search_paths, we can't necessarily rely on spec.parent
      here. }
    Result.SetAttr('__package__', Result.GetAttr('__name__'));
    if not Result.HasAttr('__path__') then
      Result.SetAttr('__package__', ModuleStr(ParentName(Name)));
  end;
  if IsNoneAttr(Result, '__spec__') then
    Result.SetAttr('__spec__', ModuleObj(Spec));
end;

function LoadUnlocked(const Spec: IModuleSpec): IModule;
var
  Loader: ILoader;
  Text: string;
begin
  { A helper for direct use by the import system. }
  Loader := Spec.Loader;
  { Not a namespace package. }
  { a loader of the old kind }
  if (Loader <> nil) and not Loader.Has(lmExecModule) then
  begin
    WarnLoadModule(Loader);
    Exit(LoadBackwardCompatible(Spec));
  end;
  Result := ModuleFromSpec(Spec);
  { This must be done before putting the module in sys.modules (otherwise an
    optimization shortcut in import.c becomes wrong). }
  Spec.Initializing := True;
  try
    SysModules.SetItem(Spec.Name, Result);
    try
      Loader := Spec.Loader;
      if Loader <> nil then
        Loader.ExecModule(Result)
      else if Spec.SubmoduleSearchLocations = nil then
        raise NewImportError('missing loader', Spec.Name);
        { A namespace package so do nothing. }
    except
      { a broken module must not stay in the table }
      SysModules.Remove(Spec.Name);
      raise;
    end;
    { We don't ensure that the import-related module attributes get set in the
      sys.modules replacement case. Such modules are on their own. }
    Result := MoveToEnd(Spec.Name);
    if SysVerbose > 0 then
    begin
      Loader := Spec.Loader;
      if Loader = nil then
        Text := 'None'
      else
        Text := Loader.Repr;
      VerboseMessage('import ' + PythonReprStr(Spec.Name) + ' # ' + Text);
    end;
  finally
    { also after an error, or others would wait for it }
    Spec.Initializing := False;
  end;
end;

{ Return a new module object, loaded by the spec's loader. }
function LoadSpec(const Spec: IModuleSpec): IModule;
var
  Lock: TModuleLock;
begin
  Lock := EnterModuleLock(Spec.Name);
  try
    Result := LoadUnlocked(Spec);
  finally
    LeaveModuleLock(Lock);
  end;
end;

function LoadModuleShim(const Loader: ILoader; const Fullname: string):
  IModule;
var
  Spec: IModuleSpec;
begin
  WarnImport('the load_module() method is deprecated and slated for ' +
    'removal in Python 3.15; use exec_module() instead',
    EDeprecationWarning);
  Spec := SpecFromLoader(Fullname, Loader);
  { the module exists, so load it once more into the same object }
  if not SysModules.TryGet(Fullname, Result) then
    Exit(LoadSpec(Spec));
  ExecSpec(Spec, Result);
  Result := SysModules.Get(Fullname);
end;

{ ---- TLoader ---- }

function TLoader.Has(Method: TLoaderMethod): Boolean;
var
  M: function(const Fullname: string): string of object;
  B: function(const Fullname: string): Boolean of object;
  C: function(const Fullname: string): ICode of object;
  S: function(const Fullname: string; out Source: string): Boolean of object;
  D: function(const Path: string): TByteArray of object;
  E: procedure(const Module: IModule) of object;
begin
  Result := True;
  { a method counts as there when a class below has written its own }
  case Method of
    lmExecModule:
      begin
        E := @Self.ExecModule;
        Result := TMethod(E).Code <> Pointer(@TLoader.ExecModule);
      end;
    lmIsPackage:
      begin
        B := @Self.IsPackage;
        Result := TMethod(B).Code <> Pointer(@TLoader.IsPackage);
      end;
    lmGetFilename:
      begin
        M := @Self.GetFilename;
        Result := TMethod(M).Code <> Pointer(@TLoader.GetFilename);
      end;
    lmGetCode:
      begin
        C := @Self.GetCode;
        Result := TMethod(C).Code <> Pointer(@TLoader.GetCode);
      end;
    lmGetSource:
      begin
        S := @Self.GetSource;
        Result := TMethod(S).Code <> Pointer(@TLoader.GetSource);
      end;
    lmGetData:
      begin
        D := @Self.GetData;
        Result := TMethod(D).Code <> Pointer(@TLoader.GetData);
      end;
  { the methods that are not listed always exist }
  end;
end;

procedure NoMethod(const Loader: ILoader; const Name: string);
begin
  raise EPyAttributeError.Create('''' + Loader.TypeName +
    ''' object has no attribute ''' + Name + '''');
end;

function TLoader.CreateModule(const Spec: IModuleSpec): IModule;
begin
  { By default, defer to default semantics for the new module. }
  Result := nil;
end;

procedure TLoader.ExecModule(const Module: IModule);
begin
  NoMethod(Self, 'exec_module');
end;

function TLoader.LoadModule(const Fullname: string): IModule;
begin
  { no way to load anything }
  if not Has(lmExecModule) then
    raise EPyImportError.Create('');
  { Warning implemented in _load_module_shim(). }
  Result := LoadModuleShim(Self, Fullname);
end;

function TLoader.IsPackage(const Fullname: string): Boolean;
begin
  Result := False;
  NoMethod(Self, 'is_package');
end;

function TLoader.GetFilename(const Fullname: string): string;
begin
  Result := '';
  NoMethod(Self, 'get_filename');
end;

function TLoader.GetCode(const Fullname: string): ICode;
begin
  Result := nil;
  NoMethod(Self, 'get_code');
end;

function TLoader.GetSource(const Fullname: string; out Source: string):
  Boolean;
begin
  Source := '';
  Result := False;
  NoMethod(Self, 'get_source');
end;

function TLoader.GetData(const Path: string): TByteArray;
begin
  Result := nil;
  NoMethod(Self, 'get_data');
end;

function TLoader.Origin: string;
begin
  Result := '';
end;

function TLoader.EqualTo(const Other: ILoader): Boolean;
begin
  Result := SameObject(Self, Other);
end;

function TLoader.TypeName: string;
begin
  Result := ClassName;
  { Python knows the class without the T }
  if (Length(Result) > 1) and (Result[1] = 'T') then
    Delete(Result, 1, 1);
end;

function TLoader.Repr: string;
begin
  if Self is TLazyLoader then
    Result := '<importlib.util.'
  { loaders of other units belong to the main program }
  else if SameText(UnitName, 'Importlib') then
    Result := '<_frozen_importlib_external.'
  else
    Result := '<__main__.';
  Result := Result + TypeName + ' object at 0x' +
    LowerCase(IntToHex(PtrUInt(Self), 1)) + '>';
end;

{ ---- TLoaderBasics, TFileLoader ---- }

{ Concrete implementation of InspectLoader.is_package by checking if the path
  returned by get_filename has a filename of '__init__.py'. }
function TLoaderBasics.IsPackage(const Fullname: string): Boolean;
var
  Head, Tail: string;
  I: Integer;
begin
  ImportPathSplit(GetFilename(Fullname), Head, Tail);
  I := RFind(Tail, '.');
  if I > 0 then
    Tail := Copy(Tail, 1, I - 1);
  { a module that is itself called __init__ is no package }
  Result := (Tail = '__init__') and (TailName(Fullname) <> '__init__');
end;

{ Execute the module. }
procedure TLoaderBasics.ExecModule(const Module: IModule);
var
  Code: ICode;
  Name: TModuleValue;
begin
  Name := Module.GetAttr('__name__');
  Code := GetCode(Name.Str);
  if Code = nil then
    raise EPyImportError.Create('cannot load module ' +
      PythonReprStr(Name.Str) + ' when get_code() returns None');
  ExecuteCode(Code, Module);
end;

{ This method is deprecated. }
function TLoaderBasics.LoadModule(const Fullname: string): IModule;
begin
  { Warning implemented in _load_module_shim(). }
  Result := LoadModuleShim(Self, Fullname);
end;

constructor TFileLoader.Create(const AName, APath: string);
begin
  inherited Create;
  FName := AName;
  FPath := APath;
end;

{ Verify that the module being requested matches the one the loader can
  handle. }
procedure TFileLoader.CheckName(const Fullname: string);
begin
  { empty names fit everything }
  if (Fullname <> '') and (FName <> '') and (Fullname <> FName) then
    raise NewImportError('loader for ' + FName + ' cannot handle ' +
      Fullname, Fullname);
end;

function TFileLoader.LoadModule(const Fullname: string): IModule;
begin
  CheckName(Fullname);
  { the name is known from the start }
  if Fullname = '' then
    Result := inherited LoadModule(FName)
  else
    Result := inherited LoadModule(Fullname);
end;

function TFileLoader.GetFilename(const Fullname: string): string;
begin
  CheckName(Fullname);
  Result := FPath;
end;

function TFileLoader.GetData(const APath: string): TByteArray;
begin
  Result := ReadWholeFile(APath);
end;

function TFileLoader.EqualTo(const Other: ILoader): Boolean;
var
  O: TObject;
begin
  if (Other = nil) or not (Other is TFileLoader) then
    Exit(False);
  O := Other as TFileLoader;
  { the same class, the same module and the same file }
  Result := (O.ClassType = ClassType) and (TFileLoader(O).FName = FName) and
    (TFileLoader(O).FPath = FPath);
end;

function TFileLoader.Repr: string;
begin
  Result := inherited Repr;
end;

{ ---- TSourceLoader ---- }

function TSourceLoader.PathMtime(const APath: string): Double;
begin
  Result := 0;
  { a class below can tell the time of a file }
  raise EPyOSError.Create('');
end;

function TSourceLoader.PathStats(const APath: string): TPathStats;
begin
  Result.HasSize := False;
  Result.Size := 0;
  Result.Mtime := PathMtime(APath);
end;

procedure TSourceLoader.CacheBytecode(const SourcePath, CachePath: string;
  const Data: TByteArray);
begin
  { For backwards compatibility, we delegate to set_data() }
  SetData(CachePath, Data);
end;

procedure TSourceLoader.SetData(const APath: string; const Data: TByteArray);
begin
end;

function TSourceLoader.GetSource(const Fullname: string;
  out Source: string): Boolean;
var
  Data: TByteArray;
begin
  Source := '';
  try
    Data := GetData(GetFilename(Fullname));
  except
    on EPyOSError do
      { the reason is lost, as in Python }
      raise NewImportError('source not available through get_data()',
        Fullname);
  end;
  Source := DecodeSource(Data);
  Result := True;
end;

function TSourceLoader.SourceToCode(const Data: TByteArray;
  const APath: string): ICode;
begin
  Result := CompileSource(Data, APath);
end;

{ Concrete implementation of InspectLoader.get_code. Reading of bytecode
  requires path_stats to be implemented. To write bytecode, set_data must also
  be implemented. }
function TSourceLoader.GetCode(const Fullname: string): ICode;
var
  SourcePath, BytecodePath: string;
  Mtime: Int64;
  HasMtime, HasSource, HasData, HashBased, CheckSource, Valid: Boolean;
  Source, Hash, Data, Marshalled: TByteArray;
  St: TPathStats;
  Flags: LongWord;
begin
  SourcePath := GetFilename(Fullname);
  Mtime := 0;
  HasMtime := False;
  HasSource := False;
  Source := nil;
  Hash := nil;
  HashBased := False;
  CheckSource := True;
  BytecodePath := '';
  { is there a .pyc file that is still good }
  if SysCacheTag <> '' then
  begin
    BytecodePath := CacheFromSource(SourcePath);
    try
      St := PathStats(SourcePath);
      HasMtime := True;
    except
      on EPyOSError do ;
    end;
  end;
  if HasMtime then
  begin
    { the file has whole seconds only }
    Mtime := Trunc(St.Mtime);
    HasData := False;
    try
      Data := GetData(BytecodePath);
      HasData := True;
    except
      on EPyOSError do ;
    end;
    Valid := False;
    if HasData then
      try
        Flags := ClassifyPyc(Data, Fullname, BytecodePath);
        { bit 0: a hash in place of the time; bit 1: check it }
        HashBased := Flags and 1 <> 0;
        if HashBased then
        begin
          CheckSource := Flags and 2 <> 0;
          if (CheckHashBasedPycs <> 'never') and
            (CheckSource or (CheckHashBasedPycs = 'always')) then
          begin
            { the source is needed for the check, so keep it }
            Source := GetData(SourcePath);
            HasSource := True;
            Hash := SourceHash(Source);
            ValidateHashPyc(Data, Hash, Fullname, BytecodePath);
          end;
        end
        else
        begin
          if not St.HasSize then
            raise EPyKeyError.Create('''size''');
          ValidateTimestampPyc(Data, Mtime, St.Size, Fullname, BytecodePath);
        end;
        Valid := True;
      except
        { a bad or old file is only passed over }
        on EPyImportError do ;
        on EPyEOFError do ;
      end;
    if Valid then
    begin
      VerboseMessage(BytecodePath + ' matches ' + SourcePath);
      { the code starts after the 16 bytes of the header }
      Exit(CompileBytecode(Copy(Data, 16, MaxInt), Fullname, BytecodePath,
        SourcePath));
    end;
  end;
  if not HasSource then
    Source := GetData(SourcePath);
  Result := SourceToCode(Source, SourcePath);
  VerboseMessage('code object from ' + SourcePath);
  { nobody wants a .pyc file, or it could not be checked later }
  if SysDontWriteBytecode or (BytecodePath = '') or not HasMtime then
    Exit;
  Marshalled := Result.Marshalled;
  if Marshalled = nil then
    { there is nothing that could be written }
    Exit;
  if HashBased then
  begin
    if Hash = nil then
      Hash := SourceHash(Source);
    { the flags, as they were read above }
    Data := HashPyc(Marshalled, Hash, CheckSource);
  end
  else
    Data := TimestampPyc(Marshalled, Mtime, Length(Source));
  try
    CacheBytecode(SourcePath, BytecodePath, Data);
  except
    on EPyNotImplementedError do ;
  end;
end;

{ ---- TSourceFileLoader ---- }

function TSourceFileLoader.PathStats(const APath: string): TPathStats;
var
  St: TOsStatResult;
begin
  St := OsStat(APath);
  Result.Mtime := St.st_mtime;
  Result.HasSize := True;
  Result.Size := St.st_size;
end;

procedure TSourceFileLoader.CacheBytecode(const SourcePath,
  CachePath: string; const Data: TByteArray);
begin
  { Adapt between the two APIs }
  WriteData(CachePath, Data, PycMode(SourcePath));
end;

procedure TSourceFileLoader.SetData(const APath: string;
  const Data: TByteArray);
begin
  WriteData(APath, Data, $1B6);
end;

{ repr() of an OSError }
function OSErrorRepr(E: EPyOSError): string;
begin
  Result := E.PyName + '(';
  if E.HasErrno then
    Result := Result + IntToStr(E.Errno) + ', ' + PythonReprStr(E.StrError)
  else
    Result := Result + PythonReprStr(E.Message);
  Result := Result + ')';
end;

procedure TSourceFileLoader.WriteData(const APath: string;
  const Data: TByteArray; Mode: Integer);
var
  Parent, Rest, Part: string;
  Parts: TStringArray;
  I: Integer;
begin
  ImportPathSplit(APath, Parent, Part);
  Parts := nil;
  { Figure out what directories are missing. }
  while (Parent <> '') and not PathIsDir(Parent) do
  begin
    ImportPathSplit(Parent, Rest, Part);
    Parent := Rest;
    { the deepest folder comes first }
    AddString(Parts, Part);
  end;
  { Create needed directories. }
  { so begin with the last one }
  for I := High(Parts) downto 0 do
  begin
    Parent := ImportPathJoin([Parent, Parts[I]]);
    try
      OsMkdir(Parent);
    except
      { Probably another Python process already created the dir. }
      on EPyFileExistsError do
        Continue;
      on E: EPyOSError do
      begin
        { Could be a permission error, read-only filesystem: just forget about
          writing the data. }
        VerboseMessage('could not create ' + PythonReprStr(Parent) + ': ' +
          OSErrorRepr(E));
        Exit;
      end;
    end;
  end;
  try
    WriteAtomic(APath, Data, Mode);
    VerboseMessage('created ' + PythonReprStr(APath));
  except
    { Same as above: just don't write the bytecode. }
    on E: EPyOSError do
      VerboseMessage('could not create ' + PythonReprStr(APath) + ': ' +
        OSErrorRepr(E));
  end;
end;

{ ---- the other loaders of files ---- }

function TSourcelessFileLoader.GetCode(const Fullname: string): ICode;
var
  FileName: string;
  Data: TByteArray;
begin
  FileName := GetFilename(Fullname);
  Data := GetData(FileName);
  { Call _classify_pyc to do basic validation of the pyc but ignore the
    result. There's no source to check against. }
  ClassifyPyc(Data, Fullname, FileName);
  Result := CompileBytecode(Copy(Data, 16, MaxInt), Fullname, FileName, '');
end;

function TSourcelessFileLoader.GetSource(const Fullname: string;
  out Source: string): Boolean;
begin
  Source := '';
  Result := False;
end;

function TExtensionFileLoader.CreateModule(const Spec: IModuleSpec): IModule;
begin
  { a Pascal program has to say how to load such a library }
  if not Assigned(ImportCreateDynamic) then
    raise NewImportError('ImportCreateDynamic is not set: cannot load ' +
      'extension modules', Spec.Name, FPath);
  Result := ImportCreateDynamic(Spec);
  VerboseMessage('extension module ' + PythonReprStr(Spec.Name) +
    ' loaded from ' + PythonReprStr(FPath));
end;

procedure TExtensionFileLoader.ExecModule(const Module: IModule);
begin
  if Assigned(ImportExecDynamic) then
    ImportExecDynamic(Module);
  VerboseMessage('extension module ' + PythonReprStr(FName) +
    ' executed from ' + PythonReprStr(FPath));
end;

function TExtensionFileLoader.IsPackage(const Fullname: string): Boolean;
var
  Head, Tail: string;
  I: Integer;
begin
  ImportPathSplit(FPath, Head, Tail);
  Result := False;
  for I := 0 to High(ExtensionSuffixes) do
    if Tail = '__init__' + ExtensionSuffixes[I] then
      Result := True;
end;

function TExtensionFileLoader.GetCode(const Fullname: string): ICode;
begin
  { Return None as an extension module cannot create a code object. }
  Result := nil;
end;

function TExtensionFileLoader.GetSource(const Fullname: string;
  out Source: string): Boolean;
begin
  { Return None as extension modules have no source code. }
  Source := '';
  Result := False;
end;

{ ---- TNamespaceLoader ---- }

constructor TNamespaceLoader.Create(const APath: ISearchPath);
begin
  inherited Create;
  FPath := APath;
end;

procedure TNamespaceLoader.ExecModule(const Module: IModule);
begin
end;

function TNamespaceLoader.LoadModule(const Fullname: string): IModule;
begin
  { The import system never calls this method. }
  VerboseMessage('namespace module loaded with path ' + FPath.Repr);
  { Warning implemented in _load_module_shim(). }
  Result := LoadModuleShim(Self, Fullname);
end;

function TNamespaceLoader.IsPackage(const Fullname: string): Boolean;
begin
  Result := True;
end;

function TNamespaceLoader.GetCode(const Fullname: string): ICode;
begin
  Result := CompileSource(nil, '<string>');
end;

function TNamespaceLoader.GetSource(const Fullname: string;
  out Source: string): Boolean;
begin
  Source := '';
  Result := True;
end;

function TNamespaceLoader.Repr: string;
begin
  Result := inherited Repr;
end;

{ ---- TBuiltinImporter ---- }

procedure AddBuiltinModule(const Name: string; Fill: TModuleProc);
var
  I: Integer;
begin
  I := 0;
  while (I < Length(Builtins)) and (Builtins[I].Name <> Name) do
    Inc(I);
  { a new one, or a new procedure for the old one }
  if I = Length(Builtins) then
    SetLength(Builtins, I + 1);
  Builtins[I].Name := Name;
  Builtins[I].Fill := Fill;
end;

function BuiltinModuleNames: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Builtins));
  for I := 0 to High(Builtins) do
    Result[I] := Builtins[I].Name;
end;

function BuiltinIndex(const Name: string): Integer;
begin
  { a short list, so just look at each }
  for Result := 0 to High(Builtins) do
    if Builtins[Result].Name = Name then
      Exit;
  Result := -1;
end;

{ _requires_builtin }
procedure TBuiltinImporter.Check(const Fullname: string);
begin
  if BuiltinIndex(Fullname) < 0 then
    raise NewImportError(PythonReprStr(Fullname) +
      ' is not a built-in module', Fullname);
end;

function TBuiltinImporter.FindSpec(const Fullname: string;
  const Path: ISearchPath; const Target: IModule): IModuleSpec;
begin
  Result := nil;
  if BuiltinIndex(Fullname) >= 0 then
    Result := MakeLoaderSpec(Fullname, Self, Origin, obNone);
end;

procedure TBuiltinImporter.InvalidateCaches;
begin
end;

function TBuiltinImporter.CreateModule(const Spec: IModuleSpec): IModule;
begin
  { only for the names in the list }
  Check(Spec.Name);
  Result := TModule.Create(Spec.Name);
end;

procedure TBuiltinImporter.ExecModule(const Module: IModule);
var
  I: Integer;
begin
  I := BuiltinIndex(Module.Name);
  if (I >= 0) and Assigned(Builtins[I].Fill) then
    Builtins[I].Fill(Module);
end;

function TBuiltinImporter.IsPackage(const Fullname: string): Boolean;
begin
  { Return False as built-in modules are never packages. }
  Check(Fullname);
  Result := False;
end;

function TBuiltinImporter.GetCode(const Fullname: string): ICode;
begin
  { Return None as built-in modules do not have code objects. }
  Check(Fullname);
  Result := nil;
end;

function TBuiltinImporter.GetSource(const Fullname: string;
  out Source: string): Boolean;
begin
  { Return None as built-in modules do not have source code. }
  Check(Fullname);
  Source := '';
  Result := False;
end;

function TBuiltinImporter.Origin: string;
begin
  Result := 'built-in';
end;

function TBuiltinImporter.Repr: string;
begin
  Result := '<class ''_frozen_importlib.BuiltinImporter''>';
end;

{ ---- TFrozenImporter ---- }

procedure AddFrozenModule(const Name, Source: string; IsPackage: Boolean;
  const OrigName: string);
var
  I: Integer;
begin
  I := 0;
  while (I < Length(Frozens)) and (Frozens[I].Name <> Name) do
    Inc(I);
  if I = Length(Frozens) then
    SetLength(Frozens, I + 1);
  Frozens[I].Name := Name;
  Frozens[I].Source := Source;
  Frozens[I].IsPackage := IsPackage;
  Frozens[I].OrigName := OrigName;
end;

function FrozenIndex(const Name: string): Integer;
begin
  for Result := 0 to High(Frozens) do
    if Frozens[Result].Name = Name then
      Exit;
  Result := -1;
end;

{ _requires_frozen }
procedure TFrozenImporter.Check(const Fullname: string);
begin
  if FrozenIndex(Fullname) < 0 then
    raise NewImportError(PythonReprStr(Fullname) +
      ' is not a frozen module', Fullname);
end;

{ _resolve_filename }
procedure ResolveFrozen(const AFullname, Alias: string; AIsPackage: Boolean;
  out Filename, PkgDir: string);
var
  Fullname, RelFile: string;
  IsPackage: Boolean;
begin
  Filename := '';
  PkgDir := '';
  { the files of the library are not at hand }
  if (AFullname = '') or (SysStdlibDir = '') then
    Exit;
  Fullname := AFullname;
  IsPackage := AIsPackage;
  { an alias has the file of another module }
  if Fullname <> Alias then
  begin
    { the mark says that the file is the __init__ of a package }
    if Fullname[1] = '<' then
    begin
      Delete(Fullname, 1, 1);
      if not IsPackage then
        Fullname := Fullname + '.__init__';
    end
    else
      IsPackage := False;
  end;
  { a.b lies in a/b }
  RelFile := StringReplace(Fullname, '.', PathSep, [rfReplaceAll]);
  if IsPackage then
  begin
    PkgDir := SysStdlibDir + PathSep + RelFile;
    Filename := PkgDir + PathSep + '__init__.py';
  end
  else
    Filename := SysStdlibDir + PathSep + RelFile + '.py';
end;

function TFrozenImporter.FindSpec(const Fullname: string;
  const Path: ISearchPath; const Target: IModule): IModuleSpec;
var
  I: Integer;
  Filename, PkgDir: string;
  Locations: ISearchPath;
begin
  I := FrozenIndex(Fullname);
  if I < 0 then
    Exit(nil);
  { We get the marshaled data in exec_module() (the loader part of the
    importer), instead of here (the finder part). The loader is the usual
    place to get the data that will be loaded into the module. }
  Result := SpecFromLoader(Fullname, Self, Origin, Frozens[I].IsPackage);
  { the file is only for the user to see }
  ResolveFrozen(Frozens[I].OrigName, Fullname, Frozens[I].IsPackage,
    Filename, PkgDir);
  Result.LoaderState := TFrozenState.Create(Filename, Frozens[I].OrigName);
  if PkgDir <> '' then
  begin
    Locations := Result.SubmoduleSearchLocations;
    Locations.Append(PkgDir);
  end;
end;

procedure TFrozenImporter.InvalidateCaches;
begin
end;

function TFrozenImporter.CreateModule(const Spec: IModuleSpec): IModule;
var
  State: IFrozenState;
begin
  { Set __file__, if able. }
  Result := TModule.Create(Spec.Name);
  if Supports(Spec.LoaderState, IFrozenState, State) and
    (State.Filename <> '') then
    Result.SetAttr('__file__', ModuleStr(State.Filename));
end;

procedure TFrozenImporter.ExecModule(const Module: IModule);
var
  Spec: IModuleSpec;
begin
  Spec := Module.Spec;
  ExecuteCode(GetCode(Spec.Name), Module);
end;

{ _fix_up_module, for a module without loader_state }
procedure TFrozenImporter.FixUp(const Module: IModule);
var
  Spec: IModuleSpec;
  OrigName, Filename, PkgDir: string;
  V: TModuleValue;
  IsPkg: Boolean;
  Locations: ISearchPath;
begin
  Spec := Module.Spec;
  { the loader has left the original name here }
  V := Module.GetAttr('__origname__');
  Module.DelAttr('__origname__');
  OrigName := V.Str;
  if OrigName = '' then
    raise EPyAssertionError.Create(
      'see PyImport_ImportFrozenModuleObject()');
  IsPkg := Module.HasAttr('__path__');
  ResolveFrozen(OrigName, Spec.Name, IsPkg, Filename, PkgDir);
  Spec.LoaderState := TFrozenState.Create(Filename, OrigName);
  Locations := Spec.SubmoduleSearchLocations;
  if IsPkg and (PkgDir <> '') then
    Locations.Append(PkgDir);
  if Filename <> '' then
    Module.SetAttr('__file__', ModuleStr(Filename));
  if IsPkg then
    Module.SetAttr('__path__', ModuleList(Locations.Items));
end;

{ Load a frozen module. This method is deprecated. }
function TFrozenImporter.LoadModule(const Fullname: string): IModule;
var
  I: Integer;
begin
  { Warning about deprecation implemented in _load_module_shim(). }
  Result := LoadModuleShim(Self, Fullname);
  I := FrozenIndex(Fullname);
  Result.SetAttr('__origname__', ModuleStr(Frozens[I].OrigName));
  { the next call sets it again if the file is known }
  if Result.HasAttr('__file__') then
    Result.DelAttr('__file__');
  if Frozens[I].IsPackage then
    Result.SetAttr('__path__', ModuleList(nil));
  FixUp(Result);
end;

function TFrozenImporter.IsPackage(const Fullname: string): Boolean;
begin
  Check(Fullname);
  Result := Frozens[FrozenIndex(Fullname)].IsPackage;
end;

function TFrozenImporter.GetCode(const Fullname: string): ICode;
begin
  Check(Fullname);
  Result := CompileSource(
    RawToBytes(Frozens[FrozenIndex(Fullname)].Source),
    '<frozen ' + Fullname + '>');
end;

function TFrozenImporter.GetSource(const Fullname: string;
  out Source: string): Boolean;
begin
  { Return None as frozen modules do not have source code. }
  Check(Fullname);
  Source := '';
  Result := False;
end;

function TFrozenImporter.Origin: string;
begin
  Result := 'frozen';
end;

function TFrozenImporter.Repr: string;
begin
  Result := '<class ''_frozen_importlib.FrozenImporter''>';
end;

{ ---- TPathFinder ---- }

procedure TPathFinder.InvalidateCaches;
var
  Names: TStringArray;
  I: Integer;
  Finder: IPathEntryFinder;
begin
  Names := SysPathImporterCache.Paths;
  for I := 0 to High(Names) do
  begin
    if not SysPathImporterCache.TryGet(Names[I], Finder) then
      Continue;
    { Drop entry if finder name is a relative path. The current working
      directory may have changed. }
    { nil is stored for places without a finder; ask the hooks again }
    if (Finder = nil) or not PathIsAbs(Names[I]) then
      SysPathImporterCache.Remove(Names[I])
    else
      Finder.InvalidateCaches;
  end;
  { Also invalidate the caches of _NamespacePaths }
  Inc(NamespaceEpoch);
end;

{ Search sys.path_hooks for a finder for 'path'. }
function FinderFromHooks(const Path: string): IPathEntryFinder;
var
  Hooks: TPathHooks;
  I: Integer;
begin
  Hooks := SysPathHooks;
  if Hooks = nil then
    WarnImport('sys.path_hooks is empty', EImportWarning);
  for I := 0 to High(Hooks) do
    try
      Exit(Hooks[I].Hook(Path));
    except
      { this hook is not for such a path }
      on EPyImportError do ;
    end;
  Result := nil;
end;

function TPathFinder.GetFinder(Path: string): IPathEntryFinder;
begin
  if Path = '' then
    try
      Path := OsGetcwd;
    except
      { Don't cache the failure as the cwd can easily change to a valid
        directory later on. }
      on EPyFileNotFoundError do
        Exit(nil);
    end;
  if SysPathImporterCache.TryGet(Path, Result) then
    Exit;
  Result := FinderFromHooks(Path);
  { nil too, so that the hooks are not asked again }
  SysPathImporterCache.SetItem(Path, Result);
end;

{ _get_spec: Find the loader or namespace_path for this module/package name. }
function TPathFinder.GetSpec(const Fullname: string;
  const Path: TStringArray; const Target: IModule): IModuleSpec;
var
  NamespacePath, Items: TStringArray;
  I, J: Integer;
  Finder: IPathEntryFinder;
  Spec: IModuleSpec;
  Portions: ISearchPath;
begin
  { If this ends up being a namespace package, namespace_path is the list of
    paths that will become its __path__ }
  NamespacePath := nil;
  for I := 0 to High(Path) do
  begin
    Finder := GetFinder(Path[I]);
    if Finder = nil then
      Continue;
    Spec := Finder.FindSpec(Fullname, Target);
    if Spec = nil then
      Continue;
    { the first real module wins }
    if Spec.Loader <> nil then
      Exit(Spec);
    Portions := Spec.SubmoduleSearchLocations;
    if Portions = nil then
      raise EPyImportError.Create('spec missing loader');
    { This is possibly part of a namespace package. Remember these path
      entries (if any) for when we create a namespace package, and continue
      iterating on path. }
    Items := Portions.Items;
    for J := 0 to High(Items) do
      AddString(NamespacePath, Items[J]);
  end;
  Result := TModuleSpec.Create(Fullname, nil);
  Result.SubmoduleSearchLocations := TPathList.Create(NamespacePath);
end;

{ Try to find a spec for 'fullname' on sys.path or 'path'. The search is based
  on sys.path_hooks and sys.path_importer_cache. }
function TPathFinder.FindSpec(const Fullname: string;
  const Path: ISearchPath; const Target: IModule): IModuleSpec;
var
  Portions: TStringArray;
  Locations: ISearchPath;
begin
  { a top module is searched in sys.path }
  if Path = nil then
    Portions := SysPath
  else
    Portions := Path.Items;
  Result := GetSpec(Fullname, Portions, Target);
  if Result.Loader <> nil then
    Exit;
  Locations := Result.SubmoduleSearchLocations;
  Portions := Locations.Items;
  { not found anywhere }
  if Portions = nil then
    Exit(nil);
  { We found at least one namespace path. Return a spec which can create the
    namespace package. }
  Result.ClearOrigin;
  { this one follows changes of sys.path }
  Result.SubmoduleSearchLocations := TNamespacePath.Create(Fullname,
    Portions);
end;

{ ---- TFileFinder ---- }

function NewNameSet: TStringList;
begin
  Result := TStringList.Create;
  { names on Linux differ in the case of letters }
  Result.CaseSensitive := True;
  Result.UseLocale := False;
end;

constructor TFileFinder.Create(const APath: string;
  const Details: TLoaderDetailsArray);
begin
  inherited Create;
  FCache := NewNameSet;
  FRelaxedCache := NewNameSet;
  { the loaders and suffixes that belong to it }
  FDetails := Details;
  { Base (directory) path }
  if (APath = '') or (APath = '.') then
    FPath := OsGetcwd
  else
    FPath := PathAbspath(APath);
  { no real time, so the first search reads the folder }
  FPathMtime := -1;
end;

destructor TFileFinder.Destroy;
begin
  FCache.Free;
  FRelaxedCache.Free;
  inherited Destroy;
end;

procedure TFileFinder.InvalidateCaches;
begin
  { the next search reads the folder again }
  FPathMtime := -1;
end;

{ Fill the cache of potential modules and packages for this directory. }
procedure TFileFinder.FillCache;
var
  Contents: TStringArray;
  I: Integer;
  {$IFDEF WINDOWS}
  J: Integer;
  {$ENDIF}
begin
  Contents := nil;
  try
    Contents := OsListdir(FPath);
  except
    { Directory has either been removed, turned into a file, or made
      unreadable. }
    on EPyFileNotFoundError do ;
    on EPyPermissionError do ;
    on EPyNotADirectoryError do ;
  end;
  FCache.Clear;
  FRelaxedCache.Clear;
  { faster than keeping the order while adding }
  FCache.Sorted := False;
  FRelaxedCache.Sorted := False;
  { We store two cached versions, to handle runtime changes of the
    PYTHONCASEOK environment variable. }
  for I := 0 to High(Contents) do
  begin
    {$IFDEF WINDOWS}
    { Windows users can import modules with case-insensitive file suffixes
      (for legacy reasons). Make the suffix lowercase here so it's done once
      instead of for every import. }
    J := Pos('.', Contents[I]);
    if J > 0 then
      FCache.Add(Copy(Contents[I], 1, J) +
        LowerCase(Copy(Contents[I], J + 1, MaxInt)))
    else
      FCache.Add(Contents[I]);
    FRelaxedCache.Add(LowerCase(Contents[I]));
    {$ELSE}
    FCache.Add(Contents[I]);
    {$ENDIF}
  end;
  { now a name is found by halves }
  FCache.Sorted := True;
  FRelaxedCache.Sorted := True;
end;

{ Try to find a spec for the specified module. Returns the matching spec, or
  None if not found. }
function TFileFinder.FindSpec(const Fullname: string;
  const Target: IModule): IModuleSpec;
var
  TailModule, CacheModule, BasePath, FullPath: string;
  Mtime: Double;
  Cache: TStringList;
  St: TOsStatResult;
  I, J: Integer;
  IsNamespace: Boolean;

  function Found(const Locations: ISearchPath): IModuleSpec;
  var
    Loader: ILoader;
  begin
    Loader := FDetails[I].LoaderClass.Create(Fullname, FullPath);
    if FDetails[I].Lazy then
      { this one loads at the first use only }
      Loader := TLazyLoader.Create(Loader);
    Result := SpecFromFileLocation(Fullname, FullPath, Loader, Locations);
  end;

begin
  IsNamespace := False;
  TailModule := TailName(Fullname);
  try
    St := OsStat(FPath);
    Mtime := St.st_mtime;
  except
    { the folder is gone }
    on EPyOSError do
      Mtime := -1;
  end;
  { a file was added or removed, so read the names again }
  if Mtime <> FPathMtime then
  begin
    FillCache;
    FPathMtime := Mtime;
  end;
  { tail_module keeps the original casing, for __file__ and friends }
  if RelaxCase then
  begin
    Cache := FRelaxedCache;
    CacheModule := LowerCase(TailModule);
  end
  else
  begin
    Cache := FCache;
    CacheModule := TailModule;
  end;
  { Check if the module is the name of a directory (and thus a package). }
  { most names are not there, so the list saves many calls }
  if Cache.IndexOf(CacheModule) >= 0 then
  begin
    BasePath := ImportPathJoin([FPath, TailModule]);
    for I := 0 to High(FDetails) do
      for J := 0 to High(FDetails[I].Suffixes) do
      begin
        FullPath := ImportPathJoin([BasePath,
          '__init__' + FDetails[I].Suffixes[J]]);
        { a package needs one of these files }
        if PathIsFile(FullPath) then
          Exit(Found(TPathList.Create([BasePath])));
      end;
    { If a namespace package, return the path if we don't find a module in the
      next section. }
    IsNamespace := PathIsDir(BasePath);
  end;
  { Check for a file w/ a proper suffix exists. }
  for I := 0 to High(FDetails) do
    for J := 0 to High(FDetails[I].Suffixes) do
    begin
      FullPath := ImportPathJoin([FPath, TailModule +
        FDetails[I].Suffixes[J]]);
      VerboseMessage('trying ' + FullPath, 2);
      { look into the list before asking the system }
      if (Cache.IndexOf(CacheModule + FDetails[I].Suffixes[J]) >= 0) and
        PathIsFile(FullPath) then
        Exit(Found(nil));
    end;
  if not IsNamespace then
    Exit(nil);
  VerboseMessage('possible namespace for ' + BasePath);
  Result := TModuleSpec.Create(Fullname, nil);
  Result.SubmoduleSearchLocations := TPathList.Create([BasePath]);
end;

function TFileFinder.Repr: string;
begin
  Result := 'FileFinder(' + PythonReprStr(FPath) + ')';
end;

constructor TFileFinderHook.Create(const Details: TLoaderDetailsArray);
begin
  inherited Create;
  FDetails := Details;
end;

{ Path hook for importlib.machinery.FileFinder. }
function TFileFinderHook.Hook(const Path: string): IPathEntryFinder;
begin
  if not PathIsDir(Path) then
    { other hooks may know what to do with a file }
    raise NewImportError('only directories are supported', '', Path);
  Result := TFileFinder.Create(Path, FDetails);
end;

{ ---- TLazyLoader ---- }

constructor TLazyLoader.Create(const ALoader: ILoader);
begin
  inherited Create;
  { without exec_module there is nothing to put off }
  if not LoaderHas(ALoader, lmExecModule) then
    raise EPyTypeError.Create('loader must define exec_module()');
  FLoader := ALoader;
end;

function TLazyLoader.CreateModule(const Spec: IModuleSpec): IModule;
begin
  Result := FLoader.CreateModule(Spec);
end;

{ Make the module load lazily. }
procedure TLazyLoader.ExecModule(const Module: IModule);
var
  Spec: IModuleSpec;
begin
  { __class__ can only be set for a module of this unit }
  if not (Module is TModule) then
    raise EPyTypeError.Create('__class__ assignment only supported for ' +
      'mutable types or ModuleType subclasses');
  Spec := Module.Spec;
  { the module gets the real loader, as if nothing was special }
  Spec.Loader := FLoader;
  Module.SetAttr('__loader__', ModuleObj(FLoader));
  (Module as TModule).MakeLazy;
end;

{ ---- Import itself ---- }

{ _resolve_name: Resolve a relative module name to an absolute one. }
function ResolveLevel(const Name, Package: string; Level: Integer): string;
var
  I, N: Integer;
begin
  { package.rsplit('.', level - 1)[0] }
  Result := Package;
  { one dot is the package itself, each other goes up by one }
  for N := 2 to Level do
  begin
    I := RFind(Result, '.');
    if I = 0 then
      raise EPyImportError.Create(
        'attempted relative import beyond top-level package');
    Result := Copy(Result, 1, I - 1);
  end;
  if Name <> '' then
    Result := Result + '.' + Name;
end;

{ _find_spec: Find a module's spec. }
function SearchSpec(const Name: string; const Path: ISearchPath;
  const Target: IModule): IModuleSpec;
var
  Finders: TMetaPath;
  I: Integer;
  IsReload: Boolean;
  Module: IModule;
  Spec: IModuleSpec;
begin
  Finders := SysMetaPath;
  if Finders = nil then
    WarnImport('sys.meta_path is empty', EImportWarning);
  { We check sys.modules here for the reload case. While a passed-in target
    will usually indicate a reload there is no guarantee, whereas this flag
    provides one. }
  IsReload := SysModules.Contains(Name);
  for I := 0 to High(Finders) do
  begin
    EnterCriticalSection(ImportLock);
    try
      { finders run one at a time }
      Result := Finders[I].FindSpec(Name, Path, Target);
    finally
      LeaveCriticalSection(ImportLock);
    end;
    if Result = nil then
      Continue;
    { The parent import may have already imported this module. }
    if not IsReload and SysModules.TryGet(Name, Module) and
      (Module <> nil) then
    begin
      Spec := Module.Spec;
      { We use the found spec since that is the one that we would have used if
        the parent module hadn't beaten us to the punch. }
      if Spec <> nil then
        Result := Spec;
    end;
    Exit;
  end;
  Result := nil;
end;

function FindAndLoad(const Name: string): IModule; forward;

function FindAndLoadUnlocked(const Name: string): IModule;
var
  Parent, Child: string;
  ParentModule: IModule;
  Path: ISearchPath;
  ParentSpec, Spec: IModuleSpec;
  V: TModuleValue;
begin
  Parent := ParentName(Name);
  Child := '';
  { the parent has to be there first }
  if RFind(Name, '.') > 1 then
  begin
    if not SysModules.Contains(Parent) then
      FindAndLoad(Parent);
    { Crazy side-effects! }
    { the parent may have imported it on the way }
    if SysModules.TryGet(Name, Result) then
      Exit;
    if not SysModules.TryGet(Parent, ParentModule) then
      raise EPyKeyError.Create(PythonReprStr(Parent));
    if (ParentModule = nil) or not ParentModule.HasAttr('__path__') then
      raise NewModuleNotFound(ErrMsgPrefix + PythonReprStr(Name) + '; ' +
        PythonReprStr(Parent) + ' is not a package', Name);
    Path := ParentModule.Path;
    V := ParentModule.GetAttr('__spec__');
    if not Supports(V.Obj, IModuleSpec, ParentSpec) then
      ParentSpec := nil;
    Child := TailName(Name);
  end;
  Spec := SearchSpec(Name, Path, nil);
  if Spec = nil then
    { no finder knows the name }
    raise NewModuleNotFound(ErrMsgPrefix + PythonReprStr(Name), Name);
  { Temporarily add child we are currently importing to parent's
    _uninitialized_submodules for circular import tracking. }
  if ParentSpec <> nil then
    ParentSpec.PushSubmodule(Child);
  try
    Result := LoadUnlocked(Spec);
  finally
    if ParentSpec <> nil then
      ParentSpec.PopSubmodule;
  end;
  if Child = '' then
    { a top module has no parent }
    Exit;
  { Set the module as an attribute on its parent. }
  if not SysModules.TryGet(Parent, ParentModule) then
    raise EPyKeyError.Create(PythonReprStr(Parent));
  if ParentModule = nil then
    WarnImport('Cannot set an attribute on ' + PythonReprStr(Parent) +
      ' for child module ' + PythonReprStr(Child), EImportWarning)
  else
    ParentModule.SetAttr(Child, ModuleObj(Result));
end;

{ getattr(getattr(module, "__spec__", None), "_initializing", False) }
function IsInitializing(const Module: IModule): Boolean;
var
  Spec: IModuleSpec;
begin
  if Module = nil then
    Exit(False);
  Spec := Module.Spec;
  Result := (Spec <> nil) and Spec.Initializing;
end;

{ Find and load the module. }
function FindAndLoad(const Name: string): IModule;
var
  Lock: TModuleLock;
begin
  { Optimization: we avoid unneeded module locking if the module already
    exists in sys.modules and is fully initialized. }
  if not SysModules.TryGet(Name, Result) or IsInitializing(Result) then
  begin
    Lock := EnterModuleLock(Name);
    try
      { another thread may have loaded it while this one was waiting }
      if not SysModules.TryGet(Name, Result) then
        Exit(FindAndLoadUnlocked(Name));
    finally
      LeaveModuleLock(Lock);
    end;
    { Optimization: only call _bootstrap._lock_unlock_module() if
      module.__spec__._initializing is True. }
    LockUnlockModule(Name);
  end;
  { None in the table forbids the import }
  if Result = nil then
    raise NewModuleNotFound('import of ' + Name +
      ' halted; None in sys.modules', Name);
end;

{ _gcd_import: Import and return the module based on its name, the package the
  call is being made from, and the level adjustment. }
function GcdImport(const Name, Package: string; Level: Integer): IModule;
begin
  { _sanity_check }
  if Level < 0 then
    raise EPyValueError.Create('level must be >= 0');
  if (Level > 0) and (Package = '') then
    raise EPyImportError.Create('attempted relative import with no known ' +
      'parent package');
  if (Name = '') and (Level = 0) then
    raise EPyValueError.Create('Empty module name');
  if Level > 0 then
    Result := FindAndLoad(ResolveLevel(Name, Package, Level))
  else
    Result := FindAndLoad(Name);
end;

{ PyImport_ImportModuleLevelObject of Python/import.c for an absolute name:
  unlike importlib.import_module it takes a partially initialized module when
  two threads would wait for each other }
function ImportAbsolute(const Name: string): IModule;
begin
  if (Name <> '') and SysModules.TryGet(Name, Result) and
    (Result <> nil) then
  begin
    if IsInitializing(Result) then
      LockUnlockModule(Name);
    Exit;
  end;
  Result := GcdImport(Name, '', 0);
end;

{ Figure out what __import__ should return. }
procedure HandleFromList(const Module: IModule; const FromList: TStringArray;
  Recursive: Boolean);
var
  I: Integer;
  FromName: string;
  V: TModuleValue;
  M: IModule;
begin
  { The import_ parameter is a callable which takes the name of module to
    import. It is required to decouple the function from assuming importlib's
    import implementation is desired. }
  for I := 0 to High(FromList) do
    if FromList[I] = '*' then
    begin
      { the names of __all__, but a star in there is passed over }
      if not Recursive and Module.TryGetAttr('__all__', V) then
        HandleFromList(Module, V.List, True);
    end
    else if not Module.HasAttr(FromList[I]) then
    begin
      V := Module.GetAttr('__name__');
      FromName := V.Str + '.' + FromList[I];
      try
        ImportAbsolute(FromName);
      except
        on E: EPyModuleNotFoundError do
          { Backwards-compatibility dictates we ignore failed imports
            triggered by fromlist. }
          { only this very module may be missing }
          if (E.ImportName <> FromName) or
            (SysModules.TryGet(FromName, M) and (M = nil)) then
            raise;
      end;
    end;
end;

{ Calculate what __package__ should be. __package__ is not guaranteed to be
  defined or could be set to None to represent that its proper value is
  unknown. }
function CalcPackage(const Globals: IModule): string;
var
  V: TModuleValue;
  Spec: IModuleSpec;
begin
  V := ModuleNone;
  if Globals <> nil then
  begin
    Spec := Globals.Spec;
    Globals.TryGetAttr('__package__', V);
  end;
  if V.Kind <> mvNone then
  begin
    if (Spec <> nil) and ((V.Kind <> mvStr) or (V.Str <> Spec.Parent)) then
      WarnImport('__package__ != __spec__.parent (' + ValueRepr(V) +
        ' != ' + PythonReprStr(Spec.Parent) + ')', EDeprecationWarning);
    { any other value is a mistake of the program }
    if V.Kind <> mvStr then
      raise EPyTypeError.Create('__package__ not set to a string');
    Exit(V.Str);
  end;
  if Spec <> nil then
    Exit(Spec.Parent);
  WarnImport('can''t resolve package from __spec__ or __package__, falling ' +
    'back on __name__ and __path__', EImportWarning);
  { without globals nothing is known }
  if (Globals = nil) or not Globals.TryGetAttr('__name__', V) then
    raise EPyKeyError.Create('''__name__''');
  Result := V.Str;
  { a module lies in the package above it, a package in itself }
  if not Globals.HasAttr('__path__') then
    Result := ParentName(Result);
end;

function ImportName(const Name: string; const Globals: IModule;
  const FromList: TStringArray; Level: Integer): IModule;
var
  First, Full: string;
  V: TModuleValue;
begin
  if Level = 0 then
    Result := ImportAbsolute(Name)
  else
  begin
    { a relative name needs the package of the caller }
    Full := CalcPackage(Globals);
    if (Level > 0) and (Full <> '') then
      Result := ImportAbsolute(ResolveLevel(Name, Full, Level))
    else
      Result := GcdImport(Name, Full, Level);
  end;
  { "from a.b import c" needs a.b }
  if FromList <> nil then
  begin
    if Result.HasAttr('__path__') then
      HandleFromList(Result, FromList, False);
    Exit;
  end;
  { Return up to the first dot in 'name'. This is complicated by the fact that
    'name' may be relative. }
  First := Name;
  if Pos('.', First) > 0 then
    First := Copy(First, 1, Pos('.', First) - 1);
  if Level = 0 then
    { "import a.b" binds a }
    Exit(ImportAbsolute(First));
  if Name = '' then
    Exit;
  { Figure out where to slice the module's name up to the first dot in
    'name'. }
  V := Result.GetAttr('__name__');
  { cut off as many letters as the name has after the first part }
  Full := Copy(V.Str, 1, Length(V.Str) - (Length(Name) - Length(First)));
  { Slice end needs to be positive to alleviate need to special-case when
    '.' not in name. }
  if not SysModules.TryGet(Full, Result) then
    raise EPyKeyError.Create(PythonReprStr(Full));
end;

{ import_from of Python/ceval.c }
function ImportFrom(const Module: IModule; const Name: string):
  TModuleValue;
var
  N, F: TModuleValue;
  Sub: IModule;
  Msg, PkgName: string;
begin
  { the usual case: a name inside the module }
  if Module.TryGetAttr(Name, Result) then
    Exit;
  { Issue #17636: in case this failed because of a circular relative import,
    try to fallback on reading the module directly from sys.modules. }
  if Module.TryGetAttr('__name__', N) and (N.Kind = mvStr) then
  begin
    PkgName := N.Str;
    if SysModules.TryGet(PkgName + '.' + Name, Sub) then
      Exit(ModuleObj(Sub));
  end
  else
    PkgName := '<unknown module name>';
  Msg := 'cannot import name ' + PythonReprStr(Name) + ' from ';
  if not Module.TryGetAttr('__file__', F) or (F.Kind <> mvStr) then
    raise NewImportError(Msg + PythonReprStr(PkgName) +
      ' (unknown location)', N.Str);
  if IsInitializing(Module) then
    Msg := Msg + 'partially initialized module ' + PythonReprStr(PkgName) +
      ' (most likely due to a circular import)'
  else
    Msg := Msg + PythonReprStr(PkgName);
  raise NewImportError(Msg + ' (' + F.Str + ')', N.Str, F.Str);
end;

function ImportModule(const Name: string; const Package: string): IModule;
var
  Level: Integer;
begin
  Level := 0;
  if Copy(Name, 1, 1) = '.' then
  begin
    if Package = '' then
      raise EPyTypeError.Create('the ''package'' argument is required to ' +
        'perform a relative import for ' + PythonReprStr(Name));
    { one level for each dot }
    while (Level < Length(Name)) and (Name[Level + 1] = '.') do
      Inc(Level);
  end;
  Result := GcdImport(Copy(Name, Level + 1, MaxInt), Package, Level);
end;

procedure InvalidateCaches;
var
  I: Integer;
begin
  for I := 0 to High(SysMetaPath) do
    SysMetaPath[I].InvalidateCaches;
end;

procedure EndReloading(const Name: string);
var
  I, J: Integer;
begin
  for I := 0 to High(Reloading) do
    { found, so close the gap }
    if Reloading[I].Name = Name then
    begin
      for J := I + 1 to High(Reloading) do
        Reloading[J - 1] := Reloading[J];
      SetLength(Reloading, Length(Reloading) - 1);
      Exit;
    end;
end;

function ReloadModule(const Module: IModule): IModule;
var
  Name, Parent: string;
  Spec: IModuleSpec;
  ParentModule: IModule;
  Path: ISearchPath;
  I: Integer;
  V: TModuleValue;
begin
  if Module <> nil then
    Spec := Module.Spec;
  if Spec <> nil then
    { the name that the finders know }
    Name := Spec.Name
  else
  begin
    if (Module = nil) or not Module.TryGetAttr('__name__', V) then
      raise EPyTypeError.Create('reload() argument must be a module');
    Name := V.Str;
  end;
  { a module that was taken out cannot be loaded again }
  if not SameObject(SysModules.Get(Name), Module) then
    raise NewImportError('module ' + Name + ' not in sys.modules', Name);
  { it is being loaded already, so do not start again }
  for I := 0 to High(Reloading) do
    if Reloading[I].Name = Name then
      Exit(Reloading[I].Module);
  SetLength(Reloading, Length(Reloading) + 1);
  Reloading[High(Reloading)].Name := Name;
  Reloading[High(Reloading)].Module := Module;
  try
    Parent := ParentName(Name);
    if Parent <> '' then
    begin
      if not SysModules.TryGet(Parent, ParentModule) then
        raise NewImportError('parent ' + PythonReprStr(Parent) +
          ' not in sys.modules', Parent);
      { raises an error when the parent is no package }
      ParentModule.GetAttr('__path__');
      Path := ParentModule.Path;
    end;
    Spec := SearchSpec(Name, Path, Module);
    Module.SetAttr('__spec__', ModuleObj(Spec));
    if Spec = nil then
      raise NewModuleNotFound('spec not found for the module ' +
        PythonReprStr(Name), Name);
    ExecSpec(Spec, Module);
    { The module may have replaced itself in sys.modules! }
    if not SysModules.TryGet(Name, Result) then
      raise EPyKeyError.Create(PythonReprStr(Name));
  finally
    { after an error it can be tried again }
    EndReloading(Name);
  end;
end;

{ ---- importlib.util ---- }

function ResolveName(const Name, Package: string): string;
var
  Level: Integer;
begin
  { no dot: the name is complete }
  if Copy(Name, 1, 1) <> '.' then
    Exit(Name);
  if Package = '' then
    raise EPyImportError.Create('no package specified for ' +
      PythonReprStr(Name) + ' (required for relative module names)');
  Level := 0;
  while (Level < Length(Name)) and (Name[Level + 1] = '.') do
    Inc(Level);
  Result := ResolveLevel(Copy(Name, Level + 1, MaxInt), Package, Level);
end;

function FindSpec(const Name, Package: string): IModuleSpec;
var
  Fullname, Parent: string;
  Module, ParentModule: IModule;
  Path: ISearchPath;
  V: TModuleValue;
begin
  Fullname := ResolveName(Name, Package);
  { it is loaded, so take its own spec }
  if SysModules.TryGet(Fullname, Module) then
  begin
    if Module = nil then
      Exit(nil);
    if not Module.TryGetAttr('__spec__', V) then
      raise EPyValueError.Create(Name + '.__spec__ is not set');
    if not Supports(V.Obj, IModuleSpec, Result) then
      raise EPyValueError.Create(Name + '.__spec__ is None');
    Exit;
  end;
  Parent := ParentName(Fullname);
  if Parent <> '' then
  begin
    { the parent tells where to look, so it must be imported }
    ParentModule := GcdImport(Parent, '', 0);
    if not ParentModule.HasAttr('__path__') then
      raise NewModuleNotFound('__path__ attribute not found on ' +
        PythonReprStr(Parent) + ' while trying to find ' +
        PythonReprStr(Fullname), Fullname);
    Path := ParentModule.Path;
  end;
  Result := SearchSpec(Fullname, Path, nil);
end;

{ This function is used by PyImport_ExecCodeModuleObject(). }
procedure FixUpModule(const Module: IModule; const Name, Pathname: string;
  const CPathname: string);
var
  Loader: ILoader;
  Spec: IModuleSpec;
begin
  Loader := Module.Loader;
  Spec := Module.Spec;
  if Loader = nil then
  begin
    if Spec <> nil then
      Loader := Spec.Loader
    { equal names mean that there is no source file }
    else if Pathname = CPathname then
      Loader := TSourcelessFileLoader.Create(Name, Pathname)
    else
      Loader := TSourceFileLoader.Create(Name, Pathname);
  end;
  if Spec = nil then
  begin
    Spec := SpecFromFileLocation(Name, Pathname, Loader);
    if CPathname <> '' then
      Spec.Cached := PathAbspath(CPathname);
  end;
  Module.SetAttr('__spec__', ModuleObj(Spec));
  Module.SetAttr('__loader__', ModuleObj(Loader));
  Module.SetAttr('__file__', ModuleStr(Pathname));
  if CPathname = '' then
    Module.SetAttr('__cached__', ModuleNone)
  else
    Module.SetAttr('__cached__', ModuleStr(CPathname));
end;

{ ---- the start ---- }

procedure AddStandardPathHook(const Hook: IPathHook);
{ the newest hook is asked first }
begin
  Insert(Hook, StandardHooks, 0);
  Insert(Hook, SysPathHooks, 0);
end;

procedure ResetImportSystem;
begin
  SysMetaPath := nil;
  SetLength(SysMetaPath, 3);
  { the three finders of CPython, in its order }
  SysMetaPath[0] := BuiltinImporter;
  SysMetaPath[1] := FrozenImporter;
  SysMetaPath[2] := PathFinder;
  SysPathHooks := Copy(StandardHooks);
  SetLength(SysPathHooks, Length(StandardHooks) + 1);
  { the hook for folders comes last }
  SysPathHooks[High(SysPathHooks)] :=
    TFileFinderHook.Create(SupportedFileLoaders);
end;

procedure FinalizeModules;
var
  Living: array of IModule;
  I: Integer;
begin
  Living := nil;
  EnterCriticalSection(StateGuard);
  try
    { hold all of them, so that none dies while others are emptied }
    SetLength(Living, AllModules.Count);
    for I := 0 to High(Living) do
      Living[I] := TModule(AllModules[I]);
  finally
    LeaveCriticalSection(StateGuard);
  end;
  for I := 0 to High(Living) do
    { modules point to each other, so counting alone would not free them }
    Living[I].Clear;
  SysModules.Clear;
end;

procedure SetUp;
begin
  InitCriticalSection(LockGuard);
  InitCriticalSection(ImportLock);
  InitCriticalSection(StateGuard);
  {$IFDEF WINDOWS}
  { the rules for paths of Windows }
  PathLib := NtPathLib;
  {$ENDIF}
  AllModules := TFPList.Create;
  SysModules := TSysModules.Create;
  SysPathImporterCache := TPathImporterCache.Create;
  AddString(SourceSuffixes, '.py');
  {$IFDEF WINDOWS}
  AddString(SourceSuffixes, '.pyw');
  AddString(ExtensionSuffixes, {$IFDEF CPU64}'.cp312-win_amd64.pyd'
    {$ELSE}'.cp312-win32.pyd'{$ENDIF});
  AddString(ExtensionSuffixes, '.pyd');
  {$ELSE}
  AddString(ExtensionSuffixes, '.cpython-312-' +
    {$IFDEF CPUAARCH64}'aarch64'{$ELSE}
    {$IFDEF CPU64}'x86_64'{$ELSE}'i386'{$ENDIF}{$ENDIF} + '-linux-gnu.so');
  AddString(ExtensionSuffixes, '.abi3.so');
  AddString(ExtensionSuffixes, '.so');
  {$ENDIF}
  AddString(BytecodeSuffixes, '.pyc');
  { the unit keeps an interface to each, so that none is freed too early }
  BuiltinImporter := TBuiltinImporter.Create;
  KeepBuiltin := BuiltinImporter as IMetaPathFinder;
  FrozenImporter := TFrozenImporter.Create;
  KeepFrozen := FrozenImporter as IMetaPathFinder;
  PathFinder := TPathFinder.Create;
  KeepPath := PathFinder as IMetaPathFinder;
  ResetImportSystem;
end;

procedure TearDown;
begin
  { first the modules, as they still use the rest }
  FinalizeModules;
  SysPathImporterCache.Clear;
  SysMetaPath := nil;
  SysPathHooks := nil;
  StandardHooks := nil;
  KeepBuiltin := nil;
  KeepFrozen := nil;
  KeepPath := nil;
  {$IFDEF WINDOWS}
  FreeAndNil(PathLib);
  {$ENDIF}
  FreeAndNil(AllModules);
  FreeAndNil(SysModules);
  FreeAndNil(SysPathImporterCache);
  DoneCriticalSection(LockGuard);
  DoneCriticalSection(ImportLock);
  DoneCriticalSection(StateGuard);
end;

initialization
  SetUp;

finalization
  TearDown;

end.
