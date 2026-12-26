program statistics_demo;

{ Statistics with StatsModels, StatsTime and TablesStats: how closely a
  share follows its market, whether that changes over time, whether a
  series is stationary, and monthly sales split into trend, season and
  rest. The data are made up. Every step names its Python counterpart. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, Tables, TablesText, StatsModels, StatsTime, TablesStats;

const
  cDays = 120;
  cMonths = 120;

{ the state of the generator }
var
  Seed: Integer = 7;

{ A small generator of its own, so that the numbers stay the same:
  the sum of 12 evenly spread values is close to normal. }
function Noise: Double;
var
  I: Integer;
begin
  Result := -6.0;
  for I := 1 to 12 do
  begin
    Seed := (Seed * 171) mod 30269;
    Result := Result + Seed / 30269;
  end;
end;

{ Daily returns in percent; the share follows the market with a beta of
  0.8 at first and of 1.6 in the second half. }
function MakeReturns: TTable;
var
  Market: TTableColumnData = nil;
  Share: TTableColumnData = nil;
  I: Integer;
  Beta: Double;
begin
  { a day for each value }
  SetLength(Market, cDays);
  SetLength(Share, cDays);
  for I := 0 to cDays - 1 do
  begin
    Beta := 0.8;
    { the change that the rolling regression is to find }
    if I >= cDays div 2 then
      Beta := 1.6;
    Market[I] := Noise;
    { a small gain of its own, the share in the market, and noise }
    Share[I] := 0.05 + Beta * Market[I] + 0.4 * Noise;
  end;
  Result := Tables.TableCreate;
  Tables.TableAddColumn(Result, 'market', Market);
  Tables.TableAddColumn(Result, 'share', Share);
end;

{ df.round(Digits) }
function Rounded(const T: TTable; Digits: Integer): TTable;
var
  Values: TTableColumnData;
  Name: string;
  I: Integer;
begin
  Result := Tables.TableCreate;
  for Name in Tables.TableColumnNames(T) do
    { text can not be rounded }
    if Tables.TableColumnKindOf(T, Name) = tckString then
      Tables.TableAddStringColumn(Result, Name,
        Tables.TableColumnStrings(T, Name))
    else
    begin
      Values := Tables.TableColumnValues(T, Name);
      for I := 0 to High(Values) do
        Values[I] := Math.RoundTo(Values[I], -Digits);
      Tables.TableAddColumn(Result, Name, Values);
    end;
end;

{ one number for all days, then one for each day }
procedure ShowBeta(var T: TTable);
var
  Fit: TOlsResult;
begin
  { sm.OLS(share, sm.add_constant(market)).fit().summary() }
  { the constant is added by itself }
  Fit := TablesStats.TableOls(T, 'share', ['market']);
  WriteLn('One regression over all days:');
  WriteLn(TablesText.TableToText(Rounded(
    TablesStats.TableOlsCoefs(Fit), 3)));
  WriteLn('R squared ', Fit.RSquared:0:3, ', ', Fit.NObs, ' days');
  WriteLn;
  { RollingOLS(share, sm.add_constant(market), window=40).fit() }
  { no keys: the table is one series }
  TablesStats.TableRollingOls(T, 'beta_', 'share', ['market'], 40, []);
  WriteLn('Beta over the last 40 days:');
  { row 59 is day 60 }
  WriteLn('  day  60: ', Tables.TableGet(T, 59, 'beta_market'):0:2);
  WriteLn('  day  80: ', Tables.TableGet(T, 79, 'beta_market'):0:2);
  WriteLn('  day 120: ', Tables.TableGet(T, 119, 'beta_market'):0:2);
  WriteLn;
end;

{ a small p speaks against a unit root, that is, for a stationary series }
procedure ShowUnitRoot(const Name: string; const X: TDoubleArray);
var
  R: TAdfResult;
begin
  { adfuller(x) }
  R := StatsTime.AdFuller(X);
  Write('  ', Name, ': statistic ', R.Statistic:0:2, ', p ', R.PValue:0:3);
  if R.PValue < 0.05 then
    WriteLn(', stationary')
  else
    WriteLn(', may have a unit root');
end;

{ a price is the sum of its returns: the returns are stationary, the price is
  not }
procedure ShowStationarity(const T: TTable);
var
  Returns: TDoubleArray;
  Price: TDoubleArray = nil;
  I: Integer;
begin
  Returns := TDoubleArray(Tables.TableColumnValues(T, 'market'));
  SetLength(Price, Length(Returns));
  Price[0] := 100.0;
  for I := 1 to High(Price) do
    Price[I] := Price[I - 1] + Returns[I];
  WriteLn('Augmented Dickey-Fuller test:');
  ShowUnitRoot('price', Price);
  ShowUnitRoot('returns', Returns);
  WriteLn;
end;

{ a rise, a wave a year and noise }
procedure ShowSales;
var
  Sales: TDoubleArray = nil;
  Month: TDoubleArray = nil;
  Level: TDoubleArray = nil;
  Line: TDoubleArray;
  Season: TSeasonalityResult;
  Trend: TMannKendallResult;
  T: TTable;
  I: Integer;
begin
  SetLength(Sales, cMonths);
  SetLength(Month, cMonths);
  SetLength(Level, cMonths);
  for I := 0 to cMonths - 1 do
  begin
    Month[I] := I;
    { 0.6 a month makes 7.2 a year }
    Sales[I] := 200.0 + 0.6 * I + 30.0 * Sin(2.0 * Pi * I / 12.0) +
      4.0 * Noise;
  end;
  { A trend hides the season from the autocorrelation, so it goes first:
    sales - np.polyval(np.polyfit(month, sales, 1), month) }
  Line := StatsModels.PolyFit(Month, Sales, 1);
  for I := 0 to cMonths - 1 do
    Level[I] := Sales[I] - StatsModels.PolyVal(Line, Month[I]);
  { looks at 24 months and asks about 12 }
  Season := StatsTime.CheckSeasonality(Level, 24, 12);
  WriteLn('Sales repeat every 12 months: ', Season.Seasonal);
  { mk.seasonal_test(sales, period=12) }
  { the slope is that of a whole year }
  Trend := StatsModels.MannKendallSeasonal(Sales, 12);
  WriteLn('They grow by ', Trend.Slope:0:1, ' a year (p ',
    Trend.PValue:0:4, ')');
  { the parts become columns of the table }
  T := Tables.TableCreate;
  Tables.TableAddColumn(T, 'sales', TTableColumnData(Sales));
  { STL(sales, period=12).fit() }
  TablesStats.TableAddDecomposition(T, '', StatsTime.Stl(Sales, 12));
  WriteLn('The first year, decomposed:');
  WriteLn(TablesText.TableToText(Rounded(
    Tables.TableHead(T, 12), 1)));
end;

var
  Returns: TTable;

begin
  Returns := MakeReturns;
  ShowBeta(Returns);
  ShowStationarity(Returns);
  ShowSales;
end.
