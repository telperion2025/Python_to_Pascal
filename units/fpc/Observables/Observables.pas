unit Observables;

{ Observables - streams of values that arrive over time, after RxPY, the
  Python package reactivex 6.1 (MIT licence; original implementation).

  An observable hands its values to whoever subscribes, one after the
  other, and then either completes or fails. Its methods make a new
  observable of it, so that a whole treatment is one chain:

    Observables.RxFromArray(['ann', 'bob', 'ann'])
      .GroupBy(nil, @CountGroup)
      .Run(@Show);

  Time comes from a scheduler. TRxScheduler.Create(True) has a clock that
  jumps from one appointment to the next, for tests; the other kind waits.
  Everything happens in the thread that calls Run of the scheduler, in the
  order in which it was due, so that no locks are needed. Run of an
  observable has a scheduler of its own and returns at the end of the
  stream.

  Callbacks are nested or plain routines. A nested one may use the
  variables of the routine around it, which therefore must not have
  returned while the stream is still going. An exception in a callback
  that makes values ends the stream with an error; one in the callback of
  Subscribe comes out of the scheduler's Run.

  Differences: values are TRxValue (PyArgs makes them), and an observable
  of observables does not exist, because GroupBy, FlatMap and SwitchMap
  take the inner ones at once; an error has the class name and the message
  of the exception; time is in seconds. Not ported: connectable and
  windowed observables, join and group_join, marble texts, futures, and
  schedulers for event loops. }

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Pickle, ReprLib;

const
  { for Retry, Repeat_ and Run }
  RX_FOREVER = -1;

type
  ERxError = class(Exception)
  public
    { the class name of the exception that ended the stream }
    Kind: string;
  end;

  TRxValue = Pickle.TPickleValue;
  TRxValueArray = ReprLib.TPickleValueArray;

  TRxFailure = record
    Kind: string;
    Message: string;
  end;

  IRxObservable = interface;
  TRxScheduler = class;

  IRxObserver = interface
    ['{6B0F6E63-3C5C-4B73-9E5C-3C1D5D5E0A01}']
    procedure OnNext(const V: TRxValue);
    procedure OnError(const E: TRxFailure);
    procedure OnCompleted;
  end;

  IRxDisposable = interface
    ['{6B0F6E63-3C5C-4B73-9E5C-3C1D5D5E0A02}']
    { Ends the subscription or takes back the appointment. }
    procedure Dispose;
  end;

  { something that a scheduler can call }
  IRxTimed = interface
    ['{6B0F6E63-3C5C-4B73-9E5C-3C1D5D5E0A03}']
    procedure OnTimer(Tag: Int64);
  end;

  TRxMapper = function(const V: TRxValue): TRxValue is nested;
  TRxPredicate = function(const V: TRxValue): Boolean is nested;
  TRxAccumulator = function(const Sum, V: TRxValue): TRxValue is nested;
  TRxCombiner = function(const Values: TRxValueArray): TRxValue is nested;
  TRxProjector = function(const V: TRxValue): IRxObservable is nested;
  TRxGroupProjector = function(const Key: TRxValue;
    const Group: IRxObservable): IRxObservable is nested;
  TRxHandler = function(const E: TRxFailure): IRxObservable is nested;
  TRxAction = procedure(const V: TRxValue) is nested;
  TRxErrorAction = procedure(const E: TRxFailure) is nested;
  TRxDoneAction = procedure is nested;
  { what RxCreate calls for each subscriber }
  TRxSubscribe = procedure(const Observer: IRxObserver) is nested;
  TRxFactory = function: IRxObservable is nested;

  TRxTimer = class;

  TRxScheduler = class
  private
    FQueue: array of IRxDisposable;
    FTimers: array of TRxTimer;
    FCount: Integer;
    FSequence: Int64;
    FVirtual, FStopped: Boolean;
    FClock: Int64;
    FStart: Double;
    function GetNow: Double;
    function Micros: Int64;
    function Pop(Limit: Int64; out Timer: TRxTimer;
      out Keep: IRxDisposable): Boolean;
  public
    { AVirtual: the clock jumps and nobody waits. }
    constructor Create(AVirtual: Boolean = False);
    destructor Destroy; override;
    { Calls Target.OnTimer(Tag) after Delay seconds, or as soon as the
      ones before it are done. }
    function Schedule(Delay: Double; const Target: IRxTimed;
      Tag: Int64 = 0): IRxDisposable;
    { Works until nothing is left to do, until Stop, or until so many
      seconds are over. }
    procedure Run(Seconds: Double = RX_FOREVER);
    { Makes Run return after the present callback. }
    procedure Stop;
    { Seconds since the scheduler was made. }
    property Now: Double read GetNow;
    property IsVirtual: Boolean read FVirtual;
  end;

  TRxTimer = class(TInterfacedObject, IRxDisposable)
  private
    FDue, FSequence, FTag: Int64;
    FTarget: IRxTimed;
  public
    procedure Dispose;
  end;

  IRxObservable = interface
    ['{6B0F6E63-3C5C-4B73-9E5C-3C1D5D5E0A04}']
    { An observer of one's own. }
    function SubscribeTo(const Observer: IRxObserver;
      Scheduler: TRxScheduler): IRxDisposable;
    { Subscribes; the values come when the scheduler runs. Without OnError
      an error raises ERxError. }
    function Subscribe(Scheduler: TRxScheduler; OnNext: TRxAction;
      OnError: TRxErrorAction = nil; OnCompleted: TRxDoneAction = nil):
      IRxDisposable;
    { Subscribes, and works until the end or until so many seconds are
      over. }
    procedure Run(OnNext: TRxAction; OnError: TRxErrorAction = nil;
      OnCompleted: TRxDoneAction = nil; Seconds: Double = RX_FOREVER);
    { All values. }
    function ToArray: TRxValueArray;

    { ---- each value ---- }
    function Map(F: TRxMapper): IRxObservable;
    function Filter(P: TRxPredicate): IRxObservable;
    { Calls F and passes the value on (do_action). }
    function Tap(F: TRxAction): IRxObservable;
    function Scan(F: TRxAccumulator): IRxObservable;
    function Scan(F: TRxAccumulator; const Seed: TRxValue): IRxObservable;
    { Tuples of each value and the one before it. }
    function Pairwise: IRxObservable;
    { Lists of Size values, one of them starting every Every values. }
    function BufferWithCount(Size: Integer; Every: Integer = 0):
      IRxObservable;
    { Lists of what came in every so many seconds. }
    function BufferWithTime(Seconds: Double): IRxObservable;

    { ---- fewer values ---- }
    function Take(N: Integer): IRxObservable;
    function TakeLast(N: Integer): IRxObservable;
    { Inclusive: also the first one that P refuses. }
    function TakeWhile(P: TRxPredicate; Inclusive: Boolean = False):
      IRxObservable;
    function TakeUntil(const Other: IRxObservable): IRxObservable;
    function Skip(N: Integer): IRxObservable;
    function SkipWhile(P: TRxPredicate): IRxObservable;
    function Distinct(Key: TRxMapper = nil): IRxObservable;
    function DistinctUntilChanged(Key: TRxMapper = nil): IRxObservable;
    { Errors for an empty stream, unless there is a default. }
    function First(P: TRxPredicate = nil): IRxObservable;
    function Last(P: TRxPredicate = nil): IRxObservable;
    function FirstOrDefault(const V: TRxValue): IRxObservable;
    function DefaultIfEmpty(const V: TRxValue): IRxObservable;

    { ---- one value at the end ---- }
    function Reduce(F: TRxAccumulator): IRxObservable;
    function Reduce(F: TRxAccumulator; const Seed: TRxValue): IRxObservable;
    function Count(P: TRxPredicate = nil): IRxObservable;
    function Sum: IRxObservable;
    function Average: IRxObservable;
    function Min: IRxObservable;
    function Max: IRxObservable;
    function ToList: IRxObservable;
    function All(P: TRxPredicate): IRxObservable;
    function Some(P: TRxPredicate = nil): IRxObservable;
    function Contains(const V: TRxValue): IRxObservable;

    { ---- with other observables ---- }
    { All values of the observables that F makes; at most so many of them
      at a time (0 for any number). }
    function FlatMap(F: TRxProjector; MaxConcurrent: Integer = 0):
      IRxObservable;
    { One after the other. }
    function ConcatMap(F: TRxProjector): IRxObservable;
    { Only those of the latest one. }
    function SwitchMap(F: TRxProjector): IRxObservable;
    { The values with the same key go to one observable; what Project
      makes of these is merged. Without Key the value is the key. }
    function GroupBy(Key: TRxMapper; Project: TRxGroupProjector;
      Element: TRxMapper = nil): IRxObservable;
    function MergeWith(const Other: IRxObservable): IRxObservable;
    function ConcatWith(const Other: IRxObservable): IRxObservable;
    function ZipWith(const Other: IRxObservable; F: TRxCombiner = nil):
      IRxObservable;
    { For each value of this one, a tuple with the latest of the other. }
    function WithLatestFrom(const Other: IRxObservable): IRxObservable;
    function StartWith(const Values: array of TRxValue): IRxObservable;

    { ---- time ---- }
    function Delay(Seconds: Double): IRxObservable;
    { A value only if no other one follows within that time. }
    function Debounce(Seconds: Double): IRxObservable;
    { A value, and then none for that time. }
    function ThrottleFirst(Seconds: Double): IRxObservable;
    { Every so many seconds the latest value, if there is a new one. }
    function Sample(Seconds: Double): IRxObservable;
    { An error, or Other, when nothing comes for that time. }
    function Timeout(Seconds: Double; const Other: IRxObservable = nil):
      IRxObservable;

    { ---- errors and repetition ---- }
    function Catch(const Other: IRxObservable): IRxObservable;
    function Catch(F: TRxHandler): IRxObservable;
    { Subscribes again after an error, so many times in all. }
    function Retry(Times: Integer = RX_FOREVER): IRxObservable;
    function Repeat_(Times: Integer = RX_FOREVER): IRxObservable;
    { Calls F at the end, whatever the reason. }
    function FinallyDo(F: TRxDoneAction): IRxObservable;
  end;

  { an observable and an observer: what goes in comes out for all that
    have subscribed }
  IRxSubject = interface(IRxObservable)
    ['{6B0F6E63-3C5C-4B73-9E5C-3C1D5D5E0A05}']
    procedure OnNext(const V: TRxValue);
    procedure OnError(const E: TRxFailure);
    procedure OnCompleted;
    { The latest value of a behaviour subject. }
    function Value: TRxValue;
    function ObserverCount: Integer;
  end;

{ ---- sources ---- }

function RxFromArray(const Values: array of TRxValue): IRxObservable;
function RxFromStrings(const Values: array of string): IRxObservable;
{ One value (return_value). }
function RxJust(const V: TRxValue): IRxObservable;
{ Start, Start + Step, ... before Stop }
function RxRange(Start, Stop: Int64; Step: Int64 = 1): IRxObservable;
function RxEmpty: IRxObservable;
function RxNever: IRxObservable;
function RxThrow(const Message: string; const Kind: string = 'Exception'):
  IRxObservable;
{ 0 after so many seconds. }
function RxTimer(Seconds: Double): IRxObservable;
{ 0, 1, 2, ... every so many seconds. }
function RxInterval(Seconds: Double): IRxObservable;
{ Values at their times after the subscription, and the end. }
function RxTimeline(const Times: array of Double;
  const Values: array of TRxValue; EndTime: Double;
  const Error: string = ''): IRxObservable;
{ Subscribe is called for each subscriber and talks to it. }
function RxCreate(Subscribe: TRxSubscribe): IRxObservable;
{ Make is called for each subscriber. }
function RxDefer(Make: TRxFactory): IRxObservable;

function RxMerge(const Sources: array of IRxObservable): IRxObservable;
function RxConcat(const Sources: array of IRxObservable): IRxObservable;
{ Tuples, or what F makes, of the first values, the second ones, ... }
function RxZip(const Sources: array of IRxObservable;
  F: TRxCombiner = nil): IRxObservable;
{ Of the latest value of each, whenever there is a new one. }
function RxCombineLatest(const Sources: array of IRxObservable;
  F: TRxCombiner = nil): IRxObservable;

{ ---- subjects ---- }

function RxSubject: IRxSubject;
{ Starts every subscriber with the latest value. }
function RxBehaviorSubject(const First: TRxValue): IRxSubject;
{ Starts every subscriber with the last Size values, or with all. }
function RxReplaySubject(Size: Integer = RX_FOREVER): IRxSubject;

function RxFailure(const Message: string;
  const Kind: string = 'Exception'): TRxFailure;

implementation

uses
  BigNum, PyArgs, TimeX;

const
  NO_ELEMENTS = 'Sequence contains no elements';
  NO_ELEMENTS_KIND = 'SequenceContainsNoElementsError';

type
  { the operators that say one value when the source ends }
  TFoldKind = (fkReduce, fkCount, fkSum, fkAverage, fkMin, fkMax, fkList,
    fkLast, fkAll, fkSome);

  { what an operator was given }
  { one record for all of them; each operator uses the fields it needs. Every
    subscription gets a copy, so it can count in it }
  TRxOp = record
    Sources: array of IRxObservable;
    Mapper, Element: TRxMapper;
    Predicate: TRxPredicate;
    Accumulator: TRxAccumulator;
    Combiner: TRxCombiner;
    Projector: TRxProjector;
    GroupProjector: TRxGroupProjector;
    Handler: TRxHandler;
    Action: TRxAction;
    Done: TRxDoneAction;
    Maker: TRxSubscribe;
    Factory: TRxFactory;
    Values: TRxValueArray;
    Times: TDoubleArray;
    HasValue, Flag: Boolean;
    Count, Skip, Stop: Int64;
    Time: Double;
    Fold: TFoldKind;
    Failure: TRxFailure;
  end;

  TRxSink = class;
  TRxSinkClass = class of TRxSink;

  { listens to one source for a sink }
  TRxInner = class(TInterfacedObject, IRxObserver, IRxDisposable)
  private
    { a plain pointer, to call the methods of the sink; FKeep holds the object
      }
    FParent: TRxSink;
    FKeep: IRxTimed;
    FIndex: Integer;
    FUp: IRxDisposable;
  public
    constructor Create(AParent: TRxSink; AIndex: Integer);
    procedure SetUp(const D: IRxDisposable);
    procedure OnNext(const V: TRxValue);
    procedure OnError(const E: TRxFailure);
    procedure OnCompleted;
    procedure Dispose;
  end;

  { One subscription of one operator. It holds what it listens to and its
    appointments in Parts, and lets go of all when it ends, because these
    hold it, too. }
  TRxSink = class(TInterfacedObject, IRxTimed, IRxDisposable)
  protected
    Op: TRxOp;
    Down: IRxObserver;
    Sched: TRxScheduler;
    Parts: array of IRxDisposable;
    procedure Start; virtual;
    procedure InnerNext(Index: Integer; const V: TRxValue); virtual;
    procedure InnerError(Index: Integer; const E: TRxFailure); virtual;
    procedure InnerCompleted(Index: Integer); virtual;
    procedure OnTimer(Tag: Int64); virtual;
    { ---- for the operators ---- }
    procedure SetPart(Index: Integer; const D: IRxDisposable);
    { Subscribes to the source; what it says comes with that index. }
    procedure Listen(const Source: IRxObservable; Index: Integer);
    procedure Appoint(Delay: Double; Tag: Int64; Index: Integer);
    function Active: Boolean;
    procedure Next(const V: TRxValue);
    procedure Fail(const E: TRxFailure);
    procedure FailWith(E: Exception);
    procedure Finish;
    { The callbacks: False if there was an exception, which has ended the
      stream then. Without a mapper the value stays as it is. }
    function Mapped(F: TRxMapper; const V: TRxValue; out R: TRxValue):
      Boolean;
    function Tested(F: TRxPredicate; const V: TRxValue; out R: Boolean):
      Boolean;
    function Added(F: TRxAccumulator; const A, B: TRxValue;
      out R: TRxValue): Boolean;
    function Projected(const V: TRxValue; out R: IRxObservable): Boolean;
    function Combined(const V: TRxValueArray; out R: TRxValue): Boolean;
  public
    constructor Create(const AOp: TRxOp; const ADown: IRxObserver;
      ASched: TRxScheduler); virtual;
    procedure Dispose; virtual;
  end;

  TRxObservable = class(TInterfacedObject, IRxObservable)
  private
    function Pipe(AClass: TRxSinkClass; const Op: TRxOp): IRxObservable;
    function Fold(Kind: TFoldKind; P: TRxPredicate = nil): IRxObservable;
    function SelfOp: TRxOp;
  public
    function SubscribeTo(const Observer: IRxObserver;
      Scheduler: TRxScheduler): IRxDisposable; virtual; abstract;
    function Subscribe(Scheduler: TRxScheduler; OnNext: TRxAction;
      OnError: TRxErrorAction = nil; OnCompleted: TRxDoneAction = nil):
      IRxDisposable;
    procedure Run(OnNext: TRxAction; OnError: TRxErrorAction = nil;
      OnCompleted: TRxDoneAction = nil; Seconds: Double = RX_FOREVER);
    function ToArray: TRxValueArray;
    function Map(F: TRxMapper): IRxObservable;
    function Filter(P: TRxPredicate): IRxObservable;
    function Tap(F: TRxAction): IRxObservable;
    function Scan(F: TRxAccumulator): IRxObservable;
    function Scan(F: TRxAccumulator; const Seed: TRxValue): IRxObservable;
    function Pairwise: IRxObservable;
    function BufferWithCount(Size: Integer; Every: Integer = 0):
      IRxObservable;
    function BufferWithTime(Seconds: Double): IRxObservable;
    function Take(N: Integer): IRxObservable;
    function TakeLast(N: Integer): IRxObservable;
    function TakeWhile(P: TRxPredicate; Inclusive: Boolean = False):
      IRxObservable;
    function TakeUntil(const Other: IRxObservable): IRxObservable;
    function Skip(N: Integer): IRxObservable;
    function SkipWhile(P: TRxPredicate): IRxObservable;
    function Distinct(Key: TRxMapper = nil): IRxObservable;
    function DistinctUntilChanged(Key: TRxMapper = nil): IRxObservable;
    function First(P: TRxPredicate = nil): IRxObservable;
    function Last(P: TRxPredicate = nil): IRxObservable;
    function FirstOrDefault(const V: TRxValue): IRxObservable;
    function DefaultIfEmpty(const V: TRxValue): IRxObservable;
    function Reduce(F: TRxAccumulator): IRxObservable;
    function Reduce(F: TRxAccumulator; const Seed: TRxValue): IRxObservable;
    function Count(P: TRxPredicate = nil): IRxObservable;
    function Sum: IRxObservable;
    function Average: IRxObservable;
    function Min: IRxObservable;
    function Max: IRxObservable;
    function ToList: IRxObservable;
    function All(P: TRxPredicate): IRxObservable;
    function Some(P: TRxPredicate = nil): IRxObservable;
    function Contains(const V: TRxValue): IRxObservable;
    function FlatMap(F: TRxProjector; MaxConcurrent: Integer = 0):
      IRxObservable;
    function ConcatMap(F: TRxProjector): IRxObservable;
    function SwitchMap(F: TRxProjector): IRxObservable;
    function GroupBy(Key: TRxMapper; Project: TRxGroupProjector;
      Element: TRxMapper = nil): IRxObservable;
    function MergeWith(const Other: IRxObservable): IRxObservable;
    function ConcatWith(const Other: IRxObservable): IRxObservable;
    function ZipWith(const Other: IRxObservable; F: TRxCombiner = nil):
      IRxObservable;
    function WithLatestFrom(const Other: IRxObservable): IRxObservable;
    function StartWith(const Values: array of TRxValue): IRxObservable;
    function Delay(Seconds: Double): IRxObservable;
    function Debounce(Seconds: Double): IRxObservable;
    function ThrottleFirst(Seconds: Double): IRxObservable;
    function Sample(Seconds: Double): IRxObservable;
    function Timeout(Seconds: Double; const Other: IRxObservable = nil):
      IRxObservable;
    function Catch(const Other: IRxObservable): IRxObservable;
    function Catch(F: TRxHandler): IRxObservable;
    function Retry(Times: Integer = RX_FOREVER): IRxObservable;
    function Repeat_(Times: Integer = RX_FOREVER): IRxObservable;
    function FinallyDo(F: TRxDoneAction): IRxObservable;
  end;

  { an operator with what it was given }
  TRxPipe = class(TRxObservable)
  private
    FClass: TRxSinkClass;
    FOp: TRxOp;
  public
    constructor Create(AClass: TRxSinkClass; const AOp: TRxOp);
    function SubscribeTo(const Observer: IRxObserver;
      Scheduler: TRxScheduler): IRxDisposable; override;
  end;

  { the callbacks of Subscribe }
  TRxFinal = class(TInterfacedObject, IRxObserver, IRxDisposable)
  private
    FNext: TRxAction;
    FError: TRxErrorAction;
    FDone: TRxDoneAction;
    FStopped: Boolean;
    FUp: IRxDisposable;
  public
    procedure SetUp(const D: IRxDisposable);
    procedure OnNext(const V: TRxValue);
    procedure OnError(const E: TRxFailure);
    procedure OnCompleted;
    procedure Dispose;
  end;

  TSubjectKind = (skPlain, skBehavior, skReplay);

  TRxSubjectImpl = class(TRxObservable, IRxSubject, IRxObserver)
  private
    FKind: TSubjectKind;
    FSize: Integer;
    FKept: TRxValueArray;
    FObservers: array of IRxObserver;
    FStopped, FFailed: Boolean;
    FFailure: TRxFailure;
    procedure Remove(const Observer: IRxObserver);
  public
    constructor Create(AKind: TSubjectKind; ASize: Integer);
    function SubscribeTo(const Observer: IRxObserver;
      Scheduler: TRxScheduler): IRxDisposable; override;
    procedure OnNext(const V: TRxValue);
    procedure OnError(const E: TRxFailure);
    procedure OnCompleted;
    function Value: TRxValue;
    function ObserverCount: Integer;
  end;

  { one subscription to a subject }
  TRxSubjectLink = class(TInterfacedObject, IRxDisposable)
  private
    FSubject: TRxSubjectImpl;
    FKeep: IRxObservable;
    FObserver: IRxObserver;
  public
    procedure Dispose;
  end;

function RxFailure(const Message, Kind: string): TRxFailure;
begin
  Result.Kind := Kind;
  Result.Message := Message;
end;

function ArrayOf(const Values: array of TRxValue): TRxValueArray;
var
  { one stream may have several subscribers, so the values are copied once
    here }
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Values));
  for I := 0 to High(Values) do
    Result[I] := Values[I];
end;

{ ---- scheduler ---- }

constructor TRxScheduler.Create(AVirtual: Boolean);
begin
  inherited Create;
  FVirtual := AVirtual;
  { the real clock counts from here }
  FStart := TimeX.PerfCounter;
end;

destructor TRxScheduler.Destroy;
var
  I: Integer;
begin
  { timers point to sinks, and these to their timers; this parts them }
  for I := 0 to FCount - 1 do
    FQueue[I].Dispose;
  inherited Destroy;
end;

function TRxScheduler.Micros: Int64;
begin
  { a virtual clock stands still until Run moves it }
  if FVirtual then
    Result := FClock
  else
    Result := Round((TimeX.PerfCounter - FStart) * 1e6);
end;

function TRxScheduler.GetNow: Double;
begin
  Result := Micros / 1e6;
end;

function TRxScheduler.Schedule(Delay: Double; const Target: IRxTimed;
  Tag: Int64): IRxDisposable;
var
  T: TRxTimer;
  I: Integer;
begin
  T := TRxTimer.Create;
  Result := T;
  T.FTarget := Target;
  T.FTag := Tag;
  { whole microseconds, so that equal times are really equal }
  T.FDue := Micros;
  if Delay > 0 then
    Inc(T.FDue, Round(Delay * 1e6));
  Inc(FSequence);
  T.FSequence := FSequence;
  { room for twice as many }
  if FCount = Length(FQueue) then
  begin
    SetLength(FQueue, 2 * FCount + 16);
    SetLength(FTimers, Length(FQueue));
  end;
  { the queue has the next one at its end }
  I := FCount;
  { an equal time stands closer to the end, so the one that was made first
    runs first }
  while (I > 0) and (FTimers[I - 1].FDue <= T.FDue) do
  begin
    FQueue[I] := FQueue[I - 1];
    FTimers[I] := FTimers[I - 1];
    Dec(I);
  end;
  FQueue[I] := Result;
  FTimers[I] := T;
  Inc(FCount);
end;

function TRxScheduler.Pop(Limit: Int64; out Timer: TRxTimer;
  out Keep: IRxDisposable): Boolean;
begin
  Timer := nil;
  Keep := nil;
  { a timer that was taken back stays in the queue without a target, until it
    comes to the end }
  while (FCount > 0) and (FTimers[FCount - 1].FTarget = nil) do
  begin
    Dec(FCount);
    FQueue[FCount] := nil;
  end;
  { a negative limit is none; otherwise the timer stays for a later Run }
  Result := (FCount > 0) and ((Limit < 0) or
    (FTimers[FCount - 1].FDue <= Limit));
  if not Result then
    Exit;
  { it leaves the queue; Keep holds it while it works }
  Dec(FCount);
  Timer := FTimers[FCount];
  Keep := FQueue[FCount];
  FQueue[FCount] := nil;
end;

procedure TRxScheduler.Run(Seconds: Double);
var
  Limit, Wait: Int64;
  Timer: TRxTimer;
  Keep: IRxDisposable;
  Target: IRxTimed;
begin
  { Stop counts for the present Run only }
  FStopped := False;
  Limit := -1;
  if Seconds >= 0 then
    Limit := Micros + Round(Seconds * 1e6);
  while not FStopped do
  begin
    { nothing is due any more }
    if not Pop(Limit, Timer, Keep) then
    begin
      { as advance_to does: the rest of the time passes, too }
      if (Limit >= 0) and FVirtual then
        FClock := Limit
      else if (Limit >= 0) and (FCount > 0) then
      begin
        Wait := Limit - Micros;
        if Wait > 0 then
          TimeX.PySleep(Wait / 1e6);
      end;
      Exit;
    end;
    if FVirtual then
    begin
      { the clock jumps, but never back: a timer may have been late already }
      if Timer.FDue > FClock then
        FClock := Timer.FDue;
    end
    else
    begin
      Wait := Timer.FDue - Micros;
      { a real clock waits until it is time }
      if Wait > 0 then
        TimeX.PySleep(Wait / 1e6);
    end;
    { the timer lets go of its target before the call, so that OnTimer can
      make a new appointment }
    Target := Timer.FTarget;
    Timer.FTarget := nil;
    if Target <> nil then
      Target.OnTimer(Timer.FTag);
    Target := nil;
  end;
end;

procedure TRxScheduler.Stop;
begin
  FStopped := True;
end;

procedure TRxTimer.Dispose;
begin
  { the queue drops it in Pop }
  FTarget := nil;
end;

{ ---- TRxInner ---- }

constructor TRxInner.Create(AParent: TRxSink; AIndex: Integer);
begin
  inherited Create;
  FParent := AParent;
  FKeep := AParent;
  FIndex := AIndex;
end;

procedure TRxInner.SetUp(const D: IRxDisposable);
begin
  { the source ended while it was being subscribed to, so there is nothing to
    keep }
  if FParent = nil then
    D.Dispose
  else
    FUp := D;
end;

procedure TRxInner.OnNext(const V: TRxValue);
var
  Keep: IRxTimed;
begin
  { the call may end the stream; without this reference the sink could be
    freed in the middle of it }
  Keep := FKeep;
  if FParent <> nil then
    FParent.InnerNext(FIndex, V);
  Keep := nil;
end;

procedure TRxInner.OnError(const E: TRxFailure);
var
  Keep: IRxTimed;
  Me: IRxDisposable;
  P: TRxSink;
begin
  { an ended one says nothing more }
  P := FParent;
  if P = nil then
    Exit;
  Keep := FKeep;
  Me := Self;
  { first let go, then pass it on: nothing can come from this source
    afterwards }
  Dispose;
  P.InnerError(FIndex, E);
  Me := nil;
  Keep := nil;
end;

procedure TRxInner.OnCompleted;
var
  Keep: IRxTimed;
  Me: IRxDisposable;
  P: TRxSink;
begin
  P := FParent;
  if P = nil then
    Exit;
  Keep := FKeep;
  Me := Self;
  Dispose;
  P.InnerCompleted(FIndex);
  Me := nil;
  Keep := nil;
end;

procedure TRxInner.Dispose;
var
  Up: IRxDisposable;
  Keep: IRxTimed;
begin
  { FUp may be the only thing that holds the source, and that this }
  Keep := FKeep;
  Up := FUp;
  FParent := nil;
  FKeep := nil;
  FUp := nil;
  if Up <> nil then
    Up.Dispose;
  Keep := nil;
end;

{ ---- TRxSink ---- }

constructor TRxSink.Create(const AOp: TRxOp; const ADown: IRxObserver;
  ASched: TRxScheduler);
begin
  inherited Create;
  Op := AOp;
  Down := ADown;
  Sched := ASched;
end;

procedure TRxSink.Start;
begin
  { one source, as most operators have it }
  Listen(Op.Sources[0], 0);
end;

procedure TRxSink.InnerNext(Index: Integer; const V: TRxValue);
begin
  { other indexes belong to the operators that have more than one source }
  if Index = 0 then
    Next(V);
end;

procedure TRxSink.InnerError(Index: Integer; const E: TRxFailure);
begin
  if Index >= 0 then
    Fail(E);
end;

procedure TRxSink.InnerCompleted(Index: Integer);
begin
  if Index = 0 then
    Finish;
end;

procedure TRxSink.OnTimer(Tag: Int64);
begin
  raise ERxError.CreateFmt('%s has no appointment %d', [ClassName, Tag]);
end;

procedure TRxSink.SetPart(Index: Integer; const D: IRxDisposable);
var
  Old: IRxDisposable;
begin
  { the stream has ended: what comes too late is given back at once }
  if not Active then
  begin
    if D <> nil then
      D.Dispose;
    Exit;
  end;
  if Index >= Length(Parts) then
    SetLength(Parts, Index + 1);
  { the new one is in place before the old one goes, because its Dispose can
    lead back here }
  Old := Parts[Index];
  Parts[Index] := D;
  if Old <> nil then
    Old.Dispose;
end;

procedure TRxSink.Listen(const Source: IRxObservable; Index: Integer);
var
  Inner: TRxInner;
  Observer: IRxObserver;
begin
  if not Active then
    Exit;
  Inner := TRxInner.Create(Self, Index);
  Observer := Inner;
  { before the subscription, because a source may speak at once and end the
    stream }
  SetPart(Index, Inner);
  Inner.SetUp(Source.SubscribeTo(Observer, Sched));
end;

procedure TRxSink.Appoint(Delay: Double; Tag: Int64; Index: Integer);
begin
  if Active then
    SetPart(Index, Sched.Schedule(Delay, Self, Tag));
end;

function TRxSink.Active: Boolean;
{ Down is nil from the end on }
begin
  Result := Down <> nil;
end;

procedure TRxSink.Dispose;
var
  Old: array of IRxDisposable;
  Keep: IRxTimed;
  I: Integer;
begin
  { the parts may hold the last references to this object }
  Keep := Self;
  { emptied first, so that a second call finds nothing to do }
  Old := Parts;
  Parts := nil;
  Down := nil;
  for I := 0 to High(Old) do
    if Old[I] <> nil then
      Old[I].Dispose;
  Old := nil;
  Keep := nil;
end;

procedure TRxSink.Next(const V: TRxValue);
var
  D: IRxObserver;
begin
  { a reference of its own, because OnNext can end this stream }
  D := Down;
  if D <> nil then
    D.OnNext(V);
end;

procedure TRxSink.Fail(const E: TRxFailure);
var
  D: IRxObserver;
begin
  D := Down;
  if D = nil then
    Exit;
  { everything is let go before the listener hears of it, so nothing can
    follow the error }
  Dispose;
  D.OnError(E);
end;

procedure TRxSink.FailWith(E: Exception);
begin
  Fail(RxFailure(E.Message, E.ClassName));
end;

procedure TRxSink.Finish;
var
  D: IRxObserver;
begin
  D := Down;
  if D = nil then
    Exit;
  Dispose;
  D.OnCompleted;
end;

function TRxSink.Mapped(F: TRxMapper; const V: TRxValue; out R: TRxValue):
  Boolean;
begin
  Result := True;
  if F = nil then
    { no mapper: the value itself }
    R := V
  else
    try
      R := F(V);
    except
      on E: Exception do
      begin
        FailWith(E);
        Result := False;
      end;
    end;
end;

function TRxSink.Tested(F: TRxPredicate; const V: TRxValue;
  out R: Boolean): Boolean;
begin
  Result := True;
  { no predicate: every value passes }
  R := True;
  if F <> nil then
    try
      R := F(V);
    except
      on E: Exception do
      begin
        FailWith(E);
        Result := False;
      end;
    end;
end;

function TRxSink.Added(F: TRxAccumulator; const A, B: TRxValue;
  out R: TRxValue): Boolean;
begin
  Result := True;
  try
    R := F(A, B);
  except
    on E: Exception do
    begin
      FailWith(E);
      Result := False;
    end;
  end;
end;

function TRxSink.Projected(const V: TRxValue; out R: IRxObservable):
  Boolean;
begin
  Result := True;
  try
    R := Op.Projector(V);
  except
    on E: Exception do
    begin
      FailWith(E);
      Result := False;
    end;
  end;
end;

function TRxSink.Combined(const V: TRxValueArray; out R: TRxValue): Boolean;
begin
  Result := True;
  if Op.Combiner = nil then
    { without a function the values become a tuple }
    R := PyArgs.PyTuple(V)
  else
    try
      R := Op.Combiner(V);
    except
      on E: Exception do
      begin
        FailWith(E);
        Result := False;
      end;
    end;
end;

{ ---- sources ---- }

type
  TArraySink = class(TRxSink)
  protected
    procedure Start; override;
    procedure OnTimer(Tag: Int64); override;
  end;

  TRangeSink = class(TRxSink)
  protected
    procedure Start; override;
    procedure OnTimer(Tag: Int64); override;
  end;

  TNeverSink = class(TRxSink)
  protected
    procedure Start; override;
  end;

  TThrowSink = class(TRxSink)
  protected
    procedure Start; override;
    procedure OnTimer(Tag: Int64); override;
  end;

  TTimerSink = class(TRxSink)
  protected
    procedure Start; override;
    procedure OnTimer(Tag: Int64); override;
  end;

  TTimelineSink = class(TRxSink)
  protected
    procedure Start; override;
    procedure OnTimer(Tag: Int64); override;
  end;

  TCreateSink = class(TRxSink)
  protected
    procedure Start; override;
  end;

  TDeferSink = class(TRxSink)
  protected
    procedure Start; override;
  end;

procedure TArraySink.Start;
begin
  { not at once but in the next turn of the scheduler, so that the whole chain
    is subscribed first }
  Appoint(0, 0, 0);
end;

procedure TArraySink.OnTimer(Tag: Int64);
var
  I: Integer;
begin
  { all in one turn; an ended stream drops what is left of them }
  for I := Tag to High(Op.Values) do
    Next(Op.Values[I]);
  Finish;
end;

procedure TRangeSink.Start;
begin
  { the tag carries the next number }
  Appoint(0, Op.Count, 0);
end;

procedure TRangeSink.OnTimer(Tag: Int64);
begin
  { the end itself does not belong to the range, in either direction }
  if ((Op.Skip > 0) and (Tag >= Op.Stop)) or
    ((Op.Skip < 0) and (Tag <= Op.Stop)) then
  begin
    Finish;
    Exit;
  end;
  Next(PyArgs.TPickleValue(Tag));
  { one number in each turn, so that other streams get theirs in between }
  Appoint(0, Tag + Op.Skip, 0);
end;

procedure TNeverSink.Start;
{ never says anything, not even the end }
begin
end;

procedure TThrowSink.Start;
begin
  Appoint(0, 0, 0);
end;

procedure TThrowSink.OnTimer(Tag: Int64);
begin
  if Tag = 0 then
    Fail(Op.Failure);
end;

procedure TTimerSink.Start;
begin
  Appoint(Op.Time, 0, 0);
end;

procedure TTimerSink.OnTimer(Tag: Int64);
begin
  Next(PyArgs.TPickleValue(Tag));
  { Flag: an interval, whose tag counts up }
  if Op.Flag then
    Appoint(Op.Time, Tag + 1, 0)
  else
    Finish;
end;

procedure TTimelineSink.Start;
var
  I: Integer;
begin
  { each time has a place of its own in Parts, or it would take back the one
    before }
  for I := 0 to High(Op.Times) do
    Appoint(Op.Times[I], I, I);
  { one more for the end }
  Appoint(Op.Time, Length(Op.Times), Length(Op.Times));
end;

procedure TTimelineSink.OnTimer(Tag: Int64);
begin
  if Tag < Length(Op.Values) then
    Next(Op.Values[Tag])
  { an end with a message is an error }
  else if Op.Failure.Message <> '' then
    Fail(Op.Failure)
  else
    Finish;
end;

procedure TCreateSink.Start;
var
  Inner: TRxInner;
  Observer: IRxObserver;
begin
  { the observer that the routine gets; it stops passing things on when the
    stream has ended }
  Inner := TRxInner.Create(Self, 0);
  Observer := Inner;
  SetPart(0, Inner);
  try
    Op.Maker(Observer);
  except
    on E: Exception do
      FailWith(E);
  end;
end;

procedure TDeferSink.Start;
var
  Source: IRxObservable;
begin
  { the source is only made now, for this subscriber }
  try
    Source := Op.Factory();
  except
    on E: Exception do
    begin
      FailWith(E);
      Exit;
    end;
  end;
  Listen(Source, 0);
end;

{ ---- operators on one source ---- }

type
  TMapSink = class(TRxSink)
  protected
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
  end;

  TFilterSink = class(TRxSink)
  protected
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
  end;

  TTapSink = class(TRxSink)
  protected
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
  end;

  TFinallySink = class(TRxSink)
  public
    procedure Dispose; override;
  end;

  TScanSink = class(TRxSink)
  private
    FSum: TRxValue;
  protected
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
  end;

  TPairSink = class(TRxSink)
  private
    FLast: TRxValue;
  protected
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
  end;

  { lists under way, the oldest first }
  TBufferSink = class(TRxSink)
  private
    FOpen: array of TRxValueArray;
    FSeen: Int64;
    procedure Shut;
  protected
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
    procedure InnerCompleted(Index: Integer); override;
  end;

  TBufferTimeSink = class(TRxSink)
  private
    FList: TRxValueArray;
  protected
    procedure Start; override;
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
    procedure InnerCompleted(Index: Integer); override;
    procedure OnTimer(Tag: Int64); override;
  end;

  TTakeSink = class(TRxSink)
  protected
    procedure Start; override;
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
  end;

  TTakeLastSink = class(TRxSink)
  private
    FList: TRxValueArray;
  protected
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
    procedure InnerCompleted(Index: Integer); override;
  end;

  TTakeWhileSink = class(TRxSink)
  protected
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
  end;

  TTakeUntilSink = class(TRxSink)
  protected
    procedure Start; override;
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
  end;

  TSkipSink = class(TRxSink)
  protected
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
  end;

  { Flag: only the key before counts }
  TDistinctSink = class(TRxSink)
  private
    FKeys: TRxValueArray;
  protected
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
  end;

  { the first value, a default or an error }
  TFirstSink = class(TRxSink)
  protected
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
    procedure InnerCompleted(Index: Integer); override;
  end;

  TDefaultSink = class(TRxSink)
  private
    FFound: Boolean;
  protected
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
    procedure InnerCompleted(Index: Integer); override;
  end;

  { one value at the end; Flag: only values that equal the first of
    Values }
  TFoldSink = class(TRxSink)
  private
    FSeen: Int64;
    FSum: TRxValue;
    FList: TRxValueArray;
  protected
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
    procedure InnerCompleted(Index: Integer); override;
  end;

procedure TMapSink.InnerNext(Index: Integer; const V: TRxValue);
var
  R: TRxValue;
begin
  if (Index = 0) and Mapped(Op.Mapper, V, R) then
    Next(R);
end;

procedure TFilterSink.InnerNext(Index: Integer; const V: TRxValue);
var
  R: Boolean;
begin
  if (Index = 0) and Tested(Op.Predicate, V, R) and R then
    Next(V);
end;

procedure TTapSink.InnerNext(Index: Integer; const V: TRxValue);
begin
  try
    Op.Action(V);
  except
    on E: Exception do
      FailWith(E);
  end;
  inherited InnerNext(Index, V);
end;

procedure TFinallySink.Dispose;
var
  F: TRxDoneAction;
begin
  { the stream has ended before F is called }
  inherited Dispose;
  F := Op.Done;
  { only once, although Dispose may come again }
  Op.Done := nil;
  if F <> nil then
    F();
end;

procedure TScanSink.InnerNext(Index: Integer; const V: TRxValue);
var
  R: TRxValue;
begin
  { no start was given and none has been seen }
  if not Op.Flag and not Op.HasValue then
  begin
    { the first value is the start }
    Op.HasValue := True;
    FSum := V;
  end
  else
  begin
    { Flag: there is a start, which is used for the first value and then
      forgotten }
    if Op.Flag then
    begin
      FSum := Op.Values[0];
      Op.Flag := False;
      Op.HasValue := True;
    end;
    if not Added(Op.Accumulator, FSum, V, R) then
      Exit;
    FSum := R;
  end;
  inherited InnerNext(Index, FSum);
end;

procedure TPairSink.InnerNext(Index: Integer; const V: TRxValue);
var
  Pair: TRxValue;
begin
  if Op.HasValue then
  begin
    { the first value alone makes no pair }
    Pair := PyArgs.PyTuple([FLast, V]);
    FLast := V;
    inherited InnerNext(Index, Pair);
  end
  else
  begin
    Op.HasValue := True;
    FLast := V;
  end;
end;

procedure TBufferSink.Shut;
var
  List: TRxValueArray;
begin
  List := FOpen[0];
  Delete(FOpen, 0, 1);
  { a list that began after the last value is empty and says nothing }
  if List <> nil then
    Next(PyArgs.PyList(List));
end;

procedure TBufferSink.InnerNext(Index: Integer; const V: TRxValue);
var
  I: Integer;
begin
  { every Skip values a new list begins; lists overlap if Skip is less than
    Count }
  if (Index = 0) and (FSeen mod Op.Skip = 0) then
    SetLength(FOpen, Length(FOpen) + 1);
  Inc(FSeen);
  for I := 0 to High(FOpen) do
    Insert(V, FOpen[I], Length(FOpen[I]));
  { the oldest list is full }
  if (FSeen >= Op.Count) and ((FSeen - Op.Count) mod Op.Skip = 0) then
    Shut;
end;

procedure TBufferSink.InnerCompleted(Index: Integer);
begin
  { what is left is passed on too, even if the lists are not full }
  while Active and (FOpen <> nil) do
    Shut;
  inherited InnerCompleted(Index);
end;

procedure TBufferTimeSink.Start;
begin
  { place 1, because the source has place 0 }
  Appoint(Op.Time, 0, 1);
  inherited Start;
end;

procedure TBufferTimeSink.InnerNext(Index: Integer; const V: TRxValue);
begin
  if Index = 0 then
    Insert(V, FList, Length(FList));
end;

procedure TBufferTimeSink.InnerCompleted(Index: Integer);
begin
  { what came since the last list, even if it is nothing }
  Next(PyArgs.PyList(FList));
  inherited InnerCompleted(Index);
end;

procedure TBufferTimeSink.OnTimer(Tag: Int64);
var
  List: TRxValueArray;
begin
  { the next appointment first, so that the time does not drift with the work
    below }
  Appoint(Op.Time, Tag + 1, 1);
  List := FList;
  FList := nil;
  Next(PyArgs.PyList(List));
end;

procedure TTakeSink.Start;
begin
  { nothing is wanted, so the source is not even asked }
  if Op.Count = 0 then
    Finish
  else
    inherited Start;
end;

procedure TTakeSink.InnerNext(Index: Integer; const V: TRxValue);
begin
  if Op.Count > 0 then
  begin
    { counted before the value goes on, because that may lead back here }
    Dec(Op.Count);
    inherited InnerNext(Index, V);
    { no need to wait for a further value }
    if Op.Count = 0 then
      Finish;
  end;
end;

procedure TTakeLastSink.InnerNext(Index: Integer; const V: TRxValue);
begin
  if Index = 0 then
    Insert(V, FList, Length(FList));
  { only the last ones are kept }
  if Length(FList) > Op.Count then
    Delete(FList, 0, 1);
end;

procedure TTakeLastSink.InnerCompleted(Index: Integer);
var
  I: Integer;
begin
  for I := 0 to High(FList) do
    Next(FList[I]);
  inherited InnerCompleted(Index);
end;

procedure TTakeWhileSink.InnerNext(Index: Integer; const V: TRxValue);
var
  R: Boolean;
begin
  if not Tested(Op.Predicate, V, R) then
    Exit;
  { Flag: the value that fails is still passed on }
  if R or Op.Flag then
    inherited InnerNext(Index, V);
  if not R then
    Finish;
end;

procedure TTakeUntilSink.Start;
begin
  Listen(Op.Sources[0], 0);
  { the source comes first, so that its values are not lost }
  Listen(Op.Sources[1], 1);
end;

procedure TTakeUntilSink.InnerNext(Index: Integer; const V: TRxValue);
begin
  { any value of the other one ends it; that it ends without one has no effect
    }
  if Index = 1 then
    Finish
  else
    inherited InnerNext(Index, V);
end;

procedure TSkipSink.InnerNext(Index: Integer; const V: TRxValue);
var
  R: Boolean;
begin
  if Op.Count > 0 then
  begin
    Dec(Op.Count);
    Exit;
  end;
  if Op.Predicate <> nil then
  begin
    { as long as the test holds, the values are dropped }
    if not Tested(Op.Predicate, V, R) or R then
      Exit;
    { it is not asked again }
    Op.Predicate := nil;
  end;
  inherited InnerNext(Index, V);
end;

procedure TDistinctSink.InnerNext(Index: Integer; const V: TRxValue);
var
  Key: TRxValue;
  I: Integer;
begin
  if not Mapped(Op.Mapper, V, Key) then
    Exit;
  for I := 0 to High(FKeys) do
    { one after the other, since a value has no order or hash that all kinds
      share }
    if PyArgs.PyIsEqual(FKeys[I], Key) then
      Exit;
  { only the last key is kept, so the same key may come again later }
  if Op.Flag then
    FKeys := nil;
  Insert(Key, FKeys, Length(FKeys));
  inherited InnerNext(Index, V);
end;

procedure TFirstSink.InnerNext(Index: Integer; const V: TRxValue);
var
  R: Boolean;
begin
  { a value that does not pass is no answer yet }
  if not Tested(Op.Predicate, V, R) or not R then
    Exit;
  inherited InnerNext(Index, V);
  Finish;
end;

procedure TFirstSink.InnerCompleted(Index: Integer);
begin
  { a default takes the place of the missing value }
  if Op.HasValue then
  begin
    Next(Op.Values[Index]);
    Finish;
  end
  else
    { the error that reactivex raises }
    Fail(RxFailure(NO_ELEMENTS, NO_ELEMENTS_KIND));
end;

procedure TDefaultSink.InnerNext(Index: Integer; const V: TRxValue);
begin
  FFound := True;
  inherited InnerNext(Index, V);
end;

procedure TDefaultSink.InnerCompleted(Index: Integer);
begin
  { nothing came at all }
  if not FFound then
    Next(Op.Values[Index]);
  Finish;
end;

{ ints stay ints }
function SumOf(const A, B: TRxValue): TRxValue;
begin
  { True and False count as 1 and 0 }
  if (A.Kind in [pkInt, pkBool]) and (B.Kind in [pkInt, pkBool]) then
    if (A.Kind = pkInt) and (B.Kind = pkInt) then
    begin
      Result := A;
      { without a limit, as in Python }
      Result.IntValue := BigNum.BigAdd(A.IntValue, B.IntValue);
    end
    else
      Result := PyArgs.PyAsInt(A) + PyArgs.PyAsInt(B)
  else
    { anything else as a real number; what is no number raises here }
    Result := PyArgs.PyAsFloat(A) + PyArgs.PyAsFloat(B);
end;

{ < for numbers and for texts }
function IsLess(const A, B: TRxValue): Boolean;
begin
  if (A.Kind = pkStr) and (B.Kind = pkStr) then
    Result := CompareStr(A.StringValue, B.StringValue) < 0
  else if (A.Kind = pkInt) and (B.Kind = pkInt) then
    Result := BigNum.BigCompare(A.IntValue, B.IntValue) < 0
  else
    Result := PyArgs.PyAsFloat(A) < PyArgs.PyAsFloat(B);
end;

procedure TFoldSink.InnerNext(Index: Integer; const V: TRxValue);
var
  R: Boolean;
  Sum: TRxValue;
begin
  if (Index <> 0) or not Tested(Op.Predicate, V, R) then
    Exit;
  { Flag: for Contains, which compares with a given value }
  if Op.Flag then
    R := PyArgs.PyIsEqual(V, Op.Values[0]);
  { a value that fails the test does not count, but for all it is the answer }
  if not R and (Op.Fold <> fkAll) then
    Exit;
  Inc(FSeen);
  try
    case Op.Fold of
      fkReduce:
        begin
          { a start counts as the value before the first }
          if (FSeen = 1) and Op.HasValue then
            FSum := Op.Values[0];
          if (FSeen = 1) and not Op.HasValue then
            FSum := V
          else if Added(Op.Accumulator, FSum, V, Sum) then
            FSum := Sum;
        end;
      fkCount: ;
      fkSum, fkAverage:
        begin
          if FSeen = 1 then
            { Python adds to an int 0 }
            FSum := PyArgs.TPickleValue(Int64(0));
          FSum := SumOf(FSum, V);
        end;
      fkMin: if (FSeen = 1) or IsLess(V, FSum) then
               { of equal ones the first stays }
               FSum := V;
      fkMax: if (FSeen = 1) or IsLess(FSum, V) then
               FSum := V;
      fkList: Insert(V, FList, Length(FList));
      fkLast: FSum := V;
      fkAll:
        { one that fails decides it; the rest is not needed }
        if not R then
        begin
          Next(PyArgs.TPickleValue(False));
          Finish;
        end;
      fkSome:
        begin
          Next(PyArgs.TPickleValue(True));
          Finish;
        end;
    end;
  except
    { an exception of a comparison or a sum, as for a text among numbers }
    on E: Exception do
      FailWith(E);
  end;
end;

procedure TFoldSink.InnerCompleted(Index: Integer);
begin
  case Op.Fold of
    { the values that passed the test }
    fkCount: FSum := PyArgs.TPickleValue(FSeen);
    fkSum: if FSeen = 0 then
             FSum := PyArgs.TPickleValue(Int64(0));
    fkAverage:
      if FSeen = 0 then
      begin
        { there is no average of nothing }
        Fail(RxFailure(NO_ELEMENTS, NO_ELEMENTS_KIND));
        Exit;
      end
      else
        FSum := PyArgs.TPickleValue(PyArgs.PyAsFloat(FSum) / FSeen);
    fkList: FSum := PyArgs.PyList(FList);
    { none has failed, or none came }
    fkAll: FSum := PyArgs.TPickleValue(True);
    fkSome: FSum := PyArgs.TPickleValue(False);
  { reduce, min, max and last need at least one value or a start }
  else
    if (FSeen = 0) and Op.HasValue then
      FSum := Op.Values[0]
    else if FSeen = 0 then
    begin
      Fail(RxFailure(NO_ELEMENTS, NO_ELEMENTS_KIND));
      Exit;
    end;
  end;
  Next(FSum);
  inherited InnerCompleted(Index);
end;

{ ---- operators on several sources ---- }

type
  TMergeSink = class(TRxSink)
  private
    FLeft: Integer;
  protected
    procedure Start; override;
    procedure OnTimer(Tag: Int64); override;
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
    procedure InnerCompleted(Index: Integer); override;
  end;

  { one after the other; Flag: goes on after an error and not after the
    end. With HasValue the first source is meant Count times. }
  TSequenceSink = class(TRxSink)
  private
    FAt: Int64;
    FFailed: Boolean;
    FLast: TRxFailure;
  protected
    procedure Start; override;
    procedure OnTimer(Tag: Int64); override;
    procedure InnerError(Index: Integer; const E: TRxFailure); override;
    procedure InnerCompleted(Index: Integer); override;
  end;

  THandlerSink = class(TRxSink)
  protected
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
    procedure InnerError(Index: Integer; const E: TRxFailure); override;
    procedure InnerCompleted(Index: Integer); override;
  end;

  TZipSink = class(TRxSink)
  private
    FQueues: array of TRxValueArray;
    FDone: array of Boolean;
  protected
    procedure Start; override;
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
    procedure InnerCompleted(Index: Integer); override;
  end;

  { Flag: only the first source makes values (with_latest_from) }
  TLatestSink = class(TRxSink)
  private
    FValues: TRxValueArray;
    FHas, FDone: array of Boolean;
    function AllOf(const A: array of Boolean; Except_: Integer = -1):
      Boolean;
  protected
    procedure Start; override;
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
    procedure InnerCompleted(Index: Integer); override;
  end;

  TFlatMapSink = class(TRxSink)
  private
    FActive, FUsed: Integer;
    FEnded: Boolean;
    FWaiting: array of IRxObservable;
    { indexes of sources that have ended }
    FFree: array of Integer;
    procedure Enter(const Source: IRxObservable);
  protected
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
    procedure InnerCompleted(Index: Integer); override;
  end;

  TSwitchSink = class(TRxSink)
  private
    FHasLatest, FEnded: Boolean;
  protected
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
    procedure InnerCompleted(Index: Integer); override;
  end;

  TGroupSink = class(TRxSink)
  private
    FKeys: TRxValueArray;
    FGroups: array of IRxSubject;
    FActive: Integer;
    FEnded: Boolean;
  protected
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
    procedure InnerError(Index: Integer; const E: TRxFailure); override;
    procedure InnerCompleted(Index: Integer); override;
  end;

procedure TMergeSink.Start;
begin
  { in the next turn, and in a place behind those of the sources }
  Appoint(0, 0, Length(Op.Sources));
end;

procedure TMergeSink.OnTimer(Tag: Int64);
var
  I: Integer;
begin
  { how many are still running }
  FLeft := Length(Op.Sources);
  if FLeft = 0 then
    Finish;
  for I := Tag to High(Op.Sources) do
    Listen(Op.Sources[I], I);
end;

procedure TMergeSink.InnerNext(Index: Integer; const V: TRxValue);
begin
  { the values of all go on as they come }
  if Index >= 0 then
    Next(V);
end;

procedure TMergeSink.InnerCompleted(Index: Integer);
begin
  if Index >= 0 then
    Dec(FLeft);
  { the last one that ends, ends the whole }
  if FLeft = 0 then
    Finish;
end;

procedure TSequenceSink.Start;
begin
  { the next source is always subscribed to in a new turn; this keeps the
    stack flat however often it repeats }
  Appoint(0, 0, 1);
end;

procedure TSequenceSink.OnTimer(Tag: Int64);
var
  Source: IRxObservable;
begin
  if Op.HasValue then
  begin
    Source := Op.Sources[0];
    { so many times were asked for; a negative number means without end }
    if (Op.Count >= 0) and (FAt >= Op.Count) then
      Source := nil;
  end
  else if FAt < Length(Op.Sources) then
    Source := Op.Sources[FAt]
  else
    Source := nil;
  Inc(FAt);
  { the tag is always 0: every source takes the place of the one before }
  if Source <> nil then
    Listen(Source, Tag)
  { all sources have failed: the last error is the one that is told }
  else if FFailed then
    Fail(FLast)
  else
    Finish;
end;

procedure TSequenceSink.InnerError(Index: Integer; const E: TRxFailure);
begin
  { for Catch and Retry an error is the reason to go on }
  if Op.Flag then
  begin
    FFailed := True;
    FLast := E;
    Appoint(0, 0, 1);
  end
  else
    inherited InnerError(Index, E);
end;

procedure TSequenceSink.InnerCompleted(Index: Integer);
begin
  { for them the first source that ends well ends it all }
  if Op.Flag then
    inherited InnerCompleted(Index)
  else
    Appoint(0, 0, 1);
end;

procedure THandlerSink.InnerNext(Index: Integer; const V: TRxValue);
begin
  if Index >= 0 then
    Next(V);
end;

procedure THandlerSink.InnerError(Index: Integer; const E: TRxFailure);
var
  Source: IRxObservable;
begin
  { the second source failed too, and nobody handles that }
  if Index > 0 then
  begin
    inherited InnerError(Index, E);
    Exit;
  end;
  try
    Source := Op.Handler(E);
  except
    on E2: Exception do
    begin
      FailWith(E2);
      Exit;
    end;
  end;
  { it goes on with what the handler made }
  Listen(Source, 1);
end;

procedure THandlerSink.InnerCompleted(Index: Integer);
begin
  if Index >= 0 then
    Finish;
end;

procedure TZipSink.Start;
var
  I: Integer;
begin
  SetLength(FQueues, Length(Op.Sources));
  SetLength(FDone, Length(Op.Sources));
  for I := 0 to High(Op.Sources) do
    Listen(Op.Sources[I], I);
end;

procedure TZipSink.InnerNext(Index: Integer; const V: TRxValue);
var
  Values: TRxValueArray;
  R: TRxValue;
  I: Integer;
begin
  Insert(V, FQueues[Index], Length(FQueues[Index]));
  { a tuple needs a value of each }
  for I := 0 to High(FQueues) do
    if FQueues[I] = nil then
      Exit;
  Values := nil;
  SetLength(Values, Length(FQueues));
  for I := 0 to High(FQueues) do
  begin
    Values[I] := FQueues[I][0];
    Delete(FQueues[I], 0, 1);
  end;
  if not Combined(Values, R) then
    Exit;
  Next(R);
  { a source that ended and has nothing waiting can complete no further tuple
    }
  for I := 0 to High(FQueues) do
    if FDone[I] and (FQueues[I] = nil) then
      Finish;
end;

procedure TZipSink.InnerCompleted(Index: Integer);
begin
  FDone[Index] := True;
  { what is still waiting can make tuples with the others }
  if FQueues[Index] = nil then
    Finish;
end;

function TLatestSink.AllOf(const A: array of Boolean; Except_: Integer):
  Boolean;
var
  I: Integer;
begin
  for I := 0 to High(A) do
    if not A[I] and (I <> Except_) then
      Exit(False);
  Result := True;
end;

procedure TLatestSink.Start;
var
  I: Integer;
begin
  SetLength(FValues, Length(Op.Sources));
  SetLength(FHas, Length(Op.Sources));
  SetLength(FDone, Length(Op.Sources));
  { with_latest_from subscribes to its own source last }
  if Op.Flag then
  begin
    for I := 1 to High(Op.Sources) do
      Listen(Op.Sources[I], I);
    Listen(Op.Sources[0], 0);
  end
  else
    for I := 0 to High(Op.Sources) do
      Listen(Op.Sources[I], I);
end;

procedure TLatestSink.InnerNext(Index: Integer; const V: TRxValue);
var
  R: TRxValue;
begin
  FValues[Index] := V;
  FHas[Index] := True;
  { with_latest_from only remembers the other sources }
  if Op.Flag and (Index > 0) then
    Exit;
  { nothing before each source has said something }
  if AllOf(FHas) then
  begin
    { a copy: the caller may keep it }
    if Combined(Copy(FValues), R) then
      Next(R);
  end
  { the rest have ended and one of them never said anything, so nothing can
    come any more }
  else if not Op.Flag and AllOf(FDone, Index) then
    Finish;
end;

procedure TLatestSink.InnerCompleted(Index: Integer);
begin
  FDone[Index] := True;
  if Op.Flag then
  begin
    { only its own source ends it }
    if Index = 0 then
      Finish;
  end
  else if AllOf(FDone) then
    Finish;
end;

procedure TFlatMapSink.Enter(const Source: IRxObservable);
var
  Index: Integer;
begin
  { places are used again, so that Parts does not grow with each source }
  if FFree <> nil then
  begin
    Index := FFree[High(FFree)];
    SetLength(FFree, High(FFree));
  end
  else
  begin
    { 0 is the source of all }
    Inc(FUsed);
    Index := FUsed;
  end;
  Listen(Source, Index);
end;

procedure TFlatMapSink.InnerNext(Index: Integer; const V: TRxValue);
var
  Source: IRxObservable;
begin
  if Index > 0 then
    Next(V)
  else if Projected(V, Source) then
    { too many at a time: this one waits }
    if (Op.Count > 0) and (FActive >= Op.Count) then
      Insert(Source, FWaiting, Length(FWaiting))
    else
    begin
      Inc(FActive);
      Enter(Source);
    end;
end;

procedure TFlatMapSink.InnerCompleted(Index: Integer);
var
  Source: IRxObservable;
begin
  if Index = 0 then
    FEnded := True
  else
  begin
    Insert(Index, FFree, Length(FFree));
    { one is over, so the oldest that waits can begin; the number of active
      ones stays the same }
    if FWaiting <> nil then
    begin
      Source := FWaiting[0];
      Delete(FWaiting, 0, 1);
      Enter(Source);
      Exit;
    end;
    Dec(FActive);
  end;
  { the source has ended and so have all that came from it }
  if FEnded and (FActive = 0) then
    Finish;
end;

procedure TSwitchSink.InnerNext(Index: Integer; const V: TRxValue);
var
  Source: IRxObservable;
begin
  if Index > 0 then
    Next(V)
  else if Projected(V, Source) then
  begin
    { place 1 is taken from now on }
    FHasLatest := True;
    { takes the place of the one before, which ends }
    SetPart(1, nil);
    Listen(Source, 1);
  end;
end;

procedure TSwitchSink.InnerCompleted(Index: Integer);
begin
  if Index = 0 then
    FEnded := True
  else
    FHasLatest := False;
  { the last one may go on after the source has ended }
  if FEnded and not FHasLatest then
    Finish;
end;

procedure TGroupSink.InnerNext(Index: Integer; const V: TRxValue);
var
  Key, Element: TRxValue;
  Source: IRxObservable;
  I: Integer;
begin
  { a value of what Project made of a group }
  if Index > 0 then
  begin
    Next(V);
    Exit;
  end;
  if not Mapped(Op.Mapper, V, Key) then
    Exit;
  { compared one after the other, for keys of any kind }
  I := High(FKeys);
  while (I >= 0) and not PyArgs.PyIsEqual(FKeys[I], Key) do
    Dec(I);
  { a key that is new: a group of its own }
  if I < 0 then
  begin
    { one place for the key, the group and its number }
    I := Length(FKeys);
    Insert(Key, FKeys, I);
    Insert(RxSubject, FGroups, I);
    try
      Source := Op.GroupProjector(Key, FGroups[I]);
    except
      on E: Exception do
      begin
        FailWith(E);
        Exit;
      end;
    end;
    Inc(FActive);
    { before the first value goes in, so that the group does not miss it }
    Listen(Source, I + 1);
  end;
  { Project may have ended the stream }
  if Active and Mapped(Op.Element, V, Element) then
    FGroups[I].OnNext(Element);
end;

procedure TGroupSink.InnerError(Index: Integer; const E: TRxFailure);
var
  Groups: array of IRxSubject;
  I: Integer;
begin
  { a copy, because the stream can end in the loop and empty the list }
  Groups := FGroups;
  if Index = 0 then
    for I := 0 to High(Groups) do
      Groups[I].OnError(E);
  inherited InnerError(Index, E);
end;

procedure TGroupSink.InnerCompleted(Index: Integer);
var
  Groups: array of IRxSubject;
  I: Integer;
begin
  if Index = 0 then
  begin
    { the groups end, and what was made of them may still say something, such
      as a count }
    Groups := FGroups;
    for I := 0 to High(Groups) do
      Groups[I].OnCompleted;
    FEnded := True;
  end
  else
    Dec(FActive);
  if FEnded and (FActive = 0) then
    Finish;
end;

{ ---- operators with time ---- }

type
  { what came, with the time at which it goes on }
  TDelayed = record
    Due: Double;
    Last: Boolean;
    V: TRxValue;
  end;

  TDelaySink = class(TRxSink)
  private
    FQueue: array of TDelayed;
    procedure Put(const V: TRxValue; Last: Boolean);
  protected
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
    procedure InnerCompleted(Index: Integer); override;
    procedure OnTimer(Tag: Int64); override;
  end;

  TDebounceSink = class(TRxSink)
  private
    FHas: Boolean;
    FValue: TRxValue;
  protected
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
    procedure InnerCompleted(Index: Integer); override;
    procedure OnTimer(Tag: Int64); override;
  end;

  TThrottleSink = class(TRxSink)
  private
    FLast: Double;
  protected
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
  end;

  TSampleSink = class(TRxSink)
  private
    FHas, FEnded: Boolean;
    FValue: TRxValue;
  protected
    procedure Start; override;
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
    procedure InnerCompleted(Index: Integer); override;
    procedure OnTimer(Tag: Int64); override;
  end;

  TTimeoutSink = class(TRxSink)
  protected
    procedure Start; override;
    procedure InnerNext(Index: Integer; const V: TRxValue); override;
    procedure InnerCompleted(Index: Integer); override;
    procedure OnTimer(Tag: Int64); override;
  end;

procedure TDelaySink.Put(const V: TRxValue; Last: Boolean);
var
  D: TDelayed;
begin
  { the end of the source is delayed as well, so it stands in the queue like a
    value }
  D.Due := Sched.Now + Op.Time;
  D.Last := Last;
  D.V := V;
  Insert(D, FQueue, Length(FQueue));
  { one appointment is enough: OnTimer makes the next one }
  if Length(FQueue) = 1 then
    Appoint(Op.Time, 0, 1);
end;

procedure TDelaySink.InnerNext(Index: Integer; const V: TRxValue);
begin
  if Index = 0 then
    Put(V, False);
end;

procedure TDelaySink.InnerCompleted(Index: Integer);
begin
  if Index = 0 then
    { the value has no meaning here, only that it is the last }
    Put(PyArgs.PyNone, True);
end;

procedure TDelaySink.OnTimer(Tag: Int64);
var
  D: TDelayed;
begin
  while Active and (FQueue <> nil) do
  begin
    { the tag is 0, so this is the oldest }
    D := FQueue[Tag];
    { a real clock is not exact to the microsecond }
    if D.Due > Sched.Now + 1.5e-6 then
    begin
      Appoint(D.Due - Sched.Now, 0, 1);
      Exit;
    end;
    if D.Last then
      Finish
    else
      Next(D.V);
    { not after Finish, which has ended the stream }
    if Active then
      Delete(FQueue, 0, 1);
  end;
end;

procedure TDebounceSink.InnerNext(Index: Integer; const V: TRxValue);
begin
  FHas := True;
  FValue := V;
  { this takes the place of the old appointment, so the time begins again with
    each value }
  Appoint(Op.Time, Index, 1);
end;

procedure TDebounceSink.InnerCompleted(Index: Integer);
begin
  { the last value need not wait any longer }
  if FHas then
    Next(FValue);
  inherited InnerCompleted(Index);
end;

procedure TDebounceSink.OnTimer(Tag: Int64);
begin
  { the tag is 0: nothing waits now }
  FHas := Tag <> 0;
  Next(FValue);
end;

procedure TThrottleSink.InnerNext(Index: Integer; const V: TRxValue);
begin
  { Flag: there was a value before; the first always passes. The small number
    allows for rounding }
  if Op.Flag and (Sched.Now - FLast < Op.Time - 1e-9) then
    Exit;
  Op.Flag := True;
  FLast := Sched.Now;
  inherited InnerNext(Index, V);
end;

procedure TSampleSink.Start;
begin
  inherited Start;
  Appoint(Op.Time, 0, 1);
end;

procedure TSampleSink.InnerNext(Index: Integer; const V: TRxValue);
begin
  { only the latest is kept until the next time }
  FHas := Index = 0;
  FValue := V;
end;

procedure TSampleSink.InnerCompleted(Index: Integer);
begin
  { the end waits for the next time too, because a value may still have to go
    out }
  FEnded := Index = 0;
end;

procedure TSampleSink.OnTimer(Tag: Int64);
begin
  if FHas then
  begin
    FHas := False;
    Next(FValue);
  end;
  if FEnded then
    Finish
  else
    Appoint(Op.Time, Tag, 1);
end;

procedure TTimeoutSink.Start;
begin
  { the time counts from the subscription on }
  Appoint(Op.Time, 0, 1);
  inherited Start;
end;

procedure TTimeoutSink.InnerNext(Index: Integer; const V: TRxValue);
begin
  Next(V);
  if Index = 0 then
    { a new appointment in the place of the old one }
    Appoint(Op.Time, 0, 1);
end;

procedure TTimeoutSink.InnerCompleted(Index: Integer);
begin
  { place 1 is the timer and place 2 the other source }
  if Index in [0, 2] then
    Finish;
end;

procedure TTimeoutSink.OnTimer(Tag: Int64);
begin
  { the source is let go; what it says later is not heard }
  SetPart(Tag, nil);
  if Op.Sources[1] = nil then
    { reactivex subscribes to throw() here, which takes a turn }
    Listen(RxThrow('Timeout'), 2)
  else
    Listen(Op.Sources[1], 2);
end;

{ ---- TRxFinal ---- }

procedure TRxFinal.SetUp(const D: IRxDisposable);
begin
  if FStopped then
    D.Dispose
  else
    FUp := D;
end;

procedure TRxFinal.OnNext(const V: TRxValue);
begin
  { no routine was given for the values, or the end has come }
  if not FStopped and (FNext <> nil) then
    FNext(V);
end;

procedure TRxFinal.OnError(const E: TRxFailure);
var
  X: ERxError;
begin
  if FStopped then
    Exit;
  Dispose;
  if FError <> nil then
    FError(E)
  { nobody handles the error, so it goes to the caller of the scheduler's Run
    }
  else
  begin
    X := ERxError.Create(E.Message);
    X.Kind := E.Kind;
    raise X;
  end;
end;

procedure TRxFinal.OnCompleted;
begin
  if FStopped then
    Exit;
  Dispose;
  if FDone <> nil then
    FDone();
end;

procedure TRxFinal.Dispose;
var
  Up: IRxDisposable;
begin
  { set first, because Up can lead back here }
  FStopped := True;
  Up := FUp;
  FUp := nil;
  if Up <> nil then
    Up.Dispose;
end;

{ ---- TRxObservable ---- }

constructor TRxPipe.Create(AClass: TRxSinkClass; const AOp: TRxOp);
begin
  inherited Create;
  FClass := AClass;
  FOp := AOp;
end;

function TRxPipe.SubscribeTo(const Observer: IRxObserver;
  Scheduler: TRxScheduler): IRxDisposable;
var
  Sink: TRxSink;
begin
  { a sink for each subscriber, with a copy of what the operator was given }
  Sink := FClass.Create(FOp, Observer, Scheduler);
  { held before Start, which already hands out references to it }
  Result := Sink;
  Sink.Start;
end;

function NewPipe(AClass: TRxSinkClass; const Op: TRxOp): IRxObservable;
begin
  Result := TRxPipe.Create(AClass, Op);
end;

function OpOf(const Sources: array of IRxObservable): TRxOp;
var
  I: Integer;
begin
  { all routines nil, all numbers 0 }
  Result := Default(TRxOp);
  SetLength(Result.Sources, Length(Sources));
  for I := 0 to High(Sources) do
    Result.Sources[I] := Sources[I];
end;

function TRxObservable.SelfOp: TRxOp;
begin
  { with this observable as the only source }
  Result := OpOf([Self as IRxObservable]);
end;

function TRxObservable.Pipe(AClass: TRxSinkClass; const Op: TRxOp):
  IRxObservable;
begin
  Result := NewPipe(AClass, Op);
end;

function TRxObservable.Subscribe(Scheduler: TRxScheduler;
  OnNext: TRxAction; OnError: TRxErrorAction; OnCompleted: TRxDoneAction):
  IRxDisposable;
var
  Final: TRxFinal;
  Observer: IRxObserver;
begin
  Final := TRxFinal.Create;
  Observer := Final;
  Result := Final;
  { the routines have to be there before the subscription }
  Final.FNext := OnNext;
  Final.FError := OnError;
  Final.FDone := OnCompleted;
  Final.SetUp(SubscribeTo(Observer, Scheduler));
end;

procedure TRxObservable.Run(OnNext: TRxAction; OnError: TRxErrorAction;
  OnCompleted: TRxDoneAction; Seconds: Double);
var
  Scheduler: TRxScheduler;
  Link: IRxDisposable;
  Keep: IRxObservable;
begin
  { this may be the only reference to the chain }
  Keep := Self;
  Scheduler := TRxScheduler.Create;
  try
    Link := Subscribe(Scheduler, OnNext, OnError, OnCompleted);
    try
      Scheduler.Run(Seconds);
    finally
      { if the time was over before the stream was }
      Link.Dispose;
    end;
  finally
    Scheduler.Free;
  end;
  Keep := nil;
end;

function TRxObservable.ToArray: TRxValueArray;
var
  List: TRxValueArray;

  procedure Add(const V: TRxValue);
  begin
    Insert(V, List, Length(List));
  end;

begin
  List := nil;
  Run(@Add);
  Result := List;
end;

function TRxObservable.Map(F: TRxMapper): IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Mapper := F;
  Result := Pipe(TMapSink, Op);
end;

function TRxObservable.Filter(P: TRxPredicate): IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Predicate := P;
  Result := Pipe(TFilterSink, Op);
end;

function TRxObservable.Tap(F: TRxAction): IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Action := F;
  Result := Pipe(TTapSink, Op);
end;

function TRxObservable.Scan(F: TRxAccumulator): IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Accumulator := F;
  Result := Pipe(TScanSink, Op);
end;

function TRxObservable.Scan(F: TRxAccumulator; const Seed: TRxValue):
  IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Accumulator := F;
  Op.Flag := True;
  Op.Values := ArrayOf([Seed]);
  Result := Pipe(TScanSink, Op);
end;

function TRxObservable.Pairwise: IRxObservable;
begin
  Result := Pipe(TPairSink, SelfOp);
end;

function TRxObservable.BufferWithCount(Size, Every: Integer):
  IRxObservable;
var
  Op: TRxOp;
begin
  { without Every the lists follow each other }
  if Every = 0 then
    Every := Size;
  if (Size <= 0) or (Every <= 0) then
    raise EArgumentOutOfRangeException.Create('Argument out of range');
  Op := SelfOp;
  Op.Count := Size;
  Op.Skip := Every;
  Result := Pipe(TBufferSink, Op);
end;

function TRxObservable.BufferWithTime(Seconds: Double): IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Time := Seconds;
  Result := Pipe(TBufferTimeSink, Op);
end;

function TRxObservable.Take(N: Integer): IRxObservable;
var
  Op: TRxOp;
begin
  if N < 0 then
    raise EArgumentOutOfRangeException.Create('Argument out of range');
  Op := SelfOp;
  Op.Count := N;
  Result := Pipe(TTakeSink, Op);
end;

function TRxObservable.TakeLast(N: Integer): IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Count := N;
  Result := Pipe(TTakeLastSink, Op);
end;

function TRxObservable.TakeWhile(P: TRxPredicate; Inclusive: Boolean):
  IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Predicate := P;
  { whether the value that ends it is passed on }
  Op.Flag := Inclusive;
  Result := Pipe(TTakeWhileSink, Op);
end;

function TRxObservable.TakeUntil(const Other: IRxObservable):
  IRxObservable;
begin
  Result := Pipe(TTakeUntilSink, OpOf([Self as IRxObservable, Other]));
end;

function TRxObservable.Skip(N: Integer): IRxObservable;
var
  Op: TRxOp;
begin
  if N < 0 then
    raise EArgumentOutOfRangeException.Create('Argument out of range');
  Op := SelfOp;
  Op.Count := N;
  Result := Pipe(TSkipSink, Op);
end;

function TRxObservable.SkipWhile(P: TRxPredicate): IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Predicate := P;
  Result := Pipe(TSkipSink, Op);
end;

function TRxObservable.Distinct(Key: TRxMapper): IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Mapper := Key;
  Result := Pipe(TDistinctSink, Op);
end;

function TRxObservable.DistinctUntilChanged(Key: TRxMapper):
  IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Mapper := Key;
  { compared with the one before only }
  Op.Flag := True;
  Result := Pipe(TDistinctSink, Op);
end;

function TRxObservable.First(P: TRxPredicate): IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Predicate := P;
  Result := Pipe(TFirstSink, Op);
end;

function TRxObservable.FirstOrDefault(const V: TRxValue): IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.HasValue := True;
  Op.Values := ArrayOf([V]);
  Result := Pipe(TFirstSink, Op);
end;

function TRxObservable.DefaultIfEmpty(const V: TRxValue): IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  { no HasValue here: TDefaultSink always has its value }
  Op.Values := ArrayOf([V]);
  Result := Pipe(TDefaultSink, Op);
end;

function TRxObservable.Fold(Kind: TFoldKind; P: TRxPredicate):
  IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Fold := Kind;
  Op.Predicate := P;
  Result := Pipe(TFoldSink, Op);
end;

function TRxObservable.Last(P: TRxPredicate): IRxObservable;
begin
  Result := Fold(fkLast, P);
end;

function TRxObservable.Reduce(F: TRxAccumulator): IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Accumulator := F;
  { fkReduce is the first kind, so it need not be set }
  Result := Pipe(TFoldSink, Op);
end;

function TRxObservable.Reduce(F: TRxAccumulator; const Seed: TRxValue):
  IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Accumulator := F;
  Op.HasValue := True;
  Op.Values := ArrayOf([Seed]);
  Result := Pipe(TFoldSink, Op);
end;

function TRxObservable.Count(P: TRxPredicate): IRxObservable;
begin
  Result := Fold(fkCount, P);
end;

function TRxObservable.Sum: IRxObservable;
begin
  Result := Fold(fkSum);
end;

function TRxObservable.Average: IRxObservable;
begin
  Result := Fold(fkAverage);
end;

function TRxObservable.Min: IRxObservable;
begin
  Result := Fold(fkMin);
end;

function TRxObservable.Max: IRxObservable;
begin
  Result := Fold(fkMax);
end;

function TRxObservable.ToList: IRxObservable;
begin
  Result := Fold(fkList);
end;

function TRxObservable.All(P: TRxPredicate): IRxObservable;
begin
  Result := Fold(fkAll, P);
end;

function TRxObservable.Some(P: TRxPredicate): IRxObservable;
begin
  Result := Fold(fkSome, P);
end;

function TRxObservable.Contains(const V: TRxValue): IRxObservable;
var
  Op: TRxOp;
begin
  { the first value that is V, or False at the end }
  Op := SelfOp;
  Op.Values := ArrayOf([V]);
  Op.Flag := True;
  Op.Fold := fkSome;
  Result := Pipe(TFoldSink, Op);
end;

function TRxObservable.FlatMap(F: TRxProjector; MaxConcurrent: Integer):
  IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Projector := F;
  Op.Count := MaxConcurrent;
  Result := Pipe(TFlatMapSink, Op);
end;

function TRxObservable.ConcatMap(F: TRxProjector): IRxObservable;
begin
  { one at a time is one after the other }
  Result := FlatMap(F, 1);
end;

function TRxObservable.SwitchMap(F: TRxProjector): IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Projector := F;
  Result := Pipe(TSwitchSink, Op);
end;

function TRxObservable.GroupBy(Key: TRxMapper; Project: TRxGroupProjector;
  Element: TRxMapper): IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Mapper := Key;
  Op.GroupProjector := Project;
  Op.Element := Element;
  Result := Pipe(TGroupSink, Op);
end;

function TRxObservable.MergeWith(const Other: IRxObservable):
  IRxObservable;
begin
  Result := RxMerge([Self as IRxObservable, Other]);
end;

function TRxObservable.ConcatWith(const Other: IRxObservable):
  IRxObservable;
begin
  Result := RxConcat([Self as IRxObservable, Other]);
end;

function TRxObservable.ZipWith(const Other: IRxObservable;
  F: TRxCombiner): IRxObservable;
begin
  Result := RxZip([Self as IRxObservable, Other], F);
end;

function TRxObservable.WithLatestFrom(const Other: IRxObservable):
  IRxObservable;
var
  Op: TRxOp;
begin
  Op := OpOf([Self as IRxObservable, Other]);
  { only this observable makes values, the other one is only looked at }
  Op.Flag := True;
  Result := Pipe(TLatestSink, Op);
end;

function TRxObservable.StartWith(const Values: array of TRxValue):
  IRxObservable;
begin
  { the values first, then the stream itself }
  Result := RxConcat([RxFromArray(Values), Self as IRxObservable]);
end;

function TRxObservable.Delay(Seconds: Double): IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Time := Seconds;
  Result := Pipe(TDelaySink, Op);
end;

function TRxObservable.Debounce(Seconds: Double): IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Time := Seconds;
  Result := Pipe(TDebounceSink, Op);
end;

function TRxObservable.ThrottleFirst(Seconds: Double): IRxObservable;
var
  Op: TRxOp;
begin
  if Seconds <= 0 then
    raise EArgumentOutOfRangeException.Create(
      'window_duration cannot be less or equal zero.');
  Op := SelfOp;
  Op.Time := Seconds;
  Result := Pipe(TThrottleSink, Op);
end;

function TRxObservable.Sample(Seconds: Double): IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Time := Seconds;
  Result := Pipe(TSampleSink, Op);
end;

function TRxObservable.Timeout(Seconds: Double;
  const Other: IRxObservable): IRxObservable;
var
  Op: TRxOp;
begin
  { without Other the second source is nil, and the timeout an error }
  Op := OpOf([Self as IRxObservable, Other]);
  Op.Time := Seconds;
  Result := Pipe(TTimeoutSink, Op);
end;

function TRxObservable.Catch(const Other: IRxObservable): IRxObservable;
var
  Op: TRxOp;
begin
  Op := OpOf([Self as IRxObservable, Other]);
  { Flag: go on with the second source after an error }
  Op.Flag := True;
  Result := Pipe(TSequenceSink, Op);
end;

function TRxObservable.Catch(F: TRxHandler): IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Handler := F;
  Result := Pipe(THandlerSink, Op);
end;

function TRxObservable.Retry(Times: Integer): IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  { the one source many times, and Flag for after an error }
  Op.HasValue := True;
  Op.Count := Times;
  Op.Flag := True;
  Result := Pipe(TSequenceSink, Op);
end;

function TRxObservable.Repeat_(Times: Integer): IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  { without Flag: again after a good end, and no more after an error }
  Op.HasValue := True;
  Op.Count := Times;
  Result := Pipe(TSequenceSink, Op);
end;

function TRxObservable.FinallyDo(F: TRxDoneAction): IRxObservable;
var
  Op: TRxOp;
begin
  Op := SelfOp;
  Op.Done := F;
  Result := Pipe(TFinallySink, Op);
end;

{ ---- the functions of the module ---- }

function RxFromArray(const Values: array of TRxValue): IRxObservable;
var
  Op: TRxOp;
begin
  { a source has no source }
  Op := OpOf([]);
  Op.Values := ArrayOf(Values);
  Result := NewPipe(TArraySink, Op);
end;

function RxFromStrings(const Values: array of string): IRxObservable;
var
  Op: TRxOp;
  I: Integer;
begin
  Op := OpOf([]);
  SetLength(Op.Values, Length(Values));
  for I := 0 to High(Values) do
    Op.Values[I] := PyArgs.TPickleValue(Values[I]);
  Result := NewPipe(TArraySink, Op);
end;

function RxJust(const V: TRxValue): IRxObservable;
begin
  Result := RxFromArray([V]);
end;

function RxRange(Start, Stop, Step: Int64): IRxObservable;
var
  Op: TRxOp;
begin
  if Step = 0 then
    raise EArgumentException.Create('range() arg 3 must not be zero');
  Op := OpOf([]);
  { the fields for numbers that TRangeSink reads: start, end and step }
  Op.Count := Start;
  Op.Stop := Stop;
  Op.Skip := Step;
  Result := NewPipe(TRangeSink, Op);
end;

function RxEmpty: IRxObservable;
begin
  Result := RxFromArray([]);
end;

function RxNever: IRxObservable;
begin
  Result := NewPipe(TNeverSink, OpOf([]));
end;

function RxThrow(const Message, Kind: string): IRxObservable;
var
  Op: TRxOp;
begin
  Op := OpOf([]);
  Op.Failure := RxFailure(Message, Kind);
  Result := NewPipe(TThrowSink, Op);
end;

function RxTimer(Seconds: Double): IRxObservable;
var
  Op: TRxOp;
begin
  Op := OpOf([]);
  Op.Time := Seconds;
  Result := NewPipe(TTimerSink, Op);
end;

function RxInterval(Seconds: Double): IRxObservable;
var
  Op: TRxOp;
begin
  Op := OpOf([]);
  Op.Time := Seconds;
  { Flag: again and again }
  Op.Flag := True;
  Result := NewPipe(TTimerSink, Op);
end;

function RxTimeline(const Times: array of Double;
  const Values: array of TRxValue; EndTime: Double; const Error: string):
  IRxObservable;
var
  Op: TRxOp;
  I: Integer;
begin
  if Length(Times) <> Length(Values) then
    raise EArgumentException.Create('each value needs a time');
  Op := OpOf([]);
  SetLength(Op.Times, Length(Times));
  for I := 0 to High(Times) do
    Op.Times[I] := Times[I];
  Op.Values := ArrayOf(Values);
  Op.Time := EndTime;
  { an empty text means that it ends without an error }
  Op.Failure := RxFailure(Error);
  Result := NewPipe(TTimelineSink, Op);
end;

function RxCreate(Subscribe: TRxSubscribe): IRxObservable;
var
  Op: TRxOp;
begin
  Op := OpOf([]);
  Op.Maker := Subscribe;
  Result := NewPipe(TCreateSink, Op);
end;

function RxDefer(Make: TRxFactory): IRxObservable;
var
  Op: TRxOp;
begin
  Op := OpOf([]);
  Op.Factory := Make;
  Result := NewPipe(TDeferSink, Op);
end;

function RxMerge(const Sources: array of IRxObservable): IRxObservable;
begin
  Result := NewPipe(TMergeSink, OpOf(Sources));
end;

function RxConcat(const Sources: array of IRxObservable): IRxObservable;
begin
  Result := NewPipe(TSequenceSink, OpOf(Sources));
end;

function RxZip(const Sources: array of IRxObservable; F: TRxCombiner):
  IRxObservable;
var
  Op: TRxOp;
begin
  Op := OpOf(Sources);
  Op.Combiner := F;
  Result := NewPipe(TZipSink, Op);
end;

function RxCombineLatest(const Sources: array of IRxObservable;
  F: TRxCombiner): IRxObservable;
var
  Op: TRxOp;
begin
  if Length(Sources) = 0 then
    raise EArgumentException.Create(
      'combine_latest() requires at least one source.');
  Op := OpOf(Sources);
  Op.Combiner := F;
  Result := NewPipe(TLatestSink, Op);
end;

{ ---- subjects ---- }

constructor TRxSubjectImpl.Create(AKind: TSubjectKind; ASize: Integer);
begin
  inherited Create;
  FKind := AKind;
  FSize := ASize;
end;

function TRxSubjectImpl.SubscribeTo(const Observer: IRxObserver;
  Scheduler: TRxScheduler): IRxDisposable;
var
  Link: TRxSubjectLink;
  Kept: TRxValueArray;
  I: Integer;
begin
  Link := TRxSubjectLink.Create;
  Result := Link;
  { a subject that has ended takes no more subscribers }
  if not FStopped then
  begin
    Link.FSubject := Self;
    Link.FKeep := Self;
    Link.FObserver := Observer;
    Insert(Observer, FObservers, Length(FObservers));
  end;
  { a replay subject gives its values even after the end }
  if (FKind = skReplay) or ((FKind = skBehavior) and not FStopped) then
  begin
    { a copy, because an observer may send a new value while it gets the old
      ones }
    Kept := FKept;
    for I := 0 to High(Kept) do
      Observer.OnNext(Kept[I]);
  end;
  { the end comes again for everybody who is late }
  if FFailed then
    Observer.OnError(FFailure)
  else if FStopped then
    Observer.OnCompleted;
end;

procedure TRxSubjectImpl.Remove(const Observer: IRxObserver);
var
  I: Integer;
begin
  for I := 0 to High(FObservers) do
    if FObservers[I] = Observer then
    begin
      Delete(FObservers, I, 1);
      Exit;
    end;
end;

procedure TRxSubjectImpl.OnNext(const V: TRxValue);
var
  Now: array of IRxObserver;
  I: Integer;
begin
  if FStopped then
    Exit;
  if FKind <> skPlain then
  begin
    Insert(V, FKept, Length(FKept));
    { the oldest is dropped }
    if (FSize >= 0) and (Length(FKept) > FSize) then
      Delete(FKept, 0, 1);
  end;
  { those that subscribe or leave meanwhile do not disturb }
  Now := Copy(FObservers);
  for I := 0 to High(Now) do
    Now[I].OnNext(V);
end;

procedure TRxSubjectImpl.OnError(const E: TRxFailure);
var
  Now: array of IRxObserver;
  I: Integer;
begin
  if FStopped then
    Exit;
  { ended before anybody hears of it, so that nothing can be sent in between }
  FStopped := True;
  FFailed := True;
  FFailure := E;
  { the list is emptied first, and those in it still get the message }
  Now := FObservers;
  FObservers := nil;
  for I := 0 to High(Now) do
    Now[I].OnError(E);
end;

procedure TRxSubjectImpl.OnCompleted;
var
  Now: array of IRxObserver;
  I: Integer;
begin
  if FStopped then
    Exit;
  FStopped := True;
  Now := FObservers;
  FObservers := nil;
  for I := 0 to High(Now) do
    Now[I].OnCompleted;
end;

function TRxSubjectImpl.Value: TRxValue;
begin
  if FKept = nil then
    raise ERxError.Create('the subject has no value');
  { the latest one }
  Result := FKept[High(FKept)];
end;

function TRxSubjectImpl.ObserverCount: Integer;
begin
  Result := Length(FObservers);
end;

procedure TRxSubjectLink.Dispose;
var
  Keep: IRxObservable;
begin
  { the subject may be freed when this lets go of it }
  Keep := FKeep;
  if FSubject <> nil then
    FSubject.Remove(FObserver);
  FSubject := nil;
  FKeep := nil;
  FObserver := nil;
  Keep := nil;
end;

function RxSubject: IRxSubject;
begin
  Result := TRxSubjectImpl.Create(skPlain, 0);
end;

function RxBehaviorSubject(const First: TRxValue): IRxSubject;
begin
  Result := TRxSubjectImpl.Create(skBehavior, 1);
  { the first value is there from the start }
  Result.OnNext(First);
end;

function RxReplaySubject(Size: Integer): IRxSubject;
begin
  Result := TRxSubjectImpl.Create(skReplay, Size);
end;

end.
