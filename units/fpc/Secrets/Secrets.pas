unit Secrets;

{ Secrets - Free Pascal port of Python's secrets module.

  Translated from CPython Lib/secrets.py and the SystemRandom
  methods of Lib/random.py (3.12 branch, SHA 40533a4). All
  randomness comes from the operating system entropy source
  (/dev/urandom on Unix; BCryptGenRandom on Windows) - never
  from a Mersenne Twister or any seeded PRNG. The distribution
  methods (uniform, triangular, gauss, gamma, beta, binomial,
  ...) transliterate CPython random.py's algorithms on top of
  the OS-backed Random() float source.

  Documented adaptations:
    - Sequences are TStringArray/TByteArray/TIntArray (choice,
      choices, sample, shuffle overloads per element type).
    - GetRandBits and RandBelow give numbers of up to 64 bits, and
      GetRandBitsBig and RandBelowBig those of any size.
    - ValueError maps to ESecretsError, TypeError/
      NotImplementedError to ESecretsTypeError, IndexError to
      ESecretsIndexError; messages are CPython's where probed.
    - SystemRandom.Seed is a no-op returning nothing, as in
      CPython; GetState/SetState raise ESecretsTypeError.
    - compare_digest delegates to HashLib (CPython imports it
      from hmac the same way). No side-channel resistance is
      claimed (see HashLib header). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, BigNum;

type
  ESecretsError = class(EArgumentException);
  ESecretsTypeError = class(Exception);
  ESecretsIndexError = class(Exception);

  TSystemRandom = class
  private
    FGaussNext: Double;
    FHasGaussNext: Boolean;
  public
    constructor Create;
    function GetRandBits(K: Integer): UInt64;
    { any number of bits }
    function GetRandBitsBig(K: Integer): TBigNum;
    { below any number above 0 }
    function RandBelowBig(const N: TBigNum): TBigNum;
    function RandBytes(N: Integer): TByteArray;
    function Random: Double;
    function RandBelowUInt64(N: UInt64): UInt64;
    function RandBelowInt(N: Int64): UInt64;
    function RandRange(Stop: Int64): Int64; overload;
    function RandRange(Start, Stop: Int64): Int64; overload;
    function RandRange(Start, Stop, Step: Int64): Int64; overload;
    function RandInt(A, B: Int64): Int64;
    function ChoiceStr(const Arr: TStringArray): string;
    function ChoiceByte(const Arr: TByteArray): Byte;
    function ChoiceInt(const Arr: TIntArray): Integer;
    procedure ShuffleStr(var Arr: TStringArray);
    procedure ShuffleBytes(var Arr: TByteArray);
    procedure ShuffleInts(var Arr: TIntArray);
    function SampleStr(const Population: TStringArray; K: Integer): TStringArray;
    function SampleStrCounts(const Population: TStringArray;
      const Counts: TIntArray; K: Integer): TStringArray;
    function SampleBytes(const Population: TByteArray; K: Integer): TByteArray;
    function SampleInts(const Population: TIntArray; K: Integer): TIntArray;
    function ChoicesStr(const Population: TStringArray; K: Integer = 1): TStringArray;
    function ChoicesStrW(const Population: TStringArray;
      const Weights: array of Double; K: Integer = 1): TStringArray;
    function ChoicesStrCum(const Population: TStringArray;
      const CumWeights: array of Double; K: Integer = 1): TStringArray;
    function Uniform(A, B: Double): Double;
    function Triangular(Low: Double = 0.0; High: Double = 1.0): Double;
    function TriangularMode(Low, High, Mode: Double): Double;
    function NormalVariate(Mu: Double = 0.0; Sigma: Double = 1.0): Double;
    function Gauss(Mu: Double = 0.0; Sigma: Double = 1.0): Double;
    function LogNormVariate(Mu, Sigma: Double): Double;
    function Expovariate(Lambd: Double = 1.0): Double;
    function VonMisesVariate(Mu, Kappa: Double): Double;
    function GammaVariate(Alpha, Beta: Double): Double;
    function BetaVariate(Alpha, Beta: Double): Double;
    function ParetoVariate(Alpha: Double): Double;
    function WeibullVariate(Alpha, Beta: Double): Double;
    function BinomialVariate(N: Integer = 1; P: Double = 0.5): Integer;
    procedure Seed;
    procedure GetState;
    procedure SetState;
  end;

function SysRand: TSystemRandom;
function RandBelow(N: Int64): UInt64;
function RandBelowUInt64(N: UInt64): UInt64;
{ up to 64 bits; RandBitsBig gives any number of them }
function RandBits(K: Integer): UInt64;
function RandBitsBig(K: Integer): TBigNum;
function RandBelowBig(const N: TBigNum): TBigNum;
function TokenBytes(N: Integer = 32): TByteArray;
function TokenHex(N: Integer = 32): string;
function TokenUrlSafe(N: Integer = 32): string;
function CompareDigest(const A, B: TByteArray): Boolean; overload;
function CompareDigest(const A, B: string): Boolean; overload;

implementation

uses
  Math, HashLib, Base64X
  {$IFDEF WINDOWS}, DynLibs{$ENDIF};

{ ---- OS entropy backend ---- }

{$IFNDEF WINDOWS}
var
  { the random device stays open for all calls }
  UrF: file;
  UrOpened: Boolean = False;
{$ENDIF}
{$IFDEF WINDOWS}
type
  TBCryptGenRandom = function(Alg: Pointer; Buf: Pointer;
    BufLen: LongWord; Flags: LongWord): LongWord; stdcall;
var
  BCLib: TLibHandle = 0;
  { the library is looked for only once }
  BCResolved: Boolean = False;
  BCResolveFailed: Boolean = False;
  BCGen: TBCryptGenRandom = nil;
{$ENDIF}

function OsRandomBytes(N: Integer): TByteArray;
{$IFDEF WINDOWS}
var
  Lib: TLibHandle;
  Gen: TBCryptGenRandom;
  Status: LongWord;
{$ELSE}
var
  Filled, Got: Integer;
{$ENDIF}
begin
  if N < 0 then
    raise ESecretsError.Create('negative argument not allowed');
  Result := nil;
  SetLength(Result, N);
  if N = 0 then
    Exit;
{$IFDEF WINDOWS}
  { BCryptGenRandom from bcrypt.dll, loaded once and
    cached. The API is stdcall (matters on 32-bit). }
  if not BCResolved then
  begin
    BCResolved := True;
    BCLib := LoadLibrary('bcrypt.dll');
    if BCLib = 0 then
      BCResolveFailed := True
    else
    begin
      BCGen := TBCryptGenRandom(
        GetProcAddress(BCLib, 'BCryptGenRandom'));
      if not Assigned(BCGen) then
        BCResolveFailed := True;
    end;
  end;
  if BCResolveFailed then
    { without it there is no safe source, so give up }
    raise ESecretsError.Create(
      'failed to load bcrypt.dll');
  Lib := BCLib;
  Gen := BCGen;
  { BCRYPT_USE_SYSTEM_PREFERRED_RNG ($00000002): with a
    nil algorithm handle the flag is required on modern
    Windows; flags=0 fails. }
  Status := Gen(nil, @Result[0], LongWord(N), $00000002);
  if Status <> 0 then
    raise ESecretsError.Create('BCryptGenRandom failed');
{$ELSE}
  if not UrOpened then
  begin
    { the random source of the system }
    AssignFile(UrF, '/dev/urandom');
    {$I-}
    Reset(UrF, 1);
    {$I+}
    if IOResult <> 0 then
      raise ESecretsError.Create('failed to open OS entropy source');
    UrOpened := True;
  end;
  Filled := 0;
  while Filled < N do
  begin
    { a read may give less than what was asked for }
    BlockRead(UrF, Result[Filled], N - Filled, Got);
    if Got <= 0 then
      raise ESecretsError.Create('failed to read OS entropy source');
    Filled := Filled + Got;
  end;
{$ENDIF}
end;

{ ---- helpers ---- }

function BitLength64(V: UInt64): Integer;
begin
  { how many bits are needed to write V }
  Result := 0;
  while V > 0 do
  begin
    Inc(Result);
    V := V shr 1;
  end;
end;

function LnGammaImpl(X: Double): Double;
const
  { the numbers of the Lanczos approximation }
  C: array[0..8] of Double = (0.99999999999980993, 676.5203681218851,
    -1259.1392167224028, 771.32342877765313, -176.61502916214059,
    12.507343278686905, -0.13857109526572012, 9.9843695780195716e-6,
    1.5056327351493116e-7);
var
  I: Integer;
  Z, A, T: Double;
begin
  if X < 0.5 then
    { the reflection formula for small arguments }
    Exit(Ln(Pi) - Ln(Sin(Pi * X)) - LnGammaImpl(1 - X));
  Z := X - 1;
  A := C[0];
  for I := 1 to 8 do
    A := A + C[I] / (Z + I);
  { Stirling's form with the corrected sum }
  T := Z + 7.5;
  Result := 0.5 * Ln(2 * Pi) + (Z + 0.5) * Ln(T) - T + Ln(A);
end;

{ ---- TSystemRandom core ---- }

constructor TSystemRandom.Create;
begin
  inherited Create;
  FGaussNext := 0;
  { no second value is waiting yet }
  FHasGaussNext := False;
end;

function TSystemRandom.GetRandBits(K: Integer): UInt64;
var
  NumBytes, I: Integer;
  Buf: TByteArray;
  V: UInt64;
begin
  if K < 0 then
    raise ESecretsError.Create('number of bits must be non-negative');
  if K = 0 then
    Exit(0);
  if K > 64 then
    raise ESecretsError.Create('getrandbits too large (adaptation)');
  { whole bytes, rounded up }
  NumBytes := (K + 7) div 8;
  Buf := OsRandomBytes(NumBytes);
  V := 0;
  { the first byte is the highest one }
  for I := 0 to NumBytes - 1 do
    V := (V shl 8) or UInt64(Buf[I]);
  { drop the bits that are too many }
  Result := V shr (NumBytes * 8 - K);
end;

function TSystemRandom.GetRandBitsBig(K: Integer): TBigNum;
var
  NumBytes: Integer;
begin
  if K < 0 then
    raise ESecretsError.Create('number of bits must be non-negative');
  if K = 0 then
    Exit(BigNum.BigZero);
  { bits / 8 and rounded up }
  NumBytes := (K - 1) div 8 + 1;
  Result := BigNum.BigFromStringBase(
    HashLib.BytesToHex(OsRandomBytes(NumBytes)), 16);
  { trim excess bits }
  Result := BigNum.BigShr(Result, UInt32(Int64(NumBytes) * 8 - K));
end;

function TSystemRandom.RandBelowBig(const N: TBigNum): TBigNum;
var
  K: Integer;
begin
  if BigNum.BigSign(N) <= 0 then
    raise ESecretsError.Create('Upper bound must be positive.');
  K := BigNum.BigBitLength(N);
  repeat
    Result := GetRandBitsBig(K);
  until BigNum.BigCompare(Result, N) < 0;
end;

function TSystemRandom.RandBytes(N: Integer): TByteArray;
begin
  Result := OsRandomBytes(N);
end;

function TSystemRandom.Random: Double;
begin
  { 53 bits are what a Double can hold exactly }
  Result := Double(GetRandBits(53)) / 9007199254740992.0;
end;

function TSystemRandom.RandBelowUInt64(N: UInt64): UInt64;
var
  K: Integer;
  R: UInt64;
begin
  if N = 0 then
    raise ESecretsError.Create('Upper bound must be positive.');
  K := BitLength64(N);
  R := GetRandBits(K);
  { try again when the number is too big; a remainder would favour some }
  while R >= N do
    R := GetRandBits(K);
  Result := R;
end;

function TSystemRandom.RandBelowInt(N: Int64): UInt64;
begin
  if N <= 0 then
    raise ESecretsError.Create('Upper bound must be positive.');
  Result := RandBelowUInt64(UInt64(N));
end;

function TSystemRandom.RandRange(Stop: Int64): Int64;
begin
  if Stop > 0 then
    Exit(Int64(RandBelowUInt64(UInt64(Stop))));
  raise ESecretsError.Create('empty range for randrange()');
end;

function TSystemRandom.RandRange(Start, Stop: Int64): Int64;
var
  Width: UInt64;
begin
  if Stop > Start then
  begin
    { the width may need all 64 bits, so it has no sign }
    {$push}{$OVERFLOWCHECKS OFF}{$RANGECHECKS OFF}
    Width := UInt64(Stop) - UInt64(Start);
    { the width is counted from Start }
    Exit(Int64(UInt64(Start) + RandBelowUInt64(Width)));
    {$pop}
  end;
  raise ESecretsError.Create(Format('empty range in randrange(%d, %d)',
    [Start, Stop]));
end;

function TSystemRandom.RandRange(Start, Stop, Step: Int64): Int64;
var
  Width, N: Int64;
begin
  Width := Stop - Start;
  if Step = 1 then
    Exit(RandRange(Start, Stop));
  { round up: the last step may be shorter }
  if Step > 0 then
    N := (Width + Step - 1) div Step
  else if Step < 0 then
    N := (Width + Step + 1) div Step
  else
    raise ESecretsError.Create('zero step for randrange()');
  if N <= 0 then
    raise ESecretsError.Create(Format(
      'empty range in randrange(%d, %d, %d)', [Start, Stop, Step]));
  Result := Start + Step * Int64(RandBelowUInt64(UInt64(N)));
end;

function TSystemRandom.RandInt(A, B: Int64): Int64;
begin
  { B + 1 would be too large here }
  if B = High(Int64) then
  begin
    {$push}{$OVERFLOWCHECKS OFF}{$RANGECHECKS OFF}
    if A = Low(Int64) then
      { every number of 64 bits is allowed }
      Result := Int64(GetRandBits(64))
    else
      Result := Int64(UInt64(A) +
        RandBelowUInt64(UInt64(B) - UInt64(A) + 1));
    {$pop}
    Exit;
  end;
  { B itself is allowed }
  Result := RandRange(A, B + 1);
end;

function TSystemRandom.ChoiceStr(const Arr: TStringArray): string;
begin
  if Length(Arr) = 0 then
    raise ESecretsIndexError.Create('Cannot choose from an empty sequence');
  { the array is counted from 0 }
  Result := Arr[RandBelowUInt64(UInt64(Length(Arr)))];
end;

function TSystemRandom.ChoiceByte(const Arr: TByteArray): Byte;
begin
  if Length(Arr) = 0 then
    raise ESecretsIndexError.Create('Cannot choose from an empty sequence');
  Result := Arr[RandBelowUInt64(UInt64(Length(Arr)))];
end;

function TSystemRandom.ChoiceInt(const Arr: TIntArray): Integer;
begin
  if Length(Arr) = 0 then
    raise ESecretsIndexError.Create('Cannot choose from an empty sequence');
  Result := Arr[RandBelowUInt64(UInt64(Length(Arr)))];
end;

procedure ShuffleIndices(const Idx: TIntArray; SR: TSystemRandom;
  var Perm: TIntArray);
var
  I, J, Tmp: Integer;
begin
  Perm := Idx;
  { nothing to mix; Perm must not share the array of the caller }
  if Length(Perm) < 2 then
  begin
    Perm := System.Copy(Idx);
    Exit;
  end;
  { Fisher-Yates: each place gets one of those not yet fixed }
  for I := High(Perm) downto 1 do
  begin
    J := Integer(SR.RandBelowUInt64(UInt64(I + 1)));
    Tmp := Perm[I];
    Perm[I] := Perm[J];
    Perm[J] := Tmp;
  end;
end;

procedure TSystemRandom.ShuffleStr(var Arr: TStringArray);
var
  Idx, Perm: TIntArray;
  Src: TStringArray;
  I: Integer;
begin
  SetLength(Idx, Length(Arr));
  for I := 0 to High(Idx) do
    { mix the places, then take the items from there }
    Idx[I] := I;
  ShuffleIndices(Idx, Self, Perm);
  Src := System.Copy(Arr);
  for I := 0 to High(Arr) do
    Arr[I] := Src[Perm[I]];
end;

procedure TSystemRandom.ShuffleBytes(var Arr: TByteArray);
var
  Idx, Perm: TIntArray;
  Src: TByteArray;
  I: Integer;
begin
  SetLength(Idx, Length(Arr));
  for I := 0 to High(Idx) do
    Idx[I] := I;
  ShuffleIndices(Idx, Self, Perm);
  Src := System.Copy(Arr);
  for I := 0 to High(Arr) do
    Arr[I] := Src[Perm[I]];
end;

procedure TSystemRandom.ShuffleInts(var Arr: TIntArray);
var
  Idx, Perm: TIntArray;
  Src: TIntArray;
  I: Integer;
begin
  SetLength(Idx, Length(Arr));
  for I := 0 to High(Idx) do
    Idx[I] := I;
  ShuffleIndices(Idx, Self, Perm);
  Src := System.Copy(Arr);
  for I := 0 to High(Arr) do
    Arr[I] := Src[Perm[I]];
end;

function SampleIndices(SR: TSystemRandom; N, K: Integer): TIntArray;
var
  Pool: TIntArray;
  Selected: array of Boolean;
  I, J, SetSize: Integer;
begin
  Result := nil;
  if (K < 0) or (K > N) then
    raise ESecretsError.Create('Sample larger than population or is negative');
  SetLength(Result, K);
  { the size of a small set, as Python estimates it }
  SetSize := 21;
  if K > 5 then
    SetSize := SetSize + Trunc(Power(4, Ceil(Ln(K * 3) / Ln(4))));
  { many of all: take them out of a list }
  if N <= SetSize then
  begin
    SetLength(Pool, N);
    for I := 0 to N - 1 do
      Pool[I] := I;
    for I := 0 to K - 1 do
    begin
      J := Integer(SR.RandBelowUInt64(UInt64(N - I)));
      Result[I] := Pool[J];
      { the last one that is free fills the gap }
      Pool[J] := Pool[N - I - 1];
    end;
  end
  else
  begin
    { only a few: draw again when one was taken already }
    SetLength(Selected, N);
    for I := 0 to N - 1 do
      Selected[I] := False;
    for I := 0 to K - 1 do
    begin
      repeat
        J := Integer(SR.RandBelowUInt64(UInt64(N)));
      until not Selected[J];
      Selected[J] := True;
      Result[I] := J;
    end;
  end;
end;

function TSystemRandom.SampleStr(const Population: TStringArray;
  K: Integer): TStringArray;
var
  Idx: TIntArray;
  I: Integer;
begin
  { the places first, then the items }
  Idx := SampleIndices(Self, Length(Population), K);
  Result := nil;
  SetLength(Result, Length(Idx));
  for I := 0 to High(Idx) do
    Result[I] := Population[Idx[I]];
end;

function TSystemRandom.SampleBytes(const Population: TByteArray;
  K: Integer): TByteArray;
var
  Idx: TIntArray;
  I: Integer;
begin
  Idx := SampleIndices(Self, Length(Population), K);
  Result := nil;
  SetLength(Result, Length(Idx));
  for I := 0 to High(Idx) do
    Result[I] := Population[Idx[I]];
end;

function TSystemRandom.SampleInts(const Population: TIntArray;
  K: Integer): TIntArray;
var
  Idx: TIntArray;
  I: Integer;
begin
  Idx := SampleIndices(Self, Length(Population), K);
  Result := nil;
  SetLength(Result, Length(Idx));
  for I := 0 to High(Idx) do
    Result[I] := Population[Idx[I]];
end;

function TSystemRandom.SampleStrCounts(const Population: TStringArray;
  const Counts: TIntArray; K: Integer): TStringArray;
var
  CumCounts: TIntArray;
  I, J, Total, At: Integer;
  Idx: TIntArray;
begin
  if Length(Counts) <> Length(Population) then
    raise ESecretsError.Create(
      'The number of counts does not match the population');
  { the running total tells where each item ends }
  SetLength(CumCounts, Length(Counts));
  Total := 0;
  for I := 0 to High(Counts) do
  begin
    Total := Total + Counts[I];
    CumCounts[I] := Total;
  end;
  Idx := SampleIndices(Self, Total, K);
  Result := nil;
  SetLength(Result, Length(Idx));
  for I := 0 to High(Idx) do
  begin
    At := Idx[I];
    J := 0;
    { the first item whose end is behind the drawn number }
    while (J < Length(CumCounts)) and (CumCounts[J] <= At) do
      Inc(J);
    Result[I] := Population[J];
  end;
end;

function BisectRightD(const Cum: array of Double; X: Double;
  Hi: Integer): Integer;
var
  Lo, Mid: Integer;
begin
  Lo := 0;
  while Lo < Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if X < Cum[Mid] then
      { behind all entries that are not greater than X }
      Hi := Mid
    else
      Lo := Mid + 1;
  end;
  Result := Lo;
end;

function TSystemRandom.ChoicesStr(const Population: TStringArray;
  K: Integer = 1): TStringArray;
var
  I: Integer;
  N: Double;
begin
  Result := nil;
  SetLength(Result, K);
  N := Length(Population);
  for I := 0 to K - 1 do
    { every draw is from the whole list }
    Result[I] := Population[Floor(Random * N)];
end;

function TSystemRandom.ChoicesStrW(const Population: TStringArray;
  const Weights: array of Double; K: Integer = 1): TStringArray;
var
  Cum: array of Double;
  I: Integer;
begin
  SetLength(Cum, Length(Weights));
  if Length(Weights) = 0 then
    Exit(ChoicesStrCum(Population, Cum, K));
  for I := 0 to High(Weights) do
  begin
    if I = 0 then
      Cum[I] := Weights[I]
    else
      { the sum of all weights so far }
      Cum[I] := Cum[I - 1] + Weights[I];
  end;
  Result := ChoicesStrCum(Population, Cum, K);
end;

function TSystemRandom.ChoicesStrCum(const Population: TStringArray;
  const CumWeights: array of Double; K: Integer = 1): TStringArray;
var
  Total: Double;
  I: Integer;
begin
  if Length(CumWeights) <> Length(Population) then
    raise ESecretsError.Create(
      'The number of weights does not match the population');
  if Length(CumWeights) = 0 then
    raise ESecretsError.Create('Total of weights must be greater than zero');
  { the last sum is the total }
  Total := CumWeights[High(CumWeights)] + 0.0;
  if Total <= 0.0 then
    raise ESecretsError.Create('Total of weights must be greater than zero');
  if IsInfinite(Total) or IsNaN(Total) then
    raise ESecretsError.Create('Total of weights must be finite');
  Result := nil;
  SetLength(Result, K);
  for I := 0 to K - 1 do
    { the last place is left out, in case rounding goes past the end }
    Result[I] := Population[BisectRightD(CumWeights, Random * Total,
      Length(Population) - 1)];
end;

function TSystemRandom.Uniform(A, B: Double): Double;
begin
  Result := A + (B - A) * Random;
end;

function TSystemRandom.Triangular(Low: Double = 0.0; High: Double = 1.0): Double;
begin
  { the peak is in the middle }
  Result := TriangularMode(Low, High, Low + 0.5 * (High - Low));
end;

function TSystemRandom.TriangularMode(Low, High, Mode: Double): Double;
var
  U, C: Double;
begin
  U := Random;
  { no width: Python would divide by zero here }
  if High = Low then
    Exit(Low);
  C := (Mode - Low) / (High - Low);
  { above the peak: mirror the calculation }
  if U > C then
  begin
    U := 1.0 - U;
    C := 1.0 - C;
    Result := High + (Low - High) * Sqrt(U * C);
  end
  else
    Result := Low + (High - Low) * Sqrt(U * C);
end;

function TSystemRandom.NormalVariate(Mu: Double = 0.0; Sigma: Double = 1.0): Double;
var
  U1, U2, Z, ZZ, Magic: Double;
begin
  { the method of Kinderman and Monahan }
  Magic := 4 * Exp(-0.5) / Sqrt(2.0);
  while True do
  begin
    U1 := Random;
    U2 := 1.0 - Random;
    Z := Magic * (U1 - 0.5) / U2;
    ZZ := Z * Z / 4.0;
    { inside the accepted area }
    if ZZ <= -Ln(U2) then
      Break;
  end;
  Result := Mu + Z * Sigma;
end;

function TSystemRandom.Gauss(Mu: Double = 0.0; Sigma: Double = 1.0): Double;
var
  X2Pi, G2Rad, Z: Double;
begin
  { the method gives two values; the second one is kept }
  if FHasGaussNext then
  begin
    Z := FGaussNext;
    FHasGaussNext := False;
  end
  else
  begin
    X2Pi := Random * 2 * Pi;
    G2Rad := Sqrt(-2.0 * Ln(1.0 - Random));
    Z := Cos(X2Pi) * G2Rad;
    FGaussNext := Sin(X2Pi) * G2Rad;
    FHasGaussNext := True;
  end;
  Result := Mu + Z * Sigma;
end;

function TSystemRandom.LogNormVariate(Mu, Sigma: Double): Double;
begin
  { the logarithm of the result is normal }
  Result := Exp(NormalVariate(Mu, Sigma));
end;

function TSystemRandom.Expovariate(Lambd: Double = 1.0): Double;
begin
  { 1 - Random is never 0, so Ln is safe }
  Result := -Ln(1.0 - Random) / Lambd;
end;

function ModTwoPi(X: Double): Double;
begin
  { bring an angle into the range from 0 to 2 Pi }
  Result := X - Floor(X / (2 * Pi)) * 2 * Pi;
end;

function TSystemRandom.VonMisesVariate(Mu, Kappa: Double): Double;
var
  S, R, U1, Z, D, U2, Q, F, U3: Double;
begin
  { nothing to prefer: any angle }
  if Kappa <= 1e-6 then
    Exit(2 * Pi * Random);
  S := 0.5 / Kappa;
  R := S + Sqrt(1.0 + S * S);
  { the method of Fisher and Best }
  while True do
  begin
    U1 := Random;
    Z := Cos(Pi * U1);
    D := Z / (R + Z);
    U2 := Random;
    if (U2 < 1.0 - D * D) or (U2 <= (1.0 - D) * Exp(D)) then
      Break;
  end;
  Q := 1.0 / R;
  F := (Q + Z) / (1.0 + Q * Z);
  U3 := Random;
  { one half to each side of the middle }
  if U3 > 0.5 then
    Result := ModTwoPi(Mu + ArcCos(F))
  else
    Result := ModTwoPi(Mu - ArcCos(F));
end;

function TSystemRandom.GammaVariate(Alpha, Beta: Double): Double;
var
  Ainv, Bbb, Ccc, U1, U2, V, X, Z, Rr, U, B, P: Double;
  SG: Double;
begin
  if (Alpha <= 0.0) or (Beta <= 0.0) then
    raise ESecretsError.Create('gammavariate: alpha and beta must be > 0.0');
  SG := 1.0 + Ln(4.5);
  { the method of Cheng }
  if Alpha > 1.0 then
  begin
    Ainv := Sqrt(2.0 * Alpha - 1.0);
    Bbb := Alpha - Ln(4.0);
    Ccc := Alpha + Ainv;
    while True do
    begin
      U1 := Random;
      { too close to the ends for the logarithm below }
      if not ((U1 > 1e-7) and (U1 < 0.9999999)) then
        Continue;
      U2 := 1.0 - Random;
      V := Ln(U1 / (1.0 - U1)) / Ainv;
      X := Alpha * Exp(V);
      Z := U1 * U1 * U2;
      Rr := Bbb + Ccc * V - X;
      if (Rr + SG - 4.5 * Z >= 0.0) or (Rr >= Ln(Z)) then
        Exit(X * Beta);
    end;
  end
  else if Alpha = 1.0 then
    { this is the exponential distribution }
    Result := -Ln(1.0 - Random) * Beta
  else
  begin
    { the algorithm GS for small Alpha }
    while True do
    begin
      U := Random;
      B := (Exp(1.0) + Alpha) / Exp(1.0);
      P := B * U;
      if P <= 1.0 then
        X := Power(P, 1.0 / Alpha)
      else
        X := -Ln((B - P) / Alpha);
      U1 := Random;
      if P > 1.0 then
      begin
        if U1 <= Power(X, Alpha - 1.0) then
          Break;
      end
      else if U1 <= Exp(-X) then
        Break;
    end;
    Result := X * Beta;
  end;
end;

function TSystemRandom.BetaVariate(Alpha, Beta: Double): Double;
var
  Y: Double;
begin
  Y := GammaVariate(Alpha, 1.0);
  { two gamma values give a beta value }
  if Y <> 0 then
    Result := Y / (Y + GammaVariate(Beta, 1.0))
  else
    Result := 0.0;
end;

function TSystemRandom.ParetoVariate(Alpha: Double): Double;
var
  U: Double;
begin
  U := 1.0 - Random;
  { turn round the distribution function }
  Result := Power(U, -1.0 / Alpha);
end;

function TSystemRandom.WeibullVariate(Alpha, Beta: Double): Double;
var
  U: Double;
begin
  U := 1.0 - Random;
  Result := Alpha * Power(-Ln(U), 1.0 / Beta);
end;

function TSystemRandom.BinomialVariate(N: Integer = 1; P: Double = 0.5): Integer;
var
  X, Y, C: Double;
  Spq, B, A, Cc, Vr, U, Us, K, V, Alpha, Lpq, M, Hh: Double;
  SetupComplete: Boolean;
  KK: Integer;
begin
  if N < 0 then
    raise ESecretsError.Create('n must be non-negative');
  { the ends need no chance; other values are errors }
  if (P <= 0.0) or (P >= 1.0) then
  begin
    if P = 0.0 then
      Exit(0);
    if P = 1.0 then
      Exit(N);
    raise ESecretsError.Create('p must be in the range 0.0 <= p <= 1.0');
  end;
  if N = 1 then
  begin
    if Random < P then
      Exit(1)
    else
      Exit(0);
  end;
  { count the failures instead }
  if P > 0.5 then
    Exit(N - BinomialVariate(N, 1.0 - P));
  { few hits are expected: jump from one to the next }
  if N * P < 10.0 then
  begin
    X := 0;
    Y := 0;
    C := Log2(1.0 - P);
    { P is too small to change anything }
    if C = 0 then
      Exit(Trunc(X));
    while True do
    begin
      Y := Y + Floor(Log2(Random) / C) + 1;
      if Y > N then
        Exit(Trunc(X));
      X := X + 1;
    end;
  end;
  SetupComplete := False;
  Spq := Sqrt(N * P * (1.0 - P));
  B := 1.15 + 2.53 * Spq;
  A := -0.0873 + 0.0248 * B + 0.01 * P;
  Cc := N * P + 0.5;
  Vr := 0.92 - 4.2 / B;
  Alpha := 0;
  Lpq := 0;
  M := 0;
  Hh := 0;
  { many hits: the method BTRS of Hoermann }
  while True do
  begin
    U := Random - 0.5;
    Us := 0.5 - Abs(U);
    K := Floor((2.0 * A / Us + B) * U + Cc);
    KK := Trunc(K);
    { outside of the possible range: try again }
    if (KK < 0) or (KK > N) then
      Continue;
    V := Random;
    { this simple test is enough most of the time }
    if (Us >= 0.07) and (V <= Vr) then
      Exit(KK);
    { these numbers are needed only now }
    if not SetupComplete then
    begin
      Alpha := (2.83 + 5.1 / B) * Spq;
      Lpq := Ln(P / (1.0 - P));
      M := Floor((N + 1) * P);
      Hh := LnGammaImpl(M + 1) + LnGammaImpl(N - M + 1);
      SetupComplete := True;
    end;
    V := V * Alpha / (A / (Us * Us) + B);
    { the exact test }
    if Ln(V) <= Hh - LnGammaImpl(KK + 1) - LnGammaImpl(N - KK + 1) +
      (KK - M) * Lpq then
      Exit(KK);
  end;
end;

procedure TSystemRandom.Seed;
begin
  { CPython SystemRandom.seed is a no-op returning None. }
end;

procedure TSystemRandom.GetState;
begin
  raise ESecretsTypeError.Create(
    'System entropy source does not have state.');
end;

procedure TSystemRandom.SetState;
begin
  raise ESecretsTypeError.Create(
    'System entropy source does not have state.');
end;

{ ---- module-level (secrets.py) ---- }

var
  FSharedRand: TSystemRandom = nil;

function SysRand: TSystemRandom;
begin
  if FSharedRand = nil then
    { made at the first call when the unit has been closed already }
    FSharedRand := TSystemRandom.Create;
  Result := FSharedRand;
end;

function RandBelow(N: Int64): UInt64;
begin
  Result := SysRand.RandBelowInt(N);
end;

function RandBelowUInt64(N: UInt64): UInt64;
begin
  Result := SysRand.RandBelowUInt64(N);
end;

function RandBits(K: Integer): UInt64;
begin
  Result := SysRand.GetRandBits(K);
end;

function RandBitsBig(K: Integer): TBigNum;
begin
  Result := SysRand.GetRandBitsBig(K);
end;

function RandBelowBig(const N: TBigNum): TBigNum;
begin
  Result := SysRand.RandBelowBig(N);
end;

function TokenBytes(N: Integer = 32): TByteArray;
begin
  Result := OsRandomBytes(N);
end;

function TokenHex(N: Integer = 32): string;
begin
  Result := BytesToHex(OsRandomBytes(N));
end;

function TokenUrlSafe(N: Integer = 32): string;
var
  S: string;
  I: Integer;
begin
  S := UrlsafeB64Encode(OsRandomBytes(N));
  I := Length(S);
  { the padding at the end is not needed }
  while (I > 0) and (S[I] = '=') do
    Dec(I);
  Result := Copy(S, 1, I);
end;

function CompareDigest(const A, B: TByteArray): Boolean;
begin
  { always takes the same time for the same length }
  Result := HashLib.CompareDigest(A, B);
end;

function CompareDigest(const A, B: string): Boolean;
begin
  Result := HashLib.CompareDigest(A, B);
end;

initialization
  FSharedRand := TSystemRandom.Create;

finalization
  FSharedRand.Free;

end.
