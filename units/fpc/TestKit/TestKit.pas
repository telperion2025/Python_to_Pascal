unit TestKit;

{ TestKit - shared console-test helpers for the FPC test runners.

  Own infrastructure (not a Python port): every test_<Name>.pas
  program historically defined its own Check/CheckStr copies.
  New test programs should use this unit instead:

    uses SysUtils, TestKit;
    ...
    CheckStr('expected', Actual, 'case name golden');
    ...
    if TestFinish <> 0 then Halt(1);

  Output format matches the existing runners:
  'FAIL: <what>' per failure and '<n> passed, <m> failed.' at the
  end. Counters are plain unit globals (zero-initialized). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

var
  PassCount: Integer;
  FailCount: Integer;

procedure Check(Cond: Boolean; const What: string);
procedure CheckStr(const Expected, Actual: string; const What: string);
procedure CheckInt(const Expected, Actual: Integer; const What: string);
procedure CheckInt64(const Expected, Actual: Int64; const What: string);
procedure CheckBool(const Expected, Actual: Boolean; const What: string);
procedure CheckNear(Expected, Actual: Double;
  const What: string; Tol: Double = 1e-12);
procedure CheckBytes(const Expected, Actual: TByteArray;
  const What: string);
procedure CheckStrArray(const Expected, Actual: TStringArray;
  const What: string);
function TestFinish: Integer;

implementation

{ counts the result; only failures are printed }
procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
    Flush(Output);
  end;
end;

{ the message shows both values }
procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

procedure CheckInt(const Expected, Actual: Integer; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected %d, got %d)', [Expected, Actual]));
end;

procedure CheckInt64(const Expected, Actual: Int64; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected %d, got %d)', [Expected, Actual]));
end;

procedure CheckBool(const Expected, Actual: Boolean; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected %s, got %s)',
      [BoolToStr(Expected), BoolToStr(Actual)]));
end;

{ the tolerance grows with the size of the expected value }
procedure CheckNear(Expected, Actual: Double;
  const What: string; Tol: Double = 1e-12);
begin
  Check(Abs(Actual - Expected) <= Tol * (1 + Abs(Expected)),
    What + Format(' (expected %.17g, got %.17g)', [Expected, Actual]));
end;

{ only the lengths are shown, as the bytes may be many }
procedure CheckBytes(const Expected, Actual: TByteArray;
  const What: string);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := Length(Expected) = Length(Actual);
  if Ok then
    for I := 0 to High(Expected) do
      if Expected[I] <> Actual[I] then
        Ok := False;
  Check(Ok, What + Format(' (expected len %d, got len %d)',
    [Length(Expected), Length(Actual)]));
end;

procedure CheckStrArray(const Expected, Actual: TStringArray;
  const What: string);
var
  I: Integer;
  Ok: Boolean;
  ExpJoined, ActJoined: string;
begin
  Ok := Length(Expected) = Length(Actual);
  if Ok then
    for I := 0 to High(Expected) do
      if Expected[I] <> Actual[I] then
        Ok := False;
  { build the texts only when they are needed }
  if not Ok then
  begin
    ExpJoined := '';
    for I := 0 to High(Expected) do
    begin
      if I > 0 then
        ExpJoined := ExpJoined + ',';
      ExpJoined := ExpJoined + Expected[I];
    end;
    ActJoined := '';
    for I := 0 to High(Actual) do
    begin
      if I > 0 then
        ActJoined := ActJoined + ',';
      ActJoined := ActJoined + Actual[I];
    end;
    Check(False, What + Format(' (expected [%s], got [%s])',
      [ExpJoined, ActJoined]));
  end
  else
    Check(True, What);
end;

{ prints the totals; the result can be the exit code of the program }
function TestFinish: Integer;
begin
  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  Flush(Output);
  Result := FailCount;
end;

end.
