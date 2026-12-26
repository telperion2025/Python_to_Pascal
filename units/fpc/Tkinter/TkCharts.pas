unit TkCharts;

{ TkCharts - charts in a window, drawn on a canvas, for the unit Tkinter.

  After chapter 15 of "Python GUI Programming with Tkinter", second edition
  (LineChartView, and YieldChartView, which Matplotlib draws there); own
  code. For charts in a file or a web page see the unit Charts.

    Chart := TChartView.Create(Window, 800, 400);
    Chart.XTitle := 'Day';
    Chart.YTitle := 'Average height (cm)';
    Chart.AddLine('Lab A', Days, Heights);
    Chart.Pack(['fill', 'both', 'expand', True]);

  The chart is drawn anew when its size changes; the text beside the mouse
  tells the numbers of the nearest value. Series with the same name have the
  same colour. A value that is NaN is left out, and a line has a gap there.
  A picture for a printer: Chart.PostScript(['file', 'chart.eps']). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  PyTypes, Tkinter;

type
  TSeriesLook = (slLine, slPoints, slBars);

  TChartView = class(TCanvas)
  private
    type
      TSeries = record
        Name: string;
        Look: TSeriesLook;
        Colour: Integer;
        Smooth: Boolean;
        X, Y, Sizes: TDoubleArray;
      end;
      TSpot = record
        { in the window }
        Left, Top: Double;
        Text: string;
      end;
    var
      FSeries: array of TSeries;
      FSpots: array of TSpot;
      FCategories: TStringArray;
      FTitle, FXTitle, FYTitle: string;
      { the last size it was drawn for }
      FWide, FHigh: Integer;
      FWaiting: Boolean;
    procedure Add(const Caption: string; Look: TSeriesLook; const X, Y,
      Sizes: TDoubleArray; Smooth: Boolean);
    procedure Resized(Event: TTkEvent);
    procedure Moved(Event: TTkEvent);
    procedure Changed;
    procedure Tell(Spot: Integer);
    procedure SetTitle(const Value: string);
    procedure SetXTitle(const Value: string);
    procedure SetYTitle(const Value: string);
  public
    constructor Create(AMaster: TMisc; Width: Integer = 640;
      Height: Integer = 400);
    procedure AddLine(const Caption: string; const X, Y: TDoubleArray;
      Smooth: Boolean = False);
    { Sizes: the area of each point, as large as they like; nil for all the
      same }
    procedure AddPoints(const Caption: string; const X, Y: TDoubleArray;
      const Sizes: TDoubleArray = nil);
    { several series stand side by side }
    procedure AddBars(const Caption: string; const X, Y: TDoubleArray);
    { the labels of X = 0, 1, 2 ... }
    procedure SetCategories(const Labels: array of string);
    { leaves out all series }
    procedure ClearSeries;
    { This is done by itself, when nothing else is to do }
    procedure Draw;
    { the numbers of the value nearest to a place in the window; '' if none
      is within 30 pixels }
    function TextNear(X, Y: Integer): string;
    property Title: string read FTitle write SetTitle;
    property XTitle: string read FXTitle write SetXTitle;
    property YTitle: string read FYTitle write SetYTitle;
  end;

implementation

uses
  SysUtils, Math, ChartData;

const
  { one colour for each series, in this order }
  cColours: array[0..7] of string = ('#257de0', '#f47230', '#00b894',
    '#f2a600', '#ee7fac', '#008a17', '#6a4ce2', '#ec4647');
  { the greys of the text and the lines }
  cInk = '#191919';
  cQuiet = '#666666';
  cGrid = '#e7e7e7';
  cAxis = '#c2c2c2';

{ as short as it can be, up to 6 figures }
function NumberText(Value: Double): string;
var
  Settings: TFormatSettings;
begin
  { always a point, whatever the system uses }
  Settings := DefaultFormatSettings;
  Settings.DecimalSeparator := '.';
  Result := Format('%.6g', [Value], Settings);
end;

constructor TChartView.Create(AMaster: TMisc; Width, Height: Integer);
begin
  inherited Create(AMaster, ['width', Width, 'height', Height,
    'background', 'white', 'highlightthickness', 0]);
  FWide := Width;
  FHigh := Height;
  { draw again after a change of the size, and show values at the mouse }
  Bind('<Configure>', @Resized);
  Bind('<Motion>', @Moved);
  Bind('<Leave>', @Moved);
  Changed;
end;

{ the chart is drawn once, when the program has nothing else to do }
procedure TChartView.Changed;
begin
  if FWaiting then
    Exit;
  FWaiting := True;
  AfterIdle(@Draw);
end;

procedure TChartView.SetTitle(const Value: string);
begin
  FTitle := Value;
  Changed;
end;

procedure TChartView.SetXTitle(const Value: string);
begin
  FXTitle := Value;
  Changed;
end;

procedure TChartView.SetYTitle(const Value: string);
begin
  FYTitle := Value;
  Changed;
end;

{ checks the values and keeps a copy }
procedure TChartView.Add(const Caption: string; Look: TSeriesLook; const X, Y,
  Sizes: TDoubleArray; Smooth: Boolean);
var
  S: TSeries;
  I: Integer;
begin
  if Length(X) <> Length(Y) then
    raise EChartError.CreateFmt('%d values of X and %d of Y', [Length(X),
      Length(Y)]);
  if (Sizes <> nil) and (Length(Sizes) <> Length(X)) then
    raise EChartError.CreateFmt('%d sizes for %d points', [Length(Sizes),
      Length(X)]);
  { NaN is allowed: it makes a gap }
  for I := 0 to High(X) do
    if Math.IsInfinite(X[I]) or Math.IsInfinite(Y[I]) then
      raise EChartError.Create('an infinite value');
  for I := 0 to High(Sizes) do
    if Math.IsNan(Sizes[I]) or Math.IsInfinite(Sizes[I]) then
      raise EChartError.Create('a size has to be a number')
    else if Sizes[I] < 0 then
      raise EChartError.Create('a size below 0');
  S := Default(TSeries);
  S.Name := Caption;
  S.Look := Look;
  S.X := Copy(X);
  S.Y := Copy(Y);
  S.Sizes := Copy(Sizes);
  S.Smooth := Smooth;
  { a new name has the next colour }
  S.Colour := 0;
  for I := 0 to High(FSeries) do
    S.Colour := Math.Max(S.Colour, FSeries[I].Colour + 1);
  { a second series with the same name has the same colour }
  for I := 0 to High(FSeries) do
    if FSeries[I].Name = Caption then
      S.Colour := FSeries[I].Colour;
  if S.Colour > High(cColours) then
    raise EChartError.CreateFmt('more than %d series', [Length(cColours)]);
  SetLength(FSeries, Length(FSeries) + 1);
  FSeries[High(FSeries)] := S;
  Changed;
end;

procedure TChartView.AddLine(const Caption: string; const X, Y: TDoubleArray;
  Smooth: Boolean);
begin
  Add(Caption, slLine, X, Y, nil, Smooth);
end;

procedure TChartView.AddPoints(const Caption: string; const X, Y: TDoubleArray;
  const Sizes: TDoubleArray);
begin
  Add(Caption, slPoints, X, Y, Sizes, False);
end;

procedure TChartView.AddBars(const Caption: string; const X, Y: TDoubleArray);
begin
  Add(Caption, slBars, X, Y, nil, False);
end;

{ names for the places 0, 1, 2 on the X axis }
procedure TChartView.SetCategories(const Labels: array of string);
var
  I: Integer;
begin
  FCategories := nil;
  SetLength(FCategories, Length(Labels));
  for I := 0 to High(Labels) do
    FCategories[I] := Labels[I];
  Changed;
end;

procedure TChartView.ClearSeries;
begin
  FSeries := nil;
  Changed;
end;

{ the event also comes when only the place has changed }
procedure TChartView.Resized(Event: TTkEvent);
begin
  if (Event.Width = FWide) and (Event.Height = FHigh) then
    Exit;
  FWide := Event.Width;
  FHigh := Event.Height;
  Changed;
end;

{ draws everything from the start }
procedure TChartView.Draw;
var
  Left, Top, Right, Bottom, LoX, HiX, LoY, HiY, At, Room, Largest, Radius,
    Width, Base, Spot: Double;
  I, K, Bars, Bar, Skip: Integer;
  Places: TDoubleArray;
  Line: TTkValue;
  Seen: Boolean;
  Named: string;

  { from a value to a place on the canvas }
  function PlaceX(Value: Double): Double;
  begin
    Result := Left + (Value - LoX) / (HiX - LoX) * (Right - Left);
  end;

  function PlaceY(Value: Double): Double;
  begin
    { the places count from the top down }
    Result := Bottom - (Value - LoY) / (HiY - LoY) * (Bottom - Top);
  end;

  { leaves a little room on both sides }
  procedure Widen(var Lo, Hi: Double; Share: Double);
  begin
    { there are no values }
    if Lo > Hi then
    begin
      Lo := 0;
      Hi := 1;
    end;
    { all values are the same }
    if Hi - Lo <= 1E-9 * Math.Max(Abs(Lo), Abs(Hi)) then
    begin
      Room := Math.Max(0.05 * Abs(Lo), 0.5);
      Share := 1;
    end
    else
      Room := Hi - Lo;
    Lo := Lo - Share * Room;
    Hi := Hi + Share * Room;
  end;

  { draws the points collected in Line, and empties it }
  procedure EndLine;
  var
    N: Integer;
    Points: array of TTkValue;
  begin
    { a line needs two points }
    if Line.Count >= 4 then
    begin
      Points := nil;
      SetLength(Points, Line.Count);
      for N := 0 to High(Points) do
        Points[N] := Line[N];
      CreateLine(Points, ['fill', cColours[FSeries[I].Colour], 'width', 2,
        'smooth', FSeries[I].Smooth, 'capstyle', 'round', 'joinstyle',
        'round', 'tags', 'series']);
    end
    else if Line.Count = 2 then
      { alone between two gaps }
      CreateOval([Line[0].AsFloat - 2, Line[1].AsFloat - 2,
        Line[0].AsFloat + 2, Line[1].AsFloat + 2], ['fill',
        cColours[FSeries[I].Colour], 'width', 0, 'tags', 'series']);
    Line := TkTuple([]);
  end;

  { remembers where a value is and what to say about it }
  procedure AddSpot(X, Y: Double);
  var
    S: TSpot;
  begin
    S.Left := PlaceX(X);
    S.Top := PlaceY(Y);
    S.Text := NumberText(X);
    { a place with a name }
    if (FCategories <> nil) and (X = Int(X)) and (X >= 0) and
      (X <= High(FCategories)) then
      S.Text := FCategories[Trunc(X)];
    S.Text := S.Text + ', ' + NumberText(Y);
    if FSeries[I].Sizes <> nil then
      S.Text := S.Text + ', size ' + NumberText(FSeries[I].Sizes[K]);
    if FSeries[I].Name <> '' then
      S.Text := FSeries[I].Name + ': ' + S.Text;
    SetLength(FSpots, Length(FSpots) + 1);
    FSpots[High(FSpots)] := S;
  end;

begin
  FWaiting := False;
  { the window may be gone meanwhile }
  if not Alive then
    Exit;
  Delete(['all']);
  FSpots := nil;
  { too small for a chart }
  if (FWide < 80) or (FHigh < 60) then
    Exit;

  { ---- the range of the values }
  LoX := Math.Infinity;
  HiX := Math.NegInfinity;
  LoY := Math.Infinity;
  HiY := Math.NegInfinity;
  Bars := 0;
  Largest := 0;
  { only points that have both values }
  for I := 0 to High(FSeries) do
  begin
    if FSeries[I].Look = slBars then
      Inc(Bars);
    for K := 0 to High(FSeries[I].X) do
      if not Math.IsNan(FSeries[I].X[K]) and
        not Math.IsNan(FSeries[I].Y[K]) then
      begin
        LoX := Math.Min(LoX, FSeries[I].X[K]);
        HiX := Math.Max(HiX, FSeries[I].X[K]);
        LoY := Math.Min(LoY, FSeries[I].Y[K]);
        HiY := Math.Max(HiY, FSeries[I].Y[K]);
        if FSeries[I].Sizes <> nil then
          Largest := Math.Max(Largest, FSeries[I].Sizes[K]);
      end;
  end;
  { bars start at 0 }
  if Bars > 0 then
  begin
    LoY := Math.Min(LoY, 0);
    HiY := Math.Max(HiY, 0);
  end;
  { room for half a bar on each side }
  if FCategories <> nil then
  begin
    LoX := -0.5;
    HiX := High(FCategories) + 0.5;
  end
  else if Bars > 0 then
  begin
    LoX := LoX - 0.5;
    HiX := HiX + 0.5;
    Widen(LoX, HiX, 0);
  end
  else
    Widen(LoX, HiX, 0.03);
  { bars that go up stand directly on the axis }
  Seen := (Bars > 0) and (LoY = 0);
  Widen(LoY, HiY, 0.05);
  if Seen then
    LoY := 0;

  { ---- titles and legend }
  Top := 14;
  if FTitle <> '' then
  begin
    CreateText([12, 16], ['text', FTitle, 'anchor', 'w', 'fill', cInk,
      'font', 'TkHeadingFont', 'tags', 'title']);
    Top := 34;
  end;
  { the legend is written from left to right }
  Spot := 12;
  for I := 0 to High(FSeries) do
  begin
    Named := FSeries[I].Name;
    Seen := Named = '';
    { each name once }
    for K := 0 to I - 1 do
      Seen := Seen or (FSeries[K].Name = Named);
    if Seen then
      Continue;
    CreateRectangle([Spot, Top - 2, Spot + 10, Top + 8], ['fill',
      cColours[FSeries[I].Colour], 'width', 0, 'tags', 'legend']);
    K := CreateText([Spot + 15, Top + 3], ['text', Named, 'anchor', 'w',
      'fill', cQuiet, 'tags', 'legend']);
    { the next one starts behind this text }
    Spot := BBox([K])[2] + 16;
  end;
  if Spot > 12 then
    Top := Top + 22;
  Bottom := FHigh - 28;
  if FXTitle <> '' then
  begin
    CreateText([FWide / 2, FHigh - 6], ['text', FXTitle, 'anchor', 's',
      'fill', cQuiet, 'tags', 'xtitle']);
    Bottom := Bottom - 18;
  end;
  Left := 12;
  if FYTitle <> '' then
  begin
    CreateText([14, (Top + Bottom) / 2], ['text', FYTitle, 'angle', 90,
      'fill', cQuiet, 'tags', 'ytitle']);
    Left := 28;
  end;
  Right := FWide - 14;
  { the titles have used up the room }
  if Bottom - Top < 20 then
    Exit;

  { ---- grid and axes }
  { about one line for each 45 pixels }
  Places := ChartData.RoundTicks(LoY, HiY, Math.Max(2,
    Trunc((Bottom - Top) / 45)));
  Room := 0;
  for At in Places do
  { the widest number tells where the chart begins }
  begin
    K := CreateText([0, PlaceY(At)], ['text', NumberText(At), 'anchor', 'e',
      'fill', cQuiet, 'tags', 'ylabel']);
    Room := Math.Max(Room, -BBox([K])[0]);
  end;
  Move('ylabel', Left + Room, 0);
  Left := Left + Room + 6;
  if Right - Left < 20 then
    Exit;
  for At in Places do
    CreateLine([Left, PlaceY(At), Right, PlaceY(At)], ['fill', cGrid,
      'tags', 'grid']);
  { the axis is at 0 if 0 is in the chart }
  Base := Bottom;
  if (LoY < 0) and (HiY > 0) then
    Base := PlaceY(0);
  CreateLine([Left, Base, Right, Base], ['fill', cAxis, 'tags', 'axis']);
  if FCategories <> nil then
  begin
    { every label, or every second one ... when they are too wide }
    Room := 0;
    for K := 0 to High(FCategories) do
    begin
      I := CreateText([PlaceX(K), Bottom + 6], ['text', FCategories[K],
        'anchor', 'n', 'fill', cQuiet, 'tags', 'xlabel']);
      Room := Math.Max(Room, BBox([I])[2] - BBox([I])[0] + 8);
    end;
    { so many labels are needed to have room for one }
    Skip := Math.Max(1, Math.Ceil(Room * Length(FCategories) /
      (Right - Left)));
    if Skip > 1 then
    begin
      Delete(['xlabel']);
      for K := 0 to High(FCategories) do
        if K mod Skip = 0 then
          CreateText([PlaceX(K), Bottom + 6], ['text', FCategories[K],
            'anchor', 'n', 'fill', cQuiet, 'tags', 'xlabel']);
    end;
  end
  else
    for At in ChartData.RoundTicks(LoX, HiX, Math.Max(2,
      Trunc((Right - Left) / 85))) do
      CreateText([PlaceX(At), Bottom + 6], ['text', NumberText(At),
        'anchor', 'n', 'fill', cQuiet, 'tags', 'xlabel']);

  { ---- the values }
  { the bars first, so that lines and points are above them }
  Bar := 0;
  for I := 0 to High(FSeries) do
    if FSeries[I].Look = slBars then
    begin
      { a bar takes its share of the distance to the next one }
      Room := 1;
      for K := 1 to High(FSeries[I].X) do
        if not Math.IsNan(FSeries[I].X[K]) and
          not Math.IsNan(FSeries[I].X[K - 1]) then
          if FSeries[I].X[K] <> FSeries[I].X[K - 1] then
            if (K = 1) or (Abs(FSeries[I].X[K] - FSeries[I].X[K - 1]) <
              Room) then
              Room := Abs(FSeries[I].X[K] - FSeries[I].X[K - 1]);
      { the bars of all series share the place beside each other }
      Width := Room / (HiX - LoX) * (Right - Left) * 0.8 / Bars;
      for K := 0 to High(FSeries[I].X) do
        if not Math.IsNan(FSeries[I].X[K]) and
          not Math.IsNan(FSeries[I].Y[K]) then
        begin
          At := PlaceX(FSeries[I].X[K]) + (Bar - Bars / 2) * Width;
          CreateRectangle([At + 1, PlaceY(FSeries[I].Y[K]), At +
            Math.Max(2, Width - 1), Base], ['fill',
            cColours[FSeries[I].Colour], 'width', 0, 'tags', 'series']);
          AddSpot(FSeries[I].X[K], FSeries[I].Y[K]);
          { the spot is in the middle of the bar }
          FSpots[High(FSpots)].Left := At + Width / 2;
        end;
      Inc(Bar);
    end;
  for I := 0 to High(FSeries) do
    { then lines and points in the order of the series }
    if FSeries[I].Look = slLine then
    begin
      Line := TkTuple([]);
      for K := 0 to High(FSeries[I].X) do
        if Math.IsNan(FSeries[I].X[K]) or Math.IsNan(FSeries[I].Y[K]) then
          { a gap ends the line }
          EndLine
        else
        begin
          SetLength(Line.Items, Length(Line.Items) + 2);
          Line.Items[High(Line.Items) - 1] := PlaceX(FSeries[I].X[K]);
          Line.Items[High(Line.Items)] := PlaceY(FSeries[I].Y[K]);
          AddSpot(FSeries[I].X[K], FSeries[I].Y[K]);
        end;
      EndLine;
    end
    else if FSeries[I].Look = slPoints then
      for K := 0 to High(FSeries[I].X) do
        if not Math.IsNan(FSeries[I].X[K]) and
          not Math.IsNan(FSeries[I].Y[K]) then
        begin
          Radius := 4;
          if (FSeries[I].Sizes <> nil) and (Largest > 0) then
            { the area shows the size, so the radius grows with the root }
            Radius := 2.5 + 17.5 * Sqrt(FSeries[I].Sizes[K] / Largest);
          Spot := PlaceX(FSeries[I].X[K]);
          At := PlaceY(FSeries[I].Y[K]);
          CreateOval([Spot - Radius, At - Radius, Spot + Radius, At +
            Radius], ['fill', cColours[FSeries[I].Colour], 'outline',
            'white', 'tags', 'series']);
          AddSpot(FSeries[I].X[K], FSeries[I].Y[K]);
        end;
end;

{ the number of the nearest value, -1 for none }
function NearestSpot(const Lefts, Tops: TDoubleArray; X, Y: Integer):
  Integer;
var
  I: Integer;
  Least, D: Double;
begin
  Result := -1;
  { not farther than 30 pixels }
  Least := Sqr(30.0);
  for I := 0 to High(Lefts) do
  begin
    D := Sqr(Lefts[I] - X) + Sqr(Tops[I] - Y);
    if D < Least then
    begin
      Least := D;
      Result := I;
    end;
  end;
end;

function TChartView.TextNear(X, Y: Integer): string;
var
  I, Found: Integer;
  Lefts, Tops: TDoubleArray;
begin
  { the places must be up to date }
  if FWaiting then
    Draw;
  Lefts := nil;
  Tops := nil;
  SetLength(Lefts, Length(FSpots));
  SetLength(Tops, Length(FSpots));
  for I := 0 to High(FSpots) do
  begin
    Lefts[I] := FSpots[I].Left;
    Tops[I] := FSpots[I].Top;
  end;
  Found := NearestSpot(Lefts, Tops, X, Y);
  Result := '';
  if Found >= 0 then
    Result := FSpots[Found].Text;
  Tell(Found);
end;

{ the text beside a value, and a ring around it }
procedure TChartView.Tell(Spot: Integer);
var
  Item: Integer;
  Box: TIntArray;
  Shift: Double;
begin
  { the text shown before }
  Delete(['tip']);
  if Spot < 0 then
    Exit;
  with FSpots[Spot] do
  begin
    CreateOval([Left - 5, Top - 5, Left + 5, Top + 5], ['outline', cInk,
      'width', 2, 'tags', 'tip']);
    Item := CreateText([Left + 12, Top - 14], ['text', Text, 'anchor', 'w',
      'fill', cInk, 'tags', TkTuple(['tip', 'tiptext'])]);
  end;
  Box := BBox([Item]);
  { inside the chart }
  { move it back if it goes over the right edge or the top }
  Shift := Math.Min(0, FWide - 6 - Box[2]);
  Move('tiptext', Shift, Math.Max(0, 4 - Box[1]));
  Box := BBox([Item]);
  { a white box behind the text }
  CreateRectangle([Box[0] - 4, Box[1] - 2, Box[2] + 4, Box[3] + 2],
    ['fill', 'white', 'outline', cAxis, 'tags', TkTuple(['tip',
    'tipbox'])]);
  TagRaise('tiptext');
end;

procedure TChartView.Moved(Event: TTkEvent);
begin
  if Event.EventType = etLeave then
    Tell(-1)
  else
    TextNear(Event.X, Event.Y);
end;

end.
