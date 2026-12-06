unit tp_statistics;

{ tp_statistics - Turbo Pascal dialect statistics subset (M9).

  Down-port subset of units/fpc/Statistics/Statistics.pas (itself a
  port of CPython Lib/statistics.py, 3.12 branch SHA 40533a4) over
  tp_DBuffer (256 elements) and tp_mathx summation. Implements
  mean, median/low/high/grouped, mode/multimode, harmonic and
  geometric means, variance/pvariance/stdev/pstdev (two-pass float
  algorithm — documented deviation from the FPC unit's exact
  rational inner sums), quantiles (exclusive/inclusive formulas
  transliterated), covariance/pcovariance, Pearson and Spearman
  correlation, and linear regression (both modes). NormalDist is
  a documented gap in this subset.

  Errors set tp_StatLastError and return 0.0/False:
    1 = no data (empty)
    2 = at least two data points required
    3 = constant input / x is constant
    4 = domain (non-positive data for harmonic/geometric mean)
    5 = mismatched input lengths
    6 = quantiles: n must be at least 1 / at least two points

  Verified here by compiling and running with FPC in tp mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode tp}

interface

uses tp_mathx, tp_bisect;

const
  tp_SErrNone = 0;
  tp_SErrEmpty = 1;
  tp_SErrTwoPoints = 2;
  tp_SErrConstant = 3;
  tp_SErrDomain = 4;
  tp_SErrLengthMismatch = 5;
  tp_SErrQuantiles = 6;

var
  tp_StatLastError: Integer;

function tp_Mean(var B: tp_DBuffer): Double;
function tp_Median(var B: tp_DBuffer): Double;
function tp_MedianLow(var B: tp_DBuffer): Double;
function tp_MedianHigh(var B: tp_DBuffer): Double;
function tp_MedianGrouped(var B: tp_DBuffer;
  Interval: Double): Double;
function tp_Mode(var B: tp_DBuffer): Double;
function tp_Multimode(var B: tp_DBuffer;
  var ModesOut: tp_DBuffer): Boolean;
function tp_HarmonicMean(var B: tp_DBuffer): Double;
function tp_GeometricMean(var B: tp_DBuffer): Double;
function tp_Variance(var B: tp_DBuffer): Double;
function tp_Pvariance(var B: tp_DBuffer): Double;
function tp_Stdev(var B: tp_DBuffer): Double;
function tp_Pstdev(var B: tp_DBuffer): Double;
function tp_Covariance(var X: tp_DBuffer; var Y: tp_DBuffer): Double;
function tp_PCovariance(var X: tp_DBuffer; var Y: tp_DBuffer): Double;
function tp_Correlation(var X: tp_DBuffer; var Y: tp_DBuffer): Double;
function tp_CorrelationRanked(var X: tp_DBuffer;
  var Y: tp_DBuffer): Double;
function tp_Quantiles(var B: tp_DBuffer; N: LongInt;
  Inclusive: Boolean; var OutBuf: tp_DBuffer): Boolean;
function tp_LinearRegression(var X: tp_DBuffer; var Y: tp_DBuffer;
  Proportional: Boolean; var Slope: Double;
  var Intercept: Double): Boolean;

implementation

procedure BufInit(var B: tp_DBuffer);
begin
  B.Count := 0;
end;

function BufAppend(var B: tp_DBuffer; V: Double): Boolean;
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

procedure SortedCopy(var B: tp_DBuffer; var S: tp_DBuffer);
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

function SumProdBuf(var A: tp_DBuffer; var B: tp_DBuffer): Double;
var
  P: tp_DBuffer;
  I: Integer;
begin
  BufInit(P);
  for I := 0 to A.Count - 1 do
    BufAppend(P, A.Data[I] * B.Data[I]);
  SumProdBuf := tp_FsumBuf(P);
end;

function MeanValue(var B: tp_DBuffer): Double;
begin
  MeanValue := tp_FsumBuf(B) / B.Count;
end;

procedure Centered(var X: tp_DBuffer; var Y: tp_DBuffer;
  var DX: tp_DBuffer; var DY: tp_DBuffer);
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

function tp_Mean(var B: tp_DBuffer): Double;
begin
  tp_StatLastError := tp_SErrNone;
  if B.Count = 0 then
  begin
    tp_StatLastError := tp_SErrEmpty;
    tp_Mean := 0.0;
    Exit;
  end;
  tp_Mean := MeanValue(B);
end;

function tp_Median(var B: tp_DBuffer): Double;
var
  S: tp_DBuffer;
begin
  tp_StatLastError := tp_SErrNone;
  if B.Count = 0 then
  begin
    tp_StatLastError := tp_SErrEmpty;
    tp_Median := 0.0;
    Exit;
  end;
  SortedCopy(B, S);
  if (S.Count mod 2) = 1 then
    tp_Median := S.Data[S.Count div 2]
  else
    tp_Median := (S.Data[S.Count div 2 - 1] +
      S.Data[S.Count div 2]) / 2.0;
end;

function tp_MedianLow(var B: tp_DBuffer): Double;
var
  S: tp_DBuffer;
begin
  tp_StatLastError := tp_SErrNone;
  if B.Count = 0 then
  begin
    tp_StatLastError := tp_SErrEmpty;
    tp_MedianLow := 0.0;
    Exit;
  end;
  SortedCopy(B, S);
  if (S.Count mod 2) = 1 then
    tp_MedianLow := S.Data[S.Count div 2]
  else
    tp_MedianLow := S.Data[S.Count div 2 - 1];
end;

function tp_MedianHigh(var B: tp_DBuffer): Double;
var
  S: tp_DBuffer;
begin
  tp_StatLastError := tp_SErrNone;
  if B.Count = 0 then
  begin
    tp_StatLastError := tp_SErrEmpty;
    tp_MedianHigh := 0.0;
    Exit;
  end;
  SortedCopy(B, S);
  tp_MedianHigh := S.Data[S.Count div 2];
end;

function tp_MedianGrouped(var B: tp_DBuffer;
  Interval: Double): Double;
var
  S: tp_DBuffer;
  BB: tp_Buffer;
  N, I, J, CF, F: Integer;
  X, L: Double;
begin
  tp_StatLastError := tp_SErrNone;
  if B.Count = 0 then
  begin
    tp_StatLastError := tp_SErrEmpty;
    tp_MedianGrouped := 0.0;
    Exit;
  end;
  SortedCopy(B, S);
  N := S.Count;
  BB.Count := N;
  for I := 0 to N - 1 do
    BB.Data[I] := S.Data[I];
  X := S.Data[N div 2];
  I := tp_BisectLeft(BB, X, 0, -1);
  J := tp_BisectRight(BB, X, I, -1);
  L := X - Interval / 2.0;
  CF := I;
  F := J - I;
  tp_MedianGrouped := L + Interval * (N / 2.0 - CF) / F;
end;

function CountValue(var B: tp_DBuffer; V: Double): Integer;
var
  I, C: Integer;
begin
  C := 0;
  for I := 0 to B.Count - 1 do
    if B.Data[I] = V then
      Inc(C);
  CountValue := C;
end;

function tp_Multimode(var B: tp_DBuffer;
  var ModesOut: tp_DBuffer): Boolean;
var
  I, J, MaxCount, C: Integer;
  Seen: Boolean;
begin
  tp_StatLastError := tp_SErrNone;
  BufInit(ModesOut);
  if B.Count = 0 then
  begin
    tp_StatLastError := tp_SErrEmpty;
    tp_Multimode := False;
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
  tp_Multimode := True;
end;

function tp_Mode(var B: tp_DBuffer): Double;
var
  Modes: tp_DBuffer;
  Ok: Boolean;
begin
  Ok := tp_Multimode(B, Modes);
  if Modes.Count = 0 then
  begin
    tp_StatLastError := tp_SErrEmpty;
    tp_Mode := 0.0;
  end
  else
    tp_Mode := Modes.Data[0];
end;

function tp_HarmonicMean(var B: tp_DBuffer): Double;
var
  Recip: tp_DBuffer;
  I: Integer;
  Ok: Boolean;
begin
  tp_StatLastError := tp_SErrNone;
  if B.Count = 0 then
  begin
    tp_StatLastError := tp_SErrEmpty;
    tp_HarmonicMean := 0.0;
    Exit;
  end;
  BufInit(Recip);
  for I := 0 to B.Count - 1 do
  begin
    if B.Data[I] <= 0.0 then
    begin
      tp_StatLastError := tp_SErrDomain;
      tp_HarmonicMean := 0.0;
      Exit;
    end;
    Ok := BufAppend(Recip, 1.0 / B.Data[I]);
  end;
  tp_HarmonicMean := B.Count / tp_FsumBuf(Recip);
end;

function tp_GeometricMean(var B: tp_DBuffer): Double;
var
  Logs: tp_DBuffer;
  I: Integer;
  Ok: Boolean;
begin
  tp_StatLastError := tp_SErrNone;
  if B.Count = 0 then
  begin
    tp_StatLastError := tp_SErrEmpty;
    tp_GeometricMean := 0.0;
    Exit;
  end;
  BufInit(Logs);
  for I := 0 to B.Count - 1 do
  begin
    if B.Data[I] < 0.0 then
    begin
      tp_StatLastError := tp_SErrDomain;
      tp_GeometricMean := 0.0;
      Exit;
    end;
    if B.Data[I] = 0.0 then
    begin
      tp_GeometricMean := 0.0;
      Exit;
    end;
    Ok := BufAppend(Logs, Ln(B.Data[I]));
  end;
  tp_GeometricMean := Exp(tp_FsumBuf(Logs) / B.Count);
end;

procedure SumSquares(var B: tp_DBuffer; var SS: Double);
var
  Dev: tp_DBuffer;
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
  SS := tp_FsumBuf(Dev);
end;

function tp_Variance(var B: tp_DBuffer): Double;
var
  SS: Double;
begin
  tp_StatLastError := tp_SErrNone;
  if B.Count < 2 then
  begin
    tp_StatLastError := tp_SErrTwoPoints;
    tp_Variance := 0.0;
    Exit;
  end;
  SumSquares(B, SS);
  tp_Variance := SS / (B.Count - 1);
end;

function tp_Pvariance(var B: tp_DBuffer): Double;
var
  SS: Double;
begin
  tp_StatLastError := tp_SErrNone;
  if B.Count < 1 then
  begin
    tp_StatLastError := tp_SErrEmpty;
    tp_Pvariance := 0.0;
    Exit;
  end;
  SumSquares(B, SS);
  tp_Pvariance := SS / B.Count;
end;

function tp_Stdev(var B: tp_DBuffer): Double;
begin
  tp_Stdev := Sqrt(tp_Variance(B));
  if tp_StatLastError <> tp_SErrNone then
    tp_Stdev := 0.0;
end;

function tp_Pstdev(var B: tp_DBuffer): Double;
begin
  tp_Pstdev := Sqrt(tp_Pvariance(B));
  if tp_StatLastError <> tp_SErrNone then
    tp_Pstdev := 0.0;
end;

function CovCommon(var X: tp_DBuffer; var Y: tp_DBuffer;
  Population: Boolean): Double;
var
  DX, DY: tp_DBuffer;
  Denom: Integer;
begin
  tp_StatLastError := tp_SErrNone;
  if X.Count <> Y.Count then
  begin
    tp_StatLastError := tp_SErrLengthMismatch;
    CovCommon := 0.0;
    Exit;
  end;
  if X.Count < 2 then
  begin
    tp_StatLastError := tp_SErrTwoPoints;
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

function tp_Covariance(var X: tp_DBuffer; var Y: tp_DBuffer): Double;
begin
  tp_Covariance := CovCommon(X, Y, False);
end;

function tp_PCovariance(var X: tp_DBuffer; var Y: tp_DBuffer): Double;
begin
  tp_PCovariance := CovCommon(X, Y, True);
end;

procedure RankData(var X: tp_DBuffer; var Ranks: tp_DBuffer);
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

function CorrCommon(var X: tp_DBuffer; var Y: tp_DBuffer;
  Ranked: Boolean): Double;
var
  DX, DY, RX, RY: tp_DBuffer;
  SXY, SXX, SYY: Double;
begin
  tp_StatLastError := tp_SErrNone;
  if X.Count <> Y.Count then
  begin
    tp_StatLastError := tp_SErrLengthMismatch;
    CorrCommon := 0.0;
    Exit;
  end;
  if X.Count < 2 then
  begin
    tp_StatLastError := tp_SErrTwoPoints;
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
    tp_StatLastError := tp_SErrConstant;
    CorrCommon := 0.0;
    Exit;
  end;
  CorrCommon := SXY / Sqrt(SXX * SYY);
end;

function tp_Correlation(var X: tp_DBuffer; var Y: tp_DBuffer): Double;
begin
  tp_Correlation := CorrCommon(X, Y, False);
end;

function tp_CorrelationRanked(var X: tp_DBuffer;
  var Y: tp_DBuffer): Double;
begin
  tp_CorrelationRanked := CorrCommon(X, Y, True);
end;

function tp_Quantiles(var B: tp_DBuffer; N: LongInt;
  Inclusive: Boolean; var OutBuf: tp_DBuffer): Boolean;
var
  S: tp_DBuffer;
  LD, M, I, J, Delta: Integer;
  NN: Integer;
  Ok: Boolean;
begin
  BufInit(OutBuf);
  tp_StatLastError := tp_SErrNone;
  if N < 1 then
  begin
    tp_StatLastError := tp_SErrQuantiles;
    tp_Quantiles := False;
    Exit;
  end;
  NN := Integer(N);
  SortedCopy(B, S);
  LD := S.Count;
  if LD < 2 then
  begin
    tp_StatLastError := tp_SErrQuantiles;
    tp_Quantiles := False;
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
  tp_Quantiles := True;
end;

function tp_LinearRegression(var X: tp_DBuffer; var Y: tp_DBuffer;
  Proportional: Boolean; var Slope: Double;
  var Intercept: Double): Boolean;
var
  DX, DY: tp_DBuffer;
  SXY, SXX, Xbar, Ybar: Double;
begin
  tp_StatLastError := tp_SErrNone;
  Slope := 0.0;
  Intercept := 0.0;
  if X.Count <> Y.Count then
  begin
    tp_StatLastError := tp_SErrLengthMismatch;
    tp_LinearRegression := False;
    Exit;
  end;
  if X.Count < 2 then
  begin
    tp_StatLastError := tp_SErrTwoPoints;
    tp_LinearRegression := False;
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
    tp_StatLastError := tp_SErrConstant;
    tp_LinearRegression := False;
    Exit;
  end;
  Slope := SXY / SXX;
  if Proportional then
    Intercept := 0.0
  else
    Intercept := Ybar - Slope * Xbar;
  tp_LinearRegression := True;
end;

end.
