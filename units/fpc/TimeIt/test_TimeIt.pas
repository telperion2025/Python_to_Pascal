program test_TimeIt;

{ Console test runner for TimeIt. Deterministic tests via
  a scripted fake clock (no wall-clock assertions).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, TimeIt;

type
  TFakeClock = class
    Values: array of Double;
    Idx: Integer;
    function Now: Double;
  end;

  TCounter = class
    StmtCount: Int64;
    SetupCount: Int64;
    CallbackNumbers: array of Int64;
    CallbackTimes: array of Double;
    procedure Stmt;
    procedure Setup;
    procedure OnRange(Number: Int64; TimeTaken: Double);
  end;

function TFakeClock.Now: Double;
begin
  if Idx <= High(Values) then
  begin
    Result := Values[Idx];
    Inc(Idx);
  end
  else
    Result := Values[High(Values)];
end;

procedure TCounter.Stmt;
begin
  Inc(StmtCount);
end;

procedure TCounter.Setup;
begin
  Inc(SetupCount);
end;

procedure TCounter.OnRange(Number: Int64; TimeTaken: Double);
begin
  SetLength(CallbackNumbers, Length(CallbackNumbers) + 1);
  SetLength(CallbackTimes, Length(CallbackTimes) + 1);
  CallbackNumbers[High(CallbackNumbers)] := Number;
  CallbackTimes[High(CallbackTimes)] := TimeTaken;
end;

var
  PassCount, FailCount: Integer;
  Clock: TFakeClock;
  Ctr: TCounter;
  T: TTimer;
  Results: TTimeResultArray;
  Taken: Double;
  Num: Int64;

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

procedure SetClock(const V: array of Double);
var
  I: Integer;
begin
  SetLength(Clock.Values, Length(V));
  for I := 0 to High(V) do
    Clock.Values[I] := V[I];
  Clock.Idx := 0;
end;

begin
  PassCount := 0;
  FailCount := 0;
  Clock := TFakeClock.Create;
  Ctr := TCounter.Create;

  { basic timing: setup untimed, stmt looped exactly Number times }
  SetClock([10.0, 10.5]);
  Ctr.StmtCount := 0;
  Ctr.SetupCount := 0;
  T := TTimer.Create(@Ctr.Stmt, @Ctr.Setup, @Clock.Now);
  Taken := T.TimeIt(7);
  Check(Abs(Taken - 0.5) < 0.0000001, 'timeit delta golden');
  Check(Ctr.StmtCount = 7, 'stmt count golden');
  Check(Ctr.SetupCount = 1, 'setup once golden');
  T.Free;

  { repeat }
  SetClock([0.0, 0.1, 1.0, 1.3, 2.0, 2.9]);
  T := TTimer.Create(@Ctr.Stmt, nil, @Clock.Now);
  Results := T.RepeatTimes(3, 4);
  Check(Length(Results) = 3, 'repeat len golden');
  Check(Abs(Results[0] - 0.1) < 0.0000001, 'repeat t0 golden');
  Check(Abs(Results[1] - 0.3) < 0.0000001, 'repeat t1 golden');
  Check(Abs(Results[2] - 0.9) < 0.0000001, 'repeat t2 golden');
  T.Free;

  { autorange: 1,2,5,10,... until >= 0.2 }
  SetClock([0.0, 0.01, 0.0, 0.05, 0.0, 0.25]);
  Ctr.StmtCount := 0;
  Ctr.CallbackNumbers := nil;
  Ctr.CallbackTimes := nil;
  T := TTimer.Create(@Ctr.Stmt, nil, @Clock.Now);
  Taken := T.AutoRange(Num, @Ctr.OnRange);
  Check(Num = 5, 'autorange number golden');
  Check(Abs(Taken - 0.25) < 0.0000001, 'autorange time golden');
  Check(Ctr.StmtCount = 1 + 2 + 5, 'autorange stmt total golden');
  Check((Length(Ctr.CallbackNumbers) = 3) and
    (Ctr.CallbackNumbers[0] = 1) and
    (Ctr.CallbackNumbers[1] = 2) and
    (Ctr.CallbackNumbers[2] = 5), 'autorange callback golden');
  T.Free;

  { autorange reaching next decade }
  SetClock([0.0, 0.01, 0.0, 0.02, 0.0, 0.03,
            0.0, 0.04, 0.0, 0.1, 0.0, 0.3]);
  Ctr.StmtCount := 0;
  T := TTimer.Create(@Ctr.Stmt, nil, @Clock.Now);
  Taken := T.AutoRange(Num);
  Check(Num = 50, 'autorange decade golden');
  Check(Ctr.StmtCount = 1 + 2 + 5 + 10 + 20 + 50,
    'autorange decade total golden');
  T.Free;

  { number = 0 and negative }
  SetClock([3.0, 3.25]);
  Ctr.StmtCount := 0;
  T := TTimer.Create(@Ctr.Stmt, nil, @Clock.Now);
  Taken := T.TimeIt(0);
  Check(Abs(Taken - 0.25) < 0.0000001, 'timeit zero golden');
  Check(Ctr.StmtCount = 0, 'timeit zero count golden');
  T.Free;

  { module-level conveniences with fake clock }
  SetClock([1.0, 1.75]);
  Ctr.StmtCount := 0;
  Taken := TimeitStmt(@Ctr.Stmt, nil, @Clock.Now, 3);
  Check(Abs(Taken - 0.75) < 0.0000001, 'module timeit golden');
  SetClock([0.0, 0.5, 0.0, 0.25]);
  Results := RepeatStmt(@Ctr.Stmt, nil, @Clock.Now, 2, 2);
  Check((Length(Results) = 2) and
    (Abs(Results[0] - 0.5) < 0.0000001) and
    (Abs(Results[1] - 0.25) < 0.0000001), 'module repeat golden');

  { default timer sanity (no exact values) }
  Check(DefaultTimer > 0, 'default timer positive golden');
  Check(TimeitStmt(nil, nil, nil, 3) >= 0, 'default timeit golden');

  Clock.Free;
  Ctr.Free;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
