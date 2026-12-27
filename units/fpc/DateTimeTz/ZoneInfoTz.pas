unit ZoneInfoTz;

{ ZoneInfoTz - the zones of the IANA database as tzinfo objects.

  In Python zoneinfo.ZoneInfo is a subclass of datetime.tzinfo. The unit
  ZoneInfo has its data and rules as a record, and this unit puts such a
  record into a TTzInfo, so that the datetimes of the unit DateTimeTz can
  have it. Translated from CPython 3.12.13 Lib/zoneinfo/_zoneinfo.py. See
  NOTICE.md for attribution (PSF-2.0; full license text in
  LICENSE-PSF.txt).

  Zone('Europe/London') gives one object for each key, as Python's cache
  does. These objects belong to this unit and stay until the program ends;
  what the constructor makes belongs to the program. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, DateTimeX, ZoneInfo, DateTimeTz;

type
  TZoneInfoTz = class(TTzInfo)
  private
    FZone: TZoneInfo;
    function InfoAt(DT: PDateTimeTz; out Info: TZoneTtInfo): Boolean;
  public
    constructor Create(const Zone: TZoneInfo);
    function UtcOffset(DT: PDateTimeTz;
      out Offset: TTimedelta): Boolean; override;
    function Dst(DT: PDateTimeTz; out Offset: TTimedelta): Boolean; override;
    function TzName(DT: PDateTimeTz; out Name: string): Boolean; override;
    function FromUtc(const DT: TDateTimeTz): TDateTimeTz; override;
    function Repr: string; override;
    function Text: string; override;
    { the name in the database, '' for a zone that has none }
    property Key: string read FZone.Key;
    property Source: TZoneSource read FZone.Source;
  end;

{ zoneinfo.ZoneInfo(Key); raises EZoneInfoNotFoundError }
function Zone(const Key: string): TZoneInfoTz;

implementation

uses
  StringX;

var
  Zones: array of TZoneInfoTz;
  Lock: TRTLCriticalSection;

constructor TZoneInfoTz.Create(const Zone: TZoneInfo);
begin
  inherited Create;
  FZone := Zone;
end;

{ _find_trans }
function TZoneInfoTz.InfoAt(DT: PDateTimeTz; out Info: TZoneTtInfo): Boolean;
begin
  { without a date only a zone that never changes has an answer }
  if DT = nil then
    Exit(ZoneInfo.ZoneInfoFixedInfo(FZone, Info));
  Info := ZoneInfo.ZoneInfoInfoForLocal(FZone, DateTimeX.DateTimeCreate(
    DT^.Date.Year, DT^.Date.Month, DT^.Date.Day, DT^.Time.Hour,
    DT^.Time.Minute, DT^.Time.Second), DT^.Fold);
  Result := True;
end;

function TZoneInfoTz.UtcOffset(DT: PDateTimeTz;
  out Offset: TTimedelta): Boolean;
var
  Info: TZoneTtInfo;
begin
  Result := InfoAt(DT, Info);
  Offset := DateTimeX.TimedeltaMake(0, Info.UtcOffSec);
end;

function TZoneInfoTz.Dst(DT: PDateTimeTz; out Offset: TTimedelta): Boolean;
var
  Info: TZoneTtInfo;
begin
  Result := InfoAt(DT, Info);
  Offset := DateTimeX.TimedeltaMake(0, Info.DstOffSec);
end;

function TZoneInfoTz.TzName(DT: PDateTimeTz; out Name: string): Boolean;
var
  Info: TZoneTtInfo;
begin
  Result := InfoAt(DT, Info);
  Name := Info.Abbrev;
end;

function TZoneInfoTz.FromUtc(const DT: TDateTimeTz): TDateTimeTz;
var
  Rec: TDateTimeRec;
  Found: TZoneLocalResult;
begin
  if DT.Tz <> Self then
    { DOWNPORT: raise -> error code }
    raise EDateTimeError.Create('fromutc: dt.tzinfo is not self');
  Rec := DateTimeX.DateTimeCombine(DT.Date, DT.Time);
  Found := ZoneInfo.ZoneInfoUtcToLocal(FZone,
    ZoneInfo.ZoneInfoWallSeconds(Rec));
  { this way a result out of range raises the error of datetime }
  Result := DateTimeTz.Add(DT, DateTimeX.TimedeltaMake(0,
    Found.Info.UtcOffSec));
  Result.Fold := Found.Fold;
end;

function TZoneInfoTz.Repr: string;
begin
  { _file_repr is for zones that come from a file }
  if FZone.Key = '' then
    Result := 'zoneinfo.ZoneInfo.from_file(None)'
  else
    Result := 'zoneinfo.ZoneInfo(key=' +
      StringX.PythonReprStr(FZone.Key) + ')';
end;

function TZoneInfoTz.Text: string;
begin
  if FZone.Key = '' then
    Result := Repr
  else
    Result := FZone.Key;
end;

function Zone(const Key: string): TZoneInfoTz;
var
  I: Integer;
begin
  EnterCriticalSection(Lock);
  try
    for I := 0 to High(Zones) do
      if Zones[I].Key = Key then
        Exit(Zones[I]);
    Result := TZoneInfoTz.Create(ZoneInfo.ZoneInfoLoad(Key));
    SetLength(Zones, Length(Zones) + 1);
    Zones[High(Zones)] := Result;
  finally
    LeaveCriticalSection(Lock);
  end;
end;

procedure FreeZones;
var
  I: Integer;
begin
  for I := 0 to High(Zones) do
    Zones[I].Free;
  Zones := nil;
end;

initialization
  InitCriticalSection(Lock);

finalization
  FreeZones;
  DoneCriticalSection(Lock);

end.
