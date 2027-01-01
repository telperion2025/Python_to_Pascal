{ The steps of test_Tkinter and test_TkTix: what they write down, and how it
  is compared. test_Tkinter explains the steps. }

type
  THooks = class
    procedure Report(ARoot: Tkinter.TTk; E: Exception);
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

procedure THooks.Report(ARoot: Tkinter.TTk; E: Exception);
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
{$IFDEF TEST_TIX}
{$I tix_steps.inc}
{$ELSE}
{$I tkinter_steps.inc}
{$ENDIF}

procedure Open(const Title: string);
begin
  Section := Title;
  FreeAndNil(Root);
  Root := {$IFDEF TEST_TIX}TkTix.{$ENDIF}TTk.Create;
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

{ True for the system that the steps were recorded on }
function StepsFit: Boolean;
begin
  Result := (Root.WindowingSystem = 'x11') and
    (Root.Tk.GetVar('tk_patchLevel').AsStr = '8.6.14') and
    (Root.WinfoScreenWidth = 1280) and (Root.WinfoScreenHeight = 1024);
end;
