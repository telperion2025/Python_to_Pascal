unit Tables;

{ Tables - column-oriented table / DataFrame core (own infrastructure, M10).

  The Tables/DataFrame core of PLAN M10: named Double columns sharing
  a row count, built for group-by aggregation. Semantics follow
  pandas conventions where they are simple to state honestly:
  first-appearance group order, NaN-skipping reductions, NaN group
  keys dropped, NaN sorts last in both directions, stable row sort.

  v0.1 scope / documented adaptations:
    - Numeric columns are float64 (Double); missing values are NaN.
      String columns (added 2026-12-10) hold non-null text; a missing
      string appears only as '' on the unmatched side of a left join
      (there is no separate null-string sentinel yet).
    - Column lookup is a linear scan (tables are harness-scale).
    - Record assignment shares column storage (copy-on-write like the
      rest of the stack); TableCopy makes a deep copy.
    - Sort is a stable insertion sort; numeric NaN keys sort last,
      strings sort lexicographically (CompareStr).
    - Join is a single-key inner/left merge, left row order first and
      right match order within it. Right-side duplicate names gain a
      '_right' suffix; the right key column is not repeated.
    - dtypes beyond float/text, indexes/labels and reshape/stack are
      still out of scope.

  Construction goldens and operation goldens in the test runner come
  from real Python 3 reference runs on 2026-12-06 (pure-Python
  implementation of the stated pandas-shaped semantics; pandas itself
  was not installed in the harness environment). String-column and join
  goldens were produced by a pure-Python reference run on 2026-12-10.

  Layers: this unit is portable core over HashMap + NDArray.
  Down-port seams:
    - exceptions -> error codes (raise sites are marked)
    - open arrays -> pointer+count parameters }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, HashMap, NDArray;

type
  ETableError = class(EArgumentException);
  TTableColumnData = array of Double;
  TTableStringData = array of string;
  TTableColumnKind = (tckFloat, tckString);

  TTableColumn = record
    Name: string;
    Kind: TTableColumnKind;
    Data: TTableColumnData;      { tckFloat }
    Text: TTableStringData;      { tckString }
  end;

  TTable = record
    Columns: array of TTableColumn;
    RowCount: Integer;
  end;

  TTableOp = (toAdd, toSub, toMul, toDiv);
  TGroupAgg = (gaSum, gaMean, gaMin, gaMax, gaCount);
  TJoinKind = (jkInner, jkLeft);

{ ---- Special values ---- }
function TableNaN: Double;
function TableIsNaN(V: Double): Boolean;

{ ---- Construction ---- }
function TableCreate: TTable;
procedure TableAddColumn(var T: TTable; const Name: string;
  const Data: TTableColumnData);
procedure TableAddStringColumn(var T: TTable; const Name: string;
  const Data: TTableStringData);
procedure TableAddColumnScalar(var T: TTable; const Name: string;
  Value: Double);
procedure TableAddStringColumnScalar(var T: TTable; const Name: string;
  const Value: string);
procedure TableAddRow(var T: TTable; const Values: array of Double);
procedure TableDropColumn(var T: TTable; const Name: string);
procedure TableRenameColumn(var T: TTable; const OldName, NewName: string);
function TableCopy(const T: TTable): TTable;
function TableToNDArray(const T: TTable): TNDArray;
function TableFromNDArray(const A: TNDArray;
  const Names: array of string): TTable;

{ ---- Shape / access ---- }
function TableColumnCount(const T: TTable): Integer;
function TableRowCount(const T: TTable): Integer;
function TableColumnName(const T: TTable; Index: Integer): string;
function TableColumnKindOf(const T: TTable; const Name: string):
  TTableColumnKind;
function TableFindColumn(const T: TTable; const Name: string): Integer;
function TableGet(const T: TTable; Row: Integer;
  const ColName: string): Double;
function TableGetByIndex(const T: TTable; Row, ColIndex: Integer): Double;
procedure TableSet(var T: TTable; Row: Integer;
  const ColName: string; Value: Double);
function TableColumnValues(const T: TTable;
  const ColName: string): TTableColumnData;
function TableGetString(const T: TTable; Row: Integer;
  const ColName: string): string;
procedure TableSetString(var T: TTable; Row: Integer;
  const ColName, Value: string);
function TableColumnStrings(const T: TTable;
  const ColName: string): TTableStringData;

{ ---- Column operations ---- }
procedure TableAddComputedColumn(var T: TTable; const Name: string;
  const AName, BName: string; Op: TTableOp);
function TableFilterRows(const T: TTable;
  const Mask: array of Boolean): TTable;
function TableSelectColumns(const T: TTable;
  const Names: array of string): TTable;
function TableSortBy(const T: TTable; const ColName: string;
  Ascending: Boolean): TTable;
function TableHead(const T: TTable; N: Integer): TTable;

{ ---- Join ---- }
function TableJoin(const Left, Right: TTable;
  const LeftKey, RightKey: string; Kind: TJoinKind): TTable;

{ ---- Reductions (NaN-skipping) ---- }
function TableColumnSum(const T: TTable; const ColName: string): Double;
function TableColumnMean(const T: TTable; const ColName: string): Double;
function TableColumnMin(const T: TTable; const ColName: string): Double;
function TableColumnMax(const T: TTable; const ColName: string): Double;
function TableColumnCountNonNaN(const T: TTable;
  const ColName: string): Integer;

{ ---- Group-by aggregation ---- }
function TableGroupBy(const T: TTable; const KeyColumn, ValueColumn: string;
  Agg: TGroupAgg): TTable;

implementation

{ ---- Special values ---- }

function TableNaN: Double;
var
  Bits: Int64;
begin
  Bits := Int64($7FF8000000000000);
  Move(Bits, Result, SizeOf(Result));
end;

{ ---- Private helpers ---- }

function IsNaNValue(V: Double): Boolean;
var
  Bits: UInt64;
begin
  { bit test: FPC may trap even V <> V, so never compare NaNs }
  Move(V, Bits, SizeOf(V));
  Result := (((Bits shr 52) and $7FF) = $7FF) and
    ((Bits and $000FFFFFFFFFFFFF) <> 0);
end;

function TableIsNaN(V: Double): Boolean;
begin
  Result := IsNaNValue(V);
end;

procedure ValidateTable(const T: TTable);  { entry point }
var
  I: Integer;
begin
  if T.RowCount < 0 then
    raise ETableError.Create('table row count is negative');
  for I := 0 to High(T.Columns) do
  begin
    if T.Columns[I].Kind = tckString then
    begin
      if Length(T.Columns[I].Text) <> T.RowCount then
        raise ETableError.CreateFmt(
          'string column ''%s'' has %d values but table has %d rows',
          [T.Columns[I].Name, Length(T.Columns[I].Text), T.RowCount]);
    end
    else if Length(T.Columns[I].Data) <> T.RowCount then
      raise ETableError.CreateFmt(
        'column ''%s'' has %d values but table has %d rows',
        [T.Columns[I].Name, Length(T.Columns[I].Data), T.RowCount]);
  end;
end;

function RequireColumn(const T: TTable; const Name: string): Integer;
  { entry point }
begin
  Result := TableFindColumn(T, Name);
  if Result < 0 then
    raise ETableError.CreateFmt('no column named ''%s''', [Name]);
end;

procedure CheckRow(const T: TTable; Row: Integer);  { entry point }
begin
  if (Row < 0) or (Row >= T.RowCount) then
    raise ETableError.CreateFmt(
      'row %d out of range (0..%d)', [Row, T.RowCount - 1]);
end;

function CopyColumnData(const Src: TTableColumnData): TTableColumnData;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Src));
  for I := 0 to High(Src) do
    Result[I] := Src[I];
end;

function CopyStringData(const Src: TTableStringData): TTableStringData;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Src));
  for I := 0 to High(Src) do
    Result[I] := Src[I];
end;

procedure RequireNumericColumn(const T: TTable; Idx: Integer);  { entry }
begin
  if T.Columns[Idx].Kind <> tckFloat then
    raise ETableError.CreateFmt(
      'column ''%s'' is not numeric', [T.Columns[Idx].Name]);
end;

procedure RequireStringColumn(const T: TTable; Idx: Integer);  { entry }
begin
  if T.Columns[Idx].Kind <> tckString then
    raise ETableError.CreateFmt(
      'column ''%s'' is not a string column', [T.Columns[Idx].Name]);
end;

procedure AppendColumn(var T: TTable; const Name: string;
  const Data: TTableColumnData);
begin
  ValidateTable(T);
  if TableFindColumn(T, Name) >= 0 then
    raise ETableError.CreateFmt('duplicate column name ''%s''', [Name]);
  if Length(T.Columns) = 0 then
    T.RowCount := Length(Data)
  else if Length(Data) <> T.RowCount then
    raise ETableError.CreateFmt(
      'column ''%s'' has %d values but table has %d rows',
      [Name, Length(Data), T.RowCount]);
  SetLength(T.Columns, Length(T.Columns) + 1);
  T.Columns[High(T.Columns)].Name := Name;
  T.Columns[High(T.Columns)].Kind := tckFloat;
  T.Columns[High(T.Columns)].Data := CopyColumnData(Data);
  T.Columns[High(T.Columns)].Text := nil;
end;

procedure AppendStringColumn(var T: TTable; const Name: string;
  const Data: TTableStringData);
begin
  ValidateTable(T);
  if TableFindColumn(T, Name) >= 0 then
    raise ETableError.CreateFmt('duplicate column name ''%s''', [Name]);
  if Length(T.Columns) = 0 then
    T.RowCount := Length(Data)
  else if Length(Data) <> T.RowCount then
    raise ETableError.CreateFmt(
      'column ''%s'' has %d values but table has %d rows',
      [Name, Length(Data), T.RowCount]);
  SetLength(T.Columns, Length(T.Columns) + 1);
  T.Columns[High(T.Columns)].Name := Name;
  T.Columns[High(T.Columns)].Kind := tckString;
  T.Columns[High(T.Columns)].Data := nil;
  T.Columns[High(T.Columns)].Text := CopyStringData(Data);
end;

{ ---- Construction ---- }

function TableCreate: TTable;
begin
  Result.Columns := nil;
  Result.RowCount := 0;
end;

procedure TableAddColumn(var T: TTable; const Name: string;
  const Data: TTableColumnData);
begin
  AppendColumn(T, Name, Data);
end;

procedure TableAddStringColumn(var T: TTable; const Name: string;
  const Data: TTableStringData);
begin
  AppendStringColumn(T, Name, Data);
end;

procedure TableAddColumnScalar(var T: TTable; const Name: string;
  Value: Double);
var
  Data: TTableColumnData = nil;
  I: Integer;
begin
  SetLength(Data, T.RowCount);
  for I := 0 to High(Data) do
    Data[I] := Value;
  AppendColumn(T, Name, Data);
end;

procedure TableAddStringColumnScalar(var T: TTable; const Name: string;
  const Value: string);
var
  Data: TTableStringData = nil;
  I: Integer;
begin
  SetLength(Data, T.RowCount);
  for I := 0 to High(Data) do
    Data[I] := Value;
  AppendStringColumn(T, Name, Data);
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
    if T.Columns[C].Kind <> tckFloat then
      raise ETableError.Create(
        'cannot add a float row to a table with string columns');
  for C := 0 to High(T.Columns) do
  begin
    SetLength(T.Columns[C].Data, Length(T.Columns[C].Data) + 1);
    T.Columns[C].Data[High(T.Columns[C].Data)] := Values[C];
  end;
  Inc(T.RowCount);
end;

procedure TableDropColumn(var T: TTable; const Name: string);
var
  Idx, I: Integer;
begin
  ValidateTable(T);
  Idx := RequireColumn(T, Name);
  for I := Idx to High(T.Columns) - 1 do
    T.Columns[I] := T.Columns[I + 1];
  SetLength(T.Columns, Length(T.Columns) - 1);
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
  T.Columns[Idx].Name := NewName;
end;

function TableCopy(const T: TTable): TTable;
var
  C: Integer;
begin
  ValidateTable(T);
  Result.Columns := nil;
  SetLength(Result.Columns, Length(T.Columns));
  for C := 0 to High(T.Columns) do
  begin
    Result.Columns[C].Name := T.Columns[C].Name;
    Result.Columns[C].Kind := T.Columns[C].Kind;
    if T.Columns[C].Kind = tckString then
    begin
      Result.Columns[C].Data := nil;
      Result.Columns[C].Text := CopyStringData(T.Columns[C].Text);
    end
    else
    begin
      Result.Columns[C].Data := CopyColumnData(T.Columns[C].Data);
      Result.Columns[C].Text := nil;
    end;
  end;
  Result.RowCount := T.RowCount;
end;

function TableToNDArray(const T: TTable): TNDArray;
var
  R, C: Integer;
  Flat: TTableColumnData = nil;
begin
  ValidateTable(T);
  for C := 0 to High(T.Columns) do
    RequireNumericColumn(T, C);
  Flat := nil;
  SetLength(Flat, T.RowCount * Length(T.Columns));
  for R := 0 to T.RowCount - 1 do
    for C := 0 to High(T.Columns) do
      Flat[R * Length(T.Columns) + C] := T.Columns[C].Data[R];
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

function TableColumnKindOf(const T: TTable; const Name: string):
  TTableColumnKind;
begin
  ValidateTable(T);
  Result := T.Columns[RequireColumn(T, Name)].Kind;
end;

function TableFindColumn(const T: TTable; const Name: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(T.Columns) do
    if T.Columns[I].Name = Name then
    begin
      Result := I;
      Exit;
    end;
end;

function TableGetByIndex(const T: TTable; Row, ColIndex: Integer): Double;
begin
  ValidateTable(T);
  CheckRow(T, Row);
  if (ColIndex < 0) or (ColIndex > High(T.Columns)) then
    raise ETableError.CreateFmt(
      'column index %d out of range', [ColIndex]);
  RequireNumericColumn(T, ColIndex);
  Result := T.Columns[ColIndex].Data[Row];
end;

function TableGet(const T: TTable; Row: Integer;
  const ColName: string): Double;
begin
  ValidateTable(T);
  Result := TableGetByIndex(T, Row, RequireColumn(T, ColName));
end;

procedure TableSet(var T: TTable; Row: Integer;
  const ColName: string; Value: Double);
var
  Idx: Integer;
begin
  ValidateTable(T);
  CheckRow(T, Row);
  Idx := RequireColumn(T, ColName);
  RequireNumericColumn(T, Idx);
  T.Columns[Idx].Data[Row] := Value;
end;

function TableColumnValues(const T: TTable;
  const ColName: string): TTableColumnData;
var
  Idx: Integer;
begin
  ValidateTable(T);
  Idx := RequireColumn(T, ColName);
  RequireNumericColumn(T, Idx);
  Result := CopyColumnData(T.Columns[Idx].Data);
end;

function TableGetString(const T: TTable; Row: Integer;
  const ColName: string): string;
var
  Idx: Integer;
begin
  ValidateTable(T);
  CheckRow(T, Row);
  Idx := RequireColumn(T, ColName);
  RequireStringColumn(T, Idx);
  Result := T.Columns[Idx].Text[Row];
end;

procedure TableSetString(var T: TTable; Row: Integer;
  const ColName, Value: string);
var
  Idx: Integer;
begin
  ValidateTable(T);
  CheckRow(T, Row);
  Idx := RequireColumn(T, ColName);
  RequireStringColumn(T, Idx);
  T.Columns[Idx].Text[Row] := Value;
end;

function TableColumnStrings(const T: TTable;
  const ColName: string): TTableStringData;
var
  Idx: Integer;
begin
  ValidateTable(T);
  Idx := RequireColumn(T, ColName);
  RequireStringColumn(T, Idx);
  Result := CopyStringData(T.Columns[Idx].Text);
end;

{ ---- Column operations ---- }

procedure TableAddComputedColumn(var T: TTable; const Name: string;
  const AName, BName: string; Op: TTableOp);
var
  ACol, BCol: Integer;
  Data: TTableColumnData = nil;
  R: Integer;
  AV, BV: Double;
begin
  ValidateTable(T);
  ACol := RequireColumn(T, AName);
  BCol := RequireColumn(T, BName);
  RequireNumericColumn(T, ACol);
  RequireNumericColumn(T, BCol);
  SetLength(Data, T.RowCount);
  for R := 0 to T.RowCount - 1 do
  begin
    AV := T.Columns[ACol].Data[R];
    BV := T.Columns[BCol].Data[R];
    case Op of
      toAdd: Data[R] := AV + BV;
      toSub: Data[R] := AV - BV;
      toMul: Data[R] := AV * BV;
      toDiv: Data[R] := AV / BV;
    end;
  end;
  AppendColumn(T, Name, Data);
end;

function TableFilterRows(const T: TTable;
  const Mask: array of Boolean): TTable;
var
  R, C, Sel, Count: Integer;
  ColData: TTableColumnData = nil;
  StrData: TTableStringData = nil;
begin
  ValidateTable(T);
  if Length(Mask) <> T.RowCount then
    raise ETableError.CreateFmt(
      'mask has %d entries but table has %d rows',
      [Length(Mask), T.RowCount]);
  Count := 0;
  for R := 0 to T.RowCount - 1 do
    if Mask[R] then
      Inc(Count);
  Result := TableCreate;
  for C := 0 to High(T.Columns) do
  begin
    if T.Columns[C].Kind = tckString then
    begin
      StrData := nil;
      SetLength(StrData, Count);
      Sel := 0;
      for R := 0 to T.RowCount - 1 do
        if Mask[R] then
        begin
          StrData[Sel] := T.Columns[C].Text[R];
          Inc(Sel);
        end;
      AppendStringColumn(Result, T.Columns[C].Name, StrData);
    end
    else
    begin
      ColData := nil;
      SetLength(ColData, Count);
      Sel := 0;
      for R := 0 to T.RowCount - 1 do
        if Mask[R] then
        begin
          ColData[Sel] := T.Columns[C].Data[R];
          Inc(Sel);
        end;
      AppendColumn(Result, T.Columns[C].Name, ColData);
    end;
  end;
  if Length(T.Columns) = 0 then
    Result.RowCount := Count;
end;

function TableSelectColumns(const T: TTable;
  const Names: array of string): TTable;
var
  I, Idx: Integer;
begin
  ValidateTable(T);
  Result := TableCreate;
  for I := 0 to High(Names) do
  begin
    Idx := RequireColumn(T, Names[I]);
    if T.Columns[Idx].Kind = tckString then
      AppendStringColumn(Result, Names[I], T.Columns[Idx].Text)
    else
      AppendColumn(Result, Names[I], T.Columns[Idx].Data);
  end;
  if Length(Names) = 0 then
    Result.RowCount := T.RowCount;
end;

function TableSortBy(const T: TTable; const ColName: string;
  Ascending: Boolean): TTable;
var
  KeyCol: Integer;
  Order: array of Integer;
  R, C, I, J, KeyRow: Integer;
  AVal, BVal: Double;
  AStr, BStr: string;
  Less: Boolean;
  ColData: TTableColumnData = nil;
  StrData: TTableStringData = nil;
begin
  ValidateTable(T);
  KeyCol := RequireColumn(T, ColName);
  Order := nil;
  SetLength(Order, T.RowCount);
  for R := 0 to T.RowCount - 1 do
    Order[R] := R;
  { stable insertion sort; numeric NaN keys always last }
  for I := 1 to T.RowCount - 1 do
  begin
    KeyRow := Order[I];
    J := I - 1;
    while J >= 0 do
    begin
      if T.Columns[KeyCol].Kind = tckString then
      begin
        AStr := T.Columns[KeyCol].Text[Order[J]];
        BStr := T.Columns[KeyCol].Text[KeyRow];
        if Ascending then
          Less := CompareStr(BStr, AStr) < 0
        else
          Less := CompareStr(BStr, AStr) > 0;
      end
      else
      begin
        AVal := T.Columns[KeyCol].Data[Order[J]];
        BVal := T.Columns[KeyCol].Data[KeyRow];
        if IsNaNValue(BVal) then
          Less := False
        else if IsNaNValue(AVal) then
          Less := True
        else if Ascending then
          Less := BVal < AVal
        else
          Less := BVal > AVal;
      end;
      if Less then
      begin
        Order[J + 1] := Order[J];
        Dec(J);
      end
      else
        Break;
    end;
    Order[J + 1] := KeyRow;
  end;
  Result := TableCreate;
  for C := 0 to High(T.Columns) do
  begin
    if T.Columns[C].Kind = tckString then
    begin
      StrData := nil;
      SetLength(StrData, T.RowCount);
      for R := 0 to T.RowCount - 1 do
        StrData[R] := T.Columns[C].Text[Order[R]];
      AppendStringColumn(Result, T.Columns[C].Name, StrData);
    end
    else
    begin
      ColData := nil;
      SetLength(ColData, T.RowCount);
      for R := 0 to T.RowCount - 1 do
        ColData[R] := T.Columns[C].Data[Order[R]];
      AppendColumn(Result, T.Columns[C].Name, ColData);
    end;
  end;
  if Length(T.Columns) = 0 then
    Result.RowCount := T.RowCount;
end;

function TableHead(const T: TTable; N: Integer): TTable;
var
  R, C, Count: Integer;
  ColData: TTableColumnData = nil;
  StrData: TTableStringData = nil;
begin
  ValidateTable(T);
  if N < 0 then
    raise ETableError.Create('head count must not be negative');
  Count := N;
  if Count > T.RowCount then
    Count := T.RowCount;
  Result := TableCreate;
  for C := 0 to High(T.Columns) do
  begin
    if T.Columns[C].Kind = tckString then
    begin
      StrData := nil;
      SetLength(StrData, Count);
      for R := 0 to Count - 1 do
        StrData[R] := T.Columns[C].Text[R];
      AppendStringColumn(Result, T.Columns[C].Name, StrData);
    end
    else
    begin
      ColData := nil;
      SetLength(ColData, Count);
      for R := 0 to Count - 1 do
        ColData[R] := T.Columns[C].Data[R];
      AppendColumn(Result, T.Columns[C].Name, ColData);
    end;
  end;
  if Length(T.Columns) = 0 then
    Result.RowCount := Count;
end;

{ ---- Reductions (NaN-skipping) ---- }

function TableColumnCountNonNaN(const T: TTable;
  const ColName: string): Integer;
var
  Idx, R: Integer;
begin
  ValidateTable(T);
  Idx := RequireColumn(T, ColName);
  RequireNumericColumn(T, Idx);
  Result := 0;
  for R := 0 to T.RowCount - 1 do
    if not IsNaNValue(T.Columns[Idx].Data[R]) then
      Inc(Result);
end;

function TableColumnSum(const T: TTable; const ColName: string): Double;
var
  Idx, R: Integer;
begin
  ValidateTable(T);
  Idx := RequireColumn(T, ColName);
  RequireNumericColumn(T, Idx);
  Result := 0.0;
  for R := 0 to T.RowCount - 1 do
    if not IsNaNValue(T.Columns[Idx].Data[R]) then
      Result := Result + T.Columns[Idx].Data[R];
end;

function TableColumnMean(const T: TTable; const ColName: string): Double;
var
  Count: Integer;
begin
  ValidateTable(T);
  Count := TableColumnCountNonNaN(T, ColName);
  if Count = 0 then
    raise ETableError.CreateFmt(
      'mean of column ''%s'' is undefined (no non-NaN values)', [ColName]);
  Result := TableColumnSum(T, ColName) / Count;
end;

function TableColumnMin(const T: TTable; const ColName: string): Double;
var
  Idx, R: Integer;
  Found: Boolean;
begin
  ValidateTable(T);
  Idx := RequireColumn(T, ColName);
  RequireNumericColumn(T, Idx);
  Found := False;
  Result := 0.0;
  for R := 0 to T.RowCount - 1 do
    if not IsNaNValue(T.Columns[Idx].Data[R]) then
    begin
      if (not Found) or (T.Columns[Idx].Data[R] < Result) then
        Result := T.Columns[Idx].Data[R];
      Found := True;
    end;
  if not Found then
    raise ETableError.CreateFmt(
      'min of column ''%s'' is undefined (no non-NaN values)', [ColName]);
end;

function TableColumnMax(const T: TTable; const ColName: string): Double;
var
  Idx, R: Integer;
  Found: Boolean;
begin
  ValidateTable(T);
  Idx := RequireColumn(T, ColName);
  RequireNumericColumn(T, Idx);
  Found := False;
  Result := 0.0;
  for R := 0 to T.RowCount - 1 do
    if not IsNaNValue(T.Columns[Idx].Data[R]) then
    begin
      if (not Found) or (T.Columns[Idx].Data[R] > Result) then
        Result := T.Columns[Idx].Data[R];
      Found := True;
    end;
  if not Found then
    raise ETableError.CreateFmt(
      'max of column ''%s'' is undefined (no non-NaN values)', [ColName]);
end;

{ ---- Group-by aggregation ---- }

function TableGroupBy(const T: TTable; const KeyColumn, ValueColumn: string;
  Agg: TGroupAgg): TTable;
var
  KeyCol, ValCol: Integer;
  Map: THashMap;
  Keys, Sums, Mins, Maxs: TTableColumnData;
  Counts: array of Integer;
  R, G: Integer;
  KeyVal, Val: Double;
  IdxDouble: Double;
  AggName: string;
  OutData: TTableColumnData = nil;
  Found: Boolean;
begin
  ValidateTable(T);
  Keys := nil;
  Sums := nil;
  Mins := nil;
  Maxs := nil;
  Counts := nil;
  KeyCol := RequireColumn(T, KeyColumn);
  ValCol := RequireColumn(T, ValueColumn);
  RequireNumericColumn(T, KeyCol);
  RequireNumericColumn(T, ValCol);
  HashMapInit(Map);
  for R := 0 to T.RowCount - 1 do
  begin
    KeyVal := T.Columns[KeyCol].Data[R];
    if IsNaNValue(KeyVal) then
      Continue;  { NaN group keys dropped, as in pandas }
    if HashMapGetDouble(Map, KeyVal, IdxDouble) then
      G := Integer(Trunc(IdxDouble))
    else
    begin
      G := Length(Keys);
      HashMapPutDouble(Map, KeyVal, Double(G));
      SetLength(Keys, G + 1);
      SetLength(Sums, G + 1);
      SetLength(Mins, G + 1);
      SetLength(Maxs, G + 1);
      SetLength(Counts, G + 1);
      Keys[G] := KeyVal;
      Sums[G] := 0.0;
      Counts[G] := 0;
      Mins[G] := 0.0;
      Maxs[G] := 0.0;
    end;
    Val := T.Columns[ValCol].Data[R];
    if not IsNaNValue(Val) then
    begin
      if Counts[G] = 0 then
      begin
        Mins[G] := Val;
        Maxs[G] := Val;
      end
      else
      begin
        if Val < Mins[G] then
          Mins[G] := Val;
        if Val > Maxs[G] then
          Maxs[G] := Val;
      end;
      Sums[G] := Sums[G] + Val;
      Inc(Counts[G]);
    end;
  end;

  case Agg of
    gaSum: AggName := 'sum';
    gaMean: AggName := 'mean';
    gaMin: AggName := 'min';
    gaMax: AggName := 'max';
    else AggName := 'count';
  end;

  Result := TableCreate;
  TableAddColumn(Result, KeyColumn, Keys);
  OutData := nil;
  SetLength(OutData, Length(Keys));
  for G := 0 to High(OutData) do
  begin
    Found := Counts[G] > 0;
    case Agg of
      gaSum: OutData[G] := Sums[G];
      gaMean:
        if Found then
          OutData[G] := Sums[G] / Counts[G]
        else
          OutData[G] := TableNaN;  { undefined group mean }
      gaMin:
        if Found then
          OutData[G] := Mins[G]
        else
          OutData[G] := TableNaN;
      gaMax:
        if Found then
          OutData[G] := Maxs[G]
        else
          OutData[G] := TableNaN;
      gaCount: OutData[G] := Double(Counts[G]);
    end;
  end;
  TableAddColumn(Result, ValueColumn + '_' + AggName, OutData);
end;

{ ---- Join ---- }

function JoinKeysEqual(const L, R: TTableColumn;
  LRow, RRow: Integer): Boolean;
begin
  if L.Kind <> R.Kind then
    Exit(False);
  if L.Kind = tckString then
    Result := L.Text[LRow] = R.Text[RRow]
  else
  begin
    if IsNaNValue(L.Data[LRow]) or IsNaNValue(R.Data[RRow]) then
      Result := False
    else
      Result := L.Data[LRow] = R.Data[RRow];
  end;
end;

function TableJoin(const Left, Right: TTable;
  const LeftKey, RightKey: string; Kind: TJoinKind): TTable;
var
  LKeyCol, RKeyCol, C, LR, RR, P, PairCount: Integer;
  OutLeft, OutRight: array of Integer;
  Found: Boolean;
  OutName: string;
  ColData: TTableColumnData = nil;
  StrData: TTableStringData = nil;
  LRow, RRow: Integer;
begin  { entry point }
  ValidateTable(Left);
  ValidateTable(Right);
  LKeyCol := RequireColumn(Left, LeftKey);
  RKeyCol := RequireColumn(Right, RightKey);
  if Left.Columns[LKeyCol].Kind <> Right.Columns[RKeyCol].Kind then
    raise ETableError.CreateFmt(
      'join key kinds differ: ''%s'' is not comparable to ''%s''',
      [LeftKey, RightKey]);
  OutLeft := nil;
  OutRight := nil;
  PairCount := 0;
  for LR := 0 to Left.RowCount - 1 do
  begin
    Found := False;
    for RR := 0 to Right.RowCount - 1 do
      if JoinKeysEqual(Left.Columns[LKeyCol], Right.Columns[RKeyCol],
        LR, RR) then
      begin
        SetLength(OutLeft, PairCount + 1);
        SetLength(OutRight, PairCount + 1);
        OutLeft[PairCount] := LR;
        OutRight[PairCount] := RR;
        Inc(PairCount);
        Found := True;
      end;
    if (not Found) and (Kind = jkLeft) then
    begin
      SetLength(OutLeft, PairCount + 1);
      SetLength(OutRight, PairCount + 1);
      OutLeft[PairCount] := LR;
      OutRight[PairCount] := -1;
      Inc(PairCount);
    end;
  end;

  Result := TableCreate;
  { Left columns, in order }
  for C := 0 to High(Left.Columns) do
  begin
    if Left.Columns[C].Kind = tckString then
    begin
      StrData := nil;
      SetLength(StrData, PairCount);
      for P := 0 to PairCount - 1 do
        StrData[P] := Left.Columns[C].Text[OutLeft[P]];
      AppendStringColumn(Result, Left.Columns[C].Name, StrData);
    end
    else
    begin
      ColData := nil;
      SetLength(ColData, PairCount);
      for P := 0 to PairCount - 1 do
        ColData[P] := Left.Columns[C].Data[OutLeft[P]];
      AppendColumn(Result, Left.Columns[C].Name, ColData);
    end;
  end;

  { Right columns except the key; duplicate names gain _right }
  for C := 0 to High(Right.Columns) do
  begin
    if C = RKeyCol then
      Continue;
    OutName := Right.Columns[C].Name;
    if TableFindColumn(Result, OutName) >= 0 then
      OutName := OutName + '_right';
    if TableFindColumn(Result, OutName) >= 0 then
      raise ETableError.CreateFmt(
        'join output column name ''%s'' is ambiguous', [OutName]);
    if Right.Columns[C].Kind = tckString then
    begin
      StrData := nil;
      SetLength(StrData, PairCount);
      for P := 0 to PairCount - 1 do
      begin
        RRow := OutRight[P];
        if RRow < 0 then
          StrData[P] := ''
        else
          StrData[P] := Right.Columns[C].Text[RRow];
      end;
      AppendStringColumn(Result, OutName, StrData);
    end
    else
    begin
      ColData := nil;
      SetLength(ColData, PairCount);
      for P := 0 to PairCount - 1 do
      begin
        RRow := OutRight[P];
        if RRow < 0 then
          ColData[P] := TableNaN
        else
          ColData[P] := Right.Columns[C].Data[RRow];
      end;
      AppendColumn(Result, OutName, ColData);
    end;
  end;
  if PairCount = 0 then
    Result.RowCount := 0;
end;

end.
