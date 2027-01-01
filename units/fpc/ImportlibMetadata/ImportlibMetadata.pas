unit ImportlibMetadata;

{ ImportlibMetadata - Pascal port of CPython 3.12's importlib.metadata,
  Lib/importlib/metadata/: the metadata of installed distribution
  packages.

  Translated from CPython 3.12.13 in source order: __init__.py
  (PackageNotFoundError, Sectioned, DeprecatedTuple, EntryPoint,
  EntryPoints, PackagePath, FileHash, Distribution with from_name,
  discover, at, _discover_resolvers, metadata, name, _normalized_name,
  version, entry_points, files, _read_files_distinfo,
  _read_files_egginfo_installed, _read_files_egginfo_sources, requires,
  _read_dist_info_reqs, _read_egg_info_reqs, _deps_from_requires_text and
  _convert_egg_info_reqs_to_simple_reqs, DistributionFinder.Context,
  FastPath, Lookup, Prepared, MetadataPathFinder, PathDistribution,
  distribution, distributions, metadata, version, _unique, entry_points,
  files, requires, packages_distributions, _top_level_declared and
  _top_level_inferred), _adapters.py (Message: _repair_headers,
  __getitem__ with its warning, json), _collections.py (Pair), _text.py
  (the case folding of FoldedCase) and _itertools.py (unique_everseen).
  The metadata is parsed by the Email unit (email.message_from_string),
  RECORD by Csv, the paths are those of PathLib and, in archives, the
  zipfile.Path of ImportlibResources.

  Adaptations:
  - Distributions, their metadata and entry points are interfaces
    (IDistribution, IPackageMetadata, IEntryPoint); a finder of a program
    finds distributions by implementing IDistributionFinder, and
    importlib's PathFinder finds them through MetadataPathFinder, as
    PathFinder.find_distributions does.
  - None is a TOptStr without a value, or a False result.
  - Keyword arguments (distributions(name=, path=), entry_points(**params),
    matches(**params), select(**params)) are a TDistributionContext or two
    arrays of names and values; extras are compared as the texts of
    their list, joined by ','.
  - The entry points of a distribution are an array, sets of names and
    groups are sorted arrays.
  - importlib.invalidate_caches() reaches MetadataPathFinder through
    InvalidateMetadataCaches, which this unit's InvalidateCaches calls
    along with Importlib's.
  - The cache of FastPath objects and of their lookups has no size limit
    (lru_cache keeps 128).
  - DeprecatedNonAbstract's warning for a Distribution with abstract
    methods is not there: a Pascal class cannot be made without them. }

{$mode objfpc}{$H+}
{$modeswitch arrayoperators}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, Json, Csv, Email, Importlib, PathLib;

type
  { The package was not found. }
  EPackageNotFoundError = class(EPyModuleNotFoundError)
  private
    FName: string;
  public
    constructor CreateName(const AName: string);
    function PyName: string; override;
    property Name: string read FName;
  end;

  { _collections.Pair; Name is None when HasName is False }
  TPair = record
    Name: string;
    HasName: Boolean;
    Value: string;
  end;
  TPairArray = array of TPair;

  { a Pair whose value is a Pair, as section_pairs gives }
  TSectionPair = record
    Name: string;
    Value: TPair;
  end;
  TSectionPairArray = array of TSectionPair;

  IDistribution = interface;

  { An entry point as defined by Python packaging conventions. }
  IEntryPoint = interface
    ['{4B2E1C70-6A0D-4E33-9C2B-7F5A8E3D2B01}']
    function GetName: string;
    function GetValue: string;
    function GetGroup: string;
    function GetDist: IDistribution;
    { Load the entry point from its definition. If only a module is
      indicated by the value, return that module. Otherwise, return the
      named object. }
    function Load: TModuleValue;
    function Module: string;
    { False for None }
    function Attr(out Value: string): Boolean;
    function Extras: TStringArray;
    function ForDist(const ADist: IDistribution): IEntryPoint;
    function Matches(const Keys, Values: array of string): Boolean;
    { _key() and the deprecated ep[I] }
    function Key: TStringArray;
    function Item(I: Integer): string;
    function Less(const Other: IEntryPoint): Boolean;
    function Equal(const Other: IEntryPoint): Boolean;
    { __setattr__: raises AttributeError }
    procedure SetAttr(const AName, AValue: string);
    function Repr: string;
    property Name: string read GetName;
    property Value: string read GetValue;
    property Group: string read GetGroup;
    property Dist: IDistribution read GetDist;
  end;
  TEntryPointArray = array of IEntryPoint;

  { An immutable collection of selectable EntryPoint objects. }
  TEntryPoints = record
    Items: TEntryPointArray;
  end;

  { _meta.SimplePath: a pathlib.Path or a zipfile.Path }
  ISimplePath = interface
    ['{4B2E1C70-6A0D-4E33-9C2B-7F5A8E3D2B02}']
    function JoinPath(const Child: string): ISimplePath;
    function Parent: ISimplePath;
    function ReadText(const Encoding: string = 'utf-8'): string;
    function ReadBytes: TByteArray;
    function Exists: Boolean;
    function Str: string;
  end;

  { FileHash }
  TFileHash = record
    Mode, Value: string;
  end;

  { A reference to a path in a package: a PurePosixPath with hash, size
    and dist }
  TPackagePath = record
    Path: TPurePath;
    HasHash: Boolean;
    Hash: TFileHash;
    HasSize: Boolean;
    Size: Int64;
    Dist: IDistribution;
  end;
  TPackagePathArray = array of TPackagePath;

  { _meta.PackageMetadata, as _adapters.Message is }
  IPackageMetadata = interface
    ['{4B2E1C70-6A0D-4E33-9C2B-7F5A8E3D2B03}']
    function Len: Integer;
    function Contains(const Item: string): Boolean;
    { __getitem__: None (with its DeprecationWarning) when missing }
    function GetItem(const Key: string): TOptStr;
    { iteration: the keys, in order, repeated as often as they are }
    function Keys: TStringArray;
    { False for None }
    function GetAll(const Name: string; out Values: TStringArray): Boolean;
    { json as a JSON object: lists for keys of several uses and Keywords }
    function Json: TJsonValue;
    property Items[const Key: string]: TOptStr read GetItem; default;
  end;

  { A Python distribution package. }
  IDistribution = interface
    ['{4B2E1C70-6A0D-4E33-9C2B-7F5A8E3D2B04}']
    { Attempt to load metadata file given by the name; False for None }
    function ReadText(const Filename: string; out Text: string): Boolean;
    { Given a path to a file in this distribution, return a path to it. }
    function LocateFile(const Path: string): ISimplePath;
    function Metadata: IPackageMetadata;
    function Name: TOptStr;
    function NormalizedName: string;
    function Version: TOptStr;
    function EntryPoints: TEntryPoints;
    { False for None }
    function Files(out List: TPackagePathArray): Boolean;
    function Requires(out Reqs: TStringArray): Boolean;
    function TypeName: string;
  end;
  TDistributionArray = array of IDistribution;

  { DistributionFinder.Context: the name and the path searched }
  TDistributionContext = record
    Name: string;
    HasName: Boolean;
    PathItems: TStringArray;
    HasPath: Boolean;
  end;

  { DistributionFinder: a MetaPathFinder capable of discovering installed
    distributions }
  IDistributionFinder = interface
    ['{4B2E1C70-6A0D-4E33-9C2B-7F5A8E3D2B05}']
    function FindDistributions(const Context: TDistributionContext):
      TDistributionArray;
  end;

  TDistribution = class(TInterfacedObject, IDistribution)
  private
    function ReadFilesDistinfo(out Lines: TStringArray): Boolean;
    function ReadFilesEgginfoInstalled(out Lines: TStringArray): Boolean;
    function ReadFilesEgginfoSources(out Lines: TStringArray): Boolean;
  protected
    { self._path of a PathDistribution, nil for others }
    function SubDir: ISimplePath; virtual;
  public
    function ReadText(const Filename: string; out Text: string): Boolean;
      virtual; abstract;
    function LocateFile(const Path: string): ISimplePath; virtual; abstract;
    function Metadata: IPackageMetadata;
    function Name: TOptStr;
    function NormalizedName: string; virtual;
    function Version: TOptStr;
    function EntryPoints: TEntryPoints;
    function Files(out List: TPackagePathArray): Boolean;
    function Requires(out Reqs: TStringArray): Boolean;
    function TypeName: string; virtual;
    { Return the Distribution for the given package name. }
    class function FromName(const AName: string): IDistribution;
    { Return an iterable of Distribution objects for all packages. }
    class function Discover(const Context: TDistributionContext):
      TDistributionArray;
    { Return a Distribution for the indicated metadata path }
    class function At(const Path: string): IDistribution;
  end;

  TPathDistribution = class(TDistribution)
  private
    FPath: ISimplePath;
  protected
    function SubDir: ISimplePath; override;
  public
    { Construct a distribution. Path indicates the metadata directory. }
    constructor Create(const APath: ISimplePath);
    function ReadText(const Filename: string; out Text: string): Boolean;
      override;
    function LocateFile(const Path: string): ISimplePath; override;
    function NormalizedName: string; override;
    function TypeName: string; override;
  end;

  { A prepared search for metadata on a possibly-named package. }
  TPrepared = record
    Name: string;
    HasName: Boolean;
    Normalized, LegacyNormalized: string;
  end;

{ ---- the helpers ---- }

function NewPair(const Name: string; HasName: Boolean; const Value: string):
  TPair;
function PairRepr(const P: TPair): string;
{ Pair.parse }
function PairParse(const Text: string): TPair;
{ Sectioned.read, with the filter valid when Valid }
function SectionedRead(const Text: string; Valid: Boolean = False):
  TPairArray;
function SectionPairs(const Text: string): TSectionPairArray;

function NewEntryPoint(const AName, AValue, AGroup: string): IEntryPoint;
{ EntryPoints: __getitem__ (KeyError), select, names, groups and
  _from_text_for }
function EntryPointsGet(const E: TEntryPoints; const Name: string):
  IEntryPoint;
function EntryPointsSelect(const E: TEntryPoints;
  const Keys, Values: array of string): TEntryPoints;
function EntryPointsNames(const E: TEntryPoints): TStringArray;
function EntryPointsGroups(const E: TEntryPoints): TStringArray;
function EntryPointsFromTextFor(const Text: string;
  const Dist: IDistribution): TEntryPoints;

function FileHashOf(const Spec: string): TFileHash;
function FileHashRepr(const H: TFileHash): string;
function PackagePathReadText(const P: TPackagePath;
  const Encoding: string = 'utf-8'): string;
function PackagePathReadBinary(const P: TPackagePath): TByteArray;
function PackagePathLocate(const P: TPackagePath): ISimplePath;

function NewContext: TDistributionContext;
function ContextPath(const C: TDistributionContext): TStringArray;

function Prepare(const Name: string; HasName: Boolean = True): TPrepared;
{ PEP 503 normalization plus dashes as underscores. }
function PreparedNormalize(const Name: string): string;
{ Normalize the package name as found in the convention in older packaging
  tools versions and specs. }
function PreparedLegacyNormalize(const Name: string): string;
{ PathDistribution._name_from_stem: False for None }
function NameFromStem(const Stem: string; out Name: string): Boolean;
{ Distribution._deps_from_requires_text }
function DepsFromRequiresText(const Source: string): TStringArray;

{ MetadataPathFinder }
function MetadataFindDistributions(const Context: TDistributionContext):
  TDistributionArray;
procedure InvalidateMetadataCaches;
{ importlib.invalidate_caches() }
procedure InvalidateCaches;

{ a path of the file system as a SimplePath }
function FileSimplePath(const P: TPath): ISimplePath;

{ ---- the functions of the module ---- }

function Distribution(const DistributionName: string): IDistribution;
function Distributions: TDistributionArray; overload;
function Distributions(const Context: TDistributionContext):
  TDistributionArray; overload;
function Metadata(const DistributionName: string): IPackageMetadata;
function Version(const DistributionName: string): TOptStr;
function EntryPoints(const Keys, Values: array of string): TEntryPoints;
  overload;
function EntryPoints: TEntryPoints; overload;
function Files(const DistributionName: string;
  out List: TPackagePathArray): Boolean;
function Requires(const DistributionName: string;
  out Reqs: TStringArray): Boolean;
{ Return a mapping of top-level packages to their distributions. }
procedure PackagesDistributions(out Packages: TStringArray;
  out Dists: TStringsArray);

implementation

uses
  StringX, PyStr, Os, OsPath, Re, TextWrap, Warnings, Inspect,
  ZipFileX, ImportlibResources;

{ ---- helpers ---- }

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

function PosixPath: TPathLib;
begin
  if GPosix = nil then
    GPosix := PosixPathLib;
  Result := GPosix;
end;

function OptNone: TOptStr;
begin
  Result.Has := False;
  Result.S := '';
end;

function OptStr(const S: string): TOptStr;
begin
  Result.Has := True;
  Result.S := S;
end;

function StrList(const A: array of string): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PythonReprStr(A[I]);
  end;
  Result := Result + ']';
end;

{ str.splitlines }
function SplitLines(const Text: string): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  I := 1;
  while I <= Length(Text) do
  begin
    { the line ends below 128 that Python knows }
    if Text[I] in [#10, #13, #11, #12, #28, #29, #30] then
    begin
      Result := Result + [Copy(Text, Start, I - Start)];
      { CR and LF together are one line end }
      if (Text[I] = #13) and (I < Length(Text)) and (Text[I + 1] = #10) then
        Inc(I);
      Start := I + 1;
    end;
    Inc(I);
  end;
  { the last line has no line end }
  if Start <= Length(Text) then
    Result := Result + [Copy(Text, Start, MaxInt)];
end;

{ str.strip() of ASCII white space }
function PyStrip(const S: string): string;
begin
  { Trim also takes away control characters }
  Result := Trim(S);
  while (Result <> '') and (Result[1] in [#9..#13, ' ', #28..#31]) do
    Delete(Result, 1, 1);
  while (Result <> '') and (Result[Length(Result)] in [#9..#13, ' ',
    #28..#31]) do
    Delete(Result, Length(Result), 1);
end;

{ str.split() }
function SplitWhite(const S: string): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  I := 1;
  while I <= Length(S) do
  begin
    { skip the white space before the next word }
    while (I <= Length(S)) and (S[I] in [#9..#13, ' ', #28..#31]) do
      Inc(I);
    if I > Length(S) then
      Break;
    Start := I;
    while (I <= Length(S)) and not (S[I] in [#9..#13, ' ', #28..#31]) do
      Inc(I);
    Result := Result + [Copy(S, Start, I - Start)];
  end;
end;

function IndexOfStr(const A: TStringArray; const S: string): Integer;
begin
  for Result := 0 to High(A) do
    if A[Result] = S then
      Exit;
  Result := -1;
end;

procedure SortStrings(var A: TStringArray);
var
  I, J: Integer;
  S: string;
begin
  { insertion sort: the lists are short }
  for I := 1 to High(A) do
  begin
    S := A[I];
    J := I - 1;
    while (J >= 0) and (A[J] > S) do
    begin
      A[J + 1] := A[J];
      Dec(J);
    end;
    A[J + 1] := S;
  end;
end;

function SplitDots(const S: string): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  { one step past the end closes the last part }
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = '.') then
    begin
      Result := Result + [Copy(S, Start, I - Start)];
      Start := I + 1;
    end;
end;

{ ---- PackageNotFoundError ---- }

constructor EPackageNotFoundError.CreateName(const AName: string);
begin
  inherited Create('No package metadata was found for ' + AName);
  FName := AName;
  { this field belongs to the import error above }
  ImportName := AName;
end;

function EPackageNotFoundError.PyName: string;
begin
  Result := 'PackageNotFoundError';
end;

{ ---- Pair and Sectioned ---- }

function NewPair(const Name: string; HasName: Boolean; const Value: string):
  TPair;
begin
  Result.Name := Name;
  Result.HasName := HasName;
  Result.Value := Value;
end;

function PairRepr(const P: TPair): string;
var
  N: string;
begin
  if P.HasName then
    N := PythonReprStr(P.Name)
  else
    N := 'None';
  Result := 'Pair(name=' + N + ', value=' + PythonReprStr(P.Value) + ')';
end;

function PairParse(const Text: string): TPair;
var
  I: Integer;
begin
  { only the first equals sign divides }
  I := Pos('=', Text);
  if I = 0 then
    raise EPyTypeError.Create('Pair.__new__() missing 1 required ' +
      'positional argument: ''value''');
  Result := NewPair(PyStrip(Copy(Text, 1, I - 1)), True,
    PyStrip(Copy(Text, I + 1, MaxInt)));
end;

{ Sectioned.valid }
function ValidLine(const Line: string): Boolean;
begin
  Result := (Line <> '') and (Line[1] <> '#');
end;

function SectionedRead(const Text: string; Valid: Boolean): TPairArray;
var
  Lines: TStringArray;
  Value, Name: string;
  HasName: Boolean;
  I: Integer;
begin
  Result := nil;
  Lines := SplitLines(Text);
  HasName := False;
  Name := '';
  for I := 0 to High(Lines) do
  begin
    Value := PyStrip(Lines[I]);
    { filter(filter_, ...): None keeps what is true }
    { either skip empty lines and comments, or only empty lines }
    if Valid then
    begin
      if not ValidLine(Value) then
        Continue;
    end
    else if Value = '' then
      Continue;
    if (Value[1] = '[') and (Value[Length(Value)] = ']') then
    begin
      { value.strip('[]') }
      Name := Value;
      while (Name <> '') and (Name[1] in ['[', ']']) do
        Delete(Name, 1, 1);
      while (Name <> '') and (Name[Length(Name)] in ['[', ']']) do
        Delete(Name, Length(Name), 1);
      HasName := True;
      Continue;
    end;
    Result := Result + [NewPair(Name, HasName, Value)];
  end;
end;

function SectionPairs(const Text: string): TSectionPairArray;
var
  Sections: TPairArray;
  I: Integer;
  P: TSectionPair;
begin
  Result := nil;
  Sections := SectionedRead(Text, True);
  for I := 0 to High(Sections) do
    { lines before the first section do not count }
    if Sections[I].HasName then
    begin
      P.Name := Sections[I].Name;
      P.Value := PairParse(Sections[I].Value);
      Result := Result + [P];
    end;
end;

{ ---- EntryPoint ---- }

const
  ENTRY_POINT_PATTERN = '(?P<module>[\w.]+)\s*' +
    '(:\s*(?P<attr>[\w.]+)\s*)?' +
    '((?P<extras>\[.*\])\s*)?$';

type
  TEntryPoint = class(TInterfacedObject, IEntryPoint)
  private
    FName, FValue, FGroup: string;
    FDist: IDistribution;
    { the match belongs to the caller, who has to free it }
    function MatchValue: TReMatch;
  public
    constructor Create(const AName, AValue, AGroup: string);
    function GetName: string;
    function GetValue: string;
    function GetGroup: string;
    function GetDist: IDistribution;
    function Load: TModuleValue;
    function Module: string;
    function Attr(out AValue: string): Boolean;
    function Extras: TStringArray;
    function ForDist(const ADist: IDistribution): IEntryPoint;
    function Matches(const Keys, Values: array of string): Boolean;
    function Key: TStringArray;
    function Item(I: Integer): string;
    function Less(const Other: IEntryPoint): Boolean;
    function Equal(const Other: IEntryPoint): Boolean;
    procedure SetAttr(const AName, AValue: string);
    function Repr: string;
  end;

constructor TEntryPoint.Create(const AName, AValue, AGroup: string);
begin
  inherited Create;
  FName := AName;
  FValue := AValue;
  FGroup := AGroup;
end;

function NewEntryPoint(const AName, AValue, AGroup: string): IEntryPoint;
begin
  Result := TEntryPoint.Create(AName, AValue, AGroup);
end;

function TEntryPoint.GetName: string;
begin
  Result := FName;
end;

function TEntryPoint.GetValue: string;
begin
  Result := FValue;
end;

function TEntryPoint.GetGroup: string;
begin
  Result := FGroup;
end;

function TEntryPoint.GetDist: IDistribution;
begin
  Result := FDist;
end;

{ self.pattern.match(self.value); AttributeError when it does not, as
  match.group does on None }
function TEntryPoint.MatchValue: TReMatch;
begin
  Result := ReMatch(ENTRY_POINT_PATTERN, FValue);
  if Result = nil then
    raise EPyAttributeError.Create('''NoneType'' object has no attribute ' +
      '''group''');
end;

function TEntryPoint.Load: TModuleValue;
var
  M: TReMatch;
  ModuleName, Attrs, Part: string;
  Parts: TStringArray;
  I: Integer;
  Current: IModule;
  Obj: IModule;
begin
  M := MatchValue;
  try
    ModuleName := M.Group('module');
    { group 3 is the attribute, and may be missing }
    if M.Start(3) >= 0 then
      Attrs := M.Group('attr')
    else
      Attrs := '';
  finally
    M.Free;
  end;
  { load the module, then walk down its attributes }
  Current := ImportModule(ModuleName);
  Result := ModuleObj(Current);
  Parts := SplitDots(Attrs);
  for I := 0 to High(Parts) do
  begin
    Part := Parts[I];
    { filter(None, ...) }
    if Part = '' then
      Continue;
    { only a module has attributes here }
    if not ((Result.Kind = mvObject) and Supports(Result.Obj, IModule, Obj))
      then
      raise EPyAttributeError.Create('''' + ModuleName + ''' has no ' +
        'attribute ''' + Part + '''');
    if not Obj.TryGetAttr(Part, Result) then
      raise EPyAttributeError.Create('module ''' + Obj.Name +
        ''' has no attribute ''' + Part + '''');
  end;
end;

function TEntryPoint.Module: string;
var
  M: TReMatch;
begin
  M := MatchValue;
  try
    Result := M.Group('module');
  finally
    M.Free;
  end;
end;

function TEntryPoint.Attr(out AValue: string): Boolean;
var
  M: TReMatch;
begin
  M := MatchValue;
  try
    Result := M.Start(3) >= 0;
    if Result then
      AValue := M.Group('attr')
    else
      AValue := '';
  finally
    M.Free;
  end;
end;

function TEntryPoint.Extras: TStringArray;
var
  M: TReMatch;
  E: string;
begin
  M := MatchValue;
  try
    { group 5 is the text in square brackets }
    if M.Start(5) >= 0 then
      E := M.Group('extras')
    else
      E := '';
  finally
    M.Free;
  end;
  Result := ReFindAll('\w+', E);
end;

function TEntryPoint.ForDist(const ADist: IDistribution): IEntryPoint;
begin
  { a cycle of references is no danger: the distribution keeps no list }
  FDist := ADist;
  Result := Self;
end;

{ EntryPoint matches the given parameters. }
function TEntryPoint.Matches(const Keys, Values: array of string): Boolean;
var
  I: Integer;
  Got: string;
  E: TStringArray;
  J: Integer;
begin
  for I := 0 to High(Keys) do
  begin
    case Keys[I] of
      'name': Got := FName;
      'value': Got := FValue;
      'group': Got := FGroup;
      'module': Got := Module;
      'attr':
        { None is not equal to any text }
        if not Attr(Got) then
          Exit(False);
      'extras':
        begin
          E := Extras;
          { the extras as one text, with commas }
          Got := '';
          for J := 0 to High(E) do
          begin
            if J > 0 then
              Got := Got + ',';
            Got := Got + E[J];
          end;
        end;
    else
      raise EPyAttributeError.Create('''EntryPoint'' object has no ' +
        'attribute ''' + Keys[I] + '''');
    end;
    { all given values must fit }
    if Got <> Values[I] then
      Exit(False);
  end;
  Result := True;
end;

function TEntryPoint.Key: TStringArray;
begin
  Result := [FName, FValue, FGroup];
end;

{ DeprecatedTuple: subscript item access for backward compatibility }
function TEntryPoint.Item(I: Integer): string;
var
  K: TStringArray;
begin
  Warn('EntryPoint tuple interface is deprecated. Access members by name.',
    EDeprecationWarning);
  K := Key;
  { -1 is the last one, as in Python }
  if I < 0 then
    I := I + Length(K);
  if (I < 0) or (I > High(K)) then
    raise EPyIndexError.Create('tuple index out of range');
  Result := K[I];
end;

function KeyLess(const A, B: TStringArray): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(A) do
    if A[I] <> B[I] then
      { the first difference decides }
      Exit(A[I] < B[I]);
  Result := False;
end;

function TEntryPoint.Less(const Other: IEntryPoint): Boolean;
begin
  Result := KeyLess(Key, Other.Key);
end;

function TEntryPoint.Equal(const Other: IEntryPoint): Boolean;
begin
  Result := (FName = Other.Name) and (FValue = Other.Value) and
    (FGroup = Other.Group);
end;

procedure TEntryPoint.SetAttr(const AName, AValue: string);
begin
  raise EPyAttributeError.Create('EntryPoint objects are immutable.');
end;

function TEntryPoint.Repr: string;
begin
  Result := 'EntryPoint(name=' + PythonReprStr(FName) + ', value=' +
    PythonReprStr(FValue) + ', group=' + PythonReprStr(FGroup) + ')';
end;

{ ---- EntryPoints ---- }

function EntryPointsSelect(const E: TEntryPoints;
  const Keys, Values: array of string): TEntryPoints;
var
  I: Integer;
begin
  Result.Items := nil;
  for I := 0 to High(E.Items) do
    if E.Items[I].Matches(Keys, Values) then
      Result.Items := Result.Items + [E.Items[I]];
end;

function EntryPointsGet(const E: TEntryPoints; const Name: string):
  IEntryPoint;
var
  S: TEntryPoints;
begin
  S := EntryPointsSelect(E, ['name'], [Name]);
  if Length(S.Items) = 0 then
    raise EPyKeyError.Create(PythonReprStr(Name));
  Result := S.Items[0];
end;

function UniqueSorted(A: TStringArray): TStringArray;
var
  I: Integer;
begin
  { after sorting, equal names stand side by side }
  SortStrings(A);
  Result := nil;
  for I := 0 to High(A) do
    if (I = 0) or (A[I] <> A[I - 1]) then
      Result := Result + [A[I]];
end;

function EntryPointsNames(const E: TEntryPoints): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(E.Items) do
    Result := Result + [E.Items[I].Name];
  Result := UniqueSorted(Result);
end;

function EntryPointsGroups(const E: TEntryPoints): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(E.Items) do
    Result := Result + [E.Items[I].Group];
  Result := UniqueSorted(Result);
end;

function EntryPointsFromTextFor(const Text: string;
  const Dist: IDistribution): TEntryPoints;
var
  Pairs: TSectionPairArray;
  I: Integer;
begin
  Result.Items := nil;
  Pairs := SectionPairs(Text);
  for I := 0 to High(Pairs) do
    { the section is the group, the pair is name and value }
    Result.Items := Result.Items + [NewEntryPoint(Pairs[I].Value.Name,
      Pairs[I].Value.Value, Pairs[I].Name).ForDist(Dist)];
end;

{ ---- FileHash and PackagePath ---- }

function FileHashOf(const Spec: string): TFileHash;
var
  I: Integer;
begin
  I := Pos('=', Spec);
  { no equals sign: all of it is the mode }
  if I = 0 then
  begin
    Result.Mode := Spec;
    Result.Value := '';
  end
  else
  begin
    Result.Mode := Copy(Spec, 1, I - 1);
    Result.Value := Copy(Spec, I + 1, MaxInt);
  end;
end;

function FileHashRepr(const H: TFileHash): string;
begin
  Result := '<FileHash mode: ' + H.Mode + ' value: ' + H.Value + '>';
end;

function PackagePathLocate(const P: TPackagePath): ISimplePath;
begin
  Result := P.Dist.LocateFile(PurePathToString(P.Path));
end;

function PackagePathReadText(const P: TPackagePath;
  const Encoding: string): string;
begin
  Result := PackagePathLocate(P).ReadText(Encoding);
end;

function PackagePathReadBinary(const P: TPackagePath): TByteArray;
begin
  Result := PackagePathLocate(P).ReadBytes;
end;

{ ---- SimplePath ---- }

type
  TFileSimplePath = class(TInterfacedObject, ISimplePath)
  private
    FPath: TPath;
  public
    constructor Create(const APath: TPath);
    function JoinPath(const Child: string): ISimplePath;
    function Parent: ISimplePath;
    function ReadText(const Encoding: string = 'utf-8'): string;
    function ReadBytes: TByteArray;
    function Exists: Boolean;
    function Str: string;
  end;

  TZipSimplePath = class(TInterfacedObject, ISimplePath)
  private
    FPath: TZipPath;
    FRef: ITraversable;
  public
    constructor Create(APath: TZipPath);
    function JoinPath(const Child: string): ISimplePath;
    function Parent: ISimplePath;
    function ReadText(const Encoding: string = 'utf-8'): string;
    function ReadBytes: TByteArray;
    function Exists: Boolean;
    function Str: string;
  end;

constructor TFileSimplePath.Create(const APath: TPath);
begin
  inherited Create;
  FPath := APath;
end;

function FileSimplePath(const P: TPath): ISimplePath;
begin
  Result := TFileSimplePath.Create(P);
end;

function TFileSimplePath.JoinPath(const Child: string): ISimplePath;
begin
  { PathLib has a routine for this, and so has the class here }
  Result := TFileSimplePath.Create(PathLib.PathJoin(FPath, Child));
end;

function TFileSimplePath.Parent: ISimplePath;
begin
  Result := TFileSimplePath.Create(PathFromPure(PurePathParent(
    FPath.Pure)));
end;

function TFileSimplePath.ReadText(const Encoding: string): string;
begin
  Result := DecodeText(PathReadBytes(FPath), Encoding);
end;

function TFileSimplePath.ReadBytes: TByteArray;
begin
  Result := PathReadBytes(FPath);
end;

function TFileSimplePath.Exists: Boolean;
begin
  Result := PathExists(FPath);
end;

function TFileSimplePath.Str: string;
begin
  Result := PathStr(FPath);
end;

constructor TZipSimplePath.Create(APath: TZipPath);
begin
  inherited Create;
  FPath := APath;
  { the reference keeps the object alive as long as this one lives }
  FRef := APath;
end;

function TZipSimplePath.JoinPath(const Child: string): ISimplePath;
begin
  Result := TZipSimplePath.Create(FPath.JoinPath([Child]) as TObject as
    TZipPath);
end;

function TZipSimplePath.Parent: ISimplePath;
var
  ParentAt: string;
begin
  { the root of the archive: the parent is the folder of the zip file }
  if FPath.At = '' then
    { self.filename.parent }
    Exit(TFileSimplePath.Create(PathFromPure(PurePathParent(PathCreate(
      FPath.Root.Filename).Pure))));
  ParentAt := FPath.At;
  { a folder in a zip file ends with a slash }
  while (ParentAt <> '') and (ParentAt[Length(ParentAt)] = '/') do
    Delete(ParentAt, Length(ParentAt), 1);
  ParentAt := PosixPath.DirName(ParentAt);
  { the result is a folder too }
  if ParentAt <> '' then
    ParentAt := ParentAt + '/';
  Result := TZipSimplePath.Create(TZipPath.Create(FPath.Root, ParentAt));
end;

function TZipSimplePath.ReadText(const Encoding: string): string;
begin
  Result := FPath.ReadText(Encoding);
end;

function TZipSimplePath.ReadBytes: TByteArray;
begin
  Result := FPath.ReadBytes;
end;

function TZipSimplePath.Exists: Boolean;
begin
  Result := FPath.Exists;
end;

function TZipSimplePath.Str: string;
begin
  Result := FPath.Str;
end;

{ ---- the metadata: _adapters.Message ---- }

type
  TPackageMetadata = class(TInterfacedObject, IPackageMetadata)
  private
    FNames, FValues: TStringArray;
  public
    constructor Create(Orig: TMessage);
    function Len: Integer;
    function Contains(const Item: string): Boolean;
    function GetItem(const Key: string): TOptStr;
    function Keys: TStringArray;
    function GetAll(const Name: string; out Values: TStringArray): Boolean;
    function Json: TJsonValue;
  end;

const
  { Keys that may be indicated multiple times per PEP 566. }
  MULTIPLE_USE_KEYS: array[0..9] of string = ('Classifier',
    'Obsoletes-Dist', 'Platform', 'Project-URL', 'Provides-Dist',
    'Provides-Extra', 'Requires-Dist', 'Requires-External',
    'Supported-Platform', 'Dynamic');

{ Correct for RFC822 indentation }
function Redent(const Value: string): string;
begin
  { only a value with more than one line has an indent }
  if (Value = '') or (Pos(#10, Value) = 0) then
    Exit(Value);
  { the first line gets the same indent, then all of them lose it }
  Result := Dedent(StringOfChar(' ', 8) + Value);
end;

constructor TPackageMetadata.Create(Orig: TMessage);
var
  Headers: TFields;
  I: Integer;
  Payload: TOptStr;
begin
  inherited Create;
  { _repair_headers }
  Headers := Orig.RawItems;
  FNames := nil;
  FValues := nil;
  for I := 0 to High(Headers) do
  begin
    FNames := FNames + [Headers[I].Name];
    { the lines of a value go in by 8 spaces in the file }
    FValues := FValues + [Redent(Headers[I].Value.S)];
  end;
  Payload := Orig.GetPayload;
  { the text after the headers is the long description }
  if Payload.Has and (Payload.S <> '') then
  begin
    FNames := FNames + ['Description'];
    FValues := FValues + [Payload.S];
  end;
end;

function TPackageMetadata.Len: Integer;
begin
  Result := Length(FNames);
end;

function TPackageMetadata.Contains(const Item: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(FNames) do
    { case does not matter in the names of headers }
    if PyStr.Lower(FNames[I]) = PyStr.Lower(Item) then
      Exit(True);
  Result := False;
end;

{ Warn users that a ``KeyError`` can be expected when a mising key is
  supplied. }
function TPackageMetadata.GetItem(const Key: string): TOptStr;
var
  I: Integer;
begin
  for I := 0 to High(FNames) do
    if PyStr.Lower(FNames[I]) = PyStr.Lower(Key) then
      Exit(OptStr(FValues[I]));
  Warn('Implicit None on return values is deprecated and will raise ' +
    'KeyErrors.', EDeprecationWarning);
  Result := OptNone;
end;

function TPackageMetadata.Keys: TStringArray;
begin
  Result := Copy(FNames);
end;

function TPackageMetadata.GetAll(const Name: string;
  out Values: TStringArray): Boolean;
var
  I: Integer;
begin
  Values := nil;
  for I := 0 to High(FNames) do
    if PyStr.Lower(FNames[I]) = PyStr.Lower(Name) then
      Values := Values + [FValues[I]];
  { False stands for None }
  Result := Values <> nil;
end;

function IsMultipleUse(const Key: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(MULTIPLE_USE_KEYS) do
    if PyStr.Lower(MULTIPLE_USE_KEYS[I]) = PyStr.Lower(Key) then
      Exit(True);
  Result := False;
end;

function StrArrayJson(const A: TStringArray): TJsonValue;
var
  Items: array of TJsonValue;
  I: Integer;
begin
  Items := nil;
  SetLength(Items, Length(A));
  for I := 0 to High(A) do
    Items[I] := JsonString(A[I]);
  Result := JsonArray(Items);
end;

{ Convert PackageMetadata to a JSON-compatible format per PEP 0566. }
function TPackageMetadata.Json: TJsonValue;
var
  I, J: Integer;
  Key, TK: string;
  All: TStringArray;
  V: TJsonValue;
  Item: TOptStr;
begin
  Result := JsonObject(nil, []);
  for I := 0 to High(FNames) do
  begin
    Key := FNames[I];
    if IsMultipleUse(Key) then
    begin
      { all values of this name, as a list }
      GetAll(Key, All);
      V := StrArrayJson(All);
    end
    else
    begin
      Item := GetItem(Key);
      if Key = 'Keywords' then
        { keywords are divided by white space }
        V := StrArrayJson(ReSplit('\s+', Item.S))
      else
        V := JsonString(Item.S);
    end;
    { the names in JSON have small letters and underscores }
    TK := StringReplace(PyStr.Lower(Key), '-', '_', [rfReplaceAll]);
    { dict(...): a later key replaces the value in its place }
    J := IndexOfStr(Result.Keys, TK);
    if J >= 0 then
      Result.Values[J] := V
    else
    begin
      Result.Keys := Result.Keys + [TK];
      Result.Values := Result.Values + [V];
    end;
  end;
end;

{ ---- Distribution ---- }

function TDistribution.SubDir: ISimplePath;
begin
  Result := nil;
end;

function TDistribution.Metadata: IPackageMetadata;
var
  Text: string;
  Msg: TMessage;
begin
  { the file METADATA of a wheel, or PKG-INFO of an egg }
  if not (ReadText('METADATA', Text) and (Text <> '')) then
    if not (ReadText('PKG-INFO', Text) and (Text <> '')) then
      { This last clause is here to support old egg-info files. }
      if not ReadText('', Text) then
        raise EPyTypeError.Create('initial_value must be str or None, ' +
          'not NoneType');
  { the format is that of an e-mail header }
  Msg := MessageFromString(Text);
  try
    Result := TPackageMetadata.Create(Msg);
  finally
    Msg.Free;
  end;
end;

function TDistribution.Name: TOptStr;
begin
  Result := Metadata['Name'];
end;

function TDistribution.NormalizedName: string;
var
  N: TOptStr;
begin
  N := Name;
  if not N.Has then
    raise EPyTypeError.Create('expected string or bytes-like object, got ' +
      '''NoneType''');
  Result := PreparedNormalize(N.S);
end;

function TDistribution.Version: TOptStr;
begin
  Result := Metadata['Version'];
end;

function TDistribution.EntryPoints: TEntryPoints;
var
  Text: string;
begin
  if not ReadText('entry_points.txt', Text) then
    Text := '';
  Result := EntryPointsFromTextFor(Text, Self);
end;

function TDistribution.ReadFilesDistinfo(out Lines: TStringArray): Boolean;
var
  Text: string;
begin
  Lines := nil;
  Result := ReadText('RECORD', Text) and (Text <> '');
  { RECORD is a CSV file with name, hash and size }
  if Result then
    Lines := SplitLines(Text);
end;

function TDistribution.ReadFilesEgginfoInstalled(out Lines: TStringArray):
  Boolean;
var
  Text: string;
  Sub: ISimplePath;
  Names: TStringArray;
  Base, P: TPath;
  I: Integer;
begin
  Lines := nil;
  Result := ReadText('installed-files.txt', Text) and (Text <> '');
  Sub := SubDir;
  { without the folder the names cannot be resolved }
  if not Result or (Sub = nil) then
    Exit(False);
  { a folder in a zip file cannot do this }
  if not ((Sub as TObject) is TFileSimplePath) then
    raise EPyAttributeError.Create('''Path'' object has no attribute ' +
      '''resolve''');
  { the folder where the packages are installed }
  Base := PathResolve((LocateFile('') as TObject as TFileSimplePath).FPath);
  Names := SplitLines(Text);
  for I := 0 to High(Names) do
  begin
    { the names are relative to the folder of the metadata }
    P := PathResolve(PathLib.PathJoin(TFileSimplePath(Sub as TObject).FPath,
      Names[I]));
    { quoted, as the result is read as CSV }
    Lines := Lines + ['"' + PurePathAsPosix(PurePathRelativeTo(P.Pure,
      Base.Pure, True)) + '"'];
  end;
end;

function TDistribution.ReadFilesEgginfoSources(out Lines: TStringArray):
  Boolean;
var
  Text: string;
  I: Integer;
begin
  Lines := nil;
  Result := ReadText('SOURCES.txt', Text) and (Text <> '');
  if Result then
  begin
    Lines := SplitLines(Text);
    for I := 0 to High(Lines) do
      { quoted, as the result is read as CSV }
      Lines[I] := '"' + Lines[I] + '"';
  end;
end;

{ Files in this distribution: False (None) when the metadata file that
  enumerates files is missing }
function TDistribution.Files(out List: TPackagePathArray): Boolean;
var
  Lines: TStringArray;
  Rows: TStringsArray;
  I: Integer;
  F: TPackagePath;
begin
  List := nil;
  { three places, tried in this order }
  if not ReadFilesDistinfo(Lines) then
    if not ReadFilesEgginfoInstalled(Lines) then
      if not ReadFilesEgginfoSources(Lines) then
        Exit(False);
  ParseCsvLines(Lines, ExcelDialect, Rows);
  for I := 0 to High(Rows) do
  begin
    { make_file(name, hash=None, size_str=None) }
    if Length(Rows[I]) = 0 then
      raise EPyTypeError.Create('Distribution.files.<locals>.make_file() ' +
        'missing 1 required positional argument: ''name''');
    if Length(Rows[I]) > 3 then
      raise EPyTypeError.Create(Format('Distribution.files.<locals>.' +
        'make_file() takes from 1 to 3 positional arguments but %d were ' +
        'given', [Length(Rows[I])]));
    F.Path := PurePosixPath(Rows[I][0]);
    { an empty field counts as missing }
    F.HasHash := (Length(Rows[I]) > 1) and (Rows[I][1] <> '');
    if F.HasHash then
      F.Hash := FileHashOf(Rows[I][1]);
    F.HasSize := (Length(Rows[I]) > 2) and (Rows[I][2] <> '');
    F.Size := 0;
    if F.HasSize then
      F.Size := StrToInt64(Rows[I][2]);
    F.Dist := Self;
    { skip_missing_files }
    if PackagePathLocate(F).Exists then
      List := List + [F];
  end;
  Result := True;
end;

function MakeCondition(const Name: string): string;
begin
  if Name = '' then
    Result := ''
  else
    Result := 'extra == "' + Name + '"';
end;

function QuotedMarker(const Section: string): string;
var
  Extra, Markers: string;
  I: Integer;
  Conditions: TStringArray;
begin
  { the form is extra:marker, and both parts can be empty }
  I := Pos(':', Section);
  if I = 0 then
  begin
    Extra := Section;
    Markers := '';
  end
  else
  begin
    Extra := Copy(Section, 1, I - 1);
    Markers := Copy(Section, I + 1, MaxInt);
  end;
  { the brackets keep an "or" inside the marker together }
  if (Extra <> '') and (Markers <> '') then
    Markers := '(' + Markers + ')';
  Conditions := nil;
  if Markers <> '' then
    Conditions := Conditions + [Markers];
  if MakeCondition(Extra) <> '' then
    Conditions := Conditions + [MakeCondition(Extra)];
  if Conditions = nil then
    Exit('');
  Result := '; ' + Conditions[0];
  for I := 1 to High(Conditions) do
    Result := Result + ' and ' + Conditions[I];
end;

{ _convert_egg_info_reqs_to_simple_reqs }
function DepsFromRequiresText(const Source: string): TStringArray;
var
  Sections: TPairArray;
  I: Integer;
  Space: string;
begin
  Result := nil;
  Sections := SectionedRead(Source);
  for I := 0 to High(Sections) do
  begin
    { PEP 508 requires a space between the url_spec and the
      quoted_marker. }
    Space := '';
    if Pos('@', Sections[I].Value) > 0 then
      Space := ' ';
    Result := Result + [Sections[I].Value + Space +
      QuotedMarker(Sections[I].Name)];
  end;
end;

function TDistribution.Requires(out Reqs: TStringArray): Boolean;
var
  Source: string;
begin
  { _read_dist_info_reqs, then _read_egg_info_reqs }
  { a wheel lists them in the metadata, an egg in its own file }
  Result := Metadata.GetAll('Requires-Dist', Reqs) and (Reqs <> nil);
  if Result then
    Exit;
  if not ReadText('requires.txt', Source) then
    Exit(False);
  Reqs := DepsFromRequiresText(Source);
  { reqs and list(reqs): a generator is true }
  Result := True;
end;

function TDistribution.TypeName: string;
begin
  { without the T of Pascal }
  Result := Copy(ClassName, 2, MaxInt);
end;

class function TDistribution.FromName(const AName: string): IDistribution;
var
  C: TDistributionContext;
  Found: TDistributionArray;
begin
  if AName = '' then
    raise EPyValueError.Create('A distribution name is required.');
  C := NewContext;
  { look on the whole search path for this name }
  C.Name := AName;
  C.HasName := True;
  Found := Discover(C);
  if Length(Found) = 0 then
    raise EPackageNotFoundError.CreateName(AName);
  { the first one on the path wins }
  Result := Found[0];
end;

class function TDistribution.Discover(const Context: TDistributionContext):
  TDistributionArray;
var
  I: Integer;
  F: IDistributionFinder;
  Obj: TObject;
begin
  Result := nil;
  { _discover_resolvers: the finders on sys.meta_path with
    find_distributions }
  for I := 0 to High(SysMetaPath) do
    if Supports(SysMetaPath[I], IDistributionFinder, F) then
      Result := Result + F.FindDistributions(Context)
    else
    begin
      Obj := SysMetaPath[I] as TObject;
      { the path finder of Importlib does not know of metadata itself }
      if Obj is TPathFinder then
        Result := Result + MetadataFindDistributions(Context);
    end;
end;

class function TDistribution.At(const Path: string): IDistribution;
begin
  Result := TPathDistribution.Create(FileSimplePath(PathCreate(Path)));
end;

{ ---- PathDistribution ---- }

constructor TPathDistribution.Create(const APath: ISimplePath);
begin
  inherited Create;
  FPath := APath;
end;

function TPathDistribution.SubDir: ISimplePath;
begin
  Result := FPath;
end;

function TPathDistribution.ReadText(const Filename: string;
  out Text: string): Boolean;
begin
  Text := '';
  Result := True;
  try
    Text := FPath.JoinPath(Filename).ReadText('utf-8');
  except
    { a missing file is no error, the caller only gets False }
    on EPyFileNotFoundError do
      Result := False;
    on EPyIsADirectoryError do
      Result := False;
    on EPyNotADirectoryError do
      Result := False;
    on EPyPermissionError do
      Result := False;
    on EZipKeyError do
      Result := False;
    on E: EPathLibOSError do
      { EPERM, ENOENT, EACCES, ENOTDIR, EISDIR }
      if E.Errno in [1, 2, 13, 20, 21] then
        Result := False
      else
        raise;
  end;
end;

function TPathDistribution.LocateFile(const Path: string): ISimplePath;
begin
  { the metadata lies next to the packages }
  Result := FPath.Parent.JoinPath(Path);
end;

function NameFromStem(const Stem: string; out Name: string): Boolean;
var
  Parts: TStringPair;
  I: Integer;
begin
  Parts := HostOsPath.SplitExt(Stem);
  Name := '';
  { other folders tell nothing by their names }
  if (Parts.Tail <> '.dist-info') and (Parts.Tail <> '.egg-info') then
    Exit(False);
  Name := Parts.Head;
  { the version follows the first minus }
  I := Pos('-', Name);
  if I > 0 then
    Name := Copy(Name, 1, I - 1);
  Result := True;
end;

{ Performance optimization: where possible, resolve the normalized name
  from the file system path. }
function TPathDistribution.NormalizedName: string;
var
  Stem, StemName: string;
begin
  Stem := HostOsPath.BaseName(FPath.Str);
  if NameFromStem(Stem, StemName) then
    Result := PreparedNormalize(StemName)
  else
    Result := '';
  { the name of the folder did not help, so read the file }
  if Result = '' then
    Result := inherited NormalizedName;
end;

function TPathDistribution.TypeName: string;
begin
  Result := 'PathDistribution';
end;

{ ---- Context and Prepared ---- }

function NewContext: TDistributionContext;
begin
  Result.Name := '';
  Result.HasName := False;
  Result.PathItems := nil;
  Result.HasPath := False;
end;

function ContextPath(const C: TDistributionContext): TStringArray;
begin
  if C.HasPath then
    Result := C.PathItems
  else
    Result := SysPath;
end;

function PreparedNormalize(const Name: string): string;
var
  I: Integer;
begin
  { re.sub(r"[-_.]+", "-", name).lower().replace('-', '_') }
  Result := '';
  I := 1;
  while I <= Length(Name) do
  begin
    if Name[I] in ['-', '_', '.'] then
    begin
      { a run of signs becomes one }
      while (I <= Length(Name)) and (Name[I] in ['-', '_', '.']) do
        Inc(I);
      Result := Result + '-';
    end
    else
    begin
      Result := Result + Name[I];
      Inc(I);
    end;
  end;
  Result := StringReplace(PyStr.Lower(Result), '-', '_', [rfReplaceAll]);
end;

function PreparedLegacyNormalize(const Name: string): string;
begin
  { old eggs keep the dots }
  Result := StringReplace(PyStr.Lower(Name), '-', '_', [rfReplaceAll]);
end;

function Prepare(const Name: string; HasName: Boolean): TPrepared;
begin
  Result.Name := Name;
  Result.HasName := HasName;
  Result.Normalized := '';
  Result.LegacyNormalized := '';
  if not HasName then
    Exit;
  Result.Normalized := PreparedNormalize(Name);
  Result.LegacyNormalized := PreparedLegacyNormalize(Name);
end;

{ __bool__ }
{ an empty name means all distributions }
function PreparedTrue(const P: TPrepared): Boolean;
begin
  Result := P.HasName and (P.Name <> '');
end;

{ ---- FastPath and Lookup ---- }

type
  { a FreezableDefaultDict(list) of paths }
  TPathGroups = record
    Keys: TStringArray;
    Paths: array of array of ISimplePath;
  end;

  TLookup = class
  private
    FInfos, FEggs: TPathGroups;
  public
    constructor Create(Path: TObject);
    function Search(const Prepared: TPrepared): TDistributionArray;
  end;

  TLookupEntry = record
    HasMtime: Boolean;
    Mtime: Double;
    Lookup: TLookup;
  end;

  { Micro-optimized class for searching a path for children. }
  TFastPath = class
  private
    FRoot: string;
    FZip: TZipPath;
    FZipRef: ITraversable;
    FLookups: array of TLookupEntry;
    procedure ClearLookups;
  public
    constructor Create(const ARoot: string);
    destructor Destroy; override;
    function JoinPath(const Child: string): ISimplePath;
    function Children: TStringArray;
    function ZipChildren: TStringArray;
    function Search(const Prepared: TPrepared): TDistributionArray;
    function Lookup(HasMtime: Boolean; Mtime: Double): TLookup;
    property Root: string read FRoot;
  end;

var
  FastPaths: TStringList = nil;

procedure GroupAdd(var G: TPathGroups; const Key: string;
  const P: ISimplePath);
var
  I: Integer;
begin
  I := IndexOfStr(G.Keys, Key);
  { a new key, with an empty list }
  if I < 0 then
  begin
    G.Keys := G.Keys + [Key];
    SetLength(G.Paths, Length(G.Keys));
    I := High(G.Keys);
  end;
  G.Paths[I] := G.Paths[I] + [P];
end;

function GroupGet(const G: TPathGroups; const Key: string):
  TDistributionArray;
var
  I, J: Integer;
begin
  Result := nil;
  I := IndexOfStr(G.Keys, Key);
  if I < 0 then
    Exit;
  for J := 0 to High(G.Paths[I]) do
    { a distribution is only made when it is asked for }
    Result := Result + [IDistribution(TPathDistribution.Create(
      G.Paths[I][J]))];
end;

function GroupAll(const G: TPathGroups): TDistributionArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(G.Keys) do
    Result := Result + GroupGet(G, G.Keys[I]);
end;

function EndsWith(const S, Suffix: string): Boolean;
begin
  { long enough, and the same end }
  Result := (Length(S) >= Length(Suffix)) and
    (Copy(S, Length(S) - Length(Suffix) + 1, MaxInt) = Suffix);
end;

{ str.rpartition('.')[0].partition('-')[0] }
function StemName(const Low: string): string;
var
  I: Integer;
begin
  Result := Low;
  { the ending of the folder first, then the version }
  I := LastDelimiter('.', Result);
  if I > 0 then
    Result := Copy(Result, 1, I - 1)
  else
    Result := '';
  I := Pos('-', Result);
  if I > 0 then
    Result := Copy(Result, 1, I - 1);
end;

constructor TLookup.Create(Path: TObject);
var
  FP: TFastPath;
  Base, Low, Name: string;
  BaseIsEgg: Boolean;
  Children: TStringArray;
  I: Integer;
begin
  inherited Create;
  FP := TFastPath(Path);
  { the path itself can be an egg }
  Base := PyStr.Lower(HostOsPath.BaseName(FP.Root));
  BaseIsEgg := EndsWith(Base, '.egg');
  Children := FP.Children;
  for I := 0 to High(Children) do
  begin
    Low := PyStr.Lower(Children[I]);
    { metadata next to the packages }
    if EndsWith(Low, '.dist-info') or EndsWith(Low, '.egg-info') then
    begin
      { rpartition is faster than splitext and suitable for this
        purpose. }
      Name := StemName(Low);
      GroupAdd(FInfos, PreparedNormalize(Name), FP.JoinPath(Children[I]));
    end
    { metadata inside an egg, which has its name outside }
    else if BaseIsEgg and (Low = 'egg-info') then
    begin
      Name := StemName(Base);
      GroupAdd(FEggs, PreparedLegacyNormalize(Name),
        FP.JoinPath(Children[I]));
    end;
  end;
end;

function TLookup.Search(const Prepared: TPrepared): TDistributionArray;
begin
  { both kinds, or everything without a name }
  if PreparedTrue(Prepared) then
    Result := GroupGet(FInfos, Prepared.Normalized) +
      GroupGet(FEggs, Prepared.LegacyNormalized)
  else
    Result := GroupAll(FInfos) + GroupAll(FEggs);
end;

constructor TFastPath.Create(const ARoot: string);
begin
  inherited Create;
  FRoot := ARoot;
end;

destructor TFastPath.Destroy;
begin
  ClearLookups;
  inherited Destroy;
end;

procedure TFastPath.ClearLookups;
var
  I: Integer;
begin
  for I := 0 to High(FLookups) do
    FLookups[I].Lookup.Free;
  FLookups := nil;
end;

function TFastPath.JoinPath(const Child: string): ISimplePath;
begin
  { set once the root has turned out to be a zip file }
  if FZip <> nil then
    Result := TZipSimplePath.Create(FZip.JoinPath([Child]) as TObject as
      TZipPath)
  else
    Result := TFileSimplePath.Create(PathCreate([FRoot, Child]));
end;

function TFastPath.Children: TStringArray;
var
  Dir: string;
begin
  Dir := FRoot;
  { an empty entry is the current folder }
  if Dir = '' then
    Dir := '.';
  try
    { a folder in most cases, then a zip file, else nothing }
    Exit(OsListdir(Dir));
  except
    on Exception do ;
  end;
  try
    Exit(ZipChildren);
  except
    on Exception do ;
  end;
  Result := nil;
end;

function TFastPath.ZipChildren: TStringArray;
var
  ZipPath: TZipPath;
  Names: TStringArray;
  I, J: Integer;
  Child: string;
begin
  { fails when it is no zip file }
  ZipPath := TZipPath.Create(TZipRoot.Create(FRoot));
  FZipRef := ZipPath;
  FZip := ZipPath;
  Names := ZipPath.Root.NameList;
  Result := nil;
  for I := 0 to High(Names) do
  begin
    Child := Names[I];
    { only the first part of each name, and once only }
    J := Pos('/', Child);
    if J > 0 then
      Child := Copy(Child, 1, J - 1);
    if IndexOfStr(Result, Child) < 0 then
      Result := Result + [Child];
  end;
end;

function TFastPath.Lookup(HasMtime: Boolean; Mtime: Double): TLookup;
var
  I: Integer;
  E: TLookupEntry;
begin
  { the same time of change means the same content }
  for I := 0 to High(FLookups) do
    if (FLookups[I].HasMtime = HasMtime) and
      (not HasMtime or (FLookups[I].Mtime = Mtime)) then
      Exit(FLookups[I].Lookup);
  E.HasMtime := HasMtime;
  E.Mtime := Mtime;
  E.Lookup := TLookup.Create(Self);
  FLookups := FLookups + [E];
  Result := E.Lookup;
end;

function TFastPath.Search(const Prepared: TPrepared): TDistributionArray;
var
  Mtime: Double;
  Has: Boolean;
begin
  { mtime: None, with the cache of lookup cleared, without os.stat }
  Has := True;
  Mtime := 0;
  try
    Mtime := OsStat(FRoot).st_mtime;
  except
    on Exception do
    begin
      Has := False;
      ClearLookups;
    end;
  end;
  Result := Lookup(Has, Mtime).Search(Prepared);
{ a new look at the folder only when its time has changed }
end;

{ FastPath(root): one object for each root }
function FastPathOf(const Root: string): TFastPath;
var
  I: Integer;
begin
  if FastPaths = nil then
  begin
    { kept for the whole program, as in Python }
    FastPaths := TStringList.Create;
    FastPaths.CaseSensitive := True;
    FastPaths.OwnsObjects := True;
  end;
  I := FastPaths.IndexOf(Root);
  if I < 0 then
    I := FastPaths.AddObject(Root, TFastPath.Create(Root));
  Result := TFastPath(FastPaths.Objects[I]);
end;

{ ---- MetadataPathFinder ---- }

function MetadataFindDistributions(const Context: TDistributionContext):
  TDistributionArray;
var
  Prepared: TPrepared;
  Paths: TStringArray;
  I: Integer;
begin
  { _search_paths: Find metadata directories in paths heuristically. }
  Prepared := Prepare(Context.Name, Context.HasName);
  Paths := ContextPath(Context);
  Result := nil;
  for I := 0 to High(Paths) do
    { in the order of the search path }
    Result := Result + FastPathOf(Paths[I]).Search(Prepared);
end;

procedure InvalidateMetadataCaches;
begin
  if FastPaths <> nil then
    { the list owns the objects, so this frees them }
    FastPaths.Clear;
end;

procedure InvalidateCaches;
begin
  Importlib.InvalidateCaches;
  InvalidateMetadataCaches;
end;

{ ---- the functions of the module ---- }

function Distribution(const DistributionName: string): IDistribution;
begin
  Result := TDistribution.FromName(DistributionName);
end;

function Distributions: TDistributionArray;
begin
  Result := TDistribution.Discover(NewContext);
end;

function Distributions(const Context: TDistributionContext):
  TDistributionArray;
begin
  Result := TDistribution.Discover(Context);
end;

function Metadata(const DistributionName: string): IPackageMetadata;
begin
  Result := TDistribution.FromName(DistributionName).Metadata;
end;

function Version(const DistributionName: string): TOptStr;
begin
  Result := Distribution(DistributionName).Version;
end;

{ _unique: unique_everseen by _normalized_name }
function Unique(const Dists: TDistributionArray): TDistributionArray;
var
  Seen: TStringArray;
  I: Integer;
  K: string;
begin
  Result := nil;
  Seen := nil;
  for I := 0 to High(Dists) do
  begin
    K := Dists[I].NormalizedName;
    { the first one on the path hides the others }
    if IndexOfStr(Seen, K) < 0 then
    begin
      Seen := Seen + [K];
      Result := Result + [Dists[I]];
    end;
  end;
end;

function EntryPoints(const Keys, Values: array of string): TEntryPoints;
var
  Dists: TDistributionArray;
  I: Integer;
  All: TEntryPoints;
begin
  All.Items := nil;
  { a hidden older version must not add its entries }
  Dists := Unique(Distributions);
  for I := 0 to High(Dists) do
    All.Items := All.Items + Dists[I].EntryPoints.Items;
  Result := EntryPointsSelect(All, Keys, Values);
end;

function EntryPoints: TEntryPoints;
begin
  Result := EntryPoints([], []);
end;

function Files(const DistributionName: string;
  out List: TPackagePathArray): Boolean;
begin
  Result := Distribution(DistributionName).Files(List);
end;

function Requires(const DistributionName: string;
  out Reqs: TStringArray): Boolean;
begin
  Result := Distribution(DistributionName).Requires(Reqs);
end;

function TopLevelDeclared(const Dist: IDistribution): TStringArray;
var
  Text: string;
begin
  if not Dist.ReadText('top_level.txt', Text) then
    Text := '';
  Result := SplitWhite(Text);
end;

function TopLevelInferred(const Dist: IDistribution): TStringArray;
var
  List: TPackagePathArray;
  I: Integer;
  Parts: TStringArray;
  Name: string;
  Found: Boolean;
begin
  Result := nil;
  if not Dist.Files(List) then
    Exit;
  for I := 0 to High(List) do
  begin
    Parts := PurePathParts(List[I].Path);
    { inside a folder: the folder is the package }
    if Length(Parts) > 1 then
    begin
      Name := Parts[0];
      Found := True;
    end
    else
      { a single file: its name without the ending }
      Name := GetModuleName(PurePathToString(List[I].Path), Found);
    { importable_name, and None filtered out }
    if Found and (Pos('.', Name) = 0) and (IndexOfStr(Result, Name) < 0) then
      Result := Result + [Name];
  end;
end;

procedure PackagesDistributions(out Packages: TStringArray;
  out Dists: TStringsArray);
var
  All: TDistributionArray;
  Pkgs: TStringArray;
  I, J, K: Integer;
begin
  Packages := nil;
  Dists := nil;
  All := Distributions;
  for I := 0 to High(All) do
  begin
    Pkgs := TopLevelDeclared(All[I]);
    { no such file, so guess from the list of files }
    if Pkgs = nil then
      Pkgs := TopLevelInferred(All[I]);
    for J := 0 to High(Pkgs) do
    begin
      K := IndexOfStr(Packages, Pkgs[J]);
      { a package that no other distribution has shown so far }
      if K < 0 then
      begin
        Packages := Packages + [Pkgs[J]];
        SetLength(Dists, Length(Packages));
        K := High(Packages);
      end;
      { more than one distribution can give the same package }
      Dists[K] := Dists[K] + [All[I].Metadata['Name'].S];
    end;
  end;
end;

finalization
  FastPaths.Free;
  GHost.Free;
  GPosix.Free;
end.
