unit NumpyRandom;

{ NumpyRandom - the random numbers of numpy.random.RandomState.

  scikit-learn, Optuna and NGBoost draw their numbers from this older
  generator of NumPy. It is the same Mersenne Twister as Python's own
  random module, so RandomX does the work, but NumPy sets it up from a seed
  in another way and turns its bits into whole numbers in another way:

    NumpyRandom.Seed(R, 42);
    Order := NumpyRandom.Permutation(R, 10);

  gives what numpy.random.RandomState(42).permutation(10) gives.

  Written after the documented behaviour and checked against NumPy 2.5; no
  source is translated here.

  Not here: numpy.random.default_rng, which uses another generator.

  Goldens: src/machinelearning_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, RandomX;

type
  ENumpyRandomError = class(EArgumentException);
  TNumpyRandom = RandomX.TRandomState;
  TDoubleArray = PyTypes.TDoubleArray;
  TIntArray = PyTypes.TIntArray;

{ RandomState(Value) }
procedure Seed(var R: TNumpyRandom; Value: UInt32);
function NextUInt32(var R: TNumpyRandom): UInt32;
{ random_sample: at least 0, below 1 }
function RandomSample(var R: TNumpyRandom): Double;
function Uniform(var R: TNumpyRandom; Low, High: Double): Double;
{ randint: at least Low, below High }
function RandInt(var R: TNumpyRandom; Low, High: Int64): Int64;
function RandInts(var R: TNumpyRandom; Low, High: Int64;
  Count: Integer): TIntArray;
{ standard_normal }
function StandardNormal(var R: TNumpyRandom): Double;
function Normal(var R: TNumpyRandom; Mean, StdDev: Double): Double;
procedure Shuffle(var R: TNumpyRandom; var A: TIntArray);
{ The numbers 0 to Count - 1 in a random order }
function Permutation(var R: TNumpyRandom; Count: Integer): TIntArray;
{ choice(Count, Size, replace=False) }
function ChoiceDistinct(var R: TNumpyRandom; Count, Size: Integer): TIntArray;
{ choice(len(P), Size, p=P): indices, drawn with these probabilities }
function ChoiceWeighted(var R: TNumpyRandom; const P: TDoubleArray;
  Size: Integer): TIntArray;
{ sklearn.utils.random.sample_without_replacement(Count, Size) }
function SampleDistinct(var R: TNumpyRandom; Count, Size: Integer): TIntArray;

implementation

uses
  Math;

procedure Seed(var R: TNumpyRandom; Value: UInt32);
var
  I: Integer;
begin
  { the start of the Mersenne Twister as numpy does it, not as Python does }
  R.MT[0] := Value;
  for I := 1 to High(R.MT) do
    R.MT[I] := UInt32((UInt64(1812433253) *
      UInt64(R.MT[I - 1] xor (R.MT[I - 1] shr 30)) + UInt64(I))
      and UInt64($FFFFFFFF));
  { all numbers count as used, so the first draw makes new ones }
  R.Index := Length(R.MT);
  { no normal number is kept yet }
  R.GaussNext := 0.0;
  R.HasGaussNext := False;
end;

function NextUInt32(var R: TNumpyRandom): UInt32;
begin
  Result := UInt32(RandomX.GetRandBits(R, 32));
end;

function RandomSample(var R: TNumpyRandom): Double;
begin
  Result := RandomX.Random(R);
end;

function Uniform(var R: TNumpyRandom; Low, High: Double): Double;
begin
  Result := Low + (High - Low) * RandomX.Random(R);
end;

{ A number from 0 to Largest: as many bits as needed, drawn until they fit }
function BoundedMasked(var R: TNumpyRandom; Largest: UInt64): UInt64;
var
  Mask: UInt64;
begin
  if Largest = 0 then
    Exit(0);
  { fill all bits below the highest one: 100 becomes 127 }
  Mask := Largest;
  Mask := Mask or (Mask shr 1);
  Mask := Mask or (Mask shr 2);
  Mask := Mask or (Mask shr 4);
  Mask := Mask or (Mask shr 8);
  Mask := Mask or (Mask shr 16);
  Mask := Mask or (Mask shr 32);
  if Largest <= UInt64($FFFFFFFF) then
    { a number that is too large is thrown away, so that all stay equally
      likely }
    repeat
      Result := UInt64(NextUInt32(R)) and Mask;
    until Result <= Largest
  else
    repeat
      Result := UInt64(NextUInt32(R)) shl 32;
      Result := (Result or UInt64(NextUInt32(R))) and Mask;
    until Result <= Largest;
end;

function RandInt(var R: TNumpyRandom; Low, High: Int64): Int64;  { entry point }
begin
  if Low >= High then
    raise ENumpyRandomError.Create('low >= high');
  { High itself does not occur }
  Result := Low + Int64(BoundedMasked(R, UInt64(High - Low - 1)));
end;

function RandInts(var R: TNumpyRandom; Low, High: Int64;
  Count: Integer): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Result[I] := RandInt(R, Low, High);
end;

function StandardNormal(var R: TNumpyRandom): Double;
var
  X1, X2, Square, F: Double;
begin
  { the numbers come in pairs; the second one was kept }
  if R.HasGaussNext then
  begin
    Result := R.GaussNext;
    R.GaussNext := 0.0;
    R.HasGaussNext := False;
    Exit;
  end;
  { a random point in the circle with radius 1 (Marsaglia) }
  repeat
    X1 := 2.0 * RandomX.Random(R) - 1.0;
    X2 := 2.0 * RandomX.Random(R) - 1.0;
    Square := X1 * X1 + X2 * X2;
  until (Square < 1.0) and (Square <> 0.0);
  { this factor turns the point into two independent normal numbers }
  F := Sqrt(-2.0 * Ln(Square) / Square);
  R.GaussNext := F * X1;
  R.HasGaussNext := True;
  Result := F * X2;
end;

function Normal(var R: TNumpyRandom; Mean, StdDev: Double): Double;
begin
  Result := Mean + StdDev * StandardNormal(R);
end;

procedure Shuffle(var R: TNumpyRandom; var A: TIntArray);
var
  I, J, Held: Integer;
begin
  { from the end, each value changes places with a random one before it or
    itself }
  for I := High(A) downto 1 do
  begin
    J := Integer(BoundedMasked(R, UInt64(I)));
    Held := A[I];
    A[I] := A[J];
    A[J] := Held;
  end;
end;

function Permutation(var R: TNumpyRandom; Count: Integer): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Result[I] := I;
  Shuffle(R, Result);
end;

procedure CheckSize(Count, Size: Integer);
begin
  if (Size < 0) or (Size > Count) then
    raise ENumpyRandomError.Create(
      'cannot take a larger sample than population when replace is False');
end;

function ChoiceDistinct(var R: TNumpyRandom; Count, Size: Integer):
  TIntArray;  { entry point }
begin
  CheckSize(Count, Size);
  { the first Size values of a random order }
  Result := Permutation(R, Count);
  SetLength(Result, Size);
end;

function ChoiceWeighted(var R: TNumpyRandom; const P: TDoubleArray;
  Size: Integer): TIntArray;  { entry point }
var
  Sums: TDoubleArray;
  Total, X: Double;
  I, Low, High, Middle: Integer;
begin
  if Length(P) = 0 then
    raise ENumpyRandomError.Create('a must be greater than 0');
  Sums := nil;
  SetLength(Sums, Length(P));
  Total := 0.0;
  for I := 0 to System.High(P) do
  begin
    { also refuses NaN }
    if not (P[I] >= 0.0) then
      raise ENumpyRandomError.Create('probabilities are not non-negative');
    Total := Total + P[I];
    Sums[I] := Total;
  end;
  { a small rounding error is allowed }
  if not (Abs(Total - 1.0) < 1e-6) then
    raise ENumpyRandomError.Create('probabilities do not sum to 1');
  { now the last sum is exactly 1 }
  for I := 0 to System.High(Sums) do
    Sums[I] := Sums[I] / Total;
  Result := nil;
  SetLength(Result, Size);
  for I := 0 to Size - 1 do
  begin
    X := RandomX.Random(R);
    { the first sum above X }
    Low := 0;
    High := System.High(Sums);
    while Low < High do
    begin
      Middle := (Low + High) div 2;
      if Sums[Middle] <= X then
        Low := Middle + 1
      else
        High := Middle;
    end;
    Result[I] := Low;
  end;
end;

function SampleDistinct(var R: TNumpyRandom; Count, Size: Integer):
  TIntArray;  { entry point }
var
  Used: array of Boolean;
  Ratio: Double;
  I, J: Integer;
begin
  CheckSize(Count, Size);
  Result := nil;
  if Size = 0 then
    Exit;
  Ratio := Size / Count;
  { the methods and limits are those of sklearn.utils.random }
  if (Ratio > 0.01) and (Ratio < 0.99) then
    Exit(ChoiceDistinct(R, Count, Size));
  SetLength(Result, Size);
  { few of many: draw again when a number was taken before }
  if Ratio < 0.2 then
  begin
    Used := nil;
    SetLength(Used, Count);
    for I := 0 to Size - 1 do
    begin
      repeat
        J := RandInt(R, 0, Count);
      until not Used[J];
      Used[J] := True;
      Result[I] := J;
    end;
    Exit;
  end;
  { nearly all: a reservoir, in which later numbers replace earlier ones }
  for I := 0 to Size - 1 do
    Result[I] := I;
  for I := Size to Count - 1 do
  begin
    J := RandInt(R, 0, I + 1);
    if J < Size then
      Result[J] := I;
  end;
end;

end.
