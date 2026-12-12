program test_Sched;

{ Console test runner for Sched. Goldens from real
  CPython 3.12 sched with a fake clock (probed
  2026-12-11). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, Sched;

var
  FakeNow: Double;
  SleepLog: TDoubleArray;
  LogNames: TStringArray;
  LogTimes: TDoubleArray;
  SchedObj: TScheduler;
  AddedFlag: Boolean;
  Caught: Boolean;
  EMsg, EClass: string;

function FakeTime: Double;
begin
  Result := FakeNow;
end;

procedure FakeDelay(Seconds: Double);
begin
  SetLength(SleepLog, Length(SleepLog) + 1);
  SleepLog[High(SleepLog)] := Seconds;
  FakeNow := FakeNow + Seconds;
end;

procedure ResetFake;
begin
  FakeNow := 100.0;
  SleepLog := nil;
  LogNames := nil;
  LogTimes := nil;
  AddedFlag := False;
end;

procedure ActByIndex(Arg: Pointer);
var
  Idx: Integer;
  Names: array[0..7] of string =
    ('a', 'b', 'c', 'd', 'orig', 'new', 'rel', 'after');
begin
  Idx := Integer(UInt64(Arg));
  SetLength(LogNames, Length(LogNames) + 1);
  LogNames[High(LogNames)] := Names[Idx];
  SetLength(LogTimes, Length(LogTimes) + 1);
  LogTimes[High(LogTimes)] := FakeNow;
end;

procedure BoomAction(Arg: Pointer);
begin
  raise Exception.Create('boom');
end;

procedure DelayAndAdd(Seconds: Double);
begin
  FakeDelay(Seconds);
  if not AddedFlag then
  begin
    AddedFlag := True;
    SetLength(LogNames, Length(LogNames) + 1);
    LogNames[High(LogNames)] := 'added';
    SchedObj.EnterAbs(FakeNow + 1, 1, @ActByIndex,
      Pointer(PtrInt(5)));
  end;
end;

procedure ResetCatch;
begin
  EMsg := '';
  EClass := '';
  Caught := False;
end;

var
  S: TScheduler;
  E1, E2, E3, E4, Ev: TSchedEvent;
  Q: TSchedEventArray;
  Ret: Double;

begin
  { ordering by (time, priority, sequence) - probed }
  ResetFake;
  S := TScheduler.Create(@FakeTime, @FakeDelay);
  E1 := S.EnterAbs(110, 2, @ActByIndex, Pointer(PtrInt(1)));
  E2 := S.EnterAbs(105, 5, @ActByIndex, Pointer(PtrInt(0)));
  E3 := S.EnterAbs(105, 1, @ActByIndex, Pointer(PtrInt(2)));
  E4 := S.EnterAbs(105, 1, @ActByIndex, Pointer(PtrInt(3)));
  Check((E1.Time = 110) and (E1.Priority = 2) and
    (E1.Sequence = 0), 'event1 fields golden');
  Check((E2.Sequence = 1) and (E3.Sequence = 2) and
    (E4.Sequence = 3), 'sequence numbers golden');
  Q := S.QueueList;
  Check((Length(Q) = 4) and (Q[0].Sequence = 2) and
    (Q[1].Sequence = 3) and (Q[2].Sequence = 1) and
    (Q[3].Sequence = 0), 'queue order golden');
  Check(not S.Empty, 'not empty golden');
  Ret := S.Run(False);
  Check(Ret = 5.0, 'nonblocking return golden');
  Check(Length(LogNames) = 0, 'nonblocking no actions golden');
  Check(Length(SleepLog) = 0, 'nonblocking no sleeps golden');
  Ret := S.Run(True);
  Check(Ret = 0, 'blocking return drained golden');
  CheckStrArray(['c', 'd', 'a', 'b'], LogNames,
    'execution order golden');
  Check((Length(SleepLog) = 6) and (SleepLog[0] = 5.0) and
    (SleepLog[1] = 0) and (SleepLog[4] = 5.0) and
    (SleepLog[5] = 0), 'sleep pattern golden');
  Check(S.Empty, 'empty after run golden');
  Check(S.Run(False) = 0, 'run empty golden');
  S.Free;

  { relative enter - probed }
  ResetFake;
  S := TScheduler.Create(@FakeTime, @FakeDelay);
  S.Enter(5, 1, @ActByIndex, Pointer(PtrInt(6)));
  Q := S.QueueList;
  Check(Q[0].Time = 105.0, 'enter relative time golden');
  S.Run(True);
  CheckStrArray(['rel'], LogNames, 'relative execution golden');
  Check(LogTimes[0] = 105.0, 'relative exec time golden');
  S.Free;

  { cancel - probed messages }
  ResetFake;
  S := TScheduler.Create(@FakeTime, @FakeDelay);
  Ev := S.EnterAbs(200, 1, @ActByIndex, Pointer(PtrInt(0)));
  S.Cancel(Ev);
  Check(S.Empty, 'cancel empties golden');
  ResetCatch;
  try S.Cancel(Ev);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  CheckStr('ESchedError', EClass, 'cancel class golden');
  CheckStr('list.remove(x): x not in list', EMsg,
    'cancel missing msg golden');
  Ev.Sequence := 999;
  ResetCatch;
  try S.Cancel(Ev);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  CheckStr('list.remove(x): x not in list', EMsg,
    'cancel forged msg golden');
  S.Free;

  { exception in action leaves queue defined - probed }
  ResetFake;
  S := TScheduler.Create(@FakeTime, @FakeDelay);
  S.EnterAbs(100, 1, @BoomAction, nil);
  S.EnterAbs(101, 1, @ActByIndex, Pointer(PtrInt(7)));
  ResetCatch;
  try S.Run(False);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; end; end;
  Check(Caught and (EMsg = 'boom'), 'boom propagates golden');
  Q := S.QueueList;
  Check((Length(Q) = 1) and (Q[0].Time = 101.0) and
    (Q[0].Sequence = 1), 'queue after boom golden');
  S.Run(True);
  CheckStrArray(['after'], LogNames, 'run again executes golden');
  S.Free;

  { delay function modifying the queue - probed }
  ResetFake;
  SchedObj := TScheduler.Create(@FakeTime, @DelayAndAdd);
  SchedObj.EnterAbs(150, 1, @ActByIndex, Pointer(PtrInt(4)));
  SchedObj.Run(True);
  CheckStrArray(['added', 'orig', 'new'], LogNames,
    'delay modifies queue golden');
  SchedObj.Free;
  SchedObj := nil;

  { default constructor: empty, nonblocking run returns 0 }
  S := TScheduler.Create;
  Check(S.Empty, 'default empty golden');
  Check(S.Run(False) = 0, 'default run golden');
  S.Free;

  if TestFinish <> 0 then
    Halt(1);
end.
