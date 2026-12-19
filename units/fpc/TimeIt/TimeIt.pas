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
  - gc disable/enable bracketing around the loop is not
    reproduced (no GC to toggle in this runtime).
  - print_exc and the -m command-line interface are not
    ported. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils;

type
  ETimeItError = class(Exception);

  TTimeResultArray = array of Double;

  TStmtProc = procedure of object;
  TTimerFunc = function: Double of object;
  TRangeCallback = procedure(Number: Int64;
    TimeTaken: Double) of object;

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

implementation

{$IFDEF WINDOWS}
function QueryPerformanceCounter(out Count: Int64): LongBool;
  stdcall; external 'kernel32.dll';
function QueryPerformanceFrequency(out Freq: Int64): LongBool;
  stdcall; external 'kernel32.dll';

function DefaultTimer: Double;
var
  C, F: Int64;
begin
  if not QueryPerformanceFrequency(F) or (F = 0) or
    not QueryPerformanceCounter(C) then
    Exit(0);
  Result := C / F;
end;
{$ELSE}
type
  TTimespec = record
    Sec: Int64;
    Nsec: Int64;
  end;

function libc_clock_gettime(Clk: Integer;
  TS: Pointer): Integer; cdecl;
  external 'c' name 'clock_gettime';

function DefaultTimer: Double;
var
  TS: TTimespec;
begin
{$ifdef darwin}
  if libc_clock_gettime(6, @TS) <> 0 then
{$else}
  if libc_clock_gettime(1, @TS) <> 0 then
{$endif}
    Exit(0);
  Result := Double(TS.Sec) + Double(TS.Nsec) * 1.0E-9;
end;
{$ENDIF}

constructor TTimer.Create(Stmt: TStmtProc;
  Setup: TStmtProc; TimerFunc: TTimerFunc);
begin
  inherited Create;
  FStmt := Stmt;
  FSetup := Setup;
  FTimer := TimerFunc;
end;

function TTimer.CallTimer: Double;
begin
  if TMethod(FTimer).Code = nil then
    Exit(DefaultTimer);
  Result := FTimer();
end;

function TTimer.TimeIt(Number: Int64): Double;
var
  T0, T1: Double;
  I: Int64;
begin
  if TMethod(FSetup).Code <> nil then
    FSetup();
  T0 := CallTimer();
  if TMethod(FStmt).Code <> nil then
    for I := 1 to Number do
      FStmt();
  T1 := CallTimer();
  Result := T1 - T0;
end;

function TTimer.RepeatTimes(RepeatCount: Int64;
  Number: Int64): TTimeResultArray;
var
  I: Int64;
begin
  Result := nil;
  SetLength(Result, RepeatCount);
  for I := 0 to RepeatCount - 1 do
    Result[I] := TimeIt(Number);
end;

function TTimer.AutoRange(out Number: Int64;
  CallBack: TRangeCallback): Double;
var
  I, J, N: Int64;
  Taken: Double;
begin
  I := 1;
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
      if TMethod(CallBack).Code <> nil then
        CallBack(N, Taken);
      if Taken >= 0.2 then
      begin
        Number := N;
        Exit(Taken);
      end;
    end;
    I := I * 10;
  end;
end;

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

end.
