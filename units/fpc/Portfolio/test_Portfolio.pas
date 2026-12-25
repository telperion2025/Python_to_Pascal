program test_Portfolio;

{ Console test runner for the units of this folder.
  The first part runs the cases of portfolio_goldens.inc, recorded from
  Zipline, Alphalens, Pyfolio, exchange_calendars, scikit-learn,
  statsmodels and pandas-datareader by src/portfolio_goldens.py. The second
  part checks errors, limits and what differs from these packages, some of
  it against numbers worked out by hand.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, PyTypes, TestKit, MathX, Json, RiskMetrics,
  MarketCalendar, Factors, Portfolio, FactorAnalysis, FactorModels,
  PortfolioReport, Tables, TablesPortfolio;

{$I portfolio_goldens.inc}

type
  TLists = array of TDoubleArray;
  TAction = procedure;

var
  Fixtures: array of TPanel;
  { the outcome of each simulation, for the reports }
  Runs: array of TPortfolioResult;

{ ---- Goldens ---- }

function ToFloats(const V: TJsonValue): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V.Items));
  for I := 0 to High(Result) do
    case V.Items[I].Kind of
      jkNull: Result[I] := MathX.NaN;
      jkString:
        if V.Items[I].StringValue = 'inf' then
          Result[I] := Math.Infinity
        else
          Result[I] := Math.NegInfinity;
    else
      Result[I] := V.Items[I].NumberValue;
    end;
end;

{ Relative to the value, or to the largest one of the list for those that
  are small beside it }
function CloseLists(const Expected, Actual: TDoubleArray; Tol, Floor: Double;
  out Where: Integer): Boolean;
var
  Largest: Double;
  I: Integer;
begin
  Where := -1;
  if Length(Expected) <> Length(Actual) then
    Exit(False);
  Largest := 0.0;
  for I := 0 to High(Expected) do
    if not (Math.IsNan(Expected[I]) or Math.IsInfinite(Expected[I])) then
      Largest := Math.Max(Largest, Abs(Expected[I]));
  for I := 0 to High(Expected) do
  begin
    Where := I;
    if Math.IsNan(Expected[I]) or Math.IsNan(Actual[I]) then
    begin
      if Math.IsNan(Expected[I]) <> Math.IsNan(Actual[I]) then
        Exit(False);
    end
    else if Math.IsInfinite(Expected[I]) or Math.IsInfinite(Actual[I]) then
    begin
      if Expected[I] <> Actual[I] then
        Exit(False);
    end
    else if Abs(Expected[I] - Actual[I]) > Math.Max(Floor,
      Tol * Math.Max(Abs(Expected[I]), 1e-2 * Largest)) then
      Exit(False);
  end;
  Result := True;
end;

function FloatOf(const X: TIntArray): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(X));
  for I := 0 to High(X) do
    Result[I] := X[I];
end;

function IntsOf(const X: TDoubleArray): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(X));
  for I := 0 to High(X) do
    Result[I] := Round(X[I]);
end;

function DayNumber(Day: TDateTime): Integer;
var
  Year, Month, D: Word;
begin
  DecodeDate(Day, Year, Month, D);
  Result := Year * 10000 + Month * 100 + D;
end;

function DayOf(Number: Integer): TDateTime;
begin
  Result := EncodeDate(Number div 10000, Number div 100 mod 100,
    Number mod 100);
end;

{ Count bars of a panel from First on }
function PartOf(const P: TPanel; First, Count: Integer): TPanel;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(P));
  for I := 0 to High(P) do
    Result[I] := Copy(P[I], First, Count);
end;

procedure RunCase(const Spec, Expected: string);
var
  J, E: TJsonValue;
  Got: TLists;
  Op: string;
  Tol: Double;

  function Num(I: Integer): Double;
  begin
    Result := J.Items[I].NumberValue;
  end;

  function Whole(I: Integer): Integer;
  begin
    Result := Round(J.Items[I].NumberValue);
  end;

  function Flag(I: Integer): Boolean;
  begin
    Result := J.Items[I].BoolValue;
  end;

  function Fix(I: Integer): TPanel;
  begin
    Result := Fixtures[Whole(I)];
  end;

  procedure Put(const Values: TDoubleArray);
  begin
    SetLength(Got, Length(Got) + 1);
    Got[High(Got)] := Values;
  end;

  procedure PutInts(const Values: TIntArray);
  begin
    Put(FloatOf(Values));
  end;

  procedure PutPanel(const P: TPanel);
  var
    I: Integer;
  begin
    for I := 0 to High(P) do
      Put(P[I]);
  end;

  procedure PutValues(const Values: array of Double);
  var
    A: TDoubleArray = nil;
    I: Integer;
  begin
    SetLength(A, Length(Values));
    for I := 0 to High(Values) do
      A[I] := Values[I];
    Put(A);
  end;

  { Lists for the fields of records, filled row by row }
  function NewLists(Count, Rows: Integer): Integer;
  var
    I: Integer;
  begin
    Result := Length(Got);
    SetLength(Got, Result + Count);
    for I := Result to High(Got) do
      SetLength(Got[I], Rows);
  end;

  procedure PutRow(First, Row: Integer; const Values: array of Double);
  var
    I: Integer;
  begin
    for I := 0 to High(Values) do
      Got[First + I][Row] := Values[I];
  end;

  procedure RunCalendar;
  var
    Days: TDayArray;
    Closed: TDoubleArray = nil;
    Day: TDateTime;
    I: Integer;
  begin
    Days := MarketCalendar.SessionsInRange(DayOf(Whole(1)),
      DayOf(Whole(2)));
    TestKit.CheckInt(Whole(3), Length(Days), 'number of sessions');
    I := 0;
    Day := DayOf(Whole(1));
    while Day <= DayOf(Whole(2)) do
    begin
      if (I <= High(Days)) and (Days[I] = Day) then
        Inc(I)
      else if not (DayOfWeek(Day) in [1, 7]) then
      begin
        SetLength(Closed, Length(Closed) + 1);
        Closed[High(Closed)] := DayNumber(Day);
      end;
      Day := Day + 1;
    end;
    Put(Closed);
  end;

  procedure RunEarly;
  var
    Days: TDayArray;
    Dates: TDoubleArray = nil;
    Hours: TDoubleArray = nil;
    I, Hour: Integer;
  begin
    Days := MarketCalendar.SessionsInRange(DayOf(Whole(1)),
      DayOf(Whole(2)));
    for I := 0 to High(Days) do
    begin
      Hour := Round(MarketCalendar.SessionClose(Days[I]) * 24.0);
      if Hour = 16 then
        Continue;
      SetLength(Dates, Length(Dates) + 1);
      Dates[High(Dates)] := DayNumber(Days[I]);
      SetLength(Hours, Length(Dates));
      Hours[High(Hours)] := Hour;
    end;
    Put(Dates);
    Put(Hours);
  end;

  function OptionsOf(const Fee, Slip: string): TPortfolioOptions;
  begin
    Result := Portfolio.PortfolioOptions(100000);
    case Fee of
      'share': Result.Commission := Portfolio.PerShare(0.01, 1.5);
      'trade': Result.Commission := Portfolio.PerTrade(2.5);
      'dollar': Result.Commission := Portfolio.PerDollar(0.002);
    end;
    case Slip of
      'spread': Result.Slippage := Portfolio.SpreadSlippage(0.04);
      'points': Result.Slippage := Portfolio.BasisPointsSlippage(8, 0.05);
      'volume': Result.Slippage := Portfolio.VolumeShareSlippage(0.03, 0.2);
    end;
  end;

  { A simulation of the bars from argument 3 on, as many as argument 4 }
  function NewSimulation(const Fee, Slip: string): TPortfolioSimulation;
  var
    Names: TStringArray = nil;
    I: Integer;
  begin
    SetLength(Names, Length(Fix(1)));
    for I := 0 to High(Names) do
      Names[I] := Format('A%.2d', [I]);
    Result := TPortfolioSimulation.Create(Portfolio.MarketData(Names,
      PartOf(Fix(1), Whole(3), Whole(4)),
      PartOf(Fix(2), Whole(3), Whole(4))), OptionsOf(Fee, Slip));
  end;

  procedure PutSimulation(Sim: TPortfolioSimulation;
    const Gross, Net: TDoubleArray);
  var
    R: TPortfolioResult;
    I, First: Integer;
  begin
    R := Sim.Outcome;
    SetLength(Runs, Length(Runs) + 1);
    Runs[High(Runs)] := R;
    Put(R.Value);
    Put(R.Cash);
    Put(R.Returns);
    Put(Gross);
    Put(Net);
    PutPanel(R.Shares);
    First := NewLists(4, Length(R.Fills));
    for I := 0 to High(R.Fills) do
      PutRow(First, I, [R.Fills[I].Bar, R.Fills[I].Asset, R.Fills[I].Amount,
        R.Fills[I].Price]);
  end;

  procedure RunOrders;
  var
    Sim: TPortfolioSimulation;
    Gross: TDoubleArray = nil;
    Net: TDoubleArray = nil;
    Step: TJsonValue;
    Next, Asset: Integer;
    Amount, Limit, Stop: Double;
  begin
    SetLength(Gross, Whole(4));
    SetLength(Net, Whole(4));
    Sim := NewSimulation(J.Items[5].StringValue, J.Items[6].StringValue);
    try
      Next := 0;
      while Sim.NextBar do
      begin
        Gross[Sim.Bar] := Sim.GrossLeverage;
        Net[Sim.Bar] := Sim.NetLeverage;
        while Next <= High(J.Items[7].Items) do
        begin
          Step := J.Items[7].Items[Next];
          if Step.Items[0].NumberValue > Sim.Bar then
            Break;
          Asset := Round(Step.Items[2].NumberValue);
          Amount := Step.Items[3].NumberValue;
          Limit := Step.Items[4].NumberValue;
          Stop := Step.Items[5].NumberValue;
          case Step.Items[1].StringValue of
            'order': Sim.Order(Asset, Amount, Limit, Stop);
            'value': Sim.OrderValue(Asset, Amount, Limit, Stop);
            'percent': Sim.OrderPercent(Asset, Amount, Limit, Stop);
            'target': Sim.OrderTarget(Asset, Amount, Limit, Stop);
            'target_value':
              Sim.OrderTargetValue(Asset, Amount, Limit, Stop);
            'target_percent':
              Sim.OrderTargetPercent(Asset, Amount, Limit, Stop);
            'cancel': Sim.CancelAll(Asset);
          else
            raise Exception.Create('unknown order');
          end;
          Inc(Next);
        end;
      end;
      PutSimulation(Sim, Gross, Net);
    finally
      Sim.Free;
    end;
  end;

  function FactorNamed(const Name: string): TPanel;
  begin
    if Name = 'momentum' then
      Result := Factors.MomentumFactor(Fix(1))
    else
      Result := Factors.MeanReversionFactor(Fix(1));
  end;

  { The factor of the bar before, for the assets that still trade }
  function KnownRow(const P: TPanel; Bar: Integer): TDoubleArray;
  begin
    Result := Factors.PanelRow(P, Bar - 1);
    if Bar >= 430 then
      Result[9] := MathX.NaN;
  end;

  procedure RunStrategy;
  var
    Sim: TPortfolioSimulation;
    Factor, Dollars: TPanel;
    Weekly: TDayFlags;
    Gross: TDoubleArray = nil;
    Net: TDoubleArray = nil;
    Row: TDoubleArray;
    Longs, Shorts, Screen: TIntArray;
    I, Bar: Integer;

    procedure Bring(Asset: Integer; Part: Double);
    begin
      if Sim.CanTrade(Asset) and not Sim.HasOpenOrders(Asset) then
        Sim.OrderTargetPercent(Asset, Part);
    end;

  begin
    Factor := FactorNamed(J.Items[5].StringValue);
    Dollars := Factors.AverageDollarVolume(Fix(1), Fix(2));
    Weekly := MarketCalendar.WeekStarts(MarketCalendar.SessionsInRange(
      DayOf(20170103), DayOf(20181231)));
    SetLength(Gross, Whole(4));
    SetLength(Net, Whole(4));
    Sim := NewSimulation(J.Items[7].StringValue, J.Items[8].StringValue);
    try
      while Sim.NextBar do
      begin
        Gross[Sim.Bar] := Sim.GrossLeverage;
        Net[Sim.Bar] := Sim.NetLeverage;
        Bar := Sim.Bar + Whole(3);
        if not Weekly[Bar] then
          Continue;
        Row := KnownRow(Factor, Bar);
        Longs := Factors.TopAssets(Row, 3);
        Shorts := Factors.BottomAssets(Row, 3);
        if J.Items[5].StringValue = 'reversion' then
        begin
          Longs := Factors.BottomAssets(Row, 3);
          Shorts := Factors.TopAssets(Row, 3);
        end;
        Row := KnownRow(Dollars, Bar);
        Screen := Factors.TopAssets(Row, Whole(6));
        Longs := Factors.AssetsInBoth(Longs, Screen);
        Shorts := Factors.AssetsInBoth(Shorts, Screen);
        for I := 0 to High(Sim.Assets) do
          if (Sim.Positions[I].Amount <> 0) and
            not Factors.HasAsset(Longs, I) and
            not Factors.HasAsset(Shorts, I) then
            Bring(I, 0.0);
        for I := 0 to High(Longs) do
          Bring(Longs[I], 1.0 / 3.0);
        for I := 0 to High(Shorts) do
          Bring(Shorts[I], -1.0 / 3.0);
      end;
      PutSimulation(Sim, Gross, Net);
    finally
      Sim.Free;
    end;
  end;

  procedure RunFactor;
  var
    Factor, Dollars: TPanel;
    Panels: array[0..2] of TPanel;
    Rows: array[0..2] of TDoubleArray;
    I, K, Bar: Integer;
  begin
    Factor := FactorNamed(J.Items[5].StringValue);
    Dollars := Factors.AverageDollarVolume(Fix(1), Fix(2));
    for K := 0 to 2 do
      Panels[K] := Factors.NewPanel(Length(Factor), Whole(4));
    for Bar := 0 to Whole(4) - 1 do
    begin
      Rows[0] := KnownRow(Factor, Whole(3) + Bar);
      Rows[1] := Factors.RankAssets(Rows[0]);
      Rows[2] := KnownRow(Dollars, Whole(3) + Bar);
      for K := 0 to 2 do
        for I := 0 to High(Factor) do
          Panels[K][I][Bar] := Rows[K][I];
    end;
    for K := 0 to 2 do
      PutPanel(Panels[K]);
  end;

  { ---- Alphalens ---- }

  function CleanData: TFactorData;
  var
    O: TCleanOptions;
    Options, V: TJsonValue;
    Periods: array of Integer = nil;
    I: Integer;
  begin
    SetLength(Periods, Length(J.Items[3].Items));
    for I := 0 to High(Periods) do
      Periods[I] := Round(J.Items[3].Items[I].NumberValue);
    O := FactorAnalysis.CleanOptions();
    Options := J.Items[4];
    for I := 0 to High(Options.Keys) do
    begin
      V := Options.Values[I];
      case Options.Keys[I] of
        'quantiles':
          if V.Kind = jkArray then
            O.QuantileEdges := ToFloats(V)
          else if V.Kind = jkNull then      { cut by Bins instead }
            Continue
          else
            O.Quantiles := Round(V.NumberValue);
        'bins':
          if V.Kind = jkArray then
            O.BinEdges := ToFloats(V)
          else
            O.Bins := Round(V.NumberValue);
        'zero_aware': O.ZeroAware := V.BoolValue;
        'binning_by_group': O.ByGroup := V.BoolValue;
        'filter_zscore': O.FilterZ := V.NumberValue;
        'groups':
          if V.Kind = jkArray then
            O.Groups := IntsOf(ToFloats(V));
      else
        raise Exception.Create('unknown option ' + Options.Keys[I]);
      end;
    end;
    Result := FactorAnalysis.CleanFactor(Fix(1), Fix(2), Periods, O);
  end;

  procedure RunClean;
  var
    Data: TFactorData;
  begin
    Data := CleanData;
    PutInts(Data.Bars);
    PutInts(Data.Assets);
    Put(Data.Values);
    PutInts(Data.Quantiles);
    PutPanel(Data.Forward);
  end;

  procedure RunIc;
  var
    Ic: TPeriodSeries;
    Table: TInformationTable;
    I, First: Integer;
  begin
    Ic := FactorAnalysis.InformationCoefficient(CleanData, Flag(5));
    PutInts(Ic.Bars);
    PutPanel(Ic.Values);
    Table := FactorAnalysis.InformationSummary(Ic);
    { a row for each period }
    First := NewLists(Length(Table), 7);
    for I := 0 to High(Table) do
      with Table[I] do
      begin
        Got[First + I][0] := Mean;
        Got[First + I][1] := Std;
        Got[First + I][2] := RiskAdjusted;
        Got[First + I][3] := TStat;
        Got[First + I][4] := PValue;
        Got[First + I][5] := Skew;
        Got[First + I][6] := Kurtosis;
      end;
  end;

  procedure RunGroupIc;
  var
    Ic: TPeriodSeries;
  begin
    Ic := FactorAnalysis.InformationCoefficient(CleanData, False, Whole(5));
    PutInts(Ic.Bars);
    PutPanel(Ic.Values);
  end;

  procedure RunReturns;
  var
    Data: TFactorData;
    Options: TWeightOptions;
    R: TPeriodSeries;
    Lines: TAlphaBetas;
    I, First: Integer;
  begin
    Data := CleanData;
    Options := [];
    if Flag(5) then
      Include(Options, woLongShort);
    if Flag(6) then
      Include(Options, woGroupNeutral);
    if Flag(7) then
      Include(Options, woEqual);
    Put(FactorAnalysis.FactorWeights(Data, Options));
    R := FactorAnalysis.FactorReturns(Data, Options);
    PutInts(R.Bars);
    PutPanel(R.Values);
    Lines := FactorAnalysis.FactorAlphaBeta(Data, Options);
    First := NewLists(2, Length(Lines));
    for I := 0 to High(Lines) do
      PutRow(First, I, [Lines[I].Alpha, Lines[I].Beta]);
    { from 1 on; cum_returns of Alphalens has no value for the start }
    Put(RiskMetrics.CumReturns(R.Values[0], 1.0));
  end;

  procedure RunQuantiles;
  var
    Data: TFactorData;
    Q: TQuantileReturns;
    R: TPeriodSeries;
  begin
    Data := CleanData;
    TestKit.CheckInt(Whole(7), FactorAnalysis.QuantileCount(Data),
      'number of quantiles');
    Q := FactorAnalysis.MeanReturnByQuantile(Data, Flag(5), Flag(6));
    PutPanel(Q.Means);
    PutPanel(Q.Errors);
    R := FactorAnalysis.QuantileReturns(Data, 1, Flag(5), Flag(6));
    PutPanel(R.Values);
    R := FactorAnalysis.QuantileSpread(Data, Whole(7), 1, Flag(5), Flag(6));
    PutInts(R.Bars);
    PutPanel(R.Values);
  end;

  procedure RunGroupQuantiles;
  var
    Q: TQuantileReturns;
  begin
    Q := FactorAnalysis.MeanReturnByQuantile(CleanData, True, False,
      Whole(5));
    PutPanel(Q.Means);
    PutPanel(Q.Errors);
  end;

  procedure RunTurnover;
  var
    Data: TFactorData;
  begin
    Data := CleanData;
    Put(FactorAnalysis.QuantileTurnover(Data, Whole(5), Whole(6)));
    Put(FactorAnalysis.RankAutocorrelation(Data, Whole(6)));
  end;

  { ---- Pyfolio ---- }

  function Sectors: TIntArray;
  var
    I: Integer;
  begin
    Result := nil;
    SetLength(Result, 10);
    for I := 0 to 9 do
      Result[I] := I mod 3;
  end;

  procedure RunHoldings;
  var
    R: TPortfolioResult;
    X: TExposure;
    C: TConcentration;
    Top: TTopPositions;
    Kind: TTopKind;
    I, First: Integer;
  begin
    R := Runs[Whole(1)];
    PutInts(PortfolioReport.CountHoldings(R));
    PutInts(PortfolioReport.CountHoldings(R, tpLong));
    PutInts(PortfolioReport.CountHoldings(R, tpShort));
    X := PortfolioReport.Exposure(R);
    Put(X.Longs);
    Put(X.Shorts);
    Put(X.Gross);
    PutPanel(PortfolioReport.PercentAllocation(R));
    C := PortfolioReport.Concentration(R);
    Put(C.MaxLong);
    Put(C.MedianLong);
    Put(C.MedianShort);
    Put(C.MaxShort);
    for Kind := tpLong to tpBoth do
    begin
      { Pyfolio ranks money; the goldens rank the parts }
      Top := PortfolioReport.TopPositions(R, Kind, 4);
      First := NewLists(2, Length(Top));
      for I := 0 to High(Top) do
        PutRow(First, I, [Top[I].Asset, Abs(Top[I].Part)]);
    end;
    PutPanel(Copy(PortfolioReport.SectorExposure(R, Sectors, 3), 0, 3));
  end;

  procedure RunCosts;
  var
    R: TPortfolioResult;
    First: Integer;
  begin
    R := Runs[Whole(1)];
    First := 380;
    if Whole(1) >= 8 then
      First := 385;
    Put(PortfolioReport.TradedValue(R));
    Put(PortfolioReport.Turnover(R));
    Put(PortfolioReport.Turnover(R, tbValue));
    Put(PortfolioReport.ReturnsAfterSlippage(R, 7));
    Put(PortfolioReport.ReturnsAtCapital(R, Portfolio.MarketData(R.Assets,
      PartOf(Fixtures[0], First, Length(R.Value)),
      PartOf(Fixtures[1], First, Length(R.Value))), 3e5));
  end;

  procedure PutPerformance(const P: TPerformance);
  var
    Field: TPerformanceField;
    A: TDoubleArray = nil;
  begin
    SetLength(A, Ord(High(TPerformanceField)) + 1);
    for Field in TPerformanceField do
      A[Ord(Field)] := PortfolioReport.PerformanceValue(P, Field);
    Put(A);
  end;

  procedure RunPerformance;
  var
    R: TPortfolioResult;
    Benchmark: TDoubleArray;
  begin
    R := Runs[Whole(1)];
    Benchmark := Fix(2)[0];
    PutPerformance(PortfolioReport.Performance(R, Benchmark));
    PutPerformance(PortfolioReport.Performance(R, 0, Whole(3) - 1,
      Benchmark));
    PutPerformance(PortfolioReport.Performance(R, Whole(3), High(R.Value),
      Benchmark));
  end;

  procedure RunTrips;
  var
    Trips: TRoundTrips;
    S: TRoundTripStats;
    Side: TTripFilter;
    I, First: Integer;
  begin
    Trips := PortfolioReport.RoundTrips(Runs[Whole(1)], Flag(2));
    First := NewLists(7, Length(Trips));
    for I := 0 to High(Trips) do
      with Trips[I] do
        PutRow(First, I, [Asset, Ord(IsLong), OpenBar, CloseBar, Profit,
          Return, AccountReturn]);
    for Side := tfAll to tfShort do
    begin
      S := PortfolioReport.RoundTripStats(Trips, Side);
      PutValues([S.Count, S.PercentProfitable, S.Winning, S.Losing, S.Even,
        S.TotalProfit, S.GrossProfit, S.GrossLoss, S.ProfitFactor,
        S.AvgProfit, S.AvgWinning, S.AvgLosing, S.WinLossRatio,
        S.LargestWinning, S.LargestLosing,
        S.AvgReturn, S.AvgWinningReturn, S.AvgLosingReturn, S.MedianReturn,
        S.MedianWinningReturn, S.MedianLosingReturn, S.BestReturn,
        S.WorstReturn, S.AvgDuration, S.MedianDuration, S.LongestDuration,
        S.ShortestDuration]);
    end;
  end;

  procedure RunSpans;
  var
    Days: TDayArray = nil;
    Day: TDateTime;
    Found: TSpanReturns;
    Span: TReturnSpan;
    I, First: Integer;
  begin
    SetLength(Days, Length(Fix(1)[0]));
    Day := DayOf(Whole(2));
    for I := 0 to High(Days) do
    begin
      Days[I] := Day;
      repeat
        Day := Day + 1;
      until not (DayOfWeek(Day) in [1, 7]);
    end;
    case J.Items[3].StringValue of
      'weekly': Span := rsWeek;
      'monthly': Span := rsMonth;
      'quarterly': Span := rsQuarter;
    else
      Span := rsYear;
    end;
    Found := PortfolioReport.ReturnsBySpan(Fix(1)[0], Days, Span);
    First := NewLists(3, Length(Found));
    for I := 0 to High(Found) do
      PutRow(First, I, [Found[I].Year, Found[I].Number, Found[I].Return]);
  end;

  { ---- Factor models ---- }

  procedure RunPca;
  var
    P: TPcaResult;
  begin
    P := FactorModels.Pca(Fix(1), Whole(2));
    Put(P.Variance);
    Put(P.Ratio);
    Put(P.Means);
    PutPanel(P.Components);
    PutPanel(FactorModels.PcaScores(P, Fix(1)));
    PutPanel(FactorModels.PcaScores(P, Fix(1), False));
  end;

  procedure RunLinear;
  var
    Y, Betas: TDoubleArray;
    X: TPanel;
    Line: TLinearFit;
  begin
    Y := Fix(1)[Whole(2)];
    X := Fix(3);
    Line := FactorModels.FitBeta(Y, X[0]);
    PutValues([Line.Alpha, Line.Beta]);
    Put(FactorModels.HedgedReturns(Y, X[0], Line.Beta));
    PutValues([FactorModels.InformationRatio(Y, X[0])]);
    Betas := FactorModels.FactorBetas(Y, X);
    Put(Betas);
    Put(FactorModels.FactorBetas(Y, X, True));
    Put(FactorModels.RiskContributions(Y, X, Betas));
    PutPanel(FactorModels.RollingFactorBetas(Y, X));
    PutPanel(FactorModels.RollingRiskContributions(Y, X));
  end;

  procedure RunFrench;
  var
    Tables: TFrenchTables;
    I: Integer;
  begin
    Tables := FactorModels.ReadFamaFrench(J.Items[1].StringValue);
    for I := 0 to High(Tables) do
    begin
      PutInts(Tables[I].Dates);
      PutPanel(Tables[I].Values);
    end;
  end;

var
  I, Where: Integer;
  Text, Short: string;
  Floor: Double;
begin
  J := Json.JsonParse(Spec);
  E := Json.JsonParse(Expected);
  Got := nil;
  Floor := 1e-15;
  Tol := 1e-9;
  Short := Copy(Spec, 1, 120);
  Op := J.Items[0].StringValue;
  case Op of
    'calendar': RunCalendar;
    'early': RunEarly;
    'orders': RunOrders;
    'strategy': RunStrategy;
    'factor': RunFactor;
    'clean': RunClean;
    'ic': RunIc;
    'ic1': RunGroupIc;
    'returns': RunReturns;
    'quantiles': RunQuantiles;
    'quantile1': RunGroupQuantiles;
    'turnover': RunTurnover;
    'holdings': RunHoldings;
    'costs': RunCosts;
    'performance': RunPerformance;
    'trips': RunTrips;
    'spans': RunSpans;
    'pca': RunPca;
    'linear': RunLinear;
    'sums':
      begin
        Put(FactorModels.SumOfAssets(Fix(1)));
        Put(FactorModels.MeanOfAssets(Fix(1)));
      end;
    'french': RunFrench;
  else
    raise Exception.Create('unknown operation ' + Op);
  end;
  TestKit.CheckInt(Length(E.Items), Length(Got), Short + ': lists');
  for I := 0 to Math.Min(High(E.Items), High(Got)) do
  begin
    Text := '';
    if not CloseLists(ToFloats(E.Items[I]), Got[I], Tol, Floor, Where) then
    begin
      Text := Format('%s: list %d (%d), value %d', [Short, I,
        Length(Got[I]), Where]);
      if Where >= 0 then
        Text := Text + ': expected ' + Json.JsonDump(E.Items[I].Items[Where])
          + ', got ' + FloatToStr(Got[I][Where]);
    end;
    TestKit.Check(Text = '', Text);
  end;
end;

procedure RunGoldens;
var
  J: TJsonValue;
  I, K: Integer;
begin
  SetLength(Fixtures, Length(PortfolioFixtures));
  for I := 0 to High(Fixtures) do
  begin
    J := Json.JsonParse(PortfolioFixtures[I]);
    SetLength(Fixtures[I], Length(J.Items));
    for K := 0 to High(J.Items) do
      Fixtures[I][K] := ToFloats(J.Items[K]);
  end;
  for I := 0 to High(PortfolioCases) do
    try
      RunCase(PortfolioCases[I], PortfolioExpected[I]);
    except
      on X: Exception do
        TestKit.Check(False, Copy(PortfolioCases[I], 1, 120) + ': ' +
          X.ClassName + ': ' + X.Message);
    end;
end;

{ ---- By hand ---- }

function Floats(const Values: array of Double): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Values));
  for I := 0 to High(Values) do
    Result[I] := Values[I];
end;

function Whole(const Values: array of Integer): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Values));
  for I := 0 to High(Values) do
    Result[I] := Values[I];
end;

function Near(A, B: Double): Boolean;
begin
  Result := Abs(A - B) <= 1e-9 * Math.Max(1.0, Abs(B));
end;

{ Two assets over six bars }
function SmallMarket: TMarketData;
var
  Names: TStringArray = nil;
  Close: TPanel = nil;
begin
  SetLength(Names, 2);
  Names[0] := 'UP';
  Names[1] := 'DOWN';
  SetLength(Close, 2);
  Close[0] := Floats([10, 11, 12, 13, 14, 15]);
  Close[1] := Floats([50, 48, 46, 44, 42, 40]);
  Result := Portfolio.MarketData(Names, Close);
end;

procedure RunByHand;
var
  Market: TMarketData;
  Sim: TPortfolioSimulation;
  R: TPortfolioResult;
  Trips: TRoundTrips;
  Stats: TRoundTripStats;
  P: TPosition;
  I: Integer;
  Weights, Panel: TPanel;
  Names: TStringArray;
  Many: TDoubleArray;
begin
  Market := SmallMarket;
  Sim := TPortfolioSimulation.Create(Market, Portfolio.PortfolioOptions(
    1000, Portfolio.PerTrade(1), Portfolio.SpreadSlippage(0)));
  try
    TestKit.Check(not Sim.CanTrade(0), 'no price before the first bar');
    while Sim.NextBar do
      case Sim.Bar of
        0:
          begin
            TestKit.CheckInt(0, Sim.Order(0, 30), 'first order');
            TestKit.CheckInt(-1, Sim.Order(1, 0.5), 'half a share');
            TestKit.CheckInt(1, Sim.Order(1, -9.99995), 'nearly ten');
            TestKit.Check(Sim.HasOpenOrders(0), 'open order');
          end;
        1:
          begin
            { 30 at 11 and -10 at 48, a dollar for each }
            TestKit.Check(not Sim.HasOpenOrders(0), 'filled');
            TestKit.Check(Near(Sim.Cash, 1000 - 330 + 480 - 2), 'cash');
            TestKit.Check(Near(Sim.Value, 998), 'value');
            P := Sim.Positions[1];
            TestKit.Check(Near(P.CostBasis, 47.9), 'cost of a short one');
            Sim.OrderTarget(0, 10);
          end;
        2:
          begin
            { 20 sold at 12: 20 earned, less two commissions }
            TestKit.Check(Near(Sim.UnrealizedProfit, 10 * (12 - Sim.
              Positions[0].CostBasis) + 10 * 1.9), 'open profit');
            TestKit.Check(Near(Sim.RealizedProfit + Sim.UnrealizedProfit,
              Sim.Value - 1000), 'profits add up');
            I := Sim.Order(0, 5, 1);
            Sim.Order(0, 5, 2);
            Sim.Cancel(I);
            Sim.Cancel(I);
            TestKit.Check(Sim.Orders[I].Status = osCancelled, 'cancelled');
            TestKit.Check(Sim.HasOpenOrders(0), 'the other one is open');
          end;
      end;
    R := Sim.Outcome;
  finally
    Sim.Free;
  end;
  TestKit.CheckInt(3, Length(R.Fills), 'fills');
  Trips := PortfolioReport.RoundTrips(R, True);
  TestKit.CheckInt(3, Length(Trips), 'round trips');
  TestKit.Check(Near(Trips[0].Profit, 20) and Near(Trips[1].Profit, 40) and
    Near(Trips[2].Profit, 80), 'profits of round trips');
  TestKit.Check(not Trips[2].IsLong and (Trips[2].CloseBar = 5), 'short');
  TestKit.CheckInt(2, Length(PortfolioReport.TripsOfAsset(Trips, 0)),
    'round trips of an asset');
  TestKit.CheckInt(1, Length(PortfolioReport.TripsOfSector(Trips,
    Whole([4, 7]), 7)), 'round trips of a sector');
  Stats := PortfolioReport.RoundTripStats(Trips, tfShort);
  TestKit.Check((Stats.Count = 1) and Near(Stats.TotalProfit, 80) and
    Math.IsNan(Stats.ProfitFactor), 'statistics of the short trade');
  Stats := PortfolioReport.RoundTripStats(nil);
  TestKit.Check((Stats.Count = 0) and Math.IsNan(Stats.AvgProfit) and
    (Stats.ShortestDuration = 0), 'statistics of nothing');
  TestKit.CheckInt(0, Length(PortfolioReport.RoundTrips(
    Default(TPortfolioResult))), 'round trips of nothing');

  { a contract for 100 shares }
  Market.Multipliers := Floats([100, 1]);
  Weights := Factors.NewPanel(2, 6);
  Weights[0][0] := 1.0;
  R := Portfolio.SimulateWeights(Market, Weights,
    Portfolio.PortfolioOptions(5000));
  { 5 contracts wanted at 10, bought at 11 }
  TestKit.Check(Near(R.Holdings[0][5], 7500) and Near(R.Value[5], 7000),
    'contracts');
  TestKit.Check(Near(PortfolioReport.TradedValue(R)[1], 5500),
    'traded value of contracts');
  Panel := PortfolioReport.SectorExposure(R, Whole([-1, 0]), 1);
  TestKit.Check(Near(Panel[1][5], 7500) and Near(Panel[0][5], 0),
    'unknown sector');

  { samples: of equal returns each one is the same }
  Many := Floats([0.01, 0.01, 0.01]);
  Many := PortfolioReport.Bootstrap(Many, nil, pfCumulativeReturn, 5);
  TestKit.Check((Length(Many) = 5) and Near(Many[4], 0.030301),
    'samples of equal returns');
  Many := PortfolioReport.Bootstrap(Floats([0.1, -0.1, 0.02, 0.03]), nil,
    pfMaxDrawdown, 200, 7);
  TestKit.Check((Math.MinValue(Many) < -0.15) and
    (Math.MaxValue(Many) = 0), 'samples differ');

  { choices of assets }
  Names := nil;
  TestKit.CheckInt(0, Length(Factors.TopAssets(Floats([MathX.NaN]), 3)),
    'nothing to choose');
  TestKit.Check(Factors.HasAsset(Factors.TopAssets(Floats([5, 7, 6]), 1,
    Whole([0, 2])), 2), 'choice among allowed assets');
end;

procedure RunCalendar;
var
  Days: TDayArray;
  Flags: TDayFlags;
  First, Last: Integer;
begin
  TestKit.Check(not MarketCalendar.IsSession(EncodeDate(2024, 12, 25)),
    'Christmas');
  TestKit.CheckInt(20241226, DayNumber(MarketCalendar.SessionOnOrAfter(
    EncodeDate(2024, 12, 25))), 'after Christmas');
  TestKit.CheckInt(20241224, DayNumber(MarketCalendar.SessionOnOrBefore(
    EncodeDate(2024, 12, 25))), 'before Christmas');
  TestKit.CheckInt(20241223, DayNumber(MarketCalendar.SessionOffset(
    EncodeDate(2024, 12, 27), -3)), 'three sessions before');
  Days := MarketCalendar.SessionsInRange(EncodeDate(2024, 8, 28),
    EncodeDate(2024, 9, 10));
  { Wed 28, Thu, Fri, Tue 3 (after Labor Day) to Fri 6, Mon 9, Tue 10 }
  Flags := MarketCalendar.WeekStarts(Days);
  TestKit.Check(Flags[0] and not Flags[2] and Flags[3] and Flags[7],
    'starts of weeks');
  Flags := MarketCalendar.WeekEnds(Days);
  TestKit.Check(Flags[2] and Flags[6] and Flags[8] and not Flags[7],
    'ends of weeks');
  Flags := MarketCalendar.MonthStarts(Days);
  TestKit.Check(Flags[0] and Flags[3] and not Flags[7], 'starts of months');
  Flags := MarketCalendar.MonthEnds(Days);
  TestKit.Check(Flags[2] and Flags[8] and not Flags[3], 'ends of months');
  Days := MarketCalendar.SessionsInRange(EncodeDate(2008, 1, 1),
    EncodeDate(2008, 12, 31));
  TestKit.Check(PortfolioReport.FindBars(Days, cMarketPeriods[1], First,
    Last) and (DayNumber(Days[First]) = 20080801) and
    (DayNumber(Days[Last]) = 20081001), 'Lehman');
  TestKit.Check(not PortfolioReport.FindBars(Days, cMarketPeriods[0],
    First, Last), 'Dotcom');
end;

{ ---- Tables ---- }

procedure RunTables;
var
  Long, Wide, T: TTable;
  Names, Groups: TStringArray;
  Panel, Weights: TPanel;
  R: TPortfolioResult;
  Data: TFactorData;
  Found: TIntArray;
  Days: TDayArray;
  French: TFrenchTables;
  I: Integer;
begin
  Long := Tables.TableCreate;
  Tables.TableAddDateColumn(Long, 'date', TTableStringData.Create(
    '2024-01-03', '2024-01-02', '2024-01-02', '2024-01-03', '2024-01-04'));
  Tables.TableAddStringColumn(Long, 'symbol', TTableStringData.Create('B',
    'B', 'A', 'A', 'A'));
  Tables.TableAddColumn(Long, 'close', TTableColumnData.Create(21, 20, 10,
    11, 12));
  Panel := TablesPortfolio.PanelOf(Long, 'date', 'symbol', 'close', Wide,
    Names);
  TestKit.Check((Length(Names) = 2) and (Names[0] = 'A') and
    Near(Panel[0][2], 12) and Near(Panel[1][1], 21) and
    Math.IsNan(Panel[1][2]), 'panel from a long table');
  Panel := TablesPortfolio.PanelOf(Wide, nil);
  TestKit.CheckInt(2, Length(Panel), 'panel from a wide table');
  Days := TablesPortfolio.DaysOf(Wide, 'date');
  TestKit.CheckInt(20240104, DayNumber(Days[2]), 'days');
  T := Tables.TableCreate;
  Tables.TableAddStringColumn(T, 'symbol', TTableStringData.Create('B',
    'C', 'A'));
  Tables.TableAddStringColumn(T, 'sector', TTableStringData.Create('Energy',
    'Health', 'Tech'));
  SetLength(Names, 3);
  Names[2] := 'Z';
  Found := TablesPortfolio.GroupsOf(T, 'symbol', 'sector', Names, Groups);
  TestKit.Check((Found[0] = 0) and (Found[1] = 1) and (Found[2] = -1) and
    (Groups[1] = 'Energy'), 'sectors');
  SetLength(Names, 2);

  Weights := Factors.NewPanel(2, 3);
  Weights[0][0] := 0.5;
  Weights[1][0] := -0.5;
  R := Portfolio.SimulateWeights(Portfolio.MarketData(Names, Panel),
    Weights, Portfolio.PortfolioOptions(1000));
  T := TablesPortfolio.TablePortfolio(R, Wide, 'date');
  TestKit.Check((Tables.TableRowCount(T) = 3) and
    (Tables.TableCellText(T, 1, 'bar') = '2024-01-03') and
    Near(Tables.TableGet(T, 1, 'cash'), 1000 - 550 + 525), 'the account');
  T := TablesPortfolio.TableFills(R, Tables.TableCreate, '');
  { B has ended: it is bought back }
  TestKit.Check((Tables.TableRowCount(T) = 3) and
    Near(Tables.TableGet(T, 2, 'amount'), 25) and
    Tables.TableIsMissing(T, 2, 'order') and
    (Tables.TableGetString(T, 2, 'asset') = 'B'), 'fills');
  T := TablesPortfolio.TableOrders(R, Wide, 'date');
  TestKit.Check((Tables.TableGetString(T, 0, 'status') = 'filled') and
    Tables.TableIsMissing(T, 0, 'limit'), 'orders');
  T := TablesPortfolio.TableRoundTrips(R, PortfolioReport.RoundTrips(R,
    True), Wide, 'date');
  TestKit.Check((Tables.TableGetString(T, 1, 'side') = 'short') and
    (Tables.TableCellText(T, 0, 'close') = '2024-01-04') and
    Near(Tables.TableGet(T, 0, 'profit'), 50), 'round trips');
  T := TablesPortfolio.TableRoundTripStats(PortfolioReport.RoundTrips(R,
    True));
  TestKit.Check((Tables.TableRowCount(T) = 27) and
    Near(Tables.TableGet(T, 5, 'long'), 50), 'statistics');
  T := TablesPortfolio.TablePerformance(PortfolioReport.Performance(R),
    'all');
  TestKit.Check((Tables.TableRowCount(T) = 17) and
    Tables.TableIsMissing(T, 16, 'all'), 'performance');
  T := TablesPortfolio.TableTopPositions(R, tpShort, 5);
  TestKit.Check((Tables.TableRowCount(T) = 1) and
    (Tables.TableGetString(T, 0, 'asset') = 'B'), 'top positions');
  T := TablesPortfolio.TablePanel(R.Shares, Names, Wide, 'date');
  TestKit.Check(Near(Tables.TableGet(T, 1, 'B'), -25), 'shares');
  T := TablesPortfolio.TableMonthlyReturns(Floats([0.1, 0.1, 0.2]), Days);
  TestKit.Check((Tables.TableColumnCount(T) = 13) and
    Near(Tables.TableGet(T, 0, '1'), 0.452) and
    Tables.TableIsMissing(T, 0, '2'), 'returns by month');
  T := TablesPortfolio.TableSpans(PortfolioReport.ReturnsBySpan(
    Floats([0.1, 0.1, 0.2]), Days, rsWeek), rsWeek);
  TestKit.Check(Tables.TableGetInt(T, 0, 'week') = 1, 'returns by week');

  SetLength(Names, 16);
  for I := 0 to 15 do
    Names[I] := 'N' + IntToStr(I);
  Data := FactorAnalysis.CleanFactor(Fixtures[2], Fixtures[3], [1, 5]);
  T := TablesPortfolio.TableFactorData(Data, Names, Tables.TableCreate, '');
  TestKit.Check((Tables.TableColumnCount(T) = 6) and
    (Tables.TableGetString(T, 0, 'asset') = 'N0'), 'factor data');
  T := TablesPortfolio.TableInformation(FactorAnalysis.InformationSummary(
    FactorAnalysis.InformationCoefficient(Data)));
  TestKit.Check(Tables.TableGetInt(T, 1, 'period') = 5, 'information');
  T := TablesPortfolio.TablePeriods(FactorAnalysis.FactorReturns(Data),
    Tables.TableCreate, '');
  TestKit.CheckInt(3, Tables.TableColumnCount(T), 'periods');
  T := TablesPortfolio.TableQuantiles(FactorAnalysis.MeanReturnByQuantile(
    Data));
  TestKit.Check((Tables.TableRowCount(T) = 5) and
    (Tables.TableColumnCount(T) = 5), 'quantiles');

  French := FactorModels.ReadFamaFrench('Text'#10#10',A,B'#10 +
    '202401, 1.5, -99.99'#10'202402, 2, 3'#10#10' Annual '#10',A,B'#10 +
    '2024, 4, 5'#10#10'The end', True);
  TestKit.CheckInt(2, Length(French), 'tables of a file');
  T := TablesPortfolio.TableFrench(French[0]);
  TestKit.Check((Tables.TableCellText(T, 1, 'date') = '2024-02-01') and
    Tables.TableIsMissing(T, 0, 'B'), 'monthly factors');
  TestKit.Check((French[1].Title = 'Annual') and
    (French[1].Frequency = ffAnnual), 'annual factors');
end;

{ ---- Errors ---- }

procedure Raises(Action: TAction; Kind: ExceptClass; const What: string);
begin
  try
    Action();
    TestKit.Check(False, What + ' should raise');
  except
    on X: Exception do
      TestKit.Check(X is Kind, What + ' raised ' + X.ClassName);
  end;
end;

procedure WithMarket(const Market: TMarketData; Cash: Double);
begin
  TPortfolioSimulation.Create(Market, Portfolio.PortfolioOptions(Cash)).Free;
end;

procedure NoCash;
begin
  WithMarket(SmallMarket, 0);
end;

procedure PriceZero;
var
  M: TMarketData;
begin
  M := SmallMarket;
  M.Close[0][3] := 0;
  WithMarket(M, 1);
end;

procedure UnequalSeries;
var
  M: TMarketData;
begin
  M := SmallMarket;
  SetLength(M.Close[0], 3);
  WithMarket(M, 1);
end;

procedure UnknownAsset;
var
  A: TPortfolioAccount;
begin
  A := TPortfolioAccount.Create(SmallMarket.Assets,
    Portfolio.PortfolioOptions);
  try
    A.AssetNumber('SIDEWAYS');
  finally
    A.Free;
  end;
end;

procedure NoPriceYet;
var
  A: TPortfolioAccount;
begin
  A := TPortfolioAccount.Create(SmallMarket.Assets,
    Portfolio.PortfolioOptions);
  try
    A.OrderPercent(0, 0.1);
  finally
    A.Free;
  end;
end;

procedure OrderNaN;
var
  A: TPortfolioAccount;
begin
  A := TPortfolioAccount.Create(SmallMarket.Assets,
    Portfolio.PortfolioOptions);
  try
    A.Order(0, MathX.NaN);
  finally
    A.Free;
  end;
end;

procedure ClosedDay;
begin
  MarketCalendar.SessionClose(EncodeDate(2024, 12, 25));
end;

procedure TooMuchLoss;
var
  O: TCleanOptions;
begin
  O := FactorAnalysis.CleanOptions();
  O.MaxLoss := 0;
  FactorAnalysis.CleanFactor(Fixtures[2], Fixtures[3], [5], O);
end;

procedure TooManyComponents;
begin
  FactorModels.Pca(SmallMarket.Close, 3);
end;

procedure MissingReturn;
var
  P: TPanel;
begin
  P := SmallMarket.Close;
  P[1][1] := MathX.NaN;
  FactorModels.Pca(P);
end;

procedure FlatBenchmark;
begin
  FactorModels.FitBeta(Floats([1, 2]), Floats([3, 3]));
end;

procedure BadFrench;
begin
  FactorModels.ReadFamaFrench(',A,B'#10'2024, 1');
end;

procedure BadBars;
begin
  PortfolioReport.Performance(Runs[0], 5, 4000);
end;

procedure BootstrapTurnover;
begin
  PortfolioReport.Bootstrap(Floats([1]), nil, pfDailyTurnover);
end;

procedure RunErrors;
begin
  Raises(@NoCash, EPortfolioError, 'no cash');
  Raises(@PriceZero, EPortfolioError, 'a price of 0');
  Raises(@UnequalSeries, EFactorError, 'unequal series');
  Raises(@UnknownAsset, EPortfolioError, 'an unknown asset');
  Raises(@NoPriceYet, EPortfolioError, 'an asset without a price');
  Raises(@OrderNaN, EPortfolioError, 'an order for NaN shares');
  Raises(@ClosedDay, EMarketCalendarError, 'the close of a holiday');
  Raises(@TooMuchLoss, EFactorError, 'a loss above MaxLoss');
  Raises(@TooManyComponents, EFactorError, 'too many components');
  Raises(@MissingReturn, Exception, 'a missing return');
  Raises(@FlatBenchmark, EFactorError, 'a benchmark that does not vary');
  Raises(@BadFrench, EFactorError, 'a line that is too short');
  Raises(@BadBars, EPortfolioError, 'bars that do not exist');
  Raises(@BootstrapTurnover, EPortfolioError, 'samples of the turnover');
end;

begin
  RunGoldens;
  RunByHand;
  RunCalendar;
  RunTables;
  RunErrors;
  if TestKit.TestFinish > 0 then
    Halt(1);
end.
