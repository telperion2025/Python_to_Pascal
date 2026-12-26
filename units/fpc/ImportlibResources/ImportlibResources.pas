unit ImportlibResources;

{ ImportlibResources - Pascal port of CPython 3.12's importlib.resources,
  Lib/importlib/resources/: reads data files that come with a package.

  Translated from CPython 3.12.13 in source order: abc.py (ResourceReader,
  TraversalError, Traversable, TraversableResources), _itertools.py (only),
  readers.py (FileReader, ZipReader, MultiplexedPath, NamespaceReader),
  _adapters.py (SpecLoaderAdapter, TraversableResourcesLoader,
  CompatibilityFiles with SpecPath, ChildPath and OrphanPath, wrap_spec),
  _common.py (files, get_resource_reader, resolve, from_package, as_file
  with _tempfile, _temp_file, _is_present_dir, _temp_dir and
  _write_contents) and _legacy.py (normalize_path, open_binary,
  read_binary, open_text, read_text, contents, is_resource, path). The
  get_resource_reader methods of the loaders of importlib and zipimport
  (FileLoader, NamespaceLoader, zipimporter) are LoaderResourceReader. Of
  Lib/zipfile/_path/__init__.py, what a Traversable needs of zipfile.Path
  and of CompleteDirs/FastLookup is TZipPath and TZipRoot (the zipfile
  unit has no zipfile.Path).

  Adaptations:
  - A Traversable is the interface ITraversable, a resource reader
    IResourceReader, and one that has files() ITraversableResources. A
    loader of a program has get_resource_reader when its class implements
    IResourceLoader. pathlib.Path as a Traversable is TFilePath (it also
    implements IPathTraversable, which gives its TPath).
  - open() returns a TStream that the caller frees: the bytes for 'rb',
    and for 'r' the text that io.TextIOWrapper reads, as UTF-8, with
    universal newlines. Only reading is possible: pathlib.Path and
    zipfile.Path refuse other modes with ValueError. Without an encoding,
    and with 'locale', text is UTF-8 (the encoding of a UTF-8 locale).
  - files() and the functions of _legacy take the name of a package (or,
    for files, a module); files() without an anchor, which looks at the
    stack of its caller, and the old keyword package= are not there.
  - as_file() and path() return an IResourcePath; releasing it is the end
    of the with block, which removes a temporary copy.
  - CompatibilityFiles.SpecPath.open() asks the reader for the resource
    None; here that is the empty name.
  - Traversable.joinpath() of names that have no parts (PurePosixPath
    parts of '') returns itself, where CPython lets StopIteration out.
  - simple.py (SimpleReader, ResourceContainer, ResourceHandle,
    TraversableReader) is not ported: in CPython 3.12.13 ResourceContainer
    has no name, so TraversableReader.files() raises TypeError "Can't
    instantiate abstract class ResourceContainer".
  - Errors of pathlib are those of the PathLib unit (EPathLibOSError);
    errors of zipfile those of ZipFileX. }

{$mode objfpc}{$H+}
{$modeswitch arrayoperators}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, Importlib, PathLib;

type
  { importlib.resources.abc.TraversalError }
  ETraversalError = class(EPyError)
    function PyName: string; override;
  end;

  ITraversable = interface;
  TTraversableArray = array of ITraversable;

  { importlib.resources.abc.Traversable }
  ITraversable = interface
    ['{8B0C64A1-3E57-4C1F-A9A5-2D6C0C7E1A01}']
    function IterDir: TTraversableArray;
    function ReadBytes: TByteArray;
    function ReadText(const Encoding: string = ''): string;
    function IsDir: Boolean;
    function IsFile: Boolean;
    { joinpath(*descendants); / is JoinPath([Child]) }
    function JoinPath(const Descendants: array of string): ITraversable;
    { open(mode, encoding=, errors=): see the header }
    function Open(const Mode: string = 'r'; const Encoding: string = '';
      const Errors: string = ''): TStream;
    function GetName: string;
    { str() and repr() }
    function Str: string;
    function Repr: string;
    { type(self).__name__ }
    function TypeName: string;
    property Name: string read GetName;
  end;

  { a Traversable that is a pathlib.Path }
  IPathTraversable = interface
    ['{8B0C64A1-3E57-4C1F-A9A5-2D6C0C7E1A02}']
    function Path: TPath;
  end;

  { importlib.resources.abc.ResourceReader }
  IResourceReader = interface
    ['{8B0C64A1-3E57-4C1F-A9A5-2D6C0C7E1A03}']
    function OpenResource(const Resource: string): TStream;
    function ResourcePath(const Resource: string): string;
    function IsResource(const Path: string): Boolean;
    function Contents: TStringArray;
    function TypeName: string;
  end;

  { importlib.resources.abc.TraversableResources }
  ITraversableResources = interface(IResourceReader)
    ['{8B0C64A1-3E57-4C1F-A9A5-2D6C0C7E1A04}']
    function Files: ITraversable;
  end;

  { a loader with get_resource_reader(name); nil is None }
  IResourceLoader = interface
    ['{8B0C64A1-3E57-4C1F-A9A5-2D6C0C7E1A05}']
    function GetResourceReader(const Name: string): IResourceReader;
  end;

  { the path that as_file() gives; releasing it ends the with block }
  IResourcePath = interface
    ['{8B0C64A1-3E57-4C1F-A9A5-2D6C0C7E1A06}']
    function Path: TPath;
  end;

  { the methods of Traversable that have a body }
  TTraversable = class(TInterfacedObject, ITraversable)
  public
    function IterDir: TTraversableArray; virtual; abstract;
    function ReadBytes: TByteArray; virtual;
    function ReadText(const Encoding: string = ''): string; virtual;
    function IsDir: Boolean; virtual; abstract;
    function IsFile: Boolean; virtual; abstract;
    function JoinPath(const Descendants: array of string): ITraversable;
      virtual;
    function Open(const Mode: string = 'r'; const Encoding: string = '';
      const Errors: string = ''): TStream; virtual; abstract;
    function GetName: string; virtual; abstract;
    function Str: string; virtual;
    function Repr: string; virtual;
    { the qualified name of the class }
    function QualName: string; virtual;
    function TypeName: string; virtual;
  end;

  { the methods of ResourceReader and TraversableResources }
  TResourceReader = class(TInterfacedObject, IResourceReader)
  public
    function OpenResource(const Resource: string): TStream; virtual;
    function ResourcePath(const Resource: string): string; virtual;
    function IsResource(const Path: string): Boolean; virtual;
    function Contents: TStringArray; virtual;
    function TypeName: string; virtual;
  end;

  TTraversableResources = class(TResourceReader, ITraversableResources)
  public
    function Files: ITraversable; virtual; abstract;
    function OpenResource(const Resource: string): TStream; override;
    function ResourcePath(const Resource: string): string; override;
    function IsResource(const Path: string): Boolean; override;
    function Contents: TStringArray; override;
  end;

  { pathlib.Path as a Traversable }
  TFilePath = class(TTraversable, IPathTraversable)
  private
    FPath: TPath;
  public
    constructor Create(const APath: TPath);
    function Path: TPath;
    function IterDir: TTraversableArray; override;
    function ReadBytes: TByteArray; override;
    function ReadText(const Encoding: string = ''): string; override;
    function IsDir: Boolean; override;
    function IsFile: Boolean; override;
    function JoinPath(const Descendants: array of string): ITraversable;
      override;
    function Open(const Mode: string = 'r'; const Encoding: string = '';
      const Errors: string = ''): TStream; override;
    function GetName: string; override;
    function Str: string; override;
    function Repr: string; override;
    function TypeName: string; override;
  end;

  { zipfile._path.FastLookup: the names of an archive with the
    directories they imply }
  TZipRoot = class(TInterfacedObject)
  private
    FFilename: string;
    FZip: TObject;
    FNames: TStringArray;
    FLookup: TStringList;
  public
    constructor Create(const AFilename: string);
    destructor Destroy; override;
    function NameList: TStringArray;
    function Contains(const Name: string): Boolean;
    function ResolveDir(const Name: string): string;
    function Read(const Name: string): TByteArray;
    property Filename: string read FFilename;
  end;

  { zipfile.Path, as far as a Traversable needs it }
  TZipPath = class(TTraversable)
  private
    FRoot: TZipRoot;
    FRootRef: IUnknown;
    FAt: string;
    function Next(const AAt: string): TZipPath;
    function IsChild(Path: TZipPath): Boolean;
  public
    constructor Create(ARoot: TZipRoot; const AAt: string = '');
    function Exists: Boolean;
    function IterDir: TTraversableArray; override;
    function IsDir: Boolean; override;
    function IsFile: Boolean; override;
    function JoinPath(const Descendants: array of string): ITraversable;
      override;
    function Open(const Mode: string = 'r'; const Encoding: string = '';
      const Errors: string = ''): TStream; override;
    function GetName: string; override;
    function Str: string; override;
    function Repr: string; override;
    function TypeName: string; override;
    property At: string read FAt;
    property Root: TZipRoot read FRoot;
  end;

  TFileReader = class(TTraversableResources)
  private
    FPath: TPath;
  public
    constructor Create(Loader: TFileLoader);
    function ResourcePath(const Resource: string): string; override;
    function Files: ITraversable; override;
    function TypeName: string; override;
  end;

  TZipReader = class(TTraversableResources)
  private
    FPrefix, FArchive: string;
  public
    constructor Create(Loader: TObject; const Module: string);
    function OpenResource(const Resource: string): TStream; override;
    { Workaround for `zipfile.Path.is_file` returning true for non-existent
      paths. }
    function IsResource(const Path: string): Boolean; override;
    function Files: ITraversable; override;
    function TypeName: string; override;
    property Prefix: string read FPrefix;
    property Archive: string read FArchive;
  end;

  { Given a series of Traversable objects, implement a merged version of
    the interface across all objects. Useful for namespace packages which
    may be multihomed at a single name. }
  TMultiplexedPath = class(TTraversable)
  private
    FPaths: array of TPath;
    class function Follow(const Children: TTraversableArray): ITraversable;
  public
    constructor Create(const Paths: array of string);
    function IterDir: TTraversableArray; override;
    function ReadBytes: TByteArray; override;
    function ReadText(const Encoding: string = ''): string; override;
    function IsDir: Boolean; override;
    function IsFile: Boolean; override;
    function JoinPath(const Descendants: array of string): ITraversable;
      override;
    function Open(const Mode: string = 'r'; const Encoding: string = '';
      const Errors: string = ''): TStream; override;
    function GetName: string; override;
    function Repr: string; override;
    function TypeName: string; override;
  end;

  TNamespaceReader = class(TTraversableResources)
  private
    FPath: ITraversable;
  public
    constructor Create(const NamespacePath: ISearchPath);
    function ResourcePath(const Resource: string): string; override;
    function Files: ITraversable; override;
    function TypeName: string; override;
  end;

  { Adapter for an existing or non-existent resource reader to provide a
    compatibility .files(). }
  TCompatibilityFiles = class(TInterfacedObject, IResourceReader,
    ITraversableResources)
  private
    FSpec: IModuleSpec;
    function Reader: IResourceReader;
    function Delegate(const Attr: string): IResourceReader;
  public
    constructor Create(const ASpec: IModuleSpec);
    { _native: the reader if it has files(), else this }
    function Native: ITraversableResources;
    function OpenResource(const Resource: string): TStream;
    function ResourcePath(const Resource: string): string;
    function IsResource(const Path: string): Boolean;
    function Contents: TStringArray;
    function Files: ITraversable;
    function TypeName: string;
  end;

  { Path tied to a module spec. Can be read and exposes the resource reader
    children. }
  TSpecPath = class(TTraversable)
  private
    FSpec: IModuleSpec;
    FReader: IResourceReader;
  public
    constructor Create(const ASpec: IModuleSpec;
      const AReader: IResourceReader);
    function IterDir: TTraversableArray; override;
    function IsFile: Boolean; override;
    function IsDir: Boolean; override;
    function JoinPath(const Descendants: array of string): ITraversable;
      override;
    function GetName: string; override;
    function Open(const Mode: string = 'r'; const Encoding: string = '';
      const Errors: string = ''): TStream; override;
    function QualName: string; override;
  end;

  { Path tied to a resource reader child. Can be read but doesn't expose any
    meaningful children. }
  TChildPath = class(TTraversable)
  private
    FReader: IResourceReader;
    FName: string;
  public
    constructor Create(const AReader: IResourceReader; const AName: string);
    function IterDir: TTraversableArray; override;
    function IsFile: Boolean; override;
    function IsDir: Boolean; override;
    function JoinPath(const Descendants: array of string): ITraversable;
      override;
    function GetName: string; override;
    function Open(const Mode: string = 'r'; const Encoding: string = '';
      const Errors: string = ''): TStream; override;
    function QualName: string; override;
  end;

  { Orphan path, not tied to a module spec or resource reader. Can't be
    read and doesn't expose any meaningful children. }
  TOrphanPath = class(TTraversable)
  private
    FPath: TStringArray;
  public
    constructor Create(const PathParts: array of string);
    function IterDir: TTraversableArray; override;
    function IsFile: Boolean; override;
    function IsDir: Boolean; override;
    function JoinPath(const Descendants: array of string): ITraversable;
      override;
    function GetName: string; override;
    function Open(const Mode: string = 'r'; const Encoding: string = '';
      const Errors: string = ''): TStream; override;
    function QualName: string; override;
  end;

{ the get_resource_reader(Name) of a loader: False when it has none }
function LoaderResourceReader(const Loader: ILoader; const Name: string;
  out Reader: IResourceReader): Boolean;

{ _itertools.only of the names: the only one, Default without any;
  ValueError with two }
function Only(const Items: TStringArray; const Default: string = ''):
  string;

{ ---- _common ---- }

{ Get a Traversable resource for an anchor. }
function Files(const Anchor: string): ITraversable; overload;
function Files(const Anchor: IModule): ITraversable; overload;
{ Return the package's loader if it's a ResourceReader; nil for None }
function GetResourceReader(const Package: IModule): IResourceReader;
function Resolve(const Cand: string): IModule;
{ Return a Traversable object for the given package. }
function FromPackage(const Package: IModule): ITraversable;
{ Given a Traversable object, return that object as a path on the local
  file system in a context manager. }
function AsFile(const Path: ITraversable): IResourcePath;

{ ---- _legacy ---- }

{ Normalize a path by ensuring it is a string. If the resulting string
  contains path separators, an exception is raised. }
function NormalizePath(const Path: string): string;
{ Return a file-like object opened for binary reading of the resource. }
function OpenBinary(const Package, Resource: string): TStream;
{ Return the binary contents of the resource. }
function ReadBinary(const Package, Resource: string): TByteArray;
{ Return a file-like object opened for text reading of the resource. }
function OpenText(const Package, Resource: string;
  const Encoding: string = 'utf-8'; const Errors: string = 'strict'):
  TStream;
{ Return the decoded string of the resource. }
function ReadText(const Package, Resource: string;
  const Encoding: string = 'utf-8'; const Errors: string = 'strict'):
  string;
{ Return an iterable of entries in `package`. }
function Contents(const Package: string): TStringArray;
{ True if `name` is a resource inside `package`. Directories are *not*
  resources. }
function IsResource(const Package, Name: string): Boolean;
{ A context manager providing a file path object to the resource. }
function Path(const Package, Resource: string): IResourcePath;

{ the text that io.TextIOWrapper reads from Data }
function DecodeText(const Data: TByteArray; const Encoding: string = '';
  const Errors: string = ''): string;

implementation

uses
  StringX, Codecs, OsPath, Tempfile, ZipFileX, ZipImport;

{ ---- helpers ---- }

function ETraversalError.PyName: string;
begin
  Result := 'TraversalError';
end;

var
  { made at the first use and freed at the end of the program }
  GHost: TPathLib = nil;
  GPosix: TPathLib = nil;

function HostOsPath: TPathLib;
begin
  if GHost = nil then
    {$IFDEF WINDOWS}
    GHost := NtPathLib;
    {$ELSE}
    GHost := PosixPathLib;
    {$ENDIF}
  Result := GHost;
end;

{ posixpath }
function PosixPath: TPathLib;
begin
  if GPosix = nil then
    GPosix := PosixPathLib;
  Result := GPosix;
end;

function StreamOf(const Data: TByteArray): TStream;
begin
  Result := TBytesStream.Create(TBytes(Data));
end;

function ReadAll(S: TStream): TByteArray;
begin
  Result := nil;
  try
    { all that is left from the present position }
    SetLength(Result, S.Size - S.Position);
    if Length(Result) > 0 then
      S.ReadBuffer(Result[0], Length(Result));
  finally
    { the stream is used up, so nobody needs it any more }
    S.Free;
  end;
end;

function TextStream(const Text: string): TStream;
begin
  Result := TStringStream.Create(Text);
end;

function DecodeText(const Data: TByteArray; const Encoding: string;
  const Errors: string): string;
var
  Enc, Err: string;
begin
  Enc := Encoding;
  { these stand for the default of Python }
  if (Enc = '') or (Enc = 'locale') then
    Enc := 'utf-8';
  Err := Errors;
  if Err = '' then
    Err := 'strict';
  Result := CodecDecodeBytes(Data, Enc, Err);
  { text reading turns all line ends into LF }
  Result := StringReplace(Result, #13#10, #10, [rfReplaceAll]);
  Result := StringReplace(Result, #13, #10, [rfReplaceAll]);
end;

{ the text of a stream for text reading, which frees it }
function TextOf(S: TStream): string;
var
  B: TByteArray;
begin
  B := ReadAll(S);
  Result := '';
  if Length(B) > 0 then
    { the bytes are UTF-8 already }
    SetString(Result, PChar(@B[0]), Length(B));
end;

function PosixParts(const S: string): TStringArray;
begin
  Result := PurePathParts(PurePosixPath(S));
end;

{ posixpath.join }
function PosixJoin(const A: string; const B: array of string): string;
var
  Parts: TStringArray;
  I: Integer;
begin
  Parts := nil;
  SetLength(Parts, Length(B) + 1);
  { the first part, then all others }
  Parts[0] := A;
  for I := 0 to High(B) do
    Parts[I + 1] := B[I];
  Result := PosixPath.Join(Parts);
end;

function JoinNames(const A: array of string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + A[I];
  end;
end;

{ ---- abc ---- }

function TTraversable.ReadBytes: TByteArray;
begin
  Result := ReadAll(Open('rb'));
end;

function TTraversable.ReadText(const Encoding: string): string;
begin
  Result := TextOf(Open('r', Encoding));
end;

function TTraversable.JoinPath(const Descendants: array of string):
  ITraversable;
var
  Names, Rest, Listed: TStringArray;
  I, J: Integer;
  Target: string;
  Children: TTraversableArray;
  Match: ITraversable;
begin
  if Length(Descendants) = 0 then
    { nothing to add, so it is this very object }
    Exit(Self);
  Names := nil;
  for I := 0 to High(Descendants) do
    { a name can have slashes, so cut it into its parts }
    Names := Names + PosixParts(Descendants[I]);
  if Length(Names) = 0 then
    Exit(Self);
  { look for the first part here, the rest is work for the child }
  Target := Names[0];
  Rest := Copy(Names, 1, MaxInt);
  Match := nil;
  Children := IterDir;
  for J := 0 to High(Children) do
    if Children[J].Name = Target then
    begin
      Match := Children[J];
      Break;
    end;
  { the message shows what was looked for and what was left }
  if Match = nil then
  begin
    Listed := nil;
    for I := 0 to High(Rest) do
      Listed := Listed + [PythonReprStr(Rest[I])];
    raise ETraversalError.Create('(''Target not found during traversal.'', ' +
      PythonReprStr(Target) + ', [' + JoinNames(Listed) + '])');
  end;
  Result := Match.JoinPath(Rest);
end;

function TTraversable.Str: string;
begin
  Result := Repr;
end;

function TTraversable.Repr: string;
begin
  { Python shows the address of the object }
  Result := '<' + QualName + ' object at 0x' +
    LowerCase(IntToHex(PtrUInt(Self), 12)) + '>';
end;

function TTraversable.QualName: string;
begin
  Result := Copy(ClassName, 2, MaxInt);
end;

function TTraversable.TypeName: string;
var
  Q: string;
  I: Integer;
begin
  { the last part of the full name }
  Q := QualName;
  I := Length(Q);
  while (I > 0) and (Q[I] <> '.') do
    Dec(I);
  Result := Copy(Q, I + 1, MaxInt);
end;

{ ResourceReader: these raise FileNotFoundError, so that a call of the
  abstract method still does the right thing }

function TResourceReader.OpenResource(const Resource: string): TStream;
begin
  Result := nil;
  { the text is empty in Python too }
  raise EPyFileNotFoundError.Create('');
end;

function TResourceReader.ResourcePath(const Resource: string): string;
begin
  Result := '';
  raise EPyFileNotFoundError.Create('');
end;

function TResourceReader.IsResource(const Path: string): Boolean;
begin
  Result := False;
  raise EPyFileNotFoundError.Create('');
end;

function TResourceReader.Contents: TStringArray;
begin
  Result := nil;
  raise EPyFileNotFoundError.Create('');
end;

function TResourceReader.TypeName: string;
begin
  Result := Copy(ClassName, 2, MaxInt);
end;

function TTraversableResources.OpenResource(const Resource: string):
  TStream;
{ here all goes through Files, which a class below must give }
begin
  Result := Files.JoinPath([Resource]).Open('rb');
end;

function TTraversableResources.ResourcePath(const Resource: string): string;
begin
  Result := '';
  { there is no real file in general }
  raise EPyFileNotFoundError.Create(Resource);
end;

function TTraversableResources.IsResource(const Path: string): Boolean;
begin
  Result := Files.JoinPath([Path]).IsFile;
end;

function TTraversableResources.Contents: TStringArray;
var
  Items: TTraversableArray;
  I: Integer;
begin
  Items := Files.IterDir;
  Result := nil;
  SetLength(Result, Length(Items));
  for I := 0 to High(Items) do
    Result[I] := Items[I].Name;
end;

{ ---- pathlib.Path ---- }

constructor TFilePath.Create(const APath: TPath);
begin
  inherited Create;
  FPath := APath;
end;

function TFilePath.Path: TPath;
begin
  Result := FPath;
end;

function TFilePath.IterDir: TTraversableArray;
var
  Items: TPathArray;
  I: Integer;
begin
  Items := PathIterDir(FPath);
  Result := nil;
  SetLength(Result, Length(Items));
  for I := 0 to High(Items) do
    { each child gets the same wrapping }
    Result[I] := TFilePath.Create(Items[I]);
end;

function TFilePath.ReadBytes: TByteArray;
begin
  Result := PathReadBytes(FPath);
end;

function TFilePath.ReadText(const Encoding: string): string;
begin
  Result := DecodeText(PathReadBytes(FPath), Encoding);
end;

function TFilePath.IsDir: Boolean;
begin
  Result := PathIsDir(FPath);
end;

function TFilePath.IsFile: Boolean;
begin
  Result := PathIsFile(FPath);
end;

function TFilePath.JoinPath(const Descendants: array of string):
  ITraversable;
var
  P: TPath;
  I: Integer;
begin
  P := FPath;
  for I := 0 to High(Descendants) do
    P := PathLib.PathJoin(P, Descendants[I]);
  Result := TFilePath.Create(P);
end;

function TFilePath.Open(const Mode, Encoding, Errors: string): TStream;
begin
  { the order of the letters does not matter }
  case Mode of
    'rb', 'br':
      Result := StreamOf(PathReadBytes(FPath));
    'r', 'rt', 'tr':
      Result := TextStream(DecodeText(PathReadBytes(FPath), Encoding,
        Errors));
  else
    raise EPyValueError.Create('invalid mode: ' + PythonReprStr(Mode));
  end;
end;

function TFilePath.GetName: string;
begin
  { only the last part of the path }
  Result := PurePathName(FPath.Pure);
end;

function TFilePath.Str: string;
begin
  Result := PathStr(FPath);
end;

function TFilePath.Repr: string;
begin
  Result := PathRepr(FPath);
end;

function TFilePath.TypeName: string;
begin
  Result := PurePathClassName(FPath.Pure);
end;

{ ---- zipfile._path ---- }

function RStripSlash(const S: string): string;
begin
  Result := S;
  while (Result <> '') and (Result[Length(Result)] = '/') do
    Delete(Result, Length(Result), 1);
end;

{ _ancestry without the path itself: _parents }
function Parents(const Path: string): TStringArray;
var
  P: string;
  First: Boolean;
begin
  Result := nil;
  P := Path;
  while (P <> '') and (P[Length(P)] = '/') do
    Delete(P, Length(P), 1);
  First := True;
  { go up until nothing is left }
  while RStripSlash(P) <> '' do
  begin
    { the path itself does not count }
    if not First then
      Result := Result + [P];
    First := False;
    P := PosixPath.Split(P).Head;
  end;
end;

constructor TZipRoot.Create(const AFilename: string);
var
  Names, Implied: TStringArray;
  I, J: Integer;
  Dir: string;
  Seen: TStringList;
begin
  inherited Create;
  FFilename := AFilename;
  FZip := TZipFile.Create(AFilename, 'r');
  TZipFile(FZip).NameList(Names);
  { a sorted list, since archives can have many names }
  Seen := TStringList.Create;
  try
    Seen.Sorted := True;
    Seen.Duplicates := dupIgnore;
    Seen.CaseSensitive := True;
    for I := 0 to High(Names) do
      Seen.Add(Names[I]);
    { CompleteDirs._implied_dirs }
    Implied := nil;
    { an archive need not list its folders, so add what is missing }
    for I := 0 to High(Names) do
      for Dir in Parents(Names[I]) do
        if Seen.IndexOf(Dir + '/') < 0 then
        begin
          Seen.Add(Dir + '/');
          Implied := Implied + [Dir + '/'];
        end;
  finally
    Seen.Free;
  end;
  { real names first, as in Python }
  FNames := Names + Implied;
  FLookup := TStringList.Create;
  FLookup.Sorted := True;
  FLookup.Duplicates := dupIgnore;
  FLookup.CaseSensitive := True;
  for J := 0 to High(FNames) do
    FLookup.Add(FNames[J]);
end;

destructor TZipRoot.Destroy;
begin
  FZip.Free;
  FLookup.Free;
  inherited Destroy;
end;

function TZipRoot.NameList: TStringArray;
begin
  Result := FNames;
end;

function TZipRoot.Contains(const Name: string): Boolean;
begin
  Result := FLookup.IndexOf(Name) >= 0;
end;

{ If the name represents a directory, return that name as a directory (with
  the trailing slash). }
function TZipRoot.ResolveDir(const Name: string): string;
begin
  { only the form with the slash is there }
  if not Contains(Name) and Contains(Name + '/') then
    Result := Name + '/'
  else
    Result := Name;
end;

function TZipRoot.Read(const Name: string): TByteArray;
begin
  Result := TZipFile(FZip).Read(Name);
end;

constructor TZipPath.Create(ARoot: TZipRoot; const AAt: string);
begin
  inherited Create;
  FRoot := ARoot;
  { the reference keeps the root alive as long as a path to it lives }
  FRootRef := ARoot;
  FAt := AAt;
end;

function TZipPath.Next(const AAt: string): TZipPath;
begin
  Result := TZipPath.Create(FRoot, AAt);
end;

function TZipPath.IsChild(Path: TZipPath): Boolean;
begin
  { a child is a name whose folder is this one }
  Result := PosixPath.DirName(RStripSlash(Path.FAt)) = RStripSlash(FAt);
end;

function TZipPath.Exists: Boolean;
begin
  Result := FRoot.Contains(FAt);
end;

function TZipPath.IterDir: TTraversableArray;
var
  Names: TStringArray;
  I: Integer;
  Sub: TZipPath;
  Keep: ITraversable;
begin
  { a file has no children }
  if not IsDir then
    raise EPyValueError.Create('Can''t listdir a file');
  Result := nil;
  Names := FRoot.NameList;
  for I := 0 to High(Names) do
  begin
    Sub := Next(Names[I]);
    { hold it, or it would be lost if it is no child }
    Keep := Sub;
    if IsChild(Sub) then
      Result := Result + [Keep];
  end;
end;

function TZipPath.IsDir: Boolean;
begin
  { the root has an empty name, folders end with a slash }
  Result := (FAt = '') or (FAt[Length(FAt)] = '/');
end;

function TZipPath.IsFile: Boolean;
begin
  Result := Exists and not IsDir;
end;

function TZipPath.JoinPath(const Descendants: array of string):
  ITraversable;
begin
  Result := Next(FRoot.ResolveDir(PosixJoin(FAt, Descendants)));
end;

{ Open this entry as text or binary following the semantics of
  pathlib.Path.open() }
function TZipPath.Open(const Mode, Encoding, Errors: string): TStream;
var
  ZipMode: Char;
  Data: TByteArray;
begin
  if IsDir then
    raise EPyIsADirectoryError.Create(Str);
  { without a mode it is reading }
  ZipMode := (Mode + 'r')[1];
  if (ZipMode = 'r') and not Exists then
    raise EPyFileNotFoundError.Create(Str);
  if ZipMode <> 'r' then
    raise EPyValueError.Create('open() requires mode "r"');
  Data := FRoot.Read(FAt);
  { bytes: no encoding is allowed then }
  if Pos('b', Mode) > 0 then
  begin
    if (Encoding <> '') or (Errors <> '') then
      raise EPyValueError.Create(
        'encoding args invalid for binary operation');
    Exit(StreamOf(Data));
  end;
  Result := TextStream(DecodeText(Data, Encoding, Errors));
end;

function TZipPath.GetName: string;
begin
  { the root is named after the archive }
  if FAt <> '' then
    Result := PurePathName(PurePosixPath(FAt))
  else
    Result := PurePathName(PurePosixPath(FRoot.Filename));
end;

function TZipPath.Str: string;
begin
  Result := PosixJoin(FRoot.Filename, [FAt]);
end;

function TZipPath.Repr: string;
begin
  Result := 'Path(' + PythonReprStr(FRoot.Filename) + ', ' +
    PythonReprStr(FAt) + ')';
end;

function TZipPath.TypeName: string;
begin
  Result := 'Path';
end;

{ ---- _itertools ---- }

function Only(const Items: TStringArray; const Default: string): string;
begin
  if Length(Items) = 0 then
    Exit(Default);
  if Length(Items) > 1 then
    raise EPyValueError.Create('Expected exactly one item in iterable, ' +
      'but got ' + PythonReprStr(Items[0]) + ', ' +
      PythonReprStr(Items[1]) + ', and perhaps more.');
  Result := Items[0];
end;

{ ---- readers ---- }

constructor TFileReader.Create(Loader: TFileLoader);
begin
  inherited Create;
  { the resources lie next to the file of the module }
  FPath := PathFromPure(PurePathParent(PathCreate(Loader.Path).Pure));
end;

{ Return the file system path to prevent `resources.path()` from creating a
  temporary copy. }
function TFileReader.ResourcePath(const Resource: string): string;
begin
  Result := PathStr(PathLib.PathJoin(FPath, Resource));
end;

function TFileReader.Files: ITraversable;
begin
  Result := TFilePath.Create(FPath);
end;

function TFileReader.TypeName: string;
begin
  Result := 'FileReader';
end;

constructor TZipReader.Create(Loader: TObject; const Module: string);
var
  Z: TZipImporter;
  Name: string;
begin
  inherited Create;
  Z := Loader as TZipImporter;
  { Windows archives can have the other slash }
  FPrefix := StringReplace(Z.Prefix, '\', '/', [rfReplaceAll]);
  { a package has its own folder in the archive }
  if Z.IsPackage(Module) then
  begin
    Name := Module;
    if Pos('.', Name) > 0 then
      Name := Copy(Name, LastDelimiter('.', Name) + 1, MaxInt);
    FPrefix := FPrefix + Name + '/';
  end;
  FArchive := Z.Archive;
end;

function TZipReader.OpenResource(const Resource: string): TStream;
begin
  try
    Result := inherited OpenResource(Resource);
  except
    { the missing name in the archive becomes a missing file }
    on E: EZipKeyError do
      raise EPyFileNotFoundError.Create(E.Message);
  end;
end;

function TZipReader.IsResource(const Path: string): Boolean;
var
  Target: ITraversable;
begin
  Target := Files.JoinPath([Path]);
  Result := Target.IsFile and (Target as TObject as TZipPath).Exists;
end;

function TZipReader.Files: ITraversable;
begin
  Result := TZipPath.Create(TZipRoot.Create(FArchive), FPrefix);
end;

function TZipReader.TypeName: string;
begin
  Result := 'ZipReader';
end;

constructor TMultiplexedPath.Create(const Paths: array of string);
var
  I, J: Integer;
  Dup: Boolean;
begin
  inherited Create;
  FPaths := nil;
  for I := 0 to High(Paths) do
  begin
    { remove_duplicates }
    Dup := False;
    { keep the first of equal paths }
    for J := 0 to I - 1 do
      if Paths[J] = Paths[I] then
        Dup := True;
    if not Dup then
      FPaths := FPaths + [PathCreate(Paths[I])];
  end;
  if Length(FPaths) = 0 then
    raise EPyFileNotFoundError.Create(
      'MultiplexedPath must contain at least one path');
  for I := 0 to High(FPaths) do
    if not PathIsDir(FPaths[I]) then
      raise EPyNotADirectoryError.Create(
        'MultiplexedPath only supports directories');
end;

function TMultiplexedPath.IterDir: TTraversableArray;
var
  Children, Group: TTraversableArray;
  Sub: TTraversableArray;
  I, J: Integer;
  T: ITraversable;
begin
  Children := nil;
  for I := 0 to High(FPaths) do
  begin
    { the wrapped path already knows how to list its children }
    T := TFilePath.Create(FPaths[I]);
    Sub := T.IterDir;
    Children := Children + Sub;
  end;
  { sorted(children, key=by_name), which is stable }
  for I := 1 to High(Children) do
  begin
    T := Children[I];
    J := I - 1;
    while (J >= 0) and (Children[J].Name > T.Name) do
    begin
      Children[J + 1] := Children[J];
      Dec(J);
    end;
    Children[J + 1] := T;
  end;
  { itertools.groupby(..., key=by_name) }
  Result := nil;
  I := 0;
  while I <= High(Children) do
  begin
    { the last child with the same name }
    J := I;
    while (J + 1 <= High(Children)) and
      (Children[J + 1].Name = Children[I].Name) do
      Inc(J);
    Group := Copy(Children, I, J - I + 1);
    { folders with the same name are joined into one }
    Result := Result + [Follow(Group)];
    I := J + 1;
  end;
end;

{ Construct a MultiplexedPath if needed. If children contains a sole
  element, return it. Otherwise, return a MultiplexedPath of the items.
  Unless one of the items is not a Directory, then return the first. }
class function TMultiplexedPath.Follow(const Children: TTraversableArray):
  ITraversable;
var
  Subdirs: TStringArray;
  I: Integer;
begin
  if Length(Children) = 1 then
    { the usual case }
    Exit(Children[0]);
  Subdirs := nil;
  for I := 0 to High(Children) do
    Subdirs := Subdirs + [Children[I].Str];
  try
    Result := TMultiplexedPath.Create(Subdirs);
  except
    on EPyNotADirectoryError do
      { at least one is a file, and the first one hides the others }
      Result := Children[0];
  end;
end;

function TMultiplexedPath.ReadBytes: TByteArray;
begin
  Result := nil;
  raise EPyFileNotFoundError.Create(Str + ' is not a file');
end;

function TMultiplexedPath.ReadText(const Encoding: string): string;
begin
  Result := '';
  raise EPyFileNotFoundError.Create(Str + ' is not a file');
end;

function TMultiplexedPath.IsDir: Boolean;
begin
  Result := True;
end;

function TMultiplexedPath.IsFile: Boolean;
begin
  Result := False;
end;

function TMultiplexedPath.JoinPath(const Descendants: array of string):
  ITraversable;
var
  First: ITraversable;
begin
  try
    Result := inherited JoinPath(Descendants);
  except
    on ETraversalError do
      { One of the paths did not resolve (a directory does not exist). Just
        return something that will not exist. }
    begin
      First := TFilePath.Create(FPaths[0]);
      Result := First.JoinPath(Descendants);
    end;
  end;
end;

function TMultiplexedPath.Open(const Mode, Encoding, Errors: string):
  TStream;
begin
  Result := nil;
  raise EPyFileNotFoundError.Create(Str + ' is not a file');
end;

function TMultiplexedPath.GetName: string;
begin
  Result := PurePathName(FPaths[0].Pure);
end;

function TMultiplexedPath.Repr: string;
var
  Items: TStringArray;
  I: Integer;
begin
  Items := nil;
  for I := 0 to High(FPaths) do
    Items := Items + ['''' + PathStr(FPaths[I]) + ''''];
  Result := 'MultiplexedPath(' + JoinNames(Items) + ')';
end;

function TMultiplexedPath.TypeName: string;
begin
  Result := 'MultiplexedPath';
end;

constructor TNamespaceReader.Create(const NamespacePath: ISearchPath);
begin
  inherited Create;
  { only the search path of a namespace package will do }
  if Pos('NamespacePath', NamespacePath.Repr) = 0 then
    raise EPyValueError.Create('Invalid path');
  FPath := TMultiplexedPath.Create(NamespacePath.Items);
end;

function TNamespaceReader.ResourcePath(const Resource: string): string;
begin
  Result := FPath.JoinPath([Resource]).Str;
end;

function TNamespaceReader.Files: ITraversable;
begin
  Result := FPath;
end;

function TNamespaceReader.TypeName: string;
begin
  Result := 'NamespaceReader';
end;

{ ---- the get_resource_reader of the loaders ---- }

function LoaderResourceReader(const Loader: ILoader; const Name: string;
  out Reader: IResourceReader): Boolean;
var
  RL: IResourceLoader;
  Obj: TObject;
  F: TFileLoader;
  E: EPyImportError;
begin
  Reader := nil;
  Result := True;
  if Loader = nil then
    Exit(False);
  { the loader brings its own reader }
  if Supports(Loader, IResourceLoader, RL) then
  begin
    Reader := RL.GetResourceReader(Name);
    Exit;
  end;
  Obj := Loader as TObject;
  if Obj is TZipImporter then
    { zipimporter: Return the ResourceReader for a module in a zip file. }
    Reader := TZipReader.Create(Obj, Name)
  else if Obj is TFileLoader then
  begin
    F := TFileLoader(Obj);
    { _check_name }
    if (Name <> '') and (Name <> F.Name) then
    begin
      { this loader knows one module only }
      E := EPyImportError.Create('loader for ' + F.Name +
        ' cannot handle ' + Name);
      E.ImportName := Name;
      raise E;
    end;
    Reader := TFileReader.Create(F);
  end
  else if Obj is TNamespaceLoader then
    Reader := TNamespaceReader.Create(TNamespaceLoader(Obj).Path)
  else
    Result := False;
end;

{ ---- _adapters ---- }

function IoWrapper(S: TStream; const Mode, Encoding, Errors: string):
  TStream;
begin
  if Mode = 'r' then
    Result := TextStream(DecodeText(ReadAll(S), Encoding, Errors))
  else if Mode = 'rb' then
    { the bytes can go on as they are }
    Result := S
  else
  begin
    { the stream would be lost with the error }
    S.Free;
    raise EPyValueError.Create('Invalid mode value ''' + Mode +
      ''', only ''r'' and ''rb'' are supported');
  end;
end;

function NoneAttribute(const Attr: string): EPyAttributeError;
begin
  Result := EPyAttributeError.Create('''NoneType'' object has no ' +
    'attribute ''' + Attr + '''');
end;

{ joinpath(self, other): one argument }
procedure CheckOneArgument(const Owner: string; Count: Integer);
begin
  if Count = 0 then
    raise EPyTypeError.Create(Owner + '.joinpath() missing 1 required ' +
      'positional argument: ''other''');
  if Count > 1 then
    { Python counts self too }
    raise EPyTypeError.Create(Format('%s.joinpath() takes 2 positional ' +
      'arguments but %d were given', [Owner, Count + 1]));
end;

constructor TSpecPath.Create(const ASpec: IModuleSpec;
  const AReader: IResourceReader);
begin
  inherited Create;
  FSpec := ASpec;
  FReader := AReader;
end;

function TSpecPath.IterDir: TTraversableArray;
var
  Names: TStringArray;
  I: Integer;
begin
  Result := nil;
  { without a reader there is nothing to list }
  if FReader = nil then
    Exit;
  Names := FReader.Contents;
  SetLength(Result, Length(Names));
  for I := 0 to High(Names) do
    { a reader of the old kind only knows names }
    Result[I] := TChildPath.Create(FReader, Names[I]);
end;

function TSpecPath.IsFile: Boolean;
begin
  Result := False;
end;

function TSpecPath.IsDir: Boolean;
begin
  { Python has the same method for both here }
  Result := IsFile;
end;

function TSpecPath.JoinPath(const Descendants: array of string):
  ITraversable;
begin
  CheckOneArgument('CompatibilityFiles.SpecPath', Length(Descendants));
  if FReader = nil then
    { nothing can be opened there, but the path itself is allowed }
    Exit(TOrphanPath.Create([Descendants[0]]));
  Result := TChildPath.Create(FReader, Descendants[0]);
end;

function TSpecPath.GetName: string;
begin
  if FSpec = nil then
    raise NoneAttribute('name');
  Result := FSpec.Name;
end;

function TSpecPath.Open(const Mode, Encoding, Errors: string): TStream;
begin
  if FReader = nil then
    raise NoneAttribute('open_resource');
  Result := IoWrapper(FReader.OpenResource(''), Mode, Encoding, Errors);
end;

function TSpecPath.QualName: string;
begin
  Result := 'importlib.resources._adapters.CompatibilityFiles.SpecPath';
end;

constructor TChildPath.Create(const AReader: IResourceReader;
  const AName: string);
begin
  inherited Create;
  FReader := AReader;
  FName := AName;
end;

function TChildPath.IterDir: TTraversableArray;
begin
  Result := nil;
end;

function TChildPath.IsFile: Boolean;
begin
  Result := FReader.IsResource(FName);
end;

function TChildPath.IsDir: Boolean;
begin
  { all that is no resource counts as a folder }
  Result := not IsFile;
end;

function TChildPath.JoinPath(const Descendants: array of string):
  ITraversable;
begin
  CheckOneArgument('CompatibilityFiles.ChildPath', Length(Descendants));
  { readers of the old kind know one level only }
  Result := TOrphanPath.Create([FName, Descendants[0]]);
end;

function TChildPath.GetName: string;
begin
  Result := FName;
end;

function TChildPath.Open(const Mode, Encoding, Errors: string): TStream;
begin
  Result := IoWrapper(FReader.OpenResource(FName), Mode, Encoding, Errors);
end;

function TChildPath.QualName: string;
begin
  Result := 'importlib.resources._adapters.CompatibilityFiles.ChildPath';
end;

constructor TOrphanPath.Create(const PathParts: array of string);
var
  I: Integer;
begin
  inherited Create;
  if Length(PathParts) < 1 then
    raise EPyValueError.Create(
      'Need at least one path part to construct a path');
  FPath := nil;
  SetLength(FPath, Length(PathParts));
  for I := 0 to High(PathParts) do
    FPath[I] := PathParts[I];
end;

function TOrphanPath.IterDir: TTraversableArray;
begin
  Result := nil;
end;

function TOrphanPath.IsFile: Boolean;
begin
  Result := False;
end;

function TOrphanPath.IsDir: Boolean;
begin
  Result := IsFile;
end;

function TOrphanPath.JoinPath(const Descendants: array of string):
  ITraversable;
begin
  CheckOneArgument('CompatibilityFiles.OrphanPath', Length(Descendants));
  { the path grows, though nothing is there }
  Result := TOrphanPath.Create(FPath + [Descendants[0]]);
end;

function TOrphanPath.GetName: string;
begin
  Result := FPath[High(FPath)];
end;

function TOrphanPath.Open(const Mode, Encoding, Errors: string): TStream;
begin
  Result := nil;
  raise EPyFileNotFoundError.Create('Can''t open orphan path');
end;

function TOrphanPath.QualName: string;
begin
  Result := 'importlib.resources._adapters.CompatibilityFiles.OrphanPath';
end;

constructor TCompatibilityFiles.Create(const ASpec: IModuleSpec);
begin
  inherited Create;
  FSpec := ASpec;
end;

{ with suppress(AttributeError): spec.loader.get_resource_reader(spec.name) }
function TCompatibilityFiles.Reader: IResourceReader;
begin
  Result := nil;
  if FSpec = nil then
    Exit;
  if not LoaderResourceReader(FSpec.Loader, FSpec.Name, Result) then
    Result := nil;
end;

function TCompatibilityFiles.Native: ITraversableResources;
var
  R: IResourceReader;
begin
  R := Reader;
  { a new reader can do all itself, an old one needs this class }
  if not Supports(R, ITraversableResources, Result) then
    Result := Self;
end;

{ __getattr__: the attributes of the reader }
function TCompatibilityFiles.Delegate(const Attr: string): IResourceReader;
begin
  Result := Reader;
  { the attribute of None does not exist }
  if Result = nil then
    raise NoneAttribute(Attr);
end;

function TCompatibilityFiles.OpenResource(const Resource: string): TStream;
begin
  Result := Delegate('open_resource').OpenResource(Resource);
end;

function TCompatibilityFiles.ResourcePath(const Resource: string): string;
begin
  Result := Delegate('resource_path').ResourcePath(Resource);
end;

function TCompatibilityFiles.IsResource(const Path: string): Boolean;
begin
  Result := Delegate('is_resource').IsResource(Path);
end;

function TCompatibilityFiles.Contents: TStringArray;
begin
  Result := Delegate('contents').Contents;
end;

function TCompatibilityFiles.Files: ITraversable;
begin
  Result := TSpecPath.Create(FSpec, Reader);
end;

function TCompatibilityFiles.TypeName: string;
begin
  Result := 'CompatibilityFiles';
end;

{ ---- _common ---- }

function Files(const Anchor: string): ITraversable;
begin
  Result := FromPackage(Resolve(Anchor));
end;

function Files(const Anchor: IModule): ITraversable;
begin
  Result := FromPackage(Anchor);
end;

function GetResourceReader(const Package: IModule): IResourceReader;
var
  Spec: IModuleSpec;
begin
  Spec := Package.Spec;
  if Spec = nil then
    raise NoneAttribute('loader');
  { False means that the loader has no reader }
  if not LoaderResourceReader(Spec.Loader, Spec.Name, Result) then
    Result := nil;
end;

function Resolve(const Cand: string): IModule;
begin
  Result := ImportModule(Cand);
end;

{ wrap_spec(package) gives a spec whose loader is a
  TraversableResourcesLoader; its get_resource_reader is
  CompatibilityFiles(spec)._native() }
function FromPackage(const Package: IModule): ITraversable;
var
  Compat: ITraversableResources;
  Reader: ITraversableResources;
begin
  { the interface keeps the object alive while it is used }
  Compat := TCompatibilityFiles.Create(Package.Spec);
  Reader := (Compat as TObject as TCompatibilityFiles).Native;
  Result := Reader.Files;
end;

type
  { a path that stays }
  TKeptPath = class(TInterfacedObject, IResourcePath)
  private
    FPath: TPath;
  public
    constructor Create(const APath: TPath);
    function Path: TPath;
  end;

  { _tempfile: removed at the end }
  TTempFilePath = class(TKeptPath)
  public
    destructor Destroy; override;
  end;

  { _temp_dir: the TemporaryDirectory is removed at the end }
  TTempDirPath = class(TKeptPath)
  private
    FDir: TTemporaryDirectory;
  public
    destructor Destroy; override;
  end;

constructor TKeptPath.Create(const APath: TPath);
begin
  inherited Create;
  FPath := APath;
end;

function TKeptPath.Path: TPath;
begin
  Result := FPath;
end;

destructor TTempFilePath.Destroy;
begin
  { FileNotFoundError is ignored }
  { the result does not matter }
  DeleteFile(PathStr(FPath));
  inherited Destroy;
end;

destructor TTempDirPath.Destroy;
begin
  { the object removes its folder with all files }
  FDir.Free;
  inherited Destroy;
end;

function TempFile(const Path: ITraversable): IResourcePath;
var
  RawPath: string;
  Data: TByteArray;
  F: TFileStream;
begin
  { the same ending, as some programs look at it }
  RawPath := MkstempPath(Path.Name);
  try
    Data := Path.ReadBytes;
    F := TFileStream.Create(RawPath, fmOpenWrite);
    try
      if Length(Data) > 0 then
        F.WriteBuffer(Data[0], Length(Data));
    finally
      F.Free;
    end;
  except
    { do not leave half a file behind }
    DeleteFile(RawPath);
    raise;
  end;
  Result := TTempFilePath.Create(PathCreate(RawPath));
end;

{ Some Traversables implement is_dir() to raise an exception (i.e.
  FileNotFoundError) when the directory doesn't exist. This function wraps
  that call to always return a boolean and only return True if there's a
  dir and it exists. }
function IsPresentDir(const Path: ITraversable): Boolean;
begin
  try
    Result := Path.IsDir;
  except
    on EPyFileNotFoundError do
      Result := False;
    on E: EPathLibOSError do
      { 2 is ENOENT: no such file }
      if E.Errno = 2 then
        Result := False
      else
        raise;
  end;
end;

function WriteContents(const Target: TPath; const Source: ITraversable):
  TPath;
var
  Items: TTraversableArray;
  I: Integer;
begin
  { the same name below the target }
  Result := PathLib.PathJoin(Target, Source.Name);
  if Source.IsDir then
  begin
    PathMkDir(Result);
    Items := Source.IterDir;
    for I := 0 to High(Items) do
      { one level deeper }
      WriteContents(Result, Items[I]);
  end
  else
    PathWriteBytes(Result, Source.ReadBytes);
end;

{ Given a traversable dir, recursively replicate the whole tree to the file
  system in a context manager. }
function TempDir(const Path: ITraversable): IResourcePath;
var
  Dir: TTemporaryDirectory;
  R: TTempDirPath;
begin
  Assert(Path.IsDir);
  Dir := TTemporaryDirectory.Create;
  { on an error the folder goes at once }
  try
    R := TTempDirPath.Create(WriteContents(PathCreate(Dir.Name), Path));
  except
    Dir.Free;
    raise;
  end;
  { from now on the result owns the folder }
  R.FDir := Dir;
  Result := R;
end;

function AsFile(const Path: ITraversable): IResourcePath;
var
  P: IPathTraversable;
begin
  { Degenerate behavior for pathlib.Path objects. }
  if Supports(Path, IPathTraversable, P) then
    Exit(TKeptPath.Create(P.Path));
  if IsPresentDir(Path) then
    Result := TempDir(Path)
  else
    Result := TempFile(Path);
end;

{ ---- _legacy ---- }

function NormalizePath(const Path: string): string;
var
  Parts: TStringPair;
begin
  Parts := HostOsPath.Split(Path);
  { no folders are allowed in these old functions }
  if Parts.Head <> '' then
    raise EPyValueError.Create(PythonReprStr(Path) +
      ' must be only a file name');
  Result := Parts.Tail;
end;

function OpenBinary(const Package, Resource: string): TStream;
begin
  Result := Files(Package).JoinPath([NormalizePath(Resource)]).Open('rb');
end;

function ReadBinary(const Package, Resource: string): TByteArray;
begin
  Result := Files(Package).JoinPath([NormalizePath(Resource)]).ReadBytes;
end;

function OpenText(const Package, Resource: string;
  const Encoding: string; const Errors: string): TStream;
begin
  Result := Files(Package).JoinPath([NormalizePath(Resource)]).Open('r',
    Encoding, Errors);
end;

function ReadText(const Package, Resource: string;
  const Encoding: string; const Errors: string): string;
begin
  { this frees the stream too }
  Result := TextOf(OpenText(Package, Resource, Encoding, Errors));
end;

function Contents(const Package: string): TStringArray;
var
  Items: TTraversableArray;
  I: Integer;
begin
  Items := Files(Package).IterDir;
  Result := nil;
  SetLength(Result, Length(Items));
  for I := 0 to High(Items) do
    Result[I] := Items[I].Name;
end;

function IsResource(const Package, Name: string): Boolean;
var
  Resource: string;
  Items: TTraversableArray;
  I: Integer;
begin
  Resource := NormalizePath(Name);
  Items := Files(Package).IterDir;
  for I := 0 to High(Items) do
    { the name alone is not enough, a folder is no resource }
    if (Items[I].Name = Resource) and Items[I].IsFile then
      Exit(True);
  Result := False;
end;

function Path(const Package, Resource: string): IResourcePath;
begin
  Result := AsFile(Files(Package).JoinPath([NormalizePath(Resource)]));
end;

finalization
  GHost.Free;
  GPosix.Free;
end.
