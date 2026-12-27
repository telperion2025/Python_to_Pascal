program test_DateTimeTz;

{ Console test runner for DateTimeTz and ZoneInfoTz. The expected values are
  from CPython 3.12.13 (src/datetimetz_goldens.py, which has the same zones
  as Python classes). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, Math, PyTypes, TestKit, Json, StringX, TimeX, DateTimeX,
  DateTimeTz, ZoneInfo, ZoneInfoTz, Pickle, DateTimePickle;

{$I datetimetz_goldens.inc}

type
  { a zone whose name is its key }
  TNamed = class(TTzInfo)
  public
    Key: string;
    constructor Create(const AKey: string);
    function TzName(DT: PDateTimeTz; out Name: string): Boolean; override;
    function Repr: string; override;
  end;

  { an offset and a daylight saving time in minutes }
  TFixed = class(TNamed)
  public
    Offset, Saving: Integer;
    constructor CreateFixed(AOffset, ASaving: Integer; const AKey: string);
    function UtcOffset(DT: PDateTimeTz;
      out Offs: TTimedelta): Boolean; override;
    function Dst(DT: PDateTimeTz; out Offs: TTimedelta): Boolean; override;
  end;

  { the rules of the United States with the fromutc() of the base class }
  TRule = class(TNamed)
  public
    Hours: Integer;
    constructor CreateRule(AHours: Integer; const AKey: string);
    function UtcOffset(DT: PDateTimeTz;
      out Offs: TTimedelta): Boolean; override;
    function Dst(DT: PDateTimeTz; out Offs: TTimedelta): Boolean; override;
    function TzName(DT: PDateTimeTz; out Name: string): Boolean; override;
  end;

  { the same with the fromutc() of Python's documentation }
  TUsZone = class(TRule)
  public
    function FromUtc(const DT: TDateTimeTz): TDateTimeTz; override;
  end;

  { a zone that knows nothing }
  TNoAnswer = class(TNamed)
  public
    function UtcOffset(DT: PDateTimeTz;
      out Offs: TTimedelta): Boolean; override;
    function Dst(DT: PDateTimeTz; out Offs: TTimedelta): Boolean; override;
    function TzName(DT: PDateTimeTz; out Name: string): Boolean; override;
  end;

  TDstNone = class(TFixed)
  public
    function Dst(DT: PDateTimeTz; out Offs: TTimedelta): Boolean; override;
  end;

  { the offset depends on the fold }
  TFlip = class(TNamed)
  public
    function UtcOffset(DT: PDateTimeTz;
      out Offs: TTimedelta): Boolean; override;
    function Dst(DT: PDateTimeTz; out Offs: TTimedelta): Boolean; override;
  end;

  { Dst has no answer after noon }
  TDstLater = class(TFixed)
  public
    function Dst(DT: PDateTimeTz; out Offs: TTimedelta): Boolean; override;
  end;

  { overrides nothing }
  TBare = class(TTzInfo)
  public
    function Repr: string; override;
  end;

function Minutes(N: Integer): TTimedelta;
begin
  Result := DateTimeX.TimedeltaMake(0, 60 * N);
end;

constructor TNamed.Create(const AKey: string);
begin
  inherited Create;
  Key := AKey;
end;

function TNamed.TzName(DT: PDateTimeTz; out Name: string): Boolean;
begin
  Name := Key;
  Result := True;
end;

function TNamed.Repr: string;
begin
  Result := '<' + Key + '>';
end;

constructor TFixed.CreateFixed(AOffset, ASaving: Integer;
  const AKey: string);
begin
  inherited Create(AKey);
  Offset := AOffset;
  Saving := ASaving;
end;

function TFixed.UtcOffset(DT: PDateTimeTz; out Offs: TTimedelta): Boolean;
begin
  Offs := Minutes(Offset);
  Result := True;
end;

function TFixed.Dst(DT: PDateTimeTz; out Offs: TTimedelta): Boolean;
begin
  Offs := Minutes(Saving);
  Result := True;
end;

constructor TRule.CreateRule(AHours: Integer; const AKey: string);
begin
  inherited Create(AKey);
  Hours := AHours;
end;

function TRule.UtcOffset(DT: PDateTimeTz; out Offs: TTimedelta): Boolean;
var
  Saving: TTimedelta;
begin
  Result := Dst(DT, Saving);
  Offs := DateTimeX.TimedeltaAdd(Minutes(60 * Hours), Saving);
end;

{ the first Sunday on or after a day, at 2 o'clock }
function FirstSunday(Year, Month, Day: Integer; Tz: TTzInfo): TDateTimeTz;
begin
  Result := DateTimeTz.Make(Year, Month, Day, 2, 0, 0, 0, Tz);
  Result.Date := DateTimeX.DateAddDays(Result.Date,
    6 - DateTimeX.DateWeekday(Result.Date));
end;

function TRule.Dst(DT: PDateTimeTz; out Offs: TTimedelta): Boolean;
var
  Clock, First, Last, Early: TDateTimeTz;
  IsDst: Boolean;
begin
  Offs := Minutes(0);
  Result := True;
  if (DT = nil) or (DT^.Tz = nil) then
    Exit;
  First := FirstSunday(DT^.Date.Year, 3, 8, nil);
  Last := FirstSunday(DT^.Date.Year, 11, 1, nil);
  Clock := DT^;
  Clock.Tz := nil;
  IsDst := False;
  { an hour before the end, where the clock is set back to }
  Early := DateTimeTz.Sub(Last, Minutes(60));
  if (DateTimeTz.Compare(DateTimeTz.Add(First, Minutes(60)), Clock) <= 0) and
    (DateTimeTz.Compare(Clock, Early) < 0) then
    IsDst := True
  else if (DateTimeTz.Compare(Early, Clock) <= 0) and
    (DateTimeTz.Compare(Clock, Last) < 0) then
    { this hour comes twice }
    IsDst := Clock.Fold = 0
  else if (DateTimeTz.Compare(First, Clock) <= 0) and
    (DateTimeTz.Compare(Clock, DateTimeTz.Add(First, Minutes(60))) < 0) then
    { and this one does not exist }
    IsDst := Clock.Fold = 1;
  if IsDst then
    Offs := Minutes(60);
end;

function TRule.TzName(DT: PDateTimeTz; out Name: string): Boolean;
var
  Saving: TTimedelta;
begin
  Result := Dst(DT, Saving);
  if Saving.Seconds <> 0 then
    Name := Key + 'D'
  else
    Name := Key + 'S';
end;

function TUsZone.FromUtc(const DT: TDateTimeTz): TDateTimeTz;
var
  First, Last, StdTime, DstTime: TDateTimeTz;
begin
  First := FirstSunday(DT.Date.Year, 3, 8, Self);
  Last := FirstSunday(DT.Date.Year, 11, 1, Self);
  StdTime := DateTimeTz.Add(DT, Minutes(60 * Hours));
  DstTime := DateTimeTz.Add(StdTime, Minutes(60));
  if (DateTimeTz.Compare(Last, DstTime) <= 0) and
    (DateTimeTz.Compare(DstTime, DateTimeTz.Add(Last, Minutes(60))) < 0) then
  begin
    { the second time of the hour that comes twice }
    StdTime.Fold := 1;
    Exit(StdTime);
  end;
  if (DateTimeTz.Compare(StdTime, First) < 0) or
    (DateTimeTz.Compare(DstTime, Last) >= 0) then
    Result := StdTime
  else
    Result := DstTime;
end;

function TNoAnswer.UtcOffset(DT: PDateTimeTz; out Offs: TTimedelta): Boolean;
begin
  Offs := Minutes(0);
  Result := False;
end;

function TNoAnswer.Dst(DT: PDateTimeTz; out Offs: TTimedelta): Boolean;
begin
  Offs := Minutes(0);
  Result := False;
end;

function TNoAnswer.TzName(DT: PDateTimeTz; out Name: string): Boolean;
begin
  Name := '';
  Result := False;
end;

function TDstNone.Dst(DT: PDateTimeTz; out Offs: TTimedelta): Boolean;
begin
  Offs := Minutes(0);
  Result := False;
end;

function TFlip.UtcOffset(DT: PDateTimeTz; out Offs: TTimedelta): Boolean;
begin
  Offs := Minutes(60);
  if DT <> nil then
    Offs := Minutes(60 + 60 * DT^.Fold);
  Result := True;
end;

function TFlip.Dst(DT: PDateTimeTz; out Offs: TTimedelta): Boolean;
begin
  Offs := Minutes(0);
  Result := True;
end;

function TDstLater.Dst(DT: PDateTimeTz; out Offs: TTimedelta): Boolean;
begin
  Offs := Minutes(60);
  Result := (DT <> nil) and (DT^.Time.Hour < 12);
end;

function TBare.Repr: string;
begin
  Result := '<bare>';
end;

{ ---- reading the cases ---- }

var
  { the zones of this program, by name }
  Zones: TStringList;

function Split(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

function HexToBytes(const Hex: string): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Length(Hex) div 2);
  for I := 1 to Length(Result) do
    Result[I] := Chr(StrToInt('$' + Copy(Hex, 2 * I - 1, 2)));
end;

procedure MakeZones;
var
  I: Integer;
begin
  Zones := TStringList.Create;
  Zones.CaseSensitive := True;
  Zones.OwnsObjects := True;
  Zones.AddObject('none', TNoAnswer.Create('none'));
  Zones.AddObject('bare', TBare.Create);
  Zones.AddObject('East', TUsZone.CreateRule(-5, 'E'));
  Zones.AddObject('Pacific', TUsZone.CreateRule(-8, 'P'));
  Zones.AddObject('Rule', TRule.CreateRule(-5, 'R'));
  Zones.AddObject('flip', TFlip.Create('flip'));
  Zones.AddObject('plus', TFixed.CreateFixed(90, 0, 'plus'));
  Zones.AddObject('summer', TFixed.CreateFixed(120, 60, '100%z'));
  Zones.AddObject('other', TFixed.CreateFixed(-300, 0, 'E' + #$C3#$A9));
  Zones.AddObject('day', TFixed.CreateFixed(1440, 0, 'day'));
  Zones.AddObject('minus', TFixed.CreateFixed(-1440, 0, 'minus'));
  Zones.AddObject('most', TFixed.CreateFixed(1439, 0, 'most'));
  Zones.AddObject('dstnone', TDstNone.CreateFixed(60, 0, 'dstnone'));
  Zones.AddObject('later', TDstLater.CreateFixed(60, 0, 'later'));
  Zones.AddObject('badst', TFixed.CreateFixed(60, 1440, 'badst'));
  for I := 0 to High(cZoneNames) do
    Zones.AddObject(cZoneNames[I], TZoneInfoTz.Create(
      ZoneInfo.ZoneInfoParseTzif(HexToBytes(cZoneData[I]), cZoneNames[I])));
end;

function ZoneOf(const S: string): TTzInfo;
var
  P: TStringArray;
  Offset: TTimedelta;
begin
  if S = '-' then
    Exit(nil);
  if S = 'utc' then
    Exit(DateTimeTz.Utc);
  { tz:MICROSECONDS or tz:MICROSECONDS:NAME }
  if Copy(S, 1, 3) = 'tz:' then
  begin
    P := Split(S, ':');
    Offset := DateTimeX.TimedeltaMake(0, 0, StrToInt64(P[1]));
    if Length(P) = 2 then
      Result := DateTimeTz.Timezone(Offset)
    else
      Result := DateTimeTz.Timezone(Offset, P[2]);
    Exit;
  end;
  Result := TTzInfo(Zones.Objects[Zones.IndexOf(S)]);
end;

function DT(const S: string): TDateTimeTz;
var
  P: TStringArray;
  N: array[0..7] of Integer;
  I: Integer;
begin
  P := Split(S, ',');
  for I := 0 to 7 do
    N[I] := StrToInt(P[I]);
  Result := DateTimeTz.Make(N[0], N[1], N[2], N[3], N[4], N[5], N[6],
    ZoneOf(P[8]), N[7]);
end;

function TM(const S: string): TTimeTz;
var
  P: TStringArray;
begin
  P := Split(S, ',');
  Result := DateTimeTz.MakeTime(StrToInt(P[0]), StrToInt(P[1]),
    StrToInt(P[2]), StrToInt(P[3]), ZoneOf(P[5]), StrToInt(P[4]));
end;

function TD(const S: string): TTimedelta;
var
  P: TStringArray;
begin
  P := Split(S, ',');
  Result := DateTimeX.TimedeltaMake(StrToInt64(P[0]), StrToInt64(P[1]),
    StrToInt64(P[2]));
end;

function Bool(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function Num(X: Double): string;
begin
  Result := StringX.PythonReprOf(Json.JsonNumber(X));
end;

function ShowDT(const X: TDateTimeTz): string;
begin
  Result := DateTimeTz.IsoFormat(X) + ' fold=' + IntToStr(X.Fold);
end;

function ShowTD(const X: TTimedelta): string;
begin
  Result := Format('%d,%d,%d', [X.Days, X.Seconds, X.Microseconds]);
end;

function ShowTuple(const T: TStructTime): string;
begin
  Result := Format('%d,%d,%d,%d,%d,%d,%d,%d,%d', [T.TmYear, T.TmMon,
    T.TmMday, T.TmHour, T.TmMin, T.TmSec, T.TmWday, T.TmYday, T.TmIsdst]);
end;

{ ---- the operations ---- }

const
  INFO_FORMAT = '%H %z %:z %Z %%Z %f';

{ one of the six answers about a datetime }
function DateTimeInfo(const X: TDateTimeTz; Which: Integer): string;
var
  Offset: TTimedelta;
  Name: string;
begin
  Result := 'None';
  case Which of
    0: Result := DateTimeTz.IsoFormat(X);
    1: Result := DateTimeTz.Repr(X);
    2:
      if DateTimeTz.UtcOffset(X, Offset) then
        Result := ShowTD(Offset);
    3:
      if DateTimeTz.Dst(X, Offset) then
        Result := ShowTD(Offset);
    4:
      if DateTimeTz.TzName(X, Name) then
        Result := Name;
    5: Result := DateTimeTz.StrFTime(X, INFO_FORMAT);
  end;
end;

function TimeInfo(const X: TTimeTz; Which: Integer): string;
var
  Offset: TTimedelta;
  Name: string;
begin
  Result := 'None';
  case Which of
    0: Result := DateTimeTz.IsoFormat(X);
    1: Result := DateTimeTz.Repr(X);
    2:
      if DateTimeTz.UtcOffset(X, Offset) then
        Result := ShowTD(Offset);
    3:
      if DateTimeTz.Dst(X, Offset) then
        Result := ShowTD(Offset);
    4:
      if DateTimeTz.TzName(X, Name) then
        Result := Name;
    5: Result := DateTimeTz.StrFTime(X, INFO_FORMAT);
  end;
end;

{ an operation with more than one answer }
function OneOf(const F: TStringArray; Which: Integer): string;
begin
  case F[0] of
    'info': Result := DateTimeInfo(DT(F[1]), Which);
    'tinfo': Result := TimeInfo(TM(F[1]), Which);
    'cmp':
      if Which = 0 then
        Result := Bool(DateTimeTz.Equal(DT(F[1]), DT(F[2])))
      else
        Result := IntToStr(DateTimeTz.Compare(DT(F[1]), DT(F[2])));
    'tcmp':
      if Which = 0 then
        Result := Bool(DateTimeTz.Equal(TM(F[1]), TM(F[2])))
      else
        Result := IntToStr(DateTimeTz.Compare(TM(F[1]), TM(F[2])));
    'names':
      if ZoneOf(F[1]) = nil then
        Result := 'None'
      else if Which = 0 then
        Result := ZoneOf(F[1]).Repr
      else
        Result := ZoneOf(F[1]).Text;
  end;
end;

function Several(const F: TStringArray; Count: Integer): string;
var
  I: Integer;
begin
  { a value that cannot be made has only one error }
  case F[0] of
    'info': DT(F[1]);
    'tinfo': TM(F[1]);
    'names': ZoneOf(F[1]);
  end;
  Result := '';
  for I := 0 to Count - 1 do
  begin
    if I > 0 then
      Result := Result + '~';
    try
      Result := Result + OneOf(F, I);
    except
      on E: EDateTimeError do
        Result := Result + '!' + E.Message;
    end;
  end;
end;

function Float(const S: string): Double;
begin
  case S of
    'nan': Result := NaN;
    'inf': Result := Infinity;
  else
    Result := Json.PythonFloatParse(S);
  end;
end;

function Deltas(const F: TStringArray): string;
begin
  case F[0] of
    'dmake': Result := ShowTD(DateTimeX.TimedeltaMakeFloat(Float(F[1]),
      Float(F[2]), Float(F[3]), Float(F[4]), Float(F[5]), Float(F[6]),
      Float(F[7])));
    'ddiv': Result := ShowTD(DateTimeX.TimedeltaDivInt(TD(F[1]),
      StrToInt64(F[2])));
    'dfloor': Result := ShowTD(DateTimeX.TimedeltaFloorDivInt(TD(F[1]),
      StrToInt64(F[2])));
    'dquot': Result := IntToStr(DateTimeX.TimedeltaFloorDiv(TD(F[1]),
      TD(F[2])));
    'dmod': Result := ShowTD(DateTimeX.TimedeltaMod(TD(F[1]), TD(F[2])));
    'dtrue': Result := Num(DateTimeX.TimedeltaDivide(TD(F[1]), TD(F[2])));
  else
    Result := 'unknown operation';
  end;
end;

{ the pickle in hex; what comes back from it must be the same }
function Dumps(const F: TStringArray): string;
var
  V, Back: TPickleValue;
  Data: TByteArray;
  I, Protocol: Integer;
begin
  Protocol := StrToInt(F[2]);
  case F[0] of
    'pickle': V := DateTimePickle.FromDateTime(DT(F[1]));
    'tpickle': V := DateTimePickle.FromTime(TM(F[1]));
    'zpickle': V := DateTimePickle.FromZone(ZoneOf(F[1]));
    'datepickle': V := DateTimePickle.FromDate(DT(F[1]).Date);
  else
    V := DateTimePickle.FromTimedelta(TD(F[1]));
  end;
  Data := Pickle.PickleDumps(V, Protocol);
  Result := '';
  for I := 0 to High(Data) do
    Result := Result + LowerCase(IntToHex(Data[I], 2));
  V := Pickle.PickleLoads(Data);
  case F[0] of
    'pickle': Back := DateTimePickle.FromDateTime(
      DateTimePickle.ToDateTime(V));
    'tpickle': Back := DateTimePickle.FromTime(DateTimePickle.ToTime(V));
    'zpickle': Back := DateTimePickle.FromZone(DateTimePickle.ToZone(V));
    'datepickle': Back := DateTimePickle.FromDate(DateTimePickle.ToDate(V));
  else
    Back := DateTimePickle.FromTimedelta(DateTimePickle.ToTimedelta(V));
  end;
  if not Pickle.PickleEqual(V, Back) then
    Result := Result + ' but not the same after it';
end;

function Answer(const F: TStringArray): string;
begin
  case F[0] of
    'info', 'tinfo': Result := Several(F, 6);
    'cmp', 'tcmp', 'names': Result := Several(F, 2);
    'iso': Result := DateTimeTz.IsoFormat(DT(F[1]), F[2], F[3]);
    'tiso': Result := DateTimeTz.IsoFormat(TM(F[1]), F[2]);
    'fmt': Result := DateTimeTz.StrFTime(DT(F[1]), F[2]);
    'tfmt': Result := DateTimeTz.StrFTime(TM(F[1]), F[2]);
    'str': Result := DateTimeTz.Text(DT(F[1]));
    'as': Result := ShowDT(DateTimeTz.AsTimezone(DT(F[1]), ZoneOf(F[2])));
    'diff': Result := ShowTD(DateTimeTz.Diff(DT(F[1]), DT(F[2])));
    'add': Result := ShowDT(DateTimeTz.Add(DT(F[1]), TD(F[2])));
    'sub': Result := ShowDT(DateTimeTz.Sub(DT(F[1]), TD(F[2])));
    'tuple': Result := ShowTuple(DateTimeTz.TimeTuple(DT(F[1])));
    'utctuple': Result := ShowTuple(DateTimeTz.UtcTimeTuple(DT(F[1])));
    'ts': Result := Num(DateTimeTz.Timestamp(DT(F[1])));
    'fromts': Result := ShowDT(DateTimeTz.FromTimestamp(Float(F[1]),
      ZoneOf(F[2])));
    'fromiso': Result := DateTimeTz.Repr(DateTimeTz.FromIsoFormat(F[1]));
    'tfromiso': Result := DateTimeTz.Repr(
      DateTimeTz.TimeFromIsoFormat(F[1]));
    'strp': Result := DateTimeTz.Repr(DateTimeTz.StrPTime(F[1], F[2]));
    'combine': Result := ShowDT(DateTimeTz.Combine(DT(F[1]).Date,
      TM(F[2])));
    'same': Result := Bool(DateTimeTz.SameTimezone(ZoneOf(F[1]),
      ZoneOf(F[2])));
    'pickle', 'tpickle', 'zpickle', 'datepickle', 'dpickle':
      Result := Dumps(F);
    'hash': Result := IntToStr(DateTimeTz.Hash(DT(F[1])));
    'datehash': Result := IntToStr(DateTimeTz.Hash(DT(F[1]).Date));
    'thash': Result := IntToStr(DateTimeTz.Hash(TM(F[1])));
    'zhash': Result := IntToStr(ZoneOf(F[1]).Hash);
    'dhash': Result := IntToStr(DateTimeTz.Hash(TD(F[1])));
  else
    Result := Deltas(F);
  end;
end;

{$IFDEF UNIX}
function c_setenv(Name, Value: PAnsiChar; Overwrite: LongInt): LongInt;
  cdecl; external 'c' name 'setenv';
{$ENDIF}

procedure TestCases;
var
  I: Integer;
  F: TStringArray;
  Got: string;
begin
  for I := 0 to High(cTzCases) do
  begin
    F := Split(cTzCases[I], '|');
    if F[0] = 'settz' then
    begin
{$IFDEF UNIX}
      c_setenv('TZ', PAnsiChar(F[1]), 1);
      TimeX.TzSet;
      Continue;
{$ELSE}
      { the zone of the host cannot be set here }
      Exit;
{$ENDIF}
    end;
    try
      Got := Answer(F);
    except
      on E: EDateTimeError do
        Got := '!' + E.Message;
      on E: EPicklingError do
        Got := '!' + E.Message;
    end;
    TestKit.CheckStr(F[High(F)], Got, cTzCases[I]);
  end;
end;

{ what the cases do not have }
procedure TestMore;
var
  A, B: TDateTimeTz;
  R: TDateTimeRec;
  Raised: string;
  T: TTimeTz;
begin
  Check(DateTimeTz.Timezone(Minutes(0)) = DateTimeTz.Utc,
    'timezone(0) is utc');
  Check(DateTimeTz.Timezone(Minutes(60), 'x') =
    DateTimeTz.Timezone(Minutes(60), 'x'), 'one object for each zone');
  { the present time in two zones }
  A := DateTimeTz.Now(DateTimeTz.Utc);
  B := DateTimeTz.Now(ZoneOf('NewYork'));
  Check(Abs(DateTimeX.TimedeltaTotalSeconds(DateTimeTz.Diff(B, A))) < 10,
    'now() in two zones');
  B := DateTimeTz.Now;
  Check(B.Tz = nil, 'now() is naive');
  Check(Abs(DateTimeTz.Timestamp(B) - DateTimeTz.Timestamp(A)) < 10,
    'now() is the local time');
  { there and back to the records of DateTimeX }
  A := DT('2024,7,4,1,2,3,4,0,London');
  R := DateTimeTz.ToRec(A);
  CheckStr('2024-07-04T01:02:03.000004+01:00',
    DateTimeX.DateTimeIsoFormat(R), 'as a record of DateTimeX');
  B := DateTimeTz.FromRec(R);
  CheckStr('datetime.timezone(datetime.timedelta(seconds=3600))',
    B.Tz.Repr, 'and back');
  Check(DateTimeTz.Equal(A, B), 'it is the same time');
  { a changed field }
  A.Date.Month := 13;
  Raised := '';
  try
    DateTimeTz.Check(A);
  except
    on E: EDateTimeError do
      Raised := E.Message;
  end;
  CheckStr('month must be in 1..12', Raised, 'a wrong month');
  T := DateTimeTz.TimeOf(B);
  T.Fold := 2;
  Raised := '';
  try
    DateTimeTz.Check(T);
  except
    on E: EDateTimeError do
      Raised := E.Message;
  end;
  CheckStr('fold must be either 0 or 1', Raised, 'a wrong fold');
  Raised := '';
  try
    DateTimeTz.Utc.FromUtc(B);
  except
    on E: EDateTimeError do
      Raised := E.Message;
  end;
  CheckStr('fromutc: dt.tzinfo is not self', Raised, 'fromutc()');
  Raised := '';
  try
    ZoneInfoTz.Zone('No/Such_Zone');
  except
    on E: EZoneInfoNotFoundError do
      Raised := E.Message;
  end;
  Check(Raised <> '', 'a zone that is not there');
  Raised := '';
  try
    DateTimePickle.FromZone(ZoneOf('East'));
  except
    on E: EPicklingError do
      Raised := E.Message;
  end;
  CheckStr('cannot pickle a TUsZone object', Raised,
    'a zone of the program has no pickle');
  Raised := '';
  try
    DateTimePickle.ToDate(DateTimePickle.FromTime(T));
  except
    on E: EPickleTypeError do
      Raised := E.Message;
  end;
  CheckStr('datetime.date expected, not datetime.time', Raised,
    'a value of another kind');
  Check(ZoneOf('NewYork').Hash <> ZoneOf('London').Hash,
    'zones of the program differ in their hashes');
end;

begin
  MakeZones;
  TestMore;
  TestCases;
  Zones.Free;
  if TestFinish <> 0 then
    Halt(1);
end.
