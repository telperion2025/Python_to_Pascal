unit lisa_statistics;

{ lisa_statistics - Lisa Pascal (Clascal-era) dialect statistics subset (M9).

  Down-port subset of units/fpc/Statistics/Statistics.pas (itself a
  port of CPython Lib/statistics.py, 3.12 branch SHA 40533a4) over
  lisa_DBuffer (256 elements) and lisa_mathx summation. Implements
  mean, median/low/high/grouped, mode/multimode, harmonic and
  geometric means, variance/pvariance/stdev/pstdev (two-pass float
  algorithm — documented deviation from the FPC unit's exact
  rational inner sums), quantiles (exclusive/inclusive formulas
  transliterated), covariance/pcovariance, Pearson and Spearman
  correlation, and linear regression (both modes). NormalDist is
  a documented gap in this subset.

  Errors set lisa_StatLastError and return 0.0/False:
    1 = no data (empty)
    2 = at least two data points required
    3 = constant input / x is constant
    4 = domain (non-positive data for harmonic/geometric mean)
    5 = mismatched input lengths
    6 = quantiles: n must be at least 1 / at least two points

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. Translated from mac_statistics (verified
  under FPC macpas mode) with lisa_ prefixes; a temporary FPC
  objfpc syntax/logic check passed, but Clascal-specific
  differences are unverified. See NOTICE.md. }


interface

uses lisa_mathx, lisa_bisect;

const
  lisa_SErrNone = 0;
  lisa_SErrEmpty = 1;
  lisa_SErrTwoPoints = 2;
  lisa_SErrConstant = 3;
  lisa_SErrDomain = 4;
  lisa_SErrLengthMismatch = 5;
  lisa_SErrQuantiles = 6;

var
  lisa_StatLastError: Integer;

function lisa_Mean(var B: lisa_DBuffer): Double;
function lisa_Median(var B: lisa_DBuffer): Double;
function lisa_MedianLow(var B: lisa_DBuffer): Double;
function lisa_MedianHigh(var B: lisa_DBuffer): Double;
function lisa_MedianGrouped(var B: lisa_DBuffer;
  Interval: Double): Double;
function lisa_Mode(var B: lisa_DBuffer): Double;
function lisa_Multimode(var B: lisa_DBuffer;
  var ModesOut: lisa_DBuffer): Boolean;
function lisa_HarmonicMean(var B: lisa_DBuffer): Double;
function lisa_GeometricMean(var B: lisa_DBuffer): Double;
function lisa_Variance(var B: lisa_DBuffer): Double;
function lisa_Pvariance(var B: lisa_DBuffer): Double;
function lisa_Stdev(var B: lisa_DBuffer): Double;
function lisa_Pstdev(var B: lisa_DBuffer): Double;
function lisa_Covariance(var X: lisa_DBuffer; var Y: lisa_DBuffer): Double;
function lisa_PCovariance(var X: lisa_DBuffer; var Y: lisa_DBuffer): Double;
function lisa_Correlation(var X: lisa_DBuffer; var Y: lisa_DBuffer): Double;
function lisa_CorrelationRanked(var X: lisa_DBuffer;
  var Y: lisa_DBuffer): Double;
function lisa_Quantiles(var B: lisa_DBuffer; N: LongInt;
  Inclusive: Boolean; var OutBuf: lisa_DBuffer): Boolean;
function lisa_LinearRegression(var X: lisa_DBuffer; var Y: lisa_DBuffer;
  Proportional: Boolean; var Slope: Double;
  var Intercept: Double): Boolean;

implementation

procedure BufInit(var B: lisa_DBuffer);
begin
  B.Count := 0;
end;

function BufAppend(var B: lisa_DBuffer; V: Double): Boolean;
begin
  if B.Count >= 256 then
    BufAppend := False
  else
  begin
    B.Data[B.Count] := V;
    B.Count := B.Count + 1;
    BufAppend := True;
  end;
end;

procedure SortedCopy(var B: lisa_DBuffer; var S: lisa_DBuffer);
var
  I, J: Integer;
  V: Double;
begin
  S := B;
  for I := 1 to S.Count - 1 do
  begin
    V := S.Data[I];
    J := I - 1;
    while (J >= 0) and (S.Data[J] > V) do
    begin
      S.Data[J + 1] := S.Data[J];
      Dec(J);
    end;
    S.Data[J + 1] := V;
  end;
end;

function SumProdBuf(var A: lisa_DBuffer; var B: lisa_DBuffer): Double;
var
  P: lisa_DBuffer;
  I: Integer;
begin
  BufInit(P);
  for I := 0 to A.Count - 1 do
    BufAppend(P, A.Data[I] * B.Data[I]);
  SumProdBuf := lisa_FsumBuf(P);
end;

function MeanValue(var B: lisa_DBuffer): Double;
begin
  MeanValue := lisa_FsumBuf(B) / B.Count;
end;

procedure Centered(var X: lisa_DBuffer; var Y: lisa_DBuffer;
  var DX: lisa_DBuffer; var DY: lisa_DBuffer);
var
  Xbar, Ybar: Double;
  I: Integer;
  Ok: Boolean;
begin
  Xbar := MeanValue(X);
  Ybar := MeanValue(Y);
  BufInit(DX);
  BufInit(DY);
  for I := 0 to X.Count - 1 do
  begin
    Ok := BufAppend(DX, X.Data[I] - Xbar);
    Ok := BufAppend(DY, Y.Data[I] - Ybar) and Ok;
  end;
end;

function lisa_Mean(var B: lisa_DBuffer): Double;
begin
  lisa_StatLastError := lisa_SErrNone;
  if B.Count = 0 then
  begin
    lisa_StatLastError := lisa_SErrEmpty;
    lisa_Mean := 0.0;
    Exit;
  end;
  lisa_Mean := MeanValue(B);
end;

function lisa_Median(var B: lisa_DBuffer): Double;
var
  S: lisa_DBuffer;
begin
  lisa_StatLastError := lisa_SErrNone;
  if B.Count = 0 then
  begin
    lisa_StatLastError := lisa_SErrEmpty;
    lisa_Median := 0.0;
    Exit;
  end;
  SortedCopy(B, S);
  if (S.Count mod 2) = 1 then
    lisa_Median := S.Data[S.Count div 2]
  else
    lisa_Median := (S.Data[S.Count div 2 - 1] +
      S.Data[S.Count div 2]) / 2.0;
end;

function lisa_MedianLow(var B: lisa_DBuffer): Double;
var
  S: lisa_DBuffer;
begin
  lisa_StatLastError := lisa_SErrNone;
  if B.Count = 0 then
  begin
    lisa_StatLastError := lisa_SErrEmpty;
    lisa_MedianLow := 0.0;
    Exit;
  end;
  SortedCopy(B, S);
  if (S.Count mod 2) = 1 then
    lisa_MedianLow := S.Data[S.Count div 2]
  else
    lisa_MedianLow := S.Data[S.Count div 2 - 1];
end;

function lisa_MedianHigh(var B: lisa_DBuffer): Double;
var
  S: lisa_DBuffer;
begin
  lisa_StatLastError := lisa_SErrNone;
  if B.Count = 0 then
  begin
    lisa_StatLastError := lisa_SErrEmpty;
    lisa_MedianHigh := 0.0;
    Exit;
  end;
  SortedCopy(B, S);
  lisa_MedianHigh := S.Data[S.Count div 2];
end;

function lisa_MedianGrouped(var B: lisa_DBuffer;
  Interval: Double): Double;
var
  S: lisa_DBuffer;
  BB: lisa_Buffer;
  N, I, J, CF, F: Integer;
  X, L: Double;
begin
  lisa_StatLastError := lisa_SErrNone;
  if B.Count = 0 then
  begin
    lisa_StatLastError := lisa_SErrEmpty;
    lisa_MedianGrouped := 0.0;
    Exit;
  end;
  SortedCopy(B, S);
  N := S.Count;
  BB.Count := N;
  for I := 0 to N - 1 do
    BB.Data[I] := S.Data[I];
  X := S.Data[N div 2];
  I := lisa_BisectLeft(BB, X, 0, -1, nil);
  J := lisa_BisectRight(BB, X, I, -1, nil);
  L := X - Interval / 2.0;
  CF := I;
  F := J - I;
  lisa_MedianGrouped := L + Interval * (N / 2.0 - CF) / F;
end;

function CountValue(var B: lisa_DBuffer; V: Double): Integer;
var
  I, C: Integer;
begin
  C := 0;
  for I := 0 to B.Count - 1 do
    if B.Data[I] = V then
      Inc(C);
  CountValue := C;
end;

function lisa_Multimode(var B: lisa_DBuffer;
  var ModesOut: lisa_DBuffer): Boolean;
var
  I, J, MaxCount, C: Integer;
  Seen: Boolean;
begin
  lisa_StatLastError := lisa_SErrNone;
  BufInit(ModesOut);
  if B.Count = 0 then
  begin
    lisa_StatLastError := lisa_SErrEmpty;
    lisa_Multimode := False;
    Exit;
  end;
  MaxCount := 0;
  for I := 0 to B.Count - 1 do
  begin
    C := CountValue(B, B.Data[I]);
    if C > MaxCount then
      MaxCount := C;
  end;
  for I := 0 to B.Count - 1 do
  begin
    Seen := False;
    for J := 0 to I - 1 do
      if B.Data[J] = B.Data[I] then
        Seen := True;
    if (not Seen) and (CountValue(B, B.Data[I]) = MaxCount) then
      BufAppend(ModesOut, B.Data[I]);
  end;
  lisa_Multimode := True;
end;

function lisa_Mode(var B: lisa_DBuffer): Double;
var
  Modes: lisa_DBuffer;
  Ok: Boolean;
begin
  Ok := lisa_Multimode(B, Modes);
  if Modes.Count = 0 then
  begin
    lisa_StatLastError := lisa_SErrEmpty;
    lisa_Mode := 0.0;
  end
  else
    lisa_Mode := Modes.Data[0];
end;

function lisa_HarmonicMean(var B: lisa_DBuffer): Double;
var
  Recip: lisa_DBuffer;
  I: Integer;
  Ok: Boolean;
begin
  lisa_StatLastError := lisa_SErrNone;
  if B.Count = 0 then
  begin
    lisa_StatLastError := lisa_SErrEmpty;
    lisa_HarmonicMean := 0.0;
    Exit;
  end;
  BufInit(Recip);
  for I := 0 to B.Count - 1 do
  begin
    if B.Data[I] <= 0.0 then
    begin
      lisa_StatLastError := lisa_SErrDomain;
      lisa_HarmonicMean := 0.0;
      Exit;
    end;
    Ok := BufAppend(Recip, 1.0 / B.Data[I]);
  end;
  lisa_HarmonicMean := B.Count / lisa_FsumBuf(Recip);
end;

function lisa_GeometricMean(var B: lisa_DBuffer): Double;
var
  Logs: lisa_DBuffer;
  I: Integer;
  Ok: Boolean;
begin
  lisa_StatLastError := lisa_SErrNone;
  if B.Count = 0 then
  begin
    lisa_StatLastError := lisa_SErrEmpty;
    lisa_GeometricMean := 0.0;
    Exit;
  end;
  BufInit(Logs);
  for I := 0 to B.Count - 1 do
  begin
    if B.Data[I] < 0.0 then
    begin
      lisa_StatLastError := lisa_SErrDomain;
      lisa_GeometricMean := 0.0;
      Exit;
    end;
    if B.Data[I] = 0.0 then
    begin
      lisa_GeometricMean := 0.0;
      Exit;
    end;
    Ok := BufAppend(Logs, Ln(B.Data[I]));
  end;
  lisa_GeometricMean := Exp(lisa_FsumBuf(Logs) / B.Count);
end;

procedure SumSquares(var B: lisa_DBuffer; var SS: Double);
var
  Dev: lisa_DBuffer;
  M: Double;
  I: Integer;
  Ok: Boolean;
begin
  M := MeanValue(B);
  BufInit(Dev);
  for I := 0 to B.Count - 1 do
  begin
    Ok := BufAppend(Dev, (B.Data[I] - M) * (B.Data[I] - M));
  end;
  SS := lisa_FsumBuf(Dev);
end;

function lisa_Variance(var B: lisa_DBuffer): Double;
var
  SS: Double;
begin
  lisa_StatLastError := lisa_SErrNone;
  if B.Count < 2 then
  begin
    lisa_StatLastError := lisa_SErrTwoPoints;
    lisa_Variance := 0.0;
    Exit;
  end;
  SumSquares(B, SS);
  lisa_Variance := SS / (B.Count - 1);
end;

function lisa_Pvariance(var B: lisa_DBuffer): Double;
var
  SS: Double;
begin
  lisa_StatLastError := lisa_SErrNone;
  if B.Count < 1 then
  begin
    lisa_StatLastError := lisa_SErrEmpty;
    lisa_Pvariance := 0.0;
    Exit;
  end;
  SumSquares(B, SS);
  lisa_Pvariance := SS / B.Count;
end;

function lisa_Stdev(var B: lisa_DBuffer): Double;
begin
  lisa_Stdev := Sqrt(lisa_Variance(B));
  if lisa_StatLastError <> lisa_SErrNone then
    lisa_Stdev := 0.0;
end;

function lisa_Pstdev(var B: lisa_DBuffer): Double;
begin
  lisa_Pstdev := Sqrt(lisa_Pvariance(B));
  if lisa_StatLastError <> lisa_SErrNone then
    lisa_Pstdev := 0.0;
end;

function CovCommon(var X: lisa_DBuffer; var Y: lisa_DBuffer;
  Population: Boolean): Double;
var
  DX, DY: lisa_DBuffer;
  Denom: Integer;
begin
  lisa_StatLastError := lisa_SErrNone;
  if X.Count <> Y.Count then
  begin
    lisa_StatLastError := lisa_SErrLengthMismatch;
    CovCommon := 0.0;
    Exit;
  end;
  if X.Count < 2 then
  begin
    lisa_StatLastError := lisa_SErrTwoPoints;
    CovCommon := 0.0;
    Exit;
  end;
  Centered(X, Y, DX, DY);
  if Population then
    Denom := X.Count
  else
    Denom := X.Count - 1;
  CovCommon := SumProdBuf(DX, DY) / Denom;
end;

function lisa_Covariance(var X: lisa_DBuffer; var Y: lisa_DBuffer): Double;
begin
  lisa_Covariance := CovCommon(X, Y, False);
end;

function lisa_PCovariance(var X: lisa_DBuffer; var Y: lisa_DBuffer): Double;
begin
  lisa_PCovariance := CovCommon(X, Y, True);
end;

procedure RankData(var X: lisa_DBuffer; var Ranks: lisa_DBuffer);
var
  Idx: array[0..255] of Integer;
  I, J, Start: Integer;
  TmpI: Integer;
  Avg: Double;
  Ok: Boolean;
begin
  for I := 0 to X.Count - 1 do
    Idx[I] := I;
  { stable insertion sort of indices by value }
  for I := 1 to X.Count - 1 do
  begin
    TmpI := Idx[I];
    J := I - 1;
    while (J >= 0) and (X.Data[Idx[J]] > X.Data[TmpI]) do
    begin
      Idx[J + 1] := Idx[J];
      Dec(J);
    end;
    Idx[J + 1] := TmpI;
  end;
  BufInit(Ranks);
  for I := 0 to X.Count - 1 do
    BufAppend(Ranks, 0.0);
  Start := 0;
  while Start < X.Count do
  begin
    J := Start;
    while (J + 1 < X.Count) and
        (X.Data[Idx[J + 1]] = X.Data[Idx[Start]]) do
      Inc(J);
    Avg := (Start + 1 + J + 1) / 2.0;
    for I := Start to J do
      Ranks.Data[Idx[I]] := Avg;
    Start := J + 1;
  end;
end;

function CorrCommon(var X: lisa_DBuffer; var Y: lisa_DBuffer;
  Ranked: Boolean): Double;
var
  DX, DY, RX, RY: lisa_DBuffer;
  SXY, SXX, SYY: Double;
begin
  lisa_StatLastError := lisa_SErrNone;
  if X.Count <> Y.Count then
  begin
    lisa_StatLastError := lisa_SErrLengthMismatch;
    CorrCommon := 0.0;
    Exit;
  end;
  if X.Count < 2 then
  begin
    lisa_StatLastError := lisa_SErrTwoPoints;
    CorrCommon := 0.0;
    Exit;
  end;
  if Ranked then
  begin
    RankData(X, RX);
    RankData(Y, RY);
    Centered(RX, RY, DX, DY);
  end
  else
    Centered(X, Y, DX, DY);
  SXY := SumProdBuf(DX, DY);
  SXX := SumProdBuf(DX, DX);
  SYY := SumProdBuf(DY, DY);
  if SXX * SYY = 0.0 then
  begin
    lisa_StatLastError := lisa_SErrConstant;
    CorrCommon := 0.0;
    Exit;
  end;
  CorrCommon := SXY / Sqrt(SXX * SYY);
end;

function lisa_Correlation(var X: lisa_DBuffer; var Y: lisa_DBuffer): Double;
begin
  lisa_Correlation := CorrCommon(X, Y, False);
end;

function lisa_CorrelationRanked(var X: lisa_DBuffer;
  var Y: lisa_DBuffer): Double;
begin
  lisa_CorrelationRanked := CorrCommon(X, Y, True);
end;

function lisa_Quantiles(var B: lisa_DBuffer; N: LongInt;
  Inclusive: Boolean; var OutBuf: lisa_DBuffer): Boolean;
var
  S: lisa_DBuffer;
  LD, M, I, J, Delta: Integer;
  NN: Integer;
  Ok: Boolean;
begin
  BufInit(OutBuf);
  lisa_StatLastError := lisa_SErrNone;
  if N < 1 then
  begin
    lisa_StatLastError := lisa_SErrQuantiles;
    lisa_Quantiles := False;
    Exit;
  end;
  NN := Integer(N);
  SortedCopy(B, S);
  LD := S.Count;
  if LD < 2 then
  begin
    lisa_StatLastError := lisa_SErrQuantiles;
    lisa_Quantiles := False;
    Exit;
  end;
  if Inclusive then
  begin
    M := LD - 1;
    for I := 1 to NN - 1 do
    begin
      J := (I * M) div NN;
      Delta := (I * M) mod NN;
      Ok := BufAppend(OutBuf,
        (S.Data[J] * (NN - Delta) + S.Data[J + 1] * Delta) / NN);
    end;
  end
  else
  begin
    M := LD + 1;
    for I := 1 to NN - 1 do
    begin
      J := (I * M) div NN;
      if J < 1 then
        J := 1
      else if J > LD - 1 then
        J := LD - 1;
      Delta := I * M - J * NN;
      Ok := BufAppend(OutBuf,
        (S.Data[J - 1] * (NN - Delta) + S.Data[J] * Delta) / NN);
    end;
  end;
  lisa_Quantiles := True;
end;

function lisa_LinearRegression(var X: lisa_DBuffer; var Y: lisa_DBuffer;
  Proportional: Boolean; var Slope: Double;
  var Intercept: Double): Boolean;
var
  DX, DY: lisa_DBuffer;
  SXY, SXX, Xbar, Ybar: Double;
begin
  lisa_StatLastError := lisa_SErrNone;
  Slope := 0.0;
  Intercept := 0.0;
  if X.Count <> Y.Count then
  begin
    lisa_StatLastError := lisa_SErrLengthMismatch;
    lisa_LinearRegression := False;
    Exit;
  end;
  if X.Count < 2 then
  begin
    lisa_StatLastError := lisa_SErrTwoPoints;
    lisa_LinearRegression := False;
    Exit;
  end;
  if Proportional then
  begin
    SXY := SumProdBuf(X, Y);
    SXX := SumProdBuf(X, X);
  end
  else
  begin
    Xbar := MeanValue(X);
    Ybar := MeanValue(Y);
    Centered(X, Y, DX, DY);
    SXY := SumProdBuf(DX, DY);
    SXX := SumProdBuf(DX, DX);
  end;
  if SXX = 0.0 then
  begin
    lisa_StatLastError := lisa_SErrConstant;
    lisa_LinearRegression := False;
    Exit;
  end;
  Slope := SXY / SXX;
  if Proportional then
    Intercept := 0.0
  else
    Intercept := Ybar - Slope * Xbar;
  lisa_LinearRegression := True;
end;

end.
