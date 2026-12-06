program test_tp_tables;

{ Console test runner for the tp_tables unit (Turbo Pascal).
  Goldens mirror the Python reference run used by the FPC Tables
  tests. Build: fpc tp_ndarray.pas, tp_mathx.pas, tp_tables.pas,
  then this test. Exits 0 on success, 1 on failure. }

{$mode tp}

uses tp_ndarray, tp_mathx, tp_tables;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  T, R: tp_Table;
  Col: tp_NdVal;
  Flat: tp_FlatData;
  Mask: tp_BoolArray;
  Names: tp_NameList;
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

procedure MakeCol(var C: tp_NdVal;
  const Vals: array of Double; N: Integer);
var
  I: Integer;
begin
  tp_NDInit(C, N, 0, 0);
  for I := 0 to N - 1 do
    C.Data[I] := Vals[I];
end;

procedure CheckCol(var X: tp_Table; Name: string;
  const Expected: array of Double; N: Integer; Msg: TMsg);
var
  C: tp_NdVal;
  I: Integer;
  Good: Boolean;
begin
  Good := tp_TableColumnValues(X, Name, C);
  Good := Good and (tp_NDSize(C) = N);
  if Good then
    for I := 0 to N - 1 do
    begin
      if tp_IsNan(Expected[I]) then
      begin
        if not tp_IsNan(C.Data[I]) then
          Good := False;
      end
      else if tp_IsNan(C.Data[I]) then
        Good := False
      else if tp_Fabs(C.Data[I] - Expected[I]) > 1.0E-12 then
        Good := False;
    end;
  Check(Good, Msg);
end;

begin
  PassCount := 0;
  FailCount := 0;

  tp_TableInit(T);
  Check(tp_TableColumnCount(T) = 0, 'empty columns');
  Check(tp_TableRowCount(T) = 0, 'empty rows');

  MakeCol(Col, [1.0, 1.0, 2.0, 1.0, 2.0, 2.0], 6);
  Check(tp_TableAddColumn(T, 'city', Col), 'add city');
  Check(tp_TableRowCount(T) = 6, 'first column sets rows golden');
  MakeCol(Col, [10.0, 20.0, 5.0, 30.0, 15.0, 0.0], 6);
  Col.Data[5] := tp_NaN;
  Check(tp_TableAddColumn(T, 'sales', Col), 'add sales');
  MakeCol(Col, [1.0, 2.0, 3.0, 4.0, 5.0, 6.0], 6);
  Check(tp_TableAddColumn(T, 'qty', Col), 'add qty');
  Check(tp_TableColumnCount(T) = 3, 'column count');
  Check(tp_TableFindColumn(T, 'sales') = 1, 'find column golden');
  Check(tp_TableFindColumn(T, 'nope') = -1, 'find missing golden');

  Check(not tp_TableAddColumn(T, 'sales', Col), 'duplicate fails');
  Check(tp_TLastError = tp_TErrDuplicate, 'duplicate error code');
  MakeCol(Col, [1.0, 2.0], 2);
  Check(not tp_TableAddColumn(T, 'bad', Col), 'length mismatch fails');

  Check(tp_TableGet(T, 3, 'sales', V), 'get ok');
  CheckNear(30.0, V, 'get cell golden');
  Check(tp_TableSet(T, 3, 'sales', 31.0), 'set ok');
  tp_TableSet(T, 3, 'sales', 30.0);

  CheckNear(80.0, tp_TableColumnSum(T, 'sales'), 'sum golden');
  CheckNear(16.0, tp_TableColumnMean(T, 'sales'), 'mean golden');
  CheckNear(5.0, tp_TableColumnMin(T, 'sales'), 'min golden');
  CheckNear(30.0, tp_TableColumnMax(T, 'sales'), 'max golden');
  Check(tp_TableColumnCountNonNaN(T, 'sales') = 5, 'count non-nan golden');

  Check(tp_TableAddComputedColumn(T, 'per_qty', 'sales', 'qty', 3),
    'computed ok');
  CheckCol(T, 'per_qty', [10.0, 10.0, 1.6666666666666667, 7.5, 3.0, tp_NaN],
    6, 'computed golden');

  Check(tp_TableGroupBy(T, 'city', 'sales', tp_AggSum, R), 'groupby sum ok');
  CheckCol(R, 'city', [1.0, 2.0], 2, 'groupby keys golden');
  CheckCol(R, 'sales_sum', [60.0, 20.0], 2, 'groupby sum golden');
  Check(tp_TableGroupBy(T, 'city', 'sales', tp_AggMean, R), 'groupby mean ok');
  CheckCol(R, 'sales_mean', [20.0, 10.0], 2, 'groupby mean golden');
  Check(tp_TableGroupBy(T, 'city', 'sales', tp_AggCount, R),
    'groupby count ok');
  CheckCol(R, 'sales_count', [3.0, 2.0], 2, 'groupby count golden');

  Check(tp_TableSortBy(T, 'sales', True, R), 'sort asc ok');
  CheckCol(R, 'sales', [5.0, 10.0, 15.0, 20.0, 30.0, tp_NaN], 6,
    'sort asc NaN last golden');
  CheckCol(R, 'city', [2.0, 1.0, 2.0, 1.0, 1.0, 2.0], 6,
    'sort asc rows golden');
  Check(tp_TableSortBy(T, 'sales', False, R), 'sort desc ok');
  CheckCol(R, 'sales', [30.0, 20.0, 15.0, 10.0, 5.0, tp_NaN], 6,
    'sort desc NaN last golden');

  Mask[0] := False;
  Mask[1] := False;
  Mask[2] := True;
  Mask[3] := True;
  Mask[4] := True;
  Mask[5] := True;
  Check(tp_TableFilterRows(T, Mask, R), 'filter ok');
  Check(tp_TableRowCount(R) = 4, 'filter rows golden');
  CheckCol(R, 'city', [2.0, 1.0, 2.0, 2.0], 4, 'filter values golden');

  Check(tp_TableHead(T, 2, R), 'head ok');
  CheckCol(R, 'city', [1.0, 1.0], 2, 'head golden');

  Names.Count := 2;
  Names.Names[0] := 'qty';
  Names.Names[1] := 'city';
  Check(tp_TableSelectColumns(T, Names, R), 'select ok');
  tp_TableColumnName(R, 0, Names.Names[0]);
  Check(Names.Names[0] = 'qty', 'select order golden');

  Check(tp_TableDropColumn(T, 'per_qty'), 'drop ok');
  Check(tp_TableColumnCount(T) = 3, 'drop count golden');
  Check(tp_TableRenameColumn(T, 'qty', 'quantity'), 'rename ok');
  Check(tp_TableFindColumn(T, 'quantity') = 2, 'rename golden');
  Check(tp_TableRenameColumn(T, 'quantity', 'qty'), 'rename back ok');

  Flat.Count := 3;
  Flat.Data[0] := 3.0;
  Flat.Data[1] := 40.0;
  Flat.Data[2] := 1.0;
  Check(tp_TableAddRow(T, Flat), 'add row ok');
  Check(tp_TableRowCount(T) = 7, 'add row count golden');
  Check(tp_TableGet(T, 6, 'sales', V), 'get row7 ok');
  CheckNear(40.0, V, 'add row value golden');
  Check(tp_TableAddColumnScalar(T, 'flag', 1.0), 'scalar column ok');
  CheckCol(T, 'flag', [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0], 7,
    'scalar column golden');

  { NDArray round trip on head }
  Check(tp_TableHead(T, 2, R), 'head for nd ok');
  Check(tp_TableToNDArray(R, Col), 'to nd ok');
  Check((tp_NDShapeDim(Col, 0) = 2) and (tp_NDShapeDim(Col, 1) = 4),
    'to nd shape golden');
  CheckNear(20.0, tp_NDGet3(Col, 1, 1, 0), 'to nd value golden');
  Names.Count := 4;
  Names.Names[0] := 'c1';
  Names.Names[1] := 'c2';
  Names.Names[2] := 'c3';
  Names.Names[3] := 'c4';
  Check(tp_TableFromNDArray(Col, Names, R), 'from nd ok');
  CheckCol(R, 'c2', [10.0, 20.0], 2, 'from nd column golden');

  { Copy independence }
  tp_TableCopy(T, R);
  Check(tp_TableSet(R, 0, 'sales', 999.0), 'set copy ok');
  Check(tp_TableGet(T, 0, 'sales', V), 'get orig ok');
  CheckNear(10.0, V, 'copy deep golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
