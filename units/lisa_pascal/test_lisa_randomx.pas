program test_lisa_randomx;

{ Console test runner for the lisa_randomx unit (Lisa Pascal).
  Goldens were generated from real CPython random on 2026-12-06
  (bit-identical seeded streams).
  NOT built in the verification environment (no Lisa
  toolchain); kept for the target. Exits 0 on success,
  1 on failure. }


uses lisa_randomx;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  S: lisa_RState;
  Buf, OutBuf: lisa_RBuffer;
  Bits: UInt64;
  DV: Double;
  I: LongInt;
  Ok: Boolean;

procedure Check(Cond: Boolean; Msg: TMsg);
begin
  if Cond then
    PassCount := PassCount + 1
  else
  begin
    FailCount := FailCount + 1;
    WriteLn('FAIL: ', Msg);
  end;
end;

procedure CheckNear(Expected, Actual: Double; Msg: TMsg);
var
  Diff, Scale: Double;
begin
  Diff := Expected - Actual;
  if Diff < 0.0 then
    Diff := -Diff;
  Scale := Expected;
  if Scale < 0.0 then
    Scale := -Scale;
  if Actual < 0.0 then
  begin
    if -Actual > Scale then
      Scale := -Actual;
  end
  else if Actual > Scale then
    Scale := Actual;
  Check(Diff <= Scale * 1.0E-12 + 1.0E-15, Msg);
end;

function MakeRange(N: Integer): lisa_RBuffer;
var
  B: lisa_RBuffer;
  I: Integer;
begin
  B.Count := N;
  for I := 0 to N - 1 do
    B.Data[I] := I;
  MakeRange := B;
end;

begin
  PassCount := 0;
  FailCount := 0;

  lisa_RandomSeed(S, 42);
  CheckNear(0.6394267984578837, lisa_RandomDouble(S), 'random seed42 #1 golden');
  CheckNear(0.025010755222666936, lisa_RandomDouble(S), 'random seed42 #2 golden');
  CheckNear(0.27502931836911926, lisa_RandomDouble(S), 'random seed42 #3 golden');

  lisa_RandomSeed(S, 42);
  Check(lisa_Randint(S, 1, 100) = 82, 'randint #1 golden');
  Check(lisa_Randint(S, 1, 100) = 15, 'randint #2 golden');
  Check(lisa_Randint(S, 1, 100) = 4, 'randint #3 golden');
  Check(lisa_Randint(S, 1, 100) = 95, 'randint #4 golden');
  Check(lisa_Randint(S, 1, 100) = 36, 'randint #5 golden');

  lisa_RandomSeed(S, 42);
  Ok := lisa_Getrandbits(S, 32, Bits);
  Check(Ok and (Bits = 2746317213), 'getrandbits32 #1 golden');
  Ok := lisa_Getrandbits(S, 32, Bits);
  Check(Ok and (Bits = 478163327), 'getrandbits32 #2 golden');
  Ok := lisa_Getrandbits(S, 32, Bits);
  Check(Ok and (Bits = 107420369), 'getrandbits32 #3 golden');
  Ok := lisa_Getrandbits(S, 8, Bits);
  Check(Ok and (Bits = 189), 'getrandbits8 golden');
  Ok := lisa_Getrandbits(S, 64, Bits);
  Check(Ok and (Bits = 4517457392071889495), 'getrandbits64 golden');

  lisa_RandomSeed(S, 1234);
  Buf := MakeRange(10);
  lisa_Shuffle(S, Buf);
  Check((Buf.Data[0] = 2.0) and (Buf.Data[1] = 8.0) and
    (Buf.Data[2] = 3.0) and (Buf.Data[3] = 5.0) and
    (Buf.Data[4] = 6.0) and (Buf.Data[5] = 4.0) and
    (Buf.Data[6] = 9.0) and (Buf.Data[7] = 0.0) and
    (Buf.Data[8] = 1.0) and (Buf.Data[9] = 7.0),
    'shuffle golden');

  lisa_RandomSeed(S, 99);
  Buf := MakeRange(20);
  Ok := lisa_Sample(S, Buf, 5, OutBuf);
  Check(Ok and (OutBuf.Count = 5), 'sample count golden');
  Check((OutBuf.Data[0] = 12.0) and (OutBuf.Data[1] = 19.0) and
    (OutBuf.Data[2] = 6.0) and (OutBuf.Data[3] = 5.0) and
    (OutBuf.Data[4] = 7.0), 'sample golden');
  Buf := MakeRange(100);
  Ok := lisa_Sample(S, Buf, 3, OutBuf);
  Check((OutBuf.Data[0] = 31.0) and (OutBuf.Data[1] = 17.0) and
    (OutBuf.Data[2] = 97.0), 'sample continue golden');

  lisa_RandomSeed(S, 7);
  CheckNear(-0.2558802884476004, lisa_Gauss(S, 0.0, 1.0), 'gauss #1 golden');
  CheckNear(0.511431512516514, lisa_Gauss(S, 0.0, 1.0), 'gauss #2 golden');
  CheckNear(-0.22609616478310476, lisa_Gauss(S, 0.0, 1.0), 'gauss #3 golden');
  CheckNear(-0.3150684223311854, lisa_Gauss(S, 0.0, 1.0), 'gauss #4 golden');

  lisa_RandomSeed(S, 7);
  CheckNear(1.3238327648331625, lisa_Uniform(S, 1.0, 2.0),
    'uniform golden');

  lisa_RandomSeed(S, 0);
  CheckNear(0.8444218515250481, lisa_RandomDouble(S), 'seed0 golden');
  Check(lisa_Randint(S, 0, 9) = 6, 'seed0 randint golden');

  lisa_RandomSeed(S, -1);
  CheckNear(0.13436424411240122, lisa_RandomDouble(S), 'seed-1 golden');
  CheckNear(0.8474337369372327, lisa_RandomDouble(S), 'seed-1 #2 golden');

  { Choice }
  lisa_RandomSeed(S, 42);
  Buf := MakeRange(10);
  Check(lisa_Choice(S, Buf, DV), 'choice runs');
  { errors }
  Buf.Count := 0;
  Check(not lisa_Choice(S, Buf, DV), 'choice empty fails');
  Check(lisa_LastError = lisa_RErrEmptyChoice, 'choice error code');
  Check(not lisa_Getrandbits(S, 65, Bits), 'getrandbits 65 fails');
  Check(lisa_LastError = lisa_RErrBitsRange, 'getrandbits error code');
  lisa_RandomSeed(S, 1);
  Buf := MakeRange(3);
  Check(not lisa_Sample(S, Buf, 5, OutBuf), 'sample too large fails');
  Check(lisa_LastError = lisa_RErrSampleLarger, 'sample error code');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
