program test_Indicators;

{ Console test runner for Indicators and TablesIndicators.
  The first part runs the cases of indicators_goldens.inc, recorded from
  TA-Lib, VectorBT and pandas by src/indicators_goldens.py. The second
  part checks errors, limits, that no indicator looks ahead, and the
  columns of TablesIndicators.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, PyTypes, TestKit, MathX, Json, Tables, Indicators,
  TablesIndicators;

{$I indicators_goldens.inc}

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
    if V.Items[I].Kind = jkNull then
      Result[I] := MathX.NaN
    else
      Result[I] := V.Items[I].NumberValue;
end;

{ Relative to the value, or to the largest one of the list for those that
  are small beside it }
function CloseLists(const Expected, Actual: TDoubleArray; Tol: Double;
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
    if not Math.IsNan(Expected[I]) then
      Largest := Math.Max(Largest, Abs(Expected[I]));
  for I := 0 to High(Expected) do
  begin
    Where := I;
    if Math.IsNan(Expected[I]) or Math.IsNan(Actual[I]) then
    begin
      if Math.IsNan(Expected[I]) <> Math.IsNan(Actual[I]) then
        Exit(False);
    end
    else if Math.IsInfinite(Actual[I]) or (Abs(Expected[I] - Actual[I]) >
      Tol * Math.Max(Abs(Expected[I]), 1e-2 * Largest)) then
      Exit(False);
  end;
  Result := True;
end;

function FromSignals(const S: TSignalArray): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 0 to High(S) do
    Result[I] := Ord(S[I]);
end;

procedure RunCase(const Spec, Expected: string);
var
  J, E: TJsonValue;
  Got: TLists;
  Op: string;
  B: TPriceBars;

  function Num(I: Integer): Double;
  begin
    Result := J.Items[I].NumberValue;
  end;

  function Whole(I: Integer): Integer;
  begin
    Result := Round(J.Items[I].NumberValue);
  end;

  procedure Put(const Values: TDoubleArray);
  begin
    SetLength(Got, Length(Got) + 1);
    Got[High(Got)] := Values;
  end;

  procedure RunMacd;
  var
    R: TMacdResult;
  begin
    R := Indicators.Macd(B.Close, Whole(2), Whole(3), Whole(4));
    Put(R.Macd);
    Put(R.Signal);
    Put(R.Hist);
  end;

  procedure RunBands;
  var
    R: TBandsResult;
  begin
    R := Indicators.Bollinger(B.Close, Whole(2), Num(3));
    Put(R.Upper);
    Put(R.Middle);
    Put(R.Lower);
  end;

  procedure RunStochastic;
  var
    R: TStochasticResult;
  begin
    R := Indicators.Stochastic(B.High, B.Low, B.Close, Whole(2), Whole(3),
      Whole(4));
    Put(R.K);
    Put(R.D);
  end;

  procedure RunSuperTrend;
  var
    R: TSuperTrendResult;
    Way: TDoubleArray = nil;
    I: Integer;
  begin
    R := Indicators.SuperTrend(B.High, B.Low, B.Close, Whole(2), Num(3));
    SetLength(Way, Length(R.Direction));
    for I := 0 to High(Way) do
      Way[I] := R.Direction[I];
    Put(R.Trend);
    Put(Way);
    Put(R.Long);
    Put(R.Short);
  end;

  procedure RunCross(const Fast, Slow: TDoubleArray);
  begin
    Put(FromSignals(Indicators.CrossedAbove(Fast, Slow)));
    Put(FromSignals(Indicators.CrossedBelow(Fast, Slow)));
  end;

var
  I, Where: Integer;
  Text: string;
begin
  J := Json.JsonParse(Spec);
  E := Json.JsonParse(Expected);
  Got := nil;
  Op := J.Items[0].StringValue;
  I := Whole(1);
  B := Default(TPriceBars);
  if (Op <> 'cross.raw') and (Op <> 'fshift') then
    B := Indicators.PriceBars(Fixtures[I], Fixtures[I + 1],
      Fixtures[I + 2], Fixtures[I + 3], Fixtures[I + 4]);
  case Op of
    'sma', 'vbt.ma': Put(Indicators.Sma(B.Close, Whole(2)));
    'ema': Put(Indicators.Ema(B.Close, Whole(2)));
    'wma': Put(Indicators.Wma(B.Close, Whole(2)));
    'vwap': Put(Indicators.Vwap(B.Close, B.Volume, Whole(2)));
    'mom': Put(Indicators.Momentum(B.Close, Whole(2)));
    'roc': Put(Indicators.Roc(B.Close, Whole(2)));
    'rsi': Put(Indicators.Rsi(B.Close, Whole(2)));
    'willr': Put(Indicators.WilliamsR(B.High, B.Low, B.Close, Whole(2)));
    'cci': Put(Indicators.Cci(B.High, B.Low, B.Close, Whole(2)));
    'plus_di': Put(Indicators.PlusDi(B.High, B.Low, B.Close, Whole(2)));
    'minus_di': Put(Indicators.MinusDi(B.High, B.Low, B.Close, Whole(2)));
    'adx': Put(Indicators.Adx(B.High, B.Low, B.Close, Whole(2)));
    'mfi': Put(Indicators.Mfi(B.High, B.Low, B.Close, B.Volume, Whole(2)));
    'atr': Put(Indicators.Atr(B.High, B.Low, B.Close, Whole(2)));
    'natr': Put(Indicators.Natr(B.High, B.Low, B.Close, Whole(2)));
    'max': Put(Indicators.Highest(B.Close, Whole(2)));
    'min': Put(Indicators.Lowest(B.Close, Whole(2)));
    'std': Put(Indicators.StdDev(B.Close, Whole(2)));
    'zscore': Put(Indicators.ZScore(B.Close, Whole(2)));
    'volatility': Put(Indicators.Volatility(B.Close, Whole(2)));
    'parkinson': Put(Indicators.Parkinson(B.High, B.Low, Whole(2)));
    'pct_change': Put(Indicators.SimpleReturns(B.Close, Whole(2)));
    'log_return': Put(Indicators.LogReturns(B.Close, Whole(2)));
    'forward': Put(Indicators.ForwardReturns(B.Close, Whole(2)));
    'standardize': Put(Indicators.Standardize(B.Close));
    'obv': Put(Indicators.Obv(B.Close, B.Volume));
    'trange': Put(Indicators.TrueRange(B.High, B.Low, B.Close));
    'medprice': Put(Indicators.MedianPrice(B.High, B.Low));
    'typprice': Put(Indicators.TypicalPrice(B.High, B.Low, B.Close));
    'macd': RunMacd;
    'bbands': RunBands;
    'stoch': RunStochastic;
    'supertrend': RunSuperTrend;
    'cross': RunCross(Indicators.Sma(B.Close, Whole(2)),
      Indicators.Sma(B.Close, Whole(3)));
    'cross.level':
      begin
        Put(FromSignals(Indicators.CrossedAbove(B.Close, Num(2))));
        Put(FromSignals(Indicators.CrossedBelow(B.Close, Num(2))));
      end;
    'cross.raw': RunCross(Fixtures[I], Fixtures[Whole(2)]);
    'fshift': Put(FromSignals(Indicators.ShiftSignals(
      Indicators.CrossedAbove(Fixtures[I], Fixtures[Whole(2)]),
      Whole(3))));
  else
    raise Exception.Create('unknown operation ' + Op);
  end;
  TestKit.CheckInt(Length(E.Items), Length(Got), Spec + ': lists');
  for I := 0 to Math.Min(High(E.Items), High(Got)) do
  begin
    Text := '';
    if not CloseLists(ToFloats(E.Items[I]), Got[I], 1e-9, Where) then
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
  SetLength(Fixtures, Length(IndicatorFixtures));
  for I := 0 to High(Fixtures) do
    Fixtures[I] := ToFloats(Json.JsonParse(IndicatorFixtures[I]));
  for I := 0 to High(IndicatorCases) do
    try
      RunCase(IndicatorCases[I], IndicatorExpected[I]);
    except
      on X: Exception do
        TestKit.Check(False, IndicatorCases[I] + ': ' + X.ClassName + ': ' +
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

procedure Raises(Action: TAction; const What: string);
begin
  try
    Action();
    TestKit.Check(False, What + ' should raise');
  except
    on X: EIndicatorError do
      TestKit.Check(X.Message <> '', What);
    on X: Exception do
      TestKit.Check(False, What + ' raised ' + X.ClassName);
  end;
end;

procedure PeriodZero;
begin
  Indicators.Sma(Floats([1, 2]), 0);
end;

procedure RsiPeriodOne;
begin
  Indicators.Rsi(Floats([1, 2]), 1);
end;

procedure GapInside;
begin
  Indicators.Ema(Floats([1, MathX.NaN, 2]), 2);
end;

procedure InfiniteValue;
begin
  Indicators.Ema(Floats([1, Math.Infinity]), 2);
end;

procedure UnequalLengths;
begin
  Indicators.Atr(Floats([1, 2]), Floats([1, 2]), Floats([1]), 2);
end;

procedure MacdOrder;
begin
  Indicators.Macd(Floats([1, 2]), 26, 12);
end;

procedure DdofTooLarge;
begin
  Indicators.StdDev(Floats([1, 2]), 1);
end;

procedure NegativeMultiplier;
begin
  Indicators.SuperTrend(Floats([1]), Floats([1]), Floats([1]), 2, -1);
end;

procedure ReturnOnZero;
begin
  Indicators.SimpleReturns(Floats([0, 1]));
end;

procedure LogOfZero;
begin
  Indicators.LogReturns(Floats([1, 0]));
end;

procedure ParkinsonOfZero;
begin
  Indicators.Parkinson(Floats([1]), Floats([0]), 1);
end;

procedure CrossLengths;
begin
  Indicators.CrossedAbove(Floats([1, 2]), Floats([1]));
end;

procedure SignalFromFuture;
begin
  Indicators.ShiftSignals(nil, -1);
end;

procedure SliceOutside;
begin
  Indicators.SliceBars(Indicators.PriceBars(nil, nil, nil, Floats([1, 2])),
    1, 2);
end;

procedure RunErrors;
begin
  Raises(@PeriodZero, 'a period of 0');
  Raises(@RsiPeriodOne, 'Rsi over one bar');
  Raises(@GapInside, 'a gap inside the series');
  Raises(@InfiniteValue, 'an infinite value');
  Raises(@UnequalLengths, 'series of different length');
  Raises(@MacdOrder, 'Macd with Fast above Slow');
  Raises(@DdofTooLarge, 'StdDev of one value');
  Raises(@NegativeMultiplier, 'a negative multiplier');
  Raises(@ReturnOnZero, 'a return on the price 0');
  Raises(@LogOfZero, 'the logarithm of 0');
  Raises(@ParkinsonOfZero, 'Parkinson of 0');
  Raises(@CrossLengths, 'crossing of different lengths');
  Raises(@SignalFromFuture, 'a signal shifted back');
  Raises(@SliceOutside, 'a slice outside of the bars');
end;

{ ---- Edges ---- }

procedure CheckFlat(const Values: TDoubleArray; First: Integer;
  Expected: Double; const What: string);
var
  I: Integer;
  Good: Boolean;
begin
  Good := True;
  for I := 0 to High(Values) do
    if I < First then
      Good := Good and Math.IsNan(Values[I])
    else
      Good := Good and not Math.IsNan(Values[I]) and (Values[I] = Expected);
  TestKit.Check(Good, What);
end;

procedure RunEdges;
var
  X: TDoubleArray = nil;
  None, Fast, Slow: TDoubleArray;
  S: TSignalArray;
  I, Count: Integer;
  B: TPriceBars;
  Flat: Double;     { a literal could be compared as a Single }
begin
  { no bars }
  None := nil;
  TestKit.CheckInt(0, Length(Indicators.Sma(None, 3)), 'Sma of nothing');
  TestKit.CheckInt(0, Length(Indicators.Rsi(None)), 'Rsi of nothing');
  TestKit.CheckInt(0, Length(Indicators.Macd(None).Hist),
    'Macd of nothing');
  TestKit.CheckInt(0, Length(Indicators.Adx(None, None, None)),
    'Adx of nothing');
  TestKit.CheckInt(0, Length(Indicators.Stochastic(None, None, None).K),
    'Stochastic of nothing');
  TestKit.CheckInt(0, Length(Indicators.SuperTrend(None, None, None).Trend),
    'SuperTrend of nothing');
  TestKit.CheckInt(0, Length(Indicators.Standardize(None)),
    'Standardize of nothing');
  TestKit.CheckInt(0, Length(Indicators.CrossedAbove(None, 1.0)),
    'crossing of nothing');
  CheckFlat(Indicators.Ema(Floats([MathX.NaN, MathX.NaN]), 1), 2, 0,
    'only missing values');

  { a price that moves and then stands still: exact means, no crossings }
  Flat := 0.1;
  SetLength(X, 200);
  for I := 0 to High(X) do
    if I < 40 then
      X[I] := 100.1 + Sin(I) * 7.3
    else
      X[I] := Flat;
  Fast := Indicators.Sma(X, 7);
  Slow := Indicators.Sma(X, 30);
  Count := 0;
  S := Indicators.CrossedAbove(Fast, Slow);
  for I := 70 to High(X) do
    Inc(Count, Ord(S[I]) + Ord(Fast[I] <> Flat) + Ord(Slow[I] <> Flat));
  TestKit.CheckInt(0, Count, 'averages of a flat price');
  TestKit.Check(Indicators.StdDev(X, 30)[199] = 0.0, 'flat deviation');
  TestKit.Check(Math.IsNan(Indicators.ZScore(X, 30)[199]), 'flat z-score');
  TestKit.Check(Indicators.Bollinger(X, 30).Upper[199] = Flat, 'flat bands');

  { a large value leaves nothing behind }
  X := Floats([1e16, 1, 1, 1, 2, 3]);
  TestKit.CheckNear(1.0, Indicators.Sma(X, 3)[3], 'after a large value');
  TestKit.CheckNear(2.0, Indicators.Sma(X, 3)[5], 'after a large value');

  { very small prices give the RSI of large ones }
  X := Floats([3, 4, 2, 5, 6, 4, 7]);
  Fast := Indicators.Rsi(X, 3);
  for I := 0 to High(X) do
    X[I] := X[I] * 1e-16;
  Slow := Indicators.Rsi(X, 3);
  for I := 3 to High(X) do
    TestKit.CheckNear(Fast[I], Slow[I], 'Rsi of small prices', 1e-9);

  { a signal needs a value on the other side first }
  S := Indicators.CrossedAbove(Floats([2, 1, 1, 2, 3, 2, 3]),
    Floats([1, 2, 1, 1, 2, 2, 2]));
  for I := 0 to High(S) do
    TestKit.CheckBool(I = 3, S[I], 'crossing after equal values');
  S := Indicators.HasValue(Floats([MathX.NaN, 0]));
  TestKit.Check(not S[0] and S[1], 'HasValue');

  B := Indicators.PriceBars(nil, Floats([1, 2, 3]), nil, Floats([4, 5, 6]));
  B := Indicators.SliceBars(B, 1, 2);
  TestKit.CheckInt(2, Length(B.High), 'slice');
  TestKit.CheckNear(6.0, B.Close[1], 'slice');
  TestKit.Check(B.Open = nil, 'slice of an unknown column');
end;

{ ---- Tables ---- }

{ The values of a series up to any bar must not depend on later bars. }
procedure CheckNoLookAhead(const Whole, Part: TTable);
var
  Name: string;
  I, Different: Integer;
begin
  for Name in Tables.TableColumnNames(Part) do
  begin
    Different := 0;
    for I := 0 to Tables.TableRowCount(Part) - 1 do
      if Tables.TableIsMissing(Whole, I, Name) or
        Tables.TableIsMissing(Part, I, Name) then
        Inc(Different, Ord(Tables.TableIsMissing(Whole, I, Name) <>
          Tables.TableIsMissing(Part, I, Name)))
      else if Tables.TableGet(Whole, I, Name) <>
        Tables.TableGet(Part, I, Name) then
        Inc(Different);
    TestKit.CheckInt(0, Different, Name + ' looks ahead');
  end;
end;

procedure AddAll(var T: TTable; const Keys: array of string);
var
  Kind: TIndicatorKind;
begin
  for Kind in TIndicatorKind do
    TablesIndicators.TableAddIndicator(T, 'i' + IntToStr(Ord(Kind)), Kind,
      5, Keys);
  TablesIndicators.TableAddMacd(T, 'm_', Keys, 3, 6, 4);
  TablesIndicators.TableAddBollinger(T, 'b_', Keys, 5);
  TablesIndicators.TableAddStochastic(T, 's_', Keys, 5);
  TablesIndicators.TableAddSuperTrend(T, 't_', Keys, 5, 2.0);
end;

procedure RunTables;
var
  T, Both, Part: TTable;
  B: TPriceBars;
  Symbols: TTableStringData = nil;
  Columns: TPriceColumns;
  Rows: array of Integer = nil;
  I: Integer;
  Raised: Boolean;
begin
  { fixtures 0 to 4 are the first price series }
  T := Tables.TableCreate;
  Tables.TableAddColumn(T, 'open', TTableColumnData(Fixtures[0]));
  Tables.TableAddColumn(T, 'high', TTableColumnData(Fixtures[1]));
  Tables.TableAddColumn(T, 'low', TTableColumnData(Fixtures[2]));
  Tables.TableAddColumn(T, 'close', TTableColumnData(Fixtures[3]));
  Tables.TableAddColumn(T, 'volume', TTableColumnData(Fixtures[4]));
  Part := Tables.TableHead(T, 70);
  Both := T;
  AddAll(T, []);
  AddAll(Part, []);
  CheckNoLookAhead(T, Part);

  B := TablesIndicators.TableBars(T);
  TestKit.CheckNear(Fixtures[4][3], B.Volume[3], 'bars of a table');
  TestKit.CheckNear(Indicators.Rsi(B.Close, 5)[50],
    Tables.TableGet(T, 50, 'i' + IntToStr(Ord(ikRsi))), 'Rsi column');
  TestKit.CheckNear(Indicators.Mfi(B.High, B.Low, B.Close, B.Volume, 5)[50],
    Tables.TableGet(T, 50, 'i' + IntToStr(Ord(ikMfi))), 'Mfi column');
  TestKit.CheckNear(Indicators.Macd(B.Close, 3, 6, 4).Signal[50],
    Tables.TableGet(T, 50, 'm_signal'), 'Macd column');
  TestKit.CheckNear(Indicators.Bollinger(B.Close, 5).Lower[50],
    Tables.TableGet(T, 50, 'b_lower'), 'Bollinger column');
  TestKit.CheckNear(Indicators.Stochastic(B.High, B.Low, B.Close, 5).D[50],
    Tables.TableGet(T, 50, 's_d'), 'Stochastic column');
  TestKit.CheckNear(Indicators.SuperTrend(B.High, B.Low, B.Close, 5,
    2.0).Direction[50], Tables.TableGet(T, 50, 't_direction'),
    'SuperTrend column');

  { two series whose rows alternate }
  Tables.TableAddColumnScalar(Both, 'other', 0.0);
  SetLength(Rows, 140);
  SetLength(Symbols, 140);
  for I := 0 to 139 do
  begin
    { B is the series that starts with bar 70 of A }
    Rows[I] := I div 2 + 70 * (I mod 2);
    Symbols[I] := Chr(Ord('A') + I mod 2);
  end;
  Both := Tables.TableTakeRows(Both, Rows);
  Tables.TableAddStringColumn(Both, 'symbol', Symbols);
  AddAll(Both, ['symbol']);
  SetLength(Rows, 70);
  for I := 0 to 69 do
    Rows[I] := 2 * I;
  CheckNoLookAhead(Tables.TableTakeRows(Both, Rows), Part);
  TestKit.Check(Tables.TableIsMissing(Both, 7, 'i0'),
    'the second series starts anew');
  TestKit.CheckNear(Tables.TableGet(T, 90, 'i0'),
    Tables.TableGet(Both, 41, 'i0'), 'average of the second series');

  { another price, and a column that is not there }
  Columns := TablesIndicators.PriceColumns('open');
  TablesIndicators.TableAddIndicator(T, 'o', ikSma, 5, [], Columns);
  TestKit.CheckNear(Indicators.Sma(Fixtures[0], 5)[9],
    Tables.TableGet(T, 9, 'o'), 'average of another column');
  Tables.TableDropColumns(T, ['volume', 'low']);
  for I := 0 to 3 do
  begin
    Raised := False;
    try
      case I of
        0: TablesIndicators.TableAddIndicator(T, 'x', ikMfi, 5, []);
        1: TablesIndicators.TableAddIndicator(T, 'x', ikObv, 5, []);
        2: TablesIndicators.TableAddStochastic(T, 'x', []);
        3: TablesIndicators.TableAddSuperTrend(T, 'x', []);
      end;
    except
      on ETableError do
        Raised := True;
    end;
    TestKit.Check(Raised, 'a column that is not there');
  end;
  TestKit.Check(TablesIndicators.TableBars(T).Low = nil, 'no such column');
end;

begin
  RunGoldens;
  RunErrors;
  RunEdges;
  RunTables;
  if TestKit.TestFinish > 0 then
    Halt(1);
end.
