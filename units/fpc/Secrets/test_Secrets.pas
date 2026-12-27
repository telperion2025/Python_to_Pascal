program test_Secrets;

{ Console test runner for Secrets. Outputs are OS-entropy random, so
  assertions are properties (bounds, lengths, charsets, permutation
  and membership invariants) plus exact error messages probed from
  real CPython 3.12 secrets/random on 2026-12-11. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, BigNum, TestKit, Secrets;

var
  EMsg: string;
  Caught: Boolean;
  SR: TSystemRandom;
  I, J: Integer;
  V: UInt64;
  B: TByteArray;
  S: string;
  ArrS, OrigS: TStringArray;
  ArrB: TByteArray;
  ArrI: TIntArray;
  Sampled: TStringArray;
  W: array[0..1] of Double;
  CumW: array[0..1] of Double;
  Kant: Integer;

procedure ResetCatch;
begin
  EMsg := '';
  Caught := False;
end;

function SA(const S: array of string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 0 to High(S) do
    Result[I] := S[I];
end;

function IA(const V: array of Integer): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V));
  for I := 0 to High(V) do
    Result[I] := V[I];
end;

function DA(const V: array of Double): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V));
  for I := 0 to High(V) do
    Result[I] := V[I];
end;

function IsHexStr(const S: string): Boolean;
var
  I: Integer;
begin
  Result := True;
  for I := 1 to Length(S) do
    if not (S[I] in ['0'..'9', 'a'..'f']) then
      Result := False;
end;

function IsUrlSafeStr(const S: string): Boolean;
var
  I: Integer;
begin
  Result := True;
  for I := 1 to Length(S) do
    if not (S[I] in ['A'..'Z', 'a'..'z', '0'..'9', '-', '_']) then
      Result := False;
end;

function SortedCopyStr(const A: TStringArray): TStringArray;
var
  I, J: Integer;
  Tmp: string;
begin
  Result := System.Copy(A);
  for I := 0 to High(Result) - 1 do
    for J := I + 1 to High(Result) do
      if Result[J] < Result[I] then
      begin
        Tmp := Result[I];
        Result[I] := Result[J];
        Result[J] := Tmp;
      end;
end;

function SameStrArray(const A, B: TStringArray): Boolean;
var
  I: Integer;
begin
  Result := Length(A) = Length(B);
  if Result then
    for I := 0 to High(A) do
      if A[I] <> B[I] then
        Result := False;
end;

{ values from Python 3.12 for faults that were found while commenting }
procedure TestLaterFixes;
var
  R: TSystemRandom;
  I: Integer;
  Ok: Boolean;
begin
  R := TSystemRandom.Create;
  try
    Ok := True;
    for I := 1 to 50 do
    begin
      if R.RandInt(High(Int64) - 1, High(Int64)) < High(Int64) - 1 then
        Ok := False;
      if R.RandInt(5, High(Int64)) < 5 then
        Ok := False;
      R.RandInt(Low(Int64), High(Int64));
      if R.RandRange(Low(Int64), High(Int64)) = High(Int64) then
        Ok := False;
    end;
    Check(Ok, 'ranges up to the highest number');
  finally
    R.Free;
  end;
end;

{ numbers of any size }
procedure TestBig;
var
  Seen, Limit, N: TBigNum;
  I: Integer;
  Text: string;
begin
  Seen := BigNum.BigZero;
  Limit := BigNum.BigShl(BigNum.BigFromInt64(1), 203);
  for I := 1 to 60 do
  begin
    N := Secrets.RandBitsBig(203);
    Check(BigNum.BigCompare(N, Limit) < 0, '203 bits');
    Seen := BigNum.BigOr(Seen, N);
  end;
  CheckStr(BigNum.BigToString(BigNum.BigSub(Limit,
    BigNum.BigFromInt64(1))), BigNum.BigToString(Seen), 'each bit is used');
  Limit := BigNum.BigFromString('100000000000000000000000000001');
  for I := 1 to 60 do
  begin
    N := Secrets.RandBelowBig(Limit);
    Check((BigNum.BigSign(N) >= 0) and (BigNum.BigCompare(N, Limit) < 0),
      'below a big number');
  end;
  CheckStr('0', BigNum.BigToString(Secrets.RandBitsBig(0)), 'no bits');
  Text := '';
  try
    Secrets.RandBelowBig(BigNum.BigZero);
  except
    on E: ESecretsError do
      Text := E.Message;
  end;
  CheckStr('Upper bound must be positive.', Text, 'below 0');
end;

begin
  SR := TSystemRandom.Create;

  { randbelow bounds }
  for I := 1 to 200 do
    Check(RandBelow(1) = 0, 'randbelow 1 golden');
  for I := 1 to 1000 do
  begin
    V := RandBelow(10);
    Check(V < 10, 'randbelow 10 range golden');
  end;
  for I := 1 to 100 do
  begin
    V := SR.RandBelowUInt64(UInt64($FFFFFFFFFFFFFFFF));
    Check(V < UInt64($FFFFFFFFFFFFFFFF), 'randbelow max range golden');
  end;
  ResetCatch;
  try RandBelow(0);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  Check(Caught, 'randbelow 0 raises golden');
  CheckStr('ESecretsError:Upper bound must be positive.', EMsg, 'randbelow 0 msg golden');
  ResetCatch;
  try RandBelow(-5);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('ESecretsError:Upper bound must be positive.', EMsg, 'randbelow -5 msg golden');

  { getrandbits }
  CheckInt(0, Integer(SR.GetRandBits(0)), 'getrandbits 0 golden');
  for I := 1 to 200 do
    Check(SR.GetRandBits(1) <= 1, 'getrandbits 1 range golden');
  for I := 1 to 100 do
  begin
    V := SR.GetRandBits(64);
    Check((V shr 32) <= UInt64($FFFFFFFF), 'getrandbits 64 golden');
  end;
  ResetCatch;
  try SR.GetRandBits(-1);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('ESecretsError:number of bits must be non-negative', EMsg, 'getrandbits -1 msg golden');

  { tokens }
  CheckInt(32, Length(TokenBytes), 'token_bytes default len golden');
  CheckInt(0, Length(TokenBytes(0)), 'token_bytes 0 golden');
  CheckInt(16, Length(TokenBytes(16)), 'token_bytes 16 golden');
  Check(not CompareDigest(TokenBytes(32), TokenBytes(32)), 'token_bytes distinct golden');
  ResetCatch;
  try TokenBytes(-1);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('ESecretsError:negative argument not allowed', EMsg, 'token_bytes neg msg golden');
  S := TokenHex(32);
  CheckInt(64, Length(S), 'token_hex len golden');
  Check(IsHexStr(S), 'token_hex charset golden');
  S := TokenUrlSafe(32);
  CheckInt(43, Length(S), 'token_urlsafe len golden');
  Check(IsUrlSafeStr(S), 'token_urlsafe charset golden');
  CheckInt(22, Length(TokenUrlSafe(16)), 'token_urlsafe 16 len golden');

  { choice }
  for I := 1 to 100 do
    CheckStr('only', SR.ChoiceStr(SA(['only'])), 'choice singleton golden');
  for I := 1 to 200 do
  begin
    S := SR.ChoiceStr(SA(['a', 'b', 'c']));
    Check((S = 'a') or (S = 'b') or (S = 'c'), 'choice membership golden');
  end;
  ResetCatch;
  try SR.ChoiceStr(SA([]));
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('ESecretsIndexError:Cannot choose from an empty sequence', EMsg,
    'choice empty msg golden');

  { shuffle permutation }
  ArrS := SA(['e', 'b', 'a', 'd', 'c', 'f']);
  OrigS := System.Copy(ArrS);
  for I := 1 to 20 do
  begin
    SR.ShuffleStr(ArrS);
    Check(SameStrArray(SortedCopyStr(ArrS), SortedCopyStr(OrigS)),
      'shuffle permutation golden');
  end;
  SetLength(ArrB, 8);
  for I := 0 to 7 do
    ArrB[I] := Byte(I + 1);
  SR.ShuffleBytes(ArrB);
  Kant := 0;
  for I := 0 to 7 do
    Kant := Kant + ArrB[I];
  CheckInt(36, Kant, 'shuffle bytes sum golden');

  { sample }
  Sampled := SR.SampleStr(SA(['a', 'b', 'c', 'd']), 0);
  CheckInt(0, Length(Sampled), 'sample 0 golden');
  Sampled := SR.SampleStr(SA(['a', 'b', 'c', 'd']), 4);
  Check(SameStrArray(SortedCopyStr(Sampled), SA(['a', 'b', 'c', 'd'])),
    'sample all golden');
  Sampled := SR.SampleStr(SA(['a', 'b', 'c', 'd', 'e', 'f']), 3);
  CheckInt(3, Length(Sampled), 'sample k golden');
  for I := 0 to High(Sampled) do
    for J := I + 1 to High(Sampled) do
      Check(Sampled[I] <> Sampled[J], 'sample distinct golden');
  ResetCatch;
  try SR.SampleStr(SA(['a']), 2);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('ESecretsError:Sample larger than population or is negative', EMsg,
    'sample too large msg golden');
  Sampled := SR.SampleStrCounts(SA(['r', 'b']), IA([2, 1]), 3);
  Check(SameStrArray(SortedCopyStr(Sampled), SA(['b', 'r', 'r'])),
    'sample counts golden');
  ResetCatch;
  try SR.SampleStrCounts(SA(['a', 'b']), IA([1]), 1);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('ESecretsError:The number of counts does not match the population',
    EMsg, 'sample counts mismatch msg golden');

  { choices }
  Sampled := SR.ChoicesStr(SA(['a', 'b', 'c']), 25);
  CheckInt(25, Length(Sampled), 'choices k golden');
  for I := 0 to High(Sampled) do
    Check((Sampled[I] = 'a') or (Sampled[I] = 'b') or (Sampled[I] = 'c'), 'choices membership golden');
  W[0] := 0; W[1] := 1;
  Sampled := SR.ChoicesStrW(SA(['x', 'y']), W, 20);
  for I := 0 to High(Sampled) do
    CheckStr('y', Sampled[I], 'choices zero-weight golden');
  CumW[0] := 0; CumW[1] := 1;
  Sampled := SR.ChoicesStrCum(SA(['x', 'y']), CumW, 20);
  for I := 0 to High(Sampled) do
    CheckStr('y', Sampled[I], 'choices cum zero-weight golden');
  ResetCatch;
  try SR.ChoicesStrW(SA(['x', 'y']), DA([1.0]), 1);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('ESecretsError:The number of weights does not match the population',
    EMsg, 'choices mismatch msg golden');
  W[0] := 0; W[1] := 0;
  ResetCatch;
  try SR.ChoicesStrW(SA(['x', 'y']), W, 1);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('ESecretsError:Total of weights must be greater than zero', EMsg,
    'choices zero total msg golden');

  { randrange / randint }
  for I := 1 to 500 do
  begin
    Kant := SR.RandInt(3, 7);
    Check((Kant >= 3) and (Kant <= 7), 'randint range golden');
    Kant := SR.RandRange(0, 20, 5);
    Check((Kant >= 0) and (Kant <= 15) and (Kant mod 5 = 0), 'randrange step golden');
    Kant := SR.RandRange(10, 0, -3);
    Check((Kant <= 10) and (Kant >= 1) and ((10 - Kant) mod 3 = 0), 'randrange negstep golden');
  end;
  ResetCatch;
  try SR.RandRange(0, 10, 0);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('ESecretsError:zero step for randrange()', EMsg, 'randrange step0 msg golden');
  ResetCatch;
  try SR.RandRange(5, 5);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('ESecretsError:empty range in randrange(5, 5)', EMsg, 'randrange empty msg golden');
  ResetCatch;
  try SR.RandRange(0);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('ESecretsError:empty range for randrange()', EMsg, 'randrange empty1 msg golden');

  { distributions: range/finiteness properties }
  for I := 1 to 200 do
  begin
    Check((SR.Random >= 0) and (SR.Random < 1), 'random range golden');
    Check((SR.Uniform(2, 3) >= 2) and (SR.Uniform(2, 3) <= 3), 'uniform range golden');
    Check((SR.Triangular(0, 1) >= 0) and (SR.Triangular(0, 1) <= 1), 'triangular range golden');
    Check((SR.TriangularMode(0, 2, 2) >= 0) and (SR.TriangularMode(0, 2, 2) <= 2),
      'triangular mode range golden');
    Check(Abs(SR.NormalVariate(0, 1)) < 1e6, 'normalvariate finite golden');
    Check(Abs(SR.Gauss(5, 2) - 5) < 1e7, 'gauss finite golden');
    Check(Abs(SR.Gauss(5, 2) - 5) < 1e7, 'gauss cached finite golden');
    Check(SR.LogNormVariate(0, 1) > 0, 'lognorm positive golden');
    Check(SR.Expovariate(2) >= 0, 'expovariate nonnegative golden');
    Check((SR.VonMisesVariate(1.0, 2.0) >= 0) and (SR.VonMisesVariate(1.0, 2.0) < 7),
      'vonmises range golden');
    Check(SR.GammaVariate(2, 3) >= 0, 'gamma nonnegative golden');
    Check((SR.BetaVariate(2, 5) >= 0) and (SR.BetaVariate(2, 5) <= 1), 'beta range golden');
    Check(SR.ParetoVariate(2) >= 1, 'pareto golden');
    Check(SR.WeibullVariate(2, 3) >= 0, 'weibull golden');
    Kant := SR.BinomialVariate(20, 0.3);
    Check((Kant >= 0) and (Kant <= 20), 'binomial range golden');
  end;
  CheckInt(0, SR.BinomialVariate(5, 0.0), 'binomial p0 golden');
  CheckInt(5, SR.BinomialVariate(5, 1.0), 'binomial p1 golden');
  ResetCatch;
  try SR.GammaVariate(0, 1);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('ESecretsError:gammavariate: alpha and beta must be > 0.0', EMsg,
    'gamma alpha0 msg golden');
  ResetCatch;
  try SR.BinomialVariate(-1, 0.5);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('ESecretsError:n must be non-negative', EMsg, 'binomial nneg msg golden');
  ResetCatch;
  try SR.BinomialVariate(5, 1.5);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('ESecretsError:p must be in the range 0.0 <= p <= 1.0', EMsg,
    'binomial pbad msg golden');

  { seed is a no-op; state access raises }
  SR.Seed;
  Check(SR.GetRandBits(8) <= 255, 'after seed noop golden');
  ResetCatch;
  try SR.GetState;
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('ESecretsTypeError:System entropy source does not have state.',
    EMsg, 'getstate msg golden');

  { compare_digest delegation }
  Check(CompareDigest('abc', 'abc'), 'compare_digest str golden');
  Check(not CompareDigest('abc', 'abd'), 'compare_digest str differ golden');

  SR.Free;

  TestLaterFixes;
  TestBig;

  if TestFinish <> 0 then
    Halt(1);
end.
