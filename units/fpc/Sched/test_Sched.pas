program test_Sched;

{ Console test runner for Sched. Goldens from real
  CPython 3.12 sched with a fake clock (probed
  2026-12-11), and sched_goldens.inc recorded from CPython
  3.12.13 by src/sched_goldens.py. Exits 0 on success,
  1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, Json, Sched;

{$I sched_goldens.inc}

var
  FakeNow: Double;
  SleepLog: TDoubleArray;
  LogNames: TStringArray;
  LogTimes: TDoubleArray;
  SchedObj: TScheduler;
  AddedFlag: Boolean;
  Caught: Boolean;
  EMsg, EClass: string;

{ ---- CPython 3.12.13 goldens (scripted fake clocks) ---- }

type
  ESchedBoom = class(Exception);  { the script's RuntimeError }

  TGoldenRun = class
  public
    Log: array of TJsonValue;
    Clock: Double;
    K: Integer;
    Factors: TJsonValue;
    Acts: TJsonValue;
    S: TScheduler;
    UseMethods: Boolean;
    Labels: TStringArray;
    Events: array of TSchedEvent;
    procedure Push(V: TJsonValue);
    function TimeM: Double;
    procedure DelayM(D: Double);
    procedure ActionM(Arg: Pointer);
    function LabelIndex(const L: string): Integer;
    procedure DoOp(Op: TJsonValue; Top: Boolean);
  end;

var
  GoldenRun: TGoldenRun;

function GTime: Double;
begin
  Result := GoldenRun.TimeM;
end;

procedure GDelay(D: Double);
begin
  GoldenRun.DelayM(D);
end;

procedure GAction(Arg: Pointer);
begin
  GoldenRun.ActionM(Arg);
end;

procedure TGoldenRun.Push(V: TJsonValue);
begin
  SetLength(Log, Length(Log) + 1);
  Log[High(Log)] := V;
end;

function TGoldenRun.TimeM: Double;
begin
  Result := Clock;
end;

procedure TGoldenRun.DelayM(D: Double);
begin
  { sched.run calls delayfunc(0) (an int) after each action; every other
    call passes time - now, a float that is > 0. }
  if D = 0 then
    Push(JsonArray([JsonString('delay'), JsonInt(0), JsonNumber(Clock)]))
  else
    Push(JsonArray([JsonString('delay'), JsonNumber(D), JsonNumber(Clock)]));
  Clock := Clock + D * Factors.Items[K mod Length(Factors.Items)].NumberValue;
  Inc(K);
end;

function TGoldenRun.LabelIndex(const L: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(Labels) do
    if Labels[I] = L then
      Exit(I);
  SetLength(Labels, Length(Labels) + 1);
  SetLength(Events, Length(Events) + 1);
  Labels[High(Labels)] := L;
  Events[High(Events)] := Default(TSchedEvent);
  Events[High(Events)].Sequence := -1;  { never entered: not in queue }
  Result := High(Labels);
end;

procedure TGoldenRun.ActionM(Arg: Pointer);
var
  L: string;
  I, J: Integer;
  Sub: TJsonValue;
begin
  L := Labels[PtrUInt(Arg)];
  Push(JsonArray([JsonString('act'), JsonString(L), JsonNumber(Clock)]));
  for I := 0 to High(Acts.Keys) do
    if Acts.Keys[I] = L then
    begin
      Sub := Acts.Values[I];
      for J := 0 to High(Sub.Items) do
        DoOp(Sub.Items[J], False);
    end;
end;

function NumOf(V: TJsonValue): Double;
begin
  if V.IsInt then
    Result := V.IntValue
  else
    Result := V.NumberValue;
end;

procedure TGoldenRun.DoOp(Op: TJsonValue; Top: Boolean);
var
  Kind, Lab: string;
  Idx, I: Integer;
  Ev: TSchedEvent;
  R: Double;
  Q: TSchedEventArray;
  Arr: TJsonValue;
begin
  Kind := Op.Items[0].StringValue;
  if (Kind = 'enter') or (Kind = 'enterabs') then
  begin
    Lab := Op.Items[3].StringValue;
    Idx := LabelIndex(Lab);
    if Kind = 'enter' then
    begin
      if UseMethods then
        Ev := S.Enter(NumOf(Op.Items[1]), Op.Items[2].IntValue, @ActionM,
          Pointer(PtrInt(Idx)))
      else
        Ev := S.Enter(NumOf(Op.Items[1]), Op.Items[2].IntValue, @GAction,
          Pointer(PtrInt(Idx)));
    end
    else if UseMethods then
      Ev := S.EnterAbs(NumOf(Op.Items[1]), Op.Items[2].IntValue, @ActionM,
        Pointer(PtrInt(Idx)))
    else
      Ev := S.EnterAbs(NumOf(Op.Items[1]), Op.Items[2].IntValue, @GAction,
        Pointer(PtrInt(Idx)));
    Events[Idx] := Ev;
    if Top then
      Push(JsonArray([JsonString('enter'), JsonString(Lab), JsonNumber(Ev.Time),
        JsonInt(Ev.Priority), JsonInt(Ev.Sequence)]));
  end
  else if Kind = 'cancel' then
  begin
    Lab := Op.Items[1].StringValue;
    Idx := LabelIndex(Lab);
    if Top then
      try
        S.Cancel(Events[Idx]);
        Push(JsonArray([JsonString('cancel'), JsonString(Lab), JsonNull]));
      except
        on E: ESchedError do
          Push(JsonArray([JsonString('cancel'), JsonString(Lab),
            JsonString('E:ValueError:' + E.Message)]));
      end
    else
      S.Cancel(Events[Idx]);
  end
  else if Kind = 'advance' then
    Clock := Clock + NumOf(Op.Items[1])
  else if Kind = 'raise' then
    raise ESchedBoom.Create('boom-' + Op.Items[1].StringValue)
  else if Kind = 'run' then
  begin
    try
      R := S.Run(Op.Items[1].BoolValue);
      if R = 0 then
        Push(JsonArray([JsonString('run'), JsonNull]))
      else
        Push(JsonArray([JsonString('run'), JsonNumber(R)]));
    except
      on E: ESchedBoom do
        Push(JsonArray([JsonString('run'), JsonString('E:RuntimeError:' + E.Message)]));
      on E: ESchedError do
        Push(JsonArray([JsonString('run'), JsonString('E:ValueError:' + E.Message)]));
    end;
  end
  else if Kind = 'empty' then
    Push(JsonArray([JsonString('empty'), JsonBool(S.Empty)]))
  else if Kind = 'queue' then
  begin
    Q := S.QueueList;
    Arr := JsonArray([]);
    SetLength(Arr.Items, Length(Q));
    for I := 0 to High(Q) do
      Arr.Items[I] := JsonArray([JsonNumber(Q[I].Time), JsonInt(Q[I].Priority),
        JsonInt(Q[I].Sequence), JsonString(Labels[PtrUInt(Q[I].Arg)])]);
    Push(JsonArray([JsonString('queue'), Arr]));
  end;
end;

function RunSchedCase(const C: string; UseMethods: Boolean): string;
var
  J, Ops: TJsonValue;
  I: Integer;
begin
  J := JsonParse(C);
  GoldenRun := TGoldenRun.Create;
  try
    GoldenRun.Clock := NumOf(JsonGet(J, 't0'));
    GoldenRun.K := 0;
    GoldenRun.Factors := JsonGet(J, 'f');
    GoldenRun.Acts := JsonGet(J, 'acts');
    GoldenRun.UseMethods := UseMethods;
    if UseMethods then
      GoldenRun.S := TScheduler.CreateM(@GoldenRun.TimeM, @GoldenRun.DelayM)
    else
      GoldenRun.S := TScheduler.Create(@GTime, @GDelay);
    try
      Ops := JsonGet(J, 'ops');
      for I := 0 to High(Ops.Items) do
        GoldenRun.DoOp(Ops.Items[I], True);
    finally
      GoldenRun.S.Free;
    end;
    Result := JsonDump(JsonArray(GoldenRun.Log), -1, True);
  finally
    GoldenRun.Free;
  end;
end;

procedure TestGoldens;
var
  I, Bad: Integer;
  Got: string;
begin
  Bad := 0;
  for I := 0 to SchedCaseCount - 1 do
  begin
    { plain procedures for even cases, methods for odd ones }
    Got := RunSchedCase(SchedCases[I], Odd(I));
    if Got <> SchedExpected[I] then
    begin
      Inc(Bad);
      if Bad <= 20 then
        WriteLn('golden ', I, ': ', Copy(SchedCases[I], 1, 300), LineEnding,
          '  got      ', Copy(Got, 1, 600), LineEnding,
          '  expected ', Copy(SchedExpected[I], 1, 600));
    end;
    Check(Got = SchedExpected[I], 'sched golden ' + IntToStr(I));
  end;
end;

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

  TestGoldens;

  if TestFinish <> 0 then
    Halt(1);
end.
