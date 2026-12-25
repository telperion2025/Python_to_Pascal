unit Tables;

{ Tables - column-oriented table / DataFrame (own infrastructure, M10).

  A table is a set of named columns with one row count. The operations
  follow pandas 2.2 wherever a pandas operation of the same purpose
  exists; the names and the argument lists are Pascal's own. Text work,
  CSV files, date formats and printing are in the unit TablesText.

  Column kinds (pandas dtype):
    tckFloat     float64, missing is NaN
    tckString    object holding str, missing is None/NaN
    tckInt       int64, cannot hold a missing value
    tckBool      bool; may hold missing values (pandas: object)
    tckDate      datetime64, microseconds since 1970-01-01, no time zone
    tckDuration  timedelta64, microseconds
    tckCategory  category, text categories only

  Rules that hold everywhere:
    - There is no index. Row labels are ordinary columns, so a result
      equals the pandas result after reset_index().
    - An operation that makes a missing value in a tckInt column turns
      the column into tckFloat, as pandas does.
    - Missing values sort last in both directions, never satisfy a
      comparison except "not equal", are skipped by reductions and
      dropped as group keys unless asked for otherwise.
    - A var parameter T is changed in place. A NewName that already
      exists is overwritten in its place, as df['x'] = ... does; only
      the TableAdd*Column procedures refuse a duplicate name.
    - Assigning a table shares the column storage. The setters of this
      unit copy a shared column first; writing to T.Columns[i].Data
      directly does not.

  Differences from pandas:
    - Group keys, categories and pivots cover the values that occur
      (observed=True). Categories are always text.
    - TableSortBy and TableValueCounts keep the order of equal rows
      (kind='stable'), and so do TableNLargest and TableNSmallest; the
      pandas defaults do not promise it.
    - TableSample draws as Python's random.Random(seed).sample does,
      not as NumPy does.
    - TableWideToLong returns the rows ordered by row, then suffix.
    - TablePivot and TableCrossTab leave out rows with missing keys.
      Pivots are always sorted by their keys.
    - Columns of unlike kinds (text and numbers) cannot be put into one
      column; convert one of them first.
    - The older reductions TableColumnMean/Min/Max raise on a column
      without values; the later ones (median, std, ...) return NaN.
    - TableJoin is the older single-key join: missing keys never match
      and duplicate right names gain '_right'. TableMerge is pd.merge.
    - A tckInt cell holds every Int64 but the lowest, -2^63. Whole
      numbers beyond that are float, where pandas goes on with uint64
      and text.
    - TableMerge keeps the documented order of an inner merge (that of
      the left rows) also where pandas 2.2 loses it, which it does when
      the result has as many rows as the left table.
    - A comparison with a number goes through float64, so integers
      above 2^53 are compared approximately.

  Time series (shifting, moving windows, resampling, date ranges) are in
  the unit TablesTime. Not here yet: row labels, MultiIndex columns, time
  zones. Excel files are in the unit ExcelX.

  Goldens: src/tables_goldens.py (pandas 2.2.3), and the older values
  in the test runner from a pure-Python reference run.

  AArch64: do not pass two table-returning calls to one routine, see
  docs/STYLE.md. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, NDArray, Json, RandomX;

type
  ETableError = class(EArgumentException);
  TTableColumnData = array of Double;
  TTableStringData = array of string;
  TTableIntData = array of Int64;
  TTableMask = array of Boolean;
  { Row numbers; -1 stands for "no row" and gives a missing value. }
  TTableRowIndex = array of Integer;
  TTableRowGroups = array of TTableRowIndex;
  TTableColumnKind = (tckFloat, tckString, tckInt, tckBool, tckDate,
    tckDuration, tckCategory);
  TTableColumnKinds = set of TTableColumnKind;

  TTableColumn = record
    Name: string;
    Kind: TTableColumnKind;
    Data: TTableColumnData;      { tckFloat }
    Text: TTableStringData;      { tckString }
    Null: TTableMask;            { tckString: missing cells; nil = none }
    Ints: TTableIntData;         { the other kinds; cTableMissing = missing,
                                   a tckCategory cell indexes Categories }
    Categories: TTableStringData;
    Ordered: Boolean;            { tckCategory }
  end;

  TTable = record
    Columns: array of TTableColumn;
    RowCount: Integer;
  end;

  TTableOp = (toAdd, toSub, toMul, toDiv);
  TTableCompare = (tcEqual, tcNotEqual, tcLess, tcLessEqual, tcGreater,
    tcGreaterEqual);
  TJoinKind = (jkInner, jkLeft, jkRight, jkOuter);
  TTableKeep = (tkFirst, tkLast, tkNone);
  TTableDropHow = (tdAny, tdAll);
  TTableDatePart = (dpYear, dpMonth, dpDay, dpHour, dpMinute, dpSecond,
    dpQuarter, dpDayOfWeek, dpDayOfYear,    { dpDayOfWeek: Monday = 0 }
    dpIsoYear, dpIsoWeek,
    { the following give tckBool }
    dpIsMonthStart, dpIsMonthEnd, dpIsQuarterStart, dpIsQuarterEnd,
    dpIsYearStart, dpIsYearEnd);

  { gaCount counts the values that are present, gaSize all rows. }
  TGroupAgg = (gaSum, gaMean, gaMin, gaMax, gaCount, gaSize, gaNUnique,
    gaFirst, gaLast, gaMedian, gaStd, gaVar, gaSkew, gaKurtosis,
    gaQuantile, gaCustom);

  { Receives the values of one group, missing ones already left out. }
  TTableAggFunc = function(const Values: TTableColumnData): Double;
  TTableAgg = record
    Column: string;
    Agg: TGroupAgg;
    NewName: string;
    Q: Double;                   { gaQuantile }
    Func: TTableAggFunc;         { gaCustom }
  end;
  TTableAggs = array of TTableAgg;

  TTableRowNumberFunc = function(const T: TTable; Row: Integer): Double;
  TTableRowTextFunc = function(const T: TTable; Row: Integer): string;
  TTableNameFunc = function(const Name: string): string;

const
  cTableMissing = Low(Int64);
  cTableDay = Int64(86400000000);   { one day in microseconds }
  cTableNumericKinds = [tckFloat, tckInt];

{ ---- Special values ---- }
function TableNaN: Double;
function TableIsNaN(V: Double): Boolean;

{ ---- Construction ---- }
function TableCreate: TTable;
procedure TableAddColumn(var T: TTable; const Name: string;
  const Data: TTableColumnData);
procedure TableAddStringColumn(var T: TTable; const Name: string;
  const Data: TTableStringData);
procedure TableAddIntColumn(var T: TTable; const Name: string;
  const Data: TTableIntData);
procedure TableAddBoolColumn(var T: TTable; const Name: string;
  const Data: TTableMask);
{ ISO text ('2024-03-01', '2024-03-01 13:45'); '' is missing. }
procedure TableAddDateColumn(var T: TTable; const Name: string;
  const Data: TTableStringData);
procedure TableAddColumnScalar(var T: TTable; const Name: string;
  Value: Double);
procedure TableAddStringColumnScalar(var T: TTable; const Name: string;
  const Value: string);
procedure TableAddRow(var T: TTable; const Values: array of Double);
{ Replaces the column of that name, or adds it. }
procedure TablePutColumn(var T: TTable; const Column: TTableColumn);
procedure TableDropColumn(var T: TTable; const Name: string);
procedure TableDropColumns(var T: TTable; const Names: array of string);
procedure TableRenameColumn(var T: TTable; const OldName, NewName: string);
{ Gives every column the name that F returns for it. }
procedure TableRenameWith(var T: TTable; F: TTableNameFunc);
function TableCopy(const T: TTable): TTable;
function TableToNDArray(const T: TTable): TNDArray;
function TableFromNDArray(const A: TNDArray;
  const Names: array of string): TTable;

{ ---- Shape / access ---- }
function TableColumnCount(const T: TTable): Integer;
function TableRowCount(const T: TTable): Integer;
function TableColumnName(const T: TTable; Index: Integer): string;
function TableColumnNames(const T: TTable): TTableStringData;
{ df.filter(like=Part): the names that contain Part. }
function TableColumnsLike(const T: TTable;
  const Part: string): TTableStringData;
{ df.select_dtypes(include=...).columns }
function TableColumnsOfKind(const T: TTable;
  Kinds: TTableColumnKinds): TTableStringData;
function TableColumnKindOf(const T: TTable; const Name: string):
  TTableColumnKind;
{ 'float', 'text', 'int', 'bool', 'date', 'duration', 'category' }
function TableKindName(Kind: TTableColumnKind): string;
function TableFindColumn(const T: TTable; const Name: string): Integer;
{ Raises when there is no such column. }
function TableColumnOf(const T: TTable; const Name: string): TTableColumn;
{ Numeric access reads tckFloat, tckInt and tckBool (0 and 1). }
function TableGet(const T: TTable; Row: Integer;
  const ColName: string): Double;
function TableGetByIndex(const T: TTable; Row, ColIndex: Integer): Double;
{ A number with a fraction turns a tckInt column into tckFloat. }
procedure TableSet(var T: TTable; Row: Integer;
  const ColName: string; Value: Double);
function TableColumnValues(const T: TTable;
  const ColName: string): TTableColumnData;
{ Text access reads tckString and tckCategory; missing gives ''. }
function TableGetString(const T: TTable; Row: Integer;
  const ColName: string): string;
procedure TableSetString(var T: TTable; Row: Integer;
  const ColName, Value: string);
function TableColumnStrings(const T: TTable;
  const ColName: string): TTableStringData;
function TableGetInt(const T: TTable; Row: Integer;
  const ColName: string): Int64;
function TableGetBool(const T: TTable; Row: Integer;
  const ColName: string): Boolean;
function TableGetDateTime(const T: TTable; Row: Integer;
  const ColName: string): TDateTime;
procedure TableSetDateTime(var T: TTable; Row: Integer;
  const ColName: string; Value: TDateTime);
function TableIsMissing(const T: TTable; Row: Integer;
  const ColName: string): Boolean;
procedure TableSetMissing(var T: TTable; Row: Integer;
  const ColName: string);
{ Any kind as text, as Python's str() writes it; missing gives ''. }
function TableCellText(const T: TTable; Row: Integer;
  const ColName: string): string;
{ The first row whose text equals Value, or -1. }
function TableFindRow(const T: TTable; const ColName, Value: string): Integer;

{ ---- Dates ---- }
function TableTryParseDate(const S: string; out Micros: Int64): Boolean;
function TableDateToText(Micros: Int64): string;
function TableDurationToText(Micros: Int64): string;
function TableDateTimeToMicros(Value: TDateTime): Int64;
function TableMicrosToDateTime(Micros: Int64): TDateTime;
function TableDateMicros(Year, Month, Day: Integer): Int64;
procedure TableAddDatePart(var T: TTable; const NewName, DateCol: string;
  Part: TTableDatePart);
{ pd.to_datetime(dict(year=, month=, day=)); DayCol '' takes DefaultDay. }
procedure TableAddDateFromParts(var T: TTable; const NewName, YearCol,
  MonthCol, DayCol: string; DefaultDay: Integer = 1);
{ A tckDuration column in days, with fraction. }
procedure TableAddDays(var T: TTable; const NewName, DurationCol: string);

{ ---- Kinds ---- }
{ df[col].astype(...). Text becomes a date only in ISO form; see
  TablesText for other forms. }
procedure TableConvert(var T: TTable; const ColName: string;
  Kind: TTableColumnKind);
{ pd.to_numeric; Coerce makes text that is no number missing. }
procedure TableToNumeric(var T: TTable; const ColName: string;
  Coerce: Boolean = False);
{ Makes a tckCategory column with the categories in this order; other
  values become missing. }
procedure TableSetCategories(var T: TTable; const ColName: string;
  const Categories: array of string; Ordered: Boolean = False);
function TableTryParseNumber(const S: string; out Value: Double;
  out IsInt: Boolean; out IntValue: Int64): Boolean;

{ ---- Masks ---- }
function TableWhere(const T: TTable; const ColName: string;
  Op: TTableCompare; Value: Double): TTableMask; overload;
{ Text, category (equality; order when Ordered), or date in ISO form }
function TableWhere(const T: TTable; const ColName: string;
  Op: TTableCompare; const Value: string): TTableMask; overload;
function TableWhereColumns(const T: TTable; const ColA: string;
  Op: TTableCompare; const ColB: string): TTableMask;
function TableBetween(const T: TTable; const ColName: string;
  Lowest, Highest: Double): TTableMask; overload;
function TableBetween(const T: TTable; const ColName: string;
  const Lowest, Highest: string): TTableMask; overload;
function TableIsIn(const T: TTable; const ColName: string;
  const Values: array of Double): TTableMask; overload;
function TableIsIn(const T: TTable; const ColName: string;
  const Values: array of string): TTableMask; overload;
function TableIsNull(const T: TTable; const ColName: string): TTableMask;
function TableNotNull(const T: TTable; const ColName: string): TTableMask;
{ A tckBool column as a mask; missing is False. }
function TableMaskOf(const T: TTable; const BoolCol: string): TTableMask;
function MaskAnd(const A, B: TTableMask): TTableMask;
function MaskOr(const A, B: TTableMask): TTableMask;
function MaskNot(const A: TTableMask): TTableMask;
function MaskCount(const A: TTableMask): Integer;
function MaskAny(const A: TTableMask): Boolean;
function MaskAll(const A: TTableMask): Boolean;

{ ---- Column operations ---- }
{ Numbers; date - date and the sums of dates and durations. A division
  by zero gives infinity or NaN. Raises on a duplicate Name. }
procedure TableAddComputedColumn(var T: TTable; const Name: string;
  const AName, BName: string; Op: TTableOp);
{ ColName Op Value }
procedure TableAddScaledColumn(var T: TTable; const NewName, ColName: string;
  Op: TTableOp; Value: Double);
{ np.select: the value of the first mask that holds, else ElseValue. }
procedure TableAddSelect(var T: TTable; const NewName: string;
  const Masks: array of TTableMask; const Values: array of string;
  const ElseValue: string);
{ df.apply(F, axis=1); a NaN result is a missing value. }
procedure TableApply(var T: TTable; const NewName: string;
  F: TTableRowNumberFunc);
procedure TableApplyText(var T: TTable; const NewName: string;
  F: TTableRowTextFunc);
procedure TableSetWhere(var T: TTable; const Mask: TTableMask;
  const ColName: string; Value: Double); overload;
procedure TableSetWhere(var T: TTable; const Mask: TTableMask;
  const ColName, Value: string); overload;
procedure TableSetMissingWhere(var T: TTable; const Mask: TTableMask;
  const ColName: string);
{ NewValues has one entry, or one for each of OldValues. }
procedure TableReplace(var T: TTable; const ColName: string;
  const OldValues, NewValues: array of Double); overload;
procedure TableReplace(var T: TTable; const ColName: string;
  const OldValues, NewValues: array of string); overload;

{ ---- Rows ---- }
function TableFilterRows(const T: TTable;
  const Mask: array of Boolean): TTable;
function TableTakeRows(const T: TTable;
  const Rows: array of Integer): TTable;
{ df.iloc[Start:Stop]; negative numbers count from the end. }
function TableSlice(const T: TTable; Start, Stop: Integer): TTable;
function TableHead(const T: TTable; N: Integer): TTable;
function TableTail(const T: TTable; N: Integer): TTable;
function TableSample(const T: TTable; N: Integer; Seed: Int64): TTable;
function TableSelectColumns(const T: TTable;
  const Names: array of string): TTable;
function TableSortBy(const T: TTable; const ColName: string;
  Ascending: Boolean): TTable;
{ Ascending has one entry, or one for each column. }
function TableSortByColumns(const T: TTable; const Names: array of string;
  const Ascending: array of Boolean): TTable;
function TableNLargest(const T: TTable; N: Integer;
  const ColName: string): TTable;
function TableNSmallest(const T: TTable; N: Integer;
  const ColName: string): TTable;
{ An empty column list means all columns, here and below. }
function TableDuplicated(const T: TTable; const Names: array of string;
  Keep: TTableKeep = tkFirst): TTableMask;
function TableDropDuplicates(const T: TTable; const Names: array of string;
  Keep: TTableKeep = tkFirst): TTable;

{ ---- Missing values ---- }
{ Columns: column, missing }
function TableMissingCounts(const T: TTable): TTable;
{ df[Names].isnull().sum(axis=1) }
function TableRowMissingCounts(const T: TTable;
  const Names: array of string): TTableIntData;
function TableDropMissing(const T: TTable; const Names: array of string;
  How: TTableDropHow = tdAny): TTable;
{ df.dropna(thresh=Thresh): keeps rows with at least Thresh values. }
function TableDropMissingThresh(const T: TTable;
  const Names: array of string; Thresh: Integer): TTable;
procedure TableFillMissing(var T: TTable; const ColName: string;
  Value: Double); overload;
procedure TableFillMissing(var T: TTable; const ColName, Value: string);
  overload;
{ Takes the missing values from the same rows of FromCol. }
procedure TableFillMissingFrom(var T: TTable; const ColName,
  FromCol: string);
procedure TableFillForward(var T: TTable; const ColName: string);
procedure TableFillBackward(var T: TTable; const ColName: string);

{ ---- Join, merge, concatenate ---- }
function TableJoin(const Left, Right: TTable;
  const LeftKey, RightKey: string; Kind: TJoinKind): TTable;
{ pd.merge(Left, Right, on=Keys, how=Kind); Indicator adds _merge }
function TableMerge(const Left, Right: TTable; const Keys: array of string;
  Kind: TJoinKind; Indicator: Boolean = False): TTable;
{ left_on, right_on, suffixes }
function TableMergeOn(const Left, Right: TTable;
  const LeftKeys, RightKeys: array of string; Kind: TJoinKind;
  const LeftSuffix: string = '_x'; const RightSuffix: string = '_y';
  Indicator: Boolean = False): TTable;
{ pd.concat: all columns in order of appearance, missing where a table
  has none. }
function TableConcat(const Tables: array of TTable): TTable;
{ The names that only one of the tables has, sorted. }
function TableColumnDifference(const A, B: TTable): TTableStringData;

{ ---- Reductions (missing values skipped) ---- }
function TableColumnSum(const T: TTable; const ColName: string): Double;
function TableColumnMean(const T: TTable; const ColName: string): Double;
function TableColumnMin(const T: TTable; const ColName: string): Double;
function TableColumnMax(const T: TTable; const ColName: string): Double;
function TableColumnCountNonNaN(const T: TTable;
  const ColName: string): Integer;
{ Values that are present, any kind }
function TableColumnCountPresent(const T: TTable;
  const ColName: string): Integer;
{ idxmax and idxmin: the first row with the highest or lowest value, -1
  when all are missing }
function TableRowOfMax(const T: TTable; const ColName: string): Integer;
function TableRowOfMin(const T: TTable; const ColName: string): Integer;
function TableColumnMedian(const T: TTable; const ColName: string): Double;
{ Linear interpolation; Q from 0 to 1 }
function TableColumnQuantile(const T: TTable; const ColName: string;
  Q: Double): Double;
{ Sample statistics (ddof=1), bias-corrected as in pandas }
function TableColumnStd(const T: TTable; const ColName: string): Double;
function TableColumnVar(const T: TTable; const ColName: string): Double;
function TableColumnSkew(const T: TTable; const ColName: string): Double;
function TableColumnKurtosis(const T: TTable; const ColName: string): Double;
function TableColumnNUnique(const T: TTable; const ColName: string): Integer;
{ The same over an array without missing values }
function TableAggregate(const Values: TTableColumnData; Agg: TGroupAgg;
  Q: Double = 0.5): Double;

{ ---- Summaries ---- }
{ The distinct values in order of appearance, missing included. }
function TableUnique(const T: TTable; const ColName: string): TTable;
{ Column ColName and 'count', or 'proportion' when Normalize. }
function TableValueCounts(const T: TTable; const ColName: string;
  Normalize: Boolean = False; DropMissing: Boolean = True;
  Sort: Boolean = True): TTable;
{ Column 'statistic' and the tckFloat and tckInt columns. }
function TableDescribe(const T: TTable): TTable;
{ count, unique, top, freq as text, for the text and category columns }
function TableDescribeText(const T: TTable): TTable;
{ The given quantiles of the numeric columns; first column 'quantile' }
function TableQuantiles(const T: TTable; const Qs: array of Double): TTable;
{ Pearson correlation of the numeric columns, over the rows where both
  have a value; first column 'column' }
function TableCorr(const T: TTable): TTable;
{ df.cov(), in the same form }
function TableCov(const T: TTable): TTable;

{ ---- Group-by aggregation ---- }
{ Older form: groups in order of appearance, result ValueColumn_agg }
function TableGroupBy(const T: TTable; const KeyColumn, ValueColumn: string;
  Agg: TGroupAgg): TTable;
{ df.groupby(Keys)[Columns].agg(Aggs): every aggregate of every column,
  named column_agg; groups sorted by key }
function TableGroupAgg(const T: TTable; const Keys: array of string;
  const Columns: array of string; const Aggs: array of TGroupAgg): TTable;
{ df.groupby(Keys).agg(dict): a list made with TableAggAdd }
function TableGroupAggList(const T: TTable; const Keys: array of string;
  const Specs: TTableAggs; SortKeys: Boolean = True;
  DropMissing: Boolean = True): TTable;
{ NewName '' means column_agg. }
procedure TableAggAdd(var Specs: TTableAggs; const Column: string;
  Agg: TGroupAgg; const NewName: string = '');
procedure TableAggAddQuantile(var Specs: TTableAggs; const Column: string;
  Q: Double; const NewName: string);
procedure TableAggAddCustom(var Specs: TTableAggs; const Column: string;
  Func: TTableAggFunc; const NewName: string);
{ df.groupby(Keys, dropna=DropMissing).size(), column 'size' }
function TableGroupSize(const T: TTable; const Keys: array of string;
  DropMissing: Boolean = True): TTable;
{ df.groupby(Keys)[ColName].transform(Agg) as a new column }
procedure TableGroupTransform(var T: TTable; const NewName: string;
  const Keys: array of string; const ColName: string; Agg: TGroupAgg);
{ The rows of each group, for TableTakeRows; sorted by key }
function TableGroupRows(const T: TTable; const Keys: array of string;
  DropMissing: Boolean = True): TTableRowGroups;

{ ---- Reshape ---- }
{ ValueVars [] means every column; those in IdVars are left out. }
function TableMelt(const T: TTable; const IdVars, ValueVars: array of string;
  const VarName: string = 'variable';
  const ValueName: string = 'value'): TTable;
{ One column for each value of ColumnCol; raises when an index and
  column pair occurs twice }
function TablePivot(const T: TTable; const IndexCols: array of string;
  const ColumnCol, ValueCol: string): TTable;
{ The same after aggregating }
function TablePivotTable(const T: TTable; const IndexCols: array of string;
  const ColumnCol, ValueCol: string; Agg: TGroupAgg = gaMean): TTable;
{ Counts of the pairs, 0 where there is none }
function TableCrossTab(const T: TTable; const RowCol,
  ColumnCol: string): TTable;
{ pd.wide_to_long with numeric suffixes; JName is tckInt }
function TableWideToLong(const T: TTable; const Stubs, IdCols:
  array of string; const JName: string): TTable;
{ pd.get_dummies(df, columns=[ColName]) }
function TableGetDummies(const T: TTable; const ColName: string;
  DropFirst: Boolean = False): TTable;
{ pd.qcut / pd.cut to an ordered category; the bins are open on the
  left, and TableQCut puts the lowest value into the first one }
procedure TableQCut(var T: TTable; const NewName, ColName: string;
  const Labels: array of string);
procedure TableCut(var T: TTable; const NewName, ColName: string;
  const Edges: array of Double; const Labels: array of string;
  IncludeLowest: Boolean = False);

implementation

uses
  Math;

type
  TRowPairs = record
    L, R: TTableRowIndex;
    Count: Integer;
  end;
  TColumnArray = array of TTableColumn;

{ ---- Special values ---- }

function TableNaN: Double;
var
  Bits: Int64;
begin
  Bits := Int64($7FF8000000000000);
  Move(Bits, Result, SizeOf(Result));
end;

{ ---- Private helpers: numbers ---- }

function IsNaNValue(V: Double): Boolean;
var
  Bits: UInt64;
begin
  { bit test: FPC may trap even V <> V, so never compare NaNs }
  Move(V, Bits, SizeOf(V));
  Result := (((Bits shr 52) and $7FF) = $7FF) and
    ((Bits and $000FFFFFFFFFFFFF) <> 0);
end;

function IsInfValue(V: Double): Boolean;
var
  Bits: UInt64;
begin
  Move(V, Bits, SizeOf(V));
  Result := (Bits and UInt64($7FFFFFFFFFFFFFFF)) = UInt64($7FF0000000000000);
end;

function SignBit(V: Double): Boolean;
var
  Bits: UInt64;
begin
  Move(V, Bits, SizeOf(V));
  Result := (Bits shr 63) <> 0;
end;

function SignedInf(Negative: Boolean): Double;
var
  Bits: UInt64;
begin
  if Negative then
    Bits := UInt64($FFF0000000000000)
  else
    Bits := UInt64($7FF0000000000000);
  Move(Bits, Result, SizeOf(Result));
end;

function TableIsNaN(V: Double): Boolean;
begin
  Result := IsNaNValue(V);
end;

{ IEEE arithmetic without the invalid-operation and division traps }
function SafeOp(A, B: Double; Op: TTableOp): Double;
var
  ANeg, BNeg: Boolean;
begin
  if IsNaNValue(A) or IsNaNValue(B) then
    Exit(TableNaN);
  if not (IsInfValue(A) or IsInfValue(B)) and
    ((Op <> toDiv) or (B <> 0.0)) then
  begin
    case Op of
      toAdd: Result := A + B;
      toSub: Result := A - B;
      toMul: Result := A * B;
    else
      Result := A / B;
    end;
    Exit;
  end;
  ANeg := SignBit(A);
  BNeg := SignBit(B);
  case Op of
    toAdd, toSub:
      begin
        if Op = toSub then
          BNeg := not BNeg;
        if IsInfValue(A) and IsInfValue(B) and (ANeg <> BNeg) then
          Result := TableNaN
        else if IsInfValue(A) then
          Result := A
        else
          Result := SignedInf(BNeg);
      end;
    toMul:
      if (A = 0.0) or (B = 0.0) then
        Result := TableNaN
      else
        Result := SignedInf(ANeg <> BNeg);
  else
    if IsInfValue(A) and IsInfValue(B) or (A = 0.0) and (B = 0.0) then
      Result := TableNaN
    else if IsInfValue(B) then
      Result := 0.0
    else
      Result := SignedInf(ANeg <> BNeg);
  end;
end;

{ Kahan summation, as the pandas group-by does }
function SumOf(const V: TTableColumnData): Double;
var
  I: Integer;
  S, C, Y, X: Double;
begin
  S := 0.0;
  C := 0.0;
  for I := 0 to High(V) do
    if IsInfValue(V[I]) or IsInfValue(S) or IsNaNValue(S) then
    begin
      S := SafeOp(S, V[I], toAdd);
      C := 0.0;
    end
    else
    begin
      Y := V[I] - C;
      X := S + Y;
      C := (X - S) - Y;
      S := X;
    end;
  Result := S;
end;

procedure SortDoubles(var V: TTableColumnData);
var
  W: TTableColumnData = nil;
  Width, Lo, Mid, Hi, I, J, K, N: Integer;
begin
  N := Length(V);
  SetLength(W, N);
  Width := 1;
  while Width < N do
  begin
    Lo := 0;
    while Lo < N do
    begin
      Mid := Min(Lo + Width, N);
      Hi := Min(Mid + Width, N);
      I := Lo;
      J := Mid;
      for K := Lo to Hi - 1 do
        if (I < Mid) and ((J >= Hi) or (V[I] <= V[J])) then
        begin
          W[K] := V[I];
          Inc(I);
        end
        else
        begin
          W[K] := V[J];
          Inc(J);
        end;
      Lo := Hi;
    end;
    for K := 0 to N - 1 do
      V[K] := W[K];
    if Width > N div 2 then
      Break;
    Width := Width * 2;
  end;
end;

{ V is sorted. Goes through percent and interpolates from the nearer end,
  as pandas and NumPy do, so that the bins of TableQCut agree. }
function QuantileOfSorted(const V: TTableColumnData; Q: Double): Double;
var
  Pos, Part: Double;
  I: Integer;
begin
  if Length(V) = 0 then
    Exit(TableNaN);
  Pos := Q * 100.0;
  Pos := Pos / 100.0 * (Length(V) - 1);
  I := Trunc(Pos);
  if I >= High(V) then
    Exit(V[High(V)]);
  Part := Pos - I;
  if (Part = 0.0) or (V[I] = V[I + 1]) then
    Exit(V[I]);
  Result := SafeOp(V[I + 1], V[I], toSub);
  if Part < 0.5 then
    Result := SafeOp(V[I], SafeOp(Result, Part, toMul), toAdd)
  else
    Result := SafeOp(V[I + 1], SafeOp(Result, 1.0 - Part, toMul), toSub);
end;

procedure CheckQuantile(Q: Double);  { entry point }
begin
  if IsNaNValue(Q) or (Q < 0.0) or (Q > 1.0) then
    raise ETableError.Create('quantiles must be in the interval [0, 1]');
end;

function AnyInf(const V: TTableColumnData): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(V) do
    if IsInfValue(V[I]) then
      Exit(True);
  Result := False;
end;

{ Sum of (V[i] - Mean) ** Power }
function CentralSum(const V: TTableColumnData; Mean: Double;
  Power: Integer): Double;
var
  W: TTableColumnData = nil;
  I, P: Integer;
  D: Double;
begin
  SetLength(W, Length(V));
  for I := 0 to High(V) do
  begin
    D := V[I] - Mean;
    W[I] := D;
    for P := 2 to Power do
      W[I] := W[I] * D;
  end;
  Result := SumOf(W);
end;

function TableAggregate(const Values: TTableColumnData; Agg: TGroupAgg;
  Q: Double): Double;
const
  cTiny: Double = 1.0e-14;         { the cut-off of pandas nanskew/nankurt }
var
  N, I: Integer;
  Mean, M2, M3, NF, Adj, Den: Double;
  S: TTableColumnData;
begin
  N := Length(Values);
  case Agg of
    gaCount, gaSize: Exit(N);
    gaSum: Exit(SumOf(Values));
    gaNUnique:
      begin
        S := Copy(Values, 0, N);
        SortDoubles(S);
        Result := Ord(N > 0);
        for I := 1 to N - 1 do
          if S[I] <> S[I - 1] then
            Result := Result + 1.0;
        Exit;
      end;
    gaCustom:
      raise ETableError.Create('gaCustom needs a function');
  end;
  if N = 0 then
    Exit(TableNaN);
  case Agg of
    gaFirst: Result := Values[0];
    gaLast: Result := Values[N - 1];
    gaMin, gaMax:
      begin
        Result := Values[0];
        for I := 1 to N - 1 do
          if (Agg = gaMin) and (Values[I] < Result) or
            (Agg = gaMax) and (Values[I] > Result) then
            Result := Values[I];
      end;
    gaMedian, gaQuantile:
      begin
        if Agg = gaMedian then
          Q := 0.5;
        CheckQuantile(Q);
        S := Copy(Values, 0, N);
        SortDoubles(S);
        Result := QuantileOfSorted(S, Q);
      end;
  else
    Mean := SumOf(Values) / N;
    if Agg = gaMean then
      Exit(Mean);
    if AnyInf(Values) then
      Exit(TableNaN);
    NF := N;
    Result := TableNaN;
    case Agg of
      gaVar, gaStd:
        if N > 1 then
        begin
          Result := CentralSum(Values, Mean, 2) / (NF - 1.0);
          if Agg = gaStd then
            Result := Sqrt(Result);
        end;
      gaSkew:
        if N > 2 then
        begin
          M2 := CentralSum(Values, Mean, 2);
          M3 := CentralSum(Values, Mean, 3);
          if Abs(M2) < cTiny then
            M2 := 0.0;
          if Abs(M3) < cTiny then
            M3 := 0.0;
          if M2 = 0.0 then
            Result := 0.0
          else
            Result := (NF * Sqrt(NF - 1.0) / (NF - 2.0)) *
              (M3 / (M2 * Sqrt(M2)));
        end;
      gaKurtosis:
        if N > 3 then
        begin
          M2 := CentralSum(Values, Mean, 2);
          Adj := 3.0 * (NF - 1.0) * (NF - 1.0) / ((NF - 2.0) * (NF - 3.0));
          M3 := NF * (NF + 1.0) * (NF - 1.0) * CentralSum(Values, Mean, 4);
          Den := (NF - 2.0) * (NF - 3.0) * M2 * M2;
          if Abs(M3) < cTiny then
            M3 := 0.0;
          if Abs(Den) < cTiny then
            Result := 0.0
          else
            Result := M3 / Den - Adj;
        end;
    end;
  end;
end;

{ ---- Private helpers: columns ---- }

function CountOf(const C: TTableColumn): Integer;
begin
  case C.Kind of
    tckFloat: Result := Length(C.Data);
    tckString: Result := Length(C.Text);
  else
    Result := Length(C.Ints);
  end;
end;

function NewColumn(const Name: string; Kind: TTableColumnKind;
  N: Integer): TTableColumn;
begin
  Result.Name := Name;
  Result.Kind := Kind;
  Result.Data := nil;
  Result.Text := nil;
  Result.Null := nil;
  Result.Ints := nil;
  Result.Categories := nil;
  Result.Ordered := False;
  case Kind of
    tckFloat: SetLength(Result.Data, N);
    tckString: SetLength(Result.Text, N);
  else
    SetLength(Result.Ints, N);
  end;
end;

function CellMissing(const C: TTableColumn; R: Integer): Boolean;
begin
  case C.Kind of
    tckFloat: Result := IsNaNValue(C.Data[R]);
    tckString: Result := (C.Null <> nil) and C.Null[R];
    tckInt: Result := False;
  else
    Result := C.Ints[R] = cTableMissing;
  end;
end;

{ Gives C storage of its own, so that writing does not reach a table
  that shares it. }
procedure MakeUnique(var C: TTableColumn);
begin
  SetLength(C.Data, Length(C.Data));
  SetLength(C.Text, Length(C.Text));
  SetLength(C.Null, Length(C.Null));
  SetLength(C.Ints, Length(C.Ints));
end;

procedure IntToFloat(var C: TTableColumn);
var
  R: Integer;
begin
  if C.Kind = tckFloat then
    Exit;
  C.Data := nil;
  SetLength(C.Data, Length(C.Ints));
  for R := 0 to High(C.Ints) do
    if (C.Kind <> tckInt) and (C.Ints[R] = cTableMissing) then
      C.Data[R] := TableNaN
    else
      C.Data[R] := C.Ints[R];
  C.Ints := nil;
  C.Kind := tckFloat;
end;

{ C has storage of its own. }
procedure MarkMissing(var C: TTableColumn; R: Integer);
begin
  if C.Kind = tckInt then
    IntToFloat(C);
  case C.Kind of
    tckFloat: C.Data[R] := TableNaN;
    tckString:
      begin
        if C.Null = nil then
          SetLength(C.Null, Length(C.Text));
        C.Null[R] := True;
        C.Text[R] := '';
      end;
  else
    C.Ints[R] := cTableMissing;
  end;
end;

{ The rows Rows of C in that order; -1 gives a missing value. }
function TakeColumn(const C: TTableColumn;
  const Rows: array of Integer): TTableColumn;
var
  I, R: Integer;
  AnyMissing: Boolean;
begin
  AnyMissing := False;
  if C.Kind = tckInt then
    for I := 0 to High(Rows) do
      AnyMissing := AnyMissing or (Rows[I] < 0);
  if AnyMissing then
  begin
    Result := NewColumn(C.Name, tckFloat, Length(Rows));
    for I := 0 to High(Rows) do
      if Rows[I] < 0 then
        Result.Data[I] := TableNaN
      else
        Result.Data[I] := C.Ints[Rows[I]];
    Exit;
  end;
  Result := NewColumn(C.Name, C.Kind, Length(Rows));
  Result.Categories := C.Categories;
  Result.Ordered := C.Ordered;
  case C.Kind of
    tckFloat:
      for I := 0 to High(Rows) do
      begin
        R := Rows[I];
        if R < 0 then
          Result.Data[I] := TableNaN
        else
          Result.Data[I] := C.Data[R];
      end;
    tckString:
      begin
        SetLength(Result.Null, Length(Rows));
        for I := 0 to High(Rows) do
        begin
          R := Rows[I];
          if R >= 0 then
          begin
            Result.Text[I] := C.Text[R];
            Result.Null[I] := (C.Null <> nil) and C.Null[R];
          end
          else
            Result.Null[I] := True;
          AnyMissing := AnyMissing or Result.Null[I];
        end;
        if not AnyMissing then
          Result.Null := nil;
      end;
  else
    for I := 0 to High(Rows) do
    begin
      R := Rows[I];
      if R < 0 then
        Result.Ints[I] := cTableMissing
      else
        Result.Ints[I] := C.Ints[R];
    end;
  end;
end;

procedure ValidateTable(const T: TTable);  { entry point }
var
  I: Integer;
begin
  if T.RowCount < 0 then
    raise ETableError.Create('table row count is negative');
  for I := 0 to High(T.Columns) do
    if CountOf(T.Columns[I]) <> T.RowCount then
      raise ETableError.CreateFmt(
        'column ''%s'' has %d values but table has %d rows',
        [T.Columns[I].Name, CountOf(T.Columns[I]), T.RowCount]);
end;

function RequireColumn(const T: TTable; const Name: string): Integer;
  { entry point }
begin
  Result := TableFindColumn(T, Name);
  if Result < 0 then
    raise ETableError.CreateFmt('no column named ''%s''', [Name]);
end;

{ The columns Names, or all of them for an empty list }
function RequireColumns(const T: TTable;
  const Names: array of string): TTableRowIndex;
var
  I: Integer;
begin
  Result := nil;
  if Length(Names) = 0 then
  begin
    SetLength(Result, Length(T.Columns));
    for I := 0 to High(Result) do
      Result[I] := I;
  end
  else
  begin
    SetLength(Result, Length(Names));
    for I := 0 to High(Names) do
      Result[I] := RequireColumn(T, Names[I]);
  end;
end;

procedure RequireKeys(const Names: array of string);  { entry point }
begin
  if Length(Names) = 0 then
    raise ETableError.Create('at least one key column is needed');
end;

procedure CheckRow(const T: TTable; Row: Integer);  { entry point }
begin
  if (Row < 0) or (Row >= T.RowCount) then
    raise ETableError.CreateFmt(
      'row %d out of range (0..%d)', [Row, T.RowCount - 1]);
end;

procedure CheckMask(const T: TTable; const Mask: array of Boolean);
  { entry point }
begin
  if Length(Mask) <> T.RowCount then
    raise ETableError.CreateFmt(
      'mask has %d entries but table has %d rows',
      [Length(Mask), T.RowCount]);
end;

procedure RequireNumeric(const C: TTableColumn);  { entry point }
begin
  if not (C.Kind in [tckFloat, tckInt, tckBool]) then
    raise ETableError.CreateFmt('column ''%s'' is not numeric', [C.Name]);
end;

procedure RequireText(const C: TTableColumn);  { entry point }
begin
  if not (C.Kind in [tckString, tckCategory]) then
    raise ETableError.CreateFmt(
      'column ''%s'' is not a string column', [C.Name]);
end;

procedure RequireKind(const C: TTableColumn; Kind: TTableColumnKind);
  { entry point }
begin
  if C.Kind <> Kind then
    raise ETableError.CreateFmt('column ''%s'' is of kind %s, not %s',
      [C.Name, TableKindName(C.Kind), TableKindName(Kind)]);
end;

function NumberAt(const C: TTableColumn; R: Integer): Double;
begin
  if C.Kind = tckFloat then
    Result := C.Data[R]
  else if (C.Kind <> tckInt) and (C.Ints[R] = cTableMissing) then
    Result := TableNaN
  else
    Result := C.Ints[R];
end;

const
  cPowerOfTen: array[0..15] of Double = (1.0, 1.0e1, 1.0e2, 1.0e3, 1.0e4,
    1.0e5, 1.0e6, 1.0e7, 1.0e8, 1.0e9, 1.0e10, 1.0e11, 1.0e12, 1.0e13,
    1.0e14, 1.0e15);

{ Python's repr. A number of at most 15 digits is N / 10^K exactly as
  read back from its text, so the smallest such K gives the shortest text;
  the general routine is a hundred times slower. }
function FloatText(V: Double): string;
var
  K: Integer;
  N: Int64;
  Size: Double;
begin
  if TableIsNaN(V) then
    Exit('nan');
  Size := Abs(V);
  if (Size >= 1.0e-4) and (Size < 1.0e15) then
    for K := 0 to High(cPowerOfTen) do
    begin
      if Size * cPowerOfTen[K] >= 1.0e15 then
        Break;
      N := Round(Size * cPowerOfTen[K]);
      if N / cPowerOfTen[K] <> Size then
        Continue;
      Result := IntToStr(N);
      if K = 0 then
        Result := Result + '.0'
      else
      begin
        while Length(Result) <= K do
          Result := '0' + Result;
        Insert('.', Result, Length(Result) - K + 1);
      end;
      if V < 0.0 then
        Result := '-' + Result;
      Exit;
    end;
  Result := PythonFloatRepr(V);
end;

function TextAt(const C: TTableColumn; R: Integer): string;
begin
  if CellMissing(C, R) then
    Exit('');
  case C.Kind of
    tckFloat: Result := FloatText(C.Data[R]);
    tckString: Result := C.Text[R];
    tckInt: Result := IntToStr(C.Ints[R]);
    tckBool:
      if C.Ints[R] <> 0 then
        Result := 'True'
      else
        Result := 'False';
    tckDate: Result := TableDateToText(C.Ints[R]);
    tckDuration: Result := TableDurationToText(C.Ints[R]);
  else
    Result := C.Categories[C.Ints[R]];
  end;
end;

{ The numbers of C that are present }
function PresentNumbers(const C: TTableColumn): TTableColumnData;
var
  R, N: Integer;
begin
  Result := nil;
  SetLength(Result, CountOf(C));
  N := 0;
  for R := 0 to High(Result) do
    if not CellMissing(C, R) then
    begin
      Result[N] := NumberAt(C, R);
      Inc(N);
    end;
  SetLength(Result, N);
end;

procedure AppendColumn(var T: TTable; const C: TTableColumn);
  { entry point }
begin
  if TableFindColumn(T, C.Name) >= 0 then
    raise ETableError.CreateFmt('duplicate column name ''%s''', [C.Name]);
  if Length(T.Columns) = 0 then
    T.RowCount := CountOf(C)
  else if CountOf(C) <> T.RowCount then
    raise ETableError.CreateFmt(
      'column ''%s'' has %d values but table has %d rows',
      [C.Name, CountOf(C), T.RowCount]);
  SetLength(T.Columns, Length(T.Columns) + 1);
  T.Columns[High(T.Columns)] := C;
end;

procedure TablePutColumn(var T: TTable; const Column: TTableColumn);
var
  Idx: Integer;
begin
  ValidateTable(T);
  Idx := TableFindColumn(T, Column.Name);
  if Idx < 0 then
  begin
    AppendColumn(T, Column);
    Exit;
  end;
  if CountOf(Column) <> T.RowCount then
    raise ETableError.CreateFmt(
      'column ''%s'' has %d values but table has %d rows',
      [Column.Name, CountOf(Column), T.RowCount]);
  SetLength(T.Columns, Length(T.Columns));
  T.Columns[Idx] := Column;
end;

function CompareInt64(A, B: Int64): Integer;
begin
  if A < B then
    Result := -1
  else
    Result := Ord(A > B);
end;

function CompareDouble(A, B: Double): Integer;
begin
  if A < B then
    Result := -1
  else
    Result := Ord(A > B);
end;

{ Order of two cells that are present }
function CompareCells(const C: TTableColumn; A, B: Integer): Integer;
begin
  case C.Kind of
    tckFloat: Result := CompareDouble(C.Data[A], C.Data[B]);
    tckString: Result := CompareStr(C.Text[A], C.Text[B]);
  else
    Result := CompareInt64(C.Ints[A], C.Ints[B]);
  end;
end;

{ Order of two rows by the columns Cols; missing values last }
function CompareRows(const Cols: TColumnArray;
  const Ascending: array of Boolean; A, B: Integer): Integer;
var
  K: Integer;
  MA, MB: Boolean;
begin
  for K := 0 to High(Cols) do
  begin
    MA := CellMissing(Cols[K], A);
    MB := CellMissing(Cols[K], B);
    if MA or MB then
      Result := Ord(MA) - Ord(MB)
    else
    begin
      Result := CompareCells(Cols[K], A, B);
      if not Ascending[Min(K, High(Ascending))] then
        Result := -Result;
    end;
    if Result <> 0 then
      Exit;
  end;
  Result := 0;
end;

{ Stable merge sort of the row numbers in Order }
procedure SortRows(const Cols: TColumnArray;
  const Ascending: array of Boolean; var Order: TTableRowIndex);
var
  Work, Swap: TTableRowIndex;
  Width, Lo, Mid, Hi, I, J, K, N: Integer;
begin
  N := Length(Order);
  Work := nil;
  SetLength(Work, N);
  Width := 1;
  while Width < N do
  begin
    Lo := 0;
    while Lo < N do
    begin
      Mid := Min(Lo + Width, N);
      Hi := Min(Mid + Width, N);
      I := Lo;
      J := Mid;
      for K := Lo to Hi - 1 do
        if (I < Mid) and ((J >= Hi) or
          (CompareRows(Cols, Ascending, Order[I], Order[J]) <= 0)) then
        begin
          Work[K] := Order[I];
          Inc(I);
        end
        else
        begin
          Work[K] := Order[J];
          Inc(J);
        end;
      Lo := Hi;
    end;
    Swap := Order;
    Order := Work;
    Work := Swap;
    if Width > N div 2 then
      Break;
    Width := Width * 2;
  end;
end;

function AllRows(N: Integer): TTableRowIndex;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, N);
  for I := 0 to N - 1 do
    Result[I] := I;
end;

{ ---- Private helpers: group codes ---- }

{$PUSH}{$OVERFLOWCHECKS OFF}{$RANGECHECKS OFF}
function HashInt(V: Int64): UInt32;
var
  H: UInt64;
begin
  H := UInt64(V);
  H := (H xor (H shr 30)) * UInt64($BF58476D1CE4E5B9);
  H := (H xor (H shr 27)) * UInt64($94D049BB133111EB);
  Result := UInt32((H xor (H shr 31)) and $FFFFFFFF);
end;

function HashText(const S: string): UInt32;
var
  I: Integer;
begin
  Result := 2166136261;                       { FNV-1a }
  for I := 1 to Length(S) do
    Result := UInt32((Result xor Ord(S[I])) * UInt32(16777619));
  Result := Result xor (Result shr 15);
end;
{$POP}

function SlotsFor(N: Integer): Integer;
begin
  Result := 16;
  while Result < N * 2 do
    Result := Result * 2;
end;

{ Gives equal keys the same code, numbered in order of appearance; rows
  with Skip get the code -1. Returns the number of codes. }
function CodeInts(const Keys: TTableIntData; const Skip: TTableMask;
  out Codes: TTableRowIndex): Integer;
var
  Slots, FirstOf: TTableRowIndex;
  I, P, Size: Integer;
begin
  Codes := nil;
  SetLength(Codes, Length(Keys));
  Slots := nil;
  Size := SlotsFor(Length(Keys));
  SetLength(Slots, Size);              { code + 1; 0 is empty }
  FirstOf := nil;
  SetLength(FirstOf, Length(Keys));
  Result := 0;
  for I := 0 to High(Keys) do
  begin
    if Skip[I] then
    begin
      Codes[I] := -1;
      Continue;
    end;
    P := Integer(HashInt(Keys[I]) and UInt32(Size - 1));
    while (Slots[P] <> 0) and (Keys[FirstOf[Slots[P] - 1]] <> Keys[I]) do
      P := (P + 1) and (Size - 1);
    if Slots[P] = 0 then
    begin
      FirstOf[Result] := I;
      Inc(Result);
      Slots[P] := Result;
    end;
    Codes[I] := Slots[P] - 1;
  end;
end;

function CodeTexts(const Keys: TTableStringData; const Skip: TTableMask;
  out Codes: TTableRowIndex): Integer;
var
  Slots, FirstOf: TTableRowIndex;
  I, P, Size: Integer;
begin
  Codes := nil;
  SetLength(Codes, Length(Keys));
  Slots := nil;
  Size := SlotsFor(Length(Keys));
  SetLength(Slots, Size);
  FirstOf := nil;
  SetLength(FirstOf, Length(Keys));
  Result := 0;
  for I := 0 to High(Keys) do
  begin
    if Skip[I] then
    begin
      Codes[I] := -1;
      Continue;
    end;
    P := Integer(HashText(Keys[I]) and UInt32(Size - 1));
    while (Slots[P] <> 0) and (Keys[FirstOf[Slots[P] - 1]] <> Keys[I]) do
      P := (P + 1) and (Size - 1);
    if Slots[P] = 0 then
    begin
      FirstOf[Result] := I;
      Inc(Result);
      Slots[P] := Result;
    end;
    Codes[I] := Slots[P] - 1;
  end;
end;

function CodeColumn(const C: TTableColumn; out Codes: TTableRowIndex): Integer;
var
  Skip: TTableMask = nil;
  Keys: TTableIntData = nil;
  R, N: Integer;
  V: Double;
begin
  N := CountOf(C);
  SetLength(Skip, N);
  for R := 0 to N - 1 do
    Skip[R] := CellMissing(C, R);
  case C.Kind of
    tckString: Result := CodeTexts(C.Text, Skip, Codes);
    tckFloat:
      begin
        SetLength(Keys, N);
        for R := 0 to N - 1 do
        begin
          V := C.Data[R];
          if (not Skip[R]) and (V = 0.0) then
            V := 0.0;                   { -0.0 equals 0.0 }
          Move(V, Keys[R], SizeOf(V));
        end;
        Result := CodeInts(Keys, Skip, Codes);
      end;
  else
    Result := CodeInts(C.Ints, Skip, Codes);
  end;
end;

{ One code for each distinct combination of the key columns, in order of
  appearance. A row with a missing key has the code -1 when DropMissing;
  otherwise missing counts as a value. }
function CodeRows(const Cols: TColumnArray; N: Integer; DropMissing: Boolean;
  out Codes: TTableRowIndex): Integer;
var
  K, R, Count: Integer;
  Part: TTableRowIndex;
  Pairs: TTableIntData = nil;
  Skip: TTableMask = nil;
begin
  Codes := nil;
  SetLength(Codes, N);
  SetLength(Pairs, N);
  SetLength(Skip, N);
  Result := Ord(N > 0);
  for K := 0 to High(Cols) do
  begin
    Count := CodeColumn(Cols[K], Part);
    for R := 0 to N - 1 do
    begin
      Skip[R] := Skip[R] or (DropMissing and (Part[R] < 0));
      if not Skip[R] then
        Pairs[R] := Int64(Codes[R]) * (Int64(Count) + 1) + Part[R] + 1;
    end;
    Result := CodeInts(Pairs, Skip, Codes);
  end;
end;

{ Groups of equal keys: a code for each row, and the first row of each
  group. Sorted by key when SortKeys. }
procedure MakeGroups(const Cols: TColumnArray; N: Integer; SortKeys,
  DropMissing: Boolean; out Codes, FirstRow: TTableRowIndex);
var
  Count, R, G: Integer;
  NewCode, Order: TTableRowIndex;
begin
  Count := CodeRows(Cols, N, DropMissing, Codes);
  FirstRow := nil;
  SetLength(FirstRow, Count);
  for R := N - 1 downto 0 do
    if Codes[R] >= 0 then
      FirstRow[Codes[R]] := R;
  if not SortKeys then
    Exit;
  Order := Copy(FirstRow, 0, Count);
  SortRows(Cols, [True], Order);
  NewCode := nil;
  SetLength(NewCode, Count);
  for G := 0 to Count - 1 do
    NewCode[Codes[Order[G]]] := G;
  for R := 0 to N - 1 do
    if Codes[R] >= 0 then
      Codes[R] := NewCode[Codes[R]];
  FirstRow := Order;
end;

function RowsOfGroups(const Codes: TTableRowIndex;
  Count: Integer): TTableRowGroups;
var
  Sizes: TTableRowIndex = nil;
  R, G: Integer;
begin
  Result := nil;
  SetLength(Result, Count);
  SetLength(Sizes, Count);
  for R := 0 to High(Codes) do
    if Codes[R] >= 0 then
      Inc(Sizes[Codes[R]]);
  for G := 0 to Count - 1 do
  begin
    SetLength(Result[G], Sizes[G]);
    Sizes[G] := 0;
  end;
  for R := 0 to High(Codes) do
    if Codes[R] >= 0 then
    begin
      G := Codes[R];
      Result[G][Sizes[G]] := R;
      Inc(Sizes[G]);
    end;
end;

function PickColumns(const T: TTable; const Idx: TTableRowIndex): TColumnArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Idx));
  for I := 0 to High(Idx) do
    Result[I] := T.Columns[Idx[I]];
end;

{ ---- Private helpers: columns under one another ---- }

function CommonKind(A, B: TTableColumnKind; const Name: string):
  TTableColumnKind;  { entry point }
begin
  if A = B then
    Exit(A);
  if (A in [tckInt, tckFloat]) and (B in [tckInt, tckFloat]) then
    Exit(tckFloat);
  if (A in [tckString, tckCategory]) and (B in [tckString, tckCategory]) then
    Exit(tckString);
  raise ETableError.CreateFmt(
    'cannot combine %s and %s values in column ''%s''; convert one first',
    [TableKindName(A), TableKindName(B), Name]);
end;

function SameTexts(const A, B: TTableStringData): Boolean;
var
  I: Integer;
begin
  Result := Length(A) = Length(B);
  if Result then
    for I := 0 to High(A) do
      if A[I] <> B[I] then
        Exit(False);
end;

{ C of any kind as text }
function ColumnToText(const C: TTableColumn): TTableColumn;
var
  R: Integer;
begin
  Result := NewColumn(C.Name, tckString, CountOf(C));
  for R := 0 to High(Result.Text) do
    if CellMissing(C, R) then
      MarkMissing(Result, R)
    else
      Result.Text[R] := TextAt(C, R);
end;

{ Parts under one another. Sizes gives the length of each part; a part
  with Present False becomes missing values. }
function StackColumns(const Parts: TColumnArray; const Present: TTableMask;
  const Sizes: TTableRowIndex; const Name: string): TTableColumn;
var
  I, R, N, At: Integer;
  Kind: TTableColumnKind;
  First, AnyAbsent, Ranked: Boolean;
  Cats: TTableStringData;
  C: TTableColumn;
begin
  First := True;
  AnyAbsent := False;
  Kind := tckFloat;
  Cats := nil;
  Ranked := False;
  N := 0;
  for I := 0 to High(Parts) do
  begin
    Inc(N, Sizes[I]);
    if not Present[I] then
    begin
      AnyAbsent := AnyAbsent or (Sizes[I] > 0);
      Continue;
    end;
    if First then
    begin
      Kind := Parts[I].Kind;
      Cats := Parts[I].Categories;
      Ranked := Parts[I].Ordered;
    end
    else
      Kind := CommonKind(Kind, Parts[I].Kind, Name);
    if (Kind = tckCategory) and not (SameTexts(Cats, Parts[I].Categories)
      and (Ranked = Parts[I].Ordered)) then
      Kind := tckString;
    First := False;
  end;
  if AnyAbsent and (Kind = tckInt) then
    Kind := tckFloat;
  Result := NewColumn(Name, Kind, N);
  if Kind = tckCategory then
  begin
    Result.Categories := Cats;
    Result.Ordered := Ranked;
  end;
  At := 0;
  for I := 0 to High(Parts) do
  begin
    if Present[I] then
    begin
      C := Parts[I];
      if (Kind = tckFloat) and (C.Kind = tckInt) then
        IntToFloat(C)
      else if (Kind = tckString) and (C.Kind = tckCategory) then
        C := ColumnToText(C);
      for R := 0 to Sizes[I] - 1 do
      begin
        case Kind of
          tckFloat: Result.Data[At] := C.Data[R];
          tckString:
            if CellMissing(C, R) then
              MarkMissing(Result, At)
            else
              Result.Text[At] := C.Text[R];
        else
          Result.Ints[At] := C.Ints[R];
        end;
        Inc(At);
      end;
    end
    else
      for R := 0 to Sizes[I] - 1 do
      begin
        MarkMissing(Result, At);
        Inc(At);
      end;
  end;
end;

{ A above B }
function StackTwo(const A, B: TTableColumn): TTableColumn;
var
  Parts: TColumnArray = nil;
  Present: TTableMask = nil;
  Sizes: TTableRowIndex = nil;
begin
  SetLength(Parts, 2);
  SetLength(Present, 2);
  SetLength(Sizes, 2);
  Parts[0] := A;
  Parts[1] := B;
  Present[0] := True;
  Present[1] := True;
  Sizes[0] := CountOf(A);
  Sizes[1] := CountOf(B);
  Result := StackColumns(Parts, Present, Sizes, A.Name);
end;

{ ---- Construction ---- }

function TableCreate: TTable;
begin
  Result.Columns := nil;
  Result.RowCount := 0;
end;

procedure TableAddColumn(var T: TTable; const Name: string;
  const Data: TTableColumnData);
var
  C: TTableColumn;
begin
  ValidateTable(T);
  C := NewColumn(Name, tckFloat, 0);
  C.Data := Copy(Data, 0, Length(Data));
  AppendColumn(T, C);
end;

procedure TableAddStringColumn(var T: TTable; const Name: string;
  const Data: TTableStringData);
var
  C: TTableColumn;
begin
  ValidateTable(T);
  C := NewColumn(Name, tckString, 0);
  C.Text := Copy(Data, 0, Length(Data));
  AppendColumn(T, C);
end;

procedure TableAddIntColumn(var T: TTable; const Name: string;
  const Data: TTableIntData);
var
  C: TTableColumn;
begin
  ValidateTable(T);
  C := NewColumn(Name, tckInt, 0);
  C.Ints := Copy(Data, 0, Length(Data));
  AppendColumn(T, C);
end;

procedure TableAddBoolColumn(var T: TTable; const Name: string;
  const Data: TTableMask);
var
  C: TTableColumn;
  R: Integer;
begin
  ValidateTable(T);
  C := NewColumn(Name, tckBool, Length(Data));
  for R := 0 to High(Data) do
    C.Ints[R] := Ord(Data[R]);
  AppendColumn(T, C);
end;

procedure TableAddDateColumn(var T: TTable; const Name: string;
  const Data: TTableStringData);
var
  C: TTableColumn;
  R: Integer;
begin
  ValidateTable(T);
  C := NewColumn(Name, tckDate, Length(Data));
  for R := 0 to High(Data) do
    if Data[R] = '' then
      C.Ints[R] := cTableMissing
    else if not TableTryParseDate(Data[R], C.Ints[R]) then
      raise ETableError.CreateFmt('''%s'' at position %d is not a date',
        [Data[R], R]);
  AppendColumn(T, C);
end;

procedure TableAddColumnScalar(var T: TTable; const Name: string;
  Value: Double);
var
  C: TTableColumn;
  I: Integer;
begin
  ValidateTable(T);
  C := NewColumn(Name, tckFloat, T.RowCount);
  for I := 0 to High(C.Data) do
    C.Data[I] := Value;
  AppendColumn(T, C);
end;

procedure TableAddStringColumnScalar(var T: TTable; const Name: string;
  const Value: string);
var
  C: TTableColumn;
  I: Integer;
begin
  ValidateTable(T);
  C := NewColumn(Name, tckString, T.RowCount);
  for I := 0 to High(C.Text) do
    C.Text[I] := Value;
  AppendColumn(T, C);
end;

procedure TableAddRow(var T: TTable; const Values: array of Double);
var
  C: Integer;
begin
  ValidateTable(T);
  if Length(T.Columns) = 0 then
    raise ETableError.Create('cannot add a row to a table with no columns');
  if Length(Values) <> Length(T.Columns) then
    raise ETableError.CreateFmt(
      'row has %d values but table has %d columns',
      [Length(Values), Length(T.Columns)]);
  for C := 0 to High(T.Columns) do
    if not (T.Columns[C].Kind in cTableNumericKinds) then
      raise ETableError.Create(
        'cannot add a float row to a table with string columns');
  SetLength(T.Columns, Length(T.Columns));
  for C := 0 to High(T.Columns) do
    if T.Columns[C].Kind = tckFloat then
      SetLength(T.Columns[C].Data, T.RowCount + 1)
    else
      SetLength(T.Columns[C].Ints, T.RowCount + 1);
  Inc(T.RowCount);
  for C := 0 to High(T.Columns) do
    TableSet(T, T.RowCount - 1, T.Columns[C].Name, Values[C]);
end;

procedure TableDropColumn(var T: TTable; const Name: string);
var
  Idx, I: Integer;
begin
  ValidateTable(T);
  Idx := RequireColumn(T, Name);
  SetLength(T.Columns, Length(T.Columns));
  for I := Idx to High(T.Columns) - 1 do
    T.Columns[I] := T.Columns[I + 1];
  SetLength(T.Columns, Length(T.Columns) - 1);
end;

procedure TableDropColumns(var T: TTable; const Names: array of string);
var
  I: Integer;
begin
  for I := 0 to High(Names) do
    RequireColumn(T, Names[I]);
  for I := 0 to High(Names) do
    TableDropColumn(T, Names[I]);
end;

procedure TableRenameColumn(var T: TTable;
  const OldName, NewName: string);
var
  Idx: Integer;
begin
  ValidateTable(T);
  Idx := RequireColumn(T, OldName);
  if TableFindColumn(T, NewName) >= 0 then
    raise ETableError.CreateFmt('duplicate column name ''%s''', [NewName]);
  SetLength(T.Columns, Length(T.Columns));
  T.Columns[Idx].Name := NewName;
end;

procedure TableRenameWith(var T: TTable; F: TTableNameFunc);
var
  R: TTable;
  I: Integer;
  C: TTableColumn;
begin
  ValidateTable(T);
  R := TableCreate;
  for I := 0 to High(T.Columns) do
  begin
    C := T.Columns[I];
    C.Name := F(C.Name);
    AppendColumn(R, C);
  end;
  R.RowCount := T.RowCount;
  T := R;
end;

function TableCopy(const T: TTable): TTable;
var
  C: Integer;
begin
  ValidateTable(T);
  Result.RowCount := T.RowCount;
  Result.Columns := Copy(T.Columns, 0, Length(T.Columns));
  for C := 0 to High(Result.Columns) do
    MakeUnique(Result.Columns[C]);
end;

function TableToNDArray(const T: TTable): TNDArray;
var
  R, C: Integer;
  Flat: TTableColumnData = nil;
begin
  ValidateTable(T);
  for C := 0 to High(T.Columns) do
    RequireNumeric(T.Columns[C]);
  SetLength(Flat, T.RowCount * Length(T.Columns));
  for R := 0 to T.RowCount - 1 do
    for C := 0 to High(T.Columns) do
      Flat[R * Length(T.Columns) + C] := NumberAt(T.Columns[C], R);
  Result := NDArrayFromFlat(Flat, [T.RowCount, Length(T.Columns)]);
end;

function TableFromNDArray(const A: TNDArray;
  const Names: array of string): TTable;
var
  R, C: Integer;
  ColData: TTableColumnData = nil;
begin
  if NDArrayDimCount(A) <> 2 then
    raise ETableError.Create('NDArray must be 2-dimensional');
  if Length(Names) <> NDArrayShapeDim(A, 1) then
    raise ETableError.CreateFmt(
      '%d names for %d columns', [Length(Names), NDArrayShapeDim(A, 1)]);
  Result := TableCreate;
  for C := 0 to High(Names) do
  begin
    ColData := nil;
    SetLength(ColData, NDArrayShapeDim(A, 0));
    for R := 0 to NDArrayShapeDim(A, 0) - 1 do
      ColData[R] := NDArrayGet(A, [R, C]);
    TableAddColumn(Result, Names[C], ColData);
  end;
  if Length(Names) = 0 then
    Result.RowCount := NDArrayShapeDim(A, 0);
end;

{ ---- Shape / access ---- }

function TableColumnCount(const T: TTable): Integer;
begin
  ValidateTable(T);
  Result := Length(T.Columns);
end;

function TableRowCount(const T: TTable): Integer;
begin
  ValidateTable(T);
  Result := T.RowCount;
end;

function TableColumnName(const T: TTable; Index: Integer): string;
begin
  ValidateTable(T);
  if (Index < 0) or (Index > High(T.Columns)) then
    raise ETableError.CreateFmt(
      'column index %d out of range', [Index]);
  Result := T.Columns[Index].Name;
end;

function TableColumnNames(const T: TTable): TTableStringData;
begin
  Result := TableColumnsLike(T, '');
end;

function TableColumnsLike(const T: TTable;
  const Part: string): TTableStringData;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(T.Columns) do
    if (Part = '') or (Pos(Part, T.Columns[I].Name) > 0) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := T.Columns[I].Name;
    end;
end;

function TableColumnsOfKind(const T: TTable;
  Kinds: TTableColumnKinds): TTableStringData;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(T.Columns) do
    if T.Columns[I].Kind in Kinds then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := T.Columns[I].Name;
    end;
end;

function TableColumnKindOf(const T: TTable; const Name: string):
  TTableColumnKind;
begin
  ValidateTable(T);
  Result := T.Columns[RequireColumn(T, Name)].Kind;
end;

function TableKindName(Kind: TTableColumnKind): string;
const
  cNames: array[TTableColumnKind] of string = ('float', 'text', 'int',
    'bool', 'date', 'duration', 'category');
begin
  Result := cNames[Kind];
end;

function TableFindColumn(const T: TTable; const Name: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(T.Columns) do
    if T.Columns[I].Name = Name then
      Exit(I);
end;

function TableColumnOf(const T: TTable; const Name: string): TTableColumn;
begin
  ValidateTable(T);
  Result := T.Columns[RequireColumn(T, Name)];
end;

function TableGetByIndex(const T: TTable; Row, ColIndex: Integer): Double;
begin
  ValidateTable(T);
  CheckRow(T, Row);
  if (ColIndex < 0) or (ColIndex > High(T.Columns)) then
    raise ETableError.CreateFmt(
      'column index %d out of range', [ColIndex]);
  RequireNumeric(T.Columns[ColIndex]);
  Result := NumberAt(T.Columns[ColIndex], Row);
end;

function TableGet(const T: TTable; Row: Integer;
  const ColName: string): Double;
begin
  Result := TableGetByIndex(T, Row, RequireColumn(T, ColName));
end;

{ The column ColName, ready for writing to row Row }
function WritableColumn(var T: TTable; Row: Integer;
  const ColName: string): Integer;
begin
  ValidateTable(T);
  CheckRow(T, Row);
  Result := RequireColumn(T, ColName);
  SetLength(T.Columns, Length(T.Columns));
  MakeUnique(T.Columns[Result]);
end;

{ C is not shared. }
procedure PutNumber(var C: TTableColumn; Row: Integer; Value: Double);
begin
  RequireNumeric(C);
  if (C.Kind = tckInt) and (IsNaNValue(Value) or IsInfValue(Value) or
    (Abs(Value) >= 9.0e18) or (Frac(Value) <> 0.0)) then
    IntToFloat(C);
  case C.Kind of
    tckFloat: C.Data[Row] := Value;
    tckInt: C.Ints[Row] := Trunc(Value);
  else
    if IsNaNValue(Value) then
      C.Ints[Row] := cTableMissing
    else if (Value = 0.0) or (Value = 1.0) then
      C.Ints[Row] := Trunc(Value)
    else
      raise ETableError.CreateFmt(
        'column ''%s'' holds only 0 and 1 (bool)', [C.Name]);
  end;
end;

procedure TableSet(var T: TTable; Row: Integer;
  const ColName: string; Value: Double);
var
  Idx: Integer;
begin
  Idx := WritableColumn(T, Row, ColName);   { may move T.Columns }
  PutNumber(T.Columns[Idx], Row, Value);
end;

function TableColumnValues(const T: TTable;
  const ColName: string): TTableColumnData;
var
  Idx, R: Integer;
begin
  ValidateTable(T);
  Idx := RequireColumn(T, ColName);
  RequireNumeric(T.Columns[Idx]);
  Result := nil;
  SetLength(Result, T.RowCount);
  for R := 0 to T.RowCount - 1 do
    Result[R] := NumberAt(T.Columns[Idx], R);
end;

function TableGetString(const T: TTable; Row: Integer;
  const ColName: string): string;
var
  Idx: Integer;
begin
  ValidateTable(T);
  CheckRow(T, Row);
  Idx := RequireColumn(T, ColName);
  RequireText(T.Columns[Idx]);
  Result := TextAt(T.Columns[Idx], Row);
end;

{ The number of the category Value; raises when there is none }
function CategoryOf(const C: TTableColumn; const Value: string): Integer;
  { entry point }
var
  I: Integer;
begin
  for I := 0 to High(C.Categories) do
    if C.Categories[I] = Value then
      Exit(I);
  raise ETableError.CreateFmt(
    '''%s'' is not a category of column ''%s''', [Value, C.Name]);
end;

{ C is not shared. Dates are given in ISO form. }
procedure PutText(var C: TTableColumn; Row: Integer; const Value: string);
var
  V: Int64;
begin
  case C.Kind of
    tckString:
      begin
        C.Text[Row] := Value;
        if C.Null <> nil then
          C.Null[Row] := False;
      end;
    tckCategory: C.Ints[Row] := CategoryOf(C, Value);
    tckDate:
      begin
        if not TableTryParseDate(Value, V) then
          raise ETableError.CreateFmt('''%s'' is not a date', [Value]);
        C.Ints[Row] := V;
      end;
  else
    RequireText(C);
  end;
end;

procedure TableSetString(var T: TTable; Row: Integer;
  const ColName, Value: string);
var
  Idx: Integer;
begin
  Idx := WritableColumn(T, Row, ColName);   { may move T.Columns }
  PutText(T.Columns[Idx], Row, Value);
end;

function TableColumnStrings(const T: TTable;
  const ColName: string): TTableStringData;
var
  Idx, R: Integer;
begin
  ValidateTable(T);
  Idx := RequireColumn(T, ColName);
  RequireText(T.Columns[Idx]);
  Result := nil;
  SetLength(Result, T.RowCount);
  for R := 0 to T.RowCount - 1 do
    Result[R] := TextAt(T.Columns[Idx], R);
end;

{ A cell of an Int64 kind that must be present }
function IntCell(const T: TTable; Row: Integer; const ColName: string;
  Kind: TTableColumnKind): Int64;  { entry point }
var
  Idx: Integer;
begin
  ValidateTable(T);
  CheckRow(T, Row);
  Idx := RequireColumn(T, ColName);
  RequireKind(T.Columns[Idx], Kind);
  if CellMissing(T.Columns[Idx], Row) then
    raise ETableError.CreateFmt('row %d of column ''%s'' is missing',
      [Row, ColName]);
  Result := T.Columns[Idx].Ints[Row];
end;

function TableGetInt(const T: TTable; Row: Integer;
  const ColName: string): Int64;
begin
  Result := IntCell(T, Row, ColName, tckInt);
end;

function TableGetBool(const T: TTable; Row: Integer;
  const ColName: string): Boolean;
begin
  Result := IntCell(T, Row, ColName, tckBool) <> 0;
end;

function TableGetDateTime(const T: TTable; Row: Integer;
  const ColName: string): TDateTime;
begin
  Result := TableMicrosToDateTime(IntCell(T, Row, ColName, tckDate));
end;

procedure TableSetDateTime(var T: TTable; Row: Integer;
  const ColName: string; Value: TDateTime);
var
  Idx: Integer;
begin
  Idx := WritableColumn(T, Row, ColName);
  RequireKind(T.Columns[Idx], tckDate);
  T.Columns[Idx].Ints[Row] := TableDateTimeToMicros(Value);
end;

function TableIsMissing(const T: TTable; Row: Integer;
  const ColName: string): Boolean;
begin
  ValidateTable(T);
  CheckRow(T, Row);
  Result := CellMissing(T.Columns[RequireColumn(T, ColName)], Row);
end;

procedure TableSetMissing(var T: TTable; Row: Integer;
  const ColName: string);
var
  Idx: Integer;
begin
  Idx := WritableColumn(T, Row, ColName);   { may move T.Columns }
  MarkMissing(T.Columns[Idx], Row);
end;

function TableCellText(const T: TTable; Row: Integer;
  const ColName: string): string;
begin
  ValidateTable(T);
  CheckRow(T, Row);
  Result := TextAt(T.Columns[RequireColumn(T, ColName)], Row);
end;

function TableFindRow(const T: TTable; const ColName, Value: string): Integer;
var
  Idx, R: Integer;
begin
  ValidateTable(T);
  Idx := RequireColumn(T, ColName);
  for R := 0 to T.RowCount - 1 do
    if (not CellMissing(T.Columns[Idx], R)) and
      (TextAt(T.Columns[Idx], R) = Value) then
      Exit(R);
  Result := -1;
end;

{ ---- Dates ---- }

{ Days since 1970-01-01 in the proleptic Gregorian calendar }
function DaysFromCivil(Y, M, D: Integer): Int64;
var
  Era, Yoe, Doy, Doe: Int64;
begin
  if M <= 2 then
    Dec(Y);
  if Y >= 0 then
    Era := Y div 400
  else
    Era := (Y - 399) div 400;
  Yoe := Y - Era * 400;
  if M > 2 then
    Doy := (153 * (M - 3) + 2) div 5 + D - 1
  else
    Doy := (153 * (M + 9) + 2) div 5 + D - 1;
  Doe := Yoe * 365 + Yoe div 4 - Yoe div 100 + Doy;
  Result := Era * 146097 + Doe - 719468;
end;

procedure CivilFromDays(Z: Int64; out Y, M, D: Integer);
var
  Era, Doe, Yoe, Doy, Mp: Int64;
begin
  Z := Z + 719468;
  if Z >= 0 then
    Era := Z div 146097
  else
    Era := (Z - 146096) div 146097;
  Doe := Z - Era * 146097;
  Yoe := (Doe - Doe div 1460 + Doe div 36524 - Doe div 146096) div 365;
  Doy := Doe - (365 * Yoe + Yoe div 4 - Yoe div 100);
  Mp := (5 * Doy + 2) div 153;
  D := Integer(Doy - (153 * Mp + 2) div 5 + 1);
  if Mp < 10 then
    M := Integer(Mp + 3)
  else
    M := Integer(Mp - 9);
  Y := Integer(Yoe + Era * 400);
  if M <= 2 then
    Inc(Y);
end;

function DaysOfMonth(Y, M: Integer): Integer;
const
  cDays: array[1..12] of Integer = (31, 28, 31, 30, 31, 30, 31, 31, 30, 31,
    30, 31);
begin
  Result := cDays[M];
  if (M = 2) and (Y mod 4 = 0) and ((Y mod 100 <> 0) or (Y mod 400 = 0)) then
    Result := 29;
end;

{ Micros = Days * cTableDay + Rest, 0 <= Rest < cTableDay }
procedure SplitDay(Micros: Int64; out Days, Rest: Int64);
begin
  Days := Micros div cTableDay;
  Rest := Micros mod cTableDay;
  if Rest < 0 then
  begin
    Dec(Days);
    Inc(Rest, cTableDay);
  end;
end;

function TableDateMicros(Year, Month, Day: Integer): Int64;
begin
  if (Year < 1) or (Year > 9999) or (Month < 1) or (Month > 12) or
    (Day < 1) or (Day > DaysOfMonth(Year, Month)) then
    raise ETableError.CreateFmt('%d-%d-%d is not a date',
      [Year, Month, Day]);
  Result := DaysFromCivil(Year, Month, Day) * cTableDay;
end;

function TableTryParseDate(const S: string; out Micros: Int64): Boolean;
var
  P: Integer;

  function Digits(Count: Integer; out V: Integer): Boolean;
  var
    I: Integer;
  begin
    V := 0;
    if P + Count - 1 > Length(S) then
      Exit(False);
    for I := P to P + Count - 1 do
    begin
      if not (S[I] in ['0'..'9']) then
        Exit(False);
      V := V * 10 + Ord(S[I]) - Ord('0');
    end;
    Inc(P, Count);
    Result := True;
  end;

  function Next(C: Char): Boolean;
  begin
    Result := (P <= Length(S)) and (S[P] = C);
    if Result then
      Inc(P);
  end;

var
  Y, M, D, H, N, Sec, Fraction, F, Count: Integer;
begin
  Micros := cTableMissing;
  Result := False;
  P := 1;
  M := 0;
  D := 0;
  if not (Digits(4, Y) and Next('-') and Digits(2, M) and Next('-') and
    Digits(2, D)) then
    Exit;
  if (Y < 1) or (M < 1) or (M > 12) or (D < 1) or (D > DaysOfMonth(Y, M)) then
    Exit;
  H := 0;
  N := 0;
  Sec := 0;
  Fraction := 0;
  if P <= Length(S) then
  begin
    if not (Next(' ') or Next('T')) then
      Exit;
    if not (Digits(2, H) and Next(':') and Digits(2, N)) then
      Exit;
    if Next(':') then
    begin
      if not Digits(2, Sec) then
        Exit;
      if Next('.') then
      begin
        Count := 0;
        while (Count < 6) and Digits(1, F) do
        begin
          Fraction := Fraction * 10 + F;
          Inc(Count);
        end;
        if Count = 0 then
          Exit;
        while Count < 6 do
        begin
          Fraction := Fraction * 10;
          Inc(Count);
        end;
      end;
    end;
    if (P <= Length(S)) or (H > 23) or (N > 59) or (Sec > 59) then
      Exit;
  end;
  Micros := DaysFromCivil(Y, M, D) * cTableDay +
    (Int64(H) * 3600 + N * 60 + Sec) * 1000000 + Fraction;
  Result := True;
end;

function ClockText(Rest: Int64): string;
begin
  Result := Format('%.2d:%.2d:%.2d', [Rest div 3600000000,
    Rest div 60000000 mod 60, Rest div 1000000 mod 60]);
  if Rest mod 1000000 <> 0 then
    Result := Result + Format('.%.6d', [Rest mod 1000000]);
end;

function TableDateToText(Micros: Int64): string;
var
  Days, Rest: Int64;
  Y, M, D: Integer;
begin
  if Micros = cTableMissing then
    Exit('');
  SplitDay(Micros, Days, Rest);
  CivilFromDays(Days, Y, M, D);
  Result := Format('%.4d-%.2d-%.2d', [Y, M, D]);
  if Rest <> 0 then
    Result := Result + ' ' + ClockText(Rest);
end;

function TableDurationToText(Micros: Int64): string;
var
  Days, Rest: Int64;
begin
  if Micros = cTableMissing then
    Exit('');
  SplitDay(Micros, Days, Rest);
  Result := IntToStr(Days) + ' days ';
  if Days < 0 then
    Result := Result + '+';
  Result := Result + ClockText(Rest);
end;

const
  cUnixDay = 719163;             { 1970-01-01 as TTimeStamp.Date }

function TableDateTimeToMicros(Value: TDateTime): Int64;
var
  Stamp: TTimeStamp;
begin
  Stamp := DateTimeToTimeStamp(Value);
  Result := (Int64(Stamp.Date) - cUnixDay) * cTableDay +
    Int64(Stamp.Time) * 1000;
end;

function TableMicrosToDateTime(Micros: Int64): TDateTime;
var
  Days, Rest: Int64;
  Stamp: TTimeStamp;
begin
  SplitDay(Micros, Days, Rest);
  Stamp.Date := Integer(Days + cUnixDay);
  Stamp.Time := Integer(Rest div 1000);
  Result := TimeStampToDateTime(Stamp);
end;

procedure TableAddDatePart(var T: TTable; const NewName, DateCol: string;
  Part: TTableDatePart);
var
  C, N: TTableColumn;
  R, Y, M, D: Integer;
  Days, Rest, V: Int64;

  { the day is the first or, when Last, the last one of Months months }
  function AtEdge(Months: Integer; Last: Boolean): Integer;
  begin
    if Last then
      CivilFromDays(Days + 1, Y, M, D);
    Result := Ord((D = 1) and ((M - 1) mod Months = 0));
  end;

begin
  C := TableColumnOf(T, DateCol);
  RequireKind(C, tckDate);
  if Part >= dpIsMonthStart then
    N := NewColumn(NewName, tckBool, T.RowCount)
  else
    N := NewColumn(NewName, tckInt, T.RowCount);
  for R := 0 to T.RowCount - 1 do
  begin
    if CellMissing(C, R) then
      Continue;
    SplitDay(C.Ints[R], Days, Rest);
    CivilFromDays(Days, Y, M, D);
    case Part of
      dpYear: V := Y;
      dpMonth: V := M;
      dpDay: V := D;
      dpHour: V := Rest div 3600000000;
      dpMinute: V := Rest div 60000000 mod 60;
      dpSecond: V := Rest div 1000000 mod 60;
      dpQuarter: V := (M + 2) div 3;
      dpDayOfWeek: V := ((Days + 3) mod 7 + 7) mod 7;
      dpIsoYear, dpIsoWeek:
        begin                            { by the Thursday of the week }
          Days := Days - ((Days + 3) mod 7 + 7) mod 7 + 3;
          CivilFromDays(Days, Y, M, D);
          V := Y;
          if Part = dpIsoWeek then
            V := (Days - DaysFromCivil(Y, 1, 1)) div 7 + 1;
        end;
      dpIsMonthStart: V := AtEdge(1, False);
      dpIsMonthEnd: V := AtEdge(1, True);
      dpIsQuarterStart: V := AtEdge(3, False);
      dpIsQuarterEnd: V := AtEdge(3, True);
      dpIsYearStart: V := AtEdge(12, False);
      dpIsYearEnd: V := AtEdge(12, True);
    else
      V := Days - DaysFromCivil(Y, 1, 1) + 1;
    end;
    N.Ints[R] := V;
  end;
  if N.Kind = tckInt then                { a gap is False otherwise }
    for R := 0 to T.RowCount - 1 do
      if CellMissing(C, R) then
        MarkMissing(N, R);
  TablePutColumn(T, N);
end;

procedure TableAddDateFromParts(var T: TTable; const NewName, YearCol,
  MonthCol, DayCol: string; DefaultDay: Integer);
var
  Years, Months, Days: TTableColumnData;
  N: TTableColumn;
  R: Integer;
begin
  Years := TableColumnValues(T, YearCol);
  Months := TableColumnValues(T, MonthCol);
  Days := nil;
  if DayCol <> '' then
    Days := TableColumnValues(T, DayCol)
  else
  begin
    SetLength(Days, T.RowCount);
    for R := 0 to High(Days) do
      Days[R] := DefaultDay;
  end;
  N := NewColumn(NewName, tckDate, T.RowCount);
  for R := 0 to T.RowCount - 1 do
    if IsNaNValue(Years[R]) or IsNaNValue(Months[R]) or
      IsNaNValue(Days[R]) then
      N.Ints[R] := cTableMissing
    else
      N.Ints[R] := TableDateMicros(Trunc(Years[R]), Trunc(Months[R]),
        Trunc(Days[R]));
  TablePutColumn(T, N);
end;

procedure TableAddDays(var T: TTable; const NewName, DurationCol: string);
var
  C, N: TTableColumn;
  R: Integer;
begin
  C := TableColumnOf(T, DurationCol);
  RequireKind(C, tckDuration);
  N := NewColumn(NewName, tckFloat, T.RowCount);
  for R := 0 to T.RowCount - 1 do
    if CellMissing(C, R) then
      N.Data[R] := TableNaN
    else
      N.Data[R] := NumberAt(C, R) / 86400000000.0;
  TablePutColumn(T, N);
end;

{ ---- Kinds ---- }

function TableTryParseNumber(const S: string; out Value: Double;
  out IsInt: Boolean; out IntValue: Int64): Boolean;
var
  I, First, Last, WholeStart, Whole, FracStart, FracLen, ExpAt: Integer;
  Word, Body: string;
  Neg: Boolean;

  procedure SkipDigits;
  begin
    while (I <= Last) and (S[I] in ['0'..'9']) do
      Inc(I);
  end;

begin
  Result := False;
  Value := 0.0;
  IntValue := 0;
  IsInt := False;
  First := 1;
  Last := Length(S);
  while (First <= Last) and (S[First] in [#9..#13, ' ']) do
    Inc(First);
  while (Last >= First) and (S[Last] in [#9..#13, ' ']) do
    Dec(Last);
  I := First;
  Neg := (I <= Last) and (S[I] = '-');
  if (I <= Last) and (S[I] in ['+', '-']) then
    Inc(I);
  if I > Last then
    Exit;
  if S[I] in ['i', 'I', 'n', 'N'] then
  begin
    Word := LowerCase(Copy(S, I, Last - I + 1));
    if (Word = 'inf') or (Word = 'infinity') then
      Value := SignedInf(Neg)
    else if Word = 'nan' then
      Value := TableNaN
    else
      Exit;
    Exit(True);
  end;
  WholeStart := I;
  SkipDigits;
  Whole := I - WholeStart;
  if I > Last then
  begin
    IsInt := TryStrToInt64(Copy(S, WholeStart, Whole), IntValue);
    if IsInt and Neg then
      IntValue := -IntValue;
  end;
  FracStart := I + 1;
  FracLen := 0;
  if (I <= Last) and (S[I] = '.') then
  begin
    Inc(I);
    SkipDigits;
    FracLen := I - FracStart;
  end;
  if Whole + FracLen = 0 then
    Exit;
  ExpAt := 0;
  if (I <= Last) and (S[I] in ['e', 'E']) then
  begin
    ExpAt := I;
    Inc(I);
    if (I <= Last) and (S[I] in ['+', '-']) then
      Inc(I);
    if (I > Last) or not (S[I] in ['0'..'9']) then
      Exit;
    SkipDigits;
  end;
  if I <= Last then
    Exit;
  if IsInt then
    Value := IntValue
  else if (ExpAt = 0) and (Whole + FracLen <= 15) then
  begin
    { one correctly rounded division, see FloatText }
    Value := StrToInt64(Copy(S, WholeStart, Whole) +
      Copy(S, FracStart, FracLen)) / cPowerOfTen[FracLen];
    if Neg then
      Value := -Value;
  end
  else
  begin
    { PythonFloatParse wants digits on both sides of the point }
    Body := Copy(S, WholeStart, Whole);
    if Body = '' then
      Body := '0';
    if FracLen > 0 then
      Body := Body + '.' + Copy(S, FracStart, FracLen)
    else
      Body := Body + '.0';
    if ExpAt > 0 then
      Body := Body + Copy(S, ExpAt, Last - ExpAt + 1);
    Value := PythonFloatParse(Body);
    if Neg then
      Value := -Value;
  end;
  Result := True;
end;

{ Text to numbers. AllowEmpty: '' is missing, as in pd.to_numeric.
  Whole: tckInt when every value is an integer. }
function TextToNumbers(const C: TTableColumn; Coerce, AllowEmpty,
  Whole: Boolean): TTableColumn;  { entry point }
var
  R: Integer;
  AllInt, IsInt: Boolean;
  V: Double;
  I: Int64;
  S: string;
begin
  Result := NewColumn(C.Name, tckFloat, CountOf(C));
  SetLength(Result.Ints, CountOf(C));
  AllInt := Whole;
  for R := 0 to High(Result.Data) do
  begin
    S := TextAt(C, R);
    if CellMissing(C, R) or (AllowEmpty and (S = '')) then
    begin
      Result.Data[R] := TableNaN;
      AllInt := False;
      Continue;
    end;
    if not TableTryParseNumber(S, V, IsInt, I) then
    begin
      if not Coerce then
        raise ETableError.CreateFmt(
          'cannot read ''%s'' at position %d of column ''%s'' as a number',
          [S, R, C.Name]);
      V := TableNaN;
      IsInt := False;
    end;
    AllInt := AllInt and IsInt;
    Result.Data[R] := V;
    Result.Ints[R] := I;
  end;
  if AllInt then
  begin
    Result.Kind := tckInt;
    Result.Data := nil;
  end
  else
    Result.Ints := nil;
end;

procedure TableToNumeric(var T: TTable; const ColName: string;
  Coerce: Boolean);
var
  C, N: TTableColumn;
  R: Integer;
begin
  C := TableColumnOf(T, ColName);
  if C.Kind in cTableNumericKinds then
    Exit;
  RequireText(C);
  N := TextToNumbers(C, Coerce, True, True);
  if not Coerce then
    for R := 0 to T.RowCount - 1 do
      if CellMissing(N, R) and (TextAt(C, R) <> '') then
        raise ETableError.CreateFmt(
          'cannot read ''%s'' at position %d of column ''%s'' as a number',
          [TextAt(C, R), R, ColName]);     { 'nan', refused by pandas too }
  TablePutColumn(T, N);
end;

{ The distinct values of C as text, in the order of the values }
function SortedTexts(const C: TTableColumn): TTableStringData;
var
  Codes, FirstRow: TTableRowIndex;
  Cols: TColumnArray = nil;
  I: Integer;
begin
  SetLength(Cols, 1);
  Cols[0] := C;
  MakeGroups(Cols, CountOf(C), True, True, Codes, FirstRow);
  Result := nil;
  SetLength(Result, Length(FirstRow));
  for I := 0 to High(Result) do
    Result[I] := TextAt(C, FirstRow[I]);
end;

{ C, a text column, as a category }
function TextToCategory(const C: TTableColumn; const Cats: array of string;
  Ordered: Boolean): TTableColumn;  { entry point }
var
  Both: TTableStringData = nil;
  Skip: TTableMask = nil;
  Codes: TTableRowIndex;
  NCats, R: Integer;
begin
  NCats := Length(Cats);
  SetLength(Both, NCats + CountOf(C));
  SetLength(Skip, Length(Both));
  for R := 0 to NCats - 1 do
    Both[R] := Cats[R];
  for R := 0 to CountOf(C) - 1 do
  begin
    Both[NCats + R] := C.Text[R];
    Skip[NCats + R] := CellMissing(C, R);
  end;
  CodeTexts(Both, Skip, Codes);
  Result := NewColumn(C.Name, tckCategory, CountOf(C));
  Result.Ordered := Ordered;
  SetLength(Result.Categories, NCats);
  for R := 0 to NCats - 1 do
  begin
    if Codes[R] <> R then
      raise ETableError.CreateFmt('category ''%s'' is given twice',
        [Cats[R]]);
    Result.Categories[R] := Cats[R];
  end;
  for R := 0 to CountOf(C) - 1 do
    if (Codes[NCats + R] >= 0) and (Codes[NCats + R] < NCats) then
      Result.Ints[R] := Codes[NCats + R]
    else
      Result.Ints[R] := cTableMissing;
end;

procedure TableSetCategories(var T: TTable; const ColName: string;
  const Categories: array of string; Ordered: Boolean);
var
  C, N: TTableColumn;
begin
  C := TableColumnOf(T, ColName);
  RequireText(C);
  C := ColumnToText(C);
  N := TextToCategory(C, Categories, Ordered);
  TablePutColumn(T, N);
end;

{ astype(int): text, bool, or float without missing values }
function ColumnToInt(const Source: TTableColumn): TTableColumn;
  { entry point }
var
  C: TTableColumn;
  R: Integer;
  V: Double;
begin
  C := Source;
  if C.Kind in [tckString, tckCategory] then
    C := TextToNumbers(C, False, False, True);
  if C.Kind = tckInt then
    Exit(C);
  Result := NewColumn(C.Name, tckInt, CountOf(C));
  for R := 0 to CountOf(C) - 1 do
  begin
    V := NumberAt(C, R);
    if IsNaNValue(V) or IsInfValue(V) then
      raise ETableError.CreateFmt('column ''%s'': cannot convert ' +
        'missing or infinite values to integer', [C.Name]);
    Result.Ints[R] := Trunc(V);
  end;
end;

procedure TableConvert(var T: TTable; const ColName: string;
  Kind: TTableColumnKind);
var
  C, N: TTableColumn;
  R: Integer;
  Cats: TTableStringData;
  Allowed: Boolean;
begin
  C := TableColumnOf(T, ColName);
  if C.Kind = Kind then
    Exit;
  case Kind of
    tckString, tckCategory: Allowed := True;
    tckFloat, tckInt: Allowed := C.Kind in [tckFloat, tckInt, tckBool,
      tckString, tckCategory];
    tckBool: Allowed := C.Kind in cTableNumericKinds;
    tckDate: Allowed := C.Kind in [tckString, tckCategory];
  else
    Allowed := False;
  end;
  if not Allowed then
    raise ETableError.CreateFmt('cannot convert column ''%s'' from %s to %s',
      [ColName, TableKindName(C.Kind), TableKindName(Kind)]);
  N := NewColumn(ColName, Kind, T.RowCount);
  case Kind of
    tckString: N := ColumnToText(C);
    tckCategory:
      begin
        Cats := SortedTexts(C);
        C := ColumnToText(C);
        N := TextToCategory(C, Cats, False);
      end;
    tckFloat:
      if C.Kind in [tckString, tckCategory] then
        N := TextToNumbers(C, False, False, False)
      else
      begin
        N := C;
        IntToFloat(N);
      end;
    tckInt: N := ColumnToInt(C);
    tckBool:
      for R := 0 to T.RowCount - 1 do
        if CellMissing(C, R) then
          N.Ints[R] := cTableMissing
        else
          N.Ints[R] := Ord(NumberAt(C, R) <> 0.0);
  else
    for R := 0 to T.RowCount - 1 do
      if CellMissing(C, R) then
        N.Ints[R] := cTableMissing
      else if not TableTryParseDate(TextAt(C, R), N.Ints[R]) then
        raise ETableError.CreateFmt(
          '''%s'' at position %d of column ''%s'' is not an ISO date',
          [TextAt(C, R), R, ColName]);
  end;
  TablePutColumn(T, N);
end;

{ ---- Masks ---- }

function Holds(Order: Integer; Op: TTableCompare): Boolean;
begin
  case Op of
    tcEqual: Result := Order = 0;
    tcNotEqual: Result := Order <> 0;
    tcLess: Result := Order < 0;
    tcLessEqual: Result := Order <= 0;
    tcGreater: Result := Order > 0;
  else
    Result := Order >= 0;
  end;
end;

function TableWhere(const T: TTable; const ColName: string;
  Op: TTableCompare; Value: Double): TTableMask;
var
  C: TTableColumn;
  R: Integer;
begin
  C := TableColumnOf(T, ColName);
  RequireNumeric(C);
  Result := nil;
  SetLength(Result, T.RowCount);
  for R := 0 to T.RowCount - 1 do
    if CellMissing(C, R) or IsNaNValue(Value) then
      Result[R] := Op = tcNotEqual
    else
      Result[R] := Holds(CompareDouble(NumberAt(C, R), Value), Op);
end;

function TableWhere(const T: TTable; const ColName: string;
  Op: TTableCompare; const Value: string): TTableMask;
var
  C: TTableColumn;
  R, Order: Integer;
  V: Int64;
  AsInts: Boolean;
begin
  C := TableColumnOf(T, ColName);
  V := 0;
  AsInts := (C.Kind = tckDate) or
    (C.Kind = tckCategory) and not (Op in [tcEqual, tcNotEqual]);
  if C.Kind = tckDate then
  begin
    if not TableTryParseDate(Value, V) then
      raise ETableError.CreateFmt('''%s'' is not a date', [Value]);
  end
  else
    RequireText(C);
  if AsInts and (C.Kind = tckCategory) then
  begin
    if not C.Ordered then
      raise ETableError.CreateFmt('the categories of column ''%s'' have ' +
        'no order', [ColName]);
    V := CategoryOf(C, Value);
  end;
  Result := nil;
  SetLength(Result, T.RowCount);
  for R := 0 to T.RowCount - 1 do
    if CellMissing(C, R) then
      Result[R] := Op = tcNotEqual
    else
    begin
      if AsInts then
        Order := CompareInt64(C.Ints[R], V)
      else
        Order := CompareStr(TextAt(C, R), Value);
      Result[R] := Holds(Order, Op);
    end;
end;

function TableWhereColumns(const T: TTable; const ColA: string;
  Op: TTableCompare; const ColB: string): TTableMask;
var
  A, B: TTableColumn;
  R, Order: Integer;
  Numbers, Texts: Boolean;
begin
  A := TableColumnOf(T, ColA);
  B := TableColumnOf(T, ColB);
  Numbers := (A.Kind in [tckFloat, tckInt, tckBool]) and
    (B.Kind in [tckFloat, tckInt, tckBool]);
  Texts := (A.Kind in [tckString, tckCategory]) and
    (B.Kind in [tckString, tckCategory]);
  if not (Numbers or Texts or ((A.Kind = B.Kind) and
    (A.Kind in [tckDate, tckDuration]))) then
    raise ETableError.CreateFmt('cannot compare %s with %s',
      [TableKindName(A.Kind), TableKindName(B.Kind)]);
  Result := nil;
  SetLength(Result, T.RowCount);
  for R := 0 to T.RowCount - 1 do
    if CellMissing(A, R) or CellMissing(B, R) then
      Result[R] := Op = tcNotEqual
    else
    begin
      if Texts then
        Order := CompareStr(TextAt(A, R), TextAt(B, R))
      else if (A.Kind = tckFloat) or (B.Kind = tckFloat) then
        Order := CompareDouble(NumberAt(A, R), NumberAt(B, R))
      else
        Order := CompareInt64(A.Ints[R], B.Ints[R]);
      Result[R] := Holds(Order, Op);
    end;
end;

function TableBetween(const T: TTable; const ColName: string;
  Lowest, Highest: Double): TTableMask;
var
  A, B: TTableMask;
begin
  A := TableWhere(T, ColName, tcGreaterEqual, Lowest);
  B := TableWhere(T, ColName, tcLessEqual, Highest);
  Result := MaskAnd(A, B);
end;

function TableBetween(const T: TTable; const ColName: string;
  const Lowest, Highest: string): TTableMask;
var
  A, B: TTableMask;
begin
  A := TableWhere(T, ColName, tcGreaterEqual, Lowest);
  B := TableWhere(T, ColName, tcLessEqual, Highest);
  Result := MaskAnd(A, B);
end;

function TableIsIn(const T: TTable; const ColName: string;
  const Values: array of Double): TTableMask;
var
  C: TTableColumn;
  R, I: Integer;
  V: Double;
begin
  C := TableColumnOf(T, ColName);
  RequireNumeric(C);
  Result := nil;
  SetLength(Result, T.RowCount);
  for R := 0 to T.RowCount - 1 do
  begin
    V := NumberAt(C, R);
    for I := 0 to High(Values) do
      if IsNaNValue(V) or IsNaNValue(Values[I]) then
        { isin finds NaN among the values }
        Result[R] := Result[R] or (IsNaNValue(V) and IsNaNValue(Values[I]))
      else
        Result[R] := Result[R] or (V = Values[I]);
  end;
end;

function TableIsIn(const T: TTable; const ColName: string;
  const Values: array of string): TTableMask;
var
  C: TTableColumn;
  R, I: Integer;
begin
  C := TableColumnOf(T, ColName);
  RequireText(C);
  Result := nil;
  SetLength(Result, T.RowCount);
  for R := 0 to T.RowCount - 1 do
    if not CellMissing(C, R) then
      for I := 0 to High(Values) do
        Result[R] := Result[R] or (TextAt(C, R) = Values[I]);
end;

function TableIsNull(const T: TTable; const ColName: string): TTableMask;
var
  C: TTableColumn;
  R: Integer;
begin
  C := TableColumnOf(T, ColName);
  Result := nil;
  SetLength(Result, T.RowCount);
  for R := 0 to T.RowCount - 1 do
    Result[R] := CellMissing(C, R);
end;

function TableNotNull(const T: TTable; const ColName: string): TTableMask;
var
  A: TTableMask;
begin
  A := TableIsNull(T, ColName);
  Result := MaskNot(A);
end;

function TableMaskOf(const T: TTable; const BoolCol: string): TTableMask;
var
  C: TTableColumn;
  R: Integer;
begin
  C := TableColumnOf(T, BoolCol);
  RequireKind(C, tckBool);
  Result := nil;
  SetLength(Result, T.RowCount);
  for R := 0 to T.RowCount - 1 do
    Result[R] := C.Ints[R] = 1;
end;

procedure CheckSameLength(const A, B: TTableMask);  { entry point }
begin
  if Length(A) <> Length(B) then
    raise ETableError.CreateFmt('masks have %d and %d entries',
      [Length(A), Length(B)]);
end;

function MaskAnd(const A, B: TTableMask): TTableMask;
var
  I: Integer;
begin
  CheckSameLength(A, B);
  Result := nil;
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
    Result[I] := A[I] and B[I];
end;

function MaskOr(const A, B: TTableMask): TTableMask;
var
  I: Integer;
begin
  CheckSameLength(A, B);
  Result := nil;
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
    Result[I] := A[I] or B[I];
end;

function MaskNot(const A: TTableMask): TTableMask;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
    Result[I] := not A[I];
end;

function MaskCount(const A: TTableMask): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(A) do
    Inc(Result, Ord(A[I]));
end;

function MaskAny(const A: TTableMask): Boolean;
begin
  Result := MaskCount(A) > 0;
end;

function MaskAll(const A: TTableMask): Boolean;
begin
  Result := MaskCount(A) = Length(A);
end;

{ ---- Column operations ---- }

function ComputeColumns(const A, B: TTableColumn; Op: TTableOp;
  const Name: string): TTableColumn;  { entry point }
var
  R: Integer;
  Kind: TTableColumnKind;
begin
  if (A.Kind = tckInt) and (B.Kind = tckInt) and (Op <> toDiv) then
    Kind := tckInt
  else if (A.Kind in [tckFloat, tckInt, tckBool]) and
    (B.Kind in [tckFloat, tckInt, tckBool]) then
    Kind := tckFloat
  else if (A.Kind = tckDate) and (B.Kind = tckDate) and (Op = toSub) then
    Kind := tckDuration
  else if (A.Kind = tckDuration) and (B.Kind = tckDuration) and
    (Op in [toAdd, toSub]) then
    Kind := tckDuration
  else if (A.Kind = tckDate) and (B.Kind = tckDuration) and
    (Op in [toAdd, toSub]) or
    (A.Kind = tckDuration) and (B.Kind = tckDate) and (Op = toAdd) then
    Kind := tckDate
  else
    raise ETableError.CreateFmt(
      'cannot compute with columns ''%s'' (%s) and ''%s'' (%s)',
      [A.Name, TableKindName(A.Kind), B.Name, TableKindName(B.Kind)]);
  Result := NewColumn(Name, Kind, CountOf(A));
  for R := 0 to CountOf(A) - 1 do
    if Kind = tckFloat then
      Result.Data[R] := SafeOp(NumberAt(A, R), NumberAt(B, R), Op)
    else if CellMissing(A, R) or CellMissing(B, R) then
      Result.Ints[R] := cTableMissing
    else
      case Op of
        toAdd: Result.Ints[R] := A.Ints[R] + B.Ints[R];
        toSub: Result.Ints[R] := A.Ints[R] - B.Ints[R];
      else
        Result.Ints[R] := A.Ints[R] * B.Ints[R];
      end;
end;

procedure TableAddComputedColumn(var T: TTable; const Name: string;
  const AName, BName: string; Op: TTableOp);
var
  A, B, C: TTableColumn;
begin
  A := TableColumnOf(T, AName);
  B := TableColumnOf(T, BName);
  C := ComputeColumns(A, B, Op, Name);
  AppendColumn(T, C);
end;

procedure TableAddScaledColumn(var T: TTable; const NewName, ColName: string;
  Op: TTableOp; Value: Double);
var
  A, B, C: TTableColumn;
  R: Integer;
begin
  A := TableColumnOf(T, ColName);
  RequireNumeric(A);
  B := NewColumn('', tckInt, T.RowCount);
  for R := 0 to T.RowCount - 1 do
    PutNumber(B, R, Value);
  C := ComputeColumns(A, B, Op, NewName);
  TablePutColumn(T, C);
end;

procedure TableAddSelect(var T: TTable; const NewName: string;
  const Masks: array of TTableMask; const Values: array of string;
  const ElseValue: string);
var
  C: TTableColumn;
  I, R: Integer;
begin
  ValidateTable(T);
  if Length(Masks) <> Length(Values) then
    raise ETableError.CreateFmt('%d masks but %d values',
      [Length(Masks), Length(Values)]);
  for I := 0 to High(Masks) do
    CheckMask(T, Masks[I]);
  C := NewColumn(NewName, tckString, T.RowCount);
  for R := 0 to T.RowCount - 1 do
  begin
    C.Text[R] := ElseValue;
    for I := 0 to High(Masks) do
      if Masks[I][R] then
      begin
        C.Text[R] := Values[I];
        Break;
      end;
  end;
  TablePutColumn(T, C);
end;

procedure TableApply(var T: TTable; const NewName: string;
  F: TTableRowNumberFunc);
var
  C: TTableColumn;
  R: Integer;
begin
  ValidateTable(T);
  C := NewColumn(NewName, tckFloat, T.RowCount);
  for R := 0 to T.RowCount - 1 do
    C.Data[R] := F(T, R);
  TablePutColumn(T, C);
end;

procedure TableApplyText(var T: TTable; const NewName: string;
  F: TTableRowTextFunc);
var
  C: TTableColumn;
  R: Integer;
begin
  ValidateTable(T);
  C := NewColumn(NewName, tckString, T.RowCount);
  for R := 0 to T.RowCount - 1 do
    C.Text[R] := F(T, R);
  TablePutColumn(T, C);
end;

procedure TableSetWhere(var T: TTable; const Mask: TTableMask;
  const ColName: string; Value: Double);
var
  C: TTableColumn;
  R: Integer;
begin
  C := TableColumnOf(T, ColName);
  CheckMask(T, Mask);
  RequireNumeric(C);
  MakeUnique(C);
  for R := 0 to T.RowCount - 1 do
    if Mask[R] then
      PutNumber(C, R, Value);
  TablePutColumn(T, C);
end;

procedure TableSetWhere(var T: TTable; const Mask: TTableMask;
  const ColName, Value: string);
var
  C: TTableColumn;
  R: Integer;
begin
  C := TableColumnOf(T, ColName);
  CheckMask(T, Mask);
  if C.Kind <> tckDate then
    RequireText(C);
  MakeUnique(C);
  for R := 0 to T.RowCount - 1 do
    if Mask[R] then
      PutText(C, R, Value);
  TablePutColumn(T, C);
end;

procedure TableSetMissingWhere(var T: TTable; const Mask: TTableMask;
  const ColName: string);
var
  C: TTableColumn;
  R: Integer;
begin
  C := TableColumnOf(T, ColName);
  CheckMask(T, Mask);
  MakeUnique(C);
  for R := 0 to T.RowCount - 1 do
    if Mask[R] then
      MarkMissing(C, R);
  TablePutColumn(T, C);
end;

procedure CheckReplace(Olds, News: Integer);  { entry point }
begin
  if (News <> Olds) and (News <> 1) then
    raise ETableError.CreateFmt('%d values to replace but %d new values',
      [Olds, News]);
end;

procedure TableReplace(var T: TTable; const ColName: string;
  const OldValues, NewValues: array of Double);
var
  C, N: TTableColumn;
  R, I: Integer;
begin
  CheckReplace(Length(OldValues), Length(NewValues));
  C := TableColumnOf(T, ColName);
  RequireNumeric(C);
  N := C;
  MakeUnique(N);
  for R := 0 to T.RowCount - 1 do
    if not CellMissing(C, R) then
      for I := 0 to High(OldValues) do
        if (not IsNaNValue(OldValues[I])) and
          (NumberAt(C, R) = OldValues[I]) then
        begin
          PutNumber(N, R, NewValues[Min(I, High(NewValues))]);
          Break;
        end;
  TablePutColumn(T, N);
end;

procedure TableReplace(var T: TTable; const ColName: string;
  const OldValues, NewValues: array of string);
var
  C: TTableColumn;
  R, I: Integer;
begin
  CheckReplace(Length(OldValues), Length(NewValues));
  C := TableColumnOf(T, ColName);
  RequireKind(C, tckString);
  MakeUnique(C);
  for R := 0 to T.RowCount - 1 do
    if not CellMissing(C, R) then
      for I := 0 to High(OldValues) do
        if C.Text[R] = OldValues[I] then
        begin
          C.Text[R] := NewValues[Min(I, High(NewValues))];
          Break;
        end;
  TablePutColumn(T, C);
end;

{ ---- Rows ---- }

function TableTakeRows(const T: TTable;
  const Rows: array of Integer): TTable;
var
  I: Integer;
begin
  ValidateTable(T);
  for I := 0 to High(Rows) do
    if Rows[I] <> -1 then
      CheckRow(T, Rows[I]);
  Result := TableCreate;
  SetLength(Result.Columns, Length(T.Columns));
  for I := 0 to High(T.Columns) do
    Result.Columns[I] := TakeColumn(T.Columns[I], Rows);
  Result.RowCount := Length(Rows);
end;

function RowsWhere(const Mask: array of Boolean): TTableRowIndex;
var
  R, N: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Mask));
  N := 0;
  for R := 0 to High(Mask) do
    if Mask[R] then
    begin
      Result[N] := R;
      Inc(N);
    end;
  SetLength(Result, N);
end;

function TableFilterRows(const T: TTable;
  const Mask: array of Boolean): TTable;
begin
  CheckMask(T, Mask);
  Result := TableTakeRows(T, RowsWhere(Mask));
end;

function TableSlice(const T: TTable; Start, Stop: Integer): TTable;
var
  Rows: TTableRowIndex = nil;
  I: Integer;
begin
  ValidateTable(T);
  if Start < 0 then
    Start := Max(0, T.RowCount + Start);
  if Stop < 0 then
    Stop := T.RowCount + Stop;
  Stop := Min(Stop, T.RowCount);
  if Stop > Start then
    SetLength(Rows, Stop - Start);
  for I := 0 to High(Rows) do
    Rows[I] := Start + I;
  Result := TableTakeRows(T, Rows);
end;

function TableHead(const T: TTable; N: Integer): TTable;
begin
  if N < 0 then
    raise ETableError.Create('head count must not be negative');
  Result := TableSlice(T, 0, N);
end;

function TableTail(const T: TTable; N: Integer): TTable;
begin
  if N < 0 then
    raise ETableError.Create('tail count must not be negative');
  Result := TableSlice(T, Max(0, T.RowCount - N), T.RowCount);
end;

function TableSample(const T: TTable; N: Integer; Seed: Int64): TTable;
var
  State: TRandomState;
  Picked: TIndexArray;
  Rows: TTableRowIndex = nil;
  I: Integer;
begin
  ValidateTable(T);
  if (N < 0) or (N > T.RowCount) then
    raise ETableError.CreateFmt('cannot sample %d of %d rows',
      [N, T.RowCount]);
  SeedInt(State, Seed);
  Picked := SampleIndices(State, T.RowCount, N);
  SetLength(Rows, Length(Picked));
  for I := 0 to High(Picked) do
    Rows[I] := Integer(Picked[I]);
  Result := TableTakeRows(T, Rows);
end;

function TableSelectColumns(const T: TTable;
  const Names: array of string): TTable;
var
  I: Integer;
begin
  ValidateTable(T);
  Result := TableCreate;
  for I := 0 to High(Names) do
    AppendColumn(Result, T.Columns[RequireColumn(T, Names[I])]);
  Result.RowCount := T.RowCount;
end;

function TableSortByColumns(const T: TTable; const Names: array of string;
  const Ascending: array of Boolean): TTable;
var
  Order: TTableRowIndex;
begin
  ValidateTable(T);
  RequireKeys(Names);
  if (Length(Ascending) <> 1) and (Length(Ascending) <> Length(Names)) then
    raise ETableError.CreateFmt('%d sort columns but %d directions',
      [Length(Names), Length(Ascending)]);
  Order := AllRows(T.RowCount);
  SortRows(PickColumns(T, RequireColumns(T, Names)), Ascending, Order);
  Result := TableTakeRows(T, Order);
end;

function TableSortBy(const T: TTable; const ColName: string;
  Ascending: Boolean): TTable;
begin
  Result := TableSortByColumns(T, [ColName], [Ascending]);
end;

function TableNLargest(const T: TTable; N: Integer;
  const ColName: string): TTable;
var
  S: TTable;
begin
  S := TableSortBy(T, ColName, False);
  Result := TableHead(S, Max(N, 0));
end;

function TableNSmallest(const T: TTable; N: Integer;
  const ColName: string): TTable;
var
  S: TTable;
begin
  S := TableSortBy(T, ColName, True);
  Result := TableHead(S, Max(N, 0));
end;

function TableDuplicated(const T: TTable; const Names: array of string;
  Keep: TTableKeep): TTableMask;
var
  Codes: TTableRowIndex;
  Left, Seen: TTableRowIndex;      { rows of each code: ahead, behind }
  R, Count: Integer;
begin
  ValidateTable(T);
  Count := CodeRows(PickColumns(T, RequireColumns(T, Names)), T.RowCount,
    False, Codes);
  Left := nil;
  Seen := nil;
  SetLength(Left, Count);
  SetLength(Seen, Count);
  Result := nil;
  SetLength(Result, T.RowCount);
  for R := 0 to T.RowCount - 1 do
    Inc(Left[Codes[R]]);
  for R := 0 to T.RowCount - 1 do
  begin
    Dec(Left[Codes[R]]);
    Result[R] := (Keep <> tkLast) and (Seen[Codes[R]] > 0) or
      (Keep <> tkFirst) and (Left[Codes[R]] > 0);
    Inc(Seen[Codes[R]]);
  end;
end;

function TableDropDuplicates(const T: TTable; const Names: array of string;
  Keep: TTableKeep): TTable;
var
  Mask: TTableMask;
begin
  Mask := TableDuplicated(T, Names, Keep);
  Result := TableFilterRows(T, MaskNot(Mask));
end;

{ ---- Missing values ---- }

function TableMissingCounts(const T: TTable): TTable;
var
  Names, Counts: TTableColumn;
  I: Integer;
begin
  ValidateTable(T);
  Names := NewColumn('column', tckString, Length(T.Columns));
  Counts := NewColumn('missing', tckInt, Length(T.Columns));
  for I := 0 to High(T.Columns) do
  begin
    Names.Text[I] := T.Columns[I].Name;
    Counts.Ints[I] := MaskCount(TableIsNull(T, T.Columns[I].Name));
  end;
  Result := TableCreate;
  AppendColumn(Result, Names);
  AppendColumn(Result, Counts);
end;

function TableRowMissingCounts(const T: TTable;
  const Names: array of string): TTableIntData;
var
  Idx: TTableRowIndex;
  I, R: Integer;
begin
  ValidateTable(T);
  Idx := RequireColumns(T, Names);
  Result := nil;
  SetLength(Result, T.RowCount);
  for I := 0 to High(Idx) do
    for R := 0 to T.RowCount - 1 do
      if CellMissing(T.Columns[Idx[I]], R) then
        Inc(Result[R]);
end;

function TableDropMissingThresh(const T: TTable;
  const Names: array of string; Thresh: Integer): TTable;
var
  Counts: TTableIntData;
  Mask: TTableMask = nil;
  R, Width: Integer;
begin
  Counts := TableRowMissingCounts(T, Names);
  Width := Length(Names);
  if Width = 0 then
    Width := Length(T.Columns);
  SetLength(Mask, T.RowCount);
  for R := 0 to T.RowCount - 1 do
    Mask[R] := Width - Counts[R] >= Thresh;
  Result := TableFilterRows(T, Mask);
end;

function TableDropMissing(const T: TTable; const Names: array of string;
  How: TTableDropHow): TTable;
var
  Width: Integer;
begin
  Width := Length(Names);
  if Width = 0 then
    Width := Length(T.Columns);
  if How = tdAll then
    Width := Min(Width, 1);
  Result := TableDropMissingThresh(T, Names, Width);
end;

procedure TableFillMissing(var T: TTable; const ColName: string;
  Value: Double);
begin
  TableSetWhere(T, TableIsNull(T, ColName), ColName, Value);
end;

procedure TableFillMissing(var T: TTable; const ColName, Value: string);
begin
  TableSetWhere(T, TableIsNull(T, ColName), ColName, Value);
end;

procedure TableFillMissingFrom(var T: TTable; const ColName,
  FromCol: string);
var
  C, F: TTableColumn;
  Source: TTableRowIndex = nil;
  R: Integer;
begin
  C := TableColumnOf(T, ColName);
  F := TableColumnOf(T, FromCol);
  F := StackTwo(C, F);
  SetLength(Source, T.RowCount);
  for R := 0 to T.RowCount - 1 do
  begin
    Source[R] := R;
    if CellMissing(C, R) then
      Source[R] := T.RowCount + R;
  end;
  C := TakeColumn(F, Source);
  TablePutColumn(T, C);
end;

{ Fills from the last value before, or after, the missing one }
procedure FillAlong(var T: TTable; const ColName: string; Down: Boolean);
var
  C: TTableColumn;
  Source: TTableRowIndex = nil;
  I, R, Last: Integer;
begin
  C := TableColumnOf(T, ColName);
  SetLength(Source, T.RowCount);
  Last := -1;
  for I := 0 to T.RowCount - 1 do
  begin
    R := I;
    if not Down then
      R := T.RowCount - 1 - I;
    if not CellMissing(C, R) then
      Last := R;
    Source[R] := Last;
  end;
  C := TakeColumn(C, Source);
  TablePutColumn(T, C);
end;

procedure TableFillForward(var T: TTable; const ColName: string);
begin
  FillAlong(T, ColName, True);
end;

procedure TableFillBackward(var T: TTable; const ColName: string);
begin
  FillAlong(T, ColName, False);
end;

{ ---- Join, merge, concatenate ---- }

procedure AddPair(var P: TRowPairs; L, R: Integer);
begin
  if P.Count = Length(P.L) then
  begin
    SetLength(P.L, P.Count * 2 + 16);
    SetLength(P.R, Length(P.L));
  end;
  P.L[P.Count] := L;
  P.R[P.Count] := R;
  Inc(P.Count);
end;

{ The key of each pair, from the side that has it }
function JoinedKey(const L, R: TTableColumn; const P: TRowPairs):
  TTableColumn;
var
  Both: TTableColumn;
  Rows: TTableRowIndex = nil;
  I, LN: Integer;
begin
  Both := StackTwo(L, R);
  LN := CountOf(L);
  SetLength(Rows, P.Count);
  for I := 0 to P.Count - 1 do
    if P.L[I] >= 0 then
      Rows[I] := P.L[I]
    else
      Rows[I] := LN + P.R[I];
  Result := TakeColumn(Both, Rows);
end;

{ The pairs of rows with equal keys, -1 where a side has no row, in the
  order of pd.merge: that of the left rows (jkRight: the right rows), or
  sorted by key for jkOuter }
function MatchRows(const LCols, RCols: TColumnArray; LN, RN: Integer;
  Kind: TJoinKind; MatchMissing: Boolean): TRowPairs;
var
  Both: TColumnArray = nil;
  Codes, Outer, Inner, Order, L, R: TTableRowIndex;
  Groups: TTableRowGroups;
  Used: TTableMask = nil;
  K, Count, I, J, Code: Integer;
begin
  Result.L := nil;
  Result.R := nil;
  Result.Count := 0;
  SetLength(Both, Length(LCols));
  for K := 0 to High(LCols) do
    Both[K] := StackTwo(LCols[K], RCols[K]);
  Count := CodeRows(Both, LN + RN, not MatchMissing, Codes);
  Outer := Copy(Codes, 0, LN);
  Inner := Copy(Codes, LN, RN);
  if Kind = jkRight then
  begin
    Outer := Copy(Codes, LN, RN);
    Inner := Copy(Codes, 0, LN);
  end;
  Groups := RowsOfGroups(Inner, Count);
  SetLength(Used, Length(Inner));
  for I := 0 to High(Outer) do
  begin
    Code := Outer[I];
    if (Code >= 0) and (Length(Groups[Code]) > 0) then
      for J := 0 to High(Groups[Code]) do
      begin
        AddPair(Result, I, Groups[Code][J]);
        Used[Groups[Code][J]] := True;
      end
    else if Kind <> jkInner then
      AddPair(Result, I, -1);
  end;
  if Kind = jkOuter then
    for J := 0 to High(Used) do
      if not Used[J] then
        AddPair(Result, -1, J);
  L := Copy(Result.L, 0, Result.Count);
  R := Copy(Result.R, 0, Result.Count);
  Result.L := L;
  Result.R := R;
  if Kind = jkRight then
  begin
    Result.L := R;
    Result.R := L;
  end;
  if Kind = jkOuter then
  begin
    for K := 0 to High(LCols) do
      Both[K] := JoinedKey(LCols[K], RCols[K], Result);
    Order := AllRows(Result.Count);
    SortRows(Both, [True], Order);
    L := Copy(Result.L, 0, Result.Count);
    R := Copy(Result.R, 0, Result.Count);
    for I := 0 to Result.Count - 1 do
    begin
      Result.L[I] := L[Order[I]];
      Result.R[I] := R[Order[I]];
    end;
  end;
end;

function TableMergeOn(const Left, Right: TTable;
  const LeftKeys, RightKeys: array of string; Kind: TJoinKind;
  const LeftSuffix, RightSuffix: string; Indicator: Boolean): TTable;
var
  LCols, RCols: TColumnArray;
  P: TRowPairs;
  I, K: Integer;
  C: TTableColumn;

  { The number of the key that both sides call Name, or -1 }
  function SharedKey(const Name: string): Integer;
  var
    N: Integer;
  begin
    for N := 0 to High(LCols) do
      if (LCols[N].Name = Name) and (RCols[N].Name = Name) then
        Exit(N);
    Result := -1;
  end;

begin  { entry point }
  ValidateTable(Left);
  ValidateTable(Right);
  RequireKeys(LeftKeys);
  if Length(LeftKeys) <> Length(RightKeys) then
    raise ETableError.CreateFmt('%d left keys but %d right keys',
      [Length(LeftKeys), Length(RightKeys)]);
  LCols := PickColumns(Left, RequireColumns(Left, LeftKeys));
  RCols := PickColumns(Right, RequireColumns(Right, RightKeys));
  P := MatchRows(LCols, RCols, Left.RowCount, Right.RowCount, Kind, True);
  Result := TableCreate;
  for I := 0 to High(Left.Columns) do
  begin
    K := SharedKey(Left.Columns[I].Name);
    if K >= 0 then
      C := JoinedKey(LCols[K], RCols[K], P)
    else
    begin
      C := TakeColumn(Left.Columns[I], P.L);
      if TableFindColumn(Right, C.Name) >= 0 then
        C.Name := C.Name + LeftSuffix;
    end;
    AppendColumn(Result, C);
  end;
  for I := 0 to High(Right.Columns) do
  begin
    if SharedKey(Right.Columns[I].Name) >= 0 then
      Continue;
    C := TakeColumn(Right.Columns[I], P.R);
    if TableFindColumn(Left, C.Name) >= 0 then
      C.Name := C.Name + RightSuffix;
    AppendColumn(Result, C);
  end;
  if Indicator then
  begin
    C := NewColumn('_merge', tckCategory, P.Count);
    SetLength(C.Categories, 3);
    C.Categories[0] := 'left_only';
    C.Categories[1] := 'right_only';
    C.Categories[2] := 'both';
    for I := 0 to P.Count - 1 do
      if P.R[I] < 0 then
        C.Ints[I] := 0
      else if P.L[I] < 0 then
        C.Ints[I] := 1
      else
        C.Ints[I] := 2;
    AppendColumn(Result, C);
  end;
end;

function TableMerge(const Left, Right: TTable; const Keys: array of string;
  Kind: TJoinKind; Indicator: Boolean): TTable;
begin
  Result := TableMergeOn(Left, Right, Keys, Keys, Kind, '_x', '_y',
    Indicator);
end;

function TableJoin(const Left, Right: TTable;
  const LeftKey, RightKey: string; Kind: TJoinKind): TTable;
var
  LCols: TColumnArray = nil;
  RCols: TColumnArray = nil;
  P: TRowPairs;
  I, LKey, RKey: Integer;
  C: TTableColumn;
begin  { entry point }
  ValidateTable(Left);
  ValidateTable(Right);
  LKey := RequireColumn(Left, LeftKey);
  RKey := RequireColumn(Right, RightKey);
  if Left.Columns[LKey].Kind <> Right.Columns[RKey].Kind then
    raise ETableError.CreateFmt(
      'join key kinds differ: ''%s'' is not comparable to ''%s''',
      [LeftKey, RightKey]);
  SetLength(LCols, 1);
  SetLength(RCols, 1);
  LCols[0] := Left.Columns[LKey];
  RCols[0] := Right.Columns[RKey];
  P := MatchRows(LCols, RCols, Left.RowCount, Right.RowCount, Kind, False);
  Result := TableCreate;
  for I := 0 to High(Left.Columns) do
  begin
    if I = LKey then
      C := JoinedKey(LCols[0], RCols[0], P)
    else
      C := TakeColumn(Left.Columns[I], P.L);
    AppendColumn(Result, C);
  end;
  { Right columns except the key; duplicate names gain _right }
  for I := 0 to High(Right.Columns) do
  begin
    if I = RKey then
      Continue;
    C := TakeColumn(Right.Columns[I], P.R);
    if TableFindColumn(Result, C.Name) >= 0 then
      C.Name := C.Name + '_right';
    if TableFindColumn(Result, C.Name) >= 0 then
      raise ETableError.CreateFmt(
        'join output column name ''%s'' is ambiguous', [C.Name]);
    AppendColumn(Result, C);
  end;
end;

function TableConcat(const Tables: array of TTable): TTable;
var
  All: TTable;
  Parts: TColumnArray = nil;
  Present: TTableMask = nil;
  Sizes: TTableRowIndex = nil;
  I, K, Idx, N: Integer;
  C: TTableColumn;
begin
  { All collects the column names }
  All := TableCreate;
  N := 0;
  SetLength(Sizes, Length(Tables));
  for I := 0 to High(Tables) do
  begin
    ValidateTable(Tables[I]);
    Sizes[I] := Tables[I].RowCount;
    Inc(N, Sizes[I]);
    for K := 0 to High(Tables[I].Columns) do
      if TableFindColumn(All, Tables[I].Columns[K].Name) < 0 then
        AppendColumn(All, NewColumn(Tables[I].Columns[K].Name, tckFloat, 0));
  end;
  Result := TableCreate;
  SetLength(Parts, Length(Tables));
  SetLength(Present, Length(Tables));
  for K := 0 to High(All.Columns) do
  begin
    for I := 0 to High(Tables) do
    begin
      Idx := TableFindColumn(Tables[I], All.Columns[K].Name);
      Present[I] := Idx >= 0;
      if Present[I] then
        Parts[I] := Tables[I].Columns[Idx];
    end;
    C := StackColumns(Parts, Present, Sizes, All.Columns[K].Name);
    AppendColumn(Result, C);
  end;
  Result.RowCount := N;
end;

function TableColumnDifference(const A, B: TTable): TTableStringData;
var
  C: TTableColumn;

  procedure AddMissing(const X, Y: TTable);
  var
    I: Integer;
  begin
    for I := 0 to High(X.Columns) do
      if TableFindColumn(Y, X.Columns[I].Name) < 0 then
      begin
        SetLength(C.Text, Length(C.Text) + 1);
        C.Text[High(C.Text)] := X.Columns[I].Name;
      end;
  end;

begin
  C := NewColumn('', tckString, 0);
  AddMissing(A, B);
  AddMissing(B, A);
  Result := SortedTexts(C);
end;

{ ---- Reductions ---- }

function NumbersOf(const T: TTable; const ColName: string): TTableColumnData;
var
  Idx: Integer;
begin
  ValidateTable(T);
  Idx := RequireColumn(T, ColName);
  RequireNumeric(T.Columns[Idx]);
  Result := PresentNumbers(T.Columns[Idx]);
end;

function TableColumnCountNonNaN(const T: TTable;
  const ColName: string): Integer;
begin
  Result := Length(NumbersOf(T, ColName));
end;

function TableColumnCountPresent(const T: TTable;
  const ColName: string): Integer;
begin
  Result := MaskCount(TableNotNull(T, ColName));
end;

function TableColumnSum(const T: TTable; const ColName: string): Double;
begin
  Result := SumOf(NumbersOf(T, ColName));
end;

{ A reduction that is undefined without values }
function RequiredAgg(const T: TTable; const ColName: string; Agg: TGroupAgg;
  const What: string): Double;  { entry point }
var
  V: TTableColumnData;
begin
  V := NumbersOf(T, ColName);
  if Length(V) = 0 then
    raise ETableError.CreateFmt(
      '%s of column ''%s'' is undefined (no non-NaN values)',
      [What, ColName]);
  Result := TableAggregate(V, Agg);
end;

function TableColumnMean(const T: TTable; const ColName: string): Double;
begin
  Result := RequiredAgg(T, ColName, gaMean, 'mean');
end;

function TableColumnMin(const T: TTable; const ColName: string): Double;
begin
  Result := RequiredAgg(T, ColName, gaMin, 'min');
end;

{ The first row with the lowest value, or the highest when Highest }
function RowOfExtreme(const T: TTable; const ColName: string;
  Highest: Boolean): Integer;
var
  X: TTableColumnData;
  R: Integer;
begin
  X := TableColumnValues(T, ColName);
  Result := -1;
  for R := 0 to High(X) do
    if not TableIsNaN(X[R]) and ((Result < 0) or
      Highest and (X[R] > X[Result]) or
      not Highest and (X[R] < X[Result])) then
      Result := R;
end;

function TableRowOfMax(const T: TTable; const ColName: string): Integer;
begin
  Result := RowOfExtreme(T, ColName, True);
end;

function TableRowOfMin(const T: TTable; const ColName: string): Integer;
begin
  Result := RowOfExtreme(T, ColName, False);
end;

function TableColumnMax(const T: TTable; const ColName: string): Double;
begin
  Result := RequiredAgg(T, ColName, gaMax, 'max');
end;

function TableColumnMedian(const T: TTable; const ColName: string): Double;
begin
  Result := TableAggregate(NumbersOf(T, ColName), gaMedian);
end;

function TableColumnQuantile(const T: TTable; const ColName: string;
  Q: Double): Double;
begin
  CheckQuantile(Q);
  Result := TableAggregate(NumbersOf(T, ColName), gaQuantile, Q);
end;

function TableColumnStd(const T: TTable; const ColName: string): Double;
begin
  Result := TableAggregate(NumbersOf(T, ColName), gaStd);
end;

function TableColumnVar(const T: TTable; const ColName: string): Double;
begin
  Result := TableAggregate(NumbersOf(T, ColName), gaVar);
end;

function TableColumnSkew(const T: TTable; const ColName: string): Double;
begin
  Result := TableAggregate(NumbersOf(T, ColName), gaSkew);
end;

function TableColumnKurtosis(const T: TTable; const ColName: string): Double;
begin
  Result := TableAggregate(NumbersOf(T, ColName), gaKurtosis);
end;

function TableColumnNUnique(const T: TTable; const ColName: string): Integer;
var
  Codes: TTableRowIndex;
begin
  Result := CodeColumn(TableColumnOf(T, ColName), Codes);
end;

{ ---- Summaries ---- }

function TableUnique(const T: TTable; const ColName: string): TTable;
var
  One: TTable;
begin
  One := TableSelectColumns(T, [ColName]);
  Result := TableDropDuplicates(One, []);
end;

function TableValueCounts(const T: TTable; const ColName: string;
  Normalize, DropMissing, Sort: Boolean): TTable;
var
  Cols: TColumnArray = nil;
  Codes, FirstRow: TTableRowIndex;
  Counts: TTableColumn;
  Total: Int64;
  R: Integer;
begin
  SetLength(Cols, 1);
  Cols[0] := TableColumnOf(T, ColName);
  MakeGroups(Cols, T.RowCount, False, DropMissing, Codes, FirstRow);
  Counts := NewColumn('count', tckInt, Length(FirstRow));
  Total := 0;
  for R := 0 to High(Codes) do
    if Codes[R] >= 0 then
    begin
      Inc(Counts.Ints[Codes[R]]);
      Inc(Total);
    end;
  if Normalize then
  begin
    IntToFloat(Counts);
    for R := 0 to High(Counts.Data) do
      Counts.Data[R] := Counts.Data[R] / Total;
    Counts.Name := 'proportion';
  end;
  Result := TableCreate;
  AppendColumn(Result, TakeColumn(Cols[0], FirstRow));
  AppendColumn(Result, Counts);
  if Sort then
    Result := TableSortBy(Result, Counts.Name, False);
end;

{ A table with the column 'statistic' }
function StatisticTable(const Names: array of string): TTable;
var
  C: TTableColumn;
  K: Integer;
begin
  C := NewColumn('statistic', tckString, Length(Names));
  for K := 0 to High(Names) do
    C.Text[K] := Names[K];
  Result := TableCreate;
  AppendColumn(Result, C);
end;

function TableDescribe(const T: TTable): TTable;
var
  C: TTableColumn;
  V: TTableColumnData;
  I, K: Integer;
begin
  ValidateTable(T);
  Result := StatisticTable(['count', 'mean', 'std', 'min', '25%', '50%',
    '75%', 'max']);
  for I := 0 to High(T.Columns) do
    if T.Columns[I].Kind in cTableNumericKinds then
    begin
      V := PresentNumbers(T.Columns[I]);
      C := NewColumn(T.Columns[I].Name, tckFloat, 8);
      C.Data[0] := Length(V);
      C.Data[1] := TableAggregate(V, gaMean);
      C.Data[2] := TableAggregate(V, gaStd);
      SortDoubles(V);
      for K := 0 to 4 do
        C.Data[3 + K] := QuantileOfSorted(V, K / 4.0);
      AppendColumn(Result, C);
    end;
end;

function TableDescribeText(const T: TTable): TTable;
var
  C: TTableColumn;
  V: TTable;
  I: Integer;
begin
  ValidateTable(T);
  Result := StatisticTable(['count', 'unique', 'top', 'freq']);
  for I := 0 to High(T.Columns) do
    if T.Columns[I].Kind in [tckString, tckCategory] then
    begin
      V := TableValueCounts(T, T.Columns[I].Name);
      C := NewColumn(T.Columns[I].Name, tckString, 4);
      C.Text[0] := IntToStr(TableColumnCountPresent(T, T.Columns[I].Name));
      C.Text[1] := IntToStr(V.RowCount);
      if V.RowCount > 0 then
      begin
        C.Text[2] := TextAt(V.Columns[0], 0);
        C.Text[3] := TextAt(V.Columns[1], 0);
      end
      else
      begin
        MarkMissing(C, 2);
        MarkMissing(C, 3);
      end;
      AppendColumn(Result, C);
    end;
end;

function TableQuantiles(const T: TTable; const Qs: array of Double): TTable;
var
  C: TTableColumn;
  V: TTableColumnData;
  I, K: Integer;
begin
  ValidateTable(T);
  Result := TableCreate;
  C := NewColumn('quantile', tckFloat, Length(Qs));
  for K := 0 to High(Qs) do
  begin
    CheckQuantile(Qs[K]);
    C.Data[K] := Qs[K];
  end;
  AppendColumn(Result, C);
  for I := 0 to High(T.Columns) do
    if T.Columns[I].Kind in cTableNumericKinds then
    begin
      V := PresentNumbers(T.Columns[I]);
      SortDoubles(V);
      C := NewColumn(T.Columns[I].Name, tckFloat, Length(Qs));
      for K := 0 to High(Qs) do
        C.Data[K] := QuantileOfSorted(V, Qs[K]);
      AppendColumn(Result, C);
    end;
end;

{ The sample covariance, or the correlation when Scaled }
function Correlation(const A, B: TTableColumn; Scaled: Boolean): Double;
var
  X: TTableColumnData = nil;
  Y: TTableColumnData = nil;
  P: TTableColumnData = nil;
  R, N: Integer;
  MX, MY, SX, SY: Double;
begin
  SetLength(X, CountOf(A));
  SetLength(Y, CountOf(A));
  N := 0;
  for R := 0 to CountOf(A) - 1 do
    if not (CellMissing(A, R) or CellMissing(B, R)) then
    begin
      X[N] := NumberAt(A, R);
      Y[N] := NumberAt(B, R);
      Inc(N);
    end;
  SetLength(X, N);
  SetLength(Y, N);
  if (N < 2) or AnyInf(X) or AnyInf(Y) then
    Exit(TableNaN);
  MX := SumOf(X) / N;
  MY := SumOf(Y) / N;
  SetLength(P, N);
  for R := 0 to N - 1 do
    P[R] := (X[R] - MX) * (Y[R] - MY);
  if not Scaled then
    Exit(SumOf(P) / (N - 1));
  SX := CentralSum(X, MX, 2);
  SY := CentralSum(Y, MY, 2);
  if (SX = 0.0) or (SY = 0.0) then
    Exit(TableNaN);
  Result := SumOf(P) / Sqrt(SX) / Sqrt(SY);
  Result := Max(-1.0, Min(1.0, Result));
end;

function PairTable(const T: TTable; Scaled: Boolean): TTable;
var
  Names: TTableStringData;
  Cols: TColumnArray;
  C: TTableColumn;
  I, K: Integer;
begin
  ValidateTable(T);
  Names := TableColumnsOfKind(T, cTableNumericKinds);
  Cols := nil;
  if Length(Names) > 0 then
    Cols := PickColumns(T, RequireColumns(T, Names));
  Result := TableCreate;
  C := NewColumn('column', tckString, 0);
  C.Text := Names;
  AppendColumn(Result, C);
  for I := 0 to High(Cols) do
  begin
    C := NewColumn(Names[I], tckFloat, Length(Cols));
    for K := 0 to High(Cols) do
      C.Data[K] := Correlation(Cols[K], Cols[I], Scaled);
    AppendColumn(Result, C);
  end;
end;

function TableCorr(const T: TTable): TTable;
begin
  Result := PairTable(T, True);
end;

function TableCov(const T: TTable): TTable;
begin
  Result := PairTable(T, False);
end;

{ ---- Group-by aggregation ---- }

function AggName(Agg: TGroupAgg): string;
const
  cNames: array[TGroupAgg] of string = ('sum', 'mean', 'min', 'max',
    'count', 'size', 'nunique', 'first', 'last', 'median', 'std', 'var',
    'skew', 'kurtosis', 'quantile', 'custom');
begin
  Result := cNames[Agg];
end;

{ gaCount, gaSize and gaNUnique, any kind }
function CountGroups(const C: TTableColumn; const Groups: TTableRowGroups;
  const Spec: TTableAgg): TTableColumn;
var
  G, I, R: Integer;
  Codes, Stamp: TTableRowIndex;
begin
  Result := NewColumn(Spec.NewName, tckInt, Length(Groups));
  Stamp := nil;                 { the last group a value was seen in }
  Codes := nil;
  if Spec.Agg = gaNUnique then
    SetLength(Stamp, CodeColumn(C, Codes));
  for G := 0 to High(Groups) do
    for I := 0 to High(Groups[G]) do
    begin
      R := Groups[G][I];
      if (Spec.Agg <> gaSize) and CellMissing(C, R) then
        Continue;
      if Spec.Agg = gaNUnique then
      begin
        if Stamp[Codes[R]] = G + 1 then
          Continue;
        Stamp[Codes[R]] := G + 1;
      end;
      Inc(Result.Ints[G]);
    end;
end;

{ gaFirst, gaLast, gaMin and gaMax: a row of the group, any kind }
function PickGroups(const C: TTableColumn; const Groups: TTableRowGroups;
  const Spec: TTableAgg): TTableColumn;
var
  G, I, R: Integer;
  Pick: TTableRowIndex = nil;
begin
  SetLength(Pick, Length(Groups));
  for G := 0 to High(Groups) do
  begin
    Pick[G] := -1;
    for I := 0 to High(Groups[G]) do
    begin
      R := Groups[G][I];
      if CellMissing(C, R) then
        Continue;
      if (Pick[G] < 0) or (Spec.Agg = gaLast) or
        (Spec.Agg = gaMin) and (CompareCells(C, R, Pick[G]) < 0) or
        (Spec.Agg = gaMax) and (CompareCells(C, R, Pick[G]) > 0) then
        Pick[G] := R;
    end;
  end;
  Result := TakeColumn(C, Pick);
  Result.Name := Spec.NewName;
end;

{ One value of C for each group of rows }
function AggregateColumn(const C: TTableColumn;
  const Groups: TTableRowGroups; const Spec: TTableAgg): TTableColumn;
  { entry point }
var
  G, I, N: Integer;
  V: TTableColumnData;
begin
  case Spec.Agg of
    gaSize, gaCount, gaNUnique: Exit(CountGroups(C, Groups, Spec));
    gaFirst, gaLast, gaMin, gaMax: Exit(PickGroups(C, Groups, Spec));
  end;
  if (Spec.Agg = gaSum) and (C.Kind in [tckInt, tckBool, tckDuration]) then
  begin
    Result := NewColumn(Spec.NewName, tckInt, Length(Groups));
    if C.Kind = tckDuration then
      Result.Kind := tckDuration;
    for G := 0 to High(Groups) do
      for I := 0 to High(Groups[G]) do
        if not CellMissing(C, Groups[G][I]) then
          Result.Ints[G] := Result.Ints[G] + C.Ints[Groups[G][I]];
    Exit;
  end;
  RequireNumeric(C);
  if (Spec.Agg = gaCustom) and not Assigned(Spec.Func) then
    raise ETableError.Create('gaCustom needs a function');
  Result := NewColumn(Spec.NewName, tckFloat, Length(Groups));
  for G := 0 to High(Groups) do
  begin
    V := nil;
    SetLength(V, Length(Groups[G]));
    N := 0;
    for I := 0 to High(Groups[G]) do
      if not CellMissing(C, Groups[G][I]) then
      begin
        V[N] := NumberAt(C, Groups[G][I]);
        Inc(N);
      end;
    SetLength(V, N);
    if Spec.Agg = gaCustom then
      Result.Data[G] := Spec.Func(V)
    else
      Result.Data[G] := TableAggregate(V, Spec.Agg, Spec.Q);
  end;
end;

function TableGroupAggList(const T: TTable; const Keys: array of string;
  const Specs: TTableAggs; SortKeys, DropMissing: Boolean): TTable;
var
  Cols: TColumnArray;
  Codes, FirstRow: TTableRowIndex;
  Groups: TTableRowGroups;
  I: Integer;
  C: TTableColumn;
begin
  ValidateTable(T);
  RequireKeys(Keys);
  Cols := PickColumns(T, RequireColumns(T, Keys));
  MakeGroups(Cols, T.RowCount, SortKeys, DropMissing, Codes, FirstRow);
  Groups := RowsOfGroups(Codes, Length(FirstRow));
  Result := TableCreate;
  for I := 0 to High(Cols) do
  begin
    C := TakeColumn(Cols[I], FirstRow);
    AppendColumn(Result, C);
  end;
  for I := 0 to High(Specs) do
  begin
    C := AggregateColumn(T.Columns[RequireColumn(T, Specs[I].Column)],
      Groups, Specs[I]);
    AppendColumn(Result, C);
  end;
end;

procedure AddSpec(var Specs: TTableAggs; const Column: string;
  Agg: TGroupAgg; const NewName: string; Q: Double; Func: TTableAggFunc);
var
  N: Integer;
begin
  N := Length(Specs);
  SetLength(Specs, N + 1);
  Specs[N].Column := Column;
  Specs[N].Agg := Agg;
  Specs[N].NewName := NewName;
  if NewName = '' then
    Specs[N].NewName := Column + '_' + AggName(Agg);
  Specs[N].Q := Q;
  Specs[N].Func := Func;
end;

procedure TableAggAdd(var Specs: TTableAggs; const Column: string;
  Agg: TGroupAgg; const NewName: string);
begin
  AddSpec(Specs, Column, Agg, NewName, 0.5, nil);
end;

procedure TableAggAddQuantile(var Specs: TTableAggs; const Column: string;
  Q: Double; const NewName: string);
begin
  CheckQuantile(Q);
  AddSpec(Specs, Column, gaQuantile, NewName, Q, nil);
end;

procedure TableAggAddCustom(var Specs: TTableAggs; const Column: string;
  Func: TTableAggFunc; const NewName: string);
begin
  AddSpec(Specs, Column, gaCustom, NewName, 0.5, Func);
end;

function TableGroupAgg(const T: TTable; const Keys: array of string;
  const Columns: array of string; const Aggs: array of TGroupAgg): TTable;
var
  Specs: TTableAggs = nil;
  I, K: Integer;
begin
  for I := 0 to High(Columns) do
    for K := 0 to High(Aggs) do
      TableAggAdd(Specs, Columns[I], Aggs[K]);
  Result := TableGroupAggList(T, Keys, Specs);
end;

function TableGroupBy(const T: TTable; const KeyColumn, ValueColumn: string;
  Agg: TGroupAgg): TTable;
var
  Specs: TTableAggs = nil;
begin
  TableAggAdd(Specs, ValueColumn, Agg);
  Result := TableGroupAggList(T, [KeyColumn], Specs, False);
end;

function TableGroupSize(const T: TTable; const Keys: array of string;
  DropMissing: Boolean): TTable;
var
  Specs: TTableAggs = nil;
begin
  RequireKeys(Keys);
  TableAggAdd(Specs, Keys[0], gaSize, 'size');
  Result := TableGroupAggList(T, Keys, Specs, True, DropMissing);
end;

procedure TableGroupTransform(var T: TTable; const NewName: string;
  const Keys: array of string; const ColName: string; Agg: TGroupAgg);
var
  Codes, FirstRow: TTableRowIndex;
  Specs: TTableAggs = nil;
  G, C: TTableColumn;
begin
  ValidateTable(T);
  RequireKeys(Keys);
  MakeGroups(PickColumns(T, RequireColumns(T, Keys)), T.RowCount, False,
    True, Codes, FirstRow);
  TableAggAdd(Specs, ColName, Agg, NewName);
  G := AggregateColumn(T.Columns[RequireColumn(T, ColName)],
    RowsOfGroups(Codes, Length(FirstRow)), Specs[0]);
  C := TakeColumn(G, Codes);
  C.Name := NewName;
  TablePutColumn(T, C);
end;

function TableGroupRows(const T: TTable; const Keys: array of string;
  DropMissing: Boolean): TTableRowGroups;
var
  Codes, FirstRow: TTableRowIndex;
begin
  ValidateTable(T);
  RequireKeys(Keys);
  MakeGroups(PickColumns(T, RequireColumns(T, Keys)), T.RowCount, True,
    DropMissing, Codes, FirstRow);
  Result := RowsOfGroups(Codes, Length(FirstRow));
end;

{ ---- Reshape ---- }

function TableMelt(const T: TTable; const IdVars, ValueVars: array of string;
  const VarName, ValueName: string): TTable;
var
  Values, Wanted, Rows: TTableRowIndex;
  Parts: TColumnArray;
  Present: TTableMask = nil;
  Sizes: TTableRowIndex = nil;
  C: TTableColumn;
  I, K, R: Integer;
  IsId: Boolean;
begin
  ValidateTable(T);
  Values := nil;
  if Length(ValueVars) > 0 then
    Wanted := RequireColumns(T, ValueVars)
  else
    Wanted := AllRows(Length(T.Columns));
  for I := 0 to High(Wanted) do
  begin
    IsId := False;
    for K := 0 to High(IdVars) do
      IsId := IsId or (IdVars[K] = T.Columns[Wanted[I]].Name);
    if IsId then
      Continue;
    SetLength(Values, Length(Values) + 1);
    Values[High(Values)] := Wanted[I];
  end;
  Rows := nil;
  SetLength(Rows, T.RowCount * Length(Values));
  for R := 0 to High(Rows) do
    Rows[R] := R mod T.RowCount;
  Result := TableCreate;
  for I := 0 to High(IdVars) do
  begin
    C := TakeColumn(T.Columns[RequireColumn(T, IdVars[I])], Rows);
    AppendColumn(Result, C);
  end;
  C := NewColumn(VarName, tckString, Length(Rows));
  for R := 0 to High(Rows) do
    C.Text[R] := T.Columns[Values[R div T.RowCount]].Name;
  AppendColumn(Result, C);
  Parts := PickColumns(T, Values);
  SetLength(Present, Length(Values));
  SetLength(Sizes, Length(Values));
  for I := 0 to High(Values) do
  begin
    Present[I] := True;
    Sizes[I] := T.RowCount;
  end;
  C := StackColumns(Parts, Present, Sizes, ValueName);
  AppendColumn(Result, C);
end;

{ The rows of T spread over columns. FillZero: ValueCol is tckInt, and a
  cell without a row is 0. }
function Spread(const Source: TTable; const IndexCols: array of string;
  const ColumnCol, ValueCol: string; FillZero: Boolean): TTable;
var
  IdxCols: TColumnArray;
  ColCols: TColumnArray = nil;
  RowCodes, RowFirst, ColCodes, ColFirst: TTableRowIndex;
  Cells: TTableRowGroups = nil;
  T: TTable;
  Value, C: TTableColumn;
  I, K, R: Integer;
  Gaps: Boolean;
begin  { entry point }
  ValidateTable(Source);
  RequireKeys(IndexCols);
  T := TableDropMissing(Source, IndexCols);
  T := TableDropMissing(T, [ColumnCol]);
  IdxCols := PickColumns(T, RequireColumns(T, IndexCols));
  SetLength(ColCols, 1);
  ColCols[0] := T.Columns[RequireColumn(T, ColumnCol)];
  Value := T.Columns[RequireColumn(T, ValueCol)];
  MakeGroups(IdxCols, T.RowCount, True, True, RowCodes, RowFirst);
  MakeGroups(ColCols, T.RowCount, True, True, ColCodes, ColFirst);
  SetLength(Cells, Length(ColFirst));
  for K := 0 to High(Cells) do
  begin
    SetLength(Cells[K], Length(RowFirst));
    for I := 0 to High(RowFirst) do
      Cells[K][I] := -1;
  end;
  for R := 0 to T.RowCount - 1 do
    if (RowCodes[R] >= 0) and (ColCodes[R] >= 0) then
    begin
      if Cells[ColCodes[R]][RowCodes[R]] >= 0 then
        raise ETableError.Create(
          'Index contains duplicate entries, cannot reshape');
      Cells[ColCodes[R]][RowCodes[R]] := R;
    end;
  Gaps := False;
  for K := 0 to High(Cells) do
    for I := 0 to High(RowFirst) do
      Gaps := Gaps or (Cells[K][I] < 0);
  Result := TableCreate;
  for I := 0 to High(IdxCols) do
  begin
    C := TakeColumn(IdxCols[I], RowFirst);
    AppendColumn(Result, C);
  end;
  for K := 0 to High(Cells) do
  begin
    if FillZero then
    begin
      C := NewColumn('', tckInt, Length(RowFirst));
      for I := 0 to High(RowFirst) do
        if Cells[K][I] >= 0 then
          C.Ints[I] := Value.Ints[Cells[K][I]];
    end
    else
    begin
      C := TakeColumn(Value, Cells[K]);
      if Gaps and (C.Kind = tckInt) then
        IntToFloat(C);   { every column, as pandas does }
    end;
    C.Name := TextAt(ColCols[0], ColFirst[K]);
    AppendColumn(Result, C);
  end;
end;

function TablePivot(const T: TTable; const IndexCols: array of string;
  const ColumnCol, ValueCol: string): TTable;
begin
  Result := Spread(T, IndexCols, ColumnCol, ValueCol, False);
end;

function TablePivotTable(const T: TTable; const IndexCols: array of string;
  const ColumnCol, ValueCol: string; Agg: TGroupAgg): TTable;
var
  Keys: TTableStringData = nil;
  G, D: TTable;
  I: Integer;
  Name: string;
begin
  RequireKeys(IndexCols);
  SetLength(Keys, Length(IndexCols) + 1);
  for I := 0 to High(IndexCols) do
    Keys[I] := IndexCols[I];
  Keys[High(Keys)] := ColumnCol;
  Name := ValueCol + '_' + AggName(Agg);
  G := TableGroupAgg(T, Keys, [ValueCol], [Agg]);
  D := TableDropMissing(G, [Name]);        { as pivot_table does }
  Result := Spread(D, IndexCols, ColumnCol, Name, False);
end;

function TableCrossTab(const T: TTable; const RowCol,
  ColumnCol: string): TTable;
var
  G: TTable;
begin
  G := TableGroupSize(T, [RowCol, ColumnCol]);
  Result := Spread(G, [RowCol], ColumnCol, 'size', True);
end;

{ Name = Stub + digits: gives the number }
function StubSuffix(const Name, Stub: string; out Suffix: Int64): Boolean;
var
  P: Integer;
begin
  Suffix := 0;
  if (Copy(Name, 1, Length(Stub)) <> Stub) or
    (Length(Name) = Length(Stub)) then
    Exit(False);
  for P := Length(Stub) + 1 to Length(Name) do
    if not (Name[P] in ['0'..'9']) then
      Exit(False);
  Result := TryStrToInt64(Copy(Name, Length(Stub) + 1, MaxInt), Suffix);
end;

{ Inserts V into the ascending list A unless it is there }
procedure InsertSorted(var A: TTableIntData; V: Int64);
var
  K: Integer;
begin
  for K := 0 to High(A) do
    if A[K] = V then
      Exit;
  SetLength(A, Length(A) + 1);
  K := High(A);
  while (K > 0) and (A[K - 1] > V) do
  begin
    A[K] := A[K - 1];
    Dec(K);
  end;
  A[K] := V;
end;

function TableWideToLong(const T: TTable; const Stubs, IdCols:
  array of string; const JName: string): TTable;
var
  Suffixes: TTableIntData = nil;
  Placed: TTableMask = nil;        { id columns and stub columns }
  Rows: TTableRowIndex = nil;
  Parts: TColumnArray = nil;
  Present: TTableMask = nil;
  Sizes: TTableRowIndex = nil;
  C: TTableColumn;
  I, K, S, R, N: Integer;
  V: Int64;
begin
  ValidateTable(T);
  RequireKeys(IdCols);
  if MaskAny(TableDuplicated(T, IdCols)) then
    raise ETableError.Create(
      'the id variables need to uniquely identify each row');
  SetLength(Placed, Length(T.Columns));
  for I := 0 to High(T.Columns) do
    for S := 0 to High(Stubs) do
      if StubSuffix(T.Columns[I].Name, Stubs[S], V) then
      begin
        Placed[I] := True;
        InsertSorted(Suffixes, V);
      end;
  N := Length(Suffixes);
  SetLength(Rows, T.RowCount * N);
  for R := 0 to High(Rows) do
    Rows[R] := R div N;
  Result := TableCreate;
  for I := 0 to High(IdCols) do
  begin
    K := RequireColumn(T, IdCols[I]);
    Placed[K] := True;
    C := TakeColumn(T.Columns[K], Rows);
    AppendColumn(Result, C);
  end;
  C := NewColumn(JName, tckInt, Length(Rows));
  for R := 0 to High(Rows) do
    C.Ints[R] := Suffixes[R mod N];
  AppendColumn(Result, C);
  for I := 0 to High(T.Columns) do
    if not Placed[I] then
    begin
      C := TakeColumn(T.Columns[I], Rows);
      AppendColumn(Result, C);
    end;
  { each stub: its columns under one another, then taken row by row }
  SetLength(Parts, N);
  SetLength(Present, N);
  SetLength(Sizes, N);
  for R := 0 to High(Rows) do
    Rows[R] := (R mod N) * T.RowCount + R div N;
  for S := 0 to High(Stubs) do
  begin
    for K := 0 to N - 1 do
    begin
      Present[K] := False;
      Sizes[K] := T.RowCount;
      for I := 0 to High(T.Columns) do
        if StubSuffix(T.Columns[I].Name, Stubs[S], V) and
          (V = Suffixes[K]) then
        begin
          Present[K] := True;
          Parts[K] := T.Columns[I];
        end;
    end;
    C := StackColumns(Parts, Present, Sizes, Stubs[S]);
    C := TakeColumn(C, Rows);
    AppendColumn(Result, C);
  end;
end;

function TableGetDummies(const T: TTable; const ColName: string;
  DropFirst: Boolean): TTable;
var
  Cols: TColumnArray = nil;
  Codes, FirstRow: TTableRowIndex;
  C: TTableColumn;
  G, R: Integer;
begin
  SetLength(Cols, 1);
  Cols[0] := TableColumnOf(T, ColName);
  MakeGroups(Cols, T.RowCount, True, True, Codes, FirstRow);
  Result := T;
  TableDropColumn(Result, ColName);
  for G := Ord(DropFirst) to High(FirstRow) do
  begin
    C := NewColumn(ColName + '_' + TextAt(Cols[0], FirstRow[G]), tckBool,
      T.RowCount);
    for R := 0 to T.RowCount - 1 do
      C.Ints[R] := Ord(Codes[R] = G);
    AppendColumn(Result, C);
  end;
  Result.RowCount := T.RowCount;
end;

procedure TableCut(var T: TTable; const NewName, ColName: string;
  const Edges: array of Double; const Labels: array of string;
  IncludeLowest: Boolean);
var
  C, N: TTableColumn;
  I, K, R: Integer;
  V: Double;
begin
  C := TableColumnOf(T, ColName);
  RequireNumeric(C);
  if (Length(Edges) < 2) or (Length(Labels) <> Length(Edges) - 1) then
    raise ETableError.CreateFmt('%d bin edges need %d labels, not %d',
      [Length(Edges), Length(Edges) - 1, Length(Labels)]);
  for I := 1 to High(Edges) do
    if Edges[I] <= Edges[I - 1] then
      raise ETableError.Create('bin edges must be unique and increasing');
  N := NewColumn(NewName, tckCategory, T.RowCount);
  N.Ordered := True;
  SetLength(N.Categories, Length(Labels));
  for I := 0 to High(Labels) do
  begin
    for K := 0 to I - 1 do
      if Labels[K] = Labels[I] then
        raise ETableError.CreateFmt('label ''%s'' is given twice',
          [Labels[I]]);
    N.Categories[I] := Labels[I];
  end;
  for R := 0 to T.RowCount - 1 do
  begin
    N.Ints[R] := cTableMissing;
    if CellMissing(C, R) then
      Continue;
    V := NumberAt(C, R);
    if IncludeLowest and (V = Edges[0]) then
      N.Ints[R] := 0;
    for I := 0 to High(Labels) do
      if (V > Edges[I]) and (V <= Edges[I + 1]) then
        N.Ints[R] := I;
  end;
  TablePutColumn(T, N);
end;

procedure TableQCut(var T: TTable; const NewName, ColName: string;
  const Labels: array of string);
var
  V: TTableColumnData;
  Edges: TTableColumnData = nil;
  I: Integer;
begin
  V := NumbersOf(T, ColName);
  if (Length(Labels) = 0) or (Length(V) = 0) then
    raise ETableError.Create('quantile bins need labels and values');
  SortDoubles(V);
  SetLength(Edges, Length(Labels) + 1);
  for I := 0 to High(Edges) do
    Edges[I] := QuantileOfSorted(V, Min(1.0, I * (1.0 / Length(Labels))));
  TableCut(T, NewName, ColName, Edges, Labels, True);
end;

end.
