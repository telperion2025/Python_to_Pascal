unit PlotX;

{ PlotX - tiny deterministic chart rendering (original design,
  units/extras). ASCII line plot, ASCII horizontal bars, and
  an SVG line plot. Ranges are padded by 5% on each side
  (0.5 when the span is zero); coordinates are rounded
  half-up. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EPlotError = class(Exception);

function RenderAsciiPlot(const Title: string;
  const Xs, Ys: TDoubleArray;
  Width, Height: Integer): string;
function RenderAsciiBars(const Title: string;
  const Labels: TStringArray;
  const Values: TDoubleArray;
  BarWidth: Integer): string;
function RenderSvgLinePlot(const Title: string;
  const Xs, Ys: TDoubleArray;
  WidthPx, HeightPx: Integer): string;

implementation

function FmtG(V: Double): string;
var
  FS: TFormatSettings;
begin
  FS := DefaultFormatSettings;
  { always a point and no grouping, whatever the settings of the machine }
  FS.DecimalSeparator := '.';
  FS.ThousandSeparator := #0;
  { six significant digits, as %g in Python }
  Result := SysUtils.Format('%.6g', [V], FS);
end;

function RoundHalfUp(V: Double): Integer;
begin
  { halves go away from zero; Pascal's Round would take them to the even
    neighbour }
  if V >= 0 then
    Result := Trunc(V + 0.5)
  else
    Result := Trunc(V - 0.5);
end;

function PadRange(MinV, MaxV: Double;
  out Lo, Hi: Double): Double;
var
  Span, Pad: Double;
begin
  Span := MaxV - MinV;
  { all values equal: half a unit on each side, so that the range is not zero
    and can be divided by }
  if Span = 0 then
    Pad := 0.5
  else
    { otherwise 5 percent of the span on each side, as matplotlib does }
    Pad := Span * 0.05;
  Lo := MinV - Pad;
  Hi := MaxV + Pad;
  Result := Pad;
end;

function RenderAsciiPlot(const Title: string;
  const Xs, Ys: TDoubleArray;
  Width, Height: Integer): string;
var
  I, J, X0, Y0, X1, Y1, CX, CY, Steps, S, R, C: Integer;
  MinX, MaxX, MinY, MaxY, LoX, HiX, LoY, HiY: Double;
  Grid: array of TStringArray;
  RowLine, MinStr, MaxStr: string;

  function MapX(V: Double): Integer;
  begin
    { the lowest value goes to column 0, the highest to Width - 1 }
    Result := RoundHalfUp((V - LoX) / (HiX - LoX) * (Width - 1));
  end;

  function MapY(V: Double): Integer;
  begin
    { returns row from bottom }
    Result := RoundHalfUp((V - LoY) / (HiY - LoY) * (Height - 1));
  end;

  procedure Mark(PX, PY: Integer);
  begin
    Grid[PY][PX] := '*';
  end;

begin
  { checks: pairs only, at least one point, and room for a grid }
  if Length(Xs) <> Length(Ys) then
    raise EPlotError.Create('xs and ys must have the same length');
  if Length(Xs) = 0 then
    raise EPlotError.Create('no data');
  if (Width < 2) or (Height < 1) then
    raise EPlotError.Create('width and height must be positive');
  { the smallest and the largest value of each axis }
  MinX := Xs[0];
  MaxX := Xs[0];
  MinY := Ys[0];
  MaxY := Ys[0];
  for I := 1 to High(Xs) do
  begin
    if Xs[I] < MinX then
      MinX := Xs[I];
    if Xs[I] > MaxX then
      MaxX := Xs[I];
    if Ys[I] < MinY then
      MinY := Ys[I];
    if Ys[I] > MaxY then
      MaxY := Ys[I];
  end;
  { the shown ranges are a little wider than the data }
  PadRange(MinX, MaxX, LoX, HiX);
  PadRange(MinY, MaxY, LoY, HiY);
  { a grid of blanks, first index = row counted from the bottom }
  SetLength(Grid, Height);
  for I := 0 to Height - 1 do
  begin
    SetLength(Grid[I], Width);
    for J := 0 to Width - 1 do
      Grid[I][J] := ' ';
  end;

  { the first point has no line before it }
  X0 := MapX(Xs[0]);
  Y0 := MapY(Ys[0]);
  Mark(X0, Y0);
  for I := 1 to High(Xs) do
  begin
    X1 := MapX(Xs[I]);
    Y1 := MapY(Ys[I]);
    { one step for each cell along the longer direction, so that the line has
      no gaps }
    if Abs(X1 - X0) > Abs(Y1 - Y0) then
      Steps := Abs(X1 - X0)
    else
      Steps := Abs(Y1 - Y0);
    { both points in one cell: one step, so that S / Steps is defined }
    if Steps = 0 then
      Steps := 1;
    for S := 0 to Steps do
    begin
      { the points between the two ends, evenly spaced }
      CX := X0 + RoundHalfUp((X1 - X0) * S / Steps);
      CY := Y0 + RoundHalfUp((Y1 - Y0) * S / Steps);
      Mark(CX, CY);
    end;
    { the end of this line is the start of the next one }
    X0 := X1;
    Y0 := Y1;
  end;

  Result := '';
  if Title <> '' then
    Result := Result + Title + #10;
  { the upper border }
  Result := Result + '+' + StringOfChar('-', Width) + '+' + #10;
  { rows are written from the top, the grid counts from the bottom }
  for R := Height - 1 downto 0 do
  begin
    RowLine := '|';
    for C := 0 to Width - 1 do
      RowLine := RowLine + Grid[R][C];
    RowLine := RowLine + '|';
    Result := Result + RowLine + #10;
  end;
  { the lower border, and under it the limits of the X axis }
  Result := Result + '+' + StringOfChar('-', Width) + '+' + #10;
  MinStr := FmtG(LoX);
  MaxStr := FmtG(HiX);
  RowLine := MinStr;
  { the right number ends below the right border; the two borders make the + 2
    }
  while Length(RowLine) + Length(MaxStr) < Width + 2 do
    RowLine := RowLine + ' ';
  RowLine := RowLine + MaxStr;
  Result := Result + RowLine + #10;
end;

function RenderAsciiBars(const Title: string;
  const Labels: TStringArray;
  const Values: TDoubleArray;
  BarWidth: Integer): string;
var
  I, MaxLabel, N, BarLen: Integer;
  MaxAbs: Double;
  LabelPadded, Bar, V: string;
begin
  if Length(Labels) <> Length(Values) then
    raise EPlotError.Create('labels and values must have the same length');
  if BarWidth < 1 then
    raise EPlotError.Create('bar width must be positive');
  Result := '';
  if Title <> '' then
    Result := Result + Title + #10;
  MaxLabel := 0;
  MaxAbs := 0;
  { the longest label sets the column, the largest absolute value sets the
    scale }
  for I := 0 to High(Labels) do
  begin
    if Length(Labels[I]) > MaxLabel then
      MaxLabel := Length(Labels[I]);
    if Abs(Values[I]) > MaxAbs then
      MaxAbs := Abs(Values[I]);
  end;
  for I := 0 to High(Labels) do
  begin
    LabelPadded := Labels[I];
    { all bars start in the same column }
    while Length(LabelPadded) < MaxLabel do
      LabelPadded := LabelPadded + ' ';
    { the largest value gets the full width; when all values are zero there
      are no bars }
    if MaxAbs > 0 then
      N := RoundHalfUp(Abs(Values[I]) / MaxAbs * BarWidth)
    else
      N := 0;
    BarLen := N;
    { negative values have a bar of another character, not another direction }
    if Values[I] < 0 then
      Bar := StringOfChar('-', BarLen)
    else
      Bar := StringOfChar('#', BarLen);
    V := FmtG(Values[I]);
    Result := Result + LabelPadded + ' | ' + Bar + ' ' + V + #10;
  end;
end;

function Fmt2(V: Double): string;
var
  FS: TFormatSettings;
  S: string;
  I: Integer;
begin
  { a point as separator, for SVG knows no other }
  FS := DefaultFormatSettings;
  FS.DecimalSeparator := '.';
  FS.ThousandSeparator := #0;
  S := SysUtils.Format('%.2f', [V], FS);
  { cut zeros at the end, and the point when nothing follows it: 12.50 is
    12.5, 3.00 is 3 }
  I := Length(S);
  while (I > 1) and (S[I] = '0') do
    Dec(I);
  if S[I] = '.' then
    Dec(I);
  Result := Copy(S, 1, I);
end;

function EscapeXmlText(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  { the three characters with a meaning in XML text; quotes matter only in
    attributes }
  for I := 1 to Length(S) do
    case S[I] of
      '&': Result := Result + '&amp;';
      '<': Result := Result + '&lt;';
      '>': Result := Result + '&gt;';
    else
      Result := Result + S[I];
    end;
end;

function RenderSvgLinePlot(const Title: string;
  const Xs, Ys: TDoubleArray;
  WidthPx, HeightPx: Integer): string;
var
  I: Integer;
  MinX, MaxX, MinY, MaxY, LoX, HiX, LoY, HiY: Double;
  Pad: Integer;
  PX, PY: Double;
  Points: string;
begin
  if Length(Xs) <> Length(Ys) then
    raise EPlotError.Create('xs and ys must have the same length');
  if Length(Xs) = 0 then
    raise EPlotError.Create('no data');
  { the range of the data on both axes }
  MinX := Xs[0];
  MaxX := Xs[0];
  MinY := Ys[0];
  MaxY := Ys[0];
  for I := 1 to High(Xs) do
  begin
    if Xs[I] < MinX then
      MinX := Xs[I];
    if Xs[I] > MaxX then
      MaxX := Xs[I];
    if Ys[I] < MinY then
      MinY := Ys[I];
    if Ys[I] > MaxY then
      MaxY := Ys[I];
  end;
  PadRange(MinX, MaxX, LoX, HiX);
  PadRange(MinY, MaxY, LoY, HiY);
  { pixels kept free on every side }
  Pad := 10;
  Points := '';
  for I := 0 to High(Xs) do
  begin
    { X grows to the right }
    PX := Pad + (Xs[I] - LoX) / (HiX - LoX) * (WidthPx - 2 * Pad);
    { Y grows downwards in SVG, so the value is taken from the lower edge }
    PY := (HeightPx - Pad) -
      (Ys[I] - LoY) / (HiY - LoY) * (HeightPx - 2 * Pad);
    { the points of a polyline are separated by blanks }
    if I > 0 then
      Points := Points + ' ';
    Points := Points + Fmt2(PX) + ',' + Fmt2(PY);
  end;
  Result := '<svg xmlns="http://www.w3.org/2000/svg" width="' +
    IntToStr(WidthPx) + '" height="' + IntToStr(HeightPx) +
    '" viewBox="0 0 ' + IntToStr(WidthPx) + ' ' +
    IntToStr(HeightPx) + '">';
  { the title stands in the upper left corner, its base line 14 pixels down }
  if Title <> '' then
    Result := Result + '<text x="10" y="14">' +
      EscapeXmlText(Title) + '</text>';
  Result := Result +
    '<polyline fill="none" stroke="black" points="' +
    Points + '"/></svg>';
end;

end.
