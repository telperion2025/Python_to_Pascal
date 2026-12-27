unit RRule;

{ RRule - Free Pascal port of dateutil.rrule: dates that repeat, by the
  rules of the iCalendar standard (RFC 5545).

  Translated from python-dateutil 4.0.0 (dateutil/rrule.py), Apache License
  2.0 or 3-clause BSD license; see LICENSE-dateutil.txt and NOTICE.md.

    // every second Tuesday, ten times
    Opts := RRule.Options(WEEKLY, Start);
    Opts.Interval := 2;
    Opts.Count := 10;
    Opts.ByWeekday := [TU];
    Rule := TRRule.Create(Opts);
    for D in Rule do
      WriteLn(DateTimeTz.IsoFormat(D));

    Rule := RRule.RRuleStr('FREQ=MONTHLY;BYDAY=-1FR;COUNT=3', Start);

  A rule without Count and Until goes on until the year 9999, so leave the
  loop, or use Take, After or Between.

  Adaptations:
    - The keyword arguments are the record TRRuleOptions. An empty array is
      None there; cNone is None for a number.
    - Replace is replace(): the options of the rule, changed, make a new
      one.
    - A TRRuleSet owns the rules that it is given.
    - __getitem__ is Item, which counts from 0, and from the end for a
      negative number; slices are Take and ToArray. xafter() is XAfter,
      which gives an array; before() and after() give False for None.
    - An Interval below 1 raises EDateUtilError, where Python loops for ever
      or goes back in time.
    - Rules with a cache may be used by several threads, as in Python; a
      rule set must not be changed meanwhile.
    - Not here: pickling.
  Down-port seams:
    - default parameter values -> explicit overloads
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, DateTimeX, DateTimeTz, DateUtilX, DateParser;

const
  YEARLY = 0;
  MONTHLY = 1;
  WEEKLY = 2;
  DAILY = 3;
  HOURLY = 4;
  MINUTELY = 5;
  SECONDLY = 6;

type
  TDateTimeTzArray = array of TDateTimeTz;

  { a walk through the dates of a rule }
  TRecurIterator = class
  protected
    FCurrent: TDateTimeTz;
  public
    function MoveNext: Boolean; virtual; abstract;
    property Current: TDateTimeTz read FCurrent;
  end;

  { rrulebase }
  TRecurrence = class
  private
    FCaching, FCacheComplete: Boolean;
    FCache: TDateTimeTzArray;
    FCacheCount: Integer;
    FCacheSource: TRecurIterator;
    FLen: Int64;
    FLock: TRTLCriticalSection;
    { the date I of the cache, which is filled as far as needed }
    function Cached(I: Integer; out DT: TDateTimeTz): Boolean;
    procedure InvalidateCache;
  protected
    { _iter() }
    function NewIterator: TRecurIterator; virtual; abstract;
  public
    constructor Create(Cache: Boolean = False);
    destructor Destroy; override;
    function GetEnumerator: TRecurIterator;
    { list(rule); endless for a rule without an end before 9999 }
    function ToArray: TDateTimeTzArray;
    { the first N dates }
    function Take(N: Integer): TDateTimeTzArray;
    { raises EDateUtilError where Python has an IndexError }
    function Item(I: Integer): TDateTimeTz;
    function Contains(const DT: TDateTimeTz): Boolean;
    { the number of dates; goes through all of them the first time }
    function Count: Int64;
    { the last date before DT; with Inclusive, DT itself will do }
    function Before(const DT: TDateTimeTz; out Found: TDateTimeTz;
      Inclusive: Boolean = False): Boolean;
    function After(const DT: TDateTimeTz; out Found: TDateTimeTz;
      Inclusive: Boolean = False): Boolean;
    { up to MaxCount dates after DT; all of them for cNone }
    function XAfter(const DT: TDateTimeTz; MaxCount: Integer = cNone;
      Inclusive: Boolean = False): TDateTimeTzArray;
    function Between(const First, Last: TDateTimeTz;
      Inclusive: Boolean = False): TDateTimeTzArray;
  end;

  TRRuleOptions = record
    Freq: Integer;
    DtStart: TDateTimeTz;
    { False takes the time of now }
    HasDtStart: Boolean;
    Interval: Integer;
    { the day a week starts with, 0 for Monday }
    WkSt: Integer;
    Count: Integer;
    HasUntil: Boolean;
    UntilDate: TDateTimeTz;
    BySetPos, ByMonth, ByMonthDay, ByYearDay, ByEaster, ByWeekNo: TIntArray;
    ByWeekday: TWeekdayArray;
    ByHour, ByMinute, BySecond: TIntArray;
    Cache: Boolean;
  end;

  { rrule }
  TRRule = class(TRecurrence)
  private
    FOptions: TRRuleOptions;
    FWkSt: Integer;
    FByMonth, FByYearDay, FByEaster, FByWeekNo: TIntArray;
    FByMonthDay, FByNMonthDay: TIntArray;
    FByWeekday: TIntArray;
    FByNWeekday: TWeekdayArray;
    FByHour, FByMinute, FBySecond: TIntArray;
    { the times of a day, as seconds; for a freq up to DAILY }
    FTimeSet: TIntArray;
    function ConstructBySet(Start: Integer; const Values: TIntArray;
      Base: Integer): TIntArray;
  protected
    function NewIterator: TRecurIterator; override;
  public
    constructor Create(const Opts: TRRuleOptions);
    { str(): the text that RRuleStr takes }
    function Text: string;
    { what the rule was made of, to change and make another one of }
    property Options: TRRuleOptions read FOptions;
  end;

  { rruleset: dates of rules and single dates, without others }
  TRRuleSet = class(TRecurrence)
  private
    FRules, FExRules: array of TRecurrence;
    FDates, FExDates: TDateTimeTzArray;
  protected
    function NewIterator: TRecurIterator; override;
  public
    destructor Destroy; override;
    procedure RRule(Rule: TRecurrence);
    procedure RDate(const DT: TDateTimeTz);
    procedure ExRule(Rule: TRecurrence);
    procedure ExDate(const DT: TDateTimeTz);
  end;

  { gives the zone for a TZID, or nil }
  TTzIdFunc = function(const Name: string): TTzInfo;

  TRRuleStrOptions = record
    HasDtStart: Boolean;
    DtStart: TDateTimeTz;
    Cache: Boolean;
    { lines that begin with a space belong to the line before }
    Unfold: Boolean;
    ForceSet: Boolean;
    { Unfold and ForceSet, and DTSTART is a date of the set }
    Compatible: Boolean;
    IgnoreTz: Boolean;
    { nil for GetTz of the unit DateUtilTz }
    TzIds: TTzIdFunc;
    TzInfos: TTzAliasArray;
  end;

{ the options of a rule with all else as Python has it }
function Options(Freq: Integer): TRRuleOptions; overload;
function Options(Freq: Integer; const DtStart: TDateTimeTz): TRRuleOptions;
  overload;
{ rule.replace(...): the program frees the new rule }
function Replace(const Opts: TRRuleOptions): TRRule;

function StrOptions: TRRuleStrOptions;
{ rrulestr: a TRRule, or a TRRuleSet for a text with several properties. The
  program frees it. }
function RRuleStr(const S: string): TRecurrence; overload;
function RRuleStr(const S: string; const DtStart: TDateTimeTz): TRecurrence;
  overload;
function RRuleStr(const S: string;
  const Opts: TRRuleStrOptions): TRecurrence; overload;

implementation

uses
  StrUtils, PyStr, Calendar, DateUtilTz;

const
  FreqNames: array[0..6] of string = ('YEARLY', 'MONTHLY', 'WEEKLY',
    'DAILY', 'HOURLY', 'MINUTELY', 'SECONDLY');
  DayNames: array[0..6] of string = ('MO', 'TU', 'WE', 'TH', 'FR', 'SA',
    'SU');
  { the days before each month }
  MonthRange: array[Boolean, 0..12] of Integer = (
    (0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334, 365),
    (0, 31, 60, 91, 121, 152, 182, 213, 244, 274, 305, 335, 366));

function DayName(Day: Integer): string;
begin
  Result := DayNames[Day];
end;

{ ---- help for arrays of numbers ---- }

function InArray(Value: Integer; const A: TIntArray): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(A) do
    if A[I] = Value then
      Exit(True);
  Result := False;
end;

{ sorted(A), or sorted(set(A)) }
function Sorted(const A: TIntArray; Doubles: Boolean): TIntArray;
var
  I, J: Integer;
begin
  Result := nil;
  for I := 0 to High(A) do
  begin
    J := 0;
    while (J < Length(Result)) and (Result[J] < A[I]) do
      Inc(J);
    if Doubles or (J = Length(Result)) or (Result[J] <> A[I]) then
      Insert(A[I], Result, J);
  end;
end;

function SortedSet(const A: TIntArray): TIntArray;
begin
  Result := Sorted(A, False);
end;

function One(Value: Integer): TIntArray;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0] := Value;
end;

{ divmod() for a positive B }
function FloorDiv(A, B: Integer): Integer;
begin
  Result := A div B;
  if (A mod B) < 0 then
    Dec(Result);
end;

function FloorMod(A, B: Integer): Integer;
begin
  Result := A mod B;
  if Result < 0 then
    Inc(Result, B);
end;

function Gcd(A, B: Integer): Integer;
var
  T: Integer;
begin
  A := Abs(A);
  while B <> 0 do
  begin
    T := A mod B;
    A := B;
    B := T;
  end;
  Result := A;
end;

procedure AppendDate(var A: TDateTimeTzArray; var N: Integer;
  const DT: TDateTimeTz);
begin
  if N = Length(A) then
    SetLength(A, N * 2 + 16);
  A[N] := DT;
  Inc(N);
end;

{ ---- rrulebase ---- }

type
  { walks through the cache of a rule }
  TCachedIterator = class(TRecurIterator)
  private
    FOwner: TRecurrence;
    FPos: Integer;
  public
    constructor Create(Owner: TRecurrence);
    function MoveNext: Boolean; override;
  end;

constructor TCachedIterator.Create(Owner: TRecurrence);
begin
  inherited Create;
  FOwner := Owner;
end;

function TCachedIterator.MoveNext: Boolean;
begin
  Result := FOwner.Cached(FPos, FCurrent);
  if Result then
    Inc(FPos);
end;

constructor TRecurrence.Create(Cache: Boolean);
begin
  inherited Create;
  InitCriticalSection(FLock);
  FCaching := Cache;
  FLen := -1;
end;

destructor TRecurrence.Destroy;
begin
  FCacheSource.Free;
  DoneCriticalSection(FLock);
  inherited Destroy;
end;

procedure TRecurrence.InvalidateCache;
begin
  FreeAndNil(FCacheSource);
  FCache := nil;
  FCacheCount := 0;
  FCacheComplete := False;
  FLen := -1;
end;

function TRecurrence.Cached(I: Integer; out DT: TDateTimeTz): Boolean;
begin
  EnterCriticalSection(FLock);
  try
    while (I >= FCacheCount) and not FCacheComplete do
    begin
      if FCacheSource = nil then
        FCacheSource := NewIterator;
      if FCacheSource.MoveNext then
        AppendDate(FCache, FCacheCount, FCacheSource.Current)
      else
      begin
        FCacheComplete := True;
        FreeAndNil(FCacheSource);
      end;
    end;
    Result := I < FCacheCount;
    if Result then
      DT := FCache[I]
    else
      DT := DateTimeTz.Make(1, 1, 1);
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TRecurrence.GetEnumerator: TRecurIterator;
begin
  if FCaching then
    Result := TCachedIterator.Create(Self)
  else
    Result := NewIterator;
end;

function TRecurrence.ToArray: TDateTimeTzArray;
begin
  Result := Take(High(Integer));
end;

function TRecurrence.Take(N: Integer): TDateTimeTzArray;
var
  DT: TDateTimeTz;
  Found: Integer;
begin
  Result := nil;
  Found := 0;
  if N > 0 then
    for DT in Self do
    begin
      AppendDate(Result, Found, DT);
      if Found = N then
        Break;
    end;
  SetLength(Result, Found);
end;

function TRecurrence.Item(I: Integer): TDateTimeTz;
var
  All: TDateTimeTzArray;
  At: Integer;
begin
  if I >= 0 then
  begin
    All := Take(I + 1);
    At := I;
  end
  else
  begin
    All := ToArray;
    At := Length(All) + I;
  end;
  if (At < 0) or (At >= Length(All)) then
    { DOWNPORT: raise -> error code }
    raise EDateUtilError.Create('list index out of range');
  Result := All[At];
end;

function TRecurrence.Contains(const DT: TDateTimeTz): Boolean;
var
  D: TDateTimeTz;
begin
  for D in Self do
    if DateTimeTz.Equal(D, DT) then
      Exit(True)
    else if DateTimeTz.Compare(D, DT) > 0 then
      Exit(False);
  Result := False;
end;

function TRecurrence.Count: Int64;
var
  D: TDateTimeTz;
  N: Int64;
begin
  if FLen < 0 then
  begin
    N := 0;
    for D in Self do
      { the date itself does not matter }
      if D.Date.Year > 0 then
        Inc(N);
    FLen := N;
  end;
  Result := FLen;
end;

function TRecurrence.Before(const DT: TDateTimeTz; out Found: TDateTimeTz;
  Inclusive: Boolean): Boolean;
var
  D: TDateTimeTz;
  C: Integer;
begin
  Result := False;
  Found := DT;
  for D in Self do
  begin
    C := DateTimeTz.Compare(D, DT);
    if (C > 0) or ((C = 0) and not Inclusive) then
      Break;
    Found := D;
    Result := True;
  end;
end;

function TRecurrence.After(const DT: TDateTimeTz; out Found: TDateTimeTz;
  Inclusive: Boolean): Boolean;
var
  D: TDateTimeTz;
  C: Integer;
begin
  Found := DT;
  for D in Self do
  begin
    C := DateTimeTz.Compare(D, DT);
    if (C > 0) or ((C = 0) and Inclusive) then
    begin
      Found := D;
      Exit(True);
    end;
  end;
  Result := False;
end;

function TRecurrence.XAfter(const DT: TDateTimeTz; MaxCount: Integer;
  Inclusive: Boolean): TDateTimeTzArray;
var
  D: TDateTimeTz;
  C, N: Integer;
begin
  Result := nil;
  N := 0;
  for D in Self do
  begin
    if (MaxCount <> cNone) and (N >= MaxCount) then
      Break;
    C := DateTimeTz.Compare(D, DT);
    if (C > 0) or ((C = 0) and Inclusive) then
      AppendDate(Result, N, D);
  end;
  SetLength(Result, N);
end;

function TRecurrence.Between(const First, Last: TDateTimeTz;
  Inclusive: Boolean): TDateTimeTzArray;
var
  D: TDateTimeTz;
  C, N: Integer;
begin
  Result := nil;
  N := 0;
  for D in Self do
  begin
    C := DateTimeTz.Compare(D, Last);
    if (C > 0) or ((C = 0) and not Inclusive) then
      Break;
    if N = 0 then
    begin
      C := DateTimeTz.Compare(D, First);
      if (C < 0) or ((C = 0) and not Inclusive) then
        Continue;
    end;
    AppendDate(Result, N, D);
  end;
  SetLength(Result, N);
end;

{ ---- _iterinfo and rrule._iter ---- }

type
  TRuleIterator = class(TRecurIterator)
  private
    FRule: TRRule;
    FYear, FMonth, FDay, FHour, FMinute, FSecond, FWeekday: Integer;
    { the last of these belong to the next year, so that a week may go over
      the end of the year }
    FMonthMask, FMonthDayMask, FNMonthDayMask, FWeekdayMask:
      array[0..372] of Integer;
    FWeekNoMask, FNWeekdayMask, FEasterMask: array[0..372] of Boolean;
    FYearLen, FNextYearLen, FYearOrdinal: Integer;
    FLastYear, FLastMonth: Integer;
    { the times for the days that come next, as seconds }
    FTimeSet: TIntArray;
    { the dates that are ready }
    FReady: TDateTimeTzArray;
    FReadyCount, FReadyPos: Integer;
    FLeft: Integer;
    FFiltered, FStarted, FFinished: Boolean;
    procedure BuildWeekNumbers;
    procedure BuildNthWeekdays(Month: Integer);
    procedure Rebuild(Year, Month: Integer);
    function Excluded(I: Integer): Boolean;
    function TimesOf(Hour, Minute, Second: Integer): TIntArray;
    function Give(const DT: TDateTimeTz): Boolean;
    function MakeDate(DayIndex, Time: Integer): TDateTimeTz;
    procedure MakeReady;
    procedure ModDistance(var Value: Integer; const Values: TIntArray;
      Base: Integer; out Carried: Integer);
    procedure Advance;
    procedure NextHour(out FixDay: Boolean);
    procedure NextMinute(out FixDay: Boolean);
    procedure NextSecond(out FixDay: Boolean);
  public
    constructor Create(Rule: TRRule);
    function MoveNext: Boolean; override;
  end;

constructor TRuleIterator.Create(Rule: TRRule);
var
  Start: TDateTimeTz;
begin
  inherited Create;
  FRule := Rule;
  Start := Rule.FOptions.DtStart;
  FYear := Start.Date.Year;
  FMonth := Start.Date.Month;
  FDay := Start.Date.Day;
  FHour := Start.Time.Hour;
  FMinute := Start.Time.Minute;
  FSecond := Start.Time.Second;
  FWeekday := DateTimeX.DateWeekday(Start.Date);
  FLastYear := cNone;
  FLastMonth := cNone;
  FLeft := Rule.FOptions.Count;
  Rebuild(FYear, FMonth);
  if Rule.FOptions.Freq < HOURLY then
    FTimeSet := Rule.FTimeSet
  else if ((Rule.FByHour <> nil) and not InArray(FHour, Rule.FByHour)) or
    ((Rule.FOptions.Freq >= MINUTELY) and (Rule.FByMinute <> nil) and
    not InArray(FMinute, Rule.FByMinute)) or
    ((Rule.FOptions.Freq >= SECONDLY) and (Rule.FBySecond <> nil) and
    not InArray(FSecond, Rule.FBySecond)) then
    FTimeSet := nil
  else
    FTimeSet := TimesOf(FHour, FMinute, FSecond);
end;

{ the days of the weeks in ByWeekNo }
procedure TRuleIterator.BuildWeekNumbers;
var
  No1WkSt, FirstWkSt, WYearLen, NumWeeks, YearWeekday, WkSt: Integer;
  K, N, I, LastWeekday, LastNo1WkSt, LastLen, LastWeeks: Integer;
  Weeks: TIntArray;

  { the days from I to the end of the week }
  procedure MarkWeek(I: Integer);
  var
    J: Integer;
  begin
    for J := 0 to 6 do
    begin
      FWeekNoMask[I] := True;
      Inc(I);
      if FWeekdayMask[I] = WkSt then
        Break;
    end;
  end;

begin
  FillChar(FWeekNoMask, SizeOf(FWeekNoMask), 0);
  Weeks := FRule.FByWeekNo;
  WkSt := FRule.FWkSt;
  YearWeekday := FWeekdayMask[0];
  FirstWkSt := FloorMod(7 - YearWeekday + WkSt, 7);
  No1WkSt := FirstWkSt;
  if No1WkSt >= 4 then
  begin
    No1WkSt := 0;
    { Number of days in the year, plus the days we got from last year. }
    WYearLen := FYearLen + FloorMod(YearWeekday - WkSt, 7);
  end
  else
    { Number of days in the year, minus the days we left in last year. }
    WYearLen := FYearLen - No1WkSt;
  NumWeeks := WYearLen div 7 + WYearLen mod 7 div 4;
  for K := 0 to High(Weeks) do
  begin
    N := Weeks[K];
    if N < 0 then
      Inc(N, NumWeeks + 1);
    if (N <= 0) or (N > NumWeeks) then
      Continue;
    I := No1WkSt;
    if N > 1 then
    begin
      I := No1WkSt + (N - 1) * 7;
      if No1WkSt <> FirstWkSt then
        Dec(I, 7 - FirstWkSt);
    end;
    MarkWeek(I);
  end;
  if InArray(1, Weeks) then
  begin
    { Check week number 1 of next year as well }
    I := No1WkSt + NumWeeks * 7;
    if No1WkSt <> FirstWkSt then
      Dec(I, 7 - FirstWkSt);
    { If week starts in next year, we don't care about it. }
    if I < FYearLen then
      MarkWeek(I);
  end;
  if No1WkSt <> 0 then
  begin
    { Check last week number of last year as well. If no1wkst is 0, either
      the year started on week start, or week number 1 got days from last
      year, so there are no days from last year's last week number in this
      year. }
    LastWeeks := -1;
    if not InArray(-1, Weeks) then
    begin
      LastLen := 365 + Ord(DateTimeX.IsLeapYear(FLastYear - 1));
      LastWeekday := FloorMod(YearWeekday - LastLen, 7);
      LastNo1WkSt := FloorMod(7 - LastWeekday + WkSt, 7);
      if LastNo1WkSt >= 4 then
        LastWeeks := 52 + (LastLen + FloorMod(LastWeekday - WkSt, 7)) mod
          7 div 4
      else
        LastWeeks := 52 + (FYearLen - No1WkSt) mod 7 div 4;
    end;
    if InArray(LastWeeks, Weeks) then
      for I := 0 to No1WkSt - 1 do
        FWeekNoMask[I] := True;
  end;
end;

{ days such as the last Friday of the year or of a month }
procedure TRuleIterator.BuildNthWeekdays(Month: Integer);
var
  K: Integer;

  procedure MarkRange(First, Last: Integer);
  var
    K, I, N, Day: Integer;
  begin
    for K := 0 to High(FRule.FByNWeekday) do
    begin
      N := FRule.FByNWeekday[K].N;
      Day := FRule.FByNWeekday[K].Day;
      if N < 0 then
      begin
        I := Last + (N + 1) * 7;
        { too far back for the mask; Python counts from its end there, and
          then finds the day out of range as well }
        if I < 0 then
          Continue;
        Dec(I, FloorMod(FWeekdayMask[I] - Day, 7));
      end
      else
      begin
        I := First + (N - 1) * 7;
        if I > High(FWeekdayMask) then
          Continue;
        Inc(I, FloorMod(7 - FWeekdayMask[I] + Day, 7));
      end;
      if (First <= I) and (I <= Last) then
        FNWeekdayMask[I] := True;
    end;
  end;

  procedure MarkMonth(M: Integer);
  begin
    MarkRange(MonthRange[FYearLen = 366, M - 1],
      MonthRange[FYearLen = 366, M] - 1);
  end;

begin
  FillChar(FNWeekdayMask, SizeOf(FNWeekdayMask), 0);
  if FRule.FOptions.Freq = MONTHLY then
    MarkMonth(Month)
  else if FRule.FByMonth = nil then
    MarkRange(0, FYearLen - 1)
  else
    for K := 0 to High(FRule.FByMonth) do
      if (FRule.FByMonth[K] >= 1) and (FRule.FByMonth[K] <= 12) then
        MarkMonth(FRule.FByMonth[K]);
end;

procedure TRuleIterator.Rebuild(Year, Month: Integer);
var
  I, M, D, Weekday, Size, At: Integer;
  Easter: TDateRec;
begin
  if Year <> FLastYear then
  begin
    FYearLen := 365 + Ord(DateTimeX.IsLeapYear(Year));
    FNextYearLen := 365 + Ord(DateTimeX.IsLeapYear(Year + 1));
    FYearOrdinal := DateTimeX.DateOrdinal(DateTimeX.DateCreate(Year, 1, 1));
    Weekday := DateTimeX.DateWeekday(DateTimeX.DateCreate(Year, 1, 1));
    I := 0;
    for M := 1 to 13 do
    begin
      { Every mask is 7 days longer to handle cross-year weekly periods. }
      Size := 31;
      if M <= 12 then
        Size := MonthRange[FYearLen = 366, M] -
          MonthRange[FYearLen = 366, M - 1];
      for D := 1 to Size do
      begin
        if I > High(FMonthMask) then
          Break;
        FMonthMask[I] := (M - 1) mod 12 + 1;
        FMonthDayMask[I] := D;
        FNMonthDayMask[I] := D - Size - 1;
        FWeekdayMask[I] := (Weekday + I) mod 7;
        Inc(I);
      end;
    end;
  end;
  if (Year <> FLastYear) and (FRule.FByWeekNo <> nil) then
  begin
    FLastYear := Year;
    BuildWeekNumbers;
    FLastYear := cNone;
  end;
  if (FRule.FByNWeekday <> nil) and ((Month <> FLastMonth) or
    (Year <> FLastYear)) then
    BuildNthWeekdays(Month);
  if (FRule.FByEaster <> nil) and (Year <> FLastYear) then
  begin
    FillChar(FEasterMask, SizeOf(FEasterMask), 0);
    Easter := DateUtilX.Easter(Year);
    for I := 0 to High(FRule.FByEaster) do
    begin
      At := DateTimeX.DateOrdinal(Easter) - FYearOrdinal +
        FRule.FByEaster[I];
      { a list of Python counts from its end below 0 }
      if At < 0 then
        Inc(At, FYearLen + 7);
      if (At < 0) or (At >= FYearLen + 7) then
        { DOWNPORT: raise -> error code }
        raise EDateUtilError.Create('list assignment index out of range');
      FEasterMask[At] := True;
    end;
  end;
  FLastYear := Year;
  FLastMonth := Month;
end;

{ whether a rule leaves the day I of the year out }
function TRuleIterator.Excluded(I: Integer): Boolean;
var
  R: TRRule;
begin
  R := FRule;
  Result := ((R.FByMonth <> nil) and not InArray(FMonthMask[I],
    R.FByMonth)) or
    ((R.FByWeekNo <> nil) and not FWeekNoMask[I]) or
    ((R.FByWeekday <> nil) and not InArray(FWeekdayMask[I],
    R.FByWeekday)) or
    ((R.FByNWeekday <> nil) and not FNWeekdayMask[I]) or
    ((R.FByEaster <> nil) and not FEasterMask[I]) or
    (((R.FByMonthDay <> nil) or (R.FByNMonthDay <> nil)) and
    not InArray(FMonthDayMask[I], R.FByMonthDay) and
    not InArray(FNMonthDayMask[I], R.FByNMonthDay));
  if Result or (R.FByYearDay = nil) then
    Exit;
  if I < FYearLen then
    Result := not InArray(I + 1, R.FByYearDay) and
      not InArray(I - FYearLen, R.FByYearDay)
  else
    Result := not InArray(I + 1 - FYearLen, R.FByYearDay) and
      not InArray(I - FYearLen - FNextYearLen, R.FByYearDay);
end;

{ htimeset, mtimeset and stimeset }
function TRuleIterator.TimesOf(Hour, Minute, Second: Integer): TIntArray;
var
  Minutes, Seconds: TIntArray;
  I, J, N: Integer;
begin
  Minutes := One(Minute);
  Seconds := One(Second);
  if FRule.FOptions.Freq = HOURLY then
    Minutes := FRule.FByMinute;
  if FRule.FOptions.Freq <= MINUTELY then
    Seconds := FRule.FBySecond;
  Result := nil;
  SetLength(Result, Length(Minutes) * Length(Seconds));
  N := 0;
  for I := 0 to High(Minutes) do
    for J := 0 to High(Seconds) do
    begin
      Result[N] := Hour * 3600 + Minutes[I] * 60 + Seconds[J];
      Inc(N);
    end;
end;

function TRuleIterator.MakeDate(DayIndex, Time: Integer): TDateTimeTz;
begin
  Result.Date := DateTimeX.DateFromOrdinal(FYearOrdinal + DayIndex);
  Result.Time.Hour := Time div 3600;
  Result.Time.Minute := Time div 60 mod 60;
  Result.Time.Second := Time mod 60;
  Result.Time.Microsecond := 0;
  Result.Fold := 0;
  Result.Tz := FRule.FOptions.DtStart.Tz;
end;

{ puts a date with the ready ones; False if the rule ends there }
function TRuleIterator.Give(const DT: TDateTimeTz): Boolean;
begin
  if FRule.FOptions.HasUntil and
    (DateTimeTz.Compare(DT, FRule.FOptions.UntilDate) > 0) then
  begin
    FFinished := True;
    Exit(False);
  end;
  Result := True;
  if DateTimeTz.Compare(DT, FRule.FOptions.DtStart) < 0 then
    Exit;
  if FLeft <> cNone then
  begin
    if FLeft <= 0 then
    begin
      FFinished := True;
      Exit(False);
    end;
    Dec(FLeft);
  end;
  AppendDate(FReady, FReadyCount, DT);
end;

{ the dates of this year, month, week, day or time }
procedure TRuleIterator.MakeReady;
var
  First, Last, I, J, K, At, N: Integer;
  Days, Found: TIntArray;
  Pos, DayPos, TimePos: Integer;
begin
  FReadyCount := 0;
  FReadyPos := 0;
  case FRule.FOptions.Freq of
    YEARLY:
    begin
      First := 0;
      Last := FYearLen;
    end;
    MONTHLY:
    begin
      First := MonthRange[FYearLen = 366, FMonth - 1];
      Last := MonthRange[FYearLen = 366, FMonth];
    end;
    else
    begin
      First := MonthRange[FYearLen = 366, FMonth - 1] + FDay - 1;
      Last := First + 1;
      { This will cross the year boundary, if necessary. }
      if FRule.FOptions.Freq = WEEKLY then
        while (Last < First + 7) and (FWeekdayMask[Last] <> FRule.FWkSt) do
          Inc(Last);
    end;
  end;
  Days := nil;
  SetLength(Days, Last - First);
  N := 0;
  FFiltered := False;
  for I := First to Last - 1 do
    if Excluded(I) then
      FFiltered := True
    else
    begin
      Days[N] := I;
      Inc(N);
    end;
  if (FRule.FOptions.BySetPos <> nil) and (FTimeSet <> nil) then
  begin
    { the dates as numbers, sorted, each one once }
    Found := nil;
    K := Length(FTimeSet);
    for I := 0 to High(FRule.FOptions.BySetPos) do
    begin
      Pos := FRule.FOptions.BySetPos[I];
      if Pos > 0 then
        Dec(Pos);
      DayPos := FloorDiv(Pos, K);
      TimePos := FloorMod(Pos, K);
      if DayPos < 0 then
        Inc(DayPos, N);
      if (DayPos >= 0) and (DayPos < N) then
        Insert(DayPos * K + TimePos, Found, Length(Found));
    end;
    Found := SortedSet(Found);
    for I := 0 to High(Found) do
      if not Give(MakeDate(Days[Found[I] div K],
        FTimeSet[Found[I] mod K])) then
        Exit;
  end
  else
    for I := 0 to N - 1 do
      for J := 0 to High(FTimeSet) do
      begin
        At := FTimeSet[J];
        if not Give(MakeDate(Days[I], At)) then
          Exit;
      end;
end;

{ __mod_distance: goes on by the interval until Value is one of Values }
procedure TRuleIterator.ModDistance(var Value: Integer;
  const Values: TIntArray; Base: Integer; out Carried: Integer);
var
  I: Integer;
begin
  Carried := 0;
  for I := 1 to Base do
  begin
    Value := Value + FRule.FOptions.Interval;
    Inc(Carried, FloorDiv(Value, Base));
    Value := FloorMod(Value, Base);
    if InArray(Value, Values) then
      Exit;
  end;
  { an hour above 23, or a minute or second above 59; a TypeError in
    Python }
  { DOWNPORT: raise -> error code }
  raise EDateUtilError.Create('Invalid byhour, byminute or bysecond.');
end;

{ one step of Unit, with or without a list of allowed values }
procedure TRuleIterator.NextHour(out FixDay: Boolean);
var
  Days, Interval: Integer;
begin
  Interval := FRule.FOptions.Interval;
  if FFiltered then
    { Jump to one iteration before next day }
    FHour := FHour + (23 - FHour) div Interval * Interval;
  if FRule.FByHour <> nil then
    ModDistance(FHour, FRule.FByHour, 24, Days)
  else
  begin
    Days := (FHour + Interval) div 24;
    FHour := (FHour + Interval) mod 24;
  end;
  FixDay := Days <> 0;
  Inc(FDay, Days);
end;

procedure TRuleIterator.NextMinute(out FixDay: Boolean);
const
  Rate = 24 * 60;
var
  Interval, Hours, Days, I: Integer;
  Valid: Boolean;
begin
  Interval := FRule.FOptions.Interval;
  FixDay := False;
  if FFiltered then
    { Jump to one iteration before next day }
    FMinute := FMinute + (1439 - (FHour * 60 + FMinute)) div Interval *
      Interval;
  Valid := False;
  for I := 1 to Rate div Gcd(Interval, Rate) do
  begin
    if FRule.FByMinute <> nil then
      ModDistance(FMinute, FRule.FByMinute, 60, Hours)
    else
    begin
      Hours := (FMinute + Interval) div 60;
      FMinute := (FMinute + Interval) mod 60;
    end;
    Days := (FHour + Hours) div 24;
    FHour := (FHour + Hours) mod 24;
    if Days <> 0 then
    begin
      Inc(FDay, Days);
      FixDay := True;
    end;
    Valid := (FRule.FByHour = nil) or InArray(FHour, FRule.FByHour);
    if Valid then
      Break;
  end;
  if not Valid then
    { DOWNPORT: raise -> error code }
    raise EDateUtilError.Create('Invalid combination of interval and ' +
      'byhour resulting in empty rule.');
end;

procedure TRuleIterator.NextSecond(out FixDay: Boolean);
const
  Rate = 24 * 3600;
var
  Interval, Minutes, Hours, Days, I: Integer;
  Valid: Boolean;
begin
  Interval := FRule.FOptions.Interval;
  FixDay := False;
  if FFiltered then
    { Jump to one iteration before next day }
    FSecond := FSecond + (86399 - (FHour * 3600 + FMinute * 60 +
      FSecond)) div Interval * Interval;
  Valid := False;
  for I := 1 to Rate div Gcd(Interval, Rate) do
  begin
    if FRule.FBySecond <> nil then
      ModDistance(FSecond, FRule.FBySecond, 60, Minutes)
    else
    begin
      Minutes := (FSecond + Interval) div 60;
      FSecond := (FSecond + Interval) mod 60;
    end;
    Hours := (FMinute + Minutes) div 60;
    FMinute := (FMinute + Minutes) mod 60;
    Days := (FHour + Hours) div 24;
    FHour := (FHour + Hours) mod 24;
    if Days <> 0 then
    begin
      Inc(FDay, Days);
      FixDay := True;
    end;
    Valid := ((FRule.FByHour = nil) or InArray(FHour, FRule.FByHour)) and
      ((FRule.FByMinute = nil) or InArray(FMinute, FRule.FByMinute)) and
      ((FRule.FBySecond = nil) or InArray(FSecond, FRule.FBySecond));
    if Valid then
      Break;
  end;
  if not Valid then
    { DOWNPORT: raise -> error code }
    raise EDateUtilError.Create('Invalid combination of interval, byhour ' +
      'and byminute resulting in empty rule.');
end;

{ Handle frequency and interval }
procedure TRuleIterator.Advance;
var
  Interval, WkSt, Size: Integer;
  FixDay: Boolean;
begin
  Interval := FRule.FOptions.Interval;
  WkSt := FRule.FWkSt;
  FixDay := False;
  case FRule.FOptions.Freq of
    YEARLY: Inc(FYear, Interval);
    MONTHLY:
    begin
      Inc(FMonth, Interval);
      if FMonth > 12 then
      begin
        Inc(FYear, (FMonth - 1) div 12);
        FMonth := (FMonth - 1) mod 12 + 1;
      end;
    end;
    WEEKLY:
    begin
      if WkSt > FWeekday then
        Inc(FDay, -(FWeekday + 1 + (6 - WkSt)) + Interval * 7)
      else
        Inc(FDay, -(FWeekday - WkSt) + Interval * 7);
      FWeekday := WkSt;
      FixDay := True;
    end;
    DAILY:
    begin
      Inc(FDay, Interval);
      FixDay := True;
    end;
    HOURLY: NextHour(FixDay);
    MINUTELY: NextMinute(FixDay);
    SECONDLY: NextSecond(FixDay);
  end;
  if FRule.FOptions.Freq >= HOURLY then
    FTimeSet := TimesOf(FHour, FMinute, FSecond);
  if FYear > MaxYear then
  begin
    FFinished := True;
    Exit;
  end;
  if FRule.FOptions.Freq <= MONTHLY then
    Rebuild(FYear, FMonth)
  else if FixDay and (FDay > 28) then
  begin
    Size := DateTimeX.DaysInMonth(FYear, FMonth);
    if FDay <= Size then
      Exit;
    while FDay > Size do
    begin
      Dec(FDay, Size);
      Inc(FMonth);
      if FMonth = 13 then
      begin
        FMonth := 1;
        Inc(FYear);
        if FYear > MaxYear then
        begin
          FFinished := True;
          Exit;
        end;
      end;
      Size := DateTimeX.DaysInMonth(FYear, FMonth);
    end;
    Rebuild(FYear, FMonth);
  end;
end;

function TRuleIterator.MoveNext: Boolean;
begin
  while FReadyPos >= FReadyCount do
  begin
    if FFinished then
      Exit(False);
    if FStarted then
      Advance;
    FStarted := True;
    if FFinished then
      Exit(False);
    MakeReady;
  end;
  FCurrent := FReady[FReadyPos];
  Inc(FReadyPos);
  Result := True;
end;

{ ---- rrule ---- }

function Options(Freq: Integer): TRRuleOptions;
begin
  Result.Freq := Freq;
  Result.DtStart := DateTimeTz.Make(1, 1, 1);
  Result.HasDtStart := False;
  Result.Interval := 1;
  Result.WkSt := cNone;
  Result.Count := cNone;
  Result.HasUntil := False;
  Result.UntilDate := Result.DtStart;
  Result.BySetPos := nil;
  Result.ByMonth := nil;
  Result.ByMonthDay := nil;
  Result.ByYearDay := nil;
  Result.ByEaster := nil;
  Result.ByWeekNo := nil;
  Result.ByWeekday := nil;
  Result.ByHour := nil;
  Result.ByMinute := nil;
  Result.BySecond := nil;
  Result.Cache := False;
end;

function Options(Freq: Integer; const DtStart: TDateTimeTz): TRRuleOptions;
begin
  Result := Options(Freq);
  Result.HasDtStart := True;
  Result.DtStart := DtStart;
end;

function Replace(const Opts: TRRuleOptions): TRRule;
begin
  Result := TRRule.Create(Opts);
end;

constructor TRRule.Create(const Opts: TRRuleOptions);
var
  I, J, K, N: Integer;
  Days: TIntArray;
  Day: TWeekday;
begin
  inherited Create(Opts.Cache);
  FOptions := Opts;
  { the arrays belong to the rule }
  FOptions.BySetPos := Copy(Opts.BySetPos);
  FOptions.ByWeekday := Copy(Opts.ByWeekday);
  if (Opts.Freq < YEARLY) or (Opts.Freq > SECONDLY) then
    { DOWNPORT: raise -> error code }
    raise EDateUtilError.CreateFmt('unknown frequency %d', [Opts.Freq]);
  if Opts.Interval < 1 then
    { DOWNPORT: raise -> error code }
    raise EDateUtilError.CreateFmt('the interval must be above 0, not %d',
      [Opts.Interval]);
  if not Opts.HasDtStart then
  begin
    if Opts.HasUntil then
      FOptions.DtStart := DateTimeTz.Now(Opts.UntilDate.Tz)
    else
      FOptions.DtStart := DateTimeTz.Now;
    FOptions.HasDtStart := True;
  end;
  FOptions.DtStart.Time.Microsecond := 0;
  if Opts.HasUntil and ((FOptions.DtStart.Tz <> nil) <>
    (Opts.UntilDate.Tz <> nil)) then
    { DOWNPORT: raise -> error code }
    raise EDateUtilError.Create('RRULE UNTIL values must be specified in ' +
      'UTC when DTSTART is timezone-aware');
  FWkSt := Opts.WkSt;
  if FWkSt = cNone then
    FWkSt := Calendar.FirstWeekday;
  FOptions.WkSt := FWkSt;
  for I := 0 to High(Opts.BySetPos) do
    if (Opts.BySetPos[I] = 0) or (Abs(Opts.BySetPos[I]) > 366) then
      { DOWNPORT: raise -> error code }
      raise EDateUtilError.Create('bysetpos must be between 1 and 366, or ' +
        'between -366 and -1');
  FByMonth := SortedSet(Opts.ByMonth);
  FByYearDay := SortedSet(Opts.ByYearDay);
  FByEaster := Sorted(Opts.ByEaster, True);
  FByWeekNo := SortedSet(Opts.ByWeekNo);
  Days := Opts.ByMonthDay;
  if (Opts.ByWeekNo = nil) and (Opts.ByYearDay = nil) and
    (Opts.ByMonthDay = nil) and (Opts.ByWeekday = nil) and
    (Opts.ByEaster = nil) then
    case Opts.Freq of
      YEARLY:
      begin
        if Opts.ByMonth = nil then
          FByMonth := One(FOptions.DtStart.Date.Month);
        Days := One(FOptions.DtStart.Date.Day);
      end;
      MONTHLY: Days := One(FOptions.DtStart.Date.Day);
      WEEKLY: FByWeekday := One(DateTimeX.DateWeekday(
        FOptions.DtStart.Date));
    end;
  Days := SortedSet(Days);
  for I := 0 to High(Days) do
    if Days[I] > 0 then
      Insert(Days[I], FByMonthDay, Length(FByMonthDay))
    else if Days[I] < 0 then
      Insert(Days[I], FByNMonthDay, Length(FByNMonthDay));
  for I := 0 to High(Opts.ByWeekday) do
  begin
    Day := Opts.ByWeekday[I];
    if (Day.N = 0) or (Opts.Freq > MONTHLY) then
      Insert(Day.Day, FByWeekday, Length(FByWeekday))
    else
    begin
      { sorted, each one once }
      J := 0;
      while (J < Length(FByNWeekday)) and ((FByNWeekday[J].Day < Day.Day) or
        ((FByNWeekday[J].Day = Day.Day) and (FByNWeekday[J].N < Day.N))) do
        Inc(J);
      if (J = Length(FByNWeekday)) or (FByNWeekday[J].Day <> Day.Day) or
        (FByNWeekday[J].N <> Day.N) then
        Insert(Day, FByNWeekday, J);
    end;
  end;
  FByWeekday := SortedSet(FByWeekday);
  FByHour := SortedSet(Opts.ByHour);
  if FByHour <> nil then
  begin
    if Opts.Freq = HOURLY then
      FByHour := ConstructBySet(FOptions.DtStart.Time.Hour, FByHour, 24);
  end
  else if Opts.Freq < HOURLY then
    FByHour := One(FOptions.DtStart.Time.Hour);
  FByMinute := SortedSet(Opts.ByMinute);
  if FByMinute <> nil then
  begin
    if Opts.Freq = MINUTELY then
      FByMinute := ConstructBySet(FOptions.DtStart.Time.Minute, FByMinute,
        60);
  end
  else if Opts.Freq < MINUTELY then
    FByMinute := One(FOptions.DtStart.Time.Minute);
  FBySecond := SortedSet(Opts.BySecond);
  if FBySecond <> nil then
  begin
    if Opts.Freq = SECONDLY then
      FBySecond := ConstructBySet(FOptions.DtStart.Time.Second, FBySecond,
        60);
  end
  else if Opts.Freq < SECONDLY then
    FBySecond := One(FOptions.DtStart.Time.Second);
  { the hours to seconds become times here, so they are checked here }
  if Opts.Freq < HOURLY then
  begin
    N := 0;
    SetLength(FTimeSet, Length(FByHour) * Length(FByMinute) *
      Length(FBySecond));
    for I := 0 to High(FByHour) do
      for J := 0 to High(FByMinute) do
        for K := 0 to High(FBySecond) do
        begin
          DateTimeX.TimeCreate(FByHour[I], FByMinute[J], FBySecond[K]);
          FTimeSet[N] := FByHour[I] * 3600 + FByMinute[J] * 60 +
            FBySecond[K];
          Inc(N);
        end;
  end;
end;

{ __construct_byset: the values that the interval can reach from Start }
function TRRule.ConstructBySet(Start: Integer; const Values: TIntArray;
  Base: Integer): TIntArray;
var
  I, Step: Integer;
begin
  Result := nil;
  Step := Gcd(FOptions.Interval, Base);
  for I := 0 to High(Values) do
    if (Values[I] - Start) mod Step = 0 then
      Insert(Values[I], Result, Length(Result));
  if Result = nil then
    { DOWNPORT: raise -> error code }
    raise EDateUtilError.Create(
      'Invalid rrule byxxx generates an empty set.');
end;

function TRRule.NewIterator: TRecurIterator;
begin
  Result := TRuleIterator.Create(Self);
end;

function TRRule.Text: string;

  procedure Put(const Name: string; const Values: TIntArray);
  var
    I: Integer;
  begin
    if Values = nil then
      Exit;
    Result := Result + ';' + Name + '=';
    for I := 0 to High(Values) do
    begin
      if I > 0 then
        Result := Result + ',';
      Result := Result + IntToStr(Values[I]);
    end;
  end;

  { the days, first those of any week }
  procedure PutDays;
  var
    I: Integer;
    S: string;
  begin
    S := '';
    for I := 0 to High(FByWeekday) do
      S := S + ',' + DayName(FByWeekday[I]);
    for I := 0 to High(FByNWeekday) do
    begin
      S := S + ',';
      if FByNWeekday[I].N > 0 then
        S := S + '+';
      S := S + IntToStr(FByNWeekday[I].N) + DayName(FByNWeekday[I].Day);
    end;
    Delete(S, 1, 1);
    Result := Result + ';BYDAY=' + S;
  end;

var
  Days: TIntArray;
begin
  Result := DateTimeTz.StrFTime(FOptions.DtStart,
    'DTSTART:%Y%m%dT%H%M%S') + #10 + 'RRULE:FREQ=' +
    FreqNames[FOptions.Freq];
  if FOptions.Interval <> 1 then
    Result := Result + ';INTERVAL=' + IntToStr(FOptions.Interval);
  if FWkSt <> 0 then
    Result := Result + ';WKST=' + DayName(FWkSt);
  if FOptions.Count <> cNone then
    Result := Result + ';COUNT=' + IntToStr(FOptions.Count);
  if FOptions.HasUntil then
    Result := Result + ';' + DateTimeTz.StrFTime(FOptions.UntilDate,
      'UNTIL=%Y%m%dT%H%M%S');
  Put('BYSETPOS', FOptions.BySetPos);
  { only what the rule was given, not what it took from its start }
  Put('BYMONTH', SortedSet(FOptions.ByMonth));
  if FOptions.ByMonthDay <> nil then
  begin
    { Storing positive numbers first, then negative numbers }
    Days := Copy(FByMonthDay);
    Insert(FByNMonthDay, Days, Length(Days));
    Put('BYMONTHDAY', Days);
  end;
  Put('BYYEARDAY', FByYearDay);
  Put('BYWEEKNO', FByWeekNo);
  if FOptions.ByWeekday <> nil then
    PutDays;
  if FOptions.ByHour <> nil then
    Put('BYHOUR', FByHour);
  if FOptions.ByMinute <> nil then
    Put('BYMINUTE', FByMinute);
  if FOptions.BySecond <> nil then
    Put('BYSECOND', FBySecond);
  Put('BYEASTER', FByEaster);
end;

{ ---- rruleset ---- }

type
  { the dates of an array }
  TArrayIterator = class(TRecurIterator)
  private
    FDates: TDateTimeTzArray;
    FPos: Integer;
  public
    constructor Create(const Dates: TDateTimeTzArray);
    function MoveNext: Boolean; override;
  end;

  { the dates of several iterators, sorted }
  TMerger = class
  private
    FItems: array of TRecurIterator;
  public
    destructor Destroy; override;
    procedure Add(Item: TRecurIterator);
    { the place of the earliest date, -1 if there is none }
    function First: Integer;
    procedure Next(I: Integer);
  end;

  TSetIterator = class(TRecurIterator)
  private
    FDates, FExDates: TMerger;
    FHasLast: Boolean;
  public
    constructor Create(Owner: TRRuleSet);
    destructor Destroy; override;
    function MoveNext: Boolean; override;
  end;

constructor TArrayIterator.Create(const Dates: TDateTimeTzArray);
begin
  inherited Create;
  FDates := Dates;
end;

function TArrayIterator.MoveNext: Boolean;
begin
  Result := FPos < Length(FDates);
  if Result then
  begin
    FCurrent := FDates[FPos];
    Inc(FPos);
  end;
end;

destructor TMerger.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FItems) do
    FItems[I].Free;
  inherited Destroy;
end;

procedure TMerger.Add(Item: TRecurIterator);
begin
  if Item.MoveNext then
    Insert(Item, FItems, Length(FItems))
  else
    Item.Free;
end;

function TMerger.First: Integer;
var
  I: Integer;
begin
  Result := High(FItems);
  for I := High(FItems) - 1 downto 0 do
    if DateTimeTz.Compare(FItems[I].Current, FItems[Result].Current) <= 0
      then
      Result := I;
end;

procedure TMerger.Next(I: Integer);
begin
  if not FItems[I].MoveNext then
  begin
    FItems[I].Free;
    Delete(FItems, I, 1);
  end;
end;

procedure SortDates(var A: TDateTimeTzArray);
var
  I, J: Integer;
  D: TDateTimeTz;
begin
  for I := 1 to High(A) do
  begin
    D := A[I];
    J := I;
    while (J > 0) and (DateTimeTz.Compare(D, A[J - 1]) < 0) do
    begin
      A[J] := A[J - 1];
      Dec(J);
    end;
    A[J] := D;
  end;
end;

constructor TSetIterator.Create(Owner: TRRuleSet);
var
  I: Integer;
begin
  inherited Create;
  FDates := TMerger.Create;
  FExDates := TMerger.Create;
  SortDates(Owner.FDates);
  FDates.Add(TArrayIterator.Create(Copy(Owner.FDates)));
  for I := 0 to High(Owner.FRules) do
    FDates.Add(Owner.FRules[I].GetEnumerator);
  SortDates(Owner.FExDates);
  FExDates.Add(TArrayIterator.Create(Copy(Owner.FExDates)));
  for I := 0 to High(Owner.FExRules) do
    FExDates.Add(Owner.FExRules[I].GetEnumerator);
end;

destructor TSetIterator.Destroy;
begin
  FDates.Free;
  FExDates.Free;
  inherited Destroy;
end;

function TSetIterator.MoveNext: Boolean;
var
  I, X: Integer;
  DT: TDateTimeTz;
  Wanted: Boolean;
begin
  repeat
    I := FDates.First;
    if I < 0 then
      Exit(False);
    DT := FDates.FItems[I].Current;
    Wanted := not FHasLast or not DateTimeTz.Equal(FCurrent, DT);
    if Wanted then
    begin
      { passes over what is left out before this date }
      X := FExDates.First;
      while (X >= 0) and (DateTimeTz.Compare(FExDates.FItems[X].Current,
        DT) < 0) do
      begin
        FExDates.Next(X);
        X := FExDates.First;
      end;
      if (X >= 0) and DateTimeTz.Equal(FExDates.FItems[X].Current, DT) then
        Wanted := False;
      { a date that is left out is the last one seen as well }
      FHasLast := True;
      FCurrent := DT;
    end;
    FDates.Next(I);
  until Wanted;
  Result := True;
end;

destructor TRRuleSet.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FRules) do
    FRules[I].Free;
  for I := 0 to High(FExRules) do
    FExRules[I].Free;
  inherited Destroy;
end;

function TRRuleSet.NewIterator: TRecurIterator;
begin
  Result := TSetIterator.Create(Self);
end;

procedure TRRuleSet.RRule(Rule: TRecurrence);
begin
  Insert(Rule, FRules, Length(FRules));
  InvalidateCache;
end;

procedure TRRuleSet.RDate(const DT: TDateTimeTz);
begin
  Insert(DT, FDates, Length(FDates));
  InvalidateCache;
end;

procedure TRRuleSet.ExRule(Rule: TRecurrence);
begin
  Insert(Rule, FExRules, Length(FExRules));
  InvalidateCache;
end;

procedure TRRuleSet.ExDate(const DT: TDateTimeTz);
begin
  Insert(DT, FExDates, Length(FExDates));
  InvalidateCache;
end;

{ ---- rrulestr ---- }

procedure StrError(const Msg: string);
begin
  { DOWNPORT: raise -> error code }
  raise EDateUtilError.Create(Msg);
end;

{ int(S); False where Python raises }
function TryPyInt(const S: string; out Value: Integer): Boolean;
var
  T: string;
  I, Start: Integer;
begin
  Value := 0;
  T := PyStr.Strip(S);
  Start := 1;
  if (T <> '') and (T[1] in ['+', '-']) then
    Start := 2;
  if (Length(T) < Start) or (T[Length(T)] = '_') or (T[Start] = '_') or
    (Pos('__', T) > 0) then
    Exit(False);
  for I := Start to Length(T) do
    if not (T[I] in ['0'..'9', '_']) then
      Exit(False);
  Result := TryStrToInt(StringReplace(T, '_', '', [rfReplaceAll]), Value);
end;

function TryIntList(const S: string; out List: TIntArray): Boolean;
var
  Parts: TStringArray;
  I: Integer;
begin
  Parts := PyStr.Split(S, ',');
  List := nil;
  SetLength(List, Length(Parts));
  for I := 0 to High(Parts) do
    if not TryPyInt(Parts[I], List[I]) then
      Exit(False);
  Result := True;
end;

function TryWeekday(const S: string; out Day: Integer): Boolean;
var
  I: Integer;
begin
  Day := cNone;
  for I := 0 to 6 do
    if S = DayName(I) then
    begin
      Day := I;
      Exit(True);
    end;
  Result := False;
end;

{ Two ways to specify this: +1MO or MO(+1) }
function TryWeekdays(const S: string; out List: TWeekdayArray): Boolean;
var
  Parts: TStringArray;
  I, P: Integer;
  Number, Name: string;
begin
  Result := False;
  Parts := PyStr.Split(S, ',');
  List := nil;
  SetLength(List, Length(Parts));
  for I := 0 to High(Parts) do
  begin
    List[I].N := 0;
    P := Pos('(', Parts[I]);
    if P > 0 then
    begin
      { If it's of the form TH(+1), etc. }
      Name := Copy(Parts[I], 1, P - 1);
      Number := Copy(Parts[I], P + 1, Length(Parts[I]));
      P := Pos('(', Number);
      if P > 0 then
        Number := Copy(Number, 1, P - 1);
      Delete(Number, Length(Number), 1);
      if not TryPyInt(Number, List[I].N) or (List[I].N = 0) then
        Exit;
    end
    else
    begin
      { If it's of the form +1MO }
      P := 1;
      while (P < Length(Parts[I])) and (Parts[I][P] in ['+', '-',
        '0'..'9']) do
        Inc(P);
      Number := Copy(Parts[I], 1, P - 1);
      Name := Copy(Parts[I], P, Length(Parts[I]));
      if (Number <> '') and (not TryPyInt(Number, List[I].N) or
        (List[I].N = 0)) then
        Exit;
    end;
    if not TryWeekday(Name, List[I].Day) then
      Exit;
  end;
  Result := True;
end;

type
  TRuleText = class
  private
    FOpts: TRRuleStrOptions;
    { the names in TZID=...: as they are }
    FTzNames: TStringArray;
    function ParserOptions: TParserOptions;
    function ParseRule(const Line: string; Cache: Boolean): TRRule;
    procedure SetPart(var Opts: TRRuleOptions; const Name, Value: string);
    procedure FindTzNames(const S: string);
    function DateValues(const Value: string;
      const Parms: array of string): TDateTimeTzArray;
  public
    constructor Create(const Opts: TRRuleStrOptions);
    function Parse(S: string): TRecurrence;
  end;

constructor TRuleText.Create(const Opts: TRRuleStrOptions);
begin
  inherited Create;
  FOpts := Opts;
  if FOpts.Compatible then
  begin
    FOpts.ForceSet := True;
    FOpts.Unfold := True;
  end;
end;

function TRuleText.ParserOptions: TParserOptions;
begin
  Result := DateParser.Options;
  Result.IgnoreTz := FOpts.IgnoreTz;
  Result.TzInfos := FOpts.TzInfos;
end;

{ the _handle_ methods }
procedure TRuleText.SetPart(var Opts: TRRuleOptions; const Name,
  Value: string);
var
  Ok: Boolean;
  I: Integer;
begin
  Ok := True;
  case Name of
    'FREQ':
    begin
      Ok := False;
      for I := YEARLY to SECONDLY do
        if FreqNames[I] = Value then
        begin
          Opts.Freq := I;
          Ok := True;
        end;
    end;
    'INTERVAL': Ok := TryPyInt(Value, Opts.Interval);
    'COUNT': Ok := TryPyInt(Value, Opts.Count);
    'UNTIL':
      try
        Opts.UntilDate := DateParser.Parse(Value, ParserOptions);
        Opts.HasUntil := True;
      except
        on EDateTimeError do
          Ok := False;
      end;
    'WKST': Ok := TryWeekday(Value, Opts.WkSt);
    'BYDAY', 'BYWEEKDAY': Ok := TryWeekdays(Value, Opts.ByWeekday);
    'BYSETPOS': Ok := TryIntList(Value, Opts.BySetPos);
    'BYMONTH': Ok := TryIntList(Value, Opts.ByMonth);
    'BYMONTHDAY': Ok := TryIntList(Value, Opts.ByMonthDay);
    'BYYEARDAY': Ok := TryIntList(Value, Opts.ByYearDay);
    'BYEASTER': Ok := TryIntList(Value, Opts.ByEaster);
    'BYWEEKNO': Ok := TryIntList(Value, Opts.ByWeekNo);
    'BYHOUR': Ok := TryIntList(Value, Opts.ByHour);
    'BYMINUTE': Ok := TryIntList(Value, Opts.ByMinute);
    'BYSECOND': Ok := TryIntList(Value, Opts.BySecond);
    else StrError('unknown parameter ''' + Name + '''');
  end;
  if not Ok then
    StrError('invalid ''' + Name + ''': ' + Value);
end;

{ the text of a tuple that has more or less than two parts }
procedure CheckPair(const Parts: TStringArray);
begin
  if Length(Parts) > 2 then
    StrError('too many values to unpack (expected 2)');
  if Length(Parts) < 2 then
    StrError(Format('not enough values to unpack (expected 2, got %d)',
      [Length(Parts)]));
end;

{ _parse_rfc_rrule }
function TRuleText.ParseRule(const Line: string; Cache: Boolean): TRRule;
var
  Value: string;
  Parts, Pair: TStringArray;
  Opts: TRRuleOptions;
  I: Integer;
begin
  Value := Line;
  if Pos(':', Line) > 0 then
  begin
    Pair := PyStr.Split(Line, ':');
    CheckPair(Pair);
    if Pair[0] <> 'RRULE' then
      StrError('unknown parameter name');
    Value := Pair[1];
  end;
  Opts := RRule.Options(cNone);
  Opts.HasDtStart := FOpts.HasDtStart;
  Opts.DtStart := FOpts.DtStart;
  Opts.Cache := Cache;
  Parts := PyStr.Split(Value, ';');
  for I := 0 to High(Parts) do
  begin
    Pair := PyStr.Split(Parts[I], '=');
    CheckPair(Pair);
    SetPart(Opts, UpperCase(Pair[0]), UpperCase(Pair[1]));
  end;
  if Opts.Freq = cNone then
    { a TypeError in Python }
    StrError('missing a required argument: ''freq''');
  Result := TRRule.Create(Opts);
end;

{ re.findall('TZID=([^:]+):', S) }
procedure TRuleText.FindTzNames(const S: string);
var
  P, Stop: Integer;
begin
  FTzNames := nil;
  P := Pos('TZID=', S);
  while P > 0 do
  begin
    Inc(P, 5);
    Stop := PosEx(':', S, P);
    if Stop = 0 then
      Exit;
    if Stop > P then
      Insert(Copy(S, P, Stop - P), FTzNames, Length(FTzNames));
    P := PosEx('TZID=', S, Stop);
  end;
end;

{ _parse_date_value }
function TRuleText.DateValues(const Value: string;
  const Parms: array of string): TDateTimeTzArray;
var
  I, J, N: Integer;
  Tz: TTzInfo;
  Found: Boolean;
  Name: string;
  Dates: TStringArray;
  DT: TDateTimeTz;
begin
  Tz := nil;
  Found := False;
  for I := 0 to High(Parms) do
    if PyStr.StartsWith(Parms[I], 'TZID=') then
    begin
      Name := Copy(Parms[I], RPos('TZID=', Parms[I]) + 5, Length(Parms[I]));
      for J := High(FTzNames) downto 0 do
        if PyStr.Upper(FTzNames[J]) = Name then
        begin
          if FOpts.TzIds <> nil then
            Tz := FOpts.TzIds(FTzNames[J])
          else
            Tz := DateUtilTz.GetTz(FTzNames[J]);
          Break;
        end;
    end
    { RFC 5445 3.8.2.4: The VALUE parameter is optional, but may be found
      only once. }
    else if (Parms[I] <> 'VALUE=DATE-TIME') and
      (Parms[I] <> 'VALUE=DATE') then
      StrError('unsupported parm: ' + Parms[I])
    else
    begin
      if Found then
        StrError('Duplicate value parameter found in: ' + Parms[I]);
      Found := True;
    end;
  Result := nil;
  N := 0;
  Dates := PyStr.Split(Value, ',');
  for I := 0 to High(Dates) do
  begin
    DT := DateParser.Parse(Dates[I], ParserOptions);
    if Tz <> nil then
    begin
      if DT.Tz <> nil then
        StrError('DTSTART/EXDATE specifies multiple timezone');
      DT.Tz := Tz;
    end;
    AppendDate(Result, N, DT);
  end;
  SetLength(Result, N);
end;

{ _parse_rfc }
function TRuleText.Parse(S: string): TRecurrence;
var
  Lines, Parms, Rules, ExRules, Dates: TStringArray;
  ExDates, Values, RDates: TDateTimeTzArray;
  I, J, P: Integer;
  Line, Name, Value: string;
  RuleSet: TRRuleSet;
begin
  FindTzNames(S);
  S := PyStr.Upper(S);
  if PyStr.Strip(S) = '' then
    StrError('empty string');
  if FOpts.Unfold then
  begin
    Lines := PyStr.SplitLines(S);
    I := 0;
    while I < Length(Lines) do
    begin
      Line := PyStr.RStrip(Lines[I]);
      if Line = '' then
        Delete(Lines, I, 1)
      else if (I > 0) and (Line[1] = ' ') then
      begin
        Lines[I - 1] := Lines[I - 1] + Copy(Line, 2, Length(Line));
        Delete(Lines, I, 1);
      end
      else
        Inc(I);
    end;
  end
  else
    Lines := PyStr.Split(S);
  if not FOpts.ForceSet and (Length(Lines) = 1) and ((Pos(':', S) = 0) or
    PyStr.StartsWith(S, 'RRULE:')) then
    Exit(ParseRule(Lines[0], FOpts.Cache));
  Rules := nil;
  ExRules := nil;
  Dates := nil;
  ExDates := nil;
  for I := 0 to High(Lines) do
  begin
    P := Pos(':', Lines[I]);
    Name := 'RRULE';
    Value := Lines[I];
    if P > 0 then
    begin
      Name := Copy(Lines[I], 1, P - 1);
      Value := Copy(Lines[I], P + 1, Length(Lines[I]));
    end;
    Parms := PyStr.Split(Name, ';');
    Name := Parms[0];
    Delete(Parms, 0, 1);
    case Name of
      'RRULE':
      begin
        for J := 0 to High(Parms) do
          { Experimental random vendor features; safe to ignore }
          if not PyStr.StartsWith(Parms[J], 'X-') then
            StrError('unsupported RRULE parm: ' + Parms[J]);
        Insert(Value, Rules, Length(Rules));
      end;
      'RDATE':
      begin
        for J := 0 to High(Parms) do
          if Parms[J] <> 'VALUE=DATE-TIME' then
            StrError('unsupported RDATE parm: ' + Parms[J]);
        Insert(Value, Dates, Length(Dates));
      end;
      'EXRULE':
      begin
        if Parms <> nil then
          StrError('unsupported EXRULE parm: ' + Parms[0]);
        Insert(Value, ExRules, Length(ExRules));
      end;
      'EXDATE':
      begin
        { not Insert of the whole array: FPC 3.2.4 for Windows makes an
          access violation from it }
        Values := DateValues(Value, Parms);
        for J := 0 to High(Values) do
          Insert(Values[J], ExDates, Length(ExDates));
      end;
      'DTSTART':
      begin
        Values := DateValues(Value, Parms);
        if Length(Values) <> 1 then
          StrError('Multiple DTSTART values specified:' + Value);
        FOpts.DtStart := Values[0];
        FOpts.HasDtStart := True;
      end;
      else StrError('unsupported property: ' + Name);
    end;
  end;
  if not FOpts.ForceSet and (Length(Rules) <= 1) and (Dates = nil) and
    (ExRules = nil) and (ExDates = nil) then
  begin
    if Rules = nil then
      { an IndexError in Python }
      StrError('list index out of range');
    Exit(ParseRule(Rules[0], FOpts.Cache));
  end;
  RuleSet := TRRuleSet.Create(FOpts.Cache);
  try
    for I := 0 to High(Rules) do
      RuleSet.RRule(ParseRule(Rules[I], False));
    for I := 0 to High(Dates) do
    begin
      RDates := DateValues(Dates[I], []);
      for J := 0 to High(RDates) do
        RuleSet.RDate(RDates[J]);
    end;
    for I := 0 to High(ExRules) do
      RuleSet.ExRule(ParseRule(ExRules[I], False));
    for I := 0 to High(ExDates) do
      RuleSet.ExDate(ExDates[I]);
    if FOpts.Compatible and FOpts.HasDtStart then
      RuleSet.RDate(FOpts.DtStart);
  except
    RuleSet.Free;
    raise;
  end;
  Result := RuleSet;
end;

function StrOptions: TRRuleStrOptions;
begin
  Result.HasDtStart := False;
  Result.DtStart := DateTimeTz.Make(1, 1, 1);
  Result.Cache := False;
  Result.Unfold := False;
  Result.ForceSet := False;
  Result.Compatible := False;
  Result.IgnoreTz := False;
  Result.TzIds := nil;
  Result.TzInfos := nil;
end;

function RRuleStr(const S: string): TRecurrence;
begin
  Result := RRuleStr(S, StrOptions);
end;

function RRuleStr(const S: string; const DtStart: TDateTimeTz): TRecurrence;
var
  Opts: TRRuleStrOptions;
begin
  Opts := StrOptions;
  Opts.HasDtStart := True;
  Opts.DtStart := DtStart;
  Result := RRuleStr(S, Opts);
end;

function RRuleStr(const S: string;
  const Opts: TRRuleStrOptions): TRecurrence;
var
  Parser: TRuleText;
begin
  Parser := TRuleText.Create(Opts);
  try
    Result := Parser.Parse(S);
  finally
    Parser.Free;
  end;
end;

end.
