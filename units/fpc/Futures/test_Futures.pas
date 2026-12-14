program test_Futures;

{ Console test runner for Futures. Expected behaviours from
  real CPython 3.12 concurrent.futures (probed 2026-12-11);
  timing assertions use generous upper bounds only.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF} SysUtils, Classes, PyTypes, TestKit, Futures;

function DoubleTask(const A: TFutValue): TFutValue;
begin
  Result := FutInt(A.I * 2);
end;

function SlowDoubleTask(const A: TFutValue): TFutValue;
begin
  Sleep(300);
  Result := FutInt(A.I * 2);
end;

function SleepTask(const A: TFutValue): TFutValue;
begin
  Sleep(Integer(A.I));
  Result := A;
end;

function BoomTask(const A: TFutValue): TFutValue;
begin
  raise EArgumentException.Create('kaboom');
  Result := A;
end;

function DoubleIntTask(A: Int64): Int64;
begin
  Result := A * 2;
end;

var
  Pool: TThreadPoolExecutor;
  F1, F2, F3: TFuture;
  Info: TFutExceptionInfo;
  EMsg: string;
  Caught: Boolean;
  CBCount: Integer;
  CBValue: Int64;
  WSets: TWaitSets;
  Ordered: TFutureArray;
  Mapped: TFutValueArray;
  T0: QWord;

procedure ResetCatch;
begin
  EMsg := '';
  Caught := False;
end;

procedure RecordCallback(Fut: TFuture);
begin
  Inc(CBCount);
  CBValue := Fut.GetResult(-1).I;
end;

begin
  Pool := TThreadPoolExecutor.Create(2);

  { basic submit/result }
  F1 := Pool.Submit(@DoubleTask, FutInt(21));
  CheckInt64(42, F1.GetResult(5).I, 'submit result golden');
  Check(F1.IsDone and not F1.IsCancelled and not F1.IsRunning,
    'done flags golden');
  F1.Free;

  { SubmitInt }
  F1 := Pool.SubmitInt(@DoubleIntTask, 21);
  CheckInt64(42, F1.GetResult(5).I, 'submitint golden');
  F1.Free;

  { exception capture }
  F1 := Pool.Submit(@BoomTask, FutInt(1));
  Info := F1.ExceptionInfo(5);
  Check(Info.HasException and (Info.ClassName = 'EArgumentException') and
    (Info.MessageText = 'kaboom'), 'exception info golden');
  ResetCatch;
  try F1.GetResult(5);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EArgumentException:kaboom', EMsg, 'result raises task exc golden');
  F1.Free;

  { timeout then success }
  F1 := Pool.Submit(@SlowDoubleTask, FutInt(5));
  ResetCatch;
  try F1.GetResult(0.05);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName; end; end;
  CheckStr('EFutureTimeoutError', EMsg, 'result timeout class golden');
  CheckInt64(10, F1.GetResult(5).I, 'result after timeout golden');
  F1.Free;

  { callbacks }
  CBCount := 0;
  CBValue := -1;
  F1 := Pool.Submit(@DoubleTask, FutInt(3));
  F1.AddDoneCallback(@RecordCallback);
  CheckInt64(6, F1.GetResult(5).I, 'callback result golden');
  Sleep(50);
  Check((CBCount = 1) and (CBValue = 6), 'callback invoked golden');
  F1.AddDoneCallback(@RecordCallback);
  CheckInt(2, CBCount, 'callback immediate on done golden');
  F1.Free;

  { wait ALL_COMPLETED }
  F1 := Pool.Submit(@SleepTask, FutInt(100));
  F2 := Pool.Submit(@SleepTask, FutInt(200));
  WSets := FutWait([F1, F2], 5, ALL_COMPLETED);
  Check((Length(WSets.Done) = 2) and (Length(WSets.NotDone) = 0),
    'wait all golden');
  F1.Free;
  F2.Free;

  { wait FIRST_COMPLETED }
  F1 := Pool.Submit(@SleepTask, FutInt(100));
  F2 := Pool.Submit(@SleepTask, FutInt(800));
  WSets := FutWait([F1, F2], 5, FIRST_COMPLETED);
  Check((Length(WSets.Done) >= 1) and (Length(WSets.NotDone) >= 1),
    'wait first completed golden');
  CheckInt64(800, F2.GetResult(5).I, 'wait first then result golden');
  F1.Free;
  F2.Free;

  { wait timeout }
  F1 := Pool.Submit(@SleepTask, FutInt(800));
  WSets := FutWait([F1], 0.05, ALL_COMPLETED);
  Check((Length(WSets.Done) = 0) and (Length(WSets.NotDone) = 1),
    'wait timeout golden');
  CheckInt64(800, F1.GetResult(5).I, 'wait timeout then result golden');
  F1.Free;

  { as_completed order }
  F1 := Pool.Submit(@SlowDoubleTask, FutInt(1));
  F2 := Pool.Submit(@DoubleTask, FutInt(99));
  Ordered := FutAsCompleted([F1, F2], 5);
  CheckInt(2, Length(Ordered), 'as_completed count golden');
  if Length(Ordered) = 2 then
  begin
    CheckInt64(198, Ordered[0].GetResult(-1).I,
      'as_completed fast first golden');
    CheckInt64(2, Ordered[1].GetResult(-1).I,
      'as_completed slow second golden');
  end;
  F1.Free;
  F2.Free;

  { map }
  Mapped := Pool.MapTasks(@DoubleTask,
    [FutInt(1), FutInt(2), FutInt(3)]);
  Check((Length(Mapped) = 3) and (Mapped[0].I = 2) and
    (Mapped[1].I = 4) and (Mapped[2].I = 6), 'map golden');
  ResetCatch;
  try Mapped := Pool.MapTasks(@BoomTask, [FutInt(1)]);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('kaboom', EMsg, 'map exception golden');

  Pool.Shutdown(True);
  ResetCatch;
  try Pool.Submit(@DoubleTask, FutInt(1));
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('cannot schedule new futures after shutdown', EMsg,
    'submit after shutdown msg golden');
  Pool.Free;

  { cancellation of pending work }
  Pool := TThreadPoolExecutor.Create(1);
  F1 := Pool.Submit(@SleepTask, FutInt(300));
  F2 := Pool.Submit(@SleepTask, FutInt(1));
  Check(F2.Cancel(), 'cancel pending golden');
  Check(F2.IsCancelled and F2.IsDone, 'cancelled flags golden');
  ResetCatch;
  try F2.GetResult(5);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName; end; end;
  CheckStr('ECancelledError', EMsg, 'cancelled result msg golden');
  ResetCatch;
  try F2.ExceptionInfo(5);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName; end; end;
  CheckStr('ECancelledError', EMsg, 'cancelled exception msg golden');
  F2.Free;
  CheckInt64(300, F1.GetResult(5).I, 'blocker completes golden');
  F1.Free;
  Pool.Free;

  { shutdown(cancel_futures=True) }
  Pool := TThreadPoolExecutor.Create(1);
  F1 := Pool.Submit(@SleepTask, FutInt(300));
  F2 := Pool.Submit(@SleepTask, FutInt(2));
  Pool.Shutdown(False, True);
  Check(F2.IsCancelled, 'shutdown cancel_futures golden');
  Pool.Shutdown(True);
  F1.Free;
  F2.Free;
  Pool.Free;

  { default workers }
  Pool := TThreadPoolExecutor.Create(0);
  F1 := Pool.SubmitInt(@DoubleIntTask, 7);
  CheckInt64(14, F1.GetResult(5).I, 'default workers golden');
  F1.Free;
  Pool.Close;
  Pool.Free;

  T0 := GetTickCount64;
  T0 := T0;
  if TestFinish <> 0 then
    Halt(1);
end.
