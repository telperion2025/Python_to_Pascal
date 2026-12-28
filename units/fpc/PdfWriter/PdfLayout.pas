unit PdfLayout;

{ PdfLayout - documents that fill their pages by themselves: a story of
  paragraphs, tables, pictures and lists flows from page to page.

    Doc := TSimpleDoc.Create('report.pdf');
    Story := TStory.Create;
    Sheet := TStyleSheet.CreateSample;
    try
      Story.Add(TParagraph.Create('The <b>first</b> paragraph.',
        Sheet['Normal']));
      Story.Add(TSpacer.Create(0, 12));
      Story.Add(TPageBreak.Create);
      Doc.Build(Story);
    finally
      Sheet.Free;
      Story.Free;
      Doc.Free;
    end;

  TParagraph is in PdfParagraphs, TTable in PdfTables and TStyleSheet in
  PdfStyles.

  Translated from platypus/doctemplate.py, platypus/frames.py and
  platypus/flowables.py of the package reportlab 5.2.0 (BSD; see NOTICE.md
  and LICENSE-reportlab.txt). A part of PdfWriter; see PdfCanvas.pas.

  Adaptations:
  - Ownership: a story frees what was added to it, and so does everything
    that holds other flowables, such as TKeepTogether.
  - Build leaves the story as it is, where reportlab empties the list.
  - What reportlab gives to a document as arguments are its fields, and
    the record Options for the canvas.
  - A flowable of your own is a class with Wrap and Draw, and Split if it
    can be cut into pieces.

  Not here: BalancedColumns, FrameSplitter, FrameBG, PTOContainer,
  ParagraphAndImage, ImageAndFlowables, PlacedStory, XPreformatted and the
  flowables that run Python code; SimpleIndex. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PdfBasics, PdfColors, PdfFonts,
  PdfPageSizes, PdfPictures, PdfCanvas, PdfStyles;

type
  { something is too large for the page }
  ELayoutError = class(EPyError);

  TFrame = class;
  TDocTemplate = class;
  TFlowable = class;

  TFlowables = array of TFlowable;

  { page and frame breaks that a style may ask for }
  TBreakBefore = (bbNone, bbPage, bbFrame);

  TFlowable = class
  private
    FOwner: TFlowable;
    FOwned: TFPList;
    FCanvas: TPdfCanvas;
    FFrame: TFrame;
    FPostponed, FSkipBreak: Boolean;
    FKeep, FKeepOld: Integer;
    procedure SetKeep(V: Boolean);
  protected
    { is it an indenter, which only changes the frame? }
    function IsIndenter: Boolean; virtual;
    { how wide it is without a wrap; False if that is not known }
    function FixedWidth(out W: Double): Boolean; virtual;
    { the values of the style, if there is one }
    function StyleSpaceBefore: Double; virtual;
    function StyleSpaceAfter: Double; virtual;
    function StyleKeepWithNext: Boolean; virtual;
    { after a wrap: the number of lines, or -1 if it has none }
    function LineCount: Integer; virtual;
    function IsJustified: Boolean; virtual;
    { may it be in a TKeepTogether that the document makes? }
    function LocChanger: Boolean; virtual;
    function IsContainer: Boolean; virtual;
    { is it placed even if it has no height? }
    function ZeroSize: Boolean; virtual;
    { the space of the one before stays valid after it }
    function SpaceTransfer: Boolean; virtual;
    function BreakBefore: TBreakBefore; virtual;
    function AlignShift(X, Rest: Double): Double;
    { this one frees F, unless another one already does }
    function Keep(F: TFlowable): TFlowable;
    { the space of its own or of its style }
    function OwnSpaceBefore: Double;
    function OwnSpaceAfter: Double;
    { the document, while it is built; or nil }
    function Document: TDocTemplate;
    property Frame: TFrame read FFrame;
  public
    Width, Height: Double;
    HAlign: TTextAlign;
    { PDF_AUTO: that of the style, or none }
    SpaceBefore, SpaceAfter: Double;
    { a box around it, to look for errors }
    ShowBoundary: Boolean;
    constructor Create;
    destructor Destroy; override;
    { find the size for this much room and set Width and Height. Canvas is
      there meanwhile. }
    procedure Wrap(AvailWidth, AvailHeight: Double;
      out W, H: Double); virtual;
    { draw it; 0, 0 is its lower left corner }
    procedure Draw; virtual;
    { pieces of which the first one fits; nil if that is impossible }
    function Split(AvailWidth, AvailHeight: Double): TFlowables; virtual;
    function MinWidth: Double; virtual;
    function GetSpaceBefore: Double; virtual;
    function GetSpaceAfter: Double; virtual;
    function GetKeepWithNext: Boolean;
    procedure WrapOn(C: TPdfCanvas; AvailWidth, AvailHeight: Double;
      out W, H: Double);
    function SplitOn(C: TPdfCanvas; AvailWidth, AvailHeight: Double):
      TFlowables;
    procedure DrawOn(C: TPdfCanvas; X, Y: Double; Rest: Double = 0);
      virtual;
    { for a message }
    function Identity: string; virtual;
    { not at the end of a page while the next one is on another }
    property KeepWithNext: Boolean read GetKeepWithNext write SetKeep;
    property Canvas: TPdfCanvas read FCanvas;
  end;

  { the flowables of a document }
  TStory = class(TFlowable)
  private
    FItems: TFPList;
    function GetItem(I: Integer): TFlowable;
  public
    constructor Create;
    destructor Destroy; override;
    { gives F back }
    function Add(F: TFlowable): TFlowable;
    function Count: Integer;
    property Items[I: Integer]: TFlowable read GetItem; default;
  end;

  { ---- simple ones ---- }

  TSpacer = class(TFlowable)
  protected
    function FixedWidth(out W: Double): Boolean; override;
  public
    constructor Create(AWidth, AHeight: Double);
  end;

  { a place for links }
  TAnchor = class(TSpacer)
  private
    FName: string;
  protected
    function ZeroSize: Boolean; override;
    function SpaceTransfer: Boolean; override;
  public
    constructor Create(const Name: string);
    procedure Draw; override;
  end;

  { HRFlowable: a line across }
  TRule = class(TFlowable)
  private
    FReal: Double;
  public
    { of the room there is, if above 0; else Width counts }
    Percent: Double;
    Thickness: Double;
    { 0 flat, 1 round, 2 square }
    LineCap: Integer;
    Color: TPdfColor;
    Dash: TDoubles;
    constructor Create(APercent: Double = 80; AThickness: Double = 1);
    procedure Wrap(AvailWidth, AvailHeight: Double;
      out W, H: Double); override;
    procedure Draw; override;
  end;

  { text with the lines as they are }
  TPreformatted = class(TFlowable)
  private
    FLines: TStringArray;
    FStyle: TParagraphStyle;
  protected
    function StyleSpaceBefore: Double; override;
    function StyleSpaceAfter: Double; override;
    function StyleKeepWithNext: Boolean; override;
    function BreakBefore: TBreakBefore; override;
  public
    { Dedent takes so many letters off each line. Lines longer than
      MaxLength, if that is not 0, are cut behind one of SplitChars, and
      NewLine begins what is left. }
    constructor Create(const Text: string; const Style: TParagraphStyle;
      Dedent: Integer = 0; MaxLength: Integer = 0;
      const SplitChars: string = '[{( ,.;:/\-';
      const NewLine: string = '');
    procedure Wrap(AvailWidth, AvailHeight: Double;
      out W, H: Double); override;
    function Split(AvailWidth, AvailHeight: Double): TFlowables; override;
    procedure Draw; override;
    function MinWidth: Double; override;
    property Lines: TStringArray read FLines;
  end;

  { Image }
  TPictureKind = (pkDirect, pkPercentage, pkProportional);

  TPictureFlowable = class(TFlowable)
  private
    FFileName: string;
    FPicture: TPdfPicture;
    procedure SetSize(W, H, AWidth, AHeight: Double; Kind: TPictureKind);
  protected
    function FixedWidth(out W: Double): Boolean; override;
  public
    { in pixels }
    ImageWidth, ImageHeight: Double;
    { on the page }
    DrawWidth, DrawHeight: Double;
    { auto, or '' }
    Mask: string;
    { one pixel is one point if no size is given. With pkPercentage the
      size is in percent of that, and with pkProportional it is a box into
      which the picture has to fit. }
    constructor Create(const FileName: string; AWidth: Double = PDF_AUTO;
      AHeight: Double = PDF_AUTO; Kind: TPictureKind = pkDirect);
    { the flowable frees the picture }
    constructor CreateFrom(Picture: TPdfPicture;
      AWidth: Double = PDF_AUTO; AHeight: Double = PDF_AUTO;
      Kind: TPictureKind = pkDirect);
    destructor Destroy; override;
    procedure Wrap(AvailWidth, AvailHeight: Double;
      out W, H: Double); override;
    procedure Draw; override;
  end;

  { ---- page breaks ---- }

  { the next page begins; Template is the page template for it, if it is
    to change }
  TPageBreak = class(TFlowable)
  protected
    function LocChanger: Boolean; override;
  public
    Template: string;
    constructor Create(const ATemplate: string = '');
    procedure Wrap(AvailWidth, AvailHeight: Double;
      out W, H: Double); override;
  end;

  { not if the page is still empty }
  TPageBreakIfNotEmpty = class(TPageBreak);

  { a new frame if there is less room than this }
  TCondPageBreak = class(TFlowable)
  private
    FNeed: Double;
  protected
    function LocChanger: Boolean; override;
  public
    constructor Create(Need: Double);
    procedure Wrap(AvailWidth, AvailHeight: Double;
      out W, H: Double); override;
  end;

  { ---- changes of the frame ---- }

  { FrameActionFlowable }
  TFrameAction = class(TFlowable)
  public
    procedure Apply(F: TFrame); virtual; abstract;
  end;

  { what follows is moved in at the left and the right; negative numbers
    end that }
  TIndenter = class(TFrameAction)
  protected
    function FixedWidth(out W: Double): Boolean; override;
    function IsIndenter: Boolean; override;
    function ZeroSize: Boolean; override;
  public
    Left, Right: Double;
    constructor Create(ALeft: Double; ARight: Double = 0);
    procedure Apply(F: TFrame); override;
  end;

  TNotAtTopPageBreak = class(TFrameAction)
  private
    FTemplate: string;
  protected
    function LocChanger: Boolean; override;
  public
    constructor Create(const Template: string = '');
    procedure Apply(F: TFrame); override;
  end;

  { ---- orders to the document ---- }

  { ActionFlowable: draws nothing }
  TDocAction = class(TFlowable)
  public
    procedure Apply(Doc: TDocTemplate); virtual;
  end;

  { goes on in the next frame, or in the one with this name }
  TFrameBreak = class(TDocAction)
  private
    FFrameId: string;
  protected
    function LocChanger: Boolean; override;
  public
    constructor Create(const FrameId: string = '');
    procedure Apply(Doc: TDocTemplate); override;
  end;

  { after this frame comes the one with the name }
  TNextFrame = class(TDocAction)
  private
    FFrameId: string;
  protected
    function LocChanger: Boolean; override;
  public
    constructor Create(const FrameId: string);
    procedure Apply(Doc: TDocTemplate); override;
  end;

  { from the next page on this template; with several names they take
    turns, and '*' marks where they begin again }
  TNextPageTemplate = class(TDocAction)
  private
    FIds: TStringArray;
  protected
    function LocChanger: Boolean; override;
  public
    constructor Create(const Id: string); overload;
    constructor Create(const Ids: array of string); overload;
    procedure Apply(Doc: TDocTemplate); override;
  end;

  { ---- flowables with others inside ---- }

  { all on one page if possible }
  TKeepTogether = class(TFlowable)
  private
    FContent: TFlowables;
    FH, FH0, FWrapW, FWrapH: Double;
    FWrapped: Boolean;
  protected
    function IsContainer: Boolean; override;
  public
    { cut it at once if it is too large even for a whole page }
    SplitAtTop: Boolean;
    { do not keep more than this together }
    MaxHeight: Double;
    constructor Create(const Content: array of TFlowable);
    procedure Wrap(AvailWidth, AvailHeight: Double;
      out W, H: Double); override;
    function Split(AvailWidth, AvailHeight: Double): TFlowables; override;
    function GetSpaceBefore: Double; override;
    function GetSpaceAfter: Double; override;
    property Content: TFlowables read FContent;
  end;

  { _Container: draws its content below each other }
  TContainer = class(TFlowable)
  protected
    FContent: TFlowables;
    function IsContainer: Boolean; override;
    function GetContent: TFlowables; virtual;
    procedure DrawContent(C: TPdfCanvas; X, Y, Rest, Scale: Double);
  public
    procedure DrawOn(C: TPdfCanvas; X, Y: Double; Rest: Double = 0);
      override;
    function GetSpaceBefore: Double; override;
    function GetSpaceAfter: Double; override;
    property Content: TFlowables read GetContent;
  end;

  { what happens to content that is too large }
  TOverflowMode = (omError, omOverflow, omShrink, omTruncate);

  { a box of this size at most }
  TKeepInFrame = class(TContainer)
  private
    FScale: Double;
  public
    MaxWidth, MaxHeight: Double;
    Mode: TOverflowMode;
    { 0 for MaxWidth or MaxHeight is all the room there is }
    constructor Create(AMaxWidth, AMaxHeight: Double;
      const AContent: array of TFlowable; AMode: TOverflowMode = omShrink);
    procedure Wrap(AvailWidth, AvailHeight: Double;
      out W, H: Double); override;
    procedure DrawOn(C: TPdfCanvas; X, Y: Double; Rest: Double = 0);
      override;
  end;

  { ---- lists ---- }

  TBullet = record
    Shown: Boolean;
    Value: string;
    Style: TListStyle;
    Dedent: Double;
  end;

  { LIIndenter: one flowable of a list }
  TListPart = class(TFlowable)
  private
    FPart: TFlowable;
    FBullet: TBullet;
    FLeft, FRight: Double;
    procedure DrawBullet(C: TPdfCanvas; X, Y: Double);
  protected
    function StyleSpaceBefore: Double; override;
    function StyleSpaceAfter: Double; override;
    function StyleKeepWithNext: Boolean; override;
    function LineCount: Integer; override;
    function IsJustified: Boolean; override;
  public
    constructor Create(APart: TFlowable; Left, Right: Double);
    procedure Wrap(AvailWidth, AvailHeight: Double;
      out W, H: Double); override;
    function Split(AvailWidth, AvailHeight: Double): TFlowables; override;
    function MinWidth: Double; override;
    procedure DrawOn(C: TPdfCanvas; X, Y: Double; Rest: Double = 0);
      override;
    property Part: TFlowable read FPart;
  end;

  { ListItem }
  TListItem = class
  private
    FParts: TFlowables;
    FBare: Boolean;
  public
    { the number, or the sign; '' counts on }
    Value: string;
    { does Style count, or that of the list? }
    HasStyle: Boolean;
    Style: TListStyle;
    SpaceBefore, SpaceAfter: Double;
  end;

  { ListFlowable: with numbers or signs in front }
  TListFlowable = class(TContainer)
  private
    FItems: array of TListItem;
    FStyle: TListStyle;
    FStart: TStringArray;
    FAuto, FMade: Boolean;
    FDims: Double;
    procedure Make;
  protected
    function GetContent: TFlowables; override;
  public
    { above the list }
    Caption: TFlowable;
    constructor Create(const Style: TListStyle);
    destructor Destroy; override;
    { one item; a list inside of it has no number of its own }
    function Add(F: TFlowable): TListItem;
    { one item of several flowables }
    function AddItem(const Parts: array of TFlowable): TListItem;
    { something without a number }
    procedure AddBare(F: TFlowable);
    procedure Wrap(AvailWidth, AvailHeight: Double;
      out W, H: Double); override;
    function Split(AvailWidth, AvailHeight: Double): TFlowables; override;
  end;

  { ---- frames, pages and documents ---- }

  { a box on a page that is filled from above }
  TFrame = class
  private
    FX, FY, FAvailW, FAvailH, FPrevSpace: Double;
    FLeftExtra, FRightExtra: Double;
    FAtTop: Boolean;
    FGenerated: TFlowables;
    procedure Geometry;
    function AvailableWidth: Double;
  public
    Id: string;
    X1, Y1, Width, Height: Double;
    LeftPadding, BottomPadding, RightPadding, TopPadding: Double;
    ShowBoundary: Boolean;
    BoundaryColor: TPdfColor;
    constructor Create(AX1, AY1, AWidth, AHeight: Double;
      const AId: string = '');
    procedure SetPadding(Left, Bottom, Right, Top: Double);
    { empty again }
    procedure Reset;
    { place F below what is there; False if there is no room }
    function Add(F: TFlowable; C: TPdfCanvas): Boolean;
    function Split(F: TFlowable; C: TPdfCanvas): TFlowables;
    { as many of the story as fit, from First on; First becomes the next }
    procedure AddFrom(Story: TStory; var First: Integer; C: TPdfCanvas);
    procedure DrawBoundary(C: TPdfCanvas);
    procedure AddGenerated(F: TFlowable);
    { where the next one goes }
    property Y: Double read FY;
    property AtTop: Boolean read FAtTop;
  end;

  TPageEvent = procedure(C: TPdfCanvas; Doc: TDocTemplate) of object;
  TPageProc = procedure(C: TPdfCanvas; Doc: TDocTemplate);

  { what the pages look like: their frames, and what is drawn on each of
    them }
  TPageTemplate = class
  private
    FFrames: array of TFrame;
  public
    Id: string;
    { Width 0: that of the document }
    PageSize: TPageSize;
    { the template of the page after it; '' stays }
    AutoNext: string;
    OnPage, OnPageEnd: TPageEvent;
    OnPageProc, OnPageEndProc: TPageProc;
    { the document frees the frames }
    constructor Create(const AId: string;
      const Frames: array of TFrame);
    procedure BeforeDrawPage(C: TPdfCanvas; Doc: TDocTemplate); virtual;
    procedure AfterDrawPage(C: TPdfCanvas; Doc: TDocTemplate); virtual;
  end;

  { BaseDocTemplate }
  TDocTemplate = class
  private
    FFileName: string;
    FTemplates: array of TPageTemplate;
    FFrames: TFPList;
    FPool: TStory;
    FCanvas: TPdfCanvas;
    FHanging: TFlowables;
    FTemplate: TPageTemplate;
    FFrame: TFrame;
    FNextTemplate, FNextFrame: Integer;
    FCycle: array of TPageTemplate;
    FCycleAt, FCycleRestart: Integer;
    FPage, FFlowables, FEmptyPages: Integer;
    FLeftExtra, FRightExtra: Double;
    FMeasuring, FMulti: Boolean;
    FKept, FPostponed: TFPList;
    FIndexing: TFPList;
    FData: string;
    procedure SetPageTemplate;
    function FindTemplate(const Id: string): Integer;
    function FrameIndex: Integer;
    procedure CleanHanging;
    procedure HandleBreakBefore(var L: TFlowables);
    procedure HandleKeepWithNext(var L: TFlowables);
    procedure HandleFlowable(var L: TFlowables);
    procedure NextTemplates(const Ids: array of string);
    function SameTemplate(const Id: string): Boolean;
    function PeekNextFrame: TFrame;
    procedure Undo;
    procedure Finish;
  protected
    procedure HandleDocumentBegin; virtual;
    procedure HandlePageBegin; virtual;
    procedure HandlePageEnd; virtual;
    procedure HandlePageBreak; virtual;
    procedure HandleFrameBegin; virtual;
    procedure HandleFrameEnd; virtual;
    { to be overridden }
    procedure BeforeDocument; virtual;
    procedure BeforePage; virtual;
    procedure AfterPage; virtual;
    { F has been drawn: the place for Notify and for outlines }
    procedure AfterFlowable(F: TFlowable); virtual;
  public
    { page size, compression and so on }
    Options: TCanvasOptions;
    LeftMargin, RightMargin, TopMargin, BottomMargin: Double;
    AllowSplitting, ShowBoundary: Boolean;
    PageRotation: Integer;
    Title, Author, Subject, Creator, Producer, Keywords: string;
    { '' for the file name: the file is only in Data }
    constructor Create(const AFileName: string = '');
    destructor Destroy; override;
    { between the margins }
    function Width: Double;
    function Height: Double;
    { the document frees it }
    function AddPageTemplate(T: TPageTemplate): TPageTemplate;
    procedure Build(Story: TStory); virtual;
    { again and again until the table of contents is right; the number of
      times }
    function MultiBuild(Story: TStory; MaxPasses: Integer = 10): Integer;
    { tell the tables of contents: Kind is TOCEntry }
    procedure Notify(const Kind: string; Level: Integer;
      const Text: string; PageNumber: Integer; const Key: string = '');
    property Canvas: TPdfCanvas read FCanvas;
    property Page: Integer read FPage;
    property Frame: TFrame read FFrame;
    property PageTemplate: TPageTemplate read FTemplate;
    property FileName: string read FFileName;
    { the file, after Build }
    property Data: string read FData;
  end;

  { SimpleDocTemplate: one frame between the margins }
  TSimpleDoc = class(TDocTemplate)
  protected
    procedure HandlePageBegin; override;
  public
    { to be drawn on the first page and on the others }
    OnFirstPage, OnLaterPages: TPageEvent;
    OnFirstPageProc, OnLaterPagesProc: TPageProc;
    procedure Build(Story: TStory); override;
  end;

  { IndexingFlowable: learns something while the document is built }
  TIndexingFlowable = class(TFlowable)
  public
    procedure Notify(const Kind: string; Level: Integer;
      const Text: string; PageNumber: Integer; const Key: string); virtual;
    { is what it says still true? }
    function IsSatisfied: Boolean; virtual;
    procedure BeforeBuild; virtual;
    procedure AfterBuild; virtual;
  end;

{ _listWrapOn(): the widest one and the height of all; the spaces outside
  are not in it }
procedure WrapList(const L: array of TFlowable; AvailWidth: Double;
  C: TPdfCanvas; out W, H: Double; out FirstHeight: Double);
{ the text of a sign or a number of a list }
function BulletLabel(const Value, Kind, Fmt: string): string;

implementation

uses
  Math, PyStr;

const
  FUZZ = 1E-6;
  MUCH = 268435455;

procedure Insert(var L: TFlowables; At: Integer; F: TFlowable);
var
  I: Integer;
begin
  SetLength(L, Length(L) + 1);
  for I := High(L) downto At + 1 do
    L[I] := L[I - 1];
  L[At] := F;
end;

procedure InsertAll(var L: TFlowables; const What: TFlowables;
  First: Integer = 0);
var
  I, N, Old: Integer;
begin
  N := Length(What) - First;
  if N <= 0 then
    Exit;
  Old := Length(L);
  SetLength(L, Old + N);
  for I := Old - 1 downto 0 do
    L[I + N] := L[I];
  for I := 0 to N - 1 do
    L[I] := What[First + I];
end;

procedure DropFirst(var L: TFlowables; N: Integer = 1);
var
  I: Integer;
begin
  for I := N to High(L) do
    L[I - N] := L[I];
  SetLength(L, Length(L) - N);
end;

procedure Append(var L: TFlowables; F: TFlowable);
begin
  SetLength(L, Length(L) + 1);
  L[High(L)] := F;
end;

{ ---- TFlowable ---- }

constructor TFlowable.Create;
begin
  inherited Create;
  SpaceBefore := PDF_AUTO;
  SpaceAfter := PDF_AUTO;
  FKeep := -1;
end;

destructor TFlowable.Destroy;
var
  I: Integer;
begin
  if FOwned <> nil then
    for I := FOwned.Count - 1 downto 0 do
      TFlowable(FOwned[I]).Free;
  FOwned.Free;
  inherited Destroy;
end;

function TFlowable.Keep(F: TFlowable): TFlowable;
begin
  Result := F;
  if (F = nil) or (F.FOwner <> nil) or (F = Self) then
    Exit;
  if FOwned = nil then
    FOwned := TFPList.Create;
  FOwned.Add(F);
  F.FOwner := Self;
end;

procedure TFlowable.SetKeep(V: Boolean);
begin
  FKeep := Ord(V);
end;

function TFlowable.IsIndenter: Boolean;
begin
  Result := False;
end;

function TFlowable.FixedWidth(out W: Double): Boolean;
begin
  W := Width;
  Result := False;
end;

function TFlowable.StyleSpaceBefore: Double;
begin
  Result := 0;
end;

function TFlowable.StyleSpaceAfter: Double;
begin
  Result := 0;
end;

function TFlowable.StyleKeepWithNext: Boolean;
begin
  Result := False;
end;

function TFlowable.LineCount: Integer;
begin
  Result := -1;
end;

function TFlowable.IsJustified: Boolean;
begin
  Result := False;
end;

function TFlowable.LocChanger: Boolean;
begin
  Result := False;
end;

function TFlowable.IsContainer: Boolean;
begin
  Result := False;
end;

function TFlowable.ZeroSize: Boolean;
begin
  Result := False;
end;

function TFlowable.SpaceTransfer: Boolean;
begin
  Result := False;
end;

function TFlowable.BreakBefore: TBreakBefore;
begin
  Result := bbNone;
end;

function TFlowable.AlignShift(X, Rest: Double): Double;
begin
  Result := X;
  if HAlign = alCenter then
    Result := X + 0.5 * Rest
  else if HAlign = alRight then
    Result := X + Rest;
end;

function TFlowable.OwnSpaceBefore: Double;
begin
  Result := SpaceBefore;
  if PdfBasics.IsAuto(Result) then
    Result := StyleSpaceBefore;
end;

function TFlowable.OwnSpaceAfter: Double;
begin
  Result := SpaceAfter;
  if PdfBasics.IsAuto(Result) then
    Result := StyleSpaceAfter;
end;

function TFlowable.Document: TDocTemplate;
begin
  Result := nil;
  if (FCanvas <> nil) and (FCanvas.Tag is TDocTemplate) then
    Result := TDocTemplate(FCanvas.Tag);
end;

procedure TFlowable.Wrap(AvailWidth, AvailHeight: Double;
  out W, H: Double);
begin
  W := Width;
  H := Height;
end;

procedure TFlowable.Draw;
begin
  { nothing to see }
end;

function TFlowable.Split(AvailWidth, AvailHeight: Double): TFlowables;
begin
  Result := nil;
end;

function TFlowable.MinWidth: Double;
begin
  Result := Width;
end;

function TFlowable.GetSpaceBefore: Double;
begin
  Result := OwnSpaceBefore;
end;

function TFlowable.GetSpaceAfter: Double;
begin
  Result := OwnSpaceAfter;
end;

function TFlowable.GetKeepWithNext: Boolean;
begin
  if FKeep >= 0 then
    Result := FKeep <> 0
  else
    Result := StyleKeepWithNext;
end;

procedure TFlowable.WrapOn(C: TPdfCanvas; AvailWidth,
  AvailHeight: Double; out W, H: Double);
begin
  FCanvas := C;
  try
    Wrap(AvailWidth, AvailHeight, W, H);
  finally
    FCanvas := nil;
  end;
end;

function TFlowable.SplitOn(C: TPdfCanvas; AvailWidth,
  AvailHeight: Double): TFlowables;
begin
  FCanvas := C;
  try
    Result := Split(AvailWidth, AvailHeight);
  finally
    FCanvas := nil;
  end;
end;

procedure TFlowable.DrawOn(C: TPdfCanvas; X, Y, Rest: Double);
begin
  X := AlignShift(X, Rest);
  C.SaveState;
  C.Translate(X, Y);
  FCanvas := C;
  try
    Draw;
  finally
    FCanvas := nil;
  end;
  if ShowBoundary then
  begin
    C.SetStrokeColor(PdfColors.clGray);
    C.Rect(0, 0, Width, Height);
  end;
  C.RestoreState;
end;

function TFlowable.Identity: string;
begin
  Result := '<' + ClassName + '>...';
end;

{ ---- TStory ---- }

constructor TStory.Create;
begin
  inherited Create;
  FItems := TFPList.Create;
end;

destructor TStory.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

function TStory.Add(F: TFlowable): TFlowable;
begin
  Result := Keep(F);
  FItems.Add(F);
end;

function TStory.Count: Integer;
begin
  Result := FItems.Count;
end;

function TStory.GetItem(I: Integer): TFlowable;
begin
  Result := TFlowable(FItems[I]);
end;

{ ---- simple ones ---- }

constructor TSpacer.Create(AWidth, AHeight: Double);
begin
  inherited Create;
  Width := AWidth;
  Height := AHeight;
end;

function TSpacer.FixedWidth(out W: Double): Boolean;
begin
  W := Width;
  Result := True;
end;

constructor TAnchor.Create(const Name: string);
begin
  inherited Create(0, 0);
  FName := Name;
end;

function TAnchor.ZeroSize: Boolean;
begin
  Result := True;
end;

function TAnchor.SpaceTransfer: Boolean;
begin
  Result := True;
end;

procedure TAnchor.Draw;
begin
  Canvas.BookmarkHorizontal(FName, 0, 0);
end;

constructor TRule.Create(APercent, AThickness: Double);
begin
  inherited Create;
  Percent := APercent;
  Thickness := AThickness;
  LineCap := 1;
  Color := PdfColors.clLightgrey;
  SpaceBefore := 1;
  SpaceAfter := 1;
  HAlign := alCenter;
end;

procedure TRule.Wrap(AvailWidth, AvailHeight: Double; out W, H: Double);
begin
  W := Width;
  if Percent > 0 then
    W := AvailWidth * Percent * Double(0.01);
  W := Min(W, AvailWidth);
  FReal := W;
  H := Thickness;
end;

procedure TRule.Draw;
begin
  Canvas.SaveState;
  Canvas.SetLineWidth(Thickness);
  Canvas.SetLineCap(LineCap);
  Canvas.SetStrokeColor(Color);
  if Length(Dash) > 0 then
    Canvas.SetDash(Dash);
  Canvas.Line(0, 0, FReal, Height);
  Canvas.RestoreState;
end;

{ ---- TPreformatted ---- }

{ splitLine() }
procedure CutLine(const Line: string; var Lines: TStringArray;
  Most: Integer; const SplitChars, NewLine: string);
var
  Cps, Seps: TIntArray;
  At, Stop, I, K: Integer;
  First: Boolean;
  Piece: string;
begin
  Cps := PyStr.CodePoints(Line);
  Seps := PyStr.CodePoints(SplitChars);
  First := True;
  At := 0;
  while At < Length(Cps) do
  begin
    Stop := 0;
    if Length(Cps) - At <= Most then
      Stop := Length(Cps) - At
    else
      for I := 0 to Most - 1 do
        for K := 0 to High(Seps) do
          if Cps[At + I] = Seps[K] then
            Stop := I + 1;
    if Stop = 0 then
      Stop := Max(1, Most);
    Piece := PyStr.FromCodePoints(System.Copy(Cps, At, Stop));
    if First then
      Dec(Most, PyStr.Len(NewLine))
    else
      Piece := NewLine + Piece;
    First := False;
    SetLength(Lines, Length(Lines) + 1);
    Lines[High(Lines)] := Piece;
    Inc(At, Stop);
  end;
end;

constructor TPreformatted.Create(const Text: string;
  const Style: TParagraphStyle; Dedent, MaxLength: Integer;
  const SplitChars, NewLine: string);
var
  Raw: TStringArray;
  I, First, Last: Integer;
  S: string;
begin
  inherited Create;
  FStyle := Style;
  Raw := PyStr.Split(Text, #10);
  First := 0;
  Last := High(Raw);
  while (First <= Last) and (PyStr.Strip(Raw[First]) = '') do
    Inc(First);
  while (Last >= First) and (PyStr.Strip(Raw[Last]) = '') do
    Dec(Last);
  FLines := nil;
  for I := First to Last do
  begin
    S := Raw[I];
    if Dedent > 0 then
      S := PyStr.RStrip(PyStr.Slice(S, Dedent, MaxInt));
    if (Text <> '') and (MaxLength > 0) and
      (PyStr.Len(S) > MaxLength) then
      CutLine(S, FLines, MaxLength, SplitChars, NewLine)
    else
    begin
      SetLength(FLines, Length(FLines) + 1);
      FLines[High(FLines)] := S;
    end;
  end;
end;

function TPreformatted.StyleSpaceBefore: Double;
begin
  Result := FStyle.SpaceBefore;
end;

function TPreformatted.StyleSpaceAfter: Double;
begin
  Result := FStyle.SpaceAfter;
end;

function TPreformatted.StyleKeepWithNext: Boolean;
begin
  Result := FStyle.KeepWithNext;
end;

function TPreformatted.BreakBefore: TBreakBefore;
begin
  Result := bbNone;
  if FStyle.PageBreakBefore then
    Result := bbPage
  else if FStyle.FrameBreakBefore then
    Result := bbFrame;
end;

procedure TPreformatted.Wrap(AvailWidth, AvailHeight: Double;
  out W, H: Double);
begin
  Width := AvailWidth;
  Height := FStyle.Leading * Length(FLines);
  W := Width;
  H := Height;
end;

function TPreformatted.MinWidth: Double;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(FLines) do
    Result := Max(Result, PdfFonts.StringWidth(FLines[I], FStyle.FontName,
      FStyle.FontSize));
end;

function TPreformatted.Split(AvailWidth, AvailHeight: Double):
  TFlowables;
var
  N, I: Integer;
  S: TParagraphStyle;
  A, B: string;
begin
  Result := nil;
  if AvailHeight < FStyle.Leading then
    Exit;
  N := Trunc(AvailHeight * 1.0 / FStyle.Leading);
  A := '';
  B := '';
  for I := 0 to High(FLines) do
    if I < N then
      A := A + FLines[I] + #10
    else
      B := B + FLines[I] + #10;
  S := FStyle;
  if S.FirstLineIndent <> 0 then
    S.FirstLineIndent := 0;
  Result := nil;
  SetLength(Result, 2);
  Result[0] := Keep(TPreformatted.Create(System.Copy(A, 1,
    Length(A) - 1), FStyle));
  Result[1] := Keep(TPreformatted.Create(System.Copy(B, 1,
    Length(B) - 1), S));
end;

procedure TPreformatted.Draw;
var
  T: TPdfText;
  I: Integer;
begin
  Canvas.AddLiteral('%PreformattedPara');
  if FStyle.TextColor.Kind <> ckNone then
    Canvas.SetFillColor(FStyle.TextColor);
  T := Canvas.BeginText(FStyle.LeftIndent, Height - FStyle.FontSize);
  try
    T.SetFont(FStyle.FontName, FStyle.FontSize, FStyle.Leading);
    for I := 0 to High(FLines) do
      T.TextLine(FLines[I]);
    Canvas.DrawText(T);
  finally
    T.Free;
  end;
end;

{ ---- TPictureFlowable ---- }

constructor TPictureFlowable.Create(const FileName: string;
  AWidth, AHeight: Double; Kind: TPictureKind);
var
  Pic: TPdfPicture;
begin
  inherited Create;
  HAlign := alCenter;
  Mask := 'auto';
  FFileName := FileName;
  Pic := TPdfPicture.CreateFromFile(FileName);
  { a JPEG file is drawn by its name, so that it is stored once }
  if Pic.Jpeg = '' then
    FPicture := Pic;
  try
    SetSize(Pic.Width, Pic.Height, AWidth, AHeight, Kind);
  finally
    if FPicture = nil then
      Pic.Free;
  end;
end;

constructor TPictureFlowable.CreateFrom(Picture: TPdfPicture;
  AWidth, AHeight: Double; Kind: TPictureKind);
begin
  inherited Create;
  HAlign := alCenter;
  Mask := 'auto';
  FPicture := Picture;
  SetSize(Picture.Width, Picture.Height, AWidth, AHeight, Kind);
end;

destructor TPictureFlowable.Destroy;
begin
  FPicture.Free;
  inherited Destroy;
end;

procedure TPictureFlowable.SetSize(W, H, AWidth, AHeight: Double;
  Kind: TPictureKind);
var
  F: Double;
begin
  ImageWidth := W;
  ImageHeight := H;
  DrawWidth := AWidth;
  DrawHeight := AHeight;
  if Kind = pkDirect then
  begin
    if PdfBasics.IsAuto(AWidth) or (AWidth = 0) then
      DrawWidth := W;
    if PdfBasics.IsAuto(AHeight) or (AHeight = 0) then
      DrawHeight := H;
    Exit;
  end;
  if PdfBasics.IsAuto(AWidth) or PdfBasics.IsAuto(AHeight) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('this picture needs a width and a height');
  if Kind = pkPercentage then
  begin
    DrawWidth := W * AWidth * Double(0.01);
    DrawHeight := H * AHeight * Double(0.01);
  end
  else
  begin
    F := Min(AWidth / W, AHeight / H);
    DrawWidth := W * F;
    DrawHeight := H * F;
  end;
end;

function TPictureFlowable.FixedWidth(out W: Double): Boolean;
begin
  W := DrawWidth;
  Result := True;
end;

procedure TPictureFlowable.Wrap(AvailWidth, AvailHeight: Double;
  out W, H: Double);
begin
  W := DrawWidth;
  H := DrawHeight;
  Width := W;
  Height := H;
end;

procedure TPictureFlowable.Draw;
begin
  if FPicture <> nil then
    Canvas.DrawImage(FPicture, 0, 0, DrawWidth, DrawHeight, Mask)
  else
    Canvas.DrawImage(FFileName, 0, 0, DrawWidth, DrawHeight, Mask);
end;

{ ---- page breaks ---- }

constructor TPageBreak.Create(const ATemplate: string);
begin
  inherited Create;
  Template := ATemplate;
end;

function TPageBreak.LocChanger: Boolean;
begin
  Result := True;
end;

procedure TPageBreak.Wrap(AvailWidth, AvailHeight: Double;
  out W, H: Double);
begin
  Width := AvailWidth;
  Height := AvailHeight;
  W := AvailWidth;
  H := AvailHeight - Double(1E-8);
end;

constructor TCondPageBreak.Create(Need: Double);
begin
  inherited Create;
  FNeed := Need;
end;

function TCondPageBreak.LocChanger: Boolean;
begin
  Result := True;
end;

procedure TCondPageBreak.Wrap(AvailWidth, AvailHeight: Double;
  out W, H: Double);
var
  D: TDocTemplate;
begin
  W := 0;
  H := 0;
  if AvailHeight >= FNeed then
    Exit;
  D := Document;
  if (D = nil) or (D.Frame = nil) then
  begin
    W := AvailWidth;
    H := AvailHeight;
  end
  else if not D.FMeasuring then
    D.Frame.AddGenerated(Keep(TFrameBreak.Create));
end;

constructor TIndenter.Create(ALeft, ARight: Double);
begin
  inherited Create;
  Left := ALeft;
  Right := ARight;
end;

function TIndenter.IsIndenter: Boolean;
begin
  Result := True;
end;

function TIndenter.ZeroSize: Boolean;
begin
  Result := True;
end;

function TIndenter.FixedWidth(out W: Double): Boolean;
begin
  W := 0;
  Result := True;
end;

procedure TIndenter.Apply(F: TFrame);
begin
  F.FLeftExtra := F.FLeftExtra + Left;
  F.FRightExtra := F.FRightExtra + Right;
end;

constructor TNotAtTopPageBreak.Create(const Template: string);
begin
  inherited Create;
  FTemplate := Template;
end;

function TNotAtTopPageBreak.LocChanger: Boolean;
begin
  Result := True;
end;

procedure TNotAtTopPageBreak.Apply(F: TFrame);
begin
  if not F.AtTop then
    F.AddGenerated(Keep(TPageBreak.Create(FTemplate)));
end;

{ ---- orders to the document ---- }

procedure TDocAction.Apply(Doc: TDocTemplate);
begin
  { nothing }
end;

type
  { PageBegin }
  TPageBegin = class(TDocAction)
  public
    procedure Apply(Doc: TDocTemplate); override;
  end;

procedure TPageBegin.Apply(Doc: TDocTemplate);
begin
  Doc.HandlePageBegin;
end;

constructor TFrameBreak.Create(const FrameId: string);
begin
  inherited Create;
  FFrameId := FrameId;
end;

function TFrameBreak.LocChanger: Boolean;
begin
  Result := True;
end;

{ handle_nextFrame }
procedure GoToFrame(Doc: TDocTemplate; const Id: string);
var
  I: Integer;
begin
  for I := 0 to High(Doc.FTemplate.FFrames) do
    if Doc.FTemplate.FFrames[I].Id = Id then
    begin
      Doc.FNextFrame := I;
      Exit;
    end;
  { DOWNPORT: raise -> error code }
  raise EPyValueError.Create('can''t find frame(''' + Id + ''') in ' +
    'the page template ''' + Doc.FTemplate.Id + '''');
end;

procedure TFrameBreak.Apply(Doc: TDocTemplate);
begin
  if FFrameId <> '' then
    GoToFrame(Doc, FFrameId);
  Doc.HandleFrameEnd;
end;

constructor TNextFrame.Create(const FrameId: string);
begin
  inherited Create;
  FFrameId := FrameId;
end;

function TNextFrame.LocChanger: Boolean;
begin
  Result := True;
end;

procedure TNextFrame.Apply(Doc: TDocTemplate);
begin
  GoToFrame(Doc, FFrameId);
end;

constructor TNextPageTemplate.Create(const Id: string);
begin
  Create([Id]);
end;

constructor TNextPageTemplate.Create(const Ids: array of string);
var
  I: Integer;
begin
  inherited Create;
  SetLength(FIds, Length(Ids));
  for I := 0 to High(Ids) do
    FIds[I] := Ids[I];
end;

function TNextPageTemplate.LocChanger: Boolean;
begin
  Result := True;
end;

procedure TNextPageTemplate.Apply(Doc: TDocTemplate);
begin
  Doc.NextTemplates(FIds);
end;

{ ---- flowables with others inside ---- }

procedure WrapList(const L: array of TFlowable; AvailWidth: Double;
  C: TPdfCanvas; out W, H: Double; out FirstHeight: Double);
var
  I: Integer;
  Fw, Fh, Space, Above: Double;
  AtTop, First, Old: Boolean;
  F: TFlowable;
  D: TDocTemplate;
begin
  W := 0;
  H := 0;
  FirstHeight := 0;
  Space := 0;
  AtTop := True;
  First := True;
  D := nil;
  Old := False;
  if (C <> nil) and (C.Tag is TDocTemplate) then
  begin
    D := TDocTemplate(C.Tag);
    Old := D.FMeasuring;
    D.FMeasuring := True;
  end;
  try
    for I := 0 to High(L) do
    begin
      F := L[I];
      if F is TFrameAction then
      begin
        if F is TIndenter then
          AvailWidth := AvailWidth - (TIndenter(F).Left +
            TIndenter(F).Right);
        Continue;
      end;
      F.WrapOn(C, AvailWidth, MUCH, Fw, Fh);
      if First then
        FirstHeight := Fh;
      First := False;
      if Fh <= FUZZ then
        Continue;
      W := Max(W, Min(Fw, AvailWidth));
      H := H + Fh;
      if not AtTop then
      begin
        Above := F.GetSpaceBefore;
        if F.SpaceTransfer then
          Above := Space;
        H := H + Max(Above - Space, Double(0));
      end;
      AtTop := False;
      if not F.SpaceTransfer then
        Space := F.GetSpaceAfter;
      H := H + Space;
    end;
  finally
    if D <> nil then
      D.FMeasuring := Old;
  end;
  H := H - Space;
end;

function FirstSpace(const L: TFlowables): Double;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(L) do
    if not (L[I] is TFrameAction) then
      Exit(L[I].GetSpaceBefore);
end;

function LastSpace(const L: TFlowables): Double;
var
  I: Integer;
begin
  Result := 0;
  for I := High(L) downto 0 do
    if not (L[I] is TFrameAction) then
      Exit(L[I].GetSpaceAfter);
end;

constructor TKeepTogether.Create(const Content: array of TFlowable);
var
  I: Integer;
begin
  inherited Create;
  if Length(Content) = 0 then
    Append(FContent, Keep(TDocAction.Create));
  for I := 0 to High(Content) do
    Append(FContent, Keep(Content[I]));
end;

function TKeepTogether.IsContainer: Boolean;
begin
  Result := True;
end;

function TKeepTogether.GetSpaceBefore: Double;
begin
  Result := FirstSpace(FContent);
end;

function TKeepTogether.GetSpaceAfter: Double;
begin
  Result := LastSpace(FContent);
end;

procedure TKeepTogether.Wrap(AvailWidth, AvailHeight: Double;
  out W, H: Double);
begin
  WrapList(FContent, AvailWidth, Canvas, W, FH, FH0);
  FWrapW := AvailWidth;
  FWrapH := AvailHeight;
  FWrapped := True;
  { never fits, so that it is split }
  H := $FFFFFF;
end;

function TKeepTogether.Split(AvailWidth, AvailHeight: Double):
  TFlowables;
var
  W, H: Double;
  C0, C1, AtTop, Turn: Boolean;
  Next: TFrame;
  D: TDocTemplate;
begin
  if not FWrapped or (FWrapW <> AvailWidth) or
    (FWrapH <> AvailHeight) then
    Wrap(AvailWidth, AvailHeight, W, H);
  Result := System.Copy(FContent);
  AtTop := (Frame <> nil) and Frame.AtTop;
  C0 := (FH > AvailHeight) and ((MaxHeight = 0) or
    (AvailHeight > MaxHeight));
  C1 := (FH0 > AvailHeight) or (C0 and AtTop);
  if not (C0 or C1) then
    Exit;
  Turn := False;
  Next := nil;
  D := Document;
  if (Frame <> nil) and (D <> nil) then
    Next := D.PeekNextFrame;
  if C0 and not (SplitAtTop and AtTop) then
    Turn := not (AtTop and (Next <> nil) and
      (Frame.Width >= Next.Width) and (Frame.Height >= Next.Height))
  else if (Next <> nil) and (Next.Width >= Frame.Width) and
    (Next.Height >= FH) then
    Turn := True;
  if Turn then
    Insert(Result, 0, Keep(TFrameBreak.Create))
  else
    Insert(Result, 0, Keep(TDocAction.Create));
end;

{ ---- TContainer ---- }

function TContainer.IsContainer: Boolean;
begin
  Result := True;
end;

function TContainer.GetContent: TFlowables;
begin
  Result := FContent;
end;

function TContainer.GetSpaceBefore: Double;
begin
  Result := FirstSpace(Content);
end;

function TContainer.GetSpaceAfter: Double;
begin
  Result := LastSpace(Content);
end;

procedure TContainer.DrawContent(C: TPdfCanvas; X, Y, Rest,
  Scale: Double);
var
  L: TFlowables;
  I: Integer;
  F: TFlowable;
  Avail, Top, Space, W, H: Double;
begin
  L := Content;
  Avail := Width * Scale;
  X := AlignShift(X, Rest * Scale);
  Y := Y + Height * Scale;
  Top := Y;
  Space := 0;
  for I := 0 to High(L) do
  begin
    F := L[I];
    if F is TIndenter then
    begin
      X := X + TIndenter(F).Left * Scale;
      Avail := Avail - (TIndenter(F).Left + TIndenter(F).Right) * Scale;
      Continue;
    end;
    F.WrapOn(C, Avail, MUCH, W, H);
    if (H < FUZZ) and not F.ZeroSize then
      Continue;
    if (Top <> Y) and not F.SpaceTransfer then
      H := H + Max(F.GetSpaceBefore - Space, Double(0));
    Y := Y - H;
    if not F.SpaceTransfer then
      Space := F.GetSpaceAfter;
    F.FFrame := FFrame;
    F.DrawOn(C, X, Y, Avail - W);
    F.FFrame := nil;
    if (F <> L[High(L)]) and not F.SpaceTransfer then
      Y := Y - Space;
  end;
end;

procedure TContainer.DrawOn(C: TPdfCanvas; X, Y, Rest: Double);
begin
  DrawContent(C, X, Y, Rest, 1);
end;

{ ---- TKeepInFrame ---- }

constructor TKeepInFrame.Create(AMaxWidth, AMaxHeight: Double;
  const AContent: array of TFlowable; AMode: TOverflowMode);
var
  I: Integer;
begin
  inherited Create;
  if AMaxHeight < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyAssertionError.Create('invalid maxHeight value');
  MaxWidth := AMaxWidth;
  MaxHeight := AMaxHeight;
  Mode := AMode;
  FScale := 1;
  for I := 0 to High(AContent) do
    Append(FContent, Keep(AContent[I]));
end;

{ _qsolve(_hmodel()): the scale that should give the height H }
function SolveScale(H, S0, S1, H0, H1: Double; out S: Double): Boolean;
var
  A11, A12, A21, A22, Det, A, B, T, R, F, V1, V2: Double;
begin
  A11 := 1 / (S0 * S0);
  A12 := 1 / S0;
  A21 := 1 / (S1 * S1);
  A22 := 1 / S1;
  Det := A11 * A22 - A12 * A21;
  A := A22 / Det * H0 + -A12 / Det * H1;
  B := -A21 / Det * H0 + A11 / Det * H1;
  Result := True;
  if Abs(A) <= FUZZ then
  begin
    S := B / H;
    Exit;
  end;
  T := 0.5 * B / A;
  F := -H / A;
  R := T * T - F;
  S := 1;
  if R < 0 then
    Exit(False);
  R := Sqrt(R);
  if T >= 0 then
    V1 := -T - R
  else
    V1 := -T + R;
  V2 := F / V1;
  S := Max(1 / V1, 1 / V2);
end;

procedure TKeepInFrame.Wrap(AvailWidth, AvailHeight: Double;
  out W, H: Double);
const
  LESS: array[0..4] of Double = (0, 0.01, 0.05, 0.10, 0.15);
var
  Mw, Mh, Fw, Fh, First, S, S0, S1, H0, H1: Double;
  I: Integer;

  procedure Measure(X: Double);
  begin
    WrapList(FContent, X * Mw, Canvas, Fw, Fh, First);
    Fw := Fw / X;
    Fh := Fh / X;
  end;

  procedure Take;
  begin
    Width := Fw - FUZZ;
    Height := Fh - FUZZ;
  end;

begin
  Mw := AvailWidth;
  if MaxWidth <> 0 then
    Mw := Min(MaxWidth, AvailWidth);
  Mh := AvailHeight;
  if MaxHeight <> 0 then
    Mh := Min(MaxHeight, AvailHeight);
  Measure(1);
  if (Fw <= Mw + FUZZ) and (Fh <= Mh + FUZZ) then
    Take
  else if Mode = omError then
    { DOWNPORT: raise -> error code }
    raise ELayoutError.Create('content ' + PdfBasics.FpStr(Fw) + 'x' +
      PdfBasics.FpStr(Fh) + ' too large for ' + Identity)
  else if Mode in [omOverflow, omTruncate] then
  begin
    Width := Min(Mw, Fw) - FUZZ;
    Height := Min(Mh, Fh) - FUZZ;
  end
  else
  begin
    S0 := 1;
    H0 := Fh;
    if Fw > Mw + FUZZ then
    begin
      S1 := Fw / Mw;
      Measure(S1);
      if Fh <= Mh + FUZZ then
      begin
        Take;
        FScale := S1;
        W := Fw;
        H := Fh;
        Exit;
      end;
      S0 := S1;
      H0 := Fh;
    end;
    S1 := Fh / Mh;
    Measure(S1);
    Take;
    FScale := S1;
    if (Fh < Min(Double(0.95) * Mh, Mh - 10)) or (Fh >= Mh + FUZZ) then
    begin
      H1 := Fh;
      for I := 0 to High(LESS) do
      begin
        if not SolveScale(Mh * (1 - LESS[I]), S0, S1, H0, H1, S) then
          Continue;
        Measure(S);
        if (Fh <= Mh + FUZZ) and (Fw <= Mw + FUZZ) then
        begin
          Take;
          FScale := S;
          Break;
        end;
      end;
    end;
  end;
  W := Width;
  H := Height;
end;

procedure TKeepInFrame.DrawOn(C: TPdfCanvas; X, Y, Rest: Double);
var
  P: TPdfPath;
  Changed: Boolean;
begin
  Changed := (FScale <> 1) or (Mode = omTruncate);
  if Changed then
  begin
    C.SaveState;
    if Mode = omTruncate then
    begin
      P := C.BeginPath;
      try
        P.Rect(X, Y, Width, Height);
        C.ClipPath(P, False);
      finally
        P.Free;
      end;
    end
    else
    begin
      C.Translate(X, Y);
      X := 0;
      Y := 0;
      C.Scale(1 / FScale, 1 / FScale);
    end;
  end;
  DrawContent(C, X, Y, Rest, FScale);
  if Changed then
    C.RestoreState;
end;

{ ---- lists ---- }

function BulletLabel(const Value, Kind, Fmt: string): string;
const
  SIGNS: array[0..9, 0..1] of string = (('bulletchar', '•'),
    ('circle', '●'), ('square', '■'), ('disc', '○'), ('diamond', '◆'),
    ('diamondwx', '❖'), ('rarrowhead', '➤'), ('sparkle', '❇'),
    ('squarelrs', '❏'), ('blackstar', '★'));
var
  I: Integer;
begin
  Result := Value;
  if Kind = 'bullet' then
  begin
    for I := 0 to High(SIGNS) do
      if Value = SIGNS[I, 0] then
        Result := SIGNS[I, 1];
  end
  else
    Result := PdfStyles.FormatNumber(Kind, StrToInt(Value));
  if Fmt <> '' then
    Result := StringReplace(StringReplace(Fmt, '%s', Result, []), '%%',
      '%', [rfReplaceAll]);
end;

function BulletWidth(const Value: string; const S: TListStyle): Double;
begin
  Result := PdfFonts.StringWidth(BulletLabel(Value, S.BulletType,
    S.BulletFormat), S.BulletFontName, S.BulletFontSize);
end;

constructor TListPart.Create(APart: TFlowable; Left, Right: Double);
begin
  inherited Create;
  FPart := Keep(APart);
  FLeft := Left;
  FRight := Right;
end;

function TListPart.StyleSpaceBefore: Double;
begin
  Result := FPart.OwnSpaceBefore;
end;

function TListPart.StyleSpaceAfter: Double;
begin
  Result := FPart.OwnSpaceAfter;
end;

function TListPart.StyleKeepWithNext: Boolean;
begin
  Result := FPart.GetKeepWithNext;
end;

function TListPart.LineCount: Integer;
begin
  Result := FPart.LineCount;
end;

function TListPart.IsJustified: Boolean;
begin
  Result := FPart.IsJustified;
end;

function TListPart.MinWidth: Double;
begin
  Result := FPart.MinWidth;
end;

procedure TListPart.Wrap(AvailWidth, AvailHeight: Double;
  out W, H: Double);
begin
  FPart.FCanvas := FCanvas;
  FPart.Wrap(AvailWidth - FLeft - FRight, AvailHeight, W, H);
  Width := W + FLeft + FRight;
  Height := H;
  W := Width;
end;

function TListPart.Split(AvailWidth, AvailHeight: Double): TFlowables;
var
  S: TFlowables;
  I, All, First: Integer;
  P: TListPart;
begin
  Result := nil;
  FPart.FCanvas := FCanvas;
  FPart.FFrame := FFrame;
  S := FPart.Split(AvailWidth - FLeft - FRight, AvailHeight);
  if (Length(S) > 1) and (FPart.LineCount >= 0) then
  begin
    { not with only a line or two on the other page }
    All := FPart.LineCount;
    First := S[0].LineCount;
    if (FPart.IsJustified and (First >= All - 2)) or
      (First = All - 1) then
      Exit;
  end;
  for I := 0 to High(S) do
  begin
    P := TListPart.Create(S[I], FLeft, FRight);
    if S[I] = S[0] then
      P.FBullet := FBullet;
    Append(Result, Keep(P));
  end;
end;

procedure TListPart.DrawBullet(C: TPdfCanvas; X, Y: Double);
var
  S: TListStyle;
  Text, Kind: string;
begin
  S := FBullet.Style;
  C.SaveState;
  C.Translate(X, Y);
  Y := Height - S.BulletFontSize + S.BulletOffsetY;
  if S.BulletRight then
    X := Width - FRight + FBullet.Dedent
  else
    X := FLeft - FBullet.Dedent;
  C.SetFont(S.BulletFontName, S.BulletFontSize);
  C.SetFillColor(S.BulletColor);
  Text := BulletLabel(FBullet.Value, S.BulletType, S.BulletFormat);
  Kind := S.BulletAlign;
  if Kind = 'left' then
    C.DrawString(X, Y, Text)
  else if Kind = 'right' then
    C.DrawRightString(X, Y, Text)
  else if (Kind = 'center') or (Kind = 'centre') then
    C.DrawCentredString(X, Y, Text)
  else if (Pos('numeric', Kind) = 1) or (Pos('decimal', Kind) = 1) then
  begin
    Kind := PyStr.Strip(System.Copy(Kind, 8, MaxInt));
    if Kind = '' then
      Kind := '.';
    C.DrawAlignedString(X, Y, Text, Kind);
  end
  else
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Invalid bulletAlign: ''' + Kind + '''');
  C.RestoreState;
end;

procedure TListPart.DrawOn(C: TPdfCanvas; X, Y, Rest: Double);
begin
  if FBullet.Shown and (FBullet.Value <> '') then
    DrawBullet(C, X, Y);
  FPart.FFrame := FFrame;
  FPart.DrawOn(C, X + FLeft, Y, Max(Double(0), Rest - FLeft - FRight));
end;

constructor TListFlowable.Create(const Style: TListStyle);
const
  NUMBERS = '1aAiI';
var
  I: Integer;
begin
  inherited Create;
  FStyle := Style;
  FDims := PDF_AUTO;
  SpaceBefore := Style.SpaceBefore;
  SpaceAfter := Style.SpaceAfter;
  if Style.BulletType <> 'bullet' then
    for I := 1 to Length(Style.BulletType) do
      if Pos(Style.BulletType[I], NUMBERS) = 0 then
        { DOWNPORT: raise -> error code }
        raise EPyValueError.Create('invalid bullettype=''' +
          Style.BulletType + '''');
  FStart := System.Copy(Style.Start);
  FAuto := Length(FStart) > 1;
  if Length(FStart) = 0 then
  begin
    FAuto := True;
    SetLength(FStart, 1);
    FStart[0] := Style.BulletType;
    if Style.BulletType = 'bullet' then
      FStart[0] := 'bulletchar';
  end;
end;

destructor TListFlowable.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FItems) do
    FItems[I].Free;
  inherited Destroy;
end;

function TListFlowable.AddItem(const Parts: array of TFlowable):
  TListItem;
var
  I: Integer;
begin
  Result := TListItem.Create;
  Result.Style := FStyle;
  Result.SpaceBefore := PDF_AUTO;
  Result.SpaceAfter := PDF_AUTO;
  for I := 0 to High(Parts) do
    Append(Result.FParts, Keep(Parts[I]));
  SetLength(FItems, Length(FItems) + 1);
  FItems[High(FItems)] := Result;
end;

function TListFlowable.Add(F: TFlowable): TListItem;
begin
  Result := AddItem([F]);
end;

procedure TListFlowable.AddBare(F: TFlowable);
begin
  AddItem([F]).FBare := True;
end;

procedure TListFlowable.Make;
var
  Values: TStringArray;
  Value, AutoValue: string;
  Counting, First: Boolean;
  Dedent, MaxW: Double;
  I, K: Integer;
  It: TListItem;
  Part: TListPart;
  Inner: TListFlowable;

  function IndexOf(const V: string): Integer;
  var
    N: Integer;
  begin
    for N := 0 to High(Values) do
      if Values[N] = V then
        Exit(N);
    Result := -1;
  end;

  { a list in a list takes the sign after that of the outer one }
  procedure Turn(L: TListFlowable);
  var
    At, N: Integer;
  begin
    if IndexOf(L.FStart[0]) < 0 then
      Exit;
    if not L.FAuto then
    begin
      AutoValue := L.FStart[0];
      Exit;
    end;
    At := IndexOf(AutoValue) + 1;
    L.FStart := nil;
    SetLength(L.FStart, Length(Values));
    for N := 0 to High(Values) do
      L.FStart[N] := Values[(At + N) mod Length(Values)];
    AutoValue := L.FStart[0];
    if Counting then
      L.FStyle.BulletType := AutoValue;
  end;

  procedure Count;
  begin
    if Counting then
      Value := IntToStr(StrToInt(Value) + 1);
  end;

begin
  FMade := True;
  FContent := nil;
  Values := FStart;
  Value := Values[0];
  AutoValue := Value;
  Counting := FStyle.BulletType <> 'bullet';
  if Counting and not TryStrToInt(Value, I) then
    Value := '1';
  { how far to the left of the text the bullets are }
  Dedent := FStyle.BulletDedent;
  if PdfBasics.IsAuto(Dedent) then
    if not FStyle.BulletRight and (FStyle.BulletAlign = 'left') then
      Dedent := FStyle.LeftIndent
    else if FStyle.BulletAlign = 'right' then
      Dedent := FStyle.RightIndent
    else
    begin
      MaxW := 0;
      K := 0;
      if Counting then
        K := StrToInt(Value);
      for I := 0 to High(FItems) do
        if not (FItems[I].FBare or FItems[I].HasStyle or
          (FItems[I].Value <> '')) then
        begin
          if Counting then
            MaxW := Max(MaxW, BulletWidth(IntToStr(K), FStyle))
          else
            MaxW := Max(MaxW, BulletWidth(Value, FStyle));
          Inc(K);
        end;
      if not FStyle.BulletRight then
        Dedent := FStyle.LeftIndent - MaxW * 0.5
      else if FStyle.BulletAlign = 'left' then
        Dedent := FStyle.RightIndent - MaxW
      else
        Dedent := FStyle.RightIndent - MaxW * 0.5;
    end;
  First := True;
  for I := 0 to High(FItems) do
  begin
    It := FItems[I];
    for K := 0 to High(It.FParts) do
    begin
      if It.FParts[K] is TListFlowable then
      begin
        Inner := TListFlowable(It.FParts[K]);
        if not Inner.FMade then
          Turn(Inner);
      end;
      Part := TListPart.Create(It.FParts[K], It.Style.LeftIndent,
        It.Style.RightIndent);
      if not It.HasStyle then
      begin
        Part.FLeft := FStyle.LeftIndent;
        Part.FRight := FStyle.RightIndent;
      end;
      if First then
        Part.SpaceBefore := SpaceBefore;
      First := False;
      if (K = 0) and not PdfBasics.IsAuto(It.SpaceBefore) then
        Part.SpaceBefore := It.SpaceBefore;
      if (K = High(It.FParts)) and
        not PdfBasics.IsAuto(It.SpaceAfter) then
        Part.SpaceAfter := It.SpaceAfter;
      if (K = 0) and not It.FBare then
      begin
        if It.Value <> '' then
          Value := It.Value;
        Part.FBullet.Shown := True;
        Part.FBullet.Value := Value;
        Part.FBullet.Style := FStyle;
        if It.HasStyle then
          Part.FBullet.Style := It.Style;
        Part.FBullet.Dedent := Dedent;
        Count;
      end;
      Append(FContent, Keep(Part));
    end;
  end;
  if (Length(FContent) > 0) and not PdfBasics.IsAuto(SpaceAfter) then
  begin
    I := High(FContent);
    if PdfBasics.IsAuto(FContent[I].SpaceAfter) then
      FContent[I].SpaceAfter := Max(Double(0), SpaceAfter)
    else
      FContent[I].SpaceAfter := Max(FContent[I].SpaceAfter, SpaceAfter);
  end;
  if Caption <> nil then
    Insert(FContent, 0, Keep(Caption));
end;

function TListFlowable.GetContent: TFlowables;
begin
  if not FMade then
    Make;
  Result := FContent;
end;

procedure TListFlowable.Wrap(AvailWidth, AvailHeight: Double;
  out W, H: Double);
var
  First: Double;
begin
  if FDims <> AvailWidth then
  begin
    WrapList(Content, AvailWidth, Canvas, Width, Height, First);
    FDims := AvailWidth;
  end;
  W := Width;
  H := Height;
end;

function TListFlowable.Split(AvailWidth, AvailHeight: Double):
  TFlowables;
begin
  Result := System.Copy(Content);
end;

{ ---- TFrame ---- }

constructor TFrame.Create(AX1, AY1, AWidth, AHeight: Double;
  const AId: string);
begin
  inherited Create;
  Id := AId;
  X1 := AX1;
  Y1 := AY1;
  Width := AWidth;
  Height := AHeight;
  LeftPadding := 6;
  BottomPadding := 6;
  RightPadding := 6;
  TopPadding := 6;
  BoundaryColor := PdfColors.NoColor;
  Reset;
end;

procedure TFrame.SetPadding(Left, Bottom, Right, Top: Double);
begin
  LeftPadding := Left;
  BottomPadding := Bottom;
  RightPadding := Right;
  TopPadding := Top;
  Reset;
end;

procedure TFrame.Geometry;
begin
  FAvailW := (X1 + Width) - X1 - LeftPadding - RightPadding;
  FAvailH := (Y1 + Height) - (Y1 + BottomPadding) - TopPadding;
end;

procedure TFrame.Reset;
begin
  Geometry;
  FX := X1 + LeftPadding;
  FY := (Y1 + Height) - TopPadding;
  FAtTop := True;
  FPrevSpace := 0;
  FLeftExtra := 0;
  FRightExtra := 0;
end;

function TFrame.AvailableWidth: Double;
begin
  Result := FAvailW - FLeftExtra - FRightExtra;
end;

function TFrame.Add(F: TFlowable; C: TPdfCanvas): Boolean;
var
  Yy, P, S, H, W, Avail: Double;
begin
  Result := True;
  F.FFrame := Self;
  F.FCanvas := C;
  try
    if F is TFrameAction then
    begin
      TFrameAction(F).Apply(Self);
      Exit;
    end;
    Yy := FY;
    P := Y1 + BottomPadding;
    S := 0;
    Avail := AvailableWidth;
    if not FAtTop then
    begin
      S := F.GetSpaceBefore;
      if F.SpaceTransfer or F.ZeroSize then
        S := FPrevSpace;
      S := Max(S - FPrevSpace, Double(0));
    end;
    H := Yy - P - S;
    if (H <= 0) and not F.ZeroSize then
      Exit(False);
    F.Wrap(Avail, H, W, H);
    H := H + S;
    Yy := Yy - H;
    if Yy < P - FUZZ then
      Exit(False);
    F.DrawOn(C, FX + FLeftExtra, Yy, Avail - W);
    F.FCanvas := C;
    S := F.GetSpaceAfter;
    Yy := Yy - S;
    if not F.SpaceTransfer then
      FPrevSpace := S;
    if Yy <> FY then
      FAtTop := False;
    FY := Yy;
  finally
    F.FCanvas := nil;
    F.FFrame := nil;
  end;
end;

function TFrame.Split(F: TFlowable; C: TPdfCanvas): TFlowables;
var
  S, H: Double;
begin
  Result := nil;
  S := 0;
  if not FAtTop then
    S := Max(F.GetSpaceBefore - FPrevSpace, Double(0));
  H := FY - (Y1 + BottomPadding) - S;
  if (H <= 0) and not F.ZeroSize then
    Exit;
  F.FFrame := Self;
  F.FCanvas := C;
  try
    Result := F.Split(FAvailW, H);
  finally
    F.FCanvas := nil;
    F.FFrame := nil;
  end;
end;

procedure TFrame.DrawBoundary(C: TPdfCanvas);
begin
  C.DrawBoundary(BoundaryColor, X1, Y1, (X1 + Width) - X1,
    (Y1 + Height) - Y1);
end;

procedure TFrame.AddFrom(Story: TStory; var First: Integer;
  C: TPdfCanvas);
begin
  if ShowBoundary then
    DrawBoundary(C);
  while (First < Story.Count) and Add(Story[First], C) do
    Inc(First);
end;

procedure TFrame.AddGenerated(F: TFlowable);
begin
  Append(FGenerated, F);
end;

{ ---- TPageTemplate ---- }

constructor TPageTemplate.Create(const AId: string;
  const Frames: array of TFrame);
var
  I: Integer;
begin
  inherited Create;
  Id := AId;
  SetLength(FFrames, Length(Frames));
  for I := 0 to High(Frames) do
    FFrames[I] := Frames[I];
end;

procedure TPageTemplate.BeforeDrawPage(C: TPdfCanvas; Doc: TDocTemplate);
begin
  { to be overridden }
end;

procedure TPageTemplate.AfterDrawPage(C: TPdfCanvas; Doc: TDocTemplate);
begin
  { to be overridden }
end;

{ ---- TDocTemplate ---- }

constructor TDocTemplate.Create(const AFileName: string);
begin
  inherited Create;
  FFileName := AFileName;
  Options := PdfCanvas.DefaultCanvasOptions;
  LeftMargin := 72;
  RightMargin := 72;
  TopMargin := 72;
  BottomMargin := 72;
  AllowSplitting := True;
  Title := '(anonymous)';
  Author := '(anonymous)';
  Subject := '(unspecified)';
  Creator := '(unspecified)';
  FFrames := TFPList.Create;
  FKept := TFPList.Create;
  FPostponed := TFPList.Create;
  FIndexing := TFPList.Create;
  FNextTemplate := -1;
  FNextFrame := -1;
end;

destructor TDocTemplate.Destroy;
var
  I: Integer;
begin
  Finish;
  for I := 0 to High(FTemplates) do
    FTemplates[I].Free;
  if FFrames <> nil then
    for I := 0 to FFrames.Count - 1 do
      TObject(FFrames[I]).Free;
  FFrames.Free;
  FKept.Free;
  FPostponed.Free;
  FIndexing.Free;
  inherited Destroy;
end;

procedure TDocTemplate.Finish;
begin
  FreeAndNil(FCanvas);
  FreeAndNil(FPool);
  FHanging := nil;
end;

function TDocTemplate.Width: Double;
begin
  Result := (Options.PageSize.Width - RightMargin) - LeftMargin;
end;

function TDocTemplate.Height: Double;
begin
  Result := (Options.PageSize.Height - TopMargin) - BottomMargin;
end;

function TDocTemplate.AddPageTemplate(T: TPageTemplate): TPageTemplate;
var
  I: Integer;
begin
  Result := T;
  if Length(T.FFrames) = 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('a page template needs a frame');
  SetLength(FTemplates, Length(FTemplates) + 1);
  FTemplates[High(FTemplates)] := T;
  for I := 0 to High(T.FFrames) do
    if FFrames.IndexOf(T.FFrames[I]) < 0 then
      FFrames.Add(T.FFrames[I]);
end;

procedure TDocTemplate.BeforeDocument;
begin
  { to be overridden }
end;

procedure TDocTemplate.BeforePage;
begin
  { to be overridden }
end;

procedure TDocTemplate.AfterPage;
begin
  { to be overridden }
end;

procedure TDocTemplate.AfterFlowable(F: TFlowable);
begin
  { to be overridden }
end;

function TDocTemplate.FindTemplate(const Id: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FTemplates) do
    if FTemplates[I].Id = Id then
      Exit(I);
  { DOWNPORT: raise -> error code }
  raise EPyValueError.Create('can''t find template(''' + Id + ''')');
end;

procedure TDocTemplate.NextTemplates(const Ids: array of string);
var
  I, N: Integer;
begin
  FCycle := nil;
  if Length(Ids) = 1 then
  begin
    FNextTemplate := FindTemplate(Ids[0]);
    Exit;
  end;
  FCycleAt := 0;
  FCycleRestart := 0;
  SetLength(FCycle, Length(Ids));
  N := 0;
  for I := 0 to High(Ids) do
    if Ids[I] = '*' then
      FCycleRestart := N
    else
    begin
      FCycle[N] := FTemplates[FindTemplate(Ids[I])];
      Inc(N);
    end;
  SetLength(FCycle, N);
  if (N = 0) or (FCycleRestart >= N) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('No valid page templates in cycle');
end;

function TDocTemplate.SameTemplate(const Id: string): Boolean;
begin
  if FNextTemplate >= 0 then
    Result := FTemplates[FNextTemplate].Id = Id
  else
    Result := FTemplate.Id = Id;
end;

procedure TDocTemplate.SetPageTemplate;
begin
  if Length(FCycle) > 0 then
  begin
    FTemplate := FCycle[FCycleAt];
    Inc(FCycleAt);
    if FCycleAt >= Length(FCycle) then
      FCycleAt := FCycleRestart;
  end
  else if FNextTemplate >= 0 then
  begin
    FTemplate := FTemplates[FNextTemplate];
    FNextTemplate := -1;
  end
  else if FTemplate.AutoNext <> '' then
  begin
    NextTemplates([FTemplate.AutoNext]);
    FTemplate := FTemplates[FNextTemplate];
  end;
end;

function TDocTemplate.FrameIndex: Integer;
var
  I: Integer;
begin
  for I := 0 to High(FTemplate.FFrames) do
    if FTemplate.FFrames[I] = FFrame then
      Exit(I);
  Result := High(FTemplate.FFrames);
end;

function TDocTemplate.PeekNextFrame: TFrame;
var
  T: TPageTemplate;
begin
  if FNextFrame >= 0 then
    Exit(FTemplate.FFrames[FNextFrame]);
  if FrameIndex < High(FTemplate.FFrames) then
    Exit(FTemplate.FFrames[FrameIndex + 1]);
  T := FTemplate;
  if Length(FCycle) > 0 then
    T := FCycle[FCycleAt]
  else if FNextTemplate >= 0 then
    T := FTemplates[FNextTemplate]
  else if FTemplate.AutoNext <> '' then
    T := FTemplates[FindTemplate(FTemplate.AutoNext)];
  Result := T.FFrames[0];
end;

procedure TDocTemplate.HandleDocumentBegin;
begin
  FHanging := nil;
  Append(FHanging, FPool.Keep(TPageBegin.Create));
  FTemplate := FTemplates[0];
  FNextTemplate := -1;
  FNextFrame := -1;
  FCycle := nil;
  FPage := 0;
  BeforeDocument;
end;

procedure TDocTemplate.HandlePageBegin;
var
  I: Integer;
  Size: TPageSize;
  Own: Boolean;
begin
  Inc(FPage);
  FTemplate.BeforeDrawPage(FCanvas, Self);
  Own := FTemplate.PageSize.Width > 0;
  Size := Options.PageSize;
  if Own then
    Size := FTemplate.PageSize;
  if (Trunc(FCanvas.PageSize.Width) <> Trunc(Size.Width)) or
    (Trunc(FCanvas.PageSize.Height) <> Trunc(Size.Height)) then
    FCanvas.SetPageSize(Size);
  if Assigned(FTemplate.OnPage) then
    FTemplate.OnPage(FCanvas, Self);
  if Assigned(FTemplate.OnPageProc) then
    FTemplate.OnPageProc(FCanvas, Self);
  for I := 0 to High(FTemplate.FFrames) do
    FTemplate.FFrames[I].Reset;
  BeforePage;
  FFlowables := 0;
  FNextFrame := -1;
  FFrame := FTemplate.FFrames[0];
  HandleFrameBegin;
end;

procedure TDocTemplate.HandlePageEnd;
const
  ALLOWED = 10;
begin
  FLeftExtra := FFrame.FLeftExtra;
  FRightExtra := FFrame.FRightExtra;
  if FFlowables = 0 then
    Inc(FEmptyPages)
  else
    FEmptyPages := 0;
  if FEmptyPages >= ALLOWED then
    { DOWNPORT: raise -> error code }
    raise ELayoutError.Create('More than ' + IntToStr(ALLOWED) +
      ' pages generated without content - halting layout.  Likely that ' +
      'a flowable is too large for any frame.');
  FTemplate.AfterDrawPage(FCanvas, Self);
  if Assigned(FTemplate.OnPageEnd) then
    FTemplate.OnPageEnd(FCanvas, Self);
  if Assigned(FTemplate.OnPageEndProc) then
    FTemplate.OnPageEndProc(FCanvas, Self);
  AfterPage;
  FCanvas.SetPageRotation(PageRotation);
  FCanvas.ShowPage;
  SetPageTemplate;
  Append(FHanging, FPool.Keep(TPageBegin.Create));
end;

procedure TDocTemplate.HandlePageBreak;
begin
  HandlePageEnd;
end;

procedure TDocTemplate.HandleFrameBegin;
begin
  if FFrame.AtTop and (FFrame.ShowBoundary or ShowBoundary) then
    FFrame.DrawBoundary(FCanvas);
  FFrame.FLeftExtra := FLeftExtra;
  FFrame.FRightExtra := FRightExtra;
end;

procedure TDocTemplate.HandleFrameEnd;
var
  I: Integer;
begin
  FLeftExtra := FFrame.FLeftExtra;
  FRightExtra := FFrame.FRightExtra;
  if FNextFrame >= 0 then
  begin
    FFrame := FTemplate.FFrames[FNextFrame];
    FNextFrame := -1;
    HandleFrameBegin;
    Exit;
  end;
  I := FrameIndex;
  if I = High(FTemplate.FFrames) then
  begin
    HandlePageEnd;
    FFrame := nil;
  end
  else
  begin
    FFrame := FTemplate.FFrames[I + 1];
    HandleFrameBegin;
  end;
end;

procedure TDocTemplate.CleanHanging;
begin
  while Length(FHanging) > 0 do
    HandleFlowable(FHanging);
end;

procedure TDocTemplate.HandleBreakBefore(var L: TFlowables);
var
  F: TFlowable;
begin
  F := L[0];
  if F.FSkipBreak then
  begin
    F.FSkipBreak := False;
    Exit;
  end;
  case F.BreakBefore of
    bbPage: Insert(L, 0, FPool.Keep(TPageBreak.Create));
    bbFrame: Insert(L, 0, FPool.Keep(TFrameBreak.Create));
  else
    Exit;
  end;
  F.FSkipBreak := True;
end;

{ _ktAllow }
function MayKeep(F: TFlowable): Boolean;
begin
  Result := not (F.IsContainer or F.LocChanger);
end;

procedure TDocTemplate.HandleKeepWithNext(var L: TFlowables);
var
  I, K: Integer;
  Group: TKeepTogether;
begin
  I := 0;
  while (I < Length(L)) and L[I].KeepWithNext and MayKeep(L[I]) do
    Inc(I);
  if I = 0 then
    Exit;
  if (I < Length(L)) and MayKeep(L[I]) then
    Inc(I);
  Group := TKeepTogether.Create(System.Copy(L, 0, I));
  FPool.Keep(Group);
  for K := 0 to I - 2 do
  begin
    if FKept.IndexOf(L[K]) < 0 then
    begin
      L[K].FKeepOld := L[K].FKeep;
      FKept.Add(L[K]);
    end;
    L[K].FKeep := 0;
  end;
  DropFirst(L, I);
  Insert(L, 0, Group);
end;

procedure TDocTemplate.HandleFlowable(var L: TFlowables);
var
  F: TFlowable;
  S: TFlowables;
  T: TNextPageTemplate;

  { _addGeneratedContent }
  procedure TakeGenerated(Fr: TFrame);
  var
    G: TFlowables;
  begin
    G := Fr.FGenerated;
    Fr.FGenerated := nil;
    InsertAll(L, G);
  end;

var
  Fr: TFrame;
begin
  HandleBreakBefore(L);
  HandleKeepWithNext(L);
  F := L[0];
  DropFirst(L);
  if F is TPageBreak then
  begin
    if (TPageBreak(F).Template <> '') and
      not SameTemplate(TPageBreak(F).Template) then
    begin
      T := TNextPageTemplate.Create(TPageBreak(F).Template);
      FPool.Keep(T);
      T.Apply(Self);
      AfterFlowable(T);
    end;
    HandlePageBreak;
    AfterFlowable(F);
    Exit;
  end;
  if F is TDocAction then
  begin
    TDocAction(F).Apply(Self);
    AfterFlowable(F);
    Exit;
  end;
  Fr := FFrame;
  if Fr.Add(F, FCanvas) then
  begin
    if not (F is TFrameAction) then
    begin
      Inc(FFlowables);
      AfterFlowable(F);
    end;
    TakeGenerated(Fr);
    Exit;
  end;
  S := nil;
  if AllowSplitting then
    S := Fr.Split(F, FCanvas);
  if Length(S) > 0 then
  begin
    if (S[0] is TPageBreak) or (S[0] is TDocAction) or
      (S[0] is TListPart) then
    begin
      InsertAll(L, S);
      Exit;
    end;
    if not Fr.Add(S[0], FCanvas) then
      { DOWNPORT: raise -> error code }
      raise ELayoutError.Create('Splitting error(n==' +
        IntToStr(Length(S)) + ') on page ' + IntToStr(FPage) + ' in'#10 +
        F.Identity + #10'S[0]=' + S[0].Identity);
    Inc(FFlowables);
    AfterFlowable(S[0]);
    InsertAll(L, S, 1);
    TakeGenerated(Fr);
    Exit;
  end;
  if F.FPostponed then
    { DOWNPORT: raise -> error code }
    raise ELayoutError.Create('Flowable ' + F.Identity + '(' +
      PdfBasics.FpStr(F.Width) + ' x ' + PdfBasics.FpStr(F.Height) +
      ') too large on page ' + IntToStr(FPage) + ' in frame ''' +
      Fr.Id + '''(' + PdfBasics.FpStr(Fr.AvailableWidth) + ' x ' +
      PdfBasics.FpStr(Fr.FAvailH) + ') of template ''' + FTemplate.Id +
      '''');
  F.FPostponed := True;
  FPostponed.Add(F);
  Insert(L, 0, F);
  HandleFrameEnd;
end;

{ _multiBuildEdits: the flowables are as before the build }
procedure TDocTemplate.Undo;
var
  I: Integer;
begin
  for I := 0 to FKept.Count - 1 do
    TFlowable(FKept[I]).FKeep := TFlowable(FKept[I]).FKeepOld;
  FKept.Clear;
  for I := 0 to FPostponed.Count - 1 do
    TFlowable(FPostponed[I]).FPostponed := False;
  FPostponed.Clear;
end;

procedure TDocTemplate.Build(Story: TStory);
var
  L: TFlowables;
  I: Integer;
  T: TNextPageTemplate;
  F: TFileStream;
begin
  if Length(FTemplates) = 0 then
    { DOWNPORT: raise -> error code }
    raise EPyIndexError.Create('the document has no page templates');
  Finish;
  FPool := TStory.Create;
  FCanvas := TPdfCanvas.Create(FFileName, Options);
  FCanvas.Tag := Self;
  if Author <> '' then
    FCanvas.SetAuthor(Author);
  if Title <> '' then
    FCanvas.SetTitle(Title);
  if Subject <> '' then
    FCanvas.SetSubject(Subject);
  if Creator <> '' then
    FCanvas.SetCreator(Creator);
  if Producer <> '' then
    FCanvas.SetProducer(Producer);
  if Keywords <> '' then
    FCanvas.SetKeywords(Keywords);
  FLeftExtra := 0;
  FRightExtra := 0;
  FEmptyPages := 0;
  FMeasuring := False;
  L := nil;
  SetLength(L, Story.Count);
  for I := 0 to Story.Count - 1 do
    L[I] := Story[I];
  try
    HandleDocumentBegin;
    while Length(L) > 0 do
    begin
      if (Length(FHanging) > 0) and
        (FHanging[High(FHanging)] is TPageBegin) and
        (L[0] is TPageBreakIfNotEmpty) then
      begin
        if (TPageBreak(L[0]).Template <> '') and
          not SameTemplate(TPageBreak(L[0]).Template) then
        begin
          T := TNextPageTemplate.Create(TPageBreak(L[0]).Template);
          FPool.Keep(T);
          T.Apply(Self);
          SetPageTemplate;
        end;
        DropFirst(L);
        if Length(L) = 0 then
          Break;
      end;
      CleanHanging;
      HandleFlowable(L);
    end;
    { _endBuild }
    if (Length(FHanging) > 0) and
      (FHanging[High(FHanging)] is TPageBegin) then
    begin
      SetLength(FHanging, High(FHanging));
      CleanHanging;
    end
    else
    begin
      CleanHanging;
      HandlePageBreak;
    end;
  finally
    Undo;
  end;
  if FMulti then
    Exit;
  FData := FCanvas.GetPdfData;
  if FFileName <> '' then
  begin
    F := TFileStream.Create(FFileName, fmCreate);
    try
      if FData <> '' then
        F.WriteBuffer(FData[1], Length(FData));
    finally
      F.Free;
    end;
  end;
end;

function TDocTemplate.MultiBuild(Story: TStory; MaxPasses: Integer):
  Integer;
var
  I: Integer;
  Happy: Boolean;
  F: TFileStream;
begin
  FIndexing.Clear;
  for I := 0 to Story.Count - 1 do
    if Story[I] is TIndexingFlowable then
      FIndexing.Add(Story[I]);
  Result := 0;
  FMulti := True;
  try
    repeat
      Inc(Result);
      for I := 0 to FIndexing.Count - 1 do
        TIndexingFlowable(FIndexing[I]).BeforeBuild;
      Build(Story);
      for I := 0 to FIndexing.Count - 1 do
        TIndexingFlowable(FIndexing[I]).AfterBuild;
      Happy := True;
      for I := 0 to FIndexing.Count - 1 do
        Happy := Happy and TIndexingFlowable(FIndexing[I]).IsSatisfied;
      if not Happy and (Result > MaxPasses) then
        { DOWNPORT: raise -> error code }
        raise EPyIndexError.Create('Index entries not resolved after ' +
          IntToStr(MaxPasses) + ' passes');
    until Happy;
  finally
    FMulti := False;
  end;
  FData := FCanvas.GetPdfData;
  if FFileName <> '' then
  begin
    F := TFileStream.Create(FFileName, fmCreate);
    try
      F.WriteBuffer(FData[1], Length(FData));
    finally
      F.Free;
    end;
  end;
end;

procedure TDocTemplate.Notify(const Kind: string; Level: Integer;
  const Text: string; PageNumber: Integer; const Key: string);
var
  I: Integer;
begin
  for I := 0 to FIndexing.Count - 1 do
    TIndexingFlowable(FIndexing[I]).Notify(Kind, Level, Text, PageNumber,
      Key);
end;

{ ---- TSimpleDoc ---- }

procedure TSimpleDoc.HandlePageBegin;
begin
  inherited HandlePageBegin;
  NextTemplates(['Later']);
end;

procedure TSimpleDoc.Build(Story: TStory);
var
  Fr: TFrame;
  T: TPageTemplate;
begin
  if Length(FTemplates) = 0 then
  begin
    Fr := TFrame.Create(LeftMargin, BottomMargin, Width, Height,
      'normal');
    T := AddPageTemplate(TPageTemplate.Create('First', [Fr]));
    T.PageSize := Options.PageSize;
    T.OnPage := OnFirstPage;
    T.OnPageProc := OnFirstPageProc;
    T := AddPageTemplate(TPageTemplate.Create('Later', [Fr]));
    T.PageSize := Options.PageSize;
    T.OnPage := OnLaterPages;
    T.OnPageProc := OnLaterPagesProc;
  end;
  inherited Build(Story);
end;

{ ---- TIndexingFlowable ---- }

procedure TIndexingFlowable.Notify(const Kind: string; Level: Integer;
  const Text: string; PageNumber: Integer; const Key: string);
begin
  { to be overridden }
end;

function TIndexingFlowable.IsSatisfied: Boolean;
begin
  Result := True;
end;

procedure TIndexingFlowable.BeforeBuild;
begin
  { to be overridden }
end;

procedure TIndexingFlowable.AfterBuild;
begin
  { to be overridden }
end;

end.
