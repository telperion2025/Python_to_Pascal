unit ICalTz;

{ ICalTz - Free Pascal port of dateutil.tz.tzical: the time zones that a
  calendar file (iCalendar, RFC 5545) carries in its VTIMEZONE parts.

  Translated from python-dateutil 4.0.0 (dateutil/tz/tz.py), Apache License
  2.0 or 3-clause BSD license; see LICENSE-dateutil.txt and NOTICE.md.

    Calendar := TTzICal.Create('meeting.ics');
    DT.Tz := Calendar.Get('Europe/Paris');

  The zones that Get gives belong to the unit DateUtilTz and stay until the
  program ends, also after the TTzICal is freed.

  Adaptations:
    - TTzICal.CreateText takes the text itself, where Python takes an open
      file.
    - get() gives None for an unknown name; here Get gives nil.
    - For a time before the first change, in a zone that has only summer
      time parts, the first part counts, as the comment in the source says.
      dateutil itself fails there with a TypeError.
  Down-port seams:
    - default parameter values -> explicit overloads
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, DateTimeX, DateTimeTz, DateUtilX, DateUtilTz, RRule;

type
  { _tzicalvtzcomp: the time that begins with the dates of Rule }
  TICalComponent = record
    OffsetFrom, OffsetTo: Integer;
    IsDst: Boolean;
    HasName: Boolean;
    Name: string;
    Rule: TRecurrence;
  end;
  TICalComponentArray = array of TICalComponent;

  { _tzicalvtz; owns the rules }
  TTzICalZone = class(TDateUtilZone)
  private
    FTzId: string;
    FParts: TICalComponentArray;
    { the place of the part for a time }
    function FindPart(const DT: TDateTimeTz): Integer;
    { False without a time, unless there is only one part }
    function PartFor(DT: PDateTimeTz; out I: Integer): Boolean;
  public
    constructor Create(const TzId: string; const Parts: TICalComponentArray);
    destructor Destroy; override;
    function UtcOffset(DT: PDateTimeTz;
      out Offset: TTimedelta): Boolean; override;
    function Dst(DT: PDateTimeTz; out Offset: TTimedelta): Boolean; override;
    function TzName(DT: PDateTimeTz; out Name: string): Boolean; override;
    function Repr: string; override;
    { the name that the file gives the zone }
    property TzId: string read FTzId;
  end;

  TTzICal = class
  private
    FSource: string;
    FKeys: TStringArray;
    FZones: array of TTzInfo;
    procedure ParseText(const S: string);
    procedure SetZone(const TzId: string; Zone: TTzInfo);
  public
    constructor Create(const Filename: string);
    { Source is only for Repr }
    constructor CreateText(const S: string; const Source: string = '');
    { the names of the zones }
    function Keys: TStringArray;
    { the only zone; raises EDateUtilError unless there is just one }
    function Get: TTzInfo; overload;
    function Get(const TzId: string): TTzInfo; overload;
    function Repr: string;
  end;

implementation

uses
  Classes, PyStr, StringX;

procedure ICalError(const Msg: string);
begin
  { DOWNPORT: raise -> error code }
  raise EDateUtilError.Create(Msg);
end;

function Seconds(S: Integer): TTimedelta;
begin
  Result := DateTimeX.TimedeltaMake(0, S, 0);
end;

{ ---- _tzicalvtz ---- }

constructor TTzICalZone.Create(const TzId: string;
  const Parts: TICalComponentArray);
begin
  inherited Create;
  FTzId := TzId;
  FParts := Copy(Parts);
end;

destructor TTzICalZone.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FParts) do
    FParts[I].Rule.Free;
  inherited Destroy;
end;

function TTzICalZone.FindPart(const DT: TDateTimeTz): Integer;
var
  I: Integer;
  Naive, Moved, Found, Last: TDateTimeTz;
begin
  if Length(FParts) = 1 then
    Exit(0);
  Naive := DT;
  Naive.Tz := nil;
  Last := Naive;
  Result := -1;
  for I := 0 to High(FParts) do
  begin
    Moved := Naive;
    if (FParts[I].OffsetTo < FParts[I].OffsetFrom) and (DT.Fold <> 0) then
      Moved := DateTimeTz.Add(Naive, Seconds(FParts[I].OffsetFrom -
        FParts[I].OffsetTo));
    if FParts[I].Rule.Before(Moved, Found, True) and ((Result < 0) or
      (DateTimeTz.Compare(Last, Found) < 0)) then
    begin
      Last := Found;
      Result := I;
    end;
  end;
  if Result >= 0 then
    Exit;
  { RFC says nothing about what to do when a given time is before the first
    onset date. We'll look for the first standard component, or the first
    component, if none is found. }
  for I := 0 to High(FParts) do
    if not FParts[I].IsDst then
      Exit(I);
  Result := 0;
end;

function TTzICalZone.PartFor(DT: PDateTimeTz; out I: Integer): Boolean;
begin
  I := 0;
  Result := (DT <> nil) or (Length(FParts) = 1);
  if Result and (DT <> nil) then
    I := FindPart(DT^);
end;

function TTzICalZone.UtcOffset(DT: PDateTimeTz;
  out Offset: TTimedelta): Boolean;
begin
  Offset := Seconds(0);
  Result := DT <> nil;
  if Result then
    Offset := Seconds(FParts[FindPart(DT^)].OffsetTo);
end;

function TTzICalZone.Dst(DT: PDateTimeTz; out Offset: TTimedelta): Boolean;
var
  I: Integer;
begin
  Offset := Seconds(0);
  Result := PartFor(DT, I);
  if Result and FParts[I].IsDst then
    Offset := Seconds(FParts[I].OffsetTo - FParts[I].OffsetFrom);
end;

function TTzICalZone.TzName(DT: PDateTimeTz; out Name: string): Boolean;
var
  I: Integer;
begin
  Name := '';
  Result := PartFor(DT, I) and FParts[I].HasName;
  if Result then
    Name := FParts[I].Name;
end;

function TTzICalZone.Repr: string;
begin
  Result := '<tzicalvtz ' + StringX.PythonReprStr(FTzId) + '>';
end;

{ ---- tzical ---- }

constructor TTzICal.Create(const Filename: string);
var
  F: TFileStream;
  S: string;
begin
  F := TFileStream.Create(Filename, fmOpenRead or fmShareDenyNone);
  try
    S := '';
    SetLength(S, F.Size);
    if S <> '' then
      F.ReadBuffer(S[1], Length(S));
  finally
    F.Free;
  end;
  CreateText(S, Filename);
end;

constructor TTzICal.CreateText(const S: string; const Source: string);
begin
  inherited Create;
  FSource := Source;
  ParseText(S);
end;

function TTzICal.Keys: TStringArray;
begin
  Result := Copy(FKeys);
end;

function TTzICal.Get: TTzInfo;
begin
  if FKeys = nil then
    ICalError('no timezones defined');
  if Length(FKeys) > 1 then
    ICalError('more than one timezone available');
  Result := FZones[0];
end;

function TTzICal.Get(const TzId: string): TTzInfo;
var
  I: Integer;
begin
  for I := 0 to High(FKeys) do
    if FKeys[I] = TzId then
      Exit(FZones[I]);
  Result := nil;
end;

function TTzICal.Repr: string;
begin
  Result := 'tzical(' + StringX.PythonReprStr(FSource) + ')';
end;

procedure TTzICal.SetZone(const TzId: string; Zone: TTzInfo);
var
  I: Integer;
begin
  DateUtilTz.KeepZone(Zone);
  for I := 0 to High(FKeys) do
    if FKeys[I] = TzId then
    begin
      FZones[I] := Zone;
      Exit;
    end;
  Insert(TzId, FKeys, Length(FKeys));
  Insert(Zone, FZones, Length(FZones));
end;

{ _parse_offset: seconds }
function ParseOffset(const Text: string): Integer;
var
  S: string;
  Sign, I: Integer;

  function Two(At: Integer): Integer;
  begin
    Result := (Ord(S[At]) - 48) * 10 + Ord(S[At + 1]) - 48;
  end;

begin
  S := PyStr.Strip(Text);
  if S = '' then
    ICalError('empty offset');
  Sign := 1;
  if S[1] in ['+', '-'] then
  begin
    if S[1] = '-' then
      Sign := -1;
    Delete(S, 1, 1);
  end;
  for I := 1 to Length(S) do
    if not (S[I] in ['0'..'9']) then
      ICalError('invalid offset: ' + S);
  if (Length(S) <> 4) and (Length(S) <> 6) then
    ICalError('invalid offset: ' + S);
  Result := Two(1) * 3600 + Two(3) * 60;
  if Length(S) = 6 then
    Inc(Result, Two(5));
  Result := Result * Sign;
end;

type
  { the VTIMEZONE that is being read }
  TZoneReader = class
  private
    FParts: TICalComponentArray;
    FTzId, FPartType, FRuleLines: string;
    FPart: TICalComponent;
    FHasStart, FHasFrom, FHasTo: Boolean;
    procedure BeginPart(const PartType: string);
    procedure EndPart;
    procedure PartLine(const Name, Value, Line: string;
      const Parms: TStringArray);
    procedure ZoneLine(const Name, Value: string; const Parms: TStringArray);
    function MakeZone: TTzInfo;
  public
    destructor Destroy; override;
  end;

destructor TZoneReader.Destroy;
var
  I: Integer;
begin
  { empty once a zone has the rules }
  for I := 0 to High(FParts) do
    FParts[I].Rule.Free;
  inherited Destroy;
end;

procedure TZoneReader.BeginPart(const PartType: string);
begin
  if (PartType <> 'STANDARD') and (PartType <> 'DAYLIGHT') then
    ICalError('unknown component: ' + PartType);
  FPartType := PartType;
  FHasStart := False;
  FHasFrom := False;
  FHasTo := False;
  FRuleLines := '';
  FPart.IsDst := PartType = 'DAYLIGHT';
  FPart.HasName := False;
  FPart.Name := '';
end;

procedure TZoneReader.EndPart;
var
  Opts: TRRuleStrOptions;
begin
  if not FHasStart then
    ICalError('mandatory DTSTART not found');
  { both have this text in dateutil }
  if not FHasFrom or not FHasTo then
    ICalError('mandatory TZOFFSETFROM not found');
  Opts := RRule.StrOptions;
  Opts.Compatible := True;
  Opts.IgnoreTz := True;
  Opts.Cache := True;
  Delete(FRuleLines, 1, 1);
  FPart.Rule := RRule.RRuleStr(FRuleLines, Opts);
  Insert(FPart, FParts, Length(FParts));
  FPartType := '';
end;

{ a line inside STANDARD or DAYLIGHT }
procedure TZoneReader.PartLine(const Name, Value, Line: string;
  const Parms: TStringArray);
var
  I: Integer;
begin
  case Name of
    'DTSTART':
    begin
      { DTSTART in VTIMEZONE takes a subset of valid RRULE values under
        RFC 5545. }
      for I := 0 to High(Parms) do
        if Parms[I] <> 'VALUE=DATE-TIME' then
          ICalError('Unsupported DTSTART param in VTIMEZONE: ' + Parms[I]);
      FRuleLines := FRuleLines + #10 + Line;
      FHasStart := True;
    end;
    'RRULE', 'RDATE', 'EXRULE', 'EXDATE':
      FRuleLines := FRuleLines + #10 + Line;
    'TZOFFSETFROM':
    begin
      if Parms <> nil then
        ICalError('unsupported TZOFFSETFROM parm: ' + Parms[0] + ' ');
      FPart.OffsetFrom := ParseOffset(Value);
      FHasFrom := True;
    end;
    'TZOFFSETTO':
    begin
      if Parms <> nil then
        ICalError('unsupported TZOFFSETTO parm: ' + Parms[0]);
      FPart.OffsetTo := ParseOffset(Value);
      FHasTo := True;
    end;
    'TZNAME':
    begin
      if Parms <> nil then
        ICalError('unsupported TZNAME parm: ' + Parms[0]);
      FPart.Name := Value;
      FPart.HasName := True;
    end;
    'COMMENT': ;
    else ICalError('unsupported property: ' + Name);
  end;
end;

{ a line of VTIMEZONE outside of its parts }
procedure TZoneReader.ZoneLine(const Name, Value: string;
  const Parms: TStringArray);
begin
  case Name of
    'TZID':
    begin
      if Parms <> nil then
        ICalError('unsupported TZID parm: ' + Parms[0]);
      FTzId := Value;
    end;
    'TZURL', 'LAST-MODIFIED', 'COMMENT': ;
    else ICalError('unsupported property: ' + Name);
  end;
end;

function TZoneReader.MakeZone: TTzInfo;
begin
  if FPartType <> '' then
    ICalError('component not closed: ' + FPartType);
  if FTzId = '' then
    ICalError('mandatory TZID not found');
  if FParts = nil then
    ICalError('at least one component is needed');
  Result := TTzICalZone.Create(FTzId, FParts);
  FParts := nil;
end;

{ RFC 5545 breaks long lines; the next one begins with a space then }
function UnfoldLines(const S: string): TStringArray;
var
  Lines: TStringArray;
  I, N: Integer;
  Line: string;
begin
  Lines := PyStr.SplitLines(S);
  if Lines = nil then
    ICalError('empty string');
  Result := nil;
  SetLength(Result, Length(Lines));
  N := 0;
  for I := 0 to High(Lines) do
  begin
    Line := PyStr.RStrip(Lines[I]);
    if Line = '' then
      Continue;
    if (N > 0) and (Line[1] = ' ') then
      Result[N - 1] := Result[N - 1] + Copy(Line, 2, Length(Line))
    else
    begin
      Result[N] := Lines[I];
      Inc(N);
    end;
  end;
  SetLength(Result, N);
end;

procedure TTzICal.ParseText(const S: string);
var
  Lines, Parms: TStringArray;
  I, P: Integer;
  Name, Value: string;
  Reader: TZoneReader;
begin
  Lines := UnfoldLines(S);
  Reader := nil;
  try
    for I := 0 to High(Lines) do
    begin
      P := Pos(':', Lines[I]);
      if P = 0 then
        ICalError('not enough values to unpack (expected 2, got 1)');
      Parms := PyStr.Split(Copy(Lines[I], 1, P - 1), ';');
      Value := Copy(Lines[I], P + 1, Length(Lines[I]));
      Name := PyStr.Upper(Parms[0]);
      Delete(Parms, 0, 1);
      if Reader = nil then
      begin
        if (Name = 'BEGIN') and (Value = 'VTIMEZONE') then
          Reader := TZoneReader.Create;
      end
      else if Name = 'BEGIN' then
        Reader.BeginPart(Value)
      else if Name = 'END' then
      begin
        if Value = 'VTIMEZONE' then
        begin
          SetZone(Reader.FTzId, Reader.MakeZone);
          FreeAndNil(Reader);
        end
        else if (Value <> '') and (Value = Reader.FPartType) then
          Reader.EndPart
        else
          ICalError('invalid component end: ' + Value);
      end
      else if Reader.FPartType <> '' then
        Reader.PartLine(Name, Value, Lines[I], Parms)
      else
        Reader.ZoneLine(Name, Value, Parms);
    end;
  finally
    Reader.Free;
  end;
end;

end.
