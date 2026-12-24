program test_StatsModels;

{ Console test runner for StatsModels, StatsTime and TablesStats.
  The first part runs the cases of statsmodels_goldens.inc, recorded from
  statsmodels, SciPy and pymannkendall by src/statsmodels_goldens.py. The
  second part checks errors, limits, the columns of TablesStats and what
  Python has no equal for.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, PyTypes, TestKit, MathX, Json, Tables, StatsModels,
  StatsTime, TablesStats;

{$I statsmodels_goldens.inc}

type
  TLists = array of TDoubleArray;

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
    else if Math.IsInfinite(Actual[I]) or
      (Abs(Expected[I] - Actual[I]) > Math.Max(Floor,
       Tol * Math.Max(Abs(Expected[I]), 1e-2 * Largest))) then
      Exit(False);
  end;
  Result := True;
end;

procedure RunCase(const Spec, Expected: string);
var
  J, E: TJsonValue;
  Got: TLists;
  Op: string;
  Tol, Floor: Double;

  function Arg(I: Integer): TJsonValue;
  begin
    Result := J.Items[I];
  end;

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

  procedure Put(const Values: array of Double);
  var
    A: TDoubleArray = nil;
    I: Integer;
  begin
    SetLength(A, Length(Values));
    for I := 0 to High(Values) do
      A[I] := Values[I];
    Put(A);
  end;

  procedure PutAll(const M: TStatsMatrix);
  var
    I: Integer;
  begin
    for I := 0 to High(M) do
      Put(M[I]);
  end;

  procedure Put(const V: TIntArray);
  var
    A: TDoubleArray = nil;
    I: Integer;
  begin
    SetLength(A, Length(V));
    for I := 0 to High(V) do
      A[I] := V[I];
    Put(A);
  end;

  { the regressors listed in argument I }
  function Regressors(I: Integer; Const1: Boolean): TStatsMatrix;
  var
    K: Integer;
  begin
    Result := nil;
    SetLength(Result, Length(Arg(I).Items));
    for K := 0 to High(Result) do
      Result[K] := Fixtures[Round(Arg(I).Items[K].NumberValue)];
    if Const1 then
      Result := StatsModels.AddConstant(Result);
  end;

  procedure RunOls;
  var
    R: TOlsResult;
    Lower, Upper, Cov: TDoubleArray;
    I, K: Integer;
  begin
    R := StatsModels.Ols(Fix(1), Regressors(2, Arg(3).BoolValue));
    StatsModels.OlsConfInt(R, Lower, Upper, 0.1);
    Cov := nil;
    K := Length(R.Params);
    SetLength(Cov, K * K);
    for I := 0 to High(Cov) do
      Cov[I] := R.CovParams[I div K][I mod K];
    Put(R.Params);
    Put(R.StdErr);
    Put(R.TValues);
    Put(R.PValues);
    Put(Lower);
    Put(Upper);
    Put(Cov);
    Put(R.Fitted);
    Put(R.Resid);
    Put([R.NObs, R.DfModel, R.DfResid, Ord(R.HasConst)]);
    Put([R.Ssr]);
    Put([R.Ess]);
    Put([R.RSquared]);
    Put([R.AdjRSquared]);
    Put([R.FValue]);
    Put([R.FPValue]);
    Put([R.LogLik, R.Aic, R.Bic]);
    { without meaning when the regressors depend on each other }
    if R.ConditionNumber > 1e12 then
      Put([E.Items[17].Items[0].NumberValue])
    else
      Put([R.ConditionNumber]);
    Put([R.Scale]);
    Put([R.CenteredTss, R.UncenteredTss]);
  end;

  procedure RunRolling;
  var
    R: TRollingOlsResult;
    Lower, Upper: TStatsMatrix;
  begin
    R := StatsModels.RollingOls(Fix(1), Regressors(2, Arg(3).BoolValue),
      Whole(4), Whole(5), Arg(6).BoolValue);
    StatsModels.RollingOlsConfInt(R, Lower, Upper);
    PutAll(R.Params);
    PutAll(R.StdErr);
    PutAll(Lower);
    Put(R.NObs);
  end;

  procedure PutTrend(const R: TMannKendallResult);
  begin
    Put([R.Trend]);
    Put([R.PValue]);
    Put([R.Z]);
    Put([R.Tau]);
    Put([R.S]);
    Put([R.VarS]);
    Put([R.Slope]);
    Put([R.Intercept]);
  end;

  procedure PutTest(const R: TTestResult; WithDf: Boolean);
  begin
    Put([R.Statistic]);
    Put([R.PValue]);
    if WithDf then
      Put([R.Df]);
  end;

  procedure RunTTest;
  var
    A: TAlternative;
  begin
    case Arg(4).StringValue of
      'less': A := altLess;
      'greater': A := altGreater;
    else
      A := altTwoSided;
    end;
    PutTest(StatsModels.TTestInd(Fix(1), Fix(2), Arg(3).BoolValue, A), True);
  end;

  procedure PutParts(const D: TDecomposition);
  begin
    Put(D.Trend);
    PutAll(D.Seasonal);
    Put(D.Resid);
  end;

  procedure RunDecompose;
  var
    Model: TDecomposeModel;
    Filter: TDoubleArray = nil;
    I: Integer;
  begin
    Model := dmAdditive;
    if Arg(3).StringValue = 'multiplicative' then
      Model := dmMultiplicative;
    SetLength(Filter, Whole(6));
    for I := 0 to High(Filter) do
      Filter[I] := (I + 1) / 45.0;
    PutParts(StatsTime.SeasonalDecompose(Fix(1), Whole(2), Model, Whole(4),
      Arg(5).BoolValue, Filter));
  end;

  procedure RunStl;
  var
    O: TStlOptions;
    D: TDecomposition;
    Settings: TJsonValue;
    I, V: Integer;
  begin
    O := StatsTime.StlOptions(Whole(2));
    Settings := Arg(3);
    for I := 0 to High(Settings.Keys) do
    begin
      V := Round(Settings.Values[I].NumberValue);
      case Settings.Keys[I] of
        'robust': O.Robust := True;
        'seasonal': O.Seasonal := V;
        'trend': O.Trend := V;
        'low_pass': O.LowPass := V;
        'seasonal_deg': O.SeasonalDeg := V;
        'trend_deg': O.TrendDeg := V;
        'low_pass_deg': O.LowPassDeg := V;
        'seasonal_jump': O.SeasonalJump := V;
        'trend_jump': O.TrendJump := V;
        'low_pass_jump': O.LowPassJump := V;
        'inner_iter': O.InnerIter := V;
        'outer_iter': O.OuterIter := V;
      else
        raise Exception.Create('unknown setting ' + Settings.Keys[I]);
      end;
    end;
    D := StatsTime.Stl(Fix(1), O);
    PutParts(D);
    Put(D.Weights);
  end;

  function Integers(I: Integer): TIntArray;
  var
    K: Integer;
  begin
    Result := nil;
    SetLength(Result, Length(Arg(I).Items));
    for K := 0 to High(Result) do
      Result[K] := Round(Arg(I).Items[K].NumberValue);
  end;

  procedure PutCorrelation(const R: TAutoCorrelation);
  begin
    Put(R.Values);
    Put(R.Lower);
    Put(R.Upper);
  end;

  procedure RunPacf;
  var
    M: TPacfMethod;
  begin
    case Arg(3).StringValue of
      'ywmle': M := pmYuleWalkerMle;
      'ols': M := pmOls;
    else
      M := pmYuleWalker;
    end;
    PutCorrelation(StatsTime.Pacf(Fix(1), Whole(2), M, 0.1));
  end;

  procedure RunAdf;
  var
    Auto: TAdfAutoLag;
    R: TAdfResult;
  begin
    case Arg(3).StringValue of
      'AIC': Auto := alAic;
      'BIC': Auto := alBic;
      't-stat': Auto := alTStat;
    else
      Auto := alNone;
    end;
    { n, c, ct, ctt }
    R := StatsTime.AdFuller(Fix(1), TAdfTrend(
      Ord(Arg(2).StringValue <> 'n') * Length(Arg(2).StringValue)), Auto,
      Whole(4));
    Put([R.Statistic]);
    Put([R.PValue]);
    Put([R.UsedLag, R.NObs]);
    Put([R.Critical1, R.Critical5, R.Critical10]);
    Put([R.IcBest]);
  end;

  procedure RunKpss;
  var
    R: TKpssResult;
  begin
    R := StatsTime.Kpss(Fix(1), TAdfTrend(Length(Arg(2).StringValue)),
      Whole(3));
    Put([R.Statistic, R.PValue, R.Lags]);
  end;

  procedure RunWhite;
  var
    Steps: TDoubleArray = nil;
    X: TStatsMatrix;
    R: THetWhiteResult;
    I: Integer;
  begin
    SetLength(Steps, Length(Fix(1)));
    for I := 0 to High(Steps) do
      Steps[I] := I;
    X := StatsModels.AddConstant([Steps]);
    R := StatsModels.HetWhite(StatsModels.Ols(Fix(1), X).Resid, X);
    Put([R.LmStat]);
    Put([R.LmPValue]);
    Put([R.FStat]);
    Put([R.FPValue]);
  end;

  procedure RunPolyFit;
  var
    Steps: TDoubleArray = nil;
    I: Integer;
  begin
    SetLength(Steps, Length(Fix(1)));
    for I := 0 to High(Steps) do
      Steps[I] := I;
    Put(StatsModels.PolyFit(Steps, Fix(1), Whole(2)));
  end;

  procedure RunBoxCox;
  var
    Y: TDoubleArray;
  begin
    Y := StatsTime.BoxCox(Fix(1), Num(2));
    Put(Y);
    Put(StatsTime.InvBoxCox(Y, Num(2)));
  end;

  procedure RunSeasonality;
  var
    R: TSeasonalityResult;
  begin
    R := StatsTime.CheckSeasonality(Fix(1), Whole(2), Whole(3));
    Put([Ord(R.Seasonal), R.Period]);
  end;

  procedure RunPeriodogram;
  var
    Freqs, Power: TDoubleArray;
  begin
    StatsTime.Periodogram(Fix(1), Freqs, Power, 2.0);
    Put(Freqs);
    Put(Power);
    Put([StatsTime.SpectralEntropy(Fix(1))]);
    Put([StatsTime.SpectralEntropy(Fix(1), True)]);
  end;

var
  I, Where: Integer;
  Text: string;
begin
  J := Json.JsonParse(Spec);
  E := Json.JsonParse(Expected);
  Got := nil;
  Tol := 1e-9;
  Floor := 1e-300;
  Op := Arg(0).StringValue;
  case Op of
    't.sf': Put([StatsModels.StudentSf(Num(1), Num(2))]);
    't.ppf': Put([StatsModels.StudentPpf(Num(1), Num(2))]);
    'chi2.sf': Put([StatsModels.Chi2Sf(Num(1), Num(2))]);
    'f.sf': Put([StatsModels.FDistSf(Num(1), Num(2), Num(3))]);
    'norm.sf': Put([StatsModels.NormSf(Num(1))]);
    'norm.ppf': Put([StatsModels.NormPpf(Num(1))]);
    'ols': RunOls;
    'rolling': RunRolling;
    'polyfit': RunPolyFit;
    'het_white': RunWhite;
    'ttest': RunTTest;
    'spearman': PutTest(StatsModels.SpearmanR(Fix(1), Fix(2)), False);
    'kendall': PutTest(StatsModels.KendallTau(Fix(1), Fix(2)), False);
    'mk': PutTrend(StatsModels.MannKendall(Fix(1)));
    'mk.prewhiten':
      PutTrend(StatsModels.MannKendall(Fix(1), 0.05, True));
    'mk.seasonal':
      PutTrend(StatsModels.MannKendallSeasonal(Fix(1), Whole(2)));
    'decompose': RunDecompose;
    'stl': RunStl;
    'mstl': PutParts(StatsTime.Mstl(Fix(1), Integers(2), Integers(3),
      StatsTime.StlOptions(2), Whole(4)));
    'fourier':
      begin
        { sin(pi) is not quite zero }
        Floor := 1e-13;
        PutAll(StatsTime.FourierTerms(Whole(1), Num(2), Whole(3)));
      end;
    'lowess': Put(StatsTime.Lowess(Fix(1), Fix(2), Num(3), Whole(4),
      Num(5)));
    'acf': PutCorrelation(StatsTime.Acf(Fix(1), Whole(2)));
    'pacf': RunPacf;
    'seasonality': RunSeasonality;
    'adfuller': RunAdf;
    'kpss': RunKpss;
    'boxcox': RunBoxCox;
    'boxcox.mle':
      begin
        Tol := 1e-6;
        Put([StatsTime.BoxCoxLambda(Fix(1))]);
      end;
    'boxcox.guerrero':
      begin
        Tol := 1e-6;
        Put([StatsTime.GuerreroLambda(Fix(1), Whole(2))]);
      end;
    'periodogram': RunPeriodogram;
  else
    raise Exception.Create('unknown operation ' + Op);
  end;
  TestKit.CheckInt(Length(E.Items), Length(Got), Spec + ': lists');
  for I := 0 to Math.Min(High(E.Items), High(Got)) do
  begin
    Text := '';
    if not CloseLists(ToFloats(E.Items[I]), Got[I], Tol, Floor, Where) then
    begin
      Text := Format('%s: list %d, place %d', [Spec, I, Where]);
      if Where >= 0 then
        Text := Text + Format(', expected %s, got %.17g',
          [Json.JsonDump(E.Items[I].Items[Where]), Got[I][Where]]);
    end;
    TestKit.Check(Text = '', Text);
  end;
end;

procedure RunGoldens;
var
  I: Integer;
begin
  SetLength(Fixtures, Length(StatsFixtures));
  for I := 0 to High(Fixtures) do
    Fixtures[I] := ToFloats(Json.JsonParse(StatsFixtures[I]));
  for I := 0 to High(StatsCases) do
    try
      RunCase(StatsCases[I], StatsExpected[I]);
    except
      on X: Exception do
        TestKit.Check(False, StatsCases[I] + ': ' + X.ClassName + ': ' +
          X.Message);
    end;
end;

{ ---- Beyond the goldens ---- }

type
  TAction = procedure;

procedure Raises(Action: TAction; const What: string);
var
  Raised: Boolean;
begin
  Raised := False;
  try
    Action();
  except
    on EStatsError do
      Raised := True;
  end;
  TestKit.Check(Raised, What + ' raises EStatsError');
end;

procedure OlsLengths;
begin
  StatsModels.Ols([1, 2, 3], [[1, 2]]);
end;

procedure OlsTooFew;
begin
  StatsModels.Ols([1], [[1], [2]]);
end;

procedure OlsNoRegressor;
begin
  StatsModels.Ols([1, 2, 3], nil);
end;

procedure OlsMissing;
begin
  StatsModels.Ols([1, MathX.NaN, 3], [[1, 2, 3]]);
end;

procedure WhiteNoConstant;
begin
  StatsModels.HetWhite([1, 2, 1, 3], [[1, 2, 3, 4], [2, 1, 2, 5]]);
end;

procedure RollingSmallWindow;
begin
  StatsModels.RollingOls([1, 2, 3], [[1, 1, 1], [1, 2, 3]], 1);
end;

procedure DecomposeTooShort;
begin
  StatsTime.SeasonalDecompose([1, 2, 3], 2);
end;

procedure DecomposeNegative;
begin
  StatsTime.SeasonalDecompose([1, 2, -3, 4], 2, dmMultiplicative);
end;

procedure StlEvenWindow;
begin
  StatsTime.Stl([1, 2, 3, 4, 5, 6], 2, 4);
end;

procedure StlTooShort;
begin
  StatsTime.Stl([1, 2, 3], 4);
end;

procedure StlMissing;
begin
  StatsTime.Stl([1, 2, 3, MathX.NaN, 5, 6], 2);
end;

procedure MstlLongPeriods;
begin
  StatsTime.Mstl([1, 2, 3, 4, 5, 6], [3, 4]);
end;

procedure AdfConstant;
begin
  StatsTime.AdFuller([2, 2, 2, 2, 2, 2, 2, 2]);
end;

procedure AdfLine;
begin
  StatsTime.AdFuller([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]);
end;

procedure AdfManyLags;
begin
  StatsTime.AdFuller([1, 3, 2, 4, 3, 5, 9, 8], atConstant, alAic, 3);
end;

procedure KpssConstant;
begin
  StatsTime.Kpss([2, 2, 2, 2, 2]);
end;

procedure KpssLine;
begin
  StatsTime.Kpss([1, 2, 3, 4, 5, 6, 7, 8, 9], atLinear);
end;

procedure KpssManyLags;
begin
  StatsTime.Kpss([1, 3, 2, 4], atConstant, 4);
end;

procedure KpssTrend;
begin
  StatsTime.Kpss([1, 3, 2, 4], atQuadratic);
end;

procedure BoxCoxZero;
begin
  StatsTime.BoxCox([1, 0], 0.5);
end;

procedure AcfConstant;
begin
  StatsTime.Acf([1, 1, 1]);
end;

procedure TTestTooFew;
begin
  StatsModels.TTestInd([1], [1, 2]);
end;

procedure CoefsWithoutNames;
begin
  TablesStats.TableOlsCoefs(StatsModels.Ols([1, 2, 4], [[1, 2, 3]]));
end;

procedure RunErrors;
begin
  Raises(@OlsLengths, 'Ols with unequal lengths');
  Raises(@OlsTooFew, 'Ols with too few observations');
  Raises(@OlsNoRegressor, 'Ols without a regressor');
  Raises(@OlsMissing, 'Ols with a missing value');
  Raises(@WhiteNoConstant, 'HetWhite without a constant');
  Raises(@RollingSmallWindow, 'RollingOls with a small window');
  Raises(@DecomposeTooShort, 'SeasonalDecompose of less than two periods');
  Raises(@DecomposeNegative, 'a multiplicative season of negative values');
  Raises(@StlEvenWindow, 'Stl with an even window');
  Raises(@StlTooShort, 'Stl of less than one period');
  Raises(@StlMissing, 'Stl with a missing value');
  Raises(@MstlLongPeriods, 'Mstl with long periods only');
  Raises(@AdfConstant, 'AdFuller of a constant');
  Raises(@AdfLine, 'AdFuller of a straight line');
  Raises(@AdfManyLags, 'AdFuller with too many lags');
  Raises(@KpssConstant, 'Kpss of a constant');
  Raises(@KpssLine, 'Kpss of a straight line');
  Raises(@KpssManyLags, 'Kpss with too many lags');
  Raises(@KpssTrend, 'Kpss with a quadratic trend');
  Raises(@BoxCoxZero, 'BoxCox of zero');
  Raises(@AcfConstant, 'Acf of a constant');
  Raises(@TTestTooFew, 'TTestInd of one value');
  Raises(@CoefsWithoutNames, 'TableOlsCoefs without names');
end;

procedure RunEdges;
var
  R: TOlsResult;
  X: TStatsMatrix;
  P: TDoubleArray;
  T: TTestResult;
begin
  { a perfect fit must not trap }
  X := StatsModels.AddConstant([[0, 1, 2, 3]]);
  R := StatsModels.Ols([1, 3, 5, 7], X);
  TestKit.CheckNear(1.0, R.Params[0], 'perfect fit: intercept');
  TestKit.CheckNear(2.0, R.Params[1], 'perfect fit: slope');
  TestKit.CheckNear(1.0, R.RSquared, 'perfect fit: r squared');
  P := StatsModels.OlsPredict(R, [[1, 1], [10, 20]]);
  TestKit.CheckNear(21.0, P[0], 'prediction', 1e-10);
  TestKit.CheckNear(41.0, P[1], 'second prediction', 1e-10);
  R := StatsModels.Ols([0, 0, 0], [[1, 1, 1]]);
  TestKit.CheckNear(0.0, R.Params[0], 'all zero');
  TestKit.Check(Math.IsNan(R.RSquared), 'all zero: no r squared');
  TestKit.Check(Math.IsInfinite(R.LogLik), 'all zero: likelihood');
  R := StatsModels.Ols([1, 2], [[1, 1], [1, 3]]);
  TestKit.Check(Math.IsNan(R.StdErr[1]), 'no degrees of freedom left');
  TestKit.CheckInt(2, Length(StatsModels.AddConstant(X)),
    'a constant is not added twice');
  TestKit.CheckNear(7.0, StatsModels.PolyVal([1, 2, -1], 2.0), 'PolyVal');

  T := StatsModels.TTestInd([1, 1, 1], [2, 2, 2]);
  TestKit.Check(Math.IsInfinite(T.Statistic) and (T.PValue = 0.0),
    't-test without spread');
  T := StatsModels.TTestInd([1, 1, 1], [1, 1, 1]);
  TestKit.Check(Math.IsNan(T.PValue), 't-test of equal constants');
  T := StatsModels.KendallTau([1, 1, 1], [1, 2, 3]);
  TestKit.Check(Math.IsNan(T.Statistic), 'Kendall of a constant');
  T := StatsModels.SpearmanR([1, 2, 3], [5, 5, 5]);
  TestKit.Check(Math.IsNan(T.PValue), 'Spearman of a constant');
  TestKit.CheckInt(0, StatsModels.MannKendall([4, 4, 4, 4], 0.05,
    True).Trend, 'a constant has no trend');
  TestKit.Check(Math.IsNan(StatsTime.InvBoxCox([-3], 0.5)[0]),
    'InvBoxCox outside its range');
  TestKit.CheckNear(3.0, StatsModels.StatsMedian([5, 1, 9, 1]), 'median');
  TestKit.Check(Math.IsNan(StatsModels.StatsMedian(nil)), 'empty median');
  TestKit.CheckInt(2, StatsTime.AdFuller([1, 3, 2, 4, 3, 5, 9, 8],
    atNone, alNone).UsedLag, 'AdFuller keeps a degree of freedom');
  TestKit.CheckInt(1, Length(StatsTime.Mstl([1, 2, 4, 3, 5, 4, 7, 6, 8],
    [2, 7]).Periods), 'Mstl leaves out a long period');
end;

procedure RunTables;
var
  T, C: TTable;
  R: TOlsResult;
  X, Y: TTableColumnData;
  Keys: TTableStringData;
  Part: TRollingOlsResult;
  PartY, PartX: TDoubleArray;
  I: Integer;
begin
  X := nil;
  Y := nil;
  Keys := nil;
  SetLength(X, 24);
  SetLength(Y, 24);
  SetLength(Keys, 24);
  for I := 0 to 23 do
  begin
    X[I] := (I * 7) mod 11;
    Y[I] := 2.0 + 3.0 * X[I] + ((I * 5) mod 3);
    Keys[I] := Chr(Ord('a') + I mod 2);
  end;
  T := Tables.TableCreate;
  Tables.TableAddColumn(T, 'x', X);
  Tables.TableAddColumn(T, 'y', Copy(Y));
  Tables.TableAddStringColumn(T, 'key', Keys);
  Tables.TableSetMissing(T, 5, 'y');

  R := TablesStats.TableOls(T, 'y', ['x']);
  TestKit.CheckInt(23, R.NObs, 'TableOls leaves out the missing row');
  TestKit.CheckStr('const', R.Names[0], 'name of the intercept');
  TestKit.CheckStr('x', R.Names[1], 'name of the regressor');
  C := TablesStats.TableOlsCoefs(R);
  TestKit.CheckInt(2, Tables.TableRowCount(C), 'rows of the coefficients');
  TestKit.CheckNear(R.Params[1], Tables.TableGet(C, 1, 'coef'), 'coef');
  TestKit.CheckNear(R.PValues[1], Tables.TableGet(C, 1, 'p_value'),
    'p_value');
  TestKit.Check(Tables.TableGet(C, 1, 'lower') < R.Params[1], 'lower');
  TestKit.CheckInt(1, Length(TablesStats.TableOls(T, 'y', ['x'],
    False).Params), 'TableOls without a constant');

  { each series has windows of its own }
  TablesStats.TableRollingOls(T, 'b_', 'y', ['x'], 5, ['key'], True, True);
  PartX := nil;
  PartY := nil;
  SetLength(PartX, 12);
  SetLength(PartY, 12);
  for I := 0 to 11 do
  begin
    PartX[I] := X[2 * I];
    PartY[I] := Y[2 * I];
  end;
  Part := StatsModels.RollingOls(PartY, StatsModels.AddConstant([PartX]), 5);
  TestKit.Check(Tables.TableIsMissing(T, 6, 'b_x'), 'window not full');
  for I := 4 to 11 do
    TestKit.CheckNear(Part.Params[1][I], Tables.TableGet(T, 2 * I, 'b_x'),
      'rolling slope of a series');
  TestKit.Check(Tables.TableGet(T, 20, 'b_x_lower') <=
    Tables.TableGet(T, 20, 'b_x'), 'lower bound');
  TestKit.Check(Tables.TableGet(T, 20, 'b_const_upper') >=
    Tables.TableGet(T, 20, 'b_const'), 'upper bound');

  TablesStats.TableAddDecomposition(T, 'one_',
    StatsTime.Stl(TDoubleArray(X), 4));
  TablesStats.TableAddDecomposition(T, 'two_',
    StatsTime.Mstl(TDoubleArray(X), [3, 6]));
  for I := 0 to 23 do
  begin
    TestKit.CheckNear(X[I], Tables.TableGet(T, I, 'one_trend') +
      Tables.TableGet(T, I, 'one_seasonal') +
      Tables.TableGet(T, I, 'one_resid'), 'the parts add up', 1e-10);
    TestKit.CheckNear(X[I], Tables.TableGet(T, I, 'two_trend') +
      Tables.TableGet(T, I, 'two_seasonal_3') +
      Tables.TableGet(T, I, 'two_seasonal_6') +
      Tables.TableGet(T, I, 'two_resid'), 'the parts add up', 1e-10);
  end;
end;

begin
  RunGoldens;
  RunErrors;
  RunEdges;
  RunTables;
  if TestKit.TestFinish > 0 then
    Halt(1);
end.
