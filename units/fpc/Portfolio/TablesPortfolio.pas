unit TablesPortfolio;

{ TablesPortfolio - goes between tables and the units of this folder: the
  prices of many assets from a table, and the results of simulations,
  factor evaluations and reports as tables, for TablesText to print or
  write and for Tables to go on with.

  Where a function takes Prices and DateCol, the bars of the result are
  shown as the dates in that column of that table; without them as numbers.

  Own infrastructure; the numbers are those of the units. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Tables, MarketCalendar, Factors, Portfolio,
  FactorAnalysis, FactorModels, PortfolioReport;

type
  TPanel = Factors.TPanel;
  TStringArray = PyTypes.TStringArray;

{ ---- Prices ---- }
{ A column for each asset. Names nil: all columns of numbers. }
function PanelOf(const T: TTable; const Names: TStringArray): TPanel;
{ A row for each asset and day: data.pivot(columns=SymbolCol,
  values=ValueCol). Wide is the table with a row for each day in order,
  the days in DateCol; Names are the other columns of it. }
function PanelOf(const T: TTable; const DateCol, SymbolCol,
  ValueCol: string; out Wide: TTable; out Names: TStringArray): TPanel;
{ The days of a column, for MarketCalendar and PortfolioReport }
function DaysOf(const T: TTable; const DateCol: string): TDayArray;
{ The number of each asset's group in order of appearance, such as its
  sector, -1 without one. T has a row for each asset. }
function GroupsOf(const T: TTable; const SymbolCol, GroupCol: string;
  const Assets: TStringArray; out Groups: TStringArray): TIntArray;

{ ---- Results ---- }
{ bar, and a column for each of the series }
function TablePanel(const P: TPanel; const Names: TStringArray): TTable;
  overload;
function TablePanel(const P: TPanel; const Names: TStringArray;
  const Prices: TTable; const DateCol: string): TTable; overload;
{ bar, value, cash, returns, longs, shorts, net, gross }
function TablePortfolio(const R: TPortfolioResult; const Prices: TTable;
  const DateCol: string): TTable;
{ bar, asset, amount, price, commission, order; the last is missing when an
  asset has ended and its position was closed }
function TableFills(const R: TPortfolioResult; const Prices: TTable;
  const DateCol: string): TTable;
{ bar, asset, amount, filled, limit, stop, status, commission }
function TableOrders(const R: TPortfolioResult; const Prices: TTable;
  const DateCol: string): TTable;
{ asset, side, open, close, profit, return, account_return, bars }
function TableRoundTrips(const R: TPortfolioResult;
  const Trips: TRoundTrips; const Prices: TTable;
  const DateCol: string): TTable;
{ measure, all, long, short }
function TableRoundTripStats(const Trips: TRoundTrips): TTable;
{ measure and Name; TableMerge puts several beside each other }
function TablePerformance(const P: TPerformance;
  const Name: string = 'value'): TTable;
{ asset, part }
function TableTopPositions(const R: TPortfolioResult;
  Kind: TTopKind = tpBoth; Count: Integer = 10): TTable;
{ year, number (not for years), return }
function TableSpans(const Spans: TSpanReturns; Span: TReturnSpan): TTable;
{ year, 1 to 12: the monthly returns as a heat map shows them }
function TableMonthlyReturns(const Returns: TDoubleArray;
  const Days: TDayArray): TTable;

{ ---- Factors ---- }
{ bar, asset, factor, quantile, group (with groups), and the forward
  returns by the number of their period }
function TableFactorData(const Data: TFactorData;
  const Assets: TStringArray; const Prices: TTable;
  const DateCol: string): TTable;
{ period, mean, std, risk_adjusted, t_stat, p_value, skew, kurtosis }
function TableInformation(const Info: TInformationTable): TTable;
{ bar, and a column for each period }
function TablePeriods(const S: TPeriodSeries; const Prices: TTable;
  const DateCol: string): TTable;
{ quantile, and for each period its mean and its error }
function TableQuantiles(const Q: TQuantileReturns): TTable;
{ date, and the factors by name }
function TableFrench(const F: TFrenchTable): TTable;

implementation

uses
  Math, MathX, TablesBacktest;

{ A copy, so that the table can be changed without changing the result }
function ToColumn(const X: TDoubleArray): TTableColumnData;
begin
  Result := TTableColumnData(Copy(X));
end;

{ 0 up to Count - 1 }
function AllBars(Count: Integer): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Result[I] := I;
end;

{ TableAddBars knows how to show numbers below 0 as missing }
procedure AddInts(var T: TTable; const Name: string; const X: TIntArray);
begin
  TablesBacktest.TableAddBars(T, Name, X, T, '');
end;

procedure AddFloats(var T: TTable; const Name: string;
  const X: TDoubleArray);
begin
  Tables.TableAddColumn(T, Name, ToColumn(X));
end;

{ ---- Prices ---- }

function PanelOf(const T: TTable; const Names: TStringArray): TPanel;
var
  Found: TTableStringData;
  Column: TTableColumnData;
  I, Count: Integer;
begin
  Result := nil;
  Count := 0;
  { No names given: all columns that hold numbers }
  if Names = nil then
    Found := Tables.TableColumnNames(T)
  else
    Found := TTableStringData(Names);
  SetLength(Result, Length(Found));
  for I := 0 to High(Found) do
    { A column that was asked for by name is taken in any case;
      TableColumnValues raises if it has no numbers }
    if (Names <> nil) or (Tables.TableColumnKindOf(T, Found[I]) in
      [tckFloat, tckInt]) then
    begin
      Column := Tables.TableColumnValues(T, Found[I]);
      Result[Count] := TDoubleArray(Copy(Column));
      Inc(Count);
    end;
  SetLength(Result, Count);
end;

function PanelOf(const T: TTable; const DateCol, SymbolCol,
  ValueCol: string; out Wide: TTable; out Names: TStringArray): TPanel;
var
  Columns: TTableStringData;
  I: Integer;
begin
  { From one row for each day and symbol to one column for each symbol, the
    days in order }
  Wide := Tables.TableSortBy(Tables.TablePivot(T, [DateCol], SymbolCol,
    ValueCol), DateCol, True);
  Columns := Tables.TableColumnNames(Wide);
  Names := nil;
  { All columns but the dates are symbols }
  for I := 0 to High(Columns) do
    if Columns[I] <> DateCol then
    begin
      SetLength(Names, Length(Names) + 1);
      Names[High(Names)] := Columns[I];
    end;
  Result := PanelOf(Wide, Names);
end;

function DaysOf(const T: TTable; const DateCol: string): TDayArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Tables.TableRowCount(T));
  for I := 0 to High(Result) do
    { The time of the day is cut off }
    Result[I] := Int(Tables.TableGetDateTime(T, I, DateCol));
end;

function GroupsOf(const T: TTable; const SymbolCol, GroupCol: string;
  const Assets: TStringArray; out Groups: TStringArray): TIntArray;
var
  I, Row, Number: Integer;
  Name: string;
begin
  Result := nil;
  Groups := nil;
  SetLength(Result, Length(Assets));
  for I := 0 to High(Assets) do
  begin
    { -1 stands for unknown }
    Result[I] := -1;
    Row := Tables.TableFindRow(T, SymbolCol, Assets[I]);
    { The first row with the symbol decides }
    if (Row < 0) or Tables.TableIsMissing(T, Row, GroupCol) then
      Continue;
    Name := Tables.TableCellText(T, Row, GroupCol);
    { Groups get their numbers in the order in which they are first seen }
    Number := 0;
    while (Number <= High(Groups)) and (Groups[Number] <> Name) do
      Inc(Number);
    if Number > High(Groups) then
    begin
      SetLength(Groups, Number + 1);
      Groups[Number] := Name;
    end;
    Result[I] := Number;
  end;
end;

{ ---- Results ---- }

function TablePanel(const P: TPanel; const Names: TStringArray;
  const Prices: TTable; const DateCol: string): TTable;  { entry point }
var
  I: Integer;
begin
  if Length(P) <> Length(Names) then
    raise EFactorError.CreateFmt('%d names for %d series', [Length(Names),
      Length(P)]);
  Result := Tables.TableCreate;
  TablesBacktest.TableAddBars(Result, 'bar',
    AllBars(Factors.PanelBars(P)), Prices, DateCol);
  for I := 0 to High(P) do
    AddFloats(Result, Names[I], P[I]);
end;

function TablePanel(const P: TPanel; const Names: TStringArray): TTable;
begin
  { An empty table and no column of dates: the numbers of the bars }
  Result := TablePanel(P, Names, Tables.TableCreate, '');
end;

function TablePortfolio(const R: TPortfolioResult; const Prices: TTable;
  const DateCol: string): TTable;
var
  X: TExposure;
begin
  { The exposures are worked out here, the rest is in the result as it is }
  X := PortfolioReport.Exposure(R);
  Result := Tables.TableCreate;
  TablesBacktest.TableAddBars(Result, 'bar', AllBars(Length(R.Value)),
    Prices, DateCol);
  AddFloats(Result, 'value', R.Value);
  AddFloats(Result, 'cash', R.Cash);
  AddFloats(Result, 'returns', R.Returns);
  AddFloats(Result, 'longs', X.Longs);
  AddFloats(Result, 'shorts', X.Shorts);
  AddFloats(Result, 'net', X.Net);
  AddFloats(Result, 'gross', X.Gross);
end;

function TableFills(const R: TPortfolioResult; const Prices: TTable;
  const DateCol: string): TTable;
var
  Bars: TIntArray = nil;
  Ids: TIntArray = nil;
  Names: TTableStringData = nil;
  Amount: TDoubleArray = nil;
  Price: TDoubleArray = nil;
  Fee: TDoubleArray = nil;
  I, Count: Integer;
begin
  Count := Length(R.Fills);
  SetLength(Bars, Count);
  SetLength(Ids, Count);
  SetLength(Names, Count);
  SetLength(Amount, Count);
  SetLength(Price, Count);
  SetLength(Fee, Count);
  { A record for each fill becomes a value in each column }
  for I := 0 to Count - 1 do
  begin
    Bars[I] := R.Fills[I].Bar;
    Ids[I] := R.Fills[I].Order;
    Names[I] := R.Assets[R.Fills[I].Asset];
    Amount[I] := R.Fills[I].Amount;
    Price[I] := R.Fills[I].Price;
    Fee[I] := R.Fills[I].Commission;
  end;
  Result := Tables.TableCreate;
  TablesBacktest.TableAddBars(Result, 'bar', Bars, Prices, DateCol);
  Tables.TableAddStringColumn(Result, 'asset', Names);
  AddFloats(Result, 'amount', Amount);
  AddFloats(Result, 'price', Price);
  AddFloats(Result, 'commission', Fee);
  AddInts(Result, 'order', Ids);
end;

function TableOrders(const R: TPortfolioResult; const Prices: TTable;
  const DateCol: string): TTable;
const
  cStatus: array[TOrderStatus] of string = ('open', 'filled', 'cancelled');
var
  Bars: TIntArray = nil;
  Names: TTableStringData = nil;
  Status: TTableStringData = nil;
  Columns: array[0..4] of TDoubleArray;
  I, K: Integer;

  { 0 means that there is no such price; show that as missing }
  function NoZero(X: Double): Double;
  begin
    Result := X;
    if X = 0.0 then
      Result := MathX.NaN;
  end;

begin
  SetLength(Bars, Length(R.Orders));
  SetLength(Names, Length(R.Orders));
  SetLength(Status, Length(R.Orders));
  { The five columns of numbers, in the order in which they are added below }
  for K := 0 to 4 do
  begin
    Columns[K] := nil;
    SetLength(Columns[K], Length(R.Orders));
  end;
  for I := 0 to High(R.Orders) do
  begin
    Bars[I] := R.Orders[I].Bar;
    Names[I] := R.Assets[R.Orders[I].Asset];
    Status[I] := cStatus[R.Orders[I].Status];
    Columns[0][I] := R.Orders[I].Amount;
    Columns[1][I] := R.Orders[I].Filled;
    Columns[2][I] := NoZero(R.Orders[I].Limit);
    Columns[3][I] := NoZero(R.Orders[I].Stop);
    Columns[4][I] := R.Orders[I].Commission;
  end;
  Result := Tables.TableCreate;
  TablesBacktest.TableAddBars(Result, 'bar', Bars, Prices, DateCol);
  Tables.TableAddStringColumn(Result, 'asset', Names);
  AddFloats(Result, 'amount', Columns[0]);
  AddFloats(Result, 'filled', Columns[1]);
  AddFloats(Result, 'limit', Columns[2]);
  AddFloats(Result, 'stop', Columns[3]);
  Tables.TableAddStringColumn(Result, 'status', Status);
  AddFloats(Result, 'commission', Columns[4]);
end;

function TableRoundTrips(const R: TPortfolioResult;
  const Trips: TRoundTrips; const Prices: TTable;
  const DateCol: string): TTable;
var
  Names: TTableStringData = nil;
  Sides: TTableStringData = nil;
  First: TIntArray = nil;
  Last: TIntArray = nil;
  Lasted: TIntArray = nil;
  Columns: array[0..2] of TDoubleArray;
  I, K: Integer;
begin
  SetLength(Names, Length(Trips));
  SetLength(Sides, Length(Trips));
  SetLength(First, Length(Trips));
  SetLength(Last, Length(Trips));
  SetLength(Lasted, Length(Trips));
  for K := 0 to 2 do
  begin
    Columns[K] := nil;
    SetLength(Columns[K], Length(Trips));
  end;
  { A record for each round trip becomes a value in each column }
  for I := 0 to High(Trips) do
  begin
    Names[I] := R.Assets[Trips[I].Asset];
    Sides[I] := 'short';
    if Trips[I].IsLong then
      Sides[I] := 'long';
    First[I] := Trips[I].OpenBar;
    Last[I] := Trips[I].CloseBar;
    { How many bars it lasted }
    Lasted[I] := Trips[I].CloseBar - Trips[I].OpenBar;
    Columns[0][I] := Trips[I].Profit;
    Columns[1][I] := Trips[I].Return;
    Columns[2][I] := Trips[I].AccountReturn;
  end;
  Result := Tables.TableCreate;
  Tables.TableAddStringColumn(Result, 'asset', Names);
  Tables.TableAddStringColumn(Result, 'side', Sides);
  TablesBacktest.TableAddBars(Result, 'open', First, Prices, DateCol);
  TablesBacktest.TableAddBars(Result, 'close', Last, Prices, DateCol);
  AddFloats(Result, 'profit', Columns[0]);
  AddFloats(Result, 'return', Columns[1]);
  AddFloats(Result, 'account_return', Columns[2]);
  AddInts(Result, 'bars', Lasted);
end;

function TableRoundTripStats(const Trips: TRoundTrips): TTable;
const
  cSides: array[TTripFilter] of string = ('all', 'long', 'short');
var
  Side: TTripFilter;
  S: TRoundTripStats;
begin
  Result := Tables.TableCreate;
  { The names here and the numbers below stand in the same order }
  Tables.TableAddStringColumn(Result, 'measure', TTableStringData.Create(
    'round trips', 'percent profitable', 'winning', 'losing', 'even',
    'total profit', 'gross profit', 'gross loss', 'profit factor',
    'avg. profit', 'avg. winning', 'avg. losing', 'ratio win/loss',
    'largest winning', 'largest losing', 'avg. return',
    'avg. return winning', 'avg. return losing', 'median return',
    'median return winning', 'median return losing', 'best return',
    'worst return', 'avg. bars', 'median bars', 'longest', 'shortest'));
  { One column for all trips, one for the long and one for the short ones }
  for Side in TTripFilter do
  begin
    S := PortfolioReport.RoundTripStats(Trips, Side);
    Tables.TableAddColumn(Result, cSides[Side], TTableColumnData.Create(
      S.Count, S.PercentProfitable, S.Winning, S.Losing, S.Even,
      S.TotalProfit, S.GrossProfit, S.GrossLoss, S.ProfitFactor,
      S.AvgProfit, S.AvgWinning, S.AvgLosing, S.WinLossRatio,
      S.LargestWinning, S.LargestLosing, S.AvgReturn,
      S.AvgWinningReturn, S.AvgLosingReturn, S.MedianReturn,
      S.MedianWinningReturn, S.MedianLosingReturn, S.BestReturn,
      S.WorstReturn, S.AvgDuration, S.MedianDuration, S.LongestDuration,
      S.ShortestDuration));
  end;
end;

function TablePerformance(const P: TPerformance;
  const Name: string): TTable;
var
  Names: TTableStringData = nil;
  Values: TTableColumnData = nil;
  Field: TPerformanceField;
begin
  SetLength(Names, Ord(High(TPerformanceField)) + 1);
  SetLength(Values, Length(Names));
  { Goes over all measures, so that a new one appears by itself }
  for Field in TPerformanceField do
  begin
    Names[Ord(Field)] := cPerformanceNames[Field];
    Values[Ord(Field)] := PortfolioReport.PerformanceValue(P, Field);
  end;
  Result := Tables.TableCreate;
  Tables.TableAddStringColumn(Result, 'measure', Names);
  Tables.TableAddColumn(Result, Name, Values);
end;

function TableTopPositions(const R: TPortfolioResult; Kind: TTopKind;
  Count: Integer): TTable;
var
  Top: TTopPositions;
  Names: TTableStringData = nil;
  Parts: TTableColumnData = nil;
  I: Integer;
begin
  { Ordered by size already }
  Top := PortfolioReport.TopPositions(R, Kind, Count);
  SetLength(Names, Length(Top));
  SetLength(Parts, Length(Top));
  for I := 0 to High(Top) do
  begin
    Names[I] := R.Assets[Top[I].Asset];
    Parts[I] := Top[I].Part;
  end;
  Result := Tables.TableCreate;
  Tables.TableAddStringColumn(Result, 'asset', Names);
  Tables.TableAddColumn(Result, 'part', Parts);
end;

function TableSpans(const Spans: TSpanReturns; Span: TReturnSpan): TTable;
const
  cNames: array[TReturnSpan] of string = ('week', 'month', 'quarter', '');
var
  Years: TIntArray = nil;
  Numbers: TIntArray = nil;
  Returns: TDoubleArray = nil;
  I: Integer;
begin
  SetLength(Years, Length(Spans));
  SetLength(Numbers, Length(Spans));
  SetLength(Returns, Length(Spans));
  { A record for each span becomes a value in each column }
  for I := 0 to High(Spans) do
  begin
    Years[I] := Spans[I].Year;
    Numbers[I] := Spans[I].Number;
    Returns[I] := Spans[I].Return;
  end;
  Result := Tables.TableCreate;
  AddInts(Result, 'year', Years);
  { A year has no number within the year }
  if Span <> rsYear then
    AddInts(Result, cNames[Span], Numbers);
  AddFloats(Result, 'return', Returns);
end;

function TableMonthlyReturns(const Returns: TDoubleArray;
  const Days: TDayArray): TTable;
var
  Spans: TSpanReturns;
  Years: TIntArray = nil;
  Columns: array[1..12] of TDoubleArray;
  I, K: Integer;
begin
  { One return for each month }
  Spans := PortfolioReport.ReturnsBySpan(Returns, Days, rsMonth);
  for K := 1 to 12 do
    Columns[K] := nil;
  for I := 0 to High(Spans) do
  begin
    { The first month of a year opens a new row; its months stay NaN until
      they come }
    if (I = 0) or (Spans[I].Year <> Spans[I - 1].Year) then
    begin
      SetLength(Years, Length(Years) + 1);
      Years[High(Years)] := Spans[I].Year;
      for K := 1 to 12 do
      begin
        SetLength(Columns[K], Length(Years));
        Columns[K][High(Years)] := MathX.NaN;
      end;
    end;
    { The number of the month is that of the column }
    Columns[Spans[I].Number][High(Years)] := Spans[I].Return;
  end;
  Result := Tables.TableCreate;
  AddInts(Result, 'year', Years);
  for K := 1 to 12 do
    AddFloats(Result, IntToStr(K), Columns[K]);
end;

{ ---- Factors ---- }

function TableFactorData(const Data: TFactorData;
  const Assets: TStringArray; const Prices: TTable;
  const DateCol: string): TTable;  { entry point }
var
  Names: TTableStringData = nil;
  I: Integer;
begin
  SetLength(Names, Length(Data.Assets));
  { The numbers of the assets become their names }
  for I := 0 to High(Names) do
  begin
    if Data.Assets[I] > High(Assets) then
      raise EFactorError.CreateFmt('asset %d has no name',
        [Data.Assets[I]]);
    Names[I] := Assets[Data.Assets[I]];
  end;
  Result := Tables.TableCreate;
  TablesBacktest.TableAddBars(Result, 'bar', Data.Bars, Prices, DateCol);
  Tables.TableAddStringColumn(Result, 'asset', Names);
  AddFloats(Result, 'factor', Data.Values);
  AddInts(Result, 'quantile', Data.Quantiles);
  { Only if there are any }
  if Data.Groups <> nil then
    AddInts(Result, 'group', Data.Groups);
  { One column for each period, named after its length }
  for I := 0 to High(Data.Periods) do
    AddFloats(Result, IntToStr(Data.Periods[I]), Data.Forward[I]);
end;

function TableInformation(const Info: TInformationTable): TTable;
const
  cNames: array[0..6] of string = ('mean', 'std', 'risk_adjusted',
    't_stat', 'p_value', 'skew', 'kurtosis');
var
  Periods: TIntArray = nil;
  Columns: array[0..6] of TDoubleArray;
  I, K: Integer;
begin
  SetLength(Periods, Length(Info));
  for K := 0 to 6 do
  begin
    Columns[K] := nil;
    SetLength(Columns[K], Length(Info));
  end;
  { A record for each period becomes a value in each column }
  for I := 0 to High(Info) do
  begin
    Periods[I] := Info[I].Period;
    Columns[0][I] := Info[I].Mean;
    Columns[1][I] := Info[I].Std;
    Columns[2][I] := Info[I].RiskAdjusted;
    Columns[3][I] := Info[I].TStat;
    Columns[4][I] := Info[I].PValue;
    Columns[5][I] := Info[I].Skew;
    Columns[6][I] := Info[I].Kurtosis;
  end;
  Result := Tables.TableCreate;
  AddInts(Result, 'period', Periods);
  for K := 0 to 6 do
    AddFloats(Result, cNames[K], Columns[K]);
end;

function TablePeriods(const S: TPeriodSeries; const Prices: TTable;
  const DateCol: string): TTable;
var
  I: Integer;
begin
  Result := Tables.TableCreate;
  TablesBacktest.TableAddBars(Result, 'bar', S.Bars, Prices, DateCol);
  { One column for each period }
  for I := 0 to High(S.Periods) do
    AddFloats(Result, IntToStr(S.Periods[I]), S.Values[I]);
end;

function TableQuantiles(const Q: TQuantileReturns): TTable;
var
  Numbers: TIntArray;
  I: Integer;
begin
  Numbers := nil;
  { Without a period there are no quantiles either }
  if Q.Means <> nil then
    Numbers := AllBars(Length(Q.Means[0]));
  { Quantiles count from 1 }
  for I := 0 to High(Numbers) do
    Numbers[I] := I + 1;
  Result := Tables.TableCreate;
  AddInts(Result, 'quantile', Numbers);
  { The mean and its error side by side }
  for I := 0 to High(Q.Periods) do
  begin
    AddFloats(Result, IntToStr(Q.Periods[I]), Q.Means[I]);
    AddFloats(Result, IntToStr(Q.Periods[I]) + '_error', Q.Errors[I]);
  end;
end;

function TableFrench(const F: TFrenchTable): TTable;
var
  C: TTableColumn;
  I, Year, Month, Day: Integer;
begin
  C := Default(TTableColumn);
  C.Name := 'date';
  C.Kind := tckDate;
  SetLength(C.Ints, Length(F.Dates));
  { The dates are numbers: yyyymmdd, yyyymm or yyyy, depending on the
    frequency }
  for I := 0 to High(F.Dates) do
  begin
    Year := F.Dates[I];
    { A month is shown by its first day, a year by January 1 }
    Month := 1;
    Day := 1;
    { Take the day off the end, then the month }
    if F.Frequency = ffDaily then
    begin
      Day := Year mod 100;
      Year := Year div 100;
    end;
    if F.Frequency <> ffAnnual then
    begin
      Month := Year mod 100;
      Year := Year div 100;
    end;
    C.Ints[I] := Tables.TableDateMicros(Year, Month, Day);
  end;
  Result := Tables.TableCreate;
  Tables.TablePutColumn(Result, C);
  for I := 0 to High(F.Names) do
    AddFloats(Result, F.Names[I], F.Values[I]);
end;

end.
