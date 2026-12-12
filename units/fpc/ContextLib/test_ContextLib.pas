program test_ContextLib;

{ Console test runner for ContextLib. Expected values from
  real CPython 3.12 contextlib probed 2026-12-12. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, ContextLib;

type
  EMyValueError = class(Exception);
  EMyKeyError = class(Exception);
  EMySubError = class(EMyValueError);
  EMyRuntime = class(Exception);

  TLog = class
    Lines: TStringArray;
    Flag: Boolean;
    procedure Add(const S: string);
    function Joined: string;
    procedure Clear;
  end;

  TLogCM = class(TAbstractContextManager)
  public
    Log: TLog;
    Name: string;
    SuppressWith: Boolean;
    LastExcName: string;
    EnterCount, ExitCount: Integer;
    function Enter: Pointer; override;
    function Exit(const Exc: TContextExcInfo): Boolean; override;
  end;

  TClosableFake = class(TClosable)
  public
    Log: TLog;
    procedure Close; override;
  end;

  TProbe = class
    Log: TLog;
    procedure GoodCb(Arg: Pointer);
    procedure BadCb(Arg: Pointer);
    procedure AppendCb(Arg: Pointer);
    procedure BodyRaiseValue(Arg, Entered: Pointer);
    procedure BodyOk(Arg, Entered: Pointer);
  end;

var
  PassCount, FailCount: Integer;
  Log: TLog;
  Probe: TProbe;
  Caught: Boolean;
  EMsg, EClass: string;

procedure TLog.Add(const S: string);
begin
  SetLength(Lines, Length(Lines) + 1);
  Lines[High(Lines)] := S;
end;

function TLog.Joined: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Lines) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + Lines[I];
  end;
end;

procedure TLog.Clear;
begin
  Lines := nil;
end;

function TLogCM.Enter: Pointer;
begin
  Inc(EnterCount);
  Log.Add('enter ' + Name);
  Result := Pointer(Log);
end;

function TLogCM.Exit(const Exc: TContextExcInfo): Boolean;
begin
  Inc(ExitCount);
  if Exc.HasExc then
    LastExcName := Exc.ExcClassName
  else
    LastExcName := '';
  Log.Add('exit ' + Name + ' exc=' + LastExcName);
  Result := SuppressWith;
end;

procedure TClosableFake.Close;
begin
  Log.Add('closed');
end;

procedure TProbe.GoodCb(Arg: Pointer);
begin
  Log.Add('good-cb');
end;

procedure TProbe.BadCb(Arg: Pointer);
begin
  Log.Add('bad-cb');
  raise EMyRuntime.Create('cb-failed');
end;

procedure TProbe.AppendCb(Arg: Pointer);
begin
  Log.Add(PString(Arg)^);
end;

procedure TProbe.BodyRaiseValue(Arg, Entered: Pointer);
begin
  raise EMyValueError.Create('boom');
end;

procedure TProbe.BodyOk(Arg, Entered: Pointer);
begin
  Log.Add('body');
end;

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
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

function MakeCM(const AName: string; SuppressIt: Boolean): TLogCM;
begin
  Result := TLogCM.Create;
  Result.Log := Log;
  Result.Name := AName;
  Result.SuppressWith := SuppressIt;
  Result.LastExcName := '';
  Result.EnterCount := 0;
  Result.ExitCount := 0;
end;

var
  St, St2: TExitStack;
  CmA, CmB: TLogCM;
  Closer: TClosing;
  Fake: TClosableFake;
  Sup: TSuppress;
  Nc: TNullContext;
  S1, S2: string;
  SentinelObj: TObject;
  Info: TContextExcInfo;

begin
  PassCount := 0;
  FailCount := 0;
  Log := TLog.Create;
  Probe := TProbe.Create;
  Probe.Log := Log;

  { stack scenario (CPython probed) }
  Log.Clear;
  CmA := MakeCM('a', False);
  CmB := MakeCM('b', True);
  St := TExitStack.Create;
  try
    St.EnterContext(CmA);
    St.EnterContext(CmB);
    S1 := 'cb1'; S2 := 'cb2';
    St.Callback(@Probe.AppendCb, @S1);
    St.Callback(@Probe.AppendCb, @S2);
    Check(St.Depth = 4, 'stack depth golden');
    try
      raise EMyValueError.Create('boom');
    except
      on E: Exception do
      begin
        Info := MakeExcInfo(E);
        Check(St.Exit(Info), 'stack exit suppressed golden');
      end;
    end;
  finally
    St.Free;
  end;
  { CPython exc name shown as ValueError; ours is the Pascal class }
  CheckStr('enter a,enter b,cb2,cb1,exit b exc=EMyValueError,exit a exc=',
    Log.Joined, 'stack scenario golden');
  CmA.Free; CmB.Free;

  { exit callback raising replaces pending; remaining callbacks run }
  Log.Clear;
  St := TExitStack.Create;
  try
    St.Callback(@Probe.GoodCb, nil);
    St.Callback(@Probe.BadCb, nil);
    Caught := False; EMsg := ''; EClass := '';
    try
      St.Exit(MakeExcInfo(EMyValueError.Create('orig')));
    except
      on E: Exception do
      begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end;
    end;
    Check(Caught, 'exit-raise propagates golden');
    CheckStr('EMyRuntime', EClass, 'exit-raise class golden');
    CheckStr('cb-failed', EMsg, 'exit-raise msg golden');
    CheckStr('bad-cb,good-cb', Log.Joined, 'exit-raise order golden');
  finally
    St.Free;
  end;

  { pop_all transfers }
  Log.Clear;
  St := TExitStack.Create;
  S1 := 'x';
  St.Callback(@Probe.AppendCb, @S1);
  St2 := St.PopAll;
  St.Close;
  CheckStr('', Log.Joined, 'pop_all source empty golden');
  Check(St2.Depth = 1, 'pop_all depth golden');
  St2.Close;
  CheckStr('x', Log.Joined, 'pop_all target unwinds golden');
  St.Free; St2.Free;

  { enter_context(nil) message }
  St := TExitStack.Create;
  Caught := False; EMsg := '';
  try St.EnterContext(nil);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  Check(Caught, 'enter_context nil raises golden');
  CheckStr('''builtins.NoneType'' object does not support the context manager protocol',
    EMsg, 'enter_context nil msg golden');
  St.Free;

  { suppress }
  Sup := TSuppress.Create([EMyValueError]);
  Check(Sup.Exit(EmptyExcInfo) = False, 'suppress empty golden');
  Check(Sup.Exit(MakeExcInfo(EMySubError.Create('x'))),
    'suppress subclass golden');
  Check(not Sup.Exit(MakeExcInfo(EMyKeyError.Create('x'))),
    'suppress other golden');
  Sup.Free;
  Sup := TSuppress.Create([]);
  Check(not Sup.Exit(MakeExcInfo(EMyValueError.Create('x'))),
    'suppress no classes golden');
  Sup.Free;

  { RunContext with suppressing CM }
  Log.Clear;
  Sup := TSuppress.Create([EMyValueError]);
  RunContext(Sup, @Probe.BodyRaiseValue, nil);
  Check(True, 'runcontext suppressed golden');
  Sup.Free;

  { RunContext propagates non-suppressed }
  Log.Clear;
  CmA := MakeCM('a', False);
  Caught := False; EClass := '';
  try RunContext(CmA, @Probe.BodyRaiseValue, nil);
  except on E: Exception do begin Caught := True; EClass := E.ClassName; end; end;
  Check(Caught, 'runcontext propagates golden');
  CheckStr('EMyValueError', EClass, 'runcontext class golden');
  CheckStr('enter a,exit a exc=EMyValueError', Log.Joined,
    'runcontext exit exc golden');
  CmA.Free;

  { RunContext normal path }
  Log.Clear;
  CmA := MakeCM('a', False);
  RunContext(CmA, @Probe.BodyOk, nil);
  CheckStr('enter a,body,exit a exc=', Log.Joined, 'runcontext ok golden');
  CmA.Free;

  { ExitStack as CM via RunContext }
  Log.Clear;
  St := TExitStack.Create;
  CmA := MakeCM('a', False);
  RunContext(St, @Probe.BodyOk, nil);
  CheckStr('body', Log.Joined, 'runcontext stack golden');
  St.Free; CmA.Free;

  { closing }
  Fake := TClosableFake.Create;
  Fake.Log := Log;
  Log.Clear;
  Closer := TClosing.Create(Fake);
  Check(Closer.Enter = Pointer(Fake), 'closing enter golden');
  Check(not Closer.Exit(EmptyExcInfo), 'closing exit golden');
  CheckStr('closed', Log.Joined, 'closing closed golden');
  Closer.Free; Fake.Free;

  { nullcontext }
  SentinelObj := TObject.Create;
  Nc := TNullContext.Create(Pointer(SentinelObj));
  Check(Nc.Enter = Pointer(SentinelObj), 'nullcontext enter golden');
  Check(not Nc.Exit(EmptyExcInfo), 'nullcontext exit golden');
  Nc.Free;
  Nc := TNullContext.Create;
  Check(Nc.Enter = nil, 'nullcontext default golden');
  Nc.Free;
  SentinelObj.Free;

  { stack Enter returns Self; Exit with no exc returns False }
  St := TExitStack.Create;
  Check(St.Enter = Pointer(St), 'stack enter self golden');
  Check(St.Exit(EmptyExcInfo) = False, 'stack exit none golden');
  St.Close;
  St.Free;

  { Push returns the manager / func }
  CmA := MakeCM('a', False);
  St := TExitStack.Create;
  Check(St.Push(CmA) = CmA, 'push returns cm golden');
  St.Close;
  St.Free; CmA.Free;

  Probe.Free;
  Log.Free;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
