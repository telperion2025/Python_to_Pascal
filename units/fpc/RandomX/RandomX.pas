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
      caller-supplied hash); SeedByWords is init_by_array itself.
      seed(None) is SeedNone, and random.SystemRandom() is the function
      SystemRandom, whose result works with every routine here; both read
      Os.OsUrandom, or RandomEntropyHook when that is set. A record that
      came from SystemRandom ignores seeds: to seed it, assign
      Default(TRandomState) first.
    - GetRandBits returns a UInt64 and is limited to 64 bits;
      GetRandBitsWords/GetRandBitsDec give getrandbits(k) for any k
      (words least significant first, or decimal text).
    - Depth pass 2026-12-17: seed(str/bytes) versions 2 and 1
      (SeedStr/SeedBytes: sha512 extension or the old string hash),
      seed(float) through CPython's float hash (SeedFloat,
      PyHashDouble), and TRandomSeq<T> for choice/shuffle/sample/
      sample(counts=)/choices(weights=, cum_weights=) over any element
      type, on index-level routines (SampleIndices, ChoicesIndices,
      ...) that consume the stream exactly as CPython does. Errors
      now raise ERandomValueError/IndexError/TypeError/
      ZeroDivisionError subclasses of ERandomError. Fixes: choices()
      on an empty population and expovariate(0) draw before raising,
      as CPython does; randrange(a, b, 1) uses the two-argument
      message; randrange widths no longer trap under -Co; the
      expovariate(0) message is 'float division by zero'.
    - sample(counts=...) validates each count >= 0 (CPython checks only
      the total; negative individual counts are pathological there).
    - Error mapping: CPython ValueError/IndexError/TypeError from the
      entry points below become ERandomError, with CPython 3.12's
      message strings where the source defines them.

  Layers: portable core, but for the default source of SeedNone and
  SystemRandom, which is the Os unit.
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
  { CPython's exception classes (all ERandomError, so existing
    handlers still catch them). }
  ERandomValueError = class(ERandomError);
  ERandomIndexError = class(ERandomError);
  ERandomTypeError = class(ERandomError);
  ERandomZeroDivisionError = class(ERandomError);
  ERandomNotImplementedError = class(ERandomError);
  TDoubleArray = PyTypes.TDoubleArray;
  TByteArray = PyTypes.TByteArray;
  TUInt32Array = array of UInt32;

  { Complete generator state (CPython VERSION 3 getstate contents). }
  TRandomState = record
    MT: array[0..623] of UInt32;
    Index: Integer;
    GaussNext: Double;
    HasGaussNext: Boolean;
    { a mark that SystemRandom sets: this generator is the operating
      system's }
    Source: UInt64;
  end;

{ Seeding (mirror CPython random_seed chunking; clears gauss cache). }
procedure SeedInt(var State: TRandomState; Seed: Int64);
procedure SeedUInt64(var State: TRandomState; Seed: UInt64);
procedure SeedByWords(var State: TRandomState;
  const Words: array of UInt32);

{ random.seed(None): seeds with 624 words of the operating system's
  entropy. }
procedure SeedNone(var State: TRandomState);

{ random.SystemRandom(): a generator that takes every number from the
  operating system. All routines of this unit work with it; seeding it does
  nothing, and it has no state to get or set. }
function SystemRandom: TRandomState;

type
  { os.urandom(N) }
  TRandomEntropy = function(N: Integer): TByteArray;

var
  { Where SeedNone and SystemRandom take their bytes from; nil is
    Os.OsUrandom. }
  RandomEntropyHook: TRandomEntropy = nil;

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

{ ==== Depth pass 2026-12-17 ==== }
type
  TIndexArray = array of Integer;

{ random.seed(str or bytes, version=2): int.from_bytes(a +
  sha512(a).digest()); version=1 is the old string hash. S is UTF-8
  (encoded as str.encode() does); for version 1 the str's code
  points are used, and bytes are decoded as latin-1. }
procedure SeedStr(var State: TRandomState; const S: string;
  Version: Integer = 2);
procedure SeedBytes(var State: TRandomState; const B: TByteArray;
  Version: Integer = 2);
{ random.seed(float): seeds with (size_t)hash(x). NaN raises
  ERandomValueError (CPython hashes NaN by identity). }
procedure SeedFloat(var State: TRandomState; X: Double);
{ CPython's hash() of a float (_Py_HashDouble). }
function PyHashDouble(X: Double): Int64;
{ getrandbits(k) for any k >= 0: the 32-bit words of the result,
  least significant first (empty for k = 0), and its decimal text. }
function GetRandBitsWords(var State: TRandomState; K: Integer): TUInt32Array;
function GetRandBitsDec(var State: TRandomState; K: Integer): string;

{ The index-level forms of the sequence functions: the indices into a
  population of N items that choice/sample/choices pick, consuming
  the generator exactly as CPython does. }
function SampleIndices(var State: TRandomState; N, K: Integer): TIndexArray;
function SampleCountsIndices(var State: TRandomState;
  const Counts: array of Int64; K: Integer): TIndexArray;
function ChoicesIndices(var State: TRandomState; N, K: Integer): TIndexArray;
function ChoicesCumWeightsIndices(var State: TRandomState;
  const CumWeights: array of Double; K: Integer): TIndexArray;
function ChoicesWeightsIndices(var State: TRandomState;
  const Weights: array of Double; K: Integer): TIndexArray;

type
  { choice/shuffle/sample/choices over any element type. }
  generic TRandomSeq<T> = class
  public
    type
      TArr = array of T;
    class function Choice(var State: TRandomState;
      const A: array of T): T; static;
    class procedure Shuffle(var State: TRandomState;
      var A: array of T); static;
    class function Sample(var State: TRandomState;
      const Population: array of T; K: Integer): TArr; static;
    class function SampleCounts(var State: TRandomState;
      const Population: array of T; const Counts: array of Int64;
      K: Integer): TArr; static;
    class function Choices(var State: TRandomState;
      const Population: array of T; K: Integer): TArr; static;
    class function ChoicesWeights(var State: TRandomState;
      const Population: array of T; const Weights: array of Double;
      K: Integer): TArr; static;
    class function ChoicesCumWeights(var State: TRandomState;
      const Population: array of T; const CumWeights: array of Double;
      K: Integer): TArr; static;
  end;

implementation

uses
  Bisect, MathX, HashLib, Os;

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

{ ---- the operating system's generator ---- }

const
  { no record that holds what the stack held has this by chance }
  SYSTEM_SOURCE = UInt64($53797374656D526E);

function IsSystem(const State: TRandomState): Boolean; inline;
begin
  Result := State.Source = SYSTEM_SOURCE;
end;

function Entropy(N: Integer): TByteArray;
begin
  if N < 0 then
    { DOWNPORT: raise -> error code }
    raise ERandomValueError.Create('negative argument not allowed');
  if Assigned(RandomEntropyHook) then
    Result := RandomEntropyHook(N)
  else
    Result := Os.OsUrandom(N);
end;

function SystemRandom: TRandomState;
begin
  Result := Default(TRandomState);
  Result.Source := SYSTEM_SOURCE;
end;

{ int.from_bytes(urandom((K + 7) div 8)) shr the bits that are too many:
  32-bit words, least significant first }
function SystemBits(K: Integer): TUInt32Array;
var
  B: TByteArray;
  I, N, Extra: Integer;
begin
  Result := nil;
  if K < 0 then
    raise ERandomValueError.Create('number of bits must be non-negative');
  N := (K + 7) div 8;
  B := Entropy(N);
  SetLength(Result, (N + 3) div 4);
  for I := 0 to N - 1 do
    Result[(N - 1 - I) div 4] := Result[(N - 1 - I) div 4] or
      (UInt32(B[I]) shl (8 * ((N - 1 - I) mod 4)));
  Extra := N * 8 - K;
  if Extra > 0 then
    for I := 0 to High(Result) do
    begin
      Result[I] := Result[I] shr Extra;
      if I < High(Result) then
        Result[I] := Result[I] or
          UInt32((UInt64(Result[I + 1]) shl (32 - Extra)) and $FFFFFFFF);
    end;
end;

procedure SeedFromUInt64(var State: TRandomState; V: UInt64);
var
  Key: array of UInt32 = nil;
  W: UInt64;
begin
  if IsSystem(State) then
    Exit;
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

procedure SeedNone(var State: TRandomState);
var
  B: TByteArray;
  Key: array of UInt32 = nil;
  I: Integer;
begin
  if IsSystem(State) then
    Exit;
  B := Entropy(MTN * 4);
  SetLength(Key, MTN);
  for I := 0 to MTN - 1 do
    Key[I] := UInt32(B[I * 4]) or (UInt32(B[I * 4 + 1]) shl 8) or
      (UInt32(B[I * 4 + 2]) shl 16) or (UInt32(B[I * 4 + 3]) shl 24);
  SeedByWords(State, Key);
end;

procedure SeedByWords(var State: TRandomState;
  const Words: array of UInt32);
begin
  if IsSystem(State) then
    Exit;
  if Length(Words) = 0 then
    raise ERandomValueError.Create('seed words must not be empty');
  InitByArray(State, Words);
  State.HasGaussNext := False;
  State.GaussNext := 0.0;
end;

// ---- Core generators ----------------------------------------------------

function Random(var State: TRandomState): Double;
var
  A, B: UInt32;
  AD, BD: Double;
  W: TUInt32Array;
begin
  if IsSystem(State) then
  begin
    { (int.from_bytes(urandom(7)) >> 3) * RECIP_BPF: 53 bits }
    W := SystemBits(53);
    AD := W[1];
    BD := W[0];
    Exit((AD * 4294967296.0 + BD) * (1.0 / 9007199254740992.0));
  end;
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
  W: TUInt32Array;
begin
  if K < 0 then
    raise ERandomValueError.Create('number of bits must be non-negative');
  if K = 0 then
  begin
    Result := 0;
    Exit;
  end;
  if K > 64 then
    raise ERandomError.Create(
      'getrandbits limited to 64 bits in the core port (BigNum deferred)');
  if IsSystem(State) then
  begin
    W := SystemBits(K);
    Result := W[0];
    if Length(W) > 1 then
      Result := Result or (UInt64(W[1]) shl 32);
    Exit;
  end;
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
  if IsSystem(State) then
  begin
    Bytes := Entropy(N);
    Exit;
  end;
  if N < 0 then
    raise ERandomValueError.Create('number of bits must be non-negative');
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

procedure CheckHasState(const State: TRandomState);
begin
  if IsSystem(State) then
    { DOWNPORT: raise -> error code }
    raise ERandomNotImplementedError.Create(
      'System entropy source does not have state.');
end;

function GetState(const State: TRandomState): TRandomState;
begin
  CheckHasState(State);
  Result := State;
end;

procedure SetState(var State: TRandomState; const Saved: TRandomState);
begin
  CheckHasState(State);
  if (Saved.Index < 0) or (Saved.Index > MTN) then
    raise ERandomValueError.Create('invalid state');
  State := Saved;
end;

// ---- Integers -------------------------------------------------------------

function RandBelow(var State: TRandomState; N: UInt64): UInt64;
var
  K: Integer;
begin
  if N = 0 then
    raise ERandomValueError.Create('randbelow argument must be positive');
  K := BitLength64(N);
  Result := GetRandBits(State, K);
  while Result >= N do
    Result := GetRandBits(State, K);
end;

function RandRange(var State: TRandomState; Stop: Int64): Int64;
begin
  if Stop <= 0 then
    raise ERandomValueError.Create('empty range for randrange()');
  Result := Int64(RandBelow(State, UInt64(Stop)));
end;

function RandRange(var State: TRandomState; Start, Stop: Int64): Int64;
var
  Width: UInt64;
begin
  if Stop <= Start then
    raise ERandomValueError.Create(Format(
      'empty range in randrange(%d, %d)', [Start, Stop]));
  {$push}{$OVERFLOWCHECKS OFF}{$RANGECHECKS OFF}
  Width := UInt64(Stop) - UInt64(Start);  { exact: Stop > Start }
  Result := Int64(UInt64(Start) + RandBelow(State, Width));
  {$pop}
end;

function RandRange(var State: TRandomState; Start, Stop,
  Step: Int64): Int64;
var
  Width, StepAbs, N: UInt64;
begin
  if Step = 0 then
    raise ERandomValueError.Create('zero step for randrange()');
  { the widths below are exact as UInt64 (modular subtraction of an
    ordered pair), so overflow checks stay off for them }
  {$push}{$OVERFLOWCHECKS OFF}{$RANGECHECKS OFF}
  if Step > 0 then
  begin
    if Stop <= Start then
      if Step = 1 then
        raise ERandomValueError.Create(Format(
          'empty range in randrange(%d, %d)', [Start, Stop]))
      else
        raise ERandomValueError.Create(Format(
          'empty range in randrange(%d, %d, %d)', [Start, Stop, Step]));
    Width := UInt64(Stop) - UInt64(Start);
    StepAbs := UInt64(Step);
  end
  else
  begin
    if Stop >= Start then
      raise ERandomValueError.Create(Format(
        'empty range in randrange(%d, %d, %d)', [Start, Stop, Step]));
    Width := UInt64(Start) - UInt64(Stop);
    StepAbs := Magnitude(Step);
  end;
  {$pop}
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
    raise ERandomIndexError.Create('Cannot choose from an empty sequence');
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
    raise ERandomValueError.Create(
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
    raise ERandomValueError.Create(
      'The number of counts does not match the population');
  Total := 0;
  SetLength(Cum, Length(Counts));
  for I := 0 to High(Counts) do
  begin
    if Counts[I] < 0 then
      raise ERandomValueError.Create('Counts must be non-negative');
    Total := Total + Counts[I];
    Cum[I] := Total;
  end;
  if Total < 0 then
    raise ERandomValueError.Create('Counts must be non-negative');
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
    raise ERandomValueError.Create(
      'The number of weights does not match the population');
  if Length(Population) = 0 then
    raise ERandomIndexError.Create('list index out of range');
  Total := CumWeights[High(CumWeights)];
  if (not MathX.IsNaN(Total)) and (Total <= 0.0) then
    raise ERandomValueError.Create(
      'Total of weights must be greater than zero');
  if not MathX.IsFinite(Total) then
    raise ERandomValueError.Create('Total of weights must be finite');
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
  begin
    { -log(1.0 - random()) / lambd: the draw happens before the
      division raises }
    Random(State);
    raise ERandomZeroDivisionError.Create('float division by zero');
  end;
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
    raise ERandomValueError.Create(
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
    raise ERandomValueError.Create('n must be non-negative');
  if MathX.IsNaN(P) then
    raise ERandomValueError.Create(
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
    raise ERandomValueError.Create(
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

// ==== Depth pass 2026-12-17 ===============================================

procedure SeedFromBigEndian(var State: TRandomState; const B: TByteArray);
var
  Key: array of UInt32 = nil;
  I, N, W: Integer;
begin
  if IsSystem(State) then
    Exit;
  { int.from_bytes(B) big-endian, then random_seed's 32-bit chunks,
    least significant first; leading zero bytes do not count }
  N := Length(B);
  W := 0;
  SetLength(Key, (N + 3) div 4);
  for I := 0 to N - 1 do
    Key[(N - 1 - I) div 4] := Key[(N - 1 - I) div 4] or
      (UInt32(B[I]) shl (8 * ((N - 1 - I) mod 4)));
  W := Length(Key);
  while (W > 1) and (Key[W - 1] = 0) do
    Dec(W);
  if W = 0 then
  begin
    SetLength(Key, 1);
    Key[0] := 0;
    W := 1;
  end;
  SetLength(Key, W);
  InitByArray(State, Key);
  State.HasGaussNext := False;
  State.GaussNext := 0.0;
end;

procedure SeedV2(var State: TRandomState; const B: TByteArray);
var
  H: THashState;
  D, All: TByteArray;
  I: Integer;
begin
  H := Sha512(B);
  try
    D := H.Digest;
  finally
    H.Free;
  end;
  All := nil;
  SetLength(All, Length(B) + Length(D));
  for I := 0 to High(B) do
    All[I] := B[I];
  for I := 0 to High(D) do
    All[Length(B) + I] := D[I];
  SeedFromBigEndian(State, All);
end;

{ version 1: x = ord(a[0]) << 7; x = ((1000003 * x) ^ c) & 2**64-1
  for each code point; x ^= len(a) }
procedure SeedV1(var State: TRandomState; const Cps: array of UInt32);
var
  X: UInt64;
  I: Integer;
begin
  X := 0;
  {$PUSH}{$Q-}{$R-}
  if Length(Cps) > 0 then
    X := UInt64(Cps[0]) shl 7;
  for I := 0 to High(Cps) do
    X := (UInt64(1000003) * X) xor Cps[I];
  X := X xor UInt64(Length(Cps));
  {$POP}
  SeedFromUInt64(State, X);
end;

function Utf8CodePoints(const S: string): TUInt32Array;
var
  I, N, Need: Integer;
  C: Byte;
  Cp: UInt32;
begin
  Result := nil;
  SetLength(Result, Length(S));
  N := 0;
  I := 1;
  while I <= Length(S) do
  begin
    C := Byte(S[I]);
    if C < $80 then
    begin
      Cp := C;
      Need := 0;
    end
    else if C >= $F0 then
    begin
      Cp := C and $07;
      Need := 3;
    end
    else if C >= $E0 then
    begin
      Cp := C and $0F;
      Need := 2;
    end
    else
    begin
      Cp := C and $1F;
      Need := 1;
    end;
    Inc(I);
    while (Need > 0) and (I <= Length(S)) do
    begin
      Cp := (Cp shl 6) or (Byte(S[I]) and $3F);
      Inc(I);
      Dec(Need);
    end;
    Result[N] := Cp;
    Inc(N);
  end;
  SetLength(Result, N);
end;

procedure SeedStr(var State: TRandomState; const S: string;
  Version: Integer = 2);
var
  B: TByteArray = nil;
  I: Integer;
begin
  if Version = 1 then
  begin
    SeedV1(State, Utf8CodePoints(S));
    Exit;
  end;
  if Version <> 2 then
    raise ERandomTypeError.Create('The only supported seed types are: None,' +
      LineEnding + 'int, float, str, bytes, and bytearray.');
  SetLength(B, Length(S));
  for I := 1 to Length(S) do
    B[I - 1] := Byte(S[I]);
  SeedV2(State, B);
end;

procedure SeedBytes(var State: TRandomState; const B: TByteArray;
  Version: Integer = 2);
var
  Cps: TUInt32Array = nil;
  I: Integer;
begin
  if Version = 1 then
  begin
    SetLength(Cps, Length(B));
    for I := 0 to High(B) do
      Cps[I] := B[I];
    SeedV1(State, Cps);
    Exit;
  end;
  if Version <> 2 then
    raise ERandomTypeError.Create('The only supported seed types are: None,' +
      LineEnding + 'int, float, str, bytes, and bytearray.');
  SeedV2(State, B);
end;

function PyHashDouble(X: Double): Int64;
const
  HashBits = 61;
  Modulus = (UInt64(1) shl 61) - 1;
var
  M: Double;
  E: Integer;
  Sign: Int64;
  H, Y: UInt64;
begin
  if MathX.IsNaN(X) then
    raise ERandomValueError.Create('NaN has no reproducible hash');
  if MathX.IsInf(X) then
  begin
    if X > 0 then
      Exit(314159)
    else
      Exit(-314159);
  end;
  MathX.Frexp(X, M, E);
  Sign := 1;
  if M < 0 then
  begin
    Sign := -1;
    M := -M;
  end;
  H := 0;
  {$PUSH}{$Q-}{$R-}
  while M <> 0 do
  begin
    H := ((H shl 28) and Modulus) or (H shr (HashBits - 28));
    M := M * 268435456.0;
    E := E - 28;
    Y := Trunc(M);
    M := M - Y;
    H := H + Y;
    if H >= Modulus then
      H := H - Modulus;
  end;
  if E >= 0 then
    E := E mod HashBits
  else
    E := HashBits - 1 - ((-1 - E) mod HashBits);
  H := ((H shl E) and Modulus) or (H shr (HashBits - E));
  H := UInt64(Int64(H) * Sign);
  if H = High(UInt64) then
    H := UInt64(-2);
  Result := Int64(H);
  {$POP}
end;

procedure SeedFloat(var State: TRandomState; X: Double);
begin
  { (size_t)hash: a negative hash wraps to 2**64 + hash }
  SeedFromUInt64(State, UInt64(PyHashDouble(X)));
end;

function GetRandBitsWords(var State: TRandomState; K: Integer): TUInt32Array;
var
  I, Words: Integer;
  R: UInt32;
begin
  Result := nil;
  if K < 0 then
    raise ERandomValueError.Create('number of bits must be non-negative');
  if K = 0 then
    Exit;
  if IsSystem(State) then
    Exit(SystemBits(K));
  if K <= 32 then
  begin
    SetLength(Result, 1);
    Result[0] := GenRandUInt32(State) shr (32 - K);
    Exit;
  end;
  Words := (K - 1) div 32 + 1;
  SetLength(Result, Words);
  for I := 0 to Words - 1 do
  begin
    R := GenRandUInt32(State);
    if K < 32 then
      R := R shr (32 - K);
    Result[I] := R;
    K := K - 32;
  end;
end;

function GetRandBitsDec(var State: TRandomState; K: Integer): string;
var
  W: TUInt32Array;
  I, J: Integer;
  Rem, Cur: UInt64;
  AllZero: Boolean;
begin
  W := GetRandBitsWords(State, K);
  if Length(W) = 0 then
    Exit('0');
  Result := '';
  repeat
    Rem := 0;
    AllZero := True;
    for I := High(W) downto 0 do
    begin
      Cur := (Rem shl 32) or W[I];
      W[I] := UInt32(Cur div 10);
      Rem := Cur mod 10;
      if W[I] <> 0 then
        AllZero := False;
    end;
    J := Integer(Rem);
    Result := Chr(Ord('0') + J) + Result;
  until AllZero;
end;

function SampleIndices(var State: TRandomState; N, K: Integer): TIndexArray;
var
  SetSize, I, J, P, T: Integer;
  Pool: TIndexArray = nil;
  Selected: array of Boolean = nil;
begin
  Result := nil;
  if (K < 0) or (K > N) then
    raise ERandomValueError.Create(
      'Sample larger than population or is negative');
  SetLength(Result, K);
  SetSize := 21;
  if K > 5 then
  begin
    { 4 ** ceil(log(k * 3, 4)) }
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
      Pool[I] := I;
    for I := 0 to K - 1 do
    begin
      J := Integer(RandBelow(State, UInt64(N - I)));
      Result[I] := Pool[J];
      Pool[J] := Pool[N - I - 1];
    end;
  end
  else
  begin
    SetLength(Selected, N);
    for I := 0 to K - 1 do
    begin
      J := Integer(RandBelow(State, UInt64(N)));
      while Selected[J] do
        J := Integer(RandBelow(State, UInt64(N)));
      Selected[J] := True;
      Result[I] := J;
    end;
  end;
end;

function SampleCountsIndices(var State: TRandomState;
  const Counts: array of Int64; K: Integer): TIndexArray;
var
  Cum: array of Int64 = nil;
  Sel: TIndexArray;
  I: Integer;
  Total: Int64;
  Lo, Hi, Mid: Integer;
begin
  Total := 0;
  SetLength(Cum, Length(Counts));
  for I := 0 to High(Counts) do
  begin
    if Counts[I] < 0 then
      raise ERandomValueError.Create('Counts must be non-negative');
    Total := Total + Counts[I];
    Cum[I] := Total;
  end;
  if Total > High(Integer) then
    raise ERandomValueError.Create('Counts total too large');
  { selections = self.sample(range(total), k=k) }
  Sel := SampleIndices(State, Integer(Total), K);
  Result := nil;
  SetLength(Result, Length(Sel));
  { bisect(cum_counts[:-1], s) }
  for I := 0 to High(Sel) do
  begin
    Lo := 0;
    Hi := High(Cum);
    while Lo < Hi do
    begin
      Mid := (Lo + Hi) div 2;
      if Sel[I] < Cum[Mid] then
        Hi := Mid
      else
        Lo := Mid + 1;
    end;
    Result[I] := Lo;
  end;
end;

function ChoicesIndices(var State: TRandomState; N, K: Integer): TIndexArray;
var
  I: Integer;
  Nf: Double;
begin
  Result := nil;
  if K <= 0 then
    Exit;
  if N = 0 then
  begin
    { population[floor(random() * 0.0)]: the draw happens first }
    RandomX.Random(State);
    raise ERandomIndexError.Create('list index out of range');
  end;
  SetLength(Result, K);
  Nf := N;
  for I := 0 to K - 1 do
    Result[I] := Trunc(Random(State) * Nf);  { floor of a non-negative }
end;

function ChoicesCumWeightsIndices(var State: TRandomState;
  const CumWeights: array of Double; K: Integer): TIndexArray;
var
  Total, X: Double;
  I, Lo, Hi, Mid: Integer;
begin
  Result := nil;
  if Length(CumWeights) = 0 then
    raise ERandomIndexError.Create('list index out of range');
  Total := CumWeights[High(CumWeights)];
  if (not MathX.IsNaN(Total)) and (Total <= 0.0) then
    raise ERandomValueError.Create(
      'Total of weights must be greater than zero');
  if not MathX.IsFinite(Total) then
    raise ERandomValueError.Create('Total of weights must be finite');
  if K <= 0 then
    Exit;
  SetLength(Result, K);
  for I := 0 to K - 1 do
  begin
    { bisect_right(cum_weights, random() * total, 0, n - 1) }
    X := Random(State) * Total;
    Lo := 0;
    Hi := High(CumWeights);
    while Lo < Hi do
    begin
      Mid := (Lo + Hi) div 2;
      if X < CumWeights[Mid] then
        Hi := Mid
      else
        Lo := Mid + 1;
    end;
    Result[I] := Lo;
  end;
end;

function ChoicesWeightsIndices(var State: TRandomState;
  const Weights: array of Double; K: Integer): TIndexArray;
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
  Result := ChoicesCumWeightsIndices(State, Cum, K);
end;

class function TRandomSeq.Choice(var State: TRandomState;
  const A: array of T): T;
begin
  if Length(A) = 0 then
    raise ERandomIndexError.Create('Cannot choose from an empty sequence');
  Result := A[Integer(RandBelow(State, UInt64(Length(A))))];
end;

class procedure TRandomSeq.Shuffle(var State: TRandomState;
  var A: array of T);
var
  I, J: Integer;
  Tmp: T;
begin
  for I := High(A) downto 1 do
  begin
    J := Integer(RandBelow(State, UInt64(I + 1)));
    Tmp := A[I];
    A[I] := A[J];
    A[J] := Tmp;
  end;
end;

class function TRandomSeq.Sample(var State: TRandomState;
  const Population: array of T; K: Integer): TArr;
var
  Idx: TIndexArray;
  I: Integer;
begin
  Idx := SampleIndices(State, Length(Population), K);
  Result := nil;
  SetLength(Result, Length(Idx));
  for I := 0 to High(Idx) do
    Result[I] := Population[Idx[I]];
end;

class function TRandomSeq.SampleCounts(var State: TRandomState;
  const Population: array of T; const Counts: array of Int64;
  K: Integer): TArr;
var
  Idx: TIndexArray;
  I: Integer;
begin
  if Length(Counts) <> Length(Population) then
    raise ERandomValueError.Create(
      'The number of counts does not match the population');
  Idx := SampleCountsIndices(State, Counts, K);
  Result := nil;
  SetLength(Result, Length(Idx));
  for I := 0 to High(Idx) do
    Result[I] := Population[Idx[I]];
end;

class function TRandomSeq.Choices(var State: TRandomState;
  const Population: array of T; K: Integer): TArr;
var
  Idx: TIndexArray;
  I: Integer;
begin
  Idx := ChoicesIndices(State, Length(Population), K);
  Result := nil;
  SetLength(Result, Length(Idx));
  for I := 0 to High(Idx) do
    Result[I] := Population[Idx[I]];
end;

class function TRandomSeq.ChoicesWeights(var State: TRandomState;
  const Population: array of T; const Weights: array of Double;
  K: Integer): TArr;
var
  Idx: TIndexArray;
  I: Integer;
begin
  if Length(Weights) <> Length(Population) then
    raise ERandomValueError.Create(
      'The number of weights does not match the population');
  Idx := ChoicesWeightsIndices(State, Weights, K);
  Result := nil;
  SetLength(Result, Length(Idx));
  for I := 0 to High(Idx) do
    Result[I] := Population[Idx[I]];
end;

class function TRandomSeq.ChoicesCumWeights(var State: TRandomState;
  const Population: array of T; const CumWeights: array of Double;
  K: Integer): TArr;
var
  Idx: TIndexArray;
  I: Integer;
begin
  if Length(CumWeights) <> Length(Population) then
    raise ERandomValueError.Create(
      'The number of weights does not match the population');
  Idx := ChoicesCumWeightsIndices(State, CumWeights, K);
  Result := nil;
  SetLength(Result, Length(Idx));
  for I := 0 to High(Idx) do
    Result[I] := Population[Idx[I]];
end;

end.
