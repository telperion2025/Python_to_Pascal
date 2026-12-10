program test_lisa_bisect;

{ Console test runner for the lisa_bisect unit (Lisa Pascal
  dialect). Golden values mirror the FPC Bisect unit's CPython 3.12
  goldens. NOT built in the verification environment (no Lisa
  toolchain); kept for the target. Exits 0 on success, 1 on failure. }


uses lisa_bisect;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  B: lisa_Buffer;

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

function KeyAbs(V: Double): Double;
begin
  if V < 0.0 then
    KeyAbs := -V
  else
    KeyAbs := V;
end;

procedure Fill1234;
begin
  lisa_ClearBuffer(B);
  B.Data[0] := 1.0;
  B.Data[1] := 2.0;
  B.Data[2] := 2.0;
  B.Data[3] := 4.0;
  B.Count := 4;
end;

begin
  PassCount := 0;
  FailCount := 0;

  Fill1234;
  Check(lisa_BisectLeftAll(B, 2.0, nil) = 1, 'bisect_left dup golden');
  Check(lisa_BisectRightAll(B, 2.0, nil) = 3, 'bisect_right dup golden');
  Check(lisa_BisectLeftAll(B, 0.5, nil) = 0, 'bisect_left below golden');
  Check(lisa_BisectRightAll(B, 9.0, nil) = 4, 'bisect_right above golden');
  Check(lisa_BisectLeft(B, 2.0, 2, -1, nil) = 2, 'bisect_left lo golden');
  Check(lisa_BisectRight(B, 2.0, 0, 2, nil) = 2, 'bisect_right hi golden');
  Check(lisa_LastError = lisa_ErrNone, 'error cleared on success');

  Check(lisa_BisectLeft(B, 2.0, -1, -1, nil) = -1,
    'negative lo returns -1');
  Check(lisa_LastError = lisa_ErrNegativeLo, 'negative lo error code');
  Check(lisa_BisectLeft(B, 2.0, 0, 99, nil) = -1,
    'hi past end returns -1');
  Check(lisa_LastError = lisa_ErrIndexRange, 'hi past end error code');

  { key= by absolute value: keys of [-1,-2,2,3] are [1,2,2,3] }
  lisa_ClearBuffer(B);
  B.Data[0] := -1.0;
  B.Data[1] := -2.0;
  B.Data[2] := 2.0;
  B.Data[3] := 3.0;
  B.Count := 4;
  Check(lisa_BisectLeftAll(B, 2.0, @KeyAbs) = 1, 'key bisect_left golden');
  Check(lisa_BisectRightAll(B, 2.0, @KeyAbs) = 3,
    'key bisect_right golden');

  { insort applies the key to x itself (CPython semantics) }
  lisa_ClearBuffer(B);
  B.Data[0] := -1.0;
  B.Data[1] := 3.0;
  B.Count := 2;
  Check(lisa_InsorRightAll(B, -2.0, @KeyAbs), 'key insort succeeds');
  Check(B.Count = 3, 'key insort count');
  Check(B.Data[1] = -2.0, 'key insort position golden');
  Check(lisa_InsorLeftAll(B, 2.0, nil), 'plain insort left succeeds');
  Check(B.Data[2] = 2.0, 'plain insort left position golden');

  lisa_ClearBuffer(B);
  B.Count := lisa_MaxElements;
  Check(not lisa_InsorRightAll(B, 1.0, nil),
    'insort into full buffer fails');
  Check(lisa_LastError = lisa_ErrBufferFull, 'buffer full error code');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
