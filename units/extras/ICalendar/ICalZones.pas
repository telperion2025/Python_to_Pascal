unit ICalZones;

{ ICalZones - the time zones of calendar files: which zone a TZID means, and
  which TZID a zone has. A part of ICalendar, which see.

  Translated from icalendar 7.3.3 (icalendar/timezone/tzp.py, zoneinfo.py and
  tzid.py), BSD-2-Clause license; see LICENSE-icalendar.txt and NOTICE.md.

    Zone := ICalZones.LocateZone('W. Europe Standard Time');

  A name is looked up among the zones that calendar files have defined, in
  the IANA database, and among the names that Windows uses. A name such as
  /example.org/Europe/Paris is taken for Europe/Paris, with a
  EGuessedTzIdWarning through the unit Warnings.

  Adaptations:
    - The zones of a file stay known until the program ends or ForgetZones is
      called, as they do in Python (tzp.use_default()). So of two files that
      define different zones of the same name, the first one counts.
    - UTC is the zone Utc of the unit DateTimeTz, which needs no database.
    - A name that the database has only as a folder, such as America, is
      unknown; Python 3.12 fails there with an IsADirectoryError.
    - Not here: pytz as the source of zones.
  Down-port seams:
    - exceptions -> error codes }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Warnings, DateTimeTz;

type
  { GloballyUniqueTZIDGuessed }
  EGuessedTzIdWarning = class(EUserWarning);

{ tzp.timezone: nil for a name that nothing is known about }
function LocateZone(const TzId: string): TTzInfo;
{ False if the zone of a VTIMEZONE is not needed, because its name is in the
  IANA database or a file has defined it before }
function NeedsZone(const TzId: string): Boolean;
{ from now on, TzId means Zone }
procedure RememberZone(const TzId: string; Zone: TTzInfo);
{ forgets the zones of all files that were read }
procedure ForgetZones;

{ tzid_from_tzinfo: False if the zone has no name. All names of UTC are given
  as UTC. }
function ZoneTzId(Zone: TTzInfo; out TzId: string): Boolean;
{ tzid_from_dt: if the zone has no name, what it calls the time DT }
function MomentTzId(const DT: TDateTimeTz; out TzId: string): Boolean;
function IsUtc(const DT: TDateTimeTz): Boolean;
{ tzp.localize_utc: a time without a zone is taken for UTC }
function ToUtc(const DT: TDateTimeTz): TDateTimeTz;

implementation

uses
  Classes, PyTypes, PyStr, StringX, ZoneInfo, ZoneInfoTz, DateUtilTz, ICalTz;

{$I icalendar_zones.inc}

type
  TKnownZone = record
    TzId: string;
    Zone: TTzInfo;
  end;

var
  Known: array of TKnownZone;
  { the names in the database, sorted; nil until they are needed }
  Names: TStringList;
  Lock: TRTLCriticalSection;

function FindKnown(const TzId: string): TTzInfo;
var
  I: Integer;
begin
  Result := nil;
  EnterCriticalSection(Lock);
  try
    for I := 0 to High(Known) do
      if Known[I].TzId = TzId then
        Exit(Known[I].Zone);
  finally
    LeaveCriticalSection(Lock);
  end;
end;

procedure RememberZone(const TzId: string; Zone: TTzInfo);
var
  I: Integer;
begin
  EnterCriticalSection(Lock);
  try
    for I := 0 to High(Known) do
      if Known[I].TzId = TzId then
      begin
        Known[I].Zone := Zone;
        Exit;
      end;
    SetLength(Known, Length(Known) + 1);
    Known[High(Known)].TzId := TzId;
    Known[High(Known)].Zone := Zone;
  finally
    LeaveCriticalSection(Lock);
  end;
end;

procedure ForgetZones;
begin
  EnterCriticalSection(Lock);
  try
    Known := nil;
    FreeAndNil(Names);
  finally
    LeaveCriticalSection(Lock);
  end;
end;

function InDatabase(const TzId: string): Boolean;
var
  Name: string;
begin
  EnterCriticalSection(Lock);
  try
    if Names = nil then
    begin
      Names := TStringList.Create;
      Names.CaseSensitive := True;
      Names.UseLocale := False;
      for Name in ZoneInfo.ZoneInfoAvailable do
        Names.Add(Name);
      Names.Sorted := True;
    end;
    Result := Names.IndexOf(TzId) >= 0;
  finally
    LeaveCriticalSection(Lock);
  end;
end;

function NeedsZone(const TzId: string): Boolean;
var
  Cleaned: string;
begin
  Cleaned := PyStr.Strip(TzId, '/');
  Result := not InDatabase(Cleaned) and not InDatabase(TzId) and
    (FindKnown(Cleaned) = nil);
end;

{ the zone that the database has for a name, or nil }
function DatabaseZone(const Name: string): TTzInfo;
begin
  if Name = 'UTC' then
    Exit(DateTimeTz.Utc);
  Result := nil;
  if Name = '' then
    Exit;
  try
    Result := ZoneInfoTz.Zone(Name);
  except
    { no such zone, or a name that cannot be one }
    on E: EZoneInfoError do
      Result := nil;
    on E: EOSError do
      Result := nil;
    on E: EStreamError do
      Result := nil;
  end;
end;

function LocateZone(const TzId: string): TTzInfo;
var
  Cleaned, Rest: string;
  I, P: Integer;

  function Lookup(const Name: string; Guessed: Boolean): Boolean;
  begin
    LocateZone := FindKnown(Name);
    if LocateZone = nil then
      LocateZone := DatabaseZone(Name);
    Result := LocateZone <> nil;
    if not Result then
      Exit;
    if Guessed then
      Warnings.Warn('Timezone ' + StringX.PythonReprStr(TzId) + ' is a ' +
        'globally unique TZID; guessing it means ' +
        StringX.PythonReprStr(Name) + ' by stripping the vendor prefix. ' +
        'This may be wrong. See RFC 5545 section 3.2.19.',
        EGuessedTzIdWarning);
    RememberZone(Cleaned, LocateZone);
  end;

begin
  Result := nil;
  Cleaned := PyStr.Strip(TzId, '/');
  if Lookup(Cleaned, False) then
    Exit;
  for I := 0 to High(WindowsZones) do
    if WindowsZones[I][0] = Cleaned then
      if Lookup(WindowsZones[I][1], False) then
        Exit;
  if Copy(TzId, 1, 1) = '/' then
  begin
    Rest := Cleaned;
    P := Pos('/', Rest);
    while P > 0 do
    begin
      Delete(Rest, 1, P);
      if Lookup(Rest, True) then
        Exit;
      P := Pos('/', Rest);
    end;
  end;
  Lookup(TzId, False);
end;

function ZoneTzId(Zone: TTzInfo; out TzId: string): Boolean;
var
  Name: string;
begin
  TzId := '';
  if Zone = nil then
    Exit(False);
  if Zone is TTimezone then
    Zone.TzName(nil, TzId)
  else if Zone is TZoneInfoTz then
    TzId := TZoneInfoTz(Zone).Key
  else if Zone is TTzICalZone then
    TzId := TTzICalZone(Zone).TzId
  else if Zone is TTzStr then
    TzId := TTzStr(Zone).Source
  else if Zone is TTzFile then
    TzId := TTzFile(Zone).Key
  else if Zone is TTzUtc then
    TzId := 'UTC';
  Result := TzId <> '';
  for Name in UtcNames do
    if Name = TzId then
      TzId := 'UTC';
end;

function MomentTzId(const DT: TDateTimeTz; out TzId: string): Boolean;
begin
  Result := ZoneTzId(DT.Tz, TzId);
  if not Result and (DT.Tz <> nil) then
    Result := DateTimeTz.TzName(DT, TzId);
end;

function IsUtc(const DT: TDateTimeTz): Boolean;
var
  TzId: string;
begin
  Result := MomentTzId(DT, TzId) and (TzId = 'UTC');
end;

function ToUtc(const DT: TDateTimeTz): TDateTimeTz;
begin
  if DT.Tz <> nil then
    Exit(DateTimeTz.AsTimezone(DT, DateTimeTz.Utc));
  Result := DT;
  Result.Tz := DateTimeTz.Utc;
end;

initialization
  InitCriticalSection(Lock);

finalization
  Names.Free;
  DoneCriticalSection(Lock);

end.
