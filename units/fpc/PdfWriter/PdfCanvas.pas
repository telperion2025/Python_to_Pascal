unit PdfCanvas;

{ PdfCanvas - PdfWriter makes PDF files. This unit draws on pages: texts,
  lines, curves, colours, pictures, links and bookmarks.

    C := TPdfCanvas.Create('hello.pdf');
    try
      C.SetFont('Helvetica', 24);
      C.DrawString(72, 750, 'Hello');
      C.SetFillColor(PdfColors.clSteelblue);
      C.Rect(72, 600, 200, 100, True, True);
      C.ShowPage;
      C.Save;
    finally
      C.Free;
    end;

  The place 0, 0 is the lower left corner of the page and the unit is 1/72
  of an inch. The units of PdfWriter:

    PdfCanvas      the pages
    PdfLayout      documents that fill their pages by themselves, with
                   pictures and lists
    PdfParagraphs  texts with marks in them, broken into lines
    PdfTables      tables
    PdfContents    a table of contents
    PdfStyles      the looks of paragraphs, and counters
    PdfColors      colours
    PdfFonts       fonts and the widths of texts
    PdfPictures    JPEG and PNG pictures
    PdfPageSizes   A4, letter and so on; inches and centimetres
    PdfObjects, PdfBasics   what is inside of the file

  Translated from pdfgen/canvas.py, pdfgen/textobject.py,
  pdfgen/pathobject.py and pdfgen/pdfgeom.py of the package reportlab 5.2.0
  (BSD; see NOTICE.md and LICENSE-reportlab.txt). With the same calls the
  file is the same, byte for byte, except for what it says about its
  maker; and compressed parts may differ a little if zlib is another one.

  Adaptations:
  - The arguments of Canvas() are the record TCanvasOptions.
  - None for a number is PDF_AUTO of PdfBasics, and for a colour NoColor.
    Colours may also be given as a text such as '#336699' or 'red'.
  - A bookmark or link that needs a place gets it as numbers; the ones not
    given are null in the file.
  - The annotation calls give back the dictionary that goes into the file,
    so that more can be put into it.
  - Texts are UTF-8 and go from left to right.

  Not here: encryption, forms to fill in (AcroForm), charts and drawings
  of reportlab.graphics, barcodes, text as outlines, and right-to-left
  texts. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, PdfBasics, PdfColors, PdfObjects,
  PdfFonts, PdfPictures, PdfPageSizes;

type
  { how the insides of a path that crosses itself are found }
  TFillMode = (fmEvenOdd, fmNonZero);

  { a, b, c, d, e, f }
  TPdfMatrix = array[0..5] of Double;

  { bezierArc(): pieces of a curve, eight numbers each }
  TBezierArc = array of array[0..7] of Double;

  TPdfCanvas = class;

  { PDFPathObject }
  TPdfPath = class
  private
    FCode: TStringList;
    FOwned, FStarted: Boolean;
    procedure Put(const S: string; Start: Boolean);
    procedure Curves(const Arc: TBezierArc; ToLine: Boolean);
  public
    { Code is where the path is written to; nil for a path of its own }
    constructor Create(Code: TStringList = nil);
    destructor Destroy; override;
    procedure MoveTo(X, Y: Double);
    procedure LineTo(X, Y: Double);
    procedure CurveTo(X1, Y1, X2, Y2, X3, Y3: Double);
    { a part of the ellipse in the box; angles in degrees, against the
      clock from the right }
    procedure Arc(X1, Y1, X2, Y2: Double; StartAngle: Double = 0;
      Extent: Double = 90);
    { the same with a line to its beginning }
    procedure ArcTo(X1, Y1, X2, Y2: Double; StartAngle: Double = 0;
      Extent: Double = 90);
    procedure Rect(X, Y, Width, Height: Double);
    procedure Ellipse(X, Y, Width, Height: Double);
    procedure Circle(X, Y, R: Double);
    procedure RoundRect(X, Y, Width, Height, Radius: Double); overload;
    { radii of the corners: top left, top right, bottom left, bottom
      right }
    procedure RoundRect(X, Y, Width, Height: Double;
      const Radii: array of Double); overload;
    procedure Close;
    function GetCode: string;
  end;

  { _PDFColorSetter: what a canvas and a text have in common }
  TPdfPainter = class
  private
    FCode: TStringList;
    FEnforce: TColorSpaceRule;
  protected
    procedure Add(const S: string);
    procedure SpotColor(const C: TPdfColor; out Name: string); virtual;
      abstract;
    procedure PutFillAlpha(A: Double); virtual; abstract;
    procedure PutStrokeAlpha(A: Double); virtual; abstract;
    procedure PutState(const Key: string; Value: Integer); virtual;
      abstract;
    procedure KeepColor(Fill: Boolean; const C: TPdfColor); virtual;
    procedure PaintColor(Fill: Boolean; const Color: TPdfColor;
      Alpha: Double);
  public
    { Alpha from 0 to 1 is how much the colour covers; without it the
      alpha of the colour counts }
    procedure SetFillColor(const C: TPdfColor; Alpha: Double = PDF_AUTO);
      overload;
    procedure SetFillColor(const Name: string; Alpha: Double = PDF_AUTO);
      overload;
    procedure SetStrokeColor(const C: TPdfColor;
      Alpha: Double = PDF_AUTO); overload;
    procedure SetStrokeColor(const Name: string;
      Alpha: Double = PDF_AUTO); overload;
    procedure SetFillColorRGB(R, G, B: Double; Alpha: Double = PDF_AUTO);
    procedure SetStrokeColorRGB(R, G, B: Double;
      Alpha: Double = PDF_AUTO);
    procedure SetFillColorCMYK(C, M, Y, K: Double;
      Alpha: Double = PDF_AUTO);
    procedure SetStrokeColorCMYK(C, M, Y, K: Double;
      Alpha: Double = PDF_AUTO);
    procedure SetFillGray(Gray: Double; Alpha: Double = PDF_AUTO);
    procedure SetStrokeGray(Gray: Double; Alpha: Double = PDF_AUTO);
    procedure SetFillAlpha(A: Double);
    procedure SetStrokeAlpha(A: Double);
    procedure SetFillOverprint(V: Boolean);
    procedure SetStrokeOverprint(V: Boolean);
    procedure SetOverprintMask(V: Boolean);
  end;

  { PDFTextObject }
  TPdfText = class(TPdfPainter)
  private
    FCanvas: TPdfCanvas;
    FFontName: string;
    FFontSize, FLeading, FRise: Double;
    FX, FY, FX0, FY0: Double;
    FSubset, FRenderMode, FClipping: Integer;
    function FormatText(const Text: string): string;
  protected
    procedure SpotColor(const C: TPdfColor; out Name: string); override;
    procedure PutFillAlpha(A: Double); override;
    procedure PutStrokeAlpha(A: Double); override;
    procedure PutState(const Key: string; Value: Integer); override;
  public
    constructor Create(ACanvas: TPdfCanvas; X: Double = 0; Y: Double = 0);
    destructor Destroy; override;
    { the finished text; to be called once }
    function GetCode: string;
    procedure SetTextOrigin(X, Y: Double);
    procedure SetTextTransform(A, B, C, D, E, F: Double);
    { from the beginning of the line; Dy goes down }
    procedure MoveCursor(Dx, Dy: Double);
    procedure SetXPos(Dx: Double);
    { leading is the height of a line, 1.2 times the size if not given }
    procedure SetFont(const Name: string; Size: Double;
      ALeading: Double = PDF_AUTO);
    { without a change of the leading }
    procedure SetFontOnly(const Name: string; Size: Double);
    procedure SetCharSpace(Space: Double);
    procedure SetWordSpace(Space: Double);
    procedure SetHorizScale(Scale: Double);
    procedure SetLeading(ALeading: Double);
    { 0 fills the letters, 1 draws their outlines, 2 does both, 3 shows
      nothing; 4 more also clips what is drawn after them }
    procedure SetTextRenderMode(Mode: Integer);
    procedure SetRise(ARise: Double);
    procedure TextOut(const Text: string);
    { without a change of the place that X and Y tell; NewLine goes to the
      next line }
    procedure TextRaw(const Text: string; NewLine: Boolean);
    procedure TextLine(const Text: string = '');
    { the lines of a text; Trim takes the blanks off them }
    procedure TextLines(const Text: string; Trim: Boolean = True);
      overload;
    procedure TextLines(const Lines: array of string); overload;
    { any operators of a page }
    procedure AddCode(const S: string);
    { has something been added? }
    function HasText: Boolean;
    { the last piece of code, for those that build on it }
    property Code: TStringList read FCode;
    property Canvas: TPdfCanvas read FCanvas;
    property X: Double read FX;
    property Y: Double read FY;
    property StartX: Double read FX0;
    property StartY: Double read FY0;
    property FontName: string read FFontName;
    property FontSize: Double read FFontSize;
    property Leading: Double read FLeading;
    property Rise: Double read FRise;
  end;

  { marks that show where a page is to be cut }
  TCropMarks = record
    BorderWidth, BleedWidth, MarkLength, MarkWidth: Double;
    MarkLast: Boolean;
    MarkColor: TPdfColor;
  end;

  { the arguments of Canvas() }
  TCanvasOptions = record
    PageSize: TPageSize;
    { 0, 0 is below and y goes up }
    BottomUp: Boolean;
    Compression: Boolean;
    { without the time and what else differs from run to run }
    Invariant: Boolean;
    EnforceColorSpace: TColorSpaceRule;
    InitialFontName: string;
    InitialFontSize, InitialLeading: Double;
    { such as 'en-GB' }
    Lang: string;
    HasCropMarks: Boolean;
    CropMarks: TCropMarks;
  end;

  { the numbers of the graphics state that need names in the file }
  TGsState = record
    FillAlpha, StrokeAlpha: Double;
    FillOverprint, StrokeOverprint: Boolean;
    OverprintMask: Integer;
    BlendMode: string;
  end;

  { what SaveState keeps }
  TCanvasState = record
    FontName: string;
    FontSize, Leading: Double;
    Matrix: TPdfMatrix;
    FillMode: TFillMode;
    FillColor, StrokeColor: TPdfColor;
    Gs: TGsState;
    { names and values of the states that were used }
    GsNames: TStringList;
    LineWidth: Double;
  end;

  { the content of a page or a form that waits }
  TPageParts = record
    Code: TStringList;
    Forms: TStringArray;
    Annots: TPdfArray;
    Colors, Shadings: TPdfDict;
    HasForm: Boolean;
    FormName: string;
    Lx, Ly, Ux, Uy: Double;
  end;

  TPageCallback = procedure(PageNumber: Integer) of object;

  { for <onDraw> in a paragraph: X and Y are where it stands }
  TNamedCallback = procedure(C: TPdfCanvas; const Kind, Name,
    ALabel: string; X, Y: Double) of object;

  { Canvas }
  TPdfCanvas = class(TPdfPainter)
  private
    FFileName: string;
    FDoc: TPdfDocument;
    FOptions: TCanvasOptions;
    FState: TCanvasState;
    FStates: array of TCanvasState;
    FParts: TPageParts;
    FStack: array of TPageParts;
    FLists: TList;
    FPageSize: TPageSize;
    FPreamble: string;
    FBefore, FAfter: TStringArray;
    FPageNumber, FAnnotCount, FRotation: Integer;
    FTransition: TPdfDict;
    FDuration: Double;
    { crop, art, bleed and trim }
    FBoxes: array[0..3] of TDoubles;
    FOnPage: TPageCallback;
    FTag: TObject;
    FCallbacks: array of record
      Name: string;
      Proc: TNamedCallback;
    end;
    function NewList: TStringList;
    procedure NewParts;
    procedure FreeParts;
    procedure InitState;
    procedure PushState;
    procedure PopState;
    procedure MakePreamble;
    procedure DrawCropMarks(var Width, Height: Double);
    function CmShift: Double;
    procedure SetGs(Painter: TPdfPainter; const Key: string;
      const OldValue, NewValue, Text: string);
    function GsDict: TPdfDict;
    function FormsDict: TPdfDict;
    procedure StrokeAndFill(Stroke, Fill: Boolean; Mode: TFillMode);
    function AbsRect(const R: array of Double; Relative: Boolean):
      TDoubles;
    procedure AddAnnotation(Ann: TPdfDict; const Name: string;
      AddToPage: Boolean);
    function NewAnnotation(const Kind, Contents: string;
      const Box: TDoubles): TPdfDict;
    procedure PutBorder(Ann: TPdfDict; const Color: TPdfColor;
      Thickness: Double; const Dash: array of Double);
    function DrawImageObject(Obj: TPdfImage; const Name: string;
      X, Y, Width, Height: Double; KeepRatio: Boolean;
      const Anchor: string; AnchorAtXY: Boolean): TPageSize;
    procedure AddImage(const Name: string; Picture: TPdfPicture;
      const Mask: string; const MaskColors: array of Integer);
    function Shade(Axial: Boolean; const Coords: array of Double;
      const Colors: array of TPdfColor;
      const Positions: array of Double; Extend: Boolean): string;
    procedure Text1(X, Y: Double; const Text: string; Mode: Integer;
      CharSpace, WordSpace: Double);
    function SpacedWidth(const Text: string; CharSpace,
      WordSpace: Double): Double;
    function GetCompression: Boolean;
    procedure SetCompression(V: Boolean);
  protected
    procedure SpotColor(const C: TPdfColor; out Name: string); override;
    procedure PutFillAlpha(A: Double); override;
    procedure PutStrokeAlpha(A: Double); override;
    procedure PutState(const Key: string; Value: Integer); override;
    procedure KeepColor(Fill: Boolean; const C: TPdfColor); override;
  public
    { pages of the size A4 }
    constructor Create(const AFileName: string); overload;
    constructor Create(const AFileName: string;
      const APageSize: TPageSize); overload;
    constructor Create(const AFileName: string;
      const Options: TCanvasOptions); overload;
    destructor Destroy; override;

    { ---- pages and the file ---- }

    { the page is done, the next one begins }
    procedure ShowPage;
    { write the file; a page that was begun is finished }
    procedure Save;
    procedure SaveToStream(Stream: TStream);
    { the bytes of the file }
    function GetPdfData: string;
    { for this and the following pages }
    procedure SetPageSize(const Size: TPageSize); overload;
    procedure SetPageSize(Width, Height: Double); overload;
    { by 0, 90, 180 or 270 degrees }
    procedure SetPageRotation(Degrees: Integer);
    { Name is crop, art, bleed or trim; left, bottom, right, top }
    procedure SetBox(const Name: string; const Box: array of Double);
    { how the page replaces the one before it, on a screen: Split,
      Blinds, Box, Wipe, Dissolve or Glitter }
    procedure SetPageTransition(const Effect: string = '';
      Duration: Integer = 1; Direction: Integer = 0;
      const Dimension: string = 'H'; const Motion: string = 'I');
    { seconds that the page is shown }
    procedure SetPageDuration(Seconds: Double);
    function GetPageNumber: Integer;
    function CurrentPageContent: string;
    function PageIsEmpty: Boolean;

    { ---- about the document ---- }

    procedure SetTitle(const S: string);
    procedure SetAuthor(const S: string);
    procedure SetSubject(const S: string);
    procedure SetCreator(const S: string);
    procedure SetProducer(const S: string);
    procedure SetKeywords(const S: string); overload;
    procedure SetKeywords(const Words: array of string); overload;
    procedure SetDateFormatter(F: TPdfDateFormatter);
    procedure SetViewerPreference(const Name, Value: string);
    { an entry of the catalog, as it is written in the file }
    procedure SetCatalogEntry(const Name: string; Value: TPdfObject);
    { how the viewer numbers the pages from PageNumber (from 0) on.
      Style is arabic, roman_upper, roman_lower, letters_upper or
      letters_lower. }
    procedure AddPageLabel(PageNumber: Integer; const Style: string = '';
      Start: Integer = 0; const Prefix: string = '');
    { the viewer shows the outline, or the page on the whole screen }
    procedure ShowOutline;
    procedure ShowFullScreen;

    { ---- where things are drawn ---- }

    procedure SaveState;
    procedure RestoreState;
    procedure Transform(A, B, C, D, E, F: Double);
    procedure Translate(Dx, Dy: Double);
    procedure Scale(X, Y: Double);
    { in degrees, against the clock }
    procedure Rotate(Angle: Double);
    procedure Skew(Alpha, Beta: Double);
    procedure ResetTransforms;
    { the place on the page of a place in the present system }
    procedure AbsolutePosition(X, Y: Double; out Px, Py: Double);

    { ---- lines and shapes ---- }

    procedure Line(X1, Y1, X2, Y2: Double);
    { four numbers for a line }
    procedure Lines(const L: array of Double);
    procedure Grid(const Xs, Ys: array of Double);
    procedure Cross(X, Y: Double; Size: Double = 5; Gap: Double = 1);
    procedure Bezier(X1, Y1, X2, Y2, X3, Y3, X4, Y4: Double);
    procedure Arc(X1, Y1, X2, Y2: Double; StartAngle: Double = 0;
      Extent: Double = 90);
    procedure Rect(X, Y, Width, Height: Double; Stroke: Boolean = True;
      Fill: Boolean = False);
    procedure Ellipse(X1, Y1, X2, Y2: Double; Stroke: Boolean = True;
      Fill: Boolean = False);
    procedure Wedge(X1, Y1, X2, Y2, StartAngle, Extent: Double;
      Stroke: Boolean = True; Fill: Boolean = False);
    procedure Circle(X, Y, R: Double; Stroke: Boolean = True;
      Fill: Boolean = False);
    procedure RoundRect(X, Y, Width, Height, Radius: Double;
      Stroke: Boolean = True; Fill: Boolean = False); overload;
    { see TPdfPath.RoundRect }
    procedure RoundRect(X, Y, Width, Height: Double;
      const Radii: array of Double; Stroke: Boolean = True;
      Fill: Boolean = False); overload;
    { a box in this colour; Width below 0 is the present line width }
    procedure DrawBoundary(const Color: TPdfColor; X, Y, Width,
      Height: Double; LineWidth: Double = -1);
    { a new path; the caller frees it }
    function BeginPath: TPdfPath;
    procedure DrawPath(Path: TPdfPath; Stroke: Boolean = True;
      Fill: Boolean = False); overload;
    procedure DrawPath(Path: TPdfPath; Stroke, Fill: Boolean;
      Mode: TFillMode); overload;
    { nothing is drawn outside of the path any more, until RestoreState }
    procedure ClipPath(Path: TPdfPath; Stroke: Boolean = True;
      Fill: Boolean = False); overload;
    procedure ClipPath(Path: TPdfPath; Stroke, Fill: Boolean;
      Mode: TFillMode); overload;
    procedure SetFillMode(Mode: TFillMode);
    procedure SetLineWidth(Width: Double);
    { 0 is flat, 1 round, 2 square }
    procedure SetLineCap(Mode: Integer);
    { 0 is sharp, 1 round, 2 cut off }
    procedure SetLineJoin(Mode: Integer);
    procedure SetMiterLimit(Limit: Double);
    { lengths of dashes and gaps; an empty array is a solid line }
    procedure SetDash(const Lengths: array of Double; Phase: Double = 0);
    procedure SetBlendMode(const Mode: string);
    { colours that change on the way from the one point to the other, or
      from the middle to the edge. Positions are from 0 to 1, one for
      each colour, or empty. }
    procedure LinearGradient(X0, Y0, X1, Y1: Double;
      const Colors: array of TPdfColor; const Positions: array of Double;
      Extend: Boolean = True);
    procedure RadialGradient(X, Y, Radius: Double;
      const Colors: array of TPdfColor; const Positions: array of Double;
      Extend: Boolean = True);

    { ---- texts ---- }

    procedure SetFont(const Name: string; Size: Double;
      Leading: Double = PDF_AUTO);
    procedure SetFontSize(Size: Double; Leading: Double = PDF_AUTO);
    { Mode is the render mode, see TPdfText; -1 leaves it alone }
    procedure DrawString(X, Y: Double; const Text: string;
      Mode: Integer = -1; CharSpace: Double = 0; WordSpace: Double = 0);
    procedure DrawRightString(X, Y: Double; const Text: string;
      Mode: Integer = -1; CharSpace: Double = 0; WordSpace: Double = 0);
    procedure DrawCentredString(X, Y: Double; const Text: string;
      Mode: Integer = -1; CharSpace: Double = 0; WordSpace: Double = 0);
    { the decimal point is at X }
    procedure DrawAlignedString(X, Y: Double; const Text: string;
      const Pivot: string = '.'; Mode: Integer = -1;
      CharSpace: Double = 0; WordSpace: Double = 0);
    { a new text of several lines; the caller frees it }
    function BeginText(X: Double = 0; Y: Double = 0): TPdfText;
    { put it on the page }
    procedure DrawText(Text: TPdfText);
    { in the font and size that are set, if none are given }
    function StringWidth(const Text: string; const FontName: string = '';
      FontSize: Double = PDF_AUTO): Double;
    function AvailableFonts: TStringArray;

    { ---- pictures and forms ---- }

    { draw a picture from a file or from memory in the box. Without a
      width or height it is that of the picture. KeepRatio does not
      stretch it; Anchor is where in the box it goes then: nw, n, ne, w,
      c, e, sw, s or se. Mask 'auto' lets the transparent parts be
      transparent. The result is the size of the picture in pixels. }
    function DrawImage(const AFileName: string; X, Y: Double;
      Width: Double = PDF_AUTO; Height: Double = PDF_AUTO;
      const Mask: string = ''; KeepRatio: Boolean = False;
      const Anchor: string = 'c'; AnchorAtXY: Boolean = False):
      TPageSize; overload;
    function DrawImage(Picture: TPdfPicture; X, Y: Double;
      Width: Double = PDF_AUTO; Height: Double = PDF_AUTO;
      const Mask: string = ''; KeepRatio: Boolean = False;
      const Anchor: string = 'c'; AnchorAtXY: Boolean = False):
      TPageSize; overload;
    { the colours between the pairs of numbers are transparent }
    function DrawImageMasked(const AFileName: string; X, Y, Width,
      Height: Double; const MaskColors: array of Integer): TPageSize;
    { right in the page, for small pictures }
    procedure DrawInlineImage(Picture: TPdfPicture; X, Y: Double;
      Width: Double = PDF_AUTO; Height: Double = PDF_AUTO;
      KeepRatio: Boolean = False; const Anchor: string = 'c';
      AnchorAtXY: Boolean = False);
    { what is drawn between these is kept under the name, and DoForm
      shows it as often as wanted }
    procedure BeginForm(const Name: string; LowerX: Double = 0;
      LowerY: Double = 0; UpperX: Double = PDF_AUTO;
      UpperY: Double = PDF_AUTO);
    procedure EndForm;
    procedure DoForm(const Name: string);
    function HasForm(const Name: string): Boolean;
    { for a printer. Position 0 is before the page, 1 here and 2 after
      it. }
    procedure AddPostScriptCommand(const Command: string;
      Position: Integer = 1);
    { any operators of a page }
    procedure AddLiteral(const S: string; Escaped: Boolean = True);

    { ---- links, bookmarks and remarks ---- }

    { the outline that a viewer shows beside the pages: an entry that
      goes to the bookmark Key }
    procedure AddOutlineEntry(const Title, Key: string;
      Level: Integer = 0; Closed: Boolean = False);
    { a place that links and the outline can go to. Fit is Fit, FitH,
      FitV, FitR, FitB, FitBH, FitBV or XYZ. }
    procedure BookmarkPage(const Key: string; const Fit: string = 'Fit';
      Left: Double = PDF_AUTO; Top: Double = PDF_AUTO;
      Bottom: Double = PDF_AUTO; Right: Double = PDF_AUTO;
      Zoom: Double = PDF_AUTO);
    procedure BookmarkHorizontalAbsolute(const Key: string; Top: Double;
      Left: Double = 0; const Fit: string = 'XYZ');
    procedure BookmarkHorizontal(const Key: string; X, Y: Double);
    { a click in the box (left, bottom, right, top; empty is the page)
      goes to the bookmark. LinkAbsolute counts on the page, LinkRect in
      the present system. }
    function LinkAbsolute(const Contents, Key: string;
      const Box: array of Double; Thickness: Double = 0): TPdfDict;
    function LinkRect(const Contents, Key: string;
      const Box: array of Double; Relative: Boolean;
      Thickness: Double; const Color: TPdfColor;
      const Dash: array of Double; const Name: string = '';
      AddToPage: Boolean = True): TPdfDict;
    { a click opens the address. Kind is URI, or GoToR for a file. }
    function LinkURL(const Url: string; const Box: array of Double;
      Relative: Boolean = False; Thickness: Double = 0;
      const Kind: string = 'URI'): TPdfDict; overload;
    function LinkURL(const Url: string; const Box: array of Double;
      Relative: Boolean; Thickness: Double; const Color: TPdfColor;
      const Dash: array of Double; const Kind: string = 'URI'): TPdfDict;
      overload;
    { remarks: Appearance is such as '/Helv 12 Tf 0 0 1 rg' }
    function FreeTextAnnotation(const Contents, Appearance: string;
      const Box: array of Double; Relative: Boolean = False): TPdfDict;
    function TextAnnotation(const Contents: string;
      const Box: array of Double; Relative: Boolean = False): TPdfDict;
    function HighlightAnnotation(const Contents: string;
      const Box: array of Double; const Color: TPdfColor;
      Relative: Boolean = False): TPdfDict;

    property Doc: TPdfDocument read FDoc;
    property FileName: string read FFileName;
    property PageSize: TPageSize read FPageSize;
    property BottomUp: Boolean read FOptions.BottomUp;
    property PageCompression: Boolean read GetCompression
      write SetCompression;
    { the pieces of the content of this page }
    property Code: TStringList read FCode;
    property FontName: string read FState.FontName;
    property FontSize: Double read FState.FontSize;
    property Leading: Double read FState.Leading;
    property FillColor: TPdfColor read FState.FillColor;
    property StrokeColor: TPdfColor read FState.StrokeColor;
    property LineWidth: Double read FState.LineWidth;
    property Matrix: TPdfMatrix read FState.Matrix;
    { what <onDraw name="..."/> in a paragraph calls }
    procedure SetNamedCallback(const Name: string; Proc: TNamedCallback);
    procedure CallNamed(const Kind, Name, ALabel: string; X, Y: Double);
    { the document that draws on this canvas }
    property Tag: TObject read FTag write FTag;
    { called after each page }
    property OnPage: TPageCallback read FOnPage write FOnPage;
  end;

{ A4, black text in Helvetica 12, compressed }
function DefaultCanvasOptions: TCanvasOptions;
{ marks of 18 points in a border of 36 }
function DefaultCropMarks: TCropMarks;
function BezierArc(X1, Y1, X2, Y2: Double; StartAngle: Double = 0;
  Extent: Double = 90): TBezierArc;

implementation

uses
  Math, PyStr, Json;

const
  IDENTITY: TPdfMatrix = (1, 0, 0, 1, 0, 0);
  PATH_OPS: array[Boolean, Boolean, TFillMode] of string = (
    (('n', 'n'), ('f*', 'f')), (('S', 'S'), ('B*', 'B')));

{ a number as Python writes it: 2 and 0.5 }
function PyNumber(V: Double): string;
begin
  if (Abs(V) < 1E15) and (V = Trunc(V)) then
    Result := IntToStr(Trunc(V))
  else
    Result := Json.PythonFloatRepr(V);
end;

function DefaultCropMarks: TCropMarks;
begin
  Result.BorderWidth := 36;
  Result.BleedWidth := 0;
  Result.MarkLength := 18;
  Result.MarkWidth := 0.5;
  Result.MarkLast := True;
  Result.MarkColor := PdfColors.clBlack;
end;

function DefaultCanvasOptions: TCanvasOptions;
begin
  Result.PageSize := PdfPageSizes.A4;
  Result.BottomUp := True;
  Result.Compression := True;
  Result.Invariant := False;
  Result.EnforceColorSpace := csAny;
  Result.InitialFontName := 'Helvetica';
  Result.InitialFontSize := 12;
  Result.InitialLeading := PDF_AUTO;
  Result.Lang := '';
  Result.HasCropMarks := False;
  Result.CropMarks := DefaultCropMarks;
end;

function BezierArc(X1, Y1, X2, Y2, StartAngle, Extent: Double):
  TBezierArc;
var
  Left, Right, Top, Bottom, Piece, Cx, Cy, Rx, Ry, Half, Kappa, T0,
    T1, Turn: Double;
  I, N: Integer;
begin
  Left := Min(X1, X2);
  Right := Max(X1, X2);
  Top := Max(Y1, Y2);
  Bottom := Min(Y1, Y2);
  N := 1;
  if Abs(Extent) > 90 then
    N := Ceil(Abs(Extent) / 90);
  Piece := Extent / N;
  Cx := (Left + Right) / 2;
  Cy := (Top + Bottom) / 2;
  Rx := (Right - Left) / 2;
  Ry := (Bottom - Top) / 2;
  Half := Piece * Pi / 360;
  Kappa := Abs(4 / 3 * (1 - Cos(Half)) / Sin(Half));
  { the curve goes the other way for a negative angle }
  Turn := Kappa;
  if Piece <= 0 then
    Turn := -Kappa;
  Result := nil;
  SetLength(Result, N);
  for I := 0 to N - 1 do
  begin
    T0 := (StartAngle + I * Piece) * Pi / 180;
    T1 := (StartAngle + (I + 1) * Piece) * Pi / 180;
    Result[I][0] := Cx + Rx * Cos(T0);
    Result[I][1] := Cy - Ry * Sin(T0);
    Result[I][2] := Cx + Rx * (Cos(T0) - Turn * Sin(T0));
    Result[I][3] := Cy - Ry * (Sin(T0) + Turn * Cos(T0));
    Result[I][4] := Cx + Rx * (Cos(T1) + Turn * Sin(T1));
    Result[I][5] := Cy - Ry * (Sin(T1) - Turn * Cos(T1));
    Result[I][6] := Cx + Rx * Cos(T1);
    Result[I][7] := Cy - Ry * Sin(T1);
  end;
end;

function JoinList(L: TStringList; const Sep: string): string;
var
  I: Integer;
  B: TStringBuilder;
begin
  B := PyTypes.SBCreate;
  for I := 0 to L.Count - 1 do
  begin
    if I > 0 then
      PyTypes.SBAppend(B, Sep);
    PyTypes.SBAppend(B, L[I]);
  end;
  Result := PyTypes.SBToString(B);
end;

function EndsWith(const S, Tail: string): Boolean;
begin
  Result := (Length(S) >= Length(Tail)) and
    (System.Copy(S, Length(S) - Length(Tail) + 1, Length(Tail)) = Tail);
end;

{ the numbers in front of an operator }
function NumbersOf(const S: string): TDoubles;
var
  Parts: TStringArray;
  I: Integer;
begin
  Parts := PyStr.Split(S);
  Result := nil;
  SetLength(Result, High(Parts));
  for I := 0 to High(Result) do
    Result[I] := StrToFloat(Parts[I], InvariantFloatSettings);
end;

{ ---- TPdfPath ---- }

constructor TPdfPath.Create(Code: TStringList);
begin
  inherited Create;
  FOwned := Code = nil;
  FCode := Code;
  if FOwned then
    FCode := TStringList.Create;
end;

destructor TPdfPath.Destroy;
begin
  if FOwned then
    FCode.Free;
  inherited Destroy;
end;

procedure TPdfPath.Put(const S: string; Start: Boolean);
begin
  if not FStarted then
  begin
    if not Start then
      { DOWNPORT: raise -> error code }
      raise EPyAssertionError.Create(
        'path must start with a moveto or rect');
    FCode.Add('n');
    FStarted := True;
  end;
  FCode.Add(S);
end;

procedure TPdfPath.MoveTo(X, Y: Double);
begin
  Put(PdfBasics.FpStr([X, Y]) + ' m', True);
end;

procedure TPdfPath.LineTo(X, Y: Double);
begin
  Put(PdfBasics.FpStr([X, Y]) + ' l', False);
end;

procedure TPdfPath.CurveTo(X1, Y1, X2, Y2, X3, Y3: Double);
begin
  Put(PdfBasics.FpStr([X1, Y1, X2, Y2, X3, Y3]) + ' c', False);
end;

procedure TPdfPath.Curves(const Arc: TBezierArc; ToLine: Boolean);
var
  I: Integer;
begin
  if ToLine then
    LineTo(Arc[0][0], Arc[0][1])
  else
    MoveTo(Arc[0][0], Arc[0][1]);
  for I := 0 to High(Arc) do
    CurveTo(Arc[I][2], Arc[I][3], Arc[I][4], Arc[I][5], Arc[I][6],
      Arc[I][7]);
end;

procedure TPdfPath.Arc(X1, Y1, X2, Y2, StartAngle, Extent: Double);
begin
  Curves(BezierArc(X1, Y1, X2, Y2, StartAngle, Extent), False);
end;

procedure TPdfPath.ArcTo(X1, Y1, X2, Y2, StartAngle, Extent: Double);
begin
  Curves(BezierArc(X1, Y1, X2, Y2, StartAngle, Extent), True);
end;

procedure TPdfPath.Rect(X, Y, Width, Height: Double);
begin
  Put(PdfBasics.FpStr([X, Y, Width, Height]) + ' re', True);
end;

procedure TPdfPath.Ellipse(X, Y, Width, Height: Double);
begin
  Curves(BezierArc(X, Y, X + Width, Y + Height, 0, 360), False);
end;

procedure TPdfPath.Circle(X, Y, R: Double);
begin
  Ellipse(X - R, Y - R, 2 * R, 2 * R);
end;

procedure TPdfPath.RoundRect(X, Y, Width, Height, Radius: Double);
var
  T, Xl, Xh, Yl, Yh: Double;
begin
  Xl := Min(X, X + Width);
  Xh := Max(X, X + Width);
  Yl := Min(Y, Y + Height);
  Yh := Max(Y, Y + Height);
  T := Double(0.4472) * Radius;
  MoveTo(Xl + Radius, Yl);
  LineTo(Xh - Radius, Yl);
  CurveTo(Xh - T, Yl, Xh, Yl + T, Xh, Yl + Radius);
  LineTo(Xh, Yh - Radius);
  CurveTo(Xh, Yh - T, Xh - T, Yh, Xh - Radius, Yh);
  LineTo(Xl + Radius, Yh);
  CurveTo(Xl + T, Yh, Xl, Yh - T, Xl, Yh - Radius);
  LineTo(Xl, Yl + Radius);
  CurveTo(Xl, Yl + T, Xl + T, Yl, Xl + Radius, Yl);
  Close;
end;

procedure TPdfPath.RoundRect(X, Y, Width, Height: Double;
  const Radii: array of Double);
var
  R: array[0..3] of Double;
  I: Integer;
  T, Xl, Xh, Yl, Yh: Double;
begin
  for I := 0 to 3 do
    if I <= High(Radii) then
      R[I] := Max(Double(0), Radii[I])
    else
      R[I] := 0;
  Xl := Min(X, X + Width);
  Xh := Max(X, X + Width);
  Yl := Min(Y, Y + Height);
  Yh := Max(Y, Y + Height);
  MoveTo(Xl + R[2], Yl);
  LineTo(Xh - R[3], Yl);
  if R[3] > 0 then
  begin
    T := Double(0.4472) * R[3];
    CurveTo(Xh - T, Yl, Xh, Yl + T, Xh, Yl + R[3]);
  end;
  LineTo(Xh, Yh - R[1]);
  if R[1] > 0 then
  begin
    T := Double(0.4472) * R[1];
    CurveTo(Xh, Yh - T, Xh - T, Yh, Xh - R[1], Yh);
  end;
  LineTo(Xl + R[0], Yh);
  if R[0] > 0 then
  begin
    T := Double(0.4472) * R[0];
    CurveTo(Xl + T, Yh, Xl, Yh - T, Xl, Yh - R[0]);
  end;
  LineTo(Xl, Yl + R[2]);
  if R[2] > 0 then
  begin
    T := Double(0.4472) * R[2];
    CurveTo(Xl, Yl + T, Xl + T, Yl, Xl + R[2], Yl);
  end;
  Close;
end;

procedure TPdfPath.Close;
begin
  Put('h', False);
end;

function TPdfPath.GetCode: string;
begin
  Result := JoinList(FCode, ' ');
end;

{ ---- TPdfPainter ---- }

procedure TPdfPainter.Add(const S: string);
begin
  FCode.Add(S);
end;

procedure TPdfPainter.KeepColor(Fill: Boolean; const C: TPdfColor);
begin
  { a text does not need it }
end;

procedure TPdfPainter.PaintColor(Fill: Boolean; const Color: TPdfColor;
  Alpha: Double);
const
  RGB_OPS: array[Boolean] of string = (' RG', ' rg');
  CMYK_OPS: array[Boolean] of string = (' K', ' k');
var
  C: TPdfColor;
  Name: string;
begin
  if Color.Kind = ckNone then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Unknown color None');
  C := PdfColors.Enforce(FEnforce, Color);
  KeepColor(Fill, C);
  if PdfColors.IsSeparation(C) then
  begin
    SpotColor(C, Name);
    if Fill then
      Add('/' + Name + ' cs ' + PdfBasics.FpStr(C.Density) + ' scn')
    else
      Add('/' + Name + ' CS ' + PdfBasics.FpStr(C.Density) + ' SCN');
  end
  else if PdfColors.IsCmyk(C) then
    Add(PdfBasics.FpStr([C.Density * C.Cyan, C.Density * C.Magenta,
      C.Density * C.Yellow, C.Density * C.Black]) + CMYK_OPS[Fill])
  else if C.Kind = ckPlainCmyk then
    Add(PdfBasics.FpStr([C.Cyan, C.Magenta, C.Yellow, C.Black]) +
      CMYK_OPS[Fill])
  else
    Add(PdfBasics.FpStr([C.Red, C.Green, C.Blue]) + RGB_OPS[Fill]);
  if PdfBasics.IsAuto(Alpha) then
  begin
    if C.Kind in [ckPlainRgb, ckPlainCmyk] then
      Exit;
    Alpha := C.Alpha;
  end;
  if Fill then
    SetFillAlpha(Alpha)
  else
    SetStrokeAlpha(Alpha);
end;

procedure TPdfPainter.SetFillColor(const C: TPdfColor; Alpha: Double);
begin
  PaintColor(True, C, Alpha);
end;

procedure TPdfPainter.SetFillColor(const Name: string; Alpha: Double);
begin
  PaintColor(True, PdfColors.ToColor(Name), PDF_AUTO);
  if not PdfBasics.IsAuto(Alpha) then
    SetFillAlpha(Alpha);
end;

procedure TPdfPainter.SetStrokeColor(const C: TPdfColor; Alpha: Double);
begin
  PaintColor(False, C, Alpha);
end;

procedure TPdfPainter.SetStrokeColor(const Name: string; Alpha: Double);
begin
  PaintColor(False, PdfColors.ToColor(Name), PDF_AUTO);
  if not PdfBasics.IsAuto(Alpha) then
    SetStrokeAlpha(Alpha);
end;

procedure TPdfPainter.SetFillColorRGB(R, G, B, Alpha: Double);
begin
  PaintColor(True, PdfColors.PlainRgb(R, G, B), Alpha);
end;

procedure TPdfPainter.SetStrokeColorRGB(R, G, B, Alpha: Double);
begin
  PaintColor(False, PdfColors.PlainRgb(R, G, B), Alpha);
end;

procedure TPdfPainter.SetFillColorCMYK(C, M, Y, K, Alpha: Double);
begin
  PaintColor(True, PdfColors.PlainCmyk(C, M, Y, K), Alpha);
end;

procedure TPdfPainter.SetStrokeColorCMYK(C, M, Y, K, Alpha: Double);
begin
  PaintColor(False, PdfColors.PlainCmyk(C, M, Y, K), Alpha);
end;

procedure TPdfPainter.SetFillGray(Gray, Alpha: Double);
begin
  KeepColor(True, PdfColors.PlainRgb(Gray, Gray, Gray));
  Add(PdfBasics.FpStr(Gray) + ' g');
  if not PdfBasics.IsAuto(Alpha) then
    SetFillAlpha(Alpha);
end;

procedure TPdfPainter.SetStrokeGray(Gray, Alpha: Double);
begin
  KeepColor(False, PdfColors.PlainRgb(Gray, Gray, Gray));
  Add(PdfBasics.FpStr(Gray) + ' G');
  { reportlab sets the alpha for filling here }
  if not PdfBasics.IsAuto(Alpha) then
    SetFillAlpha(Alpha);
end;

procedure TPdfPainter.SetFillAlpha(A: Double);
begin
  if not ((A >= 0) and (A <= 1)) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('setFillAlpha invalid value ' +
      PyNumber(A));
  PutFillAlpha(A);
end;

procedure TPdfPainter.SetStrokeAlpha(A: Double);
begin
  if not ((A >= 0) and (A <= 1)) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('setStrokeAlpha invalid value ' +
      PyNumber(A));
  PutStrokeAlpha(A);
end;

procedure TPdfPainter.SetFillOverprint(V: Boolean);
begin
  PutState('op', Ord(V));
end;

procedure TPdfPainter.SetStrokeOverprint(V: Boolean);
begin
  PutState('OP', Ord(V));
end;

procedure TPdfPainter.SetOverprintMask(V: Boolean);
begin
  PutState('OPM', Ord(V));
end;

{ ---- TPdfText ---- }

constructor TPdfText.Create(ACanvas: TPdfCanvas; X, Y: Double);
begin
  inherited Create;
  FCode := TStringList.Create;
  FCode.Add('BT');
  FCanvas := ACanvas;
  FEnforce := ACanvas.FEnforce;
  FFontName := ACanvas.FontName;
  FFontSize := ACanvas.FontSize;
  FLeading := ACanvas.Leading;
  FSubset := -1;
  SetTextOrigin(X, Y);
end;

destructor TPdfText.Destroy;
begin
  FCode.Free;
  inherited Destroy;
end;

procedure TPdfText.SpotColor(const C: TPdfColor; out Name: string);
begin
  FCanvas.SpotColor(C, Name);
end;

procedure TPdfText.PutFillAlpha(A: Double);
begin
  FCanvas.FDoc.EnsureVersion(1, 4);
  FCanvas.SetGs(Self, 'ca', PyNumber(FCanvas.FState.Gs.FillAlpha),
    PyNumber(A), PdfBasics.FpStr(A));
  FCanvas.FState.Gs.FillAlpha := A;
end;

procedure TPdfText.PutStrokeAlpha(A: Double);
begin
  { reportlab has none for a text }
end;

procedure TPdfText.PutState(const Key: string; Value: Integer);
var
  Kept: TStringList;
begin
  { the canvas does it, but writes it here }
  Kept := FCanvas.FCode;
  FCanvas.FCode := FCode;
  try
    FCanvas.PutState(Key, Value);
  finally
    FCanvas.FCode := Kept;
  end;
end;

function TPdfText.GetCode: string;
begin
  Add('ET');
  if FClipping <> 0 then
    Add(IntToStr(FRenderMode xor 4) + ' Tr');
  Result := JoinList(FCode, ' ');
end;

procedure TPdfText.SetTextOrigin(X, Y: Double);
begin
  if FCanvas.BottomUp then
    Add('1 0 0 1 ' + PdfBasics.FpStr([X, Y]) + ' Tm')
  else
    Add('1 0 0 -1 ' + PdfBasics.FpStr([X, Y]) + ' Tm');
  FX0 := X;
  FX := X;
  FY0 := Y;
  FY := Y;
end;

procedure TPdfText.SetTextTransform(A, B, C, D, E, F: Double);
begin
  if not FCanvas.BottomUp then
  begin
    C := -C;
    D := -D;
  end;
  Add(PdfBasics.FpStr([A, B, C, D, E, F]) + ' Tm');
  FX0 := E;
  FX := E;
  FY0 := F;
  FY := F;
end;

procedure TPdfText.MoveCursor(Dx, Dy: Double);
var
  Last: TDoubles;
begin
  if EndsWith(FCode[FCode.Count - 1], ' Td') then
  begin
    { two moves in a row become one }
    Last := NumbersOf(FCode[FCode.Count - 1]);
    FCode.Delete(FCode.Count - 1);
    Dx := Dx + Last[0];
    Dy := Dy - Last[1];
    FX0 := FX0 - Last[0];
    FY0 := FY0 - Last[1];
  end;
  Add(PdfBasics.FpStr([Dx, -Dy]) + ' Td');
  FX0 := FX0 + Dx;
  FY0 := FY0 + Dy;
  FX := FX0;
  FY := FY0;
end;

procedure TPdfText.SetXPos(Dx: Double);
begin
  MoveCursor(Dx, 0);
end;

procedure TPdfText.SetFontOnly(const Name: string; Size: Double);
begin
  FFontName := Name;
  FFontSize := Size;
  if PdfFonts.GetFont(Name).Dynamic then
    FSubset := -1
  else
    Add(FCanvas.Doc.InternalFontName(Name) + ' ' + PdfBasics.FpStr(Size) +
      ' Tf');
end;

procedure TPdfText.SetFont(const Name: string; Size, ALeading: Double);
begin
  FFontName := Name;
  FFontSize := Size;
  if PdfBasics.IsAuto(ALeading) then
    ALeading := Size * Double(1.2);
  FLeading := ALeading;
  if PdfFonts.GetFont(Name).Dynamic then
    FSubset := -1
  else
    Add(FCanvas.Doc.InternalFontName(Name) + ' ' + PdfBasics.FpStr(Size) +
      ' Tf ' + PdfBasics.FpStr(ALeading) + ' TL');
end;

procedure TPdfText.SetCharSpace(Space: Double);
begin
  Add(PdfBasics.FpStr(Space) + ' Tc');
end;

procedure TPdfText.SetWordSpace(Space: Double);
begin
  Add(PdfBasics.FpStr(Space) + ' Tw');
end;

procedure TPdfText.SetHorizScale(Scale: Double);
begin
  Add(PdfBasics.FpStr(Scale) + ' Tz');
end;

procedure TPdfText.SetLeading(ALeading: Double);
begin
  FLeading := ALeading;
  Add(PdfBasics.FpStr(ALeading) + ' TL');
end;

procedure TPdfText.SetTextRenderMode(Mode: Integer);
begin
  if (Mode < 0) or (Mode > 7) then
    { DOWNPORT: raise -> error code }
    raise EPyAssertionError.Create('mode must be in (0,1,2,3,4,5,6,7)');
  if Mode and 4 <> FClipping then
  begin
    Mode := Mode or 4;
    FClipping := Mode and 4;
  end;
  if FRenderMode <> Mode then
  begin
    FRenderMode := Mode;
    Add(IntToStr(Mode) + ' Tr');
  end;
end;

procedure TPdfText.SetRise(ARise: Double);
var
  V: string;
begin
  V := PdfBasics.FpStr(ARise) + ' Ts';
  if EndsWith(FCode[FCode.Count - 1], ' Ts') then
  begin
    FY := FY + FRise;
    FCode[FCode.Count - 1] := V;
  end
  else
  begin
    FRise := ARise;
    FY := FY - ARise;
    Add(V);
  end;
end;

function TPdfText.FormatText(const Text: string): string;
var
  Font: TPdfFont;
  Parts: TSubsetRuns;
  Runs: TFontRuns;
  Now_: TStandardFont;
  I: Integer;
  Tail: string;

  procedure Put(const S: string);
  begin
    if Result <> '' then
      Result := Result + ' ';
    Result := Result + S;
  end;

begin
  Result := '';
  Font := PdfFonts.GetFont(FFontName);
  Tail := ' ' + PdfBasics.FpStr(FFontSize) + ' Tf ' +
    PdfBasics.FpStr(FLeading) + ' TL';
  if Font.Dynamic then
  begin
    Parts := TTrueTypeFont(Font).SplitString(Text, FCanvas.Doc);
    for I := 0 to High(Parts) do
    begin
      if Parts[I].Subset <> FSubset then
      begin
        Put(TTrueTypeFont(Font).SubsetName(Parts[I].Subset,
          FCanvas.Doc) + Tail);
        FSubset := Parts[I].Subset;
      end;
      Put('(' + PdfBasics.EscapePdf(Parts[I].Codes) + ') Tj');
    end;
    Exit;
  end;
  Now_ := TStandardFont(Font);
  Runs := Now_.Runs(Text);
  for I := 0 to High(Runs) do
  begin
    if Runs[I].Font <> Now_ then
    begin
      Now_ := Runs[I].Font;
      Put(FCanvas.Doc.InternalFontName(Now_.Name) + Tail);
    end;
    Put('(' + PdfBasics.EscapePdf(Runs[I].Codes) + ') Tj');
  end;
  if Now_ <> Font then
    Put(FCanvas.Doc.InternalFontName(FFontName) + Tail);
end;

procedure TPdfText.TextOut(const Text: string);
begin
  FX := FX + PdfFonts.StringWidth(Text, FFontName, FFontSize);
  Add(FormatText(Text));
end;

procedure TPdfText.TextRaw(const Text: string; NewLine: Boolean);
begin
  if NewLine then
    Add(FormatText(Text) + ' T*')
  else
    Add(FormatText(Text));
end;

procedure TPdfText.TextLine(const Text: string);
begin
  FX := FX0;
  if FCanvas.BottomUp then
    FY := FY - FLeading
  else
    FY := FY + FLeading;
  FY0 := FY;
  Add(FormatText(Text) + ' T*');
end;

procedure TPdfText.TextLines(const Text: string; Trim: Boolean);
var
  Parts: TStringArray;
  I: Integer;
begin
  Parts := PyStr.Split(PyStr.Strip(Text), #10);
  for I := 0 to High(Parts) do
    if Trim then
      TextLine(PyStr.Strip(Parts[I]))
    else
      TextLine(Parts[I]);
end;

procedure TPdfText.TextLines(const Lines: array of string);
var
  I: Integer;
begin
  for I := 0 to High(Lines) do
    TextLine(Lines[I]);
end;

procedure TPdfText.AddCode(const S: string);
begin
  Add(S);
end;

function TPdfText.HasText: Boolean;
begin
  Result := (FCode.Count <> 1) or (FCode[0] <> 'BT');
end;

{ ---- TPdfCanvas: the insides ---- }

constructor TPdfCanvas.Create(const AFileName: string);
begin
  Create(AFileName, DefaultCanvasOptions);
end;

constructor TPdfCanvas.Create(const AFileName: string;
  const APageSize: TPageSize);
var
  Options: TCanvasOptions;
begin
  Options := DefaultCanvasOptions;
  Options.PageSize := APageSize;
  Create(AFileName, Options);
end;

constructor TPdfCanvas.Create(const AFileName: string;
  const Options: TCanvasOptions);
begin
  inherited Create;
  FFileName := AFileName;
  FOptions := Options;
  if PdfBasics.IsAuto(FOptions.InitialLeading) then
    FOptions.InitialLeading := FOptions.InitialFontSize * Double(1.2);
  FEnforce := Options.EnforceColorSpace;
  FLists := TList.Create;
  FDoc := TPdfDocument.Create(Options.Compression, Options.Invariant,
    Options.Lang);
  FPageSize := Options.PageSize;
  FPageNumber := 1;
  FDuration := PDF_AUTO;
  NewParts;
  InitState;
  MakePreamble;
end;

destructor TPdfCanvas.Destroy;
var
  I: Integer;
begin
  if FLists <> nil then
    for I := 0 to FLists.Count - 1 do
      TObject(FLists[I]).Free;
  FLists.Free;
  FDoc.Free;
  inherited Destroy;
end;

function TPdfCanvas.NewList: TStringList;
begin
  Result := TStringList.Create;
  Result.CaseSensitive := True;
  FLists.Add(Result);
end;

{ _restartAccumulators without a waiting page }
procedure TPdfCanvas.NewParts;
begin
  FParts.Code := NewList;
  FCode := FParts.Code;
  FParts.Forms := nil;
  FParts.Annots := TPdfArray.Create(FDoc);
  FParts.Colors := TPdfDict.Create(FDoc);
  FParts.Shadings := TPdfDict.Create(FDoc);
  FParts.HasForm := False;
end;

procedure TPdfCanvas.FreeParts;
begin
  FLists.Remove(FParts.Code);
  FreeAndNil(FParts.Code);
  FCode := nil;
end;

procedure TPdfCanvas.InitState;
begin
  FState.FontName := FOptions.InitialFontName;
  FState.FontSize := FOptions.InitialFontSize;
  FState.Leading := FOptions.InitialLeading;
  FState.Matrix := IDENTITY;
  FState.FillMode := fmEvenOdd;
  FState.FillColor := PdfColors.PlainRgb(0, 0, 0);
  FState.StrokeColor := FState.FillColor;
  FState.LineWidth := 1;
  FState.Gs.FillAlpha := 1;
  FState.Gs.StrokeAlpha := 1;
  FState.Gs.FillOverprint := False;
  FState.Gs.StrokeOverprint := False;
  FState.Gs.OverprintMask := 0;
  FState.Gs.BlendMode := 'Normal';
  FState.GsNames := NewList;
end;

procedure TPdfCanvas.PushState;
begin
  SetLength(FStates, Length(FStates) + 1);
  FStates[High(FStates)] := FState;
end;

procedure TPdfCanvas.PopState;
begin
  if Length(FStates) = 0 then
    { DOWNPORT: raise -> error code }
    raise EPyIndexError.Create('pop from empty list');
  FState := FStates[High(FStates)];
  SetLength(FStates, High(FStates));
end;

procedure TPdfCanvas.MakePreamble;
begin
  if FOptions.BottomUp then
    FPreamble := '1 0 0 1 0 0 cm'
  else
    FPreamble := '1 0 0 -1 0 ' + PdfBasics.FpStr(FPageSize.Height) +
      ' cm';
  { the place where colours to begin with would be }
  FPreamble := FPreamble + ' ';
  if not PdfFonts.GetFont(FState.FontName).Dynamic then
    FPreamble := FPreamble + ' BT ' +
      FDoc.InternalFontName(FState.FontName) + ' 12 Tf 14.4 TL ET';
end;

function TPdfCanvas.GetCompression: Boolean;
begin
  Result := FDoc.Compression;
end;

procedure TPdfCanvas.SetCompression(V: Boolean);
begin
  FDoc.Compression := V;
end;

procedure TPdfCanvas.SpotColor(const C: TPdfColor; out Name: string);
var
  Ink: string;
begin
  FDoc.AddColor(C, Name, Ink);
  if not FParts.Colors.Has(Ink) then
    FParts.Colors.Put(Ink, FDoc.Ref(Name));
end;

{ ExtGState.set: values that differ from the present ones get a name }
procedure TPdfCanvas.SetGs(Painter: TPdfPainter; const Key, OldValue,
  NewValue, Text: string);
var
  I: Integer;
  Item: string;
begin
  if OldValue = NewValue then
    Exit;
  Item := Key + '=' + NewValue + #9 + Text;
  I := FState.GsNames.IndexOf(Item);
  if I < 0 then
    I := FState.GsNames.Add(Item);
  Painter.Add('/gRLs' + IntToStr(I) + ' gs');
end;

function TPdfCanvas.GsDict: TPdfDict;
var
  I, P: Integer;
  S: string;
  D: TPdfDict;
begin
  Result := nil;
  if FState.GsNames.Count = 0 then
    Exit;
  Result := TPdfDict.Create(FDoc);
  for I := 0 to FState.GsNames.Count - 1 do
  begin
    S := FState.GsNames[I];
    P := Pos('=', S);
    D := TPdfDict.Create(FDoc);
    D.Put(System.Copy(S, 1, P - 1), System.Copy(S, Pos(#9, S) + 1,
      MaxInt));
    Result.Put('gRLs' + IntToStr(I), D);
  end;
end;

procedure TPdfCanvas.PutFillAlpha(A: Double);
begin
  FDoc.EnsureVersion(1, 4);
  SetGs(Self, 'ca', PyNumber(FState.Gs.FillAlpha), PyNumber(A),
    PdfBasics.FpStr(A));
  FState.Gs.FillAlpha := A;
end;

procedure TPdfCanvas.PutStrokeAlpha(A: Double);
begin
  FDoc.EnsureVersion(1, 4);
  SetGs(Self, 'CA', PyNumber(FState.Gs.StrokeAlpha), PyNumber(A),
    PdfBasics.FpStr(A));
  FState.Gs.StrokeAlpha := A;
end;

procedure TPdfCanvas.PutState(const Key: string; Value: Integer);
const
  BOOLS: array[Boolean] of string = ('false', 'true');
var
  Old: string;
begin
  if Key = 'OPM' then
  begin
    SetGs(Self, Key, IntToStr(FState.Gs.OverprintMask), IntToStr(Value),
      IntToStr(Value));
    FState.Gs.OverprintMask := Value;
  end
  else if Key = 'OP' then
  begin
    SetGs(Self, Key, BOOLS[FState.Gs.StrokeOverprint], BOOLS[Value <> 0],
      BOOLS[Value <> 0]);
    FState.Gs.StrokeOverprint := Value <> 0;
  end
  else
  begin
    { OP alone would set both, so op is always written after it }
    Old := BOOLS[FState.Gs.FillOverprint];
    if FState.Gs.StrokeOverprint then
      Old := '';
    SetGs(Self, Key, Old, BOOLS[Value <> 0], BOOLS[Value <> 0]);
    FState.Gs.FillOverprint := Value <> 0;
  end;
end;

procedure TPdfCanvas.KeepColor(Fill: Boolean; const C: TPdfColor);
begin
  if Fill then
    FState.FillColor := C
  else
    FState.StrokeColor := C;
end;

procedure TPdfCanvas.SetBlendMode(const Mode: string);
const
  MODES = ' Normal Multiply Screen Overlay Darken Lighten ColorDodge ' +
    'ColorBurn HardLight SoftLight Difference Exclusion Hue Saturation ' +
    'Color Luminosity ';
begin
  if Pos(' ' + Mode + ' ', MODES) = 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('ExtGstate[''BM''] = ''' + Mode +
      ''' not in allowed values' + TrimRight(MODES));
  SetGs(Self, 'BM', FState.Gs.BlendMode, Mode, '/' + Mode);
  FState.Gs.BlendMode := Mode;
end;

function TPdfCanvas.FormsDict: TPdfDict;
var
  I: Integer;
  Name: string;
begin
  Result := nil;
  if Length(FParts.Forms) = 0 then
    Exit;
  Result := TPdfDict.Create(FDoc);
  for I := 0 to High(FParts.Forms) do
  begin
    Name := FDoc.XObjectName(FParts.Forms[I]);
    Result.Put(Name, FDoc.Ref(Name));
  end;
end;

{ ---- pages ---- }

function TPdfCanvas.CmShift: Double;
var
  Bleed: Double;
begin
  Result := 0;
  if not FOptions.HasCropMarks then
    Exit;
  Bleed := Max(Double(0), FOptions.CropMarks.BleedWidth);
  Result := Max(Double(0), FOptions.CropMarks.BorderWidth) - Bleed;
end;

{ the page moves into a larger one with marks around it }
procedure TPdfCanvas.DrawCropMarks(var Width, Height: Double);
var
  M: TCropMarks;
  Bw, Ml, Mg, Bleed: Double;
  Marks, Head: TStringList;
  I, At: Integer;
begin
  M := FOptions.CropMarks;
  Bw := Max(Double(0), M.BorderWidth);
  if Bw = 0 then
    Exit;
  Ml := Min(Bw, Max(Double(0), M.MarkLength));
  Mg := 2 * Bw - Ml;
  Marks := NewList;
  Head := NewList;
  At := FCode.Count;
  if (Ml > 0) and (M.MarkColor.Kind <> ckNone) then
  begin
    SaveState;
    SetStrokeColor(M.MarkColor);
    SetLineWidth(M.MarkWidth);
    Lines([Bw, 0, Bw, Ml,
      Width + Bw, 0, Width + Bw, Ml,
      Bw, Height + Mg, Bw, Height + 2 * Bw,
      Width + Bw, Height + Mg, Width + Bw, Height + 2 * Bw,
      0, Bw, Ml, Bw,
      Width + Mg, Bw, Width + 2 * Bw, Bw,
      0, Height + Bw, Ml, Height + Bw,
      Width + Mg, Height + Bw, Width + 2 * Bw, Height + Bw]);
    RestoreState;
    if M.MarkLast then
      while FCode.Count > At do
      begin
        Marks.Add(FCode[At]);
        FCode.Delete(At);
      end;
  end;
  Bleed := Max(Double(0), M.BleedWidth);
  SaveState;
  Translate(Bw - Bleed, Bw - Bleed);
  if Bleed > 0 then
    Scale(1 + 2 * Bleed / Width, 1 + 2 * Bleed / Height);
  { these go to the beginning of the page }
  while FCode.Count > At do
  begin
    Head.Add(FCode[At]);
    FCode.Delete(At);
  end;
  for I := Head.Count - 1 downto 0 do
    FCode.Insert(0, Head[I]);
  RestoreState;
  for I := 0 to Marks.Count - 1 do
    Add(Marks[I]);
  Width := 2 * Bw + Width;
  Height := 2 * Bw + Height;
end;

procedure TPdfCanvas.ShowPage;
const
  BOX_NAMES: array[0..3] of string = ('CropBox', 'ArtBox', 'BleedBox',
    'TrimBox');
var
  Page: TPdfPage;
  Width, Height: Double;
  I, N: Integer;
  All: TStringArray;

  procedure Put(const S: string);
  begin
    All[N] := S;
    Inc(N);
  end;

begin
  Width := FPageSize.Width;
  Height := FPageSize.Height;
  if FOptions.HasCropMarks then
    DrawCropMarks(Width, Height);
  Add(' ');
  Page := TPdfPage.Create(FDoc);
  Page.Width := Width;
  Page.Height := Height;
  Page.Entries.Put('Rotate', IntToStr(FRotation));
  Page.HasImages := True;
  if FTransition = nil then
    FTransition := TPdfDict.Create(FDoc);
  Page.Entries.Put('Trans', FTransition);
  Page.Compression := PageCompression;
  for I := 0 to 3 do
    if Length(FBoxes[I]) > 0 then
      Page.Entries.Put(BOX_NAMES[I], TPdfArray.Create(FDoc, FBoxes[I]));
  if not PdfBasics.IsAuto(FDuration) then
    Page.Entries.Put('Dur', FDuration);
  All := nil;
  SetLength(All, Length(FBefore) + 1 + FCode.Count + Length(FAfter));
  N := 0;
  for I := 0 to High(FBefore) do
    Put(FBefore[I]);
  Put(FPreamble);
  for I := 0 to FCode.Count - 1 do
    Put(FCode[I]);
  for I := 0 to High(FAfter) do
    Put(FAfter[I]);
  Page.SetStream(All);
  Page.ColorSpace := FParts.Colors;
  Page.ExtGState := GsDict;
  Page.XObjects := FormsDict;
  Page.Shading := FParts.Shadings;
  Page.Annots := FParts.Annots;
  FDoc.AddPage(Page);
  if Assigned(FOnPage) then
    FOnPage(FPageNumber);
  Inc(FPageNumber);
  FreeParts;
  NewParts;
  FBefore := nil;
  FAfter := nil;
  InitState;
  FStates := nil;
end;

procedure TPdfCanvas.Save;
begin
  if FCode.Count > 0 then
    ShowPage;
  FDoc.SaveToFile(FFileName);
end;

procedure TPdfCanvas.SaveToStream(Stream: TStream);
begin
  if FCode.Count > 0 then
    ShowPage;
  FDoc.SaveToStream(Stream);
end;

function TPdfCanvas.GetPdfData: string;
begin
  if FCode.Count > 0 then
    ShowPage;
  Result := FDoc.GetPdfData;
end;

procedure TPdfCanvas.SetPageSize(const Size: TPageSize);
begin
  FPageSize := Size;
  MakePreamble;
end;

procedure TPdfCanvas.SetPageSize(Width, Height: Double);
begin
  SetPageSize(PdfPageSizes.PageSize(Width, Height));
end;

procedure TPdfCanvas.SetPageRotation(Degrees: Integer);
begin
  if Degrees mod 90 <> 0 then
    { DOWNPORT: raise -> error code }
    raise EPyAssertionError.Create(
      'Rotation must be a multiple of 90 degrees');
  FRotation := Degrees;
end;

procedure TPdfCanvas.SetBox(const Name: string;
  const Box: array of Double);
const
  NAMES: array[0..3] of string = ('crop', 'art', 'bleed', 'trim');
var
  I: Integer;
begin
  for I := 0 to 3 do
    if (LowerCase(Name) = NAMES[I]) or
      (LowerCase(Name) = NAMES[I] + 'box') then
    begin
      FBoxes[I] := PdfBasics.Doubles(Box);
      Exit;
    end;
  { DOWNPORT: raise -> error code }
  raise EPyValueError.Create('unknown box name: ''' + LowerCase(Name) +
    '''');
end;

procedure TPdfCanvas.SetPageTransition(const Effect: string;
  Duration, Direction: Integer; const Dimension, Motion: string);
var
  Needs: string;
begin
  FTransition := TPdfDict.Create(FDoc);
  if Effect = '' then
    Exit;
  if (Direction <> 0) and (Direction <> 90) and (Direction <> 180) and
    (Direction <> 270) then
    { DOWNPORT: raise -> error code }
    raise EPdfError.Create(' directions allowed are 0,90,180,270');
  if (Dimension <> 'H') and (Dimension <> 'V') then
    { DOWNPORT: raise -> error code }
    raise EPdfError.Create('dimension values allowed are H and V');
  if (Motion <> 'I') and (Motion <> 'O') then
    { DOWNPORT: raise -> error code }
    raise EPdfError.Create('motion values allowed are I and O');
  { which of the arguments the effect uses }
  if Effect = 'Split' then
    Needs := 'Di M'
  else if Effect = 'Blinds' then
    Needs := 'Dm'
  else if Effect = 'Box' then
    Needs := 'M'
  else if (Effect = 'Wipe') or (Effect = 'Glitter') then
    Needs := 'Di'
  else if Effect = 'Dissolve' then
    Needs := ''
  else
    { DOWNPORT: raise -> error code }
    raise EPdfError.Create('Unknown Effect Name "' + Effect + '"');
  FTransition.Put('Type', '/Trans');
  FTransition.Put('D', IntToStr(Duration));
  FTransition.Put('S', '/' + Effect);
  if Pos('Di', Needs) > 0 then
    FTransition.Put('Di', '/' + IntToStr(Direction));
  if Pos('Dm', Needs) > 0 then
    FTransition.Put('Dm', '/' + Dimension);
  if Pos('M', Needs) > 0 then
    FTransition.Put('M', '/' + Motion);
end;

procedure TPdfCanvas.SetPageDuration(Seconds: Double);
begin
  FDuration := Seconds;
end;

function TPdfCanvas.GetPageNumber: Integer;
begin
  Result := FPageNumber;
end;

function TPdfCanvas.CurrentPageContent: string;
begin
  Result := JoinList(FCode, #10);
end;

function TPdfCanvas.PageIsEmpty: Boolean;
begin
  Result := FCode.Count = 0;
end;

{ ---- about the document ---- }

procedure TPdfCanvas.SetTitle(const S: string);
begin
  FDoc.Info.Title := S;
end;

procedure TPdfCanvas.SetAuthor(const S: string);
begin
  FDoc.Info.Author := S;
end;

procedure TPdfCanvas.SetSubject(const S: string);
begin
  FDoc.Info.Subject := S;
end;

procedure TPdfCanvas.SetCreator(const S: string);
begin
  FDoc.Info.Creator := S;
end;

procedure TPdfCanvas.SetProducer(const S: string);
begin
  FDoc.Info.Producer := S;
end;

procedure TPdfCanvas.SetKeywords(const S: string);
begin
  FDoc.Info.Keywords := S;
end;

procedure TPdfCanvas.SetKeywords(const Words: array of string);
begin
  FDoc.Info.Keywords := PyStr.Join(', ', Words);
end;

procedure TPdfCanvas.SetDateFormatter(F: TPdfDateFormatter);
begin
  FDoc.Info.DateFormatter := F;
end;

procedure TPdfCanvas.SetViewerPreference(const Name, Value: string);
var
  D: TPdfObject;
begin
  D := FDoc.Catalog.Entries['ViewerPreferences'];
  if D = nil then
  begin
    D := TViewerPreferences.Create(FDoc);
    FDoc.Catalog.Entries.Put('ViewerPreferences', D);
  end;
  TPdfDict(D).Put(Name, Value);
end;

procedure TPdfCanvas.SetCatalogEntry(const Name: string;
  Value: TPdfObject);
begin
  FDoc.Catalog.Entries.Put(Name, Value);
end;

type
  { PDFPageLabels: pages and their labels, by page }
  TPageLabels = class(TPdfObject)
  private
    FPages: TIntArray;
    FLabels: array of TPdfDict;
  public
    procedure Add(Page: Integer; ALabel: TPdfDict);
    function Format: string; override;
  end;

procedure TPageLabels.Add(Page: Integer; ALabel: TPdfDict);
var
  I: Integer;
begin
  I := Length(FPages);
  SetLength(FPages, I + 1);
  SetLength(FLabels, I + 1);
  while (I > 0) and (FPages[I - 1] > Page) do
  begin
    FPages[I] := FPages[I - 1];
    FLabels[I] := FLabels[I - 1];
    Dec(I);
  end;
  FPages[I] := Page;
  FLabels[I] := ALabel;
end;

function TPageLabels.Format: string;
var
  A: TPdfArray;
  D: TPdfDict;
  I: Integer;
begin
  A := TPdfArray.Create(Doc);
  for I := 0 to High(FPages) do
  begin
    A.Add(IntToStr(FPages[I]));
    A.Add(FLabels[I]);
  end;
  D := TPdfDict.Create(Doc);
  D.Put('Nums', A);
  Result := D.Format;
end;

procedure TPdfCanvas.AddPageLabel(PageNumber: Integer;
  const Style: string; Start: Integer; const Prefix: string);
const
  STYLES: array[0..4, 0..1] of string = (('ARABIC', 'D'),
    ('ROMAN_UPPER', 'R'), ('ROMAN_LOWER', 'r'), ('LETTERS_UPPER', 'A'),
    ('LETTERS_LOWER', 'a'));
var
  Labels: TPdfObject;
  D: TPdfDict;
  S: string;
  I: Integer;
begin
  Labels := FDoc.Catalog.Entries['PageLabels'];
  if Labels = nil then
  begin
    Labels := TPageLabels.Create(FDoc);
    FDoc.Catalog.Entries.Put('PageLabels', Labels);
  end;
  D := TPdfDict.Create(FDoc);
  D.RefOnly := True;
  if Style <> '' then
  begin
    S := Style;
    for I := 0 to High(STYLES) do
      if UpperCase(Style) = STYLES[I, 0] then
        S := STYLES[I, 1];
    D.PutName('S', S);
  end;
  if Start <> 0 then
    D.Put('St', IntToStr(Start));
  if Prefix <> '' then
    D.Put('P', TPdfString.Create(FDoc, Prefix));
  TPageLabels(Labels).Add(PageNumber, D);
end;

procedure TPdfCanvas.ShowOutline;
begin
  FDoc.Catalog.ShowOutline;
end;

procedure TPdfCanvas.ShowFullScreen;
begin
  FDoc.Catalog.ShowFullScreen;
end;

{ ---- where things are drawn ---- }

procedure TPdfCanvas.SaveState;
begin
  PushState;
  Add('q');
end;

procedure TPdfCanvas.RestoreState;
begin
  Add('Q');
  PopState;
end;

procedure Multiply(const M: array of Double; A, B, C, D, E, F: Double;
  out R: TPdfMatrix);
begin
  R[0] := M[0] * A + M[2] * B;
  R[1] := M[1] * A + M[3] * B;
  R[2] := M[0] * C + M[2] * D;
  R[3] := M[1] * C + M[3] * D;
  R[4] := M[0] * E + M[2] * F + M[4];
  R[5] := M[1] * E + M[3] * F + M[5];
end;

procedure TPdfCanvas.Transform(A, B, C, D, E, F: Double);
var
  M: TPdfMatrix;
begin
  Multiply(FState.Matrix, A, B, C, D, E, F, M);
  FState.Matrix := M;
  if (FCode.Count > 0) and EndsWith(FCode[FCode.Count - 1], ' cm') then
  begin
    { two in a row become one }
    Multiply(NumbersOf(FCode[FCode.Count - 1]), A, B, C, D, E, F, M);
    FCode[FCode.Count - 1] := PdfBasics.FpStr(M) + ' cm';
  end
  else
    Add(PdfBasics.FpStr([A, B, C, D, E, F]) + ' cm');
end;

procedure TPdfCanvas.Translate(Dx, Dy: Double);
begin
  Transform(1, 0, 0, 1, Dx, Dy);
end;

procedure TPdfCanvas.Scale(X, Y: Double);
begin
  Transform(X, 0, 0, Y, 0, 0);
end;

procedure TPdfCanvas.Rotate(Angle: Double);
var
  C, S: Double;
begin
  C := Cos(Angle * Pi / 180);
  S := Sin(Angle * Pi / 180);
  Transform(C, S, -S, C, 0, 0);
end;

procedure TPdfCanvas.Skew(Alpha, Beta: Double);
begin
  Transform(1, Tan(Alpha * Pi / 180), Tan(Beta * Pi / 180), 1, 0, 0);
end;

procedure TPdfCanvas.ResetTransforms;
var
  M: TPdfMatrix;
  Det: Double;
begin
  M := FState.Matrix;
  Det := M[0] * M[3] - M[2] * M[1];
  Transform(M[3] / Det, -M[1] / Det, -M[2] / Det, M[0] / Det,
    (M[2] * M[5] - M[3] * M[4]) / Det, (M[4] * M[1] - M[5] * M[0]) / Det);
end;

procedure TPdfCanvas.AbsolutePosition(X, Y: Double; out Px, Py: Double);
begin
  Px := FState.Matrix[0] * X + FState.Matrix[2] * Y + FState.Matrix[4];
  Py := FState.Matrix[1] * X + FState.Matrix[3] * Y + FState.Matrix[5];
end;

procedure TPdfCanvas.SetNamedCallback(const Name: string;
  Proc: TNamedCallback);
var
  I: Integer;
begin
  for I := 0 to High(FCallbacks) do
    if FCallbacks[I].Name = Name then
    begin
      FCallbacks[I].Proc := Proc;
      Exit;
    end;
  SetLength(FCallbacks, Length(FCallbacks) + 1);
  FCallbacks[High(FCallbacks)].Name := Name;
  FCallbacks[High(FCallbacks)].Proc := Proc;
end;

procedure TPdfCanvas.CallNamed(const Kind, Name, ALabel: string;
  X, Y: Double);
var
  I: Integer;
begin
  for I := High(FCallbacks) downto 0 do
    if FCallbacks[I].Name = Name then
    begin
      FCallbacks[I].Proc(Self, Kind, Name, ALabel, X, Y);
      Exit;
    end;
  { DOWNPORT: raise -> error code }
  raise EPyAttributeError.Create('Missing ' + Kind +
    ' callback attribute ''' + Name + '''');
end;

{ ---- lines and shapes ---- }

procedure TPdfCanvas.Line(X1, Y1, X2, Y2: Double);
begin
  Add('n ' + PdfBasics.FpStr([X1, Y1]) + ' m ' +
    PdfBasics.FpStr([X2, Y2]) + ' l S');
end;

procedure TPdfCanvas.Lines(const L: array of Double);
var
  I: Integer;
begin
  Add('n');
  for I := 0 to Length(L) div 4 - 1 do
    Add(PdfBasics.FpStr([L[4 * I], L[4 * I + 1]]) + ' m ' +
      PdfBasics.FpStr([L[4 * I + 2], L[4 * I + 3]]) + ' l');
  Add('S');
end;

procedure TPdfCanvas.Grid(const Xs, Ys: array of Double);
var
  L: TDoubles;
  I, N: Integer;

  procedure Put(X1, Y1, X2, Y2: Double);
  begin
    L[N] := X1;
    L[N + 1] := Y1;
    L[N + 2] := X2;
    L[N + 3] := Y2;
    Inc(N, 4);
  end;

begin
  if Length(Xs) < 2 then
    { DOWNPORT: raise -> error code }
    raise EPyAssertionError.Create(
      'x coordinate list must have 2+ items');
  if Length(Ys) < 2 then
    { DOWNPORT: raise -> error code }
    raise EPyAssertionError.Create(
      'y coordinate list must have 2+ items');
  L := nil;
  SetLength(L, 4 * (Length(Xs) + Length(Ys)));
  N := 0;
  for I := 0 to High(Xs) do
    Put(Xs[I], Ys[0], Xs[I], Ys[High(Ys)]);
  for I := 0 to High(Ys) do
    Put(Xs[0], Ys[I], Xs[High(Xs)], Ys[I]);
  Lines(L);
end;

procedure TPdfCanvas.Cross(X, Y, Size, Gap: Double);
begin
  Size := Size * 0.5;
  Gap := Gap * 0.5;
  SaveState;
  Lines([X, Y - Size, X, Y - Gap, X, Y + Gap, X, Y + Size,
    X - Size, Y, X - Gap, Y, X + Gap, Y, X + Size, Y]);
  RestoreState;
end;

procedure TPdfCanvas.Bezier(X1, Y1, X2, Y2, X3, Y3, X4, Y4: Double);
begin
  Add('n ' + PdfBasics.FpStr([X1, Y1]) + ' m ' +
    PdfBasics.FpStr([X2, Y2, X3, Y3, X4, Y4]) + ' c S');
end;

procedure TPdfCanvas.StrokeAndFill(Stroke, Fill: Boolean;
  Mode: TFillMode);
begin
  Add(PATH_OPS[Stroke, Fill, Mode]);
end;

procedure TPdfCanvas.Arc(X1, Y1, X2, Y2, StartAngle, Extent: Double);
var
  P: TPdfPath;
begin
  P := TPdfPath.Create(FCode);
  try
    P.Arc(X1, Y1, X2, Y2, StartAngle, Extent);
  finally
    P.Free;
  end;
  StrokeAndFill(True, False, FState.FillMode);
end;

procedure TPdfCanvas.Rect(X, Y, Width, Height: Double;
  Stroke, Fill: Boolean);
begin
  Add('n ' + PdfBasics.FpStr([X, Y, Width, Height]) + ' re ' +
    PATH_OPS[Stroke, Fill, FState.FillMode]);
end;

procedure TPdfCanvas.Ellipse(X1, Y1, X2, Y2: Double;
  Stroke, Fill: Boolean);
var
  P: TPdfPath;
begin
  P := TPdfPath.Create(FCode);
  try
    P.Ellipse(X1, Y1, X2 - X1, Y2 - Y1);
  finally
    P.Free;
  end;
  StrokeAndFill(Stroke, Fill, FState.FillMode);
end;

procedure TPdfCanvas.Wedge(X1, Y1, X2, Y2, StartAngle, Extent: Double;
  Stroke, Fill: Boolean);
var
  P: TPdfPath;
begin
  P := TPdfPath.Create(FCode);
  try
    P.MoveTo(0.5 * (X1 + X2), 0.5 * (Y1 + Y2));
    P.ArcTo(X1, Y1, X2, Y2, StartAngle, Extent);
    P.Close;
  finally
    P.Free;
  end;
  StrokeAndFill(Stroke, Fill, FState.FillMode);
end;

procedure TPdfCanvas.Circle(X, Y, R: Double; Stroke, Fill: Boolean);
begin
  Ellipse(X - R, Y - R, X + R, Y + R, Stroke, Fill);
end;

procedure TPdfCanvas.RoundRect(X, Y, Width, Height, Radius: Double;
  Stroke, Fill: Boolean);
var
  P: TPdfPath;
begin
  P := TPdfPath.Create(FCode);
  try
    P.RoundRect(X, Y, Width, Height, Radius);
  finally
    P.Free;
  end;
  StrokeAndFill(Stroke, Fill, FState.FillMode);
end;

procedure TPdfCanvas.RoundRect(X, Y, Width, Height: Double;
  const Radii: array of Double; Stroke, Fill: Boolean);
var
  P: TPdfPath;
begin
  P := TPdfPath.Create(FCode);
  try
    P.RoundRect(X, Y, Width, Height, Radii);
  finally
    P.Free;
  end;
  StrokeAndFill(Stroke, Fill, FState.FillMode);
end;

procedure TPdfCanvas.DrawBoundary(const Color: TPdfColor; X, Y, Width,
  Height, LineWidth: Double);
begin
  if Color.Kind <> ckNone then
  begin
    SaveState;
    SetStrokeColor(Color);
    if LineWidth >= 0 then
      SetLineWidth(LineWidth);
  end;
  Rect(X, Y, Width, Height);
  if Color.Kind <> ckNone then
    RestoreState;
end;

function TPdfCanvas.BeginPath: TPdfPath;
begin
  Result := TPdfPath.Create;
end;

procedure TPdfCanvas.DrawPath(Path: TPdfPath; Stroke, Fill: Boolean);
begin
  DrawPath(Path, Stroke, Fill, FState.FillMode);
end;

procedure TPdfCanvas.DrawPath(Path: TPdfPath; Stroke, Fill: Boolean;
  Mode: TFillMode);
begin
  Add(Path.GetCode);
  StrokeAndFill(Stroke, Fill, Mode);
end;

procedure TPdfCanvas.ClipPath(Path: TPdfPath; Stroke, Fill: Boolean);
begin
  ClipPath(Path, Stroke, Fill, FState.FillMode);
end;

procedure TPdfCanvas.ClipPath(Path: TPdfPath; Stroke, Fill: Boolean;
  Mode: TFillMode);
const
  CLIP: array[TFillMode] of string = (' W* ', ' W ');
begin
  Add(Path.GetCode + CLIP[Mode] + PATH_OPS[Stroke, Fill, Mode]);
end;

procedure TPdfCanvas.SetFillMode(Mode: TFillMode);
begin
  FState.FillMode := Mode;
end;

procedure TPdfCanvas.SetLineWidth(Width: Double);
begin
  FState.LineWidth := Width;
  Add(PdfBasics.FpStr(Width) + ' w');
end;

procedure TPdfCanvas.SetLineCap(Mode: Integer);
begin
  if (Mode < 0) or (Mode > 2) then
    { DOWNPORT: raise -> error code }
    raise EPyAssertionError.Create(
      'Line caps allowed: 0=butt,1=round,2=square');
  Add(IntToStr(Mode) + ' J');
end;

procedure TPdfCanvas.SetLineJoin(Mode: Integer);
begin
  if (Mode < 0) or (Mode > 2) then
    { DOWNPORT: raise -> error code }
    raise EPyAssertionError.Create(
      'Line Joins allowed: 0=mitre, 1=round, 2=bevel');
  Add(IntToStr(Mode) + ' j');
end;

procedure TPdfCanvas.SetMiterLimit(Limit: Double);
begin
  Add(PdfBasics.FpStr(Limit) + ' M');
end;

procedure TPdfCanvas.SetDash(const Lengths: array of Double;
  Phase: Double);
var
  I: Integer;
  Sum: Double;
  Why: string;
begin
  Sum := 0;
  Why := '';
  for I := 0 to High(Lengths) do
  begin
    Sum := Sum + Lengths[I];
    if not (Lengths[I] >= 0) then
      Why := 'array & phase should be non-negative numbers';
  end;
  if not (Phase >= 0) then
    Why := 'array & phase should be non-negative numbers';
  if (Why = '') and (Length(Lengths) > 0) and (Sum <= 0) then
    Why := 'dash cycle should be larger than zero';
  if Why <> '' then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('setDash: ' + Why);
  Add('[' + PdfBasics.FpStr(Lengths) + '] ' + PyNumber(Phase) + ' d');
end;

{ ---- gradients ---- }

{ a function that goes from the one colour to the other }
function TwoColors(Doc: TPdfDocument; const C0, C1: TDoubles): TPdfDict;
begin
  Result := TPdfDict.Create(Doc);
  Result.RefOnly := True;
  Result.Put('FunctionType', '2');
  Result.Put('Domain', '[ 0 1 ]');
  Result.Put('C0', TPdfArray.Create(Doc, C0));
  Result.Put('C1', TPdfArray.Create(Doc, C1));
  Result.Put('N', '1');
end;

{ _normalizeColor }
function GradientColor(const C: TPdfColor; out Space: string): TDoubles;
begin
  case C.Kind of
    ckNone:
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('Unknown color None');
    ckRgb, ckPlainRgb:
      begin
        Space := 'DeviceRGB';
        Result := PdfBasics.Doubles([C.Red, C.Green, C.Blue]);
      end;
  else
    Space := 'DeviceCMYK';
    Result := PdfBasics.Doubles([C.Cyan * C.Density,
      C.Magenta * C.Density, C.Yellow * C.Density, C.Black * C.Density]);
  end;
end;

function TPdfCanvas.Shade(Axial: Boolean; const Coords: array of Double;
  const Colors: array of TPdfColor; const Positions: array of Double;
  Extend: Boolean): string;
var
  Space, Next: string;
  Cols: array of TDoubles;
  At: TDoubles;
  I, J, N: Integer;
  T: Double;
  Tc: TDoubles;
  F, S: TPdfDict;
  Parts, Bounds, Encode: TPdfArray;
begin
  Space := '';
  Cols := nil;
  SetLength(Cols, Length(Colors));
  for I := 0 to High(Colors) do
  begin
    Cols[I] := GradientColor(Colors[I], Next);
    if (Space <> '') and (Next <> Space) then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('Mismatch in color spaces: ' + Space +
        ' and ' + Next);
    Space := Next;
  end;
  if (Length(Positions) > 0) and
    (Length(Positions) <> Length(Colors)) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(
      'need to have the same number of colors and positions');
  if Length(Colors) = 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('no colors for the gradient');
  N := Length(Colors);
  if N = 1 then
    F := TwoColors(FDoc, Cols[0], Cols[0])
  else if (N = 2) and ((Length(Positions) = 0) or
    ((Positions[0] = 0) and (Positions[1] = 1))) then
    F := TwoColors(FDoc, Cols[0], Cols[1])
  else
  begin
    At := nil;
    SetLength(At, N);
    if Length(Positions) = 0 then
      for I := 0 to N - 1 do
        At[I] := I / (N - 1)
    else
    begin
      for I := 0 to N - 1 do
        At[I] := Positions[I];
      for I := 1 to N - 1 do
      begin
        T := At[I];
        Tc := Cols[I];
        J := I;
        while (J > 0) and (At[J - 1] > T) do
        begin
          At[J] := At[J - 1];
          Cols[J] := Cols[J - 1];
          Dec(J);
        end;
        At[J] := T;
        Cols[J] := Tc;
      end;
      if At[0] <> 0 then
      begin
        SetLength(At, N + 1);
        SetLength(Cols, N + 1);
        for I := N downto 1 do
        begin
          At[I] := At[I - 1];
          Cols[I] := Cols[I - 1];
        end;
        At[0] := 0;
        Inc(N);
      end;
      if At[N - 1] <> 1 then
      begin
        SetLength(At, N + 1);
        SetLength(Cols, N + 1);
        At[N] := 1;
        Cols[N] := Cols[N - 1];
        Inc(N);
      end;
    end;
    Parts := TPdfArray.Create(FDoc);
    Bounds := TPdfArray.Create(FDoc);
    Encode := TPdfArray.Create(FDoc);
    for I := 1 to N - 1 do
    begin
      Parts.Add(TwoColors(FDoc, Cols[I - 1], Cols[I]));
      Encode.Add('0');
      Encode.Add('1');
      if I < N - 1 then
        Bounds.Add(At[I]);
    end;
    F := TPdfDict.Create(FDoc);
    F.RefOnly := True;
    F.Put('FunctionType', '3');
    F.Put('Functions', Parts);
    F.Put('Bounds', Bounds);
    F.Put('Encode', Encode);
    F.Put('Domain', '[0.0 1.0]');
  end;
  S := TPdfDict.Create(FDoc);
  if Axial then
    S.Put('ShadingType', '2')
  else
    S.Put('ShadingType', '3');
  S.Put('ColorSpace', '/' + Space);
  S.Put('Coords', TPdfArray.Create(FDoc, Coords));
  S.Put('Function', F);
  if Extend then
    S.Put('Extend', '[true true]')
  else
    S.Put('Extend', '[false false]');
  Result := FDoc.AddShading(S);
  FParts.Shadings.Put(Result, FDoc.Ref(Result));
  Add('/' + Result + ' sh');
end;

procedure TPdfCanvas.LinearGradient(X0, Y0, X1, Y1: Double;
  const Colors: array of TPdfColor; const Positions: array of Double;
  Extend: Boolean);
begin
  Shade(True, [X0, Y0, X1, Y1], Colors, Positions, Extend);
end;

procedure TPdfCanvas.RadialGradient(X, Y, Radius: Double;
  const Colors: array of TPdfColor; const Positions: array of Double;
  Extend: Boolean);
begin
  Shade(False, [X, Y, 0, X, Y, Radius], Colors, Positions, Extend);
end;

{ ---- texts ---- }

procedure TPdfCanvas.SetFont(const Name: string; Size, Leading: Double);
begin
  FState.FontName := Name;
  FState.FontSize := Size;
  if PdfBasics.IsAuto(Leading) then
    Leading := Size * Double(1.2);
  FState.Leading := Leading;
  if not PdfFonts.GetFont(Name).Dynamic then
    Add('BT ' + FDoc.InternalFontName(Name) + ' ' +
      PdfBasics.FpStr(Size) + ' Tf ' + PdfBasics.FpStr(Leading) +
      ' TL ET');
end;

procedure TPdfCanvas.SetFontSize(Size, Leading: Double);
begin
  if PdfBasics.IsAuto(Size) then
    Size := FState.FontSize;
  if PdfBasics.IsAuto(Leading) then
    Leading := FState.Leading;
  SetFont(FState.FontName, Size, Leading);
end;

procedure TPdfCanvas.Text1(X, Y: Double; const Text: string;
  Mode: Integer; CharSpace, WordSpace: Double);
var
  T: TPdfText;
begin
  T := BeginText(X, Y);
  try
    if Mode >= 0 then
      T.SetTextRenderMode(Mode);
    if CharSpace <> 0 then
      T.SetCharSpace(CharSpace);
    if WordSpace <> 0 then
      T.SetWordSpace(WordSpace);
    T.TextLine(Text);
    if CharSpace <> 0 then
      T.SetCharSpace(0);
    if WordSpace <> 0 then
      T.SetWordSpace(0);
    if Mode >= 0 then
      T.SetTextRenderMode(0);
    DrawText(T);
  finally
    T.Free;
  end;
end;

function TPdfCanvas.SpacedWidth(const Text: string; CharSpace,
  WordSpace: Double): Double;
var
  Cps: TIntArray;
  I, Blanks: Integer;
begin
  Result := PdfFonts.StringWidth(Text, FState.FontName, FState.FontSize);
  if (CharSpace = 0) and (WordSpace = 0) then
    Exit;
  Cps := PyStr.CodePoints(Text);
  if CharSpace <> 0 then
    Result := Result + High(Cps) * CharSpace;
  if WordSpace <> 0 then
  begin
    Blanks := 0;
    for I := 0 to High(Cps) do
      if (Cps[I] = 32) or (Cps[I] = $A0) then
        Inc(Blanks);
    Result := Result + (Blanks - 1) * WordSpace;
  end;
end;

procedure TPdfCanvas.DrawString(X, Y: Double; const Text: string;
  Mode: Integer; CharSpace, WordSpace: Double);
begin
  Text1(X, Y, Text, Mode, CharSpace, WordSpace);
end;

procedure TPdfCanvas.DrawRightString(X, Y: Double; const Text: string;
  Mode: Integer; CharSpace, WordSpace: Double);
begin
  Text1(X - SpacedWidth(Text, CharSpace, WordSpace), Y, Text, Mode,
    CharSpace, WordSpace);
end;

procedure TPdfCanvas.DrawCentredString(X, Y: Double; const Text: string;
  Mode: Integer; CharSpace, WordSpace: Double);
begin
  Text1(X - 0.5 * SpacedWidth(Text, CharSpace, WordSpace), Y, Text, Mode,
    CharSpace, WordSpace);
end;

procedure TPdfCanvas.DrawAlignedString(X, Y: Double; const Text: string;
  const Pivot: string; Mode: Integer; CharSpace, WordSpace: Double);
var
  P, I: Integer;
  At: Double;
  Left, Right: string;
  HasDigit: Boolean;
begin
  At := X - 0.5 * StringWidth(Pivot);
  P := Pos(Pivot, Text);
  Left := Text;
  Right := '';
  if P > 0 then
  begin
    Left := System.Copy(Text, 1, P - 1);
    Right := System.Copy(Text, P, MaxInt);
  end
  else
  begin
    { what is behind the last digit hangs over, such as ) or % }
    HasDigit := False;
    for I := 1 to Length(Text) do
      HasDigit := HasDigit or (Text[I] in ['0'..'9']);
    if HasDigit then
    begin
      I := Length(Text);
      while not (Text[I] in ['0'..'9']) do
        Dec(I);
      Left := System.Copy(Text, 1, I);
      Right := System.Copy(Text, I + 1, MaxInt);
    end;
  end;
  DrawRightString(At, Y, Left, Mode, CharSpace, WordSpace);
  if Right <> '' then
    DrawString(At, Y, Right, Mode, CharSpace, WordSpace);
end;

function TPdfCanvas.BeginText(X, Y: Double): TPdfText;
begin
  Result := TPdfText.Create(Self, X, Y);
end;

procedure TPdfCanvas.DrawText(Text: TPdfText);
begin
  Add(Text.GetCode);
end;

function TPdfCanvas.StringWidth(const Text, FontName: string;
  FontSize: Double): Double;
var
  Name: string;
begin
  Name := FontName;
  if Name = '' then
    Name := FState.FontName;
  if PdfBasics.IsAuto(FontSize) then
    FontSize := FState.FontSize;
  Result := PdfFonts.StringWidth(Text, Name, FontSize);
end;

function TPdfCanvas.AvailableFonts: TStringArray;
begin
  Result := FDoc.AvailableFonts;
end;

{ ---- pictures and forms ---- }

procedure PushText(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

procedure TPdfCanvas.AddImage(const Name: string; Picture: TPdfPicture;
  const Mask: string; const MaskColors: array of Integer);
var
  Obj, Cover: TPdfImage;
  CoverName: string;
begin
  Obj := TPdfImage.Create(FDoc, Picture, MaskColors);
  FDoc.AddForm(Name, Obj);
  if (Mask = 'auto') and (Picture.Alpha <> '') then
  begin
    CoverName := PdfBasics.Md5Hex(Picture.Alpha);
    if FDoc.HasForm(CoverName) then
      Obj.SMask := FDoc.Ref(FDoc.XObjectName(CoverName))
    else
    begin
      Cover := TPdfImage.CreateFromAlpha(FDoc, Picture);
      Obj.SMask := FDoc.Reference(Cover, FDoc.XObjectName(CoverName));
    end;
  end;
end;

function TPdfCanvas.DrawImageObject(Obj: TPdfImage; const Name: string;
  X, Y, Width, Height: Double; KeepRatio: Boolean; const Anchor: string;
  AnchorAtXY: Boolean): TPageSize;
begin
  PdfPictures.FitPicture(KeepRatio, Anchor, X, Y, Width, Height,
    Obj.Width, Obj.Height, AnchorAtXY);
  SaveState;
  Translate(X, Y);
  Scale(Width, Height);
  Add('/' + FDoc.XObjectName(Name) + ' Do');
  RestoreState;
  PushText(FParts.Forms, Name);
  Result.Width := Obj.Width;
  Result.Height := Obj.Height;
end;

function MaskText(const Mask: string): string;
begin
  Result := Mask;
  if Mask = '' then
    Result := 'None'
  else if Mask <> 'auto' then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('the mask of a picture is auto or empty');
end;

function TPdfCanvas.DrawImage(const AFileName: string; X, Y, Width,
  Height: Double; const Mask: string; KeepRatio: Boolean;
  const Anchor: string; AnchorAtXY: Boolean): TPageSize;
var
  Name: string;
  Picture: TPdfPicture;
begin
  Name := PdfBasics.Md5Hex(AFileName + MaskText(Mask));
  if not FDoc.HasForm(Name) then
  begin
    Picture := TPdfPicture.CreateFromFile(AFileName);
    try
      AddImage(Name, Picture, Mask, []);
    finally
      Picture.Free;
    end;
  end;
  Result := DrawImageObject(TPdfImage(FDoc.FindObject(
    FDoc.XObjectName(Name))), Name, X, Y, Width, Height, KeepRatio,
    Anchor, AnchorAtXY);
end;

function TPdfCanvas.DrawImageMasked(const AFileName: string; X, Y, Width,
  Height: Double; const MaskColors: array of Integer): TPageSize;
var
  Name, Text: string;
  Picture: TPdfPicture;
  I: Integer;
begin
  Text := '';
  for I := 0 to High(MaskColors) do
  begin
    if I > 0 then
      Text := Text + ', ';
    Text := Text + IntToStr(MaskColors[I]);
  end;
  Name := PdfBasics.Md5Hex(AFileName + '[' + Text + ']');
  if not FDoc.HasForm(Name) then
  begin
    Picture := TPdfPicture.CreateFromFile(AFileName);
    try
      AddImage(Name, Picture, '', MaskColors);
    finally
      Picture.Free;
    end;
  end;
  Result := DrawImageObject(TPdfImage(FDoc.FindObject(
    FDoc.XObjectName(Name))), Name, X, Y, Width, Height, False, 'c',
    False);
end;

function TPdfCanvas.DrawImage(Picture: TPdfPicture; X, Y, Width,
  Height: Double; const Mask: string; KeepRatio: Boolean;
  const Anchor: string; AnchorAtXY: Boolean): TPageSize;
var
  Name: string;
begin
  Name := MaskText(Mask);
  if (Mask = 'auto') and (Picture.Alpha <> '') then
    Name := Picture.Alpha;
  Name := PdfBasics.Md5Hex(Picture.Pixels + Picture.Jpeg + Name);
  if not FDoc.HasForm(Name) then
    AddImage(Name, Picture, Mask, []);
  Result := DrawImageObject(TPdfImage(FDoc.FindObject(
    FDoc.XObjectName(Name))), Name, X, Y, Width, Height, KeepRatio,
    Anchor, AnchorAtXY);
end;

procedure TPdfCanvas.DrawInlineImage(Picture: TPdfPicture; X, Y, Width,
  Height: Double; KeepRatio: Boolean; const Anchor: string;
  AnchorAtXY: Boolean);
var
  Data: TStringArray;
  I: Integer;
  Box: Double;
begin
  if PdfBasics.IsAuto(Width) or (Width = 0) then
    Width := Picture.Width;
  if PdfBasics.IsAuto(Height) or (Height = 0) then
    Height := Picture.Height;
  if (Width < 1E-6) or (Height < 1E-6) then
    Exit;
  Box := Height;
  PdfPictures.FitPicture(KeepRatio, Anchor, X, Y, Width, Height,
    Picture.Width, Picture.Height, AnchorAtXY);
  if not BottomUp then
    Y := Y + Box;
  Add('q ' + PdfBasics.FpStr(Width) + ' 0 0 ' +
    PdfBasics.FpStr([Height, X, Y]) + ' cm');
  Data := PdfPictures.InlineImageCode(Picture);
  for I := 0 to High(Data) do
    Add(Data[I]);
  Add('Q');
end;

procedure TPdfCanvas.BeginForm(const Name: string; LowerX, LowerY, UpperX,
  UpperY: Double);
begin
  PushState;
  InitState;
  if (FCode.Count > 0) or FParts.HasForm then
  begin
    SetLength(FStack, Length(FStack) + 1);
    FStack[High(FStack)] := FParts;
    NewParts;
  end;
  FParts.HasForm := True;
  FParts.FormName := Name;
  FParts.Lx := LowerX;
  FParts.Ly := LowerY;
  FParts.Ux := UpperX;
  FParts.Uy := UpperY;
  FDoc.InForm;
end;

procedure TPdfCanvas.EndForm;
var
  Form: TPdfForm;
  All: TStringArray;
  I: Integer;
begin
  if not FParts.HasForm then
    { DOWNPORT: raise -> error code }
    raise EPyTypeError.Create('there is no form to end');
  if PdfBasics.IsAuto(FParts.Ux) then
    FParts.Ux := FPageSize.Width;
  if PdfBasics.IsAuto(FParts.Uy) then
    FParts.Uy := FPageSize.Height;
  if FParts.Annots.Count > 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(
      'annotations don''t work in PDFFormXObjects yet');
  Form := TPdfForm.Create(FDoc, FParts.Lx, FParts.Ly, FParts.Ux,
    FParts.Uy);
  Form.Compression := PageCompression;
  All := nil;
  SetLength(All, FCode.Count + 1);
  All[0] := FPreamble;
  for I := 0 to FCode.Count - 1 do
    All[I + 1] := FCode[I];
  Form.SetStream(All);
  Form.XObjects := FormsDict;
  FDoc.AddForm(FParts.FormName, Form);
  FreeParts;
  if Length(FStack) > 0 then
  begin
    FParts := FStack[High(FStack)];
    FCode := FParts.Code;
    SetLength(FStack, High(FStack));
  end
  else
  begin
    NewParts;
    FBefore := nil;
    FAfter := nil;
  end;
  PopState;
end;

procedure TPdfCanvas.DoForm(const Name: string);
begin
  Add('/' + FDoc.XObjectName(Name) + ' Do');
  PushText(FParts.Forms, Name);
end;

function TPdfCanvas.HasForm(const Name: string): Boolean;
begin
  Result := FDoc.HasForm(Name);
end;

procedure TPdfCanvas.AddPostScriptCommand(const Command: string;
  Position: Integer);
var
  Name, Op: string;
  S: TPdfStream;
begin
  Name := 'PS' + PdfBasics.Md5Hex(Command);
  if not FDoc.HasForm(Name) then
  begin
    S := TPdfStream.Create(FDoc, Command + #10);
    S.Dict.Put('Type', '/XObject');
    S.Dict.Put('Subtype', '/PS');
    FDoc.AddForm(Name, S);
  end;
  Op := '/' + FDoc.XObjectName(Name) + ' Do';
  if Position = 0 then
    PushText(FBefore, Op)
  else if Position = 1 then
    Add(Op)
  else
    PushText(FAfter, Op);
  PushText(FParts.Forms, Name);
end;

procedure TPdfCanvas.AddLiteral(const S: string; Escaped: Boolean);
begin
  if Escaped then
    Add(S)
  else
    Add(PdfBasics.EscapePdf(S));
end;

{ ---- links, bookmarks and remarks ---- }

procedure TPdfCanvas.AddOutlineEntry(const Title, Key: string;
  Level: Integer; Closed: Boolean);
begin
  FDoc.Outlines.AddOutlineEntry(Key, Level, Title, Closed);
end;

procedure TPdfCanvas.BookmarkPage(const Key, Fit: string; Left, Top,
  Bottom, Right, Zoom: Double);
var
  Dest: TPdfDestination;

  function N(V: Double): string;
  begin
    if PdfBasics.IsAuto(V) then
      Result := 'null'
    else
      Result := PdfBasics.FpStr(V);
  end;

begin
  Dest := FDoc.BookmarkReference(Key);
  FDoc.InPage;
  if Fit = 'XYZ' then
    Dest.SetFit(Fit, [N(Left), N(Top), N(Zoom)])
  else if (Fit = 'Fit') or (Fit = 'FitB') then
    Dest.SetFit(Fit, [])
  else if (Fit = 'FitH') or (Fit = 'FitBH') then
    Dest.SetFit(Fit, [N(Top)])
  else if (Fit = 'FitV') or (Fit = 'FitBV') then
    Dest.SetFit(Fit, [N(Left)])
  else if Fit = 'FitR' then
    Dest.SetFit(Fit, [N(Left), N(Bottom), N(Right), N(Top)])
  else
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Unknown Fit type ''' + Fit + '''');
  Dest.SetPage(FDoc.Ref(FDoc.ThisPageName));
end;

procedure TPdfCanvas.BookmarkHorizontalAbsolute(const Key: string; Top,
  Left: Double; const Fit: string);
begin
  BookmarkPage(Key, Fit, Left, Top, PDF_AUTO, PDF_AUTO, 0);
end;

procedure TPdfCanvas.BookmarkHorizontal(const Key: string; X, Y: Double);
var
  Px, Py: Double;
begin
  AbsolutePosition(X, Y, Px, Py);
  BookmarkHorizontalAbsolute(Key, Py, Px);
end;

function TPdfCanvas.AbsRect(const R: array of Double;
  Relative: Boolean): TDoubles;
var
  Px, Py: array[0..3] of Double;
  I: Integer;
  Shift: Double;
begin
  if Length(R) = 0 then
    Result := PdfBasics.Doubles([0, 0, FPageSize.Width,
      FPageSize.Height])
  else if Length(R) <> 4 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('a box has four numbers')
  else if Relative then
  begin
    AbsolutePosition(R[0], R[1], Px[0], Py[0]);
    AbsolutePosition(R[2], R[3], Px[1], Py[1]);
    AbsolutePosition(R[0], R[3], Px[2], Py[2]);
    AbsolutePosition(R[2], R[1], Px[3], Py[3]);
    Result := PdfBasics.Doubles([MinValue(Px), MinValue(Py),
      MaxValue(Px), MaxValue(Py)]);
  end
  else
    Result := PdfBasics.Doubles(R);
  Shift := CmShift;
  if Shift <> 0 then
    for I := 0 to 3 do
      Result[I] := Result[I] + Shift;
end;

procedure TPdfCanvas.AddAnnotation(Ann: TPdfDict; const Name: string;
  AddToPage: Boolean);
var
  Key: string;
begin
  Inc(FAnnotCount);
  Key := Name;
  if Key = '' then
    Key := 'NUMBER' + IntToStr(FAnnotCount);
  FDoc.AddAnnotation(Key, Ann);
  if AddToPage then
    FParts.Annots.Add(FDoc.RefAnnotation(Key));
end;

function TPdfCanvas.NewAnnotation(const Kind, Contents: string;
  const Box: TDoubles): TPdfDict;
begin
  Result := TPdfDict.Create(FDoc);
  Result.Put('Type', '/Annot');
  Result.Put('Subtype', '/' + Kind);
  Result.Put('Rect', TPdfArray.Create(FDoc, Box));
  Result.Put('Contents', TPdfString.Create(FDoc, Contents));
end;

{ _annFormat }
procedure TPdfCanvas.PutBorder(Ann: TPdfDict; const Color: TPdfColor;
  Thickness: Double; const Dash: array of Double);
var
  A: TPdfArray;
begin
  if Color.Kind <> ckNone then
    Ann.Put('C', TPdfArray.Create(FDoc, [Color.Red, Color.Green,
      Color.Blue]));
  A := TPdfArray.Create(FDoc, [0, 0, Thickness]);
  if Length(Dash) > 0 then
    A.Add(TPdfArray.Create(FDoc, Dash));
  Ann.Put('Border', A);
end;

function TPdfCanvas.LinkRect(const Contents, Key: string;
  const Box: array of Double; Relative: Boolean; Thickness: Double;
  const Color: TPdfColor; const Dash: array of Double;
  const Name: string; AddToPage: Boolean): TPdfDict;
var
  Dest: TPdfDestination;
begin
  Dest := FDoc.BookmarkReference(Key);
  Result := NewAnnotation('Link', Contents, AbsRect(Box, Relative));
  Result.Put('Dest', Dest);
  PutBorder(Result, Color, Thickness, Dash);
  AddAnnotation(Result, Name, AddToPage);
end;

function TPdfCanvas.LinkAbsolute(const Contents, Key: string;
  const Box: array of Double; Thickness: Double): TPdfDict;
begin
  Result := LinkRect(Contents, Key, Box, False, Thickness,
    PdfColors.NoColor, []);
end;

function TPdfCanvas.LinkURL(const Url: string;
  const Box: array of Double; Relative: Boolean; Thickness: Double;
  const Kind: string): TPdfDict;
begin
  Result := LinkURL(Url, Box, Relative, Thickness, PdfColors.NoColor, [],
    Kind);
end;

function TPdfCanvas.LinkURL(const Url: string;
  const Box: array of Double; Relative: Boolean; Thickness: Double;
  const Color: TPdfColor; const Dash: array of Double;
  const Kind: string): TPdfDict;
var
  A: TPdfDict;
begin
  Result := TPdfDict.Create(FDoc);
  Result.Put('Type', '/Annot');
  Result.Put('Subtype', '/Link');
  Result.Put('Rect', TPdfArray.Create(FDoc, AbsRect(Box, Relative)));
  A := TPdfDict.Create(FDoc);
  A.Put('Type', '/Action');
  A.Put('S', '/' + Kind);
  if Kind = 'URI' then
    A.Put('URI', TPdfString.Create(FDoc, Url))
  else if Kind = 'GoToR' then
  begin
    A.Put('F', TPdfString.Create(FDoc, Url));
    A.Put('D', '[ 0 /XYZ null null null ]');
  end
  else
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Unknown linkURI kind ''' + Kind + '''');
  Result.Put('A', A);
  PutBorder(Result, Color, Thickness, Dash);
  AddAnnotation(Result, '', True);
end;

function TPdfCanvas.FreeTextAnnotation(const Contents, Appearance: string;
  const Box: array of Double; Relative: Boolean): TPdfDict;
begin
  Result := NewAnnotation('FreeText', Contents, AbsRect(Box, Relative));
  Result.Put('DA', Appearance);
  AddAnnotation(Result, '', True);
end;

{ the corners of the box as a marker of texts wants them }
function QuadPoints(Doc: TPdfDocument; const R: TDoubles): TPdfArray;
begin
  Result := TPdfArray.Create(Doc, [R[0], R[1], R[2], R[1], R[0], R[3],
    R[2], R[3]]);
end;

function TPdfCanvas.TextAnnotation(const Contents: string;
  const Box: array of Double; Relative: Boolean): TPdfDict;
var
  R: TDoubles;
begin
  R := AbsRect(Box, Relative);
  Result := NewAnnotation('Text', Contents, R);
  Result.Put('QuadPoints', QuadPoints(FDoc, R));
  Result.Put('C', '[ 0 0 0 ]');
  AddAnnotation(Result, '', True);
end;

function TPdfCanvas.HighlightAnnotation(const Contents: string;
  const Box: array of Double; const Color: TPdfColor;
  Relative: Boolean): TPdfDict;
var
  R: TDoubles;
begin
  R := AbsRect(Box, Relative);
  Result := NewAnnotation('Highlight', Contents, R);
  Result.Put('QuadPoints', QuadPoints(FDoc, R));
  if Color.Kind = ckNone then
    Result.Put('C', TPdfArray.Create(FDoc, [0.83, 0.89, 0.95]))
  else
    Result.Put('C', TPdfArray.Create(FDoc, [Color.Red, Color.Green,
      Color.Blue]));
  AddAnnotation(Result, '', True);
end;

end.
