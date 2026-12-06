unit mac_statistics;

{ mac_statistics - Macintosh Pascal dialect statistics subset (M9).

  Down-port subset of units/fpc/Statistics/Statistics.pas (itself a
  port of CPython Lib/statistics.py, 3.12 branch SHA 40533a4) over
  mac_DBuffer (256 elements) and mac_mathx summation. Implements
  mean, median/low/high/grouped, mode/multimode, harmonic and
  geometric means, variance/pvariance/stdev/pstdev (two-pass float
  algorithm — documented deviation from the FPC unit's exact
  rational inner sums), quantiles (exclusive/inclusive formulas
  transliterated), covariance/pcovariance, Pearson and Spearman
  correlation, and linear regression (both modes). NormalDist is
  a documented gap in this subset.

  Errors set mac_StatLastError and return 0.0/False:
    1 = no data (empty)
    2 = at least two data points required
    3 = constant input / x is constant
    4 = domain (non-positive data for harmonic/geometric mean)
    5 = mismatched input lengths
    6 = quantiles: n must be at least 1 / at least two points

  Verified here by compiling and running with FPC in macpas mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode macpas}

interface

uses mac_mathx, mac_bisect;

const
  mac_SErrNone = 0;
  mac_SErrEmpty = 1;
  mac_SErrTwoPoints = 2;
  mac_SErrConstant = 3;
  mac_SErrDomain = 4;
  mac_SErrLengthMismatch = 5;
  mac_SErrQuantiles = 6;

var
  mac_StatLastError: Integer;

function mac_Mean(var B: mac_DBuffer): Double;
function mac_Median(var B: mac_DBuffer): Double;
function mac_MedianLow(var B: mac_DBuffer): Double;
function mac_MedianHigh(var B: mac_DBuffer): Double;
function mac_MedianGrouped(var B: mac_DBuffer;
  Interval: Double): Double;
function mac_Mode(var B: mac_DBuffer): Double;
function mac_Multimode(var B: mac_DBuffer;
  var ModesOut: mac_DBuffer): Boolean;
function mac_HarmonicMean(var B: mac_DBuffer): Double;
function mac_GeometricMean(var B: mac_DBuffer): Double;
function mac_Variance(var B: mac_DBuffer): Double;
function mac_Pvariance(var B: mac_DBuffer): Double;
function mac_Stdev(var B: mac_DBuffer): Double;
function mac_Pstdev(var B: mac_DBuffer): Double;
function mac_Covariance(var X: mac_DBuffer; var Y: mac_DBuffer): Double;
function mac_PCovariance(var X: mac_DBuffer; var Y: mac_DBuffer): Double;
function mac_Correlation(var X: mac_DBuffer; var Y: mac_DBuffer): Double;
function mac_CorrelationRanked(var X: mac_DBuffer;
  var Y: mac_DBuffer): Double;
function mac_Quantiles(var B: mac_DBuffer; N: LongInt;
  Inclusive: Boolean; var OutBuf: mac_DBuffer): Boolean;
function mac_LinearRegression(var X: mac_DBuffer; var Y: mac_DBuffer;
  Proportional: Boolean; var Slope: Double;
  var Intercept: Double): Boolean;

implementation

procedure BufInit(var B: mac_DBuffer);
begin
  B.Count := 0;
end;

function BufAppend(var B: mac_DBuffer; V: Double): Boolean;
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

procedure SortedCopy(var B: mac_DBuffer; var S: mac_DBuffer);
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

function SumProdBuf(var A: mac_DBuffer; var B: mac_DBuffer): Double;
var
  P: mac_DBuffer;
  I: Integer;
begin
  BufInit(P);
  for I := 0 to A.Count - 1 do
    BufAppend(P, A.Data[I] * B.Data[I]);
  SumProdBuf := mac_FsumBuf(P);
end;

function MeanValue(var B: mac_DBuffer): Double;
begin
  MeanValue := mac_FsumBuf(B) / B.Count;
end;

procedure Centered(var X: mac_DBuffer; var Y: mac_DBuffer;
  var DX: mac_DBuffer; var DY: mac_DBuffer);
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

function mac_Mean(var B: mac_DBuffer): Double;
begin
  mac_StatLastError := mac_SErrNone;
  if B.Count = 0 then
  begin
    mac_StatLastError := mac_SErrEmpty;
    mac_Mean := 0.0;
    Exit;
  end;
  mac_Mean := MeanValue(B);
end;

function mac_Median(var B: mac_DBuffer): Double;
var
  S: mac_DBuffer;
begin
  mac_StatLastError := mac_SErrNone;
  if B.Count = 0 then
  begin
    mac_StatLastError := mac_SErrEmpty;
    mac_Median := 0.0;
    Exit;
  end;
  SortedCopy(B, S);
  if (S.Count mod 2) = 1 then
    mac_Median := S.Data[S.Count div 2]
  else
    mac_Median := (S.Data[S.Count div 2 - 1] +
      S.Data[S.Count div 2]) / 2.0;
end;

function mac_MedianLow(var B: mac_DBuffer): Double;
var
  S: mac_DBuffer;
begin
  mac_StatLastError := mac_SErrNone;
  if B.Count = 0 then
  begin
    mac_StatLastError := mac_SErrEmpty;
    mac_MedianLow := 0.0;
    Exit;
  end;
  SortedCopy(B, S);
  if (S.Count mod 2) = 1 then
    mac_MedianLow := S.Data[S.Count div 2]
  else
    mac_MedianLow := S.Data[S.Count div 2 - 1];
end;

function mac_MedianHigh(var B: mac_DBuffer): Double;
var
  S: mac_DBuffer;
begin
  mac_StatLastError := mac_SErrNone;
  if B.Count = 0 then
  begin
    mac_StatLastError := mac_SErrEmpty;
    mac_MedianHigh := 0.0;
    Exit;
  end;
  SortedCopy(B, S);
  mac_MedianHigh := S.Data[S.Count div 2];
end;

function mac_MedianGrouped(var B: mac_DBuffer;
  Interval: Double): Double;
var
  S: mac_DBuffer;
  BB: mac_Buffer;
  N, I, J, CF, F: Integer;
  X, L: Double;
begin
  mac_StatLastError := mac_SErrNone;
  if B.Count = 0 then
  begin
    mac_StatLastError := mac_SErrEmpty;
    mac_MedianGrouped := 0.0;
    Exit;
  end;
  SortedCopy(B, S);
  N := S.Count;
  BB.Count := N;
  for I := 0 to N - 1 do
    BB.Data[I] := S.Data[I];
  X := S.Data[N div 2];
  I := mac_BisectLeft(BB, X, 0, -1, nil);
  J := mac_BisectRight(BB, X, I, -1, nil);
  L := X - Interval / 2.0;
  CF := I;
  F := J - I;
  mac_MedianGrouped := L + Interval * (N / 2.0 - CF) / F;
end;

function CountValue(var B: mac_DBuffer; V: Double): Integer;
var
  I, C: Integer;
begin
  C := 0;
  for I := 0 to B.Count - 1 do
    if B.Data[I] = V then
      Inc(C);
  CountValue := C;
end;

function mac_Multimode(var B: mac_DBuffer;
  var ModesOut: mac_DBuffer): Boolean;
var
  I, J, MaxCount, C: Integer;
  Seen: Boolean;
begin
  mac_StatLastError := mac_SErrNone;
  BufInit(ModesOut);
  if B.Count = 0 then
  begin
    mac_StatLastError := mac_SErrEmpty;
    mac_Multimode := False;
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
  mac_Multimode := True;
end;

function mac_Mode(var B: mac_DBuffer): Double;
var
  Modes: mac_DBuffer;
  Ok: Boolean;
begin
  Ok := mac_Multimode(B, Modes);
  if Modes.Count = 0 then
  begin
    mac_StatLastError := mac_SErrEmpty;
    mac_Mode := 0.0;
  end
  else
    mac_Mode := Modes.Data[0];
end;

function mac_HarmonicMean(var B: mac_DBuffer): Double;
var
  Recip: mac_DBuffer;
  I: Integer;
  Ok: Boolean;
begin
  mac_StatLastError := mac_SErrNone;
  if B.Count = 0 then
  begin
    mac_StatLastError := mac_SErrEmpty;
    mac_HarmonicMean := 0.0;
    Exit;
  end;
  BufInit(Recip);
  for I := 0 to B.Count - 1 do
  begin
    if B.Data[I] <= 0.0 then
    begin
      mac_StatLastError := mac_SErrDomain;
      mac_HarmonicMean := 0.0;
      Exit;
    end;
    Ok := BufAppend(Recip, 1.0 / B.Data[I]);
  end;
  mac_HarmonicMean := B.Count / mac_FsumBuf(Recip);
end;

function mac_GeometricMean(var B: mac_DBuffer): Double;
var
  Logs: mac_DBuffer;
  I: Integer;
  Ok: Boolean;
begin
  mac_StatLastError := mac_SErrNone;
  if B.Count = 0 then
  begin
    mac_StatLastError := mac_SErrEmpty;
    mac_GeometricMean := 0.0;
    Exit;
  end;
  BufInit(Logs);
  for I := 0 to B.Count - 1 do
  begin
    if B.Data[I] < 0.0 then
    begin
      mac_StatLastError := mac_SErrDomain;
      mac_GeometricMean := 0.0;
      Exit;
    end;
    if B.Data[I] = 0.0 then
    begin
      mac_GeometricMean := 0.0;
      Exit;
    end;
    Ok := BufAppend(Logs, Ln(B.Data[I]));
  end;
  mac_GeometricMean := Exp(mac_FsumBuf(Logs) / B.Count);
end;

procedure SumSquares(var B: mac_DBuffer; var SS: Double);
var
  Dev: mac_DBuffer;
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
  SS := mac_FsumBuf(Dev);
end;

function mac_Variance(var B: mac_DBuffer): Double;
var
  SS: Double;
begin
  mac_StatLastError := mac_SErrNone;
  if B.Count < 2 then
  begin
    mac_StatLastError := mac_SErrTwoPoints;
    mac_Variance := 0.0;
    Exit;
  end;
  SumSquares(B, SS);
  mac_Variance := SS / (B.Count - 1);
end;

function mac_Pvariance(var B: mac_DBuffer): Double;
var
  SS: Double;
begin
  mac_StatLastError := mac_SErrNone;
  if B.Count < 1 then
  begin
    mac_StatLastError := mac_SErrEmpty;
    mac_Pvariance := 0.0;
    Exit;
  end;
  SumSquares(B, SS);
  mac_Pvariance := SS / B.Count;
end;

function mac_Stdev(var B: mac_DBuffer): Double;
begin
  mac_Stdev := Sqrt(mac_Variance(B));
  if mac_StatLastError <> mac_SErrNone then
    mac_Stdev := 0.0;
end;

function mac_Pstdev(var B: mac_DBuffer): Double;
begin
  mac_Pstdev := Sqrt(mac_Pvariance(B));
  if mac_StatLastError <> mac_SErrNone then
    mac_Pstdev := 0.0;
end;

function CovCommon(var X: mac_DBuffer; var Y: mac_DBuffer;
  Population: Boolean): Double;
var
  DX, DY: mac_DBuffer;
  Denom: Integer;
begin
  mac_StatLastError := mac_SErrNone;
  if X.Count <> Y.Count then
  begin
    mac_StatLastError := mac_SErrLengthMismatch;
    CovCommon := 0.0;
    Exit;
  end;
  if X.Count < 2 then
  begin
    mac_StatLastError := mac_SErrTwoPoints;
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

function mac_Covariance(var X: mac_DBuffer; var Y: mac_DBuffer): Double;
begin
  mac_Covariance := CovCommon(X, Y, False);
end;

function mac_PCovariance(var X: mac_DBuffer; var Y: mac_DBuffer): Double;
begin
  mac_PCovariance := CovCommon(X, Y, True);
end;

procedure RankData(var X: mac_DBuffer; var Ranks: mac_DBuffer);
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

function CorrCommon(var X: mac_DBuffer; var Y: mac_DBuffer;
  Ranked: Boolean): Double;
var
  DX, DY, RX, RY: mac_DBuffer;
  SXY, SXX, SYY: Double;
begin
  mac_StatLastError := mac_SErrNone;
  if X.Count <> Y.Count then
  begin
    mac_StatLastError := mac_SErrLengthMismatch;
    CorrCommon := 0.0;
    Exit;
  end;
  if X.Count < 2 then
  begin
    mac_StatLastError := mac_SErrTwoPoints;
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
    mac_StatLastError := mac_SErrConstant;
    CorrCommon := 0.0;
    Exit;
  end;
  CorrCommon := SXY / Sqrt(SXX * SYY);
end;

function mac_Correlation(var X: mac_DBuffer; var Y: mac_DBuffer): Double;
begin
  mac_Correlation := CorrCommon(X, Y, False);
end;

function mac_CorrelationRanked(var X: mac_DBuffer;
  var Y: mac_DBuffer): Double;
begin
  mac_CorrelationRanked := CorrCommon(X, Y, True);
end;

function mac_Quantiles(var B: mac_DBuffer; N: LongInt;
  Inclusive: Boolean; var OutBuf: mac_DBuffer): Boolean;
var
  S: mac_DBuffer;
  LD, M, I, J, Delta: Integer;
  NN: Integer;
  Ok: Boolean;
begin
  BufInit(OutBuf);
  mac_StatLastError := mac_SErrNone;
  if N < 1 then
  begin
    mac_StatLastError := mac_SErrQuantiles;
    mac_Quantiles := False;
    Exit;
  end;
  NN := Integer(N);
  SortedCopy(B, S);
  LD := S.Count;
  if LD < 2 then
  begin
    mac_StatLastError := mac_SErrQuantiles;
    mac_Quantiles := False;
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
  mac_Quantiles := True;
end;

function mac_LinearRegression(var X: mac_DBuffer; var Y: mac_DBuffer;
  Proportional: Boolean; var Slope: Double;
  var Intercept: Double): Boolean;
var
  DX, DY: mac_DBuffer;
  SXY, SXX, Xbar, Ybar: Double;
begin
  mac_StatLastError := mac_SErrNone;
  Slope := 0.0;
  Intercept := 0.0;
  if X.Count <> Y.Count then
  begin
    mac_StatLastError := mac_SErrLengthMismatch;
    mac_LinearRegression := False;
    Exit;
  end;
  if X.Count < 2 then
  begin
    mac_StatLastError := mac_SErrTwoPoints;
    mac_LinearRegression := False;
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
    mac_StatLastError := mac_SErrConstant;
    mac_LinearRegression := False;
    Exit;
  end;
  Slope := SXY / SXX;
  if Proportional then
    Intercept := 0.0
  else
    Intercept := Ybar - Slope * Xbar;
  mac_LinearRegression := True;
end;

end.
