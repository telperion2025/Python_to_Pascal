program test_Backtest;

{ Console test runner for Backtest, RiskMetrics and TablesBacktest.
  The first part runs the cases of backtest_goldens.inc, recorded from
  VectorBT, Empyrical, Pyfolio and SciPy by src/backtest_goldens.py. The
  second part checks errors, limits, what differs from VectorBT, the
  strategies and the tables, some of it against numbers worked out by hand.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, PyTypes, TestKit, MathX, Json, Tables, Indicators,
  RiskMetrics, Backtest, TablesBacktest;

{$I backtest_goldens.inc}

type
  TLists = array of TDoubleArray;
  TAction = procedure;

var
  Fixtures: TLists;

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
      jkString: Result[I] := Math.Infinity;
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

function ToSignals(const X: TDoubleArray): TSignalArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(X));
  for I := 0 to High(X) do
    Result[I] := X[I] > 0.0;
end;

procedure RunCase(const Spec, Expected: string);
var
  J, E: TJsonValue;
  Got: TLists;
  Op: string;

  function Num(I: Integer): Double;
  begin
    Result := J.Items[I].NumberValue;
  end;

  function Whole(I: Integer): Integer;
  begin
    Result := Round(J.Items[I].NumberValue);
  end;

  function Fix(I: Integer): TDoubleArray;
  begin
    Result := Fixtures[Whole(I)];
  end;

  procedure Put(const Values: TDoubleArray);
  begin
    SetLength(Got, Length(Got) + 1);
    Got[High(Got)] := Values;
  end;

  procedure PutOne(Value: Double);
  var
    A: TDoubleArray = nil;
  begin
    SetLength(A, 1);
    A[0] := Value;
    Put(A);
  end;

  { Lists for the fields of orders and trades, filled row by row }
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

  function DirectionOf(const Name: string): TBacktestDirection;
  begin
    case Name of
      'longonly': Result := bdLong;
      'shortonly': Result := bdShort;
    else
      Result := bdBoth;
    end;
  end;

  procedure RunSignals;
  var
    O: TBacktestOptions;
    R: TBacktestResult;
    S: TBacktestStats;
    Fill: TDoubleArray;
    I, First: Integer;
    T: TTrade;
  begin
    O := Backtest.BacktestOptions(Num(6),
      DirectionOf(J.Items[5].StringValue));
    O.FixedFees := Num(7);
    O.Slippage := Num(8);
    O.Size := Num(9);
    Fill := nil;
    if Whole(4) >= 0 then
      Fill := Fix(4);
    R := Backtest.BacktestSignals(Fix(1), ToSignals(Fix(2)),
      ToSignals(Fix(3)), O, Fill);
    Put(R.Value);
    Put(R.Cash);
    Put(R.Shares);
    Put(R.Returns);
    First := NewLists(4, Length(R.Orders));
    for I := 0 to High(R.Orders) do
      PutRow(First, I, [R.Orders[I].Bar, R.Orders[I].Size,
        R.Orders[I].Price, R.Orders[I].Fees]);
    First := NewLists(11, Length(R.Trades));
    for I := 0 to High(R.Trades) do
    begin
      T := R.Trades[I];
      PutRow(First, I, [Ord(T.IsShort), Ord(T.IsOpen), T.Size, T.EntryBar,
        T.ExitBar, T.EntryPrice, T.ExitPrice, T.EntryFees, T.ExitFees,
        T.Profit, T.Return]);
    end;
    S := Backtest.BacktestStats(R);
    PutOne(S.TotalReturn);
    PutOne(S.WinRate);
    PutOne(S.ProfitFactor);
    PutOne(S.Expectancy);
    PutOne(S.Exposure);
  end;

  procedure RunHold;
  var
    R: TBacktestResult;
  begin
    R := Backtest.BacktestHold(Fix(1), Backtest.BacktestOptions(Num(2)));
    Put(R.Value);
    PutOne(Backtest.BacktestStats(R).TotalReturn);
  end;

  procedure RunWalk;
  var
    Bars: TPriceBars;
    Splits: TWalkSplits;
    Grid: TParamGrid;
    Steps: TWalkSteps;
    O: TBacktestOptions;
    I, First: Integer;
  begin
    Bars := Indicators.PriceBars(nil, nil, nil, Fix(1));
    Splits := Backtest.RollingSplits(Length(Bars.Close), Whole(2), Whole(3),
      Whole(4));
    Grid := Backtest.ParamPairs(Whole(5), Whole(6));
    O := Backtest.BacktestOptions(0, DirectionOf(J.Items[7].StringValue));
    Steps := Backtest.WalkForward(Bars, @Backtest.MaCrossover, Grid, Splits,
      O);
    First := NewLists(8, Length(Steps));
    for I := 0 to High(Steps) do
      PutRow(First, I, [Splits[I].TrainFirst, Splits[I].TrainLast,
        Splits[I].TestFirst, Splits[I].TestLast, Steps[I].Params[0],
        Steps[I].Params[1], Steps[I].TrainScore, Steps[I].TestScore]);
    Put(Backtest.Optimize(Indicators.SliceBars(Bars, Splits[0].TrainFirst,
      Splits[0].TrainLast), @Backtest.MaCrossover, Grid, O).Scores);
  end;

  procedure RunTop;
  var
    Found: TDrawdownArray;
    I, First: Integer;
  begin
    Found := RiskMetrics.TopDrawdowns(Fix(1), Whole(2));
    First := NewLists(3, Length(Found));
    for I := 0 to High(Found) do
      PutRow(First, I, [Found[I].Peak, Found[I].Valley, Found[I].Recovery]);
  end;

  procedure RunRatios(const R: TDoubleArray; Years: Double);
  begin
    PutOne(RiskMetrics.TotalReturn(R));
    PutOne(RiskMetrics.AnnualReturn(R, Years));
    PutOne(RiskMetrics.AnnualVolatility(R, Years));
    PutOne(RiskMetrics.DownsideRisk(R, 0.0001, Years));
    PutOne(RiskMetrics.SharpeRatio(R, 0.0001, Years));
    PutOne(RiskMetrics.SortinoRatio(R, 0.0001, Years));
    PutOne(RiskMetrics.CalmarRatio(R, Years));
    PutOne(RiskMetrics.OmegaRatio(R, 0.0001, 0.02, Years));
    PutOne(RiskMetrics.OmegaRatio(R, 0, 0, 1));
    PutOne(RiskMetrics.MaxDrawdown(R));
  end;

  procedure RunTails(const R: TDoubleArray);
  begin
    PutOne(RiskMetrics.ValueAtRisk(R));
    PutOne(RiskMetrics.ValueAtRisk(R, 0.2));
    PutOne(RiskMetrics.ConditionalValueAtRisk(R));
    PutOne(RiskMetrics.ConditionalValueAtRisk(R, 0.2));
    PutOne(RiskMetrics.TailRatio(R));
    PutOne(RiskMetrics.ReturnSkew(R));
    PutOne(RiskMetrics.ReturnKurtosis(R));
    PutOne(RiskMetrics.Stability(R));
  end;

  procedure RunMissing(const R: TDoubleArray);
  begin
    PutOne(RiskMetrics.SharpeRatio(R));
    PutOne(RiskMetrics.SortinoRatio(R));
    PutOne(RiskMetrics.AnnualVolatility(R));
    PutOne(RiskMetrics.MaxDrawdown(R));
    PutOne(RiskMetrics.ValueAtRisk(R));
    PutOne(RiskMetrics.ConditionalValueAtRisk(R));
    PutOne(RiskMetrics.AnnualReturn(R));
  end;

var
  I, Where: Integer;
  Text: string;
  Floor: Double;
begin
  J := Json.JsonParse(Spec);
  E := Json.JsonParse(Expected);
  Got := nil;
  Floor := 1e-15;
  Op := J.Items[0].StringValue;
  case Op of
    'signals':
      begin
        { VectorBT takes cash and shares below 1e-9 for 0 }
        Floor := 1e-11;
        RunSignals;
      end;
    'hold': RunHold;
    'walk': RunWalk;
    'cum': Put(RiskMetrics.CumReturns(Fix(1), Num(2)));
    'drawdown': Put(RiskMetrics.DrawdownSeries(Fix(1)));
    'ratios': RunRatios(Fix(1), Num(2));
    'tails': RunTails(Fix(1));
    'missing': RunMissing(Fix(1));
    'rolling':
      begin
        Put(RiskMetrics.RollingVolatility(Fix(1), Whole(2)));
        Put(RiskMetrics.RollingSharpe(Fix(1), Whole(2)));
      end;
    'top': RunTop;
    'benchmark':
      begin
        PutOne(RiskMetrics.Beta(Fix(1), Fix(2)));
        PutOne(RiskMetrics.Alpha(Fix(1), Fix(2), 0.0001));
        PutOne(RiskMetrics.ExcessSharpe(Fix(1), Fix(2)));
      end;
  else
    raise Exception.Create('unknown operation ' + Op);
  end;
  TestKit.CheckInt(Length(E.Items), Length(Got), Spec + ': lists');
  for I := 0 to Math.Min(High(E.Items), High(Got)) do
  begin
    Text := '';
    if not CloseLists(ToFloats(E.Items[I]), Got[I], 1e-9, Floor, Where) then
    begin
      Text := Format('%s: list %d, value %d', [Spec, I, Where]);
      if Where >= 0 then
        Text := Text + ': expected ' + Json.JsonDump(E.Items[I].Items[Where])
          + ', got ' + FloatToStr(Got[I][Where]);
    end;
    TestKit.Check(Text = '', Text);
  end;
end;

procedure RunGoldens;
var
  I: Integer;
begin
  SetLength(Fixtures, Length(BacktestFixtures));
  for I := 0 to High(Fixtures) do
    Fixtures[I] := ToFloats(Json.JsonParse(BacktestFixtures[I]));
  for I := 0 to High(BacktestCases) do
    try
      RunCase(BacktestCases[I], BacktestExpected[I]);
    except
      on X: Exception do
        TestKit.Check(False, BacktestCases[I] + ': ' + X.ClassName + ': ' +
          X.Message);
    end;
end;

{ ---- Errors ---- }

function Floats(const Values: array of Double): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Values));
  for I := 0 to High(Values) do
    Result[I] := Values[I];
end;

function Marks(const Values: array of Integer; Count: Integer):
  TSignalArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to High(Values) do
    Result[Values[I]] := True;
end;

function CloseBars(const Close: TDoubleArray): TPriceBars;
begin
  Result := Indicators.PriceBars(nil, nil, nil, Close);
end;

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

procedure MissingPrice;
begin
  Backtest.BacktestHold(Floats([1, MathX.NaN]), Backtest.BacktestOptions);
end;

procedure PriceZero;
begin
  Backtest.BacktestHold(Floats([1, 0]), Backtest.BacktestOptions);
end;

procedure SignalLengths;
begin
  Backtest.BacktestSignals(Floats([1, 2]), Marks([], 2), Marks([], 1),
    Backtest.BacktestOptions);
end;

procedure FillLengths;
begin
  Backtest.BacktestSignals(Floats([1, 2]), Marks([], 2), Marks([], 2),
    Backtest.BacktestOptions, Floats([1]));
end;

procedure NegativeFees;
begin
  Backtest.BacktestHold(Floats([1]), Backtest.BacktestOptions(-0.1));
end;

procedure NoCash;
begin
  Backtest.BacktestHold(Floats([1]), Backtest.BacktestOptions(0, bdLong, 0));
end;

procedure ParamCount;
begin
  Backtest.BacktestStrategy(CloseBars(Floats([1, 2])),
    @Backtest.MaCrossover, Floats([1]), Backtest.BacktestOptions);
end;

procedure EmptyGrid;
begin
  Backtest.Optimize(CloseBars(Floats([1, 2])), @Backtest.MaCrossover, nil,
    Backtest.BacktestOptions);
end;

procedure TooManySplits;
begin
  Backtest.RollingSplits(10, 3, 9, 2);
end;

procedure TestTooLong;
begin
  Backtest.RollingSplits(10, 1, 5, 5);
end;

procedure StepZero;
begin
  Backtest.ParamPairs(1, 5, 0);
end;

procedure InfiniteReturn;
begin
  RiskMetrics.SharpeRatio(Floats([0.1, Math.Infinity]));
end;

procedure BenchmarkLength;
begin
  RiskMetrics.Beta(Floats([0.1, 0.2]), Floats([0.1]));
end;

procedure BadCutoff;
begin
  RiskMetrics.ValueAtRisk(Floats([0.1]), 5);
end;

procedure BadWindow;
begin
  RiskMetrics.RollingSharpe(Floats([0.1]), 1);
end;

procedure RunErrors;
begin
  Raises(@MissingPrice, EBacktestError, 'a missing price');
  Raises(@PriceZero, EBacktestError, 'the price 0');
  Raises(@SignalLengths, EBacktestError, 'signals of another length');
  Raises(@FillLengths, EBacktestError, 'filling prices of another length');
  Raises(@NegativeFees, EBacktestError, 'negative fees');
  Raises(@NoCash, EBacktestError, 'no cash');
  Raises(@ParamCount, EBacktestError, 'a parameter too few');
  Raises(@EmptyGrid, EBacktestError, 'an empty grid');
  Raises(@TooManySplits, EBacktestError, 'too many splits');
  Raises(@TestTooLong, EBacktestError, 'nothing to train on');
  Raises(@StepZero, EBacktestError, 'a step of 0');
  Raises(@InfiniteReturn, ERiskError, 'an infinite return');
  Raises(@BenchmarkLength, ERiskError, 'a benchmark of another length');
  Raises(@BadCutoff, ERiskError, 'a cutoff above 1');
  Raises(@BadWindow, ERiskError, 'a window of 1');
end;

{ ---- Simulation by hand ---- }

procedure RunByHand;
var
  O: TBacktestOptions;
  R: TBacktestResult;
  S: TBacktestStats;
begin
  { 100 buy 10 shares at 10; sold at 12 they leave 120, which buy 15 at 8;
    those are worth 135 at the end }
  O := Backtest.BacktestOptions;
  R := Backtest.BacktestSignals(Floats([10, 11, 12, 8, 9]), Marks([0, 3], 5),
    Marks([2], 5), O);
  TestKit.CheckNear(120.0, R.Value[3], 'value of the cash');
  TestKit.CheckNear(135.0, R.Value[4], 'value at the end');
  TestKit.CheckNear(15.0, R.Shares[4], 'shares');
  TestKit.CheckInt(2, Length(R.Trades), 'trades');
  TestKit.CheckNear(0.2, R.Trades[0].Return, 'return of a trade');
  TestKit.Check(R.Trades[1].IsOpen, 'the last trade is open');
  S := Backtest.BacktestStats(R);
  TestKit.CheckNear(0.35, S.TotalReturn, 'total return');
  TestKit.CheckNear(-0.1, S.HoldReturn, 'return of holding');
  TestKit.CheckNear(1.0, S.WinRate, 'win rate');
  TestKit.Check(Math.IsInfinite(S.ProfitFactor), 'no trade with a loss');
  TestKit.CheckNear(0.8, S.Exposure, 'exposure');

  { 10 shares sold at 10 with 1 percent cost 1; bought back at 5: 0.5 }
  O := Backtest.BacktestOptions(0.01, bdShort, 1000);
  O.Size := 10;
  R := Backtest.BacktestSignals(Floats([10, 5]), Marks([0], 2),
    Marks([1], 2), O);
  TestKit.CheckNear(999.0, R.Value[0], 'value after a short sale');
  TestKit.CheckNear(1048.5, R.Value[1], 'gain of a short sale');
  TestKit.CheckNear(1.5, Backtest.BacktestStats(R).FeesPaid, 'fees');

  { sold short at 10, the price goes to 25: all the money is lost }
  O := Backtest.BacktestOptions(0, bdBoth);
  R := Backtest.BacktestSignals(Floats([10, 15, 25, 5, 5]), Marks([3], 5),
    Marks([0], 5), O);
  TestKit.Check(R.Ruined, 'ruined');
  TestKit.CheckNear(50.0, R.Value[1], 'before the ruin');
  TestKit.CheckNear(-50.0, R.Value[4], 'after the ruin');
  TestKit.CheckNear(-2.0, R.Returns[2], 'return of the ruin');
  TestKit.CheckNear(0.0, R.Returns[4], 'no return after it');
  TestKit.CheckInt(1, Length(R.Trades), 'no trade after it');
  TestKit.CheckInt(1, Length(R.Orders), 'no order after it');
  TestKit.Check(not R.Trades[0].IsOpen, 'the trade is closed');
  TestKit.CheckNear(-1.5, Backtest.BacktestStats(R).TotalReturn,
    'total return of the ruin');
  TestKit.Check(Math.IsNan(Backtest.BacktestStats(R).AnnualReturn),
    'no growth rate of the ruin');

  { a short position of a given size is limited by the cash }
  O := Backtest.BacktestOptions(0, bdShort);
  O.Size := 50;
  R := Backtest.BacktestSignals(Floats([10, 10]), Marks([0], 2),
    Marks([], 2), O);
  TestKit.CheckNear(-10.0, R.Shares[0], 'a limited short position');

  { fees above the cash: no order }
  O := Backtest.BacktestOptions;
  O.FixedFees := 200;
  R := Backtest.BacktestHold(Floats([10, 10]), O);
  TestKit.CheckInt(0, Length(R.Orders), 'no cash for the fees');
  TestKit.CheckNear(100.0, R.Value[1], 'the cash stays');

  { a signal shifted by a bar and filled at the open }
  R := Backtest.BacktestSignals(Floats([10, 12, 14]),
    Indicators.ShiftSignals(Marks([0], 3)), Marks([], 3),
    Backtest.BacktestOptions, Floats([9, 10, 13]));
  TestKit.CheckInt(1, R.Orders[0].Bar, 'the bar after the signal');
  TestKit.CheckNear(140.0, R.Value[2], 'filled at the open');
  TestKit.CheckNear(120.0, R.Value[1], 'valued at the close');

  { nothing at all }
  R := Backtest.BacktestHold(nil, Backtest.BacktestOptions);
  S := Backtest.BacktestStats(R);
  TestKit.Check(Math.IsNan(S.TotalReturn) and Math.IsNan(S.Sharpe) and
    Math.IsNan(S.WinRate) and Math.IsNan(S.MaxDrawdown), 'no bars');
  R := Backtest.BacktestSignals(Floats([1, 2]), Marks([], 2), Marks([], 2),
    Backtest.BacktestOptions);
  S := Backtest.BacktestStats(R);
  TestKit.CheckNear(0.0, S.TotalReturn, 'no trade');
  TestKit.Check(Math.IsNan(S.Sharpe) and Math.IsNan(S.ProfitFactor),
    'no ratio without a trade');
end;

procedure RunRiskEdges;
var
  None: TDoubleArray;
begin
  None := nil;
  TestKit.Check(Math.IsNan(RiskMetrics.TotalReturn(None)), 'TotalReturn');
  TestKit.Check(Math.IsNan(RiskMetrics.AnnualReturn(None)), 'AnnualReturn');
  TestKit.Check(Math.IsNan(RiskMetrics.SharpeRatio(None)), 'SharpeRatio');
  TestKit.Check(Math.IsNan(RiskMetrics.SortinoRatio(None)), 'SortinoRatio');
  TestKit.Check(Math.IsNan(RiskMetrics.CalmarRatio(None)), 'CalmarRatio');
  TestKit.Check(Math.IsNan(RiskMetrics.OmegaRatio(None)), 'OmegaRatio');
  TestKit.Check(Math.IsNan(RiskMetrics.TailRatio(None)), 'TailRatio');
  TestKit.Check(Math.IsNan(RiskMetrics.ValueAtRisk(None)), 'ValueAtRisk');
  TestKit.Check(Math.IsNan(RiskMetrics.ConditionalValueAtRisk(None)),
    'ConditionalValueAtRisk');
  TestKit.Check(Math.IsNan(RiskMetrics.ReturnSkew(None)), 'ReturnSkew');
  TestKit.Check(Math.IsNan(RiskMetrics.ReturnKurtosis(None)),
    'ReturnKurtosis');
  TestKit.Check(Math.IsNan(RiskMetrics.Stability(None)), 'Stability');
  TestKit.Check(Math.IsNan(RiskMetrics.Beta(None, None)), 'Beta');
  TestKit.Check(Math.IsNan(RiskMetrics.Alpha(None, None)), 'Alpha');
  TestKit.CheckInt(0, Length(RiskMetrics.TopDrawdowns(None)),
    'TopDrawdowns');
  TestKit.CheckInt(0, Length(RiskMetrics.RollingSharpe(None, 5)),
    'RollingSharpe');
  TestKit.Check(Math.IsNan(RiskMetrics.SharpeRatio(Floats([0.1]))),
    'the Sharpe ratio of one return');
  TestKit.CheckNear(-1.0, RiskMetrics.AnnualReturn(Floats([0.1, -1])),
    'everything lost');
  TestKit.Check(Math.IsNan(RiskMetrics.Stability(Floats([0.1, -1]))),
    'no line through a loss of everything');
  TestKit.Check(Math.IsNan(RiskMetrics.Beta(Floats([0.1, 0.2]),
    Floats([0.1, 0.1]))), 'a benchmark that does not move');
  TestKit.CheckNear(2.0, RiskMetrics.Beta(Floats([0.2, MathX.NaN, 0.4, 9]),
    Floats([0.1, 5, 0.2, MathX.NaN])), 'missing pairs');
  { the first return is part of the fall }
  TestKit.CheckNear(-0.2, RiskMetrics.TopDrawdowns(Floats([-0.2, 0.5]),
    1)[0].Depth, 'depth of a drawdown');
end;

{ ---- Strategies ---- }

{ Never enters }
procedure Idle(const Bars: TPriceBars; const Params: TDoubleArray;
  out Entries, Exits: TSignalArray);
begin
  Entries := nil;
  Exits := nil;
  if Params <> nil then
    SetLength(Entries, Length(Bars.Close));
  SetLength(Exits, Length(Bars.Close));
end;

procedure RunStrategies;
var
  Close: TDoubleArray;
  High1: TDoubleArray = nil;
  Low1: TDoubleArray = nil;
  Bars: TPriceBars;
  Entries, Exits: TSignalArray;
  Way: TIntArray;
  Rsi: TDoubleArray;
  Grid: TParamGrid;
  Best: TOptimizeResult;
  Steps: TWalkSteps;
  Metric: TBacktestMetric;
  I, Wrong, Ins, Outs: Integer;
begin
  Close := Fixtures[0];
  SetLength(High1, Length(Close));
  SetLength(Low1, Length(Close));
  for I := 0 to High(Close) do
  begin
    High1[I] := Close[I] * 1.01;
    Low1[I] := Close[I] * 0.99;
  end;
  Bars := Indicators.PriceBars(Close, High1, Low1, Close);

  { the trend of a bar is acted on at the next one }
  Backtest.SuperTrendSignals(Bars, Floats([5, 1]), Entries, Exits);
  Way := Indicators.SuperTrend(High1, Low1, Close, 5, 1).Direction;
  Wrong := 0;
  Ins := 0;
  Outs := 0;
  for I := 0 to High(Close) do
  begin
    Inc(Ins, Ord(Entries[I]));
    Inc(Outs, Ord(Exits[I]));
    if I > 5 then
      Inc(Wrong, Ord(Entries[I] <> (Way[I - 1] > 0)) +
        Ord(Exits[I] <> (Way[I - 1] < 0)))
    else
      Inc(Wrong, Ord(Entries[I]) + Ord(Exits[I]));
  end;
  TestKit.CheckInt(0, Wrong, 'signals of the SuperTrend');
  TestKit.Check((Ins > 0) and (Outs > 0), 'the SuperTrend turns');

  Backtest.RsiReversal(Bars, Floats([5, 30, 70]), Entries, Exits);
  Rsi := Indicators.Rsi(Close, 5);
  Ins := 0;
  for I := 1 to High(Close) do
    if Entries[I] then
    begin
      Inc(Ins);
      TestKit.Check((Rsi[I] > 30) and (Rsi[I - 1] <= 30), 'RSI rises');
    end
    else if Exits[I] then
      TestKit.Check((Rsi[I] < 70) and (Rsi[I - 1] >= 70), 'RSI falls');
  TestKit.Check(Ins > 0, 'the RSI enters');

  Grid := Backtest.ParamPairs(10, 20, 5);
  TestKit.CheckInt(3, Length(Grid), 'pairs');
  TestKit.CheckNear(20.0, Grid[2][1], 'the last pair');
  Grid := Backtest.ParamProduct([2, 3], [5, 7, 9]);
  TestKit.CheckInt(6, Length(Grid), 'products');
  TestKit.CheckNear(9.0, Grid[2][1], 'a product');
  for Metric in TBacktestMetric do
  begin
    Best := Backtest.Optimize(Bars, @Backtest.MaCrossover, Grid,
      Backtest.BacktestOptions, Metric);
    TestKit.CheckInt(6, Length(Best.Scores), 'scores');
    Wrong := 0;
    for I := 0 to High(Best.Scores) do
      if not Math.IsNan(Best.Scores[I]) then
        Inc(Wrong, Ord(Best.Scores[I] > Best.Scores[Best.Best]));
    TestKit.CheckInt(0, Wrong, 'the best score');
  end;
  TestKit.CheckNear(Best.Scores[Best.Best], Backtest.BacktestStats(
    Backtest.BacktestStrategy(Bars, @Backtest.MaCrossover, Grid[Best.Best],
    Backtest.BacktestOptions)).TotalReturn, 'the score by return', 1e-9);

  { a strategy that never trades has no best parameters }
  Best := Backtest.Optimize(Bars, @Idle, Grid, Backtest.BacktestOptions);
  TestKit.CheckInt(-1, Best.Best, 'no best parameters');
  Steps := Backtest.WalkForward(Bars, @Idle, Grid,
    Backtest.RollingSplits(Length(Close), 2, 40, 10),
    Backtest.BacktestOptions);
  TestKit.Check((Steps[1].Params = nil) and Math.IsNan(Steps[1].TestScore),
    'no step without a score');
end;

{ ---- Tables ---- }

procedure RunTables;
var
  Prices, T: TTable;
  Dates: TTableStringData;
  Close: TTableColumnData;
  R: TBacktestResult;
  Steps: TWalkSteps;
  Raised: Boolean;
begin
  Close := TTableColumnData.Create(10, 11, 12, 8, 9);
  Dates := TTableStringData.Create('2024-01-01', '2024-01-02', '2024-01-03',
    '2024-01-04', '2024-01-05');
  Prices := Tables.TableCreate;
  Tables.TableAddDateColumn(Prices, 'date', Dates);
  Tables.TableAddColumn(Prices, 'close', Close);
  R := Backtest.BacktestSignals(TDoubleArray(Close), Marks([0, 3], 5),
    Marks([2], 5), Backtest.BacktestOptions(0.01));

  T := TablesBacktest.TableTrades(R, Prices, 'date');
  TestKit.CheckInt(2, Tables.TableRowCount(T), 'trades of the table');
  TestKit.CheckStr('2024-01-03', Copy(Tables.TableCellText(T, 0, 'exit'), 1,
    10), 'date of an exit');
  TestKit.CheckStr('long', Tables.TableGetString(T, 1, 'side'), 'side');
  TestKit.Check(Tables.TableGetBool(T, 1, 'open'), 'open');
  TestKit.CheckNear(R.Trades[0].Profit, Tables.TableGet(T, 0, 'profit'),
    'profit');
  T := TablesBacktest.TableTrades(R);
  TestKit.CheckInt64(3, Tables.TableGetInt(T, 1, 'entry'), 'bar');

  T := Prices;
  TablesBacktest.TableAddBacktest(T, 'bt_', R);
  TestKit.CheckNear(R.Value[4], Tables.TableGet(T, 4, 'bt_value'), 'value');
  TestKit.CheckNear(RiskMetrics.MaxDrawdown(R.Returns),
    Tables.TableColumnMin(T, 'bt_drawdown'), 'drawdown');

  T := TablesBacktest.TableStats(Backtest.BacktestStats(R), 'run');
  TestKit.CheckNear(R.Value[4] / 100 - 1, Tables.TableGet(T,
    Tables.TableFindRow(T, 'measure', 'total_return'), 'run'),
    'total return');
  TestKit.CheckNear(1.0, Tables.TableGet(T, Tables.TableFindRow(T,
    'measure', 'open_trades'), 'run'), 'open trades');

  T := TablesBacktest.TableDrawdowns(Floats([0.1, -0.1, 0.5, -0.2, 0.1]),
    Prices, 'date');
  TestKit.CheckInt(2, Tables.TableRowCount(T), 'drawdowns');
  TestKit.Check(Tables.TableIsMissing(T, 0, 'recovery'), 'no recovery');
  TestKit.CheckStr('2024-01-03', Copy(Tables.TableCellText(T, 1,
    'recovery'), 1, 10), 'recovery');
  TestKit.CheckInt(1, Tables.TableRowCount(TablesBacktest.TableDrawdowns(
    Floats([0.1, -0.1, 0.5, -0.2, 0.1]), 1)), 'the deepest one');

  Steps := Backtest.WalkForward(CloseBars(TDoubleArray(Close)),
    @Backtest.MaCrossover, Backtest.ParamPairs(1, 2),
    Backtest.RollingSplits(5, 2, 4, 2), Backtest.BacktestOptions);
  T := TablesBacktest.TableWalkForward(Steps, ['fast', 'slow'], Prices,
    'date');
  TestKit.CheckStr('2024-01-04', Copy(Tables.TableCellText(T, 1,
    'test_start'), 1, 10), 'start of a test');
  TestKit.CheckStr('test_score', Tables.TableColumnName(T, 7), 'columns');
  T := TablesBacktest.TableWalkForward(Steps, ['fast', 'slow']);
  TestKit.CheckInt64(1, Tables.TableGetInt(T, 1, 'train_start'), 'bars');

  Raised := False;
  try
    TablesBacktest.TableTrades(R, Prices, 'close');
  except
    on EBacktestError do
      Raised := True;
  end;
  TestKit.Check(Raised, 'a column without dates');
  Raised := False;
  try
    T := Tables.TableHead(Prices, 3);
    TablesBacktest.TableAddBacktest(T, '', R);
  except
    on EBacktestError do
      Raised := True;
  end;
  TestKit.Check(Raised, 'a table of another length');
end;

begin
  RunGoldens;
  RunErrors;
  RunByHand;
  RunRiskEdges;
  RunStrategies;
  RunTables;
  if TestKit.TestFinish > 0 then
    Halt(1);
end.
