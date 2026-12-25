unit Resilience;

{ What keeps a program standing when the parts it depends on do not:
  a circuit breaker, rate limits and retries with growing pauses; and three
  helpers of the same books: a pool of objects, a value made when it is
  first needed, and a state machine.

  TCircuitBreaker follows pybreaker 1.4.1 (BSD-3-Clause), the rate limits
  limits 5.8.0 (MIT) with its storage in memory, and TStateMachine the
  state_machine module 0.3.0 (MIT); see NOTICE.md at the repository root.
  The rest is own code.

  Time comes from a function that a test can replace. All classes but
  TStateMachine can be used by several threads. }

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyErrors, Threading;

type
  { Seconds since some moment }
  TClockFunction = function: Double;
  TSleepProcedure = procedure(Seconds: Double);

  { What is called: a nested or plain procedure, or a method }
  TAction = procedure is nested;
  TActionMethod = procedure of object;

  { ---- Circuit breaker ---- }

  ECircuitBreakerError = class(EPyError)
  public
    function PyName: string; override;
  end;

  TCircuitState = (csClosed, csOpen, csHalfOpen);
  TCircuitBreaker = class;

  { Told what happens; its methods do nothing until overridden }
  TCircuitListener = class
  public
    procedure BeforeCall(Breaker: TCircuitBreaker); virtual;
    procedure Failure(Breaker: TCircuitBreaker; Error: Exception); virtual;
    procedure Success(Breaker: TCircuitBreaker); virtual;
    procedure StateChange(Breaker: TCircuitBreaker; OldState,
      NewState: TCircuitState); virtual;
  end;

  { True when the error says nothing against the service }
  TErrorFilter = function(Error: Exception): Boolean;

  TCircuitBreaker = class
  private
    FLock: TThrRLock;
    FState: TCircuitState;
    FFailCounter, FSuccessCounter: Integer;
    FOpenedAt: Double;
    FExcluded: array of ExceptClass;
    FFilters: array of TErrorFilter;
    FListeners: array of TCircuitListener;
    procedure ChangeState(NewState: TCircuitState);
    procedure Failed(Error: Exception);
    procedure Succeeded;
    procedure Trip(const Msg: string);
    procedure Run(Action: TAction; Method: TActionMethod);
  public
    Name: string;
    { Failures in a row that open the circuit }
    FailMax: Integer;
    { Seconds until an open circuit lets a trial call through }
    ResetTimeout: Double;
    { Successful trial calls that close the circuit }
    SuccessThreshold: Integer;
    { False: the call that opens the circuit raises its own error }
    ThrowNewErrorOnTrip: Boolean;
    Clock: TClockFunction;
    constructor Create(AFailMax: Integer = 5; AResetTimeout: Double = 60;
      ASuccessThreshold: Integer = 1);
    destructor Destroy; override;
    { Calls Action, or raises ECircuitBreakerError while the circuit is
      open. }
    procedure Call(Action: TAction); overload;
    procedure Call(Action: TActionMethod); overload;
    procedure Open;
    procedure HalfOpen;
    procedure Close;
    { Errors of this class do not count as failures }
    procedure Exclude(ErrorClass: ExceptClass); overload;
    procedure Exclude(Filter: TErrorFilter); overload;
    function IsSystemError(Error: Exception): Boolean;
    { The caller frees the listener, after the breaker }
    procedure AddListener(Listener: TCircuitListener);
    property State: TCircuitState read FState;
    property FailCounter: Integer read FFailCounter;
    property SuccessCounter: Integer read FSuccessCounter;
  end;

const
  { The names that pybreaker gives the states }
  CIRCUIT_STATE_NAMES: array[TCircuitState] of string = ('closed', 'open',
    'half-open');

type
  { ---- Rate limits ---- }

  TRateUnit = (ruSecond, ruMinute, ruHour, ruDay, ruMonth, ruYear);

  { 10 per 5 minute }
  TRateLimit = record
    Amount: Integer;
    Multiples: Integer;
    TimeUnit: TRateUnit;
    { The length of the window in seconds }
    function Expiry: Int64;
    function Repr: string;
  end;
  TRateLimits = array of TRateLimit;

  TWindowStats = record
    ResetTime: Double;
    Remaining: Integer;
  end;

  { rsFixedWindow counts from the first hit of a window on. rsMovingWindow
    keeps the time of each hit. rsSlidingWindowCounter weighs the count of
    the window before. }
  TRateStrategy = (rsFixedWindow, rsMovingWindow, rsSlidingWindowCounter);

  { Limits for any number of keys, such as addresses of clients }
  TRateLimiter = class
  private type
    TCounter = record
      Key: string;
      Count: Int64;
      Expires: Double;
      { For the moving window: times of the hits, the newest first }
      Hits: array of Double;
    end;
  private
    FLock: TThrLock;
    FStrategy: TRateStrategy;
    FCounters: array of TCounter;
    FUsed: Integer;
    FNextSweep: Double;
    function IndexOf(const Key: string; Add: Boolean): Integer;
    procedure Sweep(Time: Double);
    function CountOf(const Key: string; Time: Double): Int64;
    procedure Increment(const Key: string; Expiry, Amount: Int64;
      Time: Double);
    procedure SlidingWindow(const Key: string; Expiry: Int64; Time: Double;
      out Previous: Int64; out PreviousLeft: Double; out Current: Int64;
      out CurrentLeft: Double);
    function KeyOf(const Limit: TRateLimit; const Key: string): string;
    function HitOne(const Limit: TRateLimit; const Key: string;
      Cost: Integer; Time: Double): Boolean;
    function MovingWindow(const Key: string; Expiry: Int64; Time: Double;
      out Start: Double): Integer;
  public
    Clock: TClockFunction;
    constructor Create(AStrategy: TRateStrategy = rsFixedWindow);
    destructor Destroy; override;
    { Counts a hit; False when the limit is reached }
    function Hit(const Limit: TRateLimit; const Key: string = '';
      Cost: Integer = 1): Boolean; overload;
    { Whether all the limits allow it, as Flask-Limiter asks. Each limit
      up to the first that refuses counts the hit. }
    function Hit(const Limits: TRateLimits; const Key: string = '';
      Cost: Integer = 1): Boolean; overload;
    { What Hit would say, without counting }
    function Test(const Limit: TRateLimit; const Key: string = '';
      Cost: Integer = 1): Boolean;
    function WindowStats(const Limit: TRateLimit;
      const Key: string = ''): TWindowStats;
    procedure Clear(const Limit: TRateLimit; const Key: string = '');
    procedure Reset;
  end;

{ '10 per hour', '5/2 minutes'; several with ; , or | between them.
  EPyValueError when the text is not a limit. }
function ParseRateLimit(const Text: string): TRateLimit;
function ParseRateLimits(const Text: string): TRateLimits;

type
  { ---- Retry ---- }

  { Calls again after an error, at most Attempts times in all, and lets
    the last error out }
  TRetry = class
  private
    FLock: TThrLock;
    FErrors: array of ExceptClass;
    FSeed: UInt32;
    procedure Run(Action: TAction; Method: TActionMethod);
    function Expected(Error: Exception): Boolean;
  public
    Attempts: Integer;
    { The first pause in seconds, and what each further one is multiplied
      by, up to MaxDelay }
    Delay, Backoff, MaxDelay: Double;
    { Up to this many seconds more, by chance }
    Jitter: Double;
    Sleep: TSleepProcedure;
    constructor Create(AAttempts: Integer = 3; ADelay: Double = 1;
      ABackoff: Double = 1);
    destructor Destroy; override;
    { Try again only after these errors; without any, after every error }
    procedure RetryOn(ErrorClass: ExceptClass);
    { The pause after attempt number Attempt, without the jitter }
    function PauseAfter(Attempt: Integer): Double;
    procedure Call(Action: TAction); overload;
    procedure Call(Action: TActionMethod); overload;
  end;

  { ---- Object pool ---- }

  { Objects that are lent and come back. The pool frees them all. }
  generic TObjectPool<T: class> = class
  public type
    TFactory = function: T;
  private
    FLock: TThrLock;
    FReturned: TThrCondition;
    FFactory: TFactory;
    FAll, FFree: TFPList;
    FMaxSize: Integer;
  public
    { MaxSize 0: as many as are asked for }
    constructor Create(AFactory: TFactory; AMaxSize: Integer = 0);
    destructor Destroy; override;
    { A free object, or a new one. When MaxSize are out it waits; after
      Timeout seconds it raises EPyTimeoutError. }
    function Acquire(Timeout: Double = THR_NONE): T;
    procedure Release(Item: T);
    function Size: Integer;
    function FreeCount: Integer;
  end;

  { ---- Lazy value ---- }

  { Made at the first Value, and once only }
  generic TLazy<T> = class
  public type
    TFactory = function: T;
  private
    FLock: TThrLock;
    FFactory: TFactory;
    FMade: Boolean;
    FValue: T;
    function GetValue: T;
  public
    constructor Create(AFactory: TFactory);
    destructor Destroy; override;
    { The next Value is made anew }
    procedure Reset;
    property Value: T read GetValue;
    property Made: Boolean read FMade;
  end;

  { ---- State machine ---- }

  EInvalidStateTransition = class(EPyError)
  public
    function PyName: string; override;
  end;

  TStateMachine = class;
  { False stops the event }
  TBeforeEvent = function(Machine: TStateMachine): Boolean of object;
  TAfterEvent = procedure(Machine: TStateMachine) of object;

  TStateMachine = class
  private type
    TEvent = record
      Name, ToState: string;
      FromStates: array of string;
      Before: array of TBeforeEvent;
      After: array of TAfterEvent;
    end;
  private
    FState: string;
    FStates: array of string;
    FEvents: array of TEvent;
    function FindEvent(const Name: string): Integer;
    procedure CheckState(const State: string);
  public
    constructor Create(const States: array of string;
      const Initial: string);
    procedure AddEvent(const Name: string;
      const FromStates: array of string; const ToState: string);
    procedure Before(const Event: string; Handler: TBeforeEvent);
    procedure After(const Event: string; Handler: TAfterEvent);
    { EInvalidStateTransition when the event does not start here. False
      when a Before handler stopped it. }
    function Fire(const Event: string): Boolean;
    function CanFire(const Event: string): Boolean;
    property State: string read FState;
  end;

implementation

uses
  TimeX, Math;

procedure DefaultSleep(Seconds: Double);
begin
  TimeX.PySleep(Seconds);
end;

function DefaultClock: Double;
begin
  Result := TimeX.PyTime;
end;

function ECircuitBreakerError.PyName: string;
begin
  Result := 'CircuitBreakerError';
end;

function EInvalidStateTransition.PyName: string;
begin
  Result := 'InvalidStateTransition';
end;

{ ---- TCircuitListener ---- }

{ empty on purpose, so the parameters are not used; the hint about it is off }
{$PUSH}{$WARN 5024 OFF}
procedure TCircuitListener.BeforeCall(Breaker: TCircuitBreaker);
begin
end;

procedure TCircuitListener.Failure(Breaker: TCircuitBreaker;
  Error: Exception);
begin
end;

procedure TCircuitListener.Success(Breaker: TCircuitBreaker);
begin
end;

procedure TCircuitListener.StateChange(Breaker: TCircuitBreaker; OldState,
  NewState: TCircuitState);
begin
end;
{$POP}

{ ---- TCircuitBreaker ---- }

constructor TCircuitBreaker.Create(AFailMax: Integer; AResetTimeout: Double;
  ASuccessThreshold: Integer);
begin
  inherited Create;
  { a lock that one thread may take again: Run holds it while it calls Open or
    Close }
  FLock := TThrRLock.Create;
  FailMax := AFailMax;
  ResetTimeout := AResetTimeout;
  SuccessThreshold := ASuccessThreshold;
  { the state needs no value: csClosed is the first one, and an object starts
    out as zeros }
  ThrowNewErrorOnTrip := True;
  Clock := @DefaultClock;
end;

destructor TCircuitBreaker.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

procedure TCircuitBreaker.ChangeState(NewState: TCircuitState);
var
  OldState: TCircuitState;
  Listener: TCircuitListener;
begin
  OldState := FState;
  FState := NewState;
  { A closed circuit starts to count failures anew, the others successes }
  if NewState = csClosed then
    FFailCounter := 0;
  FSuccessCounter := 0;
  { told after the change, so that State already says the new one }
  for Listener in FListeners do
    Listener.StateChange(Self, OldState, NewState);
end;

procedure TCircuitBreaker.Open;
begin
  FLock.Acquire;
  try
    { the time counts from here, also when the program opens the circuit by
      hand }
    FOpenedAt := Clock();
    ChangeState(csOpen);
  finally
    FLock.Release;
  end;
end;

procedure TCircuitBreaker.HalfOpen;
begin
  FLock.Acquire;
  try
    ChangeState(csHalfOpen);
  finally
    FLock.Release;
  end;
end;

procedure TCircuitBreaker.Close;
begin
  FLock.Acquire;
  try
    ChangeState(csClosed);
  finally
    FLock.Release;
  end;
end;

procedure TCircuitBreaker.Exclude(ErrorClass: ExceptClass);
begin
  FLock.Acquire;
  try
    SetLength(FExcluded, Length(FExcluded) + 1);
    FExcluded[High(FExcluded)] := ErrorClass;
  finally
    FLock.Release;
  end;
end;

procedure TCircuitBreaker.Exclude(Filter: TErrorFilter);
begin
  FLock.Acquire;
  try
    SetLength(FFilters, Length(FFilters) + 1);
    FFilters[High(FFilters)] := Filter;
  finally
    FLock.Release;
  end;
end;

function TCircuitBreaker.IsSystemError(Error: Exception): Boolean;
var
  C: ExceptClass;
  F: TErrorFilter;
begin
  for C in FExcluded do
    { derived classes count too, as in Python's except }
    if Error is C then
      Exit(False);
  for F in FFilters do
    if F(Error) then
      Exit(False);
  Result := True;
end;

procedure TCircuitBreaker.AddListener(Listener: TCircuitListener);
begin
  FLock.Acquire;
  try
    SetLength(FListeners, Length(FListeners) + 1);
    FListeners[High(FListeners)] := Listener;
  finally
    FLock.Release;
  end;
end;

procedure TCircuitBreaker.Trip(const Msg: string);
begin
  { the state changes whether or not there is a new error }
  Open;
  if ThrowNewErrorOnTrip then
    raise ECircuitBreakerError.Create(Msg);
end;

{ _handle_error; the caller raises the error again }
procedure TCircuitBreaker.Failed(Error: Exception);
var
  Listener: TCircuitListener;
begin
  if not IsSystemError(Error) then
  begin
    { the service did answer, even if the answer was an error, for example for
      wrong input }
    Succeeded;
    Exit;
  end;
  Inc(FFailCounter);
  for Listener in FListeners do
    Listener.Failure(Self, Error);
  { one failure is enough while the service is on trial }
  if FState = csHalfOpen then
    Trip('Trial call failed, circuit breaker opened')
  else if FFailCounter >= FailMax then
    Trip('Failures threshold reached, circuit breaker opened');
end;

procedure TCircuitBreaker.Succeeded;
var
  Listener: TCircuitListener;
begin
  { only failures in a row count }
  FFailCounter := 0;
  if FState = csHalfOpen then
  begin
    Inc(FSuccessCounter);
    if FSuccessCounter >= SuccessThreshold then
      Close;
  end;
  for Listener in FListeners do
    Listener.Success(Self);
end;

procedure TCircuitBreaker.Run(Action: TAction; Method: TActionMethod);
var
  Listener: TCircuitListener;
begin
  { The lock is held during the call, as in pybreaker }
  FLock.Acquire;
  try
    { an open circuit does not try at all until its time is over }
    if FState = csOpen then
    begin
      if Clock() < FOpenedAt + ResetTimeout then
        raise ECircuitBreakerError.Create('Timeout not elapsed yet, ' +
          'circuit breaker still open');
      { the next call is the trial }
      HalfOpen;
    end;
    for Listener in FListeners do
      Listener.BeforeCall(Self);
    try
      { exactly one of the two is given }
      if Method <> nil then
        Method()
      else
        Action();
    except
      on E: Exception do
      begin
        Failed(E);
        { its own error, unless Trip raised the one of the breaker }
        raise;
      end;
    end;
    Succeeded;
  finally
    FLock.Release;
  end;
end;

procedure TCircuitBreaker.Call(Action: TAction);
begin
  Run(Action, nil);
end;

procedure TCircuitBreaker.Call(Action: TActionMethod);
begin
  Run(nil, Action);
end;

{ ---- Rate limits: the notation ---- }

const
  cUnitNames: array[TRateUnit] of string = ('second', 'minute', 'hour',
    'day', 'month', 'year');
  { a month is 30 days and a year 12 of those, as in the Python package }
  cUnitSeconds: array[TRateUnit] of Int64 = (1, 60, 3600, 86400, 2592000,
    31104000);

function TRateLimit.Expiry: Int64;
begin
  Result := cUnitSeconds[TimeUnit] * Multiples;
end;

function TRateLimit.Repr: string;
begin
  Result := Format('%d per %d %s', [Amount, Multiples,
    cUnitNames[TimeUnit]]);
end;

function ParseRateLimits(const Text: string): TRateLimits;
var
  At: Integer;

  procedure Refuse;
  begin
    raise EPyValueError.Create('couldn''t parse rate limit string ''' +
      Text + '''');
  end;

  procedure SkipSpace;
  begin
    { tab to carriage return, and the space }
    while (At <= Length(Text)) and (Text[At] in [#9..#13, ' ']) do
      Inc(At);
  end;

  function Number: Integer;
  var
    Start: Integer;
  begin
    Start := At;
    while (At <= Length(Text)) and (Text[At] in ['0'..'9']) do
      Inc(At);
    { no digit at all, or a number too large for an Integer }
    if (At = Start) or not TryStrToInt(Copy(Text, Start, At - Start),
      Result) then
      Refuse;
  end;

  function Word: string;
  begin
    Result := '';
    while (At <= Length(Text)) and (Text[At] in ['a'..'z', 'A'..'Z']) do
    begin
      Result := Result + LowerCase(Text[At]);
      Inc(At);
    end;
  end;

  function One: TRateLimit;
  var
    S: string;
    U: TRateUnit;
  begin
    SkipSpace;
    Result.Amount := Number;
    SkipSpace;
    if Copy(Text, At, 1) = '/' then
      Inc(At)
    else if SameText(Copy(Text, At, 3), 'per') then
      Inc(At, 3)
    else
      Refuse;
    SkipSpace;
    { one unit when no number stands before it: 10 per hour }
    Result.Multiples := 1;
    if (At <= Length(Text)) and (Text[At] in ['0'..'9']) then
    begin
      { 0 would be a window without length }
      Result.Multiples := Max(Number, 1);
      SkipSpace;
    end;
    S := Word;
    { the units in the singular and the plural }
    for U in TRateUnit do
      if (S = cUnitNames[U]) or (S = cUnitNames[U] + 's') then
      begin
        Result.TimeUnit := U;
        SkipSpace;
        Exit;
      end;
    { the package has one message for a text that is no limit and another one
      for an unknown unit }
    if S = '' then
      Refuse;
    raise EPyValueError.Create('no granularity matched for ' + S);
  end;

begin
  Result := nil;
  At := 1;
  repeat
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := One;
    { the text must end here, or go on with a separator }
    if At > Length(Text) then
      Break;
    if not (Text[At] in [',', ';', '|']) then
      Refuse;
    Inc(At);
  until False;
end;

function ParseRateLimit(const Text: string): TRateLimit;
begin
  { the package takes the first of several as well }
  Result := ParseRateLimits(Text)[0];
end;

{ ---- TRateLimiter ---- }

constructor TRateLimiter.Create(AStrategy: TRateStrategy);
begin
  inherited Create;
  FLock := TThrLock.Create;
  FStrategy := AStrategy;
  Clock := @DefaultClock;
end;

destructor TRateLimiter.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

{ The counters are a hash table with open addressing; a power of two long }
function HashOf(const S: string): UInt32;
var
  C: Char;
begin
  { FNV-1a with 32 bits; its numbers are meant to overflow }
  Result := 2166136261;
  {$PUSH}{$Q-}{$R-}
  for C in S do
    Result := (Result xor Ord(C)) * 16777619;
  {$POP}
end;

function TRateLimiter.IndexOf(const Key: string; Add: Boolean): Integer;
var
  Old: array of TCounter;
  I, At, Mask: Integer;
begin
  { at most half full, so that a search always meets an empty place soon }
  if Add and (2 * (FUsed + 1) > Length(FCounters)) then
  begin
    Old := FCounters;
    FCounters := nil;
    SetLength(FCounters, Max(16, 2 * Length(Old)));
    { counted again while the entries move over }
    FUsed := 0;
    for I := 0 to High(Old) do
      if Old[I].Key <> '' then
      begin
        { Not as the index: IndexOf can move the array }
        At := IndexOf(Old[I].Key, True);
        FCounters[At] := Old[I];
      end;
  end;
  if FCounters = nil then
    Exit(-1);
  Mask := High(FCounters);
  Result := HashOf(Key) and UInt32(Mask);
  { on to the next place until the key or an empty one turns up }
  while (FCounters[Result].Key <> '') and (FCounters[Result].Key <> Key) do
    Result := (Result + 1) and Mask;
  if FCounters[Result].Key <> '' then
    Exit;
  if not Add then
    Exit(-1);
  FCounters[Result].Key := Key;
  Inc(FUsed);
end;

{ Forgets the keys whose time is over, about once a minute }
procedure TRateLimiter.Sweep(Time: Double);
var
  Old: array of TCounter;
  I, At: Integer;
begin
  if Time < FNextSweep then
    Exit;
  FNextSweep := Time + 60;
  Old := FCounters;
  FCounters := nil;
  FUsed := 0;
  for I := 0 to High(Old) do
    if (Old[I].Key <> '') and (Old[I].Expires > Time) then
    { entries cannot simply be removed from such a table: a gap would hide
      those after it. So it is built anew }
    begin
      At := IndexOf(Old[I].Key, True);
      FCounters[At] := Old[I];
    end;
end;

function TRateLimiter.KeyOf(const Limit: TRateLimit;
  const Key: string): string;
begin
  { the parts of the limit belong to the key, so two limits for one client do
    not mix }
  Result := Format('LIMITER/%s/%d/%d/%s', [Key, Limit.Amount,
    Limit.Multiples, cUnitNames[Limit.TimeUnit]]);
end;

function TRateLimiter.CountOf(const Key: string; Time: Double): Int64;
var
  I: Integer;
begin
  I := IndexOf(Key, False);
  { an entry whose time is over counts as empty even before it is swept away }
  if (I < 0) or (FCounters[I].Expires <= Time) then
    Result := 0
  else
    Result := FCounters[I].Count;
end;

procedure TRateLimiter.Increment(const Key: string; Expiry, Amount: Int64;
  Time: Double);
var
  I: Integer;
  Count: Int64;
begin
  Count := CountOf(Key, Time) + Amount;
  I := IndexOf(Key, True);
  FCounters[I].Count := Count;
  { the first hit since the window ended starts a new one; later hits do not
    move its end }
  if Count = Amount then
    FCounters[I].Expires := Time + Expiry;
end;

{ How many hits are not older than the window, and the time of the first }
function TRateLimiter.MovingWindow(const Key: string; Expiry: Int64;
  Time: Double; out Start: Double): Integer;
var
  I: Integer;
begin
  Start := Time;
  Result := 0;
  I := IndexOf(Key, False);
  if I < 0 then
    Exit;
  { the newest come first, so the count ends at the first one that is too old
    }
  while (Result < Length(FCounters[I].Hits)) and
    (FCounters[I].Hits[Result] > Time - Expiry) do
    Inc(Result);
  if Result > 0 then
    { the oldest that still counts: the next place becomes free when it leaves
      the window }
    Start := FCounters[I].Hits[Result - 1];
end;

{ x % 1 as Python has it }
function Fraction(X: Double): Double;
begin
  Result := X - Floor(X);
end;

procedure TRateLimiter.SlidingWindow(const Key: string; Expiry: Int64;
  Time: Double; out Previous: Int64; out PreviousLeft: Double;
  out Current: Int64; out CurrentLeft: Double);
var
  Window: Int64;
begin
  { windows lie at fixed multiples of Expiry since the start of the clock }
  Window := Floor64(Time / Expiry);
  Previous := CountOf(Key + '/' + IntToStr(Window - 1), Time);
  Current := CountOf(Key + '/' + IntToStr(Window), Time);
  PreviousLeft := 0;
  { how many seconds of the window before still lie within the last Expiry
    seconds }
  if Previous > 0 then
    PreviousLeft := (1 - Fraction((Time - Expiry) / Expiry)) * Expiry;
  { one length more: this window is needed until the next one is over }
  CurrentLeft := (1 - Fraction(Time / Expiry)) * Expiry + Expiry;
end;

function TRateLimiter.HitOne(const Limit: TRateLimit; const Key: string;
  Cost: Integer; Time: Double): Boolean;
var
  Full: string;
  I, J, N: Integer;
  Previous, Current, Expiry: Int64;
  PreviousLeft, CurrentLeft: Double;
begin
  Full := KeyOf(Limit, Key);
  Expiry := Limit.Expiry;
  Result := False;
  case FStrategy of
    rsFixedWindow:
      begin
        { refused hits are counted too, as in the package }
        Increment(Full, Expiry, Cost, Time);
        Result := CountOf(Full, Time) <= Limit.Amount;
      end;
    rsMovingWindow:
      begin
        { more than the limit allows can never pass }
        if Cost > Limit.Amount then
          Exit;
        I := IndexOf(Full, True);
        N := Length(FCounters[I].Hits);
        { if the hit at this place is still inside of the window, there is no
          room for Cost more }
        if (Limit.Amount - Cost < N) and
          (FCounters[I].Hits[Limit.Amount - Cost] > Time - Expiry) then
          Exit;
        { No more than Amount hits can ever matter }
        N := Min(N + Cost, Limit.Amount);
        SetLength(FCounters[I].Hits, N);
        { the new hits go to the front, with the same time for each }
        for J := N - 1 downto Cost do
          FCounters[I].Hits[J] := FCounters[I].Hits[J - Cost];
        for J := 0 to Cost - 1 do
          FCounters[I].Hits[J] := Time;
        FCounters[I].Expires := Time + Expiry;
        Result := True;
      end;
    rsSlidingWindowCounter:
      begin
        SlidingWindow(Full, Expiry, Time, Previous, PreviousLeft, Current,
          CurrentLeft);
        { the count of the window before, by its share, and this one }
        if Floor64(Previous * PreviousLeft / Expiry + Current) + Cost >
          Limit.Amount then
          Exit;
        Increment(Full + '/' + IntToStr(Floor64(Time / Expiry)),
          { kept for two windows, because the next one still looks back at it
            }
          2 * Expiry, Cost, Time);
        Result := True;
      end;
  end;
end;

function TRateLimiter.Hit(const Limit: TRateLimit; const Key: string;
  Cost: Integer): Boolean;
var
  Time: Double;
begin
  FLock.Acquire;
  try
    Time := Clock();
    Sweep(Time);
    Result := HitOne(Limit, Key, Cost, Time);
  finally
    FLock.Release;
  end;
end;

function TRateLimiter.Hit(const Limits: TRateLimits; const Key: string;
  Cost: Integer): Boolean;
var
  Time: Double;
  I: Integer;
begin
  FLock.Acquire;
  try
    Time := Clock();
    Sweep(Time);
    Result := True;
    for I := 0 to High(Limits) do
      { a limit after the one that refused is not charged }
      if Result then
        Result := HitOne(Limits[I], Key, Cost, Time);
  finally
    FLock.Release;
  end;
end;

function TRateLimiter.Test(const Limit: TRateLimit; const Key: string;
  Cost: Integer): Boolean;
var
  Full: string;
  Time, Start, PreviousLeft, CurrentLeft, Count: Double;
  Previous, Current: Int64;
begin
  FLock.Acquire;
  try
    Time := Clock();
    Full := KeyOf(Limit, Key);
    Count := 0;
    case FStrategy of
      rsFixedWindow: Count := CountOf(Full, Time);
      rsMovingWindow: Count := MovingWindow(Full, Limit.Expiry, Time,
        Start);
      rsSlidingWindowCounter:
        begin
          SlidingWindow(Full, Limit.Expiry, Time, Previous, PreviousLeft,
            Current, CurrentLeft);
          Count := Previous * PreviousLeft / Limit.Expiry + Current;
        end;
    end;
    { the count of the sliding window has a fraction, which Hit rounds down;
      the second form asks the same without rounding }
    if FStrategy = rsMovingWindow then
      Result := Count <= Limit.Amount - Cost
    else
      Result := Count < Limit.Amount - Cost + 1;
  finally
    FLock.Release;
  end;
end;

{ x % y for positive numbers }
function Modulo(X, Y: Double): Double;
begin
  Result := X - Y * Floor64(X / Y);
end;

function TRateLimiter.WindowStats(const Limit: TRateLimit;
  const Key: string): TWindowStats;
var
  Full: string;
  Time, Start, PreviousLeft, CurrentLeft, Left: Double;
  Previous, Current, Expiry: Int64;
  I: Integer;
begin
  FLock.Acquire;
  try
    Time := Clock();
    Full := KeyOf(Limit, Key);
    Expiry := Limit.Expiry;
    { a key that was never used: everything free, and the reset is now }
    Result.ResetTime := Time;
    Result.Remaining := Limit.Amount;
    case FStrategy of
      rsFixedWindow:
        begin
          Result.Remaining := Max(0, Limit.Amount - CountOf(Full, Time));
          I := IndexOf(Full, False);
          { the end of the window; until then nothing comes back }
          if (I >= 0) and (FCounters[I].Expires > Time) then
            Result.ResetTime := FCounters[I].Expires;
        end;
      rsMovingWindow:
        begin
          Result.Remaining := Limit.Amount - MovingWindow(Full, Expiry,
            Time, Start);
          { without a hit Start is now, so the time is a full window ahead }
          Result.ResetTime := Start + Expiry;
        end;
      rsSlidingWindowCounter:
        begin
          SlidingWindow(Full, Expiry, Time, Previous, PreviousLeft,
            Current, CurrentLeft);
          Result.Remaining := Max(0, Limit.Amount -
            Floor64(Previous * PreviousLeft / Expiry + Current));
          Left := Infinity;
          if Previous > 0 then
            { the time until the share of the old window falls by one whole
              hit }
            Left := Modulo(PreviousLeft, Expiry / Previous);
          if Current > 0 then
            { or the time until this window ends }
            Left := Min(Left, Modulo(CurrentLeft, Expiry));
          { without any hit Left is infinite and must not be used }
          if (Previous > 0) or (Current > 0) then
            Result.ResetTime := Time + Left;
        end;
    end;
  finally
    FLock.Release;
  end;
end;

procedure TRateLimiter.Clear(const Limit: TRateLimit; const Key: string);

  procedure Drop(const Full: string);
  var
    I: Integer;
  begin
    I := IndexOf(Full, False);
    if I < 0 then
      Exit;
    { emptied and not removed, because the table has no way to take a key out
      }
    FCounters[I].Count := 0;
    FCounters[I].Expires := 0;
    FCounters[I].Hits := nil;
  end;

var
  Full: string;
  Window: Int64;
begin
  FLock.Acquire;
  try
    Full := KeyOf(Limit, Key);
    { the two windows of the sliding counter have keys of their own; those
      that do not exist are skipped }
    Drop(Full);
    Window := Floor64(Clock() / Limit.Expiry);
    Drop(Full + '/' + IntToStr(Window));
    Drop(Full + '/' + IntToStr(Window - 1));
  finally
    FLock.Release;
  end;
end;

procedure TRateLimiter.Reset;
begin
  FLock.Acquire;
  try
    FCounters := nil;
    FUsed := 0;
  finally
    FLock.Release;
  end;
end;

{ ---- TRetry ---- }

constructor TRetry.Create(AAttempts: Integer; ADelay, ABackoff: Double);
begin
  inherited Create;
  if AAttempts < 1 then
    raise EPyValueError.Create('there must be at least one attempt');
  FLock := TThrLock.Create;
  { any start will do: it only spreads the pauses of several clients }
  FSeed := UInt32(GetTickCount64 and $7FFFFFFF);
  Attempts := AAttempts;
  Delay := ADelay;
  Backoff := ABackoff;
  { no upper bound, and no jitter, until the program sets one }
  MaxDelay := Infinity;
  Sleep := @DefaultSleep;
end;

destructor TRetry.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

procedure TRetry.RetryOn(ErrorClass: ExceptClass);
begin
  SetLength(FErrors, Length(FErrors) + 1);
  FErrors[High(FErrors)] := ErrorClass;
end;

function TRetry.Expected(Error: Exception): Boolean;
var
  C: ExceptClass;
begin
  { an empty list stands for every error }
  Result := FErrors = nil;
  for C in FErrors do
    Result := Result or (Error is C);
end;

function TRetry.PauseAfter(Attempt: Integer): Double;
begin
  { the first pause is Delay itself, since the power is 0 there }
  Result := Min(Delay * Power(Backoff, Attempt - 1), MaxDelay);
end;

procedure TRetry.Run(Action: TAction; Method: TActionMethod);
var
  Attempt: Integer;
  Pause: Double;
begin
  Attempt := 1;
  repeat
    try
      if Method <> nil then
        Method()
      else
        Action();
      { done without an error }
      Exit;
    except
      on E: Exception do
        { the last attempt, or an error that repeating will not cure }
        if (Attempt >= Attempts) or not Expected(E) then
          raise;
    end;
    Pause := PauseAfter(Attempt);
    if Jitter > 0 then
    begin
      FLock.Acquire;
      { a simple linear congruential generator, enough to keep clients from
        all coming back at once }
      FSeed := UInt32((UInt64(FSeed) * 1103515245 + 12345) and $7FFFFFFF);
      Pause := Pause + Jitter * FSeed / $7FFFFFFF;
      FLock.Release;
    end;
    { outside of the lock, or threads would wait for each other's pauses }
    if Pause > 0 then
      Sleep(Pause);
    Inc(Attempt);
  until False;
end;

procedure TRetry.Call(Action: TAction);
begin
  Run(Action, nil);
end;

procedure TRetry.Call(Action: TActionMethod);
begin
  Run(nil, Action);
end;

{ ---- TObjectPool ---- }

constructor TObjectPool.Create(AFactory: TFactory; AMaxSize: Integer);
begin
  inherited Create;
  FFactory := AFactory;
  FMaxSize := AMaxSize;
  FLock := TThrLock.Create;
  { the condition uses the same lock, so FLock guards everything here }
  FReturned := TThrCondition.Create(FLock);
  FAll := TFPList.Create;
  FFree := TFPList.Create;
end;

destructor TObjectPool.Destroy;
var
  I: Integer;
begin
  { nil when the constructor failed }
  if FAll <> nil then
    for I := 0 to FAll.Count - 1 do
      { lent objects are freed as well: nobody may use them after the pool }
      T(FAll[I]).Free;
  FFree.Free;
  FAll.Free;
  FReturned.Free;
  FLock.Free;
  inherited Destroy;
end;

function TObjectPool.Acquire(Timeout: Double): T;
begin
  FReturned.Acquire;
  try
    { a loop, because another thread may take the object before this one wakes
      }
    while (FFree.Count = 0) and (FMaxSize > 0) and
      (FAll.Count >= FMaxSize) do
      if not FReturned.Wait(Timeout) then
        raise EPyTimeoutError.Create('no object of the pool is free');
    if FFree.Count > 0 then
    begin
      { the one that came back last }
      Result := T(FFree.Last);
      FFree.Delete(FFree.Count - 1);
    end
    else
    begin
      { made under the lock, so that the limit holds }
      Result := FFactory();
      FAll.Add(Pointer(Result));
    end;
  finally
    FReturned.Release;
  end;
end;

procedure TObjectPool.Release(Item: T);
begin
  FReturned.Acquire;
  try
    if FAll.IndexOf(Pointer(Item)) < 0 then
      raise EPyValueError.Create('the object is not from this pool');
    { lent out twice it would serve two threads at once }
    if FFree.IndexOf(Pointer(Item)) >= 0 then
      raise EPyValueError.Create('the object was already released');
    FFree.Add(Pointer(Item));
    { one object, so one thread is enough }
    FReturned.Notify;
  finally
    FReturned.Release;
  end;
end;

function TObjectPool.Size: Integer;
begin
  FLock.Acquire;
  Result := FAll.Count;
  FLock.Release;
end;

function TObjectPool.FreeCount: Integer;
begin
  FLock.Acquire;
  Result := FFree.Count;
  FLock.Release;
end;

{ ---- TLazy ---- }

constructor TLazy.Create(AFactory: TFactory);
begin
  inherited Create;
  FLock := TThrLock.Create;
  FFactory := AFactory;
end;

destructor TLazy.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

function TLazy.GetValue: T;
begin
  FLock.Acquire;
  { the lock is held while the value is made, so a second thread waits for it
    and does not make another }
  try
    if not FMade then
      { an exception in the factory leaves FMade False, and the next Value
        tries again }
      FValue := FFactory();
    FMade := True;
    Result := FValue;
  finally
    FLock.Release;
  end;
end;

procedure TLazy.Reset;
begin
  FLock.Acquire;
  FMade := False;
  { also lets go of a string or an array that the value holds }
  FValue := Default(T);
  FLock.Release;
end;

{ ---- TStateMachine ---- }

constructor TStateMachine.Create(const States: array of string;
  const Initial: string);
var
  I: Integer;
begin
  inherited Create;
  SetLength(FStates, Length(States));
  for I := 0 to High(States) do
    FStates[I] := States[I];
  { after the states are known; a wrong name raises }
  CheckState(Initial);
  FState := Initial;
end;

procedure TStateMachine.CheckState(const State: string);
var
  S: string;
begin
  for S in FStates do
    if S = State then
      Exit;
  raise EPyValueError.Create('unknown state: ' + State);
end;

function TStateMachine.FindEvent(const Name: string): Integer;
begin
  for Result := 0 to High(FEvents) do
    if FEvents[Result].Name = Name then
      Exit;
  raise EPyValueError.Create('unknown event: ' + Name);
end;

procedure TStateMachine.AddEvent(const Name: string;
  const FromStates: array of string; const ToState: string);
var
  N, I: Integer;
begin
  CheckState(ToState);
  N := Length(FEvents);
  SetLength(FEvents, N + 1);
  FEvents[N].Name := Name;
  FEvents[N].ToState := ToState;
  SetLength(FEvents[N].FromStates, Length(FromStates));
  for I := 0 to High(FromStates) do
  { the event may start in several states }
  begin
    CheckState(FromStates[I]);
    FEvents[N].FromStates[I] := FromStates[I];
  end;
end;

procedure TStateMachine.Before(const Event: string; Handler: TBeforeEvent);
var
  I: Integer;
begin
  I := FindEvent(Event);
  SetLength(FEvents[I].Before, Length(FEvents[I].Before) + 1);
  FEvents[I].Before[High(FEvents[I].Before)] := Handler;
end;

procedure TStateMachine.After(const Event: string; Handler: TAfterEvent);
var
  I: Integer;
begin
  I := FindEvent(Event);
  SetLength(FEvents[I].After, Length(FEvents[I].After) + 1);
  FEvents[I].After[High(FEvents[I].After)] := Handler;
end;

function TStateMachine.CanFire(const Event: string): Boolean;
var
  S: string;
  I: Integer;
begin
  I := FindEvent(Event);
  Result := False;
  for S in FEvents[I].FromStates do
    Result := Result or (S = FState);
end;

function TStateMachine.Fire(const Event: string): Boolean;
var
  I, J: Integer;
begin
  if not CanFire(Event) then
    raise EInvalidStateTransition.Create('');
  { its index; the event exists, since CanFire looked it up }
  I := FindEvent(Event);
  for J := 0 to High(FEvents[I].Before) do
    { the first handler that says no ends it, and the state stays }
    if not FEvents[I].Before[J](Self) then
      Exit(False);
  FState := FEvents[I].ToState;
  { these see the new state already }
  for J := 0 to High(FEvents[I].After) do
    FEvents[I].After[J](Self);
  Result := True;
end;

end.
