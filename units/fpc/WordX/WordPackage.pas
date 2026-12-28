unit WordPackage;

{ WordPackage - the file around a Word document: a ZIP file with parts,
  such as the text, the styles and the pictures, which refer to each other.

  A part of WordX; see there. It serves for finding a part that WordX has
  no words for:

    for Part in Doc.Package.Parts do
      WriteLn(Part.Name, ' ', Part.ContentType);

  Translated from the folders opc and parts and from package.py of the
  package python-docx 1.2.0 (MIT; see NOTICE.md and
  LICENSE-python-docx.txt).

  Adaptations:
  - The kinds of parts are one class; Xml is the tree of the parts that
    WordX changes, and nil for the others, whose Data goes into the new
    file as it came.
  - Pictures are the same if their bytes are; python-docx compares the
    SHA1 values. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, ZipFileX, Base64X, PyIO,
  WordXml, WordImages;

const
  { kinds of relationships }
  REL_COMMENTS = 'http://schemas.openxmlformats.org/officeDocument/2006/' +
    'relationships/comments';
  REL_CORE_PROPERTIES = 'http://schemas.openxmlformats.org/package/2006/' +
    'relationships/metadata/core-properties';
  REL_FOOTER = 'http://schemas.openxmlformats.org/officeDocument/2006/' +
    'relationships/footer';
  REL_HEADER = 'http://schemas.openxmlformats.org/officeDocument/2006/' +
    'relationships/header';
  REL_HYPERLINK = 'http://schemas.openxmlformats.org/officeDocument/' +
    '2006/relationships/hyperlink';
  REL_IMAGE = 'http://schemas.openxmlformats.org/officeDocument/2006/' +
    'relationships/image';
  REL_NUMBERING = 'http://schemas.openxmlformats.org/officeDocument/' +
    '2006/relationships/numbering';
  REL_OFFICE_DOCUMENT = 'http://schemas.openxmlformats.org/' +
    'officeDocument/2006/relationships/officeDocument';
  REL_SETTINGS = 'http://schemas.openxmlformats.org/officeDocument/2006/' +
    'relationships/settings';
  REL_STYLES = 'http://schemas.openxmlformats.org/officeDocument/2006/' +
    'relationships/styles';

  { kinds of parts }
  TYPE_CORE_PROPERTIES =
    'application/vnd.openxmlformats-package.core-properties+xml';
  WORD_TYPE = 'application/vnd.openxmlformats-officedocument.' +
    'wordprocessingml.';
  TYPE_COMMENTS = WORD_TYPE + 'comments+xml';
  TYPE_DOCUMENT = WORD_TYPE + 'document.main+xml';
  TYPE_FOOTER = WORD_TYPE + 'footer+xml';
  TYPE_HEADER = WORD_TYPE + 'header+xml';
  TYPE_NUMBERING = WORD_TYPE + 'numbering+xml';
  TYPE_SETTINGS = WORD_TYPE + 'settings+xml';
  TYPE_STYLES = WORD_TYPE + 'styles+xml';

type
  { the file is not there, or is not a Word document }
  EWordFileError = class(EPyValueError);

  TWordPackage = class;
  TWordPart = class;
  TWordParts = array of TWordPart;

  TWordRelation = record
    Id: string;
    Kind: string;
    { the part, or nil and an address outside of the file }
    Part: TWordPart;
    Address: string;
  end;

  { what a part, or the whole file, refers to }
  TWordRelations = class
  private
    FFolder: string;
    FItems: array of TWordRelation;
    function GetItem(Index: Integer): TWordRelation;
    function NewId: string;
  public
    constructor Create(const AFolder: string);
    function Count: Integer;
    { -1 if there is none }
    function IndexOf(const Id: string): Integer;
    function ById(const Id: string): TWordRelation;
    { EPyKeyError without one, EPyValueError with several }
    function PartOfKind(const Kind: string): TWordPart;
    function HasKind(const Kind: string): Boolean;
    procedure Add(const Kind: string; Part: TWordPart; const Address,
      Id: string);
    { the id of the relationship, which is made if it is not there }
    function RelateTo(const Kind: string; Part: TWordPart): string;
    function RelateToAddress(const Kind, Address: string): string;
    procedure Drop(const Id: string);
    { how the file tells the target }
    function Target(Index: Integer): string;
    function Xml: string;
    property Items[Index: Integer]: TWordRelation read GetItem; default;
  end;

  TWordPart = class
  private
    FPackage: TWordPackage;
    FName, FContentType: string;
    FXml: TWordXml;
    FData: RawByteString;
    FRelations: TWordRelations;
    FImage: TWordImage;
    FHasImage: Boolean;
    function GetData: RawByteString;
  public
    constructor Create(APackage: TWordPackage; const AName, AType: string;
      const AData: RawByteString; WithTree: Boolean);
    destructor Destroy; override;
    { of a part that is a picture }
    function Image: TWordImage;
    { drops the relationship if the text does not use it any more }
    procedure DropRelation(const Id: string);
    { such as /word/document.xml }
    property Name: string read FName write FName;
    property ContentType: string read FContentType;
    property Package: TWordPackage read FPackage;
    property Xml: TWordXml read FXml;
    property Data: RawByteString read GetData;
    property Relations: TWordRelations read FRelations;
  end;

  TWordPackage = class
  private
    FAll: TFPList;
    FOwner: TObject;
    FRelations: TWordRelations;
    FImages: TWordParts;
    procedure GatherImages;
    function ImageName(const Ext: string): string;
  public
    { the empty document that comes with the unit }
    constructor CreateDefault;
    { a file, or a folder with the parts of one }
    constructor CreateFromFile(const FileName: string);
    constructor CreateFromData(const Data: RawByteString);
    destructor Destroy; override;
    { those that can be reached; only these are saved }
    function Parts: TWordParts;
    function MainPart: TWordPart;
    { a new part that nothing refers to yet; Before and After stand around
      its number }
    function AddPart(const Before, After, ContentType: string;
      const Data: RawByteString): TWordPart;
    { the part for this picture, which is made if it is not there }
    function PartForImage(const Image: TWordImage): TWordPart;
    procedure SaveToStream(Stream: TStream);
    procedure SaveToFile(const FileName: string);
    property Relations: TWordRelations read FRelations;
    { for the user of the package }
    property Owner: TObject read FOwner write FOwner;
  end;

{ the text of default-comments.xml and so on }
function TemplateOf(const Name: string): string;

implementation

{$I word_templates.inc}

function TemplateOf(const Name: string): string;
begin
  case Name of
    'comments': Result := DEFAULT_COMMENTS;
    'footer': Result := DEFAULT_FOOTER;
    'header': Result := DEFAULT_HEADER;
    'settings': Result := DEFAULT_SETTINGS;
    'styles': Result := DEFAULT_STYLES;
  else
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create('''' + Name + '''');
  end;
end;

{ ---- names of parts ---- }

function FolderOf(const Name: string): string;
var
  I: Integer;
begin
  I := Length(Name);
  while (I > 0) and (Name[I] <> '/') do
    Dec(I);
  if I <= 1 then
    Result := '/'
  else
    Result := System.Copy(Name, 1, I - 1);
end;

function FileOf(const Name: string): string;
var
  I: Integer;
begin
  I := Length(Name);
  while (I > 0) and (Name[I] <> '/') do
    Dec(I);
  Result := System.Copy(Name, I + 1, Length(Name));
end;

{ of the file name; without the dot }
function ExtensionOf(const Name: string): string;
var
  S: string;
  I: Integer;
begin
  S := FileOf(Name);
  Result := '';
  I := Length(S);
  while (I > 1) and (S[I] <> '.') do
    Dec(I);
  if I > 1 then
    Result := System.Copy(S, I + 1, Length(S));
end;

function RelationsName(const Name: string): string;
begin
  Result := FolderOf(Name);
  if Result <> '/' then
    Result := Result + '/';
  Result := Result + '_rels/' + FileOf(Name) + '.rels';
end;

function Pieces(const S: string): TStringArray;
var
  I, Start, N: Integer;
begin
  Result := nil;
  N := 0;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = '/') then
    begin
      if I > Start then
      begin
        SetLength(Result, N + 1);
        Result[N] := System.Copy(S, Start, I - Start);
        Inc(N);
      end;
      Start := I + 1;
    end;
end;

{ from_rel_ref: the name that a target means, seen from Folder }
function Resolved(const Folder, Target: string): string;
var
  P, Keep: TStringArray;
  I, N: Integer;
begin
  if (Target <> '') and (Target[1] = '/') then
    P := Pieces(Target)
  else
    P := Pieces(Folder + '/' + Target);
  Keep := nil;
  SetLength(Keep, Length(P));
  N := 0;
  for I := 0 to High(P) do
    if P[I] = '..' then
    begin
      if N > 0 then
        Dec(N);
    end
    else if P[I] <> '.' then
    begin
      Keep[N] := P[I];
      Inc(N);
    end;
  Result := '';
  for I := 0 to N - 1 do
    Result := Result + '/' + Keep[I];
  if Result = '' then
    Result := '/';
end;

{ relative_ref: the way from Folder to the part }
function RelativeTo(const Folder, Name: string): string;
var
  A, B: TStringArray;
  I, Same: Integer;
begin
  A := Pieces(Folder);
  B := Pieces(Name);
  Same := 0;
  while (Same < Length(A)) and (Same < Length(B)) and
    (A[Same] = B[Same]) do
    Inc(Same);
  Result := '';
  for I := Same to High(A) do
    Result := Result + '../';
  for I := Same to High(B) do
  begin
    Result := Result + B[I];
    if I < High(B) then
      Result := Result + '/';
  end;
end;

{ the number at the end of image12 in /word/media/image12.png; 0 without }
function NumberOf(const Name: string): Integer;
var
  S: string;
  I, Start: Integer;
begin
  Result := 0;
  S := FileOf(Name);
  I := 1;
  while (I <= Length(S)) and (S[I] in ['a'..'z', 'A'..'Z']) do
    Inc(I);
  Start := I;
  if (I = 1) or (I > Length(S)) or not (S[I] in ['1'..'9']) then
    Exit;
  while (I <= Length(S)) and (S[I] in ['0'..'9']) do
    Inc(I);
  Result := StrToIntDef(System.Copy(S, Start, I - Start), 0);
end;

{ ---- TWordRelations ---- }

constructor TWordRelations.Create(const AFolder: string);
begin
  inherited Create;
  FFolder := AFolder;
end;

function TWordRelations.Count: Integer;
begin
  Result := Length(FItems);
end;

function TWordRelations.GetItem(Index: Integer): TWordRelation;
begin
  Result := FItems[Index];
end;

function TWordRelations.IndexOf(const Id: string): Integer;
begin
  Result := High(FItems);
  while (Result >= 0) and (FItems[Result].Id <> Id) do
    Dec(Result);
end;

function TWordRelations.ById(const Id: string): TWordRelation;
var
  I: Integer;
begin
  I := IndexOf(Id);
  if I < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create('''' + Id + '''');
  Result := FItems[I];
end;

function TWordRelations.HasKind(const Kind: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(FItems) do
    if FItems[I].Kind = Kind then
      Exit(True);
  Result := False;
end;

function TWordRelations.PartOfKind(const Kind: string): TWordPart;
var
  I, Found: Integer;
begin
  Found := -1;
  for I := 0 to High(FItems) do
    if FItems[I].Kind = Kind then
    begin
      if Found >= 0 then
        { DOWNPORT: raise -> error code }
        raise EPyValueError.Create('multiple relationships of type ''' +
          Kind + ''' in collection');
      Found := I;
    end;
  if Found < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create('no relationship of type ''' + Kind +
      ''' in collection');
  Result := FItems[Found].Part;
  if Result = nil then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('the target of the relationship ' +
      FItems[Found].Id + ' is outside of the file');
end;

{ the lowest number that is free }
function TWordRelations.NewId: string;
var
  N: Integer;
begin
  N := 1;
  repeat
    Result := 'rId' + IntToStr(N);
    Inc(N);
  until IndexOf(Result) < 0;
end;

procedure TWordRelations.Add(const Kind: string; Part: TWordPart;
  const Address, Id: string);
var
  I: Integer;
begin
  I := IndexOf(Id);
  if I < 0 then
  begin
    I := Length(FItems);
    SetLength(FItems, I + 1);
  end;
  FItems[I].Id := Id;
  FItems[I].Kind := Kind;
  FItems[I].Part := Part;
  FItems[I].Address := Address;
end;

function TWordRelations.RelateTo(const Kind: string; Part: TWordPart):
  string;
var
  I: Integer;
begin
  for I := 0 to High(FItems) do
    if (FItems[I].Kind = Kind) and (FItems[I].Part = Part) then
      Exit(FItems[I].Id);
  Result := NewId;
  Add(Kind, Part, '', Result);
end;

function TWordRelations.RelateToAddress(const Kind, Address: string):
  string;
var
  I: Integer;
begin
  for I := 0 to High(FItems) do
    if (FItems[I].Kind = Kind) and (FItems[I].Part = nil) and
      (FItems[I].Address = Address) then
      Exit(FItems[I].Id);
  Result := NewId;
  Add(Kind, nil, Address, Result);
end;

procedure TWordRelations.Drop(const Id: string);
var
  I, J: Integer;
begin
  I := IndexOf(Id);
  if I < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create('''' + Id + '''');
  for J := I to High(FItems) - 1 do
    FItems[J] := FItems[J + 1];
  SetLength(FItems, Length(FItems) - 1);
end;

function TWordRelations.Target(Index: Integer): string;
begin
  if FItems[Index].Part = nil then
    Result := FItems[Index].Address
  else
    Result := RelativeTo(FFolder, FItems[Index].Part.Name);
end;

function TWordRelations.Xml: string;
var
  I: Integer;
begin
  Result := '<?xml version=''1.0'' encoding=''UTF-8'' ' +
    'standalone=''yes''?>'#10'<Relationships xmlns="' +
    WordXml.NamespaceOf('pr') + '"';
  if FItems = nil then
  begin
    Result := Result + '/>';
    Exit;
  end;
  Result := Result + '>';
  for I := 0 to High(FItems) do
  begin
    Result := Result + '<Relationship Id="' +
      WordXml.EscapeAttribute(FItems[I].Id) + '" Type="' +
      WordXml.EscapeAttribute(FItems[I].Kind) + '" Target="' +
      WordXml.EscapeAttribute(Target(I)) + '"';
    if FItems[I].Part = nil then
      Result := Result + ' TargetMode="External"';
    Result := Result + '/>';
  end;
  Result := Result + '</Relationships>';
end;

{ ---- TWordPart ---- }

constructor TWordPart.Create(APackage: TWordPackage; const AName,
  AType: string; const AData: RawByteString; WithTree: Boolean);
begin
  inherited Create;
  FPackage := APackage;
  APackage.FAll.Add(Self);
  FName := AName;
  FContentType := AType;
  FRelations := TWordRelations.Create(FolderOf(AName));
  if WithTree then
    FXml := TWordXml.Create(AData, Self)
  else
    FData := AData;
end;

destructor TWordPart.Destroy;
begin
  FXml.Free;
  FRelations.Free;
  inherited Destroy;
end;

function TWordPart.GetData: RawByteString;
begin
  if FXml <> nil then
    Result := FXml.Serialize
  else
    Result := FData;
end;

function TWordPart.Image: TWordImage;
begin
  if not FHasImage then
  begin
    FImage := WordImages.ReadImage(FData);
    FHasImage := True;
  end;
  Result := FImage;
end;

procedure TWordPart.DropRelation(const Id: string);
var
  All: TWordNodes;
  I, Used: Integer;
begin
  Used := 0;
  if FXml <> nil then
  begin
    if FXml.Root.Get('r:id') = Id then
      Inc(Used);
    All := FXml.Root.Descendants('');
    for I := 0 to High(All) do
      if All[I].Get('r:id') = Id then
        Inc(Used);
  end;
  if Used < 2 then
    FRelations.Drop(Id);
end;

{ ---- reading a file ---- }

type
  { _ContentTypeMap; the names do not care about capitals }
  TTypeMap = class
  private
    FNames, FTypes: TStringList;
  public
    constructor Create(const Data: RawByteString);
    destructor Destroy; override;
    function TypeOf(const Name: string): string;
  end;

  TPackageReader = class
  private
    FZip: TZipFile;
    FFolder: string;
    FPackage: TWordPackage;
    FTypes: TTypeMap;
    FParts: TWordParts;
    FNames: TStringArray;
    function Has(const Name: string): Boolean;
    function Read(const Name: string): RawByteString;
    procedure ReadRelations(Relations: TWordRelations; const Name,
      Folder: string; Load: Boolean);
    procedure Walk(const Name, Folder: string);
    function PartNamed(const Name: string): TWordPart;
  public
    constructor Create(APackage: TWordPackage; AZip: TZipFile;
      const AFolder: string);
    destructor Destroy; override;
    procedure Run;
  end;

constructor TTypeMap.Create(const Data: RawByteString);
var
  X: TWordXml;
  L: TWordNodes;
  I: Integer;

  procedure Put(const Name, AType: string);
  var
    K: Integer;
  begin
    K := FNames.IndexOf(LowerCase(Name));
    if K < 0 then
    begin
      FNames.Add(LowerCase(Name));
      FTypes.Add(AType);
    end
    else
      FTypes[K] := AType;
  end;

begin
  inherited Create;
  FNames := TStringList.Create;
  FNames.CaseSensitive := True;
  FTypes := TStringList.Create;
  X := TWordXml.Create(Data);
  try
    L := X.Root.FindAll('ct:Override');
    for I := 0 to High(L) do
      Put(L[I].Get('PartName'), L[I].Get('ContentType'));
    { a name of a part has a slash, an extension has none }
    L := X.Root.FindAll('ct:Default');
    for I := 0 to High(L) do
      Put(L[I].Get('Extension'), L[I].Get('ContentType'));
  finally
    X.Free;
  end;
end;

destructor TTypeMap.Destroy;
begin
  FNames.Free;
  FTypes.Free;
  inherited Destroy;
end;

function TTypeMap.TypeOf(const Name: string): string;
var
  I: Integer;
begin
  I := FNames.IndexOf(LowerCase(Name));
  if I < 0 then
    I := FNames.IndexOf(LowerCase(ExtensionOf(Name)));
  if I < 0 then
    { DOWNPORT: raise -> error code }
    raise EWordFileError.Create('no content type for partname ''' + Name +
      ''' in [Content_Types].xml');
  Result := FTypes[I];
end;

constructor TPackageReader.Create(APackage: TWordPackage; AZip: TZipFile;
  const AFolder: string);
begin
  inherited Create;
  FPackage := APackage;
  FZip := AZip;
  FFolder := AFolder;
end;

destructor TPackageReader.Destroy;
begin
  FTypes.Free;
  inherited Destroy;
end;

function TPackageReader.Has(const Name: string): Boolean;
begin
  if FZip = nil then
    Exit(FileExists(FFolder + Name));
  try
    FZip.GetInfo(System.Copy(Name, 2, Length(Name)));
    Result := True;
  except
    on E: EZipKeyError do
      Result := False;
  end;
end;

function TPackageReader.Read(const Name: string): RawByteString;
var
  F: TFileStream;
begin
  if not Has(Name) then
    { DOWNPORT: raise -> error code }
    raise EWordFileError.Create('There is no item named ''' +
      System.Copy(Name, 2, Length(Name)) + ''' in the archive');
  if FZip <> nil then
    Exit(PyIO.BytesToRaw(FZip.Read(System.Copy(Name, 2, Length(Name)))));
  Result := '';
  F := TFileStream.Create(FFolder + Name, fmOpenRead or fmShareDenyWrite);
  try
    SetLength(Result, F.Size);
    if Result <> '' then
      F.ReadBuffer(Result[1], Length(Result));
  finally
    F.Free;
  end;
end;

function TPackageReader.PartNamed(const Name: string): TWordPart;
var
  I: Integer;
begin
  for I := 0 to High(FNames) do
    if FNames[I] = Name then
      Exit(FParts[I]);
  Result := nil;
end;

{ Load: only read the parts that are not there yet; otherwise note the
  relationships }
procedure TPackageReader.ReadRelations(Relations: TWordRelations;
  const Name, Folder: string; Load: Boolean);
var
  X: TWordXml;
  L: TWordNodes;
  I, N: Integer;
  Target, Kind, AType: string;
  Tree: Boolean;
begin
  if not Has(Name) then
    Exit;
  X := TWordXml.Create(Read(Name));
  try
    L := X.Root.FindAll('pr:Relationship');
    for I := 0 to High(L) do
    begin
      Target := L[I].Get('Target');
      Kind := L[I].Get('Type');
      if L[I].Get('TargetMode') = 'External' then
      begin
        if not Load then
          Relations.Add(Kind, nil, Target, L[I].Get('Id'));
        Continue;
      end;
      Target := Resolved(Folder, Target);
      if not Load then
      begin
        Relations.Add(Kind, PartNamed(Target), '', L[I].Get('Id'));
        Continue;
      end;
      if PartNamed(Target) <> nil then
        Continue;
      AType := FTypes.TypeOf(Target);
      Tree := (Kind <> REL_IMAGE) and ((AType = TYPE_CORE_PROPERTIES) or
        (AType = TYPE_COMMENTS) or (AType = TYPE_DOCUMENT) or
        (AType = TYPE_FOOTER) or (AType = TYPE_HEADER) or
        (AType = TYPE_NUMBERING) or (AType = TYPE_SETTINGS) or
        (AType = TYPE_STYLES));
      N := Length(FParts);
      SetLength(FParts, N + 1);
      SetLength(FNames, N + 1);
      FNames[N] := Target;
      FParts[N] := TWordPart.Create(FPackage, Target, AType,
        Read(Target), Tree);
      Walk(RelationsName(Target), FolderOf(Target));
    end;
  finally
    X.Free;
  end;
end;

procedure TPackageReader.Walk(const Name, Folder: string);
begin
  ReadRelations(nil, Name, Folder, True);
end;

procedure TPackageReader.Run;
var
  I: Integer;
begin
  FTypes := TTypeMap.Create(Read('/[Content_Types].xml'));
  Walk('/_rels/.rels', '/');
  ReadRelations(FPackage.FRelations, '/_rels/.rels', '/', False);
  for I := 0 to High(FParts) do
    ReadRelations(FParts[I].FRelations, RelationsName(FNames[I]),
      FolderOf(FNames[I]), False);
end;

{ ---- TWordPackage ---- }

constructor TWordPackage.CreateDefault;
var
  S: AnsiString;
  I: Integer;
begin
  S := '';
  for I := 0 to High(DEFAULT_DOCX) do
    S := S + DEFAULT_DOCX[I];
  CreateFromData(PyIO.BytesToRaw(Base64X.B64Decode(S)));
end;

constructor TWordPackage.CreateFromFile(const FileName: string);
var
  F: TFileStream;
  Data: RawByteString;
  R: TPackageReader;
begin
  if DirectoryExists(FileName) then
  begin
    inherited Create;
    FAll := TFPList.Create;
    FRelations := TWordRelations.Create('/');
    R := TPackageReader.Create(Self, nil,
      ExcludeTrailingPathDelimiter(FileName));
    try
      R.Run;
    finally
      R.Free;
    end;
    GatherImages;
    Exit;
  end;
  if not FileExists(FileName) then
    { DOWNPORT: raise -> error code }
    raise EWordFileError.Create('Package not found at ''' + FileName +
      '''');
  F := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
  try
    Data := '';
    SetLength(Data, F.Size);
    if Data <> '' then
      F.ReadBuffer(Data[1], Length(Data));
  finally
    F.Free;
  end;
  CreateFromData(Data);
end;

constructor TWordPackage.CreateFromData(const Data: RawByteString);
var
  Zip: TZipFile;
  R: TPackageReader;
begin
  inherited Create;
  FAll := TFPList.Create;
  FRelations := TWordRelations.Create('/');
  try
    Zip := TZipFile.CreateFromBytes(PyIO.BytesOf(Data));
  except
    on E: EBadZipFile do
      { DOWNPORT: raise -> error code }
      raise EWordFileError.Create(E.Message);
  end;
  try
    R := TPackageReader.Create(Self, Zip, '');
    try
      R.Run;
    finally
      R.Free;
    end;
  finally
    Zip.Free;
  end;
  GatherImages;
end;

destructor TWordPackage.Destroy;
var
  I: Integer;
begin
  if FAll <> nil then
    for I := 0 to FAll.Count - 1 do
      TWordPart(FAll[I]).Free;
  FAll.Free;
  FRelations.Free;
  inherited Destroy;
end;

function Holds(const List: TWordParts; Part: TWordPart): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(List) do
    if List[I] = Part then
      Exit(True);
  Result := False;
end;

{ in the order in which they are met }
function TWordPackage.Parts: TWordParts;
var
  List: TWordParts;

  procedure Walk(Relations: TWordRelations);
  var
    I: Integer;
    P: TWordPart;
  begin
    for I := 0 to Relations.Count - 1 do
    begin
      P := Relations.FItems[I].Part;
      if (P = nil) or Holds(List, P) then
        Continue;
      SetLength(List, Length(List) + 1);
      List[High(List)] := P;
      Walk(P.FRelations);
    end;
  end;

begin
  List := nil;
  Walk(FRelations);
  Result := List;
end;

function TWordPackage.MainPart: TWordPart;
begin
  Result := FRelations.PartOfKind(REL_OFFICE_DOCUMENT);
end;

procedure TWordPackage.GatherImages;
var
  Visited: TWordParts;

  procedure Walk(Relations: TWordRelations);
  var
    I: Integer;
    P: TWordPart;
  begin
    for I := 0 to Relations.Count - 1 do
    begin
      P := Relations.FItems[I].Part;
      if P = nil then
        Continue;
      if (Relations.FItems[I].Kind = REL_IMAGE) and
        not Holds(FImages, P) then
      begin
        SetLength(FImages, Length(FImages) + 1);
        FImages[High(FImages)] := P;
      end;
      if Holds(Visited, P) then
        Continue;
      SetLength(Visited, Length(Visited) + 1);
      Visited[High(Visited)] := P;
      Walk(P.FRelations);
    end;
  end;

begin
  Visited := nil;
  Walk(FRelations);
end;

function TWordPackage.AddPart(const Before, After, ContentType: string;
  const Data: RawByteString): TWordPart;
var
  All: TWordParts;
  Name: string;
  N, I: Integer;
  Taken: Boolean;
begin
  if After = '' then
    Name := Before
  else
  begin
    All := Parts;
    N := 1;
    repeat
      Name := Before + IntToStr(N) + After;
      Taken := False;
      for I := 0 to High(All) do
        Taken := Taken or (All[I].FName = Name);
      Inc(N);
    until not Taken;
  end;
  Result := TWordPart.Create(Self, Name, ContentType, Data, True);
end;

function TWordPackage.ImageName(const Ext: string): string;
var
  N, I: Integer;
  Taken: Boolean;
begin
  N := 0;
  repeat
    Inc(N);
    Taken := False;
    for I := 0 to High(FImages) do
      Taken := Taken or (NumberOf(FImages[I].FName) = N);
  until not Taken;
  Result := '/word/media/image' + IntToStr(N) + '.' + Ext;
end;

function TWordPackage.PartForImage(const Image: TWordImage): TWordPart;
var
  I: Integer;
begin
  for I := 0 to High(FImages) do
    if FImages[I].FData = Image.Data then
      Exit(FImages[I]);
  Result := TWordPart.Create(Self,
    ImageName(WordImages.ImageExtension(Image)), Image.ContentType,
    Image.Data, False);
  Result.FImage := Image;
  Result.FHasImage := True;
  SetLength(FImages, Length(FImages) + 1);
  FImages[High(FImages)] := Result;
end;

{ ---- writing a file ---- }

{ default_content_types: may the extension stand for the type? }
function IsUsualType(const Ext, AType: string): Boolean;
const
  OFFICE = 'application/vnd.openxmlformats-officedocument.';
begin
  case Ext of
    'bin': Result := (AType = OFFICE +
      'presentationml.printerSettings') or (AType = OFFICE +
      'spreadsheetml.printerSettings') or (AType = OFFICE +
      'wordprocessingml.printerSettings');
    'bmp': Result := AType = 'image/bmp';
    'emf': Result := AType = 'image/x-emf';
    'fntdata': Result := AType = 'application/x-fontdata';
    'gif': Result := AType = 'image/gif';
    'jpe', 'jpeg', 'jpg': Result := AType = 'image/jpeg';
    'png': Result := AType = 'image/png';
    'rels': Result := AType =
      'application/vnd.openxmlformats-package.relationships+xml';
    'tif', 'tiff': Result := AType = 'image/tiff';
    'wdp': Result := AType = 'image/vnd.ms-photo';
    'wmf': Result := AType = 'image/x-wmf';
    'xlsx': Result := AType = OFFICE + 'spreadsheetml.sheet';
    'xml': Result := AType = 'application/xml';
  else
    Result := False;
  end;
end;

{ names and types, sorted by the name }
procedure PutSorted(var Names, Types: TStringArray; const Name,
  AType: string);
var
  I, J: Integer;
begin
  I := 0;
  while (I < Length(Names)) and (CompareStr(Names[I], Name) < 0) do
    Inc(I);
  if (I < Length(Names)) and (Names[I] = Name) then
  begin
    Types[I] := AType;
    Exit;
  end;
  SetLength(Names, Length(Names) + 1);
  SetLength(Types, Length(Types) + 1);
  for J := High(Names) downto I + 1 do
  begin
    Names[J] := Names[J - 1];
    Types[J] := Types[J - 1];
  end;
  Names[I] := Name;
  Types[I] := AType;
end;

function TypesXml(const List: TWordParts): string;
var
  Names, Types, Parts, PartTypes: TStringArray;
  I: Integer;
  Ext: string;
begin
  Names := nil;
  Types := nil;
  Parts := nil;
  PartTypes := nil;
  PutSorted(Names, Types, 'rels',
    'application/vnd.openxmlformats-package.relationships+xml');
  PutSorted(Names, Types, 'xml', 'application/xml');
  for I := 0 to High(List) do
  begin
    Ext := LowerCase(ExtensionOf(List[I].Name));
    if IsUsualType(Ext, List[I].ContentType) then
      PutSorted(Names, Types, Ext, List[I].ContentType)
    else
      PutSorted(Parts, PartTypes, List[I].Name, List[I].ContentType);
  end;
  Result := '<?xml version=''1.0'' encoding=''UTF-8'' ' +
    'standalone=''yes''?>'#10'<Types xmlns="' +
    WordXml.NamespaceOf('ct') + '">';
  for I := 0 to High(Names) do
    Result := Result + '<Default Extension="' +
      WordXml.EscapeAttribute(Names[I]) + '" ContentType="' +
      WordXml.EscapeAttribute(Types[I]) + '"/>';
  for I := 0 to High(Parts) do
    Result := Result + '<Override PartName="' +
      WordXml.EscapeAttribute(Parts[I]) + '" ContentType="' +
      WordXml.EscapeAttribute(PartTypes[I]) + '"/>';
  Result := Result + '</Types>';
end;

procedure TWordPackage.SaveToStream(Stream: TStream);
var
  Zip: TZipFile;
  List: TWordParts;
  I: Integer;

  procedure Write(const Name: string; const Data: RawByteString);
  begin
    Zip.WriteStr(System.Copy(Name, 2, Length(Name)), PyIO.BytesOf(Data));
  end;

begin
  List := Parts;
  Zip := TZipFile.CreateStream(Stream, 'w', ZIP_DEFLATED);
  try
    Write('/[Content_Types].xml', TypesXml(List));
    Write('/_rels/.rels', FRelations.Xml);
    for I := 0 to High(List) do
    begin
      Write(List[I].Name, List[I].Data);
      if List[I].FRelations.Count > 0 then
        Write(RelationsName(List[I].Name), List[I].FRelations.Xml);
    end;
    Zip.Close;
  finally
    Zip.Free;
  end;
end;

procedure TWordPackage.SaveToFile(const FileName: string);
var
  M: TMemoryStream;
begin
  { an error must not leave half a file }
  M := TMemoryStream.Create;
  try
    SaveToStream(M);
    M.SaveToFile(FileName);
  finally
    M.Free;
  end;
end;

end.
