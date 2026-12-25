program test_Resilience;

{ The breaker and the limits play scripts recorded from pybreaker and limits
  (src/resilience_goldens.py) on a clock of the test. }

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyErrors, TestKit, Resilience;

{$I resilience_goldens.inc}

type
  TLogListener = class(TCircuitListener)
  public
    Log: string;
    procedure Add(const S: string);
    procedure BeforeCall(Breaker: TCircuitBreaker); override;
    procedure Failure(Breaker: TCircuitBreaker; Error: Exception); override;
    procedure Success(Breaker: TCircuitBreaker); override;
    procedure StateChange(Breaker: TCircuitBreaker; OldState,
      NewState: TCircuitState); override;
  end;

  TThing = class
  public
    Number: Integer;
    destructor Destroy; override;
  end;
  TThingPool = specialize TObjectPool<TThing>;
  TLazyText = specialize TLazy<string>;

  { Gives an object back a little later }
  TGiver = class(TThread)
  protected
    procedure Execute; override;
  end;

  TProcess = class
  public
    Log: string;
    Machine: TStateMachine;
    Stop: Boolean;
    constructor Create;
    destructor Destroy; override;
    function MayRun(M: TStateMachine): Boolean;
    procedure HasRun(M: TStateMachine);
  end;

var
  Now_: Double;
  Pauses: string;
  Calls: Integer;
  Made: Integer = 0;
  Freed: Integer = 0;
  Pool: TThingPool;
  Lent: TThing;

function TestClock: Double;
begin
  Result := Now_;
end;

procedure TestSleep(Seconds: Double);
begin
  Pauses := Trim(Pauses + ' ' + FloatToStrF(Seconds, ffFixed, 15, 3));
end;

function FloatOf(const S: string): Double;
var
  Code: Integer;
begin
  Val(S, Result, Code);
  if Code <> 0 then
    raise Exception.Create('no number: ' + S);
end;

{ ---- Rate limits ---- }

function LimitsRepr(const Limits: TRateLimits): string;
var
  L: TRateLimit;
begin
  Result := '';
  for L in Limits do
  begin
    if Result <> '' then
      Result := Result + '; ';
    Result := Result + L.Repr;
  end;
end;

procedure TestLimits;
var
  N: TNotationCase;
  C: TLimitCase;
  Got, Step: string;
  Limiter: TRateLimiter;
  Limit: TRateLimit;
  Strategy: TRateStrategy;
  Stats: TWindowStats;
  Parts: TStringArray;
  Could, Hit: Boolean;
  Cost: Integer;
  F: TFormatSettings;
begin
  F := DefaultFormatSettings;
  F.DecimalSeparator := '.';
  for N in cNotationCases do
  begin
    try
      Got := LimitsRepr(Resilience.ParseRateLimits(N.Text));
    except
      on E: EPyValueError do
        Got := 'ValueError: ' + E.Message;
    end;
    CheckStr(N.Expected, Got, 'notation ' + N.Text);
  end;
  for C in cLimitCases do
  begin
    case C.Strategy of
      'fixed-window': Strategy := rsFixedWindow;
      'moving-window': Strategy := rsMovingWindow;
    else
      Strategy := rsSlidingWindowCounter;
    end;
    Limiter := TRateLimiter.Create(Strategy);
    Limiter.Clock := @TestClock;
    Limit := Resilience.ParseRateLimit(C.Limit);
    Now_ := 1000000;
    Got := '';
    for Step in C.Script.Split([' ']) do
    begin
      Parts := Step.Split(['/']);
      Now_ := Now_ + FloatOf(Parts[0]);
      Cost := StrToInt(Parts[1]);
      Could := Limiter.Test(Limit, 'k', Cost);
      Hit := Limiter.Hit(Limit, 'k', Cost);
      Stats := Limiter.WindowStats(Limit, 'k');
      if Got <> '' then
        Got := Got + '|';
      Got := Got + Format('%d%d %d %.4f', [Ord(Could), Ord(Hit),
        Stats.Remaining, Stats.ResetTime - Now_], F);
    end;
    CheckStr(C.Expected, Got, C.Strategy + ' ' + C.Limit);
    Limiter.Free;
  end;

  Now_ := 5000;
  Limiter := TRateLimiter.Create;
  Limiter.Clock := @TestClock;
  Check(Limiter.Hit(Resilience.ParseRateLimits('3/hour;2/minute'), 'a') and
    Limiter.Hit(Resilience.ParseRateLimits('3/hour;2/minute'), 'a'),
    'two hits within both limits');
  Check(not Limiter.Hit(Resilience.ParseRateLimits('3/hour;2/minute'),
    'a'), 'the second limit refuses');
  Check(Limiter.Hit(Resilience.ParseRateLimits('3/hour;2/minute'), 'b'),
    'another key');
  Now_ := Now_ + 61;
  Check(not Limiter.Hit(Resilience.ParseRateLimits('3/hour;2/minute'),
    'a'), 'the first limit counted all hits');
  Limit := Resilience.ParseRateLimit('3/hour');
  Limiter.Clear(Limit, 'a');
  CheckInt(3, Limiter.WindowStats(Limit, 'a').Remaining, 'cleared');
  Limiter.Reset;
  CheckInt(3, Limiter.WindowStats(Limit, 'b').Remaining, 'reset');
  for Cost := 1 to 1000 do
  begin
    Limiter.Hit(Limit, 'client ' + IntToStr(Cost));
    Now_ := Now_ + 1;
  end;
  CheckInt(2, Limiter.WindowStats(Limit, 'client 1').Remaining,
    'many keys, the first');
  CheckInt(2, Limiter.WindowStats(Limit, 'client 1000').Remaining,
    'many keys, the last');
  Now_ := Now_ + 7200;
  Check(Limiter.Hit(Limit, 'client 1'), 'after the old keys went');
  CheckInt(2, Limiter.WindowStats(Limit, 'client 1').Remaining,
    'a new window');
  Limiter.Free;
end;

{ ---- Circuit breaker ---- }

procedure TLogListener.Add(const S: string);
begin
  if Log <> '' then
    Log := Log + ', ';
  Log := Log + S;
end;

procedure TLogListener.BeforeCall(Breaker: TCircuitBreaker);
begin
  Add('call');
  Check(Breaker <> nil, 'the breaker is known');
end;

procedure TLogListener.Failure(Breaker: TCircuitBreaker; Error: Exception);
begin
  Add('failure ' + (Error as EPyError).PyName);
  Check(Breaker.IsSystemError(Error), 'a system error');
end;

procedure TLogListener.Success(Breaker: TCircuitBreaker);
begin
  Add('success');
  Check(Breaker.State <> csOpen, 'success is not open');
end;

procedure TLogListener.StateChange(Breaker: TCircuitBreaker; OldState,
  NewState: TCircuitState);
begin
  Add(CIRCUIT_STATE_NAMES[OldState] + '>' + CIRCUIT_STATE_NAMES[NewState]);
  Check(Breaker.State = NewState, 'the state is set');
end;

procedure Works;
begin
  Inc(Calls);
end;

procedure FailsValue;
begin
  Inc(Calls);
  raise EPyValueError.Create('bad');
end;

procedure FailsKey;
begin
  raise EPyKeyError.Create('''k''');
end;

function IsBad(Error: Exception): Boolean;
begin
  Result := Error.Message = 'bad';
end;

procedure TestBreaker;
var
  C: TBreakerCase;
  Breaker: TCircuitBreaker;
  Listener: TLogListener;
  Step, Error, Got: string;
begin
  for C in cBreakerCases do
  begin
    Now_ := 1000000;
    Listener := TLogListener.Create;
    Breaker := TCircuitBreaker.Create(C.FailMax, C.Timeout, C.Threshold);
    Breaker.Clock := @TestClock;
    Breaker.ThrowNewErrorOnTrip := C.ThrowNew;
    Breaker.Exclude(EPyKeyError);
    Breaker.AddListener(Listener);
    Got := '';
    for Step in C.Script.Split([' ']) do
    begin
      Listener.Log := '';
      Error := '';
      try
        case Step of
          's': Breaker.Call(@Works);
          'f': Breaker.Call(@FailsValue);
          'x': Breaker.Call(@FailsKey);
          'o': Breaker.Open;
          'h': Breaker.HalfOpen;
          'c': Breaker.Close;
        else
          Now_ := Now_ + FloatOf(Step);
        end;
      except
        on E: EPyError do
          Error := E.PyName + ': ' + E.Message;
      end;
      if Got <> '' then
        Got := Got + '|';
      Got := Got + Format('%s %d %d %s [%s]',
        [CIRCUIT_STATE_NAMES[Breaker.State], Breaker.FailCounter,
        Breaker.SuccessCounter, Error, Listener.Log]);
    end;
    CheckStr(C.Expected, Got, 'breaker ' + C.Script);
    Breaker.Free;
    Listener.Free;
  end;
  Breaker := TCircuitBreaker.Create(1);
  Breaker.Exclude(@IsBad);
  try
    Breaker.Call(@FailsValue);
  except
    on E: EPyValueError do ;
  end;
  Check(Breaker.State = csClosed, 'a filter excludes the error');
  Breaker.Free;
end;

{ ---- Retry ---- }

function RetryResult(Retry: TRetry; FailCount: Integer): string;

  procedure Flaky;
  begin
    Inc(Calls);
    if Calls <= FailCount then
      raise EPyConnectionError.Create('attempt ' + IntToStr(Calls));
  end;

begin
  Calls := 0;
  Pauses := '';
  Result := 'done';
  try
    Retry.Call(@Flaky);
  except
    on E: EPyError do
      Result := E.PyName + ' ' + E.Message;
  end;
  Result := Result + ' after ' + IntToStr(Calls) + ' calls, pauses ' +
    Pauses;
end;

procedure TestRetry;
var
  Retry: TRetry;
begin
  Retry := TRetry.Create(3, 1);
  Retry.Sleep := @TestSleep;
  CheckStr('done after 1 calls, pauses ', RetryResult(Retry, 0),
    'no failure');
  CheckStr('done after 3 calls, pauses 1.000 1.000', RetryResult(Retry, 2),
    'two failures');
  CheckStr('ConnectionError attempt 3 after 3 calls, pauses 1.000 1.000',
    RetryResult(Retry, 9), 'only failures');
  Retry.Attempts := 6;
  Retry.Delay := 0.5;
  Retry.Backoff := 2;
  Retry.MaxDelay := 3;
  CheckStr('done after 6 calls, pauses 0.500 1.000 2.000 3.000 3.000',
    RetryResult(Retry, 5), 'exponential backoff');
  Retry.RetryOn(EPyOSError);
  CheckStr('done after 2 calls, pauses 0.500', RetryResult(Retry, 1),
    'an expected error');
  Retry.Free;
  Retry := TRetry.Create(3, 1);
  Retry.Sleep := @TestSleep;
  Retry.RetryOn(EPyValueError);
  CheckStr('ConnectionError attempt 1 after 1 calls, pauses ',
    RetryResult(Retry, 1), 'an error of another kind');
  Retry.Free;
end;

{ ---- Pool, lazy value, state machine ---- }

destructor TThing.Destroy;
begin
  Inc(Freed);
  inherited Destroy;
end;

function MakeThing: TThing;
begin
  Inc(Made);
  Result := TThing.Create;
  Result.Number := Made;
end;

function MakeText: string;
begin
  Inc(Made);
  Result := 'made ' + IntToStr(Made);
end;

procedure TGiver.Execute;
begin
  Sleep(20);
  Pool.Release(Lent);
end;

procedure TestPool;
var
  A, B: TThing;
  Giver: TGiver;
  Raised: string;
begin
  Pool := TThingPool.Create(@MakeThing, 2);
  A := Pool.Acquire;
  B := Pool.Acquire;
  Check(A <> B, 'two objects');
  Raised := '';
  try
    Pool.Acquire(0.01);
  except
    on E: EPyTimeoutError do
      Raised := E.Message;
  end;
  CheckStr('no object of the pool is free', Raised, 'the pool is empty');
  Pool.Release(A);
  CheckInt(1, Pool.FreeCount, 'one is free');
  Check(Pool.Acquire = A, 'the same object again');
  Lent := B;
  Giver := TGiver.Create(False);
  Check(Pool.Acquire = B, 'waits for the object');
  Giver.WaitFor;
  Giver.Free;
  Pool.Release(B);
  Raised := '';
  try
    Pool.Release(B);
  except
    on E: EPyValueError do
      Raised := E.Message;
  end;
  CheckStr('the object was already released', Raised, 'twice released');
  CheckInt(2, Pool.Size, 'pool size');
  Pool.Free;
  CheckInt(2, Made, 'made');
  CheckInt(2, Freed, 'freed with the pool');
end;

procedure TestLazy;
var
  Lazy: TLazyText;
begin
  Made := 0;
  Lazy := TLazyText.Create(@MakeText);
  Check(not Lazy.Made, 'not made yet');
  CheckStr('made 1', Lazy.Value, 'made at the first use');
  CheckStr('made 1', Lazy.Value, 'made once');
  Lazy.Reset;
  CheckStr('made 2', Lazy.Value, 'made anew');
  Lazy.Free;
end;

constructor TProcess.Create;
begin
  Machine := TStateMachine.Create(['created', 'waiting', 'running',
    'terminated'], 'created');
  Machine.AddEvent('wait', ['created', 'running'], 'waiting');
  Machine.AddEvent('run', ['waiting'], 'running');
  Machine.AddEvent('terminate', ['running'], 'terminated');
  Machine.Before('run', @MayRun);
  Machine.After('run', @HasRun);
end;

destructor TProcess.Destroy;
begin
  Machine.Free;
  inherited Destroy;
end;

function TProcess.MayRun(M: TStateMachine): Boolean;
begin
  Log := Log + 'before in ' + M.State + ';';
  Result := not Stop;
end;

procedure TProcess.HasRun(M: TStateMachine);
begin
  Log := Log + 'after in ' + M.State + ';';
end;

procedure TestStates;
var
  P: TProcess;
  Raised: string;
begin
  P := TProcess.Create;
  CheckStr('created', P.Machine.State, 'initial state');
  Check(not P.Machine.CanFire('run'), 'cannot run yet');
  Raised := '';
  try
    P.Machine.Fire('run');
  except
    on E: EInvalidStateTransition do
      Raised := E.PyName;
  end;
  CheckStr('InvalidStateTransition', Raised, 'wrong transition');
  CheckStr('', P.Log, 'no handler was called');
  Check(P.Machine.Fire('wait'), 'wait');
  P.Stop := True;
  Check(not P.Machine.Fire('run'), 'stopped by the handler');
  CheckStr('waiting', P.Machine.State, 'still waiting');
  P.Stop := False;
  Check(P.Machine.Fire('run'), 'run');
  CheckStr('before in waiting;before in waiting;after in running;', P.Log,
    'handlers');
  P.Machine.Fire('terminate');
  CheckStr('terminated', P.Machine.State, 'the end');
  P.Free;
end;

begin
  TestLimits;
  TestBreaker;
  TestRetry;
  TestPool;
  TestLazy;
  TestStates;
  if TestFinish <> 0 then
    Halt(1);
end.
