program test_Tkinter;

{ Tests of the units in this directory.

  tkinter_steps.inc has steps in Pascal, each with the Python line that it
  stands for and what CPython 3.12.3 with Tk 8.6.14 on Linux (X11) did for
  that line: the commands that Tcl got, what handlers printed, and the
  result. src/tkinter_goldens.py recorded these texts.
  Traces of Tcl write the commands down, in both languages.

  In the texts, numbers that differ from run to run are taken out: the
  names of callbacks are <cb>, identifiers of after end at the #, and a
  place that depends on the size of a text is +#.

  The steps need X11 with a screen of 1280x1024 and no window manager, and
  Tk 8.6.14, for other versions word messages differently:
    xvfb-run -s "-screen 0 1280x1024x24" ./test_Tkinter
  Elsewhere the program tests what it can: on another system a few windows,
  and without a display or Tk nothing but the functions for values. With
  TKINTER_TEST_REQUIRED=1 in the environment a missing display is an
  error. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

uses
  {$ifdef unix}cthreads,{$endif}
  {$ifdef unix}BaseUnix,{$endif}
  Classes, SysUtils, PyTypes, PyErrors, Json, TestKit, TclTk, Tkinter,
  TkTtk, TkConstants, TkFont, TkCommonDialog, TkMessageBox, TkColorChooser,
  TkDialog, TkFileDialog, TkSimpleDialog, TkScrolledText, TkDnd;

type
  THooks = class
    procedure Report(ARoot: TTk; E: Exception);
  end;

var
  Root: TTk = nil;
  Hooks: THooks;
  { what handlers wrote, and the result of the step }
  Notes, Outcome: string;
  Section: string;

{ ---- Results as text, as the recording program writes them ---- }

function Text(const S: string): string;
begin
  Result := S;
  if S = '' then
    Result := '''''';
end;

function Text(const V: TTkValue): string;
var
  N: Integer;
begin
  case V.Kind of
    tvTuple:
      begin
        Result := '';
        for N := 0 to High(V.Items) do
        begin
          if N > 0 then
            Result := Result + ', ';
          Result := Result + Text(V.Items[N]);
        end;
        Result := '(' + Result + ')';
      end;
    tvDict:
      begin
        Result := '';
        for N := 0 to V.Count - 1 do
        begin
          if N > 0 then
            Result := Result + ', ';
          Result := Result + V.KeyAt(N) + ': ' + Text(V.ValueAt(N));
        end;
        Result := '{' + Result + '}';
      end;
    tvNone: Result := 'None';
  else
    Result := Text(V.AsStr);
  end;
end;

procedure R(const V: string);
begin
  Outcome := Text(V);
end;

procedure R(const V: TTkValue);
begin
  Outcome := Text(V);
end;

procedure R(V: Int64);
begin
  Outcome := IntToStr(V);
end;

procedure R(V: Double);
begin
  Outcome := PythonFloatRepr(V);
end;

procedure R(V: Boolean);
begin
  Outcome := BoolToStr(V, 'True', 'False');
end;

procedure R(V: TTkObject);
begin
  if V <> nil then
    Outcome := V.TclName
  else
    Outcome := 'None';
end;

procedure R(const V: TStringArray);
begin
  Outcome := Text(TTkValue(V));
end;

procedure R(const V: TIntArray);
var
  T: TTkValue;
  N: Integer;
begin
  T := TkTuple([]);
  SetLength(T.Items, Length(V));
  for N := 0 to High(V) do
    T.Items[N] := V[N];
  Outcome := Text(T);
end;

procedure R(const V: TDoubleArray);
var
  T: TTkValue;
  N: Integer;
begin
  T := TkTuple([]);
  SetLength(T.Items, Length(V));
  for N := 0 to High(V) do
    T.Items[N] := V[N];
  Outcome := Text(T);
end;

procedure R(const V: TMiscArray);
var
  T: TTkValue;
  N: Integer;
begin
  T := TkTuple([]);
  SetLength(T.Items, Length(V));
  for N := 0 to High(V) do
    T.Items[N] := V[N].TclName;
  Outcome := Text(T);
end;

procedure Note(const S: string);
begin
  if Notes <> '' then
    Notes := Notes + '; ';
  Notes := Notes + S;
end;

procedure Err(E: Exception);
begin
  if E is EPyError then
    Outcome := '!' + EPyError(E).PyName + ': ' + E.Message
  else
    Outcome := '!' + E.ClassName + ': ' + E.Message;
end;

{ ---- Handlers of the steps ---- }

procedure THooks.Report(ARoot: TTk; E: Exception);
begin
  Note('error in a handler: ' + E.Message);
end;

procedure Cb;
begin
  Note('cb');
end;

procedure CbArgs(const Args: array of TTkValue);
begin
  Note('cbargs ' + Text(TkTuple(Args)));
end;

function Ret(const Args: array of TTkValue): TTkValue;
begin
  if Length(Args) > 0 then
    Note('too many arguments');
  Result := 'returned';
end;

procedure OnEvent(Event: TTkEvent);
begin
  Note('ev ' + Event.EventRepr + ' ' + Event.Widget.TclName);
end;

function CheckText(const Args: array of TTkValue): TTkValue;
begin
  Note('check ' + Args[0].AsStr + ' ' + Args[1].AsStr);
  Result := Pos('x', Args[0].AsStr) = 0;
end;

{ runs a script that is not written down }
procedure Quiet(const Script: string);
begin
  Root.Tk.Eval('set quiet 1; ' + Script + '; set quiet 0');
end;

const
  FindTop = 'foreach w [winfo children .] {if {[winfo class $w] eq ' +
    '"Toplevel"} {set d $w}}; ';

procedure Press;
begin
  Quiet(FindTop + '$d.!frame.entry delete 0 end; ' +
    '$d.!frame.entry insert 0 42; $d.!frame2.!button invoke');
end;

procedure Escape;
begin
  Quiet(FindTop + '$d.!frame2.!button2 invoke');
end;

procedure CloseSimple;
begin
  Quiet(FindTop + '$d.!frame.!button2 invoke');
end;

{ ---- Steps ---- }

type
  TStepProc = procedure;

procedure Open(const Title: string); forward;
procedure Step(const Python, Expected: string); forward;

{ the constant Recorder, a procedure for each section, and StepProcs }
{$I tkinter_steps.inc}

procedure Open(const Title: string);
begin
  Section := Title;
  FreeAndNil(Root);
  Root := TTk.Create;
  Root.OnCallbackException := @Hooks.Report;
  Root.Tk.Eval(Recorder);
  Notes := '';
end;

function IsWordChar(C: Char): Boolean;
begin
  Result := C in ['A'..'Z', 'a'..'z', '0'..'9', '_'];
end;

{ takes the numbers out that differ from run to run }
function Normal(const S: string): string;
var
  N, M: Integer;
begin
  Result := '';
  N := 1;
  while N <= Length(S) do
  begin
    M := N;
    if (N = 1) or not IsWordChar(S[N - 1]) then
      while (M <= Length(S)) and (S[M] in ['0'..'9']) do
        Inc(M);
    if (M > N) and (Copy(S, M, 8) = 'callback') then
    begin
      Result := Result + '<cb>';
      N := M + 8;
    end
    else if (Copy(S, N, 1) = '+') and (Pos('wm geometry .!',
      Copy(S, LastDelimiter(';', Copy(S, 1, N)) + 1, 16)) > 0) then
    begin
      { the size of the text decides the place of a dialog }
      Result := Result + '+#';
      while (N <= Length(S)) and (S[N] in ['0'..'9', '+']) do
        Inc(N);
    end
    else if (Copy(S, N, 6) = 'after#') or
      ((Copy(S, N, 2) = '0x') and ((N = 1) or not IsWordChar(S[N - 1])))
    then
    begin
      M := 2 + 4 * Ord(S[N] = 'a');
      Result := Result + Copy(S, N, M);
      Inc(N, M);
      while (N <= Length(S)) and (S[N] in ['0'..'9', 'a'..'f']) do
        Inc(N);
    end
    else
    begin
      case S[N] of
        '\': Result := Result + '\\';
        #10: Result := Result + '\n';
      else
        Result := Result + S[N];
      end;
      Inc(N);
    end;
  end;
end;

{ Pascal's types have no None: '', an empty array, nil, False and -1 stand
  for it. An empty result of Tcl is dropped by a procedure and an empty
  array for a type of array, and 0 and 1 may be a Boolean. }
function SameOutcome(const Expected, Actual: string): Boolean;
begin
  Result := (Expected = Actual) or
    ((Expected = '1') and (Actual = 'True')) or
    ((Expected = '0') and (Actual = 'False'));
  if (Expected = 'None') or (Expected = '''''') or (Expected = '()') then
    Result := Result or (Actual = 'nothing') or (Actual = '''''') or
      (Actual = '()');
  if Expected = 'None' then
    Result := Result or (Actual = '-1') or (Actual = 'False');
end;

procedure Step(const Python, Expected: string);
var
  Lines: TStringArray;
  Line, Actual, Res: string;
  P: Integer;
begin
  if Root.Alive then
  begin
    Lines := Root.Tk.SplitStrings(Root.Tk.Eval('set quiet 1; set x $log; ' +
      'set log {}; set quiet 0; set x'));
    for Line in Lines do
      Note(Line);
  end;
  Actual := Normal(Notes);
  Res := Normal(Outcome);
  P := Length(Expected);
  while Copy(Expected, P, 4) <> ' => ' do
    Dec(P);
  if (Copy(Expected, 1, P - 1) = Actual) and
    SameOutcome(Copy(Expected, P + 4, MaxInt), Res) then
    Check(True, Python)
  else
    CheckStr(Expected, Actual + ' => ' + Res, Section + ': ' + Python);
  Notes := '';
  Outcome := 'nothing';
end;

procedure RunSteps;
var
  P: TStepProc;
begin
  Outcome := 'nothing';
  for P in StepProcs do
    try
      P();
    except
      on E: Exception do
      begin
        Err(E);
        Check(False, Section + ' ended with ' + Outcome);
        Outcome := 'nothing';
      end;
    end;
  FreeAndNil(Root);
end;

{ ---- Without a window ---- }

procedure TestValues;
var
  V, D: TTkValue;
  Failed: string;
begin
  V := TkTuple(['a', 2, 2.5, True, TkNone]);
  CheckInt(5, V.Count, 'Count of a tuple');
  CheckStr('a', V[0], 'an item becomes a string');
  CheckInt(2, V[1].AsInt, 'AsInt');
  CheckStr('2.5', V[2].AsStr, 'str of a float');
  CheckStr('True', V[3].AsStr, 'str of a Boolean');
  Check(V[4].IsNone, 'TkNone');
  D := TkDict(['one', 1, 'two', 'zwei']);
  CheckInt(2, D.Count, 'Count of a dict');
  Check(D.HasKey('two') and not D.HasKey('three'), 'HasKey');
  D.Put('one', 11);
  D.Remove('two');
  CheckStr('{one: 11}', Text(D), 'Put and Remove');
  CheckInt(1, TkCnfMerge(['one', 1]).Count, 'TkCnfMerge of a pair');
  Check(not TTkValue('').AsBool and TTkValue('0').AsBool and
    not TTkValue(0).AsBool, 'AsBool is the truth of Python');
  Failed := '';
  try
    TkCnfMerge(['odd']);
  except
    on E: Exception do
      Failed := E.ClassName;
  end;
  Check(Failed <> '', 'a name without a value is an error');
  { goldens of tkinter._join, _stringify and _flatten are among the steps }
  CheckStr('a {b c} {} 3', TkJoin(TkTuple(['a', 'b c', '', 3])), 'TkJoin');
  CheckStr('left', TK_LEFT, 'TkConstants');
  CheckInt(1, TK_YES, 'YES is 1');
  Root := nil;
end;

{ ---- With windows, on each system ---- }

function HaveDisplay: Boolean;
begin
  {$if defined(unix) and not defined(darwin)}
  if GetEnvironmentVariable('DISPLAY') = '' then
    Exit(False);
  {$endif}
  try
    Root := TTk.Create;
    Result := True;
  except
    on E: ETclError do
    begin
      WriteLn('Tk: ', E.Message);
      Result := False;
    end;
  end;
end;

{ True for the system that the steps were recorded on }
function StepsFit: Boolean;
begin
  Result := (Root.WindowingSystem = 'x11') and
    (Root.Tk.GetVar('tk_patchLevel').AsStr = '8.6.14') and
    (Root.WinfoScreenWidth = 1280) and (Root.WinfoScreenHeight = 1024);
end;

procedure NoWindows(const Why: string);
begin
  WriteLn('No windows tested: ', Why, '.');
  Check(GetEnvironmentVariable('TKINTER_TEST_REQUIRED') <> '1',
    'windows can be tested');
end;

type
  { a program with a counter }
  TClicker = class
    Count: Integer;
    Seen: string;
    Entry: TkTtk.TEntry;
    procedure Click;
    procedure Fail;
    procedure Caught(ARoot: TTk; E: Exception);
    procedure Stop;
  end;

  { a dialog of its own }
  TNameDialog = class(TDialog)
  private
    FName: Tkinter.TEntry;
  protected
    function Body(AMaster: Tkinter.TFrame): TMisc; override;
    function Validate: Boolean; override;
    procedure Apply; override;
  public
    Tries: Integer;
  end;

  { drags itself }
  TDragSource = class(TDndSource)
    Log: string;
    procedure DndEnd(Target: TDndTarget; Event: TTkEvent); override;
  end;

  TDropTarget = class(TDndTarget)
    Log: string;
    procedure DndEnter(Source: TDndSource; Event: TTkEvent); override;
    procedure DndMotion(Source: TDndSource; Event: TTkEvent); override;
    procedure DndLeave(Source: TDndSource; Event: TTkEvent); override;
    procedure DndCommit(Source: TDndSource; Event: TTkEvent); override;
    function Accept(Source: TDndSource; Event: TTkEvent): TDndTarget;
  end;

var
  Source: TDragSource;

procedure TClicker.Click;
begin
  Inc(Count);
end;

procedure TClicker.Fail;
begin
  raise EPyValueError.Create('wrong');
end;

procedure TClicker.Caught(ARoot: TTk; E: Exception);
begin
  Seen := E.Message;
end;

procedure TClicker.Stop;
begin
  Root.Quit;
end;

function TNameDialog.Body(AMaster: Tkinter.TFrame): TMisc;
begin
  FName := Tkinter.TEntry.Create(AMaster);
  FName.Pack;
  After(50, @Ok);
  Result := FName;
end;

function TNameDialog.Validate: Boolean;
begin
  Inc(Tries);
  Result := Tries > 1;
  if not Result then
  begin
    FName.Insert(0, 'Ada');
    After(50, @Ok);
  end;
end;

procedure TNameDialog.Apply;
begin
  Value := FName.Get;
end;

procedure TDragSource.DndEnd(Target: TDndTarget; Event: TTkEvent);
begin
  Log := Log + 'end' + BoolToStr(Target <> nil, '+', '-');
end;

procedure TDropTarget.DndEnter(Source: TDndSource; Event: TTkEvent);
begin
  Log := Log + 'enter ';
end;

procedure TDropTarget.DndMotion(Source: TDndSource; Event: TTkEvent);
begin
  Log := Log + 'motion ';
end;

procedure TDropTarget.DndLeave(Source: TDndSource; Event: TTkEvent);
begin
  Log := Log + 'leave ';
end;

procedure TDropTarget.DndCommit(Source: TDndSource; Event: TTkEvent);
begin
  Log := Log + 'commit ';
end;

function TDropTarget.Accept(Source: TDndSource;
  Event: TTkEvent): TDndTarget;
begin
  Result := Self;
end;

procedure StartDrag(Event: TTkEvent);
begin
  Check(DndStart(Source, Event) <> nil, 'DndStart');
  Check(DndStart(Source, Event) = nil, 'one drag at a time');
end;

procedure TestDnd;
var
  A, B: Tkinter.TLabel;
  Target: TDropTarget;
  X: Integer;
begin
  A := Tkinter.TLabel.Create(Root, ['text', 'drag']);
  B := Tkinter.TLabel.Create(Root, ['text', 'drop']);
  A.Place(['x', 0, 'y', 0, 'width', 50, 'height', 30]);
  B.Place(['x', 60, 'y', 0, 'width', 50, 'height', 30]);
  Root.Geometry('200x100+50+50');
  Root.Update;
  Source := TDragSource.Create;
  Target := TDropTarget.Create;
  SetDndAccept(B, @Target.Accept);
  A.Bind('<ButtonPress>', @StartDrag);
  A.EventGenerate('<ButtonPress-1>', ['x', 5, 'y', 5]);
  CheckStr('hand2', A['cursor'].AsStr, 'the cursor of a drag');
  { events that Tk makes have no place on the screen of their own }
  X := B.WinfoRootX - A.WinfoRootX;
  A.EventGenerate('<Motion>', ['x', X + 5, 'y', 5, 'rootx',
    B.WinfoRootX + 5, 'rooty', B.WinfoRootY + 5, 'state', '256']);
  A.EventGenerate('<Motion>', ['x', X + 6, 'y', 5, 'rootx',
    B.WinfoRootX + 6, 'rooty', B.WinfoRootY + 5, 'state', '256']);
  A.EventGenerate('<ButtonRelease-1>', ['x', X + 6, 'y', 5, 'state',
    '256']);
  CheckStr('enter motion commit ', Target.Log, 'what the target gets');
  CheckStr('end+', Source.Log, 'what the source gets');
  CheckStr('', A['cursor'].AsStr, 'the cursor after a drag');
  SetDndAccept(B, nil);
  Target.Free;
  Source.Free;
end;

type
  TSetter = class(TThread)
    Variable: TStringVar;
    Error: string;
    procedure Execute; override;
  end;

procedure TSetter.Execute;
begin
  try
    Variable.SetValue('from a thread');
  except
    on E: Exception do
      Error := E.Message;
  end;
end;

var
  Profiles: string = '';

procedure Profile(ARoot: TTk; const AFileName: string);
begin
  Check(ARoot.Alive, 'the window exists when a profile runs');
  Profiles := Profiles + ExtractFileName(AFileName) + ' ';
end;

{ a profile in Python, next to those in Tcl }
procedure TestProfile;
var
  Name: string;
  R: TTk;
begin
  Name := IncludeTrailingPathDelimiter(GetEnvironmentVariable('HOME'));
  if Name = PathDelim then
    Name := '';
  Name := Name + '.Pythontopascaltest' + IntToStr(GetProcessID) + '.py';
  with TStringList.Create do
    try
      try
        SaveToFile(Name);
      except
        { the folder can't be written to }
        on EStreamError do
          Exit;
      end;
    finally
      Free;
    end;
  try
    TkProfileHook := @Profile;
    R := TTk.Create('', 'test', ChangeFileExt(Copy(ExtractFileName(Name),
      2, MaxInt), ''));
    R.Free;
    CheckStr(ExtractFileName(Name) + ' ', Profiles, 'TkProfileHook');
  finally
    TkProfileHook := nil;
    SysUtils.DeleteFile(Name);
  end;
end;

{$ifdef unix}
var
  Ends: TFilDes;

procedure TypeLine;
const
  LINE: string = 'typed'#10;
begin
  FpWrite(Ends[1], PAnsiChar(LINE)^, Length(LINE));
end;

{ a program that waits for a line still answers its windows }
procedure TestInput;
var
  Old: LongInt;
begin
  FpPipe(Ends);
  Old := FpDup(0);
  FpDup2(Ends[0], 0);
  Root.After(50, @TypeLine);
  CheckStr('typed', TkInput, 'TkInput');
  { at the end of the input }
  FpClose(Ends[1]);
  TkEventHook;
  Check(EOF(Input), 'TkEventHook returns at the end of the input');
  FpDup2(Old, 0);
  FpClose(Old);
  FpClose(Ends[0]);
end;
{$endif}

procedure TestWindows;
var
  C: TClicker;
  B: TkTtk.TButton;
  V: TStringVar;
  L: Tkinter.TLabel;
  D: TNameDialog;
  T: TSetter;
  P, Q: TPhotoImage;
  Name: string;
begin
  FreeAndNil(Root);
  Root := TTk.Create;
  C := TClicker.Create;
  Root.OnCallbackException := @C.Caught;
  B := TkTtk.TButton.Create(Root, ['text', 'Push', 'command', @C.Click]);
  B.Pack;
  V := TStringVar.Create(Root, 'Gr'#$C3#$BC#$C3#$9F'e');
  L := Tkinter.TLabel.Create(Root, ['textvariable', V]);
  L.Pack;
  Root.Update;
  B.Invoke;
  B.Invoke;
  CheckInt(2, C.Count, 'a button calls a method');
  CheckStr(V.Get, L['text'].AsStr, 'a label shows its variable');
  B.Configure(['command', @C.Fail]);
  B.Invoke;
  CheckStr('wrong', C.Seen, 'OnCallbackException');

  { MainLoop, After and another thread }
  T := TSetter.Create(True);
  T.Variable := V;
  T.Start;
  Root.After(300, @C.Stop);
  Root.MainLoop;
  T.WaitFor;
  CheckStr('', T.Error, 'a thread sets a variable');
  CheckStr('from a thread', L['text'].AsStr, 'the label shows that');
  T.Free;

  { a handler may destroy its widget }
  B.Configure(['command', @B.DestroyWidget]);
  B.Invoke;
  Check(not B.Alive, 'DestroyWidget in its own handler');

  D := TNameDialog.Create(Root, 'Name');
  CheckStr('Ada', D.Value.AsStr, 'a dialog and its Value');
  CheckInt(2, D.Tries, 'Validate keeps the dialog open');
  D.Free;

  P := TPhotoImage.Create(Root, ['width', 3, 'height', 2]);
  P.Put('#102030', [0, 0, 3, 2]);
  Name := GetTempFileName;
  P.WriteFile(Name, 'png');
  Q := TPhotoImage.Create(Root, ['file', Name]);
  CheckStr('(16, 32, 48)', '(' + IntToStr(Q.Get(2, 1)[0]) + ', ' +
    IntToStr(Q.Get(2, 1)[1]) + ', ' + IntToStr(Q.Get(2, 1)[2]) + ')',
    'a PNG file, written and read');
  SysUtils.DeleteFile(Name);
  Check(TFont.Create(Root, ['size', 20]).Measure('MM') > 10,
    'Measure of a font');
  if Root.WindowingSystem = 'x11' then
    TestDnd;
  {$ifdef unix}
  TestInput;
  {$endif}
  FreeAndNil(Root);
  TestProfile;
  C.Free;
end;

begin
  Hooks := THooks.Create;
  TestValues;
  if not TclTkAvailable then
    NoWindows('Tcl/Tk is not installed')
  else if not HaveDisplay then
    NoWindows('there is no display')
  else
  begin
    if StepsFit then
      RunSteps
    else
      WriteLn('The recorded steps need Tk 8.6.14 on X11 with a screen ' +
        'of 1280x1024; skipped.');
    TestWindows;
  end;
  Hooks.Free;
  Halt(TestFinish);
end.
