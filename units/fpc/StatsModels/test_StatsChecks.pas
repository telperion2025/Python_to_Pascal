program test_StatsChecks;

{ Tests of the unit StatsChecks against scipy and statsmodels. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, Json, StatsModels, StatsChecks, TestKit;

function Numbers(const Text: string): TDoubleArray;
var
  Parts: TStringArray;
  I: Integer;
begin
  Result := nil;
  Parts := Text.Split([' ']);
  SetLength(Result, Length(Parts));
  for I := 0 to High(Parts) do
    Result[I] := Json.PythonFloatParse(Parts[I]);
end;

procedure CheckNumbers(const Expected: string; const Got: TDoubleArray;
  const What: string);
var
  Wanted: TDoubleArray;
  I: Integer;
begin
  Wanted := Numbers(Expected);
  TestKit.CheckInt(Length(Got), Length(Wanted), What + ': count');
  if Length(Got) = Length(Wanted) then
    for I := 0 to High(Got) do
      TestKit.CheckNear(Wanted[I], Got[I], What + ' ' + IntToStr(I),
        1E-10 * (1 + Abs(Wanted[I])));
end;

procedure CheckShapiro(const X: string; Statistic, PValue: Double);
var
  Found: TTestResult;
  What: string;
begin
  Found := StatsChecks.ShapiroWilk(Numbers(X));
  What := Format('Shapiro of %d', [Length(Numbers(X))]);
  TestKit.CheckNear(Statistic, Found.Statistic, What, 1E-9);
  TestKit.CheckNear(PValue, Found.PValue, What + ', p-value',
    1E-6 * PValue + 1E-15);
end;

procedure CheckQuantiles(const X, Theoretical, Sample: string);
var
  Points, Values: TDoubleArray;
begin
  StatsChecks.NormalQuantiles(Numbers(X), Points, Values);
  CheckNumbers(Theoretical, Points, 'theoretical');
  CheckNumbers(Sample, Values, 'sample');
end;

procedure CheckInfluence(Columns: Integer; const X, Y, Leverage, Cooks,
  Standard, Student, Internal, External_, Betas: string);
var
  Matrix: TStatsMatrix;
  Values, All: TDoubleArray;
  Found: TOlsInfluence;
  Fit: TOlsResult;
  I, N: Integer;
begin
  Values := Numbers(X);
  N := Length(Values) div Columns;
  Matrix := nil;
  SetLength(Matrix, Columns);
  for I := 0 to Columns - 1 do
    Matrix[I] := Copy(Values, I * N, N);
  Fit := StatsModels.Ols(Numbers(Y), Matrix);
  Found := StatsChecks.OlsInfluence(Fit, Matrix);
  CheckNumbers(Leverage, Found.Leverage, 'leverage');
  CheckNumbers(Cooks, Found.CooksDistance, 'Cook''s distance');
  CheckNumbers(Standard, Found.StandardResid, 'standard residuals');
  CheckNumbers(Student, Found.StudentResid, 'residuals without the row');
  CheckNumbers(Internal, Found.DfFitsInternal, 'dffits_internal');
  CheckNumbers(External_, Found.DfFits, 'dffits');
  All := nil;
  for I := 0 to Columns - 1 do
    Insert(Found.DfBetas[I], All, Length(All));
  CheckNumbers(Betas, All, 'dfbetas');
end;

{$I statschecks_goldens.inc}

procedure TestSpecial;
var
  Text: string;
  Matrix: TStatsMatrix;
  Found: TOlsInfluence;
begin
  TestKit.CheckNear(1, StatsChecks.ShapiroWilk(Numbers('5 5 5 5')).PValue,
    'all the same', 0);
  Text := '';
  try
    StatsChecks.ShapiroWilk(Numbers('1 2'));
  except
    on E: EStatsError do
      Text := 'refused';
  end;
  TestKit.CheckStr('refused', Text, 'two values');
  { only the last row has the second regressor }
  Matrix := nil;
  SetLength(Matrix, 2);
  Matrix[0] := Numbers('1 1 1 1 1');
  Matrix[1] := Numbers('0 0 0 0 1');
  Found := StatsChecks.OlsInfluence(StatsModels.Ols(Numbers('1 2 4 3 9'),
    Matrix), Matrix);
  TestKit.CheckNear(1, Found.Leverage[4], 'its own row', 1E-12);
  TestKit.CheckStr('Nan', Trim(FloatToStr(Found.CooksDistance[4])),
    'no distance');
end;

begin
  AllGoldens;
  TestSpecial;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
