unit ZipImport;

{ ZipImport - Pascal port of Python's zipimport module
  (subset).

  Ported from CPython 3.12 Lib/zipimport.py documented
  behaviour over ZipFileX: TZipImporter resolving
  archive paths with optional inner prefixes
  ('app.pyz/pkg' -> archive + 'pkg/'), find_spec for
  top-level modules, packages (__init__.py) and namespace
  package directories, get_source/get_filename/
  is_package/get_data/get_code with CPython
  ZipImportError/OSError messages.

  Documented gaps and adaptations:
  - find_spec only resolves top-level names relative to
    the importer's prefix (matching CPython, where
    dotted submodule resolution goes through the parent
    package's __path__ importer); dotted names return
    not-found.
  - GetCodeBytes returns source (or raw .pyc) bytes as
    a stand-in for compiled code objects (there is no
    Python bytecode compiler here); load_module is not
    ported (no Python execution).
  - get_source on a sourceless (.pyc-only) module raises
    ZipImportError "can't find module '...'" (CPython
    raises ImportError with a similar text).
  - Frozen importers and the zipimporter cache APIs are
    not ported. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, ZipFileX;

type
  EZipImportError = class(Exception);
  EZipImportOSError = class(EZipImportError);

  TModuleSpecInfo = record
    Found: Boolean;
    Name: string;
    Origin: string;
    HasOrigin: Boolean;
    IsNamespacePackage: Boolean;
    SubmoduleSearchLocations: TStringArray;
  end;

  TZipImporter = class
  private
    FArchive: string;
    FPrefix: string;
    FZip: TZipFile;
    function EntryExists(const ArcName: string): Boolean;
    function ResolveEntry(const FullName: string;
      out ArcName: string;
      out IsPackage: Boolean): Boolean;
  public
    constructor Create(const ArchivePath: string);
    destructor Destroy; override;
    function FindSpec(const FullName: string): TModuleSpecInfo;
    function GetSource(const FullName: string): string;
    function GetFilename(const FullName: string): string;
    function GetCodeBytes(const FullName: string): TByteArray;
    function IsPackage(const FullName: string): Boolean;
    function GetData(const Pathname: string): TByteArray;
    function Archive: string;
    function Prefix: string;
  end;

implementation

function SplitArchivePath(const Path: string;
  out ArchivePart, PrefixPart: string): Boolean;
var
  P: Integer;
  Candidate: string;
begin
  Result := False;
  ArchivePart := '';
  PrefixPart := '';
  if FileExists(Path) then
  begin
    ArchivePart := Path;
    Exit(True);
  end;
  P := Length(Path);
  while P > 1 do
  begin
    while (P > 0) and (Path[P] <> '/') do
      Dec(P);
    if P <= 0 then
      Break;
    Candidate := Copy(Path, 1, P - 1);
    if FileExists(Candidate) then
    begin
      ArchivePart := Candidate;
      PrefixPart := Copy(Path, P + 1, Length(Path) - P) + '/';
      Exit(True);
    end;
    Dec(P);
  end;
  Result := False;
end;

constructor TZipImporter.Create(const ArchivePath: string);
var
  Arc, Pref: string;
  FS: TFileStream;
begin
  inherited Create;
  if not SplitArchivePath(ArchivePath, Arc, Pref) then
    raise EZipImportError.Create('not a Zip file');
  FArchive := Arc;
  FPrefix := Pref;
  FS := TFileStream.Create(Arc, fmOpenRead or fmShareDenyNone);
  try
    FZip := TZipFile.CreateFromStream(FS, 'r');
  except
    FS.Free;
    raise EZipImportError.Create(Format(
      'can''t read Zip file: ''%s''', [Arc]));
  end;
end;

destructor TZipImporter.Destroy;
begin
  FZip.Free;
  inherited Destroy;
end;

function TZipImporter.EntryExists(const ArcName: string): Boolean;
var
  Names: TStringArray;
  I: Integer;
begin
  Result := False;
  FZip.NameList(Names);
  for I := 0 to High(Names) do
    if Names[I] = ArcName then
      Exit(True);
end;

function TZipImporter.ResolveEntry(const FullName: string;
  out ArcName: string;
  out IsPackage: Boolean): Boolean;
var
  Rel: string;
begin
  Result := False;
  IsPackage := False;
  ArcName := '';
  if Pos('.', FullName) > 0 then
    Exit(False);
  Rel := FPrefix + FullName;
  if EntryExists(Rel + '/__init__.py') then
  begin
    ArcName := Rel + '/__init__.py';
    IsPackage := True;
    Exit(True);
  end;
  if EntryExists(Rel + '/__init__.pyc') then
  begin
    ArcName := Rel + '/__init__.pyc';
    IsPackage := True;
    Exit(True);
  end;
  if EntryExists(Rel + '.py') then
  begin
    ArcName := Rel + '.py';
    Exit(True);
  end;
  if EntryExists(Rel + '.pyc') then
  begin
    ArcName := Rel + '.pyc';
    Exit(True);
  end;
  Result := False;
end;

function TZipImporter.FindSpec(
  const FullName: string): TModuleSpecInfo;
var
  ArcName: string;
  IsPkg: Boolean;
  DirEntry: string;
  Names: TStringArray;
  I: Integer;
begin
  Result.Found := False;
  Result.Name := FullName;
  Result.Origin := '';
  Result.HasOrigin := False;
  Result.IsNamespacePackage := False;
  Result.SubmoduleSearchLocations := nil;
  Result.Name := FullName;
  Result.Origin := '';
  Result.HasOrigin := False;
  Result.IsNamespacePackage := False;
  Result.SubmoduleSearchLocations := nil;
  if ResolveEntry(FullName, ArcName, IsPkg) then
  begin
    Result.Found := True;
    Result.Origin := FArchive + '/' + ArcName;
    Result.HasOrigin := True;
    if IsPkg then
    begin
      SetLength(Result.SubmoduleSearchLocations, 1);
      Result.SubmoduleSearchLocations[0] :=
        FArchive + '/' + Copy(ArcName, 1,
          Length(ArcName) - Length('__init__.py') - 1);
    end;
    Exit;
  end;
  { namespace package: directory with entries but no __init__ }
  DirEntry := FPrefix + FullName + '/';
  if EntryExists(DirEntry) or
    EntryExists(DirEntry + '__init__.py') then
  begin
    { __init__ case handled above; dir entry alone means
      namespace package when any entry exists under it }
  end;
  FZip.NameList(Names);
  for I := 0 to High(Names) do
    if Copy(Names[I], 1, Length(DirEntry)) = DirEntry then
    begin
      Result.Found := True;
      Result.IsNamespacePackage := True;
      SetLength(Result.SubmoduleSearchLocations, 1);
      Result.SubmoduleSearchLocations[0] :=
        FArchive + '/' + Copy(DirEntry, 1, Length(DirEntry) - 1);
      Exit;
    end;
end;

function TZipImporter.GetFilename(
  const FullName: string): string;
var
  ArcName: string;
  IsPkg: Boolean;
begin
  if not ResolveEntry(FullName, ArcName, IsPkg) then
    raise EZipImportError.Create(Format(
      'can''t find module ''%s''', [FullName]));
  Result := FArchive + '/' + ArcName;
end;

function TZipImporter.GetSource(
  const FullName: string): string;
var
  ArcName: string;
  IsPkg: Boolean;
  Data: TByteArray;
  I: Integer;
begin
  if not ResolveEntry(FullName, ArcName, IsPkg) then
    raise EZipImportError.Create(Format(
      'can''t find module ''%s''', [FullName]));
  if (Length(ArcName) >= 4) and
    (Copy(ArcName, Length(ArcName) - 3, 4) = '.pyc') then
    raise EZipImportError.Create(Format(
      'can''t find module ''%s''', [FullName]));
  Data := FZip.ReadBytes(ArcName);
  Result := '';
  SetLength(Result, Length(Data));
  for I := 0 to High(Data) do
    Result[I + 1] := Chr(Data[I]);
end;

function TZipImporter.GetCodeBytes(
  const FullName: string): TByteArray;
var
  ArcName: string;
  IsPkg: Boolean;
begin
  if not ResolveEntry(FullName, ArcName, IsPkg) then
    raise EZipImportError.Create(Format(
      'can''t find module ''%s''', [FullName]));
  Result := FZip.ReadBytes(ArcName);
end;

function TZipImporter.IsPackage(
  const FullName: string): Boolean;
var
  ArcName: string;
  IsPkg: Boolean;
begin
  if not ResolveEntry(FullName, ArcName, IsPkg) then
    raise EZipImportError.Create(Format(
      'can''t find module ''%s''', [FullName]));
  Result := IsPkg;
end;

function TZipImporter.GetData(
  const Pathname: string): TByteArray;
var
  Rel: string;
  ArcPrefix: string;
begin
  Rel := Pathname;
  ArcPrefix := FArchive + '/';
  if Copy(Rel, 1, Length(ArcPrefix)) = ArcPrefix then
    Rel := Copy(Rel, Length(ArcPrefix) + 1,
      Length(Rel) - Length(ArcPrefix));
  if (FPrefix <> '') and
    (Copy(Rel, 1, Length(FPrefix)) = FPrefix) then
    Rel := Copy(Rel, Length(FPrefix) + 1,
      Length(Rel) - Length(FPrefix));
  if not EntryExists(Rel) then
    raise EZipImportOSError.Create(Format(
      '[Errno 0] : ''%s''', [Rel]));
  Result := FZip.ReadBytes(Rel);
end;

function TZipImporter.Archive: string;
begin
  Result := FArchive;
end;

function TZipImporter.Prefix: string;
begin
  Result := FPrefix;
end;

end.
