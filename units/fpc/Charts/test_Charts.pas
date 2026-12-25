program test_Charts;

{ Console test runner for ChartData and Charts.
  Bins, box plots, densities, regressions and bootstrap samples are
  compared with charts_goldens.inc, recorded from NumPy, SciPy, Matplotlib
  and statsmodels by src/charts_goldens.py. The pictures are read back with
  an XML parser and their marks compared with places worked out by hand.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, Math, DOM, XMLRead, TestKit, PyTypes, ChartData,
  Charts;

{$I charts_goldens.inc}

type
  TAction = procedure;

function Near(A, B: Double; Tol: Double = 1e-11): Boolean;
begin
  if Math.IsNan(A) or Math.IsNan(B) then
    Exit(False);
  Result := Abs(A - B) <= Tol * Math.Max(1.0, Abs(B));
end;

function Arr(const A: array of Double): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
    Result[I] := A[I];
end;

function Words(const A: array of string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
    Result[I] := A[I];
end;

procedure Same(const Got: TDoubleArray; const Wanted: array of Double;
  const What: string; Tol: Double = 1e-11);
var
  I: Integer;
begin
  TestKit.CheckInt(Length(Wanted), Length(Got), What + ', length');
  for I := 0 to Math.Min(High(Wanted), High(Got)) do
    TestKit.Check(Near(Got[I], Wanted[I], Tol), Format('%s [%d]: %.17g ' +
      'for %.17g', [What, I, Got[I], Wanted[I]]));
end;

{ ---- Numbers ---- }

procedure RunBox(const X, Wanted: array of Double; const What: string);
var
  B: TBoxNumbers;
  Got: TDoubleArray;
  I, K: Integer;
  Swap: Double;
begin
  B := ChartData.BoxNumbers(Arr(X));
  Got := Arr([B.Low, B.Q1, B.Median, B.Q3, B.High]);
  SetLength(Got, 5 + Length(B.Outliers));
  for I := 0 to High(B.Outliers) do
    Got[5 + I] := B.Outliers[I];
  for I := 6 to High(Got) do
    for K := I downto 6 do
      if Got[K] < Got[K - 1] then
      begin
        Swap := Got[K];
        Got[K] := Got[K - 1];
        Got[K - 1] := Swap;
      end;
  Same(Got, Wanted, What);
  TestKit.CheckInt(Length(X), B.Count, What + ', count');
end;

procedure RunNumbers;
var
  H: THistogramBins;
  D: TCurve;
  R: TRegressionLine;
  B: TBootstrap;
  I: Integer;
begin
  H := ChartData.Histogram(Arr(Coarse), 31);
  Same(H.Edges, CoarseBinsEdges, 'coarse edges');
  Same(H.Counts, CoarseBinsCounts, 'coarse counts');
  H := ChartData.Histogram(Arr(Fine), 50);
  Same(H.Edges, FineBinsEdges, 'fine edges');
  Same(H.Counts, FineBinsCounts, 'fine counts');
  H := ChartData.Histogram(Arr([2, 2, Math.NaN]), 2);
  Same(H.Edges, [1.5, 2, 2.5], 'one value');
  Same(H.Counts, [0, 2], 'one value');
  RunBox(Coarse, CoarseBox, 'coarse box');
  RunBox(Fine, FineBox, 'fine box');
  D := ChartData.Density(Arr(Fine), 60);
  Same(D.X, DensityX, 'density, places');
  Same(D.Y, DensityY, 'density');
  R := ChartData.Regression(Arr(Fine), Arr(Share), 0.95, 25);
  TestKit.Check(Near(R.Slope, Slope) and Near(R.Intercept, Intercept) and
    Near(R.Correlation, Correlation), 'regression');
  Same(R.Low, BandLow, 'band below', 1e-9);
  Same(R.High, BandHigh, 'band above', 1e-9);
  I := 0;
  while I < Length(Student) do
  begin
    TestKit.Check(Near(ChartData.StudentQuantile(Student[I],
      Student[I + 1]), Student[I + 2], 1e-9), Format('Student %g %g',
      [Student[I], Student[I + 1]]));
    Inc(I, 3);
  end;
  B := ChartData.BootstrapSamples(Arr(Fine), 5, 50, 40);
  Same(B.Means, Means, 'bootstrap means');
  Same(B.Medians, Medians, 'bootstrap medians');
  Same(B.MidRanges, MidRanges, 'bootstrap midranges');
end;

procedure CheckDates(const First, Last: string; Count: Integer;
  const Wanted: string);
var
  Places: TDoubleArray;
  Labels: TStringArray;
  Settings: TFormatSettings;
  I: Integer;
  Text: string;
begin
  Settings := SysUtils.DefaultFormatSettings;
  Settings.DateSeparator := '-';
  Settings.ShortDateFormat := 'yyyy-mm-dd';
  Places := ChartData.DateTicks(StrToDate(First, Settings), StrToDate(Last,
    Settings), Count, Labels);
  Text := '';
  for I := 0 to High(Places) do
    Text := Text + Labels[I] + ' ';
  TestKit.CheckStr(Wanted, Trim(Text), 'dates ' + First + ' ' + Last);
end;

procedure RunTicks;
begin
  Same(ChartData.RoundTicks(0, 10, 6), [0, 2, 4, 6, 8, 10], 'ticks');
  Same(ChartData.RoundTicks(0.3, 1.1, 5), [0.4, 0.6, 0.8, 1], 'ticks');
  Same(ChartData.RoundTicks(-7, 7, 4), [-5, 0, 5], 'ticks');
  Same(ChartData.RoundTicks(-0.031, 0.049, 4), [-0.02, 0, 0.02, 0.04],
    'ticks');
  Same(ChartData.RoundTicks(1234, 1236, 3), [1234, 1235, 1236], 'ticks');
  CheckDates('2023-01-05', '2023-01-09', 6, '2023-01-05 2023-01-06 ' +
    '2023-01-07 2023-01-08 2023-01-09');
  CheckDates('2023-01-05', '2023-02-01', 5, '2023-01-05 2023-01-12 ' +
    '2023-01-19 2023-01-26');
  CheckDates('2022-11-15', '2023-07-01', 5, '2023-01 2023-03 2023-05 ' +
    '2023-07');
  CheckDates('1999-06-01', '2024-01-01', 6, '2000 2005 2010 2015 2020');
  CheckDates('2021-01-01', '2023-12-31', 4, '2021 2022 2023');
end;

{ ---- Pictures ---- }

{ The elements of a name, with a class if one is given }
function Elements(Node: TDOMNode; const Name, Style: string):
  TFPList;

  procedure Look(Parent: TDOMNode);
  var
    Child: TDOMNode;
    Classes: string;
  begin
    Child := Parent.FirstChild;
    while Child <> nil do
    begin
      if Child is TDOMElement then
      begin
        Classes := ' ' + string(TDOMElement(Child).GetAttribute('class')) +
          ' ';
        if (string(Child.NodeName) = Name) and ((Style = '') or
          (Pos(' ' + Style + ' ', Classes) > 0)) then
          Result.Add(Child);
        Look(Child);
      end;
      Child := Child.NextSibling;
    end;
  end;

begin
  Result := TFPList.Create;
  Look(Node);
end;

function Parsed(const Text: string): TXMLDocument;
var
  Stream: TStringStream;
begin
  Result := nil;
  Stream := TStringStream.Create(Text);
  try
    try
      XMLRead.ReadXMLFile(Result, Stream);
    except
      on X: Exception do
        TestKit.Check(False, 'not well formed: ' + X.Message);
    end;
  finally
    Stream.Free;
  end;
end;

procedure CheckCount(const Svg, Name, Style: string; Wanted: Integer;
  const What: string);
var
  Document: TXMLDocument;
  List: TFPList;
begin
  Document := Parsed(Svg);
  if Document = nil then
    Exit;
  List := Elements(Document, Name, Style);
  TestKit.CheckInt(Wanted, List.Count, What);
  List.Free;
  Document.Free;
end;

{ The attribute of the first element }
function First(const Svg, Name, Style, Attribute: string;
  Index: Integer = 0): string;
var
  Document: TXMLDocument;
  List: TFPList;
begin
  Result := '';
  Document := Parsed(Svg);
  if Document = nil then
    Exit;
  List := Elements(Document, Name, Style);
  if Index < List.Count then
    if Attribute = '' then
      Result := string(TDOMElement(List[Index]).TextContent)
    else
      Result := string(TDOMElement(List[Index]).GetAttribute(
        DOMString(Attribute)));
  List.Free;
  Document.Free;
end;

procedure RunLines;
var
  Chart: TChart;
  P: TPicture;
begin
  Chart := TChart.Create('A < B & "C"', 400, 200);
  try
    { limits that give round places: the labels 0, 5 and 10 are 12.76
      pixels wide, so that the axis starts at 12 + 12.76 + 8 }
    Chart.AddLine(Arr([0, 1, 2, 3]), Arr([0, 10, Math.NaN, 5]), 'one');
    Chart.SetYLimits(0, 10);
    P := Chart.Picture;
    TestKit.CheckStr('A < B & "C"A < B & "C"', First(P.Svg, 'svg', '', 'aria-label') +
      First(P.Svg, 'text', 'h1', ''), 'title');
    TestKit.CheckStr('M32.8 174L149.8 40M384 107', First(P.Svg, 'path',
      'line', 'd'), 'line with a gap');
    CheckCount(P.Svg, 'g', 'h', 4, 'a stripe for each place');
    TestKit.CheckStr('1'#10'one: 10', First(P.Svg, 'title', '', '', 1),
      'text below the mouse');
    TestKit.CheckStr('2'#10'one: missing', First(P.Svg, 'title', '', '',
      2), 'missing value');
    { one series needs no legend }
    CheckCount(P.Svg, 'text', 't', 0, 'no legend');
    TestKit.CheckStr('<table>'#10'<tr><th>x</th><th>one</th></tr>'#10 +
      '<tr><td>0</td><td>0</td></tr>'#10'<tr><td>1</td><td>10</td></tr>' +
      #10'<tr><td>2</td><td>missing</td></tr>'#10 +
      '<tr><td>3</td><td>5</td></tr>'#10'</table>', P.Table, 'table');
    Chart.AddArea(Arr([1, 2]), Arr([3, 4]), 'two');
    Chart.AddLine(Arr([1.5]), Arr([3]), 'one');
    P := Chart.Picture;
    CheckCount(P.Svg, 'text', 't', 2, 'legend');
    CheckCount(P.Svg, 'path', 'l0', 2, 'the same name, the same colour');
    CheckCount(P.Svg, 'path', 'l1', 1, 'another colour');
    TestKit.Check(Pos('<tr><td>1.5</td><td></td><td></td><td>3</td></tr>',
      P.Table) > 0, 'a row for each place');
  finally
    Chart.Free;
  end;
end;

procedure RunBars;
var
  Chart: TChart;
  P: TPicture;
begin
  Chart := TChart.Create('', 400, 200);
  try
    Chart.AddBars(Arr([0, 1, 2]), Arr([5, -5, 0]));
    Chart.SetCategories(Words(['a', 'b', 'c']));
    Chart.SetYLimits(-10, 10);
    Chart.YStyle := nsPercent;
    P := Chart.Picture;
    { nothing for 0; upward and downward bars from the middle, 94 }
    CheckCount(P.Svg, 'path', 'b', 2, 'bars');
    TestKit.Check(Pos(' 94V58Q', First(P.Svg, 'path', 'b', 'd')) > 0,
      'bar upward');
    TestKit.Check(Pos(' 94V130Q', First(P.Svg, 'path', 'b', 'd', 1)) > 0,
      'bar downward');
    TestKit.CheckStr('a'#10'500.00%', First(P.Svg, 'title', '', ''),
      'text of a bar');
    TestKit.CheckStr('c', First(P.Svg, 'text', 'tm', '', 2), 'category');
    TestKit.CheckStr('-1,000%', First(P.Svg, 'text', 'te', ''), 'percent');
    Chart.AddReference(3, 'limit');
    P := Chart.Picture;
    CheckCount(P.Svg, 'line', 'ref', 1, 'reference line');
    TestKit.CheckStr('limit 300.00%', First(P.Svg, 'text', 'halo', ''),
      'its name');
  finally
    Chart.Free;
  end;
  Chart := TChart.Create('');
  try
    Chart.AddHistogram(Arr([1, 1, 2, 3, 5]), 4);
    P := Chart.Picture;
    { the bins hold 2, 1, 1 and 1 }
    CheckCount(P.Svg, 'path', 'b', 4, 'bins');
    TestKit.CheckStr('2 from 1 to 2', First(P.Svg, 'title', '', ''),
      'text of a bin');
  finally
    Chart.Free;
  end;
  Chart := TChart.Create('');
  try
    Chart.AddBox(Arr([1, 2, 3, 4, 100]), 'x');
    Chart.AddBox(Arr([1, 2, 3, 4, 5]), 'y');
    P := Chart.Picture;
    CheckCount(P.Svg, 'rect', 'boxed', 2, 'boxes');
    CheckCount(P.Svg, 'circle', '', 1, 'outliers');
    TestKit.Check(Pos('<td>x</td><td>1</td><td>2</td><td>3</td><td>4</td>' +
      '<td>4</td><td>1</td><td>5</td>', P.Table) > 0, 'table of boxes');
  finally
    Chart.Free;
  end;
end;

{ The middles of circles, left to right in the text of the picture }
function Middles(const Svg, Attribute: string; Count: Integer):
  TDoubleArray;
var
  I, Fault: Integer;
begin
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Val(First(Svg, 'circle', '', Attribute, I), Result[I], Fault);
end;

procedure RunSwarms;
var
  Chart: TChart;
  P: TPicture;
  X, Y: TDoubleArray;
  I, J, Near_: Integer;
begin
  Chart := TChart.Create('', 400, 300);
  try
    Chart.AddViolin(Arr([1, 2, 3, 4, 100]), 'x');
    Chart.AddViolin(Arr([1, 2, 3, 4, 5]), 'y');
    Chart.AddBox(Arr([1, 2, 3, 4, 5]), 'y');
    P := Chart.Picture;
    CheckCount(P.Svg, 'path', 'violin', 2, 'violins');
    CheckCount(P.Svg, 'text', 'tm', 2, 'two places');
    TestKit.CheckStr('x'#10'upper quartile 4'#10'median 3'#10 +
      'lower quartile 2'#10'5 values', First(P.Svg, 'title', '', ''),
      'text of a violin');
    TestKit.Check(P.Table.CountChar('y') = 1, 'one row for y');
  finally
    Chart.Free;
  end;
  Chart := TChart.Create('', 400, 300);
  try
    Chart.AddSwarm(Arr([5, 1, 1, 1, 1.01, 3]), 'x');
    Chart.AddUpright(0.25, 'limit');
    P := Chart.Picture;
    CheckCount(P.Svg, 'circle', 'swarm', 6, 'points');
    X := Middles(P.Svg, 'cx', 6);
    Y := Middles(P.Svg, 'cy', 6);
    Near_ := 0;
    for I := 0 to 5 do
      for J := 0 to I - 1 do
        if Sqr(X[I] - X[J]) + Sqr(Y[I] - Y[J]) < 36 then
          Inc(Near_);
    TestKit.CheckInt(Near_, 0, 'points that cover one another');
    TestKit.CheckNear(X[5], X[4], 'alone in the middle', 1E-9);
    CheckCount(P.Svg, 'line', 'ref', 1, 'upright line');
    TestKit.CheckStr('limit 0.25', First(P.Svg, 'text', 'halo', ''),
      'its name');
  finally
    Chart.Free;
  end;
  Chart := TChart.Create('', 400, 300);
  try
    Chart.AddBubbles(Arr([1, 2, 3]), Arr([1, 2, 3]), Arr([0, 4, 16]), '',
      Words(['', 'b', '']));
    P := Chart.Picture;
    { the largest first; the area follows the size }
    TestKit.CheckStr('24', First(P.Svg, 'circle', '', 'r'), 'largest');
    TestKit.CheckStr('13.3', First(P.Svg, 'circle', '', 'r', 1), 'middle');
    TestKit.CheckStr('2.5', First(P.Svg, 'circle', '', 'r', 2), 'none');
    TestKit.CheckStr('b'#10'2, 2'#10'size 4', First(P.Svg, 'title', '', '',
      1), 'text of a bubble');
    CheckCount(P.Svg, 'text', 'tag', 1, 'labels');
    TestKit.Check(Pos('<td>b</td><td>2</td><td>2</td><td>4</td>',
      P.Table) > 0, 'table of bubbles');
  finally
    Chart.Free;
  end;
end;

procedure RunOthers;
var
  Chart: TChart;
  P, Q: TPicture;
  Grid: TGrid = nil;
  Steps: TMarks = nil;
  I, J: Integer;
  Name, Page: string;
begin
  Chart := TChart.Create('');
  try
    Chart.AddPoints(Arr([1, 2, Math.NaN]), Arr([1, 2, 3]), 'p', Words(['u',
      'v', 'w']));
    P := Chart.Picture;
    CheckCount(P.Svg, 'circle', 'dot', 2, 'points');
    CheckCount(P.Svg, 'text', 'tag', 2, 'labels of points');
    TestKit.Check(Pos('<td>v</td><td>2</td><td>2</td>', P.Table) > 0,
      'labels in the table');
  finally
    Chart.Free;
  end;
  Chart := TChart.Create('');
  try
    Chart.AddRegression(Arr(Fine), Arr(Share), 'r');
    P := Chart.Picture;
    CheckCount(P.Svg, 'circle', '', Length(Fine), 'points of a regression');
    CheckCount(P.Svg, 'path', 'wash', 1, 'its band');
  finally
    Chart.Free;
  end;
  SetLength(Grid, 3);
  for I := 0 to 2 do
  begin
    SetLength(Grid[I], 3);
    for J := 0 to 2 do
      Grid[I][J] := (I - J) / 2.0;
  end;
  P := Charts.Heatmap('h', Words(['a', 'b', 'c']), Words(['d', 'e', 'f']),
    Grid, True);
  { nine cells and thirteen steps of the key }
  CheckCount(P.Svg, 'rect', 'b', 9, 'cells');
  CheckCount(P.Svg, 'rect', 'd6', 4, 'grey for 0');
  CheckCount(P.Svg, 'rect', 'd12', 2, 'the most');
  P := Charts.Heatmap('h', Words(['a', 'b', 'c']), Words(['d', 'e', 'f']),
    Grid, False, 1, True);
  CheckCount(P.Svg, 'rect', 'b', 3, 'lower triangle');
  P := Charts.SurfacePlot('s', 'x', 'y', 'z', Arr([1, 2, 3]), Arr([1, 2,
    4]), Grid);
  CheckCount(P.Svg, 'path', 'patch', 4, 'patches');
  { the farthest one first: small X, large Y }
  TestKit.CheckStr('x 1 to 2'#10'y 2 to 4'#10'z -0.5', First(P.Svg, 'title',
    '', ''), 'the patch behind');
  TestKit.CheckStr('x 2 to 3'#10'y 1 to 2'#10'z 0.5', First(P.Svg, 'title',
    '', '', 3), 'the patch in front');
  Grid[0][0] := Math.NaN;
  Q := Charts.SurfacePlot('s', 'x', 'y', 'z', Arr([1, 2, 3]), Arr([1, 2,
    4]), Grid);
  CheckCount(Q.Svg, 'path', 'patch', 3, 'a missing corner');
  SetLength(Steps, 3);
  Steps[1] := True;
  P := Charts.MovingLine('m', 'x', 'y', Words(['a', 'b', 'c']),
    Words(['1', '2', '3']), Grid, Steps, 'marked', 0.5);
  CheckCount(P.Svg, 'g', 'fr', 3, 'frames');
  CheckCount(P.Svg, 'path', 'l7', 1, 'marked frames');
  TestKit.CheckStr('animation-delay:-1.500s', First(P.Svg, 'g', 'fr',
    'style'), 'first frame');
  TestKit.CheckStr('2, marked', First(P.Svg, 'text', 'tag', '', 1),
    'title of a frame');
  SetLength(Grid, 2);
  Grid[0] := Arr(Fine);
  Grid[1] := Arr(Share);
  P := Charts.ScatterMatrix('t', Words(['a', 'b']), Grid);
  CheckCount(P.Svg, 'circle', '', 2 * Length(Fine), 'scatter matrix');
  P := Charts.JointPlot('t', 'x', 'y', Arr(Fine), Arr(Share));
  CheckCount(P.Svg, 'circle', '', Length(Fine), 'joint plot');
  CheckCount(P.Svg, 'path', 'line', 3, 'line and two densities');
  P := Charts.BootstrapPlot('t', Arr(Fine), 1);
  CheckCount(P.Svg, 'path', 'line', 3, 'bootstrap plot');
  Page := Charts.ChartPage('Two & more', [P, Q], '<p>Intro</p>');
  TestKit.Check((Pos('<title>Two &amp; more</title>', Page) > 0) and
    (Pos(P.Svg, Page) > 0) and (Pos(Q.Table, Page) > 0) and
    (Pos('<p>Intro</p>', Page) > 0), 'page');
  Name := SysUtils.GetTempFileName(SysUtils.GetTempDir, 'chart');
  Charts.SaveChart(Name, P);
  with TStringStream.Create('') do
  try
    LoadFromFile(Name);
    TestKit.Check(DataString = P.Svg, 'file');
  finally
    Free;
  end;
  SysUtils.DeleteFile(Name);
end;

{ ---- Errors ---- }

procedure TooMany;
var
  Chart: TChart;
  I: Integer;
begin
  Chart := TChart.Create('');
  try
    for I := 0 to MaxSeries do
      Chart.AddLine(Arr([1]), Arr([1]), 'series ' + IntToStr(I));
  finally
    Chart.Free;
  end;
end;

procedure Unequal;
var
  Chart: TChart;
begin
  Chart := TChart.Create('');
  try
    Chart.AddLine(Arr([1, 2]), Arr([1]));
  finally
    Chart.Free;
  end;
end;

procedure Endless;
var
  Chart: TChart;
begin
  Chart := TChart.Create('');
  try
    Chart.AddLine(Arr([1, 2]), Arr([1, Math.Infinity]));
    Chart.Picture;
  finally
    Chart.Free;
  end;
end;

procedure Limits;
var
  Chart: TChart;
begin
  Chart := TChart.Create('');
  try
    Chart.SetXLimits(2, 1);
  finally
    Chart.Free;
  end;
end;

procedure NoData;
begin
  ChartData.Histogram(nil);
end;

procedure NoBins;
begin
  ChartData.Histogram(Arr([1]), 0);
end;

procedure Flat;
begin
  ChartData.Regression(Arr([1, 1, 1]), Arr([1, 2, 3]));
end;

procedure SampleTooLarge;
begin
  ChartData.BootstrapSamples(Arr([1, 2]), 1, 3);
end;

procedure NoTicks;
begin
  ChartData.RoundTicks(1, 1);
end;

procedure WrongTurn;
begin
  Charts.SurfacePlot('', '', '', '', Arr([1, 2]), Arr([1, 2]),
    TGrid.Create(Arr([1, 2]), Arr([1, 2])), nsPlain, 30);
end;

procedure Ragged;
begin
  Charts.Heatmap('', Words(['a', 'b']), Words(['a', 'b']),
    TGrid.Create(Arr([1, 2]), Arr([1])));
end;

procedure Negative;
begin
  Charts.PieChart('', Words(['a', 'b']), Arr([1, -2]));
end;

procedure NoLabel;
begin
  Charts.PieChart('', Words(['a']), Arr([1, 2]));
end;

procedure NothingToDivide;
begin
  Charts.PieChart('', Words(['a', 'b']), Arr([0, 0]));
end;

procedure Raises(Action: TAction; const What: string);
begin
  try
    Action();
    TestKit.Check(False, What + ' should raise');
  except
    on X: Exception do
      TestKit.Check(X is ChartData.EChartError, What + ' raised ' +
        X.ClassName + ': ' + X.Message);
  end;
end;

{ the traffic of matplotlib_3.py and pygal_2.py }
procedure RunPie;
var
  P: TPicture;
begin
  P := Charts.PieChart('Protocol Breakdown', Words(['TCP', 'UDP', 'ICMP',
    'Others']), Arr([15, 30, 45, 10]), Arr([0, 0.1, 0, 0]));
  CheckCount(P.Svg, 'path', '', 4, 'slices');
  TestKit.CheckStr('UDP'#10'30, 30.0%', First(P.Svg, 'title', '', '', 1),
    'the second one');
  { from the top to the left: 54 degrees }
  TestKit.Check(Pos('d="M240 185L240 65A120 120 0 0 0 142.9 114.5Z"',
    P.Svg) > 0, 'the first slice');
  TestKit.Check(Pos('>ICMP 45.0%<', P.Svg) > 0, 'a label');
  TestKit.Check(Pos('45.0%', P.Table) > 0, 'the table');
  P := Charts.PieChart('all', Words(['one', 'none']), Arr([3, 0]));
  CheckCount(P.Svg, 'circle', '', 1, 'a whole pie');
end;

procedure RunEmpty;
var
  Chart: TChart;
  P: TPicture;
begin
  { nothing to draw is a frame, not an error }
  Chart := TChart.Create('empty');
  try
    P := Chart.Picture;
    CheckCount(P.Svg, 'path', '', 0, 'an empty chart');
    Chart.AddLine(Arr([3]), Arr([7]));
    P := Chart.Picture;
    CheckCount(P.Svg, 'path', '', 1, 'one point');
    Chart.AddLine(nil, nil, 'none');
    P := Chart.Picture;
    CheckCount(P.Svg, 'path', '', 2, 'a line without points');
  finally
    Chart.Free;
  end;
end;

begin
  RunNumbers;
  RunTicks;
  RunLines;
  RunBars;
  RunSwarms;
  RunOthers;
  RunEmpty;
  RunPie;
  Raises(@Negative, 'a negative slice');
  Raises(@NoLabel, 'a slice without a label');
  Raises(@NothingToDivide, 'a pie of nothing');
  Raises(@TooMany, 'nine series');
  Raises(@Unequal, 'unequal lengths');
  Raises(@Endless, 'an infinite value');
  Raises(@Limits, 'limits the wrong way round');
  Raises(@NoData, 'no data');
  Raises(@NoBins, 'no bins');
  Raises(@Flat, 'a line through one X');
  Raises(@SampleTooLarge, 'a sample that is too large');
  Raises(@NoTicks, 'an axis of no length');
  Raises(@WrongTurn, 'a turn from behind');
  Raises(@Ragged, 'rows of different length');
  if TestKit.TestFinish > 0 then
    Halt(1);
end.
