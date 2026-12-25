program test_DateTimeLocal;

{ Console test runner for DateTimeLocal. The answers of
  datetimelocal_goldens.inc come from CPython 3.12.13
  (src/datetimelocal_goldens.py), in time zones given by TZ; they run where
  the C library reads TZ in that form, on Unix. Exits 0 on success, 1 on
  failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, TestKit, Json, PyErrors, TimeX, DateTimeX, DateTimeLocal;

{$IFDEF UNIX}
{$I datetimelocal_goldens.inc}

function c_setenv(Name, Value: PAnsiChar; Overwrite: LongInt): LongInt;
  cdecl; external 'c' name 'setenv';

function Part(const S: string; Index: Integer; Sep: Char): string;
begin
  Result := S.Split([Sep])[Index];
end;

function ParseDT(const S: string): TDateTimeRec;
var
  P: TStringArray;
  N: array[0..7] of Integer;
  I: Integer;
begin
  P := S.Split([',']);
  FillChar(N, SizeOf(N), 0);
  for I := 0 to High(P) do
    N[I] := StrToInt(P[I]);
  if Length(P) = 8 then
    Result := DateTimeX.DateTimeWithOffset(N[0], N[1], N[2], N[3], N[4],
      N[5], N[6], N[7])
  else
    Result := DateTimeX.DateTimeCreate(N[0], N[1], N[2], N[3], N[4], N[5],
      N[6]);
end;

function HexFloat(const S: string): Double;
var
  Bits: QWord;
begin
  Bits := QWord(StrToInt64('$' + S));
  Move(Bits, Result, SizeOf(Result));
end;

function RunCase(const Op: string): string;
var
  P: TStringArray;
  DT: TDateTimeRec;
  Fold: Integer;
  Zone: string;
begin
  P := Op.Split([#1]);
  Fold := 0;
  Zone := '';
  if P[0] = 'ts' then
    Result := Json.PythonFloatRepr(DateTimeLocal.LocalTimestamp(
      ParseDT(P[2]), StrToInt(P[3])))
  else if P[0] = 'fromts' then
  begin
    DT := DateTimeLocal.FromLocalTimestamp(HexFloat(P[2]), Fold);
    Result := DateTimeX.DateTimeIsoFormat(DT) + ' fold=' + IntToStr(Fold);
  end
  else if P[0] = 'aslocal' then
  begin
    DT := DateTimeLocal.AsLocalTimezone(ParseDT(P[2]), StrToInt(P[3]), Zone);
    Result := DateTimeX.DateTimeIsoFormat(DT) + ' ' + Zone;
  end
  else if P[0] = 'awarelocal' then
  begin
    DT := DateTimeLocal.AsLocalTimezone(ParseDT(P[2]), 0, Zone);
    Result := DateTimeX.DateTimeIsoFormat(DT) + ' ' + Zone;
  end
  else if P[0] = 'astz' then
    Result := DateTimeX.DateTimeIsoFormat(DateTimeLocal.AsTimezone(
      ParseDT(P[2]), StrToInt(P[4]), StrToInt(P[3])))
  else if P[0] = 'fmt' then
    Result := DateTimeX.DateTimeFormat(ParseDT(P[2]), P[3])
  else
    Result := DateTimeX.DateIsoFormat(
      DateTimeLocal.DateFromLocalTimestamp(HexFloat(P[2])));
end;

procedure TestGoldens;
var
  I: Integer;
  Zone, LastZone: string;
begin
  LastZone := '';
  for I := 0 to DtLocalCount - 1 do
  begin
    Zone := Part(DtLocalOps[I], 1, #1);
    if Zone <> LastZone then
    begin
      c_setenv('TZ', PAnsiChar(Zone), 1);
      TimeX.TzSet;
      LastZone := Zone;
    end;
    TestKit.CheckStr(DtLocalExpected[I], RunCase(DtLocalOps[I]),
      'golden ' + StringReplace(DtLocalOps[I], #1, ' ', [rfReplaceAll]));
  end;
end;
{$ENDIF}

{ In the zone that the host has, whatever it is }
procedure TestHere;
var
  DT, Back, Now1, Now2: TDateTimeRec;
  Offset, Fold: Integer;
  Zone: string;
  Before, After: Double;
begin
  DT := DateTimeX.DateTimeCreate(2024, 7, 15, 12, 30, 15, 250000);
  Back := DateTimeLocal.FromLocalTimestamp(DateTimeLocal.LocalTimestamp(DT));
  TestKit.CheckStr('2024-07-15T12:30:15.250000',
    DateTimeX.DateTimeIsoFormat(Back), 'there and back');
  DateTimeLocal.LocalTimezoneOf(DT, 0, Offset, Zone);
  Back := DateTimeLocal.AsLocalTimezone(DT);
  TestKit.CheckInt(Offset, Back.OffsetSeconds, 'the offset of astimezone()');
  TestKit.CheckStr('2024-07-15',
    DateTimeX.DateIsoFormat(Back.Date), 'astimezone() keeps the day');
  TestKit.Check(DateTimeLocal.LocalTimestamp(DT) =
    DateTimeX.DateTimeTimestamp(Back), 'the same timestamp');
  TestKit.CheckStr(IntToStr(Trunc(DateTimeLocal.LocalTimestamp(DT))),
    DateTimeX.DateTimeFormat(DT, '%s'), '%s');

  Before := TimeX.PyTime;
  Now1 := DateTimeX.DateTimeNow;
  Now2 := DateTimeX.DateTimeUtcNow;
  After := TimeX.PyTime;
  Fold := 0;
  DateTimeLocal.FromLocalTimestamp(Before, Fold);
  TestKit.Check((DateTimeLocal.LocalTimestamp(Now1, Fold) >= Before - 1e-5)
    and (DateTimeLocal.LocalTimestamp(Now1, Fold) <= After + 1e-5), 'now()');
  Now2.HasTz := True;
  TestKit.Check((DateTimeX.DateTimeTimestamp(Now2) >= Before - 1e-5) and
    (DateTimeX.DateTimeTimestamp(Now2) <= After + 1e-5), 'utcnow()');
end;

procedure TestErrors;
var
  Raised: string;
begin
  Raised := '';
  try
    DateTimeLocal.FromLocalTimestamp(1e18);
  except
    on E: Exception do
      Raised := E.Message;
  end;
  TestKit.Check(Raised <> '', 'fromtimestamp(1e18) raises');
  Raised := '';
  try
    DateTimeLocal.AsTimezone(DateTimeX.DateTimeCreate(2024, 1, 1, 0, 0, 0),
      86400);
  except
    on E: EDateTimeError do
      Raised := E.Message;
  end;
  TestKit.Check(Pos('strictly between', Raised) > 0, 'offset of a day');
end;

begin
  TestHere;
  TestErrors;
{$IFDEF UNIX}
  TestGoldens;
{$ENDIF}
  Halt(TestKit.TestFinish);
end.
