program test_Observables;

{ Console test runner for Observables. What the streams emit, and when, is
  what reactivex emits on a virtual clock (src/observables_goldens.py).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, TestKit, PyArgs, Observables;

{$I observables_goldens.inc}

function Times10(const V: TRxValue): TRxValue;
begin
  Result := PyArgs.PyAsInt(V) * 10;
end;

function Bad(const V: TRxValue): TRxValue;
begin
  if PyArgs.PyAsInt(V) = 3 then
    raise EArgumentException.Create('three');
  Result := PyArgs.PyAsInt(V) * 10;
end;

function Add(const A, B: TRxValue): TRxValue;
begin
  Result := PyArgs.PyAsInt(A) + PyArgs.PyAsInt(B);
end;

function Odd(const V: TRxValue): Boolean;
begin
  Result := PyArgs.PyAsInt(V) mod 2 = 1;
end;

function OddKey(const V: TRxValue): TRxValue;
begin
  Result := Odd(V);
end;

function Small(const V: TRxValue): Boolean;
begin
  Result := PyArgs.PyAsInt(V) < 3;
end;

function Mod3(const V: TRxValue): TRxValue;
begin
  Result := PyArgs.PyAsInt(V) mod 3;
end;

function Second(const V: TRxValue): TRxValue;
begin
  Result := V.Items[1];
end;

{ 10 * V, 10 * V + 1, 10 * V + 2, a second apart }
function Countdown(const V: TRxValue): IRxObservable;
begin
  Result := RxZip([RxInterval(1).Take(3), RxRange(10 * PyArgs.PyAsInt(V),
    10 * PyArgs.PyAsInt(V) + 3)]).Map(@Second);
end;

function TwoFrom(const V: TRxValue): IRxObservable;
begin
  Result := RxRange(PyArgs.PyAsInt(V), PyArgs.PyAsInt(V) + 2);
end;

function CountGroup(const Key: TRxValue; const Group: IRxObservable):
  IRxObservable;
begin
  Result := RxCombineLatest([RxBehaviorSubject(Key), Group.Count]).Take(1);
end;

function ListGroup(const Key: TRxValue; const Group: IRxObservable):
  IRxObservable;
begin
  if PyArgs.PyIsNone(Key) then
    raise EArgumentException.Create('no key');
  Result := Group.ToList;
end;

function ScanGroup(const Key: TRxValue; const Group: IRxObservable):
  IRxObservable;
begin
  if PyArgs.PyIsNone(Key) then
    raise EArgumentException.Create('no key');
  Result := Group.Scan(@Add);
end;

function PlainCount(const Key: TRxValue; const Group: IRxObservable):
  IRxObservable;
begin
  if PyArgs.PyIsNone(Key) then
    raise EArgumentException.Create('no key');
  Result := Group.Count;
end;

function Say(const E: TRxFailure): IRxObservable;
begin
  Result := RxJust(E.Message);
end;

function Stream(const Name: string): IRxObservable;
var
  A, B, F, None, Words: IRxObservable;
begin
  A := RxTimeline([1, 2, 3, 6], [1, 2, 3, 4], 7);
  B := RxTimeline([0.5, 2, 2.5, 9], [10, 20, 30, 40], 10);
  F := RxTimeline([1, 2], [1, 2], 3, 'broken');
  None := RxEmpty;
  Words := RxFromStrings(['ann', 'bob', 'ann', 'eve', 'bob', 'ann']);
  Result := nil;
  case Name of
    'array': Result := RxFromArray([1, 2, 3]);
    'range': Result := RxRange(0, 3);
    'range2': Result := RxRange(5, 0, -2);
    'just': Result := RxJust('x');
    'empty': Result := None;
    'throw': Result := RxThrow('oh');
    'timer': Result := RxTimer(2.5);
    'interval': Result := RxInterval(2).Take(3);
    'line': Result := A;
    'failing': Result := F;
    'map': Result := A.Map(@Times10);
    'map error': Result := A.Map(@Bad);
    'filter': Result := A.Filter(@Odd);
    'scan': Result := A.Scan(@Add);
    'scan seed': Result := A.Scan(@Add, 100);
    'pairwise': Result := A.Pairwise;
    'buffer 3': Result := RxRange(0, 7).BufferWithCount(3);
    'buffer 3 1': Result := RxFromArray([1, 2, 3, 4]).BufferWithCount(3, 1);
    'buffer 2 3': Result := RxRange(0, 8).BufferWithCount(2, 3);
    'buffer time': Result := A.BufferWithTime(2.25);
    'take 2': Result := A.Take(2);
    'take 0': Result := A.Take(0);
    'take last': Result := A.TakeLast(2);
    'take while': Result := A.TakeWhile(@Small);
    'take while inclusive': Result := A.TakeWhile(@Small, True);
    'take until': Result := A.TakeUntil(RxTimer(2.5));
    'skip 2': Result := A.Skip(2);
    'skip while': Result := RxFromArray([1, 3, 1]).SkipWhile(@Small);
    'distinct': Result := RxFromArray([1, 2, 1, 3, 2]).Distinct;
    'distinct key': Result := RxRange(0, 6).Distinct(@Mod3);
    'until changed':
      Result := RxFromArray([1, 1, 2, 2, 1]).DistinctUntilChanged;
    'first': Result := A.First;
    'first odd': Result := RxFromArray([2, 3]).First(@Odd);
    'first none': Result := None.First;
    'first default': Result := None.FirstOrDefault(9);
    'last': Result := A.Last;
    'last odd': Result := A.Last(@Odd);
    'last none': Result := None.Last;
    'default': Result := None.DefaultIfEmpty(5);
    'reduce': Result := A.Reduce(@Add);
    'reduce seed': Result := None.Reduce(@Add, 7);
    'reduce none': Result := None.Reduce(@Add);
    'count': Result := A.Count;
    'count odd': Result := A.Count(@Odd);
    'count none': Result := None.Count;
    'sum': Result := A.Sum;
    'sum none': Result := None.Sum;
    'sum floats': Result := RxFromArray([1, 2.5]).Sum;
    'average': Result := A.Average;
    'average none': Result := None.Average;
    'min': Result := RxFromArray([3, 1, 2]).Min;
    'max': Result := RxFromArray([3, 1, 4]).Max;
    'min none': Result := None.Min;
    'to list': Result := A.ToList;
    'to list none': Result := None.ToList;
    'all': Result := A.All(@Small);
    'all odd': Result := RxFromArray([1, 3]).All(@Odd);
    'some': Result := A.Some(@Odd);
    'some none': Result := None.Some;
    'contains': Result := A.Contains(2);
    'contains not': Result := A.Contains(8);
    'flat map': Result := A.FlatMap(@Countdown);
    'flat map range': Result := RxRange(0, 3).FlatMap(@TwoFrom);
    'concat map': Result := A.ConcatMap(@Countdown);
    'switch map': Result := A.SwitchMap(@Countdown);
    'group count': Result := Words.GroupBy(nil, @CountGroup);
    'group list':
      Result := RxRange(0, 7).GroupBy(@Mod3, @ListGroup, @Times10);
    'group through': Result := A.GroupBy(@OddKey, @ScanGroup);
    'group error': Result := F.GroupBy(@OddKey, @PlainCount);
    'merge': Result := RxMerge([A, B]);
    'merge arrays': Result := RxMerge([RxFromArray([1, 2]),
      RxFromArray([3, 4])]);
    'merge ranges': Result := RxRange(0, 3).MergeWith(RxRange(10, 13));
    'merge error': Result := RxMerge([A, F]);
    'concat': Result := A.ConcatWith(B);
    'concat error': Result := RxConcat([F, A]);
    'zip': Result := A.ZipWith(B);
    'zip short': Result := RxZip([RxFromArray([1, 2, 3]),
      RxFromArray([4, 5])]);
    'latest': Result := RxCombineLatest([A, B]);
    'latest empty': Result := RxCombineLatest([A, None]);
    'with latest': Result := A.WithLatestFrom(B);
    'start with': Result := A.StartWith([8, 9]);
    'delay': Result := A.Delay(1.5);
    'delay error': Result := F.Delay(1.5);
    'debounce': Result := A.Debounce(1.5);
    'debounce short': Result := A.Debounce(0.5);
    'throttle': Result := A.ThrottleFirst(2);
    'sample': Result := A.Sample(2.25);
    'timeout': Result := A.Timeout(2);
    'timeout other': Result := A.Timeout(2, RxJust(77));
    'catch': Result := F.Catch(RxJust(7));
    'catch handler': Result := F.Catch(@Say);
    'retry': Result := F.Retry(2);
    'retry take': Result := F.Retry.Take(5);
    'repeat': Result := A.Repeat_(2);
    'repeat take': Result := RxFromArray([1, 2]).Repeat_.Take(5);
  end;
end;

{ What the stream says, a line for each time. }
function Recorded(const S: IRxObservable): string;
var
  Scheduler: TRxScheduler;
  Text: string;
  Link: IRxDisposable;

  procedure Note(const What: string);
  begin
    if Text <> '' then
      Text := Text + #10;
    Text := Text + Format('%g ', [Scheduler.Now]) + What;
  end;

  procedure OnNext(const V: TRxValue);
  begin
    Note(PyArgs.PyRepr(V));
  end;

  procedure OnError(const E: TRxFailure);
  begin
    Note('error ' + E.Message);
  end;

  procedure OnEnd;
  begin
    Note('end');
  end;

begin
  Text := '';
  Scheduler := TRxScheduler.Create(True);
  try
    Link := S.Subscribe(Scheduler, @OnNext, @OnError, @OnEnd);
    Scheduler.Run;
    Link := nil;
  finally
    Scheduler.Free;
  end;
  Result := Text;
end;

procedure TestGoldens;
var
  I: Integer;
  S: IRxObservable;
begin
  for I := 0 to High(RX_GOLDENS) do
  begin
    S := Stream(RX_GOLDENS[I].Name);
    if S = nil then
      TestKit.Check(False, 'no stream ' + RX_GOLDENS[I].Name)
    else
    begin
      TestKit.CheckStr(RX_GOLDENS[I].Want, Recorded(S), RX_GOLDENS[I].Name);
      { a second subscription starts afresh }
      TestKit.CheckStr(RX_GOLDENS[I].Want, Recorded(S), RX_GOLDENS[I].Name +
        ', again');
    end;
  end;
end;

procedure TestSubjects;
var
  S: IRxSubject;
  Scheduler: TRxScheduler;
  Log: string;
  First, Second: IRxDisposable;

  procedure ShowA(const V: TRxValue);
  begin
    Log := Log + 'a' + PyArgs.PyRepr(V) + ' ';
  end;

  procedure ShowB(const V: TRxValue);
  begin
    Log := Log + 'b' + PyArgs.PyRepr(V) + ' ';
  end;

  procedure Oops(const E: TRxFailure);
  begin
    Log := Log + 'error:' + E.Message + ' ';
  end;

  procedure Done;
  begin
    Log := Log + 'end ';
  end;

begin
  Scheduler := TRxScheduler.Create(True);
  try
    Log := '';
    S := RxSubject;
    S.OnNext(1);
    First := S.Subscribe(Scheduler, @ShowA, @Oops, @Done);
    S.OnNext(2);
    Second := S.Map(@Times10).Subscribe(Scheduler, @ShowB, @Oops, @Done);
    S.OnNext(3);
    TestKit.CheckInt(2, S.ObserverCount, 'two observers');
    First.Dispose;
    TestKit.CheckInt(1, S.ObserverCount, 'one left');
    S.OnNext(4);
    S.OnCompleted;
    S.OnNext(5);
    TestKit.CheckStr('a2 a3 b30 b40 end ', Log, 'subject');
    Log := '';
    First := S.Subscribe(Scheduler, @ShowA, @Oops, @Done);
    TestKit.CheckStr('end ', Log, 'after the end');

    Log := '';
    S := RxBehaviorSubject(7);
    First := S.Subscribe(Scheduler, @ShowA, @Oops, @Done);
    S.OnNext(8);
    Second := S.Subscribe(Scheduler, @ShowB, @Oops, @Done);
    TestKit.CheckInt(8, PyArgs.PyAsInt(S.Value), 'the value');
    S.OnError(RxFailure('no'));
    TestKit.CheckStr('a7 a8 b8 error:no error:no ', Log, 'behaviour subject');
    Log := '';
    First := S.Subscribe(Scheduler, @ShowA, @Oops, @Done);
    TestKit.CheckStr('error:no ', Log, 'behaviour subject after an error');

    Log := '';
    S := RxReplaySubject(2);
    S.OnNext(1);
    S.OnNext(2);
    S.OnNext(3);
    First := S.Subscribe(Scheduler, @ShowA, @Oops, @Done);
    S.OnCompleted;
    Second := S.Subscribe(Scheduler, @ShowB, @Oops, @Done);
    TestKit.CheckStr('a2 a3 end b2 b3 end ', Log, 'replay subject');
  finally
    First := nil;
    Second := nil;
    S := nil;
    Scheduler.Free;
  end;
end;

procedure TestRunning;
var
  Log: string;
  Started: Integer;
  Values: TRxValueArray;
  Scheduler: TRxScheduler;
  Link: IRxDisposable;

  procedure Show(const V: TRxValue);
  begin
    Log := Log + PyArgs.PyRepr(V) + ' ';
  end;

  procedure Done;
  begin
    Log := Log + 'end ';
  end;

  procedure Talk(const O: IRxObserver);
  begin
    Inc(Started);
    O.OnNext('hello');
    O.OnNext(Started);
    O.OnCompleted;
    O.OnNext('too late');
  end;

  procedure TalkBadly(const O: IRxObserver);
  begin
    O.OnNext(1);
    raise EArgumentException.Create('bad');
  end;

  function Make: IRxObservable;
  begin
    Inc(Started);
    Result := RxJust(Started);
  end;

  procedure StopAt2(const V: TRxValue);
  begin
    Show(V);
    if PyArgs.PyAsInt(V) = 2 then
      Link.Dispose;
  end;

  procedure Throw(const V: TRxValue);
  begin
    raise EArgumentException.Create('from the observer ' + PyArgs.PyRepr(V));
  end;

var
  Msg: string;
begin
  { a real clock }
  Log := '';
  RxInterval(0.002).Take(3).Run(@Show, nil, @Done);
  TestKit.CheckStr('0 1 2 end ', Log, 'interval on a real clock');
  Log := '';
  RxNever.Run(@Show, nil, @Done, 0.01);
  TestKit.CheckStr('', Log, 'a stream without an end, for a time');
  Values := RxRange(0, 4).Map(@Times10).ToArray;
  TestKit.CheckStr('[0, 10, 20, 30]', PyArgs.PyRepr(PyArgs.PyList(Values)),
    'ToArray');

  Started := 0;
  Log := '';
  RxCreate(@Talk).Run(@Show, nil, @Done);
  RxCreate(@Talk).Repeat_(2).Run(@Show, nil, @Done);
  TestKit.CheckStr('''hello'' 1 end ''hello'' 2 ''hello'' 3 end ', Log,
    'RxCreate');
  TestKit.CheckStr('0 1'#10'0 error bad', Recorded(RxCreate(@TalkBadly)),
    'an exception in RxCreate');
  Started := 0;
  TestKit.CheckStr('0 1'#10'0 2'#10'0 end',
    Recorded(RxDefer(@Make).Repeat_(2)), 'RxDefer');

  { an error that nobody handles }
  Msg := '';
  try
    RxThrow('lost', 'ValueError').Run(@Show);
  except
    on E: ERxError do Msg := E.Kind + ': ' + E.Message;
  end;
  TestKit.CheckStr('ValueError: lost', Msg, 'an error without a handler');
  Msg := '';
  try
    RxJust(1).Run(@Throw);
  except
    on E: EArgumentException do Msg := E.Message;
  end;
  TestKit.CheckStr('from the observer 1', Msg,
    'an exception in the observer');

  { leaving in the middle }
  Scheduler := TRxScheduler.Create(True);
  try
    Log := '';
    Link := RxInterval(1).FinallyDo(@Done).Subscribe(Scheduler, @StopAt2);
    Scheduler.Run;
    TestKit.CheckStr('0 1 2 end ', Log, 'disposed by the observer');
    TestKit.CheckNear(3, Scheduler.Now, 'and nothing after that');
    Log := '';
    Link := RxInterval(1).Tap(@Show).Subscribe(Scheduler, nil);
    Scheduler.Run(2.5);
    TestKit.CheckStr('0 1 ', Log, 'two seconds and a half');
    TestKit.CheckNear(5.5, Scheduler.Now, 'the clock');
    Scheduler.Run(1);
    TestKit.CheckStr('0 1 2 ', Log, 'a second more');
    Link.Dispose;
    Link := nil;
  finally
    Scheduler.Free;
  end;
end;

begin
  TestGoldens;
  TestSubjects;
  TestRunning;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
