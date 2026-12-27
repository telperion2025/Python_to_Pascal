unit ZoneInfo;

{ ZoneInfo - Free Pascal port of Python's zoneinfo module (its pure-Python
  implementation).

  Translated from CPython Lib/zoneinfo/_zoneinfo.py, _common.py and
  _tzpath.py (3.12 branch, SHA 40533a4). TZif parsing (v1-v4, incl.
  POSIX footer string), local/UTC transition lookup (PEP 495 fold
  semantics), utcoffset/dst/tzname resolution, and UTC->local
  conversion are transliterated, including the _TZStr footer-rule
  extension for timestamps beyond the last transition.

  FPC adaptations (documented in NOTICE):
    - ZoneInfo values are TZoneInfo records. ZoneInfoLoad is
      ZoneInfo(key) with its cache: a loaded key is served from the
      cache until ZoneInfoClearCache/ZoneInfoClearCacheKeys
      (clear_cache), and ZoneInfoNoCache is no_cache. Records are
      copied by value, so CPython's weak-reference expiry and 8-entry
      strong LRU cannot be observed; every loaded key stays cached, as
      for a program that keeps its zones alive. Python datetime
      objects are
      DateTimeX.TDateTimeRec plus an explicit Fold parameter
      (DateTimeRec has no fold field).
    - '*Offset'/'*Dst' results are Integer seconds instead of
      timedelta.
    - File/host access (ZoneInfoLoad, ZoneInfoFromFile,
      ZoneInfoAvailable, TZPATH from PYTHONTZPATH) is the backend
      section; the parser/lookup core works on in-memory bytes.
    - available_timezones returns a sorted array (CPython returns a
      set).
    - TZPATH is worked out when it is first needed, not when the program
      starts, so that a program can set a filter for the warning
      (EInvalidTZPathWarning) that relative paths in PYTHONTZPATH bring.
    - ZoneInfoTzDataDir is the folder of the Python package tzdata, which
      Python uses for keys that TZPATH does not have. It is '' (no such
      package) until the program sets it.
    - ZoneInfoNotFoundError maps to EZoneInfoNotFoundError; other
      ValueErrors map to EZoneInfoError. Malformed-file structural
      errors that CPython surfaces as struct.error/AssertionError
      raise EZoneInfoError.

  Layers: parser/lookup core is portable; host file enumeration and
  search-path resolution are FPC backend functions marked as such. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, DateTimeX, Warnings;

type
  EZoneInfoError = class(EArgumentException);
  EZoneInfoNotFoundError = class(EZoneInfoError);
  { Warning raised if an invalid path is specified in PYTHONTZPATH. }
  EInvalidTZPathWarning = class(ERuntimeWarning);

  TZoneTtInfo = record
    UtcOffSec: Integer;   { utcoffset }
    DstOffSec: Integer;   { dst() - inferred, see _utcoff_to_dstoff }
    IsDst: Boolean;
    Abbrev: string;       { tzname }
  end;

  { POSIX footer transition rule descriptors (_DayOffset/_CalendarOffset) }
  TZoneRuleKind = (rkDay, rkCalendar);

  TZoneTransRule = record
    Kind: TZoneRuleKind;
    DayNum: Integer;      { rkDay: d }
    Julian: Boolean;      { rkDay: julian flag }
    Month: Integer;       { rkCalendar: m }
    Week: Integer;        { rkCalendar: w }
    Weekday: Integer;     { rkCalendar: d }
    Hour: Integer;
    Minute: Integer;
    Second: Integer;
  end;

  TZoneTzRule = record
    Std: TZoneTtInfo;
    Dst: TZoneTtInfo;
    DstDiffSec: Integer;
    StartRule: TZoneTransRule;
    EndRule: TZoneTransRule;
  end;

  { what made a zone: the parser (from_file), no_cache(key) or
    ZoneInfo(key). Pickle needs to know. }
  TZoneSource = (zsFile, zsNoCache, zsCache);

  TZoneInfo = record
    Key: string;
    Source: TZoneSource;
    TransUtc: TInt64Array;                 { transition instants (UTC) }
    TransTti: array of TZoneTtInfo;        { ttinfo per transition }
    TransLocal: array[0..1] of TInt64Array; { wall-clock transitions by fold }
    TtiBefore: TZoneTtInfo;
    HasTtiBefore: Boolean;
    TzAfterIsRule: Boolean;
    TzAfter: TZoneTtInfo;                  { valid when not TzAfterIsRule }
    Rule: TZoneTzRule;                     { valid when TzAfterIsRule }
    FixedOffset: Boolean;
  end;

  TZoneLocalResult = record
    Local: TDateTimeRec;
    Info: TZoneTtInfo;
    Fold: Integer;
  end;

  TZoneUtcResult = record
    UtcTs: Int64;
    Info: TZoneTtInfo;
  end;

{ ---- Core: parse + lookup (portable) ---- }
function ZoneInfoParseTzif(const Data: string; const Key: string): TZoneInfo;
function ZoneInfoWallSeconds(const Dt: TDateTimeRec): Int64;
function ZoneInfoDateTimeFromWallSeconds(WallTs: Int64;
  Microsecond: Integer = 0): TDateTimeRec;
function ZoneInfoInfoForLocal(const Z: TZoneInfo;
  const Local: TDateTimeRec; Fold: Integer): TZoneTtInfo;
function ZoneInfoUtcToLocal(const Z: TZoneInfo; UtcTs: Int64): TZoneLocalResult;
function ZoneInfoLocalToUtc(const Z: TZoneInfo;
  const Local: TDateTimeRec; Fold: Integer): TZoneUtcResult;
function ZoneInfoFixedInfo(const Z: TZoneInfo; out Info: TZoneTtInfo): Boolean;

{ ---- Backend: TZPATH search + host files (FPC) ---- }
function ZoneInfoGetTzPath: TStringArray;
procedure ZoneInfoResetTzPath(const Paths: array of string); overload;
{ reads PYTHONTZPATH again }
procedure ZoneInfoResetTzPath; overload;
function ZoneInfoFromFile(const Path, Key: string): TZoneInfo;
function ZoneInfoLoad(const Key: string): TZoneInfo;
function ZoneInfoNoCache(const Key: string): TZoneInfo;
procedure ZoneInfoClearCache;
procedure ZoneInfoClearCacheKeys(const OnlyKeys: array of string);
function ZoneInfoAvailable: TStringArray;

var
  { the folder of the package tzdata, or '' }
  ZoneInfoTzDataDir: string = '';

implementation

uses
  Classes;

const
  EPOCH_ORDINAL = 719163;  { Python date(1970,1,1).toordinal() }

{ ---- small helpers ---- }

{ division that rounds down, for times before 1970 }
function FloorDivI64(A, B: Int64): Int64;
var
  Q, R: Int64;
begin
  Q := A div B;
  R := A mod B;
  if (R <> 0) and ((R < 0) <> (B < 0)) then
    Dec(Q);
  Result := Q;
end;

{ the place after all items that are not larger than Value }
function BisectRightI64(const Arr: TInt64Array; Value: Int64): Integer;
var
  Lo, Hi, Mid: Integer;
begin
  Lo := 0;
  Hi := Length(Arr);
  while Lo < Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if Arr[Mid] <= Value then
      Lo := Mid + 1
    else
      Hi := Mid;
  end;
  Result := Lo;
end;

{ the file must have this many bytes at Pos }
procedure RequireBytes(const Data: string; Pos, Count: Integer);
begin
  if (Count < 0) or (Pos < 1) or (Pos + Count - 1 > Length(Data)) then
    raise EZoneInfoError.Create('Invalid TZif file: truncated data');
end;

{ numbers in a TZif file have the high byte first }
function ReadI32BE(const Data: string; var Pos: Integer): Int64;
var
  V: Int64;
begin
  RequireBytes(Data, Pos, 4);
  V := (Int64(Ord(Data[Pos])) shl 24) or (Int64(Ord(Data[Pos + 1])) shl 16) or
    (Int64(Ord(Data[Pos + 2])) shl 8) or Int64(Ord(Data[Pos + 3]));
  Inc(Pos, 4);
  { the sign, as two's complement }
  if V >= 2147483648 then
    Dec(V, 4294967296);
  Result := V;
end;

function ReadI64BE(const Data: string; var Pos: Integer): Int64;
var
  I: Integer;
  V: Int64;
begin
  RequireBytes(Data, Pos, 8);
  V := 0;
  for I := 0 to 7 do
    V := (V shl 8) or Int64(Ord(Data[Pos + I]));
  Inc(Pos, 8);
  Result := V;
end;

function ReadI8(const Data: string; var Pos: Integer): Integer;
begin
  RequireBytes(Data, Pos, 1);
  Result := Ord(Data[Pos]);
  Inc(Pos);
  if Result > 127 then
    Dec(Result, 256);
end;

function ReadU8(const Data: string; var Pos: Integer): Integer;
begin
  RequireBytes(Data, Pos, 1);
  Result := Ord(Data[Pos]);
  Inc(Pos);
end;

{ ---- POSIX TZ string rule (_DayOffset/_CalendarOffset/_TZStr) ---- }

{ the days from 1970 to the last day of the year before }
function PostEpochDaysBeforeYear(Year: Integer): Int64;  { entry point }
var
  Y: Int64;
begin
  Y := Year - 1;
  Result := Y * 365 + FloorDivI64(Y, 4) - FloorDivI64(Y, 100) +
    FloorDivI64(Y, 400) - EPOCH_ORDINAL;
end;

{ _DayOffset.year_to_epoch: a rule with the number of a day }
function DayRuleYearToEpoch(const R: TZoneTransRule; Year: Integer): Int64;
var
  D: Int64;
begin
  D := R.DayNum;
  { "J" days never count 29 February }
  if R.Julian and (D >= 59) and IsLeapYear(Year) then
    Inc(D);
  Result := (PostEpochDaysBeforeYear(Year) + D) * 86400 +
    Int64(R.Hour) * 3600 + Int64(R.Minute) * 60 + R.Second;
end;

{ _CalendarOffset.year_to_epoch: "the third Sunday of March" }
function CalendarRuleYearToEpoch(const R: TZoneTransRule;
  Year: Integer): Int64;
const
  DaysBeforeMonthTbl: array[1..12] of Integer =
    (0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334);
var
  FirstDay, DaysInMonth, MonthDay, OrdinalEpoch: Integer;
begin
  FirstDay := DateWeekday(DateCreate(Year, R.Month, 1));  { Monday=0 }
  DaysInMonth := DateTimeX.DaysInMonth(Year, R.Month);
  { the first such weekday of the month, then go on by weeks }
  MonthDay := (((R.Weekday - (FirstDay + 1)) mod 7) + 7) mod 7 + 1;
  MonthDay := MonthDay + (R.Week - 1) * 7;
  { week 5 means the last one, which can be the fourth }
  if MonthDay > DaysInMonth then
    MonthDay := MonthDay - 7;
  OrdinalEpoch := Integer(PostEpochDaysBeforeYear(Year)) +
    DaysBeforeMonthTbl[R.Month] +
    Ord((R.Month > 2) and IsLeapYear(Year)) + MonthDay;
  Result := Int64(OrdinalEpoch) * 86400 +
    Int64(R.Hour) * 3600 + Int64(R.Minute) * 60 + R.Second;
end;

{ the time of the change in local time, as seconds since 1970 }
function RuleYearToEpoch(const R: TZoneTransRule; Year: Integer): Int64;
begin
  if R.Kind = rkCalendar then
    Result := CalendarRuleYearToEpoch(R, Year)
  else
    Result := DayRuleYearToEpoch(R, Year);
end;

{ the two changes of a year: start and end of summer time }
procedure RuleTransitions(const Rule: TZoneTzRule; Year: Integer;
  out StartTs, EndTs: Int64);
begin
  StartTs := RuleYearToEpoch(Rule.StartRule, Year);
  EndTs := RuleYearToEpoch(Rule.EndRule, Year);
end;

{ what holds at a local time, after the last change in the file }
function RuleInfoForLocal(const Rule: TZoneTzRule; Ts: Int64;
  Year, Fold: Integer): TZoneTtInfo;
var
  StartTs, EndTs: Int64;
  IsDst: Boolean;
begin
  RuleTransitions(Rule, Year, StartTs, EndTs);
  { fold tells which of two equal times is meant when the clock went back; }
  if Fold = Ord(Rule.DstDiffSec >= 0) then
    { so the end moves by the difference, or else the start does }
    EndTs := EndTs - Rule.DstDiffSec
  else
    StartTs := StartTs + Rule.DstDiffSec;
  { in the south summer time goes over the new year }
  if StartTs < EndTs then
    IsDst := (StartTs <= Ts) and (Ts < EndTs)
  else
    IsDst := not ((EndTs <= Ts) and (Ts < StartTs));
  if IsDst then
    Result := Rule.Dst
  else
    Result := Rule.Std;
end;

{ the same for a time in UTC, which also gives the fold }
function RuleInfoForUtc(const Rule: TZoneTzRule; Ts: Int64;
  Year: Integer; out Fold: Integer): TZoneTtInfo;
var
  StartTs, EndTs, AmbigStart, AmbigEnd: Int64;
  IsDst: Boolean;
begin
  RuleTransitions(Rule, Year, StartTs, EndTs);
  { each change happens in the offset that held before it }
  StartTs := StartTs - Rule.Std.UtcOffSec;
  EndTs := EndTs - Rule.Dst.UtcOffSec;
  if StartTs < EndTs then
    IsDst := (StartTs <= Ts) and (Ts < EndTs)
  else
    IsDst := not ((EndTs <= Ts) and (Ts < StartTs));
  { the hour that comes twice follows the change that sets the clock back }
  if Rule.DstDiffSec > 0 then
  begin
    AmbigStart := EndTs;
    AmbigEnd := EndTs + Rule.DstDiffSec;
  end
  else
  begin
    AmbigStart := StartTs;
    AmbigEnd := StartTs - Rule.DstDiffSec;
  end;
  Fold := Ord((AmbigStart <= Ts) and (Ts < AmbigEnd));
  if IsDst then
    Result := Rule.Dst
  else
    Result := Rule.Std;
end;

{ ---- TZ string parsing (_parse_tz_str transliteration, no regex) ---- }

{ all but digits, signs and the characters with a meaning }
function IsAbbrChar(C: AnsiChar): Boolean;
begin
  Result := not (C in ['<', ':', '.', '+', '-']) and not (C in ['0'..'9']);
end;

{ a name, or a name in angle brackets which may have digits and signs }
function TryParseAbbr(const S: string; var P: Integer;
  out Abbr: string): Boolean;
var
  J, Start: Integer;
begin
  Abbr := '';
  Result := False;
  if P > Length(S) then
    Exit;
  if S[P] = '<' then
  begin
    J := P + 1;
    Start := J;
    while (J <= Length(S)) and (S[J] <> '>') do
    begin
      if not (S[J] in ['A'..'Z', 'a'..'z', '0'..'9', '+', '-']) then
        Exit;
      Inc(J);
    end;
    if (J > Length(S)) or (J = Start) then
      Exit;
    Abbr := Copy(S, Start, J - Start);
    P := J + 1;
    Result := True;
  end
  else
  begin
    Start := P;
    while (P <= Length(S)) and IsAbbrChar(S[P]) do
      Inc(P);
    if P = Start then
      Exit;
    Abbr := Copy(S, Start, P - Start);
    Result := True;
  end;
end;

{ Scans a [+-]?hh[:mm[:ss]] token at P (regex-shaped). Returns False and
  leaves P unchanged when no token is present. Raises EZoneInfoError
  with the _parse_tz_delta hours message when hh > 24 (callers in
  _parse_tz_str wrap that, exactly as CPython does). }
function TryParseOffsetToken(const S: string; var P: Integer;
  out TotalSec: Integer): Boolean;
var
  StartPos, H, M, Sec, Digits, V: Integer;
  SignCh: AnsiChar;
begin
  TotalSec := 0;
  Result := False;
  StartPos := P;
  if (P > Length(S)) or not (S[P] in ['0'..'9', '+', '-']) then
    Exit;
  SignCh := #0;
  { without a sign the zone lies west of Greenwich }
  if S[P] in ['+', '-'] then
  begin
    SignCh := S[P];
    Inc(P);
  end;
  H := 0;
  Digits := 0;
  while (P <= Length(S)) and (S[P] in ['0'..'9']) and (Digits < 3) do
  begin
    H := H * 10 + Ord(S[P]) - Ord('0');
    Inc(P);
    Inc(Digits);
  end;
  if Digits = 0 then
  begin
    P := StartPos;
    Exit;
  end;
  { minutes and seconds only when both digits are there }
  M := 0;
  Sec := 0;
  if (P + 2 <= Length(S)) and (S[P] = ':') and
    (S[P + 1] in ['0'..'9']) and (S[P + 2] in ['0'..'9']) then
  begin
    M := (Ord(S[P + 1]) - Ord('0')) * 10 + (Ord(S[P + 2]) - Ord('0'));
    Inc(P, 3);
    if (P + 2 <= Length(S)) and (S[P] = ':') and
      (S[P + 1] in ['0'..'9']) and (S[P + 2] in ['0'..'9']) then
    begin
      Sec := (Ord(S[P + 1]) - Ord('0')) * 10 + (Ord(S[P + 2]) - Ord('0'));
      Inc(P, 3);
    end;
  end;
  { the caller changes this text into the message that it needs }
  if H > 24 then
    raise EZoneInfoError.Create('OFFSET_HOURS_SENTINEL');
  V := H * 3600 + M * 60 + Sec;
  { POSIX counts west as positive, Python east }
  if SignCh <> '-' then
    V := -V;
  TotalSec := V;
  Result := True;
end;

{ all characters from StartPos to EndPos must be digits }
function TryParseUint(const S: string; StartPos, EndPos: Integer;
  out Value: Integer): Boolean;
var
  I: Integer;
begin
  Value := 0;
  Result := False;
  if StartPos > EndPos then
    Exit;
  for I := StartPos to EndPos do
  begin
    if not (S[I] in ['0'..'9']) then
      Exit;
    Value := Value * 10 + Ord(S[I]) - Ord('0');
  end;
  Result := True;
end;

{ the time of a change; up to 167 hours, so it can be on another day }
procedure ParseTransitionTime(const S: string;
  out H, M, Sec: Integer);  { entry point }
var
  P: Integer;
  SignNeg: Boolean;
  HH, MM, SS, Digits: Integer;
begin
  H := 0; M := 0; Sec := 0;
  P := 1;
  SignNeg := False;
  if (P <= Length(S)) and (S[P] in ['+', '-']) then
  begin
    SignNeg := S[P] = '-';
    Inc(P);
  end;
  HH := 0;
  Digits := 0;
  while (P <= Length(S)) and (S[P] in ['0'..'9']) and (Digits < 3) do
  begin
    HH := HH * 10 + Ord(S[P]) - Ord('0');
    Inc(P);
    Inc(Digits);
  end;
  if Digits = 0 then
    raise EZoneInfoError.Create('Invalid time: ' + S);
  MM := 0;
  SS := 0;
  if P <= Length(S) then
  begin
    if (S[P] <> ':') or (P + 2 > Length(S)) or
      not (S[P + 1] in ['0'..'9']) or not (S[P + 2] in ['0'..'9']) then
      raise EZoneInfoError.Create('Invalid time: ' + S);
    MM := (Ord(S[P + 1]) - Ord('0')) * 10 + (Ord(S[P + 2]) - Ord('0'));
    Inc(P, 3);
    if P <= Length(S) then
    begin
      if (S[P] <> ':') or (P + 2 > Length(S)) or
        not (S[P + 1] in ['0'..'9']) or not (S[P + 2] in ['0'..'9']) then
        raise EZoneInfoError.Create('Invalid time: ' + S);
      SS := (Ord(S[P + 1]) - Ord('0')) * 10 + (Ord(S[P + 2]) - Ord('0'));
      Inc(P, 3);
    end;
  end;
  { nothing may follow }
  if P <= Length(S) then
    raise EZoneInfoError.Create('Invalid time: ' + S);
  if HH > 167 then
    raise EZoneInfoError.Create(
      Format('Hour must be in [0, 167]: %s', [S]));
  if SignNeg then
  begin
    H := -HH; M := -MM; Sec := -SS;
  end
  else
  begin
    H := HH; M := MM; Sec := SS;
  end;
end;

{ the day of a change and its time, "M3.2.0/2" or "J60" }
procedure ParseDstStartEnd(const DstStr: string;
  out Rule: TZoneTransRule);  { entry point }
var
  Slash, P, V1, V2, V3, Count: Integer;
  Julian: Boolean;
  DatePart, TimePart: string;
begin
  { the time is 2 o'clock unless the text has one }
  Rule.Kind := rkDay;
  Rule.DayNum := 0;
  Rule.Julian := False;
  Rule.Month := 0;
  Rule.Week := 0;
  Rule.Weekday := 0;
  Rule.Hour := 2;
  Rule.Minute := 0;
  Rule.Second := 0;
  Slash := Pos('/', DstStr);
  if Slash > 0 then
  begin
    DatePart := Copy(DstStr, 1, Slash - 1);
    TimePart := Copy(DstStr, Slash + 1, Length(DstStr));
  end
  else
  begin
    DatePart := DstStr;
    TimePart := '';
  end;
  if (Length(DatePart) >= 1) and (DatePart[1] = 'M') then
  begin
    { M-rule digits.dot.digit.dot.digit fullmatch (dots any-char) }
    P := 2;
    V1 := 0;
    Count := 0;
    while (P <= Length(DatePart)) and (DatePart[P] in ['0'..'9']) and (Count < 2) do
    begin
      V1 := V1 * 10 + Ord(DatePart[P]) - Ord('0');
      Inc(P);
      Inc(Count);
    end;
    { exactly the pattern: week and weekday have one digit each }
    if (Count = 0) or (P + 3 <> Length(DatePart)) or
      not (DatePart[P + 1] in ['0'..'9']) or
      not (DatePart[P + 3] in ['0'..'9']) then
      raise EZoneInfoError.Create(
        'Invalid dst start/end date: ' + DstStr);
    V2 := Ord(DatePart[P + 1]) - Ord('0');
    V3 := Ord(DatePart[P + 3]) - Ord('0');
    if not (1 <= V1) or not (V1 <= 12) then
      raise EZoneInfoError.Create('m must be in [1, 12]');
    if not (1 <= V2) or not (V2 <= 5) then
      raise EZoneInfoError.Create('w must be in [1, 5]');
    if not (0 <= V3) or not (V3 <= 6) then
      raise EZoneInfoError.Create('d must be in [0, 6]');
    Rule.Kind := rkCalendar;
    Rule.Month := V1;
    Rule.Week := V2;
    Rule.Weekday := V3;
  end
  { a day of the year: from 1 with a J, else from 0 }
  else
  begin
    Julian := (Length(DatePart) >= 1) and (DatePart[1] = 'J');
    if not TryParseUint(DatePart,
      Ord(Julian) + 1, Length(DatePart), V1) then
      raise EZoneInfoError.Create(
        'Invalid dst start/end date: ' + DstStr);
    if Julian then
    begin
      if not (1 <= V1) or not (V1 <= 365) then
        raise EZoneInfoError.Create(
          Format('d must be in [1, 365], not: %d', [V1]));
    end
    else
    begin
      if not (0 <= V1) or not (V1 <= 365) then
        raise EZoneInfoError.Create(
          Format('d must be in [0, 365], not: %d', [V1]));
    end;
    Rule.Kind := rkDay;
    Rule.Julian := Julian;
    Rule.DayNum := V1;
  end;
  if Slash > 0 then
    ParseTransitionTime(TimePart, Rule.Hour, Rule.Minute, Rule.Second);
end;

type
  TTzStrParseResult = record
    IsRule: Boolean;
    StaticInfo: TZoneTtInfo;
    Rule: TZoneTzRule;
  end;

{ a whole TZ string: names, offsets and the rules of the changes }
function ParseTzStr(const TzStr: string): TTzStrParseResult;  { entry point }
var
  Comma, P: Integer;
  OffsetPart, RestPart, StdAbbr, DstAbbr: string;
  StdOff, DstOff: Integer;
  HasStdOff, HasDstOff: Boolean;
  StartStrs, StartStr, EndStr: string;
  Comma2: Integer;
begin
  Result.IsRule := False;
  Result.StaticInfo.UtcOffSec := 0;
  Result.StaticInfo.DstOffSec := 0;
  Result.StaticInfo.IsDst := False;
  Result.StaticInfo.Abbrev := '';
  { before the comma the names, behind it the rules }
  Comma := Pos(',', TzStr);
  if Comma > 0 then
  begin
    OffsetPart := Copy(TzStr, 1, Comma - 1);
    RestPart := Copy(TzStr, Comma + 1, Length(TzStr));
  end
  else
  begin
    OffsetPart := TzStr;
    RestPart := '';
  end;
  P := 1;
  if not TryParseAbbr(OffsetPart, P, StdAbbr) then
    raise EZoneInfoError.Create(TzStr + ' is not a valid TZ string');
  StdOff := 0;
  HasStdOff := False;
  DstAbbr := '';
  DstOff := 0;
  HasDstOff := False;
  if (P <= Length(OffsetPart)) and
    (OffsetPart[P] in ['0'..'9', '+', '-']) then
  begin
    { the message must name the whole string }
    try
      HasStdOff := TryParseOffsetToken(OffsetPart, P, StdOff);
    except
      on E: EZoneInfoError do
      begin
        if E.Message = 'OFFSET_HOURS_SENTINEL' then
          raise EZoneInfoError.Create('Invalid STD offset in ' + TzStr)
        else
          raise;
      end;
    end;
    { a second name is that of summer time }
    if HasStdOff and (P <= Length(OffsetPart)) then
    begin
      if TryParseAbbr(OffsetPart, P, DstAbbr) then
      begin
        if (P <= Length(OffsetPart)) and
          (OffsetPart[P] in ['0'..'9', '+', '-']) then
        begin
          try
            HasDstOff := TryParseOffsetToken(OffsetPart, P, DstOff);
          except
            on E: EZoneInfoError do
            begin
              if E.Message = 'OFFSET_HOURS_SENTINEL' then
                raise EZoneInfoError.Create(
                  'Invalid DST offset in ' + TzStr)
              else
                raise;
            end;
          end;
        end;
      end;
    end;
  end;
  { something is left that fits nowhere }
  if P <= Length(OffsetPart) then
    raise EZoneInfoError.Create(TzStr + ' is not a valid TZ string');
  if DstAbbr <> '' then
  begin
    { one hour more than the standard time by default }
    if not HasDstOff then
      DstOff := StdOff + 3600;
    { summer time without rules is an error here }
    if RestPart = '' then
      raise EZoneInfoError.Create('Missing transition rules: ' + TzStr);
    Comma2 := Pos(',', RestPart);
    if Comma2 > 0 then
    begin
      StartStr := Copy(RestPart, 1, Comma2 - 1);
      EndStr := Copy(RestPart, Comma2 + 1, Length(RestPart));
    end
    else
    begin
      StartStr := RestPart;
      EndStr := '';
    end;
    { an error in a rule is reported for the whole string }
    try
      ParseDstStartEnd(StartStr, Result.Rule.StartRule);
      ParseDstStartEnd(EndStr, Result.Rule.EndRule);
    except
      on E: EZoneInfoError do
        raise EZoneInfoError.Create('Invalid TZ string: ' + TzStr);
    end;
    Result.IsRule := True;
    Result.Rule.Std.UtcOffSec := StdOff;
    Result.Rule.Std.DstOffSec := 0;
    Result.Rule.Std.IsDst := False;
    Result.Rule.Std.Abbrev := StdAbbr;
    Result.Rule.Dst.UtcOffSec := DstOff;
    Result.Rule.Dst.DstOffSec := DstOff - StdOff;
    Result.Rule.Dst.IsDst := True;
    Result.Rule.Dst.Abbrev := DstAbbr;
    Result.Rule.DstDiffSec := DstOff - StdOff;
  end
  { rules without summer time make no sense }
  else if RestPart <> '' then
    raise EZoneInfoError.Create(
      'Transition rule present without DST: ' + TzStr)
  else
  begin
    Result.StaticInfo.UtcOffSec := StdOff;
    Result.StaticInfo.DstOffSec := 0;
    Result.StaticInfo.IsDst := False;
    Result.StaticInfo.Abbrev := StdAbbr;
  end;
end;

{ ---- TZif loading (_common.load_data transliteration) ---- }

type
  TTzifHeader = record
    Version: Integer;
    IsUtCnt, IsStdCnt, LeapCnt, TimeCnt, TypeCnt, CharCnt: Int64;
  end;

{ the header before each block of data }
function ReadTzifHeader(const Data: string; var Pos: Integer): TTzifHeader;
var
  VByte: Integer;
begin
  if (Pos < 1) or (Pos + 3 > Length(Data)) or
    (Copy(Data, Pos, 4) <> 'TZif') then
    raise EZoneInfoError.Create('Invalid TZif file: magic not found');
  Inc(Pos, 4);
  RequireBytes(Data, Pos, 1);
  VByte := Ord(Data[Pos]);
  Inc(Pos);
  if VByte = 0 then
    Result.Version := 1
  else if VByte in [Ord('0')..Ord('9')] then
    Result.Version := VByte - Ord('0')
  else
    Result.Version := VByte;
  { 15 bytes that are not used }
  Inc(Pos, 15);
  Result.IsUtCnt := ReadI32BE(Data, Pos);
  Result.IsStdCnt := ReadI32BE(Data, Pos);
  Result.LeapCnt := ReadI32BE(Data, Pos);
  Result.TimeCnt := ReadI32BE(Data, Pos);
  Result.TypeCnt := ReadI32BE(Data, Pos);
  Result.CharCnt := ReadI32BE(Data, Pos);
  { no count can be negative }
  if (Result.IsUtCnt < 0) or (Result.IsStdCnt < 0) or
    (Result.LeapCnt < 0) or (Result.TimeCnt < 0) or
    (Result.TypeCnt < 0) or (Result.CharCnt < 0) then
    raise EZoneInfoError.Create('Invalid TZif file: negative count');
end;

{ Pool abbreviation lookup: 0-based index of first NUL at or after
  Idx0; raises when unterminated. }
function AbbrevEnd(const Pool: string; Idx0: Integer): Integer;
begin
  Result := Idx0;
  while (Result < Length(Pool)) and (Pool[Result + 1] <> #0) do
    Inc(Result);
  if Result >= Length(Pool) then
    raise EZoneInfoError.Create(
      'Invalid TZif file: unterminated abbreviation');
end;

{ the same offset, difference and name }
function TtiEqual(const A, B: TZoneTtInfo): Boolean;
begin
  Result := (A.UtcOffSec = B.UtcOffSec) and (A.DstOffSec = B.DstOffSec) and
    (A.Abbrev = B.Abbrev);
end;

{ _common.load_data and the constructor of ZoneInfo }
function ZoneInfoParseTzif(const Data: string;
  const Key: string): TZoneInfo;  { entry point }
var
  Pos: Integer;
  Header: TTzifHeader;
  TimeSize, I, J, TC, TyC, ChC: Integer;
  TransUtc: TInt64Array;
  TransIdx: array of Integer;
  UtcOffs: array of Integer;
  IsDsts: array of Boolean;
  AbbrInds: array of Integer;
  AbbrChars: string;
  TtList: array of TZoneTtInfo;
  DstOffs: array of Integer;
  TzStr: string;
  TzParsed: TTzStrParseResult;
  Skip: Int64;
  DstCnt, DstFound, Idx, CompIdx, DstOff: Integer;
  CompletedWithoutBreak: Boolean;
  Off0, Off1: Integer;
begin
  Pos := 1;
  Header := ReadTzifHeader(Data, Pos);
  { version 1 has times of 4 bytes only }
  if Header.Version = 1 then
    TimeSize := 4
  else
  begin
    { otherwise a second block follows with 8 bytes; skip the first one }
    TimeSize := 8;
    Skip := Header.TimeCnt * 5 + Header.TypeCnt * 6 + Header.CharCnt +
      Header.LeapCnt * 8 + Header.IsStdCnt + Header.IsUtCnt;
    Inc(Pos, Integer(Skip));
    RequireBytes(Data, Pos, 0);
    Header := ReadTzifHeader(Data, Pos);
  end;
  TC := Integer(Header.TimeCnt);
  TyC := Integer(Header.TypeCnt);
  ChC := Integer(Header.CharCnt);
  SetLength(TransUtc, TC);
  SetLength(TransIdx, TC);
  { the times of the changes, then the type of each one }
  for I := 0 to TC - 1 do
  begin
    if TimeSize = 4 then
      TransUtc[I] := ReadI32BE(Data, Pos)
    else
      TransUtc[I] := ReadI64BE(Data, Pos);
  end;
  for I := 0 to TC - 1 do
    TransIdx[I] := ReadU8(Data, Pos);
  SetLength(UtcOffs, TyC);
  SetLength(IsDsts, TyC);
  SetLength(AbbrInds, TyC);
  { the types: offset, summer time or not, place of the name }
  for I := 0 to TyC - 1 do
  begin
    UtcOffs[I] := Integer(ReadI32BE(Data, Pos));
    IsDsts[I] := ReadI8(Data, Pos) <> 0;
    AbbrInds[I] := ReadI8(Data, Pos);
  end;
  RequireBytes(Data, Pos, ChC);
  AbbrChars := Copy(Data, Pos, ChC);
  Inc(Pos, ChC);
  { the names lie in one text, with a zero byte behind each }
  SetLength(TtList, TyC);
  for I := 0 to TyC - 1 do
  begin
    J := AbbrInds[I];
    if (J < 0) or (J >= ChC) then
      raise EZoneInfoError.Create(
        'Invalid TZif file: abbreviation index out of range');
    TtList[I].Abbrev := Copy(AbbrChars, J + 1, AbbrevEnd(AbbrChars, J) - J);
    TtList[I].UtcOffSec := UtcOffs[I];
    TtList[I].IsDst := IsDsts[I];
    TtList[I].DstOffSec := 0;
  end;
  TzStr := '';
  { behind the second block stands a TZ string for later years }
  if Header.Version >= 2 then
  begin
    { skip what this unit doesn't need: leap seconds and two lists }
    Skip := Header.IsUtCnt + Header.IsStdCnt + Header.LeapCnt * 12;
    Inc(Pos, Integer(Skip));
    RequireBytes(Data, Pos, 1);
    if Data[Pos] <> #10 then
      raise EZoneInfoError.Create(
        'Invalid TZif file: missing footer newline');
    Inc(Pos);
    J := Pos;
    while (J <= Length(Data)) and (Data[J] <> #10) do
      Inc(J);
    TzStr := Copy(Data, Pos, J - Pos);
  end;

  { _utcoff_to_dstoff }
  { how much summer time adds is not in the file: take it from the }
  SetLength(DstOffs, TyC);
  { standard time before or after }
  for I := 0 to TyC - 1 do
    DstOffs[I] := 0;
  DstCnt := 0;
  for I := 0 to TyC - 1 do
    if IsDsts[I] then
      Inc(DstCnt);
  DstFound := 0;
  CompletedWithoutBreak := True;
  { look at each change to a summer time not yet known }
  for I := 1 to TC - 1 do
  begin
    { all are known }
    if DstCnt = DstFound then
    begin
      CompletedWithoutBreak := False;
      Break;
    end;
    Idx := TransIdx[I];
    if Idx >= TyC then
      raise EZoneInfoError.Create(
        'Invalid TZif file: transition type index out of range');
    if not IsDsts[Idx] then
      Continue;
    if DstOffs[Idx] <> 0 then
      Continue;
    DstOff := 0;
    CompIdx := TransIdx[I - 1];
    { the time before was standard time: that gives the difference }
    if not IsDsts[CompIdx] then
      DstOff := UtcOffs[Idx] - UtcOffs[CompIdx];
    { no difference: try the one that comes after }
    if (DstOff = 0) and (Idx < TyC - 1) then
    begin
      CompIdx := TransIdx[I + 1];
      if CompIdx >= TyC then
        raise EZoneInfoError.Create(
          'Invalid TZif file: transition type index out of range');
      if IsDsts[CompIdx] then
        Continue;
      DstOff := UtcOffs[Idx] - UtcOffs[CompIdx];
    end;
    if DstOff <> 0 then
    begin
      Inc(DstFound);
      DstOffs[Idx] := DstOff;
    end;
  end;
  { what is still unknown is taken as one hour }
  if CompletedWithoutBreak then
  begin
    for I := 0 to TyC - 1 do
      if (DstOffs[I] = 0) and IsDsts[I] then
        DstOffs[I] := 3600;
  end;
  for I := 0 to TyC - 1 do
    TtList[I].DstOffSec := DstOffs[I];

  { the times of the changes and what holds after each }
  Result.Key := Key;
  Result.Source := zsFile;
  Result.TransUtc := TransUtc;
  SetLength(Result.TransTti, TC);
  for I := 0 to TC - 1 do
  begin
    if TransIdx[I] >= TyC then
      raise EZoneInfoError.Create(
        'Invalid TZif file: transition type index out of range');
    Result.TransTti[I] := TtList[TransIdx[I]];
  end;

  { _ts_to_local }
  { the times of the changes on the local clock, once for each fold: one }
  SetLength(Result.TransLocal[0], TC);
  { with the larger and one with the smaller of the offsets around it }
  SetLength(Result.TransLocal[1], TC);
  if TC > 0 then
  begin
    if TyC > 1 then
    begin
      { before the first change the first type holds }
      Off0 := UtcOffs[0];
      Off1 := UtcOffs[TransIdx[0]];
      if Off1 > Off0 then
      begin
        J := Off0; Off0 := Off1; Off1 := J;
      end;
    end
    else
    begin
      Off0 := UtcOffs[0];
      Off1 := Off0;
    end;
    Result.TransLocal[0][0] := TransUtc[0] + Off0;
    Result.TransLocal[1][0] := TransUtc[0] + Off1;
    for I := 1 to TC - 1 do
    begin
      Off0 := UtcOffs[TransIdx[I - 1]];
      Off1 := UtcOffs[TransIdx[I]];
      if Off1 > Off0 then
      begin
        J := Off0; Off0 := Off1; Off1 := J;
      end;
      Result.TransLocal[0][I] := TransUtc[I] + Off0;
      Result.TransLocal[1][I] := TransUtc[I] + Off1;
    end;
  end;

  { _tti_before: first non-DST type, else first transition ttinfo }
  Result.HasTtiBefore := False;
  for I := 0 to TyC - 1 do
    if not IsDsts[I] then
    begin
      Result.TtiBefore := TtList[I];
      Result.HasTtiBefore := True;
      Break;
    end;
  if not Result.HasTtiBefore then
  begin
    if TC > 0 then
    begin
      Result.TtiBefore := Result.TransTti[0];
      Result.HasTtiBefore := True;
    end;
  end;

  { what holds after the last change: rules, or one offset for ever }
  { _tz_after }
  Result.TzAfterIsRule := False;
  if TzStr <> '' then
  begin
    TzParsed := ParseTzStr(TzStr);
    if TzParsed.IsRule then
    begin
      Result.TzAfterIsRule := True;
      Result.Rule := TzParsed.Rule;
    end
    else
      Result.TzAfter := TzParsed.StaticInfo;
  end
  { no string: the last state goes on }
  else
  begin
    if (TC = 0) and (TyC = 0) then
      raise EZoneInfoError.Create('No time zone information found.');
    if TC > 0 then
      Result.TzAfter := Result.TransTti[TC - 1]
    else
      Result.TzAfter := TtList[TyC - 1];
  end;

  { _fixed_offset }
  { a zone that never changes can answer without a date }
  if (TyC > 1) or Result.TzAfterIsRule then
    Result.FixedOffset := False
  else if TyC = 0 then
    Result.FixedOffset := True
  else
    Result.FixedOffset := TtiEqual(TtList[0], Result.TzAfter);
end;

{ ---- timestamps / lookup ---- }

{ the local time as if it were UTC, in seconds since 1970 }
function ZoneInfoWallSeconds(const Dt: TDateTimeRec): Int64;
begin
  Result := (Int64(DateOrdinal(Dt.Date)) - EPOCH_ORDINAL) * 86400 +
    Int64(Dt.Time.Hour) * 3600 + Int64(Dt.Time.Minute) * 60 +
    Dt.Time.Second;
end;

{ the reverse, for years 1 to 9999 }
function ZoneInfoDateTimeFromWallSeconds(WallTs: Int64;
  Microsecond: Integer): TDateTimeRec;
var
  Days, Rem, Ordinal: Int64;
begin
  Days := FloorDivI64(WallTs, 86400);
  Rem := WallTs - Days * 86400;
  Ordinal := Days + EPOCH_ORDINAL;
  if (Ordinal < 1) or (Ordinal > 3652059) then
    raise EZoneInfoError.Create('timestamp out of range');
  Result.Date := DateFromOrdinal(Integer(Ordinal));
  Result.Time.Hour := Integer(Rem div 3600);
  Result.Time.Minute := Integer((Rem div 60) mod 60);
  Result.Time.Second := Integer(Rem mod 60);
  Result.Time.Microsecond := Microsecond;
  Result.HasTz := False;
  Result.OffsetSeconds := 0;
  Result.OffsetMicroseconds := 0;
end;

{ _find_trans: before, within or after the changes in the file }
function FindTrans(const Z: TZoneInfo; Ts: Int64;
  Year, Fold: Integer): TZoneTtInfo;
var
  Lt: TInt64Array;
  NumTrans, Idx: Integer;
begin
  Lt := Z.TransLocal[Fold];
  NumTrans := Length(Lt);
  if (NumTrans > 0) and (Ts < Lt[0]) then
    Result := Z.TtiBefore
  else if (NumTrans = 0) or (Ts > Lt[NumTrans - 1]) then
  begin
    if Z.TzAfterIsRule then
      Result := RuleInfoForLocal(Z.Rule, Ts, Year, Fold)
    else
      Result := Z.TzAfter;
  end
  else
  begin
    { the last change that is not later }
    Idx := BisectRightI64(Lt, Ts) - 1;
    Result := Z.TransTti[Idx];
  end;
end;

{ utcoffset, dst and tzname of a local time, all in one }
function ZoneInfoInfoForLocal(const Z: TZoneInfo;
  const Local: TDateTimeRec; Fold: Integer): TZoneTtInfo;
begin
  Result := FindTrans(Z, ZoneInfoWallSeconds(Local), Local.Date.Year, Fold);
end;

{ the same without a date; False when that depends on the date }
function ZoneInfoFixedInfo(const Z: TZoneInfo;
  out Info: TZoneTtInfo): Boolean;
begin
  Result := Z.FixedOffset;
  if Result then
    Info := Z.TzAfter
  else
  begin
    Info.UtcOffSec := 0;
    Info.DstOffSec := 0;
    Info.IsDst := False;
    Info.Abbrev := '';
  end;
end;

{ fromutc }
function ZoneInfoUtcToLocal(const Z: TZoneInfo;
  UtcTs: Int64): TZoneLocalResult;
var
  NumTrans, Idx, Fold: Integer;
  Info, PrevInfo: TZoneTtInfo;
  UtcDt: TDateTimeRec;
  LocalWall: Int64;
begin
  NumTrans := Length(Z.TransUtc);
  Fold := 0;
  { before the first change }
  if (NumTrans >= 1) and (UtcTs < Z.TransUtc[0]) then
  begin
    Info := Z.TtiBefore;
    Fold := 0;
  end
  { after the last one, where the rules hold }
  else if ((NumTrans = 0) or (UtcTs > Z.TransUtc[NumTrans - 1])) and
    Z.TzAfterIsRule then
  begin
    UtcDt := ZoneInfoDateTimeFromWallSeconds(UtcTs, 0);
    Info := RuleInfoForUtc(Z.Rule, UtcTs, UtcDt.Date.Year, Fold);
  end
  else if NumTrans = 0 then
  begin
    Info := Z.TzAfter;
    Fold := 0;
  end
  else
  begin
    { the last change and what held before it }
    Idx := BisectRightI64(Z.TransUtc, UtcTs);
    if (NumTrans > 1) and (UtcTs >= Z.TransUtc[1]) then
    begin
      PrevInfo := Z.TransTti[Idx - 2];
      Info := Z.TransTti[Idx - 1];
    end
    else if UtcTs > Z.TransUtc[NumTrans - 1] then
    begin
      PrevInfo := Z.TransTti[NumTrans - 1];
      Info := Z.TzAfter;
    end
    else
    begin
      PrevInfo := Z.TtiBefore;
      Info := Z.TransTti[0];
    end;
    { fold: less time has passed since the change than the clock was set back
      }
    Fold := Ord(Int64(PrevInfo.UtcOffSec) - Info.UtcOffSec >
      UtcTs - Z.TransUtc[Idx - 1]);
  end;
  LocalWall := UtcTs + Info.UtcOffSec;
  Result.Local := ZoneInfoDateTimeFromWallSeconds(LocalWall, 0);
  Result.Local.HasTz := True;
  Result.Local.OffsetSeconds := Info.UtcOffSec;
  Result.Local.OffsetMicroseconds := 0;
  Result.Info := Info;
  Result.Fold := Fold;
end;

{ the reverse: take away the offset of the local time }
function ZoneInfoLocalToUtc(const Z: TZoneInfo;
  const Local: TDateTimeRec; Fold: Integer): TZoneUtcResult;
begin
  Result.Info := ZoneInfoInfoForLocal(Z, Local, Fold);
  Result.UtcTs := ZoneInfoWallSeconds(Local) - Result.Info.UtcOffSec;
end;

{ ---- backend: TZPATH + host files ---- }

var
  { TZPATH, once it is known }
  FTzPath: TStringArray;
  FHasTzPath: Boolean;

{ posixpath.normpath: without "." and "..", and with single slashes }
function PosixNormPath(const P: string): string;
var
  I, Start, PartLen, StackLen: Integer;
  Parts: TStringArray;
  Part, Res: string;
  Absolute: Boolean;
begin
  if P = '' then
    Exit('.');
  Absolute := P[1] = '/';
  Parts := nil;
  I := 1;
  while I <= Length(P) do
  begin
    Start := I;
    while (I <= Length(P)) and (P[I] <> '/') do
      Inc(I);
    PartLen := I - Start;
    if PartLen > 0 then
    begin
      Part := Copy(P, Start, PartLen);
      if Part = '.' then
        { skip }
      else if Part = '..' then
      begin
        { one part back, but not above the root }
        if (Length(Parts) > 0) and (Parts[High(Parts)] <> '..') then
          SetLength(Parts, Length(Parts) - 1)
        else if not Absolute then
        begin
          SetLength(Parts, Length(Parts) + 1);
          Parts[High(Parts)] := '..';
        end;
      end
      else
      begin
        SetLength(Parts, Length(Parts) + 1);
        Parts[High(Parts)] := Part;
      end;
    end;
    Inc(I);
  end;
  StackLen := Length(Parts);
  Res := '';
  if Absolute then
    Res := '/';
  { put the parts together again }
  for I := 0 to StackLen - 1 do
  begin
    if I > 0 then
      Res := Res + '/';
    Res := Res + Parts[I];
  end;
  if Res = '' then
    Res := '.';
  Result := Res;
end;

{ a key must not lead out of the folder of the zones }
procedure ValidateTzKey(const Path: string);  { entry point }
var
  Norm, Resolved: string;
begin
  if (Length(Path) > 0) and (Path[1] = '/') then
    raise EZoneInfoError.CreateFmt(
      'ZoneInfo keys may not be absolute paths, got: %s', [Path]);
  Norm := PosixNormPath(Path);
  { a path that is not normal would have changed its length }
  if Length(Norm) <> Length(Path) then
    raise EZoneInfoError.CreateFmt(
      'ZoneInfo keys must be normalized relative paths, got: %s', [Path]);
  { "_" stands for the folder: the path must still begin with it }
  Resolved := PosixNormPath('_/' + Norm);
  if Copy(Resolved, 1, 2) <> '_/' then
    raise EZoneInfoError.CreateFmt(
      'ZoneInfo keys must refer to subdirectories of TZPATH, got: %s',
      [Path]);
end;

{ split(Sep), which keeps empty parts }
function SplitChar(const S: string; Sep: AnsiChar): TStringArray;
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

{ Distinguishes unset from set-but-empty (CPython: PYTHONTZPATH unset
  uses the compiled-in default; set-but-empty yields no search paths). }
{$IFDEF UNIX}
function c_getenv(Name: PAnsiChar): PAnsiChar;
  cdecl; external 'c' name 'getenv';
{$ENDIF}

function TryGetEnv(const Name: string; out Value: string): Boolean;
{$IFDEF UNIX}
var
  Pv: PAnsiChar;
begin
  Pv := c_getenv(PAnsiChar(AnsiString(Name)));
  Result := Pv <> nil;
  if Result then
    Value := string(Pv)
  else
    Value := '';
end;
{$ELSE}
begin
  Value := GetEnvironmentVariable(Name);
  Result := Value <> '';
end;
{$ENDIF}

{ os.path.isabs: posixpath on UNIX; ntpath (3.12) on Windows, where a
  path is absolute when it starts with a separator or has ':\' at
  index 1 (after '/' -> '\'). }
function TzPathIsAbs(const P: string): Boolean;
{$IFDEF WINDOWS}
var
  S: string;
{$ENDIF}
begin
{$IFDEF WINDOWS}
  S := StringReplace(Copy(P, 1, 3), '/', '\', [rfReplaceAll]);
  Result := ((Length(S) > 0) and (S[1] = '\')) or (Copy(S, 2, 2) = ':\');
{$ELSE}
  Result := (Length(P) > 0) and (P[1] = '/');
{$ENDIF}
end;

{ _get_invalid_paths_message; '' if all paths are absolute }
function InvalidPathsMessage(const Paths: array of string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Paths) do
    if not TzPathIsAbs(Paths[I]) then
      Result := Result + #10'    ' + Paths[I];
  if Result <> '' then
    Result := 'Paths should be absolute but found the following relative ' +
      'paths:' + Result;
end;

{ the variable, or without it the usual folders }
function DefaultTzPath: TStringArray;
var
  EnvVal, Msg: string;
  Raw, Filtered: TStringArray;
  I: Integer;
begin
  Result := nil;
  if TryGetEnv('PYTHONTZPATH', EnvVal) then
  begin
    if EnvVal = '' then
      { set but empty: no folder at all }
      Exit(nil);
    { os.pathsep: a semicolon on Windows, where the colon follows the drive }
    Raw := SplitChar(EnvVal, PathSeparator);
    Filtered := nil;
    { relative paths are left out }
    for I := 0 to High(Raw) do
      if TzPathIsAbs(Raw[I]) then
      begin
        SetLength(Filtered, Length(Filtered) + 1);
        Filtered[High(Filtered)] := Raw[I];
      end;
    Msg := InvalidPathsMessage(Raw);
    if Msg <> '' then
      Warnings.Warn('Invalid paths specified in PYTHONTZPATH environment ' +
        'variable. ' + Msg, EInvalidTZPathWarning);
    Exit(Filtered);
  end;
  SetLength(Result, 4);
  Result[0] := '/usr/share/zoneinfo';
  Result[1] := '/usr/lib/zoneinfo';
  Result[2] := '/usr/share/lib/zoneinfo';
  Result[3] := '/etc/zoneinfo';
end;

{ reset_tzpath: all paths must be absolute }
procedure ZoneInfoResetTzPath(const Paths: array of string);
var
  I: Integer;
  Msg: string;
begin
  Msg := InvalidPathsMessage(Paths);
  if Msg <> '' then
    raise EZoneInfoError.Create(Msg);
  FTzPath := nil;
  SetLength(FTzPath, Length(Paths));
  for I := 0 to High(Paths) do
    FTzPath[I] := Paths[I];
  FHasTzPath := True;
end;

procedure ZoneInfoResetTzPath;
begin
  FTzPath := DefaultTzPath;
  FHasTzPath := True;
end;

{ zoneinfo.TZPATH }
function ZoneInfoGetTzPath: TStringArray;
begin
  if not FHasTzPath then
    ZoneInfoResetTzPath;
  Result := Copy(FTzPath);
end;

{ the bytes of a file }
function ReadWholeFile(const Path: string): string;
var
  Stream: TFileStream;
  Size: Int64;
begin
  Stream := TFileStream.Create(Path, fmOpenRead);
  try
    Size := Stream.Size;
    SetLength(Result, Size);
    if Size > 0 then
      Stream.Read(Result[1], Size);
  finally
    Stream.Free;
  end;
end;

{ ZoneInfo.from_file }
function ZoneInfoFromFile(const Path, Key: string): TZoneInfo;
begin
  Result := ZoneInfoParseTzif(ReadWholeFile(Path), Key);
end;

{ the path of a key within a folder of the search path }
function JoinTzPath(const Dir, Key: string): string;
begin
  if (Length(Dir) > 0) and (Dir[Length(Dir)] = '/') then
    Result := Dir + Key
  else
    Result := Dir + '/' + Key;
end;

{ ZoneInfo(key) cache. CPython keeps a weak cache (an instance stays
  cached while anything references it) plus a strong LRU of 8. A
  TZoneInfo record is copied by value, so "still referenced" cannot be
  observed; every loaded key stays cached until ZoneInfoClearCache or
  ZoneInfoClearCacheKeys, as it would in CPython for a program that
  keeps its zones alive. }
var
  GCacheKeys: TStringArray;
  GCacheZones: array of TZoneInfo;

{ the place of a key in the cache, or -1 }
function CacheIndex(const Key: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(GCacheKeys) do
    if GCacheKeys[I] = Key then
      Exit(I);
  Result := -1;
end;

{ ZoneInfo.no_cache(key) / _new_instance: always reads the file and
  leaves the cache alone. }
function ZoneInfoNoCache(const Key: string): TZoneInfo;

  function FromPath(const Path: string): Boolean;
  begin
    Result := FileExists(Path);
    if not Result then
      Exit;
    ZoneInfoNoCache := ZoneInfoFromFile(Path, Key);
    ZoneInfoNoCache.Source := zsNoCache;
  end;

var
  TzPath: TStringArray;
  I: Integer;
begin
  ValidateTzKey(Key);
  TzPath := ZoneInfoGetTzPath;
  { the first folder with such a file wins }
  for I := 0 to High(TzPath) do
    if FromPath(JoinTzPath(TzPath[I], Key)) then
      Exit;
  { load_tzdata: the package tzdata, if there is one }
  if (ZoneInfoTzDataDir <> '') and FromPath(JoinTzPath(
    JoinTzPath(ZoneInfoTzDataDir, 'zoneinfo'), Key)) then
    Exit;
  { CPython's ZoneInfoNotFoundError derives from KeyError, whose
    str() reprs the message argument (hence the quotes). }
  raise EZoneInfoNotFoundError.CreateFmt(
    '''No time zone found with key %s''', [Key]);
end;

{ ZoneInfo(key): the cached instance for key, else a new one that is
  cached (a failed load caches nothing). }
function ZoneInfoLoad(const Key: string): TZoneInfo;
var
  I: Integer;
begin
  I := CacheIndex(Key);
  if I >= 0 then
    Exit(GCacheZones[I]);
  Result := ZoneInfoNoCache(Key);
  Result.Source := zsCache;
  SetLength(GCacheKeys, Length(GCacheKeys) + 1);
  GCacheKeys[High(GCacheKeys)] := Key;
  SetLength(GCacheZones, Length(GCacheZones) + 1);
  GCacheZones[High(GCacheZones)] := Result;
end;

{ ZoneInfo.clear_cache() }
procedure ZoneInfoClearCache;
begin
  GCacheKeys := nil;
  GCacheZones := nil;
end;

{ ZoneInfo.clear_cache(only_keys=...) }
procedure ZoneInfoClearCacheKeys(const OnlyKeys: array of string);
var
  K, I, J: Integer;
begin
  for K := 0 to High(OnlyKeys) do
  begin
    I := CacheIndex(OnlyKeys[K]);
    if I < 0 then
      Continue;
    { close the gap in both lists }
    for J := I to High(GCacheKeys) - 1 do
    begin
      GCacheKeys[J] := GCacheKeys[J + 1];
      GCacheZones[J] := GCacheZones[J + 1];
    end;
    SetLength(GCacheKeys, Length(GCacheKeys) - 1);
    SetLength(GCacheZones, Length(GCacheZones) - 1);
  end;
end;

{ insertion sort }
procedure SortStringsInPlace(var A: TStringArray);
var
  I, J: Integer;
  Tmp: string;
begin
  for I := 1 to High(A) do
  begin
    Tmp := A[I];
    J := I - 1;
    while (J >= 0) and (A[J] > Tmp) do
    begin
      A[J + 1] := A[J];
      Dec(J);
    end;
    A[J + 1] := Tmp;
  end;
end;

{ adds the keys of all zone files in a folder and those below it }
procedure WalkTzDir(const Root, Dir, RelPrefix: string; IsRoot: Boolean;
  var Zones: TStringArray);
var
  SR: TSearchRec;
  Found: Integer;
  Name, RelKey: string;
  F: TFileStream;
  Magic: array[0..3] of AnsiChar;
  IsDir, IsSpecial: Boolean;
  Duplicate: Boolean;
  I: Integer;
begin
  Found := FindFirst(Dir + '*', faAnyFile, SR);
  while Found = 0 do
  begin
    Name := SR.Name;
    if (Name <> '.') and (Name <> '..') then
    begin
      IsDir := (SR.Attr and faDirectory) <> 0;
      if IsDir then
      begin
        { these two hold the same zones once more }
        IsSpecial := IsRoot and ((Name = 'right') or (Name = 'posix'));
        if not IsSpecial then
          WalkTzDir(Root, Dir + Name + '/', RelPrefix + Name + '/', False,
            Zones);
      end
      else
      begin
        RelKey := RelPrefix + Name;
        { another folder may have given the key already }
        Duplicate := False;
        for I := 0 to High(Zones) do
          if Zones[I] = RelKey then
            Duplicate := True;
        if not Duplicate and (RelKey <> '') then
        begin
          { only files that begin with the mark of a zone file }
          try
            F := TFileStream.Create(Dir + Name, fmOpenRead);
            try
              if F.Read(Magic, 4) = 4 then
                if (Magic[0] = 'T') and (Magic[1] = 'Z') and
                  (Magic[2] = 'i') and (Magic[3] = 'f') then
                begin
                  SetLength(Zones, Length(Zones) + 1);
                  Zones[High(Zones)] := RelKey;
                end;
            finally
              F.Free;
            end;
          except
            { CPython valid_key swallows errors; unreadable files skip }
          end;
        end;
      end;
    end;
    Found := FindNext(SR);
  end;
  FindClose(SR);
end;

{ available_timezones, sorted here }
function ZoneInfoAvailable: TStringArray;
var
  TzPath: TStringArray;
  I, J: Integer;
  Root, Zone: string;
  Zones: TStringList;
begin
  Result := nil;
  { the package tzdata has a list of its zones }
  if (ZoneInfoTzDataDir <> '') and
    FileExists(JoinTzPath(ZoneInfoTzDataDir, 'zones')) then
  begin
    Zones := TStringList.Create;
    try
      Zones.LoadFromFile(JoinTzPath(ZoneInfoTzDataDir, 'zones'));
      for I := 0 to Zones.Count - 1 do
      begin
        Zone := Trim(Zones[I]);
        if Zone = '' then
          Continue;
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Zone;
      end;
    finally
      Zones.Free;
    end;
  end;
  TzPath := ZoneInfoGetTzPath;
  for I := 0 to High(TzPath) do
  begin
    Root := TzPath[I];
    if (Length(Root) > 0) and (Root[Length(Root)] <> '/') then
      Root := Root + '/';
    if DirectoryExists(Root) then
      WalkTzDir(Root, Root, '', True, Result);
  end;
  { remove posixrules }
  for I := 0 to High(Result) do
    if Result[I] = 'posixrules' then
    begin
      for J := I to High(Result) - 1 do
        Result[J] := Result[J + 1];
      SetLength(Result, Length(Result) - 1);
      Break;
    end;
  SortStringsInPlace(Result);
end;

end.
