unit DateUtilTz;

{ DateUtilTz - Free Pascal port of dateutil.tz: time zones for the
  datetimes of the unit DateTimeTz.

  Translated from python-dateutil 4.0.0 (dateutil/tz/tz.py, _common.py,
  _factories.py, _tzfile.py, and _tzparser of parser/_parser.py), Apache
  License 2.0 or 3-clause BSD license; see LICENSE-dateutil.txt and
  NOTICE.md.

    TzUtc             tzutc()
    TzOffset          tzoffset: a fixed distance from UTC
    TzLocal           tzlocal(): the zone of this computer
    TzStr             tzstr: 'EST5EDT,M3.2.0,M11.1.0'
    TzFile            tzfile: a compiled file of the IANA database
    GetTz             gettz: any of these from a name
    DatetimeExists, DatetimeAmbiguous, ResolveImaginary, Enfold
    TTzRange          tzrange: summer time between two dates of each year;
                      a class, for which KeepZone is of use

  Zones out of iCalendar files are in the unit ICalTz.

  The zones that the functions give belong to this unit and stay until the
  program ends. Two calls with the same arguments give the same object, as
  in Python.

  Adaptations:
    - gettz() gives None for an unknown name; here GetTz gives nil.
    - == between zones is SameZone.
    - The IANA database is read by the unit ZoneInfo, with its search path
      (ZoneInfoResetTzPath and ZoneInfoTzDataDir). dst() is worked out as
      dateutil does it, which differs from zoneinfo for some years long
      ago. For the days around the new year the rules at the end of a file
      are taken as zoneinfo takes them; this matters only for a zone that
      changes its clocks there, and no zone of today does.
    - A name that leaves the search path ('../x') raises EDateUtilError; in
      Python it is a warning that is an error unless a filter is set.
    - TzStr of a text without an offset for GMT or UTC raises
      EDateUtilError, where dateutil fails with a TypeError.
    - Not here: tzwin and tzwinlocal, the zones of the Windows registry.
      GetTz('') on Windows gives TzLocal.
  Down-port seams:
    - default parameter values -> explicit overloads
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Warnings, DateTimeX, DateTimeTz, ZoneInfo, DateUtilX;

type
  EDeprecatedTzFormatWarning = class(EWarning);

  { what all zones of dateutil can do }
  TDateUtilZone = class(TTzInfo)
  public
    { True if the clock shows this time twice; the zone of DT does not
      matter }
    function IsAmbiguous(const DT: TDateTimeTz): Boolean; virtual;
    { == }
    function SameAs(Other: TTzInfo): Boolean; virtual;
    function FromUtc(const DT: TDateTimeTz): TDateTimeTz; override;
  end;

  TTzUtc = class(TDateUtilZone)
  public
    function UtcOffset(DT: PDateTimeTz;
      out Offset: TTimedelta): Boolean; override;
    function Dst(DT: PDateTimeTz; out Offset: TTimedelta): Boolean; override;
    function TzName(DT: PDateTimeTz; out Name: string): Boolean; override;
    function IsAmbiguous(const DT: TDateTimeTz): Boolean; override;
    function SameAs(Other: TTzInfo): Boolean; override;
    function FromUtc(const DT: TDateTimeTz): TDateTimeTz; override;
    function Repr: string; override;
  end;

  TTzOffset = class(TDateUtilZone)
  private
    FHasName: Boolean;
    FName: string;
    FOffset: TTimedelta;
  public
    constructor Create(AHasName: Boolean; const AName: string;
      const AOffset: TTimedelta);
    function UtcOffset(DT: PDateTimeTz;
      out Offset: TTimedelta): Boolean; override;
    function Dst(DT: PDateTimeTz; out Offset: TTimedelta): Boolean; override;
    function TzName(DT: PDateTimeTz; out Name: string): Boolean; override;
    function IsAmbiguous(const DT: TDateTimeTz): Boolean; override;
    function SameAs(Other: TTzInfo): Boolean; override;
    function FromUtc(const DT: TDateTimeTz): TDateTimeTz; override;
    function Repr: string; override;
  end;

  TTzLocal = class(TDateUtilZone)
  private
    FStdOffset, FDstOffset: Integer;
    FNames: array[0..1] of string;
    function NaiveIsDst(const DT: TDateTimeTz; Shift: Integer): Boolean;
    function IsDst(DT: PDateTimeTz): Boolean;
  public
    constructor Create;
    function UtcOffset(DT: PDateTimeTz;
      out Offset: TTimedelta): Boolean; override;
    function Dst(DT: PDateTimeTz; out Offset: TTimedelta): Boolean; override;
    function TzName(DT: PDateTimeTz; out Name: string): Boolean; override;
    function IsAmbiguous(const DT: TDateTimeTz): Boolean; override;
    function SameAs(Other: TTzInfo): Boolean; override;
    function Repr: string; override;
  end;

  TTzRange = class(TDateUtilZone)
  private
    FStdAbbr, FDstAbbr: string;
    FStdOffset, FDstOffset: Integer;
    FHasDst: Boolean;
    FStart, FEnd: TRelativeDelta;
    function IsDst(const DT: TDateTimeTz): Boolean;
  public
    { without DstAbbr there is no summer time; DstOffset cNone is one hour
      more than StdOffset. It starts on the first Sunday of April and ends
      on the last one of October. }
    constructor Create(const StdAbbr: string; StdOffset: Integer = 0;
      const DstAbbr: string = ''; DstOffset: Integer = cNone);
    { StartDelta and EndDelta are added to 1 January; both are in standard
      time }
    constructor Create(const StdAbbr: string; StdOffset: Integer;
      const DstAbbr: string; DstOffset: Integer;
      const StartDelta, EndDelta: TRelativeDelta);
    { when summer time starts and ends, in standard time; False if there is
      none }
    function Transitions(Year: Integer;
      out DstOn, DstOff: TDateTimeTz): Boolean;
    function UtcOffset(DT: PDateTimeTz;
      out Offset: TTimedelta): Boolean; override;
    function Dst(DT: PDateTimeTz; out Offset: TTimedelta): Boolean; override;
    function TzName(DT: PDateTimeTz; out Name: string): Boolean; override;
    function IsAmbiguous(const DT: TDateTimeTz): Boolean; override;
    function SameAs(Other: TTzInfo): Boolean; override;
    function FromUtc(const DT: TDateTimeTz): TDateTimeTz; override;
    function Repr: string; override;
    property HasDst: Boolean read FHasDst;
  end;

  TTzStr = class(TTzRange)
  private
    FText: string;
  public
    constructor Create(const S: string; PosixOffset: Boolean = False);
    function Repr: string; override;
    { the text that the zone was made of }
    property Source: string read FText;
  end;

  TTzFile = class(TDateUtilZone)
  private
    FZone: TZoneInfo;
    FFilename: string;
    procedure InferDst;
    function InfoAt(DT: PDateTimeTz; Fold: Integer;
      out Info: TZoneTtInfo): Boolean;
  public
    constructor Create(const Zone: TZoneInfo; const Filename: string);
    function UtcOffset(DT: PDateTimeTz;
      out Offset: TTimedelta): Boolean; override;
    function Dst(DT: PDateTimeTz; out Offset: TTimedelta): Boolean; override;
    function TzName(DT: PDateTimeTz; out Name: string): Boolean; override;
    function IsAmbiguous(const DT: TDateTimeTz): Boolean; override;
    function SameAs(Other: TTzInfo): Boolean; override;
    function FromUtc(const DT: TDateTimeTz): TDateTimeTz; override;
    function Repr: string; override;
    { the name that GetTz was given, '' if there is none }
    property Key: string read FZone.Key;
  end;

function TzUtc: TTzInfo;
{ Offset in seconds; without a name, tzname() is None }
function TzOffset(const Name: string; Offset: Integer): TTzInfo; overload;
function TzOffset(Offset: Integer): TTzInfo; overload;
function TzOffset(const Name: string;
  const Offset: TTimedelta): TTzInfo; overload;
function TzLocal: TTzInfo;
{ a text as in the variable TZ. As in dateutil, GMT+3 is three hours ahead
  of UTC, unless PosixOffset is set. }
function TzStr(const S: string; PosixOffset: Boolean = False): TTzInfo;
function TzFile(const Filename: string): TTzInfo;
{ the zone with a name of the IANA database, the path of a file, or a text
  for TzStr; '' for the local time. nil if there is none. }
function GetTz(const Name: string = ''): TTzInfo;
function AvailableIanaTimezones: TStringArray;

{ == of two zones }
function SameZone(A, B: TTzInfo): Boolean;

function Enfold(const DT: TDateTimeTz; Fold: Integer = 1): TDateTimeTz;
{ False if the clocks skip this time. Without Tz, the zone of DT counts. }
function DatetimeExists(const DT: TDateTimeTz; Tz: TTzInfo = nil): Boolean;
{ True if the clocks show this time twice }
function DatetimeAmbiguous(const DT: TDateTimeTz;
  Tz: TTzInfo = nil): Boolean;
{ a time that the clocks skip is moved forward by what they skip }
function ResolveImaginary(const DT: TDateTimeTz): TDateTimeTz;

{ for units that make zones: Zone is freed when the program ends }
procedure KeepZone(Zone: TTzInfo);

implementation

uses
  Classes, PyTypes, StringX, TimeX, OsPath;

type
  { a zone with the arguments it was made of }
  TKnown = record
    Key: string;
    Zone: TTzInfo;
  end;

var
  Known: array of TKnown;
  Kept: array of TTzInfo;
  UtcZone: TTzUtc;
  Lock: TRTLCriticalSection;

function Seconds(S: Int64): TTimedelta;
begin
  Result := DateTimeX.TimedeltaMake(0, S, 0);
end;

function SecondsOf(const D: TTimedelta): Int64;
begin
  Result := D.Days * 86400 + D.Seconds;
end;

function Naive(const DT: TDateTimeTz): TDateTimeTz;
begin
  Result := DT;
  Result.Tz := nil;
end;

{ the seconds since 1970 that the clock shows }
function WallSeconds(const DT: TDateTimeTz): Int64;
begin
  Result := (Int64(DateTimeX.DateOrdinal(DT.Date)) - 719163) * 86400 +
    DT.Time.Hour * 3600 + DT.Time.Minute * 60 + DT.Time.Second;
end;

procedure CheckOwn(Zone: TTzInfo; const DT: TDateTimeTz);
begin
  if DT.Tz <> Zone then
    { DOWNPORT: raise -> error code }
    raise EDateUtilError.Create('dt.tzinfo is not self');
end;

{ ---- the base class ---- }

function TDateUtilZone.IsAmbiguous(const DT: TDateTimeTz): Boolean;
var
  First, Second: TDateTimeTz;
  A, B: TTimedelta;
begin
  First := DT;
  First.Tz := Self;
  First.Fold := 0;
  Second := First;
  Second.Fold := 1;
  UtcOffset(@First, A);
  UtcOffset(@Second, B);
  Result := DateTimeX.TimedeltaCompare(A, B) <> 0;
end;

function TDateUtilZone.SameAs(Other: TTzInfo): Boolean;
begin
  Result := Self = Other;
end;

function TDateUtilZone.FromUtc(const DT: TDateTimeTz): TDateTimeTz;
var
  Offset, Saving, Later: TTimedelta;
  Moved: TDateTimeTz;
begin
  CheckOwn(Self, DT);
  { Re-implement the algorithm from Python's datetime.py }
  if not UtcOffset(@DT, Offset) then
    { DOWNPORT: raise -> error code }
    raise EDateUtilError.Create(
      'fromutc() requires a non-None utcoffset() result');
  { The original datetime.py code assumes that `dst()` defaults to zero
    during ambiguous times. PEP 495 inverts this presumption, so select
    fold=1 when calculating the DST adjustment below. }
  if not Dst(@DT, Saving) then
    { DOWNPORT: raise -> error code }
    raise EDateUtilError.Create('fromutc() requires a non-None dst() result');
  Moved := DateTimeTz.Add(DT, DateTimeX.TimedeltaSub(Offset, Saving));
  { Set fold=1 so we can default to being in the fold for ambiguous
    dates. }
  Moved.Fold := 1;
  Dst(@Moved, Later);
  Result := DateTimeTz.Add(Moved, Later);
  { Calculate the fold status given the two datetimes. }
  Result.Fold := 0;
  if IsAmbiguous(Result) then
    Result.Fold := Ord(WallSeconds(Result) - WallSeconds(DT) =
      SecondsOf(Offset) - SecondsOf(Saving));
end;

{ ---- tzutc ---- }

function TTzUtc.UtcOffset(DT: PDateTimeTz; out Offset: TTimedelta): Boolean;
begin
  { the same at any time, so DT does not matter }
  Offset := Seconds(0);
  Result := True;
end;

function TTzUtc.Dst(DT: PDateTimeTz; out Offset: TTimedelta): Boolean;
begin
  Offset := Seconds(0);
  Result := True;
end;

function TTzUtc.TzName(DT: PDateTimeTz; out Name: string): Boolean;
begin
  Name := 'UTC';
  Result := True;
end;

function TTzUtc.IsAmbiguous(const DT: TDateTimeTz): Boolean;
begin
  Result := False;
end;

function TTzUtc.SameAs(Other: TTzInfo): Boolean;
begin
  if Other is TTzLocal then
    Exit(TTzLocal(Other).SameAs(Self));
  Result := (Other is TTzUtc) or ((Other is TTzOffset) and
    (DateTimeX.TimedeltaCompare(TTzOffset(Other).FOffset,
    Seconds(0)) = 0));
end;

function TTzUtc.FromUtc(const DT: TDateTimeTz): TDateTimeTz;
begin
  CheckOwn(Self, DT);
  Result := DT;
end;

function TTzUtc.Repr: string;
begin
  Result := 'tzutc()';
end;

{ ---- tzoffset ---- }

constructor TTzOffset.Create(AHasName: Boolean; const AName: string;
  const AOffset: TTimedelta);
begin
  inherited Create;
  FHasName := AHasName;
  FName := AName;
  FOffset := AOffset;
end;

function TTzOffset.UtcOffset(DT: PDateTimeTz;
  out Offset: TTimedelta): Boolean;
begin
  Offset := FOffset;
  Result := True;
end;

function TTzOffset.Dst(DT: PDateTimeTz; out Offset: TTimedelta): Boolean;
begin
  Offset := Seconds(0);
  Result := True;
end;

function TTzOffset.TzName(DT: PDateTimeTz; out Name: string): Boolean;
begin
  Name := FName;
  Result := FHasName;
end;

function TTzOffset.IsAmbiguous(const DT: TDateTimeTz): Boolean;
begin
  Result := False;
end;

function TTzOffset.SameAs(Other: TTzInfo): Boolean;
begin
  if Other is TTzOffset then
    Result := DateTimeX.TimedeltaCompare(FOffset,
      TTzOffset(Other).FOffset) = 0
  else
    Result := ((Other is TTzUtc) or (Other is TTzLocal)) and
      TDateUtilZone(Other).SameAs(Self);
end;

function TTzOffset.FromUtc(const DT: TDateTimeTz): TDateTimeTz;
begin
  CheckOwn(Self, DT);
  Result := DateTimeTz.Add(DT, FOffset);
end;

function TTzOffset.Repr: string;
var
  Name: string;
  Whole: Int64;
begin
  Name := 'None';
  if FHasName then
    Name := StringX.PythonReprStr(FName);
  Whole := SecondsOf(FOffset);
  { int() of a negative number with a fraction goes up }
  if (Whole < 0) and (FOffset.Microseconds > 0) then
    Inc(Whole);
  Result := 'tzoffset(' + Name + ', ' + IntToStr(Whole) + ')';
end;

{ ---- tzlocal ---- }

constructor TTzLocal.Create;
var
  Names: TStringArray;
begin
  inherited Create;
  FStdOffset := -TimeX.TimeZone;
  FDstOffset := FStdOffset;
  if TimeX.Daylight <> 0 then
    FDstOffset := -TimeX.AltZone;
  Names := TimeX.TzName;
  FNames[0] := Names[0];
  FNames[1] := Names[1];
end;

{ whether summer time holds when a clock that never changes shows DT less
  Shift seconds }
function TTzLocal.NaiveIsDst(const DT: TDateTimeTz; Shift: Integer): Boolean;
begin
  Result := TimeX.LocalTime(WallSeconds(DT) - Shift -
    FStdOffset).TmIsdst > 0;
end;

function TTzLocal.IsDst(DT: PDateTimeTz): Boolean;
begin
  if (FStdOffset = FDstOffset) or (DT = nil) then
    Exit(False);
  { We can't use mktime here. It is unstable when deciding if the hour near
    to a change is DST or not. }
  if IsAmbiguous(DT^) then
    Result := DT^.Fold = 0
  else
    Result := NaiveIsDst(DT^, 0);
end;

function TTzLocal.UtcOffset(DT: PDateTimeTz;
  out Offset: TTimedelta): Boolean;
begin
  if IsDst(DT) then
    Offset := Seconds(FDstOffset)
  else
    Offset := Seconds(FStdOffset);
  Result := (DT <> nil) or (FStdOffset = FDstOffset);
end;

function TTzLocal.Dst(DT: PDateTimeTz; out Offset: TTimedelta): Boolean;
begin
  if IsDst(DT) then
    Offset := Seconds(FDstOffset - FStdOffset)
  else
    Offset := Seconds(0);
  Result := (DT <> nil) or (FStdOffset = FDstOffset);
end;

function TTzLocal.TzName(DT: PDateTimeTz; out Name: string): Boolean;
begin
  Name := FNames[Ord(IsDst(DT))];
  Result := True;
end;

function TTzLocal.IsAmbiguous(const DT: TDateTimeTz): Boolean;
begin
  Result := not NaiveIsDst(DT, 0) and
    NaiveIsDst(DT, FDstOffset - FStdOffset);
end;

function TTzLocal.SameAs(Other: TTzInfo): Boolean;
var
  Fixed: Boolean;
  Theirs: TTzOffset;
begin
  Fixed := FStdOffset = FDstOffset;
  if Other is TTzLocal then
    Result := (FStdOffset = TTzLocal(Other).FStdOffset) and
      (FDstOffset = TTzLocal(Other).FDstOffset)
  else if Other is TTzUtc then
    Result := Fixed and (FStdOffset = 0) and
      ((FNames[0] = 'UTC') or (FNames[0] = 'GMT'))
  else if Other is TTzOffset then
  begin
    Theirs := TTzOffset(Other);
    Result := Fixed and Theirs.FHasName and (FNames[0] = Theirs.FName) and
      (DateTimeX.TimedeltaCompare(Seconds(FStdOffset),
      Theirs.FOffset) = 0);
  end
  else
    Result := False;
end;

function TTzLocal.Repr: string;
begin
  Result := 'tzlocal()';
end;

{ ---- tzrange ---- }

{ the first Sunday of April at 2 o'clock }
function UsualStart: TRelativeDelta;
begin
  Result := DateUtilX.Relative(0, 0, 0, 2) + DateUtilX.Absolute(cNone, 4, 1,
    DateUtilX.Nth(SU, 1));
end;

{ the last Sunday of October at 1 o'clock standard time }
function UsualEnd: TRelativeDelta;
begin
  Result := DateUtilX.Relative(0, 0, 0, 1) + DateUtilX.Absolute(cNone, 10,
    31, DateUtilX.Nth(SU, -1));
end;

constructor TTzRange.Create(const StdAbbr: string; StdOffset: Integer;
  const DstAbbr: string; DstOffset: Integer);
begin
  Create(StdAbbr, StdOffset, DstAbbr, DstOffset, UsualStart, UsualEnd);
  if DstAbbr = '' then
    FHasDst := False;
end;

constructor TTzRange.Create(const StdAbbr: string; StdOffset: Integer;
  const DstAbbr: string; DstOffset: Integer;
  const StartDelta, EndDelta: TRelativeDelta);
begin
  inherited Create;
  FStdAbbr := StdAbbr;
  FDstAbbr := DstAbbr;
  FStdOffset := StdOffset;
  if DstOffset <> cNone then
    FDstOffset := DstOffset
  else if DstAbbr <> '' then
    FDstOffset := StdOffset + 3600
  else
    FDstOffset := 0;
  FStart := StartDelta;
  FEnd := EndDelta;
  FHasDst := DateUtilX.IsTrue(StartDelta);
end;

function TTzRange.Transitions(Year: Integer;
  out DstOn, DstOff: TDateTimeTz): Boolean;
var
  Base: TDateTimeTz;
begin
  Base := DateTimeTz.Make(Year, 1, 1);
  DstOn := Base;
  DstOff := Base;
  Result := FHasDst;
  if Result then
  begin
    DstOn := DateUtilX.Add(Base, FStart);
    DstOff := DateUtilX.Add(Base, FEnd);
  end;
end;

{ whether At is in the part of the year from DstOn to DstOff, which may go
  over the new year }
function InSummer(At, DstOn, DstOff: Int64): Boolean;
begin
  if DstOn < DstOff then
    Result := (DstOn <= At) and (At < DstOff)
  else
    Result := not ((DstOff <= At) and (At < DstOn));
end;

function TTzRange.IsDst(const DT: TDateTimeTz): Boolean;
var
  DstOn, DstOff: TDateTimeTz;
begin
  if not Transitions(DT.Date.Year, DstOn, DstOff) then
    Exit(False);
  Result := InSummer(WallSeconds(DT), WallSeconds(DstOn),
    WallSeconds(DstOff));
  { Handle ambiguous dates }
  if not Result and IsAmbiguous(DT) then
    Result := DT.Fold = 0;
end;

function TTzRange.UtcOffset(DT: PDateTimeTz;
  out Offset: TTimedelta): Boolean;
begin
  Offset := Seconds(FStdOffset);
  if DT = nil then
    Exit(not FHasDst);
  if IsDst(DT^) then
    Offset := Seconds(FDstOffset);
  Result := True;
end;

function TTzRange.Dst(DT: PDateTimeTz; out Offset: TTimedelta): Boolean;
begin
  Offset := Seconds(0);
  if DT = nil then
    Exit(not FHasDst);
  if IsDst(DT^) then
    Offset := Seconds(FDstOffset - FStdOffset);
  Result := True;
end;

function TTzRange.TzName(DT: PDateTimeTz; out Name: string): Boolean;
begin
  Name := FStdAbbr;
  if (DT <> nil) and IsDst(DT^) then
    Name := FDstAbbr;
  { None for a TzStr of an empty text }
  Result := Name <> '';
end;

function TTzRange.IsAmbiguous(const DT: TDateTimeTz): Boolean;
var
  DstOn, DstOff: TDateTimeTz;
  At, Last: Int64;
begin
  if not Transitions(DT.Date.Year, DstOn, DstOff) then
    Exit(False);
  At := WallSeconds(DT);
  Last := WallSeconds(DstOff);
  Result := (Last <= At) and (At < Last + FDstOffset - FStdOffset);
end;

function TTzRange.SameAs(Other: TTzInfo): Boolean;
var
  Theirs: TTzRange;
begin
  if not (Other is TTzRange) then
    Exit(False);
  Theirs := TTzRange(Other);
  Result := (FStdAbbr = Theirs.FStdAbbr) and (FDstAbbr = Theirs.FDstAbbr) and
    (FStdOffset = Theirs.FStdOffset) and (FDstOffset = Theirs.FDstOffset) and
    (FHasDst = Theirs.FHasDst) and
    (not FHasDst or ((FStart = Theirs.FStart) and (FEnd = Theirs.FEnd)));
end;

function TTzRange.FromUtc(const DT: TDateTimeTz): TDateTimeTz;
var
  DstOn, DstOff: TDateTimeTz;
  Summer: Boolean;
begin
  CheckOwn(Self, DT);
  { Get transitions - if there are none, fixed offset }
  if not Transitions(DT.Date.Year, DstOn, DstOff) then
    Exit(DateTimeTz.Add(DT, Seconds(FStdOffset)));
  { Get the transition times in UTC }
  Summer := InSummer(WallSeconds(DT), WallSeconds(DstOn) - FStdOffset,
    WallSeconds(DstOff) - FStdOffset);
  if Summer then
    Result := DateTimeTz.Add(DT, Seconds(FDstOffset))
  else
    Result := DateTimeTz.Add(DT, Seconds(FStdOffset));
  Result.Fold := Ord(not Summer and IsAmbiguous(Result));
end;

function TTzRange.Repr: string;
begin
  Result := 'tzrange(...)';
end;

{ ---- tzstr: _tzparser ---- }

type
  { a start or an end of summer time; cNone where nothing is known }
  TTzMoment = record
    Month, Week, Weekday, YDay, JYDay, Day, Time: Integer;
  end;

  TTzText = record
    StdAbbr, DstAbbr: string;
    StdOffset, DstOffset: Integer;
    First, Last: TTzMoment;
    UnusedTokens: Boolean;
  end;

  { the text is none for a time zone }
  EBadTzText = class(Exception);

  TTzTextParser = class
  private
    FTokens: TStringArray;
    FUsed: array of Boolean;
    FPos: Integer;
    FResult: TTzText;
    procedure Tokenize(const S: string);
    function Token(I: Integer): string;
    function Number(I: Integer): Integer;
    procedure Use(I: Integer);
    procedure Expect(Ok: Boolean);
    function Commas: Integer;
    { True if the tokens from FPos on, but for those in Skip, have only the
      characters of Allowed }
    function OnlyHas(const Skip: array of string;
      const Allowed: TSysCharSet): Boolean;
    procedure ParseNames;
    procedure ParseOwnFormat(const S: string);
    procedure ParsePosix;
    procedure ParseMoment(out M: TTzMoment);
    function ParseClock(Seconds: Boolean): Integer;
  public
    function Parse(const S: string): TTzText;
  end;

const
  cDigits = ['0'..'9'];
  cLetters = ['a'..'z', 'A'..'Z'];

function NoMoment: TTzMoment;
begin
  Result.Month := cNone;
  Result.Week := cNone;
  Result.Weekday := cNone;
  Result.YDay := cNone;
  Result.JYDay := cNone;
  Result.Day := cNone;
  Result.Time := cNone;
end;

{ re.split('([,:.]|[a-zA-Z]+|[0-9]+)', S) without the empty parts }
procedure TTzTextParser.Tokenize(const S: string);
var
  I, Start: Integer;

  function KindOf(C: AnsiChar): Integer;
  begin
    if C in cLetters then
      Result := 1
    else if C in cDigits then
      Result := 2
    else if C in [',', ':', '.'] then
      Result := 3
    else
      Result := 0;
  end;

begin
  FTokens := nil;
  I := 1;
  while I <= Length(S) do
  begin
    Start := I;
    repeat
      Inc(I);
    until (I > Length(S)) or (KindOf(S[I]) <> KindOf(S[Start])) or
      (KindOf(S[Start]) = 3);
    SetLength(FTokens, Length(FTokens) + 1);
    FTokens[High(FTokens)] := Copy(S, Start, I - Start);
  end;
  FUsed := nil;
  SetLength(FUsed, Length(FTokens));
end;

function TTzTextParser.Token(I: Integer): string;
begin
  Expect(I < Length(FTokens));
  Result := FTokens[I];
end;

function TTzTextParser.Number(I: Integer): Integer;
var
  S: string;
begin
  S := Token(I);
  Expect((S[1] in cDigits) and (Length(S) <= 9));
  Result := StrToInt(S);
end;

procedure TTzTextParser.Use(I: Integer);
begin
  if I < Length(FUsed) then
    FUsed[I] := True;
end;

procedure TTzTextParser.Expect(Ok: Boolean);
begin
  if not Ok then
    raise EBadTzText.Create('');
end;

function TTzTextParser.Commas: Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(FTokens) do
    if FTokens[I] = ',' then
      Inc(Result);
end;

function TTzTextParser.OnlyHas(const Skip: array of string;
  const Allowed: TSysCharSet): Boolean;
var
  I, J: Integer;
  Skipped: Boolean;
  C: AnsiChar;
begin
  for I := FPos to High(FTokens) do
  begin
    Skipped := False;
    for J := 0 to High(Skip) do
      if FTokens[I] = Skip[J] then
        Skipped := True;
    if not Skipped then
      for C in FTokens[I] do
        if not (C in Allowed) then
          Exit(False);
  end;
  Result := True;
end;

{ a time as hh, hhmm, hh:mm or, if Seconds, hh:mm:ss; the last token of it
  is not yet marked as used }
function TTzTextParser.ParseClock(Seconds: Boolean): Integer;
var
  S: string;
begin
  S := Token(FPos);
  Result := 0;
  if Length(S) = 4 then
  begin
    Expect(S[1] in cDigits);
    Result := StrToInt(Copy(S, 1, 2)) * 3600 + StrToInt(Copy(S, 3, 2)) * 60;
  end
  else if (FPos + 1 < Length(FTokens)) and (FTokens[FPos + 1] = ':') then
  begin
    Result := Number(FPos) * 3600 + Number(FPos + 2) * 60;
    Use(FPos);
    Inc(FPos, 2);
    if Seconds and (FPos + 1 < Length(FTokens)) and
      (FTokens[FPos + 1] = ':') then
    begin
      Use(FPos);
      Inc(FPos, 2);
      Result := Result + Number(FPos);
    end;
  end
  else
  begin
    Expect(Length(S) <= 2);
    Result := Number(FPos) * 3600;
  end;
end;

{ BRST+3[BRDT[+2]] }
procedure TTzTextParser.ParseNames;
var
  J, K, Sign, Offset: Integer;
  Name: string;
  IsStd: Boolean;
  C: AnsiChar;

  function IsName(const S: string): Boolean;
  begin
    for C in S do
      if C in ['0'..'9', ':', ',', '-', '+'] then
        Exit(False);
    Result := True;
  end;

begin
  while FPos < Length(FTokens) do
  begin
    J := FPos;
    Name := '';
    while (J < Length(FTokens)) and IsName(FTokens[J]) do
    begin
      Name := Name + FTokens[J];
      Inc(J);
    end;
    if J = FPos then
      Break;
    IsStd := FResult.StdAbbr = '';
    if IsStd then
      FResult.StdAbbr := Name
    else
      FResult.DstAbbr := Name;
    for K := 0 to J - 1 do
      Use(K);
    FPos := J;
    if (FPos < Length(FTokens)) and ((FTokens[FPos] = '+') or
      (FTokens[FPos] = '-') or (FTokens[FPos][1] in cDigits)) then
    begin
      { Yes, that's right. See the TZ variable documentation. }
      Sign := -1;
      if not (FTokens[FPos][1] in cDigits) then
      begin
        if FTokens[FPos] = '-' then
          Sign := 1;
        Use(FPos);
        Inc(FPos);
      end;
      Offset := ParseClock(False) * Sign;
      if IsStd then
        FResult.StdOffset := Offset
      else
        FResult.DstOffset := Offset;
      Use(FPos);
      Inc(FPos);
    end;
    if FResult.DstAbbr <> '' then
      Break;
  end;
end;

{ GMT0BST,3,0,30,3600,10,0,26,7200[,3600] }
procedure TTzTextParser.ParseOwnFormat(const S: string);
var
  I, Value, Sign: Integer;
  M: TTzMoment;
begin
  for I := 0 to 1 do
  begin
    M := NoMoment;
    M.Month := Number(FPos);
    Use(FPos);
    Inc(FPos, 2);
    if Token(FPos) = '-' then
    begin
      Value := -Number(FPos + 1);
      Use(FPos);
      Inc(FPos);
    end
    else
      Value := Number(FPos);
    Use(FPos);
    Inc(FPos, 2);
    if Value <> 0 then
    begin
      M.Week := Value;
      M.Weekday := (Number(FPos) + 6) mod 7;
    end
    else
      M.Day := Number(FPos);
    Use(FPos);
    Inc(FPos, 2);
    M.Time := Number(FPos);
    Use(FPos);
    Inc(FPos, 2);
    if I = 0 then
      FResult.First := M
    else
      FResult.Last := M;
  end;
  if FPos < Length(FTokens) then
  begin
    Sign := 1;
    if (FTokens[FPos] = '-') or (FTokens[FPos] = '+') then
    begin
      if FTokens[FPos] = '-' then
        Sign := -1;
      Use(FPos);
      Inc(FPos);
    end;
    Use(FPos);
    Expect(FResult.StdOffset <> cNone);
    FResult.DstOffset := FResult.StdOffset + Number(FPos) * Sign;
  end;
  { This was a made-up format that is not in normal use }
  Warnings.Warn('Parsed time zone "' + S + '"is in a non-standard ' +
    'dateutil-specific format, which is now deprecated; support for ' +
    'parsing this format will be removed in future versions. It is ' +
    'recommended that you switch to a standard format like the GNU TZ ' +
    'variable format.', EDeprecatedTzFormatWarning);
end;

procedure TTzTextParser.ParseMoment(out M: TTzMoment);

  { a number of M3.2.0 }
  procedure Next(out Value: Integer);
  begin
    Value := Number(FPos);
    Use(FPos);
    Inc(FPos);
  end;

  procedure Separator;
  begin
    Expect((Token(FPos) = '-') or (Token(FPos) = '.'));
    Use(FPos);
    Inc(FPos);
  end;

begin
  M := NoMoment;
  if Token(FPos) = 'J' then
  begin
    { non-leap year day (1 based) }
    Use(FPos);
    Inc(FPos);
    Next(M.JYDay);
  end
  else if Token(FPos) = 'M' then
  begin
    { month[-.]week[-.]weekday }
    Use(FPos);
    Inc(FPos);
    Next(M.Month);
    Separator;
    Next(M.Week);
    if M.Week = 5 then
      M.Week := -1;
    Separator;
    Next(M.Weekday);
    M.Weekday := (M.Weekday + 6) mod 7;
  end
  else
  begin
    { year day (zero based) }
    Next(M.YDay);
    Inc(M.YDay);
  end;
  if (FPos < Length(FTokens)) and (FTokens[FPos] = '/') then
  begin
    Use(FPos);
    Inc(FPos);
    { start time }
    M.Time := ParseClock(True);
    Use(FPos);
    Inc(FPos);
  end;
  Expect((FPos = Length(FTokens)) or (Token(FPos) = ','));
  Inc(FPos);
end;

procedure TTzTextParser.ParsePosix;
begin
  ParseMoment(FResult.First);
  ParseMoment(FResult.Last);
  Expect(FPos >= Length(FTokens));
end;

function TTzTextParser.Parse(const S: string): TTzText;
var
  J, Slashes: Integer;
begin
  Tokenize(S);
  FPos := 0;
  FResult.StdAbbr := '';
  FResult.DstAbbr := '';
  FResult.StdOffset := cNone;
  FResult.DstOffset := cNone;
  FResult.First := NoMoment;
  FResult.Last := NoMoment;
  ParseNames;
  if FPos < Length(FTokens) then
  begin
    for J := FPos to High(FTokens) do
      if FTokens[J] = ';' then
        FTokens[J] := ',';
    Expect(FTokens[FPos] = ',');
    Inc(FPos);
  end;
  Slashes := 0;
  for J := FPos to High(FTokens) do
    if FTokens[J] = '/' then
      Inc(Slashes);
  if FPos < Length(FTokens) then
    if (Commas in [8, 9]) and OnlyHas([','],
      ['0'..'9', '+', '-']) then
      ParseOwnFormat(S)
    else if (Commas = 2) and (Slashes <= 2) and OnlyHas([',', '/', 'J', 'M',
      '.', '-', ':'], cDigits) then
      ParsePosix;
  FResult.UnusedTokens := False;
  for J := 0 to High(FTokens) do
    if not FUsed[J] and (FTokens[J] <> ',') and (FTokens[J] <> ':') then
      FResult.UnusedTokens := True;
  Result := FResult;
end;

{ _delta }
function MomentDelta(const M: TTzMoment; IsEnd: Boolean;
  Saving: Integer): TRelativeDelta;
var
  Time: Integer;
begin
  if M.Month <> cNone then
  begin
    if M.Weekday <> cNone then
    begin
      Result := DateUtilX.Absolute(cNone, M.Month, 31);
      if M.Week > 0 then
        Result.Day := 1;
      Result.Weekday.Day := M.Weekday;
      Result.Weekday.N := M.Week;
    end
    else
      Result := DateUtilX.Absolute(cNone, M.Month, M.Day);
  end
  else if M.YDay <> cNone then
    Result := DateUtilX.YearDay(M.YDay)
  else if M.JYDay <> cNone then
    Result := DateUtilX.NlYearDay(M.JYDay)
  { Default is to start on first sunday of april, and end on last sunday of
    october. }
  else if not IsEnd then
    Result := DateUtilX.Absolute(cNone, 4, 1, DateUtilX.Nth(SU, 1))
  else
    Result := DateUtilX.Absolute(cNone, 10, 31, DateUtilX.Nth(SU, -1));
  { Default is 2AM. }
  Time := 7200;
  if M.Time <> cNone then
    Time := M.Time;
  { Convert to standard time, to follow the documented way of working with
    the extra hour. }
  if IsEnd then
    Time := Time - Saving;
  Result.Seconds := Time;
  DateUtilX.Fix(Result);
end;

constructor TTzStr.Create(const S: string; PosixOffset: Boolean);
const
  Unknown = 'unknown string format';
var
  Parser: TTzTextParser;
  R: TTzText;
begin
  Parser := TTzTextParser.Create;
  try
    try
      R := Parser.Parse(S);
    except
      on EBadTzText do
        { DOWNPORT: raise -> error code }
        raise EDateUtilError.Create(Unknown);
    end;
  finally
    Parser.Free;
  end;
  if R.UnusedTokens then
    { DOWNPORT: raise -> error code }
    raise EDateUtilError.Create(Unknown);
  { Here we break the compatibility with the TZ variable handling. GMT-3
    actually *means* the timezone -3. }
  if ((R.StdAbbr = 'GMT') or (R.StdAbbr = 'UTC')) and not PosixOffset then
  begin
    if R.StdOffset = cNone then
      { DOWNPORT: raise -> error code }
      raise EDateUtilError.Create(Unknown);
    R.StdOffset := -R.StdOffset;
  end;
  { a summer time without an offset is an hour more, but only if the other
    offset is known }
  if (R.DstOffset = cNone) and (R.StdOffset = cNone) then
    R.DstOffset := 0;
  if R.StdOffset = cNone then
    R.StdOffset := 0;
  inherited Create(R.StdAbbr, R.StdOffset, R.DstAbbr, R.DstOffset);
  FText := S;
  FHasDst := R.DstAbbr <> '';
  if FHasDst then
  begin
    FStart := MomentDelta(R.First, False, 0);
    FEnd := MomentDelta(R.Last, True, FDstOffset - FStdOffset);
  end;
end;

function TTzStr.Repr: string;
begin
  Result := 'tzstr(' + StringX.PythonReprStr(FText) + ')';
end;

{ ---- tzfile ---- }

constructor TTzFile.Create(const Zone: TZoneInfo; const Filename: string);
begin
  inherited Create;
  FZone := Zone;
  { the arrays are changed below, and the unit ZoneInfo may hold them }
  FZone.TransTti := Copy(Zone.TransTti);
  FFilename := Filename;
  InferDst;
end;

{ _utcoff_to_dstoff: TZif files give the total UTC offset of each local time
  type and whether it is DST, but not how much of the offset is DST, so this
  has to be worked out from the standard time on either side of each DST
  period. }
procedure TTzFile.InferDst;
const
  { _DST_CONSENSUS_WINDOW }
  Window = Int64(10 * 365) * 86400;
var
  N, I, J, Std: Integer;
  HasStd, HasConsensus, Split: Boolean;
  Before, After: TIntArray;
  Found, A, B: Integer;

  { the smaller amount, a positive one if there is one }
  function Better(X, Y: Integer): Integer;
  begin
    if (X < 0) <> (Y < 0) then
    begin
      if X < 0 then
        Result := Y
      else
        Result := X;
    end
    else if Abs(X) <= Abs(Y) then
      Result := X
    else
      Result := Y;
  end;

begin
  N := Length(FZone.TransTti);
  Before := nil;
  After := nil;
  SetLength(Before, N);
  SetLength(After, N);
  { The DST offset implied by the last standard time before and the first
    standard time after each transition. 0 stands for none. }
  HasStd := FZone.HasTtiBefore and not FZone.TtiBefore.IsDst;
  Std := FZone.TtiBefore.UtcOffSec;
  for I := 0 to N - 1 do
    if not FZone.TransTti[I].IsDst then
    begin
      Std := FZone.TransTti[I].UtcOffSec;
      HasStd := True;
    end
    else if HasStd then
      Before[I] := FZone.TransTti[I].UtcOffSec - Std;
  HasStd := False;
  for I := N - 1 downto 0 do
    if not FZone.TransTti[I].IsDst then
    begin
      Std := FZone.TransTti[I].UtcOffSec;
      HasStd := True;
    end
    else if HasStd then
      After[I] := FZone.TransTti[I].UtcOffSec - Std;
  for I := 0 to N - 1 do
  begin
    FZone.TransTti[I].DstOffSec := 0;
    if not FZone.TransTti[I].IsDst then
      Continue;
    A := Before[I];
    B := After[I];
    if A = 0 then
      A := B;
    if B = 0 then
      B := A;
    if A = 0 then
    begin
      { Without any standard time to compare to, one hour is a much better
        guess than 0 }
      FZone.TransTti[I].DstOffSec := 3600;
      Continue;
    end;
    { The standard offset changed during the DST period. A change from local
      mean time can give something like 0:34:39, which is not a plausible
      amount of DST. }
    if (A mod 300 <> 0) <> (B mod 300 <> 0) then
      if A mod 300 = 0 then
        B := A
      else
        A := B;
    if A <> B then
    begin
      { Prefer the amount of DST the zone used around the same time }
      HasConsensus := False;
      Split := False;
      Found := 0;
      for J := 0 to N - 1 do
        if (Before[J] <> 0) and (Before[J] = After[J]) and
          ((Before[J] = A) or (Before[J] = B)) and
          (Abs(FZone.TransUtc[J] - FZone.TransUtc[I]) <= Window) then
        begin
          Split := Split or (HasConsensus and (Found <> Before[J]));
          Found := Before[J];
          HasConsensus := True;
        end;
      if HasConsensus and not Split then
        A := Found
      else
        { Otherwise, prefer positive DST, then the smaller amount. }
        A := Better(A, B);
    end;
    FZone.TransTti[I].DstOffSec := A;
  end;
  if (N > 0) and not FZone.TzAfterIsRule and
    (FZone.TzAfter.UtcOffSec = FZone.TransTti[N - 1].UtcOffSec) and
    (FZone.TzAfter.IsDst = FZone.TransTti[N - 1].IsDst) then
    FZone.TzAfter.DstOffSec := FZone.TransTti[N - 1].DstOffSec;
end;

function TTzFile.InfoAt(DT: PDateTimeTz; Fold: Integer;
  out Info: TZoneTtInfo): Boolean;
var
  Rec: TDateTimeRec;
  Last: TZoneTtInfo;
  N: Integer;
  At: Int64;
begin
  { without a date only a zone that never changes has an answer }
  if DT = nil then
    Exit(ZoneInfo.ZoneInfoFixedInfo(FZone, Info));
  Rec := DateTimeX.DateTimeCombine(DT^.Date, DT^.Time);
  Info := ZoneInfo.ZoneInfoInfoForLocal(FZone, Rec, Fold);
  Result := True;
  N := Length(FZone.TransUtc);
  if (N = 0) or not FZone.TzAfterIsRule then
    Exit;
  At := ZoneInfo.ZoneInfoWallSeconds(Rec);
  if At <= FZone.TransLocal[Fold][N - 1] then
    Exit;
  { The TZ string only describes times after the last explicit transition. If
    its answer corresponds to a time before that transition, the offset from
    the last explicit transition applies instead. }
  Last := FZone.TransTti[N - 1];
  if (Info.UtcOffSec <> Last.UtcOffSec) and
    (At - Info.UtcOffSec < FZone.TransUtc[N - 1]) then
    Info := Last;
end;

function TTzFile.UtcOffset(DT: PDateTimeTz; out Offset: TTimedelta): Boolean;
var
  Info: TZoneTtInfo;
  Fold: Integer;
begin
  Fold := 0;
  if DT <> nil then
    Fold := DT^.Fold;
  Result := InfoAt(DT, Fold, Info);
  Offset := Seconds(Info.UtcOffSec);
end;

function TTzFile.Dst(DT: PDateTimeTz; out Offset: TTimedelta): Boolean;
var
  Info: TZoneTtInfo;
  Fold: Integer;
begin
  Fold := 0;
  if DT <> nil then
    Fold := DT^.Fold;
  Result := InfoAt(DT, Fold, Info);
  Offset := Seconds(Info.DstOffSec);
end;

function TTzFile.TzName(DT: PDateTimeTz; out Name: string): Boolean;
var
  Info: TZoneTtInfo;
  Fold: Integer;
begin
  Fold := 0;
  if DT <> nil then
    Fold := DT^.Fold;
  Result := InfoAt(DT, Fold, Info);
  Name := Info.Abbrev;
end;

function TTzFile.IsAmbiguous(const DT: TDateTimeTz): Boolean;
var
  First, Second: TZoneTtInfo;
begin
  InfoAt(@DT, 0, First);
  InfoAt(@DT, 1, Second);
  Result := First.UtcOffSec > Second.UtcOffSec;
end;

function TTzFile.SameAs(Other: TTzInfo): Boolean;
var
  A, B: TZoneInfo;
  I: Integer;

  function SameInfo(const X, Y: TZoneTtInfo): Boolean;
  begin
    Result := (X.UtcOffSec = Y.UtcOffSec) and (X.DstOffSec = Y.DstOffSec) and
      (X.Abbrev = Y.Abbrev);
  end;

  function SameRule(const X, Y: TZoneTransRule): Boolean;
  begin
    Result := (X.Kind = Y.Kind) and (X.Hour = Y.Hour) and
      (X.Minute = Y.Minute) and (X.Second = Y.Second);
    if not Result then
      Exit;
    if X.Kind = rkDay then
      Result := (X.DayNum = Y.DayNum) and (X.Julian = Y.Julian)
    else
      Result := (X.Month = Y.Month) and (X.Week = Y.Week) and
        (X.Weekday = Y.Weekday);
  end;

begin
  if not (Other is TTzFile) then
    Exit(False);
  A := FZone;
  B := TTzFile(Other).FZone;
  Result := (Length(A.TransUtc) = Length(B.TransUtc)) and
    (A.TzAfterIsRule = B.TzAfterIsRule) and
    (A.HasTtiBefore = B.HasTtiBefore) and
    (not A.HasTtiBefore or SameInfo(A.TtiBefore, B.TtiBefore));
  if not Result then
    Exit;
  for I := 0 to High(A.TransUtc) do
    if (A.TransUtc[I] <> B.TransUtc[I]) or
      not SameInfo(A.TransTti[I], B.TransTti[I]) then
      Exit(False);
  if A.TzAfterIsRule then
    Result := SameInfo(A.Rule.Std, B.Rule.Std) and
      SameInfo(A.Rule.Dst, B.Rule.Dst) and
      SameRule(A.Rule.StartRule, B.Rule.StartRule) and
      SameRule(A.Rule.EndRule, B.Rule.EndRule)
  else
    Result := SameInfo(A.TzAfter, B.TzAfter);
end;

function TTzFile.FromUtc(const DT: TDateTimeTz): TDateTimeTz;
var
  Found: TZoneLocalResult;
  N, Previous: Integer;
  At: Int64;
begin
  CheckOwn(Self, DT);
  At := WallSeconds(DT);
  Found := ZoneInfo.ZoneInfoUtcToLocal(FZone, At);
  { The TZ string only knows about its own transitions, so check whether we
    are in a fold created by the last explicit one. }
  N := Length(FZone.TransUtc);
  if (N > 0) and FZone.TzAfterIsRule and (At > FZone.TransUtc[N - 1]) and
    (Found.Fold = 0) then
  begin
    Previous := FZone.TtiBefore.UtcOffSec;
    if N > 1 then
      Previous := FZone.TransTti[N - 2].UtcOffSec;
    Found.Fold := Ord(Previous - Found.Info.UtcOffSec >
      At - FZone.TransUtc[N - 1]);
  end;
  { this way a result out of range raises the error of datetime }
  Result := DateTimeTz.Add(DT, Seconds(Found.Info.UtcOffSec));
  Result.Fold := Found.Fold;
end;

function TTzFile.Repr: string;
begin
  Result := 'tzfile(' + StringX.PythonReprStr(FFilename) + ')';
end;

{ ---- the functions ---- }

procedure KeepZone(Zone: TTzInfo);
begin
  EnterCriticalSection(Lock);
  try
    SetLength(Kept, Length(Kept) + 1);
    Kept[High(Kept)] := Zone;
  finally
    LeaveCriticalSection(Lock);
  end;
end;

function FindKnown(const Key: string): TTzInfo;
var
  I: Integer;
begin
  Result := nil;
  EnterCriticalSection(Lock);
  try
    for I := 0 to High(Known) do
      if Known[I].Key = Key then
        Exit(Known[I].Zone);
  finally
    LeaveCriticalSection(Lock);
  end;
end;

{ the zone with this key: Zone, unless another thread was faster }
function Remember(const Key: string; Zone: TTzInfo): TTzInfo;
begin
  EnterCriticalSection(Lock);
  try
    Result := FindKnown(Key);
    if Result <> nil then
    begin
      Zone.Free;
      Exit;
    end;
    SetLength(Known, Length(Known) + 1);
    Known[High(Known)].Key := Key;
    Known[High(Known)].Zone := Zone;
    Result := Zone;
  finally
    LeaveCriticalSection(Lock);
  end;
end;

function TzUtc: TTzInfo;
begin
  Result := UtcZone;
end;

function MakeOffset(HasName: Boolean; const Name: string;
  const Offset: TTimedelta): TTzInfo;
var
  Key: string;
begin
  Key := 'offset ' + IntToStr(Ord(HasName)) + ' ' +
    IntToStr(Offset.Days) + ' ' + IntToStr(Offset.Seconds) + ' ' +
    IntToStr(Offset.Microseconds) + ' ' + Name;
  Result := FindKnown(Key);
  if Result = nil then
    Result := Remember(Key, TTzOffset.Create(HasName, Name, Offset));
end;

function TzOffset(const Name: string; Offset: Integer): TTzInfo;
begin
  Result := MakeOffset(True, Name, Seconds(Offset));
end;

function TzOffset(Offset: Integer): TTzInfo;
begin
  Result := MakeOffset(False, '', Seconds(Offset));
end;

function TzOffset(const Name: string; const Offset: TTimedelta): TTzInfo;
begin
  Result := MakeOffset(True, Name, Offset);
end;

{ one object for each zone that the computer has had }
function TzLocal: TTzInfo;
var
  Zone: TTzLocal;
  Key: string;
begin
  Zone := TTzLocal.Create;
  Key := 'local ' + IntToStr(Zone.FStdOffset) + ' ' +
    IntToStr(Zone.FDstOffset) + ' ' + Zone.FNames[0] + ' ' + Zone.FNames[1];
  Result := Remember(Key, Zone);
end;

function TzStr(const S: string; PosixOffset: Boolean): TTzInfo;
var
  Key: string;
begin
  Key := 'str ' + IntToStr(Ord(PosixOffset)) + ' ' + S;
  Result := FindKnown(Key);
  if Result = nil then
    Result := Remember(Key, TTzStr.Create(S, PosixOffset));
end;

function LoadFile(const Filename, Name: string): TTzInfo;
var
  Key: string;
begin
  Key := 'file ' + Filename + #0 + Name;
  Result := FindKnown(Key);
  if Result = nil then
    Result := Remember(Key, TTzFile.Create(
      ZoneInfo.ZoneInfoFromFile(Filename, Name), Filename));
end;

function TzFile(const Filename: string): TTzInfo;
begin
  Result := LoadFile(Filename, '');
end;

{ the file Name in the folders of the search path }
function FromSearchPath(const Name: string; const Key: string): TTzInfo;
var
  Paths: TStringArray;
  I: Integer;
  Filename: string;
begin
  Paths := ZoneInfo.ZoneInfoGetTzPath;
  if ZoneInfo.ZoneInfoTzDataDir <> '' then
    Insert(ZoneInfo.ZoneInfoTzDataDir, Paths, Length(Paths));
  for I := 0 to High(Paths) do
  begin
    Filename := IncludeTrailingPathDelimiter(Paths[I]) + Name;
    if not FileExists(Filename) then
    begin
      Filename := StringReplace(Filename, ' ', '_', [rfReplaceAll]);
      if not FileExists(Filename) then
        Continue;
    end;
    try
      Exit(LoadFile(Filename, Key));
    except
      { a file that is no zone is passed over }
      on EZoneInfoError do ;
      on EStreamError do ;
      on EInOutError do ;
    end;
  end;
  Result := nil;
end;

function LocalZoneFile: TTzInfo;
begin
  {$IFDEF UNIX}
  if FileExists('/etc/localtime') then
    try
      Exit(LoadFile('/etc/localtime', ''));
    except
      on EZoneInfoError do ;
      on EStreamError do ;
      on EInOutError do ;
    end;
  {$ENDIF}
  Result := FromSearchPath('localtime', '');
  if Result = nil then
    Result := TzLocal;
end;

{ whether Name, put after a folder, leaves it }
function LeavesFolder(const Name: string): Boolean;
var
  Path: string;
begin
  Path := OsPath.HostPathLib.NormPath(Name);
  Result := (Path = '..') or (Copy(Path, 1, 3) = '..' + DirectorySeparator);
end;

function HasDigit(const S: string): Boolean;
var
  C: AnsiChar;
begin
  for C in S do
    if C in cDigits then
      Exit(True);
  Result := False;
end;

function GetTz(const Name: string): TTzInfo;
var
  Wanted: string;
  Names: TStringArray;
begin
  Wanted := Name;
  if Wanted = '' then
    Wanted := SysUtils.GetEnvironmentVariable('TZ');
  if (Wanted = '') or (Wanted = ':') then
    Exit(LocalZoneFile);
  if Wanted[1] = ':' then
    Delete(Wanted, 1, 1);
  { A NUL byte can never be part of a key or a path }
  if Pos(#0, Wanted) > 0 then
    Exit(nil);
  if OsPath.HostPathLib.IsAbs(Wanted) then
  begin
    if FileExists(Wanted) then
      Result := LoadFile(Wanted, '')
    else
      Result := nil;
    Exit;
  end;
  if LeavesFolder(Wanted) then
    { DOWNPORT: raise -> error code }
    raise EDateUtilError.Create('gettz(' + StringX.PythonReprStr(Wanted) +
      ') refers to a file outside of TZPATH; support for keys like this is ' +
      'deprecated and will be removed in a future version. Use an absolute ' +
      'path instead.');
  Result := FromSearchPath(Wanted, Wanted);
  if Result <> nil then
    Exit;
  { it is not a tzstr unless it has at least one offset }
  if HasDigit(Wanted) then
  begin
    try
      Result := TzStr(Wanted);
    except
      on EDateTimeError do
        Result := nil;
    end;
    Exit;
  end;
  if (Wanted = 'GMT') or (Wanted = 'UTC') then
    Exit(TzUtc);
  Names := TimeX.TzName;
  if (Wanted = Names[0]) or (Wanted = Names[1]) then
    Result := TzLocal;
end;

function AvailableIanaTimezones: TStringArray;
begin
  Result := ZoneInfo.ZoneInfoAvailable;
end;

function SameZone(A, B: TTzInfo): Boolean;
begin
  if A = B then
    Result := True
  else if A is TDateUtilZone then
    Result := TDateUtilZone(A).SameAs(B)
  else
    Result := DateTimeTz.SameTimezone(A, B);
end;

function Enfold(const DT: TDateTimeTz; Fold: Integer): TDateTimeTz;
begin
  Result := DT;
  Result.Fold := Fold;
end;

{ Tz, or the zone of DT }
function ZoneFor(const DT: TDateTimeTz; Tz: TTzInfo): TTzInfo;
begin
  Result := Tz;
  if Result = nil then
    Result := DT.Tz;
  if Result = nil then
    { DOWNPORT: raise -> error code }
    raise EDateUtilError.Create(
      'Datetime is naive and no time zone provided.');
end;

function DatetimeExists(const DT: TDateTimeTz; Tz: TTzInfo): Boolean;
var
  There, Back: TDateTimeTz;
begin
  There := DT;
  There.Tz := ZoneFor(DT, Tz);
  { This is essentially a test of whether or not the datetime can survive a
    round trip to UTC. }
  Back := DateTimeTz.AsTimezone(DateTimeTz.AsTimezone(There, TzUtc),
    There.Tz);
  Result := DateTimeTz.Compare(Naive(DT), Naive(Back)) = 0;
end;

function DatetimeAmbiguous(const DT: TDateTimeTz; Tz: TTzInfo): Boolean;
var
  Zone: TTzInfo;
  First, Second: TDateTimeTz;
  A, B: TTimedelta;
begin
  Zone := ZoneFor(DT, Tz);
  { If a time zone defines its own "is_ambiguous" function, we'll use
    that. }
  if Zone is TDateUtilZone then
    Exit(TDateUtilZone(Zone).IsAmbiguous(DT));
  { If it doesn't come out and tell us it's ambiguous, we'll just check if
    the fold attribute has any effect on this particular date and time. }
  First := DT;
  First.Tz := Zone;
  First.Fold := 0;
  Second := First;
  Second.Fold := 1;
  DateTimeTz.UtcOffset(First, A);
  DateTimeTz.UtcOffset(Second, B);
  Result := DateTimeX.TimedeltaCompare(A, B) <> 0;
  if Result then
    Exit;
  DateTimeTz.Dst(First, A);
  DateTimeTz.Dst(Second, B);
  Result := DateTimeX.TimedeltaCompare(A, B) <> 0;
end;

function ResolveImaginary(const DT: TDateTimeTz): TDateTimeTz;
var
  Day, Later, Earlier: TTimedelta;
begin
  Result := DT;
  if (DT.Tz = nil) or DatetimeExists(DT) then
    Exit;
  Day := DateTimeX.TimedeltaMake(1, 0, 0);
  DateTimeTz.UtcOffset(DateTimeTz.Add(DT, Day), Later);
  DateTimeTz.UtcOffset(DateTimeTz.Sub(DT, Day), Earlier);
  Result := DateTimeTz.Add(DT, DateTimeX.TimedeltaSub(Later, Earlier));
end;

procedure FreeZones;
var
  I: Integer;
begin
  for I := 0 to High(Known) do
    Known[I].Zone.Free;
  Known := nil;
  for I := 0 to High(Kept) do
    Kept[I].Free;
  Kept := nil;
  FreeAndNil(UtcZone);
end;

initialization
  InitCriticalSection(Lock);
  UtcZone := TTzUtc.Create;

finalization
  FreeZones;
  DoneCriticalSection(Lock);

end.
