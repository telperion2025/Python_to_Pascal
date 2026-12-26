program charts_demo;

{ The charts of chapter 3 of "Python for Algorithmic Trading Cookbook" with
  the unit Charts: prices, returns, their distribution, two assets against
  one another, correlations, a volatility surface and a moving yield curve,
  all of made-up numbers, on one page of HTML.

    charts_demo [charts.html]

  Without a name the page is written beside the program. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, RandomX, PyTypes, MarketCalendar, Indicators, Factors,
  Options, ChartData, Charts;

const
  { the shares, how much each follows the market, and how much it moves by
    itself }
  cNames: array[0..5] of string = ('FUND', 'BANK', 'CHIPS', 'DRUGS', 'OIL',
    'WATER');
  cBetas: array[0..5] of Double = (1.0, 1.2, 1.5, 0.6, 0.8, 0.4);
  cOwn: array[0..5] of Double = (0.002, 0.009, 0.014, 0.010, 0.015, 0.006);

{ the market that all charts are made of }
var
  Names: TStringArray = nil;
  Days, FirstDays: TDoubleArray;
  Prices, Returns: TPanel;
  Pictures: TPictures = nil;

{ adds a picture to the page and prints its title }
procedure Add(const Picture: TPicture);
begin
  SetLength(Pictures, Length(Pictures) + 1);
  Pictures[High(Pictures)] := Picture;
  WriteLn('  ', Picture.Title);
end;

{ Six shares that move with a common market, over two years }
procedure MakeUpMarket;
var
  Sessions: TDayArray;
  State: TRandomState;
  I, J: Integer;
  Common: Double;
begin
  Sessions := MarketCalendar.SessionsInRange(EncodeDate(2022, 1, 3),
    EncodeDate(2023, 12, 29));
  SetLength(Days, Length(Sessions));
  for J := 0 to High(Days) do
    { dates are numbers, which the charts want }
    Days[J] := Sessions[J];
  SetLength(Names, Length(cNames));
  for I := 0 to High(Names) do
    Names[I] := cNames[I];
  Prices := Factors.NewPanel(Length(Names), Length(Days));
  RandomX.SeedInt(State, 3);
  for J := 0 to High(Days) do
  begin
    { the market of the day }
    Common := RandomX.Gauss(State, 0.0004, 0.010);
    for I := 0 to High(Names) do
      if J = 0 then
        Prices[I][J] := 60 + 25 * I
      else
        Prices[I][J] := Prices[I][J - 1] * Exp(cBetas[I] * Common +
          RandomX.Gauss(State, 0, cOwn[I]));
  end;
  { the first day has no return }
  SetLength(Returns, Length(Names));
  for I := 0 to High(Names) do
    Returns[I] := Copy(Indicators.SimpleReturns(Prices[I]), 1,
      Length(Days));
  FirstDays := Copy(Days, 1, Length(Days));
end;

{ df.close.plot(), with its mean and a band around it }
{ the first chart }
procedure PricesOverTime;
var
  Chart: TChart;
  Bands: TBandsResult;
begin
  { 2 is CHIPS; the mean of 20 days with two deviations above and below }
  Bands := Indicators.Bollinger(Prices[2], 20, 2);
  Chart := TChart.Create('Closing price of CHIPS with Bollinger bands');
  try
    Chart.AddLine(Days, Prices[2], 'Close');
    Chart.AddLine(Days, Bands.Middle, 'Mean of 20 days');
    Chart.AddBand(Days, Bands.Lower, Bands.Upper, 'Two deviations');
    { the numbers at the bottom are shown as dates }
    Chart.DatesOnX;
    Add(Chart.Picture);
  finally
    Chart.Free;
  end;
end;

{ returns.plot.bar(), .plot.hist(bins=50) and .plot.box() }
{ the same returns in three ways }
procedure ReturnsOfOne;
var
  Chart: TChart;
  Month: TDoubleArray;
  I, First: Integer;
begin
  Chart := TChart.Create('Daily returns of CHIPS');
  try
    Chart.AddBars(FirstDays, Returns[2]);
    { a line across the chart }
    Chart.AddReference(-0.05, 'Limit');
    Chart.DatesOnX;
    Chart.YStyle := nsPercent;
    Add(Chart.Picture);
  finally
    Chart.Free;
  end;
  Chart := TChart.Create('Daily returns of CHIPS in 50 bins');
  try
    Chart.AddHistogram(Returns[2], 50);
    Chart.XStyle := nsPercent;
    Chart.XTitle := 'Return';
    Chart.YTitle := 'Days';
    Add(Chart.Picture);
  finally
    Chart.Free;
  end;
  { sns.boxplot(x='month', y='returns') }
  Chart := TChart.Create('Daily returns of CHIPS by month, 2023');
  try
    { the days are cut into months: a month ends where the next day has
      another one }
    First := 0;
    for I := 0 to High(FirstDays) do
    begin
      if I < High(FirstDays) then
        if FormatDateTime('yyyymm', FirstDays[I]) = FormatDateTime('yyyymm',
          FirstDays[I + 1]) then
          Continue;
      Month := Copy(Returns[2], First, I - First + 1);
      if FormatDateTime('yyyy', FirstDays[I]) = '2023' then
        { one box for each month of 2023 }
        Chart.AddBox(Month, FormatDateTime('yyyy"-"mm', FirstDays[I]));
      First := I + 1;
    end;
    Chart.YStyle := nsPercent;
    Add(Chart.Picture);
  finally
    Chart.Free;
  end;
end;

{ how the shares move together }
procedure ReturnsOfSeveral;
var
  Three: TGrid = nil;
  ThreeNames: TStringArray = nil;
  Correlations: TGrid = nil;
  I, J: Integer;
begin
  { 0 is the fund, which stands for the market }
  { sns.jointplot(x='SPY', y='AAPL', kind='reg') }
  Add(Charts.JointPlot('Returns of CHIPS against those of FUND', 'FUND',
    'CHIPS', Returns[0], Returns[2], nsPercent));
  { scatter_matrix }
  SetLength(Three, 3);
  SetLength(ThreeNames, 3);
  { the first three shares }
  for I := 0 to 2 do
  begin
    Three[I] := Returns[I];
    ThreeNames[I] := Names[I];
  end;
  Add(Charts.ScatterMatrix('Returns of three shares', ThreeNames, Three));
  { sns.heatmap(corr, mask=mask, cmap=cmap, vmax=1, center=0) }
  { each share with each other one }
  SetLength(Correlations, Length(Names));
  for I := 0 to High(Names) do
  begin
    SetLength(Correlations[I], Length(Names));
    for J := 0 to High(Names) do
      Correlations[I][J] := ChartData.Regression(Returns[I],
        Returns[J]).Correlation;
  end;
  { the table is the same above and below its diagonal, so only one half is
    drawn }
  Add(Charts.Heatmap('Correlation of the returns', Names, Names,
    Correlations, True, 1, True));
  WriteLn('    CHIPS and FUND: ', Correlations[2][0]:0:3);
  { bootstrap_plot(returns) }
  { how sure the mean, the median and the middle of the range are: 500 samples
    of 50 days }
  Add(Charts.BootstrapPlot('Bootstrap of the returns of CHIPS', Returns[2],
    7, 50, 500, nsPercent));
end;

{ ax.plot_surface(strike, dte, vol_surface.values), from the prices of
  calls that a smile was put into }
{ the way back: prices are made from a known surface, and the surface is found
  again from the prices }
procedure VolatilitySurface;
var
  Strikes: TDoubleArray = nil;
  Expiry: TDoubleArray = nil;
  Volatility: TGrid = nil;
  I, J: Integer;
  Smile, Price, Years: Double;
begin
  SetLength(Strikes, 17);
  SetLength(Expiry, 12);
  { strikes from 80 to 120, and 12 weeks }
  for I := 0 to High(Strikes) do
    Strikes[I] := 80 + 2.5 * I;
  for J := 0 to High(Expiry) do
    Expiry[J] := 7 * (J + 1);
  SetLength(Volatility, Length(Strikes));
  for I := 0 to High(Strikes) do
  begin
    SetLength(Volatility[I], Length(Expiry));
    for J := 0 to High(Expiry) do
    begin
      Years := Expiry[J] / 365;
      { the smile: higher at both ends, and more so shortly before the end }
      Smile := 0.22 + 0.05 * Sqr(Ln(Strikes[I] / 100)) / Years -
        0.12 * Ln(Strikes[I] / 100) + 0.02 * Sqrt(Years);
      { what such an option costs }
      Price := Options.OptionPrice(okCall, 100, Strikes[I], Years, 0.04,
        Smile);
      { and which volatility that price stands for }
      Volatility[I][J] := Options.ImpliedVolatility(okCall, Price, 100,
        Strikes[I], Years, 0.04);
    end;
  end;
  Add(Charts.SurfacePlot('Implied volatility of calls', 'Strike',
    'Days left', 'Implied volatility', Strikes, Expiry, Volatility,
    nsPercent));
  { strike 100 and the fourth week }
  WriteLn('    at the money, 28 days: ', Volatility[8][3]:0:4);
end;

{ animation.FuncAnimation over the yield curves }
{ five years, a curve for each month }
procedure YieldCurve;
const
  cMaturities: array[0..8] of string = ('3m', '6m', '1y', '2y', '3y', '5y',
    '7y', '10y', '30y');
  cYears: array[0..8] of Double = (0.25, 0.5, 1, 2, 3, 5, 7, 10, 30);
var
  Maturities: TStringArray = nil;
  Titles: TStringArray = nil;
  Curves: TGrid = nil;
  Inverted: TMarks = nil;
  I, J, Count: Integer;
  Short, Long: Double;
begin
  SetLength(Maturities, Length(cMaturities));
  for J := 0 to High(cMaturities) do
    Maturities[J] := cMaturities[J];
  SetLength(Titles, 60);
  SetLength(Curves, 60);
  SetLength(Inverted, 60);
  Count := 0;
  for I := 0 to High(Curves) do
  begin
    { the title of each frame is its month }
    Titles[I] := FormatDateTime('yyyy"-"mm', IncMonth(EncodeDate(2019, 1,
      1), I));
    { short and long interest rates move in waves, the long ones later and
      less }
    Short := 2.6 + 2.6 * Sin(2 * Pi * I / 55);
    Long := 3.4 + 0.9 * Sin(2 * Pi * (I - 8) / 55);
    SetLength(Curves[I], Length(cYears));
    { between the two, nearer to the long one the longer the time }
    for J := 0 to High(cYears) do
      Curves[I][J] := Long + (Short - Long) * Exp(-cYears[J] / 3);
    { inverted: 30 years bring less than 3 months }
    { data['30y'] < data['3m'] }
    Inverted[I] := Curves[I][8] < Curves[I][0];
    if Inverted[I] then
      Inc(Count);
  end;
  Add(Charts.MovingLine('Yield curve', 'Time to maturity', 'Yield (%)',
    Maturities, Titles, Curves, Inverted, 'inverted'));
  WriteLn('    inverted in ', Count, ' of ', Length(Curves), ' months');
end;

var
  FileName: string;
  Page: TextFile;
begin
  FileName := ParamStr(1);
  if FileName = '' then
    { beside the program }
    FileName := ExtractFilePath(ParamStr(0)) + 'charts.html';
  MakeUpMarket;
  WriteLn(Length(Days), ' days of ', Length(Names), ' shares');
  WriteLn('charts');
  PricesOverTime;
  ReturnsOfOne;
  ReturnsOfSeveral;
  VolatilitySurface;
  YieldCurve;
  AssignFile(Page, FileName);
  Rewrite(Page);
  { all pictures are part of this one file }
  Write(Page, Charts.ChartPage('Charts of made-up markets', Pictures));
  CloseFile(Page);
  WriteLn(Length(Pictures), ' charts written');
end.
