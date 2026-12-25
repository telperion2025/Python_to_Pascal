unit StatsCharts;

{ StatsCharts - the pictures of statsmodels.graphics: does a sample follow a
  normal distribution, and which rows decide a regression?

    Charts.SaveChart('qq.svg', StatsCharts.QuantilePlot('Cases', Cases));
    Fit := StatsModels.Ols(Y, X);
    Charts.SaveChart('influence.svg', StatsCharts.InfluencePlot('Cases',
      Fit, X, Countries));

  The numbers come from the unit StatsChecks, the drawing from Charts. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  PyTypes, StatsModels, Charts;

{ sm.qqplot(x, line='s'): points of a normal distribution lie on the line,
  which has the mean and the standard deviation of the sample }
function QuantilePlot(const Title: string; const X: TDoubleArray;
  Width: Integer = 480; Height: Integer = 400): TPicture;
{ sm.graphics.influence_plot(criterion='cooks'): the larger a circle, the
  more the row moves the result. Labels, one for each row or nil, are
  written beside the rows that lie far away or are forecast badly; a row
  that the fit goes through whatever its value is left out. }
function InfluencePlot(const Title: string; const Fit: TOlsResult;
  const X: TStatsMatrix; const Labels: TStringArray = nil;
  Width: Integer = 640; Height: Integer = 420): TPicture;

implementation

uses
  MathX, StatsChecks;

function QuantilePlot(const Title: string; const X: TDoubleArray;
  Width, Height: Integer): TPicture;
var
  Chart: TChart;
  Theoretical, Sample, Ends, Values: TDoubleArray;
  Mean, Sum: Double;
  I: Integer;
begin
  StatsChecks.NormalQuantiles(X, Theoretical, Sample);
  Mean := StatsModels.StatsMean(Sample);
  Sum := 0;
  for I := 0 to High(Sample) do
    Sum := Sum + Sqr(Sample[I] - Mean);
  Ends := TDoubleArray.Create(Theoretical[0],
    Theoretical[High(Theoretical)]);
  Values := nil;
  SetLength(Values, 2);
  for I := 0 to 1 do
    Values[I] := Mean + Sqrt(Sum / Length(Sample)) * Ends[I];
  Chart := TChart.Create(Title, Width, Height);
  try
    Chart.XTitle := 'Theoretical quantiles';
    Chart.YTitle := 'Sample quantiles';
    Chart.AddPoints(Theoretical, Sample, 'sample');
    if Length(X) > 1 then
      Chart.AddLine(Ends, Values, 'normal distribution');
    Result := Chart.Picture;
  finally
    Chart.Free;
  end;
end;

function InfluencePlot(const Title: string; const Fit: TOlsResult;
  const X: TStatsMatrix; const Labels: TStringArray; Width, Height:
  Integer): TPicture;
var
  Chart: TChart;
  Found: TOlsInfluence;
  Names: TStringArray;
  I: Integer;
  FarOff, Bad: Double;
begin
  if (Labels <> nil) and (Length(Labels) <> Fit.NObs) then
    raise EStatsError.Create('InfluencePlot: a label for each row, or none');
  Found := StatsChecks.OlsInfluence(Fit, X);
  { the limits of statsmodels }
  FarOff := 2 * Length(Fit.Params) / Fit.NObs;
  Bad := StatsModels.StudentPpf(0.975, Fit.DfResid);
  Names := nil;
  if Labels <> nil then
    SetLength(Names, Fit.NObs);
  for I := 0 to Fit.NObs - 1 do
    if MathX.IsNaN(Found.CooksDistance[I]) or
      MathX.IsNaN(Found.StudentResid[I]) then
    begin
      { it cannot be drawn }
      Found.StudentResid[I] := MathX.NaN;
      Found.CooksDistance[I] := 0;
    end
    else if (Labels <> nil) and ((Found.Leverage[I] > FarOff) or
      (Abs(Found.StudentResid[I]) > Bad)) then
      Names[I] := Labels[I];
  Chart := TChart.Create(Title, Width, Height);
  try
    Chart.XTitle := 'Leverage';
    Chart.YTitle := 'Studentized residuals';
    Chart.AddBubbles(Found.Leverage, Found.StudentResid,
      Found.CooksDistance, '', Names);
    Result := Chart.Picture;
  finally
    Chart.Free;
  end;
end;

end.
