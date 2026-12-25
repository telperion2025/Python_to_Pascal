unit ForecastTransform;

{ Making a series easier to forecast, and turning the forecast back again,
  after chapter 7 of "Modern Time Series Forecasting with Python" (2nd
  edition). Written from the description there; no code of the book is used.

      Work := TAutoStationary.Create(7);
      Flat := Work.FitTransform(Y);
      Ahead := Work.Inverse(MyForecast(Flat, 14), Length(Y));
      Work.Free;

  Transform and Inverse are given the place of their first value, counted
  from the first value that Fit has seen, where Python looks at the dates:
  a forecast that follows the series starts at Length(Y).

  Differences from the description:
    - TDeseason numbers the seasons by their place in the cycle, or takes
      Fourier terms of a period in steps; calendar fields as periods are
      not supported (weeks of half-hours are the period 336).
    - The averages of a season are centred, so that taking them away leaves
      the level of the series alone.

  The tests themselves (ADF, Kendall, Mann-Kendall, White, seasonality by
  autocorrelation) are in StatsModels and StatsTime.

  Goldens: src/forecasttools_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, StatsTime;

type
  ETransformError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;

  TTransform = class
  private
    FCount: Integer;
    procedure CheckFitted(Start: Integer);
  protected
    procedure Learn(const Y: TDoubleArray); virtual; abstract;
    function Forward(const Y: TDoubleArray; Start: Integer): TDoubleArray;
      virtual; abstract;
    function Back(const Z: TDoubleArray; Start: Integer): TDoubleArray;
      virtual; abstract;
  public
    procedure Fit(const Y: TDoubleArray);
    function Transform(const Y: TDoubleArray; Start: Integer = 0):
      TDoubleArray;
    function Inverse(const Z: TDoubleArray; Start: Integer): TDoubleArray;
    { Fit, then Transform of the same values }
    function FitTransform(const Y: TDoubleArray): TDoubleArray;
    { Values that Fit has seen }
    property Count: Integer read FCount;
  end;

  { Y[t] - Y[t - Period]. The first Period values are NaN. Inverse needs
    the values that come before Start: either Fit has seen them, or Start
    is Count. }
  TDifference = class(TTransform)
  private
    FPeriod: Integer;
    FSeen: TDoubleArray;
  protected
    procedure Learn(const Y: TDoubleArray); override;
    function Forward(const Y: TDoubleArray; Start: Integer): TDoubleArray;
      override;
    function Back(const Z: TDoubleArray; Start: Integer): TDoubleArray;
      override;
  public
    constructor Create(APeriod: Integer = 1);
  end;

  { Takes off a polynomial of the time }
  TDetrend = class(TTransform)
  private
    FDegree: Integer;
    FCoefs: TDoubleArray;
    FMiddle, FHalf: Double;
    function Trend(Place: Integer): Double;
  protected
    procedure Learn(const Y: TDoubleArray); override;
    function Forward(const Y: TDoubleArray; Start: Integer): TDoubleArray;
      override;
    function Back(const Z: TDoubleArray; Start: Integer): TDoubleArray;
      override;
  public
    constructor Create(ADegree: Integer = 1);
  end;

  { Takes off a season that repeats after Period values }
  TDeseason = class(TTransform)
  private
    FPeriod, FTerms: Integer;
    FProfile: TDoubleArray;
  protected
    procedure Learn(const Y: TDoubleArray); override;
    function Forward(const Y: TDoubleArray; Start: Integer): TDoubleArray;
      override;
    function Back(const Z: TDoubleArray; Start: Integer): TDoubleArray;
      override;
  public
    { Terms 0: the average of each place in the period; otherwise as many
      sine and cosine waves }
    constructor Create(APeriod: Integer; ATerms: Integer = 0);
    { What is taken off, for each place in the period }
    property Profile: TDoubleArray read FProfile;
  end;

  { ln(Y), or ln(1 + Y) }
  TLogTransform = class(TTransform)
  private
    FAddOne: Boolean;
  protected
    procedure Learn(const Y: TDoubleArray); override;
    function Forward(const Y: TDoubleArray; Start: Integer): TDoubleArray;
      override;
    function Back(const Z: TDoubleArray; Start: Integer): TDoubleArray;
      override;
  public
    constructor Create(AAddOne: Boolean = True);
  end;

  TLambdaMethod = (lmGuerrero, lmLikelihood, lmGiven);

  { Box-Cox of Y, or of 1 + Y }
  TBoxCoxTransform = class(TTransform)
  private
    FMethod: TLambdaMethod;
    FPeriod: Integer;
    FLambda: Double;
    FAddOne: Boolean;
  protected
    procedure Learn(const Y: TDoubleArray); override;
    function Forward(const Y: TDoubleArray; Start: Integer): TDoubleArray;
      override;
    function Back(const Z: TDoubleArray; Start: Integer): TDoubleArray;
      override;
  public
    { Period is for lmGuerrero, which wants an even spread over such groups }
    constructor Create(APeriod: Integer; AMethod: TLambdaMethod = lmGuerrero;
      AAddOne: Boolean = True); overload;
    constructor Create(ALambda: Double; AAddOne: Boolean = True); overload;
    property Lambda: Double read FLambda;
  end;

  { Looks for a trend, a season and an uneven spread, and takes off what it
    finds, in this order: the trend, the season, then the spread by Box-Cox.
    A series that is negative after the first two is lifted for Box-Cox. }
  TAutoStationary = class(TTransform)
  private
    FPeriod, FMaxLag, FDegree: Integer;
    FConfidence, FLift: Double;
    FDetrend: TDetrend;
    FDeseason: TDeseason;
    FBoxCox: TBoxCoxTransform;
    procedure Clear;
  protected
    procedure Learn(const Y: TDoubleArray); override;
    function Forward(const Y: TDoubleArray; Start: Integer): TDoubleArray;
      override;
    function Back(const Z: TDoubleArray; Start: Integer): TDoubleArray;
      override;
  public
    { Period 0: looked for among the lags up to MaxLag. Confidence: a test
      with a p-value below it has found something. }
    constructor Create(APeriod: Integer = 0; AMaxLag: Integer = 24;
      AConfidence: Double = 0.05; ADegree: Integer = 1);
    destructor Destroy; override;
    { nil: not needed }
    property Detrend: TDetrend read FDetrend;
    property Deseason: TDeseason read FDeseason;
    property BoxCox: TBoxCoxTransform read FBoxCox;
  end;

  TTrendResult = record
    HasTrend: Boolean;
    Increasing: Boolean;
    { Kendall's tau, or the slope of Theil and Sen }
    Slope: Double;
    PValue: Double;
    { Straight rather than a random walk }
    Deterministic: Boolean;
  end;

{ ---- Checks ---- }
{ True if the series moves like a random walk: ADF finds nothing against a
  unit root }
function HasUnitRoot(const Y: TDoubleArray; Confidence: Double = 0.05):
  Boolean;
{ Kendall's tau with the time, or the test of Mann and Kendall: the
  seasonal one with a Period above 1, one with prewhitening if PreWhiten }
function CheckTrend(const Y: TDoubleArray; Confidence: Double = 0.05;
  UseMannKendall: Boolean = False; Period: Integer = 0;
  PreWhiten: Boolean = False): TTrendResult;
{ True if the spread around a straight line changes: White's test, by both
  of its p-values }
function HasUnevenSpread(const Y: TDoubleArray; Confidence: Double = 0.05):
  Boolean;

implementation

uses
  Math, MathX, StatsModels;

{ ---- TTransform ---- }

procedure TTransform.CheckFitted(Start: Integer);
begin
  { the number of values seen by Fit; 0 before it }
  if FCount = 0 then
    raise ETransformError.Create(ClassName + ' has to be fitted first');
  if Start < 0 then
    raise ETransformError.Create(ClassName + ': a place before the series');
end;

procedure TTransform.Fit(const Y: TDoubleArray);  { entry point }
begin
  StatsModels.StatsCheckFinite(Y, 2, ClassName);
  { if Learn raises, the transform counts as not fitted }
  FCount := 0;
  Learn(Y);
  FCount := Length(Y);
end;

function TTransform.Transform(const Y: TDoubleArray; Start: Integer):
  TDoubleArray;  { entry point }
begin
  CheckFitted(Start);
  StatsModels.StatsCheckFinite(Y, 1, ClassName);
  Result := Forward(Y, Start);
end;

function TTransform.Inverse(const Z: TDoubleArray; Start: Integer):
  TDoubleArray;  { entry point }
begin
  CheckFitted(Start);
  Result := Back(Z, Start);
end;

function TTransform.FitTransform(const Y: TDoubleArray): TDoubleArray;
begin
  Fit(Y);
  Result := Transform(Y);
end;

{ ---- TDifference ---- }

constructor TDifference.Create(APeriod: Integer);
begin
  inherited Create;
  if APeriod < 1 then
    raise ETransformError.Create('TDifference: the period is 1 or more');
  FPeriod := APeriod;
end;

procedure TDifference.Learn(const Y: TDoubleArray);
begin
  if Length(Y) <= FPeriod then
    raise ETransformError.Create('TDifference: the series is shorter than ' +
      'the period');
  { the series itself is kept, as Back needs its values }
  FSeen := Copy(Y);
end;

function TDifference.Forward(const Y: TDoubleArray; Start: Integer):
  TDoubleArray;
var
  I, Before: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Y));
  for I := 0 to High(Y) do
  begin
    { the place of the value one period before, counted from the start of the
      training data }
    Before := Start + I - FPeriod;
    { within Y, else within the training data, else unknown }
    if I >= FPeriod then
      Result[I] := Y[I] - Y[I - FPeriod]
    else if (Before >= 0) and (Before <= High(FSeen)) then
      Result[I] := Y[I] - FSeen[Before]
    else
      Result[I] := MathX.NaN;
  end;
end;

function TDifference.Back(const Z: TDoubleArray; Start: Integer):
  TDoubleArray;
var
  I, Before: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Z));
  for I := 0 to High(Z) do
  begin
    Before := Start + I - FPeriod;
    { the value one period before is already restored }
    if I >= FPeriod then
      Result[I] := Z[I] + Result[I - FPeriod]
    else if Before < 0 then
      { nothing was taken off here: this is the value itself }
      Result[I] := FSeen[Start + I]
    else if Before <= High(FSeen) then
      Result[I] := Z[I] + FSeen[Before]
    else
      raise ETransformError.Create('TDifference: the values before Start ' +
        'are not known');
  end;
end;

{ ---- TDetrend ---- }

constructor TDetrend.Create(ADegree: Integer);
begin
  inherited Create;
  if ADegree < 1 then
    raise ETransformError.Create('TDetrend: the degree is 1 or more');
  FDegree := ADegree;
end;

{ a polynomial over time, by least squares }
procedure TDetrend.Learn(const Y: TDoubleArray);
var
  X: TDoubleArray;
  I: Integer;
begin
  if Length(Y) <= FDegree then
    raise ETransformError.Create('TDetrend: too few values');
  { the time goes from -1 to 1, which keeps high powers exact }
  FMiddle := 0.5 * High(Y);
  FHalf := FMiddle;
  X := nil;
  SetLength(X, Length(Y));
  for I := 0 to High(Y) do
    X[I] := (I - FMiddle) / FHalf;
  FCoefs := StatsModels.PolyFit(X, Y, FDegree);
end;

function TDetrend.Trend(Place: Integer): Double;
begin
  { the same scale of time as in Learn, also for places after the series }
  Result := StatsModels.PolyVal(FCoefs, (Place - FMiddle) / FHalf);
end;

function TDetrend.Forward(const Y: TDoubleArray; Start: Integer):
  TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Y));
  for I := 0 to High(Y) do
    Result[I] := Y[I] - Trend(Start + I);
end;

function TDetrend.Back(const Z: TDoubleArray; Start: Integer): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Z));
  for I := 0 to High(Z) do
    Result[I] := Z[I] + Trend(Start + I);
end;

{ ---- TDeseason ---- }

constructor TDeseason.Create(APeriod, ATerms: Integer);
begin
  inherited Create;
  if (APeriod < 2) or (ATerms < 0) or (2 * ATerms > APeriod) then
    raise ETransformError.Create('TDeseason: the period is 2 or more, with ' +
      'half as many waves at most');
  FPeriod := APeriod;
  FTerms := ATerms;
end;

procedure TDeseason.Learn(const Y: TDoubleArray);
{ the season is a value for each place in the period, with a mean of 0 }
var
  Waves: TStatsMatrix;
  Model: TOlsResult;
  Counts: TIntArray;
  Mean: Double;
  I, K: Integer;
begin
  if Length(Y) < FPeriod then
    raise ETransformError.Create('TDeseason: the series is shorter than ' +
      'the period');
  FProfile := nil;
  SetLength(FProfile, FPeriod);
  { without waves: the mean of the values at each place }
  if FTerms = 0 then
  begin
    Counts := nil;
    SetLength(Counts, FPeriod);
    for I := 0 to High(Y) do
    begin
      FProfile[I mod FPeriod] := FProfile[I mod FPeriod] + Y[I];
      Inc(Counts[I mod FPeriod]);
    end;
    for I := 0 to FPeriod - 1 do
      FProfile[I] := FProfile[I] / Counts[I];
    { the mean stays in the series }
    Mean := StatsModels.StatsMean(FProfile);
    for I := 0 to FPeriod - 1 do
      FProfile[I] := FProfile[I] - Mean;
  end
  else
  begin
    { with waves: a regression on sines and cosines, which gives a smooth
      season }
    Waves := StatsTime.FourierTerms(Length(Y), FPeriod, FTerms);
    { the last sine of an even period is 0 everywhere }
    if 2 * FTerms = FPeriod then
      Delete(Waves, 2 * FTerms - 2, 1);
    Model := StatsModels.Ols(Y, StatsModels.AddConstant(Waves));
    { the same waves over one period give the profile; Params[0] is the
      constant }
    Waves := StatsTime.FourierTerms(FPeriod, FPeriod, FTerms);
    if 2 * FTerms = FPeriod then
      Delete(Waves, 2 * FTerms - 2, 1);
    for K := 0 to High(Waves) do
      for I := 0 to FPeriod - 1 do
        FProfile[I] := FProfile[I] + Model.Params[K + 1] * Waves[K][I];
  end;
end;

function TDeseason.Forward(const Y: TDoubleArray; Start: Integer):
  TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Y));
  for I := 0 to High(Y) do
    { the place in the period counts from the start of the training data }
    Result[I] := Y[I] - FProfile[(Start + I) mod FPeriod];
end;

function TDeseason.Back(const Z: TDoubleArray; Start: Integer):
  TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Z));
  for I := 0 to High(Z) do
    Result[I] := Z[I] + FProfile[(Start + I) mod FPeriod];
end;

{ ---- TLogTransform ---- }

constructor TLogTransform.Create(AAddOne: Boolean);
begin
  inherited Create;
  FAddOne := AAddOne;
end;

procedure TLogTransform.Learn(const Y: TDoubleArray);
begin
  { refuses values that are not positive }
  Forward(Y, 0);
end;

function TLogTransform.Forward(const Y: TDoubleArray; Start: Integer):
  TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Y));
  for I := 0 to High(Y) do
  begin
    if Y[I] + Ord(FAddOne) <= 0.0 then
      raise ETransformError.Create('TLogTransform: a value has no logarithm');
    { Log1p and Expm1 keep the digits of small values }
    if FAddOne then
      Result[I] := MathX.Log1p(Y[I])
    else
      Result[I] := Ln(Y[I]);
  end;
end;

function TLogTransform.Back(const Z: TDoubleArray; Start: Integer):
  TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Z));
  for I := 0 to High(Z) do
    if FAddOne then
      Result[I] := MathX.Expm1(Z[I])
    else
      Result[I] := Exp(Z[I]);
end;

{ ---- TBoxCoxTransform ---- }

function Plus(const Y: TDoubleArray; Value: Double): TDoubleArray;
var
  I: Integer;
begin
  Result := Copy(Y);
  for I := 0 to High(Result) do
    Result[I] := Result[I] + Value;
end;

constructor TBoxCoxTransform.Create(APeriod: Integer; AMethod: TLambdaMethod;
  AAddOne: Boolean);
begin
  inherited Create;
  if AMethod = lmGiven then
    raise ETransformError.Create('TBoxCoxTransform: give the lambda as a ' +
      'number with a decimal point');
  FPeriod := APeriod;
  FMethod := AMethod;
  FAddOne := AAddOne;
end;

constructor TBoxCoxTransform.Create(ALambda: Double; AAddOne: Boolean);
begin
  inherited Create;
  FMethod := lmGiven;
  FLambda := ALambda;
  FAddOne := AAddOne;
end;

procedure TBoxCoxTransform.Learn(const Y: TDoubleArray);
begin
  { the lambda that makes the spread, or the shape, the most even }
  case FMethod of
    lmGuerrero:
      FLambda := StatsTime.GuerreroLambda(Plus(Y, Ord(FAddOne)),
        { the method of Guerrero compares groups of values, so it needs two or
          more in each }
        Math.Max(2, FPeriod));
    lmLikelihood:
      FLambda := StatsTime.BoxCoxLambda(Plus(Y, Ord(FAddOne)));
  end;
end;

function TBoxCoxTransform.Forward(const Y: TDoubleArray; Start: Integer):
  TDoubleArray;
begin
  Result := StatsTime.BoxCox(Plus(Y, Ord(FAddOne)), FLambda);
end;

function TBoxCoxTransform.Back(const Z: TDoubleArray; Start: Integer):
  TDoubleArray;
begin
  { undo the steps of Forward in the opposite order }
  Result := Plus(StatsTime.InvBoxCox(Z, FLambda), -Ord(FAddOne));
end;

{ ---- TAutoStationary ---- }

constructor TAutoStationary.Create(APeriod, AMaxLag: Integer;
  AConfidence: Double; ADegree: Integer);
begin
  inherited Create;
  if (APeriod < 0) or (AMaxLag < 2) or (ADegree < 1) or not
    ((AConfidence > 0.0) and (AConfidence < 1.0)) then
    raise ETransformError.Create('TAutoStationary: a setting is out of ' +
      'range');
  FPeriod := APeriod;
  FMaxLag := AMaxLag;
  FConfidence := AConfidence;
  FDegree := ADegree;
end;

destructor TAutoStationary.Destroy;
begin
  Clear;
  inherited Destroy;
end;

procedure TAutoStationary.Clear;
begin
  FreeAndNil(FDetrend);
  FreeAndNil(FDeseason);
  FreeAndNil(FBoxCox);
end;

procedure TAutoStationary.Learn(const Y: TDoubleArray);
var
  Rest: TDoubleArray;
  Season: TSeasonalityResult;
begin
  Clear;
  Rest := Y;
  { each step looks at what the one before has left }
  if CheckTrend(Rest, FConfidence).HasTrend then
  begin
    FDetrend := TDetrend.Create(FDegree);
    Rest := FDetrend.FitTransform(Rest);
  end;
  { the longest lag must reach beyond the season }
  Season := StatsTime.CheckSeasonality(Rest, Math.Max(FMaxLag, FPeriod + 1),
    FPeriod, FConfidence);
  if Season.Seasonal and (Season.Period > 1) then
  begin
    FDeseason := TDeseason.Create(Season.Period);
    Rest := FDeseason.FitTransform(Rest);
  end;
  if HasUnevenSpread(Rest, FConfidence) then
  begin
    { Box-Cox adds 1 to its values and wants them positive after that }
    FLift := Math.Max(0.0, -Math.MinValue(Rest));
    FBoxCox := TBoxCoxTransform.Create(Math.Max(Season.Period, 4));
    FBoxCox.Fit(Plus(Rest, FLift));
  end;
end;

function TAutoStationary.Forward(const Y: TDoubleArray; Start: Integer):
  TDoubleArray;
begin
  { trend, season, spread: the order of Learn }
  Result := Copy(Y);
  if FDetrend <> nil then
    Result := FDetrend.Transform(Result, Start);
  if FDeseason <> nil then
    Result := FDeseason.Transform(Result, Start);
  if FBoxCox <> nil then
    Result := FBoxCox.Transform(Plus(Result, FLift), Start);
end;

function TAutoStationary.Back(const Z: TDoubleArray; Start: Integer):
  TDoubleArray;
begin
  { and back in the opposite order }
  Result := Copy(Z);
  if FBoxCox <> nil then
    Result := Plus(FBoxCox.Inverse(Result, Start), -FLift);
  if FDeseason <> nil then
    Result := FDeseason.Inverse(Result, Start);
  if FDetrend <> nil then
    Result := FDetrend.Inverse(Result, Start);
end;

{ ---- Checks ---- }

function HasUnitRoot(const Y: TDoubleArray; Confidence: Double): Boolean;
  { entry point }
begin
  { the test rejects a unit root when the value is small }
  Result := StatsTime.AdFuller(Y).PValue > Confidence;
end;

function Places(Count: Integer): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Result[I] := I;
end;

function CheckTrend(const Y: TDoubleArray; Confidence: Double;
  UseMannKendall: Boolean; Period: Integer; PreWhiten: Boolean):
  TTrendResult;  { entry point }
var
  Kendall: TTestResult;
  Mann: TMannKendallResult;
begin
  Result := Default(TTrendResult);
  { the test of Mann and Kendall, with or without a season }
  if UseMannKendall then
  begin
    if Period > 1 then
      Mann := StatsModels.MannKendallSeasonal(Y, Period, Confidence)
    else
      Mann := StatsModels.MannKendall(Y, Confidence, PreWhiten);
    Result.Slope := Mann.Slope;
    Result.PValue := Mann.PValue;
    Result.HasTrend := Mann.Trend <> 0;
    Result.Increasing := Mann.Trend > 0;
  end
  else
  begin
    { the rank correlation of the values with the time }
    Kendall := StatsModels.KendallTau(Y, Places(Length(Y)));
    Result.PValue := 1.0;
    { NaN for a constant series, which has no trend }
    if not Math.IsNan(Kendall.PValue) then
    begin
      Result.Slope := Kendall.Statistic;
      Result.PValue := Kendall.PValue;
      Result.HasTrend := Kendall.PValue < Confidence;
      Result.Increasing := Result.HasTrend and (Kendall.Statistic > 0.0);
    end;
  end;
  { around a straight line, ADF finds no unit root }
  Result.Deterministic := Result.HasTrend and (StatsTime.AdFuller(Y,
    atLinear).PValue < Confidence);
end;

function HasUnevenSpread(const Y: TDoubleArray; Confidence: Double):
  Boolean;  { entry point }
var
  X: TStatsMatrix;
  White: THetWhiteResult;
begin
  X := nil;
  SetLength(X, 1);
  { does the spread around a straight line depend on the time? }
  X[0] := Places(Length(Y));
  X := StatsModels.AddConstant(X);
  White := StatsModels.HetWhite(StatsModels.Ols(Y, X).Resid, X);
  { both forms of the test must agree }
  Result := (White.LmPValue < Confidence) and (White.FPValue < Confidence);
end;

end.
