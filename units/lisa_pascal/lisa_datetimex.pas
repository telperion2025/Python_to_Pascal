unit lisa_datetimex;

{ lisa_datetimex - Lisa Pascal (Clascal-era) dialect datetime subset (M9).

  Down-port subset of units/fpc/DateTimeX/DateTimeX.pas (itself a
  port of CPython Lib/datetime.py semantics): proleptic Gregorian
  dates (ordinal/weekday/day-of-year arithmetic), times, datetimes
  with fixed-offset timezones, timedeltas with Python floor-carry
  normalisation, ISO format/parse subset, and strftime/strptime
  subset including %U/%W/%V/%G/%u week codes (resolution mirrors
  CPython _strptime). Week-date ISO forms and tz databases are
  documented gaps, as in the FPC unit.

  Errors set lisa_LastError: 1 = out of range, 2 = invalid string,
  3 = format mismatch, 4 = unsupported code.

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. Translated from mac_datetimex (verified
  under FPC macpas mode) with lisa_ prefixes; a temporary FPC
  objfpc syntax/logic check passed, but Clascal-specific
  differences are unverified. See NOTICE.md. }


interface

const
  lisa_DTErrNone = 0;
  lisa_DTErrRange = 1;
  lisa_DTErrInvalid = 2;
  lisa_DTErrMismatch = 3;
  lisa_DTErrUnsupported = 4;

type
  lisa_DateRec = record
    Year: Integer;
    Month: Integer;
    Day: Integer;
  end;

  lisa_TimeRec = record
    Hour: Integer;
    Minute: Integer;
    Second: Integer;
    Microsecond: LongInt;
  end;

  lisa_DateTimeRec = record
    Date: lisa_DateRec;
    Time: lisa_TimeRec;
    HasTz: Boolean;
    OffsetSeconds: Integer;
  end;

  lisa_Timedelta = record
    Days: LongInt;
    Seconds: LongInt;
    Microseconds: LongInt;
  end;

var
  lisa_LastError: Integer;

function lisa_DateCreate(Y: Integer; M: Integer; D: Integer;
  var R: lisa_DateRec): Boolean;
function lisa_DateOrdinal(var D: lisa_DateRec): LongInt;
function lisa_DateFromOrdinal(Ord: LongInt;
  var R: lisa_DateRec): Boolean;
function lisa_DateWeekday(var D: lisa_DateRec): Integer;
function lisa_DateIsoweekday(var D: lisa_DateRec): Integer;
function lisa_DateDayOfYear(var D: lisa_DateRec): Integer;
function lisa_DateIsLeap(Y: Integer): Boolean;
function lisa_DateAddDays(var D: lisa_DateRec; N: LongInt;
  var R: lisa_DateRec): Boolean;
function lisa_DateDiffDays(var A: lisa_DateRec;
  var B: lisa_DateRec): LongInt;
function lisa_TimeCreate(H: Integer; M: Integer; S: Integer;
  US: LongInt; var R: lisa_TimeRec): Boolean;
function lisa_TimedeltaMake(Days: LongInt; Seconds: LongInt;
  Micros: LongInt; var R: lisa_Timedelta): Boolean;
function lisa_TimedeltaTotalMicroseconds(var T: lisa_Timedelta;
  var OutUs: Int64): Boolean;
function lisa_TimedeltaTotalSeconds(var T: lisa_Timedelta): Double;
function lisa_TimedeltaAdd(var A: lisa_Timedelta;
  var B: lisa_Timedelta; var R: lisa_Timedelta): Boolean;
function lisa_TimedeltaSub(var A: lisa_Timedelta;
  var B: lisa_Timedelta; var R: lisa_Timedelta): Boolean;
function lisa_TimedeltaMulFloat(var A: lisa_Timedelta; V: Double;
  var R: lisa_Timedelta): Boolean;
function lisa_TimedeltaCompare(var A: lisa_Timedelta;
  var B: lisa_Timedelta): Integer;
function lisa_DateTimeCreate(var D: lisa_DateRec; var T: lisa_TimeRec;
  var R: lisa_DateTimeRec): Boolean;
function lisa_DateTimeAdd(var DT: lisa_DateTimeRec;
  var TD: lisa_Timedelta; var R: lisa_DateTimeRec): Boolean;
function lisa_DateTimeDiff(var A: lisa_DateTimeRec;
  var B: lisa_DateTimeRec; var R: lisa_Timedelta): Boolean;
function lisa_DateIsoFormat(var D: lisa_DateRec): string;
function lisa_TimeIsoFormat(var T: lisa_TimeRec): string;
function lisa_DateTimeIsoFormat(var DT: lisa_DateTimeRec): string;
function lisa_DateFromIsoFormat(S: string;
  var R: lisa_DateRec): Boolean;
function lisa_DateTimeFromIsoFormat(S: string;
  var R: lisa_DateTimeRec): Boolean;
function lisa_DateTimeFormat(var DT: lisa_DateTimeRec;
  Fmt: string): string;
function lisa_DateTimeParse(Input: string; Fmt: string;
  var R: lisa_DateTimeRec): Boolean;

implementation

const
  MonthNamesLong: array[0..11] of string = (
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December');
  MonthNamesShort: array[0..11] of string = (
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec');
  WeekdayNamesLong: array[0..6] of string = (
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday',
    'Saturday', 'Sunday');
  WeekdayNamesShort: array[0..6] of string = (
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun');

function UpStr(const S: string): string;
var
  R: string;
  I: Integer;
begin
  R := '';
  for I := 1 to Length(S) do
    if (S[I] >= 'a') and (S[I] <= 'z') then
      R := R + Chr(Ord(S[I]) - 32)
    else
      R := R + S[I];
  UpStr := R;
end;



function IsLeapYear(Y: Integer): Boolean;
begin
  IsLeapYear := (Y mod 4 = 0) and
    ((Y mod 100 <> 0) or (Y mod 400 = 0));
end;

function lisa_DateIsLeap(Y: Integer): Boolean;
begin
  lisa_DateIsLeap := IsLeapYear(Y);
end;

function DaysInMonth(Y: Integer; M: Integer): Integer;
var
  R: Integer;
begin
  case M of
    1, 3, 5, 7, 8, 10, 12: R := 31;
    4, 6, 9, 11: R := 30;
    2:
      if IsLeapYear(Y) then
        R := 29
      else
        R := 28;
    else
      R := 0;
  end;
  DaysInMonth := R;
end;

function DaysBeforeYear(Y: Integer): LongInt;
var
  YY: LongInt;
begin
  YY := Y - 1;
  DaysBeforeYear := YY * 365 + YY div 4 - YY div 100 + YY div 400;
end;

function DaysBeforeMonth(Y: Integer; M: Integer): Integer;
var
  Cum: array[0..11] of Integer;
  Res: Integer;
begin
  Cum[0] := 0;
  Cum[1] := 31;
  Cum[2] := 59;
  Cum[3] := 90;
  Cum[4] := 120;
  Cum[5] := 151;
  Cum[6] := 181;
  Cum[7] := 212;
  Cum[8] := 243;
  Cum[9] := 273;
  Cum[10] := 304;
  Cum[11] := 334;
  Res := Cum[M - 1];
  if (M > 2) and IsLeapYear(Y) then
    Inc(Res);
  DaysBeforeMonth := Res;
end;

function lisa_DateCreate(Y: Integer; M: Integer; D: Integer;
  var R: lisa_DateRec): Boolean;
begin
  lisa_LastError := lisa_DTErrNone;
  if (Y < 1) or (Y > 9999) or (M < 1) or (M > 12) or
      (D < 1) or (D > DaysInMonth(Y, M)) then
  begin
    lisa_LastError := lisa_DTErrRange;
    lisa_DateCreate := False;
    Exit;
  end;
  R.Year := Y;
  R.Month := M;
  R.Day := D;
  lisa_DateCreate := True;
end;

function lisa_DateOrdinal(var D: lisa_DateRec): LongInt;
begin
  lisa_DateOrdinal := DaysBeforeYear(D.Year) +
    DaysBeforeMonth(D.Year, D.Month) + D.Day;
end;

function lisa_DateFromOrdinal(Ord: LongInt;
  var R: lisa_DateRec): Boolean;
var
  Y, M: Integer;
begin
  lisa_LastError := lisa_DTErrNone;
  if (Ord < 1) or (Ord > 3652059) then
  begin
    lisa_LastError := lisa_DTErrRange;
    lisa_DateFromOrdinal := False;
    Exit;
  end;
  Y := (Ord - 1) * 400 div 146097 + 1;
  while DaysBeforeYear(Y + 1) < Ord do
    Inc(Y);
  while DaysBeforeYear(Y) >= Ord do
    Dec(Y);
  M := 1;
  while (M < 12) and
      (DaysBeforeYear(Y) + DaysBeforeMonth(Y, M + 1) < Ord) do
    Inc(M);
  R.Year := Y;
  R.Month := M;
  R.Day := Ord - DaysBeforeYear(Y) - DaysBeforeMonth(Y, M);
  lisa_DateFromOrdinal := True;
end;

function lisa_DateWeekday(var D: lisa_DateRec): Integer;
begin
  lisa_DateWeekday := (lisa_DateOrdinal(D) - 1) mod 7;
end;

function lisa_DateIsoweekday(var D: lisa_DateRec): Integer;
begin
  lisa_DateIsoweekday := lisa_DateWeekday(D) + 1;
end;

function lisa_DateDayOfYear(var D: lisa_DateRec): Integer;
begin
  lisa_DateDayOfYear := DaysBeforeMonth(D.Year, D.Month) + D.Day;
end;

function lisa_DateAddDays(var D: lisa_DateRec; N: LongInt;
  var R: lisa_DateRec): Boolean;
begin
  lisa_DateAddDays := lisa_DateFromOrdinal(lisa_DateOrdinal(D) + N, R);
end;

function lisa_DateDiffDays(var A: lisa_DateRec;
  var B: lisa_DateRec): LongInt;
begin
  lisa_DateDiffDays := lisa_DateOrdinal(A) - lisa_DateOrdinal(B);
end;

function lisa_TimeCreate(H: Integer; M: Integer; S: Integer;
  US: LongInt; var R: lisa_TimeRec): Boolean;
begin
  lisa_LastError := lisa_DTErrNone;
  if (H < 0) or (H > 23) or (M < 0) or (M > 59) or
      (S < 0) or (S > 59) or (US < 0) or (US > 999999) then
  begin
    lisa_LastError := lisa_DTErrRange;
    lisa_TimeCreate := False;
    Exit;
  end;
  R.Hour := H;
  R.Minute := M;
  R.Second := S;
  R.Microsecond := US;
  lisa_TimeCreate := True;
end;

function FloorDivSmall(A: Int64; B: Int64): Int64;
var
  Q: Int64;
begin
  Q := A div B;
  if ((A mod B) <> 0) and ((A < 0) xor (B < 0)) then
    Dec(Q);
  FloorDivSmall := Q;
end;

function lisa_TimedeltaMake(Days: LongInt; Seconds: LongInt;
  Micros: LongInt; var R: lisa_Timedelta): Boolean;
var
  SecCarry, DayCarry: Int64;
  TotalSec: Int64;
begin
  lisa_LastError := lisa_DTErrNone;
  SecCarry := FloorDivSmall(Micros, 1000000);
  TotalSec := Int64(Seconds) + SecCarry;
  DayCarry := FloorDivSmall(TotalSec, 86400);
  R.Days := Days + LongInt(DayCarry);
  R.Seconds := LongInt(TotalSec - DayCarry * 86400);
  R.Microseconds := LongInt(Int64(Micros) - SecCarry * 1000000);
  if (R.Days > 999999999) or (R.Days < -999999999) then
  begin
    lisa_LastError := lisa_DTErrRange;
    lisa_TimedeltaMake := False;
    Exit;
  end;
  lisa_TimedeltaMake := True;
end;

function lisa_TimedeltaTotalMicroseconds(var T: lisa_Timedelta;
  var OutUs: Int64): Boolean;
begin
  lisa_LastError := lisa_DTErrNone;
  OutUs := (Int64(T.Days) * 86400 + Int64(T.Seconds)) * 1000000 +
    Int64(T.Microseconds);
  lisa_TimedeltaTotalMicroseconds := True;
end;

function lisa_TimedeltaTotalSeconds(var T: lisa_Timedelta): Double;
begin
  lisa_TimedeltaTotalSeconds :=
    (Int64(T.Days) * 86400 + Int64(T.Seconds)) +
    T.Microseconds / 1000000.0;
end;

function lisa_TimedeltaAdd(var A: lisa_Timedelta;
  var B: lisa_Timedelta; var R: lisa_Timedelta): Boolean;
begin
  lisa_TimedeltaAdd := lisa_TimedeltaMake(
    LongInt(Int64(A.Days) + Int64(B.Days)),
    LongInt(Int64(A.Seconds) + Int64(B.Seconds)),
    LongInt(Int64(A.Microseconds) + Int64(B.Microseconds)), R);
end;

function lisa_TimedeltaSub(var A: lisa_Timedelta;
  var B: lisa_Timedelta; var R: lisa_Timedelta): Boolean;
begin
  lisa_TimedeltaSub := lisa_TimedeltaMake(
    LongInt(Int64(A.Days) - Int64(B.Days)),
    LongInt(Int64(A.Seconds) - Int64(B.Seconds)),
    LongInt(Int64(A.Microseconds) - Int64(B.Microseconds)), R);
end;

function lisa_TimedeltaMulFloat(var A: lisa_Timedelta; V: Double;
  var R: lisa_Timedelta): Boolean;
var
  TotalUs: Int64;
  Scaled: Double;
  Rounded: Int64;
  DaysPart, RemUs: Int64;
begin
  lisa_LastError := lisa_DTErrNone;
  if not lisa_TimedeltaTotalMicroseconds(A, TotalUs) then
  begin
    lisa_TimedeltaMulFloat := False;
    Exit;
  end;
  Scaled := TotalUs * V;
  Rounded := Int64(Round(Scaled));
  DaysPart := FloorDivSmall(Rounded, Int64(86400000000));
  RemUs := Rounded - DaysPart * Int64(86400000000);
  lisa_TimedeltaMulFloat := lisa_TimedeltaMake(
    LongInt(DaysPart), LongInt(RemUs div 1000000),
    LongInt(RemUs mod 1000000), R);
end;

function lisa_TimedeltaCompare(var A: lisa_Timedelta;
  var B: lisa_Timedelta): Integer;
var
  AU, BU: Int64;
begin
  lisa_TimedeltaTotalMicroseconds(A, AU);
  lisa_TimedeltaTotalMicroseconds(B, BU);
  if AU < BU then
    lisa_TimedeltaCompare := -1
  else if AU > BU then
    lisa_TimedeltaCompare := 1
  else
    lisa_TimedeltaCompare := 0;
end;

function lisa_DateTimeCreate(var D: lisa_DateRec; var T: lisa_TimeRec;
  var R: lisa_DateTimeRec): Boolean;
begin
  lisa_LastError := lisa_DTErrNone;
  R.Date := D;
  R.Time := T;
  R.HasTz := False;
  R.OffsetSeconds := 0;
  lisa_DateTimeCreate := True;
end;

function TimeOfDayUs(var T: lisa_TimeRec): Int64;
begin
  TimeOfDayUs := (Int64(T.Hour) * 3600 + Int64(T.Minute) * 60 +
    Int64(T.Second)) * 1000000 + Int64(T.Microsecond);
end;

function lisa_DateTimeAdd(var DT: lisa_DateTimeRec;
  var TD: lisa_Timedelta; var R: lisa_DateTimeRec): Boolean;
var
  TodUs, TdUs, Total: Int64;
  DayCarry: Int64;
  NewDate: lisa_DateRec;
  Ok: Boolean;
begin
  lisa_LastError := lisa_DTErrNone;
  lisa_DateTimeAdd := False;
  TodUs := TimeOfDayUs(DT.Time);
  TdUs := Int64(TD.Seconds) * 1000000 + Int64(TD.Microseconds);
  Total := TodUs + TdUs;
  DayCarry := FloorDivSmall(Total, Int64(86400000000));
  Total := Total - DayCarry * Int64(86400000000);
  Ok := lisa_DateFromOrdinal(
    lisa_DateOrdinal(DT.Date) + LongInt(DayCarry) + TD.Days,
    NewDate);
  if not Ok then
    Exit;
  R.Date := NewDate;
  R.Time.Hour := Integer(Total div Int64(3600000000));
  Total := Total - Int64(R.Time.Hour) * Int64(3600000000);
  R.Time.Minute := Integer(Total div Int64(60000000));
  Total := Total - Int64(R.Time.Minute) * Int64(60000000);
  R.Time.Second := Integer(Total div Int64(1000000));
  R.Time.Microsecond :=
    Integer(Total - Int64(R.Time.Second) * Int64(1000000));
  R.HasTz := DT.HasTz;
  R.OffsetSeconds := DT.OffsetSeconds;
  lisa_DateTimeAdd := True;
end;

function lisa_DateTimeDiff(var A: lisa_DateTimeRec;
  var B: lisa_DateTimeRec; var R: lisa_Timedelta): Boolean;
var
  DayDiff: Int64;
  UsDiff: Int64;
begin
  lisa_LastError := lisa_DTErrNone;
  DayDiff := Int64(lisa_DateOrdinal(A.Date)) -
    Int64(lisa_DateOrdinal(B.Date));
  UsDiff := TimeOfDayUs(A.Time) - TimeOfDayUs(B.Time);
  lisa_DateTimeDiff := lisa_TimedeltaMake(LongInt(DayDiff),
    LongInt(UsDiff div 1000000),
    LongInt(UsDiff mod 1000000), R);
end;

function PadNum(V: LongInt; Width: Integer): string;
var
  S: string;
  X: LongInt;
begin
  S := '';
  X := V;
  if X = 0 then
    S := '0';
  while X > 0 do
  begin
    S := Chr(Ord('0') + (X mod 10)) + S;
    X := X div 10;
  end;
  while Length(S) < Width do
    S := '0' + S;
  PadNum := S;
end;

function lisa_DateIsoFormat(var D: lisa_DateRec): string;
begin
  lisa_DateIsoFormat := PadNum(D.Year, 4) + '-' +
    PadNum(D.Month, 2) + '-' + PadNum(D.Day, 2);
end;

function lisa_TimeIsoFormat(var T: lisa_TimeRec): string;
var
  S: string;
begin
  S := PadNum(T.Hour, 2) + ':' + PadNum(T.Minute, 2) + ':' +
    PadNum(T.Second, 2);
  if T.Microsecond <> 0 then
    S := S + '.' + PadNum(T.Microsecond, 6);
  lisa_TimeIsoFormat := S;
end;

function FormatOffset(OffsetSeconds: Integer): string;
var
  Sign: Integer;
  A: Integer;
  Res: string;
begin
  Sign := 1;
  A := OffsetSeconds;
  if A < 0 then
  begin
    Sign := -1;
    A := -A;
  end;
  if Sign < 0 then
    Res := '-' + PadNum(A div 3600, 2) + ':' +
      PadNum((A mod 3600) div 60, 2)
  else
    Res := '+' + PadNum(A div 3600, 2) + ':' +
      PadNum((A mod 3600) div 60, 2);
  if (A mod 60) <> 0 then
    Res := Res + ':' + PadNum(A mod 60, 2);
  FormatOffset := Res;
end;

function lisa_DateTimeIsoFormat(var DT: lisa_DateTimeRec): string;
var
  S: string;
begin
  S := lisa_DateIsoFormat(DT.Date) + 'T' + lisa_TimeIsoFormat(DT.Time);
  if DT.HasTz then
    S := S + FormatOffset(DT.OffsetSeconds);
  lisa_DateTimeIsoFormat := S;
end;

function IsDigitAt(const S: string; Pos: Integer): Boolean;
begin
  IsDigitAt := (Pos >= 1) and (Pos <= Length(S)) and
    (S[Pos] >= '0') and (S[Pos] <= '9');
end;

function ReadFixedDigits(const S: string; var Pos: Integer;
  Count: Integer; var Value: Integer): Boolean;
var
  I: Integer;
begin
  Value := 0;
  for I := 1 to Count do
  begin
    if not IsDigitAt(S, Pos) then
    begin
      ReadFixedDigits := False;
      Exit;
    end;
    Value := Value * 10 + (Ord(S[Pos]) - Ord('0'));
    Inc(Pos);
  end;
  ReadFixedDigits := True;
end;

function ParseIsoOffsetAt(const S: string; var Pos: Integer;
  var Offset: Integer; var HasTz: Boolean): Boolean;
var
  Sign, H, M, Sec: Integer;
  Ok: Boolean;
begin
  HasTz := False;
  Offset := 0;
  ParseIsoOffsetAt := False;
  if Pos > Length(S) then
  begin
    ParseIsoOffsetAt := True;
    Exit;
  end;
  if (S[Pos] = 'Z') or (S[Pos] = 'z') then
  begin
    HasTz := True;
    Inc(Pos);
    ParseIsoOffsetAt := True;
    Exit;
  end;
  if (S[Pos] <> '+') and (S[Pos] <> '-') then
  begin
    ParseIsoOffsetAt := True;
    Exit;
  end;
  Sign := 1;
  if S[Pos] = '-' then
    Sign := -1;
  Inc(Pos);
  Ok := ReadFixedDigits(S, Pos, 2, H);
  if not Ok then
    Exit;
  M := 0;
  Sec := 0;
  if (Pos <= Length(S)) and (S[Pos] = ':') then
  begin
    Inc(Pos);
    if not ReadFixedDigits(S, Pos, 2, M) then
      Exit;
    if (Pos <= Length(S)) and (S[Pos] = ':') then
    begin
      Inc(Pos);
      if not ReadFixedDigits(S, Pos, 2, Sec) then
        Exit;
      if (Pos <= Length(S)) and (S[Pos] = '.') then
      begin
        Inc(Pos);
        while IsDigitAt(S, Pos) do
          Inc(Pos);
      end;
    end;
  end
  else if IsDigitAt(S, Pos) then
  begin
    if not ReadFixedDigits(S, Pos, 2, M) then
      Exit;
  end;
  if (H > 23) or (M > 59) or (Sec > 59) then
    Exit;
  Offset := Sign * (H * 3600 + M * 60 + Sec);
  HasTz := True;
  ParseIsoOffsetAt := True;
end;

function ParseIsoDateAt(const S: string; var Pos: Integer;
  var D: lisa_DateRec): Boolean;
var
  Y, M, DD: Integer;
  Ok: Boolean;
begin
  ParseIsoDateAt := False;
  Ok := ReadFixedDigits(S, Pos, 4, Y);
  if not Ok then
    Exit;
  if (Pos <= Length(S)) and (S[Pos] = '-') then
  begin
    Inc(Pos);
    if not ReadFixedDigits(S, Pos, 2, M) then
      Exit;
    if (Pos <= Length(S)) and (S[Pos] = '-') then
      Inc(Pos)
    else
      Exit;
    if not ReadFixedDigits(S, Pos, 2, DD) then
      Exit;
  end
  else
  begin
    if not ReadFixedDigits(S, Pos, 2, M) then
      Exit;
    if not ReadFixedDigits(S, Pos, 2, DD) then
      Exit;
  end;
  ParseIsoDateAt := lisa_DateCreate(Y, M, DD, D);
end;

function ParseIsoTimeAt(const S: string; var Pos: Integer;
  var T: lisa_TimeRec): Boolean;
var
  H, M, Sec, US, Digits, I: Integer;
  Ok: Boolean;
begin
  ParseIsoTimeAt := False;
  Ok := ReadFixedDigits(S, Pos, 2, H);
  if not Ok then
    Exit;
  if (Pos <= Length(S)) and (S[Pos] = ':') then
    Inc(Pos);
  if not ReadFixedDigits(S, Pos, 2, M) then
    Exit;
  Sec := 0;
  US := 0;
  if (Pos <= Length(S)) and (S[Pos] = ':') then
  begin
    Inc(Pos);
    if not ReadFixedDigits(S, Pos, 2, Sec) then
      Exit;
  end;
  if (Pos <= Length(S)) and (S[Pos] = '.') then
  begin
    Inc(Pos);
    Digits := 0;
    US := 0;
    while IsDigitAt(S, Pos) do
    begin
      if Digits < 6 then
      begin
        US := US * 10 + (Ord(S[Pos]) - Ord('0'));
        Inc(Digits);
      end;
      Inc(Pos);
    end;
    if Digits = 0 then
      Exit;
    for I := Digits to 5 do
      US := US * 10;
  end;
  ParseIsoTimeAt := lisa_TimeCreate(H, M, Sec, US, T);
end;

function lisa_DateFromIsoFormat(S: string;
  var R: lisa_DateRec): Boolean;
var
  Pos: Integer;
begin
  lisa_LastError := lisa_DTErrNone;
  Pos := 1;
  if not ParseIsoDateAt(S, Pos, R) then
  begin
    lisa_LastError := lisa_DTErrInvalid;
    lisa_DateFromIsoFormat := False;
    Exit;
  end;
  if Pos <= Length(S) then
  begin
    lisa_LastError := lisa_DTErrInvalid;
    lisa_DateFromIsoFormat := False;
    Exit;
  end;
  lisa_DateFromIsoFormat := True;
end;

function lisa_DateTimeFromIsoFormat(S: string;
  var R: lisa_DateTimeRec): Boolean;
var
  Pos: Integer;
  HasTz: Boolean;
  Off: Integer;
begin
  lisa_LastError := lisa_DTErrNone;
  Pos := 1;
  if not ParseIsoDateAt(S, Pos, R.Date) then
  begin
    lisa_LastError := lisa_DTErrInvalid;
    lisa_DateTimeFromIsoFormat := False;
    Exit;
  end;
  lisa_TimeCreate(0, 0, 0, 0, R.Time);
  R.HasTz := False;
  R.OffsetSeconds := 0;
  if Pos <= Length(S) then
  begin
    if (S[Pos] = 'T') or (S[Pos] = 't') or (S[Pos] = ' ') then
      Inc(Pos)
    else
    begin
      lisa_LastError := lisa_DTErrInvalid;
      lisa_DateTimeFromIsoFormat := False;
      Exit;
    end;
    if not IsDigitAt(S, Pos) then
    begin
      lisa_LastError := lisa_DTErrInvalid;
      lisa_DateTimeFromIsoFormat := False;
      Exit;
    end;
    if not ParseIsoTimeAt(S, Pos, R.Time) then
    begin
      lisa_LastError := lisa_DTErrInvalid;
      lisa_DateTimeFromIsoFormat := False;
      Exit;
    end;
  end;
  if Pos <= Length(S) then
  begin
    if not ParseIsoOffsetAt(S, Pos, Off, HasTz) then
    begin
      lisa_LastError := lisa_DTErrInvalid;
      lisa_DateTimeFromIsoFormat := False;
      Exit;
    end;
    R.HasTz := HasTz;
    R.OffsetSeconds := Off;
  end;
  if Pos <= Length(S) then
  begin
    lisa_LastError := lisa_DTErrInvalid;
    lisa_DateTimeFromIsoFormat := False;
    Exit;
  end;
  lisa_DateTimeFromIsoFormat := True;
end;

function WeekNumberU(var D: lisa_DateRec): Integer;
var
  Jan1: lisa_DateRec;
  Jan1Sun0, FirstSundayOffset, Yday0: Integer;
begin
  lisa_DateCreate(D.Year, 1, 1, Jan1);
  Jan1Sun0 := (lisa_DateWeekday(Jan1) + 1) mod 7;
  FirstSundayOffset := (7 - Jan1Sun0) mod 7;
  Yday0 := lisa_DateDayOfYear(D) - 1;
  if Yday0 < FirstSundayOffset then
    WeekNumberU := 0
  else
    WeekNumberU := 1 + (Yday0 - FirstSundayOffset) div 7;
end;

function WeekNumberW(var D: lisa_DateRec): Integer;
var
  Jan1: lisa_DateRec;
  FirstMondayOffset, Yday0: Integer;
begin
  lisa_DateCreate(D.Year, 1, 1, Jan1);
  FirstMondayOffset := (7 - lisa_DateWeekday(Jan1)) mod 7;
  Yday0 := lisa_DateDayOfYear(D) - 1;
  if Yday0 < FirstMondayOffset then
    WeekNumberW := 0
  else
    WeekNumberW := 1 + (Yday0 - FirstMondayOffset) div 7;
end;

procedure IsoCalendarInfo(var D: lisa_DateRec;
  var IsoYear: Integer; var IsoWeek: Integer);
var
  OrdinalD, ThursdayOrd, Jan4Ord, Week1MondayOrd: LongInt;
  Jan4, Thu: lisa_DateRec;
begin
  OrdinalD := lisa_DateOrdinal(D);
  ThursdayOrd := OrdinalD - lisa_DateWeekday(D) + 3;
  lisa_DateFromOrdinal(ThursdayOrd, Thu);
  IsoYear := Thu.Year;
  lisa_DateCreate(IsoYear, 1, 4, Jan4);
  Jan4Ord := lisa_DateOrdinal(Jan4);
  Week1MondayOrd := Jan4Ord - lisa_DateWeekday(Jan4);
  IsoWeek := (OrdinalD - Week1MondayOrd) div 7 + 1;
end;

function TzNameFor(var DT: lisa_DateTimeRec): string;
begin
  if not DT.HasTz then
    TzNameFor := ''
  else if DT.OffsetSeconds = 0 then
    TzNameFor := 'UTC'
  else
    TzNameFor := 'UTC' + FormatOffset(DT.OffsetSeconds);
end;

function FormatWithCodes(var DT: lisa_DateTimeRec;
  Fmt: string): string;
var
  I, WD, H12, IsoY, IsoWk: Integer;
  Code: Char;
  ResultStr: string;
begin
  ResultStr := '';
  I := 1;
  WD := lisa_DateWeekday(DT.Date);
  IsoCalendarInfo(DT.Date, IsoY, IsoWk);
  while I <= Length(Fmt) do
  begin
    if Fmt[I] <> '%' then
    begin
      ResultStr := ResultStr + Fmt[I];
      Inc(I);
    end
    else
    begin
      Inc(I);
      if I > Length(Fmt) then
      begin
        ResultStr := ResultStr + '%';
        Break;
      end;
      Code := Fmt[I];
      Inc(I);
      case Code of
        '%': ResultStr := ResultStr + '%';
        'Y': ResultStr := ResultStr + PadNum(DT.Date.Year, 4);
        'y': ResultStr := ResultStr + PadNum(DT.Date.Year mod 100, 2);
        'm': ResultStr := ResultStr + PadNum(DT.Date.Month, 2);
        'd': ResultStr := ResultStr + PadNum(DT.Date.Day, 2);
        'e': ResultStr := ResultStr + PadNum(DT.Date.Day, 2);
        'H': ResultStr := ResultStr + PadNum(DT.Time.Hour, 2);
        'I':
          begin
            H12 := DT.Time.Hour mod 12;
            if H12 = 0 then
              H12 := 12;
            ResultStr := ResultStr + PadNum(H12, 2);
          end;
        'M': ResultStr := ResultStr + PadNum(DT.Time.Minute, 2);
        'S': ResultStr := ResultStr + PadNum(DT.Time.Second, 2);
        'f': ResultStr := ResultStr + PadNum(DT.Time.Microsecond, 6);
        'j': ResultStr := ResultStr + PadNum(lisa_DateDayOfYear(DT.Date), 3);
        'p':
          if DT.Time.Hour < 12 then
            ResultStr := ResultStr + 'AM'
          else
            ResultStr := ResultStr + 'PM';
        'A': ResultStr := ResultStr + WeekdayNamesLong[WD];
        'a': ResultStr := ResultStr + WeekdayNamesShort[WD];
        'B': ResultStr := ResultStr + MonthNamesLong[DT.Date.Month - 1];
        'b', 'h': ResultStr := ResultStr +
          MonthNamesShort[DT.Date.Month - 1];
        'w': ResultStr := ResultStr + Chr(Ord('0') + ((WD + 1) mod 7));
        'U': ResultStr := ResultStr + PadNum(WeekNumberU(DT.Date), 2);
        'W': ResultStr := ResultStr + PadNum(WeekNumberW(DT.Date), 2);
        'V': ResultStr := ResultStr + PadNum(IsoWk, 2);
        'G': ResultStr := ResultStr + PadNum(IsoY, 4);
        'u': ResultStr := ResultStr +
          Chr(Ord('0') + lisa_DateIsoweekday(DT.Date));
        'C': ResultStr := ResultStr + PadNum(DT.Date.Year div 100, 2);
        'z':
          if DT.HasTz then
            ResultStr := ResultStr + FormatOffset(DT.OffsetSeconds);
        'Z': ResultStr := ResultStr + TzNameFor(DT);
        else
          ResultStr := ResultStr + '%' + Code;
      end;
    end;
  end;
  FormatWithCodes := ResultStr;
end;

function lisa_DateTimeFormat(var DT: lisa_DateTimeRec;
  Fmt: string): string;
begin
  lisa_DateTimeFormat := FormatWithCodes(DT, Fmt);
end;

function CountDigitsAt(const S: string; Pos: Integer;
  MaxCount: Integer): Integer;
var
  C: Integer;
begin
  C := 0;
  while (C < MaxCount) and IsDigitAt(S, Pos + C) do
    Inc(C);
  CountDigitsAt := C;
end;

function ParseNDigits(const S: string; Pos: Integer;
  Count: Integer): Integer;
var
  V, I: Integer;
begin
  V := 0;
  for I := 0 to Count - 1 do
    V := V * 10 + (Ord(S[Pos + I]) - Ord('0'));
  ParseNDigits := V;
end;

function MatchNameAt(const S: string; Pos: Integer;
  const Names: array of string; var Index: Integer;
  var MatchedLen: Integer): Boolean;
var
  I, L: Integer;
  Part: string;
begin
  MatchNameAt := False;
  Index := -1;
  MatchedLen := 0;
  for I := 0 to High(Names) do
  begin
    L := Length(Names[I]);
    if Pos + L - 1 <= Length(S) then
    begin
      Part := Copy(S, Pos, L);
      if UpStr(Part) = UpStr(Names[I]) then
      begin
        Index := I;
        MatchedLen := L;
        MatchNameAt := True;
        Exit;
      end;
    end;
  end;
end;

function lisa_DateTimeParse(Input: string; Fmt: string;
  var R: lisa_DateTimeRec): Boolean;
var
  Pos, FPos: Integer;
  Year, Month, Day, Hour, Minute, Second: Integer;
  Micro: LongInt;
  YDay, PmFlag, Hour12: Integer;
  WeekdayMon, WeekOfYear, IsoYear, IsoWeek: Integer;
  WeekStartsMon, HasWeek: Boolean;
  CalcFirstWd, CalcDOW, CalcJulian, TmpWeeks: Integer;
  TmpOrd: LongInt;
  TmpDate: lisa_DateRec;
  HasTz: Boolean;
  Offset: Integer;
  Code: Char;
  N, Idx, MLen: Integer;
  Failed: Boolean;

  procedure Fail;
  begin
    Failed := True;
  end;

  function ReadDigits(MaxCount: Integer; MinCount: Integer): Integer;
  var
    Cnt: Integer;
  begin
    Cnt := CountDigitsAt(Input, Pos, MaxCount);
    if Cnt < MinCount then
      Fail;
    ReadDigits := ParseNDigits(Input, Pos, Cnt);
    Inc(Pos, Cnt);
  end;

begin
  lisa_LastError := lisa_DTErrNone;
  Failed := False;
  Year := 1900;
  Month := 1;
  Day := 1;
  Hour := 0;
  Minute := 0;
  Second := 0;
  Micro := 0;
  YDay := 0;
  PmFlag := -1;
  Hour12 := -1;
  WeekdayMon := -1;
  WeekOfYear := -1;
  IsoYear := -1;
  IsoWeek := -1;
  WeekStartsMon := False;
  HasWeek := False;
  Pos := 1;
  FPos := 1;
  HasTz := False;
  Offset := 0;
  while (FPos <= Length(Fmt)) and not Failed do
  begin
    if Fmt[FPos] <> '%' then
    begin
      if Fmt[FPos] = ' ' then
      begin
        while (Pos <= Length(Input)) and (Input[Pos] = ' ') do
          Inc(Pos);
        Inc(FPos);
      end
      else
      begin
        if (Pos > Length(Input)) or (Input[Pos] <> Fmt[FPos]) then
          Fail
        else
          Inc(Pos);
        Inc(FPos);
      end;
    end
    else
    begin
      Inc(FPos);
      if FPos > Length(Fmt) then
        Fail
      else
      begin
        Code := Fmt[FPos];
        Inc(FPos);
        case Code of
          '%':
            begin
              if (Pos > Length(Input)) or (Input[Pos] <> '%') then
                Fail
              else
                Inc(Pos);
            end;
          'Y':
            begin
              Year := ReadDigits(4, 1);
            end;
          'y':
            begin
              N := ReadDigits(2, 2);
              if N >= 69 then
                Year := 1900 + N
              else
                Year := 2000 + N;
            end;
          'm': Month := ReadDigits(2, 1);
          'd', 'e':
            begin
              while (Pos <= Length(Input)) and (Input[Pos] = ' ') do
                Inc(Pos);
              Day := ReadDigits(2, 1);
            end;
          'H': Hour := ReadDigits(2, 1);
          'I': Hour12 := ReadDigits(2, 1);
          'M': Minute := ReadDigits(2, 1);
          'S': Second := ReadDigits(2, 1);
          'f':
            begin
              N := CountDigitsAt(Input, Pos, 6);
              if N = 0 then
                Fail
              else
              begin
                Micro := ParseNDigits(Input, Pos, N);
                Inc(Pos, N);
                while N < 6 do
                begin
                  Micro := Micro * 10;
                  Inc(N);
                end;
              end;
            end;
          'j': YDay := ReadDigits(3, 1);
          'p':
            begin
              if (Pos + 1 <= Length(Input)) and
                  (UpStr(Copy(Input, Pos, 2)) = 'AM') then
              begin
                PmFlag := 0;
                Inc(Pos, 2);
              end
              else if (Pos + 1 <= Length(Input)) and
                  (UpStr(Copy(Input, Pos, 2)) = 'PM') then
              begin
                PmFlag := 1;
                Inc(Pos, 2);
              end
              else
                Fail;
            end;
          'A', 'a':
            begin
              if MatchNameAt(Input, Pos, WeekdayNamesLong, Idx, MLen) or
                  MatchNameAt(Input, Pos, WeekdayNamesShort, Idx, MLen) then
              begin
                WeekdayMon := Idx;
                Inc(Pos, MLen);
              end
              else
                Fail;
            end;
          'B', 'b', 'h':
            begin
              if MatchNameAt(Input, Pos, MonthNamesLong, Idx, MLen) then
              begin
                Month := Idx + 1;
                Inc(Pos, MLen);
              end
              else if MatchNameAt(Input, Pos, MonthNamesShort, Idx, MLen) then
              begin
                Month := Idx + 1;
                Inc(Pos, MLen);
              end
              else
                Fail;
            end;
          'w':
            begin
              N := ReadDigits(1, 1);
              if N > 6 then
                Fail
              else if N = 0 then
                WeekdayMon := 6
              else
                WeekdayMon := N - 1;
            end;
          'u':
            begin
              N := ReadDigits(1, 1);
              if (N < 1) or (N > 7) then
                Fail
              else
                WeekdayMon := N - 1;
            end;
          'U':
            begin
              N := ReadDigits(2, 1);
              if N > 53 then
                Fail
              else
              begin
                WeekOfYear := N;
                HasWeek := True;
                WeekStartsMon := False;
              end;
            end;
          'W':
            begin
              N := ReadDigits(2, 1);
              if N > 53 then
                Fail
              else
              begin
                WeekOfYear := N;
                HasWeek := True;
                WeekStartsMon := True;
              end;
            end;
          'V': IsoWeek := ReadDigits(2, 1);
          'G': IsoYear := ReadDigits(4, 1);
          'z':
            begin
              if (Pos <= Length(Input)) and
                  ((Input[Pos] = 'Z') or (Input[Pos] = 'z')) then
              begin
                HasTz := True;
                Offset := 0;
                Inc(Pos);
              end
              else
              begin
                if not ParseIsoOffsetAt(Input, Pos, Offset, HasTz) then
                  Fail;
              end;
            end;
          'C':
            begin
              lisa_LastError := lisa_DTErrUnsupported;
              Fail;
            end;
          else
            Fail;
        end;
      end;
    end;
  end;
  if not Failed then
  begin
    if Pos <= Length(Input) then
      Failed := True;
  end;
  if Failed then
  begin
    if lisa_LastError = lisa_DTErrNone then
      lisa_LastError := lisa_DTErrMismatch;
    lisa_DateTimeParse := False;
    Exit;
  end;
  if Hour12 >= 0 then
  begin
    Hour := Hour12 mod 12;
    if PmFlag = 1 then
      Hour := Hour + 12;
  end;
  if IsoYear >= 0 then
  begin
    if YDay > 0 then
    begin
      lisa_LastError := lisa_DTErrMismatch;
      lisa_DateTimeParse := False;
      Exit;
    end;
    if (IsoWeek < 0) or (WeekdayMon < 0) then
    begin
      lisa_LastError := lisa_DTErrMismatch;
      lisa_DateTimeParse := False;
      Exit;
    end;
    TmpOrd := DaysBeforeYear(IsoYear);
    { Monday of ISO week 1: Jan4 weekday offset }
    if not lisa_DateCreate(IsoYear, 1, 4, TmpDate) then
    begin
      lisa_DateTimeParse := False;
      Exit;
    end;
    TmpWeeks := lisa_DateWeekday(TmpDate);
    TmpOrd := lisa_DateOrdinal(TmpDate) - TmpWeeks;
    CalcFirstWd := lisa_DateWeekday(TmpDate);
    { weeks in ISO year }
    if not lisa_DateCreate(IsoYear, 1, 1, TmpDate) then
    begin
      lisa_DateTimeParse := False;
      Exit;
    end;
    CalcDOW := lisa_DateWeekday(TmpDate);
    { Thu=3, or Wed=2 in leap year }
    TmpWeeks := 52;
    if (CalcDOW = 3) or ((CalcDOW = 2) and IsLeapYear(IsoYear)) then
      TmpWeeks := 53;
    if (IsoWeek < 1) or (IsoWeek > TmpWeeks) then
    begin
      lisa_LastError := lisa_DTErrRange;
      lisa_DateTimeParse := False;
      Exit;
    end;
    if not lisa_DateFromOrdinal(
        TmpOrd + (IsoWeek - 1) * 7 + WeekdayMon, TmpDate) then
    begin
      lisa_DateTimeParse := False;
      Exit;
    end;
    Year := TmpDate.Year;
    Month := TmpDate.Month;
    Day := TmpDate.Day;
  end
  else if IsoWeek >= 0 then
  begin
    lisa_LastError := lisa_DTErrMismatch;
    lisa_DateTimeParse := False;
    Exit;
  end;
  if YDay > 0 then
  begin
    if not lisa_DateFromOrdinal(DaysBeforeYear(Year) + YDay, TmpDate) then
    begin
      lisa_DateTimeParse := False;
      Exit;
    end;
    Year := TmpDate.Year;
    Month := TmpDate.Month;
    Day := TmpDate.Day;
  end
  else if (IsoYear < 0) and HasWeek and (WeekdayMon >= 0) then
  begin
    if not lisa_DateCreate(Year, 1, 1, TmpDate) then
    begin
      lisa_DateTimeParse := False;
      Exit;
    end;
    CalcFirstWd := lisa_DateWeekday(TmpDate);
    CalcDOW := WeekdayMon;
    if not WeekStartsMon then
    begin
      CalcFirstWd := (CalcFirstWd + 1) mod 7;
      CalcDOW := (CalcDOW + 1) mod 7;
    end;
    if WeekOfYear = 0 then
      CalcJulian := 1 + CalcDOW - CalcFirstWd
    else
      CalcJulian := 1 + ((7 - CalcFirstWd) mod 7) +
        7 * (WeekOfYear - 1) + CalcDOW;
    if CalcJulian <= 0 then
    begin
      Dec(Year);
      if IsLeapYear(Year) then
        CalcJulian := CalcJulian + 366
      else
        CalcJulian := CalcJulian + 365;
    end;
    if not lisa_DateFromOrdinal(DaysBeforeYear(Year) + CalcJulian,
        TmpDate) then
    begin
      lisa_DateTimeParse := False;
      Exit;
    end;
    Year := TmpDate.Year;
    Month := TmpDate.Month;
    Day := TmpDate.Day;
  end;
  if not lisa_DateCreate(Year, Month, Day, R.Date) then
  begin
    lisa_DateTimeParse := False;
    Exit;
  end;
  if not lisa_TimeCreate(Hour, Minute, Second, Micro, R.Time) then
  begin
    lisa_DateTimeParse := False;
    Exit;
  end;
  R.HasTz := HasTz;
  R.OffsetSeconds := Offset;
  lisa_DateTimeParse := True;
end;

end.
