program test_lisa_tables;

{ Console test runner for the lisa_tables unit (Lisa Pascal).
  Goldens mirror the Python reference run used by the FPC Tables
  tests. NOT built in the verification environment (no Lisa
  toolchain); kept for the target. Exits 0 on success,
  1 on failure. }


uses lisa_ndarray, lisa_mathx, lisa_tables;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  T, R: lisa_Table;
  Col: lisa_NdVal;
  Flat: lisa_FlatData;
  Mask: lisa_BoolArray;
  Names: lisa_NameList;
  V: Double;
  I: Integer;
  Ok: Boolean;

procedure Check(Cond: Boolean; Msg: TMsg);
begin
  if Cond then
    PassCount := PassCount + 1
  else
  begin
    FailCount := FailCount + 1;
    WriteLn('FAIL: ', Msg);
  end;
end;

procedure CheckNear(Expected, Actual: Double; Msg: TMsg);
var
  Diff: Double;
begin
  Diff := Expected - Actual;
  if Diff < 0.0 then
    Diff := -Diff;
  Check(Diff <= 1.0E-12, Msg);
end;

procedure MakeCol(var C: lisa_NdVal;
  const Vals: array of Double; N: Integer);
var
  I: Integer;
begin
  lisa_NDInit(C, N, 0, 0);
  for I := 0 to N - 1 do
    C.Data[I] := Vals[I];
end;

procedure CheckCol(var X: lisa_Table; Name: string;
  const Expected: array of Double; N: Integer; Msg: TMsg);
var
  C: lisa_NdVal;
  I: Integer;
  Good: Boolean;
begin
  Good := lisa_TableColumnValues(X, Name, C);
  Good := Good and (lisa_NDSize(C) = N);
  if Good then
    for I := 0 to N - 1 do
    begin
      if lisa_IsNan(Expected[I]) then
      begin
        if not lisa_IsNan(C.Data[I]) then
          Good := False;
      end
      else if lisa_IsNan(C.Data[I]) then
        Good := False
      else if lisa_Fabs(C.Data[I] - Expected[I]) > 1.0E-12 then
        Good := False;
    end;
  Check(Good, Msg);
end;

begin
  PassCount := 0;
  FailCount := 0;

  lisa_TableInit(T);
  Check(lisa_TableColumnCount(T) = 0, 'empty columns');
  Check(lisa_TableRowCount(T) = 0, 'empty rows');

  MakeCol(Col, [1.0, 1.0, 2.0, 1.0, 2.0, 2.0], 6);
  Check(lisa_TableAddColumn(T, 'city', Col), 'add city');
  Check(lisa_TableRowCount(T) = 6, 'first column sets rows golden');
  MakeCol(Col, [10.0, 20.0, 5.0, 30.0, 15.0, 0.0], 6);
  Col.Data[5] := lisa_NaN;
  Check(lisa_TableAddColumn(T, 'sales', Col), 'add sales');
  MakeCol(Col, [1.0, 2.0, 3.0, 4.0, 5.0, 6.0], 6);
  Check(lisa_TableAddColumn(T, 'qty', Col), 'add qty');
  Check(lisa_TableColumnCount(T) = 3, 'column count');
  Check(lisa_TableFindColumn(T, 'sales') = 1, 'find column golden');
  Check(lisa_TableFindColumn(T, 'nope') = -1, 'find missing golden');

  Check(not lisa_TableAddColumn(T, 'sales', Col), 'duplicate fails');
  Check(lisa_TLastError = lisa_TErrDuplicate, 'duplicate error code');
  MakeCol(Col, [1.0, 2.0], 2);
  Check(not lisa_TableAddColumn(T, 'bad', Col), 'length mismatch fails');

  Check(lisa_TableGet(T, 3, 'sales', V), 'get ok');
  CheckNear(30.0, V, 'get cell golden');
  Check(lisa_TableSet(T, 3, 'sales', 31.0), 'set ok');
  lisa_TableSet(T, 3, 'sales', 30.0);

  CheckNear(80.0, lisa_TableColumnSum(T, 'sales'), 'sum golden');
  CheckNear(16.0, lisa_TableColumnMean(T, 'sales'), 'mean golden');
  CheckNear(5.0, lisa_TableColumnMin(T, 'sales'), 'min golden');
  CheckNear(30.0, lisa_TableColumnMax(T, 'sales'), 'max golden');
  Check(lisa_TableColumnCountNonNaN(T, 'sales') = 5, 'count non-nan golden');

  Check(lisa_TableAddComputedColumn(T, 'per_qty', 'sales', 'qty', 3),
    'computed ok');
  CheckCol(T, 'per_qty', [10.0, 10.0, 1.6666666666666667, 7.5, 3.0, lisa_NaN],
    6, 'computed golden');

  Check(lisa_TableGroupBy(T, 'city', 'sales', lisa_AggSum, R), 'groupby sum ok');
  CheckCol(R, 'city', [1.0, 2.0], 2, 'groupby keys golden');
  CheckCol(R, 'sales_sum', [60.0, 20.0], 2, 'groupby sum golden');
  Check(lisa_TableGroupBy(T, 'city', 'sales', lisa_AggMean, R), 'groupby mean ok');
  CheckCol(R, 'sales_mean', [20.0, 10.0], 2, 'groupby mean golden');
  Check(lisa_TableGroupBy(T, 'city', 'sales', lisa_AggCount, R),
    'groupby count ok');
  CheckCol(R, 'sales_count', [3.0, 2.0], 2, 'groupby count golden');

  Check(lisa_TableSortBy(T, 'sales', True, R), 'sort asc ok');
  CheckCol(R, 'sales', [5.0, 10.0, 15.0, 20.0, 30.0, lisa_NaN], 6,
    'sort asc NaN last golden');
  CheckCol(R, 'city', [2.0, 1.0, 2.0, 1.0, 1.0, 2.0], 6,
    'sort asc rows golden');
  Check(lisa_TableSortBy(T, 'sales', False, R), 'sort desc ok');
  CheckCol(R, 'sales', [30.0, 20.0, 15.0, 10.0, 5.0, lisa_NaN], 6,
    'sort desc NaN last golden');

  Mask[0] := False;
  Mask[1] := False;
  Mask[2] := True;
  Mask[3] := True;
  Mask[4] := True;
  Mask[5] := True;
  Check(lisa_TableFilterRows(T, Mask, R), 'filter ok');
  Check(lisa_TableRowCount(R) = 4, 'filter rows golden');
  CheckCol(R, 'city', [2.0, 1.0, 2.0, 2.0], 4, 'filter values golden');

  Check(lisa_TableHead(T, 2, R), 'head ok');
  CheckCol(R, 'city', [1.0, 1.0], 2, 'head golden');

  Names.Count := 2;
  Names.Names[0] := 'qty';
  Names.Names[1] := 'city';
  Check(lisa_TableSelectColumns(T, Names, R), 'select ok');
  lisa_TableColumnName(R, 0, Names.Names[0]);
  Check(Names.Names[0] = 'qty', 'select order golden');

  Check(lisa_TableDropColumn(T, 'per_qty'), 'drop ok');
  Check(lisa_TableColumnCount(T) = 3, 'drop count golden');
  Check(lisa_TableRenameColumn(T, 'qty', 'quantity'), 'rename ok');
  Check(lisa_TableFindColumn(T, 'quantity') = 2, 'rename golden');
  Check(lisa_TableRenameColumn(T, 'quantity', 'qty'), 'rename back ok');

  Flat.Count := 3;
  Flat.Data[0] := 3.0;
  Flat.Data[1] := 40.0;
  Flat.Data[2] := 1.0;
  Check(lisa_TableAddRow(T, Flat), 'add row ok');
  Check(lisa_TableRowCount(T) = 7, 'add row count golden');
  Check(lisa_TableGet(T, 6, 'sales', V), 'get row7 ok');
  CheckNear(40.0, V, 'add row value golden');
  Check(lisa_TableAddColumnScalar(T, 'flag', 1.0), 'scalar column ok');
  CheckCol(T, 'flag', [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0], 7,
    'scalar column golden');

  { NDArray round trip on head }
  Check(lisa_TableHead(T, 2, R), 'head for nd ok');
  Check(lisa_TableToNDArray(R, Col), 'to nd ok');
  Check((lisa_NDShapeDim(Col, 0) = 2) and (lisa_NDShapeDim(Col, 1) = 4),
    'to nd shape golden');
  CheckNear(20.0, lisa_NDGet3(Col, 1, 1, 0), 'to nd value golden');
  Names.Count := 4;
  Names.Names[0] := 'c1';
  Names.Names[1] := 'c2';
  Names.Names[2] := 'c3';
  Names.Names[3] := 'c4';
  Check(lisa_TableFromNDArray(Col, Names, R), 'from nd ok');
  CheckCol(R, 'c2', [10.0, 20.0], 2, 'from nd column golden');

  { Copy independence }
  lisa_TableCopy(T, R);
  Check(lisa_TableSet(R, 0, 'sales', 999.0), 'set copy ok');
  Check(lisa_TableGet(T, 0, 'sales', V), 'get orig ok');
  CheckNear(10.0, V, 'copy deep golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
