{ Event loop policies (events.py) }

type
  { what one thread has set in one policy }
  TThreadChoice = record
    Policy: Int64;
    Loop: TAsyncLoop;
    SetCalled: Boolean;
  end;

threadvar
  { a program has one policy, or switches between very few }
  Choices: array[0..3] of TThreadChoice;
  NextChoice: Integer;

var
  CurrentPolicy, DefaultPolicy: TAsyncPolicy;
  PolicyCounter: LongInt = 0;

{ the place of a policy for this thread; the oldest one is given up }
function ChoiceFor(Policy: Int64): Integer;
var
  I: Integer;
begin
  for I := 0 to High(Choices) do
    if Choices[I].Policy = Policy then
      Exit(I);
  Result := NextChoice;
  NextChoice := (NextChoice + 1) mod Length(Choices);
  Choices[Result].Policy := Policy;
  Choices[Result].Loop := nil;
  Choices[Result].SetCalled := False;
end;

{ no thread may find a loop that was freed; other threads have to let go of
  it themselves, as in any use of an object }
procedure ForgetThreadLoop(Loop: TAsyncLoop);
var
  I: Integer;
begin
  for I := 0 to High(Choices) do
    if Choices[I].Loop = Loop then
      Choices[I].Loop := nil;
end;

constructor TAsyncPolicy.Create;
begin
  inherited Create;
  FNumber := InterlockedIncrement(PolicyCounter);
  FOwned := TFPList.Create;
end;

destructor TAsyncPolicy.Destroy;
var
  I: Integer;
begin
  if CurrentPolicy = Self then
    CurrentPolicy := nil;
  if FOwned <> nil then
    for I := 0 to FOwned.Count - 1 do
      TAsyncLoop(FOwned[I]).Free;
  FOwned.Free;
  inherited Destroy;
end;

function TAsyncPolicy.GetEventLoop: TAsyncLoop;
var
  N: Integer;
  Loop: TAsyncLoop;
begin
  N := ChoiceFor(FNumber);
  if (Choices[N].Loop = nil) and not Choices[N].SetCalled and
    (ThreadingGetIdent = QWord(MainThreadID)) then
  begin
    Warn('There is no current event loop', EDeprecationWarning);
    Loop := NewEventLoop;
    { nobody else knows that this one has to be freed }
    FOwned.Add(Loop);
    SetEventLoop(Loop);
  end;
  Result := Choices[N].Loop;
  if Result = nil then
    raise EPyRuntimeError.Create('There is no current event loop in ' +
      'thread ' + PythonReprStr(ThreadingCurrentThread.Name) + '.');
end;

procedure TAsyncPolicy.SetEventLoop(Loop: TAsyncLoop);
var
  N: Integer;
begin
  N := ChoiceFor(FNumber);
  Choices[N].SetCalled := True;
  Choices[N].Loop := Loop;
  { a watcher of child processes follows the loop of the main thread }
  if (Watcher <> nil) and Assigned(AsyncAttachWatcher) and
    (ThreadingGetIdent = QWord(MainThreadID)) then
    AsyncAttachWatcher(Watcher, Loop);
end;

function TAsyncPolicy.NewEventLoop: TAsyncLoop;
begin
  { AsyncNet sets a class here that also knows connections }
  Result := AsyncLoopClass.Create;
end;

function AsyncGetEventLoopPolicy: TAsyncPolicy;
begin
  if CurrentPolicy = nil then
  begin
    EnterCriticalSection(RefLock);
    try
      if DefaultPolicy = nil then
        DefaultPolicy := TAsyncPolicy.Create;
      CurrentPolicy := DefaultPolicy;
    finally
      LeaveCriticalSection(RefLock);
    end;
  end;
  Result := CurrentPolicy;
end;

procedure AsyncSetEventLoopPolicy(Policy: TAsyncPolicy);
begin
  { None makes a new default one the next time }
  if Policy = nil then
    FreeAndNil(DefaultPolicy);
  CurrentPolicy := Policy;
end;
