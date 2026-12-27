unit TimeIt;

{ TimeIt - Pascal port of Python's timeit module
  (subset).

  Ported from CPython 3.12 Lib/timeit.py documented
  behaviour: the Timer class (setup run once untimed,
  stmt run exactly 'number' times between two timer
  readings), repeat(), and autorange() with the
  1, 2, 5 x 10^k sequence and optional callback, plus
  the module-level timeit()/repeat() conveniences. The
  default timer is CLOCK_MONOTONIC via libc. Checked against
  1200 goldens recorded from CPython 3.12.13 with callable
  stmt/setup over a scripted clock (src/timeit_goldens.py):
  timeit/repeat/autorange results, callback sequences and
  exceptions from stmt.

  Documented gaps and adaptations:
  - Statements are method pointers (TStmtProc), not
    source strings: there is no code-string compilation
    or exec namespace model. A nil stmt/setup means the
    CPython default 'pass'.
  - The collector that is off during a measurement, and on
    again afterwards if it was, is the one of the unit Gc.
  - The command line "python -m timeit" is TimeItOutput and
    TimeItMain. There is no Python source to run, so a function
    of the program says what the text of a statement stands for.
    Of a failing statement it shows the last line of the traceback. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyIO;

type
  ETimeItError = class(Exception);

  TTimeResultArray = array of Double;

  TStmtProc = procedure of object;
  TTimerFunc = function: Double of object;
  TRangeCallback = procedure(Number: Int64;
    TimeTaken: Double) of object;

  { The routine that the text of a statement or of a setup stands for }
  TStatementFunc = function(const Source: string): TStmtProc of object;

  TTimer = class
  private
    FStmt: TStmtProc;
    FSetup: TStmtProc;
    FTimer: TTimerFunc;
  public
    constructor Create(Stmt: TStmtProc = nil;
      Setup: TStmtProc = nil;
      TimerFunc: TTimerFunc = nil);
    function TimeIt(Number: Int64 = 1000000): Double;
    function RepeatTimes(RepeatCount: Int64 = 5;
      Number: Int64 = 1000000): TTimeResultArray;
    function AutoRange(out Number: Int64;
      CallBack: TRangeCallback = nil): Double;
    { print_exc(): prints the exception that is being handled, with its
      traceback, to Dest or else to standard error }
    procedure PrintExc(Dest: TTextIOBase = nil);
  private
    function CallTimer: Double;
  end;

function DefaultTimer: Double;

function TimeitStmt(Stmt: TStmtProc;
  Setup: TStmtProc = nil;
  TimerFunc: TTimerFunc = nil;
  Number: Int64 = 1000000): Double;
function RepeatStmt(Stmt: TStmtProc;
  Setup: TStmtProc = nil;
  TimerFunc: TTimerFunc = nil;
  RepeatCount: Int64 = 5;
  Number: Int64 = 1000000): TTimeResultArray;

{ main(), the command line: what it writes to standard output, in ErrorText
  what goes to standard error, and the exit status. Statement gives the
  routines of the statement and the setup; it is not asked for 'pass'.
  TimerFunc is a clock in place of the one that the options choose. A number
  that is none is an EPyValueError. }
function TimeItOutput(const Args: array of string;
  Statement: TStatementFunc; out ErrorText: string; out ExitCode: Integer;
  TimerFunc: TTimerFunc = nil): string;
{ main() itself; it ends the program after an error }
procedure TimeItMain(Statement: TStatementFunc);

implementation

uses
  PyErrors, Gc, GetOptX, StringX, FormatX, TimeX, Traceback;

{$IFDEF WINDOWS}
{ the count of a fast clock, and how often it counts in a second }
function QueryPerformanceCounter(out Count: Int64): LongBool;
  stdcall; external 'kernel32.dll';
function QueryPerformanceFrequency(out Freq: Int64): LongBool;
  stdcall; external 'kernel32.dll';

{ perf_counter(): seconds from a clock that never goes back }
function DefaultTimer: Double;
var
  C, F: Int64;
begin
  { no such clock: 0 }
  if not QueryPerformanceFrequency(F) or (F = 0) or
    not QueryPerformanceCounter(C) then
    Exit(0);
  Result := C / F;
end;
{$ELSE}
type
  { struct timespec of C, 64-bit }
  TTimespec = record
    Sec: Int64;
    Nsec: Int64;
  end;

{ time by one of the clocks of the system }
function libc_clock_gettime(Clk: Integer;
  TS: Pointer): Integer; cdecl;
  external 'c' name 'clock_gettime';

{ perf_counter(): seconds from a clock that never goes back }
function DefaultTimer: Double;
var
  TS: TTimespec;
begin
{$ifdef darwin}
  { number 6 is CLOCK_MONOTONIC on macOS }
  if libc_clock_gettime(6, @TS) <> 0 then
{$else}
  { and 1 on Linux }
  if libc_clock_gettime(1, @TS) <> 0 then
{$endif}
    Exit(0);
  Result := Double(TS.Sec) + Double(TS.Nsec) * 1.0E-9;
end;
{$ENDIF}

{ nil for Stmt or Setup means there is nothing to do }
constructor TTimer.Create(Stmt: TStmtProc;
  Setup: TStmtProc; TimerFunc: TTimerFunc);
begin
  inherited Create;
  FStmt := Stmt;
  FSetup := Setup;
  FTimer := TimerFunc;
end;

{ read the clock }
function TTimer.CallTimer: Double;
begin
  { none given: the usual one }
  if TMethod(FTimer).Code = nil then
    Exit(DefaultTimer);
  Result := FTimer();
end;

{ timeit(): seconds for Number calls of the statement }
function TTimer.TimeIt(Number: Int64): Double;
var
  T0, T1: Double;
  I: Int64;
  WasOn: Boolean;
begin
  { no collection may fall into the measurement }
  WasOn := Gc.GcIsEnabled;
  Gc.GcDisable;
  try
    { the preparation is not timed }
    if TMethod(FSetup).Code <> nil then
      FSetup();
    T0 := CallTimer();
    if TMethod(FStmt).Code <> nil then
      for I := 1 to Number do
        FStmt();
    T1 := CallTimer();
    Result := T1 - T0;
  finally
    if WasOn then
      Gc.GcEnable;
  end;
end;

{ repeat(): measure several times }
function TTimer.RepeatTimes(RepeatCount: Int64;
  Number: Int64): TTimeResultArray;
var
  I: Int64;
begin
  Result := nil;
  { range() of a negative number is empty }
  if RepeatCount <= 0 then
    Exit;
  SetLength(Result, RepeatCount);
  for I := 0 to RepeatCount - 1 do
    Result[I] := TimeIt(Number);
end;

{ autorange(): find a number of calls that takes at least 0.2 seconds }
function TTimer.AutoRange(out Number: Int64;
  CallBack: TRangeCallback): Double;
var
  I, J, N: Int64;
  Taken: Double;
begin
  I := 1;
  { try 1, 2, 5, 10, 20, 50 and so on }
  while True do
  begin
    for J := 1 to 3 do
    begin
      if J = 1 then
        N := I
      else if J = 2 then
        N := I * 2
      else
        N := I * 5;
      Taken := TimeIt(N);
      { tell the caller about each try }
      if TMethod(CallBack).Code <> nil then
        CallBack(N, Taken);
      { long enough }
      if Taken >= 0.2 then
      begin
        Number := N;
        Exit(Taken);
      end;
    end;
    I := I * 10;
  end;
end;

procedure TTimer.PrintExc(Dest: TTextIOBase);
begin
  Traceback.PrintExc(NoLimit, Dest);
end;

{ the same without an object, as timeit.timeit() }
function TimeitStmt(Stmt: TStmtProc;
  Setup: TStmtProc; TimerFunc: TTimerFunc;
  Number: Int64): Double;
var
  T: TTimer;
begin
  T := TTimer.Create(Stmt, Setup, TimerFunc);
  try
    Result := T.TimeIt(Number);
  finally
    T.Free;
  end;
end;

{ and as timeit.repeat() }
function RepeatStmt(Stmt: TStmtProc;
  Setup: TStmtProc; TimerFunc: TTimerFunc;
  RepeatCount: Int64; Number: Int64): TTimeResultArray;
var
  T: TTimer;
begin
  T := TTimer.Create(Stmt, Setup, TimerFunc);
  try
    Result := T.RepeatTimes(RepeatCount, Number);
  finally
    T.Free;
  end;
end;

{ ---- main ---- }

const
  { the docstring of timeit.py, which -h prints }
  DOC =
    'Tool for measuring execution time of small code snippets.'#10 +
    #10 +
    'This module avoids a number of common traps for measuring execution'#10 +
    'times.  See also Tim Peters'' introduction to the Algorithms ' +
    'chapter in'#10 +
    'the Python Cookbook, published by O''Reilly.'#10 +
    #10 +
    'Library usage: see the Timer class.'#10 +
    #10 +
    'Command line usage:'#10 +
    '    python timeit.py [-n N] [-r N] [-s S] [-p] [-h] [--] [statement]'#10 +
    #10 +
    'Options:'#10 +
    '  -n/--number N: how many times to execute ''statement'' ' +
    '(default: see below)'#10 +
    '  -r/--repeat N: how many times to repeat the timer (default 5)'#10 +
    '  -s/--setup S: statement to be executed once initially ' +
    '(default ''pass'').'#10 +
    '                Execution time of this setup statement is NOT timed.'#10 +
    '  -p/--process: use time.process_time() (default is ' +
    'time.perf_counter())'#10 +
    '  -v/--verbose: print raw timing results; repeat for more ' +
    'digits precision'#10 +
    '  -u/--unit: set the output time unit (nsec, usec, msec, or sec)'#10 +
    '  -h/--help: print this usage message and exit'#10 +
    '  --: separate options from statement, use when statement ' +
    'starts with -'#10 +
    '  statement: statement to be timed (default ''pass'')'#10 +
    #10 +
    'A multi-line statement may be given by specifying each line as a'#10 +
    'separate argument; indented lines are possible by enclosing an'#10 +
    'argument in quotes and using leading spaces.  Multiple -s ' +
    'options are'#10 +
    'treated similarly.'#10 +
    #10 +
    'If -n is not given, a suitable number of loops is ' +
    'calculated by trying'#10 +
    'increasing numbers from the sequence 1, 2, 5, 10, 20, 50, ' +
    '... until the'#10 +
    'total time is at least 0.2 seconds.'#10 +
    #10 +
    'Note: there is a certain baseline overhead associated with ' +
    'executing a'#10 +
    'pass statement.  It differs between versions.  The code ' +
    'here doesn''t try'#10 +
    'to hide it, but you should be aware of it.  The baseline ' +
    'overhead can be'#10 +
    'measured by invoking the program without arguments.'#10 +
    #10 +
    'Classes:'#10 +
    #10 +
    '    Timer'#10 +
    #10 +
    'Functions:'#10 +
    #10 +
    '    timeit(string, string) -> float'#10 +
    '    repeat(string, string) -> list'#10 +
    '    default_timer() -> float'#10 +
    #10;

  DEFAULT_REPEAT = 5;

  UNIT_NAMES: array[0..3] of string = ('sec', 'msec', 'usec', 'nsec');
  UNIT_SCALES: array[0..3] of Double = (1.0, 1E-3, 1E-6, 1E-9);

type
  TTimeItCommand = class
    Text: string;
    { significant digits of the times }
    Precision: Integer;
    { index into UNIT_NAMES, -1 for None }
    TimeUnit: Integer;
    function ProcessTime: Double;
    procedure OnRange(Number: Int64; TimeTaken: Double);
    function FormatTime(Dt: Double): string;
  end;

{ format(X, '.Ng') }
function General(X: Double; Precision: Integer): string;
begin
  Result := FormatX.FormatFloatGeneral(X, Precision, False, False);
end;

{ the time the processor worked for this program, without waiting }
function TTimeItCommand.ProcessTime: Double;
begin
  Result := TimeX.ProcessTime;
end;

{ one line for each try, shown with -v }
procedure TTimeItCommand.OnRange(Number: Int64; TimeTaken: Double);
var
  Plural: string;
begin
  Plural := '';
  if Number <> 1 then
    Plural := 's';
  Text := Text + IntToStr(Number) + ' loop' + Plural + ' -> ' +
    General(TimeTaken, Precision) + ' secs'#10;
end;

{ a time with its unit }
function TTimeItCommand.FormatTime(Dt: Double): string;
var
  I: Integer;
begin
  I := TimeUnit;
  { no unit given: the largest one that the time reaches }
  if I < 0 then
  begin
    I := 0;
    while (I < High(UNIT_SCALES)) and not (Dt >= UNIT_SCALES[I]) do
      Inc(I);
  end;
  Result := General(Dt / UNIT_SCALES[I], Precision) + ' ' + UNIT_NAMES[I];
end;

{ int() }
function IntOf(const S: string): Int64;
begin
  if not StringX.PythonIntOfStr(S, Result) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('invalid literal for int() with base 10: ' +
      StringX.PythonReprStr(S));
end;

{ the last line of Timer.print_exc }
function ExcText(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName
  else
    Result := E.ClassName;
  if E.Message <> '' then
    Result := Result + ': ' + E.Message;
  Result := Result + #10;
end;

{ what the command line of timeit.py does; Statement gives the code for a
  source text }
function TimeItOutput(const Args: array of string;
  Statement: TStatementFunc; out ErrorText: string; out ExitCode: Integer;
  TimerFunc: TTimerFunc): string;
var
  Opts: TOptPairArray;
  Opt: TOptPair;
  Rest: TStringArray;
  Cmd: TTimeItCommand;
  T: TTimer;
  Clock: TTimerFunc;
  StmtProc, SetupProc: TStmtProc;
  Stmt, Setup, Plural: string;
  Number, Repeats: Int64;
  Verbose, I: Integer;
  HasSetup: Boolean;
  Raw: TTimeResultArray;
  Best, Worst: Double;

  { pass is no work, all others come from the caller }
  function ProcOf(const Source: string): TStmtProc;
  begin
    Result := nil;
    if Source <> 'pass' then
      Result := Statement(Source);
  end;

begin
  Result := '';
  ErrorText := '';
  ExitCode := 0;
  try
    Opts := GetOptX.GetOpt(Args, 'n:u:s:r:pvh', ['number=', 'setup=',
      'repeat=', 'process', 'verbose', 'unit=', 'help'], Rest);
  except
    on E: EGetoptError do
    begin
      ExitCode := 2;
      { this message goes to the output, as in Python }
      Exit(E.Message + #10'use -h/--help for command line help'#10);
    end;
  end;
  T := nil;
  Cmd := TTimeItCommand.Create;
  try
    Clock := nil;
    { several arguments are the lines of one statement }
    Stmt := string.Join(#10, Rest);
    if Stmt = '' then
      Stmt := 'pass';
    Number := 0;  { auto-determine }
    Setup := '';
    HasSetup := False;
    Repeats := DEFAULT_REPEAT;
    Verbose := 0;
    Cmd.TimeUnit := -1;
    Cmd.Precision := 3;
    for Opt in Opts do
      case Opt.Name of
        '-n', '--number':
          Number := IntOf(Opt.Value);
        '-s', '--setup':
          begin
            { several setups are lines too }
            if HasSetup then
              Setup := Setup + #10;
            Setup := Setup + Opt.Value;
            HasSetup := True;
          end;
        '-u', '--unit':
          begin
            Cmd.TimeUnit := -1;
            { look the unit up }
            for I := 0 to High(UNIT_NAMES) do
              if UNIT_NAMES[I] = Opt.Value then
                Cmd.TimeUnit := I;
            if Cmd.TimeUnit < 0 then
            begin
              ErrorText := 'Unrecognized unit. Please select nsec, usec, ' +
                'msec, or sec.'#10;
              ExitCode := 2;
              Exit;
            end;
          end;
        '-r', '--repeat':
          begin
            { at least one round }
            Repeats := IntOf(Opt.Value);
            if Repeats <= 0 then
              Repeats := 1;
          end;
        '-p', '--process':
          Clock := @Cmd.ProcessTime;
        '-v', '--verbose':
          begin
            { each further -v shows one digit more }
            if Verbose > 0 then
              Inc(Cmd.Precision);
            Inc(Verbose);
          end;
        '-h', '--help':
          { the help text as print() with a comma writes it }
          Exit(DOC + ' ');
      end;
    if Setup = '' then
      Setup := 'pass';
    if TMethod(TimerFunc).Code <> nil then
      { a timer from the caller wins over -p }
      Clock := TimerFunc;

    StmtProc := ProcOf(Stmt);
    SetupProc := ProcOf(Setup);
    T := TTimer.Create(StmtProc, SetupProc, Clock);
    try
      if Number = 0 then
      begin
        { determine number so that 0.2 <= total time < 2.0 }
        if Verbose > 0 then
        begin
          T.AutoRange(Number, @Cmd.OnRange);
          Cmd.Text := Cmd.Text + #10;
        end
        else
          T.AutoRange(Number);
      end;
      Raw := T.RepeatTimes(Repeats, Number);
    except
      { an error in the statement itself }
      on E: Exception do
      begin
        ErrorText := ExcText(E);
        ExitCode := 1;
        Exit(Cmd.Text);
      end;
    end;

    { all times, with -v only }
    if Verbose > 0 then
    begin
      Cmd.Text := Cmd.Text + 'raw times: ';
      for I := 0 to High(Raw) do
      begin
        if I > 0 then
          Cmd.Text := Cmd.Text + ', ';
        Cmd.Text := Cmd.Text + Cmd.FormatTime(Raw[I]);
      end;
      Cmd.Text := Cmd.Text + #10#10;
    end;
    { the best and the worst time for one call }
    Best := Raw[0] / Number;
    Worst := Best;
    for I := 1 to High(Raw) do
    begin
      if Raw[I] / Number < Best then
        Best := Raw[I] / Number;
      if Raw[I] / Number > Worst then
        Worst := Raw[I] / Number;
    end;
    Plural := '';
    if Number <> 1 then
      Plural := 's';
    Result := Cmd.Text + IntToStr(Number) + ' loop' + Plural +
      ', best of ' + IntToStr(Repeats) + ': ' + Cmd.FormatTime(Best) +
      ' per loop'#10;
    { a wide spread means that something else disturbed the test }
    if Worst >= Best * 4 then
      { what warnings.warn_explicit shows }
      ErrorText := ':0: UserWarning: The test results are likely ' +
        'unreliable. The worst time (' + Cmd.FormatTime(Worst) +
        ') was more than four times slower than the best time (' +
        Cmd.FormatTime(Best) + ').'#10;
  finally
    T.Free;
    Cmd.Free;
  end;
end;

{ the same with the real command line }
procedure TimeItMain(Statement: TStatementFunc);
var
  Args: TStringArray;
  Text, ErrorText: string;
  I, Code: Integer;
begin
  Args := nil;
  SetLength(Args, ParamCount);
  { the parameters without the name of the program }
  for I := 1 to ParamCount do
    Args[I - 1] := ParamStr(I);
  Text := TimeItOutput(Args, Statement, ErrorText, Code);
  { print() to a text file has the line ends of the system }
  Write(StringReplace(Text, #10, LineEnding, [rfReplaceAll]));
  Flush(Output);
  Write(ErrOutput, StringReplace(ErrorText, #10, LineEnding,
    [rfReplaceAll]));
  { end the program with this code }
  if Code <> 0 then
    Halt(Code);
end;

end.
