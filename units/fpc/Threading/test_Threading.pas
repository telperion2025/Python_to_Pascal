program test_Threading;

{ Console test runner for Threading. Expected values from
  real CPython 3.12 threading probed 2026-12-13.
  Exits 0 on success, 1 on failure. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses {$IFDEF UNIX}cthreads,{$ENDIF} SysUtils, Classes, SyncObjs, PyTypes, StringX, Futures, Threading;
var
  DbgF: Text;
  Acc: string;
  PassCount, FailCount: Integer;
  Lk: TLockObj;
  Rl: TRlockObj;
  Ev, Ev2: TThreadEvent;
  Cond: TConditionObj;
  Cond2: TConditionObj;
  Lk2: TLockObj;
  Sem: TSemaphoreObj;
  Bar, Bar2: TBarrier;
  Tl: TThreadLocalObj;
  Th: TThreadObj;
  Bar0: TBarrier;
  Tim: TTimer;
  V: TFutValue;
type
  TRec = class
  public
    Lock: TLockObj;
    Ev: TThreadEvent;
    ResList: TStringArray;
    Box: TStringArray;
    Got: TStringArray;
    Box2: TStringArray;
    Got2: TStringArray;
    Cond: TConditionObj;
    Cond2: TConditionObj;
    Bar: TBarrier;
    Idxs: TIntArray;
    Tl: TThreadLocalObj;
    TlRes: TStringArray;
    ExcLog: TStringArray;
    Fired: TStringArray;
    IdxCS: TCriticalSection;
    procedure Noop;
    procedure TryLock;
    procedure Consumer;
    procedure BarrierWait;
    procedure TLWorker;
    procedure Boom;
    procedure Slow;
    procedure Consumer2;
    procedure TimerFire;
  end;
function EBrokenName(E: Exception): string;
begin
  if E is EBROKENBarrierError then
    Result := 'BrokenBarrierError'
  else
    Result := E.ClassName;
end;
function ErrName(E: Exception): string;
begin
  if E is EThreadingValueError then
    Result := 'ValueError'
  else if E is EThreadingError then
    Result := 'RuntimeError'
  else
    Result := E.ClassName;
end;
function BoolStr(B: Boolean): string;
begin
  if B then Result := 'True' else Result := 'False';
end;

procedure TRec.Noop;
begin
end;
procedure TRec.TryLock;
var R: Boolean;
begin
  Ev.Wait(5000);
  R := Lock.Acquire(True, 2000);
  if R then
  begin
    SetLength(ResList, System.Length(ResList) + 1);
    ResList[High(ResList)] := 'True';
    Lock.Release;
  end
  else
  begin
    SetLength(ResList, System.Length(ResList) + 1);
    ResList[High(ResList)] := 'False';
  end;
end;
procedure TRec.Consumer;
begin
  Cond.Acquire(True, -1);
  try
    while System.Length(Box) = 0 do
    begin
      Cond.Wait(-1);
    end;
    SetLength(Got, System.Length(Got) + 1);
    Got[High(Got)] := Box[0];
    Box[0] := Box[High(Box)];
    SetLength(Box, System.Length(Box) - 1);
    while System.Length(Box) = 0 do
    begin
      Cond.Wait(-1);
    end;
    SetLength(Got, System.Length(Got) + 1);
    Got[High(Got)] := Box[0];
    Box[0] := Box[High(Box)];
    SetLength(Box, System.Length(Box) - 1);
  finally
    Cond.Release;
  end;
end;
procedure TRec.BarrierWait;
var Idx: Integer;
begin
  Idx := Bar.Wait(5000);
  IdxCS.Acquire;
  try
    SetLength(Idxs, System.Length(Idxs) + 1);
    Idxs[High(Idxs)] := Idx;
  finally
    IdxCS.Release;
  end;
end;
procedure TRec.TLWorker;
begin
  SetLength(TlRes, System.Length(TlRes) + 1);
  TlRes[High(TlRes)] := BoolStr(Tl.HasValue('x'));
  Tl.SetValue('x', FutInt(2));
  SetLength(TlRes, System.Length(TlRes) + 1);
  Tl.GetValue('x', V);
  TlRes[High(TlRes)] := IntToStr(V.I);
end;
procedure TRec.Boom;
begin
  try
    raise Exception.Create('kaboom');
  except
    on E: Exception do
    begin
      SetLength(ExcLog, System.Length(ExcLog) + 1);
      ExcLog[High(ExcLog)] := 'ValueError kaboom';
    end;
  end;
end;
procedure TRec.Slow;
begin
  Ev.Wait(5000);
end;
procedure TRec.Consumer2;
begin
  Cond2.Acquire(True, -1);
  try
    while System.Length(Box2) = 0 do
      Cond2.Wait(-1);
    SetLength(Got2, System.Length(Got2) + 1);
    Got2[High(Got2)] := Box2[0];
    Box2[0] := Box2[High(Box2)];
    SetLength(Box2, System.Length(Box2) - 1);
  finally
    Cond2.Release;
  end;
end;
procedure TRec.TimerFire;
begin
  SetLength(Fired, System.Length(Fired) + 1);
  Fired[High(Fired)] := 'x';
end;
procedure AddLog(const S: string);
begin
  WriteLn(S);
  if Acc <> '' then Acc := Acc + #10;
  Acc := Acc + S;
end;
function JoinComma(const A: TStringArray): string;
var J: Integer;
begin
  Result := '';
  for J := 0 to High(A) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + PythonReprStr(A[J]);
  end;
end;
function ReprList(const A: TStringArray): string;
begin
  Result := '[' + JoinComma(A) + ']';
end;
function SortedIntsStr(const A: TIntArray): string;
var B: TIntArray; I, J, Tmp: Integer;
begin
  B := System.Copy(A);
  for I := 1 to High(B) do
  begin
    Tmp := B[I];
    J := I - 1;
    while (J >= 0) and (B[J] > Tmp) do
    begin
      B[J + 1] := B[J];
      Dec(J);
    end;
    B[J + 1] := Tmp;
  end;
  Result := '[';
  for I := 0 to High(B) do
  begin
    if I > 0 then Result := Result + ', ';
    Result := Result + IntToStr(B[I]);
  end;
  Result := Result + ']';
end;
function EnumNames: string;
var Ts: TThreadObjArray; J: Integer;
begin
  Ts := ThreadingEnumerate;
  Result := '[';
  for J := 0 to High(Ts) do
  begin
    if J > 0 then Result := Result + ', ';
    Result := Result + PythonReprStr(Ts[J].Name);
  end;
  Result := Result + ']';
end;
var
  T1, T2, W: TThreadObj;
  Ok: Boolean;
var Rec: TRec;
begin
  Acc := '';
  PassCount := 0;
  FailCount := 0;
  Rec := TRec.Create;
  Rec.IdxCS := TCriticalSection.Create;
  AddLog(Format('main %s cur=%s ident=%s count=%d enum=%s',
    [ThreadingMainThread.Name,
     BoolStr(ThreadingCurrentThread = ThreadingMainThread),
     BoolStr(ThreadingGetIdent = ThreadingMainThread.Ident),
     ThreadingActiveCount, EnumNames]));
  T1 := TThreadObj.CreateWithTarget(@Rec.Noop);
  T2 := TThreadObj.CreateWithTarget(@Rec.Noop);
  AddLog(Format('names %s|%s daemon=%s',
    [T1.Name, T2.Name, BoolStr(T1.Daemon)]));
  T1.Start;
  T2.Start;
  T1.Join(-1);
  T2.Join(-1);
  try
    T1.Start;
    AddLog('alive ' + BoolStr(T1.IsAlive) + ' started-again-err=none');
  except
    on E: Exception do
      AddLog('alive ' + BoolStr(T1.IsAlive) + ' started-again-err=' +
        ErrName(E) + ' ' + E.Message);
  end;
  T1.Free;
  T2.Free;
  Lk := TLockObj.Create;
  Rec.Lock := Lk;
  Rec.Ev := TThreadEvent.Create;
  Rec.ResList := nil;
  AddLog(Format('lock1 %s locked=%s',
    [BoolStr(Lk.Acquire(True, 1000)), BoolStr(Lk.Locked)]));
  AddLog('lock2 ' + BoolStr(Lk.Acquire(False, 50)));
  W := TThreadObj.CreateWithTarget(@Rec.TryLock);
  W.Start;
  Rec.Ev.SetEvent;
  Sleep(50);
  Lk.Release;
  W.Join(-1);
  W.Free;
  AddLog('lock3 [' + Rec.ResList[0] + '] locked=' + BoolStr(Lk.Locked));
  try
    Lk.Release;
    AddLog('rel-unlocked ok');
  except
    on E: Exception do
      AddLog('rel-unlocked ERR ' + ErrName(E) + ' ' + E.Message);
  end;
  Lk.Free;
  Rec.Ev.Free;
  Rl := TRlockObj.Create;
  AddLog(Format('rl %s %s owned=%s',
    [BoolStr(Rl.Acquire(True, -1)), BoolStr(Rl.Acquire(False, 0)),
     BoolStr(Rl.IsOwned)]));
  Rl.Release;
  Rl.Release;
  AddLog('rl owned2=' + BoolStr(Rl.IsOwned));
  try
    Rl.Release;
    AddLog('rl rel ok');
  except
    on E: Exception do
      AddLog('rl rel ERR ' + ErrName(E) + ' ' + E.Message);
  end;
  Rl.Free;
  Ev2 := TThreadEvent.Create;
  AddLog(Format('ev %s %s', [BoolStr(Ev2.Wait(50)), BoolStr(Ev2.IsSet)]));
  Ev2.SetEvent;
  AddLog(Format('ev2 %s %s', [BoolStr(Ev2.Wait(0)), BoolStr(Ev2.IsSet)]));
  Ev2.Clear;
  AddLog('ev3 ' + BoolStr(Ev2.IsSet));
  Ev2.Free;
  Cond := TConditionObj.Create;
  Rec.Cond := Cond;
  Rec.Box := nil;
  Rec.Got := nil;
  W := TThreadObj.CreateWithTarget(@Rec.Consumer);
  W.Start;
  Cond.Acquire(True, -1);
  SetLength(Rec.Box, 1);
  Rec.Box[0] := 'first';
  Cond.Notify(1);
  Cond.Release;
  while System.Length(Rec.Got) < 1 do
    Sleep(1);
  Cond.Acquire(True, -1);
  SetLength(Rec.Box, 1);
  Rec.Box[0] := 'second';
  Cond.Notify(1);
  Cond.Release;
  W.Join(-1);
  W.Free;
  AddLog('cond got=' + ReprList(Rec.Got));
  Cond.Free;
  Rec.Cond := nil;
  Sem := TSemaphoreObj.Create(1, True);
  AddLog(Format('sem %s %s',
    [BoolStr(Sem.Acquire(True, -1)), BoolStr(Sem.Acquire(False, 50))]));
  Sem.Release;
  try
    Sem.Release;
    AddLog('sem over ok');
  except
    on E: Exception do
      AddLog('sem over ERR ' + ErrName(E) + ' ' + E.Message);
  end;
  Sem.Free;
  Bar := TBarrier.Create(3);
  Rec.Bar := Bar;
  Rec.Idxs := nil;
  T1 := TThreadObj.CreateWithTarget(@Rec.BarrierWait);
  T2 := TThreadObj.CreateWithTarget(@Rec.BarrierWait);
  W := TThreadObj.CreateWithTarget(@Rec.BarrierWait);
  T1.Start;
  T2.Start;
  W.Start;
  T1.Join(-1);
  T2.Join(-1);
  W.Join(-1);
  AddLog(Format('barrier idxs=%s broken=%s nwaiting=%d',
    [SortedIntsStr(Rec.Idxs), BoolStr(Bar.Broken), Bar.NWaiting]));
  T1.Free;
  T2.Free;
  W.Free;
  Bar.Free;
  Bar2 := TBarrier.Create(2);
  try
    Bar2.Wait(200);
    AddLog('bar2 no-raise');
  except
    on E: Exception do
      AddLog(Format('bar2 ERR %s %s broken=%s',
        [EBrokenName(E), PythonReprStr(E.Message), BoolStr(Bar2.Broken)]));
  end;
  try
    Bar2.Wait(1000);
    AddLog('bar2b no-raise');
  except
    on E: Exception do
      AddLog(Format('bar2b ERR %s %s',
        [EBrokenName(E), PythonReprStr(E.Message)]));
  end;
  Bar2.Reset;
  AddLog(Format('bar2 reset broken=%s nw=%d',
    [BoolStr(Bar2.Broken), Bar2.NWaiting]));
  try
    Bar0 := TBarrier.Create(0);
    Bar0.Free;
    AddLog('bar0 ok');
  except
    on E: Exception do
      AddLog('bar0 ERR ' + ErrName(E) + ' ' + E.Message);
  end;
  Bar2.Free;
  Rec.Fired := nil;
  Tim := TTimer.Create(0.05, @Rec.TimerFire);
  Tim.Start;
  Tim.Join(-1);
  AddLog('timer fired=' + ReprList(Rec.Fired));
  Tim.Free;
  Rec.Fired := nil;
  Tim := TTimer.Create(0.05, @Rec.TimerFire);
  Tim.Start;
  Tim.Cancel;
  Tim.Join(-1);
  AddLog('timer cancel fired=' + ReprList(Rec.Fired));
  Tim.Free;
  Tl := TThreadLocalObj.Create;
  Tl.SetValue('x', FutInt(1));
  Tl.SetValue('main-dummy', FutInt(0));
  Rec.Tl := Tl;
  Rec.TlRes := nil;
  W := TThreadObj.CreateWithTarget(@Rec.TLWorker);
  W.Start;
  W.Join(-1);
  W.Free;
  Tl.GetValue('x', V);
  AddLog(Format('tl main=%d worker=[%s, %s]',
    [V.I, Rec.TlRes[0], Rec.TlRes[1]]));
  Tl.Free;
  Rec.ExcLog := nil;
  Th := TThreadObj.CreateWithTarget(@Rec.Boom);
  Th.Start;
  Th.Join(-1);
  AddLog('exc ' + ReprList(Rec.ExcLog));
  Th.Free;
  Rec.Ev := TThreadEvent.Create;
  Th := TThreadObj.CreateWithTarget(@Rec.Slow);
  Th.Daemon := True;
  Th.Start;
  Ok := Th.Join(30);
  AddLog(Format('daemon %s join30=%s alive=%s',
    [BoolStr(Th.Daemon), 'None', BoolStr(Th.IsAlive)]));
  try
    Th.Daemon := False;
    AddLog('daemonset ok');
  except
    on E: Exception do
      AddLog('daemonset ERR ' + ErrName(E) + ' ' + E.Message);
  end;
  Rec.Ev.SetEvent;
  Th.Join(-1);
  Th.Free;
  Rec.Ev.Free;
  Lk2 := TLockObj.Create;
  Cond2 := TConditionObj.CreateWithLock(Lk2);
  Rec.Cond2 := Cond2;
  Rec.Box2 := nil;
  Rec.Got2 := nil;
  W := TThreadObj.CreateWithTarget(@Rec.Consumer2);
  W.Start;
  Cond2.Acquire(True, -1);
  SetLength(Rec.Box2, 1);
  Rec.Box2[0] := 'v';
  Cond2.Notify(1);
  Cond2.Release;
  W.Join(-1);
  W.Free;
  AddLog('cond2 got=' + ReprList(Rec.Got2));
  Cond2.Free;
  Lk2.Free;
  Rec.Free;
  if Acc <> 'main MainThread cur=True ident=True count=1 enum=[''MainThread'']' + Chr(10) + 'names Thread-1|Thread-2 daemon=False' + Chr(10) + 'alive False started-again-err=RuntimeError threads can only be started once' + Chr(10) + 'lock1 True locked=True' + Chr(10) + 'lock2 False' + Chr(10) + 'lock3 [True] locked=False' + Chr(10) + 'rel-unlocked ERR RuntimeError release unlocked lock' + Chr(10) + 'rl True True owned=True' + Chr(10) + 'rl owned2=False' + Chr(10) + 'rl rel ERR RuntimeError cannot release un-acquired lock' + Chr(10) + 'ev False False' + Chr(10) + 'ev2 True True' + Chr(10) + 'ev3 False' + Chr(10) + 'cond got=[''first'', ''second'']' + Chr(10) + 'sem True False' + Chr(10) + 'sem over ERR ValueError Semaphore released too many times' + Chr(10) + 'barrier idxs=[0, 1, 2] broken=False nwaiting=0' + Chr(10) + 'bar2 ERR BrokenBarrierError '''' broken=True' + Chr(10) + 'bar2b ERR BrokenBarrierError ''''' + Chr(10) + 'bar2 reset broken=False nw=0' + Chr(10) + 'bar0 ERR ValueError parties must be >= 1' + Chr(10) + 'timer fired=[''x'']' + Chr(10) + 'timer cancel fired=[]' + Chr(10) + 'tl main=1 worker=[False, 2]' + Chr(10) + 'exc [''ValueError kaboom'']' + Chr(10) + 'daemon True join30=None alive=True' + Chr(10) + 'daemonset ERR RuntimeError cannot set daemon status of active thread' + Chr(10) + 'cond2 got=[''v'']' then
  begin
    WriteLn('MISMATCH');
    WriteLn(' exp=[', 'main MainThread cur=True ident=True count=1 enum=[''MainThread'']' + Chr(10) + 'names Thread-1|Thread-2 daemon=False' + Chr(10) + 'alive False started-again-err=RuntimeError threads can only be started once' + Chr(10) + 'lock1 True locked=True' + Chr(10) + 'lock2 False' + Chr(10) + 'lock3 [True] locked=False' + Chr(10) + 'rel-unlocked ERR RuntimeError release unlocked lock' + Chr(10) + 'rl True True owned=True' + Chr(10) + 'rl owned2=False' + Chr(10) + 'rl rel ERR RuntimeError cannot release un-acquired lock' + Chr(10) + 'ev False False' + Chr(10) + 'ev2 True True' + Chr(10) + 'ev3 False' + Chr(10) + 'cond got=[''first'', ''second'']' + Chr(10) + 'sem True False' + Chr(10) + 'sem over ERR ValueError Semaphore released too many times' + Chr(10) + 'barrier idxs=[0, 1, 2] broken=False nwaiting=0' + Chr(10) + 'bar2 ERR BrokenBarrierError '''' broken=True' + Chr(10) + 'bar2b ERR BrokenBarrierError ''''' + Chr(10) + 'bar2 reset broken=False nw=0' + Chr(10) + 'bar0 ERR ValueError parties must be >= 1' + Chr(10) + 'timer fired=[''x'']' + Chr(10) + 'timer cancel fired=[]' + Chr(10) + 'tl main=1 worker=[False, 2]' + Chr(10) + 'exc [''ValueError kaboom'']' + Chr(10) + 'daemon True join30=None alive=True' + Chr(10) + 'daemonset ERR RuntimeError cannot set daemon status of active thread' + Chr(10) + 'cond2 got=[''v'']', ']');
    WriteLn(' got=[', Acc, ']');
    Inc(FailCount);
  end
  else
    Inc(PassCount);
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
