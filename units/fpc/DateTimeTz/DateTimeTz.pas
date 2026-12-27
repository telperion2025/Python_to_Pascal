unit DateTimeTz;

{ DateTimeTz - Free Pascal port of the time zones of Python's datetime
  module: tzinfo, timezone, and datetime and time with a tzinfo and a fold.

  Translated from CPython 3.12.13 Modules/_datetimemodule.c, with
  Lib/_pydatetime.py as the readable reference. See NOTICE.md for
  attribution and the change summary (PSF-2.0; full license text in
  LICENSE-PSF.txt).

  DateTimeX has dates, times, timedeltas and datetimes with a fixed offset.
  Here a datetime (TDateTimeTz) or a time (TTimeTz) has a TTzInfo object. A
  program can define its own zones: it derives a class from TTzInfo and
  overrides UtcOffset, Dst and TzName, as it does in Python. The unit
  ZoneInfoTz has a TTzInfo for the zones of the IANA database.

  Checked against CPython with datetimetz_goldens.inc, written by
  src/datetimetz_goldens.py.

  Adaptations:
    - None: a Tz of nil stands for no tzinfo. UtcOffset, Dst and TzName are
      functions that return False for None. The argument of the methods of
      a TTzInfo is a pointer, which is nil when Python passes None (for a
      TTimeTz).
    - The objects of Timezone and Utc belong to this unit and stay until
      the program ends; two calls with the same offset and name give the
      same object. Objects of other classes belong to the program, and
      must live as long as the values that have them.
    - replace() is a change of the fields of a record; Check then raises
      Python's errors for values out of range.
    - Repr of a class of the program is its name, without an address, if
      the class does not override it.
    - A naive datetime counts as local time where Python takes it so
      (Timestamp, AsTimezone), with the rules of the host from the unit
      DateTimeLocal.
    - Hash is hash(), with the values of a 64-bit Python that has
      PYTHONHASHSEED=0 (see the unit PyHash). A zone of the program has its
      address as its hash, unless it overrides Hash.
    - The unit DateTimePickle has what pickle needs.
    - Errors are EDateTimeError with the messages of CPython.
  Down-port seams:
    - default parameter values -> explicit overloads
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, DateTimeX, TimeX;

type
  TTzInfo = class;

  { datetime }
  TDateTimeTz = record
    Date: TDateRec;
    Time: TTimeRec;
    { 1 for the second of two equal times when the clock is set back }
    Fold: Integer;
    { nil for a naive datetime }
    Tz: TTzInfo;
  end;
  PDateTimeTz = ^TDateTimeTz;

  { time }
  TTimeTz = record
    Time: TTimeRec;
    Fold: Integer;
    Tz: TTzInfo;
  end;

  { tzinfo. Offsets are what has to be added to UTC. }
  TTzInfo = class
  public
    { these three raise here, as a zone has to override them }
    function UtcOffset(DT: PDateTimeTz;
      out Offset: TTimedelta): Boolean; virtual;
    { the part of the offset that is daylight saving time }
    function Dst(DT: PDateTimeTz; out Offset: TTimedelta): Boolean; virtual;
    function TzName(DT: PDateTimeTz; out Name: string): Boolean; virtual;
    { DT has UTC in its fields and this zone as its Tz. The method here
      works for zones whose standard offset does not change. }
    function FromUtc(const DT: TDateTimeTz): TDateTimeTz; virtual;
    function Repr: string; virtual;
    { str() }
    function Text: string; virtual;
    { hash() }
    function Hash: Int64; virtual;
  end;

  { timezone; use the functions Timezone and Utc to get one }
  TTimezone = class(TTzInfo)
  private
    FOffset: TTimedelta;
    FHasName: Boolean;
    FName: string;
  public
    constructor Create(const AOffset: TTimedelta; AHasName: Boolean;
      const AName: string);
    function UtcOffset(DT: PDateTimeTz;
      out Offset: TTimedelta): Boolean; override;
    function Dst(DT: PDateTimeTz; out Offset: TTimedelta): Boolean; override;
    function TzName(DT: PDateTimeTz; out Name: string): Boolean; override;
    function FromUtc(const DT: TDateTimeTz): TDateTimeTz; override;
    function Repr: string; override;
    function Text: string; override;
    function Hash: Int64; override;
    property Offset: TTimedelta read FOffset;
    property HasName: Boolean read FHasName;
    property Name: string read FName;
  end;

{ timezone.utc }
function Utc: TTimezone;
function Timezone(const Offset: TTimedelta): TTimezone; overload;
function Timezone(const Offset: TTimedelta;
  const Name: string): TTimezone; overload;
{ True for two timezone objects with the same offset, or the same object }
function SameTimezone(A, B: TTzInfo): Boolean;

{ ---- datetime ---- }

function Make(Year, Month, Day: Integer; Hour: Integer = 0;
  Minute: Integer = 0; Second: Integer = 0; Microsecond: Integer = 0;
  Tz: TTzInfo = nil; Fold: Integer = 0): TDateTimeTz;
{ raises if a field has a value that Python does not take }
procedure Check(const DT: TDateTimeTz); overload;
procedure Check(const T: TTimeTz); overload;

{ from the datetime of DateTimeX, whose offset becomes a timezone, and back;
  the way back loses the name of the zone and the fold }
function FromRec(const R: TDateTimeRec): TDateTimeTz;
function ToRec(const DT: TDateTimeTz): TDateTimeRec;

{ False stands for None }
function UtcOffset(const DT: TDateTimeTz;
  out Offset: TTimedelta): Boolean; overload;
function Dst(const DT: TDateTimeTz; out Offset: TTimedelta): Boolean;
  overload;
function TzName(const DT: TDateTimeTz; out Name: string): Boolean; overload;

{ datetime.now(tz); without a zone, the local time }
function Now(Tz: TTzInfo = nil): TDateTimeTz;
function FromTimestamp(Timestamp: Double; Tz: TTzInfo = nil): TDateTimeTz;
function Timestamp(const DT: TDateTimeTz): Double;
{ combine(date, time), with the zone and the fold of the time }
function Combine(const D: TDateRec; const T: TTimeTz): TDateTimeTz; overload;
function Combine(const D: TDateRec; const T: TTimeTz;
  Tz: TTzInfo): TDateTimeTz; overload;
{ timetz() }
function TimeOf(const DT: TDateTimeTz): TTimeTz;
{ astimezone(tz); without a zone, the one of the host }
function AsTimezone(const DT: TDateTimeTz; Tz: TTzInfo = nil): TDateTimeTz;

function Add(const DT: TDateTimeTz; const Delta: TTimedelta): TDateTimeTz;
function Sub(const DT: TDateTimeTz; const Delta: TTimedelta): TDateTimeTz;
{ A - B }
function Diff(const A, B: TDateTimeTz): TTimedelta;
{ A = B; a naive and an aware one are never equal }
function Equal(const A, B: TDateTimeTz): Boolean; overload;
{ below 0 for A < B; raises for a naive and an aware one }
function Compare(const A, B: TDateTimeTz): Integer; overload;

{ TimeSpec is auto, hours, minutes, seconds, milliseconds or
  microseconds }
function IsoFormat(const DT: TDateTimeTz; const Sep: string = 'T';
  const TimeSpec: string = 'auto'): string; overload;
{ str() }
function Text(const DT: TDateTimeTz): string; overload;
function Repr(const DT: TDateTimeTz): string; overload;
function StrFTime(const DT: TDateTimeTz; const Fmt: string): string; overload;
function FromIsoFormat(const S: string): TDateTimeTz;
{ datetime.strptime }
function StrPTime(const Input, Fmt: string): TDateTimeTz;
function TimeTuple(const DT: TDateTimeTz): TStructTime;
function UtcTimeTuple(const DT: TDateTimeTz): TStructTime;
{ hash() of a datetime, a date, a timedelta and a time }
function Hash(const DT: TDateTimeTz): Int64; overload;
function Hash(const D: TDateRec): Int64; overload;
function Hash(const D: TTimedelta): Int64; overload;
function Hash(const T: TTimeTz): Int64; overload;

{ ---- time ---- }

function MakeTime(Hour: Integer = 0; Minute: Integer = 0;
  Second: Integer = 0; Microsecond: Integer = 0; Tz: TTzInfo = nil;
  Fold: Integer = 0): TTimeTz;
function UtcOffset(const T: TTimeTz; out Offset: TTimedelta): Boolean;
  overload;
function Dst(const T: TTimeTz; out Offset: TTimedelta): Boolean; overload;
function TzName(const T: TTimeTz; out Name: string): Boolean; overload;
function Equal(const A, B: TTimeTz): Boolean; overload;
function Compare(const A, B: TTimeTz): Integer; overload;
function IsoFormat(const T: TTimeTz;
  const TimeSpec: string = 'auto'): string; overload;
function Repr(const T: TTimeTz): string; overload;
function StrFTime(const T: TTimeTz; const Fmt: string): string; overload;
function TimeFromIsoFormat(const S: string): TTimeTz;

implementation

uses
  StringX, DateTimeLocal, PyHash;

var
  { the objects that the functions Timezone and Utc have made }
  Zones: array of TTimezone;
  UtcZone: TTimezone;
  Lock: TRTLCriticalSection;

function ZeroDelta: TTimedelta;
begin
  Result := DateTimeX.TimedeltaMake(0, 0, 0);
end;

function IsZero(const D: TTimedelta): Boolean;
begin
  Result := (D.Days = 0) and (D.Seconds = 0) and (D.Microseconds = 0);
end;

{ the fields of DT without its zone }
function Naive(const DT: TDateTimeTz): TDateTimeRec;
begin
  Result.Date := DT.Date;
  Result.Time := DT.Time;
  Result.HasTz := False;
  Result.OffsetSeconds := 0;
  Result.OffsetMicroseconds := 0;
end;

function WithZone(const R: TDateTimeRec; Tz: TTzInfo;
  Fold: Integer = 0): TDateTimeTz;
begin
  Result.Date := R.Date;
  Result.Time := R.Time;
  Result.Fold := Fold;
  Result.Tz := Tz;
end;

{ ---- tzinfo ---- }

procedure NotImplemented(const Name: string);
begin
  { DOWNPORT: raise -> error code }
  raise EDateTimeError.CreateFmt('a tzinfo subclass must implement %s()',
    [Name]);
end;

function TTzInfo.UtcOffset(DT: PDateTimeTz; out Offset: TTimedelta): Boolean;
begin
  Offset := ZeroDelta;
  Result := False;
  NotImplemented('utcoffset');
end;

function TTzInfo.Dst(DT: PDateTimeTz; out Offset: TTimedelta): Boolean;
begin
  Offset := ZeroDelta;
  Result := False;
  NotImplemented('dst');
end;

function TTzInfo.TzName(DT: PDateTimeTz; out Name: string): Boolean;
begin
  Name := '';
  Result := False;
  NotImplemented('tzname');
end;

{ call_tzinfo_method: a zone may not give a day or more }
procedure CheckResult(const Offset: TTimedelta);
begin
  if (Offset.Days < -1) or (Offset.Days >= 1) or ((Offset.Days = -1) and
    (Offset.Seconds = 0) and (Offset.Microseconds < 1)) then
    { DOWNPORT: raise -> error code }
    raise EDateTimeError.Create('offset must be a timedelta strictly ' +
      'between -timedelta(hours=24) and timedelta(hours=24).');
end;

function CallUtcOffset(Tz: TTzInfo; DT: PDateTimeTz;
  out Offset: TTimedelta): Boolean;
begin
  Offset := ZeroDelta;
  { None for a naive one }
  if Tz = nil then
    Exit(False);
  Result := Tz.UtcOffset(DT, Offset);
  if Result then
    CheckResult(Offset);
end;

function CallDst(Tz: TTzInfo; DT: PDateTimeTz;
  out Offset: TTimedelta): Boolean;
begin
  Offset := ZeroDelta;
  if Tz = nil then
    Exit(False);
  Result := Tz.Dst(DT, Offset);
  if Result then
    CheckResult(Offset);
end;

function CallTzName(Tz: TTzInfo; DT: PDateTimeTz; out Name: string): Boolean;
begin
  Name := '';
  Result := (Tz <> nil) and Tz.TzName(DT, Name);
end;

procedure CheckOwnZone(Tz: TTzInfo; const DT: TDateTimeTz);
begin
  if DT.Tz <> Tz then
    { DOWNPORT: raise -> error code }
    raise EDateTimeError.Create('fromutc: dt.tzinfo is not self');
end;

{ tzinfo_fromutc }
function TTzInfo.FromUtc(const DT: TDateTimeTz): TDateTimeTz;
var
  Offset, DstOffset: TTimedelta;
begin
  CheckOwnZone(Self, DT);
  if not CallUtcOffset(Self, @DT, Offset) then
    { DOWNPORT: raise -> error code }
    raise EDateTimeError.Create(
      'fromutc: non-None utcoffset() result required');
  if not CallDst(Self, @DT, DstOffset) then
    { DOWNPORT: raise -> error code }
    raise EDateTimeError.Create('fromutc: non-None dst() result required');
  { the standard time of the zone; only there dst() can tell what holds }
  Result := DateTimeTz.Add(DT, DateTimeX.TimedeltaSub(Offset, DstOffset));
  if not CallDst(Self, @Result, DstOffset) then
    { DOWNPORT: raise -> error code }
    raise EDateTimeError.Create('fromutc: tz.dst() gave inconsistent ' +
      'results; cannot convert');
  if not IsZero(DstOffset) then
    Result := DateTimeTz.Add(Result, DstOffset);
end;

function TTzInfo.Repr: string;
begin
  Result := '<' + ClassName + ' object>';
end;

function TTzInfo.Text: string;
begin
  Result := Repr;
end;

{ ---- timezone ---- }

constructor TTimezone.Create(const AOffset: TTimedelta; AHasName: Boolean;
  const AName: string);
begin
  inherited Create;
  DateTimeX.CheckUtcOffset(AOffset);
  FOffset := AOffset;
  FHasName := AHasName;
  FName := AName;
end;

function TTimezone.UtcOffset(DT: PDateTimeTz;
  out Offset: TTimedelta): Boolean;
begin
  { the same at any time, so DT does not matter }
  Offset := FOffset;
  Result := True;
end;

function TTimezone.Dst(DT: PDateTimeTz; out Offset: TTimedelta): Boolean;
begin
  { None, also if there is a DT }
  Offset := ZeroDelta;
  Result := False;
end;

function TTimezone.TzName(DT: PDateTimeTz; out Name: string): Boolean;
begin
  Name := Text;
  Result := True;
end;

function TTimezone.FromUtc(const DT: TDateTimeTz): TDateTimeTz;
begin
  CheckOwnZone(Self, DT);
  Result := DateTimeTz.Add(DT, FOffset);
end;

function TTimezone.Repr: string;
begin
  if Self = UtcZone then
    Exit('datetime.timezone.utc');
  Result := 'datetime.timezone(' + DateTimeX.TimedeltaRepr(FOffset);
  if FHasName then
    Result := Result + ', ' + StringX.PythonReprStr(FName);
  Result := Result + ')';
end;

function TTimezone.Text: string;
begin
  if FHasName then
    Result := FName
  else if IsZero(FOffset) then
    Result := 'UTC'
  else
    Result := 'UTC' + DateTimeX.FormatUtcOffset(FOffset, ':');
end;

{ the object for this offset and name, a new one only the first time }
function FindTimezone(const Offset: TTimedelta; HasName: Boolean;
  const Name: string): TTimezone;
var
  I: Integer;
begin
  EnterCriticalSection(Lock);
  try
    for I := 0 to High(Zones) do
    begin
      Result := Zones[I];
      if (Result.FHasName = HasName) and (Result.FName = Name) and
        (DateTimeX.TimedeltaCompare(Result.FOffset, Offset) = 0) then
        Exit;
    end;
    { it raises if the offset is a day or more }
    Result := TTimezone.Create(Offset, HasName, Name);
    SetLength(Zones, Length(Zones) + 1);
    Zones[High(Zones)] := Result;
  finally
    LeaveCriticalSection(Lock);
  end;
end;

function Utc: TTimezone;
begin
  Result := UtcZone;
end;

function Timezone(const Offset: TTimedelta): TTimezone;
begin
  Result := FindTimezone(Offset, False, '');
end;

function Timezone(const Offset: TTimedelta; const Name: string): TTimezone;
begin
  Result := FindTimezone(Offset, True, Name);
end;

function SameTimezone(A, B: TTzInfo): Boolean;
begin
  if (A is TTimezone) and (B is TTimezone) then
    { the names do not matter }
    Result := DateTimeX.TimedeltaCompare(TTimezone(A).FOffset,
      TTimezone(B).FOffset) = 0
  else
    Result := A = B;
end;

{ ---- datetime ---- }

procedure CheckFold(Fold: Integer);
begin
  if (Fold <> 0) and (Fold <> 1) then
    { DOWNPORT: raise -> error code }
    raise EDateTimeError.Create('fold must be either 0 or 1');
end;

procedure Check(const T: TTimeTz);
begin
  DateTimeX.TimeCreate(T.Time.Hour, T.Time.Minute, T.Time.Second,
    T.Time.Microsecond);
  CheckFold(T.Fold);
end;

procedure Check(const DT: TDateTimeTz);
begin
  DateTimeX.DateCreate(DT.Date.Year, DT.Date.Month, DT.Date.Day);
  Check(TimeOf(DT));
end;

function Make(Year, Month, Day: Integer; Hour: Integer; Minute: Integer;
  Second: Integer; Microsecond: Integer; Tz: TTzInfo;
  Fold: Integer): TDateTimeTz;
begin
  CheckFold(Fold);
  Result := WithZone(DateTimeX.DateTimeCreate(Year, Month, Day, Hour, Minute,
    Second, Microsecond), Tz, Fold);
end;

function FromRec(const R: TDateTimeRec): TDateTimeTz;
begin
  Result := WithZone(R, nil);
  if R.HasTz then
    Result.Tz := Timezone(DateTimeX.TimedeltaMake(0, R.OffsetSeconds,
      R.OffsetMicroseconds));
  { Python has only one object for it }
  if SameTimezone(Result.Tz, UtcZone) then
    Result.Tz := UtcZone;
end;

function ToRec(const DT: TDateTimeTz): TDateTimeRec;
var
  Offset: TTimedelta;
  Us: Int64;
begin
  Result := Naive(DT);
  Result.HasTz := UtcOffset(DT, Offset);
  if Result.HasTz then
  begin
    { both parts have the sign of the offset }
    Us := (Offset.Days * 86400 + Offset.Seconds) * 1000000 +
      Offset.Microseconds;
    Result.OffsetSeconds := Integer(Us div 1000000);
    Result.OffsetMicroseconds := Integer(Us mod 1000000);
  end;
end;

function UtcOffset(const DT: TDateTimeTz; out Offset: TTimedelta): Boolean;
begin
  Result := CallUtcOffset(DT.Tz, @DT, Offset);
end;

function Dst(const DT: TDateTimeTz; out Offset: TTimedelta): Boolean;
begin
  Result := CallDst(DT.Tz, @DT, Offset);
end;

function TzName(const DT: TDateTimeTz; out Name: string): Boolean;
begin
  Result := CallTzName(DT.Tz, @DT, Name);
end;

function Now(Tz: TTzInfo): TDateTimeTz;
var
  Fold: Integer;
begin
  if Tz <> nil then
    Exit(Tz.FromUtc(WithZone(DateTimeX.DateTimeUtcNow, Tz)));
  Result := WithZone(DateTimeX.DateTimeNow, nil);
  { the clock may have been set back within the last hours }
  DateTimeLocal.FromLocalTimestamp(DateTimeX.DateTimeTimestamp(
    DateTimeX.DateTimeNowWithOffset(0)), Fold);
  Result.Fold := Fold;
end;

function FromTimestamp(Timestamp: Double; Tz: TTzInfo): TDateTimeTz;
var
  Fold: Integer;
  R: TDateTimeRec;
begin
  if Tz <> nil then
    Exit(Tz.FromUtc(WithZone(DateTimeX.DateTimeUtcFromTimestamp(Timestamp),
      Tz)));
  R := DateTimeLocal.FromLocalTimestamp(Timestamp, Fold);
  Result := WithZone(R, nil, Fold);
end;

function Timestamp(const DT: TDateTimeTz): Double;
begin
  if DT.Tz = nil then
    Result := DateTimeLocal.LocalTimestamp(Naive(DT), DT.Fold)
  else
    { a zone without an offset raises here }
    Result := DateTimeX.TimedeltaTotalSeconds(Diff(DT,
      Make(1970, 1, 1, 0, 0, 0, 0, UtcZone)));
end;

function Combine(const D: TDateRec; const T: TTimeTz): TDateTimeTz;
begin
  Result := Combine(D, T, T.Tz);
end;

function Combine(const D: TDateRec; const T: TTimeTz;
  Tz: TTzInfo): TDateTimeTz;
begin
  Result.Date := D;
  Result.Time := T.Time;
  Result.Fold := T.Fold;
  Result.Tz := Tz;
end;

function TimeOf(const DT: TDateTimeTz): TTimeTz;
begin
  Result.Time := DT.Time;
  Result.Fold := DT.Fold;
  Result.Tz := DT.Tz;
end;

{ the zone of the host at the local time DT, or at the UTC time DT }
function LocalZone(const DT: TDateTimeTz; IsUtc: Boolean): TTimezone;
var
  Seconds: Integer;
  Name: string;
  R: TDateTimeRec;
begin
  R := Naive(DT);
  if IsUtc then
  begin
    { it has an offset now, so it is no local time }
    R.HasTz := True;
    R := DateTimeLocal.AsLocalTimezone(R, 0, Name);
    Seconds := R.OffsetSeconds;
  end
  else
    DateTimeLocal.LocalTimezoneOf(R, DT.Fold, Seconds, Name);
  Result := Timezone(DateTimeX.TimedeltaMake(0, Seconds), Name);
end;

{ datetime_astimezone }
function AsTimezone(const DT: TDateTimeTz; Tz: TTzInfo): TDateTimeTz;
var
  Offset: TTimedelta;
  Own: TTzInfo;
begin
  Own := DT.Tz;
  if Own = nil then
    Own := LocalZone(DT, False);
  { its own zone changes nothing }
  if Own = Tz then
    Exit(DT);
  if not CallUtcOffset(Own, @DT, Offset) then
  begin
    { a zone that does not know its offset counts as no zone }
    Own := LocalZone(DT, False);
    if Own = Tz then
      Exit(DT);
    CallUtcOffset(Own, @DT, Offset);
  end;
  Result := Sub(DT, Offset);
  { the zone of the host depends on the time, which is UTC now }
  if Tz = nil then
    Tz := LocalZone(Result, True);
  Result.Tz := Tz;
  Result := Tz.FromUtc(Result);
end;

function Add(const DT: TDateTimeTz; const Delta: TTimedelta): TDateTimeTz;
begin
  { the clock on the wall moves; the fold is gone }
  Result := WithZone(DateTimeX.DateTimeAddTimedelta(Naive(DT), Delta), DT.Tz);
end;

function Sub(const DT: TDateTimeTz; const Delta: TTimedelta): TDateTimeTz;
begin
  Result := WithZone(DateTimeX.DateTimeSubTimedelta(Naive(DT), Delta), DT.Tz);
end;

{ the difference of the clocks, then that of the offsets }
function DiffWith(const A, B: TDateTimeTz;
  const OffsetA, OffsetB: TTimedelta): TTimedelta;
begin
  Result := DateTimeX.DateTimeDiff(Naive(A), Naive(B));
  if DateTimeX.TimedeltaCompare(OffsetA, OffsetB) <> 0 then
    Result := DateTimeX.TimedeltaSub(Result,
      DateTimeX.TimedeltaSub(OffsetA, OffsetB));
end;

function Diff(const A, B: TDateTimeTz): TTimedelta;
var
  OffsetA, OffsetB: TTimedelta;
begin
  { within one zone only the clock on the wall counts }
  if A.Tz = B.Tz then
    Exit(DateTimeX.DateTimeDiff(Naive(A), Naive(B)));
  if UtcOffset(A, OffsetA) <> UtcOffset(B, OffsetB) then
    { DOWNPORT: raise -> error code }
    raise EDateTimeError.Create(
      'can''t subtract offset-naive and offset-aware datetimes');
  Result := DiffWith(A, B, OffsetA, OffsetB);
end;

{ pep495_eq_exception: a time whose offset depends on the fold is equal to
  no time of another zone }
function DependsOnFold(const DT: TDateTimeTz; HasOffset: Boolean;
  const Offset: TTimedelta): Boolean;
var
  Flipped: TDateTimeTz;
  Other: TTimedelta;
begin
  Flipped := DT;
  Flipped.Fold := 1 - DT.Fold;
  Result := (UtcOffset(Flipped, Other) <> HasOffset) or
    (DateTimeX.TimedeltaCompare(Offset, Other) <> 0);
end;

{ datetime_richcompare; Mixed is True for a naive and an aware one, and
  Order is 0 for equal ones }
procedure RichCompare(const A, B: TDateTimeTz; ForEqual: Boolean;
  out Mixed: Boolean; out Order: Integer);
var
  OffsetA, OffsetB, D: TTimedelta;
  HasA, HasB: Boolean;
begin
  Mixed := False;
  if A.Tz = B.Tz then
  begin
    Order := DateTimeX.TimedeltaCompare(Diff(A, B), ZeroDelta);
    Exit;
  end;
  HasA := UtcOffset(A, OffsetA);
  HasB := UtcOffset(B, OffsetB);
  Mixed := HasA <> HasB;
  Order := 1;
  if Mixed then
    Exit;
  D := DiffWith(A, B, OffsetA, OffsetB);
  Order := DateTimeX.TimedeltaCompare(D, ZeroDelta);
  if ForEqual and (Order = 0) and (DependsOnFold(A, HasA, OffsetA) or
    DependsOnFold(B, HasB, OffsetB)) then
    Order := 1;
end;

function Equal(const A, B: TDateTimeTz): Boolean;
var
  Mixed: Boolean;
  Order: Integer;
begin
  RichCompare(A, B, True, Mixed, Order);
  Result := Order = 0;
end;

function Compare(const A, B: TDateTimeTz): Integer;
var
  Mixed: Boolean;
begin
  RichCompare(A, B, False, Mixed, Result);
  if Mixed then
    { DOWNPORT: raise -> error code }
    raise EDateTimeError.Create(
      'can''t compare offset-naive and offset-aware datetimes');
end;

{ ---- as text ---- }

function FormatTime(const T: TTimeRec; const TimeSpec: string): string;
begin
  Result := Format('%.2d:%.2d:%.2d', [T.Hour, T.Minute, T.Second]);
  case TimeSpec of
    'auto':
      { the microseconds only if there are any }
      if T.Microsecond <> 0 then
        Result := Result + Format('.%.6d', [T.Microsecond]);
    'hours': Result := Copy(Result, 1, 2);
    'minutes': Result := Copy(Result, 1, 5);
    'seconds': ;
    'milliseconds':
      { cut, not rounded }
      Result := Result + Format('.%.3d', [T.Microsecond div 1000]);
    'microseconds': Result := Result + Format('.%.6d', [T.Microsecond]);
  else
    { DOWNPORT: raise -> error code }
    raise EDateTimeError.Create('Unknown timespec value');
  end;
end;

function IsoFormat(const DT: TDateTimeTz; const Sep: string;
  const TimeSpec: string): string;
var
  Offset: TTimedelta;
begin
  Result := DateTimeX.DateIsoFormat(DT.Date) + Sep +
    FormatTime(DT.Time, TimeSpec);
  if UtcOffset(DT, Offset) then
    Result := Result + DateTimeX.FormatUtcOffset(Offset, ':');
end;

function Text(const DT: TDateTimeTz): string;
begin
  Result := IsoFormat(DT, ' ');
end;

{ the fields after the minute, and what only some have }
function ReprEnd(const T: TTimeRec; Fold: Integer; Tz: TTzInfo;
  FoldFirst: Boolean): string;
var
  Zone: string;
begin
  Result := Format('%d, %d', [T.Hour, T.Minute]);
  if (T.Second <> 0) or (T.Microsecond <> 0) then
    Result := Result + Format(', %d', [T.Second]);
  if T.Microsecond <> 0 then
    Result := Result + Format(', %d', [T.Microsecond]);
  Zone := '';
  if Tz <> nil then
    Zone := ', tzinfo=' + Tz.Repr;
  { Python has them in a different order for a time }
  if Fold = 0 then
    Result := Result + Zone + ')'
  else if FoldFirst then
    Result := Result + ', fold=1' + Zone + ')'
  else
    Result := Result + Zone + ', fold=1)';
end;

function Repr(const DT: TDateTimeTz): string;
begin
  Result := Format('datetime.datetime(%d, %d, %d, ', [DT.Date.Year,
    DT.Date.Month, DT.Date.Day]) + ReprEnd(DT.Time, DT.Fold, DT.Tz, True);
end;

{ wrap_strftime: %z, %:z and %Z are replaced here, as only the zone knows
  them; the rest is for DateTimeX }
function FormatWithZone(const R: TDateTimeRec; const Fmt: string;
  Tz: TTzInfo; DT: PDateTimeTz): string;
var
  I: Integer;
  NewFmt, Name: string;
  Offset: TTimedelta;
begin
  NewFmt := '';
  I := 1;
  while I <= Length(Fmt) do
  begin
    { a % at the end stays as it is }
    if (Fmt[I] <> '%') or (I = Length(Fmt)) then
    begin
      NewFmt := NewFmt + Fmt[I];
      Inc(I);
    end
    else if Fmt[I + 1] = 'Z' then
    begin
      if CallTzName(Tz, DT, Name) then
        { a % in the name is no code }
        NewFmt := NewFmt + StringReplace(Name, '%', '%%', [rfReplaceAll]);
      Inc(I, 2);
    end
    else if Fmt[I + 1] = 'z' then
    begin
      if CallUtcOffset(Tz, DT, Offset) then
        NewFmt := NewFmt + DateTimeX.FormatUtcOffset(Offset, '');
      Inc(I, 2);
    end
    else if Copy(Fmt, I, 3) = '%:z' then
    begin
      if CallUtcOffset(Tz, DT, Offset) then
        NewFmt := NewFmt + DateTimeX.FormatUtcOffset(Offset, ':');
      Inc(I, 3);
    end
    else
    begin
      { both characters, so that %% is not read as a new % }
      NewFmt := NewFmt + Copy(Fmt, I, 2);
      Inc(I, 2);
    end;
  end;
  Result := DateTimeX.DateTimeFormat(R, NewFmt);
end;

function StrFTime(const DT: TDateTimeTz; const Fmt: string): string;
var
  Offset: TTimedelta;
begin
  { Python makes the timetuple first, which asks the zone for dst() }
  Dst(DT, Offset);
  Result := FormatWithZone(Naive(DT), Fmt, DT.Tz, @DT);
end;

function FromIsoFormat(const S: string): TDateTimeTz;
begin
  Result := FromRec(DateTimeX.DateTimeFromIsoFormat(S));
end;

{ _strptime._strptime_datetime }
function StrPTime(const Input, Fmt: string): TDateTimeTz;
var
  P: TStrptimeResult;
  Offset: TTimedelta;
  Names: TStringArray;
begin
  Names := TimeX.TzName;
  P := DateTimeX.StrptimeParse(Input, Fmt, Names[0], Names[1],
    TimeX.Daylight <> 0);
  Result := Make(P.Year, P.Month, P.Day, P.Hour, P.Minute, P.Second,
    P.Fraction);
  { a name alone gives no zone }
  if not P.HasGmtoff then
    Exit;
  Offset := DateTimeX.TimedeltaMake(0, P.Gmtoff, P.GmtoffFraction);
  if P.HasZone and (P.Zone <> '') then
    Result.Tz := Timezone(Offset, P.Zone)
  else if IsZero(Offset) then
    Result.Tz := UtcZone
  else
    Result.Tz := Timezone(Offset);
end;

function Tuple(const DT: TDateTimeTz; IsDst: Integer): TStructTime;
begin
  Result := TimeX.StructTime([DT.Date.Year, DT.Date.Month, DT.Date.Day,
    DT.Time.Hour, DT.Time.Minute, DT.Time.Second,
    DateTimeX.DateWeekday(DT.Date), DateTimeX.DateDayOfYear(DT.Date),
    IsDst]);
end;

function TimeTuple(const DT: TDateTimeTz): TStructTime;
var
  Offset: TTimedelta;
begin
  if Dst(DT, Offset) then
    Result := Tuple(DT, Ord(not IsZero(Offset)))
  else
    { not known }
    Result := Tuple(DT, -1);
end;

function UtcTimeTuple(const DT: TDateTimeTz): TStructTime;
var
  Offset: TTimedelta;
begin
  if UtcOffset(DT, Offset) then
    Result := Tuple(Sub(DT, Offset), 0)
  else
    Result := Tuple(DT, 0);
end;

{ ---- time ---- }

function MakeTime(Hour: Integer; Minute: Integer; Second: Integer;
  Microsecond: Integer; Tz: TTzInfo; Fold: Integer): TTimeTz;
begin
  Result.Time := DateTimeX.TimeCreate(Hour, Minute, Second, Microsecond);
  CheckFold(Fold);
  Result.Fold := Fold;
  Result.Tz := Tz;
end;

{ the methods of the zone get None, as there is no date }
function UtcOffset(const T: TTimeTz; out Offset: TTimedelta): Boolean;
begin
  Result := CallUtcOffset(T.Tz, nil, Offset);
end;

function Dst(const T: TTimeTz; out Offset: TTimedelta): Boolean;
begin
  Result := CallDst(T.Tz, nil, Offset);
end;

function TzName(const T: TTimeTz; out Name: string): Boolean;
begin
  Result := CallTzName(T.Tz, nil, Name);
end;

{ time_richcompare }
function CompareTimes(const A, B: TTimeTz; out Mixed: Boolean): Integer;
var
  OffsetA, OffsetB, D: TTimedelta;
begin
  Mixed := False;
  D := DateTimeX.TimedeltaMake(0, 0, DateTimeX.TimeToMicroseconds(A.Time) -
    DateTimeX.TimeToMicroseconds(B.Time));
  if A.Tz <> B.Tz then
  begin
    Mixed := UtcOffset(A, OffsetA) <> UtcOffset(B, OffsetB);
    { this may be before or after the day, which does not matter }
    D := DateTimeX.TimedeltaSub(D, DateTimeX.TimedeltaSub(OffsetA, OffsetB));
  end;
  Result := DateTimeX.TimedeltaCompare(D, ZeroDelta);
end;

function Equal(const A, B: TTimeTz): Boolean;
var
  Mixed: Boolean;
begin
  Result := (CompareTimes(A, B, Mixed) = 0) and not Mixed;
end;

function Compare(const A, B: TTimeTz): Integer;
var
  Mixed: Boolean;
begin
  Result := CompareTimes(A, B, Mixed);
  if Mixed then
    { DOWNPORT: raise -> error code }
    raise EDateTimeError.Create(
      'can''t compare offset-naive and offset-aware times');
end;

function IsoFormat(const T: TTimeTz; const TimeSpec: string): string;
var
  Offset: TTimedelta;
begin
  Result := FormatTime(T.Time, TimeSpec);
  if UtcOffset(T, Offset) then
    Result := Result + DateTimeX.FormatUtcOffset(Offset, ':');
end;

function Repr(const T: TTimeTz): string;
begin
  Result := 'datetime.time(' + ReprEnd(T.Time, T.Fold, T.Tz, False);
end;

function StrFTime(const T: TTimeTz; const Fmt: string): string;
var
  R: TDateTimeRec;
begin
  { some date is needed; Python takes this one }
  R := DateTimeX.DateTimeCreate(1900, 1, 1, T.Time.Hour, T.Time.Minute,
    T.Time.Second, T.Time.Microsecond);
  Result := FormatWithZone(R, Fmt, T.Tz, nil);
end;

function TimeFromIsoFormat(const S: string): TTimeTz;
var
  HasTz: Boolean;
  OffsetUs: Int64;
begin
  Result.Time := DateTimeX.TimeFromIsoFormat(S, HasTz, OffsetUs);
  Result.Fold := 0;
  Result.Tz := nil;
  if HasTz and (OffsetUs = 0) then
    Result.Tz := UtcZone
  else if HasTz then
    Result.Tz := Timezone(DateTimeX.TimedeltaMake(0, 0, OffsetUs));
end;

procedure FreeZones;
var
  I: Integer;
begin
  for I := 0 to High(Zones) do
    Zones[I].Free;
  Zones := nil;
end;

{ ---- hash() ---- }

function TTzInfo.Hash: Int64;
begin
  { _Py_HashPointer: the low bits of an address are always 0 }
  Result := Int64(RorQWord(PtrUInt(Pointer(Self)), 4));
  if Result = -1 then
    Result := -2;
end;

function TTimezone.Hash: Int64;
begin
  { the name does not count, as == does not look at it }
  Result := DateTimeTz.Hash(FOffset);
end;

{ the bytes that CPython holds a date in, the high byte first }
procedure PutDate(var Data: TByteArray; const D: TDateRec);
begin
  Data[0] := D.Year shr 8;
  Data[1] := D.Year and $FF;
  Data[2] := D.Month;
  Data[3] := D.Day;
end;

procedure PutTime(var Data: TByteArray; At: Integer; const T: TTimeRec);
begin
  Data[At] := T.Hour;
  Data[At + 1] := T.Minute;
  Data[At + 2] := T.Second;
  Data[At + 3] := T.Microsecond shr 16;
  Data[At + 4] := (T.Microsecond shr 8) and $FF;
  Data[At + 5] := T.Microsecond and $FF;
end;

function Hash(const D: TTimedelta): Int64;
begin
  Result := PyHash.HashTuple([PyHash.HashInt(D.Days),
    PyHash.HashInt(D.Seconds), PyHash.HashInt(D.Microseconds)]);
end;

function Hash(const D: TDateRec): Int64;
var
  Data: TByteArray;
begin
  Data := nil;
  SetLength(Data, 4);
  PutDate(Data, D);
  Result := PyHash.HashBytes(Data);
end;

{ the clock as a time since the start of day 0 }
function SinceMidnight(Days: Integer; const T: TTimeRec): TTimedelta;
begin
  Result := DateTimeX.TimedeltaMake(Days,
    (T.Hour * 60 + T.Minute) * 60 + T.Second, T.Microsecond);
end;

function Hash(const DT: TDateTimeTz): Int64;
var
  First: TDateTimeTz;
  Offset: TTimedelta;
  Data: TByteArray;
begin
  { equal times must have equal hashes, so the fold does not count }
  First := DT;
  First.Fold := 0;
  if UtcOffset(First, Offset) then
    Exit(DateTimeTz.Hash(DateTimeX.TimedeltaSub(
      SinceMidnight(DateTimeX.DateOrdinal(DT.Date), DT.Time), Offset)));
  Data := nil;
  SetLength(Data, 10);
  PutDate(Data, DT.Date);
  PutTime(Data, 4, DT.Time);
  Result := PyHash.HashBytes(Data);
end;

function Hash(const T: TTimeTz): Int64;
var
  First: TTimeTz;
  Offset: TTimedelta;
  Data: TByteArray;
begin
  First := T;
  First.Fold := 0;
  if UtcOffset(First, Offset) then
    Exit(DateTimeTz.Hash(DateTimeX.TimedeltaSub(
      SinceMidnight(0, T.Time), Offset)));
  Data := nil;
  SetLength(Data, 6);
  PutTime(Data, 0, T.Time);
  Result := PyHash.HashBytes(Data);
end;

initialization
  InitCriticalSection(Lock);
  { timezone(timedelta(0)) is this object as well }
  UtcZone := FindTimezone(ZeroDelta, False, '');

finalization
  FreeZones;
  DoneCriticalSection(Lock);

end.
