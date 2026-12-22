program test_Threading;

{ Console test runner for Threading.

  threading_goldens.inc holds sessions recorded from real CPython
  3.12.13 Lib/threading.py by src/threading_goldens.py: Lock, RLock,
  Condition, Semaphore, BoundedSemaphore, Event, Barrier and local
  used from the main thread with their argument checks and errors,
  threads with names, daemon flags, start/join errors, excepthook
  variants and Timer, and handshake-synchronized scenarios between
  threads. This runner plays every session the way the generator plays
  it and compares the per-operation results, the threads' logs, the
  excepthook records and stderr. Exits 0 on success, 1 on failure.
  THCASE=<n> runs one golden. }

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, Math, PyTypes, Json, StringX, Threading;

{$I threading_goldens.inc}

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

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual, What +
    Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

function BoolRepr(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function ErrText(E: TObject): string;
var
  T: string;
begin
  T := ThreadingPyTypeOf(E);
  if Pos('.', T) > 0 then
    T := Copy(T, LastDelimiter('.', T) + 1, MaxInt);
  if E is Exception then
    Result := 'E:' + T + ':' + Exception(E).Message
  else
    Result := 'E:' + T + ':';
end;

{ ---- the session ---- }

type
  TLog = class
  private
    FLines: TStringList;
    FLock: TRTLCriticalSection;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add(const S: string);
    function Joined(const Sep: string): string;
  end;

  TSession = class;

  { a thread's target: runs a body of operations into its own log }
  TBody = class
  public
    S: TSession;
    Body: TJsonValue;
    Log: TLog;
    procedure Go;
  end;

  { a Barrier action }
  TAction = class
  public
    Log: TLog;
    Fail: Boolean;
    procedure Act;
  end;

  TSession = class
  public
    Names: TStringList;     { objects by name; Objects[] the object }
    Kinds: TStringList;
    Threads: TStringList;   { keys in creation order }
    TLogs: TStringList;     { key -> TLog }
    Bodies: TList;
    Actions: TList;
    Hooklog: TLog;
    Main: TLog;
    Lock: TRTLCriticalSection;
    constructor Create;
    destructor Destroy; override;
    function Obj(const Name: string): TObject;
    procedure Put(const Name, Kind: string; O: TObject);
    function Norm(const S: string; Me: TThrThread): string;
    procedure RunOp(const Op: TJsonValue; Log: TLog; Propagate: Boolean);
    function DoOp(const Op: TJsonValue; Log: TLog): string;
    procedure MakeThread(const Key: string; const Body, Opts: TJsonValue);
  end;

var
  Sess: TSession;

constructor TLog.Create;
begin
  inherited Create;
  FLines := TStringList.Create;
  InitCriticalSection(FLock);
end;

destructor TLog.Destroy;
begin
  FLines.Free;
  DoneCriticalSection(FLock);
  inherited Destroy;
end;

procedure TLog.Add(const S: string);
begin
  EnterCriticalSection(FLock);
  FLines.Add(S);
  LeaveCriticalSection(FLock);
end;

function TLog.Joined(const Sep: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to FLines.Count - 1 do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + FLines[I];
  end;
end;

procedure TBody.Go;
var
  I: Integer;
begin
  for I := 0 to High(Body.Items) do
    S.RunOp(Body.Items[I], Log, Body.Items[I].Items[0].StringValue = 'raise');
end;

procedure TAction.Act;
begin
  if Fail then
    raise EThreadingError.CreatePy('ValueError', 'action failed');
  Log.Add('action');
end;

constructor TSession.Create;
begin
  inherited Create;
  Names := TStringList.Create;
  Kinds := TStringList.Create;
  Threads := TStringList.Create;
  TLogs := TStringList.Create;
  Bodies := TList.Create;
  Actions := TList.Create;
  Hooklog := TLog.Create;
  Main := TLog.Create;
  InitCriticalSection(Lock);
end;

destructor TSession.Destroy;
var
  I: Integer;
begin
  { threads first (they wait for their OS threads), then the rest }
  for I := 0 to Names.Count - 1 do
    if Names.Objects[I] is TThrThread then
    begin
      Names.Objects[I].Free;
      Names.Objects[I] := nil;
    end;
  for I := Names.Count - 1 downto 0 do
    Names.Objects[I].Free;
  for I := 0 to TLogs.Count - 1 do
    TLogs.Objects[I].Free;
  for I := 0 to Bodies.Count - 1 do
    TObject(Bodies[I]).Free;
  for I := 0 to Actions.Count - 1 do
    TObject(Actions[I]).Free;
  Names.Free;
  Kinds.Free;
  Threads.Free;
  TLogs.Free;
  Bodies.Free;
  Actions.Free;
  Hooklog.Free;
  Main.Free;
  DoneCriticalSection(Lock);
  inherited Destroy;
end;

function TSession.Obj(const Name: string): TObject;
var
  I: Integer;
begin
  EnterCriticalSection(Lock);
  try
    I := Names.IndexOf(Name);
    if I < 0 then
      raise Exception.Create('no object ' + Name);
    Result := Names.Objects[I];
  finally
    LeaveCriticalSection(Lock);
  end;
end;

procedure TSession.Put(const Name, Kind: string; O: TObject);
var
  I: Integer;
begin
  EnterCriticalSection(Lock);
  try
    I := Names.IndexOf(Name);
    if I >= 0 then
    begin
      { a rebinding keeps the old object alive until the end }
      Names.Add('~' + Name + IntToStr(Names.Count));
      Names.Objects[Names.Count - 1] := Names.Objects[I];
      Kinds.Add(Kinds[I]);
      Names.Objects[I] := O;
      Kinds[I] := Kind;
    end
    else
    begin
      Names.AddObject(Name, O);
      Kinds.Add(Kind);
    end;
  finally
    LeaveCriticalSection(Lock);
  end;
end;

function KindOf(const Name: string): string;
var
  I: Integer;
begin
  I := Sess.Names.IndexOf(Name);
  Result := Sess.Kinds[I];
end;

function ReplaceAddrs(const S: string): string;
var
  I, J: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if (S[I] = '0') and (I < Length(S)) and (S[I + 1] = 'x') and
      (I + 2 <= Length(S)) and (S[I + 2] in ['0'..'9', 'a'..'f']) then
    begin
      J := I + 2;
      while (J <= Length(S)) and (S[J] in ['0'..'9', 'a'..'f']) do
        Inc(J);
      Result := Result + '0xADDR';
      I := J;
    end
    else
    begin
      Result := Result + S[I];
      Inc(I);
    end;
  end;
end;

{ replace the decimal number N where it is a whole number, so that
  short Windows thread ids inside longer ones stay intact }
function ReplaceNum(const S: string; N: QWord; const Rep: string): string;
var
  D: string;
  I, L: Integer;
begin
  D := IntToStr(N);
  L := Length(D);
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if (Copy(S, I, L) = D) and ((I = 1) or not (S[I - 1] in ['0'..'9'])) and
      ((I + L > Length(S)) or not (S[I + L] in ['0'..'9'])) then
    begin
      Result := Result + Rep;
      Inc(I, L);
    end
    else
    begin
      Result := Result + S[I];
      Inc(I);
    end;
  end;
end;

function TSession.Norm(const S: string; Me: TThrThread): string;
var
  I: Integer;
  T: TThrThread;
begin
  Result := ReplaceAddrs(S);
  if (Me <> nil) and (Me.Ident <> 0) then
    Result := ReplaceNum(Result, Me.Ident, '<id:self>');
  Result := ReplaceNum(Result, ThreadingMainThread.Ident, '<id:main>');
  for I := 0 to Threads.Count - 1 do
  begin
    T := TThrThread(Obj(Threads[I]));
    if (T.Ident <> 0) and T.IsAlive then
      Result := ReplaceNum(Result, T.Ident, '<id:' + Threads[I] + '>');
  end;
end;

function ArgBool(const Op: TJsonValue; I: Integer; Def: Boolean): Boolean;
begin
  if I > High(Op.Items) then
    Result := Def
  else
    Result := Op.Items[I].BoolValue;
end;

{ a timeout argument: None (THR_NONE), a number, 'nan' or 'inf' }
function ArgTime(const Op: TJsonValue; I: Integer; Def: Double): Double;
var
  V: TJsonValue;
begin
  if I > High(Op.Items) then
    Exit(Def);
  V := Op.Items[I];
  case V.Kind of
    jkNull: Result := THR_NONE;
    jkString:
      if V.StringValue = 'nan' then
        Result := NaN
      else
        Result := Infinity;
  else
    if V.IsInt then
      Result := V.IntValue
    else
      Result := V.NumberValue;
  end;
end;

function ArgInt(const Op: TJsonValue; I: Integer; Def: Int64): Int64;
begin
  if I > High(Op.Items) then
    Result := Def
  else
    Result := Op.Items[I].IntValue;
end;

function VBool(B: Boolean): string;
begin
  Result := 'V:' + BoolRepr(B);
end;

procedure RecordHook(const Args: TThrExceptHookArgs);
var
  N: string;
begin
  if Args.Thread <> nil then
    N := Args.Thread.Name
  else
    N := 'None';
  Sess.Hooklog.Add('H:' + Args.ExcType + ':' + Args.ExcMessage + ':' + N);
end;

procedure RaisingHook(const Args: TThrExceptHookArgs);
begin
  raise EThreadingError.CreatePy('ValueError', 'hook failed');
end;

function CallOp(const Op: TJsonValue; Log: TLog): string;
var
  Name, Meth, Kind: string;
  O: TObject;
begin
  Result := '';
  Name := Op.Items[1].StringValue;
  Meth := Op.Items[2].StringValue;
  O := Sess.Obj(Name);
  Kind := KindOf(Name);
  if Meth = 'repr' then
  begin
    if O is TThrLock then
      Result := TThrLock(O).Repr
    else if O is TThrRLock then
      Result := TThrRLock(O).Repr
    else if O is TThrCondition then
      Result := TThrCondition(O).Repr
    else if O is TThrSemaphore then
      Result := TThrSemaphore(O).Repr
    else if O is TThrEvent then
      Result := TThrEvent(O).Repr
    else if O is TThrBarrier then
      Result := TThrBarrier(O).Repr;
    Exit('R:' + Sess.Norm(Result, nil));
  end;
  if Kind = 'lock' then
  begin
    if Meth = 'acquire' then
      Result := VBool(TThrLock(O).Acquire(ArgBool(Op, 3, True),
        ArgTime(Op, 4, -1)))
    else if Meth = 'release' then
      TThrLock(O).Release
    else if Meth = 'locked' then
      Result := VBool(TThrLock(O).Locked);
  end
  else if Kind = 'rlock' then
  begin
    if Meth = 'acquire' then
      Result := VBool(TThrRLock(O).Acquire(ArgBool(Op, 3, True),
        ArgTime(Op, 4, -1)))
    else if Meth = 'release' then
      TThrRLock(O).Release
    else if Meth = '_is_owned' then
      Result := VBool(TThrRLock(O).IsOwned)
    else if Meth = '_recursion_count' then
      Result := 'V:' + IntToStr(TThrRLock(O).RecursionCount);
  end
  else if Kind = 'cond' then
  begin
    if Meth = 'acquire' then
      Result := VBool(TThrCondition(O).Acquire(ArgBool(Op, 3, True),
        ArgTime(Op, 4, -1)))
    else if Meth = 'release' then
      TThrCondition(O).Release
    else if Meth = 'wait' then
      Result := VBool(TThrCondition(O).Wait(ArgTime(Op, 3, THR_NONE)))
    else if Meth = 'wait_for' then
      Result := VBool(TThrCondition(O).WaitFor(
        @TThrEvent(Sess.Obj(Op.Items[3].StringValue)).IsSet,
        ArgTime(Op, 4, THR_NONE)))
    else if Meth = 'notify' then
      TThrCondition(O).Notify(ArgInt(Op, 3, 1))
    else if Meth = 'notify_all' then
      TThrCondition(O).NotifyAll;
  end
  else if (Kind = 'sem') or (Kind = 'bsem') then
  begin
    if Meth = 'acquire' then
      Result := VBool(TThrSemaphore(O).Acquire(ArgBool(Op, 3, True),
        ArgTime(Op, 4, THR_NONE)))
    else if Meth = 'release' then
      TThrSemaphore(O).Release(ArgInt(Op, 3, 1));
  end
  else if Kind = 'event' then
  begin
    if Meth = 'set' then
      TThrEvent(O).SetEvent
    else if Meth = 'clear' then
      TThrEvent(O).Clear
    else if Meth = 'is_set' then
      Result := VBool(TThrEvent(O).IsSet)
    else if Meth = 'wait' then
      Result := VBool(TThrEvent(O).Wait(ArgTime(Op, 3, THR_NONE)));
  end
  else if Kind = 'barrier' then
  begin
    if Meth = 'wait' then
      Result := 'V:' + IntToStr(TThrBarrier(O).Wait(ArgTime(Op, 3, THR_NONE)))
    else if Meth = 'reset' then
      TThrBarrier(O).Reset
    else if Meth = 'abort' then
      TThrBarrier(O).Abort
    else if Meth = 'parties' then
      Result := 'V:' + IntToStr(TThrBarrier(O).Parties)
    else if Meth = 'n_waiting' then
      Result := 'V:' + IntToStr(TThrBarrier(O).NWaiting)
    else if Meth = 'broken' then
      Result := VBool(TThrBarrier(O).Broken);
  end
  else if Kind = 'local' then
  begin
    if Meth = 'get' then
      Result := 'V:' + PythonReprOf(TThrLocal(O).GetAttr(Op.Items[3].StringValue))
    else if Meth = 'set_attr' then
      TThrLocal(O).SetAttr(Op.Items[3].StringValue, Op.Items[4])
    else if Meth = 'del' then
      TThrLocal(O).DelAttr(Op.Items[3].StringValue)
    else if Meth = 'has' then
      Result := VBool(TThrLocal(O).HasAttr(Op.Items[3].StringValue));
  end;
end;

function SortedNames(const Ts: TThrThreadArray): string;
var
  N: TStringArray;
  I, J: Integer;
  T: string;
begin
  N := nil;
  SetLength(N, Length(Ts));
  for I := 0 to High(Ts) do
    N[I] := Ts[I].Name;
  for I := 1 to High(N) do
  begin
    T := N[I];
    J := I - 1;
    while (J >= 0) and (CompareStr(N[J], T) > 0) do
    begin
      N[J + 1] := N[J];
      Dec(J);
    end;
    N[J + 1] := T;
  end;
  Result := '';
  for I := 0 to High(N) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + N[I];
  end;
end;

function TSession.DoOp(const Op: TJsonValue; Log: TLog): string;
var
  K, Kind, Name, Msg, S: string;
  A: TAction;
  T: TThrThread;
  B: TBody;
  Lk: TObject;
begin
  Result := '';
  K := Op.Items[0].StringValue;
  if K = 'new' then
  begin
    Kind := Op.Items[1].StringValue;
    Name := Op.Items[2].StringValue;
    if Kind = 'lock' then
      Put(Name, Kind, TThrLock.Create)
    else if Kind = 'rlock' then
      Put(Name, Kind, TThrRLock.Create)
    else if Kind = 'cond' then
    begin
      if Op.Items[3].Kind = jkNull then
        Lk := nil
      else
        Lk := Obj(Op.Items[3].StringValue);
      Put(Name, Kind, TThrCondition.Create(Lk));
    end
    else if Kind = 'sem' then
      Put(Name, Kind, TThrSemaphore.Create(Op.Items[3].IntValue))
    else if Kind = 'bsem' then
      Put(Name, Kind, TThrBoundedSemaphore.Create(Op.Items[3].IntValue))
    else if Kind = 'event' then
      Put(Name, Kind, TThrEvent.Create)
    else if Kind = 'barrier' then
    begin
      if Op.Items[4].Kind = jkNull then
        Put(Name, Kind, TThrBarrier.Create(Op.Items[3].IntValue, nil,
          ArgTime(Op, 5, THR_NONE)))
      else
      begin
        A := TAction.Create;
        A.Log := Log;
        A.Fail := Op.Items[4].StringValue = 'fail';
        EnterCriticalSection(Lock);
        Actions.Add(A);
        LeaveCriticalSection(Lock);
        Put(Name, Kind, TThrBarrier.Create(Op.Items[3].IntValue, @A.Act,
          ArgTime(Op, 5, THR_NONE)));
      end;
    end
    else if Kind = 'local' then
      Put(Name, Kind, TThrLocal.Create);
  end
  else if K = 'call' then
    Result := CallOp(Op, Log)
  else if K = 'thread' then
    MakeThread(Op.Items[1].StringValue, Op.Items[2], Op.Items[3])
  else if K = 'timer' then
  begin
    B := TBody.Create;
    B.S := Self;
    B.Body := Op.Items[3];
    B.Log := TLog.Create;
    EnterCriticalSection(Lock);
    Bodies.Add(B);
    TLogs.AddObject(Op.Items[1].StringValue, B.Log);
    LeaveCriticalSection(Lock);
    T := TThrTimer.CreateTimer(ArgTime(Op, 2, 0), @B.Go);
    Put(Op.Items[1].StringValue, 'thread', T);
    EnterCriticalSection(Lock);
    Threads.Add(Op.Items[1].StringValue);
    LeaveCriticalSection(Lock);
  end
  else if K = 'start' then
    TThrThread(Obj(Op.Items[1].StringValue)).Start
  else if K = 'join' then
    TThrThread(Obj(Op.Items[1].StringValue)).Join(ArgTime(Op, 2, THR_NONE))
  else if K = 'alive' then
    Result := VBool(TThrThread(Obj(Op.Items[1].StringValue)).IsAlive)
  else if K = 'tinfo' then
  begin
    T := TThrThread(Obj(Op.Items[1].StringValue));
    Result := 'T:' + T.Name + ':' + BoolRepr(T.Daemon) + ':' +
      BoolRepr(T.Ident = 0) + ':' + BoolRepr(T.NativeId = 0) + ':' +
      Norm(T.Repr, T);
  end
  else if K = 'setname' then
    TThrThread(Obj(Op.Items[1].StringValue)).Name := Op.Items[2].StringValue
  else if K = 'setdaemon' then
    TThrThread(Obj(Op.Items[1].StringValue)).Daemon := Op.Items[2].BoolValue
  else if K = 'cancel' then
    TThrTimer(Obj(Op.Items[1].StringValue)).Cancel
  else if K = 'current' then
    Result := 'V:' + ThreadingCurrentThread.Name
  else if K = 'count' then
    Result := 'V:' + IntToStr(ThreadingActiveCount)
  else if K = 'enum' then
    Result := 'V:' + SortedNames(ThreadingEnumerate)
  else if K = 'main' then
    Result := 'V:' + ThreadingMainThread.Name + ':' +
      Norm(ThreadingMainThread.Repr, ThreadingMainThread)
  else if K = 'ident' then
  begin
    T := ThreadingCurrentThread;
    Result := 'V:' + BoolRepr(ThreadingGetIdent = T.Ident) + ':' +
      BoolRepr(ThreadingGetNativeId = T.NativeId);
  end
  else if K = 'stack' then
  begin
    if Op.Items[1].Kind = jkNull then
      Result := 'V:' + IntToStr(ThreadingStackSize)
    else
      Result := 'V:' + IntToStr(ThreadingStackSize(Op.Items[1].IntValue));
  end
  else if K = 'hook' then
  begin
    S := Op.Items[1].StringValue;
    if S = 'default' then
      ThreadingExceptHook := @ThreadingDefaultExceptHook
    else if S = 'none' then
      ThreadingExceptHook := nil
    else if S = 'record' then
      ThreadingExceptHook := @RecordHook
    else
      ThreadingExceptHook := @RaisingHook;
  end
  else if K = 'raise' then
  begin
    if Op.Items[2].Kind = jkNull then
      Msg := ''
    else
      Msg := Op.Items[2].StringValue;
    raise EThreadingError.CreatePy(Op.Items[1].StringValue, Msg);
  end
  else if K = 'sig' then
    TThrEvent(Obj(Op.Items[1].StringValue)).SetEvent
  else if K = 'waitev' then
    TThrEvent(Obj(Op.Items[1].StringValue)).Wait
  else if K = 'waitn' then
  begin
    { until the barrier holds n waiters (orders the arrivals) }
    while TThrBarrier(Obj(Op.Items[1].StringValue)).NWaiting <
      Op.Items[2].IntValue do
      Sleep(1);
  end
  else if K = 'joinmain' then
    ThreadingMainThread.Join
  else if K = 'joincur' then
    ThreadingCurrentThread.Join
  else
    raise Exception.Create('unknown op ' + K);
end;

procedure TSession.RunOp(const Op: TJsonValue; Log: TLog; Propagate: Boolean);
var
  R: string;
begin
  if Propagate then
  begin
    DoOp(Op, Log);
    Exit;
  end;
  try
    R := DoOp(Op, Log);
  except
    on E: TObject do
      R := ErrText(E);
  end;
  if R <> '' then
    Log.Add(R);
end;

function OptGet(const Opts: TJsonValue; const Key: string): TJsonValue;
var
  I: Integer;
begin
  for I := 0 to High(Opts.Keys) do
    if Opts.Keys[I] = Key then
      Exit(Opts.Values[I]);
  Result := JsonNull;
end;

procedure TSession.MakeThread(const Key: string; const Body, Opts: TJsonValue);
var
  B: TBody;
  TName, AName: string;
  D: TThrDaemon;
  V: TJsonValue;
  T: TThrThread;
begin
  B := TBody.Create;
  B.S := Self;
  B.Body := Body;
  B.Log := TLog.Create;
  EnterCriticalSection(Lock);
  Bodies.Add(B);
  TLogs.AddObject(Key, B.Log);
  LeaveCriticalSection(Lock);
  TName := '';
  V := OptGet(Opts, 'target');
  if V.Kind = jkString then
    TName := V.StringValue;
  AName := '';
  V := OptGet(Opts, 'name');
  if V.Kind = jkString then
    AName := V.StringValue;
  D := tdInherit;
  V := OptGet(Opts, 'daemon');
  if V.Kind = jkBool then
    if V.BoolValue then
      D := tdTrue
    else
      D := tdFalse;
  T := TThrThread.CreateTarget(@B.Go, AName, D, TName);
  Put(Key, 'thread', T);
  EnterCriticalSection(Lock);
  Threads.Add(Key);
  LeaveCriticalSection(Lock);
end;

procedure RunGolden(N: Integer);
var
  Parts: TStringArray;
  C, Ops: TJsonValue;
  I: Integer;
  Got: string;
  Err: TStringStream;
  T: TThrThread;
  SavedHook: TThrExceptHook;
begin
  Parts := ThGoldens[N].Split([#1]);
  C := JsonParse(Parts[0]);
  Ops := JsonGet(C, 'ops');
  Sess := TSession.Create;
  Err := TStringStream.Create('');
  ThreadingStderr := Err;
  SavedHook := ThreadingExceptHook;
  try
    for I := 0 to High(Ops.Items) do
      Sess.RunOp(Ops.Items[I], Sess.Main, False);
    for I := 0 to Sess.Threads.Count - 1 do
    begin
      T := TThrThread(Sess.Obj(Sess.Threads[I]));
      if T.IsAlive then
        T.Join;
    end;
    Got := Sess.Main.Joined(#10);
    for I := 0 to Sess.Threads.Count - 1 do
    begin
      if Got <> '' then
        Got := Got + #10;
      Got := Got + 'T:' + Sess.Threads[I] + ':' +
        TLog(Sess.TLogs.Objects[Sess.TLogs.IndexOf(Sess.Threads[I])]).Joined('|');
    end;
    if Sess.Hooklog.FLines.Count > 0 then
      Got := Got + #10 + Sess.Hooklog.Joined(#10);
    if Got <> '' then
      Got := Got + #10;
    Got := Got + 'stderr=' + PythonReprStr(Err.DataString);
  finally
    ThreadingExceptHook := SavedHook;
    ThreadingStderr := nil;
    ThreadingStackSize(0);
    Sess.Free;
    Sess := nil;
    Err.Free;
  end;
  CheckStr(Parts[1], Got, 'golden ' + IntToStr(N) + ' ' + Parts[0]);
end;

var
  I, Only: Integer;
begin
  PassCount := 0;
  FailCount := 0;
  Only := StrToIntDef(GetEnvironmentVariable('THCASE'), -1);
  if Only >= 0 then
    RunGolden(Only)
  else
    for I := 0 to ThGoldenCount - 1 do
      RunGolden(I);
  WriteLn(Format('Threading: %d passed, %d failed', [PassCount, FailCount]));
  if FailCount > 0 then
    Halt(1);
end.
