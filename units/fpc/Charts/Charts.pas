unit Charts;

{ Charts - charts as SVG pictures and as a page of HTML: lines, bars,
  histograms, pies, box, violin and swarm plots, clouds of points with
  their regression, bubbles, bands,
  matrices of colours and of clouds, surfaces, and lines that move.

  The charts of chapter 3 of "Python for Algorithmic Trading Cookbook",
  which draws them with pandas, Matplotlib, seaborn and Plotly, and the pie
  of chapter 7 of "Mastering Python Networking". Own code
  and own looks; the numbers in them come from the unit ChartData.

    Chart := TChart.Create('Closing price');
    try
      Chart.AddLine(Days, Prices, 'SHARE');
      Chart.DatesOnX;
      Charts.SaveChart('price.svg', Chart.Picture);
    finally
      Chart.Free;
    end;

  A TPicture has the SVG text, which a browser shows by itself, and the
  numbers as an HTML table; ChartPage puts several of them in one page.
  Colours follow the light or dark setting of the reader. The mark below
  the mouse tells its numbers.

  Differences from Matplotlib:
    - No window opens; the result is text.
    - At most eight series in a chart, the number of colours that can be
      told apart, and one y axis.
    - The surface is seen from in front of the corner of the largest X and
      smallest Y, a turn between -90 and 0 degrees.
    - A moving chart runs without a script, by the style of the SVG.

  Not here: zoom, legends that can be clicked, PNG and PDF files. A
  browser prints and saves them. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, ChartData;

const
  MaxSeries = 8;

type
  EChartError = ChartData.EChartError;
  TDoubleArray = PyTypes.TDoubleArray;
  TStringArray = PyTypes.TStringArray;
  { [Row][Column] }
  TGrid = array of TDoubleArray;
  TMarks = array of Boolean;

  TPicture = record
    Title: string;
    Svg: string;
    Table: string;               { the numbers, <table>...</table> }
  end;
  TPictures = array of TPicture;

  TSeriesKind = (skLine, skPoints, skBars, skBins, skBand, skArea);
  { How the values of a category are drawn }
  TBoxLook = (blBox, blViolin, blSwarm);
  { How the numbers of an axis are written }
  TNumberStyle = (nsPlain, nsPercent);

  TChart = class
  private
    type
      TSeries = record
        Kind: TSeriesKind;
        Name: string;
        Slot: Integer;           { of its colour }
        X, Y, Y2: TDoubleArray;
        Labels: TStringArray;
      end;
      TBox = record
        Name: string;
        Look: TBoxLook;
        Place: Integer;          { the number of its category }
        Numbers: TBoxNumbers;
        Curve: TCurve;           { of a violin }
        Values: TDoubleArray;    { of a swarm, sorted }
      end;
      TReference = record
        Value: Double;
        Name: string;
        Upright: Boolean;
      end;
      TScale = record
        Lo, Hi: Double;
        { the places of Lo and Hi in the picture }
        A, B: Double;
      end;
    var
      FSeries: array of TSeries;
      FBoxes: array of TBox;
      FReferences: array of TReference;
      FCategories: TStringArray;
      FTitle, FXTitle, FYTitle: string;
      FWidth, FHeight: Integer;
      FXStyle, FYStyle: TNumberStyle;
      FDates: Boolean;
      FXLimits, FYLimits: array of Double;
    procedure AddSeries(Kind: TSeriesKind; const X, Y, Y2: TDoubleArray;
      const Name: string; const Labels: TStringArray);
    procedure Ranges(out X, Y: TScale);
    procedure Ticks(const Scale: TScale; Vertical: Boolean; Count: Integer;
      out Places: TDoubleArray; out Labels: TStringArray);
    function Frame(var X, Y: TScale; Left, Top, Right, Bottom: Double;
      Small: Boolean): string;
    function Marks(const X, Y: TScale): string;
    function BarMarks(const X, Y: TScale; Index, Place, Count: Integer):
      string;
    procedure AddPlace(const X: TDoubleArray; const Name: string;
      Look: TBoxLook);
    function BoxMarks(const X, Y: TScale): string;
    function ViolinMarks(const X, Y: TScale; const B: TBox; Widest:
      Double): string;
    function SwarmMarks(const X, Y: TScale; const B: TBox): string;
    function PointMarks(const X, Y: TScale; const S: TSeries): string;
    function Slices(const X, Y: TScale): string;
    function XText(Value: Double): string;
    function YText(Value: Double): string;
    function Legend(Top: Double): string;
    function LegendCount: Integer;
    function TableText: string;
  public
    constructor Create(const ATitle: string; AWidth: Integer = 640;
      AHeight: Integer = 360);
    { df.plot(); a missing Y breaks the line }
    procedure AddLine(const X, Y: TDoubleArray; const Name: string = '');
    { df.plot.scatter(); Labels are written beside the points, '' for
      none }
    procedure AddPoints(const X, Y: TDoubleArray; const Name: string = '';
      const Labels: TStringArray = nil);
    { df.plot.bar(); several series stand side by side }
    procedure AddBars(const X, Y: TDoubleArray; const Name: string = '');
    { ax.fill_between(x, low, high) }
    procedure AddBand(const X, Low, High: TDoubleArray;
      const Name: string = '');
    { ax.fill_between(x, y, 0), with a line along Y }
    procedure AddArea(const X, Y: TDoubleArray; const Name: string = '');
    { df.plot.hist(bins) }
    procedure AddHistogram(const X: TDoubleArray; Bins: Integer = 10;
      const Name: string = '');
    { df.plot.box(); the boxes stand beside one another, by their names }
    procedure AddBox(const X: TDoubleArray; const Name: string);
    { sns.violinplot: how dense the values lie, as wide as that; inside the
      quartiles and the median. A violin, a box and a swarm of the same
      name stand at the same place. }
    procedure AddViolin(const X: TDoubleArray; const Name: string);
    { sns.swarmplot: a point for each value, side by side where they would
      cover one another }
    procedure AddSwarm(const X: TDoubleArray; const Name: string);
    { ax.scatter(x, y, s=Sizes): circles whose areas follow Sizes, which
      are not below 0 }
    procedure AddBubbles(const X, Y, Sizes: TDoubleArray; const Name:
      string = ''; const Labels: TStringArray = nil);
    { sns.regplot: the points, their line and its band }
    procedure AddRegression(const X, Y: TDoubleArray;
      const Name: string = '');
    { ax.axhline: a limit, a target, a mean }
    procedure AddReference(Value: Double; const Name: string);
    { ax.axvline }
    procedure AddUpright(Value: Double; const Name: string);
    { X is a TDateTime }
    procedure DatesOnX;
    { The labels of X = 0, 1, 2... }
    procedure SetCategories(const Labels: TStringArray);
    procedure SetXLimits(Lo, Hi: Double);
    procedure SetYLimits(Lo, Hi: Double);
    function Picture: TPicture;
    property Title: string read FTitle write FTitle;
    property XTitle: string read FXTitle write FXTitle;
    property YTitle: string read FYTitle write FYTitle;
    property XStyle: TNumberStyle read FXStyle write FXStyle;
    property YStyle: TNumberStyle read FYStyle write FYStyle;
  end;

{ 0, 1, 2... Count - 1, the X of categories }
function Counting(Count: Integer): TDoubleArray;

{ sns.heatmap: Values[Row][Column]. Diverging colours run from -Limit
  over grey at 0 to Limit, for correlations; the others from the smallest
  to the largest. LowerOnly leaves out the diagonal and all above it. }
function Heatmap(const Title: string; const Rows, Columns: TStringArray;
  const Values: TGrid; Diverging: Boolean = False; Limit: Double = 1;
  LowerOnly: Boolean = False; Width: Integer = 640): TPicture;
{ plt.pie: the parts of a whole, at most eight, counter-clockwise from Start
  degrees, where 0 is at the right. Explode[I] is how far a slice is pulled
  out, as a part of the radius; nil for none. }
function PieChart(const Title: string; const Labels: TStringArray;
  const Values: TDoubleArray; const Explode: TDoubleArray = nil;
  Start: Double = 90; Width: Integer = 480): TPicture;
{ pd.plotting.scatter_matrix: Columns[I] are the values of Names[I]; each
  has its histogram on the diagonal }
function ScatterMatrix(const Title: string; const Names: TStringArray;
  const Columns: TGrid; Width: Integer = 640): TPicture;
{ sns.jointplot(kind='reg'): the points and their line, with the
  histogram and density of X above and those of Y beside them }
function JointPlot(const Title, XTitle, YTitle: string; const X,
  Y: TDoubleArray; Style: TNumberStyle = nsPlain; Width: Integer = 560):
  TPicture;
{ pd.plotting.bootstrap_plot }
function BootstrapPlot(const Title: string; const X: TDoubleArray;
  Seed: Int64; Size: Integer = 50; Samples: Integer = 500;
  Style: TNumberStyle = nsPlain; Width: Integer = 760): TPicture;
{ ax.plot_surface: Z[I][J] at X[I] and Y[J]; a patch with a missing corner
  is left out. Turn and Tilt are Matplotlib's azim and elev. }
function SurfacePlot(const Title, XTitle, YTitle, ZTitle: string; const X,
  Y: TDoubleArray; const Z: TGrid; ZStyle: TNumberStyle = nsPlain;
  Turn: Double = -60; Tilt: Double = 25; Width: Integer = 720): TPicture;
{ animation.FuncAnimation over lines: Frames[I] has a value for each of
  the categories and is shown for Seconds under FrameTitles[I]. The frames
  that are marked are red and say so with MarkText. The mouse on the
  picture stops it; for readers who want no movement it stays at the last
  frame. }
function MovingLine(const Title, XTitle, YTitle: string; const Categories,
  FrameTitles: TStringArray; const Frames: TGrid; const Marked:
  TMarks; const MarkText: string; Seconds: Double = 0.25;
  Width: Integer = 640; Height: Integer = 400): TPicture;

{ A whole page of HTML with the pictures and their tables. Intro is HTML
  that is put before them as it is. }
function ChartPage(const Title: string; const Pictures: array of TPicture;
  const Intro: string = ''): string;
{ Writes the page for a name that ends in .html, else the SVG }
procedure SaveChart(const FileName: string; const Picture: TPicture);
{ & < > and quotes for text in HTML }
function EscapeText(const S: string): string;

implementation

uses
  Classes, Math, StrUtils;

const
  cSteps = 12;                   { colour steps 0..12 of a scale }
  cSlots: array[Boolean, 0..MaxSeries - 1] of string = (
    ('#257de0', '#f47230', '#00b894', '#f2a600', '#ee7fac', '#008a17',
     '#6a4ce2', '#ec4647'),
    ('#338ced', '#e76624', '#00a888', '#d28e05', '#e24d8b', '#0aac23',
     '#9887ef', '#eb6263'));
  { the ends and middles of the scales: one hue, and two around grey }
  cRamp: array[0..4] of LongWord = ($CCE3FD, $84B9F3, $338CED, $1B64BE,
    $0E3D7E);
  cGrey: array[Boolean] of LongWord = ($EFEFEF, $383838);
  cBelow: array[Boolean] of LongWord = ($C8373A, $F08080);
  cAbove: array[Boolean] of LongWord = ($1B64BE, $6AABF1);
  cAreas = [skBand, skArea];

type
  { Pieces of text, joined at the end }
  TTextParts = class
  private
    FText: string;
    FUsed: Integer;
  public
    procedure Append(const S: string);
    function Text: string;
  end;

procedure TTextParts.Append(const S: string);
begin
  { S[1] would not exist }
  if S = '' then
    Exit;
  { twice as long each time, so that many pieces cost few copies }
  if FUsed + Length(S) > Length(FText) then
    SetLength(FText, 2 * (FUsed + Length(S)) + 1000);
  Move(S[1], FText[FUsed + 1], Length(S));
  Inc(FUsed, Length(S));
end;

function TTextParts.Text: string;
begin
  Result := Copy(FText, 1, FUsed);
end;

{ ---- Text ---- }

function EscapeText(const S: string): string;
begin
  { the & first, as the others put new ones in }
  Result := StringReplace(S, '&', '&amp;', [rfReplaceAll]);
  Result := StringReplace(Result, '<', '&lt;', [rfReplaceAll]);
  Result := StringReplace(Result, '>', '&gt;', [rfReplaceAll]);
  Result := StringReplace(Result, '"', '&quot;', [rfReplaceAll]);
  Result := StringReplace(Result, '''', '&#39;', [rfReplaceAll]);
end;

function Settings: TFormatSettings;
begin
  Result := SysUtils.DefaultFormatSettings;
  { whatever the settings of the computer are }
  Result.DecimalSeparator := '.';
  Result.ThousandSeparator := ',';
end;

{ A place in the picture }
{ one digit after the point is enough for the eye and keeps the file small }
function P(Value: Double): string;
var
  Tenths: Int64;
begin
  Tenths := Math.Floor64(Value * 10.0 + 0.5);
  Result := IntToStr(Abs(Tenths) div 10);
  { no point when nothing follows it }
  if Tenths mod 10 <> 0 then
    Result := Result + '.' + IntToStr(Abs(Tenths) mod 10);
  { IntToStr would lose the sign of -0.5 }
  if Tenths < 0 then
    Result := '-' + Result;
end;

{ Four figures, as in the text below the mouse }
function Number(Value: Double; Style: TNumberStyle): string;
begin
  if Math.IsNan(Value) then
    Exit('missing');
  if Style = nsPercent then
    Exit(SysUtils.Format('%.2f%%', [Value * 100.0], Settings));
  if Abs(Value) >= 1000.0 then
    Result := SysUtils.Format('%.2n', [Value], Settings)
  else
    Result := SysUtils.Format('%.5g', [Value], Settings);
  { whole numbers without two zeros }
  if (Abs(Value) >= 1000.0) and (Copy(Result, Length(Result) - 2, 3) =
    '.00') then
    SetLength(Result, Length(Result) - 3);
end;

{ The labels of round ticks, all with the same decimals }
procedure TickLabels(const Places: TDoubleArray; Style: TNumberStyle;
  out Labels: TStringArray);
var
  I, Decimals: Integer;
  Scale, Largest, Step: Double;
  Suffix: string;
begin
  Labels := nil;
  SetLength(Labels, Length(Places));
  Scale := 1.0;
  Suffix := '';
  Largest := 0.0;
  for I := 0 to High(Places) do
    { the largest number decides the unit of all }
    Largest := Math.Max(Largest, Abs(Places[I]));
  if Style = nsPercent then
  begin
    Scale := 100.0;
    Suffix := '%';
  end
  else if Largest >= 1e9 then
  begin
    Scale := 1e-9;
    Suffix := 'B';
  end
  else if Largest >= 1e6 then
  begin
    Scale := 1e-6;
    Suffix := 'M';
  end
  else if Largest >= 1e4 then
  begin
    Scale := 1e-3;
    Suffix := 'K';
  end;
  { the distance between the labels decides the decimals }
  Step := 1.0;
  if Length(Places) > 1 then
    Step := (Places[1] - Places[0]) * Scale
  else if Length(Places) = 1 then
    if Places[0] <> 0.0 then
      Step := Abs(Places[0] * Scale);
  Decimals := 0;
  { as few decimals as show the step exactly }
  while (Decimals < 9) and (Abs(Step - Round(Step * Math.IntPower(10.0,
    Decimals)) / Math.IntPower(10.0, Decimals)) > 1e-6 * Step) do
    Inc(Decimals);
  for I := 0 to High(Places) do
    { rounding may leave a tiny number instead of 0 }
    if Abs(Places[I] * Scale) < 1e-9 * Step then
      Labels[I] := '0' + IfThen(Suffix = '%', '%')
    else
      Labels[I] := SysUtils.Format('%.*n', [Decimals, Places[I] * Scale],
        Settings) + Suffix;
end;

{ About the width of a text in pixels }
function TextWidth(const S: string; Size: Double = 11): Double;
var
  I, N: Integer;
begin
  N := 0;
  for I := 1 to Length(S) do
    { not the second and later bytes of a UTF-8 sign }
    if Ord(S[I]) and $C0 <> $80 then
      Inc(N);
  { 0.58 of the height is the mean width of a letter }
  Result := N * Size * 0.58;
end;

function TextAt(X, Y: Double; const S, Style: string): string;
begin
  { the style is a class of the style sheet }
  Result := '<text class="' + Style + '" x="' + P(X) + '" y="' + P(Y) +
    '">' + EscapeText(S) + '</text>';
end;

function LineAt(X1, Y1, X2, Y2: Double; const Style: string): string;
begin
  Result := '<line class="' + Style + '" x1="' + P(X1) + '" y1="' + P(Y1) +
    '" x2="' + P(X2) + '" y2="' + P(Y2) + '"/>';
end;

function TitleOf(const S: string): string;
begin
  { the browser shows it below the mouse }
  Result := '<title>' + EscapeText(S) + '</title>';
end;

{ ---- Colours ---- }

function Blend(A, B: LongWord; Part: Double): LongWord;
var
  Shift, Low, High: Integer;
begin
  Result := 0;
  Shift := 0;
  { the three colours one after another }
  while Shift <= 16 do
  begin
    Low := (A shr Shift) and $FF;
    High := (B shr Shift) and $FF;
    Result := Result or (LongWord(Round(Low + (High - Low) * Part)) shl
      Shift);
    Inc(Shift, 8);
  end;
end;

function Hex(Colour: LongWord): string;
begin
  Result := '#' + LowerCase(IntToHex(Colour, 6));
end;

{ White or near black, whichever is easier to read on the colour }
function InkOn(Colour: LongWord): string;
begin
  { how bright the eye sees the colour }
  if 0.299 * (Colour shr 16) + 0.587 * ((Colour shr 8) and $FF) + 0.114 *
    (Colour and $FF) > 150 then
    Result := '#191919'
  else
    Result := '#ffffff';
end;

{ The rules of the scales, q0..q12 and d0..d12, and of the text on them }
function ScaleRules(Dark: Boolean): string;
var
  I, K: Integer;
  Place: Double;
  Colour: LongWord;
begin
  Result := '';
  for I := 0 to cSteps do
  begin
    { where the step lies between the colours of the ramp }
    Place := I / cSteps * High(cRamp);
    { near the background is little, in the dark as well }
    if Dark then
      Place := High(cRamp) - Place;
    K := Math.Min(Trunc(Place), High(cRamp) - 1);
    Colour := Blend(cRamp[K], cRamp[K + 1], Place - K);
    Result := Result + SysUtils.Format('.q%d{fill:%s}.tq%d{fill:%s}',
      [I, Hex(Colour), I, InkOn(Colour)]);
    { from -1 below the middle to 1 above it }
    Place := 2.0 * I / cSteps - 1.0;
    if Place < 0.0 then
      Colour := Blend(cGrey[Dark], cBelow[Dark], -Place)
    else
      Colour := Blend(cGrey[Dark], cAbove[Dark], Place);
    Result := Result + SysUtils.Format('.d%d{fill:%s}.td%d{fill:%s}',
      [I, Hex(Colour), I, InkOn(Colour)]);
  end;
end;

{ Fill, stroke, and outline in the colour of the background }
function ModeRules(Dark: Boolean): string;
const
  { background, text, quieter text, grid, axis }
  cInks: array[Boolean, 0..4] of string = (
    ('#ffffff', '#191919', '#666666', '#e7e7e7', '#c2c2c2'),
    ('#191919', '#efefef', '#9c9c9c', '#303030', '#474747'));
var
  I: Integer;
begin
  { the rules use classes, so one drawing fits light and dark }
  Result := '.bg{fill:' + cInks[Dark, 0] + '}.dot,.patch,.halo{stroke:' +
    cInks[Dark, 0] + '}.h1,.tag{fill:' + cInks[Dark, 1] +
    '}.t,.te,.tm,.at{fill:' + cInks[Dark, 2] + '}.g{stroke:' +
    cInks[Dark, 3] + '}.ax{stroke:' + cInks[Dark, 4] +
    '}.ref,.hair{stroke:' + cInks[Dark, 2] + '}';
  for I := 0 to MaxSeries - 1 do
    Result := Result + SysUtils.Format('.f%d{fill:%s}.l%d{stroke:%s}',
      [I, cSlots[Dark, I], I, cSlots[Dark, I]]);
end;

function StyleText(WithScales: Boolean; const More: string = ''): string;
begin
  Result := '<style>text{font:11px system-ui,-apple-system,"Segoe UI",' +
    'sans-serif}.h1{font-size:14px;font-weight:600}.te{text-anchor:end}' +
    '.tm,.at{text-anchor:middle}.tag{font-size:11px}.g,.ax{stroke-width:1}' +
    '.line{fill:none;stroke-width:2;stroke-linejoin:round;' +
    'stroke-linecap:round}.dot{stroke-width:2}.wash{fill-opacity:.14}' +
    '.many{fill-opacity:.5}.boxed{fill-opacity:.25}.patch{stroke-width:.5}' +
    '.halo{stroke-width:4;paint-order:stroke;stroke-linejoin:round}' +
    '.ref{stroke-width:1.5;stroke-dasharray:6 4}.hit{fill:transparent}' +
    '.hair{stroke-width:1;opacity:0}.h:hover .hair{opacity:1}' +
    '.b:hover{fill-opacity:.7}.violin{stroke-width:1}' + ModeRules(False);
  if WithScales then
    Result := Result + ScaleRules(False);
  { the browser chooses by the setting of the reader }
  Result := Result + '@media(prefers-color-scheme:dark){' + ModeRules(True);
  if WithScales then
    Result := Result + ScaleRules(True);
  Result := Result + '}' + More + '</style>';
end;

{ The SVG around a drawing }
function Whole(const Title: string; Width, Height: Integer; const Body:
  string; WithScales: Boolean = False; const More: string = ''): string;
begin
  Result := '<svg xmlns="http://www.w3.org/2000/svg" width="' +
    IntToStr(Width) + '" height="' + IntToStr(Height) + '" viewBox="0 0 ' +
    { the title is read aloud by a screen reader }
    IntToStr(Width) + ' ' + IntToStr(Height) + '" role="img" aria-label="' +
    EscapeText(Title) + '">' + StyleText(WithScales, More) +
    '<rect class="bg" width="100%" height="100%"/>';
  if Title <> '' then
    Result := Result + TextAt(12, 22, Title, 'h1');
  Result := Result + Body + '</svg>';
end;

{ ---- Tables ---- }

function RowOf(const Cells: TStringArray; Head: Boolean): string;
var
  I: Integer;
begin
  Result := '<tr>';
  for I := 0 to High(Cells) do
    if Head then
      Result := Result + '<th>' + EscapeText(Cells[I]) + '</th>'
    else
      Result := Result + '<td>' + EscapeText(Cells[I]) + '</td>';
  Result := Result + '</tr>'#10;
end;

{ ---- Scales ---- }

function PlaceOf(const Scale: TChart.TScale; Value: Double): Double;
begin
  { a straight line from Lo and Hi to A and B, in pixels }
  Result := Scale.A + (Value - Scale.Lo) / (Scale.Hi - Scale.Lo) *
    (Scale.B - Scale.A);
end;

procedure Extend(var Scale: TChart.TScale; const X: TDoubleArray);
  { entry point }
var
  I: Integer;
begin
  for I := 0 to High(X) do
  begin
    if Math.IsNan(X[I]) then
      { a gap in the values does not matter for the ends }
      Continue;
    if Math.IsInfinite(X[I]) then
      raise EChartError.Create('an infinite value');
    Scale.Lo := Math.Min(Scale.Lo, X[I]);
    Scale.Hi := Math.Max(Scale.Hi, X[I]);
  end;
end;

{ Room of a share Part on both sides, and an end for a single value }
procedure Widen(var Scale: TChart.TScale; Part: Double);
var
  Room: Double;
begin
  { nothing has been added yet }
  if Scale.Lo > Scale.Hi then
  begin
    Scale.Lo := 0.0;
    Scale.Hi := 1.0;
  end
  { all values are equal, or nearly }
  else if Scale.Hi - Scale.Lo <= 1e-9 * Math.Max(Abs(Scale.Lo),
    Abs(Scale.Hi)) then
  begin
    Room := Math.Max(0.05 * Abs(Scale.Lo), 1e-6);
    if Scale.Lo = 0.0 then
      Room := 0.5;
    Scale.Lo := Scale.Lo - Room;
    Scale.Hi := Scale.Hi + Room;
  end
  else
  begin
    Room := Part * (Scale.Hi - Scale.Lo);
    Scale.Lo := Scale.Lo - Room;
    Scale.Hi := Scale.Hi + Room;
  end;
end;

function EmptyScale: TChart.TScale;
begin
  Result := Default(TChart.TScale);
  { any value is below the one and above the other }
  Result.Lo := Math.Infinity;
  Result.Hi := Math.NegInfinity;
end;

{ The points of a line; a missing one starts a new piece }
function PathOf(const SX, SY: TChart.TScale; const X, Y: TDoubleArray):
  string;
var
  I: Integer;
  Fresh: Boolean;
  Parts: TTextParts;
begin
  Parts := TTextParts.Create;
  try
    Fresh := True;
    for I := 0 to High(X) do
      if Math.IsNan(X[I]) or Math.IsNan(Y[I]) then
        Fresh := True
      else
      begin
        { M moves the pen, L draws }
        if Fresh then
          Parts.Append('M')
        else
          Parts.Append('L');
        Parts.Append(P(PlaceOf(SX, X[I])));
        Parts.Append(' ');
        Parts.Append(P(PlaceOf(SY, Y[I])));
        Fresh := False;
      end;
    Result := Parts.Text;
  finally
    Parts.Free;
  end;
end;

{ The area between two lines, a piece for each run without a gap }
function BandPath(const SX, SY: TChart.TScale; const X, Low,
  High: TDoubleArray): string;
var
  First, Last, I: Integer;

  function Whole(Index: Integer): Boolean;
  begin
    { all three numbers are needed at a place }
    Result := not (Math.IsNan(X[Index]) or Math.IsNan(Low[Index]) or
      Math.IsNan(High[Index]));
  end;

var
  Parts: TTextParts;
begin
  Parts := TTextParts.Create;
  try
    First := 0;
    while First < Length(X) do
    begin
      if not Whole(First) then
      begin
        Inc(First);
        Continue;
      end;
      { the end of the run without a gap }
      Last := First;
      while Last < Length(X) - 1 do
      begin
        if not Whole(Last + 1) then
          Break;
        Inc(Last);
      end;
      { forth along the upper line, back along the lower one }
      for I := First to Last do
        Parts.Append(IfThen(I = First, 'M', 'L') + P(PlaceOf(SX, X[I])) +
          ' ' + P(PlaceOf(SY, High[I])));
      for I := Last downto First do
        Parts.Append('L' + P(PlaceOf(SX, X[I])) + ' ' +
          P(PlaceOf(SY, Low[I])));
      Parts.Append('Z');
      First := Last + 1;
    end;
    Result := Parts.Text;
  finally
    Parts.Free;
  end;
end;

{ A bar from the base to the value, with round corners at the value }
function BarPath(Left, Width, Base, Tip: Double): string;
var
  R, Turn: Double;
begin
  { a low or narrow bar has no room for round corners }
  R := Math.Min(Math.Min(4.0, Width / 2.0), Abs(Base - Tip));
  if Width < 3.0 then
    R := 0.0;
  Turn := R;
  { a bar below 0 has its corners at the bottom }
  if Tip > Base then
    Turn := -R;
  Result := 'M' + P(Left) + ' ' + P(Base) + 'V' + P(Tip + Turn);
  { Q is a curve; its first point is the corner itself }
  if R > 0.0 then
    Result := Result + 'Q' + P(Left) + ' ' + P(Tip) + ' ' + P(Left + R) +
      ' ' + P(Tip);
  Result := Result + 'H' + P(Left + Width - R);
  if R > 0.0 then
    Result := Result + 'Q' + P(Left + Width) + ' ' + P(Tip) + ' ' +
      P(Left + Width) + ' ' + P(Tip + Turn);
  Result := Result + 'V' + P(Base) + 'Z';
end;

{ ---- TChart ---- }

constructor TChart.Create(const ATitle: string; AWidth, AHeight: Integer);
begin
  inherited Create;
  { below that there is no room for the axes }
  if (AWidth < 120) or (AHeight < 100) then
    raise EChartError.Create('a chart needs 120 by 100 pixels or more');
  FTitle := ATitle;
  FWidth := AWidth;
  FHeight := AHeight;
end;

procedure TChart.AddSeries(Kind: TSeriesKind; const X, Y,
  Y2: TDoubleArray; const Name: string; const Labels: TStringArray);
  { entry point }
var
  S: TSeries;
  I, Slot: Integer;
begin
  if Length(X) <> Length(Y) then
    raise EChartError.CreateFmt('%d values of X and %d of Y', [Length(X),
      Length(Y)]);
  if (Labels <> nil) and (Length(Labels) <> Length(X)) then
    raise EChartError.CreateFmt('%d labels for %d points',
      [Length(Labels), Length(X)]);
  { the same name has the same colour }
  { the colours are given in the order of the names }
  Slot := -1;
  for I := 0 to High(FSeries) do
    if FSeries[I].Name = Name then
      Slot := FSeries[I].Slot;
  if Slot < 0 then
  begin
    Slot := 0;
    for I := 0 to High(FSeries) do
      Slot := Math.Max(Slot, FSeries[I].Slot + 1);
  end;
  { more colours could not be told apart }
  if Slot >= MaxSeries then
    raise EChartError.CreateFmt('more than %d series: put the smaller ones ' +
      'together, or make several charts', [MaxSeries]);
  S := Default(TSeries);
  S.Kind := Kind;
  S.Name := Name;
  S.Slot := Slot;
  { copies, so that the caller may use the arrays again }
  S.X := Copy(X);
  S.Y := Copy(Y);
  S.Y2 := Copy(Y2);
  S.Labels := Copy(Labels);
  SetLength(FSeries, Length(FSeries) + 1);
  FSeries[High(FSeries)] := S;
end;

procedure TChart.AddLine(const X, Y: TDoubleArray; const Name: string);
begin
  AddSeries(skLine, X, Y, nil, Name, nil);
end;

procedure TChart.AddPoints(const X, Y: TDoubleArray; const Name: string;
  const Labels: TStringArray);
begin
  AddSeries(skPoints, X, Y, nil, Name, Labels);
end;

procedure TChart.AddBars(const X, Y: TDoubleArray; const Name: string);
begin
  AddSeries(skBars, X, Y, nil, Name, nil);
end;

procedure TChart.AddBand(const X, Low, High: TDoubleArray;
  const Name: string);  { entry point }
begin
  if Length(Low) <> Length(High) then
    raise EChartError.Create('Low and High differ in length');
  AddSeries(skBand, X, Low, High, Name, nil);
end;

procedure TChart.AddArea(const X, Y: TDoubleArray; const Name: string);
begin
  AddSeries(skArea, X, Y, nil, Name, nil);
end;

procedure TChart.AddHistogram(const X: TDoubleArray; Bins: Integer;
  const Name: string);
var
  B: THistogramBins;
  Upper: TDoubleArray;
begin
  B := ChartData.Histogram(X, Bins);
  { one more edge than counts: each bin has a lower and an upper one }
  Upper := Copy(B.Edges, 1, Bins);
  SetLength(B.Edges, Bins);
  { X the lower edges, Y2 the upper ones }
  AddSeries(skBins, B.Edges, B.Counts, Upper, Name, nil);
end;

procedure TChart.AddPlace(const X: TDoubleArray; const Name: string;
  Look: TBoxLook);
var
  B: TBox;
  I, K: Integer;
  V: Double;
begin
  B := Default(TBox);
  B.Name := Name;
  B.Look := Look;
  B.Numbers := ChartData.BoxNumbers(X);
  if Look = blViolin then
    { two bandwidths beyond the values, as seaborn does }
    B.Curve := ChartData.Density(X, 100, 2)
  else if Look = blSwarm then
  begin
    B.Values := ChartData.Present(X);
    { a swarm is drawn from the lowest value up }
    for I := 1 to High(B.Values) do
    begin
      V := B.Values[I];
      K := I;
      while K > 0 do
      begin
        if B.Values[K - 1] <= V then
          Break;
        B.Values[K] := B.Values[K - 1];
        Dec(K);
      end;
      B.Values[K] := V;
    end;
  end;
  { another look at the values of a category stands where it is }
  B.Place := -1;
  K := 0;
  for I := 0 to High(FBoxes) do
  begin
    K := Math.Max(K, FBoxes[I].Place + 1);
    if (FBoxes[I].Name = Name) and (FBoxes[I].Look <> Look) then
      B.Place := FBoxes[I].Place;
  end;
  { a new category comes at the end }
  if B.Place < 0 then
    B.Place := K;
  SetLength(FBoxes, Length(FBoxes) + 1);
  FBoxes[High(FBoxes)] := B;
  SetLength(FCategories, Math.Max(K, B.Place + 1));
  FCategories[B.Place] := Name;
end;

procedure TChart.AddBox(const X: TDoubleArray; const Name: string);
begin
  AddPlace(X, Name, blBox);
end;

procedure TChart.AddViolin(const X: TDoubleArray; const Name: string);
begin
  AddPlace(X, Name, blViolin);
end;

procedure TChart.AddSwarm(const X: TDoubleArray; const Name: string);
begin
  AddPlace(X, Name, blSwarm);
end;

procedure TChart.AddBubbles(const X, Y, Sizes: TDoubleArray; const Name:
  string; const Labels: TStringArray);  { entry point }
var
  I: Integer;
begin
  if Length(Sizes) <> Length(X) then
    raise EChartError.CreateFmt('%d sizes for %d points', [Length(Sizes),
      Length(X)]);
  { the area of a circle cannot be negative or missing }
  for I := 0 to High(Sizes) do
    if Math.IsNan(Sizes[I]) or Math.IsInfinite(Sizes[I]) then
      raise EChartError.Create('a size has to be a number')
    else if Sizes[I] < 0.0 then
      raise EChartError.Create('a size below 0');
  AddSeries(skPoints, X, Y, Sizes, Name, Labels);
end;

procedure TChart.AddRegression(const X, Y: TDoubleArray;
  const Name: string);
var
  R: TRegressionLine;
begin
  R := ChartData.Regression(X, Y);
  { the band first, so that it lies below; one name gives one colour }
  AddBand(R.X, R.Low, R.High, Name);
  AddPoints(X, Y, Name);
  AddLine(R.X, R.Y, Name);
end;

procedure TChart.AddReference(Value: Double; const Name: string);
  { entry point }
begin
  if Math.IsNan(Value) or Math.IsInfinite(Value) then
    raise EChartError.Create('a reference line needs a number');
  SetLength(FReferences, Length(FReferences) + 1);
  FReferences[High(FReferences)].Value := Value;
  FReferences[High(FReferences)].Name := Name;
end;

procedure TChart.AddUpright(Value: Double; const Name: string);
  { entry point }
begin
  if Math.IsNan(Value) or Math.IsInfinite(Value) then
    raise EChartError.Create('a reference line needs a number');
  SetLength(FReferences, Length(FReferences) + 1);
  FReferences[High(FReferences)].Value := Value;
  FReferences[High(FReferences)].Name := Name;
  FReferences[High(FReferences)].Upright := True;
end;

procedure TChart.DatesOnX;
begin
  FDates := True;
end;

procedure TChart.SetCategories(const Labels: TStringArray);
begin
  FCategories := Copy(Labels);
end;

procedure CheckLimits(Lo, Hi: Double);  { entry point }
begin
  if Math.IsNan(Lo) or Math.IsNan(Hi) or Math.IsInfinite(Lo) or
    Math.IsInfinite(Hi) then
    raise EChartError.Create('limits have to be numbers');
  if Lo >= Hi then
    raise EChartError.Create('the lower limit must be below the upper one');
end;

procedure TChart.SetXLimits(Lo, Hi: Double);
begin
  CheckLimits(Lo, Hi);
  SetLength(FXLimits, 2);
  FXLimits[0] := Lo;
  FXLimits[1] := Hi;
end;

procedure TChart.SetYLimits(Lo, Hi: Double);
begin
  CheckLimits(Lo, Hi);
  SetLength(FYLimits, 2);
  FYLimits[0] := Lo;
  FYLimits[1] := Hi;
end;

{ The narrowest distance between two bars that stand beside one another }
function StepOf(const X: TDoubleArray): Double;
var
  I: Integer;
begin
  Result := Math.Infinity;
  { the order of X does not matter, but only neighbours are compared }
  for I := 1 to High(X) do
    if not Math.IsNan(X[I]) and not Math.IsNan(X[I - 1]) then
      if X[I] <> X[I - 1] then
        Result := Math.Min(Result, Abs(X[I] - X[I - 1]));
  { a single bar }
  if Math.IsInfinite(Result) then
    Result := 1.0;
end;

procedure TChart.Ranges(out X, Y: TScale);
var
  I: Integer;
  Step: Double;
  FromZero, Tight: Boolean;
begin
  X := EmptyScale;
  Y := EmptyScale;
  { bars and areas must begin at 0 to be honest }
  FromZero := False;
  { lines may go to the edges, points need room }
  Tight := True;
  Step := 0.0;
  for I := 0 to High(FSeries) do
  begin
    Extend(X, FSeries[I].X);
    Extend(Y, FSeries[I].Y);
    case FSeries[I].Kind of
      skBins:
        begin
          Extend(X, FSeries[I].Y2);
          FromZero := True;
        end;
      skBars:
        begin
          Step := Math.Max(Step, StepOf(FSeries[I].X));
          FromZero := True;
        end;
      skArea: FromZero := True;
      skBand: Extend(Y, FSeries[I].Y2);
      skPoints: Tight := False;
    end;
  end;
  for I := 0 to High(FBoxes) do
  { also the outliers and the ends of the violins must fit }
  begin
    Extend(Y, TDoubleArray.Create(FBoxes[I].Numbers.Low,
      FBoxes[I].Numbers.High));
    Extend(Y, FBoxes[I].Numbers.Outliers);
    Extend(Y, FBoxes[I].Curve.X);
  end;
  { a reference line must be seen, too }
  for I := 0 to High(FReferences) do
    if FReferences[I].Upright then
      Extend(X, TDoubleArray.Create(FReferences[I].Value))
    else
      Extend(Y, TDoubleArray.Create(FReferences[I].Value));
  if FromZero then
    Extend(Y, TDoubleArray.Create(0.0));
  { categories stand at 0, 1, 2 and so on, with half a place around }
  if FCategories <> nil then
  begin
    X.Lo := -0.5;
    X.Hi := High(FCategories) + 0.5;
  end
  { half a bar on both sides }
  else if Step > 0.0 then
  begin
    X.Lo := X.Lo - Step / 2.0;
    X.Hi := X.Hi + Step / 2.0;
    Widen(X, 0.0);
  end
  else if Tight then
    Widen(X, 0.0)
  else
    Widen(X, 0.05);
  { nothing below the bars when all of them stand above 0 }
  Tight := FromZero and (Y.Lo = 0.0) and (Y.Hi > 0.0);
  Widen(Y, 0.05);
  if Tight then
    Y.Lo := 0.0;
  { limits that were asked for replace all of this }
  if FXLimits <> nil then
  begin
    X.Lo := FXLimits[0];
    X.Hi := FXLimits[1];
  end;
  if FYLimits <> nil then
  begin
    Y.Lo := FYLimits[0];
    Y.Hi := FYLimits[1];
  end;
end;

procedure TChart.Ticks(const Scale: TScale; Vertical: Boolean;
  Count: Integer; out Places: TDoubleArray; out Labels: TStringArray);
var
  I, N, Skip: Integer;
  Widest: Double;
begin
  Places := nil;
  Labels := nil;
  if not Vertical and (FCategories <> nil) then
  begin
    { every label, or every second one... when they are too wide }
    Widest := 0.0;
    for I := 0 to High(FCategories) do
      { upright, the labels are never too wide }
      Widest := Math.Max(Widest, TextWidth(FCategories[I]));
    Skip := Math.Max(1, Math.Ceil((Widest + 8.0) * Length(FCategories) /
      Abs(Scale.B - Scale.A)));
    N := 0;
    SetLength(Places, Length(FCategories));
    SetLength(Labels, Length(FCategories));
    for I := 0 to High(FCategories) do
      { only those within the limits }
      if (I mod Skip = 0) and (I >= Scale.Lo) and (I <= Scale.Hi) then
      begin
        Places[N] := I;
        Labels[N] := FCategories[I];
        Inc(N);
      end;
    SetLength(Places, N);
    SetLength(Labels, N);
  end
  { dates have their own steps and labels }
  else if not Vertical and FDates then
    Places := ChartData.DateTicks(Scale.Lo, Scale.Hi, Count, Labels)
  else
  begin
    Places := ChartData.RoundTicks(Scale.Lo, Scale.Hi, Count);
    if Vertical then
      TickLabels(Places, FYStyle, Labels)
    else
      TickLabels(Places, FXStyle, Labels);
  end;
end;

{ Sets the ends of the scales and draws grid, axes and their texts }
function TChart.Frame(var X, Y: TScale; Left, Top, Right, Bottom: Double;
  Small: Boolean): string;
var
  Places: TDoubleArray;
  Labels: TStringArray;
  I, Count: Integer;
  At, Widest: Double;
begin
  Result := '';
  { the picture counts from the top, so the values run upwards }
  Y.A := Bottom;
  Y.B := Top;
  { a line about every 45 pixels }
  Count := Math.Max(2, Trunc((Bottom - Top) / 45.0));
  Ticks(Y, True, Count, Places, Labels);
  Widest := 0.0;
  for I := 0 to High(Labels) do
    Widest := Math.Max(Widest, TextWidth(Labels[I]));
  { the labels decide how much room the axis needs }
  if not Small then
    Left := Left + Widest + 8.0;
  X.A := Left;
  X.B := Right;
  for I := 0 to High(Places) do
  begin
    At := PlaceOf(Y, Places[I]);
    Result := Result + LineAt(Left, At, Right, At, 'g') +
      TextAt(Left - 6.0, At + 4.0, Labels[I], 'te');
  end;
  { the axis lies at 0 if that can be seen, otherwise at the bottom }
  At := Bottom;
  if (Y.Lo < 0.0) and (Y.Hi > 0.0) then
    At := PlaceOf(Y, 0.0);
  Result := Result + LineAt(Left, At, Right, At, 'ax');
  { a label about every 85 pixels }
  Count := Math.Max(2, Trunc((Right - Left) / 85.0));
  if Small then
    Count := 3;
  Ticks(X, False, Count, Places, Labels);
  for I := 0 to High(Places) do
    Result := Result + TextAt(PlaceOf(X, Places[I]), Bottom + 16.0,
      Labels[I], 'tm');
  if FXTitle <> '' then
    Result := Result + TextAt((Left + Right) / 2.0, Bottom + 34.0, FXTitle,
      'at');
  if FYTitle <> '' then
    { turned to read upwards }
    Result := Result + '<text class="at" transform="translate(' +
      P(Left - Widest - 16.0) + ' ' + P((Top + Bottom) / 2.0) +
      ') rotate(-90)">' + EscapeText(FYTitle) + '</text>';
end;

function TChart.XText(Value: Double): string;
begin
  if Math.IsNan(Value) then
    Exit('missing');
  { the name of the category at a whole place }
  if (FCategories <> nil) and (Value = Int(Value)) and (Value >= 0.0) and
    (Value <= High(FCategories)) then
    Exit(FCategories[Trunc(Value)]);
  if FDates then
  begin
    { the time only if there is one }
    if Frac(Value) = 0.0 then
      Exit(FormatDateTime('yyyy"-"mm"-"dd', Value));
    Exit(FormatDateTime('yyyy"-"mm"-"dd" "hh":"nn', Value));
  end;
  Result := Number(Value, FXStyle);
end;

function TChart.YText(Value: Double): string;
begin
  Result := Number(Value, FYStyle);
end;

function Named(const Name, Rest: string): string;
begin
  Result := Rest;
  if Name <> '' then
    Result := Name + ': ' + Rest;
end;

function TChart.BarMarks(const X, Y: TScale; Index, Place,
  Count: Integer): string;
var
  I: Integer;
  Left, Width, Slot, Base: Double;
  Parts: TTextParts;
begin
  Parts := TTextParts.Create;
  try
    { bars grow from 0, or from the edge if 0 cannot be seen }
    Base := PlaceOf(Y, Math.Max(Y.Lo, Math.Min(Y.Hi, 0.0)));
    for I := 0 to High(FSeries[Index].X) do
    begin
      { no bar for a missing value }
      if Math.IsNan(FSeries[Index].X[I]) or
        Math.IsNan(FSeries[Index].Y[I]) then
        Continue;
      { a bin is as wide as its edges are apart }
      if FSeries[Index].Kind = skBins then
      begin
        Left := PlaceOf(X, FSeries[Index].X[I]);
        Width := PlaceOf(X, FSeries[Index].Y2[I]) - Left;
        { a gap of two pixels, if there is room }
        if Width > 6.0 then
        begin
          Left := Left + 1.0;
          Width := Width - 2.0;
        end;
      end
      else
      begin
        { the bars of several series share the step between two places }
        Slot := StepOf(FSeries[Index].X) / (X.Hi - X.Lo) * (X.B - X.A);
        Width := Slot / Count * 0.8;
        if Width > 6.0 then
          Width := Math.Min(24.0, Width - 2.0);
        Width := Math.Max(Width, 0.8);
        { side by side around the middle }
        Left := PlaceOf(X, FSeries[Index].X[I]) + (Place - Count / 2.0) *
          (Width + IfThen(Width > 6.0, 2.0, 0.0));
        if Width > 6.0 then
          Left := Left + 1.0;
      end;
      { a bar without a height is not drawn }
      if FSeries[Index].Y[I] = 0.0 then
        Continue;
      Parts.Append('<path class="b f' + IntToStr(FSeries[Index].Slot) +
        '" d="' + BarPath(Left, Width, Base, PlaceOf(Y,
        { cut off at the limits }
        Math.Max(Y.Lo, Math.Min(Y.Hi, FSeries[Index].Y[I])))) + '">');
      if FSeries[Index].Kind = skBins then
        Parts.Append(TitleOf(Named(FSeries[Index].Name,
          SysUtils.Format('%d from %s to %s', [Round(FSeries[Index].Y[I]),
          XText(FSeries[Index].X[I]), XText(FSeries[Index].Y2[I])]))))
      else
        Parts.Append(TitleOf(XText(FSeries[Index].X[I]) + #10 +
          Named(FSeries[Index].Name, YText(FSeries[Index].Y[I]))));
      Parts.Append('</path>');
    end;
    Result := Parts.Text;
  finally
    Parts.Free;
  end;
end;

function TChart.ViolinMarks(const X, Y: TScale; const B: TBox; Widest:
  Double): string;
var
  I: Integer;
  Middle, Half: Double;
  Parts: TTextParts;

  function PointAt(Side: Integer): string;
  begin
    { the density to the left or right, the widest violin fills the place }
    Result := P(Middle + Side * Half * B.Curve.Y[I] / Widest) + ' ' +
      P(PlaceOf(Y, B.Curve.X[I]));
  end;

begin
  Middle := PlaceOf(X, B.Place);
  { 0.4 of a place on each side, so that violins do not touch }
  Half := 0.4 * (X.B - X.A) / (X.Hi - X.Lo);
  Parts := TTextParts.Create;
  try
    Parts.Append('<g>' + TitleOf(SysUtils.Format(
      '%s'#10'upper quartile %s'#10'median %s'#10'lower quartile %s'#10 +
      '%d values', [B.Name, YText(B.Numbers.Q3), YText(B.Numbers.Median),
      YText(B.Numbers.Q1), B.Numbers.Count])) +
      '<path class="violin f0 l0 boxed" d="');
    { up on the left side, down on the right one }
    for I := 0 to High(B.Curve.X) do
      Parts.Append(IfThen(I = 0, 'M', 'L') + PointAt(-1));
    for I := High(B.Curve.X) downto 0 do
      Parts.Append('L' + PointAt(1));
    { the whiskers, the box of the quartiles and the median inside }
    Parts.Append('Z"/>' + LineAt(Middle, PlaceOf(Y, B.Numbers.Low), Middle,
      PlaceOf(Y, B.Numbers.High), 'l0') +
      '<rect class="f0" x="' + P(Middle - 3.0) + '" y="' +
      P(PlaceOf(Y, B.Numbers.Q3)) + '" width="6" height="' +
      P(PlaceOf(Y, B.Numbers.Q1) - PlaceOf(Y, B.Numbers.Q3)) + '"/>' +
      LineAt(Middle - 8.0, PlaceOf(Y, B.Numbers.Median), Middle + 8.0,
        PlaceOf(Y, B.Numbers.Median), 'line l0') + '</g>');
    Result := Parts.Text;
  finally
    Parts.Free;
  end;
end;

function TChart.SwarmMarks(const X, Y: TScale; const B: TBox): string;
const
  cRadius = 3.0;
  cApart = 2.0 * cRadius + 0.4;
var
  I, K, First, Side: Integer;
  Middle, Room, Up, Best, Try_, Reach: Double;
  Free_: Boolean;
  Ups, Offsets: TDoubleArray;
  Parts: TTextParts;

  { does it touch a point that stands already? }
  function Touches(Offset: Double): Boolean;
  var
    J: Integer;
  begin
    { a tiny tolerance, so that points that just touch are allowed }
    for J := First to I - 1 do
      if Sqr(Ups[J] - Up) + Sqr(Offsets[J] - Offset) <
        Sqr(cApart) - 1E-6 then
        Exit(True);
    Result := False;
  end;

begin
  Middle := PlaceOf(X, B.Place);
  { how far a point may go to the side }
  Room := 0.45 * (X.B - X.A) / (X.Hi - X.Lo);
  Ups := nil;
  Offsets := nil;
  SetLength(Ups, Length(B.Values));
  SetLength(Offsets, Length(B.Values));
  First := 0;
  Parts := TTextParts.Create;
  try
    for I := 0 to High(B.Values) do
    begin
      Up := PlaceOf(Y, B.Values[I]);
      Ups[I] := Up;
      { the values rise, so points far below cannot be touched any more }
      while Abs(Ups[First] - Up) >= cApart do
        Inc(First);
      { in the middle, or beside one of the points near it }
      Best := 0.0;
      Free_ := not Touches(0.0);
      if not Free_ then
      begin
        { if no place is free, the point goes to the edge of its room }
        Best := Room;
        for K := First to I - 1 do
        begin
          { so far to the side that it just touches point K }
          Reach := Sqrt(Sqr(cApart) - Sqr(Ups[K] - Up));
          for Side := 0 to 1 do
          begin
            Try_ := Offsets[K] + (2 * Side - 1) * Reach;
            if (Abs(Try_) < Abs(Best)) and not Touches(Try_) then
              Best := Try_;
          end;
        end;
      end;
      Offsets[I] := Best;
      { a point outside of the limits is not drawn, but keeps its place }
      if (B.Values[I] >= Y.Lo) and (B.Values[I] <= Y.Hi) then
        Parts.Append('<circle class="swarm f0" cx="' + P(Middle + Best) +
          '" cy="' + P(Up) + '" r="' + P(cRadius) + '">' + TitleOf(B.Name +
          #10 + YText(B.Values[I])) + '</circle>');
    end;
    Result := Parts.Text;
  finally
    Parts.Free;
  end;
end;

function TChart.BoxMarks(const X, Y: TScale): string;
var
  I, J: Integer;
  Width, Middle, Widest: Double;
begin
  Result := '';
  { one scale for all violins, so that their areas can be compared }
  Widest := 0.0;
  for I := 0 to High(FBoxes) do
    for J := 0 to High(FBoxes[I].Curve.Y) do
      Widest := Math.Max(Widest, FBoxes[I].Curve.Y[J]);
  for I := 0 to High(FBoxes) do
    if FBoxes[I].Look = blViolin then
      Result := Result + ViolinMarks(X, Y, FBoxes[I], Widest);
  { a box takes 0.6 of its place, but at most 48 pixels }
  Width := Math.Min(48.0, 0.6 * (X.B - X.A) / Math.Max(1,
    Length(FCategories)));
  for I := 0 to High(FBoxes) do
    with FBoxes[I].Numbers do
    begin
      { violins are drawn above, swarms below }
      if FBoxes[I].Look <> blBox then
        Continue;
      Middle := PlaceOf(X, FBoxes[I].Place);
      Result := Result + '<g>' + TitleOf(SysUtils.Format(
        '%s'#10'high %s'#10'upper quartile %s'#10'median %s'#10 +
        'lower quartile %s'#10'low %s'#10'%d outliers of %d',
        [FBoxes[I].Name, YText(High), YText(Q3), YText(Median), YText(Q1),
        YText(Low), Length(Outliers), Count])) +
        { the whiskers, their ends, the box and the median }
        LineAt(Middle, PlaceOf(Y, High), Middle, PlaceOf(Y, Q3), 'l0') +
        LineAt(Middle, PlaceOf(Y, Q1), Middle, PlaceOf(Y, Low), 'l0') +
        LineAt(Middle - Width / 4.0, PlaceOf(Y, High), Middle + Width / 4.0,
          PlaceOf(Y, High), 'l0') +
        LineAt(Middle - Width / 4.0, PlaceOf(Y, Low), Middle + Width / 4.0,
          PlaceOf(Y, Low), 'l0') +
        '<rect class="f0 l0 boxed" x="' + P(Middle - Width / 2.0) + '" y="' +
        P(PlaceOf(Y, Q3)) + '" width="' + P(Width) + '" height="' +
        P(PlaceOf(Y, Q1) - PlaceOf(Y, Q3)) + '"/>' +
        LineAt(Middle - Width / 2.0, PlaceOf(Y, Median), Middle + Width /
          2.0, PlaceOf(Y, Median), 'line l0') + '</g>';
      for J := 0 to Length(Outliers) - 1 do
        Result := Result + '<circle class="f0 many" cx="' + P(Middle) +
          '" cy="' + P(PlaceOf(Y, Outliers[J])) + '" r="3">' +
          TitleOf(FBoxes[I].Name + #10 + YText(Outliers[J])) + '</circle>';
    end;
  { the swarms last, so that they lie on the boxes }
  for I := 0 to High(FBoxes) do
    if FBoxes[I].Look = blSwarm then
      Result := Result + SwarmMarks(X, Y, FBoxes[I]);
end;

function TChart.PointMarks(const X, Y: TScale; const S: TSeries): string;
var
  I: Integer;
  Look, Radius, Text: string;
  Parts: TTextParts;
  Order: array of Integer = nil;
  Largest: Double;
  N, K: Integer;
  { the left ends, middles and widths of the labels so far }
  Taken: array of array[0..2] of Double = nil;

  { How many points and labels a text of this place would lie on }
  function Hits(Left, Middle, Width: Double): Integer;
  var
    K: Integer;
    U, V: Double;
  begin
    Result := 0;
    { out of the drawing is as bad as a point }
    if (Left < X.A) or (Left + Width > X.B + 12.0) then
      Inc(Result);
    for K := 0 to Length(S.X) - 1 do
    begin
      if Math.IsNan(S.X[K]) or Math.IsNan(S.Y[K]) then
        Continue;
      U := PlaceOf(X, S.X[K]);
      V := PlaceOf(Y, S.Y[K]);
      { within the width of the text and near its line }
      if (U > Left - 5.0) and (U < Left + Width + 5.0) and
        (Abs(V - Middle) < 10.0) then
        Inc(Result);
    end;
    { the labels that are there already }
    for K := 0 to High(Taken) do
      if (Taken[K][0] < Left + Width) and (Left < Taken[K][0] +
        Taken[K][2]) and (Abs(Taken[K][1] - Middle) < 12.0) then
        Inc(Result);
  end;

  { of a bubble, in pixels }
  function RadiusOf(Index: Integer): Double;
  begin
    Result := 5.0;
    { the area shows the size, so the radius follows its square root }
    if S.Y2 <> nil then
      Result := 2.5 + 21.5 * Sqrt(S.Y2[Index] / Largest);
  end;

  { Right of the point, left, above or below: where it hits the least }
  function LabelAt(Index: Integer): string;
  var
    K, Best, Fewest, Count: Integer;
    Width, U, V, Away: Double;
    Lefts, Middles: array[0..3] of Double;
  begin
    Width := TextWidth(S.Labels[Index]);
    U := PlaceOf(X, S.X[Index]);
    V := PlaceOf(Y, S.Y[Index]);
    Away := RadiusOf(Index) + 3.0;
    Lefts[0] := U + Away;
    Lefts[1] := U - Away - Width;
    Lefts[2] := U - Width / 2.0;
    Lefts[3] := Lefts[2];
    Middles[0] := V;
    Middles[1] := V;
    Middles[2] := V - Away - 5.0;
    Middles[3] := V + Away + 5.0;
    Best := 0;
    Fewest := MaxInt;
    { the first of the best places wins, so right is preferred }
    for K := 0 to 3 do
    begin
      Count := Hits(Lefts[K], Middles[K], Width);
      if Count < Fewest then
      begin
        Fewest := Count;
        Best := K;
      end;
    end;
    { later labels must avoid this one }
    SetLength(Taken, Length(Taken) + 1);
    Taken[High(Taken)][0] := Lefts[Best];
    Taken[High(Taken)][1] := Middles[Best];
    Taken[High(Taken)][2] := Width;
    Result := TextAt(Lefts[Best], Middles[Best] + 4.0, S.Labels[Index],
      'tag halo');
  end;

begin
  Look := 'dot';
  Radius := '5';
  { bubbles are see-through, as they may cover one another }
  if S.Y2 <> nil then
    Look := 'dot many'
  { many points: smaller, see-through and without an outline }
  else if Length(S.X) > 150 then
  begin
    Look := 'many';
    Radius := '3';
  end;
  { the large ones below the small ones }
  Largest := 0.0;
  SetLength(Order, Length(S.X));
  for I := 0 to High(Order) do
  begin
    K := I;
    if S.Y2 <> nil then
    begin
      Largest := Math.Max(Largest, S.Y2[I]);
      { insertion by the size, the largest first }
      while K > 0 do
      begin
        if S.Y2[Order[K - 1]] >= S.Y2[I] then
          Break;
        Order[K] := Order[K - 1];
        Dec(K);
      end;
    end;
    Order[K] := I;
  end;
  { all sizes are 0; avoid a division by 0 }
  if Largest = 0.0 then
    Largest := 1.0;
  Parts := TTextParts.Create;
  try
    for N := 0 to High(Order) do
    begin
      I := Order[N];
      if Math.IsNan(S.X[I]) or Math.IsNan(S.Y[I]) then
        Continue;
      if (S.X[I] < X.Lo) or (S.X[I] > X.Hi) or (S.Y[I] < Y.Lo) or
        (S.Y[I] > Y.Hi) then
        Continue;
      { the text below the mouse: a name, the place and the size }
      Text := S.Name;
      if S.Labels <> nil then
        Text := S.Labels[I];
      if Text <> '' then
        Text := Text + #10;
      Parts.Append('<circle class="' + Look + ' f' + IntToStr(S.Slot) +
        '" cx="' + P(PlaceOf(X, S.X[I])) + '" cy="' + P(PlaceOf(Y, S.Y[I])) +
        '" r="');
      Text := Text + XText(S.X[I]) + ', ' + YText(S.Y[I]);
      if S.Y2 <> nil then
      begin
        Radius := P(RadiusOf(I));
        Text := Text + #10'size ' + Number(S.Y2[I], nsPlain);
      end;
      Parts.Append(Radius + '">' + TitleOf(Text) + '</circle>');
      if S.Labels <> nil then
        if S.Labels[I] <> '' then
          Parts.Append(LabelAt(I));
    end;
    Result := Parts.Text;
  finally
    Parts.Free;
  end;
end;

{ The upright stripes over the lines that tell all values at their X }
function TChart.Slices(const X, Y: TScale): string;
var
  Main, I, J, K, Every: Integer;
  Left, Right, At: Double;
  Text: string;
  Next: array of Integer = nil;
  Parts: TTextParts;
begin
  { the longest line decides where the stripes stand }
  Main := -1;
  for I := 0 to High(FSeries) do
    if FSeries[I].Kind in [skLine, skArea] then
      if Main < 0 then
        Main := I
      else if Length(FSeries[I].X) > Length(FSeries[Main].X) then
        Main := I;
  if Main < 0 then
    Exit('');
  { one point needs no stripes }
  if Length(FSeries[Main].X) < 2 then
    Exit('');
  SetLength(Next, Length(FSeries));
  Parts := TTextParts.Create;
  try
    { three pixels each, or more }
    { narrower stripes would be hard to hit and make the file large }
    Every := Math.Max(1, Math.Ceil(3.0 * Length(FSeries[Main].X) /
      (X.B - X.A)));
    I := 0;
    while I < Length(FSeries[Main].X) do
    begin
      At := FSeries[Main].X[I];
      if not Math.IsNan(At) and (At >= X.Lo) and (At <= X.Hi) then
      begin
        Text := XText(At);
        for J := 0 to High(FSeries) do
          if FSeries[J].Kind in [skLine, skArea, skBand] then
          begin
            { the value at the same X, if the series has one }
            { each series is searched on from where it was, as X rises }
            K := Next[J];
            while K < Length(FSeries[J].X) do
            begin
              if FSeries[J].X[K] >= At then
                Break;
              Inc(K);
            end;
            Next[J] := K;
            if K < Length(FSeries[J].X) then
              if FSeries[J].X[K] = At then
                if FSeries[J].Kind = skBand then
                  Text := Text + #10 + Named(FSeries[J].Name,
                    YText(FSeries[J].Y[K]) + ' to ' +
                    YText(FSeries[J].Y2[K]))
                else
                  Text := Text + #10 + Named(FSeries[J].Name,
                    YText(FSeries[J].Y[K]));
          end;
        At := PlaceOf(X, At);
        { a stripe goes halfway to its neighbours }
        Left := X.A;
        Right := X.B;
        if I >= Every then
          if not Math.IsNan(FSeries[Main].X[I - Every]) then
            Left := Math.Max(X.A, (At + PlaceOf(X,
              FSeries[Main].X[I - Every])) / 2.0);
        if I + Every < Length(FSeries[Main].X) then
          if not Math.IsNan(FSeries[Main].X[I + Every]) then
            Right := Math.Min(X.B, (At + PlaceOf(X,
              FSeries[Main].X[I + Every])) / 2.0);
        if Right > Left then
          Parts.Append('<g class="h">' + TitleOf(Text) +
            '<rect class="hit" x="' + P(Left) + '" y="' + P(Y.B) +
            '" width="' + P(Right - Left) + '" height="' + P(Y.A - Y.B) +
            '"/>' + LineAt(At, Y.B, At, Y.A, 'hair') + '</g>');
      end;
      Inc(I, Every);
    end;
    Result := Parts.Text;
  finally
    Parts.Free;
  end;
end;

function TChart.Marks(const X, Y: TScale): string;
var
  I, Bars, Bar: Integer;
  Zero: TDoubleArray;
  At: Double;
  Slot: string;
begin
  Result := '';
  Bars := 0;
  for I := 0 to High(FSeries) do
    if FSeries[I].Kind = skBars then
      Inc(Bars);
  { the areas lie below, then bars, lines and points }
  for I := 0 to High(FSeries) do
  begin
    Slot := IntToStr(FSeries[I].Slot);
    if FSeries[I].Kind = skBand then
      Result := Result + '<path class="wash f' + Slot + '" d="' +
        BandPath(X, Y, FSeries[I].X, FSeries[I].Y, FSeries[I].Y2) + '"/>'
    else if FSeries[I].Kind = skArea then
    { an area is a band from 0 up }
    begin
      Zero := nil;
      SetLength(Zero, Length(FSeries[I].X));
      Result := Result + '<path class="wash f' + Slot + '" d="' +
        BandPath(X, Y, FSeries[I].X, Zero, FSeries[I].Y) + '"/>';
    end;
  end;
  Bar := 0;
  for I := 0 to High(FSeries) do
    if FSeries[I].Kind = skBars then
    begin
      Result := Result + BarMarks(X, Y, I, Bar, Bars);
      Inc(Bar);
    end
    else if FSeries[I].Kind = skBins then
      Result := Result + BarMarks(X, Y, I, 0, 1);
  Result := Result + BoxMarks(X, Y);
  for I := 0 to High(FReferences) do
  begin
    if FReferences[I].Upright then
    begin
      At := PlaceOf(X, FReferences[I].Value);
      Result := Result + LineAt(At, Y.A, At, Y.B, 'ref') + TextAt(At + 4.0,
        Y.B + 10.0, FReferences[I].Name + ' ' + XText(FReferences[I].Value),
        'halo');
      Continue;
    end;
    At := PlaceOf(Y, FReferences[I].Value);
    Result := Result + LineAt(X.A, At, X.B, At, 'ref') + TextAt(X.B - 2.0,
      At - 5.0, FReferences[I].Name + ' ' + YText(FReferences[I].Value),
      'te halo');
  end;
  for I := 0 to High(FSeries) do
    if FSeries[I].Kind = skPoints then
      Result := Result + PointMarks(X, Y, FSeries[I]);
  { the lines on top of the points }
  for I := 0 to High(FSeries) do
    if FSeries[I].Kind in [skLine, skArea] then
      Result := Result + '<path class="line l' + IntToStr(FSeries[I].Slot) +
        '" d="' + PathOf(X, Y, FSeries[I].X, FSeries[I].Y) + '"/>';
  { the stripes would lie over the texts of points and bars }
  { the mouse should find the bars themselves }
  if Bars = 0 then
  begin
    for I := 0 to High(FSeries) do
      if FSeries[I].Kind in [skPoints, skBins] then
        Exit;
    Result := Result + Slices(X, Y);
  end;
end;

function TChart.LegendCount: Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(FSeries) do
    if FSeries[I].Name <> '' then
      { so many colours as there are names }
      Result := Math.Max(Result, FSeries[I].Slot + 1);
end;

function TChart.Legend(Top: Double): string;
var
  I, Slot: Integer;
  Left: Double;
begin
  Result := '';
  Left := 12.0;
  { each colour once, even if several series share it }
  for Slot := 0 to MaxSeries - 1 do
    for I := 0 to High(FSeries) do
      if (FSeries[I].Slot = Slot) and (FSeries[I].Name <> '') then
      begin
        Result := Result + '<rect class="f' + IntToStr(Slot) + '" x="' +
          P(Left) + '" y="' + P(Top - 9.0) +
          '" width="10" height="10" rx="2"/>' + TextAt(Left + 15.0, Top,
          FSeries[I].Name, 't');
        { the box, the gap and the next entry }
        Left := Left + TextWidth(FSeries[I].Name) + 33.0;
        Break;
      end;
end;

{ A row for each X, a column for each series that has it }
function TChart.TableText: string;
var
  Cells: TStringArray;
  I, J, Column: Integer;
  At: Double;
  Next: array of Integer = nil;
  Sorted, Seen: Boolean;
  Parts: TTextParts;
begin
  Cells := nil;
  Parts := TTextParts.Create;
  try
    Parts.Append('<table>'#10);
    if FBoxes <> nil then
    begin
      Parts.Append(RowOf(TStringArray.Create('', 'low', 'lower quartile',
        'median', 'upper quartile', 'high', 'outliers', 'values'), True));
      for I := 0 to High(FBoxes) do
        with FBoxes[I].Numbers do
        begin
          { a second look at the same values }
          { the look is different, but the numbers are the same }
          Seen := False;
          for J := 0 to I - 1 do
            Seen := Seen or ((FBoxes[J].Place = FBoxes[I].Place) and
              (FBoxes[J].Numbers.Count = Count));
          if Seen then
            Continue;
          Parts.Append(RowOf(TStringArray.Create(FBoxes[I].Name, YText(Low),
            YText(Q1), YText(Median), YText(Q3), YText(High),
            IntToStr(Length(Outliers)), IntToStr(Count)), False));
        end;
    end;
    for I := 0 to High(FReferences) do
      Parts.Append(RowOf(TStringArray.Create(FReferences[I].Name,
        IfThen(FReferences[I].Upright, XText(FReferences[I].Value),
        YText(FReferences[I].Value))), False));
    { series in the order of X share their rows }
    { only if every X rises without gaps }
    Sorted := True;
    for I := 0 to High(FSeries) do
    begin
      if not (FSeries[I].Kind in [skLine, skArea, skBars]) then
        Sorted := False;
      for J := 0 to High(FSeries[I].X) do
        if Math.IsNan(FSeries[I].X[J]) then
          Sorted := False
        else if J > 0 then
          if FSeries[I].X[J] <= FSeries[I].X[J - 1] then
            Sorted := False;
      if not Sorted then
        Break;
    end;
    if Sorted and (FSeries <> nil) then
    begin
      SetLength(Next, Length(FSeries));
      SetLength(Cells, Length(FSeries) + 1);
      Cells[0] := IfThen(FXTitle <> '', FXTitle, 'x');
      for I := 0 to High(FSeries) do
        Cells[I + 1] := IfThen(FSeries[I].Name <> '', FSeries[I].Name,
          IfThen(FYTitle <> '', FYTitle, 'y'));
      Parts.Append(RowOf(Cells, True));
      { like merging sorted lists: the lowest X that is left comes next }
      repeat
        At := Math.Infinity;
        for I := 0 to High(FSeries) do
          if Next[I] < Length(FSeries[I].X) then
            At := Math.Min(At, FSeries[I].X[Next[I]]);
        if Math.IsInfinite(At) then
          Break;
        { a series without this X has an empty cell }
        Cells[0] := XText(At);
        for I := 0 to High(FSeries) do
        begin
          Cells[I + 1] := '';
          if Next[I] < Length(FSeries[I].X) then
            if FSeries[I].X[Next[I]] = At then
            begin
              Cells[I + 1] := YText(FSeries[I].Y[Next[I]]);
              Inc(Next[I]);
            end;
        end;
        Parts.Append(RowOf(Cells, False));
      until False;
    end
    { otherwise each series gets its own rows }
    else
      for I := 0 to High(FSeries) do
        with FSeries[I] do
        begin
          case Kind of
            skBins: Cells := TStringArray.Create('from', 'to', 'count');
            skBand: Cells := TStringArray.Create('x', 'low', 'high');
          else
            Cells := TStringArray.Create('x', 'y');
            if Y2 <> nil then
              Cells := TStringArray.Create('x', 'y', 'size');
          end;
          if (FXTitle <> '') and (Kind <> skBins) then
            Cells[0] := FXTitle;
          if (FYTitle <> '') and not (Kind in [skBins, skBand]) then
            Cells[1] := FYTitle;
          { the number of columns before the labels are added }
          Column := Length(Cells);
          if Labels <> nil then
            Insert('', Cells, 0);
          if Name <> '' then
            Cells[High(Cells)] := Cells[High(Cells)] + ' (' + Name + ')';
          Parts.Append(RowOf(Cells, True));
          for J := 0 to High(X) do
          begin
            if Kind = skBins then
              Cells := TStringArray.Create(XText(X[J]), XText(Y2[J]),
                IntToStr(Round(Y[J])))
            else if Kind = skPoints then
            begin
              Cells := TStringArray.Create(XText(X[J]), YText(Y[J]));
              if Column = 3 then
                Insert(Number(Y2[J], nsPlain), Cells, 2);
            end
            else if Column = 3 then
              Cells := TStringArray.Create(XText(X[J]), YText(Y[J]),
                YText(Y2[J]))
            else
              Cells := TStringArray.Create(XText(X[J]), YText(Y[J]));
            if Labels <> nil then
              Insert(Labels[J], Cells, 0);
            { one row for each point }
            Parts.Append(RowOf(Cells, False));
          end;
        end;
    Parts.Append('</table>');
    Result := Parts.Text;
  finally
    Parts.Free;
  end;
end;

function TChart.Picture: TPicture;
var
  X, Y: TScale;
  Top, Left, Bottom: Double;
  Body: string;
begin
  { what is above and beside the drawing takes away from its room }
  Ranges(X, Y);
  Top := 14.0;
  if FTitle <> '' then
    Top := 40.0;
  Body := '';
  { a single series needs no legend }
  if LegendCount > 1 then
  begin
    Body := Legend(Top + 4.0);
    Top := Top + 20.0;
  end;
  Left := 12.0;
  { room for the title of the axis }
  if FYTitle <> '' then
    Left := 30.0;
  Bottom := FHeight - 26.0;
  if FXTitle <> '' then
    Bottom := FHeight - 44.0;
  Body := Body + Frame(X, Y, Left, Top, FWidth - 16.0, Bottom, False);
  Body := Body + Marks(X, Y);
  Result := Default(TPicture);
  Result.Title := FTitle;
  Result.Svg := Whole(FTitle, FWidth, FHeight, Body);
  Result.Table := TableText;
end;

{ ---- Matrices ---- }

function Counting(Count: Integer): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Math.Max(0, Count));
  for I := 0 to High(Result) do
    Result[I] := I;
end;

{ The colour step of a value }
function StepAt(Value, Lo, Hi: Double): string;
begin
  { all values are equal: the middle of the scale }
  if Hi <= Lo then
    Exit(IntToStr(cSteps div 2));
  { the nearest step; values beyond the ends get the outermost colour }
  Result := IntToStr(Math.EnsureRange(Trunc((Value - Lo) / (Hi - Lo) *
    cSteps + 0.5), 0, cSteps));
end;

procedure CheckGrid(const Grid: TGrid; Rows, Columns: Integer);
  { entry point }
var
  I, J: Integer;
begin
  if (Rows = 0) or (Columns = 0) then
    raise EChartError.Create('no values');
  if Length(Grid) <> Rows then
    raise EChartError.CreateFmt('%d rows of values for %d', [Length(Grid),
      Rows]);
  for I := 0 to Rows - 1 do
  begin
    if Length(Grid[I]) <> Columns then
      raise EChartError.CreateFmt('%d values in row %d instead of %d',
        [Length(Grid[I]), I, Columns]);
    for J := 0 to Columns - 1 do
      if Math.IsInfinite(Grid[I][J]) then
        raise EChartError.Create('an infinite value');
  end;
end;

function Heatmap(const Title: string; const Rows, Columns: TStringArray;
  const Values: TGrid; Diverging: Boolean; Limit: Double;
  LowerOnly: Boolean; Width: Integer): TPicture;  { entry point }
const
  cCellFormats: array[Boolean] of string = ('%.3g', '%.2f');
var
  Left, Top, CellWidth, CellHeight, At, Lo, Hi: Double;
  I, J, Skip, Height: Integer;
  Body, Shade, Look: string;
  Cells, KeyLabels: TStringArray;
  Range: TChart.TScale;
begin
  CheckGrid(Values, Length(Rows), Length(Columns));
  if Width < 200 then
    raise EChartError.Create('a heatmap needs 200 pixels or more');
  Range := EmptyScale;
  for I := 0 to High(Rows) do
    Extend(Range, Values[I]);
  Lo := Range.Lo;
  Hi := Range.Hi;
  Look := 'q';
  { the colours go both ways from 0, equally far }
  if Diverging then
  begin
    if not (Limit > 0.0) then
      raise EChartError.Create('Limit must be above 0');
    Lo := -Limit;
    Hi := Limit;
    Look := 'd';
  end;
  { the longest name of a row decides the left edge }
  Left := 0.0;
  for I := 0 to High(Rows) do
    Left := Math.Max(Left, TextWidth(Rows[I]));
  Left := Left + 20.0;
  Top := 40.0;
  CellWidth := (Width - Left - 76.0) / Length(Columns);
  { nearly square, but neither flat nor high }
  CellHeight := Math.EnsureRange(CellWidth, 18.0, 44.0);
  Height := Math.Ceil(Top + CellHeight * Length(Rows) + 28.0);
  Body := '';
  Result := Default(TPicture);
  Cells := Copy(Columns);
  Insert('', Cells, 0);
  Result.Table := '<table>'#10 + RowOf(Cells, True);
  for I := 0 to High(Rows) do
  begin
    Cells[0] := Rows[I];
    At := Top + I * CellHeight;
    Body := Body + TextAt(Left - 8.0, At + CellHeight / 2.0 + 4.0, Rows[I],
      'te');
    for J := 0 to High(Columns) do
    begin
      Cells[J + 1] := '';
      { the upper half of a correlation matrix only repeats the lower one }
      if Math.IsNan(Values[I][J]) or (LowerOnly and (J >= I)) then
        Continue;
      Cells[J + 1] := Number(Values[I][J], nsPlain);
      Shade := Look + StepAt(Values[I][J], Lo, Hi);
      Body := Body + '<rect class="b ' + Shade + '" x="' + P(Left + J *
        CellWidth + 1.0) + '" y="' + P(At + 1.0) + '" width="' +
        P(CellWidth - 2.0) + '" height="' + P(CellHeight - 2.0) +
        '" rx="2">' + TitleOf(Rows[I] + ', ' + Columns[J] + #10 +
        Cells[J + 1]) + '</rect>';
      { the number itself only if it fits into the cell }
      if CellWidth >= 38.0 then
        Body := Body + '<text class="t' + Shade + '" text-anchor="middle" ' +
          'pointer-events="none" x="' + P(Left + (J + 0.5) * CellWidth) +
          '" y="' + P(At + CellHeight / 2.0 + 4.0) + '">' +
          SysUtils.Format(cCellFormats[Diverging], [Values[I][J]],
          Settings) + '</text>';
    end;
    Result.Table := Result.Table + RowOf(Cells, False);
  end;
  Result.Table := Result.Table + '</table>';
  { every label, or every second one and so on }
  At := 0.0;
  for J := 0 to High(Columns) do
    At := Math.Max(At, TextWidth(Columns[J]));
  Skip := Math.Max(1, Math.Ceil((At + 6.0) / CellWidth));
  for J := 0 to High(Columns) do
    if J mod Skip = 0 then
      Body := Body + TextAt(Left + (J + 0.5) * CellWidth, Height - 12.0,
        Columns[J], 'tm');
  { the key at the right }
  { the highest value at the top }
  At := Math.Min(12.0, (Height - Top - 28.0) / (cSteps + 1));
  for I := 0 to cSteps do
    Body := Body + '<rect class="' + Look + IntToStr(cSteps - I) + '" x="' +
      P(Width - 62.0) + '" y="' + P(Top + I * At) + '" width="12" height="' +
      P(At + 0.5) + '"/>';
  TickLabels(TDoubleArray.Create(Lo, Hi), nsPlain, KeyLabels);
  Body := Body + TextAt(Width - 45.0, Top + 9.0, Number(Hi, nsPlain), 't') +
    TextAt(Width - 45.0, Top + (cSteps + 1) * At, Number(Lo, nsPlain), 't');
  { the middle is always 0 here }
  if Diverging and (At >= 5.0) then
    Body := Body + TextAt(Width - 45.0, Top + (cSteps / 2.0 + 0.5) * At +
      4.0, '0', 't');
  Result.Title := Title;
  Result.Svg := Whole(Title, Width, Height, Body, True);
end;

function PieChart(const Title: string; const Labels: TStringArray;
  const Values: TDoubleArray; const Explode: TDoubleArray; Start: Double;
  Width: Integer): TPicture;  { entry point }
const
  cAnchors: array[-1..1] of string = ('te', 'tm', 't');
var
  I, Side, Height: Integer;
  Sum, Radius, Angle, Turn, Middle, X, Y, Out_, Share: Double;
  Body, Shape, Text: string;
begin
  { more than eight slices could not be told apart }
  if (Values = nil) or (Length(Values) > MaxSeries) or
    (Length(Labels) <> Length(Values)) or
    ((Explode <> nil) and (Length(Explode) <> Length(Values))) then
    raise EChartError.Create('a pie needs one to eight values, and a ' +
      'label for each of them');
  if Width < 300 then
    raise EChartError.Create('a pie needs 300 pixels or more');
  Sum := 0.0;
  for I := 0 to High(Values) do
  begin
    if Math.IsNan(Values[I]) or Math.IsInfinite(Values[I]) or
      (Values[I] < 0.0) then
      raise EChartError.Create('a slice of a pie cannot be negative');
    Sum := Sum + Values[I];
  end;
  if not (Sum > 0.0) or Math.IsInfinite(Sum) then
    raise EChartError.Create('a pie needs something to divide');
  { half of the width for the pie, the rest for the labels }
  Radius := Width * 0.25;
  Height := Math.Ceil(2.0 * Radius + 110.0);
  Body := '';
  Result := Default(TPicture);
  Result.Table := '<table>'#10 + RowOf(TStringArray.Create('', 'Value',
    'Share'), True);
  { from degrees, counted from the right against the clock }
  Angle := Start * Pi / 180.0;
  for I := 0 to High(Values) do
  begin
    Share := Values[I] / Sum;
    Turn := 2.0 * Pi * Share;
    Middle := Angle + Turn / 2.0;
    { an exploded slice moves out along its middle }
    Out_ := 0.0;
    if Explode <> nil then
      Out_ := Explode[I] * Radius;
    X := Width / 2.0 + Out_ * Cos(Middle);
    { minus, as the picture counts from the top }
    Y := Height / 2.0 + 10.0 - Out_ * Sin(Middle);
    Text := SysUtils.Format('%.1f%%', [Share * 100.0], Settings);
    if Share > 0.9999 then
      { an arc back to where it begins would be nothing }
      Shape := '<circle class="b dot f' + IntToStr(I) + '" cx="' + P(X) +
        '" cy="' + P(Y) + '" r="' + P(Radius) + '">'
    else
      Shape := '<path class="b dot f' + IntToStr(I) + '" d="M' + P(X) + ' ' +
        P(Y) + 'L' + P(X + Radius * Cos(Angle)) + ' ' +
        P(Y - Radius * Sin(Angle)) + 'A' + P(Radius) + ' ' + P(Radius) +
        { the first 1 is for an arc of more than half a circle }
        ' 0 ' + IntToStr(Ord(Share > 0.5)) + ' 0 ' +
        P(X + Radius * Cos(Angle + Turn)) + ' ' +
        P(Y - Radius * Sin(Angle + Turn)) + 'Z">';
    Body := Body + Shape + TitleOf(Labels[I] + #10 +
      Number(Values[I], nsPlain) + ', ' + Text);
    if Share > 0.9999 then
      Body := Body + '</circle>'
    else
      Body := Body + '</path>';
    { the label outside, on the side where the slice is }
    { a slice of nothing has no label }
    if Share > 0.0 then
    begin
      { above and below the pie the label is centred }
      Side := 0;
      if Abs(Cos(Middle)) > 0.2 then
        Side := Math.Sign(Cos(Middle));
      Body := Body + TextAt(X + (Radius + 10.0) * Cos(Middle), Y -
        (Radius + 14.0) * Sin(Middle) + 4.0, Labels[I] + ' ' + Text,
        cAnchors[Side]);
    end;
    Result.Table := Result.Table + RowOf(TStringArray.Create(Labels[I],
      Number(Values[I], nsPlain), Text), False);
    Angle := Angle + Turn;
  end;
  Result.Table := Result.Table + '</table>';
  Result.Title := Title;
  Result.Svg := Whole(Title, Width, Height, Body, False);
end;

function ScatterMatrix(const Title: string; const Names: TStringArray;
  const Columns: TGrid; Width: Integer): TPicture;  { entry point }
var
  I, J, K, N, Height: Integer;
  Cell, Left, Top: Double;
  Chart: TChart;
  X, Y: TChart.TScale;
  Body: string;
  Cells: TStringArray;
  Parts: TTextParts;
begin
  N := Length(Names);
  if (N < 2) or (N <> Length(Columns)) then
    raise EChartError.Create('a scatter matrix needs two or more columns ' +
      'and a name for each');
  for I := 1 to N - 1 do
    if Length(Columns[I]) <> Length(Columns[0]) then
      raise EChartError.Create('columns of different length');
  Cell := (Width - 60.0) / N;
  if Cell < 60.0 then
    raise EChartError.Create('too many columns for this width');
  { the cells are a little wider than high }
  Height := Math.Ceil(44.0 + N * Cell * 0.8 + 30.0);
  Body := '';
  for I := 0 to N - 1 do
    { every column against every other one }
    for J := 0 to N - 1 do
    begin
      Chart := TChart.Create('');
      try
        { the diagonal shows the distribution of one column }
        if I = J then
          Chart.AddHistogram(Columns[I], 20)
        else
          Chart.AddPoints(Columns[J], Columns[I]);
        { each cell is a chart without an axis of its own }
        Chart.Ranges(X, Y);
        Left := 44.0 + J * Cell + 5.0;
        Top := 44.0 + I * Cell * 0.8 + 5.0;
        X.A := Left;
        X.B := Left + Cell - 10.0;
        Y.A := Top + Cell * 0.8 - 10.0;
        Y.B := Top;
        Body := Body + LineAt(X.A, Y.A, X.B, Y.A, 'ax') + LineAt(X.A, Y.A,
          X.A, Y.B, 'ax') + Chart.Marks(X, Y);
      finally
        Chart.Free;
      end;
      { names only along the lower and the left edge }
      if I = N - 1 then
        Body := Body + TextAt((X.A + X.B) / 2.0, Height - 12.0, Names[J],
          'at');
      if J = 0 then
        Body := Body + '<text class="at" transform="translate(28 ' +
          P((Y.A + Y.B) / 2.0) + ') rotate(-90)">' + EscapeText(Names[I]) +
          '</text>';
    end;
  Result := Default(TPicture);
  Result.Title := Title;
  Result.Svg := Whole(Title, Width, Height, Body);
  Cells := nil;
  SetLength(Cells, N);
  Parts := TTextParts.Create;
  try
    Parts.Append('<table>'#10 + RowOf(Names, True));
    for K := 0 to High(Columns[0]) do
    begin
      for I := 0 to N - 1 do
        Cells[I] := Number(Columns[I][K], nsPlain);
      Parts.Append(RowOf(Cells, False));
    end;
    Parts.Append('</table>');
    Result.Table := Parts.Text;
  finally
    Parts.Free;
  end;
end;

function JointPlot(const Title, XTitle, YTitle: string; const X,
  Y: TDoubleArray; Style: TNumberStyle; Width: Integer): TPicture;
const
  Side = 70.0;                   { the height of the histograms }
var
  Chart: TChart;
  SX, SY, Up: TChart.TScale;
  Body, Path: string;
  R: TRegressionLine;

  { The histogram and density of the values along one side }
  procedure AddSide(const V: TDoubleArray; const Along: TChart.TScale;
    Upright: Boolean);
  var
    B: THistogramBins;
    Curve: TCurve;
    K: Integer;
    Tallest, Total, A, C, Size: Double;
  begin
    { the counts become a density, to share one scale with the curve }
    B := ChartData.Histogram(V, 25);
    Curve := ChartData.Density(V);
    Tallest := 0.0;
    Total := 0.0;
    for K := 0 to High(B.Counts) do
      Total := Total + B.Counts[K];
    { the area of all bars together }
    Total := Total * (B.Edges[1] - B.Edges[0]);
    for K := 0 to High(B.Counts) do
      Tallest := Math.Max(Tallest, B.Counts[K] / Total);
    for K := 0 to High(Curve.Y) do
      Tallest := Math.Max(Tallest, Curve.Y[K]);
    for K := 0 to High(B.Counts) do
    begin
      if B.Counts[K] = 0.0 then
        Continue;
      { where the bar begins and ends along the axis }
      A := PlaceOf(Along, B.Edges[K]);
      C := PlaceOf(Along, B.Edges[K + 1]);
      Size := B.Counts[K] / Total / Tallest * (Side - 6.0);
      { above the drawing, or to the right of it }
      if Upright then
        Body := Body + '<rect class="b f0 boxed" x="' + P(A + 1.0) +
          '" y="' + P(SY.B - 6.0 - Size) + '" width="' + P(Math.Max(0.5,
          C - A - 2.0)) + '" height="' + P(Size) + '">'
      else
        Body := Body + '<rect class="b f0 boxed" x="' + P(SX.B + 6.0) +
          '" y="' + P(C + 1.0) + '" width="' + P(Size) + '" height="' +
          P(Math.Max(0.5, A - C - 2.0)) + '">';
      Body := Body + TitleOf(SysUtils.Format('%d from %s to %s',
        [Round(B.Counts[K]), Number(B.Edges[K], Style),
        Number(B.Edges[K + 1], Style)])) + '</rect>';
    end;
    Path := '';
    for K := 0 to High(Curve.X) do
    begin
      { the curve goes beyond the axis; that part is left out }
      if (Curve.X[K] < Along.Lo) or (Curve.X[K] > Along.Hi) then
        Continue;
      A := PlaceOf(Along, Curve.X[K]);
      Size := Curve.Y[K] / Tallest * (Side - 6.0);
      Path := Path + IfThen(Path = '', 'M', 'L');
      if Upright then
        Path := Path + P(A) + ' ' + P(SY.B - 6.0 - Size)
      else
        Path := Path + P(SX.B + 6.0 + Size) + ' ' + P(A);
    end;
    Body := Body + '<path class="line l0" d="' + Path + '"/>';
  end;

begin
  R := ChartData.Regression(X, Y);
  Chart := TChart.Create(Title, Width, Width);
  try
    Chart.XTitle := XTitle;
    Chart.YTitle := YTitle;
    Chart.XStyle := Style;
    Chart.YStyle := Style;
    Chart.AddBand(R.X, R.Low, R.High, 'line');
    Chart.AddPoints(X, Y, 'points');
    Chart.AddLine(R.X, R.Y, 'line');
    { the points in the first colour, the line in the second }
    { the same colour for the band and the line }
    Chart.FSeries[0].Slot := 1;
    Chart.FSeries[1].Slot := 0;
    Chart.FSeries[2].Slot := 1;
    Chart.Ranges(SX, SY);
    { AddSide needs the scales with the ends that Frame sets }
    Up := SX;
    Body := Chart.Frame(SX, SY, 30.0, 40.0 + Side, Width - 16.0 - Side,
      Width - 44.0, False);
    Up := SX;
    AddSide(X, Up, True);
    Up := SY;
    AddSide(Y, Up, False);
    Body := Body + Chart.Marks(SX, SY) + TextAt(SX.B - 2.0, SY.A - 8.0,
      SysUtils.Format('slope %.3g, correlation %.3g', [R.Slope,
      R.Correlation], Settings), 'te');
    Result := Default(TPicture);
    Result.Title := Title;
    Result.Svg := Whole(Title, Width, Width, Body);
    { the table should not repeat the line and the band }
    { the points alone }
    Delete(Chart.FSeries, 2, 1);
    Delete(Chart.FSeries, 0, 1);
    Chart.FSeries[0].Name := '';
    Result.Table := Chart.TableText;
  finally
    Chart.Free;
  end;
end;

function BootstrapPlot(const Title: string; const X: TDoubleArray;
  Seed: Int64; Size, Samples: Integer; Style: TNumberStyle;
  Width: Integer): TPicture;
var
  B: TBootstrap;
  I, K, Height: Integer;
  Chart: TChart;
  SX, SY: TChart.TScale;
  V: TDoubleArray;
  Body, Table: string;
  Left, Top, Cell: Double;
const
  cNames: array[0..2] of string = ('Mean', 'Median', 'Midrange');
begin
  B := ChartData.BootstrapSamples(X, Seed, Size, Samples);
  Height := 440;
  { three charts side by side, in two rows }
  Cell := (Width - 12.0) / 3.0;
  Body := '';
  Table := '<table>'#10 + RowOf(TStringArray.Create('', 'low',
    'lower quartile', 'median', 'upper quartile', 'high'), True);
  { above, the value of each sample; below, how they are distributed }
  for I := 0 to 5 do
  begin
    { the three figures one after another }
    case I mod 3 of
      0: V := B.Means;
      1: V := B.Medians;
    else
      V := B.MidRanges;
    end;
    Chart := TChart.Create('');
    try
      if I < 3 then
      begin
        Chart.YStyle := Style;
        Chart.XTitle := 'Sample';
        Chart.YTitle := cNames[I];
        Chart.AddLine(Counting(Samples), V);
      end
      else
      begin
        Chart.XStyle := Style;
        Chart.XTitle := cNames[I mod 3];
        Chart.YTitle := 'Samples';
        Chart.AddHistogram(V, 20);
      end;
      K := I mod 3;
      Left := K * Cell + 26.0;
      Top := 40.0 + (I div 3) * 200.0;
      Chart.Ranges(SX, SY);
      Body := Body + Chart.Frame(SX, SY, Left, Top, (K + 1) * Cell, Top +
        150.0, False);
      Body := Body + Chart.Marks(SX, SY);
    finally
      Chart.Free;
    end;
    if I < 3 then
      { whiskers that reach everything, so low and high are the extremes }
      with ChartData.BoxNumbers(V, 1e9) do
        Table := Table + RowOf(TStringArray.Create(cNames[I], Number(Low,
          Style), Number(Q1, Style), Number(Median, Style), Number(Q3,
          Style), Number(High, Style)), False);
  end;
  Result := Default(TPicture);
  Result.Title := Title;
  Result.Svg := Whole(Title, Width, Height, Body);
  Result.Table := Table + '</table>';
end;

{ ---- Surfaces ---- }

function SurfacePlot(const Title, XTitle, YTitle, ZTitle: string;
  const X, Y: TDoubleArray; const Z: TGrid; ZStyle: TNumberStyle; Turn,
  Tilt: Double; Width: Integer): TPicture;  { entry point }
type
  TPatch = record
    Depth: Double;
    Text: string;
  end;
var
  SX, SY, SZ: TChart.TScale;
  SinTurn, CosTurn, SinTilt, CosTilt, Size, CentreU, CentreV: Double;
  Patches: array of TPatch = nil;
  I, J, K, N, Height: Integer;
  Body: string;
  Places, Row: TDoubleArray;
  Labels, Cells: TStringArray;
  Swap: TPatch;

  { The place of a corner of the box of -0.5 to 0.5, 0.7 high }
  function U(A, B: Double): Double;
  begin
    { the box is turned, then seen from the side }
    Result := CentreU + Size * (-A * SinTurn + B * CosTurn);
  end;

  function V(A, B, C: Double): Double;
  begin
    { the height, and how far the tilt moves the floor }
    Result := CentreV - Size * (C * 0.7 * CosTilt - (A * CosTurn + B *
      SinTurn) * SinTilt);
  end;

  function Corner(A, B, C: Double): string;
  begin
    Result := P(U(A, B)) + ' ' + P(V(A, B, C));
  end;

  procedure Rule(A1, B1, C1, A2, B2, C2: Double);
  begin
    Body := Body + LineAt(U(A1, B1), V(A1, B1, C1), U(A2, B2),
      V(A2, B2, C2), 'g');
  end;

  procedure AddPatch(Row, Column: Integer);
  var
    A1, A2, B1, B2, C1, C2, C3, C4, Mean: Double;
  begin
    { a patch needs all four of its corners }
    if Math.IsNan(Z[Row][Column]) or Math.IsNan(Z[Row + 1][Column]) or
      Math.IsNan(Z[Row + 1][Column + 1]) or Math.IsNan(Z[Row][Column + 1])
      then
      Exit;
    A1 := PlaceOf(SX, X[Row]);
    A2 := PlaceOf(SX, X[Row + 1]);
    B1 := PlaceOf(SY, Y[Column]);
    B2 := PlaceOf(SY, Y[Column + 1]);
    C1 := PlaceOf(SZ, Z[Row][Column]);
    C2 := PlaceOf(SZ, Z[Row + 1][Column]);
    C3 := PlaceOf(SZ, Z[Row + 1][Column + 1]);
    C4 := PlaceOf(SZ, Z[Row][Column + 1]);
    { the mean of the corners gives the colour }
    Mean := (Z[Row][Column] + Z[Row + 1][Column] + Z[Row + 1][Column + 1] +
      Z[Row][Column + 1]) / 4.0;
    { how near the eye the middle of the patch is; the height does not
      matter for patches beside one another }
    { where the patch lies along the line of sight }
    Patches[N].Depth := (A1 + A2) * CosTurn + (B1 + B2) * SinTurn;
    Patches[N].Text := '<path class="patch b q' + StepAt(Mean, SZ.Lo,
      SZ.Hi) + '" d="M' + Corner(A1, B1, C1) + 'L' + Corner(A2, B1, C2) +
      'L' + Corner(A2, B2, C3) + 'L' + Corner(A1, B2, C4) + 'Z">' +
      TitleOf(SysUtils.Format('%s %s to %s'#10'%s %s to %s'#10'%s %s',
      [XTitle, Number(X[Row], nsPlain), Number(X[Row + 1], nsPlain), YTitle,
      Number(Y[Column], nsPlain), Number(Y[Column + 1], nsPlain), ZTitle,
      Number(Mean, ZStyle)])) + '</path>';
    Inc(N);
  end;

  procedure Check(const S: TDoubleArray);
  var
    K: Integer;
  begin
    if Length(S) < 2 then
      raise EChartError.Create('a surface needs two rows and two columns');
    for K := 0 to High(S) do
    begin
      if Math.IsNan(S[K]) or Math.IsInfinite(S[K]) then
        raise EChartError.Create('X and Y have to be numbers');
      { the order of the patches depends on it }
      if K > 0 then
        if S[K] <= S[K - 1] then
          raise EChartError.Create('X and Y have to rise');
    end;
  end;

begin
  Check(X);
  Check(Y);
  CheckGrid(Z, Length(X), Length(Y));
  { within these the two walls behind are always the same ones }
  if not (Turn > -90.0) or not (Turn < 0.0) or not (Tilt >= 0.0) or
    not (Tilt < 90.0) then
    raise EChartError.Create('Turn must lie between -90 and 0, Tilt from 0 ' +
      'to 90');
  Turn := Turn * Pi / 180.0;
  Tilt := Tilt * Pi / 180.0;
  SinTurn := Sin(Turn);
  CosTurn := Cos(Turn);
  SinTilt := Sin(Tilt);
  CosTilt := Cos(Tilt);
  SX := EmptyScale;
  SY := EmptyScale;
  SZ := EmptyScale;
  Extend(SX, X);
  Extend(SY, Y);
  for I := 0 to High(Z) do
    Extend(SZ, Z[I]);
  Widen(SZ, 0.0);
  { the box has the side 1, with its middle at 0 }
  SX.A := -0.5;
  SX.B := 0.5;
  SY.A := -0.5;
  SY.B := 0.5;
  SZ.A := -0.5;
  SZ.B := 0.5;
  { as large as the turned box fits into the width }
  Size := (Width - 170.0) / (CosTurn - SinTurn);
  Height := Math.Ceil(Size * (0.7 * CosTilt + (CosTurn - SinTurn) *
    SinTilt) + 110.0);
  CentreU := Width / 2.0 + 20.0;
  CentreV := (Height - 110.0) / 2.0 + 50.0;
  Body := '';
  { the floor and the two walls behind }
  Places := ChartData.RoundTicks(SX.Lo, SX.Hi, 6);
  TickLabels(Places, nsPlain, Labels);
  for I := 0 to High(Places) do
  begin
    { a line on the floor and one up the wall }
    Rule(PlaceOf(SX, Places[I]), -0.5, -0.5, PlaceOf(SX, Places[I]), 0.5,
      -0.5);
    Rule(PlaceOf(SX, Places[I]), 0.5, -0.5, PlaceOf(SX, Places[I]), 0.5,
      0.5);
    Body := Body + TextAt(U(PlaceOf(SX, Places[I]), -0.55), V(PlaceOf(SX,
      Places[I]), -0.55, -0.5) + 10.0, Labels[I], 'tm');
  end;
  Body := Body + TextAt(U(0.0, -0.66), V(0.0, -0.66, -0.5) + 16.0, XTitle,
    'at');
  Places := ChartData.RoundTicks(SY.Lo, SY.Hi, 6);
  TickLabels(Places, nsPlain, Labels);
  for I := 0 to High(Places) do
  begin
    Rule(-0.5, PlaceOf(SY, Places[I]), -0.5, 0.5, PlaceOf(SY, Places[I]),
      -0.5);
    Rule(-0.5, PlaceOf(SY, Places[I]), -0.5, -0.5, PlaceOf(SY, Places[I]),
      0.5);
    Body := Body + TextAt(U(0.55, PlaceOf(SY, Places[I])), V(0.55,
      PlaceOf(SY, Places[I]), -0.5) + 10.0, Labels[I], 't');
  end;
  Body := Body + TextAt(U(0.72, 0.0), V(0.72, 0.0, -0.5) + 16.0, YTitle,
    't');
  Places := ChartData.RoundTicks(SZ.Lo, SZ.Hi, 6);
  TickLabels(Places, ZStyle, Labels);
  for I := 0 to High(Places) do
  begin
    Rule(-0.5, -0.5, PlaceOf(SZ, Places[I]), -0.5, 0.5, PlaceOf(SZ,
      Places[I]));
    Rule(-0.5, 0.5, PlaceOf(SZ, Places[I]), 0.5, 0.5, PlaceOf(SZ,
      Places[I]));
    Body := Body + TextAt(U(-0.5, -0.5) - 8.0, V(-0.5, -0.5, PlaceOf(SZ,
      Places[I])) + 4.0, Labels[I], 'te');
  end;
  Body := Body + TextAt(12.0, V(-0.5, -0.5, 0.5) - 14.0, ZTitle, 't');
  { from the back to the front }
  { one patch less than points in both directions }
  SetLength(Patches, High(X) * High(Y));
  N := 0;
  for I := 0 to High(X) - 1 do
    for J := 0 to High(Y) - 1 do
      AddPatch(I, J);
  { insertion by the depth, so that near patches cover far ones }
  for I := 1 to N - 1 do
  begin
    Swap := Patches[I];
    K := I;
    while K > 0 do
    begin
      if Patches[K - 1].Depth <= Swap.Depth then
        Break;
      Patches[K] := Patches[K - 1];
      Dec(K);
    end;
    Patches[K] := Swap;
  end;
  for I := 0 to N - 1 do
    Body := Body + Patches[I].Text;
  Result := Default(TPicture);
  Result.Title := Title;
  Result.Svg := Whole(Title, Width, Height, Body, True);
  Cells := nil;
  SetLength(Cells, Length(Y) + 1);
  Cells[0] := XTitle + ' / ' + YTitle;
  for J := 0 to High(Y) do
    Cells[J + 1] := Number(Y[J], nsPlain);
  Result.Table := '<table>'#10 + RowOf(Cells, True);
  for I := 0 to High(X) do
  begin
    Row := Z[I];
    Cells[0] := Number(X[I], nsPlain);
    for J := 0 to High(Y) do
      { a hole in the surface is an empty cell }
      if Math.IsNan(Row[J]) then
        Cells[J + 1] := ''
      else
        Cells[J + 1] := Number(Row[J], ZStyle);
    Result.Table := Result.Table + RowOf(Cells, False);
  end;
  Result.Table := Result.Table + '</table>';
end;

{ ---- Movement ---- }

{ all frames are in the file; the style sheet shows one at a time }
function MovingLine(const Title, XTitle, YTitle: string; const Categories,
  FrameTitles: TStringArray; const Frames: TGrid; const Marked:
  TMarks; const MarkText: string; Seconds: Double; Width,
  Height: Integer): TPicture;  { entry point }
const
  { the first colour, and the red of the last slot }
  cSlot: array[Boolean] of Integer = (0, 7);
var
  Chart: TChart;
  X, Y, All: TChart.TScale;
  I, J: Integer;
  Body, Rules, Text: string;
  Red: Boolean;
  Cells: TStringArray;
  Places: TDoubleArray;
begin
  CheckGrid(Frames, Length(FrameTitles), Length(Categories));
  if (Marked <> nil) and (Length(Marked) <> Length(Frames)) then
    raise EChartError.Create('Marked needs a value for each frame');
  if not (Seconds > 0.0) then
    raise EChartError.Create('Seconds must be above 0');
  Places := Counting(Length(Categories));
  { one scale for all frames, or the axis would jump }
  All := EmptyScale;
  for I := 0 to High(Frames) do
    Extend(All, Frames[I]);
  { from 0, if no value is below it }
  if All.Lo > 0.0 then
    All.Lo := 0.0;
  { here: does the axis begin at 0 }
  Red := All.Lo = 0.0;
  Widen(All, 0.05);
  if Red then
    All.Lo := 0.0;
  Chart := TChart.Create(Title, Width, Height);
  try
    Chart.SetCategories(Categories);
    Chart.SetYLimits(All.Lo, All.Hi);
    Chart.XTitle := XTitle;
    Chart.YTitle := YTitle;
    { the axes are drawn once, below all frames }
    Chart.Ranges(X, Y);
    Body := Chart.Frame(X, Y, 30.0, 62.0, Width - 16.0, Height - 44.0,
      False);
  finally
    Chart.Free;
  end;
  Result := Default(TPicture);
  Cells := Copy(Categories);
  Insert('', Cells, 0);
  Result.Table := '<table>'#10 + RowOf(Cells, True);
  for I := 0 to High(Frames) do
  begin
    { here: is this frame marked }
    Red := False;
    if Marked <> nil then
      Red := Marked[I];
    Text := FrameTitles[I];
    if Red then
      Text := Text + ', ' + MarkText;
    { a delay below 0 starts each one at its own place in the round }
    Body := Body + '<g class="fr" style="animation-delay:' +
      SysUtils.Format('%.3f', [(I - Length(Frames)) * Seconds], Settings) +
      's"><rect class="f' + IntToStr(cSlot[Red]) +
      '" x="12" y="36" width="10" height="10" rx="2"/>' + TextAt(27, 45,
      Text, 'tag') + '<path class="line l' + IntToStr(cSlot[Red]) +
      '" d="' + PathOf(X, Y, Places, Frames[I]) + '"/></g>';
    Cells[0] := Text;
    for J := 0 to High(Categories) do
      Cells[J + 1] := Number(Frames[I][J], nsPlain);
    Result.Table := Result.Table + RowOf(Cells, False);
  end;
  Result.Table := Result.Table + '</table>';
  { visible for one part of the round, then hidden for the rest }
  Rules := SysUtils.Format('@keyframes turn{0%%{visibility:visible}' +
    '%.5f%%{visibility:hidden}100%%{visibility:hidden}}.fr{' +
    'visibility:hidden;animation:turn %.3fs step-end infinite}svg:hover ' +
    { who wants no movement sees the last frame }
    '.fr{animation-play-state:paused}@media(prefers-reduced-motion:' +
    'reduce){.fr{animation:none}.fr:last-of-type{visibility:visible}}',
    [100.0 / Length(Frames), Length(Frames) * Seconds], Settings);
  { a single frame just stays }
  if Length(Frames) = 1 then
    Rules := '';
  Result.Title := Title;
  Result.Svg := Whole(Title, Width, Height, Body, False, Rules);
end;

{ ---- Pages ---- }

function ChartPage(const Title: string; const Pictures: array of TPicture;
  const Intro: string): string;
var
  I: Integer;
  Parts: TTextParts;
begin
  Parts := TTextParts.Create;
  try
    { one file without anything from outside, so it opens everywhere }
    Parts.Append('<!DOCTYPE html>'#10'<html lang="en"><head>' +
      '<meta charset="utf-8">'#10'<meta name="viewport" ' +
      'content="width=device-width,initial-scale=1">'#10'<title>' +
      EscapeText(Title) + '</title>'#10'<style>:root{color-scheme:light ' +
      'dark}body{font:15px/1.5 system-ui,-apple-system,"Segoe UI",' +
      'sans-serif;margin:24px auto;max-width:1360px;padding:0 16px;' +
      'background:#f9f9f9;color:#191919}h1{font-size:22px}main{display:' +
      'flex;flex-wrap:wrap;gap:16px;align-items:flex-start}figure{margin:' +
      '0;padding:8px;background:#fff;border:1px solid rgba(11,11,11,.1);' +
      'border-radius:8px;max-width:100%;box-sizing:border-box}figure svg{' +
      'max-width:100%;height:auto;display:block}details{padding:4px;' +
      'font-size:13px;color:#666}details div{max-height:300px;overflow:' +
      'auto}table{border-collapse:collapse;font-variant-numeric:' +
      'tabular-nums}th,td{padding:2px 10px;text-align:right}' +
      '@media(prefers-color-scheme:dark){body{background:#0b0b0b;color:' +
      '#efefef}figure{background:#191919;border-color:' +
      'rgba(255,255,255,.1)}details{color:#9c9c9c}}</style></head>'#10 +
      '<body><h1>' + EscapeText(Title) + '</h1>'#10);
    Parts.Append(Intro);
    Parts.Append('<main>'#10);
    for I := 0 to High(Pictures) do
    begin
      Parts.Append('<figure>');
      { the drawing is SVG already and must not be escaped }
      Parts.Append(Pictures[I].Svg);
      { the same numbers as text, closed at first }
      Parts.Append('<details><summary>Numbers</summary><div>');
      Parts.Append(Pictures[I].Table);
      Parts.Append('</div></details></figure>'#10);
    end;
    Parts.Append('</main></body></html>'#10);
    Result := Parts.Text;
  finally
    Parts.Free;
  end;
end;

procedure SaveChart(const FileName: string; const Picture: TPicture);
var
  Stream: TFileStream;
  Text: string;
begin
  Text := Picture.Svg;
  { a page for .html, the bare drawing for anything else }
  if SameText(ExtractFileExt(FileName), '.html') then
    Text := ChartPage(Picture.Title, [Picture]);
  Stream := TFileStream.Create(FileName, fmCreate);
  try
    { Text[1] would not exist }
    if Text <> '' then
      Stream.WriteBuffer(Text[1], Length(Text));
  finally
    Stream.Free;
  end;
end;

end.
