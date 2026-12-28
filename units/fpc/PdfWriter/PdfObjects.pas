unit PdfObjects;

{ PdfObjects - the objects of which a PDF file is made, and the document
  that numbers them and writes them down.

  Translated from pdfbase/pdfdoc.py of the package reportlab 5.2.0 (BSD; see
  NOTICE.md and LICENSE-reportlab.txt). A part of PdfWriter; most programs
  only need PdfCanvas and the units above it.

  Adaptations:
  - Every object is made for a document and freed with it.
  - What Python writes as a plain str or number in a dictionary is a
    TPdfRaw. PDFArrayCompact is TPdfArray, as both look the same.
  - An object of a PDF file has a name for the inside of the library and a
    number; Reference gives both, in the order in which it is called.
  - The classes for functions, shadings, fonts, annotations and page
    labels are plain dictionaries here.
  - ProducerName is what the file says about the program that made it.

  Not here: encryption, signatures, XMP, and the comments and line breaks
  that pdfComments and pdfMultiLine put into the file. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, Contnrs, PyTypes, PyErrors, PdfBasics, PdfColors;

const
  BASIC_FONTS = 'BasicFonts';

type
  TPdfDocument = class;

  TPdfObject = class
  private
    FDoc: TPdfDocument;
  public
    { the name under which Reference registered it, or '' }
    InternalName: string;
    { always written as a reference to an object of its own }
    RefOnly: Boolean;
    constructor Create(ADoc: TPdfDocument);
    { the text of the object in the file }
    function Format: string; virtual; abstract;
    { the same inside of another object }
    function Inside: string;
    property Doc: TPdfDocument read FDoc;
  end;

  { a number, a name or anything else that is written as it is }
  TPdfRaw = class(TPdfObject)
  public
    Text: string;
    constructor Create(ADoc: TPdfDocument; const AText: string);
    function Format: string; override;
  end;

  { PDFObjectReference }
  TPdfRef = class(TPdfObject)
  public
    Name: string;
    constructor Create(ADoc: TPdfDocument; const AName: string);
    function Format: string; override;
  end;

  { PDFString: a text in UTF-8, or bytes if Raw }
  TPdfString = class(TPdfObject)
  public
    Text: string;
    Raw: Boolean;
    constructor Create(ADoc: TPdfDocument; const AText: string;
      ARaw: Boolean = False);
    function Format: string; override;
  end;

  { PDFDictionary; the keys are written in their order as bytes }
  TPdfDict = class(TPdfObject)
  private
    FKeys: TStringArray;
    FValues: array of TPdfObject;
    function IndexOf(const Key: string): Integer;
    function GetItem(const Key: string): TPdfObject;
    procedure SetItem(const Key: string; Value: TPdfObject);
    function Written(const Glue: string): string;
  protected
    procedure CheckItem(const Key: string; Value: TPdfObject); virtual;
  public
    { set an item: an object, plain text, or a number }
    procedure Put(const Key: string; Value: TPdfObject); overload;
    procedure Put(const Key, Value: string); overload;
    procedure Put(const Key: string; Value: Double); overload;
    { a /Name }
    procedure PutName(const Key, Value: string);
    procedure Remove(const Key: string);
    function Has(const Key: string): Boolean;
    function Count: Integer;
    procedure CopyFrom(Source: TPdfDict);
    function Format: string; override;
    { nil if it is not there }
    property Items[const Key: string]: TPdfObject read GetItem
      write SetItem; default;
    property Keys: TStringArray read FKeys;
  end;

  { ViewerPreferencesPDFDictionary: takes only what a viewer knows }
  TViewerPreferences = class(TPdfDict)
  protected
    procedure CheckItem(const Key: string; Value: TPdfObject); override;
  end;

  { PDFArray }
  TPdfArray = class(TPdfObject)
  private
    FItems: array of TPdfObject;
    function GetItem(I: Integer): TPdfObject;
  public
    constructor Create(ADoc: TPdfDocument); overload;
    constructor Create(ADoc: TPdfDocument; const Numbers: array of Double);
      overload;
    procedure Add(Item: TPdfObject); overload;
    procedure Add(const Text: string); overload;
    procedure Add(Number: Double); overload;
    function Count: Integer;
    function Format: string; override;
    property Items[I: Integer]: TPdfObject read GetItem; default;
  end;

  TPdfFilter = (pfAscii85, pfFlate);
  TPdfFilters = array of TPdfFilter;

  { PDFStream }
  TPdfStream = class(TPdfObject)
  public
    Dict: TPdfDict;
    Content: string;
    Filters: TPdfFilters;
    constructor Create(ADoc: TPdfDocument; const AContent: string = '');
    function Format: string; override;
    { compressed the way of the pages }
    procedure Compress(WithA85: Boolean);
  end;

  { the catalog, the pages and a page: objects with fixed entries, some of
    which are always references }
  TPdfEntries = class(TPdfObject)
  private
    FEntries: TPdfDict;
  protected
    { fill in what is still missing before the object is written }
    procedure Complete; virtual;
    { the names of the entries that go to the file }
    function Known: TStringArray; virtual; abstract;
    function Refs: TStringArray; virtual;
  public
    constructor Create(ADoc: TPdfDocument);
    function Format: string; override;
    property Entries: TPdfDict read FEntries;
  end;

  { PDFCatalog }
  TPdfCatalog = class(TPdfEntries)
  protected
    function Known: TStringArray; override;
    function Refs: TStringArray; override;
  public
    constructor Create(ADoc: TPdfDocument);
    procedure ShowOutline;
    procedure ShowFullScreen;
    procedure SetPageLayout(const Layout: string);
    procedure SetPageMode(const Mode: string);
  end;

  TPdfPage = class;

  { PDFPages }
  TPdfPages = class(TPdfEntries)
  private
    FPages: array of TPdfPage;
  protected
    procedure Complete; override;
    function Known: TStringArray; override;
    function Refs: TStringArray; override;
  public
    constructor Create(ADoc: TPdfDocument);
    procedure AddPage(Page: TPdfPage);
    function Count: Integer;
  end;

  { PDFResourceDictionary }
  TPdfResources = class(TPdfObject)
  private
    FAll: Boolean;
  public
    XObjects, ExtGState, ColorSpace, Shading: TPdfDict;
    constructor Create(ADoc: TPdfDocument; AllProcs: Boolean);
    function Format: string; override;
  end;

  { PDFPage }
  TPdfPage = class(TPdfEntries)
  private
    FContent: string;
  protected
    procedure Complete; override;
    function Known: TStringArray; override;
    function Refs: TStringArray; override;
  public
    Width, Height: Double;
    HasImages, Compression: Boolean;
    XObjects, ExtGState, ColorSpace, Shading: TPdfDict;
    Annots: TPdfArray;
    constructor Create(ADoc: TPdfDocument);
    procedure SetStream(const Code: array of string);
  end;

  { PDFFormXObject }
  TPdfForm = class(TPdfObject)
  private
    FStream: string;
  public
    LowerX, LowerY, UpperX, UpperY: Double;
    Compression: Boolean;
    XObjects: TPdfDict;
    constructor Create(ADoc: TPdfDocument; Lx, Ly, Ux, Uy: Double);
    procedure SetStream(const Code: array of string);
    function Format: string; override;
  end;

  { Destination }
  TPdfDestination = class(TPdfObject)
  private
    FName, FFit: string;
    FArgs: TStringArray;
    FPage: TPdfRef;
  public
    constructor Create(ADoc: TPdfDocument; const AName: string);
    { Fit is XYZ, Fit, FitH and so on; Args are its numbers or null }
    procedure SetFit(const Fit: string; const Args: array of string);
    procedure SetPage(Page: TPdfRef);
    function Format: string; override;
    property Name: string read FName;
  end;

  TOutlineList = class;

  { an entry of the outline while it is collected }
  TOutlineNode = class
  public
    Name: string;
    Kids: TOutlineList;
    destructor Destroy; override;
  end;

  TOutlineList = class(TFPObjectList)
  end;

  { PDFOutlines }
  TPdfOutlines = class(TPdfObject)
  private
    FNames, FTitles, FClosed: TStringArray;
    FStack: TFPList;
    FRoot: TOutlineList;
    FLevel, FCount: Integer;
    FFirst, FLast: TPdfObject;
    FReady: Integer;
    procedure CloseTo(Level: Integer);
    function TitleOf(const Name: string): string;
    function IsClosed(const Name: string): Boolean;
    function CountOf(List: TOutlineList): Integer;
    procedure MakeTree(List: TOutlineList; Parent: TPdfObject;
      TopLevel: Boolean; out First, Last: TPdfObject);
  public
    constructor Create(ADoc: TPdfDocument);
    destructor Destroy; override;
    procedure AddOutlineEntry(const Name: string; Level: Integer;
      const Title: string; Closed: Boolean);
    procedure Prepare;
    function Format: string; override;
  end;

  { gives the text of the dates in the file }
  TPdfDateFormatter = function(Year, Month, Day, Hour, Minute,
    Second: Integer): string;

  { PDFInfo }
  TPdfInfo = class(TPdfObject)
  public
    Title, Author, Subject, Creator, Producer, Keywords: string;
    DateFormatter: TPdfDateFormatter;
    constructor Create(ADoc: TPdfDocument);
    function Format: string; override;
  end;

  { something that must add its objects to the document at the very end: a
    font of which only the used letters are stored }
  TPdfDelayed = class
  public
    procedure AddObjects(Doc: TPdfDocument); virtual; abstract;
  end;

  { PDFDocument }
  TPdfDocument = class
  private
    FOwned: TFPObjectList;
    { objects by number, from 1 }
    FObjects: array of TPdfObject;
    FNames: TStringList;
    FOffsets: array of Int64;
    FObjectCount, FShadingCount, FPageCount: Integer;
    FInObject: string;
    FCompression, FInvariant: Boolean;
    FMajor, FMinor: Integer;
    FSignature: string;
    FStampY, FStampM, FStampD, FStampH, FStampN, FStampS: Word;
    FZoneH, FZoneM: Integer;
    FCatalog: TPdfCatalog;
    FPages: TPdfPages;
    FOutlines: TPdfOutlines;
    FInfo: TPdfInfo;
    FFontNames, FFontRefs: TStringArray;
    FDelayed, FStates: TFPObjectList;
    FDestinations: TStringList;
    FSaved: Boolean;
    procedure SetTimeStamp;
    function IdText: string;
    function DateText: string;
  public
    constructor Create(ACompression: Boolean = True;
      AInvariant: Boolean = False; const Lang: string = '');
    destructor Destroy; override;
    { the document frees it }
    procedure Own(Obj: TObject);

    { makers of the simple objects }
    function Raw(const Text: string): TPdfRaw;
    function Num(Value: Double): TPdfRaw;
    function NameObj(const Text: string): TPdfRaw;
    function Ref(const Name: string): TPdfRef;

    { give an object a number, and a name if it has none; what comes back
      is the reference to it. Plain texts and references stay as they
      are. }
    function Reference(Obj: TPdfObject; const Name: string = ''):
      TPdfObject;
    { the object with this name, or nil }
    function FindObject(const Name: string): TPdfObject;
    function NumberOf(const Name: string): Integer;

    procedure EnsureVersion(Major, Minor: Integer);
    { the document belongs to a page or to a form for now }
    procedure InPage;
    procedure InForm;
    function ThisPageName: string;
    procedure AddPage(Page: TPdfPage);
    procedure AddForm(const Name: string; Form: TPdfObject);
    function XObjectName(const Name: string): string;
    function HasForm(const Name: string): Boolean;
    { the box of a form: left, bottom, right, top }
    function FormBox(const Name: string): TDoubles;
    procedure AddAnnotation(const Name: string; Annotation: TPdfObject);
    function RefAnnotation(const Name: string): TPdfRef;
    function AddShading(Shading: TPdfObject): string;
    { a colour with an ink of its own: the name of its colour space, and
      the name of the ink }
    procedure AddColor(const C: TPdfColor; out Name, SpotName: string);
    function BookmarkReference(const Name: string): TPdfDestination;

    { /F1 and so on for a font that is written whole }
    function InternalFontName(const FontName: string): string;
    procedure AddFontMapping(const FontName, Inner: string);
    { the fonts of the standard set and those used so far }
    function AvailableFonts: TStringArray;
    { how many fonts have a name so far }
    function FontCount: Integer;
    { the state of a font for this document; Owner tells which font }
    function FontState(Owner: TObject): TPdfDelayed;
    procedure AddFontState(Owner: TObject; State: TPdfDelayed);
    { it adds its objects when the file is written }
    procedure Delay(State: TPdfDelayed);

    { the whole file }
    function GetPdfData: string;
    procedure SaveToFile(const FileName: string);
    procedure SaveToStream(Stream: TStream);

    property Compression: Boolean read FCompression write FCompression;
    property Invariant: Boolean read FInvariant;
    property Catalog: TPdfCatalog read FCatalog;
    property Pages: TPdfPages read FPages;
    property Outlines: TPdfOutlines read FOutlines;
    property Info: TPdfInfo read FInfo;
    property PageCounter: Integer read FPageCount;
    property ObjectCount: Integer read FObjectCount;
  end;

var
  { settings of the library, as in rl_config: binary data in the file is
    written with plain letters (useA85) }
  UseA85: Boolean = True;
  { what new documents say about the program that made them }
  ProducerName: string = 'PdfWriter for Free Pascal';
  { the remarks at the beginning of the file and beside its ID }
  HeaderRemark: string = 'PdfWriter Generated PDF document';
  IdRemark: string = 'PdfWriter generated PDF document -- digest';

implementation

uses
  {$IFDEF UNIX}BaseUnix, Unix,{$ENDIF} DateUtils, PyStr, Json, PdfFonts;

procedure Push(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

function FindText(const A: TStringArray; const S: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(A) do
    if A[I] = S then
      Exit(I);
  Result := -1;
end;

{ the words of a text }
function Words(const S: string): TStringArray;
begin
  Result := PyStr.Split(S);
end;

{ ---- TPdfObject and the simple objects ---- }

constructor TPdfObject.Create(ADoc: TPdfDocument);
begin
  inherited Create;
  FDoc := ADoc;
  ADoc.Own(Self);
end;

function TPdfObject.Inside: string;
begin
  if RefOnly then
    Result := FDoc.Reference(Self).Format
  else
    Result := Format;
end;

constructor TPdfRaw.Create(ADoc: TPdfDocument; const AText: string);
begin
  inherited Create(ADoc);
  Text := AText;
end;

function TPdfRaw.Format: string;
begin
  Result := Text;
end;

constructor TPdfRef.Create(ADoc: TPdfDocument; const AName: string);
begin
  inherited Create(ADoc);
  Name := AName;
end;

function TPdfRef.Format: string;
var
  N: Integer;
begin
  N := FDoc.NumberOf(Name);
  if N = 0 then
    { DOWNPORT: raise -> error code }
    raise EPyKeyError.Create('forward reference to ''' + Name +
      ''' not resolved upon final formatting');
  Result := IntToStr(N) + ' 0 R';
end;

constructor TPdfString.Create(ADoc: TPdfDocument; const AText: string;
  ARaw: Boolean);
begin
  inherited Create(ADoc);
  Text := AText;
  Raw := ARaw;
end;

function TPdfString.Format: string;
var
  Cps: TIntArray;
  I, C: Integer;
  Bytes: string;

  procedure Put(W: Integer);
  begin
    Bytes := Bytes + Chr((W shr 8) and $FF) + Chr(W and $FF);
  end;

begin
  if Raw then
    Bytes := Text
  else if not PdfFonts.EncodePdfDoc(Text, Bytes) then
  begin
    Cps := PyStr.CodePoints(Text);
    Bytes := #$FE#$FF;
    for I := 0 to High(Cps) do
    begin
      C := Abs(Cps[I]);
      if C > $FFFF then
      begin
        Put($D800 + (C - $10000) shr 10);
        Put($DC00 + (C - $10000) and $3FF);
      end
      else
        Put(C);
    end;
  end;
  Result := '(' + PdfBasics.EscapePdf(Bytes) + ')';
end;

{ ---- TPdfDict ---- }

function TPdfDict.IndexOf(const Key: string): Integer;
begin
  Result := FindText(FKeys, Key);
end;

function TPdfDict.GetItem(const Key: string): TPdfObject;
var
  I: Integer;
begin
  I := IndexOf(Key);
  Result := nil;
  if I >= 0 then
    Result := FValues[I];
end;

procedure TPdfDict.CheckItem(const Key: string; Value: TPdfObject);
begin
  if Value = nil then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('no value for ' + Key);
end;

procedure TPdfDict.SetItem(const Key: string; Value: TPdfObject);
var
  I, J: Integer;
begin
  CheckItem(Key, Value);
  I := IndexOf(Key);
  if I < 0 then
  begin
    { kept in order }
    I := Length(FKeys);
    SetLength(FKeys, I + 1);
    SetLength(FValues, I + 1);
    J := I;
    while (J > 0) and (CompareStr(FKeys[J - 1], Key) > 0) do
    begin
      FKeys[J] := FKeys[J - 1];
      FValues[J] := FValues[J - 1];
      Dec(J);
    end;
    I := J;
    FKeys[I] := Key;
  end;
  FValues[I] := Value;
end;

procedure TPdfDict.Put(const Key: string; Value: TPdfObject);
begin
  SetItem(Key, Value);
end;

procedure TPdfDict.Put(const Key, Value: string);
begin
  SetItem(Key, FDoc.Raw(Value));
end;

procedure TPdfDict.Put(const Key: string; Value: Double);
begin
  SetItem(Key, FDoc.Num(Value));
end;

procedure TPdfDict.PutName(const Key, Value: string);
begin
  SetItem(Key, FDoc.NameObj(Value));
end;

procedure TPdfDict.Remove(const Key: string);
var
  I, J: Integer;
begin
  I := IndexOf(Key);
  if I < 0 then
    Exit;
  for J := I to High(FKeys) - 1 do
  begin
    FKeys[J] := FKeys[J + 1];
    FValues[J] := FValues[J + 1];
  end;
  SetLength(FKeys, High(FKeys));
  SetLength(FValues, High(FValues));
end;

function TPdfDict.Has(const Key: string): Boolean;
begin
  Result := IndexOf(Key) >= 0;
end;

function TPdfDict.Count: Integer;
begin
  Result := Length(FKeys);
end;

procedure TPdfDict.CopyFrom(Source: TPdfDict);
var
  I: Integer;
begin
  if Source <> nil then
    for I := 0 to High(Source.FKeys) do
      SetItem(Source.FKeys[I], Source.FValues[I]);
end;

{ with Glue '' the usual form: six entries, then a new line }
function TPdfDict.Written(const Glue: string): string;
var
  I: Integer;
  Lines: string;
begin
  Lines := '';
  for I := 0 to High(FKeys) do
  begin
    if I > 0 then
      if Glue <> '' then
        Lines := Lines + Glue
      else if I mod 6 = 0 then
        Lines := Lines + ' '#10'  '
      else
        Lines := Lines + ' ';
    Lines := Lines + PdfBasics.PdfNameText(FKeys[I]) + ' ' +
      FValues[I].Inside;
  end;
  Result := '<<'#10 + Lines + #10'>>';
end;

function TPdfDict.Format: string;
begin
  Result := Written('');
end;

procedure TViewerPreferences.CheckItem(const Key: string;
  Value: TPdfObject);
const
  BOOLS = 'HideToolbar HideMenubar HideWindowUI FitWindow CenterWindow ' +
    'DisplayDocTitle';
  BOXES = 'MediaBox CropBox BleedBox TrimBox ArtBox';
  CHOICES: array[0..7, 0..1] of string = (
    ('NonFullScreenPageMode', 'UseNone UseOutlines UseThumbs UseOC'),
    ('Direction', 'L2R R2L'),
    ('ViewArea', BOXES),
    ('ViewClip', BOXES),
    ('PrintArea', BOXES),
    ('PrintClip', BOXES),
    ('PrintScaling', 'None AppDefault'),
    ('Duplex', 'Simplex DuplexFlipShortEdge DuplexFlipLongEdge'));
var
  Text: string;
  I: Integer;
  Good: Boolean;
begin
  inherited CheckItem(Key, Value);
  Text := Value.Format;
  if FindText(Words(BOOLS), Key) >= 0 then
    Good := (Text = 'true') or (Text = 'false')
  else
  begin
    I := 0;
    while (I <= High(CHOICES)) and (CHOICES[I, 0] <> Key) do
      Inc(I);
    if I > High(CHOICES) then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('invalid key, ''' + Key + '''');
    if System.Copy(Text, 1, 1) = '/' then
      Delete(Text, 1, 1);
    Good := FindText(Words(CHOICES[I, 1]), Text) >= 0;
    if Good and (Value is TPdfRaw) then
      TPdfRaw(Value).Text := '/' + Text;
  end;
  if not Good then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Bad value ''' + Text + ''' for key ''' +
      Key + '''');
end;

{ ---- TPdfArray ---- }

constructor TPdfArray.Create(ADoc: TPdfDocument);
begin
  inherited Create(ADoc);
end;

constructor TPdfArray.Create(ADoc: TPdfDocument;
  const Numbers: array of Double);
var
  I: Integer;
begin
  inherited Create(ADoc);
  for I := 0 to High(Numbers) do
    Add(Numbers[I]);
end;

function TPdfArray.GetItem(I: Integer): TPdfObject;
begin
  Result := FItems[I];
end;

procedure TPdfArray.Add(Item: TPdfObject);
begin
  SetLength(FItems, Length(FItems) + 1);
  FItems[High(FItems)] := Item;
end;

procedure TPdfArray.Add(const Text: string);
begin
  Add(FDoc.Raw(Text));
end;

procedure TPdfArray.Add(Number: Double);
begin
  Add(FDoc.Num(Number));
end;

function TPdfArray.Count: Integer;
begin
  Result := Length(FItems);
end;

function TPdfArray.Format: string;
var
  I: Integer;
  B: TStringBuilder;
begin
  B := PyTypes.SBCreate;
  PyTypes.SBAppend(B, '[ ');
  for I := 0 to High(FItems) do
  begin
    if I > 0 then
      if I mod 10 = 0 then
        PyTypes.SBAppend(B, ' '#10'  ')
      else
        PyTypes.SBAppend(B, ' ');
    PyTypes.SBAppend(B, FItems[I].Inside);
  end;
  PyTypes.SBAppend(B, ' ]');
  Result := PyTypes.SBToString(B);
end;

{ ---- TPdfStream ---- }

constructor TPdfStream.Create(ADoc: TPdfDocument; const AContent: string);
begin
  inherited Create(ADoc);
  RefOnly := True;
  Dict := TPdfDict.Create(ADoc);
  Content := AContent;
end;

procedure TPdfStream.Compress(WithA85: Boolean);
begin
  if WithA85 then
  begin
    SetLength(Filters, 2);
    Filters[0] := pfAscii85;
    Filters[1] := pfFlate;
  end
  else
  begin
    SetLength(Filters, 1);
    Filters[0] := pfFlate;
  end;
end;

function TPdfStream.Format: string;
var
  D: TPdfDict;
  Names: TPdfArray;
  Data: string;
  I: Integer;
begin
  D := TPdfDict.Create(FDoc);
  D.CopyFrom(Dict);
  Data := Content;
  if (Length(Filters) > 0) and not D.Has('Filter') then
  begin
    Names := TPdfArray.Create(FDoc);
    for I := 0 to High(Filters) do
      if Filters[I] = pfAscii85 then
        Names.Add('/ASCII85Decode')
      else
        Names.Add('/FlateDecode');
    for I := High(Filters) downto 0 do
      if Filters[I] = pfAscii85 then
        Data := PdfBasics.Ascii85Encode(Data)
      else
        Data := PdfBasics.Deflate(Data);
    D.Put('Filter', Names);
  end;
  D.Put('Length', IntToStr(Length(Data)));
  Result := D.Format + #10'stream'#10 + Data + 'endstream'#10;
end;

{ ---- TPdfEntries and its children ---- }

constructor TPdfEntries.Create(ADoc: TPdfDocument);
begin
  inherited Create(ADoc);
  RefOnly := True;
  FEntries := TPdfDict.Create(ADoc);
end;

procedure TPdfEntries.Complete;
begin
  { nothing here }
end;

function TPdfEntries.Refs: TStringArray;
begin
  Result := nil;
end;

function TPdfEntries.Format: string;
var
  D: TPdfDict;
  I: Integer;
  Names: TStringArray;
  Item: TPdfObject;
begin
  Complete;
  D := TPdfDict.Create(FDoc);
  Names := Known;
  for I := 0 to High(Names) do
  begin
    Item := FEntries[Names[I]];
    if Item <> nil then
      D[Names[I]] := Item;
  end;
  Names := Refs;
  for I := 0 to High(Names) do
  begin
    Item := D[Names[I]];
    if Item <> nil then
      D[Names[I]] := FDoc.Reference(Item);
  end;
  Result := D.Format;
end;

const
  CATALOG_REFS = 'Dests Outlines Pages Threads AcroForm Names ' +
    'OpenAction PageMode URI ViewerPreferences PageLabels PageLayout ' +
    'JavaScript StructTreeRoot SpiderInfo MarkInfo Metadata Tabs';
  PAGE_KNOWN = 'Type Parent MediaBox Resources Contents CropBox Rotate ' +
    'Thumb Annots B Dur Hid Trans AA PieceInfo LastModified ' +
    'SeparationInfo ArtBox TrimBox BleedBox ID PZ';

constructor TPdfCatalog.Create(ADoc: TPdfDocument);
begin
  inherited Create(ADoc);
  Entries.Put('Type', '/Catalog');
  Entries.Put('PageMode', '/UseNone');
end;

function TPdfCatalog.Known: TStringArray;
begin
  Result := Words('Type Lang ' + CATALOG_REFS);
end;

function TPdfCatalog.Refs: TStringArray;
begin
  Result := Words(CATALOG_REFS);
end;

procedure TPdfCatalog.ShowOutline;
begin
  SetPageMode('UseOutlines');
end;

procedure TPdfCatalog.ShowFullScreen;
begin
  SetPageMode('FullScreen');
end;

procedure TPdfCatalog.SetPageLayout(const Layout: string);
begin
  if Layout <> '' then
    Entries.PutName('PageLayout', Layout);
end;

procedure TPdfCatalog.SetPageMode(const Mode: string);
begin
  if Mode <> '' then
    Entries.PutName('PageMode', Mode);
end;

constructor TPdfPages.Create(ADoc: TPdfDocument);
begin
  inherited Create(ADoc);
  Entries.Put('Type', '/Pages');
end;

function TPdfPages.Known: TStringArray;
begin
  Result := Words('Type Kids Count Parent');
end;

function TPdfPages.Refs: TStringArray;
begin
  Result := Words('Parent');
end;

procedure TPdfPages.AddPage(Page: TPdfPage);
begin
  SetLength(FPages, Length(FPages) + 1);
  FPages[High(FPages)] := Page;
end;

function TPdfPages.Count: Integer;
begin
  Result := Length(FPages);
end;

procedure TPdfPages.Complete;
var
  Kids: TPdfArray;
  I: Integer;
begin
  Kids := TPdfArray.Create(Doc);
  for I := 0 to High(FPages) do
    Kids.Add(Doc.Reference(FPages[I]));
  Entries.Put('Kids', Kids);
  Entries.Put('Count', IntToStr(Length(FPages)));
end;

constructor TPdfResources.Create(ADoc: TPdfDocument; AllProcs: Boolean);
begin
  inherited Create(ADoc);
  FAll := AllProcs;
end;

function TPdfResources.Format: string;
var
  D: TPdfDict;

  procedure Take(const Key: string; Part: TPdfDict);
  begin
    if (Part <> nil) and (Part.Count > 0) then
      D.Put(Key, Part);
  end;

begin
  D := TPdfDict.Create(Doc);
  Take('ColorSpace', ColorSpace);
  Take('XObject', XObjects);
  Take('ExtGState', ExtGState);
  Take('Shading', Shading);
  D.Put('Font', Doc.Ref(BASIC_FONTS));
  if FAll then
    D.Put('ProcSet', '[ /PDF /Text /ImageB /ImageC /ImageI ]')
  else
    D.Put('ProcSet', '[ /PDF /Text ]');
  Result := D.Format;
end;

function JoinCode(const Code: array of string): string;
var
  I: Integer;
  B: TStringBuilder;
begin
  B := PyTypes.SBCreate;
  for I := 0 to High(Code) do
  begin
    if I > 0 then
      PyTypes.SBAppendChar(B, #10);
    PyTypes.SBAppend(B, Code[I]);
  end;
  Result := PyTypes.SBToString(B);
end;

constructor TPdfPage.Create(ADoc: TPdfDocument);
begin
  inherited Create(ADoc);
  Width := 595;
  Height := 842;
  Entries.Put('Type', '/Page');
end;

function TPdfPage.Known: TStringArray;
begin
  Result := Words(PAGE_KNOWN);
end;

function TPdfPage.Refs: TStringArray;
begin
  Result := Words('Contents Parent ID');
end;

procedure TPdfPage.SetStream(const Code: array of string);
begin
  FContent := JoinCode(Code) + #10;
end;

procedure TPdfPage.Complete;
var
  S: TPdfStream;
  R: TPdfResources;
  Turn: string;
begin
  if Entries['MediaBox'] = nil then
  begin
    Turn := '';
    if Entries['Rotate'] <> nil then
      Turn := Entries['Rotate'].Format;
    if (Turn = '90') or (Turn = '270') then
      Entries.Put('MediaBox', TPdfArray.Create(Doc,
        [0, 0, Height, Width]))
    else
      Entries.Put('MediaBox', TPdfArray.Create(Doc,
        [0, 0, Width, Height]));
  end;
  if (Annots <> nil) and (Annots.Count > 0) then
    Entries.Put('Annots', Annots);
  if Entries['Contents'] = nil then
  begin
    S := TPdfStream.Create(Doc, FContent);
    if Compression then
      S.Compress(UseA85);
    Entries.Put('Contents', S);
  end;
  if Entries['Resources'] = nil then
  begin
    R := TPdfResources.Create(Doc, HasImages);
    R.XObjects := XObjects;
    R.ExtGState := ExtGState;
    R.Shading := Shading;
    R.ColorSpace := ColorSpace;
    Entries.Put('Resources', R);
  end;
  if Entries['Parent'] = nil then
    Entries.Put('Parent', Doc.Reference(Doc.Pages));
end;

constructor TPdfForm.Create(ADoc: TPdfDocument; Lx, Ly, Ux, Uy: Double);
begin
  inherited Create(ADoc);
  LowerX := Lx;
  LowerY := Ly;
  UpperX := Ux;
  UpperY := Uy;
end;

procedure TPdfForm.SetStream(const Code: array of string);
begin
  FStream := JoinCode(Code);
end;

function TPdfForm.Format: string;
var
  S: TPdfStream;
  R: TPdfResources;
begin
  S := TPdfStream.Create(Doc, FStream);
  if Compression then
    S.Compress(UseA85);
  R := TPdfResources.Create(Doc, True);
  R.XObjects := XObjects;
  S.Dict.Put('Type', '/XObject');
  S.Dict.Put('Subtype', '/Form');
  S.Dict.Put('FormType', '1');
  S.Dict.Put('BBox', TPdfArray.Create(Doc,
    [LowerX, LowerY, UpperX, UpperY]));
  S.Dict.Put('Matrix', TPdfArray.Create(Doc, [1, 0, 0, 1, 0, 0]));
  S.Dict.Put('Resources', R);
  Result := S.Format;
end;

{ ---- destinations and the outline ---- }

constructor TPdfDestination.Create(ADoc: TPdfDocument;
  const AName: string);
begin
  inherited Create(ADoc);
  FName := AName;
end;

procedure TPdfDestination.SetFit(const Fit: string;
  const Args: array of string);
var
  I: Integer;
begin
  FFit := Fit;
  SetLength(FArgs, Length(Args));
  for I := 0 to High(Args) do
    FArgs[I] := Args[I];
end;

procedure TPdfDestination.SetPage(Page: TPdfRef);
begin
  FPage := Page;
end;

function TPdfDestination.Format: string;
var
  A: TPdfArray;
  I: Integer;
begin
  if FFit = '' then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('format not resolved, probably missing ' +
      'URL scheme or undefined destination target for ''' + FName + '''');
  if FPage = nil then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Page not bound, probably missing URL ' +
      'scheme or undefined destination target for ''' + FName + '''');
  A := TPdfArray.Create(Doc);
  A.Add(FPage);
  A.Add('/' + FFit);
  for I := 0 to High(FArgs) do
    A.Add(FArgs[I]);
  Result := A.Format;
end;

destructor TOutlineNode.Destroy;
begin
  Kids.Free;
  inherited Destroy;
end;

constructor TPdfOutlines.Create(ADoc: TPdfDocument);
begin
  inherited Create(ADoc);
  FStack := TFPList.Create;
  FLevel := -1;
end;

destructor TPdfOutlines.Destroy;
var
  I: Integer;
begin
  { lists that no node holds yet }
  if FStack <> nil then
    for I := 1 to FStack.Count - 1 do
      TObject(FStack[I]).Free;
  FRoot.Free;
  FStack.Free;
  inherited Destroy;
end;

procedure TPdfOutlines.CloseTo(Level: Integer);
var
  Current, Previous: TOutlineList;
  Node: TOutlineNode;
begin
  while Level < FLevel do
  begin
    Current := TOutlineList(FStack.Last);
    Previous := TOutlineList(FStack[FStack.Count - 2]);
    Node := TOutlineNode(Previous.Last);
    if Node.Kids <> nil then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('cannot reset existing sections: ''' +
        Node.Name + '''');
    FStack.Delete(FStack.Count - 1);
    Node.Kids := Current;
    Dec(FLevel);
  end;
end;

procedure TPdfOutlines.AddOutlineEntry(const Name: string; Level: Integer;
  const Title: string; Closed: Boolean);
var
  Node: TOutlineNode;
  List: TOutlineList;
  I: Integer;
begin
  if Level < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('negative levels not allowed');
  if Level > FLevel then
  begin
    if Level > FLevel + 1 then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('can''t jump from outline level ' +
        IntToStr(FLevel) + ' to level ' + IntToStr(Level) +
        ', need intermediates (destinationname=''' + Name +
        ''', title=''' + Title + ''')');
    Inc(FLevel);
    List := TOutlineList.Create(True);
    FStack.Add(List);
    if FRoot = nil then
      FRoot := List;
  end
  else
    CloseTo(Level);
  Node := TOutlineNode.Create;
  Node.Name := Name;
  TOutlineList(FStack.Last).Add(Node);
  I := FindText(FNames, Name);
  if I < 0 then
  begin
    Push(FNames, Name);
    Push(FTitles, Title);
  end
  else
    FTitles[I] := Title;
  if Closed then
    Push(FClosed, Name);
end;

function TPdfOutlines.TitleOf(const Name: string): string;
var
  I: Integer;
begin
  I := FindText(FNames, Name);
  Result := Name;
  if I >= 0 then
    Result := FTitles[I];
end;

function TPdfOutlines.IsClosed(const Name: string): Boolean;
begin
  Result := FindText(FClosed, Name) >= 0;
end;

function TPdfOutlines.CountOf(List: TOutlineList): Integer;
var
  I: Integer;
  Node: TOutlineNode;
begin
  Result := 0;
  for I := 0 to List.Count - 1 do
  begin
    Node := TOutlineNode(List[I]);
    Inc(Result);
    if (Node.Kids <> nil) and not IsClosed(Node.Name) then
      Inc(Result, CountOf(Node.Kids));
  end;
end;

procedure TPdfOutlines.MakeTree(List: TOutlineList; Parent: TPdfObject;
  TopLevel: Boolean; out First, Last: TPdfObject);
var
  LevelName: string;
  I, N: Integer;
  Node: TOutlineNode;
  Entry, Before: TPdfDict;
  Me, KidFirst, KidLast: TPdfObject;
begin
  First := nil;
  Last := nil;
  if TopLevel then
  begin
    LevelName := 'Outline';
    Parent := Doc.Reference(Self);
  end
  else
  begin
    Inc(FCount);
    LevelName := 'Outline.' + IntToStr(FCount);
  end;
  Before := nil;
  for I := 0 to List.Count - 1 do
  begin
    Node := TOutlineNode(List[I]);
    Entry := TPdfDict.Create(Doc);
    Entry.Put('Parent', Parent);
    Me := Doc.Reference(Entry, LevelName + '.' + IntToStr(I));
    if Before <> nil then
    begin
      Before.Put('Next', Me);
      Entry.Put('Prev', Last);
    end;
    if First = nil then
      First := Me;
    Last := Me;
    Before := Entry;
    if Node.Kids <> nil then
    begin
      N := CountOf(Node.Kids);
      MakeTree(Node.Kids, Me, False, KidFirst, KidLast);
      Entry.Put('First', KidFirst);
      Entry.Put('Last', KidLast);
      if IsClosed(Node.Name) then
        N := -N;
      Entry.Put('Count', IntToStr(N));
    end;
    Entry.Put('Title', TPdfString.Create(Doc, TitleOf(Node.Name)));
    Entry.Put('Dest', Doc.BookmarkReference(Node.Name));
  end;
end;

procedure TPdfOutlines.Prepare;
begin
  if FReady <> 0 then
    Exit;
  if FRoot = nil then
  begin
    FReady := -1;
    Exit;
  end;
  CloseTo(0);
  FCount := CountOf(FRoot);
  MakeTree(FRoot, nil, True, FFirst, FLast);
  FReady := 1;
end;

function TPdfOutlines.Format: string;
var
  D: TPdfDict;
begin
  D := TPdfDict.Create(Doc);
  D.Put('Type', '/Outlines');
  D.Put('Count', IntToStr(FCount));
  D.Put('First', FFirst);
  D.Put('Last', FLast);
  Result := D.Format;
end;

{ ---- TPdfInfo ---- }

constructor TPdfInfo.Create(ADoc: TPdfDocument);
begin
  inherited Create(ADoc);
  Producer := ProducerName;
  Creator := 'anonymous';
  Title := 'untitled';
  Author := 'anonymous';
  Subject := 'unspecified';
end;

function TPdfInfo.Format: string;
var
  D: TPdfDict;

  procedure Add(const Key, Value: string);
  begin
    D.Put(Key, TPdfString.Create(Doc, Value));
  end;

begin
  D := TPdfDict.Create(Doc);
  Add('Title', Title);
  Add('Author', Author);
  Add('CreationDate', Doc.DateText);
  Add('ModDate', Doc.DateText);
  Add('Producer', Producer);
  Add('Creator', Creator);
  Add('Subject', Subject);
  Add('Keywords', Keywords);
  D.Put('Trapped', '/False');
  Result := D.Format;
end;

{ ---- TPdfDocument ---- }

constructor TPdfDocument.Create(ACompression, AInvariant: Boolean;
  const Lang: string);
begin
  inherited Create;
  FOwned := TFPObjectList.Create(True);
  FDelayed := TFPObjectList.Create(False);
  FStates := TFPObjectList.Create(False);
  FNames := TStringList.Create;
  FNames.CaseSensitive := True;
  FNames.UseLocale := False;
  FNames.Sorted := True;
  FDestinations := TStringList.Create;
  FDestinations.CaseSensitive := True;
  FDestinations.UseLocale := False;
  FDestinations.Sorted := True;
  FPageCount := 1;
  FMajor := 1;
  FMinor := 3;
  FCompression := ACompression;
  FInvariant := AInvariant;
  FSignature := 'a reportlab document';
  SetTimeStamp;
  FCatalog := TPdfCatalog.Create(Self);
  FPages := TPdfPages.Create(Self);
  FCatalog.Entries.Put('Pages', FPages);
  if Lang <> '' then
    FCatalog.Entries.Put('Lang', TPdfString.Create(Self, Lang));
  FOutlines := TPdfOutlines.Create(Self);
  FCatalog.Entries.Put('Outlines', FOutlines);
  FInfo := TPdfInfo.Create(Self);
  Reference(TPdfDict.Create(Self), BASIC_FONTS);
end;

destructor TPdfDocument.Destroy;
begin
  FDestinations.Free;
  FNames.Free;
  FStates.Free;
  FDelayed.Free;
  FOwned.Free;
  inherited Destroy;
end;

procedure TPdfDocument.Own(Obj: TObject);
begin
  FOwned.Add(Obj);
end;

procedure TPdfDocument.SetTimeStamp;
var
  Epoch, Text: string;
  Secs: Int64;
  When_: TDateTime;
  Ms: Word;
  Offset: Integer;
begin
  Epoch := Trim(GetEnvironmentVariable('SOURCE_DATE_EPOCH'));
  if FInvariant or (Epoch <> '') then
  begin
    Secs := 946684800;
    Text := '946684800.0';
    if Epoch <> '' then
    begin
      Secs := StrToInt64(Epoch);
      Text := IntToStr(Secs);
    end;
    When_ := UnixToDateTime(Secs);
  end
  else
  begin
    When_ := Now;
    { in minutes, west is positive }
    Offset := -GetLocalTimeOffset;
    FZoneH := Offset div 60;
    Text := FloatToStr(When_ - Offset / 1440, InvariantFloatSettings);
  end;
  DecodeDate(When_, FStampY, FStampM, FStampD);
  DecodeTime(When_, FStampH, FStampN, FStampS, Ms);
  FSignature := FSignature + Text;
end;

function TPdfDocument.DateText: string;
const
  SIGNS: array[Boolean] of string = ('+', '-');
begin
  if Assigned(FInfo.DateFormatter) then
    Exit(FInfo.DateFormatter(FStampY, FStampM, FStampD, FStampH, FStampN,
      FStampS));
  Result := SysUtils.Format('D:%.4d%.2d%.2d%.2d%.2d%.2d%s%.2d''%.2d''',
    [FStampY, FStampM, FStampD, FStampH, FStampN, FStampS,
    SIGNS[FZoneH < 0], Abs(FZoneH), FZoneM]);
end;

function TPdfDocument.Raw(const Text: string): TPdfRaw;
begin
  Result := TPdfRaw.Create(Self, Text);
end;

function TPdfDocument.Num(Value: Double): TPdfRaw;
begin
  Result := TPdfRaw.Create(Self, PdfBasics.FpStr(Value));
end;

function TPdfDocument.NameObj(const Text: string): TPdfRaw;
begin
  Result := TPdfRaw.Create(Self, PdfBasics.PdfNameText(Text));
end;

function TPdfDocument.Ref(const Name: string): TPdfRef;
begin
  Result := TPdfRef.Create(Self, Name);
end;

function TPdfDocument.NumberOf(const Name: string): Integer;
var
  I: Integer;
begin
  if FNames.Find(Name, I) then
    Result := PtrInt(FNames.Objects[I])
  else
    Result := 0;
end;

function TPdfDocument.FindObject(const Name: string): TPdfObject;
var
  N: Integer;
begin
  N := NumberOf(Name);
  Result := nil;
  if N > 0 then
    Result := FObjects[N];
end;

function TPdfDocument.Reference(Obj: TPdfObject; const Name: string):
  TPdfObject;
var
  Key: string;
begin
  if (Name = '') and ((Obj is TPdfRaw) or (Obj is TPdfRef)) then
    Exit(Obj);
  if Obj.InternalName <> '' then
  begin
    if (Name <> '') and (Name <> Obj.InternalName) then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('attempt to reregister object ''' +
        Obj.InternalName + ''' with new name ''' + Name + '''');
    Exit(Ref(Obj.InternalName));
  end;
  Inc(FObjectCount);
  Key := Name;
  if Key = '' then
    Key := 'R' + IntToStr(FObjectCount);
  if NumberOf(Key) > 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('redefining named object: ''' + Key + '''');
  Obj.InternalName := Key;
  if FObjectCount > High(FObjects) then
    SetLength(FObjects, 2 * FObjectCount + 32);
  FObjects[FObjectCount] := Obj;
  FNames.AddObject(Key, TObject(PtrInt(FObjectCount)));
  Result := Ref(Key);
end;

procedure TPdfDocument.EnsureVersion(Major, Minor: Integer);
begin
  if (Major > FMajor) or ((Major = FMajor) and (Minor > FMinor)) then
  begin
    FMajor := Major;
    FMinor := Minor;
  end;
end;

procedure TPdfDocument.InPage;
begin
  if (FInObject <> '') and (FInObject <> 'page') then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('can''t go in page already in object ' +
      FInObject);
  FInObject := 'page';
end;

procedure TPdfDocument.InForm;
begin
  FInObject := 'form';
end;

function TPdfDocument.ThisPageName: string;
begin
  Result := 'Page' + IntToStr(FPageCount);
end;

procedure TPdfDocument.AddPage(Page: TPdfPage);
begin
  Reference(Page, ThisPageName);
  FPages.AddPage(Page);
  Inc(FPageCount);
  FInObject := '';
end;

function TPdfDocument.XObjectName(const Name: string): string;
begin
  Result := 'FormXob.' + Name;
end;

procedure TPdfDocument.AddForm(const Name: string; Form: TPdfObject);
begin
  Reference(Form, XObjectName(Name));
  FInObject := '';
end;

function TPdfDocument.HasForm(const Name: string): Boolean;
begin
  Result := NumberOf(XObjectName(Name)) > 0;
end;

function TPdfDocument.FormBox(const Name: string): TDoubles;
var
  Obj: TPdfObject;
begin
  Result := nil;
  Obj := FindObject(XObjectName(Name));
  if Obj = nil then
    Exit;
  if not (Obj is TPdfForm) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(
      'I don''t understand the form instance ''' + Name + '''');
  Result := PdfBasics.Doubles([TPdfForm(Obj).LowerX, TPdfForm(Obj).LowerY,
    TPdfForm(Obj).UpperX, TPdfForm(Obj).UpperY]);
end;

procedure TPdfDocument.AddAnnotation(const Name: string;
  Annotation: TPdfObject);
begin
  Reference(Annotation, 'Annot.' + Name);
end;

function TPdfDocument.RefAnnotation(const Name: string): TPdfRef;
begin
  Result := Ref('Annot.' + Name);
end;

function TPdfDocument.AddShading(Shading: TPdfObject): string;
begin
  Result := 'Sh' + IntToStr(FShadingCount);
  Reference(Shading, Result);
  Inc(FShadingCount);
end;

{ the PostScript that mixes the ink out of the four colours }
function TintCode(const C: TPdfColor): string;
var
  V: array[0..3] of Double;
  I: Integer;
begin
  V[0] := C.Cyan;
  V[1] := C.Magenta;
  V[2] := C.Yellow;
  V[3] := C.Black;
  Result := '';
  for I := 0 to 2 do
    if V[I] = 0 then
      Result := Result + '0.0 exch '
    else
      Result := Result + 'dup ' + Json.PythonFloatRepr(V[I]) + ' mul exch ';
  if V[3] = 0 then
    Result := Result + 'pop 0.0'
  else
    Result := Result + Json.PythonFloatRepr(V[3]) + ' mul';
  Result := '{' + Result + '}';
end;

procedure TPdfDocument.AddColor(const C: TPdfColor;
  out Name, SpotName: string);
var
  Sep: TPdfArray;
  Tint: TPdfStream;
begin
  SpotName := C.SpotName;
  if SpotName = '' then
  begin
    if (C.Cyan = 0) and (C.Magenta = 0) and (C.Yellow = 0) then
      SpotName := 'BLACK'
    else if (C.Black = 0) and (C.Magenta = 0) and (C.Yellow = 0) then
      SpotName := 'CYAN'
    else if (C.Cyan = 0) and (C.Black = 0) and (C.Yellow = 0) then
      SpotName := 'MAGENTA'
    else if (C.Cyan = 0) and (C.Magenta = 0) and (C.Black = 0) then
      SpotName := 'YELLOW'
    else
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('CMYK colour ' + PdfColors.ColorRepr(C) +
        ' used without a spotName');
  end;
  Name := PdfBasics.PdfNameText(SpotName);
  Delete(Name, 1, 1);
  if NumberOf(Name) > 0 then
    Exit;
  Tint := TPdfStream.Create(Self, TintCode(C));
  Tint.Dict.Put('FunctionType', '4');
  Tint.Dict.Put('Domain', '[ 0 1 ]');
  Tint.Dict.Put('Range', '[ 0 1 0 1 0 1 0 1 ]');
  Sep := TPdfArray.Create(Self);
  Sep.Add('/Separation');
  Sep.Add('/' + Name);
  Sep.Add('/DeviceCMYK');
  Sep.Add(Tint);
  Reference(Sep, Name);
end;

function TPdfDocument.BookmarkReference(const Name: string):
  TPdfDestination;
var
  I: Integer;
begin
  if FDestinations.Find(Name, I) then
    Exit(TPdfDestination(FDestinations.Objects[I]));
  Result := TPdfDestination.Create(Self, Name);
  FDestinations.AddObject(Name, Result);
end;

procedure TPdfDocument.AddFontMapping(const FontName, Inner: string);
begin
  Push(FFontNames, FontName);
  Push(FFontRefs, Inner);
end;

function TPdfDocument.FontCount: Integer;
begin
  Result := Length(FFontNames);
end;

function TPdfDocument.InternalFontName(const FontName: string): string;
var
  I: Integer;
  Font: TPdfFont;
begin
  I := FindText(FFontNames, FontName);
  if I < 0 then
  begin
    if not PdfFonts.TryGetFont(FontName, Font) then
      { DOWNPORT: raise -> error code }
      raise EPdfError.Create('Font ''' + FontName + ''' not known!');
    if Font.Dynamic then
      { DOWNPORT: raise -> error code }
      raise EPdfError.Create('getInternalFontName(''' + FontName +
        ''') called for a dynamic font');
    Font.AddObjects(Self);
    I := FindText(FFontNames, FontName);
  end;
  Result := FFontRefs[I];
end;

function TPdfDocument.AvailableFonts: TStringArray;
var
  I, J: Integer;
  T: string;
  Std: TStringArray;
begin
  Result := System.Copy(FFontNames, 0, Length(FFontNames));
  Std := PdfFonts.StandardFonts;
  for I := 0 to High(Std) do
    if FindText(Result, Std[I]) < 0 then
      Push(Result, Std[I]);
  for I := 1 to High(Result) do
  begin
    T := Result[I];
    J := I;
    while (J > 0) and (CompareStr(Result[J - 1], T) > 0) do
    begin
      Result[J] := Result[J - 1];
      Dec(J);
    end;
    Result[J] := T;
  end;
end;

type
  { which font a state belongs to }
  TStateOf = class
  public
    Owner: TObject;
    State: TPdfDelayed;
  end;

function TPdfDocument.FontState(Owner: TObject): TPdfDelayed;
var
  I: Integer;
begin
  for I := 0 to FStates.Count - 1 do
    if TStateOf(FStates[I]).Owner = Owner then
      Exit(TStateOf(FStates[I]).State);
  Result := nil;
end;

procedure TPdfDocument.AddFontState(Owner: TObject; State: TPdfDelayed);
var
  Item: TStateOf;
begin
  Item := TStateOf.Create;
  Item.Owner := Owner;
  Item.State := State;
  Own(Item);
  Own(State);
  FStates.Add(Item);
end;

procedure TPdfDocument.Delay(State: TPdfDelayed);
begin
  FDelayed.Add(State);
end;

function TPdfDocument.IdText: string;
var
  Hex: string;
begin
  Hex := '<' + PdfBasics.Md5Hex(FSignature) + '>';
  Result := #10'[' + Hex + Hex + ']'#10'% ' + IdRemark + #10;
end;

function TPdfDocument.GetPdfData: string;
var
  I, Count: Integer;
  Parts: TStringArray;
  Offset, XrefAt: Int64;
  B: TStringBuilder;
  Trailer: TPdfDict;

  procedure Add(const S: string);
  begin
    if Count > High(Parts) then
      SetLength(Parts, 2 * Count + 32);
    Parts[Count] := S;
    Inc(Count);
    Inc(Offset, Length(S));
  end;

begin
  if FSaved then
    { DOWNPORT: raise -> error code }
    raise EPyRuntimeError.Create(
      'class PDFDocument instances can only be saved once');
  FSaved := True;
  I := 0;
  while I < FDelayed.Count do
  begin
    TPdfDelayed(FDelayed[I]).AddObjects(Self);
    Inc(I);
  end;
  FSignature := FSignature + FInfo.Title + FInfo.Author + FInfo.Subject +
    FInfo.Keywords;
  Reference(FCatalog);
  Reference(FInfo);
  FOutlines.Prepare;
  if FOutlines.FReady < 0 then
    FCatalog.Entries.Remove('Outlines');

  Parts := nil;
  Count := 0;
  Offset := 0;
  Add(SysUtils.Format('%%PDF-%d.%d', [FMajor, FMinor]) + #10'%'#$93#$8C#$8B +
    #$9E' ' + HeaderRemark + #10);
  { more objects may turn up while these are written }
  I := 1;
  while I <= FObjectCount do
  begin
    if I > High(FOffsets) then
      SetLength(FOffsets, 2 * I + 32);
    FOffsets[I] := Offset;
    Add(IntToStr(I) + ' 0 obj'#10);
    Add(FObjects[I].Format);
    if (Parts[Count - 1] = '') or
      (Parts[Count - 1][Length(Parts[Count - 1])] <> #10) then
      Add(#10);
    Add('endobj'#10);
    Inc(I);
  end;
  XrefAt := Offset;
  B := PyTypes.SBCreate;
  PyTypes.SBAppend(B, 'xref'#10'0 ' + IntToStr(FObjectCount + 1) +
    #10'0000000000 65535 f '#10);
  for I := 1 to FObjectCount do
    PyTypes.SBAppend(B, SysUtils.Format('%.10d 00000 n '#10,
      [FOffsets[I]]));
  Add(PyTypes.SBToString(B));
  Trailer := TPdfDict.Create(Self);
  Trailer.Put('Size', IntToStr(FObjectCount + 1));
  Trailer.Put('Root', Reference(FCatalog));
  Trailer.Put('Info', Reference(FInfo));
  Trailer.Put('ID', IdText);
  Add('trailer'#10 + Trailer.Written(#10) + #10'startxref'#10 +
    IntToStr(XrefAt) + #10'%%EOF'#10);
  B := PyTypes.SBCreate;
  for I := 0 to Count - 1 do
    PyTypes.SBAppend(B, Parts[I]);
  Result := PyTypes.SBToString(B);
end;

procedure TPdfDocument.SaveToStream(Stream: TStream);
var
  Data: string;
begin
  Data := GetPdfData;
  Stream.WriteBuffer(Data[1], Length(Data));
end;

procedure TPdfDocument.SaveToFile(const FileName: string);
var
  F: TFileStream;
begin
  F := TFileStream.Create(FileName, fmCreate);
  try
    SaveToStream(F);
  finally
    F.Free;
  end;
end;

end.
