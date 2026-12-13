unit Importlib;

{ Importlib - Pascal port of Python's importlib
  (subset: the finder/spec machinery of
  importlib.util + importlib.abc surface).

  Ported from CPython 3.12 Lib/importlib/: find_spec
  over an explicit path list (directories and zip
  archives via the ZipImport unit, namespace package
  portions), spec_from_file_location, cache_from_source
  / source_from_cache (PEP 3147 with the cpython-312
  tag), PEP 263 decode_source, get_source for source
  and zip specs, resolve_name for relative imports,
  and module_from_spec records. There is no Python
  execution engine in this port: exec_module and
  import_module raise a documented not-supported
  error instead of executing module code.

  Documented gaps:
  - Extension modules (.so) are not searched; .py is
    preferred over .pyc per directory like CPython's
    suffix order minus extensions.
  - sys.pycache_prefix is treated as unset (None):
    PYTHONPYCACHEPREFIX is not honored.
  - sys.flags.optimize is treated as 0 for
    cache_from_source defaults.
  - The directory-listing cache quirk of CPython's
    FileFinder (stale negative results until
    invalidate_caches) is not reproduced: searches
    always see the current filesystem.
  - Frozen/vendor importers are not modeled. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, Json;

type
  EImportLibError = class(Exception);
  EImportModuleNotFound = class(EImportLibError);
  EImportLibValueError = class(EImportLibError);
  EImportLibTypeError = class(EImportLibError);
  EImportSyntaxError = class(Exception)
  public
    Msg: string;
  end;

  TImpModuleSpec = record
    Found: Boolean;
    Name: string;
    Origin: string;
    HasOrigin: Boolean;
    LoaderKind: string; { 'source' | 'sourceless' |
      'zipimporter' | 'namespace' | '' }
    SearchLocations: TStringArray;
    HasSearchLocations: Boolean;
    Parent: string;
    Cached: string;
    HasCached: Boolean;
    ZipArchive: string;
  end;

  TImpModuleSpecArray = array of TImpModuleSpec;

function FindSpec(const Name: string;
  const PathList: TStringArray): TImpModuleSpec;
function SpecFromFileLocation(const AName,
  Location: string;
  const SearchLocations: TStringArray;
  HasSearchLocations: Boolean): TImpModuleSpec;
function CacheFromSource(const Path: string;
  DebugOverride: Integer = -1;
  const Optimization: string = '<unset>'): string;
function SourceFromCache(const Path: string): string;
function DecodeSource(const Bytes: TByteArray): string;
function ResolveName(const Name, Package: string): string;
function TryGetSource(const Spec: TImpModuleSpec;
  out Src: string): Boolean;
function ModuleFromSpec(const Spec: TImpModuleSpec): TJsonValue;
procedure InvalidateCaches;

implementation

uses
  Codecs, StringX, ZipImport;

const
  CACHE_TAG = 'cpython-312';
  PYCACHE_DIR = '__pycache__';

function EmptySpec: TImpModuleSpec;
begin
  Result := Default(TImpModuleSpec);
  Result.Found := False;
  Result.Name := '';
  Result.Origin := '';
  Result.HasOrigin := False;
  Result.LoaderKind := '';
  Result.SearchLocations := nil;
  Result.HasSearchLocations := False;
  Result.Parent := '';
  Result.Cached := '';
  Result.HasCached := False;
  Result.ZipArchive := '';
end;

function ParentOfName(const AName: string;
  IsPkg: Boolean): string;
var
  I: Integer;
begin
  if IsPkg then
    Exit(AName);
  I := Length(AName);
  while (I >= 1) and (AName[I] <> '.') do
    Dec(I);
  if I < 1 then
    Result := ''
  else
    Result := Copy(AName, 1, I - 1);
end;

function PathJoin2(const A, B: string): string;
begin
  if A = '' then
    Exit(B);
  if A[Length(A)] = '/' then
    Result := A + B
  else
    Result := A + '/' + B;
end;

function DirOfPath(const Path: string): string;
var
  I: Integer;
begin
  I := Length(Path);
  while (I >= 1) and (Path[I] <> '/') do
    Dec(I);
  if I < 1 then
    Result := ''
  else if I = 1 then
    Result := '/'
  else
    Result := Copy(Path, 1, I - 1);
end;

function BaseOfPath(const Path: string): string;
var
  I: Integer;
begin
  I := Length(Path);
  while (I >= 1) and (Path[I] <> '/') do
    Dec(I);
  if I < 1 then
    Result := Path
  else
    Result := Copy(Path, I + 1, Length(Path) - I);
end;

function HasSuffixCI(const S, Suffix: string): Boolean;
var
  LS, LF: string;
  I: Integer;
begin
  LS := LowerCase(S);
  LF := LowerCase(Suffix);
  Result := (Length(LS) >= Length(LF)) and
    (Copy(LS, Length(LS) - Length(LF) + 1,
    Length(LF)) = LF);
end;

function IsAlnumStr(const S: string): Boolean;
var
  I: Integer;
begin
  Result := S <> '';
  for I := 1 to Length(S) do
    if not ((S[I] in ['0'..'9']) or
      (S[I] in ['a'..'z']) or (S[I] in ['A'..'Z'])) then
      Exit(False);
end;

{ ---- cache_from_source / source_from_cache ---- }

function CacheFromSource(const Path: string;
  DebugOverride: Integer;
  const Optimization: string): string;
var
  Opt, Tag2, Head, Tail, Base, Sep, Rest: string;
  I: Integer;
  DotPos: Integer;
begin
  Opt := Optimization;
  if DebugOverride >= 0 then
  begin
    if Opt <> '<unset>' then
      raise EImportLibTypeError.Create(
        'debug_override or optimization must be set to None');
    if DebugOverride <> 0 then
      Opt := ''
    else
      Opt := '1';
  end;
  if Opt = '<unset>' then
    Opt := '';
  if (Opt <> '') and (not IsAlnumStr(Opt)) then
    raise EImportLibValueError.Create(Format(
      '%s is not alphanumeric', [PythonReprStr(Opt)]));
  Head := DirOfPath(Path);
  Tail := BaseOfPath(Path);
  DotPos := -1;
  for I := 1 to Length(Tail) do
    if Tail[I] = '.' then
      DotPos := I;
  if DotPos < 0 then
  begin
    Base := '';
    Sep := '';
    Rest := Tail;
  end
  else
  begin
    Base := Copy(Tail, 1, DotPos - 1);
    Sep := '.';
    Rest := Copy(Tail, DotPos + 1, Length(Tail) - DotPos);
  end;
  if Base = '' then
    Tag2 := Rest
  else
    Tag2 := Base;
  Tag2 := Tag2 + Sep + CACHE_TAG;
  if Opt <> '' then
    Tag2 := Tag2 + '.opt-' + Opt;
  Tag2 := Tag2 + '.pyc';
  Result := PathJoin2(PathJoin2(Head, PYCACHE_DIR), Tag2);
end;

function SourceFromCache(const Path: string): string;
var
  Head, Tail, Base: string;
  DotCount, I, D1, D2: Integer;
  OptPart: string;
begin
  Head := DirOfPath(Path);
  Tail := BaseOfPath(Path);
  if BaseOfPath(Head) <> PYCACHE_DIR then
    raise EImportLibValueError.Create(Format(
      '__pycache__ not bottom-level directory in %s',
      [PythonReprStr(Path)]));
  DotCount := 0;
  for I := 1 to Length(Tail) do
    if Tail[I] = '.' then
      Inc(DotCount);
  if (DotCount <> 2) and (DotCount <> 3) then
    raise EImportLibValueError.Create(Format(
      'expected only 2 or 3 dots in %s',
      [PythonReprStr(Tail)]));
  if DotCount = 3 then
  begin
    D1 := 0;
    D2 := 0;
    for I := Length(Tail) downto 1 do
      if Tail[I] = '.' then
      begin
        if D1 = 0 then
          D1 := I
        else if D2 = 0 then
          D2 := I;
      end;
    OptPart := Copy(Tail, D2 + 1, D1 - D2 - 1);
    if Copy(OptPart, 1, 4) <> 'opt-' then
      raise EImportLibValueError.Create(Format(
        'optimization portion of filename does not start with %s',
        [PythonReprStr('opt-')]));
    if not IsAlnumStr(Copy(OptPart, 5, Length(OptPart) - 4)) then
      raise EImportLibValueError.Create(Format(
        'optimization level %s is not an alphanumeric value',
        [PythonReprStr(OptPart)]));
  end;
  Base := '';
  for I := 1 to Length(Tail) do
  begin
    if Tail[I] = '.' then
      Break;
    Base := Base + Tail[I];
  end;
  Result := PathJoin2(DirOfPath(Head), Base + '.py');
end;

{ ---- decode_source (PEP 263) ---- }

function DecodingAbort(const Msg: string): string;
var
  E: EImportSyntaxError;
begin
  Result := '';
  E := EImportSyntaxError.Create(Msg);
  E.Msg := Msg;
  raise E;
end;

function LineBytesAt(const B: TByteArray;
  LineIdx: Integer): TByteArray;
var
  I, Cur: Integer;
  Start: Integer;
begin
  Result := nil;
  Cur := 0;
  Start := 0;
  I := 0;
  while I <= High(B) do
  begin
    if B[I] = 10 then
    begin
      if Cur = LineIdx then
      begin
        SetLength(Result, I - Start);
        if I > Start then
          Move(B[Start], Result[0], I - Start);
        Exit;
      end;
      Inc(Cur);
      Start := I + 1;
    end;
    Inc(I);
  end;
  if Cur = LineIdx then
  begin
    SetLength(Result, Length(B) - Start);
    if Length(Result) > 0 then
      Move(B[Start], Result[0], Length(Result));
  end;
end;

function ExtractEncodingCookie(const Line: TByteArray):
  string;
var
  S: string;
  I, P: Integer;
begin
  Result := '';
  S := '';
  for I := 0 to High(Line) do
    if Line[I] < 128 then
      S := S + Chr(Line[I])
    else
      S := S + ' ';
  { regex: ^[ \t\f]*#.*?coding[:=][ \t]*([-_.a-zA-Z0-9]+) }
  P := 1;
  while (P <= Length(S)) and (S[P] in [' ', #9, #12]) do
    Inc(P);
  if (P > Length(S)) or (S[P] <> '#') then
    Exit;
  I := P;
  while I <= Length(S) do
  begin
    if (Copy(S, I, 6) = 'coding') and
      (I + 6 <= Length(S)) and
      ((S[I + 6] = ':') or (S[I + 6] = '=')) then
    begin
      Inc(I, 7);
      while (I <= Length(S)) and (S[I] in [' ', #9]) do
        Inc(I);
      while (I <= Length(S)) and
        ((S[I] in ['a'..'z']) or (S[I] in ['A'..'Z']) or
        (S[I] in ['0'..'9']) or (S[I] = '-') or
        (S[I] = '_') or (S[I] = '.')) do
      begin
        Result := Result + S[I];
        Inc(I);
      end;
      Exit;
    end;
    Inc(I);
  end;
end;

function DecodeSource(const Bytes: TByteArray): string;
var
  Enc: string;
  Line0, Line1: TByteArray;
begin
  if (Length(Bytes) >= 3) and (Bytes[0] = $EF) and
    (Bytes[1] = $BB) and (Bytes[2] = $BF) then
  begin
    try
      Exit(CodecDecodeBytes(Bytes, 'utf-8-sig', 'strict'));
    except
      on E: Exception do
        DecodingAbort('invalid or missing encoding declaration');
    end;
  end;
  Enc := '';
  Line0 := LineBytesAt(Bytes, 0);
  Enc := ExtractEncodingCookie(Line0);
  if Enc = '' then
  begin
    Line1 := LineBytesAt(Bytes, 1);
    Enc := ExtractEncodingCookie(Line1);
  end;
  if Enc = '' then
    Enc := 'utf-8';
  try
    Result := CodecDecodeBytes(Bytes, Enc, 'strict');
  except
    on E: ECodecsLookupError do
      Result := DecodingAbort('unknown encoding: ' + Enc);
    on E: Exception do
      Result := DecodingAbort(
        'invalid or missing encoding declaration');
  end;
end;

{ ---- spec construction ---- }

function FinishSpec(var Spec: TImpModuleSpec;
  const AName, AOrigin: string;
  HasOrigin: Boolean;
  const ALoader: string;
  const Locations: TStringArray;
  HasLocations: Boolean): TImpModuleSpec;
begin
  Spec.Found := True;
  Spec.Name := AName;
  Spec.Origin := AOrigin;
  Spec.HasOrigin := HasOrigin;
  Spec.LoaderKind := ALoader;
  Spec.SearchLocations := Locations;
  Spec.HasSearchLocations := HasLocations;
  Spec.Parent := ParentOfName(AName, HasLocations);
  if HasOrigin and (ALoader = 'source') then
  begin
    Spec.Cached := CacheFromSource(AOrigin);
    Spec.HasCached := True;
  end
  else if HasOrigin and (ALoader = 'sourceless') then
  begin
    Spec.Cached := AOrigin;
    Spec.HasCached := True;
  end
  else
  begin
    Spec.Cached := '';
    Spec.HasCached := False;
  end;
  Result := Spec;
end;

function SpecFromFileLocation(const AName,
  Location: string;
  const SearchLocations: TStringArray;
  HasSearchLocations: Boolean): TImpModuleSpec;
var
  Spec: TImpModuleSpec;
  Loader: string;
begin
  Spec := EmptySpec;
  Loader := '';
  if HasSuffixCI(Location, '.py') then
    Loader := 'source'
  else if HasSuffixCI(Location, '.pyc') then
    Loader := 'sourceless';
  if Loader = '' then
  begin
    if HasSearchLocations then
      Loader := 'source'
    else
      Exit(Spec);
  end;
  Result := FinishSpec(Spec, AName, Location, True,
    Loader, SearchLocations, HasSearchLocations);
end;

{ ---- finder ---- }

function SplitZipLocation(const Loc: string;
  out Archive, Rest: string): Boolean;
var
  I, P1, P2: Integer;
begin
  Result := False;
  Archive := '';
  Rest := '';
  P1 := Pos('.zip/', Loc);
  P2 := Pos('.pyz/', Loc);
  if (P1 = 0) or ((P2 > 0) and (P2 < P1)) then
    P1 := P2;
  if P1 = 0 then
    Exit;
  I := P1 + 4;
  Archive := Copy(Loc, 1, I - 1);
  Rest := Copy(Loc, I + 1, Length(Loc) - I);
  Result := True;
end;

function IsZipFileEntry(const Entry: string): Boolean;
begin
  Result := FileExists(Entry) and
    (HasSuffixCI(Entry, '.zip') or
    HasSuffixCI(Entry, '.pyz') or
    HasSuffixCI(Entry, '.egg'));
end;

function SearchInLocations(const FullName,
  Leaf: string;
  const Locations: TStringArray;
  const ParentName: string;
  var NamespacePortions: TStringArray): TImpModuleSpec;
var
  Spec: TImpModuleSpec;
  I: Integer;
  Entry, Base, PkgDir: string;
  ZI: TZipImporter;
  ZSpec: TModuleSpecInfo;
  Archive, Rest: string;
begin
  Result := EmptySpec;
  for I := 0 to High(Locations) do
  begin
    Entry := Locations[I];
    if SplitZipLocation(Entry, Archive, Rest) or
      IsZipFileEntry(Entry) then
    begin
      if SplitZipLocation(Entry, Archive, Rest) then
      begin
        { subpackage inside zip: prefix = Rest + '/' }
        ZI := TZipImporter.Create(Archive);
        try
          ZSpec := ZI.FindSpec(FullName);
        finally
          ZI.Free;
        end;
      end
      else
      begin
        ZI := TZipImporter.Create(Entry);
        try
          ZSpec := ZI.FindSpec(FullName);
        finally
          ZI.Free;
        end;
        Archive := Entry;
      end;
      if ZSpec.Found then
      begin
        Spec := EmptySpec;
        Spec.ZipArchive := Archive;
        if ZSpec.IsNamespacePackage then
        begin
          Result := FinishSpec(Spec, FullName, '', False,
            'namespace', ZSpec.SubmoduleSearchLocations,
            True);
          Result.ZipArchive := Archive;
        end
        else
          Result := FinishSpec(Spec, FullName,
            ZSpec.Origin, ZSpec.HasOrigin, 'zipimporter',
            ZSpec.SubmoduleSearchLocations,
            Length(ZSpec.SubmoduleSearchLocations) > 0);
        Result.ZipArchive := Archive;
        Exit;
      end;
      Continue;
    end;
    if not DirectoryExists(Entry) then
      Continue;
    Base := PathJoin2(Entry, Leaf);
    { package directory }
    PkgDir := Base;
    if DirectoryExists(PkgDir) then
    begin
      if FileExists(PathJoin2(PkgDir, '__init__.py')) then
      begin
        Spec := EmptySpec;
        Exit(FinishSpec(Spec, FullName,
          PathJoin2(PkgDir, '__init__.py'), True, 'source',
          [PkgDir], True));
      end;
      if FileExists(PathJoin2(PkgDir, '__init__.pyc')) then
      begin
        Spec := EmptySpec;
        Exit(FinishSpec(Spec, FullName,
          PathJoin2(PkgDir, '__init__.pyc'), True,
          'sourceless', [PkgDir], True));
      end;
      { namespace portion }
      SetLength(NamespacePortions,
        Length(NamespacePortions) + 1);
      NamespacePortions[High(NamespacePortions)] := PkgDir;
      Continue;
    end;
    if FileExists(Base + '.py') then
    begin
      Spec := EmptySpec;
      Exit(FinishSpec(Spec, FullName, Base + '.py', True,
        'source', nil, False));
    end;
    if FileExists(Base + '.pyc') then
    begin
      Spec := EmptySpec;
      Exit(FinishSpec(Spec, FullName, Base + '.pyc', True,
        'sourceless', nil, False));
    end;
  end;
end;

function LeafParentName(const FullName: string): string; forward;
function LeafParentLeaf(const Leaf: string): string; forward;

function FindSpecRec(const FullName: string;
  const PathList: TStringArray): TImpModuleSpec;
var
  DotPos: Integer;
  ParentName, Leaf: string;
  ParentSpec: TImpModuleSpec;
  Portions: TStringArray;
  Spec: TImpModuleSpec;
begin
  DotPos := Pos('.', FullName);
  if DotPos < 1 then
  begin
    Portions := nil;
    Spec := SearchInLocations(FullName, FullName,
      PathList, '', Portions);
    if Spec.Found then
      Exit(Spec);
    if Length(Portions) > 0 then
    begin
      Spec := EmptySpec;
      Exit(FinishSpec(Spec, FullName, '', False,
        'namespace', Portions, True));
    end;
    Exit(EmptySpec);
  end;
  ParentName := Copy(FullName, 1, DotPos - 1);
  Leaf := Copy(FullName, DotPos + 1, Length(FullName) - DotPos);
  ParentSpec := FindSpecRec(ParentName, PathList);
  if not ParentSpec.Found then
    raise EImportModuleNotFound.Create(Format(
      'No module named ''%s''', [ParentName]));
  if not ParentSpec.HasSearchLocations then
    raise EImportModuleNotFound.Create(Format(
      '__path__ attribute not found on ''%s'' while ' +
      'trying to find ''%s''', [LeafParentName(FullName),
      FullName]));
  Portions := nil;
  Spec := SearchInLocations(FullName,
    LeafParentLeaf(Leaf), ParentSpec.SearchLocations,
    ParentName, Portions);
  if Spec.Found then
    Exit(Spec);
  if Length(Portions) > 0 then
  begin
    Spec := EmptySpec;
    Exit(FinishSpec(Spec, FullName, '', False,
      'namespace', Portions, True));
  end;
  Result := EmptySpec;
end;

function LeafParentName(const FullName: string): string;
var
  I: Integer;
begin
  I := Length(FullName);
  while (I >= 1) and (FullName[I] <> '.') do
    Dec(I);
  if I < 1 then
    Result := FullName
  else
    Result := Copy(FullName, 1, I - 1);
end;

function LeafParentLeaf(const Leaf: string): string;
var
  I: Integer;
begin
  I := Pos('.', Leaf);
  if I < 1 then
    Result := Leaf
  else
    Result := Copy(Leaf, 1, I - 1);
end;

function FindSpec(const Name: string;
  const PathList: TStringArray): TImpModuleSpec;
begin
  Result := FindSpecRec(Name, PathList);
end;

{ ---- source access / module records ---- }

function ReadAllText(const Path: string): string;
var
  MS: TMemoryStream;
begin
  MS := TMemoryStream.Create;
  try
    MS.LoadFromFile(Path);
    SetLength(Result, MS.Size);
    if MS.Size > 0 then
    begin
      MS.Position := 0;
      MS.Read(Result[1], MS.Size);
    end;
  finally
    MS.Free;
  end;
end;

function TryGetSource(const Spec: TImpModuleSpec;
  out Src: string): Boolean;
var
  ZI: TZipImporter;
  ArcName: string;
begin
  Src := '';
  Result := False;
  if not Spec.Found then
    Exit;
  if Spec.LoaderKind = 'source' then
  begin
    if not Spec.HasOrigin then
      Exit;
    if Spec.ZipArchive <> '' then
    begin
      { origin is archive + '/' + arcname }
      ArcName := Copy(Spec.Origin, Length(Spec.ZipArchive) + 2,
        Length(Spec.Origin) - Length(Spec.ZipArchive) - 1);
      ZI := TZipImporter.Create(Spec.ZipArchive);
      try
        Src := ZI.GetSource(Spec.Name);
      finally
        ZI.Free;
      end;
      Exit(True);
    end;
    Src := ReadAllText(Spec.Origin);
    Exit(True);
  end;
  if Spec.LoaderKind = 'zipimporter' then
  begin
    ZI := TZipImporter.Create(Spec.ZipArchive);
    try
      Src := ZI.GetSource(Spec.Name);
    finally
      ZI.Free;
    end;
    Exit(True);
  end;
  { sourceless / namespace: no source available }
end;

function ModuleFromSpec(
  const Spec: TImpModuleSpec): TJsonValue;
var
  Keys: TStringArray;
  Vals: TJsonValueArray;
  I: Integer;

  procedure AddF(const K: string; const V: TJsonValue);
  begin
    SetLength(Keys, Length(Keys) + 1);
    SetLength(Vals, Length(Vals) + 1);
    Keys[High(Keys)] := K;
    Vals[High(Vals)] := V;
  end;

  function StrOrNull(const S: string;
    Present: Boolean): TJsonValue;
  begin
    if Present then
      Result := JsonString(S)
    else
      Result := JsonNull;
  end;

var
  LocArr: TJsonValueArray;
begin
  Keys := nil;
  Vals := nil;
  AddF('__name__', JsonString(Spec.Name));
  if Spec.HasOrigin then
    AddF('__file__', JsonString(Spec.Origin));
  if Spec.HasCached then
    AddF('__cached__', JsonString(Spec.Cached));
  AddF('__loader__', JsonString(Spec.LoaderKind));
  AddF('__package__', JsonString(Spec.Parent));
  if Spec.HasSearchLocations then
  begin
    LocArr := nil;
    for I := 0 to High(Spec.SearchLocations) do
    begin
      SetLength(LocArr, Length(LocArr) + 1);
      LocArr[High(LocArr)] :=
        JsonString(Spec.SearchLocations[I]);
    end;
    AddF('__path__', JsonArray(LocArr));
  end;
  Result := JsonObject(Keys, Vals);
end;

function ResolveName(const Name, Package: string): string;
var
  Level, I: Integer;
  Base, Seg: string;
  Parts: TStringArray;
  P: Integer;
begin
  Level := 0;
  while (Level < Length(Name)) and
    (Name[Level + 1] = '.') do
    Inc(Level);
  if Level = 0 then
    Exit(Name);
  if Package = '' then
    raise EImportLibError.Create(Format(
      'no package specified for %s (required for relative module names)',
      [PythonReprStr(Name)]));
  Base := Package;
  { split package into parts }
  Parts := nil;
  P := 1;
  while P <= Length(Base) do
  begin
    Seg := '';
    while (P <= Length(Base)) and (Base[P] <> '.') do
    begin
      Seg := Seg + Base[P];
      Inc(P);
    end;
    SetLength(Parts, Length(Parts) + 1);
    Parts[High(Parts)] := Seg;
    Inc(P);
  end;
  if Level > Length(Parts) then
    raise EImportLibError.Create(
      'attempted relative import beyond top-level package');
  { drop (Level-1) trailing parts: leading '..' goes to parent }
  for I := 0 to Level - 2 do
    SetLength(Parts, Length(Parts) - 1);
  Result := '';
  for I := 0 to High(Parts) do
  begin
    if I > 0 then
      Result := Result + '.';
    Result := Result + Parts[I];
  end;
  if Length(Name) > Level then
  begin
    if Result <> '' then
      Result := Result + '.';
    Result := Result + Copy(Name, Level + 1,
      Length(Name) - Level);
  end;
end;

procedure InvalidateCaches;
begin
  { this port keeps no directory-listing cache;
    provided for API parity with CPython }
end;

end.
