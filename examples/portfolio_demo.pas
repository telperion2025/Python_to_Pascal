program portfolio_demo;

{ A portfolio of many shares with Factors, Portfolio, FactorAnalysis,
  FactorModels, PortfolioReport and TablesPortfolio, as in chapters 5, 7, 8
  and 9 of "Python for Algorithmic Trading Cookbook": sixteen made-up
  shares over three years, the momentum factor, a strategy that buys the
  best four and sells the worst four each week with commissions and
  slippage, what the factor says about the returns that follow, and a
  report of the result. Every step names its Python counterpart. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, RandomX, PyTypes, Tables, TablesText, MarketCalendar,
  Factors, Portfolio, FactorAnalysis, FactorModels, PortfolioReport,
  TablesPortfolio;

const
  cAssets = 16;
  cChosen = 4;
  cSectors: array[0..2] of string = ('Energy', 'Health', 'Tech');

var
  Days: TDayArray;
  Dates: TTable;

{ Shares whose growth changes slowly, each at its own pace }
function MadeUpMarket: TMarketData;
var
  State: TRandomState;
  Names: TStringArray = nil;
  Close, Volume: TPanel;
  I, J: Integer;
  Price, Market, Drift: Double;
  Common: TDoubleArray = nil;
begin
  RandomX.SeedInt(State, 11);
  SetLength(Names, cAssets);
  Close := Factors.NewPanel(cAssets, Length(Days));
  Volume := Factors.NewPanel(cAssets, Length(Days));
  SetLength(Common, Length(Days));
  for J := 0 to High(Days) do
    Common[J] := RandomX.Gauss(State, 0.0003, 0.007);
  for I := 0 to cAssets - 1 do
  begin
    Names[I] := 'SHARE' + Format('%.2d', [I + 1]);
    Price := 20 + 8 * I;
    for J := 0 to High(Days) do
    begin
      Drift := 0.0011 * Sin(2 * Pi * (J / 700 + I / cAssets));
      Market := (0.6 + 0.05 * I) * Common[J];
      Price := Price * Exp(Market + RandomX.Gauss(State, Drift, 0.011));
      Close[I][J] := Math.RoundTo(Price, -2);
      Volume[I][J] := 100 * RandomX.RandInt(State, 200, 4000);
    end;
  end;
  Result := Portfolio.MarketData(Names, Close, Volume);
end;

{ df.round(Digits) }
function Rounded(const T: TTable; Digits: Integer): string;
var
  Copied: TTable;
  C: TTableColumn;
  Name: string;
  I: Integer;
begin
  Copied := T;
  for Name in Tables.TableColumnNames(T) do
  begin
    C := Tables.TableColumnOf(T, Name);
    if C.Kind <> tckFloat then
      Continue;
    C.Data := Copy(C.Data);
    for I := 0 to High(C.Data) do
      if not (Math.IsNan(C.Data[I]) or Math.IsInfinite(C.Data[I])) then
        C.Data[I] := Math.RoundTo(C.Data[I], -Digits);
    Tables.TablePutColumn(Copied, C);
  end;
  Result := TablesText.TableToText(Copied);
end;

{ The rebalance function of the book, on each bar with Weekly }
function RunStrategy(const Market: TMarketData; const Factor: TPanel;
  const Weekly: TDayFlags): TPortfolioResult;
var
  Sim: TPortfolioSimulation;
  Known: TDoubleArray;
  Longs, Shorts: TIntArray;
  I: Integer;

  { exec_trades }
  procedure Bring(Asset: Integer; Part: Double);
  begin
    if Sim.CanTrade(Asset) and not Sim.HasOpenOrders(Asset) then
      Sim.OrderTargetPercent(Asset, Part);
  end;

begin
  { set_commission(commission.PerShare(cost=0.00075, min_trade_cost=0.01))
    set_slippage(slippage.VolumeShareSlippage(volume_limit=0.0025,
      price_impact=0.01)) }
  Sim := TPortfolioSimulation.Create(Market, Portfolio.PortfolioOptions(
    100000, Portfolio.PerShare(0.00075, 0.01),
    Portfolio.VolumeShareSlippage(0.0025, 0.01)));
  try
    while Sim.NextBar do
    begin
      if (Sim.Bar = 0) or not Weekly[Sim.Bar] then
        Continue;
      { the pipeline of a day knows the prices up to the day before }
      Known := Factors.PanelRow(Factor, Sim.Bar - 1);
      Longs := Factors.TopAssets(Known, cChosen);
      Shorts := Factors.BottomAssets(Known, cChosen);
      for I := 0 to cAssets - 1 do
        if not Factors.HasAsset(Longs, I) and
          not Factors.HasAsset(Shorts, I) then
          Bring(I, 0.0);
      for I := 0 to High(Longs) do
        Bring(Longs[I], 1.0 / cChosen);
      for I := 0 to High(Shorts) do
        Bring(Shorts[I], -1.0 / cChosen);
    end;
    Result := Sim.Outcome;
  finally
    Sim.Free;
  end;
end;

var
  Market: TMarketData;
  Factor, Returns, Sector: TPanel;
  Shares: TPcaResult;
  R: TPortfolioResult;
  Data: TFactorData;
  Benchmark, Hedged: TDoubleArray;
  Line: TLinearFit;
  Trips: TRoundTrips;
  SectorOf: TIntArray = nil;
  Texts: TTableStringData = nil;
  I, Start: Integer;
begin
  { get_calendar('XNYS').sessions_in_range(...) }
  Days := MarketCalendar.SessionsInRange(EncodeDate(2021, 1, 1),
    EncodeDate(2023, 12, 31));
  SetLength(Texts, Length(Days));
  for I := 0 to High(Days) do
    Texts[I] := FormatDateTime('yyyy"-"mm"-"dd', Days[I]);
  Dates := Tables.TableCreate;
  Tables.TableAddDateColumn(Dates, 'date', Texts);
  Market := MadeUpMarket;
  Returns := Factors.PanelReturns(Market.Close);
  for I := 0 to cAssets - 1 do
    Returns[I] := Copy(Returns[I], 1, High(Days));

  { PCA(n_components=3).fit(returns).explained_variance_ratio_ }
  Shares := FactorModels.Pca(Returns, 3);
  WriteLn('part of the variance in the first three components: ',
    Shares.Ratio[0]:0:3, ' ', Shares.Ratio[1]:0:3, ' ',
    Shares.Ratio[2]:0:3);
  WriteLn;

  { MomentumFactor of the book, with half a year instead of a whole one }
  Factor := Factors.MomentumFactor(Market.Close, 126, 21, 63);
  R := RunStrategy(Market, Factor, MarketCalendar.WeekStarts(Days));
  WriteLn('the last days of the account');
  WriteLn(Rounded(Tables.TableTail(TablesPortfolio.TablePortfolio(R, Dates,
    'date'), 4), 3));
  WriteLn('the first trades');
  WriteLn(Rounded(Tables.TableHead(TablesPortfolio.TableFills(R, Dates,
    'date'), 5), 4));

  { get_clean_factor_and_forward_returns(factor, prices, periods=(5, 21)) }
  Data := FactorAnalysis.CleanFactor(Factor, Market.Close, [5, 21],
    FactorAnalysis.CleanOptions(4));
  WriteLn('mean return by quantile of the factor');
  WriteLn(Rounded(TablesPortfolio.TableQuantiles(
    FactorAnalysis.MeanReturnByQuantile(Data)), 5));
  WriteLn('information coefficient');
  WriteLn(Rounded(TablesPortfolio.TableInformation(
    FactorAnalysis.InformationSummary(
    FactorAnalysis.InformationCoefficient(Data))), 3));

  { pf.create_returns_tear_sheet(...) from the first trade on }
  Start := R.Fills[0].Bar;
  Benchmark := FactorModels.MeanOfAssets(Returns);
  SetLength(Benchmark, Length(Days));
  for I := High(Days) downto 1 do
    Benchmark[I] := Benchmark[I - 1];
  Benchmark[0] := 0.0;
  WriteLn('performance from the first trade on');
  WriteLn(Rounded(TablesPortfolio.TablePerformance(
    PortfolioReport.Performance(R, Start, High(Days), Benchmark)), 3));
  WriteLn('returns by month');
  WriteLn(Rounded(TablesPortfolio.TableMonthlyReturns(R.Returns, Days), 3));
  WriteLn('largest positions');
  WriteLn(Rounded(TablesPortfolio.TableTopPositions(R, tpBoth, 3), 3));

  { pf.pos.get_sector_exposures(positions, sector_map) on the last day }
  SetLength(SectorOf, cAssets);
  for I := 0 to cAssets - 1 do
    SectorOf[I] := I mod 3;
  Sector := PortfolioReport.SectorExposure(R, SectorOf, 3);
  for I := 0 to 2 do
    WriteLn(cSectors[I]:8, Sector[I][High(Days)]:12:2);
  WriteLn;

  { pf.round_trips.extract_round_trips(...) }
  Trips := PortfolioReport.RoundTrips(R);
  WriteLn('round trips');
  WriteLn(Rounded(TablesPortfolio.TableRoundTripStats(Trips), 3));

  { the hedge of the book: sell beta times the benchmark }
  Line := FactorModels.FitBeta(R.Returns, Benchmark);
  Hedged := FactorModels.HedgedReturns(R.Returns, Benchmark, Line.Beta);
  WriteLn('beta ', Line.Beta:0:3, ', after the hedge ',
    Abs(FactorModels.FitBeta(Hedged, Benchmark).Beta):0:3);
end.
