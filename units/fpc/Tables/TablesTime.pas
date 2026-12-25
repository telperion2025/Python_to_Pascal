unit TablesTime;

{ TablesTime - time series on the unit Tables: shifting, running totals,
  ranks, moving windows, date ranges, resampling, filling gaps and as-of
  merging.

  Own infrastructure, following pandas 2.2 where a pandas operation of
  the same purpose exists. The rules in the header of Tables hold here
  too. In particular there is no index, so the date column is named where
  pandas would use a DatetimeIndex.

  Most operations take Keys, the columns that tell one series from
  another, as df.groupby(Keys)[col].shift() does. [] means that the table
  is one series. Rows with a missing key get missing values. The rows of a
  series are used in the order of the table; sort it by date first.

  Frequencies are pandas offset names with an optional number in front:
    us ms s min h D       fixed spans of time (T, H and S also)
    B                     Monday to Friday
    W, W-SUN .. W-SAT     weeks that end on that day (W is W-SUN)
    MS QS YS              start of the month, quarter, year
    ME QE YE              end of it (M, Q, Y and A also)
  A span, such as the size of a window, is a fixed one.

  Differences from pandas:
    - TablePctChange never fills gaps first (fill_method=None).
    - Windows are computed anew for each row, so that no rounding error
      is carried along; the time grows with the size of the window.
    - Exponential weights give no variance of a single value; rounding
      sometimes makes it 0 in pandas.
    - A window function gets the values that are present.
    - TableResample leaves out rows without a date, and takes the edges
      (Closed, LabelAt) only for fixed spans; the others have those of
      pandas: closed and labelled on the right for W, ME, QE and YE, on
      the left for B, MS, QS and YS.
    - TableFloorDates also takes the frequencies that are no fixed span
      and then gives the first day of the period, as
      .dt.to_period(...).dt.start_time does.
    - TableMergeAsOf takes the last of equal right rows (as pandas) and
      needs both tables sorted by the On column.

  Not here: time zones, holidays, quarters and years that end in another
  month, spline and polynomial interpolation except the cubic spline.

  Goldens: src/tables_goldens.py (pandas 2.2.3). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Tables;

type
  TTableCumulative = (cuSum, cuProduct, cuMax, cuMin);
  TTableRankMethod = (rkAverage, rkMin, rkMax, rkFirst, rkDense);
  TTableInterpolation = (inLinear, inNearest, inCubicSpline);
  TTableEdge = (teDefault, teLeft, teRight);
  TTableDirection = (diBackward, diForward, diNearest);

  { What a moving window holds. Make one with TableWindow,
    TableTimeWindow or TableExpanding, then change fields. }
  TTableWindow = record
    Size: Integer;               { rows; MaxInt = all rows so far }
    Step: Integer;               { every Step-th row back, normally 1 }
    Span: string;                { instead of Size: a span of time }
    DateCol: string;             { with Span }
    MinPeriods: Integer;         { values needed; -1 = as pandas }
    Center: Boolean;             { with Size }
    Keys: TTableStringData;
    Q: Double;                   { gaQuantile }
    Func: TTableAggFunc;         { gaCustom }
  end;

  { Exponential weights, made with one of the TableEwm functions }
  TTableEwm = record
    Alpha: Double;
    Adjust: Boolean;             { normally True }
    IgnoreMissing: Boolean;      { normally False }
    MinPeriods: Integer;         { normally 0 }
    Keys: TTableStringData;
  end;

{ ---- Neighbouring rows ---- }
{ .shift(Periods), any kind of column }
procedure TableShift(var T: TTable; const NewName, ColName: string;
  Periods: Integer; const Keys: array of string);
{ .diff(Periods); dates give durations }
procedure TableDiff(var T: TTable; const NewName, ColName: string;
  Periods: Integer; const Keys: array of string);
{ .pct_change(Periods, fill_method=None) }
procedure TablePctChange(var T: TTable; const NewName, ColName: string;
  Periods: Integer; const Keys: array of string);
{ .cumsum(), .cumprod(), .cummax(), .cummin() }
procedure TableCumulate(var T: TTable; const NewName, ColName: string;
  What: TTableCumulative; const Keys: array of string);
{ .groupby(Keys).cumcount(): 0, 1, 2 ... }
procedure TableCumCount(var T: TTable; const NewName: string;
  const Keys: array of string);
{ .rank(method=, ascending=, pct=) of numbers or dates }
procedure TableRank(var T: TTable; const NewName, ColName: string;
  Method: TTableRankMethod; Ascending, Percent: Boolean;
  const Keys: array of string);

{ ---- Moving windows ---- }
{ rolling(Size) }
function TableWindow(Size: Integer): TTableWindow;
{ rolling(Span, on=DateCol): the rows later than Span before the row }
function TableTimeWindow(const Span, DateCol: string): TTableWindow;
{ expanding(MinPeriods) }
function TableExpanding(MinPeriods: Integer = 1): TTableWindow;
{ Agg is gaSum, gaMean, gaMin, gaMax, gaCount, gaMedian, gaStd, gaVar,
  gaSkew, gaKurtosis, gaQuantile or gaCustom. }
procedure TableRolling(var T: TTable; const NewName, ColName: string;
  const Window: TTableWindow; Agg: TGroupAgg); overload;
procedure TableRolling(var T: TTable; const NewName, ColName: string;
  Size: Integer; Agg: TGroupAgg); overload;
{ rolling(...).rank(pct=Percent): the rank of the row in its window }
procedure TableRollingRank(var T: TTable; const NewName, ColName: string;
  const Window: TTableWindow; Percent: Boolean = False);
{ rolling(...).cov(other) and .corr(other) }
procedure TableRollingCov(var T: TTable; const NewName, ColA, ColB: string;
  const Window: TTableWindow);
procedure TableRollingCorr(var T: TTable; const NewName, ColA, ColB: string;
  const Window: TTableWindow);

{ ewm(alpha=), ewm(span=), ewm(com=), ewm(halflife=) }
function TableEwmAlpha(Alpha: Double): TTableEwm;
function TableEwmSpan(Span: Double): TTableEwm;
function TableEwmCom(Com: Double): TTableEwm;
function TableEwmHalfLife(HalfLife: Double): TTableEwm;
{ Agg is gaMean, gaVar or gaStd. }
procedure TableEwmApply(var T: TTable; const NewName, ColName: string;
  const Weights: TTableEwm; Agg: TGroupAgg);

{ ---- Dates ---- }
{ A table with one tckDate column. pd.date_range(Start, Stop, freq=) and
  pd.date_range(Start, periods=, freq=) }
function TableDateRange(const Name, Start, Stop, Freq: string): TTable;
  overload;
function TableDateRange(const Name, Start: string; Periods: Integer;
  const Freq: string): TTable; overload;
{ .dt.floor(Freq), or the first day of the period }
procedure TableFloorDates(var T: TTable; const NewName, DateCol,
  Freq: string);
{ df[col] + pd.Timedelta(Span); Span may start with '-' }
procedure TableAddTime(var T: TTable; const NewName, DateCol, Span: string);

{ ---- Regular series ---- }
{ df.groupby(Keys).resample(Freq, on=DateCol).agg(Specs): columns Keys,
  DateCol and those of Specs, a row for every period from the first to the
  last. In periods without rows sums and counts are 0, the rest missing. }
function TableResample(const T: TTable; const DateCol, Freq: string;
  const Specs: TTableAggs; const Keys: array of string;
  Closed: TTableEdge = teDefault; LabelAt: TTableEdge = teDefault): TTable;
{ .resample(Freq).ohlc(): the columns open, high, low and close }
function TableResampleOhlc(const T: TTable; const DateCol, ColName,
  Freq: string; const Keys: array of string): TTable;
{ df.set_index(DateCol).asfreq(Freq): exactly the dates of the frequency,
  missing values where the table has no such date }
function TableAsFreq(const T: TTable; const DateCol, Freq: string;
  const Keys: array of string): TTable;
{ .interpolate(method=): fills gaps after the first value; behind the last
  one inLinear repeats it and inNearest fills nothing }
procedure TableInterpolate(var T: TTable; const NewName, ColName: string;
  Method: TTableInterpolation; const Keys: array of string);
{ .interpolate(method='time') }
procedure TableInterpolateTime(var T: TTable; const NewName, ColName,
  DateCol: string; const Keys: array of string);
{ pd.merge_asof(Left, Right, on=OnCol, by=By, direction=, tolerance=,
  allow_exact_matches=): each left row with the nearest right row. OnCol
  holds dates (Tolerance is a span) or numbers (Tolerance is a number). }
function TableMergeAsOf(const Left, Right: TTable; const OnCol: string;
  const By: array of string; Direction: TTableDirection = diBackward;
  const Tolerance: string = ''; AllowExact: Boolean = True): TTable;

implementation

uses
  Math;

const
  cMicrosPerSecond = 1000000;

type
  TNumbers = array of Double;

  TFreqKind = (fkSpan, fkBusiness, fkWeek, fkMonths);
  TFreq = record
    Kind: TFreqKind;
    N: Integer;                  { the number in front }
    Micros: Int64;               { fkSpan: N included }
    WeekEnd: Integer;            { fkWeek: the last day, Monday = 0 }
    Months: Integer;             { fkMonths: 1, 3 or 12 }
    AtEnd: Boolean;              { dates are the last day of the period }
  end;

{ ---- Columns ---- }

{ all missing, so only the rows with a result have to be written }
function FloatColumn(const Name: string; N: Integer): TTableColumn;
var
  I: Integer;
begin
  Result := Default(TTableColumn);
  Result.Name := Name;
  Result.Kind := tckFloat;
  SetLength(Result.Data, N);
  for I := 0 to N - 1 do
    Result.Data[I] := TableNaN;
end;

function IntsColumn(const Name: string; Kind: TTableColumnKind;
  const Ints: TTableIntData): TTableColumn;
begin
  Result := Default(TTableColumn);
  Result.Name := Name;
  Result.Kind := Kind;
  Result.Ints := Ints;
end;

{ the column Name, which must hold dates }
function DateColumn(const T: TTable; const Name: string): TTableColumn;
  { entry point }
begin
  Result := TableColumnOf(T, Name);
  if Result.Kind <> tckDate then
    raise ETableError.CreateFmt('column ''%s'' is %s, not date',
      [Name, TableKindName(Result.Kind)]);
end;

{ The rows of each series }
function SeriesRows(const T: TTable;
  const Keys: array of string): TTableRowGroups;
var
  I: Integer;
begin
  { with keys each group is a series of its own; rows with a missing key
    belong to none and get missing results }
  if Length(Keys) > 0 then
    Exit(TableGroupRows(T, Keys));
  Result := nil;
  SetLength(Result, 1, TableRowCount(T));
  for I := 0 to High(Result[0]) do
    Result[0][I] := I;
end;

{ ---- Neighbouring rows ---- }

{ For each row the one Periods before it in its series, or -1 }
function EarlierRows(const T: TTable; Periods: Integer;
  const Keys: array of string): TTableRowIndex;
var
  Series: TTableRowGroups;
  G, I: Integer;
  From: Int64;
begin
  Series := SeriesRows(T, Keys);
  Result := nil;
  SetLength(Result, TableRowCount(T));
  for I := 0 to High(Result) do
    Result[I] := -1;
  for G := 0 to High(Series) do
    for I := 0 to High(Series[G]) do
    begin
      { as Int64, since Periods may be negative and large }
      From := Int64(I) - Periods;
      { behind the end when Periods is negative }
      if (From >= 0) and (From <= High(Series[G])) then
        Result[Series[G][I]] := Series[G][From];
    end;
end;

{ a column of another table under a new name }
procedure PutAs(var T: TTable; const Source: TTable; const SourceCol,
  NewName: string);
var
  C: TTableColumn;
begin
  C := TableColumnOf(Source, SourceCol);
  C.Name := NewName;
  TablePutColumn(T, C);
end;

procedure TableShift(var T: TTable; const NewName, ColName: string;
  Periods: Integer; const Keys: array of string);
var
  One: TTable;
begin
  One := TableSelectColumns(T, [ColName]);
  { a row number of -1 gives a missing value }
  One := TableTakeRows(One, EarlierRows(T, Periods, Keys));
  PutAs(T, One, ColName, NewName);
end;

{ The column 'now' of ColName and 'before', the same shifted }
function NowAndBefore(const T: TTable; const ColName: string;
  Periods: Integer; const Keys: array of string): TTable;
var
  C: TTableColumn;
  Rows: TTableRowIndex;
begin
  Rows := EarlierRows(T, Periods, Keys);
  C := TableColumnOf(T, ColName);
  if not (C.Kind in [tckFloat, tckInt, tckDate, tckDuration]) then
    raise ETableError.CreateFmt('column ''%s'' is %s, not numeric',
      [ColName, TableKindName(C.Kind)]);
  Result := TableCreate;
  C.Name := 'now';
  TablePutColumn(Result, C);
  { the rows moved; 'before' has the kind that the gaps demand }
  Result := TableTakeRows(Result, Rows);
  TableRenameColumn(Result, 'now', 'before');
  TablePutColumn(Result, C);
end;

procedure TableDiff(var T: TTable; const NewName, ColName: string;
  Periods: Integer; const Keys: array of string);
var
  Both: TTable;
begin
  Both := NowAndBefore(T, ColName, Periods, Keys);
  TableAddComputedColumn(Both, 'r', 'now', 'before', toSub);
  if TableColumnKindOf(Both, 'r') = tckInt then
    { pandas gives float even when nothing is missing }
    TableConvert(Both, 'r', tckFloat);
  PutAs(T, Both, 'r', NewName);
end;

procedure TablePctChange(var T: TTable; const NewName, ColName: string;
  Periods: Integer; const Keys: array of string);
var
  Both: TTable;
begin
  Both := NowAndBefore(T, ColName, Periods, Keys);
  { now / before - 1; a division by zero gives infinity or NaN }
  TableAddComputedColumn(Both, 'q', 'now', 'before', toDiv);
  TableAddScaledColumn(Both, 'r', 'q', toSub, 1.0);
  PutAs(T, Both, 'r', NewName);
end;

procedure TableCumulate(var T: TTable; const NewName, ColName: string;
  What: TTableCumulative; const Keys: array of string);
var
  C, N: TTableColumn;
  Series: TTableRowGroups;
  Done: TTableMask = nil;
  X: TTableColumnData;
  G, I, R: Integer;
  Whole: Int64;
  Total: Double;
  Started: Boolean;
begin
  C := TableColumnOf(T, ColName);
  X := TableColumnValues(T, ColName);
  Series := SeriesRows(T, Keys);
  N := FloatColumn(NewName, Length(X));
  SetLength(N.Ints, Length(X));
  SetLength(Done, Length(X));
  for G := 0 to High(Series) do
  begin
    Started := False;
    Total := 0.0;
    Whole := 0;
    for I := 0 to High(Series[G]) do
    begin
      R := Series[G][I];
      { a gap keeps its place as a missing value, and the sum goes on behind
        it }
      if TableIsNaN(X[R]) then
        Continue;
      { whole numbers are added up exactly, in Int64 }
      if C.Kind = tckInt then
      begin
        if not Started then
          { the first value of a series starts the total, so no neutral
            element is needed }
          Whole := C.Ints[R]
        else
          case What of
            cuSum: Whole := Whole + C.Ints[R];
            cuProduct: Whole := Whole * C.Ints[R];
            cuMax: Whole := Max(Whole, C.Ints[R]);
          else
            Whole := Min(Whole, C.Ints[R]);
          end;
        N.Ints[R] := Whole;
      end
      else
      begin
        if not Started then
          Total := X[R]
        else
          case What of
            cuSum: Total := Total + X[R];
            cuProduct: Total := Total * X[R];
            cuMax: Total := Max(Total, X[R]);
          else
            Total := Min(Total, X[R]);
          end;
        N.Data[R] := Total;
      end;
      Started := True;
      Done[R] := True;
    end;
  end;
  if C.Kind = tckInt then
  begin
    N.Kind := tckInt;
    for R := 0 to High(Done) do
      { a row without a result makes the column float; for an int column that
        is a row with a missing key }
      if not Done[R] then
        N.Kind := tckFloat;
    if N.Kind = tckInt then
      N.Data := nil
    else
      for R := 0 to High(Done) do
        if Done[R] then
          N.Data[R] := N.Ints[R];
  end;
  if N.Kind = tckFloat then
    N.Ints := nil;
  TablePutColumn(T, N);
end;

procedure TableCumCount(var T: TTable; const NewName: string;
  const Keys: array of string);
var
  Series: TTableRowGroups;
  Counts: TTableIntData = nil;
  N: TTableColumn;
  G, I, Seen: Integer;
begin
  Series := SeriesRows(T, Keys);
  SetLength(Counts, TableRowCount(T));
  Seen := 0;
  for G := 0 to High(Series) do
    for I := 0 to High(Series[G]) do
    begin
      { counted from 0 }
      Counts[Series[G][I]] := I;
      Inc(Seen);
    end;
  { every row belongs to a series, so the column can be int }
  if Seen = Length(Counts) then
    N := IntsColumn(NewName, tckInt, Counts)
  else
  begin                                  { rows with a missing key }
    N := FloatColumn(NewName, Length(Counts));
    for G := 0 to High(Series) do
      for I := 0 to High(Series[G]) do
        N.Data[Series[G][I]] := I;
  end;
  TablePutColumn(T, N);
end;

{ The values to order by: numbers, or the microseconds of dates }
function OrderValues(const T: TTable; const ColName: string): TNumbers;
var
  C: TTableColumn;
  R: Integer;
begin
  C := TableColumnOf(T, ColName);
  if not (C.Kind in [tckDate, tckDuration]) then
    { raises for text; bool counts as 0 and 1 }
    Exit(TNumbers(TableColumnValues(T, ColName)));
  Result := nil;
  SetLength(Result, Length(C.Ints));
  for R := 0 to High(Result) do
    if C.Ints[R] = cTableMissing then
      Result[R] := TableNaN
    else
      Result[R] := C.Ints[R];
end;

procedure TableRank(var T: TTable; const NewName, ColName: string;
  Method: TTableRankMethod; Ascending, Percent: Boolean;
  const Keys: array of string);
var
  Series: TTableRowGroups;
  Part: TTable;
  Rows: TTableIntData = nil;
  X: TNumbers;
  C, N: TTableColumn;
  G, I, K, First, Last, Count, Distinct: Integer;
  Rank, Den: Double;
begin
  X := OrderValues(T, ColName);
  Series := SeriesRows(T, Keys);
  N := FloatColumn(NewName, Length(X));
  for G := 0 to High(Series) do
  begin
    C := FloatColumn('x', Length(Series[G]));
    Rows := nil;
    SetLength(Rows, Length(Series[G]));
    Count := 0;
    for I := 0 to High(Rows) do
    { one series at a time: its values with the numbers of their rows }
    begin
      Rows[I] := Series[G][I];
      C.Data[I] := X[Rows[I]];
      if not TableIsNaN(C.Data[I]) then
        Inc(Count);
    end;
    Part := TableCreate;
    TablePutColumn(Part, C);
    TableAddIntColumn(Part, 'row', Rows);
    { stable, missing values last }
    Part := TableSortBy(Part, 'x', Ascending);
    C := TableColumnOf(Part, 'x');
    Rows := TableColumnOf(Part, 'row').Ints;
    First := 0;
    Distinct := 0;
    { the values present are the first Count rows, in order. First and Last
      bound a run of equal values }
    while First < Count do
    begin
      Last := First;
      { the end of the run }
      while (Last + 1 < Count) and (C.Data[Last + 1] = C.Data[First]) do
        Inc(Last);
      Inc(Distinct);
      for I := First to Last do
      begin
        case Method of
          { the mean of the places First + 1 to Last + 1 }
          rkAverage: Rank := (First + Last) / 2 + 1;
          rkMin: Rank := First + 1;
          rkMax: Rank := Last + 1;
          { in order of appearance, as the sort is stable }
          rkFirst: Rank := I + 1;
        { rkDense: the ranks have no gaps after equal values }
        else
          Rank := Distinct;
        end;
        N.Data[Rows[I]] := Rank;
      end;
      First := Last + 1;
    end;
    { as a share of the values present, or of the highest rank for rkDense }
    if Percent then
    begin
      Den := Count;
      if Method = rkDense then
        Den := Distinct;
      for K := 0 to Count - 1 do
        N.Data[Rows[K]] := N.Data[Rows[K]] / Den;
    end;
  end;
  TablePutColumn(T, N);
end;

{ ---- Frequencies ---- }

{ X div N, rounded down }
function FloorDiv(X, N: Int64): Int64;
begin
  Result := X div N;
  { div rounds towards zero, so a negative inexact quotient is one too high }
  if (X mod N <> 0) and ((X < 0) <> (N < 0)) then
    Dec(Result);
end;

function ParseFreq(const Text: string): TFreq;  { entry point }
const
  cDays: array[0..6] of string = ('MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT',
    'SUN');
var
  P, I: Integer;
  Name: string;

  { lengths that are always the same }
  procedure Span(Micros: Int64);
  begin
    Result.Kind := fkSpan;
    Result.Micros := Micros * Result.N;
  end;

  { periods of the calendar, whose length varies }
  procedure Months(Count: Integer; AtEnd: Boolean);
  begin
    Result.Kind := fkMonths;
    Result.Months := Count;
    Result.AtEnd := AtEnd;
  end;

begin
  Result := Default(TFreq);
  P := 1;
  while (P <= Length(Text)) and (Text[P] in ['0'..'9']) do
    Inc(P);
  { no number means 1; a number too long to read gives 0 and is refused below
    }
  Result.N := StrToIntDef(Copy(Text, 1, P - 1), Ord(P = 1));
  Name := Copy(Text, P);
  if Result.N < 1 then
    { this also refuses the number 0 }
    raise ETableError.CreateFmt('invalid frequency ''%s''', [Text]);
  case Name of
    'us': Span(1);
    'ms': Span(1000);
    's', 'S': Span(cMicrosPerSecond);
    'min', 'T': Span(60 * cMicrosPerSecond);
    'h', 'H': Span(Int64(3600) * cMicrosPerSecond);
    'D', 'd': Span(cTableDay);
    { Monday to Friday }
    'B': Result.Kind := fkBusiness;
    'MS': Months(1, False);
    'QS': Months(3, False);
    'YS', 'AS': Months(12, False);
    { both the names of pandas 2.2 and the older ones, which it replaced }
    'ME', 'M': Months(1, True);
    'QE', 'Q': Months(3, True);
    'YE', 'Y', 'A': Months(12, True);
  else
    { only weeks are left }
    Result.Kind := fkWeek;
    Result.AtEnd := True;
    Result.WeekEnd := -1;
    if Name = 'W' then
      { a plain W ends on Sunday }
      Result.WeekEnd := 6;
    for I := 0 to 6 do
      if Name = 'W-' + cDays[I] then
        Result.WeekEnd := I;
    if Result.WeekEnd < 0 then
      raise ETableError.CreateFmt('invalid frequency ''%s''', [Text]);
  end;
end;

{ for windows and tolerances, where a month has no fixed length }
{ A fixed span in microseconds }
function ParseSpan(const Text: string): Int64;
var
  F: TFreq;
begin
  F := ParseFreq(Text);
  if F.Kind <> fkSpan then
    raise ETableError.CreateFmt('''%s'' is not a fixed span of time',
      [Text]);
  Result := F.Micros;
end;

{ Days count from 1970-01-01, a Thursday. The number of the period of F,
  taken with N = 1, that holds the day; a weekend belongs to the business
  day before it. }
function PeriodOf(const F: TFreq; Day: Int64): Int64;
var
  Monday, Rest: Int64;
  Y, M, D: Word;
begin
  case F.Kind of
    fkBusiness:
      begin
        { Day + 3 counts from Monday 1969-12-29; Rest is the day of the week,
          Monday 0 }
        Monday := FloorDiv(Day + 3, 7);
        Rest := Day + 3 - Monday * 7;
        { five business days a week; Saturday and Sunday fall to Friday }
        Result := Monday * 5 + Min(Rest, 4);
      end;
    { weeks that end on WeekEnd; the shift makes the day after WeekEnd the
      first of the next one }
    fkWeek: Result := FloorDiv(Day + 3 + 6 - F.WeekEnd, 7);
  else
    DecodeDate(TableMicrosToDateTime(Day * cTableDay), Y, M, D);
    { months since the year 0, in blocks of 1, 3 or 12 }
    Result := FloorDiv(Y * 12 + M - 1, F.Months);
  end;
end;

{ the first day of the period, the inverse of PeriodOf }
function PeriodStart(const F: TFreq; Period: Int64): Int64;
var
  Month: Int64;
begin
  case F.Kind of
    fkBusiness: Result := FloorDiv(Period, 5) * 7 +
      (Period - FloorDiv(Period, 5) * 5) - 3;
    fkWeek: Result := Period * 7 - 3 - 6 + F.WeekEnd;
  else
    Month := Period * F.Months;
    Result := TableDateMicros(Month div 12, Month mod 12 + 1, 1)
      div cTableDay;
  end;
end;

{ The day that stands for the period in a date range }
function PeriodDay(const F: TFreq; Period: Int64): Int64;
begin
  if F.AtEnd then
    { the day before the next period starts }
    Result := PeriodStart(F, Period + 1) - 1
  else
    Result := PeriodStart(F, Period);
end;

{ The first period whose day is not before Day }
function FirstPeriod(const F: TFreq; Day: Int64): Int64;
begin
  Result := PeriodOf(F, Day);
  { a start in the middle of a month moves on to the next first of a month }
  if PeriodDay(F, Result) < Day then
    Inc(Result);
end;

{ Dates of F from Start: up to Stop, or Periods of them if that is >= 0 }
function RangeDates(const F: TFreq; Start, Stop: Int64;
  Periods: Integer): TTableIntData;
var
  Count: Integer;
  Clock, Period, Value: Int64;
begin
  Result := nil;
  Count := 0;
  { the time of day of Start is kept for all dates of a calendar frequency }
  Clock := Start - FloorDiv(Start, cTableDay) * cTableDay;
  Period := 0;
  Value := Start;
  if F.Kind <> fkSpan then
  begin
    Period := FirstPeriod(F, FloorDiv(Start, cTableDay));
    Value := PeriodDay(F, Period) * cTableDay + Clock;
  end;
  { Periods is -1 when Stop decides }
  while (Count < Periods) or ((Periods < 0) and (Value <= Stop)) do
  begin
    if Count = Length(Result) then
      SetLength(Result, Count * 2 + 16);
    Result[Count] := Value;
    Inc(Count);
    if F.Kind = fkSpan then
      Value := Value + F.Micros
    else
    begin
      { every N-th period; the numbers of the periods stand next to one
        another, whatever their length }
      Period := Period + F.N;
      Value := PeriodDay(F, Period) * cTableDay + Clock;
    end;
  end;
  SetLength(Result, Count);
end;

function ParseDate(const S: string): Int64;
begin
  if not TableTryParseDate(S, Result) then
    raise ETableError.CreateFmt('''%s'' is not an ISO date', [S]);
end;

function TableDateRange(const Name, Start, Stop, Freq: string): TTable;
var
  C: TTableColumn;
begin
  { -1: up to and including Stop }
  C := IntsColumn(Name, tckDate, RangeDates(ParseFreq(Freq),
    ParseDate(Start), ParseDate(Stop), -1));
  Result := TableCreate;
  TablePutColumn(Result, C);
end;

function TableDateRange(const Name, Start: string; Periods: Integer;
  const Freq: string): TTable;
var
  C: TTableColumn;
begin
  if Periods < 0 then
    raise ETableError.CreateFmt('invalid number of periods: %d', [Periods]);
  C := IntsColumn(Name, tckDate, RangeDates(ParseFreq(Freq),
    ParseDate(Start), 0, Periods));
  Result := TableCreate;
  TablePutColumn(Result, C);
end;

procedure TableFloorDates(var T: TTable; const NewName, DateCol,
  Freq: string);
var
  C, N: TTableColumn;
  F: TFreq;
  R: Integer;
begin
  C := DateColumn(T, DateCol);
  F := ParseFreq(Freq);
  { a period of several months or weeks would need an agreed start }
  if (F.Kind <> fkSpan) and (F.N <> 1) then
    raise ETableError.CreateFmt('cannot floor to ''%s''', [Freq]);
  N := IntsColumn(NewName, tckDate, Copy(C.Ints, 0, Length(C.Ints)));
  for R := 0 to High(N.Ints) do
    if N.Ints[R] <> cTableMissing then
      if F.Kind = fkSpan then
        { multiples of the span since 1970-01-01 }
        N.Ints[R] := FloorDiv(N.Ints[R], F.Micros) * F.Micros
      else
        N.Ints[R] := PeriodStart(F, PeriodOf(F,
          FloorDiv(N.Ints[R], cTableDay))) * cTableDay;
  TablePutColumn(T, N);
end;

procedure TableAddTime(var T: TTable; const NewName, DateCol, Span: string);
var
  C, N: TTableColumn;
  Micros: Int64;
  R: Integer;
begin
  C := DateColumn(T, DateCol);
  { a minus in front moves the dates back }
  if Copy(Span, 1, 1) = '-' then
    Micros := -ParseSpan(Copy(Span, 2))
  else
    Micros := ParseSpan(Span);
  N := IntsColumn(NewName, tckDate, Copy(C.Ints, 0, Length(C.Ints)));
  for R := 0 to High(N.Ints) do
    if N.Ints[R] <> cTableMissing then
      { the marker for a missing date is no number and is left alone }
      N.Ints[R] := N.Ints[R] + Micros;
  TablePutColumn(T, N);
end;

{ ---- Moving windows ---- }

{ a window of Size rows that ends at the current one; it must be full to give
  a result }
function TableWindow(Size: Integer): TTableWindow;
begin
  Result := Default(TTableWindow);
  Result.Size := Size;
  Result.Step := 1;
  { -1: as many values as the window has rows, or one for a window of time }
  Result.MinPeriods := -1;
  { the median, should a quantile be asked for }
  Result.Q := 0.5;
end;

{ the rows less than Span before the current one, however many there are }
function TableTimeWindow(const Span, DateCol: string): TTableWindow;
begin
  Result := TableWindow(0);
  Result.Span := Span;
  Result.DateCol := DateCol;
end;

function TableExpanding(MinPeriods: Integer): TTableWindow;
begin
  { a window without a left end: all rows so far }
  Result := TableWindow(MaxInt);
  Result.MinPeriods := MinPeriods;
end;

type
  { Gives the rows of the window for each row of each series }
  TWindowScan = record
    Window: TTableWindow;
    Series: TTableRowGroups;
    Dates: TTableIntData;        { with a span }
    Span: Int64;
    Needed: Integer;
    G, I: Integer;               { the current series and place in it }
    Row: Integer;                { its row in the table }
    First: Integer;              { with a span: the first place }
    Rows: TTableRowIndex;        { the window, Count of them, latest first }
    Count: Integer;
  end;

procedure StartScan(out Scan: TWindowScan; const T: TTable;
  const Window: TTableWindow);  { entry point }
var
  G, I: Integer;
  Dates: TTableIntData;
begin
  Scan := Default(TWindowScan);
  Scan.Window := Window;
  Scan.Series := SeriesRows(T, Window.Keys);
  Scan.G := 0;
  { before the first row; NextWindow steps first }
  Scan.I := -1;
  Scan.Needed := Window.MinPeriods;
  if Window.Step < 1 then
    raise ETableError.Create('the step of a window must be at least 1');
  if Window.Span = '' then
  begin
    if Window.Size < 0 then
      raise ETableError.Create('window must be an integer 0 or greater');
    { the default of rolling() for a number of rows: all of them }
    if Scan.Needed < 0 then
      Scan.Needed := Window.Size;
    if Scan.Needed > Window.Size then
      raise ETableError.CreateFmt('min_periods %d must be <= window %d',
        [Scan.Needed, Window.Size]);
    { the middle of an endless window does not exist }
    if Window.Center and (Window.Size = MaxInt) then
      raise ETableError.Create('an expanding window has no centre');
    Exit;
  end;
  if Window.Center or (Window.Step <> 1) then
    raise ETableError.Create(
      'a window of time cannot be centred or have a step');
  { the default for a window of time }
  if Scan.Needed < 0 then
    Scan.Needed := 1;
  Scan.Span := ParseSpan(Window.Span);
  Scan.Dates := DateColumn(T, Window.DateCol).Ints;
  Dates := Scan.Dates;
  { the scan only moves forward, so the dates must not go back within a
    series. Equal dates are fine }
  for G := 0 to High(Scan.Series) do
    for I := 0 to High(Scan.Series[G]) do
      if (Dates[Scan.Series[G][I]] = cTableMissing) or (I > 0) and
        (Dates[Scan.Series[G][I]] < Dates[Scan.Series[G][I - 1]]) then
        raise ETableError.CreateFmt('column ''%s'' must be sorted, ' +
          'without missing dates', [Window.DateCol]);
end;

{ moves on to the next row; False after the last one }
function NextWindow(var Scan: TWindowScan): Boolean;
var
  Place, Last, Left: Integer;
begin
  Inc(Scan.I);
  { skips to the next series, passing over empty ones }
  while (Scan.G <= High(Scan.Series)) and
    (Scan.I > High(Scan.Series[Scan.G])) do
  begin
    Inc(Scan.G);
    Scan.I := 0;
    Scan.First := 0;
  end;
  Result := Scan.G <= High(Scan.Series);
  if not Result then
    Exit;
  { enough for the largest window of this series }
  if Length(Scan.Rows) < Length(Scan.Series[Scan.G]) then
    SetLength(Scan.Rows, Length(Scan.Series[Scan.G]));
  Scan.Row := Scan.Series[Scan.G][Scan.I];
  Scan.Count := 0;
  Place := Scan.I;
  Last := 0;
  Left := Scan.Window.Size;
  if Scan.Window.Span <> '' then
  begin
    { the window is open on the left: a row exactly Span ago is out. First
      never has to go back, so the scan takes linear time }
    while Scan.Dates[Scan.Series[Scan.G][Scan.First]] <=
      Scan.Dates[Scan.Row] - Scan.Span do
      Inc(Scan.First);
    Last := Scan.First;
    { the rows from First on, without a limit to their number }
    Left := MaxInt;
  end
  else if Scan.Window.Center then
    { half of the window lies behind the current row; of an even size the
      larger half lies before }
    Place := Place + (Left - 1) div 2 * Scan.Window.Step;
  { from the latest row back }
  while (Left > 0) and (Place >= Last) do
  begin
    { a centred window reaches past the end of the series }
    if Place <= High(Scan.Series[Scan.G]) then
    begin
      Scan.Rows[Scan.Count] := Scan.Series[Scan.G][Place];
      Inc(Scan.Count);
    end;
    Dec(Left);
    { with a step only every Step-th row belongs to the window }
    Place := Place - Scan.Window.Step;
  end;
end;

procedure TableRolling(var T: TTable; const NewName, ColName: string;
  const Window: TTableWindow; Agg: TGroupAgg);  { entry point }
var
  Scan: TWindowScan;
  X: TTableColumnData;
  Values: TTableColumnData = nil;
  N: TTableColumn;
  I, K: Integer;
begin
  { the others are not in rolling() of pandas either }
  if not (Agg in [gaSum, gaMean, gaMin, gaMax, gaCount, gaMedian, gaStd,
    gaVar, gaSkew, gaKurtosis, gaQuantile, gaCustom]) then
    raise ETableError.Create('no such aggregate for a moving window');
  if (Agg = gaCustom) and (Window.Func = nil) then
    raise ETableError.Create('gaCustom needs a function');
  X := TableColumnValues(T, ColName);
  StartScan(Scan, T, Window);
  N := FloatColumn(NewName, Length(X));
  while NextWindow(Scan) do
  begin
    SetLength(Values, Scan.Count);
    K := 0;
    { in the order of the rows, which a custom function may rely on; missing
      values are left out }
    for I := Scan.Count - 1 downto 0 do
      if not TableIsNaN(X[Scan.Rows[I]]) then
      begin
        Values[K] := X[Scan.Rows[I]];
        Inc(K);
      end;
    SetLength(Values, K);
    if Agg = gaCount then
    begin                                { counts rows for MinPeriods }
      if Scan.Count >= Scan.Needed then
        N.Data[Scan.Row] := K;
    end
    { too few values: the result stays missing }
    else if K >= Scan.Needed then
      if Agg <> gaCustom then
        N.Data[Scan.Row] := TableAggregate(Values, Agg, Window.Q)
      { a custom function never gets an empty list }
      else if K > 0 then
        N.Data[Scan.Row] := Window.Func(Values);
  end;
  TablePutColumn(T, N);
end;

procedure TableRolling(var T: TTable; const NewName, ColName: string;
  Size: Integer; Agg: TGroupAgg);
begin
  TableRolling(T, NewName, ColName, TableWindow(Size), Agg);
end;

{ the rank of the current value among those of its window, 1 for the lowest }
procedure TableRollingRank(var T: TTable; const NewName, ColName: string;
  const Window: TTableWindow; Percent: Boolean);
var
  Scan: TWindowScan;
  X: TTableColumnData;
  N: TTableColumn;
  I, Below, Equal, Present: Integer;
  V: Double;
begin
  { the current value is not the last one there, and pandas ranks the last }
  if Window.Center then
    raise ETableError.Create('no rank in a centred window');
  X := TableColumnValues(T, ColName);
  StartScan(Scan, T, Window);
  N := FloatColumn(NewName, Length(X));
  while NextWindow(Scan) do
  begin
    { a missing value has no rank }
    if TableIsNaN(X[Scan.Row]) then
      Continue;
    Below := 0;
    Equal := 0;
    Present := 0;
    for I := 0 to Scan.Count - 1 do
    begin
      V := X[Scan.Rows[I]];
      if TableIsNaN(V) then
        Continue;
      Inc(Present);
      if V < X[Scan.Row] then
        Inc(Below)
      else if V = X[Scan.Row] then
        Inc(Equal);
    end;
    if (Present = 0) or (Present < Scan.Needed) then
      Continue;
    { equal values share the mean of their places }
    V := Below + (Equal + 1) / 2;
    if Percent then
      V := V / Present;
    N.Data[Scan.Row] := V;
  end;
  TablePutColumn(T, N);
end;

{ each window is added up anew: slower than updating sums, but without the
  rounding errors that pile up }
procedure RollingPair(var T: TTable; const NewName, ColA, ColB: string;
  const Window: TTableWindow; Correlation: Boolean);
var
  Scan: TWindowScan;
  A, B: TTableColumnData;
  N: TTableColumn;
  I, R, Count: Integer;
  MeanA, MeanB, DA, DB, SAB, SAA, SBB: Double;
begin
  A := TableColumnValues(T, ColA);
  B := TableColumnValues(T, ColB);
  StartScan(Scan, T, Window);
  N := FloatColumn(NewName, Length(A));
  while NextWindow(Scan) do
  begin
    Count := 0;
    MeanA := 0.0;
    MeanB := 0.0;
    for I := 0 to Scan.Count - 1 do
    begin
      R := Scan.Rows[I];
      { only rows in which both columns have a value }
      if TableIsNaN(A[R]) or TableIsNaN(B[R]) then
        Continue;
      Inc(Count);
      MeanA := MeanA + A[R];
      MeanB := MeanB + B[R];
    end;
    { the sample covariance needs two pairs }
    if (Count < 2) or (Count < Scan.Needed) then
      Continue;
    MeanA := MeanA / Count;
    MeanB := MeanB / Count;
    SAB := 0.0;
    SAA := 0.0;
    SBB := 0.0;
    for I := 0 to Scan.Count - 1 do
    begin
      R := Scan.Rows[I];
      if TableIsNaN(A[R]) or TableIsNaN(B[R]) then
        Continue;
      DA := A[R] - MeanA;
      DB := B[R] - MeanB;
      SAB := SAB + DA * DB;
      SAA := SAA + DA * DA;
      SBB := SBB + DB * DB;
    end;
    if not Correlation then
      { divided by n - 1, as pandas does }
      N.Data[Scan.Row] := SAB / (Count - 1)
    { a constant window has no correlation and stays missing }
    else if (SAA > 0.0) and (SBB > 0.0) then
      N.Data[Scan.Row] := SAB / (Sqrt(SAA) * Sqrt(SBB));
  end;
  TablePutColumn(T, N);
end;

procedure TableRollingCov(var T: TTable; const NewName, ColA, ColB: string;
  const Window: TTableWindow);
begin
  RollingPair(T, NewName, ColA, ColB, Window, False);
end;

procedure TableRollingCorr(var T: TTable; const NewName, ColA, ColB: string;
  const Window: TTableWindow);
begin
  RollingPair(T, NewName, ColA, ColB, Window, True);
end;

{ ---- Exponential weights ---- }

{ the weight of the newest value; the other three routines work it out from
  another measure }
function TableEwmAlpha(Alpha: Double): TTableEwm;  { entry point }
begin
  if (Alpha <= 0.0) or (Alpha > 1.0) then
    raise ETableError.Create('alpha must satisfy: 0 < alpha <= 1');
  Result := Default(TTableEwm);
  Result.Alpha := Alpha;
  Result.Adjust := True;
end;

function TableEwmSpan(Span: Double): TTableEwm;  { entry point }
begin
  if Span < 1.0 then
    raise ETableError.Create('span must satisfy: span >= 1');
  { alpha = 2 / (span + 1), so that the weights lie on average as far back as
    in a window of Span rows }
  Result := TableEwmAlpha(2.0 / (Span + 1.0));
end;

function TableEwmCom(Com: Double): TTableEwm;  { entry point }
begin
  if Com < 0.0 then
    raise ETableError.Create('comass must satisfy: comass >= 0');
  { alpha = 1 / (1 + com) }
  Result := TableEwmAlpha(1.0 / (1.0 + Com));
end;

function TableEwmHalfLife(HalfLife: Double): TTableEwm;  { entry point }
begin
  if HalfLife <= 0.0 then
    raise ETableError.Create('halflife must satisfy: halflife > 0');
  { after HalfLife rows a weight has fallen to a half }
  Result := TableEwmAlpha(1.0 - Exp(Ln(0.5) / HalfLife));
end;

{ The mean and the variance of one series, as the loops ewm and ewmcov of
  pandas compute them }
procedure EwmSeries(const Rows: TTableRowIndex; const X: TTableColumnData;
  const W: TTableEwm; Agg: TGroupAgg; var N: TTableColumn);
var
  I, Seen: Integer;
  Decay, NewWeight, OldWeight, Total, Squares, Mean, OldMean, Cov, V,
    Sum: Double;
  Present: Boolean;
begin
  { what is left of a weight after one row }
  Decay := 1.0 - W.Alpha;
  NewWeight := 1.0;
  if not W.Adjust then
    { with Adjust the weights are 1, 1-a, (1-a)^2, ... and divided by their
      sum; without it the mean is (1-a) old + a new }
    NewWeight := W.Alpha;
  { OldWeight is the sum of the weights in the mean; Total and Squares are the
    sums of the weights and of their squares, for the correction of the
    variance }
  OldWeight := 1.0;
  Total := 1.0;
  Squares := 1.0;
  Mean := 0.0;
  Cov := 0.0;
  Seen := 0;
  for I := 0 to High(Rows) do
  begin
    V := X[Rows[I]];
    Present := not TableIsNaN(V);
    if Present and (Seen = 0) then
      Mean := V
    { a missing value ages the older ones too, unless IgnoreMissing }
    else if (Seen > 0) and (Present or not W.IgnoreMissing) then
    begin
      Total := Total * Decay;
      Squares := Squares * Decay * Decay;
      OldWeight := OldWeight * Decay;
      if Present then
      begin
        OldMean := Mean;
        Sum := OldWeight + NewWeight;
        { leave the mean of equal values alone, so that it does not drift by
          rounding }
        if Mean <> V then
          Mean := (OldWeight * OldMean + NewWeight * V) / Sum;
        { the spread around the new mean: the old one moved by the shift of
          the mean, plus the new value's part }
        Cov := (OldWeight * (Cov + Sqr(OldMean - Mean)) +
          NewWeight * Sqr(V - Mean)) / Sum;
        Total := Total + NewWeight;
        Squares := Squares + NewWeight * NewWeight;
        OldWeight := Sum;
        { scale back so that the weights of the past add up to 1 }
        if not W.Adjust then
        begin
          Total := Total / OldWeight;
          Squares := Squares / (OldWeight * OldWeight);
          OldWeight := 1.0;
        end;
      end;
    end;
    if Present then
      Inc(Seen);
    if (Seen = 0) or (Seen < W.MinPeriods) then
      Continue;
    if Agg = gaMean then
      N.Data[Rows[I]] := Mean
    { one value has no variance }
    else if (Seen > 1) and (Total * Total - Squares > 0.0) then
    begin
      { the factor corrects the bias, as n / (n - 1) does for equal weights }
      V := Total * Total / (Total * Total - Squares) * Cov;
      if Agg = gaStd then
        V := Sqrt(V);
      N.Data[Rows[I]] := V;
    end;
  end;
end;

procedure TableEwmApply(var T: TTable; const NewName, ColName: string;
  const Weights: TTableEwm; Agg: TGroupAgg);  { entry point }
var
  Series: TTableRowGroups;
  X: TTableColumnData;
  N: TTableColumn;
  G: Integer;
begin
  if not (Agg in [gaMean, gaVar, gaStd]) then
    raise ETableError.Create('exponential weights give mean, var and std');
  X := TableColumnValues(T, ColName);
  Series := SeriesRows(T, Weights.Keys);
  N := FloatColumn(NewName, Length(X));
  { every series starts afresh }
  for G := 0 to High(Series) do
    EwmSeries(Series[G], X, Weights, Agg, N);
  TablePutColumn(T, N);
end;

{ ---- Regular series ---- }

{ The periods of one series, counted from its first one }
type
  TBins = record
    Freq: TFreq;
    Origin: Int64;               { fkSpan: midnight of the first day;
                                   else the number of the first period }
    ClosedRight, LabelRight: Boolean;
  end;

{ the number of the bin that Date falls into; bin 0 starts at Origin }
function BinOf(const B: TBins; Date: Int64): Int64;
begin
  if B.Freq.Kind = fkSpan then
  begin
    { the bins include their right edge: round up instead of down, and count
      from 0 }
    if B.ClosedRight then
      Exit(-FloorDiv(B.Origin - Date, B.Freq.Micros) - 1);
    Exit(FloorDiv(Date - B.Origin, B.Freq.Micros));
  end;
  Result := PeriodOf(B.Freq, FloorDiv(Date, cTableDay)) - B.Origin;
  { with dates at the end of a period a bin of several periods ends with the
    one that names it, so the first period is a bin of its own }
  if B.ClosedRight then
    Result := -FloorDiv(-Result, B.Freq.N)
  else
    Result := FloorDiv(Result, B.Freq.N);
end;

{ the date shown for the bin }
function BinDate(const B: TBins; Bin: Int64): Int64;
begin
  if B.Freq.Kind = fkSpan then
    Result := B.Origin + (Bin + Ord(B.LabelRight)) * B.Freq.Micros
  else
    Result := PeriodDay(B.Freq, B.Origin + Bin * B.Freq.N) * cTableDay;
end;

{ weeks and the ends of months, quarters and years are closed and labelled on
  the right, all others on the left }
function MakeBins(const Freq: string; Closed, LabelAt: TTableEdge): TBins;
begin
  Result.Origin := 0;
  Result.Freq := ParseFreq(Freq);
  if (Result.Freq.Kind <> fkSpan) and
    ((Closed <> teDefault) or (LabelAt <> teDefault)) then
    raise ETableError.CreateFmt('no choice of edges with ''%s''', [Freq]);
  Result.ClosedRight := Result.Freq.AtEnd or (Closed = teRight);
  Result.LabelRight := Result.Freq.AtEnd or (LabelAt = teRight);
end;

{ One row for each series and date: the keys, taken from the first row of
  the series, and the dates of that series. }
function KeysAndDates(const T: TTable; const DateCol: string;
  const Keys: array of string; const Series: TTableRowGroups;
  const Dates: array of TTableIntData): TTable;
var
  Rows: TTableRowIndex = nil;
  All: TTableIntData = nil;
  C: TTableColumn;
  G, I, N: Integer;
begin
  N := 0;
  for G := 0 to High(Dates) do
    N := N + Length(Dates[G]);
  SetLength(Rows, N);
  SetLength(All, N);
  N := 0;
  for G := 0 to High(Dates) do
    for I := 0 to High(Dates[G]) do
    begin
      { any row of the series has its keys }
      Rows[N] := Series[G][0];
      All[N] := Dates[G][I];
      Inc(N);
    end;
  Result := TableCreate;
  if Length(Keys) > 0 then
  begin
    Result := TableSelectColumns(T, Keys);
    Result := TableTakeRows(Result, Rows);
  end;
  C := IntsColumn(DateCol, tckDate, All);
  TablePutColumn(Result, C);
end;

{ the keys with the date column behind them }
function WithDate(const Keys: array of string;
  const DateCol: string): TTableStringData;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Keys) + 1);
  for I := 0 to High(Keys) do
  begin
    if Keys[I] = DateCol then
      raise ETableError.Create('the date column cannot be a key');
    Result[I] := Keys[I];
  end;
  Result[High(Result)] := DateCol;
end;

function TableResample(const T: TTable; const DateCol, Freq: string;
  const Specs: TTableAggs; const Keys: array of string;
  Closed, LabelAt: TTableEdge): TTable;
var
  Bins: TBins;
  Used, Grouped: TTable;
  Series: TTableRowGroups;
  Dates: array of TTableIntData = nil;
  C, Labels: TTableColumn;
  By: TTableStringData;
  G, I: Integer;
  First, Last, Day: Int64;
  Kind: TTableColumnKind;
  Name: string;
begin
  Bins := MakeBins(Freq, Closed, LabelAt);
  By := WithDate(Keys, DateCol);
  { rows without a date or without a key take no part }
  Used := TableDropMissing(T, By);
  C := DateColumn(Used, DateCol);
  Labels := IntsColumn(DateCol, tckDate, Copy(C.Ints, 0, Length(C.Ints)));
  Series := SeriesRows(Used, Keys);
  SetLength(Dates, Length(Series));
  for G := 0 to High(Series) do
  begin
    if Length(Series[G]) = 0 then
      Continue;
    { the dates need not be in order, so look for the first and the last }
    First := High(Int64);
    Last := Low(Int64);
    for I := 0 to High(Series[G]) do
    begin
      First := Min(First, C.Ints[Series[G][I]]);
      Last := Max(Last, C.Ints[Series[G][I]]);
    end;
    Day := FloorDiv(First, cTableDay);
    if Bins.Freq.Kind = fkSpan then
      { fixed spans count from midnight of the first day, like
        origin='start_day' }
      Bins.Origin := Day * cTableDay
    else
      Bins.Origin := PeriodOf(Bins.Freq, Day);
    { from here on First and Last are numbers of bins }
    First := BinOf(Bins, First);
    Last := BinOf(Bins, Last);
    { one row for each bin, also for those without data }
    SetLength(Dates[G], Last - First + 1);
    for I := 0 to High(Dates[G]) do
      Dates[G][I] := BinDate(Bins, First + I);
    for I := 0 to High(Series[G]) do
      { each row gets the label of its bin }
      Labels.Ints[Series[G][I]] :=
        Dates[G][BinOf(Bins, C.Ints[Series[G][I]]) - First];
  end;
  Result := KeysAndDates(Used, DateCol, Keys, Series, Dates);
  { the values are aggregated under the labels, except the dates
    themselves, which may be asked for as well }
  { a name that is still free for the labels }
  Name := DateCol + ' ';
  while TableFindColumn(Used, Name) >= 0 do
    Name := Name + ' ';
  Labels.Name := Name;
  TablePutColumn(Used, Labels);
  By[High(By)] := Name;
  Grouped := TableGroupAggList(Used, By, Specs);
  { the date column of the result takes the same name for the merge }
  Labels := TableColumnOf(Result, DateCol);
  TableDropColumn(Result, DateCol);
  Labels.Name := Name;
  TablePutColumn(Result, Labels);
  { a left join keeps the bins without data; their values are missing }
  Result := TableMerge(Result, Grouped, By, jkLeft);
  { an empty bin has the sum 0 and the count 0. The gaps had turned int
    columns into float, so they are converted back }
  for I := 0 to High(Specs) do
    if Specs[I].Agg in [gaSum, gaCount, gaSize, gaNUnique] then
    begin
      { the columns after the keys are the aggregates, in the order of Specs }
      C := Grouped.Columns[Length(By) + I];
      Kind := C.Kind;
      { the empty sum of durations stays missing }
      if TableColumnKindOf(Result, C.Name) = tckDuration then
        Continue;
      TableFillMissing(Result, C.Name, 0.0);
      TableConvert(Result, C.Name, Kind);
    end;
  TableRenameColumn(Result, Name, DateCol);
end;

{ open, high, low and close, the bars of a price chart }
function TableResampleOhlc(const T: TTable; const DateCol, ColName,
  Freq: string; const Keys: array of string): TTable;
var
  Specs: TTableAggs;
begin
  Specs := nil;
  TableAggAdd(Specs, ColName, gaFirst, 'open');
  TableAggAdd(Specs, ColName, gaMax, 'high');
  TableAggAdd(Specs, ColName, gaMin, 'low');
  TableAggAdd(Specs, ColName, gaLast, 'close');
  Result := TableResample(T, DateCol, Freq, Specs, Keys);
end;

function TableAsFreq(const T: TTable; const DateCol, Freq: string;
  const Keys: array of string): TTable;
var
  F: TFreq;
  Used: TTable;
  C: TTableColumn;
  By: TTableStringData;
  Series: TTableRowGroups;
  Dates: array of TTableIntData = nil;
  G, I: Integer;
  First, Last: Int64;
begin
  F := ParseFreq(Freq);
  By := WithDate(Keys, DateCol);
  Used := TableDropMissing(T, By);
  { a date can have one row only, or the result would be ambiguous }
  if MaskAny(TableDuplicated(Used, By)) then
    raise ETableError.CreateFmt('column ''%s'' holds a date twice',
      [DateCol]);
  C := DateColumn(Used, DateCol);
  Series := SeriesRows(Used, Keys);
  SetLength(Dates, Length(Series));
  for G := 0 to High(Series) do
  begin
    if Length(Series[G]) = 0 then
      Continue;
    First := High(Int64);
    Last := Low(Int64);
    for I := 0 to High(Series[G]) do
    begin
      First := Min(First, C.Ints[Series[G][I]]);
      Last := Max(Last, C.Ints[Series[G][I]]);
    end;
    { the dates between the first and the last one of the series }
    Dates[G] := RangeDates(F, First, Last, -1);
  end;
  Result := KeysAndDates(Used, DateCol, Keys, Series, Dates);
  { rows whose date is not one of F are dropped; dates without a row have
    missing values }
  Result := TableMerge(Result, Used, By, jkLeft);
end;

{ Fills the gaps of Y between its known places X, which are sorted. Of
  several values at one place the last one counts, as in np.interp. }
procedure FillLinear(const X: TNumbers; var Y: TNumbers);
var
  I, K, Before, First, Known: Integer;
begin
  { what lies before the first value is not filled }
  First := 0;
  while (First <= High(Y)) and TableIsNaN(Y[First]) do
    Inc(First);
  Known := -1;
  { at equal places the last value replaces the others, and gaps there take it
    directly }
  for I := High(Y) downto First do
    if not TableIsNaN(Y[I]) then
    begin
      if (Known < 0) or (X[I] <> X[Known]) then
        Known := I;
    end
    else if (Known >= 0) and (X[I] = X[Known]) then
      Y[I] := Y[Known];
  { the straight line between the neighbours; X[I] > X[Before], or there would
    be no gap left between them }
  Before := -1;
  for I := 0 to High(Y) do
    if not TableIsNaN(Y[I]) then
    begin
      if Before >= 0 then
        for K := Before + 1 to I - 1 do
          Y[K] := Y[Before] + (Y[I] - Y[Before]) / (X[I] - X[Before]) *
            (X[K] - X[Before]);
      Before := I;
    end;
  { behind the last value the line is not continued: the value stays }
  if Before >= 0 then
    for K := Before + 1 to High(Y) do
      Y[K] := Y[Before];
end;

{ by the number of rows; gaps before the first and after the last value stay }
procedure FillNearest(var Y: TNumbers);
var
  I, K, Before: Integer;
begin
  Before := -1;
  for I := 0 to High(Y) do
    if not TableIsNaN(Y[I]) then
    begin
      if Before >= 0 then
        for K := Before + 1 to I - 1 do
          if K - Before <= I - K then    { the earlier one when halfway }
            Y[K] := Y[Before]
          else
            Y[K] := Y[I];
      Before := I;
    end;
end;

{ The cubic spline of scipy.interpolate.CubicSpline ('not-a-knot') through
  the known points, continued behind the last one }
procedure FillSpline(var Y: TNumbers);
var
  PX, PY, D, Lower, Diag, Upper, H, Slope: TNumbers;
  N, I, K: Integer;
  T0, T1, Factor, C2, C3: Double;
begin
  PX := nil;
  PY := nil;
  N := 0;
  SetLength(PX, Length(Y));
  SetLength(PY, Length(Y));
  { the known points, with the row numbers as places }
  for I := 0 to High(Y) do
    if not TableIsNaN(Y[I]) then
    begin
      PX[N] := I;
      PY[N] := Y[I];
      Inc(N);
    end;
  { nothing to fill }
  if N = Length(Y) then
    Exit;
  if N < 2 then
    raise ETableError.Create('a spline needs at least two values');
  H := nil;
  Slope := nil;
  D := nil;
  SetLength(H, N);
  SetLength(Slope, N);
  SetLength(D, N);
  { H is the distance of two neighbours, Slope the rise between them }
  for I := 0 to N - 2 do
  begin
    H[I] := PX[I + 1] - PX[I];
    Slope[I] := (PY[I + 1] - PY[I]) / H[I];
  end;
  { two points: a straight line. D holds the slope of the curve at each point
    }
  if N = 2 then
  begin
    D[0] := Slope[0];
    D[1] := Slope[0];
  end
  else if N = 3 then
  begin                                  { a parabola }
    { the second divided difference }
    C2 := (Slope[1] - Slope[0]) / (PX[2] - PX[0]);
    D[0] := Slope[0] - C2 * H[0];
    D[1] := Slope[0] + C2 * H[0];
    D[2] := Slope[1] + C2 * H[1];
  end
  else
  begin
    Lower := nil;
    Diag := nil;
    Upper := nil;
    SetLength(Lower, N);
    SetLength(Diag, N);
    SetLength(Upper, N);
    { the not-a-knot condition: the third derivative does not jump at the
      second and the last but one point }
    Diag[0] := H[1];
    Upper[0] := PX[2] - PX[0];
    D[0] := ((H[0] + 2.0 * Upper[0]) * H[1] * Slope[0] +
      H[0] * H[0] * Slope[1]) / Upper[0];
    { the second derivative has no jump at the inner points }
    for I := 1 to N - 2 do
    begin
      Lower[I] := H[I];
      Diag[I] := 2.0 * (H[I - 1] + H[I]);
      Upper[I] := H[I - 1];
      D[I] := 3.0 * (H[I] * Slope[I - 1] + H[I - 1] * Slope[I]);
    end;
    Diag[N - 1] := H[N - 3];
    Lower[N - 1] := PX[N - 1] - PX[N - 3];
    D[N - 1] := (H[N - 2] * H[N - 2] * Slope[N - 3] +
      (2.0 * Lower[N - 1] + H[N - 2]) * H[N - 3] * Slope[N - 2]) /
      Lower[N - 1];
    { a system with three diagonals: eliminate downwards, then solve upwards }
    for I := 1 to N - 1 do
    begin
      Factor := Lower[I] / Diag[I - 1];
      Diag[I] := Diag[I] - Factor * Upper[I - 1];
      D[I] := D[I] - Factor * D[I - 1];
    end;
    D[N - 1] := D[N - 1] / Diag[N - 1];
    for I := N - 2 downto 0 do
      D[I] := (D[I] - Upper[I] * D[I + 1]) / Diag[I];
  end;
  K := 0;
  { K is the piece that holds the row I; it moves on only }
  for I := 0 to High(Y) do
  begin
    { known rows, and those before the first point, stay }
    if not TableIsNaN(Y[I]) or (I < PX[0]) then
      Continue;
    { behind the last point the last piece is continued }
    while (K < N - 2) and (PX[K + 1] < I) do
      Inc(K);
    { the cubic in the distance from the left point, in Horner's form, from
      the values and slopes at both ends }
    T0 := I - PX[K];
    T1 := (D[K] + D[K + 1] - 2.0 * Slope[K]) / H[K];
    C2 := (Slope[K] - D[K]) / H[K] - T1;
    C3 := T1 / H[K];
    Y[I] := PY[K] + T0 * (D[K] + T0 * (C2 + T0 * C3));
  end;
end;

procedure Interpolate(var T: TTable; const NewName, ColName,
  DateCol: string; Method: TTableInterpolation;
  const Keys: array of string);
var
  Series: TTableRowGroups;
  Values: TTableColumnData;
  Dates: TNumbers = nil;
  X: TNumbers = nil;
  Y: TNumbers = nil;
  N: TTableColumn;
  G, I: Integer;
begin
  Values := TableColumnValues(T, ColName);
  Series := SeriesRows(T, Keys);
  { the date is the place, else the row number is; the other two methods
    always go by rows }
  if DateCol <> '' then
  begin
    DateColumn(T, DateCol);
    Dates := OrderValues(T, DateCol);
  end;
  N := FloatColumn(NewName, Length(Values));
  for G := 0 to High(Series) do
  begin
    SetLength(X, Length(Series[G]));
    SetLength(Y, Length(Series[G]));
    for I := 0 to High(Y) do
    begin
      Y[I] := Values[Series[G][I]];
      X[I] := I;
      if DateCol <> '' then
      begin
        X[I] := Dates[Series[G][I]];
        { the filling relies on places that do not go back }
        if TableIsNaN(X[I]) or (I > 0) and (X[I] < X[I - 1]) then
          raise ETableError.CreateFmt('column ''%s'' must be sorted, ' +
            'without missing dates', [DateCol]);
      end;
    end;
    case Method of
      inLinear: FillLinear(X, Y);
      inNearest: FillNearest(Y);
    else
      FillSpline(Y);
    end;
    for I := 0 to High(Y) do
      N.Data[Series[G][I]] := Y[I];
  end;
  TablePutColumn(T, N);
end;

procedure TableInterpolate(var T: TTable; const NewName, ColName: string;
  Method: TTableInterpolation; const Keys: array of string);
begin
  Interpolate(T, NewName, ColName, '', Method, Keys);
end;

{ straight lines over time: a gap of a day weighs more than one of an hour }
procedure TableInterpolateTime(var T: TTable; const NewName, ColName,
  DateCol: string; const Keys: array of string);
begin
  Interpolate(T, NewName, ColName, DateCol, inLinear, Keys);
end;

{ ---- As-of merging ---- }

{ The On values, checked for order }
{ numbers, or microseconds for dates }
function SortedOn(const T: TTable; const OnCol, Side: string): TNumbers;
  { entry point }
var
  R: Integer;
begin
  Result := OrderValues(T, OnCol);
  for R := 0 to High(Result) do
    if TableIsNaN(Result[R]) then
      raise ETableError.CreateFmt('Merge keys contain null values on %s side',
        [Side])
    else if (R > 0) and (Result[R] < Result[R - 1]) then
      raise ETableError.CreateFmt('%s keys must be sorted', [Side]);
end;

{ The place in Rows of the last right row before V (or at V if Exact), and
  of the first one after it }
procedure Neighbours(const Rows: TTableRowIndex; const Places: TNumbers;
  V: Double; Exact: Boolean; out Before, After: Integer);

  { how many rows are below V, or at most V }
  function CountBelow(AlsoEqual: Boolean): Integer;
  var
    Lowest, Highest, Middle: Integer;
  begin
    Lowest := 0;
    Highest := Length(Rows);
    { bisection }
    while Lowest < Highest do
    begin
      Middle := (Lowest + Highest) div 2;
      if (Places[Rows[Middle]] < V) or
        AlsoEqual and (Places[Rows[Middle]] = V) then
        Lowest := Middle + 1
      else
        Highest := Middle;
    end;
    Result := Lowest;
  end;

begin
  { one less than the count is the last such row; -1 when there is none }
  Before := CountBelow(Exact) - 1;
  { with Exact the first row at V or behind it, otherwise the first one behind
    it }
  After := CountBelow(not Exact);
  if After > High(Rows) then
    After := -1;
end;

function TableMergeAsOf(const Left, Right: TTable; const OnCol: string;
  const By: array of string; Direction: TTableDirection;
  const Tolerance: string; AllowExact: Boolean): TTable;
var
  LOn, ROn: TNumbers;
  LKeys, RKeys, Both: TTable;
  Groups: TTableRowGroups;
  Found: TTableRowIndex = nil;
  LRows, RRows: TTableRowIndex;
  Limit, V: Double;
  G, I, Before, After, Pick: Integer;
  Part: TTable;
  C: TTableColumn;
  IsDate, IsInt, Shared: Boolean;
  Whole: Int64;

  function Distance(Place: Integer): Double;
  begin
    Result := Abs(ROn[RRows[Place]] - V);
  end;

begin  { entry point }
  LOn := SortedOn(Left, OnCol, 'left');
  ROn := SortedOn(Right, OnCol, 'right');
  IsDate := TableColumnKindOf(Left, OnCol) = tckDate;
  if IsDate <> (TableColumnKindOf(Right, OnCol) = tckDate) then
    raise ETableError.CreateFmt('column ''%s'' is a date on one side only',
      [OnCol]);
  { no limit unless a tolerance is given }
  Limit := Infinity;
  if (Tolerance <> '') and IsDate then
    Limit := ParseSpan(Tolerance)
  else if (Tolerance <> '') and
    not TableTryParseNumber(Tolerance, Limit, IsInt, Whole) then
    raise ETableError.CreateFmt('invalid tolerance ''%s''', [Tolerance]);
  { series of both tables together, the right rows after the left ones }
  Both := TableCreate;
  if Length(By) > 0 then
  begin
    LKeys := TableSelectColumns(Left, By);
    RKeys := TableSelectColumns(Right, By);
    Both := TableConcat([LKeys, RKeys]);
    { missing keys match each other, as in pd.merge }
    Groups := TableGroupRows(Both, By, False);
  end
  else
  begin
    Groups := nil;
    { no keys: a single series }
    SetLength(Groups, 1, Length(LOn) + Length(ROn));
    for I := 0 to High(Groups[0]) do
      Groups[0][I] := I;
  end;
  SetLength(Found, Length(LOn));
  for G := 0 to High(Groups) do
  begin
    I := 0;
    { the rows are ascending, so the left ones come first }
    while (I < Length(Groups[G])) and (Groups[G][I] < Length(LOn)) do
      Inc(I);
    LRows := Copy(Groups[G], 0, I);
    RRows := Copy(Groups[G], I, Length(Groups[G]) - I);
    for I := 0 to High(RRows) do
      { numbers in Right }
      RRows[I] := RRows[I] - Length(LOn);
    for I := 0 to High(LRows) do
    begin
      V := LOn[LRows[I]];
      Neighbours(RRows, ROn, V, AllowExact, Before, After);
      case Direction of
        diBackward: Pick := Before;
        diForward: Pick := After;
      { diNearest: the earlier one wins when both are equally far }
      else
        Pick := Before;
        if (Before < 0) or (After >= 0) and
          (Distance(After) < Distance(Before)) then
          Pick := After;
      end;
      { too far away counts as not found }
      if (Pick >= 0) and (Distance(Pick) > Limit) then
        Pick := -1;
      if Pick >= 0 then
        Pick := RRows[Pick];
      Found[LRows[I]] := Pick;
    end;
  end;
  { a row of Right, or missing values, for every row of Left }
  Part := TableTakeRows(Right, Found);
  Result := TableCopy(Left);
  for I := 0 to High(Part.Columns) do
  begin
    C := Part.Columns[I];
    { the date and the keys are there already, with the values of Left }
    Shared := C.Name = OnCol;
    for G := 0 to High(By) do
      Shared := Shared or (By[G] = C.Name);
    if Shared then
      Continue;
    if TableFindColumn(Left, C.Name) >= 0 then
    begin
      TableRenameColumn(Result, C.Name, C.Name + '_x');
      C.Name := C.Name + '_y';
    end;
    TablePutColumn(Result, C);
  end;
end;

end.
