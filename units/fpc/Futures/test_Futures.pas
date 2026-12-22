program test_Futures;

{ Replays the sessions recorded from CPython 3.12 by
  src/futures_goldens.py (futures_goldens.inc) against the Futures unit
  and compares every line. See the generator for the operations and the
  waits that keep the pools' states independent of scheduling.
  FUCASE=N runs one case. }

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, Math, PyTypes, Json, StringX, Threading, Logging,
  Futures;

{$I futures_goldens.inc}

var
  PassCount, FailCount: Integer;

procedure CheckStr(const Expected, Got, Name: string);
begin
  if Expected = Got then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', Name);
    WriteLn('--- expected'#10, Expected);
    WriteLn('--- got'#10, Got);
  end;
end;

{ ---- shared logs ---- }

type
  TLog = class
  private
    FLock: TRTLCriticalSection;
  public
    Lines: TStringList;
    constructor Create;
    destructor Destroy; override;
    procedure Add(const S: string);
    procedure Take(Dest: TStrings);
  end;

constructor TLog.Create;
begin
  inherited Create;
  Lines := TStringList.Create;
  InitCriticalSection(FLock);
end;

destructor TLog.Destroy;
begin
  Lines.Free;
  DoneCriticalSection(FLock);
  inherited Destroy;
end;

procedure TLog.Add(const S: string);
begin
  EnterCriticalSection(FLock);
  try
    Lines.Add(S);
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TLog.Take(Dest: TStrings);
begin
  EnterCriticalSection(FLock);
  try
    Dest.AddStrings(Lines);
    Lines.Clear;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

{ ---- normalisation ---- }

function IsHex(C: Char): Boolean;
begin
  Result := C in ['0'..'9', 'a'..'f'];
end;

function IsDig(C: Char): Boolean;
begin
  Result := C in ['0'..'9'];
end;

function Norm(const S: string): string;
var
  I, J: Integer;
  T: string;
begin
  { 0x[0-9a-f]+ -> 0xADDR }
  T := '';
  I := 1;
  while I <= Length(S) do
  begin
    if (S[I] = '0') and (I + 2 <= Length(S)) and (S[I + 1] = 'x') and
      IsHex(S[I + 2]) then
    begin
      J := I + 2;
      while (J <= Length(S)) and IsHex(S[J]) do
        Inc(J);
      T := T + '0xADDR';
      I := J;
    end
    else
    begin
      T := T + S[I];
      Inc(I);
    end;
  end;
  { a run of six or more digits (an id()) -> <id> }
  Result := '';
  I := 1;
  while I <= Length(T) do
  begin
    if IsDig(T[I]) then
    begin
      J := I;
      while (J <= Length(T)) and IsDig(T[J]) do
        Inc(J);
      if J - I >= 6 then
        Result := Result + '<id>'
      else
        Result := Result + Copy(T, I, J - I);
      I := J;
    end
    else
    begin
      Result := Result + T[I];
      Inc(I);
    end;
  end;
end;

function BoolRepr(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function Err(E: TObject): string;
var
  Msg: string;
begin
  if E is Exception then
    Msg := Exception(E).Message
  else
    Msg := '';
  Result := 'E:' + ThreadingPyTypeOf(E) + ':' + Norm(Msg);
end;

function CompareStrItems(List: TStringList; I, J: Integer): Integer;
begin
  Result := CompareStr(List[I], List[J]);
end;

{ repr() of a sorted list of str }
function StrListRepr(L: TStringList): string;
var
  I: Integer;
begin
  L.Sorted := False;
  L.CustomSort(@CompareStrItems);
  Result := '[';
  for I := 0 to L.Count - 1 do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PythonReprStr(L[I]);
  end;
  Result := Result + ']';
end;

{ ---- the "concurrent.futures" log records ---- }

type
  TRecorder = class(TLogHandler)
    procedure Emit(var Rec: TLogRecord); override;
  end;

var
  Records: TLog;

procedure TRecorder.Emit(var Rec: TLogRecord);
var
  Exc: string;
begin
  Exc := '';
  if Rec.ExcInfo.Present and (Rec.ExcInfo.TypeName <> '') then
    Exc := ':' + Rec.ExcInfo.TypeName + ':' + Rec.ExcInfo.Message;
  Records.Add('L:' + Rec.LevelName + ':' + Norm(LogRecordGetMessage(Rec)) +
    Exc);
end;

{ ---- sessions ---- }

type
  TSession = class;

  { a submitted callable }
  TTask = class
    Kind: string;
    Value: TJsonValue;
    ExcType, ExcMsg: string;
    Gate: TThrEvent;
    function Go(const Args, Kwargs: TJsonValue): TJsonValue;
  end;

  TCb = class
    Kind, Key: string;
    Log: TLog;
    procedure Fire(F: TFuture);
  end;

  TInit = class
    Kind, Pool: string;
    Sess: TSession;
    procedure Run(const InitArgs: TJsonValue);
  end;

  TAcState = class
    Fs: TStringList;
    Init: TStringList;
    InitSet: Boolean;
    Yielded: TStringList;
    Over: Boolean;
    constructor Create;
    destructor Destroy; override;
  end;

  TSession = class
    Names: TStringList;        { key -> object, in creation order }
    Kinds: TStringList;        { key -> kind }
    Owner: TStringList;        { future key -> pool key ('' bare) }
    Gated: TStringList;        { future key -> gate key }
    Nsd: TStringList;          { pool key -> shutdown() calls }
    InitCount: TStringList;    { pool key -> initializer calls }
    InitLock: TRTLCriticalSection;
    Out: TStringList;
    CbLog: TLog;
    Owned: TList;              { tasks, callbacks, initializers, states }
    constructor Create;
    destructor Destroy; override;
    function Obj(const Key: string): TObject;
    function KindOf(const Key: string): string;
    procedure Add(const Key, Kind: string; O: TObject);
    function KeyOf(F: TFuture): string;
    function NsdOf(const Pk: string): Integer;
    function Stable(const Pk: string): Boolean;
    procedure Quiesce;
    function MakeTask(const Spec: TJsonValue): TTask;
    procedure OpenGate(const G: string);
    procedure Op(const O: TJsonValue);
    function DoOp(const O: TJsonValue): string;
    function Finish: string;
  end;

const
  NO_RESULT = #1;

function TTask.Go(const Args, Kwargs: TJsonValue): TJsonValue;
var
  L: TJsonValue;
  X: Int64;
begin
  if Kind = 'ret' then
    Exit(Value);
  if Kind = 'echo' then
  begin
    L := Args;
    L.StringValue := '';      { list(args) }
    Exit(JsonObject(['args', 'kw'], [L, Kwargs]));
  end;
  if Kind = 'raise' then
    raise EThreadingError.CreatePy(ExcType, ExcMsg);
  if Kind = 'gate' then
  begin
    Gate.Wait;
    Exit(Value);
  end;
  if Kind = 'dbl' then
  begin
    X := Args.Items[0].IntValue;
    if X < 0 then
      raise EThreadingError.CreatePy('ValueError',
        'negative ' + IntToStr(X));
    Exit(JsonInt(X * 2));
  end;
  raise Exception.Create('bad task ' + Kind);
end;

procedure TCb.Fire(F: TFuture);
var
  Line: string;
begin
  Line := 'cb:' + Key + ':' + F.State;
  if Kind = 'raise' then
  begin
    Log.Add(Line + ':raise');
    raise EThreadingError.CreatePy('ValueError', 'cbboom');
  end;
  if Kind = 'result' then
    try
      Line := Line + ':V:' + PythonReprOf(F.GetResult(0));
    except
      on E: TObject do
        Line := Line + ':' + Err(E);
    end;
  Log.Add(Line);
end;

procedure TInit.Run(const InitArgs: TJsonValue);
var
  I: Integer;
begin
  EnterCriticalSection(Sess.InitLock);
  try
    I := Sess.InitCount.IndexOfName(Pool);
    if I < 0 then
      Sess.InitCount.Add(Pool + '=1')
    else
      Sess.InitCount.ValueFromIndex[I] :=
        IntToStr(StrToInt(Sess.InitCount.ValueFromIndex[I]) + 1);
  finally
    LeaveCriticalSection(Sess.InitLock);
  end;
  if Kind = 'fail' then
    raise EThreadingError.CreatePy('ValueError', 'initboom');
end;

constructor TAcState.Create;
begin
  inherited Create;
  Fs := TStringList.Create;
  Init := TStringList.Create;
  Yielded := TStringList.Create;
end;

destructor TAcState.Destroy;
begin
  Fs.Free;
  Init.Free;
  Yielded.Free;
  inherited Destroy;
end;

constructor TSession.Create;
begin
  inherited Create;
  Names := TStringList.Create;
  Kinds := TStringList.Create;
  Owner := TStringList.Create;
  Gated := TStringList.Create;
  Nsd := TStringList.Create;
  InitCount := TStringList.Create;
  InitCriticalSection(InitLock);
  Out := TStringList.Create;
  CbLog := TLog.Create;
  Owned := TList.Create;
end;

destructor TSession.Destroy;
var
  I: Integer;
  K: string;
begin
  { iterators first, then pools (they free their futures and wait for
    their threads), then bare futures, then gates }
  for I := 0 to Names.Count - 1 do
  begin
    K := KindOf(Names[I]);
    if K = 'ac' then
    begin
      Names.Objects[I].Free;
      Names.Objects[I] := nil;
    end;
  end;
  for I := 0 to Names.Count - 1 do
    if KindOf(Names[I]) = 'pool' then
    begin
      Names.Objects[I].Free;
      Names.Objects[I] := nil;
    end;
  for I := 0 to Names.Count - 1 do
    if (KindOf(Names[I]) = 'future') and
      (Owner.Values[Names[I]] = '') then
      Names.Objects[I].Free;
  for I := 0 to Names.Count - 1 do
    if KindOf(Names[I]) = 'gate' then
      Names.Objects[I].Free;
  for I := 0 to Owned.Count - 1 do
    TObject(Owned[I]).Free;
  Owned.Free;
  Names.Free;
  Kinds.Free;
  Owner.Free;
  Gated.Free;
  Nsd.Free;
  InitCount.Free;
  DoneCriticalSection(InitLock);
  Out.Free;
  CbLog.Free;
  inherited Destroy;
end;

function TSession.Obj(const Key: string): TObject;
var
  I: Integer;
begin
  I := Names.IndexOf(Key);
  if I < 0 then
    raise Exception.Create('no object ' + Key);
  Result := Names.Objects[I];
end;

function TSession.KindOf(const Key: string): string;
begin
  Result := Kinds.Values[Key];
end;

procedure TSession.Add(const Key, Kind: string; O: TObject);
begin
  Names.AddObject(Key, O);
  Kinds.Values[Key] := Kind;
end;

function TSession.KeyOf(F: TFuture): string;
var
  I: Integer;
begin
  for I := 0 to Names.Count - 1 do
    if Names.Objects[I] = F then
      Exit(Names[I]);
  Result := '?';
end;

function TSession.NsdOf(const Pk: string): Integer;
begin
  Result := StrToIntDef(Nsd.Values[Pk], 0);
end;

function TSession.Stable(const Pk: string): Boolean;
var
  Ex: TThreadPoolExecutor;
  I, Busy, Real, Alive: Integer;
  F: TFuture;
  G: string;
begin
  Ex := TThreadPoolExecutor(Obj(Pk));
  Busy := 0;
  for I := 0 to Names.Count - 1 do
    if (KindOf(Names[I]) = 'future') and (Owner.Values[Names[I]] = Pk) then
    begin
      F := TFuture(Names.Objects[I]);
      if F.State = FUT_RUNNING then
      begin
        { only a task held at a closed gate stays running }
        G := Gated.Values[Names[I]];
        if (G = '') or TThrEvent(Obj(G)).IsSet then
          Exit(False);
        Inc(Busy);
      end;
    end;
  Real := Ex.WorkQueue.QSize - NsdOf(Pk);
  Alive := 0;
  for I := 0 to Ex.ThreadCount - 1 do
    if Ex.Thread(I).IsAlive then
      Inc(Alive);
  if Ex.Broken <> '' then
    Exit((Alive = 0) and (Real = 0));
  if Ex.IsShutdown then
    Exit((Alive = Busy) and ((Real = 0) or (Alive > 0)));
  if Real = 0 then
    Exit(Ex.IdleSemaphore.Value = Alive - Busy);
  Result := (Busy = Alive) and (Alive = Ex.MaxWorkers);
end;

procedure TSession.Quiesce;
var
  I: Integer;
  Deadline: QWord;
begin
  for I := 0 to Names.Count - 1 do
    if KindOf(Names[I]) = 'pool' then
    begin
      Deadline := GetTickCount64 + 10000;
      while not Stable(Names[I]) do
      begin
        if GetTickCount64 > Deadline then
        begin
          WriteLn('pool ', Names[I], ' never settled');
          Halt(2);
        end;
        Sleep(1);
      end;
    end;
end;

function TSession.MakeTask(const Spec: TJsonValue): TTask;
begin
  Result := TTask.Create;
  Owned.Add(Result);
  Result.Kind := Spec.Items[0].StringValue;
  Result.Value := JsonNull;
  if Result.Kind = 'ret' then
    Result.Value := Spec.Items[1]
  else if Result.Kind = 'raise' then
  begin
    Result.ExcType := Spec.Items[1].StringValue;
    Result.ExcMsg := Spec.Items[2].StringValue;
  end
  else if Result.Kind = 'gate' then
  begin
    Result.Gate := TThrEvent(Obj(Spec.Items[1].StringValue));
    Result.Value := Spec.Items[2];
  end;
end;

procedure TSession.OpenGate(const G: string);
var
  Waiting: TList;
  I: Integer;
  F: TFuture;
  Deadline: QWord;
begin
  { the gate's task, if it is running, finishes before the session goes
    on (quiet pools cannot see a gate open) }
  Waiting := TList.Create;
  try
    for I := 0 to Gated.Count - 1 do
      if Gated.ValueFromIndex[I] = G then
      begin
        F := TFuture(Obj(Gated.Names[I]));
        if F.Running then
          Waiting.Add(F);
      end;
    TThrEvent(Obj(G)).SetEvent;
    for I := 0 to Waiting.Count - 1 do
    begin
      Deadline := GetTickCount64 + 10000;
      while not TFuture(Waiting[I]).Done do
      begin
        if GetTickCount64 > Deadline then
        begin
          WriteLn('task never ended');
          Halt(2);
        end;
        Sleep(1);
      end;
    end;
  finally
    Waiting.Free;
  end;
end;

function TimeArg(const V: TJsonValue): Double;
begin
  if V.Kind = jkNull then
    Result := FUT_NONE
  else
    Result := V.NumberValue;
end;

function FutsOf(S: TSession; const Keys: TJsonValue): TFutureArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Keys.Items));
  for I := 0 to High(Keys.Items) do
    Result[I] := TFuture(S.Obj(Keys.Items[I].StringValue));
end;

function TSession.DoOp(const O: TJsonValue): string;
var
  K, Key, Pk: string;
  Ex: TThreadPoolExecutor;
  Mw, I: Integer;
  In_: TInit;
  F: TFuture;
  X: TFutExc;
  Cb: TCb;
  R: TFutDoneAndNotDone;
  L1, L2: TStringList;
  Ac: TFutAsCompleted;
  St: TAcState;
  It: TFutMapIterator;
  V: TJsonValue;
  Got: string;
  First: Boolean;
  Fs: TFutureArray;
  Task: TTask;
begin
  Result := NO_RESULT;
  K := O.Items[0].StringValue;
  if K = 'pool' then
  begin
    Key := O.Items[1].StringValue;
    if O.Items[2].Kind = jkNull then
      Mw := FUT_DEFAULT_WORKERS
    else
      Mw := O.Items[2].IntValue;
    if O.Items[4].Kind <> jkNull then
    begin
      In_ := TInit.Create;
      Owned.Add(In_);
      In_.Kind := O.Items[4].StringValue;
      In_.Pool := Key;
      In_.Sess := Self;
      Ex := TThreadPoolExecutor.Create(Mw, O.Items[3].StringValue,
        @In_.Run, PyTuple([JsonInt(1), JsonInt(2)]));
    end
    else
      Ex := TThreadPoolExecutor.Create(Mw, O.Items[3].StringValue);
    Add(Key, 'pool', Ex);
    if Mw = FUT_DEFAULT_WORKERS then
      Exit('P:' + BoolRepr(Ex.MaxWorkers =
        Min(32, Max(1, TThread.ProcessorCount) + 4)));
    Exit('P:' + IntToStr(Ex.MaxWorkers));
  end;
  if K = 'gate' then
  begin
    Add(O.Items[1].StringValue, 'gate', TThrEvent.Create);
    Exit;
  end;
  if K = 'open' then
  begin
    OpenGate(O.Items[1].StringValue);
    Exit;
  end;
  if K = 'submit' then
  begin
    Key := O.Items[1].StringValue;
    Pk := O.Items[2].StringValue;
    Task := MakeTask(O.Items[3]);
    F := TThreadPoolExecutor(Obj(Pk)).Submit(@Task.Go,
      PyTuple(O.Items[4].Items), O.Items[5]);
    Add(Key, 'future', F);
    Owner.Values[Key] := Pk;
    if Task.Kind = 'gate' then
      Gated.Values[Key] := O.Items[3].Items[1].StringValue;
    Quiesce;
    Exit('S:' + Norm(F.Repr));
  end;
  if K = 'fut' then
  begin
    Add(O.Items[1].StringValue, 'future', TFuture.Create);
    Exit;
  end;
  if K = 'result' then
    Exit('V:' + PythonReprOf(TFuture(Obj(O.Items[1].StringValue)).GetResult(
      TimeArg(O.Items[2]))));
  if K = 'exception' then
  begin
    X := TFuture(Obj(O.Items[1].StringValue)).GetException(
      TimeArg(O.Items[2]));
    if not X.Present then
      Exit('X:None');
    Exit('X:' + X.PyType + ':' + Norm(X.Message));
  end;
  if K = 'cancel' then
    Exit('V:' + BoolRepr(TFuture(Obj(O.Items[1].StringValue)).Cancel));
  if K = 'state' then
  begin
    F := TFuture(Obj(O.Items[1].StringValue));
    Exit('ST:' + BoolRepr(F.Cancelled) + ':' + BoolRepr(F.Running) + ':' +
      BoolRepr(F.Done));
  end;
  if K = 'repr' then
    Exit('R:' + Norm(TFuture(Obj(O.Items[1].StringValue)).Repr));
  if K = 'cb' then
  begin
    Cb := TCb.Create;
    Owned.Add(Cb);
    Cb.Kind := O.Items[2].StringValue;
    Cb.Key := O.Items[1].StringValue;
    Cb.Log := CbLog;
    TFuture(Obj(Cb.Key)).AddDoneCallback(@Cb.Fire);
    Exit;
  end;
  if K = 'set_running' then
    Exit('V:' + BoolRepr(TFuture(Obj(O.Items[1].StringValue))
      .SetRunningOrNotifyCancel));
  if K = 'set_result' then
  begin
    TFuture(Obj(O.Items[1].StringValue)).SetResult(O.Items[2]);
    Exit;
  end;
  if K = 'set_exception' then
  begin
    TFuture(Obj(O.Items[1].StringValue)).SetException(
      O.Items[2].StringValue, O.Items[3].StringValue);
    Exit;
  end;
  if K = 'wait' then
  begin
    R := FuturesWait(FutsOf(Self, O.Items[1]), TimeArg(O.Items[2]),
      O.Items[3].StringValue);
    L1 := TStringList.Create;
    L2 := TStringList.Create;
    try
      for F in R.Done do
        L1.Add(KeyOf(F));
      for F in R.NotDone do
        L2.Add(KeyOf(F));
      Exit('W:' + StrListRepr(L1) + ':' + StrListRepr(L2));
    finally
      L1.Free;
      L2.Free;
    end;
  end;
  if K = 'ac' then
  begin
    Fs := FutsOf(Self, O.Items[1]);
    Key := O.Items[3].StringValue;
    Ac := FuturesAsCompleted(Fs, TimeArg(O.Items[2]));
    Add(Key, 'ac', Ac);
    St := TAcState.Create;
    Owned.Add(St);
    for I := 0 to High(O.Items[1].Items) do
      if St.Fs.IndexOf(O.Items[1].Items[I].StringValue) < 0 then
        St.Fs.Add(O.Items[1].Items[I].StringValue);
    Names.AddObject('@' + Key, St);
    Exit;
  end;
  if K = 'ac_next' then
  begin
    Key := O.Items[1].StringValue;
    St := TAcState(Obj('@' + Key));
    if not St.InitSet and not St.Over then
    begin
      St.InitSet := True;
      for I := 0 to St.Fs.Count - 1 do
        if TFuture(Obj(St.Fs[I])).Done then
          St.Init.Add(St.Fs[I]);
    end;
    try
      if not TFutAsCompleted(Obj(Key)).Next(F) then
      begin
        St.Over := True;
        Exit('A:stop');
      end;
    except
      St.Over := True;
      raise;
    end;
    Key := KeyOf(F);
    First := St.Yielded.IndexOf(Key) < 0;
    St.Yielded.Add(Key);
    if St.Init.IndexOf(Key) >= 0 then
      Exit('A:init:' + BoolRepr(First));
    Exit('A:' + Key);
  end;
  if K = 'ac_close' then
  begin
    Key := O.Items[1].StringValue;
    TFutAsCompleted(Obj(Key)).Close;
    TAcState(Obj('@' + Key)).Over := True;
    Exit;
  end;
  if K = 'map' then
  begin
    { a pool of its own, as the generator does }
    Ex := TThreadPoolExecutor.Create(O.Items[1].IntValue);
    try
      Task := MakeTask(O.Items[2]);
      It := Ex.Map(@Task.Go, [O.Items[3]], TimeArg(O.Items[4]));
      try
        Got := '';
        try
          while It.Next(V) do
          begin
            if Got <> '' then
              Got := Got + ', ';
            Got := Got + PythonReprOf(V);
          end;
        except
          on E: TObject do
            Exit('M:[' + Got + ']:' + Err(E));
        end;
        Exit('M:[' + Got + ']');
      finally
        It.Free;
      end;
    finally
      Ex.Shutdown(True);
      Ex.Free;
    end;
  end;
  if K = 'shutdown' then
  begin
    Pk := O.Items[1].StringValue;
    { cancel_futures drains the queue, None items included }
    if O.Items[3].BoolValue then
      Nsd.Values[Pk] := '1'
    else
      Nsd.Values[Pk] := IntToStr(NsdOf(Pk) + 1);
    TThreadPoolExecutor(Obj(Pk)).Shutdown(O.Items[2].BoolValue,
      O.Items[3].BoolValue);
    Exit;
  end;
  if K = 'names' then
  begin
    Ex := TThreadPoolExecutor(Obj(O.Items[1].StringValue));
    L1 := TStringList.Create;
    try
      for I := 0 to Ex.ThreadCount - 1 do
        L1.Add(Ex.Thread(I).Name);
      Exit('N:' + StrListRepr(L1));
    finally
      L1.Free;
    end;
  end;
  if K = 'broken' then
  begin
    Ex := TThreadPoolExecutor(Obj(O.Items[1].StringValue));
    if Ex.Broken = '' then
      Exit('B:False');
    Exit('B:' + Ex.Broken);
  end;
  raise Exception.Create('bad op ' + K);
end;

procedure TSession.Op(const O: TJsonValue);
var
  R: string;
begin
  try
    R := DoOp(O);
  except
    on E: TObject do
      R := Err(E);
  end;
  Quiesce;
  if R <> NO_RESULT then
    Out.Add(R);
end;

function TSession.Finish: string;
var
  I: Integer;
  Lines, Keys: TStringList;
begin
  { open the gates one at a time, then shut every pool down }
  for I := 0 to Names.Count - 1 do
    if (KindOf(Names[I]) = 'gate') and
      not TThrEvent(Names.Objects[I]).IsSet then
    begin
      OpenGate(Names[I]);
      Quiesce;
    end;
  for I := 0 to Names.Count - 1 do
    if KindOf(Names[I]) = 'ac' then
      TFutAsCompleted(Names.Objects[I]).Close;
  for I := 0 to Names.Count - 1 do
    if KindOf(Names[I]) = 'pool' then
    begin
      Nsd.Values[Names[I]] := IntToStr(NsdOf(Names[I]) + 1);
      TThreadPoolExecutor(Names.Objects[I]).Shutdown(True);
    end;
  Lines := TStringList.Create;
  Keys := TStringList.Create;
  try
    Lines.AddStrings(Out);
    for I := 0 to InitCount.Count - 1 do
      Keys.Add(InitCount.Names[I]);
    Keys.CustomSort(@CompareStrItems);
    for I := 0 to Keys.Count - 1 do
      Lines.Add('I:' + Keys[I] + ':' + InitCount.Values[Keys[I]]);
    CbLog.Take(Lines);
    Records.Take(Lines);
    Result := '';
    for I := 0 to Lines.Count - 1 do
    begin
      if I > 0 then
        Result := Result + #10;
      Result := Result + Lines[I];
    end;
  finally
    Lines.Free;
    Keys.Free;
  end;
end;

procedure RunGolden(N: Integer);
var
  Parts: TStringArray;
  C, Ops: TJsonValue;
  S: TSession;
  I: Integer;
  Got: string;
begin
  Parts := FuGoldens[N].Split([#1]);
  C := JsonParse(Parts[0]);
  Ops := JsonGet(C, 'ops');
  S := TSession.Create;
  try
    for I := 0 to High(Ops.Items) do
      S.Op(Ops.Items[I]);
    Got := S.Finish;
  finally
    S.Free;
  end;
  CheckStr(Parts[1], Got, 'golden ' + IntToStr(N) + ' ' + Parts[0]);
end;

var
  I, Only: Integer;
  Rec: TRecorder;
  Lg: TLogLogger;
begin
  PassCount := 0;
  FailCount := 0;
  Records := TLog.Create;
  Rec := TRecorder.Create;
  Lg := LogGetLogger('concurrent.futures');
  Lg.AddHandler(Rec);
  Lg.Propagate := False;
  Only := StrToIntDef(GetEnvironmentVariable('FUCASE'), -1);
  if Only >= 0 then
    RunGolden(Only)
  else
    for I := 0 to FuGoldenCount - 1 do
      RunGolden(I);
  WriteLn(Format('Futures: %d passed, %d failed', [PassCount, FailCount]));
  Lg.RemoveHandler(Rec);
  Rec.Free;
  Records.Free;
  if FailCount > 0 then
    Halt(1);
end.
