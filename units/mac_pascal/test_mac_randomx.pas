program test_mac_randomx;

{ Console test runner for the mac_randomx unit (Macintosh Pascal).
  Goldens were generated from real CPython random on 2026-12-06
  (bit-identical seeded streams).
  Build: fpc test_mac_randomx.pas
  Exits 0 on success, 1 on failure. }

{$mode macpas}

uses mac_randomx;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  S: mac_RState;
  Buf, OutBuf: mac_RBuffer;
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

function MakeRange(N: Integer): mac_RBuffer;
var
  B: mac_RBuffer;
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

  mac_RandomSeed(S, 42);
  CheckNear(0.6394267984578837, mac_RandomDouble(S), 'random seed42 #1 golden');
  CheckNear(0.025010755222666936, mac_RandomDouble(S), 'random seed42 #2 golden');
  CheckNear(0.27502931836911926, mac_RandomDouble(S), 'random seed42 #3 golden');

  mac_RandomSeed(S, 42);
  Check(mac_Randint(S, 1, 100) = 82, 'randint #1 golden');
  Check(mac_Randint(S, 1, 100) = 15, 'randint #2 golden');
  Check(mac_Randint(S, 1, 100) = 4, 'randint #3 golden');
  Check(mac_Randint(S, 1, 100) = 95, 'randint #4 golden');
  Check(mac_Randint(S, 1, 100) = 36, 'randint #5 golden');

  mac_RandomSeed(S, 42);
  Ok := mac_Getrandbits(S, 32, Bits);
  Check(Ok and (Bits = 2746317213), 'getrandbits32 #1 golden');
  Ok := mac_Getrandbits(S, 32, Bits);
  Check(Ok and (Bits = 478163327), 'getrandbits32 #2 golden');
  Ok := mac_Getrandbits(S, 32, Bits);
  Check(Ok and (Bits = 107420369), 'getrandbits32 #3 golden');
  Ok := mac_Getrandbits(S, 8, Bits);
  Check(Ok and (Bits = 189), 'getrandbits8 golden');
  Ok := mac_Getrandbits(S, 64, Bits);
  Check(Ok and (Bits = 4517457392071889495), 'getrandbits64 golden');

  mac_RandomSeed(S, 1234);
  Buf := MakeRange(10);
  mac_Shuffle(S, Buf);
  Check((Buf.Data[0] = 2.0) and (Buf.Data[1] = 8.0) and
    (Buf.Data[2] = 3.0) and (Buf.Data[3] = 5.0) and
    (Buf.Data[4] = 6.0) and (Buf.Data[5] = 4.0) and
    (Buf.Data[6] = 9.0) and (Buf.Data[7] = 0.0) and
    (Buf.Data[8] = 1.0) and (Buf.Data[9] = 7.0),
    'shuffle golden');

  mac_RandomSeed(S, 99);
  Buf := MakeRange(20);
  Ok := mac_Sample(S, Buf, 5, OutBuf);
  Check(Ok and (OutBuf.Count = 5), 'sample count golden');
  Check((OutBuf.Data[0] = 12.0) and (OutBuf.Data[1] = 19.0) and
    (OutBuf.Data[2] = 6.0) and (OutBuf.Data[3] = 5.0) and
    (OutBuf.Data[4] = 7.0), 'sample golden');
  Buf := MakeRange(100);
  Ok := mac_Sample(S, Buf, 3, OutBuf);
  Check((OutBuf.Data[0] = 31.0) and (OutBuf.Data[1] = 17.0) and
    (OutBuf.Data[2] = 97.0), 'sample continue golden');

  mac_RandomSeed(S, 7);
  CheckNear(-0.2558802884476004, mac_Gauss(S, 0.0, 1.0), 'gauss #1 golden');
  CheckNear(0.511431512516514, mac_Gauss(S, 0.0, 1.0), 'gauss #2 golden');
  CheckNear(-0.22609616478310476, mac_Gauss(S, 0.0, 1.0), 'gauss #3 golden');
  CheckNear(-0.3150684223311854, mac_Gauss(S, 0.0, 1.0), 'gauss #4 golden');

  mac_RandomSeed(S, 7);
  CheckNear(1.3238327648331625, mac_Uniform(S, 1.0, 2.0),
    'uniform golden');

  mac_RandomSeed(S, 0);
  CheckNear(0.8444218515250481, mac_RandomDouble(S), 'seed0 golden');
  Check(mac_Randint(S, 0, 9) = 6, 'seed0 randint golden');

  mac_RandomSeed(S, -1);
  CheckNear(0.13436424411240122, mac_RandomDouble(S), 'seed-1 golden');
  CheckNear(0.8474337369372327, mac_RandomDouble(S), 'seed-1 #2 golden');

  { Choice }
  mac_RandomSeed(S, 42);
  Buf := MakeRange(10);
  Check(mac_Choice(S, Buf, DV), 'choice runs');
  { errors }
  Buf.Count := 0;
  Check(not mac_Choice(S, Buf, DV), 'choice empty fails');
  Check(mac_LastError = mac_RErrEmptyChoice, 'choice error code');
  Check(not mac_Getrandbits(S, 65, Bits), 'getrandbits 65 fails');
  Check(mac_LastError = mac_RErrBitsRange, 'getrandbits error code');
  mac_RandomSeed(S, 1);
  Buf := MakeRange(3);
  Check(not mac_Sample(S, Buf, 5, OutBuf), 'sample too large fails');
  Check(mac_LastError = mac_RErrSampleLarger, 'sample error code');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
