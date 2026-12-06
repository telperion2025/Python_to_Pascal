program test_tp_bisect;

{ Console test runner for the tp_bisect unit (Turbo Pascal dialect).
  Golden values mirror the FPC Bisect unit's CPython 3.12 goldens.
  Build: fpc test_tp_bisect.pas   (unit uses tp mode)
  Exits 0 on success, 1 on failure. }

{$mode tp}

uses tp_bisect;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  B: tp_Buffer;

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

procedure Fill1234;
begin
  tp_ClearBuffer(B);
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
  Check(tp_BisectLeftAll(B, 2.0) = 1, 'bisect_left dup golden');
  Check(tp_BisectRightAll(B, 2.0) = 3, 'bisect_right dup golden');
  Check(tp_BisectLeftAll(B, 0.5) = 0, 'bisect_left below golden');
  Check(tp_BisectRightAll(B, 9.0) = 4, 'bisect_right above golden');
  Check(tp_BisectLeftAll(B, 4.0) = 3, 'bisect_left last golden');
  Check(tp_BisectLeft(B, 2.0, 2, -1) = 2, 'bisect_left lo golden');
  Check(tp_BisectRight(B, 2.0, 0, 2) = 2, 'bisect_right hi golden');

  Check(tp_BisectLeftAll(B, 2.0) >= 0, 'no error on success');
  Check(tp_LastError = tp_ErrNone, 'error cleared on success');

  Check(tp_BisectLeft(B, 2.0, -1, -1) = -1, 'negative lo returns -1');
  Check(tp_LastError = tp_ErrNegativeLo, 'negative lo error code');

  Check(tp_BisectLeft(B, 2.0, 0, 99) = -1, 'hi past end returns -1');
  Check(tp_LastError = tp_ErrIndexRange, 'hi past end error code');

  tp_ClearBuffer(B);
  Check(tp_InsorRightAll(B, 3.0), 'insort into empty');
  Check(tp_InsorRightAll(B, 1.0), 'insort front');
  Check(tp_InsorRightAll(B, 2.0), 'insort middle');
  Check(tp_InsorLeftAll(B, 2.0), 'insort left dup');
  Check(B.Count = 4, 'insort count grows');
  Check(B.Data[0] = 1.0, 'insorted[0] golden');
  Check(B.Data[1] = 2.0, 'insorted[1] golden');
  Check(B.Data[2] = 2.0, 'insorted[2] golden');
  Check(B.Data[3] = 3.0, 'insorted[3] golden');

  tp_ClearBuffer(B);
  B.Count := tp_MaxElements;
  Check(not tp_InsorRightAll(B, 1.0), 'insort into full buffer fails');
  Check(tp_LastError = tp_ErrBufferFull, 'buffer full error code');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
