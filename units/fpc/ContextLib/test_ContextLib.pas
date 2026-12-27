program test_ContextLib;

{ Console test runner for ContextLib. Expected values from
  real CPython 3.12 contextlib probed 2026-12-12, plus
  1500 recorded ExitStack scripts in contextlib_goldens.inc
  (src/contextlib_goldens.py). Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyErrors, PyIO, Sys, ContextLib;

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
    procedure Print(Arg: Pointer);
    procedure PrintAndFail(Arg, Entered: Pointer);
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

{$I contextlib_goldens.inc}

type
  EPyValueError = class(Exception);
  EPyLookupError = class(Exception);
  EPyKeyError = class(EPyLookupError);
  EPyIndexError = class(EPyLookupError);
  EPyTypeError = class(Exception);

  TClLog = class
    Lines: TStringArray;
    procedure Add(const S: string);
  end;

  TClScriptFn = class
    Log: TClLog;
    Ident: string;
    Beh: string;
    function ExitFn(const Exc: TContextExcInfo): Boolean;
    procedure Cb(Arg: Pointer);
  end;

  TClBody = class
    ClassName_: string;
    procedure Run(Arg, Entered: Pointer);
  end;

function ClPyClass(const Name: string): TClass;
begin
  if Name = 'ValueError' then
    Result := EPyValueError
  else if Name = 'LookupError' then
    Result := EPyLookupError
  else if Name = 'KeyError' then
    Result := EPyKeyError
  else if Name = 'IndexError' then
    Result := EPyIndexError
  else if Name = 'TypeError' then
    Result := EPyTypeError
  else
    Result := Exception;
end;

function ClPyName(C: TClass): string;
begin
  if C = EPyValueError then
    Result := 'ValueError'
  else if C = EPyLookupError then
    Result := 'LookupError'
  else if C = EPyKeyError then
    Result := 'KeyError'
  else if C = EPyIndexError then
    Result := 'IndexError'
  else if C = EPyTypeError then
    Result := 'TypeError'
  else
    Result := C.ClassName;
end;

function ClExcText(const Exc: TContextExcInfo): string;
begin
  if not Exc.HasExc then
    Result := 'None'
  else
    Result := ClPyName(Exc.ExcClass) + '(' + Exc.ExcMessage + ')';
end;

procedure TClLog.Add(const S: string);
begin
  SetLength(Lines, Length(Lines) + 1);
  Lines[High(Lines)] := S;
end;

procedure ClRaise(const Beh, Msg: string);
begin
  raise TExceptionClass(ClPyClass(Copy(Beh, 2, MaxInt))).Create(Msg);
end;

function TClScriptFn.ExitFn(const Exc: TContextExcInfo): Boolean;
begin
  Log.Add('f' + Ident + ':' + ClExcText(Exc));
  if Beh = 's' then
    Exit(True);
  if Copy(Beh, 1, 1) = 'x' then
    ClRaise(Beh, 'f' + Ident);
  Result := False;
end;

procedure TClScriptFn.Cb(Arg: Pointer);
begin
  Log.Add('c' + Ident);
  if Copy(Beh, 1, 1) = 'x' then
    ClRaise(Beh, 'c' + Ident);
end;

procedure TClBody.Run(Arg, Entered: Pointer);
begin
  if ClassName_ <> 'ok' then
    raise TExceptionClass(ClPyClass(ClassName_)).Create('body');
end;

function ClSplit(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  if S = '' then
    Exit;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

procedure TestGoldens;
var
  N, J, P: Integer;
  Log: TClLog;
  Owned: array of TObject;
  Popped: array of TExitStack;
  Stacks: array of TExitStack;
  Stack, Inner: TExitStack;
  Ops, F, Expected: TStringArray;
  Fn: TClScriptFn;
  Classes_: array of TClass;
  Body: TClBody;
  Got: string;

  procedure Own(O: TObject);
  begin
    SetLength(Owned, Length(Owned) + 1);
    Owned[High(Owned)] := O;
  end;

  function Top: TExitStack;
  begin
    Result := Stacks[High(Stacks)];
  end;

begin
  for N := 0 to ClGoldenCount - 1 do
  begin
    Log := TClLog.Create;
    Owned := nil;
    Popped := nil;
    Stack := TExitStack.Create;
    Own(Stack);
    SetLength(Stacks, 1);
    Stacks[0] := Stack;
    Body := TClBody.Create;
    Own(Body);
    Body.ClassName_ := ClGoldenBody[N];
    Ops := ClSplit(ClGoldenOps[N], #2);
    Expected := ClSplit(ClGoldenExpected[N], #2);
    try
      try
        { the with body: setup ops, then the body statement }
        for J := 0 to High(Ops) do
        begin
          F := ClSplit(Ops[J], #1);
          if (F[0] = 'F') or (F[0] = 'C') then
          begin
            Fn := TClScriptFn.Create;
            Own(Fn);
            Fn.Log := Log;
            Fn.Ident := F[1];
            Fn.Beh := F[2];
            if F[0] = 'F' then
              Top.Push(@Fn.ExitFn)
            else
              Top.Callback(@Fn.Cb, nil);
          end
          else if F[0] = 'S' then
          begin
            SetLength(Classes_, Length(F) - 1);
            for P := 1 to High(F) do
              Classes_[P - 1] := ClPyClass(F[P]);
            Own(TSuppress.Create(Classes_));
            Top.EnterContext(TSuppress(Owned[High(Owned)]));
          end
          else if F[0] = 'N' then
          begin
            Own(TNullContext.Create);
            Top.EnterContext(TNullContext(Owned[High(Owned)]));
          end
          else if F[0] = 'I' then
          begin
            Inner := TExitStack.Create;
            Own(Inner);
            SetLength(Stacks, Length(Stacks) + 1);
            Stacks[High(Stacks)] := Inner;
          end
          else if F[0] = ']' then
          begin
            Inner := Top;
            SetLength(Stacks, Length(Stacks) - 1);
            Top.EnterContext(Inner);
          end
          else if F[0] = 'P' then
          begin
            SetLength(Popped, Length(Popped) + 1);
            Popped[High(Popped)] := Top.PopAll;
            Own(Popped[High(Popped)]);
          end;
        end;
        RunContext(Stack, @Body.Run, nil);
        Log.Add('OK');
      except
        on E: Exception do
          Log.Add('RAISE ' + ClPyName(E.ClassType) + '(' +
            E.Message + ')');
      end;
      for P := 0 to High(Popped) do
      begin
        try
          Popped[P].Close;
          Log.Add('CLOSE OK');
        except
          on E: Exception do
            Log.Add('CLOSE RAISE ' + ClPyName(E.ClassType) + '(' +
              E.Message + ')');
        end;
      end;
      Got := '';
      for J := 0 to High(Log.Lines) do
      begin
        if J > 0 then
          Got := Got + #2;
        Got := Got + Log.Lines[J];
      end;
      CheckStr(ClGoldenExpected[N], Got, Format('golden %d', [N]));
      Check(Length(Expected) = Length(Log.Lines),
        Format('golden %d log length', [N]));
    finally
      for J := High(Owned) downto 0 do
        Owned[J].Free;
      Log.Free;
    end;
  end;
end;


procedure TestChdir;
{ Sequence and results from CPython 3.12.13 contextlib.chdir
  (2026-12-20): c = chdir(abs A), d = chdir('B') relative. }
var
  Root, Orig: string;
  C, D: TChdir;
  Msg: string;
  Raised: Boolean;

  function Rel: string;
  var
    Cur: string;
  begin
    Cur := ExcludeTrailingPathDelimiter(GetCurrentDir);
    if Cur = Root then
      Result := '.'
    else
      Result := ExtractFileName(Cur);
  end;

begin
  Orig := GetCurrentDir;
  Root := ExcludeTrailingPathDelimiter(ExpandFileName(
    IncludeTrailingPathDelimiter(GetTempDir) + 'ctxlib_chdir_test'));
  ForceDirectories(Root + DirectorySeparator + 'A');
  ForceDirectories(Root + DirectorySeparator + 'B');
  SetCurrentDir(Root);
  Root := ExcludeTrailingPathDelimiter(GetCurrentDir);
  C := TChdir.Create(Root + DirectorySeparator + 'A');
  D := TChdir.Create('B');
  try
    Check(C.Enter = nil, 'chdir enter returns None golden');
    CheckStr('A', Rel, 'chdir enter golden');
    Raised := False;
    Msg := '';
    try
      D.Enter;
    except
      on E: EPyFileNotFoundError do
      begin
        Raised := True;
        Msg := E.Message;
      end;
    end;
    Check(Raised, 'chdir relative from A raises golden');
{$IFDEF UNIX}
    CheckStr('[Errno 2] No such file or directory: ''B''', Msg,
      'chdir error msg golden');
{$ENDIF}
    CheckStr('A', Rel, 'chdir failed enter keeps cwd golden');
    Check(not C.Exit(EmptyExcInfo), 'chdir exit returns False golden');
    CheckStr('.', Rel, 'chdir exit restores golden');
    D.Enter;
    CheckStr('B', Rel, 'chdir relative enter golden');
    C.Enter;
    CheckStr('A', Rel, 'chdir reenter golden');
    C.Exit(EmptyExcInfo);
    CheckStr('B', Rel, 'chdir nested exit golden');
    D.Exit(EmptyExcInfo);
    CheckStr('.', Rel, 'chdir outer exit golden');
  finally
    C.Free;
    D.Free;
    SetCurrentDir(Orig);
    RemoveDir(Root + DirectorySeparator + 'A');
    RemoveDir(Root + DirectorySeparator + 'B');
    RemoveDir(Root);
  end;
end;

procedure TProbe.Print(Arg: Pointer);
begin
  Log.Add('print');
  Sys.SysStdout.Write(PChar(Arg));
end;

procedure TProbe.PrintAndFail(Arg, Entered: Pointer);
begin
  TTextIOBase(Entered).Write('entered ');
  Sys.SysStdout.Write(PChar(Arg));
  raise EMyValueError.Create('stop');
end;

{ redirect_stdout, redirect_stderr and ContextDecorator, as this script of
  CPython 3.12.13 does it:

    a, b = io.StringIO(), io.StringIO()
    to_a, to_b = redirect_stdout(a), redirect_stdout(b)
    with to_a:
        print('one', end=' ')
        with to_b:
            print('two', end=' ')
            with to_a:
                print('three', end=' ')
            print('four', end=' ')
        print('five', end=' ')
    a: 'one three five ', b: 'two four '
}
procedure TestRedirect;
var
  A, B: TStringIO;
  ToA, ToB, Err: TRedirectStream;
  Old: TTextIOBase;
  Failed: Boolean;
  Managed: TLogCM;
  Func: TDecorated;
begin
  Old := Sys.SysStdout;
  A := TStringIO.Create('');
  B := TStringIO.Create('');
  ToA := TRedirectStream.Create(@Sys.SysStdout, A);
  ToB := TRedirectStream.Create(@Sys.SysStdout, B);
  Err := TRedirectStream.Create(@Sys.SysStderr, B);
  Check(ToA.Enter = Pointer(A), 'redirect gives the new target');
  Sys.SysStdout.Write('one ');
  ToB.Enter;
  Sys.SysStdout.Write('two ');
  ToA.Enter;
  Sys.SysStdout.Write('three ');
  Check(not ToA.Exit(EmptyExcInfo), 'redirect suppresses nothing');
  Sys.SysStdout.Write('four ');
  ToB.Exit(EmptyExcInfo);
  Sys.SysStdout.Write('five ');
  ToA.Exit(EmptyExcInfo);
  Check(Sys.SysStdout = Old, 'redirect puts the old target back');
  CheckStr('one three five ', A.GetValue, 'redirect, outer');
  CheckStr('two four ', B.GetValue, 'redirect, inner');

  Failed := False;
  try
    ContextLib.RunContext(ToA, @Probe.PrintAndFail, PChar('six '));
  except
    on EMyValueError do
      Failed := True;
  end;
  Check(Failed and (Sys.SysStdout = Old), 'redirect after an exception');
  CheckStr('one three five entered six ', A.GetValue, 'redirect, body');

  Err.Enter;
  Sys.SysStderr.Write('error');
  Err.Exit(EmptyExcInfo);
  CheckStr('two four error', B.GetValue, 'redirect_stderr');

  { a decorated procedure runs inside the manager each time }
  Func := TDecorated.Create(ToB, @Probe.Print);
  Func.Call(PChar('!'));
  Func.Call(PChar('?'));
  CheckStr('two four error!?', B.GetValue, 'decorator, redirect');
  Func.Free;
  Log.Clear;
  Managed := MakeCM('m', False);
  Func := TDecorated.Create(Managed, @Probe.GoodCb);
  Func.Call;
  Func.Call;
  Check(Managed.EnterCount = 2, 'decorator enters each time');
  Check(Managed.ExitCount = 2, 'decorator exits each time');
  Func.Free;
  Managed.Free;
  ToA.Free;
  ToB.Free;
  Err.Free;
  A.Free;
  B.Free;
end;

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

  TestRedirect;

  Probe.Free;
  Log.Free;

  TestGoldens;
  TestChdir;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
