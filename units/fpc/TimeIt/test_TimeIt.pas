program test_TimeIt;

{ Console test runner for TimeIt. Deterministic tests via
  a scripted fake clock (no wall-clock assertions).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, PyErrors, Json, TimeIt;

{$I timeit_goldens.inc}
{$I timeit_main_goldens.inc}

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


{ ---- CPython 3.12.13 goldens (src/timeit_goldens.py): callable
  stmt/setup over a scripted fake clock ---- }

type
  EGoldenBoom = class(Exception);

  TGoldenTimeit = class
    Clock: Double;
    D: array of Double;
    K, Calls, Boom: Int64;
    SetupAdvance: Double;
    Log: TJsonValue;
    function Now: Double;
    procedure Stmt;
    procedure Setup;
    procedure OnRange(Number: Int64; TimeTaken: Double);
    procedure Push(const V: TJsonValue);
  end;

function TGoldenTimeit.Now: Double;
begin
  Result := Clock;
end;

procedure TGoldenTimeit.Stmt;
begin
  Inc(Calls);
  if (Boom > 0) and (Calls = Boom) then
    raise EGoldenBoom.Create('boom@' + IntToStr(Boom));
  Clock := Clock + D[K mod Length(D)];
  Inc(K);
end;

procedure TGoldenTimeit.Setup;
begin
  Clock := Clock + SetupAdvance;
end;

procedure TGoldenTimeit.Push(const V: TJsonValue);
begin
  SetLength(Log.Items, Length(Log.Items) + 1);
  Log.Items[High(Log.Items)] := V;
end;

procedure TGoldenTimeit.OnRange(Number: Int64; TimeTaken: Double);
begin
  Push(JsonArray([JsonString('cb'), JsonInt(Number), JsonNumber(TimeTaken)]));
end;

function NumF(const V: TJsonValue): Double;
begin
  if V.IsInt then
    Result := V.IntValue
  else
    Result := V.NumberValue;
end;

function FloatsJson(const A: TTimeResultArray): TJsonValue;
var
  I: Integer;
begin
  Result := JsonArray([]);
  SetLength(Result.Items, Length(A));
  for I := 0 to High(A) do
    Result.Items[I] := JsonNumber(A[I]);
end;

function RunTiCase(const Src: string): string;
var
  C, Ops, Op, DA: TJsonValue;
  G: TGoldenTimeit;
  T: TTimer;
  I: Integer;
  N: Int64;
  Taken: Double;
  K: string;
  SetupP: TStmtProc;
begin
  C := JsonParse(Src);
  G := TGoldenTimeit.Create;
  try
    G.Clock := NumF(JsonGet(C, 't0'));
    DA := JsonGet(C, 'd');
    SetLength(G.D, Length(DA.Items));
    for I := 0 to High(DA.Items) do
      G.D[I] := NumF(DA.Items[I]);
    G.SetupAdvance := NumF(JsonGet(C, 's'));
    if JsonGet(C, 'boom').Kind = jkNull then
      G.Boom := 0
    else
      G.Boom := JsonGet(C, 'boom').IntValue;
    G.Log := JsonArray([]);
    if JsonGet(C, 'setup').BoolValue then
      SetupP := @G.Setup
    else
      SetupP := nil;
    T := TTimer.Create(@G.Stmt, SetupP, @G.Now);
    try
      Ops := JsonGet(C, 'ops');
      for I := 0 to High(Ops.Items) do
      begin
        Op := Ops.Items[I];
        K := Op.Items[0].StringValue;
        try
          if K = 'timeit' then
            G.Push(JsonNumber(T.TimeIt(Op.Items[1].IntValue)))
          else if K = 'repeat' then
            G.Push(FloatsJson(T.RepeatTimes(Op.Items[1].IntValue,
              Op.Items[2].IntValue)))
          else if K = 'autorange' then
          begin
            if Op.Items[1].BoolValue then
              Taken := T.AutoRange(N, @G.OnRange)
            else
              Taken := T.AutoRange(N);
            G.Push(JsonArray([JsonInt(N), JsonNumber(Taken)]));
          end
          else if K = 'mtimeit' then
            G.Push(JsonNumber(TimeitStmt(@G.Stmt, SetupP, @G.Now,
              Op.Items[1].IntValue)))
          else
            G.Push(FloatsJson(RepeatStmt(@G.Stmt, SetupP, @G.Now,
              Op.Items[1].IntValue, Op.Items[2].IntValue)));
        except
          on E: EGoldenBoom do
            G.Push(JsonString('E:RuntimeError:' + E.Message));
        end;
      end;
    finally
      T.Free;
    end;
    Result := JsonDump(G.Log);
  finally
    G.Free;
  end;
end;

procedure TestGoldens;
var
  I, Bad: Integer;
  Got: string;
begin
  Bad := 0;
  for I := 0 to TiCaseCount - 1 do
  begin
    Got := RunTiCase(TiCases[I]);
    if Got <> TiExpected[I] then
    begin
      Inc(Bad);
      if Bad <= 10 then
        WriteLn('golden ', I, ': ', Copy(TiCases[I], 1, 300), LineEnding,
          '  got      ', Copy(Got, 1, 500), LineEnding,
          '  expected ', Copy(TiExpected[I], 1, 500));
    end;
    Check(Got = TiExpected[I], 'timeit golden ' + IntToStr(I));
  end;
end;

{ ---- the command line, against src/timeit_main_goldens.py ---- }

type
  TMainTimeit = class(TGoldenTimeit)
    procedure Call;
    procedure Twice;
    function Statement(const Source: string): TStmtProc;
  end;

procedure TMainTimeit.Call;
begin
  try
    Stmt;
  except
    on E: EGoldenBoom do
      raise EPyRuntimeError.Create(E.Message);
  end;
end;

procedure TMainTimeit.Twice;
begin
  Call;
  Call;
end;

function TMainTimeit.Statement(const Source: string): TStmtProc;
begin
  case Source of
    'stmt()': Result := @Call;
    'stmt()'#10'stmt()': Result := @Twice;
    'setup()': Result := @Setup;
    'setup()'#10'pass', 'pass'#10'setup()': Result := @Setup;
  else
    Result := nil;
    SetupAdvance := SetupAdvance * Length(Source.Split(['setup()'])) -
      SetupAdvance;
    if SetupAdvance <> 0 then
      Result := @Setup;
  end;
end;

procedure TestMain;
var
  I, K, Code: Integer;
  C, A: TJsonValue;
  G: TMainTimeit;
  Args: TStringArray;
  Text, ErrorText, Got: string;
begin
  for I := 0 to MainCount - 1 do
  begin
    C := JsonParse(MainCases[I]);
    G := TMainTimeit.Create;
    try
      A := JsonGet(C, 'd');
      SetLength(G.D, Length(A.Items));
      for K := 0 to High(A.Items) do
        G.D[K] := NumF(A.Items[K]);
      G.SetupAdvance := NumF(JsonGet(C, 's'));
      if JsonGet(C, 'boom').Kind <> jkNull then
        G.Boom := JsonGet(C, 'boom').IntValue;
      A := JsonGet(C, 'args');
      Args := nil;
      SetLength(Args, Length(A.Items));
      for K := 0 to High(Args) do
        Args[K] := A.Items[K].StringValue;
      try
        Text := TimeIt.TimeItOutput(Args, @G.Statement, ErrorText, Code,
          @G.Now);
      except
        on E: EPyError do
        begin
          Text := '';
          Code := 1;
          ErrorText := E.PyName + ': ' + E.Message + #10;
        end;
      end;
      Got := JsonDump(JsonArray([JsonInt(Code), JsonString(Text),
        JsonString(ErrorText)]));
      Check(Got = MainExpected[I], MainCases[I] + ' got ' + Got +
        ' expected ' + MainExpected[I]);
    finally
      G.Free;
    end;
  end;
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

  TestGoldens;
  TestMain;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
