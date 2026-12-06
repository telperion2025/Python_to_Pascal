unit tp_tables;

{ tp_tables - Turbo Pascal dialect table subset (M9).

  Down-port subset of units/fpc/Tables/Tables.pas (own
  infrastructure, pandas-shaped): at most 16 named float64 columns
  (tp_ndarray 1-D storage, <= 256 rows), NaN = missing. Implements
  add column/row/scalar column, computed columns, cell access,
  head, column select/drop/rename, boolean-mask filter, stable
  sort (NaN last both directions), NaN-skipping reductions, and
  group-by aggregation (first-appearance order, NaN keys dropped)
  by linear scan. Indexes/joins/string columns are documented
  gaps, as in the FPC unit.

  Errors set tp_TLastError:
    1 = duplicate column, 2 = length mismatch, 3 = no such column,
    4 = row out of range, 5 = empty reduction, 6 = capacity

  Verified here by compiling and running with FPC in tp mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode tp}

interface

uses tp_ndarray, tp_mathx;

const
  tp_MaxCols = 16;
  tp_TErrNone = 0;
  tp_TErrDuplicate = 1;
  tp_TErrLength = 2;
  tp_TErrNoColumn = 3;
  tp_TErrRow = 4;
  tp_TErrEmpty = 5;
  tp_TErrCapacity = 6;

  tp_AggSum = 0;
  tp_AggMean = 1;
  tp_AggMin = 2;
  tp_AggMax = 3;
  tp_AggCount = 4;

type
  tp_ColName = string[63];

  tp_TableCol = record
    Name: tp_ColName;
    Data: tp_NdVal;
  end;

  tp_Table = record
    Cols: array[0..tp_MaxCols - 1] of tp_TableCol;
    ColCount: Integer;
    RowCount: Integer;
  end;

  tp_NameList = record
    Names: array[0..15] of tp_ColName;
    Count: Integer;
  end;

  tp_BoolArray = array[0..255] of Boolean;

var
  tp_TLastError: Integer;

procedure tp_TableInit(var T: tp_Table);
function tp_TableAddColumn(var T: tp_Table; Name: tp_ColName;
  var ColData: tp_NdVal): Boolean;
function tp_TableAddColumnScalar(var T: tp_Table;
  Name: tp_ColName; V: Double): Boolean;
function tp_TableAddRow(var T: tp_Table;
  var Values: tp_FlatData): Boolean;
function tp_TableColumnCount(var T: tp_Table): Integer;
function tp_TableRowCount(var T: tp_Table): Integer;
function tp_TableFindColumn(var T: tp_Table;
  Name: string): Integer;
procedure tp_TableColumnName(var T: tp_Table; Index: Integer;
  var Name: tp_ColName);
function tp_TableGet(var T: tp_Table; Row: Integer;
  Name: tp_ColName; var V: Double): Boolean;
function tp_TableSet(var T: tp_Table; Row: Integer;
  Name: tp_ColName; V: Double): Boolean;
function tp_TableColumnValues(var T: tp_Table; Name: tp_ColName;
  var OutCol: tp_NdVal): Boolean;
function tp_TableAddComputedColumn(var T: tp_Table;
  Name: tp_ColName; AName: string; BName: string;
  Op: Integer): Boolean;
function tp_TableFilterRows(var T: tp_Table;
  var Mask: tp_BoolArray; var R: tp_Table): Boolean;
function tp_TableSelectColumns(var T: tp_Table;
  var Names: tp_NameList; var R: tp_Table): Boolean;
function tp_TableSortBy(var T: tp_Table; Name: tp_ColName;
  Ascending: Boolean; var R: tp_Table): Boolean;
function tp_TableHead(var T: tp_Table; N: Integer;
  var R: tp_Table): Boolean;
function tp_TableDropColumn(var T: tp_Table;
  Name: string): Boolean;
function tp_TableRenameColumn(var T: tp_Table;
  OldName: tp_ColName; NewName: string): Boolean;
function tp_TableColumnSum(var T: tp_Table;
  Name: string): Double;
function tp_TableColumnMean(var T: tp_Table;
  Name: string): Double;
function tp_TableColumnMin(var T: tp_Table;
  Name: string): Double;
function tp_TableColumnMax(var T: tp_Table;
  Name: string): Double;
function tp_TableColumnCountNonNaN(var T: tp_Table;
  Name: string): Integer;
function tp_TableGroupBy(var T: tp_Table; KeyCol: tp_ColName;
  ValCol: tp_ColName; Agg: Integer; var R: tp_Table): Boolean;
function tp_TableToNDArray(var T: tp_Table;
  var A: tp_NdVal): Boolean;
function tp_TableFromNDArray(var A: tp_NdVal;
  var Names: tp_NameList; var T: tp_Table): Boolean;
procedure tp_TableCopy(var T: tp_Table; var R: tp_Table);

implementation

function IsNanBits(V: Double): Boolean;
var
  Res: Boolean;
begin
  Res := tp_IsNan(V);
  IsNanBits := Res;
end;

function RequireCol(var T: tp_Table; Name: string): Integer;
var
  Idx: Integer;
begin
  Idx := tp_TableFindColumn(T, Name);
  if Idx < 0 then
    tp_TLastError := tp_TErrNoColumn;
  RequireCol := Idx;
end;

procedure tp_TableInit(var T: tp_Table);
begin
  T.ColCount := 0;
  T.RowCount := 0;
  tp_TLastError := tp_TErrNone;
end;

function tp_TableFindColumn(var T: tp_Table;
  Name: string): Integer;
var
  I: Integer;
begin
  tp_TableFindColumn := -1;
  for I := 0 to T.ColCount - 1 do
    if T.Cols[I].Name = Name then
      tp_TableFindColumn := I;
end;

function tp_TableAddColumn(var T: tp_Table; Name: tp_ColName;
  var ColData: tp_NdVal): Boolean;
begin
  tp_TLastError := tp_TErrNone;
  tp_TableAddColumn := False;
  if tp_TableFindColumn(T, Name) >= 0 then
  begin
    tp_TLastError := tp_TErrDuplicate;
    Exit;
  end;
  if T.ColCount >= tp_MaxCols then
  begin
    tp_TLastError := tp_TErrCapacity;
    Exit;
  end;
  if tp_NDDims(ColData) <> 1 then
  begin
    tp_TLastError := tp_TErrLength;
    Exit;
  end;
  if T.ColCount = 0 then
    T.RowCount := tp_NDSize(ColData)
  else if tp_NDSize(ColData) <> T.RowCount then
  begin
    tp_TLastError := tp_TErrLength;
    Exit;
  end;
  T.Cols[T.ColCount].Name := Name;
  T.Cols[T.ColCount].Data := ColData;
  Inc(T.ColCount);
  tp_TableAddColumn := True;
end;

function tp_TableAddColumnScalar(var T: tp_Table;
  Name: tp_ColName; V: Double): Boolean;
var
  Col: tp_NdVal;
  Ok: Boolean;
begin
  tp_TLastError := tp_TErrNone;
  if T.ColCount = 0 then
  begin
    tp_NDInit(Col, 0, 0, 0);
    Col.NDims := 1;
    Col.Shape[0] := 0;
    Col.Shape[1] := 0;
    Col.Shape[2] := 0;
    tp_TableAddColumnScalar := tp_TableAddColumn(T, Name, Col);
    Exit;
  end;
  Ok := tp_NDInit(Col, T.RowCount, 0, 0);
  tp_NDFill(Col, V);
  tp_TableAddColumnScalar := tp_TableAddColumn(T, Name, Col);
end;

function tp_TableAddRow(var T: tp_Table;
  var Values: tp_FlatData): Boolean;
var
  C: Integer;
begin
  tp_TLastError := tp_TErrNone;
  tp_TableAddRow := False;
  if T.ColCount = 0 then
  begin
    tp_TLastError := tp_TErrNoColumn;
    Exit;
  end;
  if Values.Count <> T.ColCount then
  begin
    tp_TLastError := tp_TErrLength;
    Exit;
  end;
  if T.RowCount >= tp_MaxElems then
  begin
    tp_TLastError := tp_TErrCapacity;
    Exit;
  end;
  for C := 0 to T.ColCount - 1 do
  begin
    T.Cols[C].Data.Data[T.RowCount] := Values.Data[C];
    Inc(T.Cols[C].Data.Shape[0]);
  end;
  Inc(T.RowCount);
  tp_TableAddRow := True;
end;

function tp_TableColumnCount(var T: tp_Table): Integer;
begin
  tp_TableColumnCount := T.ColCount;
end;

function tp_TableRowCount(var T: tp_Table): Integer;
begin
  tp_TableRowCount := T.RowCount;
end;

procedure tp_TableColumnName(var T: tp_Table; Index: Integer;
  var Name: tp_ColName);
begin
  if (Index < 0) or (Index >= T.ColCount) then
    Name := ''
  else
    Name := T.Cols[Index].Name;
end;

function CheckRowIndex(var T: tp_Table; Row: Integer): Boolean;
begin
  if (Row < 0) or (Row >= T.RowCount) then
  begin
    tp_TLastError := tp_TErrRow;
    CheckRowIndex := False;
  end
  else
    CheckRowIndex := True;
end;

function tp_TableGet(var T: tp_Table; Row: Integer;
  Name: tp_ColName; var V: Double): Boolean;
var
  Idx: Integer;
begin
  tp_TLastError := tp_TErrNone;
  V := 0.0;
  tp_TableGet := False;
  Idx := RequireCol(T, Name);
  if Idx < 0 then
    Exit;
  if not CheckRowIndex(T, Row) then
    Exit;
  V := T.Cols[Idx].Data.Data[Row];
  tp_TableGet := True;
end;

function tp_TableSet(var T: tp_Table; Row: Integer;
  Name: tp_ColName; V: Double): Boolean;
var
  Idx: Integer;
begin
  tp_TLastError := tp_TErrNone;
  tp_TableSet := False;
  Idx := RequireCol(T, Name);
  if Idx < 0 then
    Exit;
  if not CheckRowIndex(T, Row) then
    Exit;
  T.Cols[Idx].Data.Data[Row] := V;
  tp_TableSet := True;
end;

function tp_TableColumnValues(var T: tp_Table; Name: tp_ColName;
  var OutCol: tp_NdVal): Boolean;
var
  Idx: Integer;
begin
  tp_TLastError := tp_TErrNone;
  tp_TableColumnValues := False;
  Idx := RequireCol(T, Name);
  if Idx < 0 then
    Exit;
  OutCol := T.Cols[Idx].Data;
  tp_TableColumnValues := True;
end;

function tp_TableAddComputedColumn(var T: tp_Table;
  Name: tp_ColName; AName: string; BName: string;
  Op: Integer): Boolean;
var
  ACol, BCol, R: Integer;
  Col: tp_NdVal;
begin
  tp_TLastError := tp_TErrNone;
  tp_TableAddComputedColumn := False;
  ACol := RequireCol(T, AName);
  if ACol < 0 then
    Exit;
  BCol := RequireCol(T, BName);
  if BCol < 0 then
    Exit;
  if T.RowCount = 0 then
  begin
    if not tp_NDInit(Col, 0, 0, 0) then
      Exit;
    Col.NDims := 1;
    Col.Shape[0] := 0;
    tp_TableAddComputedColumn :=
      tp_TableAddColumn(T, Name, Col);
    Exit;
  end;
  tp_NDInit(Col, T.RowCount, 0, 0);
  for R := 0 to T.RowCount - 1 do
    case Op of
      0: Col.Data[R] := T.Cols[ACol].Data.Data[R] +
        T.Cols[BCol].Data.Data[R];
      1: Col.Data[R] := T.Cols[ACol].Data.Data[R] -
        T.Cols[BCol].Data.Data[R];
      2: Col.Data[R] := T.Cols[ACol].Data.Data[R] *
        T.Cols[BCol].Data.Data[R];
      else Col.Data[R] := T.Cols[ACol].Data.Data[R] /
        T.Cols[BCol].Data.Data[R];
    end;
  tp_TableAddComputedColumn := tp_TableAddColumn(T, Name, Col);
end;

function tp_TableFilterRows(var T: tp_Table;
  var Mask: tp_BoolArray; var R: tp_Table): Boolean;
var
  C, I, Count, Dest: Integer;
  Col: tp_NdVal;
  Ok: Boolean;
begin
  tp_TLastError := tp_TErrNone;
  tp_TableFilterRows := False;
  tp_TableInit(R);
  Count := 0;
  for I := 0 to T.RowCount - 1 do
    if Mask[I] then
      Inc(Count);
  for C := 0 to T.ColCount - 1 do
  begin
    if Count = 0 then
    begin
      tp_NDInit(Col, 1, 0, 0);
      Col.Shape[0] := 0;
    end
    else
      tp_NDInit(Col, Count, 0, 0);
    Dest := 0;
    for I := 0 to T.RowCount - 1 do
      if Mask[I] then
      begin
        Col.Data[Dest] := T.Cols[C].Data.Data[I];
        Inc(Dest);
      end;
    Ok := tp_TableAddColumn(R, T.Cols[C].Name, Col);
    if not Ok then
      Exit;
  end;
  if T.ColCount = 0 then
    R.RowCount := Count;
  tp_TableFilterRows := True;
end;

function tp_TableSelectColumns(var T: tp_Table;
  var Names: tp_NameList; var R: tp_Table): Boolean;
var
  I, Idx: Integer;
  Ok: Boolean;
begin
  tp_TLastError := tp_TErrNone;
  tp_TableSelectColumns := False;
  tp_TableInit(R);
  for I := 0 to Names.Count - 1 do
  begin
    Idx := RequireCol(T, Names.Names[I]);
    if Idx < 0 then
      Exit;
    Ok := tp_TableAddColumn(R, Names.Names[I], T.Cols[Idx].Data);
    if not Ok then
      Exit;
  end;
  if Names.Count = 0 then
    R.RowCount := T.RowCount;
  tp_TableSelectColumns := True;
end;

function tp_TableSortBy(var T: tp_Table; Name: tp_ColName;
  Ascending: Boolean; var R: tp_Table): Boolean;
var
  KeyCol, I, J, KeyRow: Integer;
  Order: array[0..255] of Integer;
  AVal, BVal: Double;
  Less: Boolean;
  C: Integer;
  Col: tp_NdVal;
  Ok: Boolean;
begin
  tp_TLastError := tp_TErrNone;
  tp_TableSortBy := False;
  KeyCol := RequireCol(T, Name);
  if KeyCol < 0 then
    Exit;
  for I := 0 to T.RowCount - 1 do
    Order[I] := I;
  for I := 1 to T.RowCount - 1 do
  begin
    KeyRow := Order[I];
    J := I - 1;
    while J >= 0 do
    begin
      AVal := T.Cols[KeyCol].Data.Data[Order[J]];
      BVal := T.Cols[KeyCol].Data.Data[KeyRow];
      if IsNanBits(BVal) then
        Less := False
      else if IsNanBits(AVal) then
        Less := True
      else if Ascending then
        Less := BVal < AVal
      else
        Less := BVal > AVal;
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
  tp_TableInit(R);
  for C := 0 to T.ColCount - 1 do
  begin
    if T.RowCount = 0 then
    begin
      tp_NDInit(Col, 1, 0, 0);
      Col.Shape[0] := 0;
    end
    else
      tp_NDInit(Col, T.RowCount, 0, 0);
    for I := 0 to T.RowCount - 1 do
      Col.Data[I] := T.Cols[C].Data.Data[Order[I]];
    Ok := tp_TableAddColumn(R, T.Cols[C].Name, Col);
    if not Ok then
      Exit;
  end;
  if T.ColCount = 0 then
    R.RowCount := T.RowCount;
  tp_TableSortBy := True;
end;

function tp_TableHead(var T: tp_Table; N: Integer;
  var R: tp_Table): Boolean;
var
  C, I, Count: Integer;
  Col: tp_NdVal;
  Ok: Boolean;
begin
  tp_TLastError := tp_TErrNone;
  tp_TableHead := False;
  if N < 0 then
  begin
    tp_TLastError := tp_TErrLength;
    Exit;
  end;
  Count := N;
  if Count > T.RowCount then
    Count := T.RowCount;
  tp_TableInit(R);
  for C := 0 to T.ColCount - 1 do
  begin
    if Count = 0 then
    begin
      tp_NDInit(Col, 1, 0, 0);
      Col.Shape[0] := 0;
    end
    else
      tp_NDInit(Col, Count, 0, 0);
    for I := 0 to Count - 1 do
      Col.Data[I] := T.Cols[C].Data.Data[I];
    Ok := tp_TableAddColumn(R, T.Cols[C].Name, Col);
    if not Ok then
      Exit;
  end;
  if T.ColCount = 0 then
    R.RowCount := Count;
  tp_TableHead := True;
end;

function tp_TableDropColumn(var T: tp_Table;
  Name: string): Boolean;
var
  Idx, I: Integer;
begin
  tp_TLastError := tp_TErrNone;
  tp_TableDropColumn := False;
  Idx := RequireCol(T, Name);
  if Idx < 0 then
    Exit;
  for I := Idx to T.ColCount - 2 do
    T.Cols[I] := T.Cols[I + 1];
  Dec(T.ColCount);
  tp_TableDropColumn := True;
end;

function tp_TableRenameColumn(var T: tp_Table;
  OldName: tp_ColName; NewName: string): Boolean;
var
  Idx: Integer;
begin
  tp_TLastError := tp_TErrNone;
  tp_TableRenameColumn := False;
  Idx := RequireCol(T, OldName);
  if Idx < 0 then
    Exit;
  if tp_TableFindColumn(T, NewName) >= 0 then
  begin
    tp_TLastError := tp_TErrDuplicate;
    Exit;
  end;
  T.Cols[Idx].Name := NewName;
  tp_TableRenameColumn := True;
end;

function tp_TableColumnCountNonNaN(var T: tp_Table;
  Name: string): Integer;
var
  Idx, I, Cnt: Integer;
begin
  tp_TLastError := tp_TErrNone;
  Cnt := 0;
  Idx := RequireCol(T, Name);
  if Idx >= 0 then
    for I := 0 to T.RowCount - 1 do
      if not IsNanBits(T.Cols[Idx].Data.Data[I]) then
        Inc(Cnt);
  tp_TableColumnCountNonNaN := Cnt;
end;

function tp_TableColumnSum(var T: tp_Table;
  Name: string): Double;
var
  Idx, I: Integer;
  S: Double;
begin
  tp_TLastError := tp_TErrNone;
  S := 0.0;
  Idx := RequireCol(T, Name);
  if Idx >= 0 then
    for I := 0 to T.RowCount - 1 do
      if not IsNanBits(T.Cols[Idx].Data.Data[I]) then
        S := S + T.Cols[Idx].Data.Data[I];
  tp_TableColumnSum := S;
end;

function tp_TableColumnMean(var T: tp_Table;
  Name: string): Double;
var
  Cnt: Integer;
begin
  tp_TLastError := tp_TErrNone;
  Cnt := tp_TableColumnCountNonNaN(T, Name);
  if Cnt = 0 then
  begin
    if tp_TLastError = tp_TErrNone then
      tp_TLastError := tp_TErrEmpty;
    tp_TableColumnMean := 0.0;
    Exit;
  end;
  tp_TableColumnMean := tp_TableColumnSum(T, Name) / Cnt;
end;

function tp_TableColumnMin(var T: tp_Table;
  Name: string): Double;
var
  Idx, I: Integer;
  M: Double;
  Found: Boolean;
begin
  tp_TLastError := tp_TErrNone;
  tp_TableColumnMin := 0.0;
  Idx := RequireCol(T, Name);
  if Idx < 0 then
    Exit;
  Found := False;
  M := 0.0;
  for I := 0 to T.RowCount - 1 do
    if not IsNanBits(T.Cols[Idx].Data.Data[I]) then
    begin
      if (not Found) or (T.Cols[Idx].Data.Data[I] < M) then
        M := T.Cols[Idx].Data.Data[I];
      Found := True;
    end;
  if not Found then
  begin
    tp_TLastError := tp_TErrEmpty;
    Exit;
  end;
  tp_TableColumnMin := M;
end;

function tp_TableColumnMax(var T: tp_Table;
  Name: string): Double;
var
  Idx, I: Integer;
  M: Double;
  Found: Boolean;
begin
  tp_TLastError := tp_TErrNone;
  tp_TableColumnMax := 0.0;
  Idx := RequireCol(T, Name);
  if Idx < 0 then
    Exit;
  Found := False;
  M := 0.0;
  for I := 0 to T.RowCount - 1 do
    if not IsNanBits(T.Cols[Idx].Data.Data[I]) then
    begin
      if (not Found) or (T.Cols[Idx].Data.Data[I] > M) then
        M := T.Cols[Idx].Data.Data[I];
      Found := True;
    end;
  if not Found then
  begin
    tp_TLastError := tp_TErrEmpty;
    Exit;
  end;
  tp_TableColumnMax := M;
end;

function tp_TableGroupBy(var T: tp_Table; KeyCol: tp_ColName;
  ValCol: tp_ColName; Agg: Integer; var R: tp_Table): Boolean;
var
  KIdx, VIdx, I, G, GS: Integer;
  Keys, Sums, Mins, Maxs: tp_FlatData;
  Counts: array[0..255] of Integer;
  KeyVal, Val: Double;
  Found: Boolean;
  KeysCol, ValsCol: tp_NdVal;
  AggName: string;
  Ok: Boolean;
begin
  tp_TLastError := tp_TErrNone;
  tp_TableGroupBy := False;
  KIdx := RequireCol(T, KeyCol);
  if KIdx < 0 then
    Exit;
  VIdx := RequireCol(T, ValCol);
  if VIdx < 0 then
    Exit;
  Keys.Count := 0;
  Sums.Count := 0;
  Mins.Count := 0;
  Maxs.Count := 0;
  for I := 0 to T.RowCount - 1 do
  begin
    KeyVal := T.Cols[KIdx].Data.Data[I];
    if IsNanBits(KeyVal) then
      Continue;
    G := -1;
    GS := 0;
    while GS < Keys.Count do
    begin
      if Keys.Data[GS] = KeyVal then
        G := GS;
      Inc(GS);
    end;
    if G < 0 then
    begin
      G := Keys.Count;
      Keys.Data[G] := KeyVal;
      Sums.Data[G] := 0.0;
      Mins.Data[G] := 0.0;
      Maxs.Data[G] := 0.0;
      Counts[G] := 0;
      Inc(Keys.Count);
    end;
    Val := T.Cols[VIdx].Data.Data[I];
    if not IsNanBits(Val) then
    begin
      if Counts[G] = 0 then
      begin
        Mins.Data[G] := Val;
        Maxs.Data[G] := Val;
      end
      else
      begin
        if Val < Mins.Data[G] then
          Mins.Data[G] := Val;
        if Val > Maxs.Data[G] then
          Maxs.Data[G] := Val;
      end;
      Sums.Data[G] := Sums.Data[G] + Val;
      Inc(Counts[G]);
    end;
  end;
  case Agg of
    tp_AggSum: AggName := 'sum';
    tp_AggMean: AggName := 'mean';
    tp_AggMin: AggName := 'min';
    tp_AggMax: AggName := 'max';
    else AggName := 'count';
  end;
  tp_TableInit(R);
  if Keys.Count = 0 then
  begin
    tp_NDInit(KeysCol, 1, 0, 0);
    KeysCol.Shape[0] := 0;
    tp_NDInit(ValsCol, 1, 0, 0);
    ValsCol.Shape[0] := 0;
  end
  else
  begin
    tp_NDInit(KeysCol, Keys.Count, 0, 0);
    tp_NDInit(ValsCol, Keys.Count, 0, 0);
    for G := 0 to Keys.Count - 1 do
    begin
      KeysCol.Data[G] := Keys.Data[G];
      Found := Counts[G] > 0;
      case Agg of
        tp_AggSum: ValsCol.Data[G] := Sums.Data[G];
        tp_AggMean:
          if Found then
            ValsCol.Data[G] := Sums.Data[G] / Counts[G]
          else
            ValsCol.Data[G] := tp_NaN;
        tp_AggMin:
          if Found then
            ValsCol.Data[G] := Mins.Data[G]
          else
            ValsCol.Data[G] := tp_NaN;
        tp_AggMax:
          if Found then
            ValsCol.Data[G] := Maxs.Data[G]
          else
            ValsCol.Data[G] := tp_NaN;
        else ValsCol.Data[G] := Counts[G];
      end;
    end;
  end;
  Ok := tp_TableAddColumn(R, KeyCol, KeysCol);
  if not Ok then
    Exit;
  Ok := tp_TableAddColumn(R, ValCol + '_' + AggName, ValsCol);
  if not Ok then
    Exit;
  tp_TableGroupBy := True;
end;

function tp_TableToNDArray(var T: tp_Table;
  var A: tp_NdVal): Boolean;
var
  Rr, C: Integer;
  Ok: Boolean;
begin
  tp_TLastError := tp_TErrNone;
  tp_TableToNDArray := False;
  if T.ColCount = 0 then
  begin
    tp_NDInit(A, 1, 1, 0);
    A.Shape[0] := T.RowCount;
    A.Shape[1] := 0;
    tp_TableToNDArray := True;
    Exit;
  end;
  Ok := tp_NDInit(A, T.RowCount, T.ColCount, 0);
  if not Ok then
    Exit;
  if T.RowCount = 0 then
  begin
    A.Shape[0] := 0;
  end;
  for Rr := 0 to T.RowCount - 1 do
    for C := 0 to T.ColCount - 1 do
      A.Data[Rr * T.ColCount + C] := T.Cols[C].Data.Data[Rr];
  tp_TableToNDArray := True;
end;

function tp_TableFromNDArray(var A: tp_NdVal;
  var Names: tp_NameList; var T: tp_Table): Boolean;
var
  C, Rr: Integer;
  Col: tp_NdVal;
  Ok: Boolean;
begin
  tp_TLastError := tp_TErrNone;
  tp_TableFromNDArray := False;
  if tp_NDDims(A) <> 2 then
  begin
    tp_TLastError := tp_TErrLength;
    Exit;
  end;
  if Names.Count <> tp_NDShapeDim(A, 1) then
  begin
    tp_TLastError := tp_TErrLength;
    Exit;
  end;
  tp_TableInit(T);
  for C := 0 to Names.Count - 1 do
  begin
    if tp_NDShapeDim(A, 0) = 0 then
    begin
      tp_NDInit(Col, 1, 0, 0);
      Col.Shape[0] := 0;
    end
    else
      tp_NDInit(Col, tp_NDShapeDim(A, 0), 0, 0);
    for Rr := 0 to tp_NDShapeDim(A, 0) - 1 do
      Col.Data[Rr] := tp_NDGet3(A, Rr, C, 0);
    Ok := tp_TableAddColumn(T, Names.Names[C], Col);
    if not Ok then
      Exit;
  end;
  if Names.Count = 0 then
    T.RowCount := tp_NDShapeDim(A, 0);
  tp_TableFromNDArray := True;
end;

procedure tp_TableCopy(var T: tp_Table; var R: tp_Table);
var
  C: Integer;
begin
  R := T;
  { records copy by value in this dialect subset: columns are
    embedded records, so assignment already deep-copies }
  C := 0;
  if C <> 0 then
    R.ColCount := C;
end;

end.
