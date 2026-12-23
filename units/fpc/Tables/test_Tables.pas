program test_Tables;

{ Console test runner for Tables, TablesText and TablesTime.
  The first part has goldens from a real Python 3 reference run on
  2026-12-06 (pure Python implementation of the stated pandas-shaped
  semantics). The second part runs the cases of tables_goldens.inc,
  recorded from pandas by src/tables_goldens.py, and the third part
  checks what pandas has no equal for.
  Build: fpc -Fu../* test_Tables.pas
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, NDArray, Json, Tables, TablesText, TablesTime;

{$I tables_goldens.inc}

var
  PassCount, FailCount: Integer;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

procedure CheckNear(Expected, Actual: Double; const What: string);
var
  Diff: Double;
begin
  if TableIsNaN(Expected) or TableIsNaN(Actual) then
  begin
    Check(False, What + ' (unexpected NaN)');
    Exit;
  end;
  Diff := Expected - Actual;
  if Diff < 0 then
    Diff := -Diff;
  Check(Diff <= 1.0e-12, Format('%s (expected %.17g, got %.17g)',
    [What, Expected, Actual]));
end;

procedure CheckCol(const Expected: array of Double; const T: TTable;
  const ColName: string; const What: string);
var
  Col: TTableColumnData;
  I: Integer;
  Ok: Boolean;
begin
  Col := TableColumnValues(T, ColName);
  Ok := Length(Col) = Length(Expected);
  if Ok then
    for I := 0 to High(Expected) do
    begin
      if TableIsNaN(Expected[I]) then
      begin
        if not TableIsNaN(Col[I]) then
          Ok := False;
      end
      else if TableIsNaN(Col[I]) then
        Ok := False
      else if Abs(Expected[I] - Col[I]) > 1.0e-12 then
        Ok := False;
    end;
  Check(Ok, What);
end;

procedure CheckStrCol(const Expected: array of string; const T: TTable;
  const ColName: string; const What: string);
var
  Col: TTableStringData;
  I: Integer;
  Ok: Boolean;
begin
  Col := TableColumnStrings(T, ColName);
  Ok := Length(Col) = Length(Expected);
  if Ok then
    for I := 0 to High(Expected) do
      if Col[I] <> Expected[I] then
        Ok := False;
  Check(Ok, What);
end;

var
  T, R, G, L, J: TTable;
  City, Sales, Qty: TTableColumnData;
  SArr: TTableStringData;
  Mask: array of Boolean;
  Raised: Boolean;
  A: TNDArray;

{ ---- Goldens from pandas ---- }

type
  TDoubles = array of Double;
  TBooleans = array of Boolean;

const
  cKeepNames: array[TTableKeep] of string = ('first', 'last', 'none');
  cJoinNames: array[TJoinKind] of string =
    ('inner', 'left', 'right', 'outer');
  cCompareNames: array[TTableCompare] of string =
    ('eq', 'ne', 'lt', 'le', 'gt', 'ge');
  cOpNames: array[TTableOp] of string = ('add', 'sub', 'mul', 'div');
  cAggNames: array[gaSum..gaKurtosis] of string = ('sum', 'mean', 'min',
    'max', 'count', 'size', 'nunique', 'first', 'last', 'median', 'std',
    'var', 'skew', 'kurtosis');
  cSpread = 'iqr';

var
  Fixtures: array of TTable;

function Spread(const Values: TTableColumnData): Double;
begin
  Result := TableAggregate(Values, gaQuantile, 0.75) -
    TableAggregate(Values, gaQuantile, 0.25);
end;

function NameIndex(const Name: string;
  const Names: array of string): Integer;
begin
  for Result := 0 to High(Names) do
    if Names[Result] = Name then
      Exit;
  raise Exception.Create('unknown name in a golden case: ' + Name);
end;

function KindOf(const Name: string): TTableColumnKind;
begin
  for Result := Low(TTableColumnKind) to High(TTableColumnKind) do
    if TableKindName(Result) = Name then
      Exit;
  raise Exception.Create('unknown kind in a golden case: ' + Name);
end;

function FixtureTable(const Text: string): TTable;
var
  Options: TTableCsvOptions;
  Header: string;
  C: Char;
begin
  Options := TableCsvOptions;
  Header := ',' + Copy(Text, 1, Pos(#10, Text) - 1) + ',';
  for C := 'd' to 'e' do
    if Pos(',' + C + ',', Header) > 0 then
    begin
      SetLength(Options.ParseDates, Length(Options.ParseDates) + 1);
      Options.ParseDates[High(Options.ParseDates)] := C;
    end;
  Result := TableFromCsv(Text, Options);
end;

{ A one-column table 'r' }
function MaskTable(const Mask: TTableMask): TTable;
begin
  Result := TableCreate;
  TableAddBoolColumn(Result, 'r', Mask);
end;

function NumberTable(Value: Double): TTable;
begin
  Result := TableCreate;
  TableAddColumn(Result, 'r', [Value]);
end;

function TextTable(const Items: TJsonValue): TTable;
var
  Data: TTableStringData;
  I: Integer;
begin
  Data := nil;
  SetLength(Data, Length(Items.Items));
  Result := TableCreate;
  for I := 0 to High(Data) do
    Data[I] := Items.Items[I].StringValue;
  TableAddStringColumn(Result, 'r', Data);
  for I := 0 to High(Data) do
    if Items.Items[I].Kind = jkNull then
      TableSetMissing(Result, I, 'r');
end;

function StringsOf(const V: TJsonValue): TTableStringData;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V.Items));
  for I := 0 to High(Result) do
    Result[I] := V.Items[I].StringValue;
end;

function DoublesOf(const V: TJsonValue): TDoubles;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V.Items));
  for I := 0 to High(Result) do
    Result[I] := V.Items[I].NumberValue;
end;

function BooleansOf(const V: TJsonValue): TBooleans;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V.Items));
  for I := 0 to High(Result) do
    Result[I] := V.Items[I].BoolValue;
end;

function CsvOptionsOf(const V: TJsonValue): TTableCsvOptions;
var
  I: Integer;
  Item: TJsonValue;
begin
  Result := TableCsvOptions;
  for I := 0 to High(V.Values) do
  begin
    Item := V.Values[I];
    case V.Keys[I] of
      'sep': Result.Delimiter := Item.StringValue[1];
      'header': Result.HasHeader := Item.BoolValue;
      'names': Result.Names := StringsOf(Item);
      'skiprows': Result.SkipRows := Item.IntValue;
      'footer': Result.SkipFooter := Item.IntValue;
      'usecols': Result.Columns := StringsOf(Item);
      'na': Result.MissingWords := StringsOf(Item);
      'text': Result.AsText := StringsOf(Item);
      'dates': Result.ParseDates := StringsOf(Item);
      'ragged': ;
    else
      raise Exception.Create('unknown CSV option: ' + V.Keys[I]);
    end;
  end;
end;

function WindowOf(const V, Keys: TJsonValue): TTableWindow;
var
  I: Integer;
  Item: TJsonValue;
begin
  Result := TableWindow(1);
  for I := 0 to High(V.Values) do
  begin
    Item := V.Values[I];
    case V.Keys[I] of
      'size': Result.Size := Item.IntValue;
      'span': Result := TableTimeWindow(Item.StringValue, 'd');
      'expanding': Result := TableExpanding;
      'min': Result.MinPeriods := Item.IntValue;
      'center': Result.Center := Item.BoolValue;
    else
      raise Exception.Create('unknown window option: ' + V.Keys[I]);
    end;
  end;
  Result.Keys := StringsOf(Keys);
end;

function EwmOf(const V, Keys: TJsonValue): TTableEwm;
var
  I: Integer;
  Item: TJsonValue;
begin
  Result := TableEwmAlpha(1.0);
  for I := 0 to High(V.Values) do
  begin
    Item := V.Values[I];
    case V.Keys[I] of
      'alpha': Result := TableEwmAlpha(Item.NumberValue);
      'span': Result := TableEwmSpan(Item.NumberValue);
      'com': Result := TableEwmCom(Item.NumberValue);
      'halflife': Result := TableEwmHalfLife(Item.NumberValue);
      'adjust': Result.Adjust := Item.BoolValue;
      'ignore_na': Result.IgnoreMissing := Item.BoolValue;
      'min_periods': Result.MinPeriods := Item.IntValue;
    else
      raise Exception.Create('unknown weight option: ' + V.Keys[I]);
    end;
  end;
  Result.Keys := StringsOf(Keys);
end;

{ Runs one operation; the operations are defined in the generator. }
function RunCase(const J: TJsonValue): TTable;
var
  T: TTable;

  function Str(N: Integer): string;
  begin
    Result := J.Items[N].StringValue;
  end;

  function Int(N: Integer): Integer;
  begin
    Result := Integer(J.Items[N].IntValue);
  end;

  function Num(N: Integer): Double;
  begin
    Result := J.Items[N].NumberValue;
  end;

  function Bool(N: Integer): Boolean;
  begin
    Result := J.Items[N].BoolValue;
  end;

  function IsText(N: Integer): Boolean;
  begin
    Result := J.Items[N].Kind = jkString;
  end;

  function IsTextList(N: Integer): Boolean;
  begin
    Result := J.Items[N].Items[0].Kind = jkString;
  end;

  function Strs(N: Integer): TTableStringData;
  begin
    Result := StringsOf(J.Items[N]);
  end;

  function Nums(N: Integer): TDoubles;
  begin
    Result := DoublesOf(J.Items[N]);
  end;

  function Keep(N: Integer): TTableKeep;
  begin
    Result := TTableKeep(NameIndex(Str(N), cKeepNames));
  end;

  function Compare(N: Integer): TTableCompare;
  begin
    Result := TTableCompare(NameIndex(Str(N), cCompareNames));
  end;

  function Join(N: Integer): TJoinKind;
  begin
    Result := TJoinKind(NameIndex(Str(N), cJoinNames));
  end;

  function Agg(const Name: string): TGroupAgg;
  begin
    Result := TGroupAgg(NameIndex(Name, cAggNames));
  end;

  { The columns First and then Names }
  function Cols(const First: string;
    const Names: TTableStringData): TTableStringData;
  var
    I: Integer;
  begin
    Result := nil;
    SetLength(Result, Length(Names) + 1);
    Result[0] := First;
    for I := 0 to High(Names) do
      Result[I + 1] := Names[I];
  end;

  function OnlyR: TTable;
  begin
    Result := TableSelectColumns(T, ['r']);
  end;

  function Where: TTableMask;
  begin
    if IsText(4) then
      Result := TableWhere(T, Str(2), Compare(3), Str(4))
    else
      Result := TableWhere(T, Str(2), Compare(3), Num(4));
  end;

  function Reduce(const C, How: string): Double;
  begin
    case How of
      'sum': Result := TableColumnSum(T, C);
      'mean': Result := TableColumnMean(T, C);
      'min': Result := TableColumnMin(T, C);
      'max': Result := TableColumnMax(T, C);
      'median': Result := TableColumnMedian(T, C);
      'std': Result := TableColumnStd(T, C);
      'var': Result := TableColumnVar(T, C);
      'skew': Result := TableColumnSkew(T, C);
      'kurt': Result := TableColumnKurtosis(T, C);
      'count': Result := TableColumnCountPresent(T, C);
    else
      raise Exception.Create('unknown reduction: ' + How);
    end;
  end;

  procedure TextCase;
  var
    How: string;
  begin
    How := Str(2);
    case How of
      'lower': TableTextLower(T, 'r', 'h');
      'upper': TableTextUpper(T, 'r', 'h');
      'strip': TableTextStrip(T, 'r', 'h');
      'len': TableTextLength(T, 'r', 'h');
      'count': TableTextCount(T, 'r', 'h', Str(3));
      'match': TableTextMatch(T, 'r', 'h', Str(3), Int(4));
      'replace': TableTextReplace(T, 'r', 'h', Str(3), Str(4), Bool(5));
      'slice':
        if J.Items[4].Kind = jkNull then
          TableTextSlice(T, 'r', 'h', Int(3))
        else
          TableTextSlice(T, 'r', 'h', Int(3), Int(4));
    else
      raise Exception.Create('unknown text operation: ' + How);
    end;
  end;

  procedure DateParts;
  const
    cParts: array[dpYear..dpDayOfYear] of string = ('year', 'month', 'day',
      'hour', 'minute', 'second', 'quarter', 'dow', 'doy');
  var
    P: TTableDatePart;
  begin
    for P := Low(cParts) to High(cParts) do
      TableAddDatePart(T, cParts[P], Str(2), P);
  end;

  function AggsOf(N: Integer): TTableAggs;
  var
    I: Integer;
    C, How, NewName: string;
  begin
    Result := nil;
    for I := 0 to High(J.Items[N].Items) do
    begin
      C := J.Items[N].Items[I].Items[0].StringValue;
      How := J.Items[N].Items[I].Items[1].StringValue;
      NewName := J.Items[N].Items[I].Items[2].StringValue;
      if How = cSpread then
        TableAggAddCustom(Result, C, @Spread, NewName)
      else if How[1] = 'q' then
        TableAggAddQuantile(Result, C, StrToFloat(Copy(How, 2)), NewName)
      else
        TableAggAdd(Result, C, Agg(How), NewName);
    end;
  end;

  function GroupAggs: TTable;
  var
    Aggs: array of TGroupAgg;
    Names: TTableStringData;
    I: Integer;
  begin
    Names := Strs(4);
    Aggs := nil;
    SetLength(Aggs, Length(Names));
    for I := 0 to High(Names) do
      Aggs[I] := Agg(Names[I]);
    Result := TableGroupAgg(T, Strs(2), Strs(3), Aggs);
  end;

  function LeftPart: TTable;
  begin
    Result := TableSelectColumns(T, ['i', 'g', 'k', 'x']);
  end;

  function MergeCase: TTable;
  var
    L: TTable;
  begin
    L := LeftPart;
    if Str(0) = 'merge' then
      Result := TableMerge(L, Fixtures[Int(2)], Strs(3), Join(4), Bool(5))
    else
      Result := TableMergeOn(L, Fixtures[Int(2)], Strs(3), Strs(4), Join(5),
        '_l', '_r');
  end;

  function ConcatCase: TTable;
  var
    L: TTable;
  begin
    L := TableSelectColumns(T, Strs(3));
    Result := TableConcat([L, Fixtures[Int(2)]]);
  end;

  { The operations of TablesTime that make a column 'r' }
  procedure TimeColumn(const Name: string);
  const
    cHows: array[0..11] of string = ('sum', 'mean', 'min', 'max', 'count',
      'median', 'std', 'var', 'skew', 'kurt', 'iqr', 'quantile');
    cAggs: array[0..11] of TGroupAgg = (gaSum, gaMean, gaMin, gaMax, gaCount,
      gaMedian, gaStd, gaVar, gaSkew, gaKurtosis, gaCustom, gaQuantile);
  var
    W: TTableWindow;
    How: string;
  begin
    case Name of
      'shift': TableShift(T, 'r', Str(2), Int(3), Strs(4));
      'diff': TableDiff(T, 'r', Str(2), Int(3), Strs(4));
      'pctchange': TablePctChange(T, 'r', Str(2), Int(3), Strs(4));
      'cumulate': TableCumulate(T, 'r', Str(2), TTableCumulative(NameIndex(
        Str(3), ['cumsum', 'cumprod', 'cummax', 'cummin'])), Strs(4));
      'cumcount': TableCumCount(T, 'r', Strs(2));
      'rank': TableRank(T, 'r', Str(2), TTableRankMethod(NameIndex(Str(3),
        ['average', 'min', 'max', 'first', 'dense'])), Bool(4), Bool(5),
        Strs(6));
      'rolling':
        begin
          W := WindowOf(J.Items[3], J.Items[5]);
          W.Func := @Spread;
          How := Str(4);
          if How[1] = 'q' then
          begin
            W.Q := StrToFloat(Copy(How, 2));
            How := 'quantile';
          end;
          TableRolling(T, 'r', Str(2), W, cAggs[NameIndex(How, cHows)]);
        end;
      'seasonal':
        begin
          W := TableWindow(Int(3));
          W.Step := Int(4);
          TableRolling(T, 'r', Str(2), W, Agg(Str(5)));
        end;
      'rollingrank': TableRollingRank(T, 'r', Str(2),
        WindowOf(J.Items[3], J.Items[5]), Bool(4));
      'rollingpair':
        begin
          W := WindowOf(J.Items[4], J.Items[6]);
          if Str(5) = 'cov' then
            TableRollingCov(T, 'r', Str(2), Str(3), W)
          else
            TableRollingCorr(T, 'r', Str(2), Str(3), W);
        end;
      'ewm': TableEwmApply(T, 'r', Str(2), EwmOf(J.Items[3], J.Items[5]),
        Agg(Str(4)));
      'floordates': TableFloorDates(T, 'r', 'd', Str(2));
      'addtime': TableAddTime(T, 'r', 'd', Str(2));
    else
      if Str(3) = 'time' then
        TableInterpolateTime(T, 'r', Str(2), 'd', Strs(4))
      else
        TableInterpolate(T, 'r', Str(2), TTableInterpolation(NameIndex(
          Str(3), ['linear', 'nearest', 'cubicspline'])), Strs(4));
    end;
  end;

  function Edge(N: Integer): TTableEdge;
  begin
    Result := teDefault;
    if IsText(N) then
      Result := TTableEdge(1 + NameIndex(Str(N), ['left', 'right']));
  end;

  procedure MoreDateParts;
  const
    cParts: array[dpIsoYear..dpIsYearEnd] of string = ('isoyear', 'isoweek',
      'month_start', 'month_end', 'quarter_start', 'quarter_end',
      'year_start', 'year_end');
  var
    P: TTableDatePart;
  begin
    for P := Low(cParts) to High(cParts) do
      TableAddDatePart(T, cParts[P], 'd', P);
    T := TableSelectColumns(T, cParts);
  end;

  { The rows with a mean for each group fill the gaps }
  function FillGroupMean: TTable;
  begin
    Result := TableFilterRows(T, TableNotNull(T, Str(2)));
    TableGroupTransform(Result, 'mean', [Str(2)], Str(3), gaMean);
    TableFillMissingFrom(Result, Str(3), 'mean');
    Result := TableSelectColumns(Result, ['i', Str(2), Str(3)]);
  end;

  procedure SelectCase;
  var
    Masks: array of TTableMask;
    Limits: TDoubles;
    I: Integer;
  begin
    Limits := Nums(2);
    Masks := nil;
    SetLength(Masks, Length(Limits));
    for I := 0 to High(Masks) do
      Masks[I] := TableWhere(T, 'y', tcGreater, Limits[I]);
    TableAddSelect(T, 'r', Masks, Strs(3), Str(4));
  end;

  function WideToLong: TTable;
  var
    First: TTableStringData;
    I: Integer;
  begin
    Result := TableWideToLong(T, Strs(2), Strs(3), 'year');
    First := Cols('year', Strs(3));
    for I := 0 to High(First) - 1 do
      First[I] := First[I + 1];
    First[High(First)] := 'year';
    Result := TableSortByColumns(Result, First, [True]);
  end;

var
  Name: string;
  Values: TTableIntData;
  I: Integer;
begin
  Name := Str(0);
  if J.Items[1].Kind = jkNumber then
    T := TableCopy(Fixtures[Int(1)]);
  Result := T;
  case Name of
    'load': ;
    'where':
      begin
        Result := TableFilterRows(T, Where);
        Result := TableSelectColumns(Result, ['i', Str(2)]);
      end;
    'wherecols':
      Result := MaskTable(TableWhereColumns(T, Str(2), Compare(3), Str(4)));
    'between':
      if IsText(3) then
        Result := MaskTable(TableBetween(T, Str(2), Str(3), Str(4)))
      else
        Result := MaskTable(TableBetween(T, Str(2), Num(3), Num(4)));
    'isin':
      if IsTextList(3) then
        Result := MaskTable(TableIsIn(T, Str(2), Strs(3)))
      else
        Result := MaskTable(TableIsIn(T, Str(2), Nums(3)));
    'sort':
      begin
        Result := TableSortByColumns(T, Strs(2), BooleansOf(J.Items[3]));
        Result := TableSelectColumns(Result, Cols('i', Strs(2)));
      end;
    'nlargest':
      begin
        Result := TableNLargest(T, Int(2), Str(3));
        Result := TableSelectColumns(Result, ['i', Str(3)]);
      end;
    'nsmallest':
      begin
        Result := TableNSmallest(T, Int(2), Str(3));
        Result := TableSelectColumns(Result, ['i', Str(3)]);
      end;
    'slice':
      begin
        Result := TableSlice(T, Int(2), Int(3));
        Result := TableSelectColumns(Result, ['i', 'g']);
      end;
    'head':
      begin
        Result := TableHead(T, Int(2));
        Result := TableSelectColumns(Result, ['i', 'x']);
      end;
    'tail':
      begin
        Result := TableTail(T, Int(2));
        Result := TableSelectColumns(Result, ['i', 'd']);
      end;
    'duplicated':
      Result := MaskTable(TableDuplicated(T, Strs(2), Keep(3)));
    'dropdup':
      begin
        Result := TableDropDuplicates(T, Strs(2), Keep(3));
        Result := TableSelectColumns(Result, Cols('i', Strs(2)));
      end;
    'missing': Result := TableMissingCounts(T);
    'rowmissing':
      begin
        Values := TableRowMissingCounts(T, Strs(2));
        Result := TableCreate;
        TableAddIntColumn(Result, 'r', Values);
      end;
    'dropna':
      begin
        if Str(3) = 'any' then
          Result := TableDropMissing(T, Strs(2), tdAny)
        else
          Result := TableDropMissing(T, Strs(2), tdAll);
        Result := TableSelectColumns(Result, Cols('i', Strs(2)));
      end;
    'dropthresh':
      begin
        Result := TableDropMissingThresh(T, Strs(2), Int(3));
        Result := TableSelectColumns(Result, Strs(2));
      end;
    'fill', 'ffill', 'bfill':
      begin
        if Name = 'ffill' then
          TableFillForward(T, Str(2))
        else if Name = 'bfill' then
          TableFillBackward(T, Str(2))
        else if IsText(3) then
          TableFillMissing(T, Str(2), Str(3))
        else
          TableFillMissing(T, Str(2), Num(3));
        Result := TableSelectColumns(T, ['i', Str(2)]);
      end;
    'fillgroupmean': Result := FillGroupMean;
    'setwhere':
      begin
        if IsText(6) then
          TableSetWhere(T, Where, Str(5), Str(6))
        else
          TableSetWhere(T, Where, Str(5), Num(6));
        if Str(2) = Str(5) then
          Result := TableSelectColumns(T, ['i', Str(2)])
        else
          Result := TableSelectColumns(T, ['i', Str(2), Str(5)]);
      end;
    'replace':
      begin
        if IsTextList(3) then
          TableReplace(T, Str(2), Strs(3), Strs(4))
        else
          TableReplace(T, Str(2), Nums(3), Nums(4));
        Result := TableSelectColumns(T, [Str(2)]);
      end;
    'select': begin SelectCase; Result := OnlyR; end;
    'compute':
      begin
        I := NameIndex(Str(3), cOpNames);
        if IsText(4) then
          TableAddComputedColumn(T, 'r', Str(2), Str(4), TTableOp(I))
        else
          TableAddScaledColumn(T, 'r', Str(2), TTableOp(I), Num(4));
        Result := OnlyR;
      end;
    'datepart':
      begin
        DateParts;
        Result := TableSelectColumns(T, ['year', 'month', 'day', 'hour',
          'minute', 'second', 'quarter', 'dow', 'doy']);
      end;
    'days':
      begin
        TableAddComputedColumn(T, 'span', Str(2), Str(3), toSub);
        TableAddDays(T, 'r', 'span');
        Result := OnlyR;
      end;
    'fromparts':
      begin
        TableAddDatePart(T, 'year', 'd', dpYear);
        TableAddDatePart(T, 'month', 'd', dpMonth);
        TableAddDateFromParts(T, 'r', 'year', 'month', '', Int(2));
        Result := OnlyR;
      end;
    'strftime':
      begin
        TableFormatDates(T, 'r', Str(2), Str(3));
        Result := OnlyR;
      end;
    'todates':
      begin
        Result := TextTable(J.Items[1]);
        TableToDates(Result, 'r', Str(2), Bool(3));
      end;
    'tonumeric':
      begin
        Result := TextTable(J.Items[1]);
        TableToNumeric(Result, 'r', Bool(2));
      end;
    'astype':
      begin
        TableConvert(T, Str(2), KindOf(Str(3)));
        Result := TableSelectColumns(T, [Str(2)]);
        TableRenameColumn(Result, Str(2), 'r');
      end;
    'reduce': Result := NumberTable(Reduce(Str(2), Str(3)));
    'quantile': Result := NumberTable(TableColumnQuantile(T, Str(2), Num(3)));
    'quantiles':
      begin
        T := TableSelectColumns(T, Strs(2));
        Result := TableQuantiles(T, Nums(3));
      end;
    'nunique': Result := NumberTable(TableColumnNUnique(T, Str(2)));
    'unique': Result := TableUnique(T, Str(2));
    'describe':
      begin
        T := TableSelectColumns(T, ['k', 'x', 'y']);
        Result := TableDescribe(T);
      end;
    'describetext': Result := TableDescribeText(T);
    'corr':
      begin
        T := TableSelectColumns(T, ['k', 'x', 'y']);
        Result := TableCorr(T);
      end;
    'valuecounts': Result := TableValueCounts(T, Str(2), Bool(3), Bool(4));
    'groupagg': Result := GroupAggs;
    'grouplist':
      Result := TableGroupAggList(T, Strs(2), AggsOf(3), True, Bool(4));
    'groupsize': Result := TableGroupSize(T, Strs(2), Bool(3));
    'transform':
      begin
        TableGroupTransform(T, 'r', Strs(2), Str(3), Agg(Str(4)));
        Result := OnlyR;
      end;
    'merge', 'mergeon': Result := MergeCase;
    'concat': Result := ConcatCase;
    'melt': Result := TableMelt(T, Strs(2), Strs(3));
    'pivot': Result := TablePivot(T, Strs(2), Str(3), Str(4));
    'pivottable':
      Result := TablePivotTable(T, Strs(2), Str(3), Str(4), Agg(Str(5)));
    'crosstab': Result := TableCrossTab(T, Str(2), Str(3));
    'widetolong': Result := WideToLong;
    'dummies':
      begin
        T := TableSelectColumns(T, ['i', Str(2)]);
        Result := TableGetDummies(T, Str(2), Bool(3));
      end;
    'qcut': begin TableQCut(T, 'r', Str(2), Strs(3)); Result := OnlyR; end;
    'cut':
      begin
        TableCut(T, 'r', Str(2), Nums(3), Strs(4), Bool(5));
        Result := OnlyR;
      end;
    'text': begin TextCase; Result := OnlyR; end;
    'textmask':
      case Str(2) of
        'startswith': Result := MaskTable(TableTextStartsWith(T, 'h', Str(3)));
        'endswith': Result := MaskTable(TableTextEndsWith(T, 'h', Str(3)));
      else
        Result := MaskTable(TableTextContains(T, 'h', Str(3), Bool(4)));
      end;
    'shift', 'diff', 'pctchange', 'cumulate', 'cumcount', 'rank',
    'rolling', 'seasonal', 'rollingrank', 'rollingpair', 'ewm',
    'floordates', 'addtime', 'interpolate':
      begin
        TimeColumn(Name);
        Result := OnlyR;
      end;
    'daterange':
      if IsText(2) then
        Result := TableDateRange('r', Str(1), Str(2), Str(3))
      else
        Result := TableDateRange('r', Str(1), Int(2), Str(3));
    'moredateparts':
      begin
        MoreDateParts;
        Result := T;
      end;
    'resample':
      Result := TableResample(T, 'd', Str(2), AggsOf(3), Strs(4), Edge(5),
        Edge(6));
    'ohlc': Result := TableResampleOhlc(T, 'd', 'x', Str(2), []);
    'asfreq': Result := TableAsFreq(T, 'd', Str(2), []);
    'mergeasof':
      Result := TableMergeAsOf(T, Fixtures[Int(2)], 'd', Strs(3),
        TTableDirection(NameIndex(Str(4), ['backward', 'forward',
        'nearest'])), Str(5), Bool(6));
    'cov':
      begin
        T := TableSelectColumns(T, ['n', 'x', 'y']);
        Result := TableCov(T);
      end;
    'extremes':
      begin
        Result := TableCreate;
        TableAddIntColumn(Result, 'max', [TableRowOfMax(T, Str(2))]);
        TableAddIntColumn(Result, 'min', [TableRowOfMin(T, Str(2))]);
      end;
    'readcsv': Result := TableFromCsv(Str(1), CsvOptionsOf(J.Items[2]));
    'tocsv':
      begin
        T := TableSelectColumns(T, Strs(2));
        Result := TableCreate;
        TableAddStringColumn(Result, 'r', [TableToCsv(T)]);
      end;
  else
    raise Exception.Create('unknown golden operation: ' + Name);
  end;
end;

function CellMatches(const T: TTable; Row: Integer; const C: TTableColumn;
  const E: TJsonValue): Boolean;
var
  V, W: Double;
begin
  if (E.Kind = jkNull) or TableIsMissing(T, Row, C.Name) then
    Exit((E.Kind = jkNull) and TableIsMissing(T, Row, C.Name));
  case C.Kind of
    tckFloat:
      begin
        V := C.Data[Row];
        if E.Kind = jkString then
        begin
          if E.StringValue = 'inf' then
            Exit(V = Infinity);
          Exit((E.StringValue = '-inf') and (V = NegInfinity));
        end;
        if IsInfinite(V) then
          Exit(False);
        W := E.NumberValue;
        Result := Abs(V - W) <= 1.0e-11 * Max(1.0, Max(Abs(V), Abs(W)));
      end;
    tckInt: Result := (E.Kind = jkNumber) and (C.Ints[Row] = E.IntValue);
    tckBool: Result := (E.Kind = jkBool) and
      ((C.Ints[Row] <> 0) = E.BoolValue);
  else
    Result := (E.Kind = jkString) and
      (TableCellText(T, Row, C.Name) = E.StringValue);
  end;
end;

{ '' when T is the table that Expected describes, else the difference }
function Difference(const T: TTable; const Expected: TJsonValue): string;
var
  Col, Row: Integer;
  E: TJsonValue;
  C: TTableColumn;
  Names: string;
begin
  Names := '';
  for Col := 0 to High(T.Columns) do
    Names := Names + ' ' + T.Columns[Col].Name;
  if Length(T.Columns) <> Length(Expected.Items) then
    Exit('columns are' + Names);
  for Col := 0 to High(T.Columns) do
  begin
    C := T.Columns[Col];
    E := Expected.Items[Col];
    if C.Name <> E.Items[0].StringValue then
      Exit('columns are' + Names);
    if TableKindName(C.Kind) <> E.Items[1].StringValue then
      Exit(C.Name + ' is ' + TableKindName(C.Kind));
    if T.RowCount <> Length(E.Items[2].Items) then
      Exit(IntToStr(T.RowCount) + ' rows');
    for Row := 0 to T.RowCount - 1 do
      if not CellMatches(T, Row, C, E.Items[2].Items[Row]) then
        Exit(Format('%s, row %d is <%s>', [C.Name, Row,
          TableCellText(T, Row, C.Name)]));
    if C.Kind = tckCategory then
    begin
      if Length(C.Categories) <> Length(E.Items[3].Items) then
        Exit(C.Name + ' categories');
      for Row := 0 to High(C.Categories) do
        if C.Categories[Row] <> E.Items[3].Items[Row].StringValue then
          Exit(C.Name + ' category ' + C.Categories[Row]);
    end;
  end;
  Result := '';
end;

procedure RunGolden(const Spec, Expected: string);
var
  J, E: TJsonValue;
  T: TTable;
  Got: string;
begin
  J := JsonParse(Spec);
  E := JsonParse(Expected);
  try
    T := RunCase(J);
    if E.Kind = jkString then
      Got := 'no error raised'
    else
      Got := Difference(T, E);
  except
    on X: ETableError do
      if E.Kind = jkString then
        Got := ''
      else
        Got := 'raised ' + X.Message;
    on X: Exception do
      Got := 'raised ' + X.ClassName + ': ' + X.Message;
  end;
  Check(Got = '', Spec + ': ' + Got + ', expected ' + Expected);
end;

procedure RunGoldens;
var
  I: Integer;
begin
  SetLength(Fixtures, Length(TablesFixtures));
  for I := 0 to High(TablesFixtures) do
    Fixtures[I] := FixtureTable(TablesFixtures[I]);
  for I := 0 to High(TablesCases) do
    RunGolden(TablesCases[I], TablesExpected[I]);
end;

{ ---- What pandas has no equal for, and the small accessors ---- }

function Doubled(const T: TTable; Row: Integer): Double;
begin
  if TableIsMissing(T, Row, 'x') then
    Exit(TableNaN);
  Result := 2.0 * TableGet(T, Row, 'x');
end;

function RowLabel(const T: TTable; Row: Integer): string;
begin
  Result := TableGetString(T, Row, 'name') + '#' + IntToStr(Row);
end;

function Bracketed(const S: string): string;
begin
  Result := '[' + S + ']';
end;

procedure CheckNames(const Expected: array of string;
  const Got: TTableStringData; const What: string);
var
  I: Integer;
  Same: Boolean;
begin
  Same := Length(Got) = Length(Expected);
  if Same then
    for I := 0 to High(Got) do
      Same := Same and (Got[I] = Expected[I]);
  Check(Same, What);
end;

{ name, n, x, ok, day: three rows, the last one with gaps }
function SmallTable: TTable;
begin
  Result := TableCreate;
  TableAddStringColumn(Result, 'name', ['ann', 'bob', '']);
  TableSetMissing(Result, 2, 'name');
  TableAddIntColumn(Result, 'n', [3, 1, 2]);
  TableAddColumn(Result, 'x', [0.5, 1.5, TableNaN]);
  TableAddBoolColumn(Result, 'ok', [True, False, True]);
  TableAddDateColumn(Result, 'day', ['2024-02-29', '1969-12-31 18:30', '']);
end;

procedure TestAccess;
var
  T, U: TTable;
begin
  T := SmallTable;
  Check(TableGetInt(T, 0, 'n') = 3, 'int cell');
  Check(TableGet(T, 0, 'n') = 3.0, 'int cell as a number');
  Check(TableGetBool(T, 0, 'ok') and not TableGetBool(T, 1, 'ok'),
    'bool cells');
  Check(TableGetDateTime(T, 0, 'day') = EncodeDate(2024, 2, 29),
    'date cell');
  Check(TableCellText(T, 1, 'day') = '1969-12-31 18:30:00',
    'date before 1970 as text');
  Check(TableIsMissing(T, 2, 'day') and TableIsMissing(T, 2, 'x') and
    TableIsMissing(T, 2, 'name'), 'missing cells');
  Check(TableCellText(T, 2, 'name') = '', 'missing cell as text');
  Check(TableFindRow(T, 'name', 'bob') = 1, 'find a row');
  Check(TableFindRow(T, 'name', 'eve') = -1, 'find no row');
  TableSetDateTime(T, 2, 'day', EncodeDate(2001, 1, 2) +
    EncodeTime(3, 4, 5, 0));
  Check(TableCellText(T, 2, 'day') = '2001-01-02 03:04:05', 'set a date');
  CheckNames(['name', 'n', 'x', 'ok', 'day'], TableColumnNames(T), 'names');
  CheckNames(['name', 'n'], TableColumnsLike(T, 'n'), 'names with n');
  CheckNames(['name', 'day'], TableColumnsMatching(T, '^.a'),
    'names that match');
  CheckNames(['n', 'x'], TableColumnsOfKind(T, cTableNumericKinds),
    'numeric columns');

  { a copy keeps its values when the original changes }
  U := T;
  TableSet(T, 0, 'n', 9);
  TableSetString(T, 0, 'name', 'amy');
  TableSetMissing(T, 1, 'day');
  Check((TableGetInt(U, 0, 'n') = 3) and
    (TableGetString(U, 0, 'name') = 'ann') and
    not TableIsMissing(U, 1, 'day'), 'setters leave a copy alone');
  TableSet(T, 1, 'n', 0.5);
  Check(TableColumnKindOf(T, 'n') = tckFloat, 'a fraction makes it float');
  Check(TableColumnKindOf(U, 'n') = tckInt, 'but not in the copy');
  U := SmallTable;
  TableSetMissing(U, 0, 'n');
  Check((TableColumnKindOf(U, 'n') = tckFloat) and
    TableIsMissing(U, 0, 'n'), 'a gap makes an int column float');
end;

procedure TestColumns;
var
  T, U: TTable;
  M: TTableMask;
  Groups: TTableRowGroups;
begin
  T := SmallTable;
  TableApply(T, 'twice', @Doubled);
  CheckCol([1.0, 3.0, TableNaN], T, 'twice', 'apply');
  TableApplyText(T, 'label', @RowLabel);
  CheckStrCol(['ann#0', 'bob#1', '#2'], T, 'label', 'apply for text');
  TableTextMap(T, 'name', 'name', @Bracketed);
  CheckStrCol(['[ann]', '[bob]', ''], T, 'name', 'map text');
  Check(TableIsMissing(T, 2, 'name'), 'map keeps a gap');
  TableRenameWith(T, @Bracketed);
  Check(TableColumnName(T, 1) = '[n]', 'rename with a function');
  TableDropColumns(T, ['[twice]', '[label]']);
  U := SmallTable;
  TableDropColumn(U, 'x');
  TableRenameColumn(T, '[n]', 'n');
  CheckNames(['[day]', '[name]', '[ok]', '[x]', 'day', 'name', 'ok'],
    TableColumnDifference(T, U), 'names in one table only');

  T := SmallTable;
  TableSetCategories(T, 'name', ['bob', 'ann'], True);
  U := TableSortBy(T, 'name', True);
  CheckStrCol(['bob', 'ann', ''], U, 'name', 'sort by category order');
  M := TableWhere(T, 'name', tcGreater, 'bob');
  Check(M[0] and not M[1] and not M[2], 'compare an ordered category');
  M := MaskOr(TableIsNull(T, 'x'), TableWhere(T, 'n', tcEqual, 3));
  Check(M[0] and not M[1] and M[2], 'or');
  Check(MaskCount(M) = 2, 'count a mask');
  M := MaskAnd(MaskNot(M), TableNotNull(T, 'x'));
  Check(MaskAny(M) and not MaskAll(M) and M[1], 'and, not');
  Check(MaskCount(TableMaskOf(T, 'ok')) = 2, 'bool column as a mask');
  TableSetMissingWhere(T, M, 'x');
  Check(TableColumnCountPresent(T, 'x') = 1, 'set missing by mask');
  Groups := TableGroupRows(T, ['ok']);
  Check((Length(Groups) = 2) and (Length(Groups[0]) = 1) and
    (Groups[0][0] = 1) and (Groups[1][1] = 2), 'rows of groups');
end;

procedure TestFilesAndPrinting;
var
  T, U: TTable;
  FileName: string;
  Options: TTableCsvOptions;
begin
  T := SmallTable;
  FileName := GetTempFileName('', 'tab');
  TableWriteCsv(T, FileName, ';');
  try
    Options := TableCsvOptions;
    Options.Delimiter := ';';
    Options.ParseDates := ['day'];
    U := TableReadCsv(FileName, Options);
  finally
    DeleteFile(FileName);
  end;
  Check(TableToCsv(U) = TableToCsv(T), 'CSV file there and back');
  Check(TableToCsv(T) = 'name,n,x,ok,day'#10 +
    'ann,3,0.5,True,2024-02-29 00:00:00'#10 +
    'bob,1,1.5,False,1969-12-31 18:30:00'#10',2,,True,'#10, 'CSV text');
  U := TableInfo(T);
  CheckStrCol(['text', 'int', 'float', 'bool', 'date'], U, 'kind',
    'info: kinds');
  CheckCol([2.0, 3.0, 2.0, 3.0, 2.0], U, 'present', 'info: values');
  WriteLn(TableToText(T));
  U := TableFromCsv('a'#10'99999999999999999999'#10'1'#10);
  Check(TableColumnKindOf(U, 'a') = tckFloat, 'beyond 64 bits is float');
end;

{ On Windows a text marked as UTF-8 is not equal to the same bytes with
  the default code page, so the results must carry the default one. }
procedure TestCodePage;
var
  T: TTable;
  Before: TSystemCodePage;
begin
  Before := DefaultSystemCodePage;
  DefaultSystemCodePage := 1252;
  try
    T := TableFromCsv('a'#10'caf'#$C3#$A9#10);
    TableTextUpper(T, 'b', 'a');
    TableTextLower(T, 'c', 'b');
    Check(StringCodePage(TableGetString(T, 0, 'b')) = 1252,
      'upper keeps the default code page');
    Check(StringCodePage(TableGetString(T, 0, 'c')) = 1252,
      'lower keeps the default code page');
  finally
    DefaultSystemCodePage := Before;
  end;
end;

procedure TestSample;
var
  T, U: TTable;
begin
  { random.Random(7).sample(range(10), 4) }
  T := TableCreate;
  TableAddIntColumn(T, 'n', [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]);
  U := TableSample(T, 4, 7);
  CheckCol([5.0, 2.0, 6.0, 9.0], U, 'n', 'sample');
end;

procedure TestErrors;
type
  TBad = (bdNoColumn, bdRow, bdLength, bdDuplicate, bdKind, bdKeys,
    bdQuantile, bdLabels, bdMask, bdSample);
var
  Bad: TBad;
  T: TTable;
  Raised: Boolean;
  Name: string;
begin
  for Bad := Low(TBad) to High(TBad) do
  begin
    T := SmallTable;
    Raised := False;
    WriteStr(Name, Bad);
    try
      case Bad of
        bdNoColumn: TableColumnSum(T, 'none');
        bdRow: TableGet(T, 3, 'x');
        bdLength: TableAddColumn(T, 'z', [1.0]);
        bdDuplicate: TableAddColumn(T, 'x', [1.0, 2.0, 3.0]);
        bdKind: TableColumnMean(T, 'name');
        bdKeys: TableGroupSize(T, []);
        bdQuantile: TableColumnQuantile(T, 'x', 1.5);
        bdLabels: TableCut(T, 'c', 'x', [0.0, 1.0], ['a', 'b']);
        bdMask: TableFilterRows(T, [True]);
        bdSample: TableSample(T, 4, 1);
      end;
    except
      on ETableError do
        Raised := True;
    end;
    Check(Raised, 'raises: ' + Name);
  end;
end;

procedure TestTimeSeries;
var
  T, U, L, R: TTable;
begin
  { each series has its own range; the key is filled in }
  T := TableFromCsv('k,d,x'#10'b,2024-01-01,1'#10'a,2024-03-01,2'#10 +
    'b,2024-01-03,3'#10'a,2024-03-02,4'#10);
  TableToDates(T, 'd');
  U := TableAsFreq(T, 'd', 'D', ['k']);
  CheckStrCol(['a', 'a', 'b', 'b', 'b'], U, 'k', 'asfreq by key: keys');
  CheckCol([2.0, 4.0, 1.0, TableNaN, 3.0], U, 'x', 'asfreq by key: values');
  TableRolling(U, 'sum', 'x', 2, gaSum);
  CheckCol([TableNaN, 6.0, 5.0, TableNaN, TableNaN], U, 'sum',
    'moving window by size');
  TableInterpolate(U, 'x', 'x', inLinear, ['k']);
  CheckCol([2.0, 4.0, 1.0, 2.0, 3.0], U, 'x', 'interpolate in place');
  L := TableFromCsv('n'#10'1.5'#10'2.5'#10'9'#10);
  R := TableFromCsv('n,v'#10'1,10'#10'2,20'#10);
  U := TableMergeAsOf(L, R, 'n', [], diBackward, '1');
  CheckCol([10.0, 20.0, TableNaN], U, 'v', 'as-of merge on numbers');
end;

procedure TestTimeErrors;
type
  TBad = (bdFreq, bdZeroFreq, bdSpan, bdWindow, bdPeriods, bdNoDate,
    bdUnsorted, bdAlpha, bdEdges, bdDateKey, bdAgg, bdTolerance);
var
  Bad: TBad;
  T: TTable;
  W: TTableWindow;
  Specs: TTableAggs;
  Raised: Boolean;
  Name: string;
begin
  Specs := nil;
  TableAggAdd(Specs, 'x', gaSum);
  for Bad := Low(TBad) to High(TBad) do
  begin
    T := SmallTable;                     { its dates are not in order }
    W := TableWindow(3);
    Raised := False;
    WriteStr(Name, Bad);
    try
      case Bad of
        bdFreq: TableDateRange('d', '2024-01-01', 3, 'fortnight');
        bdZeroFreq: TableDateRange('d', '2024-01-01', 3, '0D');
        bdSpan: TableAddTime(T, 'later', 'day', 'ME');
        bdWindow: TableRolling(T, 'r', 'x', -1, gaSum);
        bdPeriods:
          begin
            W.MinPeriods := 4;
            TableRolling(T, 'r', 'x', W, gaSum);
          end;
        bdNoDate: TableFloorDates(T, 'r', 'x', 'D');
        bdUnsorted: TableRolling(T, 'r', 'x', TableTimeWindow('2D', 'day'),
          gaSum);
        bdAlpha: TableEwmAlpha(0.0);
        bdEdges: TableResample(T, 'day', 'ME', Specs, [], teLeft);
        bdDateKey: TableResample(T, 'day', 'D', Specs, ['day']);
        bdAgg: TableRolling(T, 'r', 'x', W, gaFirst);
        bdTolerance: TableMergeAsOf(T, T, 'n', [], diBackward, 'much');
      end;
    except
      on ETableError do
        Raised := True;
    end;
    Check(Raised, 'raises: ' + Name);
  end;
end;

procedure TestOwnRules;
begin
  TestAccess;
  TestColumns;
  TestFilesAndPrinting;
  TestCodePage;
  TestSample;
  TestErrors;
  TestTimeSeries;
  TestTimeErrors;
end;


begin
  PassCount := 0;
  FailCount := 0;

  { Fixture: city coded 1=A, 2=B; sales has one NaN (row 5) }
  SetLength(City, 6);
  City[0] := 1; City[1] := 1; City[2] := 2;
  City[3] := 1; City[4] := 2; City[5] := 2;
  SetLength(Sales, 6);
  Sales[0] := 10; Sales[1] := 20; Sales[2] := 5;
  Sales[3] := 30; Sales[4] := 15; Sales[5] := TableNaN;
  SetLength(Qty, 6);
  Qty[0] := 1; Qty[1] := 2; Qty[2] := 3;
  Qty[3] := 4; Qty[4] := 5; Qty[5] := 6;

  T := TableCreate;
  Check(TableColumnCount(T) = 0, 'empty table columns');
  Check(TableRowCount(T) = 0, 'empty table rows');
  TableAddColumn(T, 'city', City);
  Check(TableRowCount(T) = 6, 'first column sets row count golden');
  TableAddColumn(T, 'sales', Sales);
  TableAddColumn(T, 'qty', Qty);
  Check(TableColumnCount(T) = 3, 'column count');
  Check(TableFindColumn(T, 'sales') = 1, 'find column');
  Check(TableFindColumn(T, 'nope') = -1, 'find missing column');
  Check(TableColumnName(T, 2) = 'qty', 'column name by index');

  Raised := False;
  try
    TableAddColumn(T, 'sales', Sales);
  except
    on E: ETableError do
      Raised := True;
  end;
  Check(Raised, 'duplicate column raises');

  Raised := False;
  try
    TableAddColumn(T, 'bad', [1.0, 2.0]);
  except
    on E: ETableError do
      Raised := True;
  end;
  Check(Raised, 'column length mismatch raises');

  // Cell access
  CheckNear(30.0, TableGet(T, 3, 'sales'), 'get cell golden');
  TableSet(T, 3, 'sales', 31.0);
  CheckNear(31.0, TableGet(T, 3, 'sales'), 'set cell golden');
  TableSet(T, 3, 'sales', 30.0);
  Raised := False;
  try
    TableGet(T, 99, 'sales');
  except
    on E: ETableError do
      Raised := True;
  end;
  Check(Raised, 'row out of range raises');

  // Add computed column: sales/qty golden [10,10,1.666...,7.5,3,nan]
  TableAddComputedColumn(T, 'per_qty', 'sales', 'qty', toDiv);
  CheckCol([10.0, 10.0, 1.6666666666666667, 7.5, 3.0, TableNaN], T,
    'per_qty', 'computed column golden (NaN propagated)');

  // Reductions golden: sales sum 80 mean 16 min 5 max 30 count 5
  CheckNear(80.0, TableColumnSum(T, 'sales'), 'column sum golden');
  CheckNear(16.0, TableColumnMean(T, 'sales'), 'column mean golden');
  CheckNear(5.0, TableColumnMin(T, 'sales'), 'column min golden');
  CheckNear(30.0, TableColumnMax(T, 'sales'), 'column max golden');
  Check(TableColumnCountNonNaN(T, 'sales') = 5,
    'column non-nan count golden');
  CheckNear(21.0, TableColumnSum(T, 'qty'), 'qty sum golden');
  CheckNear(3.5, TableColumnMean(T, 'qty'), 'qty mean golden');

  // Group-by goldens (first-appearance order 1 then 2)
  G := TableGroupBy(T, 'city', 'sales', gaSum);
  CheckCol([1.0, 2.0], G, 'city', 'groupby keys order golden');
  CheckCol([60.0, 20.0], G, 'sales_sum', 'groupby sum golden');
  G := TableGroupBy(T, 'city', 'sales', gaMean);
  CheckCol([20.0, 10.0], G, 'sales_mean', 'groupby mean golden');
  G := TableGroupBy(T, 'city', 'sales', gaMin);
  CheckCol([10.0, 5.0], G, 'sales_min', 'groupby min golden');
  G := TableGroupBy(T, 'city', 'sales', gaMax);
  CheckCol([30.0, 15.0], G, 'sales_max', 'groupby max golden');
  G := TableGroupBy(T, 'city', 'sales', gaCount);
  CheckCol([3.0, 2.0], G, 'sales_count', 'groupby count golden');

  // Sort goldens: Asc sales [5,10,15,20,30,nan]; desc NaN still last
  R := TableSortBy(T, 'sales', True);
  CheckCol([5.0, 10.0, 15.0, 20.0, 30.0, TableNaN], R, 'sales',
    'sort ascending NaN last golden');
  CheckCol([2.0, 1.0, 2.0, 1.0, 1.0, 2.0], R, 'city',
    'sort ascending rows golden');
  R := TableSortBy(T, 'sales', False);
  CheckCol([30.0, 20.0, 15.0, 10.0, 5.0, TableNaN], R, 'sales',
    'sort descending NaN last golden');

  // Filter (qty >= 3 -> rows 2,3,4,5)
  R := TableFilterRows(T, [False, False, True, True, True, True]);
  Check(TableRowCount(R) = 4, 'filter row count golden');
  CheckCol([2.0, 1.0, 2.0, 2.0], R, 'city', 'filter rows golden');

  // Head / select / drop / rename
  R := TableHead(T, 2);
  CheckCol([1.0, 1.0], R, 'city', 'head golden');
  R := TableHead(T, 100);
  Check(TableRowCount(R) = 6, 'head beyond rows clamps');
  R := TableSelectColumns(T, ['qty', 'city']);
  Check((TableColumnName(R, 0) = 'qty') and
    (TableColumnName(R, 1) = 'city'), 'select columns order');
  TableDropColumn(T, 'per_qty');
  Check(TableColumnCount(T) = 3, 'drop column');
  TableRenameColumn(T, 'qty', 'quantity');
  Check(TableFindColumn(T, 'quantity') = 2, 'rename column');
  TableRenameColumn(T, 'quantity', 'qty');

  // AddRow / scalar column
  TableAddRow(T, [3.0, 40.0, 1.0]);
  Check(TableRowCount(T) = 7, 'add row count');
  CheckNear(40.0, TableGet(T, 6, 'sales'), 'add row value golden');
  TableAddColumnScalar(T, 'flag', 1.0);
  CheckCol([1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0], T, 'flag',
    'scalar column golden');
  Raised := False;
  try
    TableAddRow(T, [1.0, 2.0]);
  except
    on E: ETableError do
      Raised := True;
  end;
  Check(Raised, 'add row wrong width raises');

  // NDArray round-trip
  A := TableToNDArray(TableHead(T, 2));
  Check((NDArrayShapeDim(A, 0) = 2) and (NDArrayShapeDim(A, 1) = 4),
    'to ndaray shape golden');
  CheckNear(20.0, NDArrayGet(A, [1, 1]), 'to ndaray value golden');
  R := TableFromNDArray(A, ['c1', 'c2', 'c3', 'c4']);
  CheckCol([10.0, 20.0], R, 'c2', 'from ndaray column golden');

  // Copy independence
  R := TableCopy(T);
  TableSet(R, 0, 'sales', 999.0);
  CheckNear(10.0, TableGet(T, 0, 'sales'), 'table copy is deep');

  // All-NaN reduction raises
  TableAddColumn(T, 'allnan', [TableNaN, TableNaN, TableNaN, TableNaN,
    TableNaN, TableNaN, TableNaN]);
  Raised := False;
  try
    TableColumnMean(T, 'allnan');
  except
    on E: ETableError do
      Raised := True;
  end;
  Check(Raised, 'mean of all-NaN raises');
  CheckNear(0.0, TableColumnSum(T, 'allnan'),
    'sum of all-NaN is 0 golden');

  // ---- String columns (goldens from pure-Python reference, 2026-12-10) ----
  L := TableCreate;
  TableAddColumn(L, 'id', [1.0, 2.0, 3.0, 4.0]);
  SetLength(SArr, 4);
  SArr[0] := 'eng'; SArr[1] := 'sales'; SArr[2] := 'eng'; SArr[3] := 'hr';
  TableAddStringColumn(L, 'dept', SArr);
  TableAddColumn(L, 'salary', [100.0, 90.0, 110.0, 80.0]);
  SetLength(SArr, 4);
  SArr[0] := 'Ada'; SArr[1] := 'Bob'; SArr[2] := 'Cy'; SArr[3] := 'Dee';
  TableAddStringColumn(L, 'person', SArr);
  Check(TableColumnCount(L) = 4, 'string fixture column count');
  Check(TableRowCount(L) = 4, 'string fixture row count');
  Check(TableColumnKindOf(L, 'dept') = tckString, 'dept is string kind');
  Check(TableColumnKindOf(L, 'id') = tckFloat, 'id is float kind');
  Check(TableGetString(L, 1, 'person') = 'Bob', 'string get golden');
  TableSetString(L, 1, 'person', 'Bobby');
  Check(TableGetString(L, 1, 'person') = 'Bobby', 'string set golden');
  TableSetString(L, 1, 'person', 'Bob');

  // String sort descending is stable and lexicographic
  R := TableSortBy(L, 'person', False);
  CheckStrCol(['Dee', 'Cy', 'Bob', 'Ada'], R, 'person',
    'string sort desc golden');
  CheckCol([4.0, 3.0, 2.0, 1.0], R, 'id', 'string sort carries rows');

  // Filter copies string and numeric columns
  SetLength(Mask, 4);
  Mask[0] := True; Mask[1] := False; Mask[2] := True; Mask[3] := True;
  R := TableFilterRows(L, Mask);
  CheckCol([1.0, 3.0, 4.0], R, 'id', 'string filter ids golden');
  CheckStrCol(['Ada', 'Cy', 'Dee'], R, 'person',
    'string filter persons golden');

  // Select and head preserve string columns
  R := TableSelectColumns(L, ['person', 'id']);
  Check((TableColumnCount(R) = 2) and
    (TableColumnKindOf(R, 'person') = tckString), 'select string column');
  R := TableHead(L, 2);
  CheckStrCol(['Ada', 'Bob'], R, 'person', 'string head golden');

  // Numeric-only operations reject string columns
  Raised := False;
  try
    TableColumnValues(L, 'dept');
  except
    on E: ETableError do
      Raised := True;
  end;
  Check(Raised, 'numeric values on string column raises');
  Raised := False;
  try
    TableGetString(L, 0, 'id');
  except
    on E: ETableError do
      Raised := True;
  end;
  Check(Raised, 'string get on numeric column raises');
  Raised := False;
  try
    TableToNDArray(L);
  except
    on E: ETableError do
      Raised := True;
  end;
  Check(Raised, 'to ndarray with string column raises');
  Raised := False;
  try
    TableAddRow(L, [5.0, 6.0, 7.0, 8.0]);
  except
    on E: ETableError do
      Raised := True;
  end;
  Check(Raised, 'float row into string table raises');

  // ---- Join (goldens from pure-Python reference, 2026-12-10) ----
  J := TableCreate;
  SetLength(SArr, 3);
  SArr[0] := 'eng'; SArr[1] := 'sales'; SArr[2] := 'ops';
  TableAddStringColumn(J, 'dept', SArr);
  SetLength(SArr, 3);
  SArr[0] := 'Grace'; SArr[1] := 'Lin'; SArr[2] := 'Ravi';
  TableAddStringColumn(J, 'lead', SArr);
  TableAddColumn(J, 'bonus', [10.0, 20.0, 30.0]);
  TableAddColumn(J, 'salary', [1000.0, 2000.0, 3000.0]);

  R := TableJoin(L, J, 'dept', 'dept', jkInner);
  Check(TableColumnCount(R) = 7, 'inner join column count');
  Check(TableRowCount(R) = 3, 'inner join row count');
  CheckCol([1.0, 2.0, 3.0], R, 'id', 'inner join ids golden');
  CheckStrCol(['eng', 'sales', 'eng'], R, 'dept',
    'inner join dept golden');
  CheckStrCol(['Grace', 'Lin', 'Grace'], R, 'lead',
    'inner join lead golden');
  CheckCol([10.0, 20.0, 10.0], R, 'bonus', 'inner join bonus golden');
  CheckCol([1000.0, 2000.0, 1000.0], R, 'salary_right',
    'inner join duplicate suffix golden');
  Check(TableColumnName(R, 6) = 'salary_right',
    'duplicate right name gains suffix');

  R := TableJoin(L, J, 'dept', 'dept', jkLeft);
  Check(TableRowCount(R) = 4, 'left join row count');
  CheckCol([1.0, 2.0, 3.0, 4.0], R, 'id', 'left join ids golden');
  CheckStrCol(['Grace', 'Lin', 'Grace', ''], R, 'lead',
    'left join lead golden');
  CheckCol([10.0, 20.0, 10.0, TableNaN], R, 'bonus',
    'left join bonus golden');
  CheckCol([1000.0, 2000.0, 1000.0, TableNaN], R, 'salary_right',
    'left join missing numeric golden');
  Check((TableRowCount(TableJoin(L, J, 'dept', 'dept', jkInner)) = 3),
    'inner join drops unmatched golden');

  RunGoldens;
  TestOwnRules;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
