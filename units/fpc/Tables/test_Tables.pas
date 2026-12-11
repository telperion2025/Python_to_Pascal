program test_Tables;

{ Console test runner for the Tables unit.
  Goldens from a real Python 3 reference run on 2026-12-06 (pure
  Python implementation of the stated pandas-shaped semantics).
  Build: fpc -Fu../HashMap -Fu../NDArray Tables.pas, then test.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, HashMap, NDArray, Tables;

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

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
