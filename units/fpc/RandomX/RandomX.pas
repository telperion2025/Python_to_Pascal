unit RandomX;

{ RandomX - Free Pascal port of Python's random module (Mersenne Twister).

  Translated from CPython Modules/_randommodule.c (the MT19937 core and
  seeding) and Lib/random.py (the Random class distributions), 3.12
  branch, SHA 40533a4, per the Python_to_Pascal doctrine: translate the
  source as closely as possible; documented behaviour fills gaps.
  Seeded streams are bit-identical to CPython for int/uint64 seeds:
  seed -> init_by_array of the absolute value's 32-bit chunks, exactly
  as random_seed does. See NOTICE.md for attribution and the change
  summary (PSF-2.0; full license text in LICENSE-PSF.txt).

  v0.1 scope / adaptations:
    - State is a plain record (TRandomState); record assignment is
      getstate()/setstate() (SetState validates the index range as
      CPython's setstate does). The gauss() cache lives in the state,
      mirroring Python's gauss_next, and is cleared by every Seed*.
    - Seeding: SeedInt/SeedUInt64 chunk the absolute seed into 32-bit
      little-endian words (CPython's int path). CPython's hash()-based
      path for float/str/bytes objects is exposed as SeedUInt64 of the
      already-computed size_t hash value (str/bytes hashes are
      per-process randomised in CPython, so reproducible only via the
      caller-supplied hash); SeedByWords is the init_by_array seam a
      future OS-entropy veneer (SeedNone/SystemRandom - not ported,
      portable core only) would use.
    - GetRandBits is limited to 64 bits (CPython returns arbitrary
      precision ints; a BigNum-backed version follows the BigNum unit).
    - sample(counts=...) validates each count >= 0 (CPython checks only
      the total; negative individual counts are pathological there).
    - Error mapping: CPython ValueError/IndexError/TypeError from the
      entry points below become ERandomError, with CPython 3.12's
      message strings where the source defines them.

  Layers: this unit is entirely portable core. The FPC veneer is deferred.
  Down-port seams:
    - open-array parameters -> pointer+count parameters
    - default parameter values -> explicit overloads
    - dynamic arrays (TDoubleArray/TByteArray) -> caller buffers + count
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  ERandomError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;
  TByteArray = PyTypes.TByteArray;

  { Complete generator state (CPython VERSION 3 getstate contents). }
  TRandomState = record
    MT: array[0..623] of UInt32;
    Index: Integer;
    GaussNext: Double;
    HasGaussNext: Boolean;
  end;

{ Seeding (mirror CPython random_seed chunking; clears gauss cache). }
procedure SeedInt(var State: TRandomState; Seed: Int64);
procedure SeedUInt64(var State: TRandomState; Seed: UInt64);
procedure SeedByWords(var State: TRandomState;
  const Words: array of UInt32);

{ Core generators. GetRandBits is limited to k <= 64 (see header). }
function Random(var State: TRandomState): Double;
function GetRandBits(var State: TRandomState; K: Integer): UInt64;
procedure RandBytes(var State: TRandomState; N: Integer;
  out Bytes: TByteArray);
function GetState(const State: TRandomState): TRandomState;
procedure SetState(var State: TRandomState; const Saved: TRandomState);

{ Integers. }
function RandBelow(var State: TRandomState; N: UInt64): UInt64;
function RandRange(var State: TRandomState; Stop: Int64): Int64;
function RandRange(var State: TRandomState; Start, Stop: Int64): Int64;
function RandRange(var State: TRandomState; Start, Stop,
  Step: Int64): Int64;
function RandInt(var State: TRandomState; A, B: Int64): Int64;

{ Sequences. }
function Choice(var State: TRandomState;
  const A: array of Double): Double;
procedure Shuffle(var State: TRandomState; var A: TDoubleArray);
procedure Sample(var State: TRandomState;
  const Population: array of Double; K: Integer; out Result: TDoubleArray);
procedure SampleCounts(var State: TRandomState;
  const Population: array of Double; const Counts: array of Int64;
  K: Integer; out Result: TDoubleArray);
procedure Choices(var State: TRandomState;
  const Population: array of Double; K: Integer; out Result: TDoubleArray);
procedure ChoicesWeights(var State: TRandomState;
  const Population, Weights: array of Double; K: Integer;
  out Result: TDoubleArray);
procedure ChoicesCumWeights(var State: TRandomState;
  const Population, CumWeights: array of Double; K: Integer;
  out Result: TDoubleArray);

{ Distributions. }
function Uniform(var State: TRandomState; A, B: Double): Double;
function Triangular(var State: TRandomState; Low, High: Double): Double;
function Triangular(var State: TRandomState; Low, High,
  Mode: Double): Double;
function Normalvariate(var State: TRandomState;
  Mu: Double = 0.0; Sigma: Double = 1.0): Double;
function Gauss(var State: TRandomState;
  Mu: Double = 0.0; Sigma: Double = 1.0): Double;
function Lognormvariate(var State: TRandomState;
  Mu, Sigma: Double): Double;
function Expovariate(var State: TRandomState;
  Lambd: Double = 1.0): Double;
function Vonmisesvariate(var State: TRandomState;
  Mu, Kappa: Double): Double;
function Gammavariate(var State: TRandomState;
  Alpha, Beta: Double): Double;
function Betavariate(var State: TRandomState;
  Alpha, Beta: Double): Double;
function Binomialvariate(var State: TRandomState;
  N: Integer; P: Double): Int64;
function Paretovariate(var State: TRandomState; Alpha: Double): Double;
function Weibullvariate(var State: TRandomState;
  Alpha, Beta: Double): Double;

implementation

uses
  Bisect, MathX;

// ---- Private MT19937 core (_randommodule.c) --------------------------

const
  MTN = 624;
  MTM = 397;
  MatrixA: UInt32 = $9908B0DF;
  UpperMask: UInt32 = $80000000;
  LowerMask: UInt32 = $7FFFFFFF;

procedure InitGenRand(var State: TRandomState; S: UInt32);
var
  I: Integer;
begin
  State.MT[0] := S;
  for I := 1 to MTN - 1 do
    State.MT[I] := UInt32(UInt64(1812433253) *
      (UInt64(State.MT[I - 1] xor (State.MT[I - 1] shr 30))) +
      UInt64(I));
  State.Index := MTN;
end;

procedure InitByArray(var State: TRandomState;
  const Key: array of UInt32);
var
  I, J, K, KeyLen: Integer;
begin
  InitGenRand(State, 19650218);
  KeyLen := Length(Key);
  I := 1;
  J := 0;
  K := MTN;
  if KeyLen > K then
    K := KeyLen;
  while K > 0 do
  begin
    State.MT[I] := UInt32((UInt64(State.MT[I]) xor
      (UInt64(State.MT[I - 1] xor (State.MT[I - 1] shr 30)) *
      UInt64(1664525))) + UInt64(Key[J]) + UInt64(J));
    Inc(I);
    Inc(J);
    if I >= MTN then
    begin
      State.MT[0] := State.MT[MTN - 1];
      I := 1;
    end;
    if J >= KeyLen then
      J := 0;
    Dec(K);
  end;
  for K := MTN - 1 downto 1 do
  begin
    State.MT[I] := UInt32((UInt64(State.MT[I]) xor
      (UInt64(State.MT[I - 1] xor (State.MT[I - 1] shr 30)) *
      UInt64(1566083941))) - UInt64(I));
    Inc(I);
    if I >= MTN then
    begin
      State.MT[0] := State.MT[MTN - 1];
      I := 1;
    end;
  end;
  State.MT[0] := UInt32($80000000);
end;

procedure Twist(var State: TRandomState);
var
  KK: Integer;
  Y: UInt32;
  Mag: UInt32;
begin
  for KK := 0 to MTN - MTM - 1 do
  begin
    Y := (State.MT[KK] and UpperMask) or
      (State.MT[KK + 1] and LowerMask);
    if (Y and 1) <> 0 then
      Mag := MatrixA
    else
      Mag := 0;
    State.MT[KK] := State.MT[KK + MTM] xor (Y shr 1) xor Mag;
  end;
  for KK := MTN - MTM to MTN - 2 do
  begin
    Y := (State.MT[KK] and UpperMask) or
      (State.MT[KK + 1] and LowerMask);
    if (Y and 1) <> 0 then
      Mag := MatrixA
    else
      Mag := 0;
    State.MT[KK] := State.MT[KK + MTM - MTN] xor (Y shr 1) xor Mag;
  end;
  Y := (State.MT[MTN - 1] and UpperMask) or
    (State.MT[0] and LowerMask);
  if (Y and 1) <> 0 then
    Mag := MatrixA
  else
    Mag := 0;
  State.MT[MTN - 1] := State.MT[MTM - 1] xor (Y shr 1) xor Mag;
  State.Index := 0;
end;

function GenRandUInt32(var State: TRandomState): UInt32;
var
  Y: UInt32;
begin
  if State.Index >= MTN then
    Twist(State);
  Y := State.MT[State.Index];
  Inc(State.Index);
  Y := Y xor (Y shr 11);
  Y := Y xor ((Y shl 7) and UInt32($9D2C5680));
  Y := Y xor ((Y shl 15) and UInt32($EFC60000));
  Y := Y xor (Y shr 18);
  Result := Y;
end;

function Magnitude(X: Int64): UInt64;
begin
  if X >= 0 then
    Result := UInt64(X)
  else
    Result := UInt64(-(X + 1)) + 1;
end;

procedure SeedFromUInt64(var State: TRandomState; V: UInt64);
var
  Key: array of UInt32 = nil;
  W: UInt64;
begin
  W := V;
  if W = 0 then
  begin
    SetLength(Key, 1);
    Key[0] := 0;
  end
  else
  begin
    while W > 0 do
    begin
      SetLength(Key, Length(Key) + 1);
      Key[High(Key)] := UInt32(W and UInt64($FFFFFFFF));
      W := W shr 32;
    end;
  end;
  InitByArray(State, Key);
  State.HasGaussNext := False;
  State.GaussNext := 0.0;
end;

function BitLength64(V: UInt64): Integer;
begin
  Result := 0;
  while V <> 0 do
  begin
    Inc(Result);
    V := V shr 1;
  end;
end;

// ---- Seeding ----------------------------------------------------------

procedure SeedInt(var State: TRandomState; Seed: Int64);
begin
  SeedFromUInt64(State, Magnitude(Seed));
end;

procedure SeedUInt64(var State: TRandomState; Seed: UInt64);
begin
  SeedFromUInt64(State, Seed);
end;

procedure SeedByWords(var State: TRandomState;
  const Words: array of UInt32);
begin
  if Length(Words) = 0 then
    raise ERandomError.Create('seed words must not be empty');
  InitByArray(State, Words);
  State.HasGaussNext := False;
  State.GaussNext := 0.0;
end;

// ---- Core generators ----------------------------------------------------

function Random(var State: TRandomState): Double;
var
  A, B: UInt32;
  AD, BD: Double;
begin
  A := GenRandUInt32(State) shr 5;
  B := GenRandUInt32(State) shr 6;
  { Explicit Double temporaries: FPC otherwise evaluates
    UInt32 * float-constant in Single precision, losing bits. }
  AD := A;
  BD := B;
  Result := (AD * 67108864.0 + BD) * (1.0 / 9007199254740992.0);
end;

function GetRandBits(var State: TRandomState; K: Integer): UInt64;
var
  Lo, Hi: UInt32;
begin
  if K < 0 then
    raise ERandomError.Create('number of bits must be non-negative');
  if K = 0 then
  begin
    Result := 0;
    Exit;
  end;
  if K > 64 then
    raise ERandomError.Create(
      'getrandbits limited to 64 bits in the core port (BigNum deferred)');
  if K <= 32 then
  begin
    Result := GenRandUInt32(State) shr (32 - K);
    Exit;
  end;
  Lo := GenRandUInt32(State);
  Hi := GenRandUInt32(State) shr (64 - K);
  Result := UInt64(Lo) or (UInt64(Hi) shl 32);
end;

procedure RandBytes(var State: TRandomState; N: Integer;
  out Bytes: TByteArray);
var
  Words, I, Remaining, Tmp: Integer;
  R: UInt32;
begin
  Bytes := nil;
  if N < 0 then
    raise ERandomError.Create('number of bits must be non-negative');
  if N = 0 then
    Exit;
  SetLength(Bytes, N);
  Words := (N + 3) div 4;
  Remaining := N * 8;
  for I := 0 to Words - 1 do
  begin
    R := GenRandUInt32(State);
    if Remaining < 32 then
      R := R shr (32 - Remaining);
    Tmp := I * 4;
    Bytes[Tmp] := Byte(R and $FF);
    if Tmp + 1 < N then
      Bytes[Tmp + 1] := Byte((R shr 8) and $FF);
    if Tmp + 2 < N then
      Bytes[Tmp + 2] := Byte((R shr 16) and $FF);
    if Tmp + 3 < N then
      Bytes[Tmp + 3] := Byte((R shr 24) and $FF);
    Remaining := Remaining - 32;
  end;
end;

function GetState(const State: TRandomState): TRandomState;
begin
  Result := State;
end;

procedure SetState(var State: TRandomState; const Saved: TRandomState);
begin
  if (Saved.Index < 0) or (Saved.Index > MTN) then
    raise ERandomError.Create('invalid state');
  State := Saved;
end;

// ---- Integers -------------------------------------------------------------

function RandBelow(var State: TRandomState; N: UInt64): UInt64;
var
  K: Integer;
begin
  if N = 0 then
    raise ERandomError.Create('randbelow argument must be positive');
  K := BitLength64(N);
  Result := GetRandBits(State, K);
  while Result >= N do
    Result := GetRandBits(State, K);
end;

function RandRange(var State: TRandomState; Stop: Int64): Int64;
begin
  if Stop <= 0 then
    raise ERandomError.Create('empty range for randrange()');
  Result := Int64(RandBelow(State, UInt64(Stop)));
end;

function RandRange(var State: TRandomState; Start, Stop: Int64): Int64;
var
  Width: UInt64;
begin
  if Stop <= Start then
    raise ERandomError.Create(Format(
      'empty range in randrange(%d, %d)', [Start, Stop]));
  Width := UInt64(Stop) - UInt64(Start);
  {$push}{$OVERFLOWCHECKS OFF}
  Result := Int64(UInt64(Start) + RandBelow(State, Width));
  {$pop}
end;

function RandRange(var State: TRandomState; Start, Stop,
  Step: Int64): Int64;
var
  Width, StepAbs, N: UInt64;
begin
  if Step = 0 then
    raise ERandomError.Create('zero step for randrange()');
  if Step > 0 then
  begin
    if Stop <= Start then
      raise ERandomError.Create(Format(
        'empty range in randrange(%d, %d, %d)', [Start, Stop, Step]));
    Width := UInt64(Stop) - UInt64(Start);
    StepAbs := UInt64(Step);
  end
  else
  begin
    if Stop >= Start then
      raise ERandomError.Create(Format(
        'empty range in randrange(%d, %d, %d)', [Start, Stop, Step]));
    Width := UInt64(Start) - UInt64(Stop);
    StepAbs := Magnitude(Step);
  end;
  N := Width div StepAbs;
  if (Width mod StepAbs) <> 0 then
    Inc(N);
  { Intentional two's-complement wrap: the mathematical result fits
    Int64, intermediate products may not fit UInt64. }
  {$push}{$OVERFLOWCHECKS OFF}
  Result := Int64(UInt64(Start) +
    UInt64(Step) * RandBelow(State, N));
  {$pop}
end;

function RandInt(var State: TRandomState; A, B: Int64): Int64;
begin
  Result := RandRange(State, A, B + 1);
end;

// ---- Sequences --------------------------------------------------------------

function Choice(var State: TRandomState;
  const A: array of Double): Double;
begin
  if Length(A) = 0 then
    raise ERandomError.Create('Cannot choose from an empty sequence');
  Result := A[Integer(RandBelow(State, UInt64(Length(A))))];
end;

procedure Shuffle(var State: TRandomState; var A: TDoubleArray);
var
  I, J: Integer;
  Tmp: Double;
begin
  for I := High(A) downto 1 do
  begin
    J := Integer(RandBelow(State, UInt64(I + 1)));
    Tmp := A[I];
    A[I] := A[J];
    A[J] := Tmp;
  end;
end;

procedure SampleCore(var State: TRandomState;
  const Population: array of Double; K: Integer;
  out Result: TDoubleArray);
var
  N, SetSize, I, J, P, T: Integer;
  Pool: TDoubleArray = nil;
  Selected: array of Integer = nil;
  Found: Boolean;
begin
  Result := nil;
  N := Length(Population);
  if (K < 0) or (K > N) then
    raise ERandomError.Create(
      'Sample larger than population or is negative');
  SetLength(Result, K);
  SetSize := 21;
  if K > 5 then
  begin
    P := 1;
    T := K * 3;
    while P < T do
      P := P * 4;
    SetSize := SetSize + P;
  end;
  if N <= SetSize then
  begin
    SetLength(Pool, N);
    for I := 0 to N - 1 do
      Pool[I] := Population[I];
    for I := 0 to K - 1 do
    begin
      J := Integer(RandBelow(State, UInt64(N - I)));
      Result[I] := Pool[J];
      Pool[J] := Pool[N - I - 1];
    end;
  end
  else
  begin
    SetLength(Selected, 0);
    for I := 0 to K - 1 do
    begin
      J := Integer(RandBelow(State, UInt64(N)));
      Found := True;
      while Found do
      begin
        Found := False;
        for T := 0 to High(Selected) do
          if Selected[T] = J then
            Found := True;
        if Found then
          J := Integer(RandBelow(State, UInt64(N)));
      end;
      SetLength(Selected, Length(Selected) + 1);
      Selected[High(Selected)] := J;
      Result[I] := Population[J];
    end;
  end;
end;

procedure Sample(var State: TRandomState;
  const Population: array of Double; K: Integer;
  out Result: TDoubleArray);
begin
  SampleCore(State, Population, K, Result);
end;

procedure SampleCounts(var State: TRandomState;
  const Population: array of Double; const Counts: array of Int64;
  K: Integer; out Result: TDoubleArray);
var
  Cum: array of Int64 = nil;
  Expanded: TDoubleArray = nil;
  I, Total: Int64;
  J: Integer;
begin
  if Length(Counts) <> Length(Population) then
    raise ERandomError.Create(
      'The number of counts does not match the population');
  Total := 0;
  SetLength(Cum, Length(Counts));
  for I := 0 to High(Counts) do
  begin
    if Counts[I] < 0 then
      raise ERandomError.Create('Counts must be non-negative');
    Total := Total + Counts[I];
    Cum[I] := Total;
  end;
  if Total < 0 then
    raise ERandomError.Create('Counts must be non-negative');
  { Expanded-pool sampling is observably identical to CPython's
    sample(range(total)) + bisect mapping for non-negative counts:
    same pool algorithm, same _randbelow stream. }
  SetLength(Expanded, Integer(Total));
  J := 0;
  for I := 0 to High(Population) do
  begin
    while Int64(J) < Cum[I] do
    begin
      Expanded[J] := Population[I];
      Inc(J);
    end;
  end;
  SampleCore(State, Expanded, K, Result);
end;

procedure Choices(var State: TRandomState;
  const Population: array of Double; K: Integer;
  out Result: TDoubleArray);
var
  I, Idx: Integer;
  Nf: Double;
begin
  Result := nil;
  SetLength(Result, K);
  Nf := Length(Population);
  for I := 0 to K - 1 do
  begin
    Idx := MathX.Floor(Random(State) * Nf);
    if Idx > High(Population) then
      Idx := High(Population);
    Result[I] := Population[Idx];
  end;
end;

procedure ChoicesCumWeights(var State: TRandomState;
  const Population, CumWeights: array of Double; K: Integer;
  out Result: TDoubleArray);
var
  Total: Double;
  I, Idx: Integer;
begin
  Result := nil;
  if Length(CumWeights) <> Length(Population) then
    raise ERandomError.Create(
      'The number of weights does not match the population');
  if Length(Population) = 0 then
    raise ERandomError.Create('index out of range');
  Total := CumWeights[High(CumWeights)];
  if (not MathX.IsNaN(Total)) and (Total <= 0.0) then
    raise ERandomError.Create(
      'Total of weights must be greater than zero');
  if not MathX.IsFinite(Total) then
    raise ERandomError.Create('Total of weights must be finite');
  SetLength(Result, K);
  for I := 0 to K - 1 do
  begin
    Idx := Bisect.BisectRight(CumWeights, Random(State) * Total,
      0, Length(Population) - 1);
    Result[I] := Population[Idx];
  end;
end;

procedure ChoicesWeights(var State: TRandomState;
  const Population, Weights: array of Double; K: Integer;
  out Result: TDoubleArray);
var
  Cum: TDoubleArray = nil;
  Acc: Double;
  I: Integer;
begin
  SetLength(Cum, Length(Weights));
  Acc := 0.0;
  for I := 0 to High(Weights) do
  begin
    Acc := Acc + Weights[I];
    Cum[I] := Acc;
  end;
  ChoicesCumWeights(State, Population, Cum, K, Result);
end;

// ---- Distributions ----------------------------------------------------------

function Uniform(var State: TRandomState; A, B: Double): Double;
begin
  Result := A + (B - A) * Random(State);
end;

function TriangularCore(var State: TRandomState;
  Low, High, Mode: Double; HasMode: Boolean): Double;
var
  U, C, L, H, Tmp: Double;
begin
  U := Random(State);
  if HasMode then
  begin
    if High = Low then
    begin
      Result := Low;
      Exit;
    end;
    C := (Mode - Low) / (High - Low);
  end
  else
    C := 0.5;
  if MathX.IsNaN(C) then
  begin
    Result := MathX.NaN;
    Exit;
  end;
  L := Low;
  H := High;
  if U > C then
  begin
    U := 1.0 - U;
    C := 1.0 - C;
    Tmp := L;
    L := H;
    H := Tmp;
  end;
  Result := L + (H - L) * MathX.Sqrt(U * C);
end;

function Triangular(var State: TRandomState; Low, High: Double): Double;
begin
  Result := TriangularCore(State, Low, High, 0.0, False);
end;

function Triangular(var State: TRandomState; Low, High,
  Mode: Double): Double;
begin
  Result := TriangularCore(State, Low, High, Mode, True);
end;

const
  NVMagicConst: Double = 1.7155277699214135;
  Log4Const: Double = 1.3862943611198906;
  SGMagicConst: Double = 2.504077396776274;

function Normalvariate(var State: TRandomState;
  Mu: Double; Sigma: Double): Double;
var
  U1, U2, Z, ZZ: Double;
begin
  while True do
  begin
    U1 := Random(State);
    U2 := 1.0 - Random(State);
    Z := NVMagicConst * (U1 - 0.5) / U2;
    try
      ZZ := Z * Z / 4.0;
    except
      on EOverflow do
        ZZ := MathX.Inf;
    end;
    if ZZ <= -MathX.Log(U2) then
      Break;
  end;
  Result := Mu + Z * Sigma;
end;

function Gauss(var State: TRandomState;
  Mu: Double; Sigma: Double): Double;
var
  Z, X2Pi, G2Rad: Double;
begin
  if State.HasGaussNext then
  begin
    Z := State.GaussNext;
    State.HasGaussNext := False;
  end
  else
  begin
    X2Pi := Random(State) * MathX.Tau;
    G2Rad := MathX.Sqrt(-2.0 * MathX.Log(1.0 - Random(State)));
    Z := MathX.Cos(X2Pi) * G2Rad;
    State.GaussNext := MathX.Sin(X2Pi) * G2Rad;
    State.HasGaussNext := True;
  end;
  Result := Mu + Z * Sigma;
end;

function Lognormvariate(var State: TRandomState;
  Mu, Sigma: Double): Double;
begin
  Result := MathX.Exp(Normalvariate(State, Mu, Sigma));
end;

function Expovariate(var State: TRandomState; Lambd: Double): Double;
begin
  if (not MathX.IsNaN(Lambd)) and (Lambd = 0.0) then
    raise ERandomError.Create('division by zero');
  Result := -MathX.Log(1.0 - Random(State)) / Lambd;
end;

function VonmisesMod(V: Double): Double;
begin
  Result := MathX.Fmod(V, MathX.Tau);
  { Fmod result is finite here (V finite on the paths taken) }
  if (Result <> 0.0) and
      ((Result < 0.0) <> (MathX.Tau < 0.0)) then
    Result := Result + MathX.Tau;
end;

function Vonmisesvariate(var State: TRandomState;
  Mu, Kappa: Double): Double;
var
  S, R, U1, Z, D, U2, Q, F, U3, Theta: Double;
begin
  if (not MathX.IsNaN(Kappa)) and (Kappa <= 1e-6) then
  begin
    Result := MathX.Tau * Random(State);
    Exit;
  end;
  S := 0.5 / Kappa;
  R := S + MathX.Sqrt(1.0 + S * S);
  while True do
  begin
    U1 := Random(State);
    Z := MathX.Cos(MathX.Pi * U1);
    D := Z / (R + Z);
    U2 := Random(State);
    if (U2 < 1.0 - D * D) or (U2 <= (1.0 - D) * MathX.Exp(D)) then
      Break;
  end;
  Q := 1.0 / R;
  F := (Q + Z) / (1.0 + Q * Z);
  U3 := Random(State);
  if U3 > 0.5 then
    Theta := VonmisesMod(Mu + MathX.Acos(F))
  else
    Theta := VonmisesMod(Mu - MathX.Acos(F));
  Result := Theta;
end;

function Gammavariate(var State: TRandomState;
  Alpha, Beta: Double): Double;
var
  AInv, BBB, CCC, U1, U2, V, X, Z, R, U, B, P: Double;
begin
  if ((not MathX.IsNaN(Alpha)) and (Alpha <= 0.0)) or
      ((not MathX.IsNaN(Beta)) and (Beta <= 0.0)) then
    raise ERandomError.Create(
      'gammavariate: alpha and beta must be > 0.0');
  if Alpha > 1.0 then
  begin
    AInv := MathX.Sqrt(2.0 * Alpha - 1.0);
    BBB := Alpha - Log4Const;
    CCC := Alpha + AInv;
    while True do
    begin
      U1 := Random(State);
      if not ((U1 > 1e-7) and (U1 < 0.9999999)) then
        Continue;
      U2 := 1.0 - Random(State);
      V := MathX.Log(U1 / (1.0 - U1)) / AInv;
      X := Alpha * MathX.Exp(V);
      Z := U1 * U1 * U2;
      R := BBB + CCC * V - X;
      if (R + SGMagicConst - 4.5 * Z >= 0.0) or
          (R >= MathX.Log(Z)) then
      begin
        Result := X * Beta;
        Exit;
      end;
    end;
  end
  else if Alpha = 1.0 then
  begin
    Result := -MathX.Log(1.0 - Random(State)) * Beta;
  end
  else
  begin
    while True do
    begin
      U := Random(State);
      B := (MathX.E + Alpha) / MathX.E;
      P := B * U;
      if P <= 1.0 then
        X := MathX.Pow(P, 1.0 / Alpha)
      else
        X := -MathX.Log((B - P) / Alpha);
      U1 := Random(State);
      if P > 1.0 then
      begin
        if U1 <= MathX.Pow(X, Alpha - 1.0) then
          Break;
      end
      else
      begin
        if U1 <= MathX.Exp(-X) then
          Break;
      end;
    end;
    Result := X * Beta;
  end;
end;

function Betavariate(var State: TRandomState;
  Alpha, Beta: Double): Double;
var
  Y: Double;
begin
  Y := Gammavariate(State, Alpha, 1.0);
  if MathX.IsNaN(Y) or (Y <> 0.0) then
    Result := Y / (Y + Gammavariate(State, Beta, 1.0))
  else
    Result := 0.0;
end;

function Binomialvariate(var State: TRandomState;
  N: Integer; P: Double): Int64;
var
  XI, YI: Int64;
  C: Double;
  K: Int64;
  U, US, V, SPQ, B, A, C1, VR, Alpha, LPQ, H: Double;
  M: Int64;
  SetupComplete: Boolean;
begin
  if N < 0 then
    raise ERandomError.Create('n must be non-negative');
  if MathX.IsNaN(P) then
    raise ERandomError.Create(
      'p must be in the range 0.0 <= p <= 1.0');
  if (P <= 0.0) or (P >= 1.0) then
  begin
    if P = 0.0 then
    begin
      Result := 0;
      Exit;
    end;
    if P = 1.0 then
    begin
      Result := N;
      Exit;
    end;
    raise ERandomError.Create(
      'p must be in the range 0.0 <= p <= 1.0');
  end;
  if N = 1 then
  begin
    if Random(State) < P then
      Result := 1
    else
      Result := 0;
    Exit;
  end;
  if P > 0.5 then
  begin
    Result := N - Binomialvariate(State, N, 1.0 - P);
    Exit;
  end;
  if N * P < 10.0 then
  begin
    XI := 0;
    YI := 0;
    C := MathX.Log2(1.0 - P);
    if C = 0.0 then
    begin
      Result := 0;
      Exit;
    end;
    while True do
    begin
      YI := YI + MathX.Floor(MathX.Log2(Random(State)) / C) + 1;
      if YI > N then
      begin
        Result := XI;
        Exit;
      end;
      XI := XI + 1;
    end;
  end;
  { BTRS method }
  SetupComplete := False;
  SPQ := MathX.Sqrt(N * P * (1.0 - P));
  B := 1.15 + 2.53 * SPQ;
  A := -0.0873 + 0.0248 * B + 0.01 * P;
  C1 := N * P + 0.5;
  VR := 0.92 - 4.2 / B;
  while True do
  begin
    U := Random(State) - 0.5;
    US := 0.5 - MathX.Fabs(U);
    if US = 0.0 then
      Continue;  { CPython raises ZeroDivisionError; probability 2^-53 }
    K := MathX.Floor((2.0 * A / US + B) * U + C1);
    if (K < 0) or (K > N) then
      Continue;
    V := Random(State);
    if (US >= 0.07) and (V <= VR) then
    begin
      Result := K;
      Exit;
    end;
    if not SetupComplete then
    begin
      Alpha := (2.83 + 5.1 / B) * SPQ;
      LPQ := MathX.Log(P / (1.0 - P));
      M := MathX.Floor((N + 1) * P);
      H := MathX.Lgamma(M + 1) + MathX.Lgamma(N - M + 1);
      SetupComplete := True;
    end;
    V := V * Alpha / (A / (US * US) + B);
    if MathX.Log(V) <= H - MathX.Lgamma(K + 1) -
        MathX.Lgamma(N - K + 1) + (K - M) * LPQ then
    begin
      Result := K;
      Exit;
    end;
  end;
end;

function Paretovariate(var State: TRandomState; Alpha: Double): Double;
var
  U: Double;
begin
  U := 1.0 - Random(State);
  Result := MathX.Pow(U, -1.0 / Alpha);
end;

function Weibullvariate(var State: TRandomState;
  Alpha, Beta: Double): Double;
var
  U: Double;
begin
  U := 1.0 - Random(State);
  Result := Alpha * MathX.Pow(-MathX.Log(U), 1.0 / Beta);
end;

end.
