unit PdfTables;

{ PdfTables - tables of texts and flowables, with lines, colours, joined
  cells, and headers that are repeated on every page.

    T := TTable.Create(3, 2);
    T.Texts[0, 0] := 'Name';
    T.Texts[0, 1] := 'Amount';
    ...
    T.Put(2, 0, TParagraph.Create('a longer text', Sheet['Normal']));
    T.SetColWidths([200, PDF_AUTO]);
    T.RepeatRows := 1;
    T.Style.Add('GRID', 0, 0, -1, -1, 0.5, PdfColors.clBlack);
    T.Style.Add('BACKGROUND', 0, 0, -1, 0, PdfColors.clLightgrey);
    T.Style.Add('ALIGN', 1, 0, 1, -1, 'RIGHT');
    Story.Add(T);

  A cell is named by its row and its column, but in an order of the style
  the column comes first, as in reportlab: from column and row to column
  and row. -1 is the last one.

  The orders for the text: FONT (name, size, leading), FONTNAME, FONTSIZE,
  LEADING, TEXTCOLOR, ALIGN (LEFT, CENTER, RIGHT, DECIMAL), VALIGN (TOP,
  MIDDLE, BOTTOM), LEFTPADDING, RIGHTPADDING, TOPPADDING, BOTTOMPADDING,
  HREF and DESTINATION. For the cells: BACKGROUND, ROWBACKGROUNDS,
  COLBACKGROUNDS, SPAN and NOSPLIT. For the lines: GRID, BOX, OUTLINE,
  INNERGRID, LINEBELOW, LINEABOVE, LINEBEFORE and LINEAFTER.

  Translated from platypus/tables.py of the package reportlab 5.2.0 (BSD;
  see NOTICE.md and LICENSE-reportlab.txt). A part of PdfWriter; see
  PdfCanvas.pas.

  Adaptations:
  - T.Style.Add works at once, as setStyle of reportlab does. A TTableStyle
    collects orders that several tables share.
  - The rows splitfirst, splitlast, inrowsplitstart and inrowsplitend are
    the constants ROW_...
  - A wrong word after ALIGN or VALIGN is an error at once, not when the
    table is drawn.
  - inrowsplitend with a column below 0 works; in reportlab it is a
    NameError if no rows are repeated.
  - When a row is cut in which several joined cells end, they are taken
    from the left to the right, where reportlab goes through a set.

  Not here: the pieces of a table for readers of the blind (tagged PDF),
  the empty table actions other than the error, repeatCols (reportlab does
  nothing with it), shaping and direction, positions of gradients (they are
  not used by reportlab either). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, Math, PyTypes, PyErrors, PdfBasics, PdfColors,
  PdfFonts, PdfCanvas, PdfStyles, PdfLayout;

const
  { rows for the orders of a style: the first row after a split, the last
    one before it, and the same if a row itself is cut }
  ROW_SPLIT_FIRST = -1000000001;
  ROW_SPLIT_LAST = -1000000002;
  ROW_IN_SPLIT_START = -1000000003;
  ROW_IN_SPLIT_END = -1000000004;

type
  TTable = class;

  { draws the background of cells }
  TTableFill = procedure(T: TTable; C: TPdfCanvas; X, Y, Width,
    Height: Double) of object;

  TCellAlign = (caLeft, caCenter, caRight, caDecimal);
  TCellVAlign = (cvTop, cvMiddle, cvBottom);

  { one order of a style }
  TTableCommand = record
    Op: string;
    C0, R0, C1, R1: Integer;
    { of lines. Color of lines: NoColor keeps the last one. Cap 0 flat,
      1 round, 2 square; Join 0 sharp, 1 round, 2 cut off; -1 keeps the
      last one. }
    Weight: Double;
    Color: TPdfColor;
    Cap, Join: Integer;
    Dash: TDoubles;
    { so many lines beside each other, and the space between them }
    Count: Integer;
    Space: Double;
    { of texts }
    Text: string;
    Numbers: TDoubles;
    { of backgrounds }
    Kind: string;
    Colors: TPdfColorArray;
    Extend: Boolean;
    Fill: TTableFill;
  end;
  TTableCommands = array of TTableCommand;

  { takes orders }
  TTableOrders = class
  protected
    procedure Take(const C: TTableCommand); virtual; abstract;
  public
    { SPAN, NOSPLIT }
    procedure Add(const Op: string; C0, R0, C1, R1: Integer); overload;
    { with a word: FONTNAME, ALIGN, VALIGN, HREF, DESTINATION; and FONT
      with the size and the leading }
    procedure Add(const Op: string; C0, R0, C1, R1: Integer;
      const Text: string; Size: Double = PDF_AUTO;
      Leading: Double = PDF_AUTO); overload;
    { with a number: FONTSIZE, LEADING, LEFTPADDING and so on }
    procedure Add(const Op: string; C0, R0, C1, R1: Integer;
      Value: Double); overload;
    { TEXTCOLOR, BACKGROUND }
    procedure Add(const Op: string; C0, R0, C1, R1: Integer;
      const Color: TPdfColor); overload;
    { ROWBACKGROUNDS, COLBACKGROUNDS: the colours take turns }
    procedure Add(const Op: string; C0, R0, C1, R1: Integer;
      const Colors: array of TPdfColor); overload;
    { BACKGROUND with colours that change: Kind is VERTICAL, HORIZONTAL,
      VERTICAL2 or HORIZONTAL2; the last two go there and back }
    procedure Add(const Op: string; C0, R0, C1, R1: Integer;
      const Kind: string; const Colors: array of TPdfColor); overload;
    { BACKGROUND that you draw yourself }
    procedure Add(const Op: string; C0, R0, C1, R1: Integer;
      Fill: TTableFill); overload;
    { lines }
    procedure Add(const Op: string; C0, R0, C1, R1: Integer;
      Weight: Double; const Color: TPdfColor; Cap: Integer = 1;
      Join: Integer = 1; Count: Integer = 1; Space: Double = PDF_AUTO);
      overload;
    { lines with dashes }
    procedure AddDashed(const Op: string; C0, R0, C1, R1: Integer;
      Weight: Double; const Color: TPdfColor;
      const Dash: array of Double; Cap: Integer = 1; Join: Integer = 1;
      Count: Integer = 1; Space: Double = PDF_AUTO);
    { a background that changes from the one point to the other; 0, 0 is
      a corner of the cells and 1, 1 the opposite one }
    procedure AddLinearGradient(C0, R0, C1, R1: Integer; X0, Y0, X1,
      Y1: Double; const Colors: array of TPdfColor;
      Extend: Boolean = True);
    { the radius is a part of Reference: width, height, min or max }
    procedure AddRadialGradient(C0, R0, C1, R1: Integer; X, Y,
      Radius: Double; const Reference: string;
      const Colors: array of TPdfColor; Extend: Boolean = True);
  end;

  { orders for several tables }
  TTableStyle = class(TTableOrders)
  private
    FCommands: TTableCommands;
  protected
    procedure Take(const C: TTableCommand); override;
  public
    SpaceBefore, SpaceAfter: Double;
    { with what is in Parent }
    constructor Create(Parent: TTableStyle = nil);
    property Commands: TTableCommands read FCommands;
  end;

  { how one cell looks }
  TCellStyle = class
  private
    { the text colour was never set }
    FPlain: Boolean;
    FOrigin: TCellStyle;
    { copy() of reportlab: the copy of a copy has the values of the first
      one, because a copy also gets the method copy of that one }
    procedure CopyFrom(S: TCellStyle);
  public
    FontName: string;
    FontSize, Leading: Double;
    LeftPadding, RightPadding, TopPadding, BottomPadding: Double;
    Color: TPdfColor;
    Alignment: TCellAlign;
    VAlign: TCellVAlign;
    Href, Destination: string;
    constructor Create;
    procedure Assign(S: TCellStyle);
    procedure Apply(const C: TTableCommand);
  end;

  { a text, or flowables below each other }
  TTableCell = record
    IsList: Boolean;
    Text: string;
    Parts: TFlowables;
  end;
  TTableRow = array of TTableCell;
  TTableRows = array of TTableRow;
  TCellStyles = array of array of TCellStyle;

  TTableWidthKind = (twAuto, twFixed, twPercent, twStar);
  TTableWidth = record
    Kind: TTableWidthKind;
    Value: Double;
  end;
  TTableWidths = array of TTableWidth;

  { the shadow of a table is drawn in so many steps }
  TTableShadow = record
    Shown: Boolean;
    DX, DY: Double;
    Inner, Outer: TPdfColor;
    Shades: Integer;
  end;

  { TableRenderCB: is told what is drawn }
  TTableRender = class
  public
    procedure StartTable(T: TTable); virtual;
    procedure StartBackground(T: TTable); virtual;
    procedure EndBackground(T: TTable); virtual;
    procedure StartRow(T: TTable; Row: Integer); virtual;
    procedure StartCell(T: TTable; Row, Col: Integer; X, Y, Width,
      Height: Double); virtual;
    procedure EndCell(T: TTable); virtual;
    procedure EndRow(T: TTable); virtual;
    procedure StartLines(T: TTable); virtual;
    procedure EndLines(T: TTable); virtual;
    procedure EndTable(T: TTable); virtual;
  end;

  { joined cells; First is False for the cells that are hidden }
  TTableRange = record
    First: Boolean;
    C0, R0, C1, R1: Integer;
  end;
  TTableRanges = array of array of TTableRange;

  { places without lines }
  TTableBlock = record
    At, From, Till: Double;
  end;
  TTableBlocks = array of TTableBlock;

  TTableRect = record
    { 0 not known, 1 hidden, 2 shown }
    State: Integer;
    X, Y, W, H: Double;
  end;

  { a line that the round corners cut off }
  TTableCornerLine = record
    XS, YS, XE, YE, Weight: Double;
    Color: TPdfColor;
    Cap, Join: Integer;
    Dash: TDoubles;
  end;

  TTableBools = array of Boolean;

  TTable = class(TFlowable)
  private
    FRows, FCols: Integer;
    FCells: TTableRows;
    FStyles: TCellStyles;
    FOwnStyles: TFPList;
    FDirect: TTableOrders;
    FArgW: TTableWidths;
    FArgH: TDoubles;
    FHaveWidths: Boolean;
    FColWidths, FRowHeights: TDoubles;
    FColPos, FRowPos: TDoubles;
    FFills, FLines, FSpans, FNoSplits, FLate: TTableCommands;
    FSpanRanges, FNoSplitRanges: TTableRanges;
    FColSpan, FRowSpan, FRowNoSplit: array of array of Boolean;
    FRects: array of array of TTableRect;
    FHaveRects: Boolean;
    FHMax, FHMaxRects: Integer;
    FHBlocks, FVBlocks: TTableBlocks;
    FTableW, FTableH: Double;
    FRadii: TDoubles;
    FHaveRange: Boolean;
    FRangeFrom, FRangeTo: Integer;
    { while it is drawn }
    FCurStyle: TCellStyle;
    FCurColor: TPdfColor;
    FCurWeight: Double;
    FRounded: Boolean;
    FRX0, FRY0, FRX1, FRY1: Double;
    FCorner: array[0..3] of Double;
    FCornerLines: array of TTableCornerLine;
    FLine: TTableCommand;
    function NewStyle: TCellStyle;
    function GetText(Row, Col: Integer): string;
    procedure SetText(Row, Col: Integer; const S: string);
    function GetCellStyle(Row, Col: Integer): TCellStyle;
    procedure NeedCell(Row, Col: Integer);
    procedure Order(const C: TTableCommand);
    procedure NormRange(var C0, C1, R0, R1: Integer);
    procedure Process(var Cell: TTableCell);
    function CellSize(const V: TTableCell; W: Double; S: TCellStyle;
      out Wo, Ho: Double; AH: Double = 72000): TDoubles; overload;
    function CellSize(const V: TTableCell; W: Double; S: TCellStyle;
      out Ws: TDoubles; out Wo, Ho: Double; AH: Double): TDoubles;
      overload;
    function CellHeight(const V: TTableCell; W: Double;
      S: TCellStyle): Double;
    function PartsWidth(const V: TTableCell): Double;
    function CellMinWidth(const V: TTableCell; S: TCellStyle): Double;
    function QuickWidth(const V: TTableCell): Boolean;
    function FixedWidths(Avail: Double): TDoubles;
    procedure FindWidths(Avail: Double);
    procedure CalcWidth(Avail: Double; const Given: TDoubles);
    procedure CalcHeight(AvailH, Avail: Double; const Given: TDoubles);
    procedure Calc(Avail, AvailH: Double);
    procedure FindRanges(const L: TTableCommands; out R: TTableRanges);
    procedure CalcRects;
    { drawing }
    procedure DrawLines;
    procedure PrepLine(Weight: Double; const Color: TPdfColor);
    procedure OneLine(Upright: Boolean; From, Till, At: Double);
    procedure ManyLines(Upright: Boolean; From, Till, At: Double);
    procedure BlockedLine(Upright: Boolean; From, Till, At: Double);
    procedure Across(C0, R0, C1, R1: Integer);
    procedure Upright(C0, R0, C1, R1: Integer);
    procedure DrawFills;
    procedure DrawCell(const V: TTableCell; S: TCellStyle; X, Y, W,
      H: Double);
    procedure RoundCorners(Clip: Boolean);
    procedure DrawCorners;
    procedure DrawShadow;
    { splitting }
    function NewPart(const Rows: TTableRows; const Styles: TCellStyles;
      const Heights: TDoubles): TTable;
    procedure SplitList(L: TListFlowable; AvailW, AvailH: Double;
      out A, B: TFlowables);
    function SplitCell(const V: TTableCell; S: TCellStyle; OldHeight,
      NewHeight, W: Double; out A, B: TTableCell): Boolean;
    function SplitLines(N: Integer; InRow: Boolean): TTableCommands;
    procedure TakeUpper(N: Integer; const L: TTableCommands;
      OldRows: Integer; InRow, Late: Boolean);
    procedure TakeLower(N, OldRows: Integer;
      const Repeated: TIntArray; const L: TTableCommands; InRow,
      Late: Boolean);
    procedure MoveRange(N, OldRows, Repeated: Integer);
    function CutSpans(N: Integer; AvailH, W, RowHeight: Double):
      TFlowables;
    function FirstSplitRow(AvailH: Double; IgnoreSpans: Boolean): Integer;
    function SplitRows(AvailH: Double; InRow: Boolean): TFlowables;
  protected
    { a part of the table was made by a split }
    procedure OnSplit(Part: TTable); virtual;
  public
    { the first rows come again after every split }
    RepeatRows: Integer;
    { or these ones }
    RepeatRowList: TIntArray;
    { cut it between rows; and if that is not possible or not wanted, cut
      a row, if both parts are at least so high (0 never) }
    SplitByRow: Boolean;
    SplitInRow: Double;
    MinRowHeights: TDoubles;
    { do not measure the rows below the end of the page }
    LongTable: Boolean;
    Shadow: TTableShadow;
    { the caller frees it }
    Render: TTableRender;
    constructor Create(Rows, Cols: Integer); virtual;
    { all the texts; short rows are filled up }
    constructor CreateFrom(const Data: array of TStringArray);
    destructor Destroy; override;
    { flowables in a cell; the table frees them }
    procedure Put(Row, Col: Integer; F: TFlowable); overload;
    procedure Put(Row, Col: Integer; const L: array of TFlowable);
      overload;
    { a width for each column: a number, PDF_AUTO or 'auto', '30%',
      or '*' for its part of the rest. If there are too few, the last one
      counts for the others. }
    procedure SetColWidths(const W: array of const);
    { one for all rows, or one for each; PDF_AUTO is as high as needed }
    procedure SetRowHeights(const H: array of Double);
    { the orders of S, as they are now }
    procedure SetStyle(S: TTableStyle);
    { top left, top right, bottom left and bottom right }
    procedure SetCornerRadii(const R: array of Double);
    { it may only be cut between these rows }
    procedure SetRowSplitRange(First, Last: Integer);
    procedure SetShadow(DX, DY: Double; const Inner, Outer: TPdfColor;
      Shades: Integer = 30);
    procedure Wrap(AvailWidth, AvailHeight: Double;
      out W, H: Double); override;
    procedure Draw; override;
    function Split(AvailWidth, AvailHeight: Double): TFlowables; override;
    function MinWidth: Double; override;
    function Identity: string; override;
    { orders for this table }
    property Style: TTableOrders read FDirect;
    property Rows: Integer read FRows;
    property Cols: Integer read FCols;
    property Texts[Row, Col: Integer]: string read GetText write SetText;
      default;
    property CellStyles[Row, Col: Integer]: TCellStyle read GetCellStyle;
    { after a wrap }
    property ColWidths: TDoubles read FColWidths;
    property RowHeights: TDoubles read FRowHeights;
  end;
  TTableClass = class of TTable;

implementation

uses
  PyStr;

const
  FUZZ = 1E-6;

type
  { for what is protected in TFlowable }
  TFlowableX = class(TFlowable);

  { the orders of one table }
  TDirectOrders = class(TTableOrders)
  private
    FTable: TTable;
  protected
    procedure Take(const C: TTableCommand); override;
  end;

  TSpanNeed = record
    From, Till: Integer;
    Size: Double;
  end;
  TSpanNeeds = array of TSpanNeed;

{ ---- helpers ---- }

{ the sum() of Python 3.12, which keeps what is lost by rounding }
function Total(const V: TDoubles; First, Count: Integer): Double;
var
  I: Integer;
  C, T: Double;
begin
  Result := 0;
  C := 0;
  for I := First to First + Count - 1 do
  begin
    T := Result + V[I];
    if Abs(Result) >= Abs(V[I]) then
      C := C + ((Result - T) + V[I])
    else
      C := C + ((V[I] - T) + Result);
    Result := T;
  end;
  if C <> 0 then
    Result := Result + C;
end;

function IsSpecial(Row: Integer): Boolean;
begin
  Result := Row <= ROW_SPLIT_FIRST;
end;

{ splitfirst or splitlast }
function IsSplitRow(Row: Integer): Boolean;
begin
  Result := (Row = ROW_SPLIT_FIRST) or (Row = ROW_SPLIT_LAST);
end;

function BlankCommand(const Op: string; C0, R0, C1,
  R1: Integer): TTableCommand;
begin
  Result.Op := Op;
  Result.C0 := C0;
  Result.R0 := R0;
  Result.C1 := C1;
  Result.R1 := R1;
  Result.Weight := 0;
  Result.Color := PdfColors.NoColor;
  Result.Cap := 1;
  Result.Join := 1;
  Result.Dash := nil;
  Result.Count := 1;
  Result.Space := 0;
  Result.Text := '';
  Result.Numbers := nil;
  Result.Kind := '';
  Result.Colors := nil;
  Result.Extend := False;
  Result.Fill := nil;
end;

procedure Append(var L: TTableCommands; const C: TTableCommand);
begin
  SetLength(L, Length(L) + 1);
  L[High(L)] := C;
end;

{ the same order for other cells }
procedure AppendAt(var L: TTableCommands; const C: TTableCommand;
  const Op: string; C0, R0, C1, R1: Integer);
var
  N: TTableCommand;
begin
  N := C;
  N.Op := Op;
  N.C0 := C0;
  N.R0 := R0;
  N.C1 := C1;
  N.R1 := R1;
  Append(L, N);
end;

function IsLineOp(const Op: string): Boolean;
begin
  Result := (Op = 'GRID') or (Op = 'BOX') or (Op = 'OUTLINE') or
    (Op = 'INNERGRID') or (Op = 'LINEBELOW') or (Op = 'LINEABOVE') or
    (Op = 'LINEBEFORE') or (Op = 'LINEAFTER');
end;

function SameDash(const A, B: TDoubles): Boolean;
var
  I: Integer;
begin
  Result := Length(A) = Length(B);
  for I := 0 to High(A) do
    Result := Result and (A[I] = B[I]);
end;

{ is there anything in the cell? }
function HasContent(const V: TTableCell): Boolean;
begin
  if V.IsList then
    Result := Length(V.Parts) > 0
  else
    Result := V.Text <> '';
end;

function TextCell(const S: string): TTableCell;
begin
  Result.IsList := False;
  Result.Text := S;
  Result.Parts := nil;
end;

procedure AddPart(var Cell: TTableCell; F: TFlowable);
begin
  SetLength(Cell.Parts, Length(Cell.Parts) + 1);
  Cell.Parts[High(Cell.Parts)] := F;
end;

procedure Need(var L: TSpanNeeds; From, Till: Integer; Size: Double);
var
  I: Integer;
begin
  for I := 0 to High(L) do
    if (L[I].From = From) and (L[I].Till = Till) then
    begin
      L[I].Size := Max(L[I].Size, Size);
      Exit;
    end;
  SetLength(L, Length(L) + 1);
  L[High(L)].From := From;
  L[High(L)].Till := Till;
  L[High(L)].Size := Size;
end;

{ make the columns or rows wide enough for what is in joined cells; only
  those that are PDF_AUTO in V0 can grow }
procedure SpanFixDim(const V0: TDoubles; var V: TDoubles;
  Needs: TSpanNeeds);

  function Before(const A, B: TSpanNeed): Boolean;
  begin
    if A.Size <> B.Size then
      Result := A.Size > B.Size
    else if A.From <> B.From then
      Result := A.From > B.From
    else
      Result := A.Till > B.Till;
  end;

var
  M, Now: TDoubles;
  I, J, X, N: Integer;
  T: TSpanNeed;
  Sum, Part: Double;
begin
  for I := 1 to High(Needs) do
  begin
    T := Needs[I];
    J := I - 1;
    while (J >= 0) and Before(T, Needs[J]) do
    begin
      Needs[J + 1] := Needs[J];
      Dec(J);
    end;
    Needs[J + 1] := T;
  end;
  M := nil;
  SetLength(M, Length(V));
  Now := nil;
  for I := 0 to High(Needs) do
  begin
    T := Needs[I];
    if T.From >= Length(V0) then
      Continue;
    SetLength(Now, T.Till - T.From + 1);
    N := 0;
    for X := T.From to T.Till do
    begin
      Now[X - T.From] := V[X] + M[X];
      if PdfBasics.IsAuto(V0[X]) then
        Inc(N);
    end;
    Sum := Total(Now, 0, Length(Now));
    if (Sum >= T.Size - Double(FUZZ)) or (N = 0) then
      Continue;
    Part := (T.Size - Sum) / N;
    for X := T.From to T.Till do
      if PdfBasics.IsAuto(V0[X]) then
        M[X] := M[X] + Part;
  end;
  for X := 0 to High(V) do
    if M[X] <> 0 then
      V[X] := V[X] + M[X];
end;

procedure AddBlock(var L: TTableBlocks; At, From, Till: Double);
var
  I: Integer;
begin
  { sorted by the place, and there by From and Till }
  SetLength(L, Length(L) + 1);
  I := High(L);
  while (I > 0) and ((L[I - 1].At > At) or ((L[I - 1].At = At) and
    ((L[I - 1].From > From) or ((L[I - 1].From = From) and
    (L[I - 1].Till > Till))))) do
  begin
    L[I] := L[I - 1];
    Dec(I);
  end;
  L[I].At := At;
  L[I].From := From;
  L[I].Till := Till;
end;

{ ---- TTableOrders ---- }

procedure TTableOrders.Add(const Op: string; C0, R0, C1, R1: Integer);
begin
  Take(BlankCommand(Op, C0, R0, C1, R1));
end;

procedure TTableOrders.Add(const Op: string; C0, R0, C1, R1: Integer;
  const Text: string; Size, Leading: Double);
var
  C: TTableCommand;
begin
  C := BlankCommand(Op, C0, R0, C1, R1);
  C.Text := Text;
  if not PdfBasics.IsAuto(Size) then
  begin
    if PdfBasics.IsAuto(Leading) then
      Leading := Size * Double(1.2);
    C.Numbers := PdfBasics.Doubles([Size, Leading]);
  end;
  Take(C);
end;

procedure TTableOrders.Add(const Op: string; C0, R0, C1, R1: Integer;
  Value: Double);
var
  C: TTableCommand;
begin
  C := BlankCommand(Op, C0, R0, C1, R1);
  C.Numbers := PdfBasics.Doubles([Value]);
  Take(C);
end;

procedure TTableOrders.Add(const Op: string; C0, R0, C1, R1: Integer;
  const Color: TPdfColor);
var
  C: TTableCommand;
begin
  C := BlankCommand(Op, C0, R0, C1, R1);
  C.Color := Color;
  Take(C);
end;

function CopyColors(const L: array of TPdfColor): TPdfColorArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(L));
  for I := 0 to High(L) do
    Result[I] := L[I];
end;

procedure TTableOrders.Add(const Op: string; C0, R0, C1, R1: Integer;
  const Colors: array of TPdfColor);
var
  C: TTableCommand;
begin
  C := BlankCommand(Op, C0, R0, C1, R1);
  C.Colors := CopyColors(Colors);
  Take(C);
end;

procedure TTableOrders.Add(const Op: string; C0, R0, C1, R1: Integer;
  const Kind: string; const Colors: array of TPdfColor);
var
  C: TTableCommand;
begin
  if (Kind <> 'VERTICAL') and (Kind <> 'HORIZONTAL') and
    (Kind <> 'VERTICAL2') and (Kind <> 'HORIZONTAL2') then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Bad gradient ''' + Kind + '''');
  C := BlankCommand(Op, C0, R0, C1, R1);
  C.Kind := Kind;
  C.Colors := CopyColors(Colors);
  Take(C);
end;

procedure TTableOrders.Add(const Op: string; C0, R0, C1, R1: Integer;
  Fill: TTableFill);
var
  C: TTableCommand;
begin
  C := BlankCommand(Op, C0, R0, C1, R1);
  C.Fill := Fill;
  Take(C);
end;

procedure TTableOrders.Add(const Op: string; C0, R0, C1, R1: Integer;
  Weight: Double; const Color: TPdfColor; Cap, Join, Count: Integer;
  Space: Double);
begin
  AddDashed(Op, C0, R0, C1, R1, Weight, Color, [], Cap, Join, Count,
    Space);
end;

procedure TTableOrders.AddDashed(const Op: string; C0, R0, C1,
  R1: Integer; Weight: Double; const Color: TPdfColor;
  const Dash: array of Double; Cap, Join, Count: Integer;
  Space: Double);
var
  C: TTableCommand;
begin
  if not IsLineOp(Op) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Unknown line command ''' + Op + '''');
  if (Cap < -1) or (Cap > 2) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Bad cap value ' + IntToStr(Cap));
  if (Join < -1) or (Join > 2) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Bad join value ' + IntToStr(Join));
  if Count < 1 then
    { DOWNPORT: raise -> error code }
    raise EPyAssertionError.Create('');
  C := BlankCommand(Op, C0, R0, C1, R1);
  C.Weight := Weight;
  C.Color := Color;
  C.Cap := Cap;
  C.Join := Join;
  C.Count := Count;
  C.Dash := PdfBasics.Doubles(Dash);
  C.Space := Space;
  if PdfBasics.IsAuto(Space) then
    C.Space := Weight;
  Take(C);
end;

procedure TTableOrders.AddLinearGradient(C0, R0, C1, R1: Integer; X0, Y0,
  X1, Y1: Double; const Colors: array of TPdfColor; Extend: Boolean);
var
  C: TTableCommand;
begin
  C := BlankCommand('BACKGROUND', C0, R0, C1, R1);
  C.Kind := 'LINEARGRADIENT';
  C.Colors := CopyColors(Colors);
  C.Numbers := PdfBasics.Doubles([X0, Y0, X1, Y1]);
  C.Extend := Extend;
  Take(C);
end;

procedure TTableOrders.AddRadialGradient(C0, R0, C1, R1: Integer; X, Y,
  Radius: Double; const Reference: string;
  const Colors: array of TPdfColor; Extend: Boolean);
var
  C: TTableCommand;
begin
  if (Reference <> 'width') and (Reference <> 'height') and
    (Reference <> 'min') and (Reference <> 'max') then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Bad radius, ''' + Reference + '''');
  C := BlankCommand('BACKGROUND', C0, R0, C1, R1);
  C.Kind := 'RADIALGRADIENT';
  C.Text := Reference;
  C.Colors := CopyColors(Colors);
  C.Numbers := PdfBasics.Doubles([X, Y, Radius]);
  C.Extend := Extend;
  Take(C);
end;

{ ---- TTableStyle ---- }

constructor TTableStyle.Create(Parent: TTableStyle);
begin
  inherited Create;
  SpaceBefore := PDF_AUTO;
  SpaceAfter := PDF_AUTO;
  if Parent <> nil then
  begin
    FCommands := System.Copy(Parent.FCommands);
    SpaceBefore := Parent.SpaceBefore;
    SpaceAfter := Parent.SpaceAfter;
  end;
end;

procedure TTableStyle.Take(const C: TTableCommand);
begin
  Append(FCommands, C);
end;

procedure TDirectOrders.Take(const C: TTableCommand);
begin
  FTable.Order(C);
end;

{ ---- TCellStyle ---- }

constructor TCellStyle.Create;
begin
  inherited Create;
  FPlain := True;
  FontName := 'Helvetica';
  FontSize := 10;
  Leading := 12;
  LeftPadding := 6;
  RightPadding := 6;
  TopPadding := 3;
  BottomPadding := 3;
  Color := PdfColors.clBlack;
  Alignment := caLeft;
  VAlign := cvBottom;
end;

procedure TCellStyle.Assign(S: TCellStyle);
begin
  FPlain := S.FPlain;
  FontName := S.FontName;
  FontSize := S.FontSize;
  Leading := S.Leading;
  LeftPadding := S.LeftPadding;
  RightPadding := S.RightPadding;
  TopPadding := S.TopPadding;
  BottomPadding := S.BottomPadding;
  Color := S.Color;
  Alignment := S.Alignment;
  VAlign := S.VAlign;
  Href := S.Href;
  Destination := S.Destination;
end;

procedure TCellStyle.CopyFrom(S: TCellStyle);
begin
  if S.FOrigin <> nil then
    S := S.FOrigin;
  Assign(S);
  FOrigin := S;
end;

{ _setCellStyle }
procedure TCellStyle.Apply(const C: TTableCommand);

  function Number: Double;
  begin
    if Length(C.Numbers) = 0 then
      { DOWNPORT: raise -> error code }
      raise EPyIndexError.Create('no number for ' + C.Op);
    Result := C.Numbers[0];
  end;

begin
  if C.Op = 'FONT' then
  begin
    FontName := C.Text;
    if Length(C.Numbers) = 2 then
    begin
      FontSize := C.Numbers[0];
      Leading := C.Numbers[1];
    end;
  end
  else if (C.Op = 'FONTNAME') or (C.Op = 'FACE') then
    FontName := C.Text
  else if (C.Op = 'SIZE') or (C.Op = 'FONTSIZE') then
    FontSize := Number
  else if C.Op = 'LEADING' then
    Leading := Number
  else if C.Op = 'TEXTCOLOR' then
  begin
    Color := C.Color;
    FPlain := False;
    if not PdfColors.IsColor(Color) then
      Color := PdfColors.Rgb(0, 0, 0);
  end
  else if (C.Op = 'ALIGN') or (C.Op = 'ALIGNMENT') then
  begin
    if C.Text = 'LEFT' then
      Alignment := caLeft
    else if (C.Text = 'CENTER') or (C.Text = 'CENTRE') then
      Alignment := caCenter
    else if C.Text = 'RIGHT' then
      Alignment := caRight
    else if C.Text = 'DECIMAL' then
      Alignment := caDecimal
    else
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('Invalid justification ''' + C.Text +
        '''');
  end
  else if C.Op = 'VALIGN' then
  begin
    if C.Text = 'TOP' then
      VAlign := cvTop
    else if C.Text = 'MIDDLE' then
      VAlign := cvMiddle
    else if C.Text = 'BOTTOM' then
      VAlign := cvBottom
    else
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('Bad valign: ''' + C.Text + '''');
  end
  else if C.Op = 'LEFTPADDING' then
    LeftPadding := Number
  else if C.Op = 'RIGHTPADDING' then
    RightPadding := Number
  else if C.Op = 'TOPPADDING' then
    TopPadding := Number
  else if C.Op = 'BOTTOMPADDING' then
    BottomPadding := Number
  else if C.Op = 'HREF' then
    Href := C.Text
  else if C.Op = 'DESTINATION' then
    Destination := C.Text;
end;

{ ---- TTableRender ---- }

procedure TTableRender.StartTable(T: TTable);
begin
  { to be overridden }
end;

procedure TTableRender.StartBackground(T: TTable);
begin
  { to be overridden }
end;

procedure TTableRender.EndBackground(T: TTable);
begin
  { to be overridden }
end;

procedure TTableRender.StartRow(T: TTable; Row: Integer);
begin
  { to be overridden }
end;

procedure TTableRender.StartCell(T: TTable; Row, Col: Integer; X, Y,
  Width, Height: Double);
begin
  { to be overridden }
end;

procedure TTableRender.EndCell(T: TTable);
begin
  { to be overridden }
end;

procedure TTableRender.EndRow(T: TTable);
begin
  { to be overridden }
end;

procedure TTableRender.StartLines(T: TTable);
begin
  { to be overridden }
end;

procedure TTableRender.EndLines(T: TTable);
begin
  { to be overridden }
end;

procedure TTableRender.EndTable(T: TTable);
begin
  { to be overridden }
end;

{ ---- TTable: making it ---- }

constructor TTable.Create(Rows, Cols: Integer);
var
  I, J: Integer;
  D: TDirectOrders;
begin
  inherited Create;
  D := TDirectOrders.Create;
  D.FTable := Self;
  FDirect := D;
  FOwnStyles := TFPList.Create;
  if (Rows < 1) or (Cols < 1) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(Identity +
      ' must have at least a row and column');
  FRows := Rows;
  FCols := Cols;
  HAlign := alCenter;
  SplitByRow := True;
  LongTable := True;
  SetLength(FCells, Rows, Cols);
  SetLength(FStyles, Rows, Cols);
  for I := 0 to Rows - 1 do
    for J := 0 to Cols - 1 do
      FStyles[I, J] := NewStyle;
  SetLength(FArgW, Cols);
  SetLength(FArgH, Rows);
  for I := 0 to Rows - 1 do
    FArgH[I] := PDF_AUTO;
  FRowHeights := FArgH;
end;

constructor TTable.CreateFrom(const Data: array of TStringArray);
var
  I, J, N: Integer;
begin
  N := 0;
  for I := 0 to High(Data) do
    N := Max(N, Length(Data[I]));
  Create(Length(Data), N);
  for I := 0 to High(Data) do
    for J := 0 to High(Data[I]) do
      FCells[I, J].Text := Data[I][J];
end;

destructor TTable.Destroy;
var
  I: Integer;
begin
  if FOwnStyles <> nil then
    for I := 0 to FOwnStyles.Count - 1 do
      TCellStyle(FOwnStyles[I]).Free;
  FOwnStyles.Free;
  FDirect.Free;
  inherited Destroy;
end;

{ a style that this table frees }
function TTable.NewStyle: TCellStyle;
begin
  Result := TCellStyle.Create;
  FOwnStyles.Add(Result);
end;

function TTable.Identity: string;
begin
  Result := '<' + ClassName + ' ' + IntToStr(FRows) + ' rows x ' +
    IntToStr(FCols) + ' cols>...';
end;

procedure TTable.NeedCell(Row, Col: Integer);
begin
  if (Row < 0) or (Col < 0) or (Row >= FRows) or (Col >= FCols) then
    { DOWNPORT: raise -> error code }
    raise EPyIndexError.Create(Identity + ' has no cell in row ' +
      IntToStr(Row) + ', column ' + IntToStr(Col));
end;

function TTable.GetText(Row, Col: Integer): string;
begin
  NeedCell(Row, Col);
  Result := FCells[Row, Col].Text;
end;

procedure TTable.SetText(Row, Col: Integer; const S: string);
begin
  NeedCell(Row, Col);
  FCells[Row, Col] := TextCell(S);
end;

function TTable.GetCellStyle(Row, Col: Integer): TCellStyle;
begin
  NeedCell(Row, Col);
  Result := FStyles[Row, Col];
end;

procedure TTable.Put(Row, Col: Integer; F: TFlowable);
begin
  Put(Row, Col, [F]);
end;

procedure TTable.Put(Row, Col: Integer; const L: array of TFlowable);
var
  I: Integer;
  V: TTableCell;
begin
  V := TextCell('');
  V.IsList := True;
  for I := 0 to High(L) do
    AddPart(V, Keep(L[I]));
  NeedCell(Row, Col);
  FCells[Row, Col] := V;
end;

procedure TTable.SetColWidths(const W: array of const);
var
  I: Integer;
  T: TTableWidth;

  procedure Number(V: Double);
  begin
    T.Kind := twFixed;
    T.Value := V;
    if PdfBasics.IsAuto(V) then
      T.Kind := twAuto;
  end;

  procedure Word(const S: string);
  var
    P: string;
  begin
    P := Trim(S);
    if (P = '') or (P = 'auto') then
      T.Kind := twAuto
    else if P = '*' then
      T.Kind := twStar
    else
    begin
      T.Kind := twFixed;
      if P[Length(P)] = '%' then
      begin
        T.Kind := twPercent;
        SetLength(P, Length(P) - 1);
      end;
      if not TryStrToFloat(P, T.Value,
        PyTypes.InvariantFloatSettings) then
        { DOWNPORT: raise -> error code }
        raise EPyValueError.Create('Bad column width ''' + S + '''');
    end;
  end;

begin
  if Length(W) = 0 then
    { DOWNPORT: raise -> error code }
    raise EPyIndexError.Create('no column widths');
  T.Kind := twAuto;
  T.Value := 0;
  for I := 0 to FCols - 1 do
  begin
    if I <= High(W) then
      case W[I].VType of
        vtInteger:
          Number(W[I].VInteger);
        vtInt64:
          Number(W[I].VInt64^);
        vtExtended:
          Number(W[I].VExtended^);
        vtChar:
          Word(W[I].VChar);
        vtString:
          Word(W[I].VString^);
        vtAnsiString:
          Word(AnsiString(W[I].VAnsiString));
      else
        { DOWNPORT: raise -> error code }
        raise EPyTypeError.Create('a column width is a number or a text');
      end;
    FArgW[I] := T;
  end;
  FHaveWidths := False;
end;

procedure TTable.SetRowHeights(const H: array of Double);
var
  I: Integer;
begin
  if (Length(H) <> 1) and (Length(H) <> FRows) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(Identity + ' data error - ' +
      IntToStr(FRows) + ' rows in data but ' + IntToStr(Length(H)) +
      ' row heights');
  FArgH := nil;
  SetLength(FArgH, FRows);
  for I := 0 to FRows - 1 do
    if Length(H) = 1 then
      FArgH[I] := H[0]
    else
      FArgH[I] := H[I];
  FRowHeights := FArgH;
end;

procedure TTable.SetStyle(S: TTableStyle);
var
  I: Integer;
begin
  for I := 0 to High(S.FCommands) do
    Order(S.FCommands[I]);
  if PdfBasics.IsAuto(SpaceBefore) then
    SpaceBefore := S.SpaceBefore;
  if PdfBasics.IsAuto(SpaceAfter) then
    SpaceAfter := S.SpaceAfter;
end;

procedure TTable.SetCornerRadii(const R: array of Double);
var
  I: Integer;
begin
  FRadii := nil;
  if Length(R) = 0 then
    Exit;
  SetLength(FRadii, Max(4, Length(R)));
  for I := 0 to High(R) do
    FRadii[I] := R[I];
end;

procedure TTable.SetRowSplitRange(First, Last: Integer);
begin
  FHaveRange := True;
  FRangeFrom := First;
  FRangeTo := Last;
end;

procedure TTable.SetShadow(DX, DY: Double; const Inner,
  Outer: TPdfColor; Shades: Integer);
begin
  Shadow.Shown := True;
  Shadow.DX := DX;
  Shadow.DY := DY;
  Shadow.Inner := Inner;
  Shadow.Outer := Outer;
  Shadow.Shades := Shades;
end;

procedure TTable.NormRange(var C0, C1, R0, R1: Integer);
begin
  if C0 < 0 then
    C0 := C0 + FCols;
  if C1 < 0 then
    C1 := C1 + FCols;
  if R0 < 0 then
    R0 := R0 + FRows;
  if R1 < 0 then
    R1 := R1 + FRows;
  C0 := Max(0, C0);
  C1 := Min(FCols - 1, C1);
  R0 := Max(0, R0);
  R1 := Min(FRows - 1, R1);
end;

{ _addCommand }
procedure TTable.Order(const C: TTableCommand);
var
  C0, C1, R0, R1, I, J: Integer;
begin
  if (C.Op = 'BACKGROUND') or (C.Op = 'ROWBACKGROUNDS') or
    (C.Op = 'COLBACKGROUNDS') then
    Append(FFills, C)
  else if C.Op = 'SPAN' then
    Append(FSpans, C)
  else if C.Op = 'NOSPLIT' then
    Append(FNoSplits, C)
  else if IsLineOp(C.Op) then
    Append(FLines, C)
  else if IsSpecial(C.R0) then
  begin
    { those for a cut row have no effect in reportlab }
    if IsSplitRow(C.R0) then
      Append(FLate, C);
  end
  else
  begin
    C0 := C.C0;
    C1 := C.C1;
    R0 := C.R0;
    R1 := C.R1;
    NormRange(C0, C1, R0, R1);
    for I := R0 to R1 do
      for J := C0 to C1 do
        FStyles[I, J].Apply(C);
  end;
end;

{ ---- the size of the cells ---- }

{ _cellListProcess: what is after an indenter is moved in }
procedure TTable.Process(var Cell: TTableCell);
var
  Left, Right: Double;
  Inside: Boolean;
  I: Integer;
  F: TFlowable;
  N: TTableCell;
begin
  Inside := False;
  for I := 0 to High(Cell.Parts) do
    Inside := Inside or (Cell.Parts[I] is TIndenter);
  if not Inside then
    Exit;
  Inside := False;
  Left := 0;
  Right := 0;
  N := TextCell('');
  N.IsList := True;
  for I := 0 to High(Cell.Parts) do
  begin
    F := Cell.Parts[I];
    if F is TIndenter then
    begin
      Left := Left + TIndenter(F).Left;
      Right := Right + TIndenter(F).Right;
      Inside := True;
      if (Left < Double(1E-8)) and (Right < Double(1E-8)) then
      begin
        Inside := False;
        Left := 0;
        Right := 0;
      end;
    end
    else if Inside then
      AddPart(N, Keep(TListPart.Create(F, Left, Right)))
    else
      AddPart(N, F);
  end;
  Cell := N;
end;

{ _listCellGeom: how large the content is, and the heights (and widths)
  of its parts }
function TTable.CellSize(const V: TTableCell; W: Double; S: TCellStyle;
  out Ws: TDoubles; out Wo, Ho: Double; AH: Double): TDoubles;
var
  AW, Above, Below, First, T, Vw, Vh: Double;
  I: Integer;
  F: TFlowable;
begin
  Result := nil;
  Ws := nil;
  Wo := 0;
  Ho := 0;
  if not HasContent(V) then
    Exit;
  AW := W - S.LeftPadding - S.RightPadding;
  AH := AH - S.TopPadding - S.BottomPadding;
  if AW < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(Identity +
      ': flowable given negative availWidth=' + PdfBasics.FpStr(AW) +
      ' width=' + PdfBasics.FpStr(W) + ' - leftPadding=' +
      PdfBasics.FpStr(S.LeftPadding) + ' - rightPadding=' +
      PdfBasics.FpStr(S.RightPadding));
  if not V.IsList then
  begin
    Wo := CellMinWidth(V, S);
    Ho := Length(PyStr.Split(V.Text, #10)) * S.FontSize * Double(1.2);
    Exit;
  end;
  SetLength(Result, Length(V.Parts));
  SetLength(Ws, Length(V.Parts));
  T := 0;
  First := 0;
  Below := 0;
  for I := 0 to High(V.Parts) do
  begin
    F := V.Parts[I];
    F.WrapOn(Canvas, AW, AH, Vw, Vh);
    Above := F.GetSpaceBefore;
    Below := F.GetSpaceAfter;
    Ws[I] := Vw;
    Result[I] := Vh;
    Wo := Max(Wo, Vw);
    T := T + (Vh + Below + Above);
    if I = 0 then
      First := Above;
  end;
  Ho := T - First - Below;
end;

function TTable.CellSize(const V: TTableCell; W: Double; S: TCellStyle;
  out Wo, Ho: Double; AH: Double): TDoubles;
var
  Ws: TDoubles;
begin
  Result := CellSize(V, W, S, Ws, Wo, Ho, AH);
end;

function TTable.CellHeight(const V: TTableCell; W: Double;
  S: TCellStyle): Double;
var
  Wo: Double;
begin
  CellSize(V, W, S, Wo, Result);
end;

{ _listValueWidth }
function TTable.PartsWidth(const V: TTableCell): Double;
var
  I: Integer;
  W, H: Double;
begin
  Result := 0;
  for I := 0 to High(V.Parts) do
  begin
    V.Parts[I].WrapOn(Canvas, 72000, 72000, W, H);
    if I = 0 then
      Result := W
    else
      Result := Max(Result, W);
  end;
end;

{ _elementWidth }
function TTable.CellMinWidth(const V: TTableCell; S: TCellStyle): Double;
var
  I: Integer;
  W: Double;
  L: TStringArray;
begin
  Result := 0;
  if V.IsList then
  begin
    for I := 0 to High(V.Parts) do
    begin
      if not TFlowableX(V.Parts[I]).FixedWidth(W) then
        W := V.Parts[I].MinWidth;
      Result := Max(Result, W);
    end;
    Exit;
  end;
  L := PyStr.Split(V.Text, #10);
  for I := 0 to High(L) do
    Result := Max(Result, PdfFonts.StringWidth(L[I], S.FontName,
      S.FontSize));
end;

{ _canGetWidth }
function TTable.QuickWidth(const V: TTableCell): Boolean;
var
  I: Integer;
  W: Double;
begin
  Result := True;
  for I := 0 to High(V.Parts) do
    Result := Result and TFlowableX(V.Parts[I]).FixedWidth(W);
end;

{ _calc_pc: the widths; PDF_AUTO for those that must be found }
function TTable.FixedWidths(Avail: Double): TDoubles;
var
  I, Autos, Stars: Integer;
  S, W, F: Double;
begin
  Result := nil;
  SetLength(Result, FCols);
  S := Avail;
  W := 0;
  Autos := 0;
  Stars := 0;
  for I := 0 to FCols - 1 do
  begin
    Result[I] := FArgW[I].Value;
    case FArgW[I].Kind of
      twAuto:
        begin
          Inc(Autos);
          Result[I] := PDF_AUTO;
        end;
      twPercent:
        W := W + FArgW[I].Value;
      twStar:
        Inc(Stars);
      twFixed:
        S := S - FArgW[I].Value;
    end;
  end;
  S := Max(Double(0), S);
  F := S / Max(Double(100), W);
  for I := 0 to FCols - 1 do
    if FArgW[I].Kind = twPercent then
    begin
      Result[I] := Result[I] * F;
      S := S - Result[I];
    end;
  S := Max(Double(0), S);
  for I := 0 to FCols - 1 do
    if FArgW[I].Kind = twStar then
      if Autos = 0 then
        Result[I] := S / Stars
      else
        Result[I] := PDF_AUTO;
end;

{ _calcPreliminaryWidths: share the room if there are flowables whose
  width is not known. The new widths go to FArgW. }
procedure TTable.FindWidths(Avail: Double);
type
  TWish = record
    Missing, Least, Wanted: Double;
    Col: Integer;
  end;
var
  Known: array of Boolean;
  W, Least, Only: TDoubles;
  Wishes: array of TWish;
  Final: array of TWish;
  T: TWish;
  Defined, Percents, LeastTotal, Remaining, Weight, DefWanted: Double;
  Wanted, WantedTotal, Effective, Part, Fit, Adj, D, Size: Double;
  I, J, Undefined, Greedy: Integer;

  function Before(const A, B: TWish): Boolean;
  begin
    if A.Missing <> B.Missing then
      Result := A.Missing < B.Missing
    else if A.Least <> B.Least then
      Result := A.Least < B.Least
    else if A.Wanted <> B.Wanted then
      Result := A.Wanted < B.Wanted
    else
      Result := A.Col < B.Col;
  end;

  procedure Finish;
  var
    K: Integer;
  begin
    for K := 0 to FCols - 1 do
    begin
      FArgW[K].Kind := twFixed;
      FArgW[K].Value := W[K];
    end;
  end;

begin
  Known := nil;
  W := nil;
  Least := nil;
  Only := nil;
  Wishes := nil;
  Final := nil;
  SetLength(Known, FCols);
  SetLength(W, FCols);
  SetLength(Least, FCols);
  Defined := 0;
  Percents := 0;
  Undefined := 0;
  Greedy := 0;
  LeastTotal := 0;
  for J := 0 to FCols - 1 do
    case FArgW[J].Kind of
      twAuto:
        Inc(Undefined);
      twStar:
        begin
          Inc(Undefined);
          Inc(Greedy);
        end;
      twPercent:
        Percents := Percents + FArgW[J].Value;
      twFixed:
        Defined := Defined + FArgW[J].Value;
    end;
  for J := 0 to FCols - 1 do
  begin
    W[J] := FArgW[J].Value;
    Known[J] := FArgW[J].Kind = twFixed;
    if Known[J] then
      Continue;
    for I := 0 to FRows - 1 do
    begin
      Size := CellMinWidth(FCells[I, J], FStyles[I, J]);
      Size := Size + (FStyles[I, J].LeftPadding +
        FStyles[I, J].RightPadding);
      Least[J] := Max(Least[J], Size);
    end;
    LeastTotal := LeastTotal + Least[J];
    SetLength(Only, Length(Only) + 1);
    Only[High(Only)] := Least[J];
  end;
  Remaining := Avail - (LeastTotal + Defined);
  if Remaining > 0 then
  begin
    Percents := Percents + (Defined / Avail) * 100;
    if (Undefined > 0) and (Percents < 100) then
    begin
      if Greedy > 0 then
        Undefined := Greedy;
      Weight := (100 - Percents) / Undefined;
      Percents := 100;
      DefWanted := (Weight / Percents) * Avail;
    end
    else
      DefWanted := 1;
    WantedTotal := 0;
    Effective := Remaining;
    for J := 0 to FCols - 1 do
    begin
      if Known[J] then
        Continue;
      if FArgW[J].Kind = twPercent then
        Wanted := (FArgW[J].Value / Percents) * Avail
      else if (FArgW[J].Kind = twStar) or (Greedy = 0) then
        Wanted := DefWanted
      else
        Wanted := 1;
      { Python: not greedy and wanted or 1 }
      if (FArgW[J].Kind = twAuto) and (Wanted = 0) then
        Wanted := 1;
      if Wanted <= Least[J] then
        W[J] := Least[J]
      else
      begin
        T.Missing := Wanted - Least[J];
        T.Least := Least[J];
        T.Wanted := Wanted;
        T.Col := J;
        SetLength(Wishes, Length(Wishes) + 1);
        I := High(Wishes);
        while (I > 0) and Before(T, Wishes[I - 1]) do
        begin
          Wishes[I] := Wishes[I - 1];
          Dec(I);
        end;
        Wishes[I] := T;
        WantedTotal := WantedTotal + Wanted;
        Effective := Effective + Least[J];
      end;
    end;
    if Length(Wishes) > 0 then
    begin
      Part := Effective / WantedTotal;
      for I := 0 to High(Wishes) do
      begin
        T := Wishes[I];
        Fit := Part * T.Wanted;
        if Fit < T.Least then
        begin
          W[T.Col] := T.Least;
          WantedTotal := WantedTotal - T.Wanted;
          Effective := Effective - T.Least;
          if WantedTotal <> 0 then
            Part := Effective / WantedTotal;
        end
        else
        begin
          SetLength(Final, Length(Final) + 1);
          Final[High(Final)] := T;
        end;
      end;
      for I := 0 to High(Final) do
      begin
        Fit := Part * Final[I].Wanted;
        if Fit < Final[I].Least then
          { DOWNPORT: raise -> error code }
          raise EPyAssertionError.Create('');
        W[Final[I].Col] := Fit;
      end;
    end;
    Finish;
    Exit;
  end;
  if Percents > 0 then
  begin
    LeastTotal := Total(Only, 0, Length(Only));
    Remaining := Avail - (Defined + LeastTotal);
  end;
  if (Remaining < 0) and (Defined * Double(0.02) + Remaining >= 0) then
  begin
    Adj := -Remaining / Defined;
    for J := 0 to FCols - 1 do
      if Known[J] then
      begin
        D := Adj * W[J];
        W[J] := W[J] - D;
      end;
    Adj := 1;
  end
  else
  begin
    Remaining := Avail - Defined;
    Adj := 1;
    if Remaining > 0 then
      Adj := Remaining / LeastTotal;
  end;
  for J := 0 to FCols - 1 do
    if not Known[J] then
      W[J] := Least[J] * Adj;
  Finish;
end;

{ _calc_width }
procedure TTable.CalcWidth(Avail: Double; const Given: TDoubles);
var
  W, W0: TDoubles;
  I, J: Integer;
  T, Most: Double;
  Needs: TSpanNeeds;
  Joined, Hidden: Boolean;
begin
  if FHaveWidths then
    Exit;
  if Given <> nil then
    W := Given
  else
    W := FixedWidths(Avail);
  Needs := nil;
  W0 := System.Copy(W);
  for J := 0 to FCols - 1 do
  begin
    if not PdfBasics.IsAuto(W[J]) then
      Continue;
    Most := 0;
    for I := 0 to FRows - 1 do
    begin
      Joined := FSpans <> nil;
      Hidden := Joined and FColSpan[J, I] and
        not FSpanRanges[J, I].First;
      if Hidden then
        T := 0
      else
      begin
        T := CellMinWidth(FCells[I, J], FStyles[I, J]);
        T := T + (FStyles[I, J].LeftPadding +
          FStyles[I, J].RightPadding);
        if Joined and FSpanRanges[J, I].First and
          (FSpanRanges[J, I].C0 <> FSpanRanges[J, I].C1) then
        begin
          Need(Needs, FSpanRanges[J, I].C0, FSpanRanges[J, I].C1, T);
          T := 0;
        end;
      end;
      if T > Most then
        Most := T;
    end;
    W[J] := Most;
  end;
  if Length(Needs) > 0 then
    SpanFixDim(W0, W, Needs);
  FColWidths := W;
  FColPos := nil;
  SetLength(FColPos, FCols + 1);
  T := 0;
  for J := 0 to FCols - 1 do
  begin
    T := T + W[J];
    FColPos[J + 1] := T;
  end;
  FTableW := T;
  FHaveWidths := True;
end;

{ _calc_height }
procedure TTable.CalcHeight(AvailH, Avail: Double;
  const Given: TDoubles);
var
  W, H, H0: TDoubles;
  Needs: TSpanNeeds;
  I, J, K, HMax, LastSpan: Integer;
  CellW, Dw, T, Most, Sum, C, Y: Double;
  Joined, Shown, Auto: Boolean;
  S: TCellStyle;
begin
  H := FArgH;
  if Given <> nil then
    W := Given
  else
    W := FixedWidths(Avail);
  HMax := FRows;
  Auto := False;
  for I := 0 to FRows - 1 do
    Auto := Auto or PdfBasics.IsAuto(H[I]);
  if Auto then
  begin
    H0 := H;
    H := System.Copy(H);
    FRowHeights := H;
    Needs := nil;
    Joined := FSpans <> nil;
    for I := 0 to FRows - 1 do
    begin
      if not PdfBasics.IsAuto(H[I]) then
        Continue;
      Most := 0;
      for J := 0 to FCols - 1 do
      begin
        Shown := not Joined or FSpanRanges[J, I].First;
        if Joined and FRowSpan[J, I] and not Shown then
          Continue;
        S := FStyles[I, J];
        if FCells[I, J].IsList then
        begin
          Process(FCells[I, J]);
          CellW := W[J];
          if PdfBasics.IsAuto(CellW) then
          begin
            if not QuickWidth(FCells[I, J]) then
              { DOWNPORT: raise -> error code }
              raise EPyValueError.Create('Flowable ' +
                FCells[I, J].Parts[0].Identity + ' in cell(' +
                IntToStr(I) + ',' + IntToStr(J) +
                ') can''t have auto width'#10 + Identity);
            CellW := 0;
          end;
          if Joined and FColSpan[J, I] then
          begin
            if not Shown then
              Continue;
            CellW := Max(FColPos[FSpanRanges[J, I].C1 + 1] -
              FColPos[FSpanRanges[J, I].C0], CellW);
          end;
          if CellW = 0 then
            CellW := PartsWidth(FCells[I, J]);
          CellSize(FCells[I, J], CellW, S, Dw, T);
        end
        else
        begin
          T := S.Leading;
          if T = 0 then
            T := Double(1.2) * S.FontSize;
          T := T * Length(PyStr.Split(FCells[I, J].Text, #10));
        end;
        T := T + (S.BottomPadding + S.TopPadding);
        if Joined and Shown and
          (FSpanRanges[J, I].R0 <> FSpanRanges[J, I].R1) then
        begin
          Need(Needs, FSpanRanges[J, I].R0, FSpanRanges[J, I].R1, T);
          T := 0;
        end;
        if T > Most then
          Most := T;
      end;
      if I < Length(MinRowHeights) then
        Most := Max(MinRowHeights[I], Most);
      H[I] := Most;
      if LongTable then
      begin
        HMax := I + 1;
        if (Length(Needs) > 0) and (Total(H, 0, HMax) > AvailH) then
        begin
          LastSpan := 0;
          for K := 0 to High(Needs) do
            LastSpan := Max(LastSpan, Needs[K].Till);
          if HMax > LastSpan then
            Break;
        end;
      end;
    end;
    Auto := False;
    for I := 0 to FRows - 1 do
      Auto := Auto or PdfBasics.IsAuto(H[I]);
    if not Auto then
      HMax := FRows;
    if Length(Needs) > 0 then
      SpanFixDim(H0, H, Needs);
    FRowHeights := H;
  end;
  FRowPos := nil;
  SetLength(FRowPos, HMax + 1);
  Sum := 0;
  C := 0;
  for I := HMax - 1 downto 0 do
  begin
    FRowPos[I + 1] := Sum;
    Y := H[I] - C;
    T := Sum + Y;
    C := (T - Sum) - Y;
    Sum := T;
  end;
  FRowPos[0] := Sum;
  FTableH := Sum;
  FHMax := HMax;
end;

{ _calcSpanRanges and _calcNoSplitRanges }
procedure TTable.FindRanges(const L: TTableCommands;
  out R: TTableRanges);
var
  X, Y, I, X0, X1, Y0, Y1: Integer;
  Spans: Boolean;

  procedure Swap(var A, B: Integer);
  var
    T: Integer;
  begin
    T := A;
    A := B;
    B := T;
  end;

begin
  Spans := L = FSpans;
  R := nil;
  SetLength(R, FCols, FRows);
  for X := 0 to FCols - 1 do
    for Y := 0 to FRows - 1 do
    begin
      R[X, Y].First := True;
      R[X, Y].C0 := X;
      R[X, Y].C1 := X;
      R[X, Y].R0 := Y;
      R[X, Y].R1 := Y;
    end;
  if Spans then
  begin
    FColSpan := nil;
    SetLength(FColSpan, FCols, FRows);
    FRowSpan := nil;
    SetLength(FRowSpan, FCols, FRows);
  end
  else
  begin
    FRowNoSplit := nil;
    SetLength(FRowNoSplit, FCols, FRows);
  end;
  for I := 0 to High(L) do
  begin
    X0 := L[I].C0;
    X1 := L[I].C1;
    Y0 := L[I].R0;
    Y1 := L[I].R1;
    if X0 < 0 then
      X0 := X0 + FCols;
    if X1 < 0 then
      X1 := X1 + FCols;
    if Y0 < 0 then
      Y0 := Y0 + FRows;
    if Y1 < 0 then
      Y1 := Y1 + FRows;
    if X0 > X1 then
      Swap(X0, X1);
    if Y0 > Y1 then
      Swap(Y0, Y1);
    if (X0 = X1) and (Y0 = Y1) then
      Continue;
    if (X0 < 0) or (Y0 < 0) or (X1 >= FCols) or (Y1 >= FRows) then
      { DOWNPORT: raise -> error code }
      raise EPyIndexError.Create('spanning problem in ' + Identity);
    for Y := Y0 to Y1 do
      for X := X0 to X1 do
      begin
        if Spans then
        begin
          if X0 <> X1 then
            FColSpan[X, Y] := True;
          if Y0 <> Y1 then
            FRowSpan[X, Y] := True;
        end
        else if Y0 <> Y1 then
          FRowNoSplit[X, Y] := True;
        R[X, Y].First := False;
      end;
    R[X0, Y0].First := True;
    R[X0, Y0].C0 := X0;
    R[X0, Y0].C1 := X1;
    R[X0, Y0].R0 := Y0;
    R[X0, Y0].R1 := Y1;
  end;
end;

{ _calcSpanRects }
procedure TTable.CalcRects;
var
  X, Y, K, Lim: Integer;
  R: TTableRange;
begin
  if FHaveRects and (not LongTable or (FHMax = FHMaxRects)) then
    Exit;
  if FRects = nil then
    SetLength(FRects, FCols, FRows);
  FHBlocks := nil;
  FVBlocks := nil;
  Lim := High(FRowPos);
  for X := 0 to FCols - 1 do
    for Y := 0 to FRows - 1 do
    begin
      R := FSpanRanges[X, Y];
      if not R.First then
      begin
        FRects[X, Y].State := 1;
        Continue;
      end;
      if R.R1 >= Lim then
        Continue;
      for K := R.C0 + 1 to R.C1 do
        AddBlock(FVBlocks, FColPos[K], FRowPos[R.R1 + 1],
          FRowPos[R.R0]);
      for K := R.R0 + 1 to R.R1 do
        AddBlock(FHBlocks, FRowPos[K], FColPos[R.C0],
          FColPos[R.C1 + 1]);
      FRects[X, Y].State := 2;
      FRects[X, Y].X := FColPos[R.C0];
      FRects[X, Y].Y := FRowPos[R.R1 + 1];
      FRects[X, Y].W := FColPos[R.C1 + 1] - FRects[X, Y].X;
      FRects[X, Y].H := FRowPos[R.R0] - FRects[X, Y].Y;
    end;
  FHaveRects := True;
  FHMaxRects := FHMax;
end;

procedure TTable.Calc(Avail, AvailH: Double);
var
  I, J: Integer;
  Auto, Find: Boolean;
  W: TDoubles;
begin
  W := nil;
  Auto := False;
  if not FHaveWidths then
    for J := 0 to FCols - 1 do
      Auto := Auto or (FArgW[J].Kind in [twAuto, twStar]);
  if Auto then
  begin
    Find := False;
    for I := 0 to FRows - 1 do
      for J := 0 to FCols - 1 do
        Find := Find or not QuickWidth(FCells[I, J]);
    if Find then
    begin
      FindWidths(Avail);
      W := FixedWidths(Avail);
    end;
  end;
  if FSpans <> nil then
  begin
    FindRanges(FSpans, FSpanRanges);
    Auto := False;
    for I := 0 to FRows - 1 do
      Auto := Auto or PdfBasics.IsAuto(FArgH[I]);
    if Auto then
      CalcWidth(Avail, W);
  end;
  if FNoSplits <> nil then
    FindRanges(FNoSplits, FNoSplitRanges);
  CalcHeight(AvailH, Avail, W);
  CalcWidth(Avail, W);
  if FSpans <> nil then
    CalcRects;
end;

procedure TTable.Wrap(AvailWidth, AvailHeight: Double;
  out W, H: Double);
begin
  Calc(AvailWidth, AvailHeight);
  Width := FTableW;
  Height := FTableH;
  W := FTableW;
  H := FTableH;
end;

function TTable.MinWidth: Double;
var
  I, J: Integer;
  Most: Double;
begin
  Result := 0;
  for J := 0 to FCols - 1 do
    if FArgW[J].Kind = twFixed then
      Result := Result + FArgW[J].Value
    else
    begin
      Most := 0;
      for I := 0 to FRows - 1 do
        Most := Max(Most, CellMinWidth(FCells[I, J], FStyles[I, J]) +
          FStyles[I, J].LeftPadding + FStyles[I, J].RightPadding);
      Result := Result + Most;
    end;
end;

{ ---- drawing ---- }

procedure TTable.PrepLine(Weight: Double; const Color: TPdfColor);
begin
  if PdfColors.IsColor(Color) and
    not PdfColors.SameColor(Color, FCurColor) then
  begin
    Canvas.SetStrokeColor(Color);
    FCurColor := Color;
  end;
  if (Weight <> 0) and (Weight <> FCurWeight) then
  begin
    Canvas.SetLineWidth(Weight);
    FCurWeight := Weight;
  end;
end;

{ a line, or something for the round corners }
procedure TTable.OneLine(Upright: Boolean; From, Till, At: Double);
var
  L: TTableCornerLine;
begin
  if Upright then
  begin
    L.XS := At;
    L.YS := From;
    L.XE := At;
    L.YE := Till;
  end
  else
  begin
    L.XS := From;
    L.YS := At;
    L.XE := Till;
    L.YE := At;
  end;
  if FRounded and (((L.XS = L.XE) and ((L.XS >= FRX1) or
    (L.XS <= FRX0))) or ((L.YS = L.YE) and ((L.YS >= FRY1) or
    (L.YS <= FRY0)))) then
  begin
    L.Weight := FLine.Weight;
    L.Color := FLine.Color;
    L.Cap := FLine.Cap;
    L.Join := FLine.Join;
    L.Dash := FLine.Dash;
    SetLength(FCornerLines, Length(FCornerLines) + 1);
    FCornerLines[High(FCornerLines)] := L;
  end
  else
    Canvas.Line(L.XS, L.YS, L.XE, L.YE);
end;

{ _multiLine }
procedure TTable.ManyLines(Upright: Boolean; From, Till, At: Double);
var
  I: Integer;
  Step: Double;
begin
  if FLine.Count = 1 then
  begin
    OneLine(Upright, From, Till, At);
    Exit;
  end;
  Step := FLine.Weight + FLine.Space;
  At := At + 0.5 * (FLine.Count - 1) * Step;
  for I := 1 to FLine.Count do
  begin
    OneLine(Upright, From, Till, At);
    At := At - Step;
  end;
end;

{ _hLine: not through joined cells }
procedure TTable.BlockedLine(Upright: Boolean; From, Till, At: Double);
var
  L: TTableBlocks;
  I, First, Last: Integer;
begin
  if Upright then
    L := FVBlocks
  else
    L := FHBlocks;
  First := 0;
  while (First < Length(L)) and (L[First].At <> At) do
    Inc(First);
  Last := First;
  while (Last < Length(L)) and (L[Last].At = At) do
    Inc(Last);
  Dec(Last);
  if (Last < First) or (From >= L[Last].Till - Double(FUZZ)) or
    (Till <= L[First].From + Double(FUZZ)) then
  begin
    ManyLines(Upright, From, Till, At);
    Exit;
  end;
  I := First;
  while (From < Till - Double(FUZZ)) and (I <= Last) do
  begin
    if (L[I].Till <= From + Double(FUZZ)) or
      (L[I].From >= Till - Double(FUZZ)) then
    begin
      Inc(I);
      Continue;
    end;
    if L[I].From > From then
      ManyLines(Upright, From, L[I].From, At);
    From := Min(Till, L[I].Till);
  end;
  if From < Till - Double(FUZZ) then
    ManyLines(Upright, From, Till, At);
end;

{ _drawHLines: above the rows }
procedure TTable.Across(C0, R0, C1, R1: Integer);
var
  I: Integer;
begin
  C1 := Min(C1 + 1, FCols);
  R1 := Min(R1, High(FRowPos));
  if (C1 - C0 < 1) or (R1 < R0) then
    Exit;
  PrepLine(FLine.Weight, FLine.Color);
  for I := R0 to R1 do
    BlockedLine(False, FColPos[C0], FColPos[C1], FRowPos[I]);
end;

{ _drawVLines: at the left of the columns }
procedure TTable.Upright(C0, R0, C1, R1: Integer);
var
  I: Integer;
begin
  R1 := Min(R1 + 1, High(FRowPos));
  C1 := Min(C1, FCols);
  if (R1 - R0 < 1) or (C1 < C0) then
    Exit;
  PrepLine(FLine.Weight, FLine.Color);
  for I := C0 to C1 do
    BlockedLine(True, FRowPos[R1], FRowPos[R0], FColPos[I]);
end;

procedure TTable.DrawLines;
var
  I, C0, C1, R0, R1, Cap, Join: Integer;
  Dash: TDoubles;
  Op: string;

  procedure Box;
  begin
    Across(C0, R0, C1, R0);
    Across(C0, R1 + 1, C1, R1 + 1);
    Upright(C0, R0, C0, R1);
    Upright(C1 + 1, R0, C1 + 1, R1);
  end;

  procedure Inner;
  begin
    Across(C0, R0 + 1, C1, R1);
    Upright(C0 + 1, R0, C1, R1);
  end;

begin
  Cap := -1;
  Join := -1;
  Dash := nil;
  Canvas.SaveState;
  for I := 0 to High(FLines) do
  begin
    FLine := FLines[I];
    if IsSpecial(FLine.R0) then
      Continue;
    if (FLine.Cap >= 0) and (FLine.Cap <> Cap) then
    begin
      Cap := FLine.Cap;
      Canvas.SetLineCap(Cap);
    end;
    if not SameDash(FLine.Dash, Dash) then
    begin
      Dash := FLine.Dash;
      Canvas.SetDash(Dash);
    end;
    if (FLine.Join >= 0) and (FLine.Join <> Join) then
    begin
      Join := FLine.Join;
      Canvas.SetLineJoin(Join);
    end;
    C0 := FLine.C0;
    C1 := FLine.C1;
    R0 := FLine.R0;
    R1 := FLine.R1;
    NormRange(C0, C1, R0, R1);
    Op := FLine.Op;
    if Op = 'GRID' then
    begin
      Box;
      Inner;
    end
    else if Op = 'INNERGRID' then
      Inner
    else if Op = 'LINEBELOW' then
      Across(C0, R0 + 1, C1, R1 + 1)
    else if Op = 'LINEABOVE' then
      Across(C0, R0, C1, R1)
    else if Op = 'LINEBEFORE' then
      Upright(C0, R0, C1, R1)
    else if Op = 'LINEAFTER' then
      Upright(C0 + 1, R0, C1 + 1, R1)
    else
      Box;
  end;
  Canvas.RestoreState;
  FCurColor := PdfColors.NoColor;
end;

{ below 0 is counted from the end, as in Python }
function Item(const L: TDoubles; I: Integer): Double;
begin
  if I < 0 then
    I := I + Length(L);
  if (I < 0) or (I >= Length(L)) then
    { DOWNPORT: raise -> error code }
    raise EPyIndexError.Create('list index out of range');
  Result := L[I];
end;

{ _drawBkgrnd }
procedure TTable.DrawFills;
var
  I, K, C0, C1, R0, R1: Integer;
  C: TTableCommand;
  X0, Y0, W, H, Half, Ref: Double;
  Back: TPdfColorArray;
  P: TPdfPath;
  Col: TPdfColor;

  procedure OneCell;
  begin
    if (C0 = C1) and (R0 = R1) and FHaveRects and (C0 >= 0) and
      (C0 < FCols) and (R0 >= 0) and (R0 < FRows) and
      (FRects[C0, R0].State = 2) then
    begin
      X0 := FRects[C0, R0].X;
      Y0 := FRects[C0, R0].Y;
      W := FRects[C0, R0].W;
      H := FRects[C0, R0].H;
    end;
  end;

begin
  for I := 0 to High(FFills) do
  begin
    C := FFills[I];
    if IsSpecial(C.R0) then
      Continue;
    C0 := C.C0;
    C1 := C.C1;
    R0 := C.R0;
    R1 := C.R1;
    if C0 < 0 then
      C0 := C0 + FCols;
    if C1 < 0 then
      C1 := C1 + FCols;
    if R0 < 0 then
      R0 := R0 + FRows;
    if R1 < 0 then
      R1 := R1 + FRows;
    X0 := Item(FColPos, C0);
    Y0 := Item(FRowPos, R0);
    W := Item(FColPos, Min(C1 + 1, FCols)) - X0;
    H := Item(FRowPos, Min(R1 + 1, FRows)) - Y0;
    if C.Fill <> nil then
      C.Fill(Self, Canvas, X0, Y0, W, H)
    else if (C.Op = 'ROWBACKGROUNDS') or (C.Op = 'COLBACKGROUNDS') then
    begin
      Back := C.Colors;
      if Length(Back) = 0 then
        Back := CopyColors([C.Color]);
      if C.Op = 'ROWBACKGROUNDS' then
        for K := R0 to R1 do
        begin
          Col := Back[(K - R0) mod Length(Back)];
          H := Item(FRowHeights, K);
          if PdfColors.IsColor(Col) then
          begin
            Canvas.SetFillColor(Col);
            Canvas.Rect(X0, Y0, W, -H, False, True);
          end;
          Y0 := Y0 - H;
        end
      else
        for K := C0 to C1 do
        begin
          Col := Back[(K - C0) mod Length(Back)];
          W := Item(FColWidths, K);
          if PdfColors.IsColor(Col) then
          begin
            Canvas.SetFillColor(Col);
            Canvas.Rect(X0, Y0, W, H, False, True);
          end;
          X0 := X0 + W;
        end;
    end
    else if C.Kind <> '' then
    begin
      OneCell;
      Canvas.SaveState;
      P := Canvas.BeginPath;
      try
        P.Rect(X0, Y0, W, H);
        Canvas.ClipPath(P, False);
      finally
        P.Free;
      end;
      SetLength(Back, Length(C.Colors));
      for K := 0 to High(Back) do
        Back[K] := C.Colors[High(Back) - K];
      if C.Kind = 'HORIZONTAL' then
        Canvas.LinearGradient(X0, Y0, X0 + W, Y0, C.Colors, [], False)
      else if C.Kind = 'HORIZONTAL2' then
      begin
        Half := X0 + W / 2;
        Canvas.LinearGradient(X0, Y0, Half, Y0, C.Colors, [], False);
        Canvas.LinearGradient(Half, Y0, X0 + W, Y0, Back, [], False);
      end
      else if C.Kind = 'VERTICAL2' then
      begin
        Half := Y0 + H / 2;
        Canvas.LinearGradient(X0, Y0, X0, Half, C.Colors, [], False);
        Canvas.LinearGradient(X0, Half, X0, Y0 + H, Back, [], False);
      end
      else if C.Kind = 'VERTICAL' then
        Canvas.LinearGradient(X0, Y0, X0, Y0 + H, C.Colors, [], False)
      else if C.Kind = 'LINEARGRADIENT' then
        Canvas.LinearGradient(X0 + C.Numbers[0] * W,
          Y0 + C.Numbers[1] * H, X0 + C.Numbers[2] * W,
          Y0 + C.Numbers[3] * H, C.Colors, [], C.Extend)
      else
      begin
        if C.Text = 'width' then
          Ref := W
        else if C.Text = 'height' then
          Ref := H
        else if C.Text = 'min' then
          Ref := Min(W, H)
        else
          Ref := Max(W, H);
        Canvas.RadialGradient(X0 + C.Numbers[0] * W,
          Y0 + C.Numbers[1] * H, C.Numbers[2] * Ref, C.Colors, [],
          C.Extend);
      end;
      Canvas.RestoreState;
    end
    else if PdfColors.IsColor(C.Color) then
    begin
      OneCell;
      Canvas.SetFillColor(C.Color);
      Canvas.Rect(X0, Y0, W, H, False, True);
    end;
  end;
end;

procedure TTable.DrawCell(const V: TTableCell; S: TCellStyle; X, Y, W,
  H: Double);
var
  Cur: TCellStyle;
  Ws, Hs: TDoubles;
  Vw, Vh, Px, Py: Double;
  I: Integer;
  F: TFlowable;
  L: TStringArray;
begin
  if FCurStyle <> S then
  begin
    Cur := FCurStyle;
    if (Cur = nil) or (S.FPlain <> Cur.FPlain) or
      not PdfColors.SameColor(S.Color, Cur.Color) then
      Canvas.SetFillColor(S.Color);
    if (Cur = nil) or (S.Leading <> Cur.Leading) or
      (S.FontName <> Cur.FontName) or (S.FontSize <> Cur.FontSize) then
      Canvas.SetFont(S.FontName, S.FontSize, S.Leading);
    FCurStyle := S;
  end;
  if V.IsList then
  begin
    Hs := CellSize(V, W, S, Ws, Vw, Vh, H);
    case S.VAlign of
      cvTop:
        Py := Y + H - S.TopPadding;
      cvBottom:
        Py := Y + S.BottomPadding + Vh;
    else
      Py := Y + (H + S.BottomPadding - S.TopPadding + Vh) / 2;
    end;
    if Length(V.Parts) > 0 then
      Py := Py + V.Parts[0].GetSpaceBefore;
    for I := 0 to High(V.Parts) do
    begin
      F := V.Parts[I];
      Px := X + S.LeftPadding;
      case S.Alignment of
        caLeft:
          ;
        caRight:
          Px := X + W - S.RightPadding - Ws[I];
        caCenter:
          Px := X + (W + S.LeftPadding - S.RightPadding - Ws[I]) / 2;
      else
        { DOWNPORT: raise -> error code }
        raise EPyValueError.Create(
          'Invalid justification ''DECIMAL'' for ' + F.ClassName);
      end;
      Py := Py - F.GetSpaceBefore;
      Py := Py - Hs[I];
      F.DrawOn(Canvas, Px, Py);
      Py := Py - F.GetSpaceAfter;
    end;
  end
  else
  begin
    L := PyStr.Split(V.Text, #10);
    case S.Alignment of
      caLeft:
        Px := X + S.LeftPadding;
      caCenter:
        Px := X + (W + S.LeftPadding - S.RightPadding) * 0.5;
    else
      Px := X + W - S.RightPadding;
    end;
    case S.VAlign of
      cvBottom:
        Py := Y + S.BottomPadding + Length(L) * S.Leading - S.FontSize;
      cvTop:
        Py := Y + H - S.TopPadding - S.FontSize;
    else
      Py := Y + (S.BottomPadding + H - S.TopPadding +
        Length(L) * S.Leading) / 2 - S.FontSize;
    end;
    for I := 0 to High(L) do
    begin
      case S.Alignment of
        caLeft:
          Canvas.DrawString(Px, Py, L[I]);
        caCenter:
          Canvas.DrawCentredString(Px, Py, L[I]);
        caRight:
          Canvas.DrawRightString(Px, Py, L[I]);
        caDecimal:
          Canvas.DrawAlignedString(Px, Py, L[I]);
      end;
      Py := Py - S.Leading;
    end;
  end;
  if S.Href <> '' then
    Canvas.LinkURL(S.Href, [X, Y, X + W, Y + H], True);
  if S.Destination <> '' then
    Canvas.LinkRect('', S.Destination, [X, Y, X + W, Y + H], True, 0,
      PdfColors.NoColor, []);
end;

{ _makeRoundedCornersClip }
procedure TTable.RoundCorners(Clip: Boolean);
var
  P: TPdfPath;
  Most: Double;
  I: Integer;
begin
  FRounded := False;
  FCornerLines := nil;
  Most := 0;
  for I := 0 to High(FRadii) do
    Most := Max(Most, FRadii[I]);
  if Most <= Double(FUZZ) then
    Exit;
  FCorner[0] := Min(Min(FRowHeights[0], FColWidths[0]), FRadii[0]);
  FCorner[1] := Min(Min(FRowHeights[0], FColWidths[FCols - 1]),
    FRadii[1]);
  FCorner[2] := Min(Min(FRowHeights[FRows - 1], FColWidths[0]),
    FRadii[2]);
  FCorner[3] := Min(Min(FRowHeights[FRows - 1], FColWidths[FCols - 1]),
    FRadii[3]);
  FRX0 := FColPos[0];
  FRY0 := FRowPos[FRows];
  FRX1 := FColPos[FCols];
  FRY1 := FRowPos[0];
  FRounded := True;
  P := Canvas.BeginPath;
  try
    P.RoundRect(FRX0, FRY0, FRX1 - FRX0, FRY1 - FRY0, FCorner);
    if Clip then
    begin
      Canvas.AddLiteral('%begin table rect clip');
      Canvas.ClipPath(P, False);
      Canvas.AddLiteral('%end table rect clip');
    end
    else
      Canvas.DrawPath(P, False, True);
  finally
    P.Free;
  end;
end;

{ _makeShadow }
procedure TTable.DrawShadow;
var
  I: Integer;
  Old: TDoubles;
  Step, At: Double;
begin
  if not Shadow.Shown then
    Exit;
  Old := FRadii;
  if Old = nil then
    FRadii := PdfBasics.Doubles([0.01, 0.01, 0.01, 0.01]);
  try
    Step := 1 / (Shadow.Shades + 0.5);
    At := 0;
    for I := Shadow.Shades downto 1 do
    begin
      Canvas.SaveState;
      Canvas.Translate(I * (Shadow.DX / Shadow.Shades),
        I * (Shadow.DY / Shadow.Shades));
      Canvas.SetFillColor(PdfColors.LinearlyInterpolated(Shadow.Outer,
        Shadow.Inner, 0, 1, At));
      RoundCorners(False);
      At := At + Step;
      Canvas.RestoreState;
    end;
    Canvas.SaveState;
    Canvas.SetFillColor(PdfColors.clWhite);
    RoundCorners(False);
    Canvas.RestoreState;
  finally
    FRadii := Old;
  end;
end;

type
  TCurve = array[0..3] of record
    X, Y: Double;
  end;

{ _quadrantDef: the first or the second half of a corner, from the left to
  the right or from the bottom to the top }
function CornerCurve(Right, Top: Boolean; X, Y, R: Double;
  FirstHalf, Up: Boolean): TCurve;
var
  T: Double;
  P: TCurve;
  Q0X, Q0Y, Q1X, Q1Y, Q2X, Q2Y, R0X, R0Y, R1X, R1Y: Double;

  procedure Put(I: Integer; AX, AY: Double);
  begin
    P[I].X := AX;
    P[I].Y := AY;
  end;

  procedure Turn;
  var
    Q: TCurve;
    I: Integer;
  begin
    Q := P;
    for I := 0 to 3 do
      P[I] := Q[3 - I];
  end;

begin
  T := Double(0.4472) * R;
  if Right and not Top then
  begin
    Put(0, X - R, Y);
    Put(1, X - T, Y);
    Put(2, X, Y + T);
    Put(3, X, Y + R);
  end
  else if Right then
  begin
    Put(0, X, Y - R);
    Put(1, X, Y - T);
    Put(2, X - T, Y);
    Put(3, X - R, Y);
  end
  else if Top then
  begin
    Put(0, X + R, Y);
    Put(1, X + T, Y);
    Put(2, X, Y - T);
    Put(3, X, Y - R);
  end
  else
  begin
    Put(0, X, Y + R);
    Put(1, X, Y + T);
    Put(2, X + T, Y);
    Put(3, X + R, Y);
  end;
  if (not Up and (P[0].X > P[3].X)) or (Up and (P[0].Y > P[3].Y)) then
    Turn;
  Q0X := 0.5 * (P[0].X + P[1].X);
  Q0Y := 0.5 * (P[0].Y + P[1].Y);
  Q1X := 0.5 * (P[1].X + P[2].X);
  Q1Y := 0.5 * (P[1].Y + P[2].Y);
  Q2X := 0.5 * (P[2].X + P[3].X);
  Q2Y := 0.5 * (P[2].Y + P[3].Y);
  R0X := 0.5 * (Q0X + Q1X);
  R0Y := 0.5 * (Q0Y + Q1Y);
  R1X := 0.5 * (Q1X + Q2X);
  R1Y := 0.5 * (Q1Y + Q2Y);
  if FirstHalf then
  begin
    Put(1, Q0X, Q0Y);
    Put(2, R0X, R0Y);
    Put(3, 0.5 * (R0X + R1X), 0.5 * (R0Y + R1Y));
  end
  else
  begin
    Put(0, 0.5 * (R0X + R1X), 0.5 * (R0Y + R1Y));
    Put(1, R1X, R1Y);
    Put(2, Q2X, Q2Y);
  end;
  Result := P;
end;

{ _restoreRoundingObscuredLines }
procedure TTable.DrawCorners;
var
  I, Cap, Join: Integer;
  Dash: TDoubles;
  L: TTableCornerLine;
  P: TPdfPath;
  Upper, AtRight, Has0, Has1, Straight: Boolean;
  R0, R1: Double;
  A, B: TCurve;
begin
  if Length(FCornerLines) = 0 then
    Exit;
  Canvas.SaveState;
  Cap := -1;
  Join := -1;
  Dash := nil;
  FCurWeight := 0;
  FCurColor := PdfColors.NoColor;
  for I := 0 to High(FCornerLines) do
  begin
    L := FCornerLines[I];
    if (L.Cap >= 0) and (L.Cap <> Cap) then
    begin
      Cap := L.Cap;
      Canvas.SetLineCap(Cap);
    end;
    if not SameDash(L.Dash, Dash) then
    begin
      Dash := L.Dash;
      Canvas.SetDash(Dash);
    end;
    if (L.Join >= 0) and (L.Join <> Join) then
    begin
      Join := L.Join;
      Canvas.SetLineJoin(Join);
    end;
    PrepLine(L.Weight, L.Color);
    Has0 := False;
    Has1 := False;
    if L.YS = L.YE then
    begin
      Straight := (L.YS > FRY1) or (L.YS < FRY0);
      Upper := L.YS <> FRY0;
      if Upper then
      begin
        R0 := FCorner[0];
        R1 := FCorner[1];
      end
      else
      begin
        R0 := FCorner[2];
        R1 := FCorner[3];
      end;
      Straight := Straight or ((L.XS >= FRX0 + R0) and
        (L.XE <= FRX1 - R1));
      if not Straight then
      begin
        Has0 := L.XS < FRX0 + R0;
        Has1 := L.XE > FRX1 - R1;
        if Has0 then
          A := CornerCurve(False, Upper, L.XS, L.YS, R0, False, False);
        if Has1 then
          B := CornerCurve(True, Upper, L.XE, L.YE, R1, True, False);
      end;
    end
    else
    begin
      Straight := (L.XS > FRX1) or (L.XS < FRX0);
      AtRight := L.XS <> FRX0;
      if AtRight then
      begin
        R0 := FCorner[3];
        R1 := FCorner[1];
      end
      else
      begin
        R0 := FCorner[2];
        R1 := FCorner[0];
      end;
      Straight := Straight or ((L.YS >= FRY0 + R0) and
        (L.YE <= FRY1 - R1));
      if not Straight then
      begin
        Has0 := L.YS < FRY0 + R0;
        Has1 := L.YE > FRY1 - R1;
        if Has0 then
          A := CornerCurve(AtRight, False, L.XS, L.YS, R0, False, True);
        if Has1 then
          B := CornerCurve(AtRight, True, L.XE, L.YE, R1, True, True);
      end;
    end;
    if Straight then
    begin
      Canvas.Line(L.XS, L.YS, L.XE, L.YE);
      Continue;
    end;
    P := Canvas.BeginPath;
    try
      if Has0 then
      begin
        P.MoveTo(A[0].X, A[0].Y);
        P.CurveTo(A[1].X, A[1].Y, A[2].X, A[2].Y, A[3].X, A[3].Y);
      end
      else
        P.MoveTo(L.XS, L.YS);
      if Has1 then
      begin
        P.LineTo(B[0].X, B[0].Y);
        P.CurveTo(B[1].X, B[1].Y, B[2].X, B[2].Y, B[3].X, B[3].Y);
      end
      else
        P.LineTo(L.XE, L.YE);
      Canvas.DrawPath(P, True, False);
    finally
      P.Free;
    end;
  end;
  Canvas.RestoreState;
end;

procedure TTable.Draw;
var
  I, J: Integer;
  X, Y, W, H: Double;
begin
  Canvas.SaveState;
  FCurWeight := 0;
  FCurColor := PdfColors.NoColor;
  FCurStyle := nil;
  if Render <> nil then
  begin
    Render.StartTable(Self);
    Render.StartBackground(Self);
  end;
  DrawShadow;
  RoundCorners(True);
  DrawFills;
  if Render <> nil then
    Render.EndBackground(Self);
  for I := 0 to FRows - 1 do
  begin
    if Render <> nil then
      Render.StartRow(Self, I);
    for J := 0 to FCols - 1 do
    begin
      if FSpans <> nil then
      begin
        if FRects[J, I].State <> 2 then
          Continue;
        X := FRects[J, I].X;
        Y := FRects[J, I].Y;
        W := FRects[J, I].W;
        H := FRects[J, I].H;
      end
      else
      begin
        X := FColPos[J];
        Y := FRowPos[I + 1];
        W := FColWidths[J];
        H := FRowHeights[I];
      end;
      if Render <> nil then
        Render.StartCell(Self, I, J, X, Y, W, H);
      DrawCell(FCells[I, J], FStyles[I, J], X, Y, W, H);
      if Render <> nil then
        Render.EndCell(Self);
    end;
    if Render <> nil then
      Render.EndRow(Self);
  end;
  if Render <> nil then
    Render.StartLines(Self);
  DrawLines;
  if FRounded then
    DrawCorners;
  if Render <> nil then
  begin
    Render.EndLines(Self);
    Render.EndTable(Self);
  end;
  Canvas.RestoreState;
end;

{ ---- splitting ---- }

procedure TTable.OnSplit(Part: TTable);
begin
  { to be overridden }
end;

{ a table with the same settings; this one frees it }
function TTable.NewPart(const Rows: TTableRows; const Styles: TCellStyles;
  const Heights: TDoubles): TTable;
var
  I: Integer;
begin
  Result := TTableClass(ClassType).Create(Length(Rows), FCols);
  Keep(Result);
  { the cells and their styles are the same ones, not copies }
  Result.FCells := Rows;
  for I := 0 to Result.FOwnStyles.Count - 1 do
    TCellStyle(Result.FOwnStyles[I]).Free;
  Result.FOwnStyles.Clear;
  Result.FStyles := Styles;
  for I := 0 to FCols - 1 do
  begin
    Result.FArgW[I].Kind := twFixed;
    Result.FArgW[I].Value := FColWidths[I];
    if PdfBasics.IsAuto(FColWidths[I]) then
      Result.FArgW[I].Kind := twAuto;
  end;
  Result.FColWidths := FColWidths;
  Result.FArgH := Heights;
  Result.FRowHeights := Heights;
  Result.RepeatRows := RepeatRows;
  Result.RepeatRowList := RepeatRowList;
  Result.SplitByRow := SplitByRow;
  Result.SplitInRow := SplitInRow;
  Result.LongTable := LongTable;
  Result.FRadii := FRadii;
  Result.Render := Render;
end;

{ _findSplit: which parts of a list fit in the height, and the others }
procedure TTable.SplitList(L: TListFlowable; AvailW, AvailH: Double;
  out A, B: TFlowables);
var
  F: TFlowables;
  S: TFlowables;
  I, K: Integer;
  W, H, Used, Before: Double;
  AtTop: Boolean;

  procedure Take(var R: TFlowables; P: TFlowable);
  begin
    SetLength(R, Length(R) + 1);
    R[High(R)] := P;
  end;

begin
  A := nil;
  B := nil;
  F := L.Content;
  Used := 0;
  Before := 0;
  AtTop := True;
  for I := 0 to High(F) do
  begin
    F[I].WrapOn(Canvas, AvailW, 268435455, W, H);
    if (W > Double(FUZZ)) and (H > Double(FUZZ)) then
    begin
      if not AtTop then
        Used := Used + Max(F[I].GetSpaceBefore - Before, Double(0));
      AtTop := False;
      if (Used >= AvailH) or (W > AvailW) or (Used + H > AvailH) then
      begin
        S := nil;
        if (Used < AvailH) and (W <= AvailW) then
          S := F[I].SplitOn(Canvas, AvailW, AvailH - ((Used + H) - H));
        if Length(S) = 0 then
          Take(B, F[I])
        else
          Take(A, S[0]);
        for K := 1 to High(S) do
          Take(B, S[K]);
        for K := I + 1 to High(F) do
          Take(B, F[K]);
        Exit;
      end;
      Before := F[I].GetSpaceAfter;
      Used := Used + H + Before;
    end;
    Take(A, F[I]);
  end;
end;

function TTable.SplitCell(const V: TTableCell; S: TCellStyle; OldHeight,
  NewHeight, W: Double; out A, B: TTableCell): Boolean;
var
  Height0, Height1, Used, Wo, Ho, Fh, Room, LineHeight, Content: Double;
  Hs: TDoubles;
  I, K, At: Integer;
  F, Inside: TFlowable;
  Done: Boolean;
  Pieces, Rest: TFlowables;
  L: TStringArray;
begin
  Result := True;
  A := TextCell('');
  B := TextCell('');
  Height0 := NewHeight - S.TopPadding;
  Height1 := OldHeight - (S.TopPadding + NewHeight);
  if V.IsList then
  begin
    A.IsList := True;
    B.IsList := True;
    Hs := CellSize(V, W, S, Wo, Ho);
    Used := 0;
    if S.VAlign = cvMiddle then
      Used := (OldHeight - Ho) / 2;
    Done := False;
    for I := 0 to High(V.Parts) do
    begin
      F := V.Parts[I];
      Fh := F.Height;
      if Done then
        AddPart(B, F)
      else if Used + Fh + F.GetSpaceBefore <= Height0 then
      begin
        AddPart(A, F);
        Used := Used + (Fh + F.GetSpaceBefore + F.GetSpaceAfter);
      end
      else
      begin
        Room := Height0 - Used - F.GetSpaceBefore;
        Pieces := nil;
        Inside := F;
        while Inside is TListPart do
          Inside := TListPart(Inside).Part;
        if Inside is TListFlowable then
        begin
          { as in reportlab also for one that is moved in, whose parts
            then are not }
          SplitList(TListFlowable(Inside), W, Room, Pieces, Rest);
          if (Length(Pieces) > 0) and (Length(Rest) > 0) then
          begin
            for K := 0 to High(Pieces) do
              AddPart(A, Pieces[K]);
            for K := 0 to High(Rest) do
              AddPart(B, Rest[K]);
            Done := True;
            Continue;
          end;
          Pieces := nil;
        end
        else
          Pieces := F.Split(W, Room);
        if Length(Pieces) > 0 then
        begin
          if Length(Pieces) = 1 then
            { DOWNPORT: raise -> error code }
            raise EPyIndexError.Create('list index out of range');
          AddPart(A, Pieces[0]);
          AddPart(B, Pieces[1]);
        end
        else
        begin
          if (Length(A.Parts) = 0) and (S.VAlign = cvTop) then
          begin
            Result := False;
            Exit;
          end;
          AddPart(B, F);
        end;
        Done := True;
      end;
    end;
    Exit;
  end;
  L := PyStr.Split(V.Text, #10);
  LineHeight := Double(1.2) * S.FontSize;
  Content := S.Leading;
  if Content = 0 then
    Content := LineHeight;
  Content := Content * Length(L);
  if (S.VAlign = cvTop) and (Content <= Height0) then
    A.Text := V.Text
  else if (S.VAlign = cvBottom) and (Content <= Height1) then
    B.Text := V.Text
  else if S.VAlign = cvMiddle then
  begin
    if Height1 > Height0 then
      B.Text := V.Text
    else
      A.Text := V.Text;
  end
  else if Length(L) < 2 then
    Result := False
  else
  begin
    if S.VAlign = cvTop then
      At := Math.Floor(Height0 / LineHeight)
    else
      At := Length(L) - Math.Floor(Height1 / LineHeight);
    { below 0 is counted from the end, as in Python }
    if At < 0 then
      At := Max(0, Length(L) + At);
    A.Text := PyStr.Join(#10, System.Copy(L, 0, At));
    B.Text := PyStr.Join(#10, System.Copy(L, At, Length(L)));
  end;
end;

{ _splitLineCmds: the lines as they are when the table is cut above row
  N }
function TTable.SplitLines(N: Integer; InRow: Boolean): TTableCommands;
var
  I, C0, C1, R0, R1: Integer;
  C: TTableCommand;
  Op: string;

  procedure Emit(const AOp: string; A0, B0, A1, B1: Integer);
  begin
    AppendAt(Result, C, AOp, A0, B0, A1, B1);
  end;

begin
  Result := nil;
  for I := 0 to High(FLines) do
  begin
    C := FLines[I];
    Op := C.Op;
    C0 := C.C0;
    C1 := C.C1;
    R0 := C.R0;
    R1 := C.R1;
    if IsSpecial(R0) then
    begin
      if IsSplitRow(R0) then
        Emit(Op, C0, R0, C1, R0);
      if C0 < 0 then
        C0 := C0 + FCols;
      if C1 < 0 then
        C1 := C1 + FCols;
      if not IsSplitRow(R0) then
      begin
        Emit(Op, C0, R0, C1, R0);
        Continue;
      end;
      if R0 = ROW_SPLIT_LAST then
        R0 := N - 1
      else
        R0 := N;
      R1 := R0;
    end;
    if C0 < 0 then
      C0 := C0 + FCols;
    if C1 < 0 then
      C1 := C1 + FCols;
    if R0 < 0 then
      R0 := R0 + FRows;
    if R1 < 0 then
      R1 := R1 + FRows;
    if (Op = 'BOX') or (Op = 'OUTLINE') or (Op = 'GRID') then
    begin
      if ((R0 < N) and (R1 >= N)) or (InRow and (R0 = N)) then
      begin
        Emit('LINEABOVE', C0, R0, C1, R0);
        Emit('LINEBEFORE', C0, R0, C0, R1);
        Emit('LINEAFTER', C1, R0, C1, R1);
        Emit('LINEBELOW', C0, R1, C1, R1);
        if Op = 'GRID' then
        begin
          if InRow then
          begin
            Emit('INNERGRID', C0, R0, C1, N - 1);
            Emit('INNERGRID', C0, N, C1, R1);
          end
          else
          begin
            Emit('LINEBELOW', C0, N - 1, C1, N - 1);
            Emit('LINEABOVE', C0, N, C1, N);
            Emit('INNERGRID', C0, R0, C1, R1);
          end;
        end;
        Continue;
      end;
    end
    else if Op = 'INNERGRID' then
    begin
      if (R0 < N) and (R1 >= N) and not InRow then
      begin
        Emit('LINEBELOW', C0, N - 1, C1, N - 1);
        Emit('LINEABOVE', C0, N, C1, N);
      end;
    end
    else if Op = 'LINEBELOW' then
    begin
      if (R0 < N) and (R1 >= N - 1) then
        Emit('LINEABOVE', C0, N, C1, N);
    end
    else if Op = 'LINEABOVE' then
    begin
      if (R0 <= N) and (R1 >= N) then
        Emit('LINEBELOW', C0, N - 1, C1, N - 1);
    end;
    Emit(Op, C0, R0, C1, R1);
  end;
end;

{ the order C for other cells }
procedure OrderAt(T: TTable; const C: TTableCommand; C0, R0, C1,
  R1: Integer);
var
  N: TTableCommand;
begin
  N := C;
  N.C0 := C0;
  N.R0 := R0;
  N.C1 := C1;
  N.R1 := R1;
  T.Order(N);
end;

{ _cr_0: the orders for the part above }
procedure TTable.TakeUpper(N: Integer; const L: TTableCommands;
  OldRows: Integer; InRow, Late: Boolean);
var
  I, C0, C1, R0, R1: Integer;
begin
  for I := 0 to High(L) do
  begin
    C0 := L[I].C0;
    C1 := L[I].C1;
    R0 := L[I].R0;
    R1 := L[I].R1;
    if IsSpecial(R0) then
    begin
      if not IsSplitRow(R0) then
      begin
        Order(L[I]);
        if (R0 = ROW_IN_SPLIT_START) and InRow then
        begin
          if C0 < 0 then
            C0 := C0 + FCols;
          if C1 < 0 then
            C1 := C1 + FCols;
          OrderAt(Self, L[I], C0, N - 1, C1, N - 1);
        end;
        Continue;
      end;
      if not Late then
        Continue;
      Order(L[I]);
      if R0 = ROW_SPLIT_FIRST then
        Continue;
      R0 := N - 1;
      R1 := N - 1;
    end;
    if R0 < 0 then
      R0 := R0 + OldRows;
    if R0 >= N then
      Continue;
    if R1 >= N then
      R1 := N - 1;
    OrderAt(Self, L[I], C0, R0, C1, R1);
  end;
end;

{ _cr_1_1 and _cr_1_0: the orders for the part below; Repeated are the
  rows that come again }
procedure TTable.TakeLower(N, OldRows: Integer;
  const Repeated: TIntArray; const L: TTableCommands; InRow,
  Late: Boolean);
var
  I, K, C0, C1, R0, R1, First, Last: Integer;
begin
  for I := 0 to High(L) do
  begin
    C0 := L[I].C0;
    C1 := L[I].C1;
    R0 := L[I].R0;
    R1 := L[I].R1;
    if IsSpecial(R0) then
    begin
      if not IsSplitRow(R0) then
      begin
        Order(L[I]);
        if (R0 = ROW_IN_SPLIT_END) and InRow then
        begin
          if C0 < 0 then
            C0 := C0 + FCols;
          if C1 < 0 then
            C1 := C1 + FCols;
          OrderAt(Self, L[I], C0, Length(Repeated), C1,
            Length(Repeated));
        end;
        Continue;
      end;
      if not Late then
        Continue;
      Order(L[I]);
      if R0 = ROW_SPLIT_LAST then
        Continue;
      R0 := N;
      R1 := N;
    end;
    if Length(Repeated) = 0 then
    begin
      if (R1 >= 0) and (R1 < N) then
        Continue;
      if (R0 >= 0) and (R0 < N) then
        R0 := 0;
      if R0 >= N then
        R0 := R0 - N;
      if R1 >= N then
        R1 := R1 - N;
      OrderAt(Self, L[I], C0, R0, C1, R1);
      Continue;
    end;
    if R0 < 0 then
      R0 := R0 + OldRows;
    if R1 < 0 then
      R1 := R1 + OldRows;
    First := -1;
    Last := -1;
    for K := 0 to High(Repeated) do
      if (Repeated[K] >= R0) and (Repeated[K] <= R1) then
      begin
        if First < 0 then
          First := K;
        Last := K;
      end;
    if First >= 0 then
      OrderAt(Self, L[I], C0, First, C1, Last);
    if R1 < N then
      Continue;
    R0 := Max(R0 - N, 0) + Length(Repeated);
    R1 := Max(R1 - N, 0) + Length(Repeated);
    OrderAt(Self, L[I], C0, R0, C1, R1);
  end;
end;

{ the end of _cr_1_1. reportlab makes the lower part without a range, so
  that there is nothing to move; it stays here for descendants. }
procedure TTable.MoveRange(N, OldRows, Repeated: Integer);
begin
  if not FHaveRange then
    Exit;
  if FRangeFrom < 0 then
    FRangeFrom := FRangeFrom + OldRows;
  if FRangeTo < 0 then
    FRangeTo := FRangeTo + OldRows;
  if FRangeTo < N then
    FHaveRange := False
  else
  begin
    FRangeFrom := Max(FRangeFrom - N, 0) + Repeated;
    FRangeTo := Max(FRangeTo - N, 0) + Repeated;
  end;
end;

{ _stretchCommands: row N has become two rows }
function Stretch(N: Integer; const L: TTableCommands;
  OldRows: Integer): TTableCommands;
var
  I, R0, R1: Integer;
begin
  Result := System.Copy(L);
  for I := 0 to High(L) do
  begin
    R0 := L[I].R0;
    R1 := L[I].R1;
    if IsSpecial(R0) or IsSpecial(R1) then
      Continue;
    if R1 < 0 then
      R1 := R1 + OldRows;
    if R0 < 0 then
      R0 := R0 + OldRows;
    if R1 > N then
      Inc(R1)
    else if (R1 = N) and ((R0 < N) or ((R0 = N) and
      (L[I].Op <> 'LINEABOVE'))) then
      Inc(R1);
    if (R0 > N) or ((R0 = N) and (L[I].Op = 'LINEBELOW')) then
      Inc(R0);
    Result[I].R0 := R0;
    Result[I].R1 := R1;
  end;
end;

{ rows and cells of their own, with the same content }
function CopyRows(const R: TTableRows): TTableRows;
var
  I: Integer;
begin
  Result := System.Copy(R);
  for I := 0 to High(Result) do
    Result[I] := System.Copy(Result[I]);
end;

{ the branch of _splitRows for joined cells over several rows: they are
  cut above row N, and then the table can be cut there. W is the width of
  the last column, as in reportlab. }
function TTable.CutSpans(N: Integer; AvailH, W, RowHeight: Double):
  TFlowables;
var
  Cells: TTableRows;
  Styles: TCellStyles;
  Cut: array of TTableRange;
  Spans, L, M, Fills: TTableCommands;
  I, K, X, Y, C0, C1, R0, R1, First, Last: Integer;
  R: TTableRange;
  Found: Boolean;
  A, B: TTableCell;
  Old, New: TCellStyle;
  Margin: Double;
  T: TTable;
  Op: string;

  procedure Emit(const AOp: string; A0, B0, A1, B1: Integer);
  begin
    AppendAt(M, L[K], AOp, A0, B0, A1, B1);
  end;

begin
  Result := nil;
  Cut := nil;
  for K := 0 to FCols - 1 do
  begin
    if not FRowSpan[K, N] or FSpanRanges[K, N].First then
      Continue;
    Found := False;
    for X := 0 to FCols - 1 do
      for Y := 0 to FRows - 1 do
      begin
        R := FSpanRanges[X, Y];
        if Found or not R.First or (K < R.C0) or (K > R.C1) or
          (N <= R.R0) or (N > R.R1) then
          Continue;
        Found := True;
        for I := 0 to High(Cut) do
          if (Cut[I].C0 = R.C0) and (Cut[I].R0 = R.R0) then
            R.First := False;
        if R.First then
        begin
          SetLength(Cut, Length(Cut) + 1);
          Cut[High(Cut)] := R;
        end;
      end;
  end;
  if Length(Cut) = 0 then
    Exit;
  Cells := CopyRows(FCells);
  Spans := System.Copy(FSpans);
  for I := 0 to High(Spans) do
  begin
    if Spans[I].C0 < 0 then
      Spans[I].C0 := Spans[I].C0 + FCols;
    if Spans[I].C1 < 0 then
      Spans[I].C1 := Spans[I].C1 + FCols;
    if Spans[I].R0 < 0 then
      Spans[I].R0 := Spans[I].R0 + FRows;
    if Spans[I].R1 < 0 then
      Spans[I].R1 := Spans[I].R1 + FRows;
  end;
  Styles := System.Copy(FStyles);
  for I := 0 to High(Styles) do
    Styles[I] := System.Copy(Styles[I]);
  Fills := FFills;
  for I := 0 to High(Cut) do
  begin
    R := Cut[I];
    Old := Styles[R.R0, R.C0];
    if not SplitCell(FCells[R.R0, R.C0], Old, FRects[R.C0, R.R0].H,
      Total(FRowHeights, R.R0, N - R.R0), W, A, B) then
      Exit;
    Cells[R.R0, R.C0] := A;
    Cells[N, R.C0] := B;
    L := Spans;
    M := nil;
    for K := 0 to High(L) do
      if (L[K].C0 = R.C0) and (L[K].R0 = R.R0) and (L[K].C1 = R.C1) and
        (L[K].R1 = R.R1) then
      begin
        if (N - 1 > R.R0) or (R.C0 <> R.C1) then
          Emit('SPAN', R.C0, R.R0, R.C1, N - 1);
        if (N < R.R1) or (R.C0 <> R.C1) then
          Emit('SPAN', R.C0, N, R.C1, R.R1);
      end
      else
        Append(M, L[K]);
    Spans := M;
    L := Fills;
    M := nil;
    for K := 0 to High(L) do
      if (L[K].C0 = R.C0) and (L[K].R0 = R.R0) then
      begin
        Emit(L[K].Op, L[K].C0, L[K].R0, L[K].C1, N - 1);
        Emit(L[K].Op, L[K].C0, N, L[K].C1, N);
      end
      else
        Append(M, L[K]);
    Fills := M;
    New := NewStyle;
    New.CopyFrom(Old);
    if Old.VAlign = cvMiddle then
    begin
      if HasContent(A) and HasContent(B) then
      begin
        Old.VAlign := cvBottom;
        New.VAlign := cvTop;
      end
      else if HasContent(A) then
      begin
        Margin := (RowHeight - CellHeight(A, W, Old)) / 2;
        Old.TopPadding := Old.TopPadding + Margin;
      end
      else
      begin
        Margin := (RowHeight - CellHeight(B, W, Old)) / 2;
        if HasContent(B) then
          New.BottomPadding := New.BottomPadding + Margin;
      end;
    end;
    Styles[N, R.C0] := New;
  end;
  T := NewPart(Cells, Styles, FRowHeights);
  T.SpaceBefore := SpaceBefore;
  T.FFills := Fills;
  T.FSpans := Spans;
  T.FNoSplits := FNoSplits;
  T.FLate := FLate;
  T.FColPos := FColPos;
  T.FRowPos := FRowPos;
  T.FindRanges(T.FNoSplits, T.FNoSplitRanges);
  if T.FSpans <> nil then
  begin
    T.FindRanges(T.FSpans, T.FSpanRanges);
    T.CalcRects;
  end;
  L := FLines;
  M := nil;
  for K := 0 to High(L) do
  begin
    Op := L[K].Op;
    C0 := L[K].C0;
    C1 := L[K].C1;
    R0 := L[K].R0;
    R1 := L[K].R1;
    if IsSpecial(R0) then
    begin
      Append(M, L[K]);
      Continue;
    end;
    if R1 < 0 then
      R1 := R1 + FRows;
    if C1 < 0 then
      C1 := C1 + FCols;
    if (Op = 'BOX') or ((Op = 'GRID') and ((R0 <= N) or (R1 >= N))) or
      ((Op = 'INNERGRID') and ((R0 < N) or (R1 > N))) then
    begin
      if Op <> 'BOX' then
      begin
        Emit('INNERGRID', C0, R0, C1, N - 1);
        Emit('INNERGRID', C0, N, C1, R1);
        Emit('LINEBELOW', C0, N - 1, C1, N - 1);
      end;
      if Op <> 'INNERGRID' then
      begin
        Emit('LINEABOVE', C0, R0, C1, R0);
        Emit('LINEBELOW', C0, R1, C1, R1);
        Emit('LINEBEFORE', C0, R0, C0, R1);
        Emit('LINEAFTER', C1, R0, C1, R1);
      end;
    end
    else
      Append(M, L[K]);
  end;
  for I := 0 to High(Cut) do
  begin
    R := Cut[I];
    L := M;
    M := nil;
    for K := 0 to High(L) do
    begin
      Op := L[K].Op;
      C0 := L[K].C0;
      C1 := L[K].C1;
      R0 := L[K].R0;
      R1 := L[K].R1;
      if not IsSpecial(R0) and
        (((Op = 'LINEABOVE') and (R1 > R.R0) and (R0 <= R.R1)) or
        ((Op = 'LINEBELOW') and (R1 >= R.R0) and (R0 < R.R1))) and
        (C0 <= R.C1) and (C1 >= R.C0) then
      begin
        First := R.R0;
        Last := R.R1 + 1;
        if Op = 'LINEBELOW' then
        begin
          Dec(First);
          Dec(Last);
        end;
        if R0 <= First then
          Emit(Op, C0, R0, C1, First);
        if R.C0 > C0 then
          Emit(Op, C0, Max(First, R0), R.C0 - 1, Min(R1, Last));
        if R.C1 < C1 then
          Emit(Op, R.C1 + 1, Max(First, R0), C1, Min(R1, Last));
        if R1 >= Last then
          Emit(Op, C0, Last, C1, R1);
      end
      else
        Append(M, L[K]);
    end;
  end;
  T.FLines := M;
  Result := T.SplitRows(AvailH, False);
end;

function TTable.FirstSplitRow(AvailH: Double; IgnoreSpans: Boolean):
  Integer;
var
  Never: TTableBools;
  I, J, N: Integer;
  H: Double;

  procedure Rule(const R: TTableRange);
  var
    K: Integer;
  begin
    if R.First then
      for K := R.R0 + 1 to R.R1 do
        Never[K] := True;
  end;

begin
  Never := nil;
  SetLength(Never, FRows + 1);
  for J := 0 to FCols - 1 do
    for I := 0 to FRows - 1 do
    begin
      if (FSpans <> nil) and not IgnoreSpans and FRowSpan[J, I] then
        Rule(FSpanRanges[J, I]);
      if (FNoSplits <> nil) and FRowNoSplit[J, I] then
        Rule(FNoSplitRanges[J, I]);
    end;
  H := 0;
  N := 1;
  Result := 0;
  for I := 0 to High(FRowHeights) do
  begin
    if H + FRowHeights[I] > AvailH then
      Break;
    if not Never[N] then
      Result := N;
    H := H + FRowHeights[I];
    Inc(N);
  end;
end;

function TTable.SplitRows(AvailH: Double; InRow: Boolean): TFlowables;
var
  N, I, J, Lim, MostRepeat, First, Last: Integer;
  T, Upper, Lower: TTable;
  Cells, Some: TTableRows;
  Styles, SomeStyles: TCellStyles;
  Heights, SomeHeights: TDoubles;
  Repeated: TIntArray;
  L: TTableCommands;
  Used, MinSplit, MaxSplit, MaxHeight, RowHeight, Hi, W, At: Double;
  Height0, Height1, LineHeight, Margin: Double;
  A, B: TTableCell;
  RowA, RowB: TTableRow;
  NewStyles: array of TCellStyle;
  S, New: TCellStyle;
begin
  Result := nil;
  N := FirstSplitRow(AvailH, InRow);
  MostRepeat := RepeatRows;
  for I := 0 to High(RepeatRowList) do
    MostRepeat := Max(MostRepeat, RepeatRowList[I] + 1);
  if (InRow and (N < MostRepeat)) or (not InRow and
    (N <= MostRepeat)) then
    Exit;
  Lim := Length(FRowHeights);
  if N = Lim then
  begin
    SetLength(Result, 1);
    Result[0] := Self;
    Exit;
  end;
  if FHaveRange then
  begin
    First := FRangeFrom;
    Last := FRangeTo;
    if First < 0 then
      First := First + Lim;
    if Last < 0 then
      Last := Last + Lim;
    if N > Last then
    begin
      { still below 0: counted from the end once more, as in Python }
      if Last < 0 then
        Last := Max(0, Last + Lim);
      { an endless recursion in reportlab }
      if Last >= N then
        { DOWNPORT: raise -> error code }
        raise EPyValueError.Create('the range for splits does not fit ' +
          Identity);
      Result := SplitRows(AvailH - Total(FRowHeights, Last, N - Last),
        InRow);
      Exit;
    end;
    if N < First then
      Exit;
  end;
  T := Self;
  Cells := FCells;
  if InRow then
  begin
    if (Length(MinRowHeights) > 0) and (N < Length(MinRowHeights)) and
      (AvailH < MinRowHeights[N]) then
      Exit;
    Used := Total(FRowHeights, 0, N);
    RowHeight := FRowHeights[N];
    MinSplit := 0;
    MaxSplit := 0;
    MaxHeight := 0;
    W := FColWidths[FCols - 1];
    for J := 0 to FCols - 1 do
    begin
      if (FSpans <> nil) and not FSpanRanges[J, N].First then
        Continue;
      S := FStyles[N, J];
      if FCells[N, J].IsList then
        Hi := CellHeight(FCells[N, J], FColWidths[J], S) +
          (S.TopPadding + S.BottomPadding)
      else
      begin
        LineHeight := Double(1.2) * S.FontSize;
        Hi := LineHeight * Length(PyStr.Split(FCells[N, J].Text, #10)) +
          S.TopPadding + S.BottomPadding;
        MinSplit := Max(MinSplit, LineHeight + S.TopPadding);
        MaxSplit := Max(MaxSplit, LineHeight + S.BottomPadding);
      end;
      MaxHeight := Max(MaxHeight, Hi);
    end;
    if (MinSplit + MaxSplit > RowHeight) or
      (MinSplit > AvailH - Used) then
    begin
      if FSpans <> nil then
        Result := CutSpans(N, AvailH, W, RowHeight);
      Exit;
    end;
    At := Min(AvailH - Used, MaxHeight - MaxSplit);
    if (At + 1 < SplitInRow) or (FTableH - At < SplitInRow) then
      Exit;
    Height0 := 0;
    Height1 := 0;
    RowA := nil;
    RowB := nil;
    NewStyles := nil;
    SetLength(RowA, FCols);
    SetLength(RowB, FCols);
    SetLength(NewStyles, FCols);
    for J := 0 to FCols - 1 do
    begin
      S := FStyles[N, J];
      W := FColWidths[J];
      if not SplitCell(FCells[N, J], S, RowHeight, At, W, A, B) then
        Exit;
      New := NewStyle;
      New.CopyFrom(S);
      if S.VAlign = cvMiddle then
      begin
        if HasContent(A) and HasContent(B) then
        begin
          S.VAlign := cvBottom;
          New.VAlign := cvTop;
        end
        else if HasContent(A) then
        begin
          Margin := (RowHeight - CellHeight(A, W, S)) / 2;
          S.TopPadding := S.TopPadding + Margin;
        end
        else
        begin
          Margin := (RowHeight - CellHeight(B, W, S)) / 2;
          if HasContent(B) then
            New.BottomPadding := New.BottomPadding + Margin;
        end;
      end;
      RowA[J] := A;
      RowB[J] := B;
      Height0 := Max(Height0, CellHeight(A, W, S) + S.TopPadding +
        S.BottomPadding);
      Height1 := Max(Height1, CellHeight(B, W, S) + S.TopPadding +
        S.BottomPadding);
      NewStyles[J] := New;
    end;
    Used := Min(At, Height0);
    Heights := nil;
    Cells := nil;
    Styles := nil;
    SetLength(Heights, FRows + 1);
    SetLength(Cells, FRows + 1);
    SetLength(Styles, FRows + 1);
    for I := 0 to FRows - 1 do
    begin
      J := I;
      if I > N then
        J := I + 1;
      Heights[J] := FRowHeights[I];
      Cells[J] := FCells[I];
      Styles[J] := FStyles[I];
    end;
    Heights[N] := Used;
    Heights[N + 1] := Max(Height1, RowHeight - Used);
    Cells[N] := RowA;
    Cells[N + 1] := RowB;
    Styles[N + 1] := NewStyles;
    T := NewPart(Cells, Styles, Heights);
    T.SpaceBefore := SpaceBefore;
    T.Shadow := Shadow;
    T.FLines := Stretch(N, FLines, Lim);
    T.FFills := Stretch(N, FFills, Lim);
    T.FSpans := Stretch(N, FSpans, Lim);
    T.FNoSplits := Stretch(N, FNoSplits, Lim);
    T.FLate := FLate;
    Inc(N);
  end;
  if LongTable then
    Heights := T.FRowHeights
  else
    Heights := T.FArgH;
  { the part above }
  Upper := NewPart(System.Copy(Cells, 0, N),
    System.Copy(T.FStyles, 0, N), System.Copy(Heights, 0, N));
  Upper.SpaceBefore := SpaceBefore;
  Upper.Shadow := Shadow;
  if FRadii <> nil then
    Upper.SetCornerRadii([FRadii[0], FRadii[1]]);
  L := T.SplitLines(N, InRow);
  Upper.TakeUpper(N, L, T.FRows, InRow, False);
  Upper.TakeUpper(N, T.FFills, T.FRows, InRow, True);
  Upper.TakeUpper(N, T.FSpans, T.FRows, InRow, False);
  Upper.TakeUpper(N, T.FNoSplits, T.FRows, InRow, False);
  for I := 0 to High(T.FLate) do
  begin
    Upper.Order(T.FLate[I]);
    if T.FLate[I].R0 = ROW_SPLIT_LAST then
      OrderAt(Upper, T.FLate[I], T.FLate[I].C0, N - 1, T.FLate[I].C1,
        N - 1);
  end;
  { the part below, with the rows that come again }
  Repeated := nil;
  if Length(RepeatRowList) > 0 then
  begin
    Repeated := System.Copy(RepeatRowList);
    for I := 1 to High(Repeated) do
      for J := I downto 1 do
        if Repeated[J] < Repeated[J - 1] then
        begin
          First := Repeated[J];
          Repeated[J] := Repeated[J - 1];
          Repeated[J - 1] := First;
        end;
  end
  else
  begin
    SetLength(Repeated, RepeatRows);
    for I := 0 to RepeatRows - 1 do
      Repeated[I] := I;
  end;
  Some := nil;
  SomeStyles := nil;
  SomeHeights := nil;
  First := Length(Repeated);
  SetLength(Some, First + T.FRows - N);
  SetLength(SomeStyles, Length(Some));
  SetLength(SomeHeights, Length(Some));
  for I := 0 to High(Some) do
  begin
    if I < First then
      J := Repeated[I]
    else
      J := I - First + N;
    Some[I] := Cells[J];
    SomeStyles[I] := T.FStyles[J];
    SomeHeights[I] := Heights[J];
  end;
  Lower := NewPart(Some, SomeStyles, SomeHeights);
  Lower.RepeatRows := First;
  Lower.RepeatRowList := nil;
  Lower.SpaceAfter := SpaceAfter;
  Lower.Shadow := Shadow;
  if (FRadii <> nil) and (First = 0) then
    Lower.SetCornerRadii([0, 0, FRadii[2], FRadii[3]]);
  Lower.TakeLower(N, T.FRows, Repeated, L, InRow, False);
  Lower.TakeLower(N, T.FRows, Repeated, T.FFills, InRow, True);
  Lower.TakeLower(N, T.FRows, Repeated, T.FSpans, InRow, False);
  Lower.TakeLower(N, T.FRows, Repeated, T.FNoSplits, InRow, False);
  for I := 0 to High(T.FLate) do
  begin
    Lower.Order(T.FLate[I]);
    if T.FLate[I].R0 = ROW_SPLIT_FIRST then
      OrderAt(Lower, T.FLate[I], T.FLate[I].C0, 0, T.FLate[I].C1, 0);
  end;
  Upper.HAlign := T.HAlign;
  Lower.HAlign := T.HAlign;
  OnSplit(Upper);
  OnSplit(Lower);
  SetLength(Result, 2);
  Result[0] := Upper;
  Result[1] := Lower;
end;

function TTable.Split(AvailWidth, AvailHeight: Double): TFlowables;
begin
  Result := nil;
  Calc(AvailWidth, AvailHeight);
  if SplitByRow or (SplitInRow > 0) then
  begin
    Result := SplitRows(AvailHeight, not SplitByRow);
    if (Length(Result) = 0) and (SplitInRow > 0) then
      Result := SplitRows(AvailHeight, SplitByRow);
  end;
end;

end.
