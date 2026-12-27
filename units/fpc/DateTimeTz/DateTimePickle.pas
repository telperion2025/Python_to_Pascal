unit DateTimePickle;

{ DateTimePickle - pickling for the types of Python's datetime module.

  The unit Pickle writes and reads trees of TPickleValue, which have dates,
  times, datetimes, timedeltas and zones as plain fields. This unit turns
  the records of DateTimeX and DateTimeTz into such values and back, so that

    Pickle.PickleDumps(DateTimePickle.FromDateTime(DT), 4)

  gives the bytes of pickle.dumps(dt, 4) in Python. Translated from the
  __reduce__ methods of CPython 3.12.13 Modules/_datetimemodule.c and
  Modules/_zoneinfo.c. See NOTICE.md for attribution (PSF-2.0; full license
  text in LICENSE-PSF.txt).

  Adaptations:
    - A zone can be a timezone or a ZoneInfo of the unit ZoneInfoTz. Python
      writes the zone of a class of the program as the name of its class,
      which Pascal cannot look up when it reads; here this raises
      EPicklingError.
    - A TZoneInfoTz of a zone from a file cannot be pickled, as in Python.
    - The zones that ToZone makes belong to a unit (ZoneInfoTz, DateTimeTz
      or this one) and stay until the program ends.
    - This unit also gives ReprLib, and with it PPrint, the comparison of
      datetimes that have a ZoneInfo. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, DateTimeX, DateTimeTz, Pickle;

function FromDate(const D: TDateRec): TPickleValue;
function FromTimedelta(const D: TTimedelta): TPickleValue;
function FromZone(Tz: TTzInfo): TPickleValue;
function FromTime(const T: TTimeTz): TPickleValue;
function FromDateTime(const DT: TDateTimeTz): TPickleValue;

{ the way back; a value of another kind raises EPickleTypeError }
function ToDate(const V: TPickleValue): TDateRec;
function ToTimedelta(const V: TPickleValue): TTimedelta;
function ToZone(const V: TPickleValue): TTzInfo;
function ToTime(const V: TPickleValue): TTimeTz;
function ToDateTime(const V: TPickleValue): TDateTimeTz;

implementation

uses
  ZoneInfo, ZoneInfoTz, ReprLib;

var
  { the zones made for ZoneInfo.no_cache }
  Own: array of TZoneInfoTz;
  Lock: TRTLCriticalSection;

procedure Need(const V: TPickleValue; Kind: TPickleKind;
  const Name: string);
begin
  if V.Kind <> Kind then
    { DOWNPORT: raise -> error code }
    raise EPickleTypeError.CreateFmt('datetime.%s expected, not %s',
      [Name, Pickle.PickleTypeName(V)]);
end;

function FromDate(const D: TDateRec): TPickleValue;
begin
  Result := Pickle.PickleDate(D.Year, D.Month, D.Day);
end;

function FromTimedelta(const D: TTimedelta): TPickleValue;
begin
  Result := Pickle.PickleTimedelta(D.Days, D.Seconds, D.Microseconds);
end;

{ a timedelta below one day, as microseconds }
function Micros(const D: TTimedelta): Int64;
begin
  Result := (D.Days * 86400 + D.Seconds) * 1000000 + D.Microseconds;
end;

function FromZone(Tz: TTzInfo): TPickleValue;
var
  Info: TZoneInfoTz;
begin
  if Tz is TTimezone then
  begin
    if TTimezone(Tz).HasName then
      Exit(Pickle.PickleTimezone(Micros(TTimezone(Tz).Offset),
        TTimezone(Tz).Name));
    Exit(Pickle.PickleTimezone(Micros(TTimezone(Tz).Offset)));
  end;
  if Tz is TZoneInfoTz then
  begin
    Info := TZoneInfoTz(Tz);
    if Info.Source = zsFile then
      { DOWNPORT: raise -> error code }
      raise EPicklingError.Create(
        'Cannot pickle a ZoneInfo file from a file stream.');
    Exit(Pickle.PickleZoneInfo(Info.Key, Info.Source = zsCache));
  end;
  { DOWNPORT: raise -> error code }
  if Tz = nil then
    raise EPicklingError.Create('there is no zone to pickle');
  raise EPicklingError.Create('cannot pickle a ' + Tz.ClassName +
    ' object');
end;

function FromTime(const T: TTimeTz): TPickleValue;
begin
  Result := Pickle.PickleTime(T.Time.Hour, T.Time.Minute, T.Time.Second,
    T.Time.Microsecond);
  Result.DTFold := T.Fold;
  if T.Tz <> nil then
    Result := Pickle.PickleWithZone(Result, FromZone(T.Tz));
end;

function FromDateTime(const DT: TDateTimeTz): TPickleValue;
begin
  Result := Pickle.PickleDateTime(DT.Date.Year, DT.Date.Month,
    DT.Date.Day, DT.Time.Hour, DT.Time.Minute, DT.Time.Second,
    DT.Time.Microsecond);
  Result.DTFold := DT.Fold;
  if DT.Tz <> nil then
    Result := Pickle.PickleWithZone(Result, FromZone(DT.Tz));
end;

function ToDate(const V: TPickleValue): TDateRec;
begin
  Need(V, pkDate, 'date');
  Result.Year := V.DTYear;
  Result.Month := V.DTMonth;
  Result.Day := V.DTDay;
end;

function ToTimedelta(const V: TPickleValue): TTimedelta;
begin
  Need(V, pkTimedelta, 'timedelta');
  Result := DateTimeX.TimedeltaMake(V.TDDays, V.TDSeconds, V.TDMicros);
end;

function NoCacheZone(const Key: string): TZoneInfoTz;
begin
  Result := TZoneInfoTz.Create(ZoneInfo.ZoneInfoNoCache(Key));
  EnterCriticalSection(Lock);
  try
    SetLength(Own, Length(Own) + 1);
    Own[High(Own)] := Result;
  finally
    LeaveCriticalSection(Lock);
  end;
end;

function ToZone(const V: TPickleValue): TTzInfo;
var
  Offset: TTimedelta;
begin
  Need(V, pkTZOffset, 'tzinfo');
  Offset := DateTimeX.TimedeltaMake(0, 0, V.DTOffsetMicros);
  case V.DTZoneKind of
    pzNamed: Result := DateTimeTz.Timezone(Offset, V.DTZoneName);
    pzZoneInfo: Result := ZoneInfoTz.Zone(V.DTZoneName);
    pzZoneInfoNoCache: Result := NoCacheZone(V.DTZoneName);
  else
    Result := DateTimeTz.Timezone(Offset);
  end;
end;

{ the zone of a time or a datetime, or nil }
function ZoneIn(const V: TPickleValue): TTzInfo;
begin
  if V.DTHasTZ then
    Result := ToZone(Pickle.PickleZoneOf(V))
  else
    Result := nil;
end;

function ToTime(const V: TPickleValue): TTimeTz;
begin
  Need(V, pkTime, 'time');
  { as in Python, a pickle with fields out of range is not noticed }
  Result.Time.Hour := V.DTHour;
  Result.Time.Minute := V.DTMinute;
  Result.Time.Second := V.DTSecond;
  Result.Time.Microsecond := V.DTMicro;
  Result.Fold := V.DTFold;
  Result.Tz := ZoneIn(V);
end;

function ToDateTime(const V: TPickleValue): TDateTimeTz;
begin
  Need(V, pkDateTime, 'datetime');
  Result.Date.Year := V.DTYear;
  Result.Date.Month := V.DTMonth;
  Result.Date.Day := V.DTDay;
  Result.Time.Hour := V.DTHour;
  Result.Time.Minute := V.DTMinute;
  Result.Time.Second := V.DTSecond;
  Result.Time.Microsecond := V.DTMicro;
  Result.Fold := V.DTFold;
  Result.Tz := ZoneIn(V);
end;

function CompareValues(const A, B: TPickleValue;
  ForEquality: Boolean): Integer;
var
  Same: Boolean;
begin
  try
    if ForEquality then
    begin
      if A.Kind = pkTime then
        Same := DateTimeTz.Equal(ToTime(A), ToTime(B))
      else
        Same := DateTimeTz.Equal(ToDateTime(A), ToDateTime(B));
      Result := Ord(not Same);
    end
    else if A.Kind = pkTime then
      Result := DateTimeTz.Compare(ToTime(A), ToTime(B))
    else
      Result := DateTimeTz.Compare(ToDateTime(A), ToDateTime(B));
  except
    on E: EDateTimeError do
      { DOWNPORT: raise -> error code }
      raise EPyCompareError.Create(E.Message);
  end;
end;

procedure FreeZones;
var
  I: Integer;
begin
  for I := 0 to High(Own) do
    Own[I].Free;
  Own := nil;
end;

initialization
  InitCriticalSection(Lock);
  ReprLib.DateTimeCompareHook := @CompareValues;

finalization
  ReprLib.DateTimeCompareHook := nil;
  FreeZones;
  DoneCriticalSection(Lock);

end.
