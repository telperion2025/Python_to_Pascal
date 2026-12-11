program test_RandomX;

{ Console test runner for the RandomX unit.
  Golden values were generated from real CPython 3.12
  (Modules/_randommodule.c + Lib/random.py) on 2026-12-06. Seeded
  sequences are bit-identical to CPython's Mersenne Twister stream.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, MathX, RandomX;

var
  PassCount, FailCount: Integer;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

procedure CheckNear(Expected, Actual: Double; const What: string);
begin
  Check(Abs(Expected - Actual) <= 1e-12 + Abs(Expected) * 1e-12, What +
    Format(' (expected %.17g, got %.17g)', [Expected, Actual]));
end;

procedure CheckInt64(Expected, Actual: Int64; const What: string);
begin
  Check(Expected = Actual, What +
    Format(' (expected %d, got %d)', [Expected, Actual]));
end;

procedure CheckArrayD(const Expected: array of Double;
  const Actual: TDoubleArray; const What: string);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := Length(Actual) = Length(Expected);
  if Ok then
    for I := 0 to High(Expected) do
      if Actual[I] <> Expected[I] then
        Ok := False;
  Check(Ok, What + Format(' (length %d, expected %d)',
    [Length(Actual), Length(Expected)]));
end;

var
  S, Saved: TRandomState;
  A, R: TDoubleArray;
  Bytes: TByteArray;
  I: Integer;
  V1, V2: Double;

begin
  PassCount := 0;
  FailCount := 0;

  // === Bit-identical core streams ===

  SeedInt(S, 42);
  CheckNear(0.6394267984578837, Random(S), 'seed42 random[0] golden');
  CheckNear(0.025010755222666936, Random(S), 'seed42 random[1] golden');
  CheckNear(0.27502931836911926, Random(S), 'seed42 random[2] golden');
  CheckNear(0.22321073814882275, Random(S), 'seed42 random[3] golden');
  CheckNear(0.7364712141640124, Random(S), 'seed42 random[4] golden');

  SeedInt(S, 0);
  CheckNear(0.8444218515250481, Random(S), 'seed0 random[0] golden');
  CheckNear(0.7579544029403025, Random(S), 'seed0 random[1] golden');
  SeedInt(S, 12345);
  CheckNear(0.41661987254534116, Random(S), 'seed12345 random[0] golden');
  SeedInt(S, -42);
  CheckNear(0.6394267984578837, Random(S), 'seed-42 abs golden');
  SeedUInt64(S, 42);
  CheckNear(0.6394267984578837, Random(S), 'seeduint64 matches seedint golden');

  SeedInt(S, 42);
  Check(GetRandBits(S, 8) = 163, 'getrandbits(8)[0] golden');
  Check(GetRandBits(S, 8) = 28, 'getrandbits(8)[1] golden');
  Check(GetRandBits(S, 8) = 6, 'getrandbits(8)[2] golden');
  Check(GetRandBits(S, 8) = 189, 'getrandbits(8)[3] golden');
  SeedInt(S, 42);
  Check(GetRandBits(S, 32) = 2746317213, 'getrandbits(32)[0] golden');
  Check(GetRandBits(S, 32) = 478163327, 'getrandbits(32)[1] golden');
  Check(GetRandBits(S, 32) = 107420369, 'getrandbits(32)[2] golden');
  SeedInt(S, 42);
  Check(GetRandBits(S, 64) = 2053695854357871005, 'getrandbits(64)[0] golden');
  Check(GetRandBits(S, 64) = 13679192365072849617, 'getrandbits(64)[1] golden');
  SeedInt(S, 42);
  Check(GetRandBits(S, 1) = 1, 'getrandbits(1) bits golden a');
  Check(GetRandBits(S, 1) = 0, 'getrandbits(1) bits golden b');
  Check(GetRandBits(S, 1) = 0, 'getrandbits(1) bits golden c');
  Check(GetRandBits(S, 1) = 1, 'getrandbits(1) bits golden d');
  SeedInt(S, 42);
  Check(GetRandBits(S, 0) = 0, 'getrandbits(0) is 0');
  CheckNear(0.6394267984578837, Random(S), 'getrandbits(0) consumes nothing');

  SeedInt(S, 42);
  RandBytes(S, 8, Bytes);
  Check((Length(Bytes) = 8) and (Bytes[0] = $9D) and (Bytes[1] = $79) and
    (Bytes[2] = $B1) and (Bytes[3] = $A3) and (Bytes[4] = $7F) and
    (Bytes[5] = $31) and (Bytes[6] = $80) and (Bytes[7] = $1C),
    'randbytes(8) golden');

  // state save/restore
  SeedInt(S, 42);
  Saved := GetState(S);
  V1 := Random(S);
  SetState(S, Saved);
  V2 := Random(S);
  Check(V1 = V2, 'getstate/setstate restore golden');
  CheckNear(0.6394267984578837, V2, 'restored stream golden');

  // === Integer methods ===

  SeedInt(S, 42);
  CheckInt64(82, RandInt(S, 1, 100), 'randint[0] golden');
  CheckInt64(15, RandInt(S, 1, 100), 'randint[1] golden');
  CheckInt64(4, RandInt(S, 1, 100), 'randint[2] golden');
  CheckInt64(95, RandInt(S, 1, 100), 'randint[3] golden');
  CheckInt64(36, RandInt(S, 1, 100), 'randint[4] golden');
  CheckInt64(32, RandInt(S, 1, 100), 'randint[5] golden');
  SeedInt(S, 42);
  CheckInt64(70, RandRange(S, 0, 100, 7), 'randrange step[0] golden');
  CheckInt64(7, RandRange(S, 0, 100, 7), 'randrange step[1] golden');
  CheckInt64(0, RandRange(S, 0, 100, 7), 'randrange step[2] golden');
  CheckInt64(77, RandRange(S, 0, 100, 7), 'randrange step[3] golden');
  SeedInt(S, 42);
  CheckInt64(30, RandRange(S, 100, 0, -7), 'randrange negstep[0] golden');
  CheckInt64(93, RandRange(S, 100, 0, -7), 'randrange negstep[1] golden');
  CheckInt64(100, RandRange(S, 100, 0, -7), 'randrange negstep[2] golden');
  CheckInt64(23, RandRange(S, 100, 0, -7), 'randrange negstep[3] golden');
  SeedInt(S, 42);
  CheckInt64(1, RandRange(S, 10), 'randrange(stop)[0] golden');
  CheckInt64(0, RandRange(S, 10), 'randrange(stop)[1] golden');
  CheckInt64(4, RandRange(S, 10), 'randrange(stop)[2] golden');
  CheckInt64(3, RandRange(S, 10), 'randrange(stop)[3] golden');

  // === Sequences ===

  SeedInt(S, 42);
  CheckNear(5.0, Choice(S, [5, 6, 7, 8]), 'choice golden');
  SeedInt(S, 42);
  SetLength(A, 10);
  for I := 0 to 9 do
    A[I] := I;
  Shuffle(S, A);
  CheckArrayD([7, 3, 2, 8, 5, 6, 9, 4, 0, 1], A, 'shuffle golden');

  SetLength(A, 100);
  for I := 0 to 99 do
    A[I] := I;
  SeedInt(S, 42);
  Sample(S, A, 5, R);
  CheckArrayD([81, 14, 3, 94, 35], R, 'sample golden');
  SetLength(A, 1000);
  for I := 0 to 999 do
    A[I] := I;
  SeedInt(S, 42);
  Sample(S, A, 3, R);
  CheckArrayD([654, 114, 25], R, 'sample big golden');
  SeedInt(S, 42);
  SampleCounts(S, [10, 20, 30], [2, 1, 1], 2, R);
  CheckArrayD([10, 30], R, 'sample counts golden');

  SeedInt(S, 42);
  ChoicesWeights(S, [10, 20, 30], [1, 2, 3], 6, R);
  CheckArrayD([30, 10, 20, 20, 30, 30], R, 'choices weighted golden');
  SeedInt(S, 42);
  ChoicesCumWeights(S, [10, 20, 30], [1, 3, 6], 6, R);
  CheckArrayD([30, 10, 20, 20, 30, 30], R, 'choices cum_weights golden');
  SeedInt(S, 42);
  Choices(S, [10, 20, 30], 4, R);
  CheckArrayD([20, 10, 10, 10], R, 'choices plain golden');

  // === Distributions (seeded sequences) ===

  SeedInt(S, 42);
  CheckNear(2.2788535969157673, Uniform(S, 1, 3), 'uniform[0] golden');
  CheckNear(1.0500215104453339, Uniform(S, 1, 3), 'uniform[1] golden');
  SeedInt(S, 42);
  CheckNear(-0.14409032957792836, Gauss(S), 'gauss[0] golden');
  CheckNear(-0.1729036003315193, Gauss(S), 'gauss[1] cached golden');
  CheckNear(-0.11131586156766247, Gauss(S), 'gauss[2] golden');
  CheckNear(0.7019837250988631, Gauss(S), 'gauss[3] cached golden');
  SeedInt(S, 42);
  CheckNear(0.2453263417078634, Normalvariate(S), 'normalvariate[0] golden');
  CheckNear(-0.49684447341120286, Normalvariate(S), 'normalvariate[1] golden');
  CheckNear(1.2547859310574627, Normalvariate(S), 'normalvariate[2] golden');
  SeedInt(S, 42);
  CheckNear(0.5753983033817951, Triangular(S, 0, 1), 'triangular[0] golden');
  CheckNear(0.11182744569797465, Triangular(S, 0, 1), 'triangular[1] golden');
  CheckNear(0.3708296902684029, Triangular(S, 0, 1), 'triangular[2] golden');
  SeedInt(S, 42);
  CheckNear(0.4799712496826861, Triangular(S, 0, 1, 0.25), 'triangular mode[0] golden');
  CheckNear(0.07907394517580828, Triangular(S, 0, 1, 0.25), 'triangular mode[1] golden');
  SeedInt(S, 42);
  CheckNear(0.5100301436374005, Expovariate(S, 2.0), 'expovariate[0] golden');
  CheckNear(0.012664419521369446, Expovariate(S, 2.0), 'expovariate[1] golden');
  CheckNear(0.1608120320374828, Expovariate(S, 2.0), 'expovariate[2] golden');
  SeedInt(S, 42);
  CheckNear(1.7143148790526357, Gammavariate(S, 2.0, 1.5), 'gamma[0] golden');
  CheckNear(5.430110675862903, Gammavariate(S, 2.0, 1.5), 'gamma[1] golden');
  CheckNear(2.5013009866740354, Gammavariate(S, 2.0, 1.5), 'gamma[2] golden');
  SeedInt(S, 42);
  CheckNear(1.146227556947712, Gammavariate(S, 0.5, 2.0), 'gamma small[0] golden');
  CheckNear(0.21205433882579283, Gammavariate(S, 0.5, 2.0), 'gamma small[1] golden');
  SeedInt(S, 42);
  CheckNear(0.19393072669653844, Betavariate(S, 2.0, 3.0), 'beta[0] golden');
  CheckNear(0.49557870452635877, Betavariate(S, 2.0, 3.0), 'beta[1] golden');
  CheckNear(0.059417863840350804, Betavariate(S, 2.0, 3.0), 'beta[2] golden');
  SeedInt(S, 42);
  CheckNear(4.978276651026456, Vonmisesvariate(S, 0, 1), 'vonmises[0] golden');
  CheckNear(0.3517215788756296, Vonmisesvariate(S, 0, 1), 'vonmises[1] golden');
  CheckNear(3.8184173199197975, Vonmisesvariate(S, 0, 1), 'vonmises[2] golden');
  SeedInt(S, 42);
  CheckNear(1.9739570669642394, Paretovariate(S, 1.5), 'pareto[0] golden');
  CheckNear(1.0170292652354855, Paretovariate(S, 1.5), 'pareto[1] golden');
  CheckNear(1.2391380819400695, Paretovariate(S, 1.5), 'pareto[2] golden');
  SeedInt(S, 42);
  CheckNear(1.0099803400437064, Weibullvariate(S, 1.0, 2.0), 'weibull[0] golden');
  CheckNear(0.15915036614076292, Weibullvariate(S, 1.0, 2.0), 'weibull[1] golden');
  CheckNear(0.5671190916156549, Weibullvariate(S, 1.0, 2.0), 'weibull[2] golden');
  SeedInt(S, 42);
  CheckNear(1.2780383223662806, Lognormvariate(S, 0, 1), 'lognorm[0] golden');
  CheckNear(0.6084476062334936, Lognormvariate(S, 0, 1), 'lognorm[1] golden');
  SeedInt(S, 42);
  CheckInt64(1, Binomialvariate(S, 10, 0.3), 'binomial[0] golden');
  CheckInt64(3, Binomialvariate(S, 10, 0.3), 'binomial[1] golden');
  CheckInt64(2, Binomialvariate(S, 10, 0.3), 'binomial[2] golden');
  CheckInt64(1, Binomialvariate(S, 10, 0.3), 'binomial[3] golden');
  SeedInt(S, 42);
  CheckInt64(73, Binomialvariate(S, 100, 0.75), 'binomial big[0] golden');
  CheckInt64(78, Binomialvariate(S, 100, 0.75), 'binomial big[1] golden');
  CheckInt64(72, Binomialvariate(S, 100, 0.75), 'binomial big[2] golden');
  SeedInt(S, 42);
  CheckInt64(19, Binomialvariate(S, 20, 0.9), 'binomial sym[0] golden');
  CheckInt64(19, Binomialvariate(S, 20, 0.9), 'binomial sym[1] golden');
  CheckInt64(17, Binomialvariate(S, 20, 0.9), 'binomial sym[2] golden');

  // === Errors ===

  SeedInt(S, 1);
  try
    GetRandBits(S, -1);
    Check(False, 'getrandbits(-1) raises (no exception)');
  except
    on E: ERandomError do
      Check(E.Message = 'number of bits must be non-negative',
        'getrandbits(-1) raises');
  end;
  try
    RandRange(S, 0);
    Check(False, 'randrange(0) raises (no exception)');
  except
    on E: ERandomError do
      Check(E.Message = 'empty range for randrange()',
        'randrange(0) raises');
  end;
  try
    RandRange(S, 0, 10, 0);
    Check(False, 'randrange step 0 raises (no exception)');
  except
    on E: ERandomError do
      Check(E.Message = 'zero step for randrange()',
        'randrange step 0 raises');
  end;
  try
    RandInt(S, 5, 1);
    Check(False, 'randint reversed raises (no exception)');
  except
    on E: ERandomError do
      Check(E.Message = 'empty range in randrange(5, 2)',
        'randint reversed raises');
  end;
  try
    Choice(S, []);
    Check(False, 'choice empty raises (no exception)');
  except
    on E: ERandomError do
      Check(E.Message = 'Cannot choose from an empty sequence',
        'choice empty raises');
  end;
  try
    Sample(S, [1, 2], 3, R);
    Check(False, 'sample k>n raises (no exception)');
  except
    on E: ERandomError do
      Check(E.Message = 'Sample larger than population or is negative',
        'sample k>n raises');
  end;
  try
    Sample(S, [1, 2], -1, R);
    Check(False, 'sample k<0 raises (no exception)');
  except
    on E: ERandomError do
      Check(E.Message = 'Sample larger than population or is negative',
        'sample k<0 raises');
  end;
  try
    ChoicesWeights(S, [1, 2], [0, 0], 1, R);
    Check(False, 'choices zero total raises (no exception)');
  except
    on E: ERandomError do
      Check(E.Message = 'Total of weights must be greater than zero',
        'choices zero total raises');
  end;
  try
    ChoicesWeights(S, [1, 2], [1], 1, R);
    Check(False, 'choices mismatch raises (no exception)');
  except
    on E: ERandomError do
      Check(E.Message =
        'The number of weights does not match the population',
        'choices mismatch raises');
  end;
  try
    Gammavariate(S, 0, 1);
    Check(False, 'gammavariate alpha=0 raises (no exception)');
  except
    on E: ERandomError do
      Check(E.Message =
        'gammavariate: alpha and beta must be > 0.0',
        'gammavariate alpha=0 raises');
  end;
  try
    Binomialvariate(S, -1, 0.5);
    Check(False, 'binomial n<0 raises (no exception)');
  except
    on E: ERandomError do
      Check(E.Message = 'n must be non-negative',
        'binomial n<0 raises');
  end;
  try
    Binomialvariate(S, 5, 1.5);
    Check(False, 'binomial p>1 raises (no exception)');
  except
    on E: ERandomError do
      Check(E.Message = 'p must be in the range 0.0 <= p <= 1.0',
        'binomial p>1 raises');
  end;
  try
    Expovariate(S, 0.0);
    Check(False, 'expovariate lambd=0 raises (no exception)');
  except
    on E: ERandomError do
      Check(E.Message = 'division by zero',
        'expovariate lambd=0 raises');
  end;
  try
    Saved := GetState(S);
    Saved.Index := 999;
    SetState(S, Saved);
    Check(False, 'setstate invalid index raises (no exception)');
  except
    on E: ERandomError do
      Check(E.Message = 'invalid state', 'setstate invalid index raises');
  end;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
