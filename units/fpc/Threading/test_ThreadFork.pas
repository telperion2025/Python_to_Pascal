program test_ThreadFork;

{ What a fork does to Threading, thread-local objects with InitThread, and the
  old names of the methods. The program prints nothing but compares its lines
  with those of src/thread_fork_goldens.py, the same program in Python. On
  Windows there is no fork, and the lines begin with the locals. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyTypes, Json, StringX, ContextLib, Threading, Os,
  Warnings;

{$I thread_fork_goldens.inc}

type
  TReport = procedure;

  { the targets of the threads have to be methods }
  TTargets = class
  public
    procedure Holder;
    procedure Child;
    procedure Forker;
    procedure UseOne;
    procedure UseTwo;
    procedure Fails;
  end;

  TLoc = class(TThrLocal)
  private
    FStart: Integer;
  protected
    procedure InitThread; override;
    function PyClassName: string; override;
  public
    constructor CreateWith(Start: Integer);
  end;

var
  Lines: TStringList;
  Targets: TTargets;
  Loc: TLoc;
  InitFails: Boolean = False;
  InitCalls: Integer = 0;
  Held, GoOn: TThrEvent;
  Lock: TThrLock;
  Condition: TThrCondition;
  Worker, Unstarted, OldMain: TThrThread;

{ appends a line, with every address as ID }
procedure Log(const S: string);
var
  I, J: Integer;
  Text: string;
begin
  Text := '';
  I := 1;
  while I <= System.Length(S) do
  begin
    J := I;
    while (J <= System.Length(S)) and (S[J] in ['0'..'9']) do
      Inc(J);
    if J - I >= 6 then
      Text := Text + 'ID'
    else if J > I then
      Text := Text + Copy(S, I, J - I)
    else
    begin
      Text := Text + S[I];
      J := I + 1;
    end;
    I := J;
  end;
  Lines.Add(Text);
end;

function BoolText(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

procedure State(const Title: string);
var
  Me, T: TThrThread;
  Names: string;
begin
  Me := Threading.ThreadingCurrentThread;
  Log(Title);
  Log('current ' + Me.Repr + ' daemon ' + BoolText(Me.Daemon));
  Log('is main ' + BoolText(Me = Threading.ThreadingMainThread));
  Log('ident ' + BoolText(Me.Ident = Threading.ThreadingGetIdent));
  Names := '';
  for T in Threading.ThreadingEnumerate do
  begin
    if Names <> '' then
      Names := Names + ', ';
    Names := Names + T.Name;
  end;
  Log(Format('count %d: %s', [Threading.ThreadingActiveCount, Names]));
end;

procedure NewThread;
var
  T: TThrThread;
begin
  T := TThrThread.CreateTarget(@Targets.Child, 'child-thread');
  try
    T.Start;
    T.Join;
    Log('done ' + T.Repr);
  finally
    T.Free;
  end;
end;

{$IFDEF UNIX}
{ forks; the lines of the child come back through a pipe }
procedure InChild(Report: TReport);
var
  R, W, Pid, Status, I, Old: Integer;
  Data, Part: TByteArray;
  Text: string;
begin
  Os.OsPipe(R, W);
  Pid := Os.OsFork;
  if Pid = 0 then
  begin
    Os.OsClose(R);
    Lines.Clear;
    try
      Report();
    except
      on E: Exception do
        Log(E.ClassName + ': ' + E.Message);
    end;
    Lines.TrailingLineBreak := False;
    Text := Lines.Text;
    Data := nil;
    SetLength(Data, System.Length(Text));
    for I := 1 to System.Length(Text) do
      Data[I - 1] := Ord(Text[I]);
    Os.OsWrite(W, Data);
    Os.OsExit(7);
  end;
  Os.OsClose(W);
  Data := nil;
  repeat
    Part := Os.OsRead(R, 65536);
    Old := System.Length(Data);
    SetLength(Data, Old + System.Length(Part));
    for I := 0 to High(Part) do
      Data[Old + I] := Part[I];
  until Part = nil;
  Os.OsClose(R);
  Text := '';
  SetString(Text, PAnsiChar(Data), System.Length(Data));
  for Text in Text.Split([#10]) do
    Lines.Add(Text);
  Os.OsWaitpid(Pid, 0, Status);
  Log('exit ' + IntToStr(Os.OsWaitstatusToExitcode(Status)));
end;

procedure MainReport;
begin
  State('main forked');
  Log('worker ' + Worker.Repr + ' alive ' + BoolText(Worker.IsAlive));
  Worker.Join;
  Worker.Join(0.5);
  Log('unstarted ' + Unstarted.Repr + ' alive ' +
    BoolText(Unstarted.IsAlive));
  Log('lock ' + BoolText(Lock.Locked));
  Lock.AtForkReinit;
  Condition.AtForkReinit;
  Log('lock ' + BoolText(Lock.Locked) + ', taken ' +
    BoolText(Lock.Acquire(False)));
  Log('condition taken ' + BoolText(Condition.Acquire(False)));
  GoOn.AtForkReinit;
  Log('event ' + BoolText(GoOn.IsSet));
  NewThread;
  { the thread is gone, so this must not wait for it either }
  Worker.Free;
end;

procedure ForkInMain;
begin
  Worker := TThrThread.CreateTarget(@Targets.Holder, 'holder');
  Unstarted := TThrThread.Create('unstarted');
  Worker.Start;
  Held.Wait;
  State('before');
  InChild(@MainReport);
  GoOn.SetEvent;
  Worker.Join;
  State('after');
  FreeAndNil(Worker);
  FreeAndNil(Unstarted);
end;

procedure ThreadReport;
begin
  State('thread forked');
  Log('old main ' + OldMain.Repr + ' alive ' + BoolText(OldMain.IsAlive));
  OldMain.Join;
  NewThread;
end;

procedure ForkInThread;
var
  T: TThrThread;
begin
  OldMain := Threading.ThreadingMainThread;
  T := TThrThread.CreateTarget(@Targets.Forker, 'forker', tdTrue);
  T.Start;
  T.Join;
  T.Free;
end;

procedure DummyReport;
begin
  State('dummy forked');
  { its class shows in the repr }
  Log(Copy(Threading.ThreadingCurrentThread.Repr, 2, 11));
  NewThread;
end;

{ a thread that Threading did not start }
function DummyRun(P: Pointer): PtrInt;
var
  Me: TThrThread;
begin
  Result := 0;
  if P <> nil then
  begin
    Me := Threading.ThreadingCurrentThread;
    Log('dummy ' + Copy(Me.Repr, 2, 12) + ' daemon ' + BoolText(Me.Daemon));
  end;
  InChild(@DummyReport);
end;

procedure ForkInDummy;
var
  Handle: TThreadID;
begin
  Handle := BeginThread(@DummyRun, nil);
  WaitForThreadTerminate(Handle, 0);
  Handle := BeginThread(@DummyRun, Pointer(1));
  WaitForThreadTerminate(Handle, 0);
end;
{$ENDIF}

procedure TTargets.Holder;
begin
  Lock.Acquire;
  Condition.Acquire;
  Held.SetEvent;
  GoOn.Wait;
  Condition.Release;
  Lock.Release;
end;

procedure TTargets.Child;
begin
  Log('in ' + Threading.ThreadingCurrentThread.Name);
end;

procedure TTargets.Forker;
begin
  {$IFDEF UNIX}
  InChild(@ThreadReport);
  {$ENDIF}
end;

constructor TLoc.CreateWith(Start: Integer);
begin
  FStart := Start;
  inherited Create;
end;

procedure TLoc.InitThread;
begin
  Inc(InitCalls);
  Log('init ' + IntToStr(InitCalls));
  SetAttr('x', Json.JsonInt(FStart));
  if InitFails then
    raise EConvertError.Create('no start');
  SetAttr('y', Json.JsonInt(2));
end;

function TLoc.PyClassName: string;
begin
  Result := 'Loc';
end;

procedure UseLoc(const Title: string);
var
  X, Y: TJsonValue;
begin
  X := Loc.GetAttr('x');
  Y := Loc.GetAttr('y');
  Log(Format('%s x=%s y=%s', [Title, StringX.PythonReprOf(X),
    StringX.PythonReprOf(Y)]));
  Loc.SetAttr('x', Json.JsonInt(100));
  Loc.DelAttr('y');
  try
    Loc.GetAttr('y');
  except
    on E: EThreadingError do
      Log(E.Message);
  end;
end;

procedure TTargets.UseOne;
begin
  UseLoc('one');
end;

procedure TTargets.UseTwo;
begin
  UseLoc('two');
end;

procedure TTargets.Fails;
var
  I: Integer;
  X: Boolean;
begin
  InitFails := True;
  for I := 1 to 2 do
    try
      Loc.GetAttr('x');
    except
      on E: EConvertError do
        Log('ValueError ' + E.Message);
    end;
  InitFails := False;
  X := Loc.HasAttr('x');
  Log('has x ' + BoolText(X) + ', has z ' + BoolText(Loc.HasAttr('z')));
end;

procedure RunTarget(Target: TThrTarget);
var
  T: TThrThread;
begin
  T := TThrThread.CreateTarget(Target);
  T.Start;
  T.Join;
  T.Free;
end;

procedure LocalsWithInit;
var
  Plain: TThrLocal;
begin
  Loc := TLoc.CreateWith(5);
  Loc.SetAttr('x', Json.JsonInt(6));
  RunTarget(@Targets.UseOne);
  RunTarget(@Targets.UseTwo);
  RunTarget(@Targets.Fails);
  UseLoc('main');
  FreeAndNil(Loc);
  Plain := TThrLocal.Create;
  try
    Plain.GetAttr('none');
  except
    on E: EThreadingError do
      Log(E.Message);
  end;
  Plain.Free;
end;

procedure OldNames;
var
  T: TThrThread;
  Seen: TCatchWarnings;
  I: Integer;
begin
  T := TThrThread.Create('old');
  Seen := TCatchWarnings.CreateFilter(Warnings.DefaultWarnings, True,
    waAlways);
  Seen.Enter;
  try
    T.SetName('new');
    Log(T.GetName);
    T.SetDaemon(True);
    Log(BoolText(T.IsDaemon));
    for I := 0 to Seen.RecordCount - 1 do
      Log(Warnings.CategoryDisplayName(Seen.GetRecord(I).Category) + ': ' +
        Seen.GetRecord(I).Message);
  finally
    Seen.Exit(ContextLib.EmptyExcInfo);
    Seen.Free;
    T.Free;
  end;
end;

var
  First, I, Failed: Integer;
  Want: string;
begin
  Lines := TStringList.Create;
  Targets := TTargets.Create;
  Held := TThrEvent.Create;
  GoOn := TThrEvent.Create;
  Lock := TThrLock.Create;
  Condition := TThrCondition.Create;
  First := 0;
  {$IFDEF UNIX}
  ForkInMain;
  ForkInThread;
  ForkInDummy;
  {$ELSE}
  while FORK_LINES[First] <> 'init 1' do
    Inc(First);
  {$ENDIF}
  LocalsWithInit;
  OldNames;
  Failed := 0;
  for I := First to High(FORK_LINES) do
  begin
    Want := FORK_LINES[I];
    if (I - First < Lines.Count) and (Lines[I - First] = Want) then
      Continue;
    Inc(Failed);
    WriteLn('FAIL line ', I, ' want ', Want);
    if I - First < Lines.Count then
      WriteLn('  got ', Lines[I - First]);
  end;
  if Lines.Count <> System.Length(FORK_LINES) - First then
    Inc(Failed);
  WriteLn(Lines.Count, ' lines, ', Failed, ' failed');
  Condition.Free;
  Lock.Free;
  GoOn.Free;
  Held.Free;
  Targets.Free;
  Lines.Free;
  if Failed > 0 then
    Halt(1);
end.
