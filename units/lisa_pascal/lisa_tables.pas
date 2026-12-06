unit lisa_tables;

{ lisa_tables - Lisa Pascal (Clascal-era) dialect table subset (M9).

  Down-port subset of units/fpc/Tables/Tables.pas (own
  infrastructure, pandas-shaped): at most 16 named float64 columns
  (lisa_ndarray 1-D storage, <= 256 rows), NaN = missing. Implements
  add column/row/scalar column, computed columns, cell access,
  head, column select/drop/rename, boolean-mask filter, stable
  sort (NaN last both directions), NaN-skipping reductions, and
  group-by aggregation (first-appearance order, NaN keys dropped)
  by linear scan. Indexes/joins/string columns are documented
  gaps, as in the FPC unit.

  Errors set lisa_TLastError:
    1 = duplicate column, 2 = length mismatch, 3 = no such column,
    4 = row out of range, 5 = empty reduction, 6 = capacity

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. Translated from mac_tables (verified
  under FPC macpas mode) with lisa_ prefixes; a temporary FPC
  objfpc syntax/logic check passed, but Clascal-specific
  differences are unverified. See NOTICE.md. }


interface

uses lisa_ndarray, lisa_mathx;

const
  lisa_MaxCols = 16;
  lisa_TErrNone = 0;
  lisa_TErrDuplicate = 1;
  lisa_TErrLength = 2;
  lisa_TErrNoColumn = 3;
  lisa_TErrRow = 4;
  lisa_TErrEmpty = 5;
  lisa_TErrCapacity = 6;

  lisa_AggSum = 0;
  lisa_AggMean = 1;
  lisa_AggMin = 2;
  lisa_AggMax = 3;
  lisa_AggCount = 4;

type
  lisa_ColName = string[63];

  lisa_TableCol = record
    Name: lisa_ColName;
    Data: lisa_NdVal;
  end;

  lisa_Table = record
    Cols: array[0..lisa_MaxCols - 1] of lisa_TableCol;
    ColCount: Integer;
    RowCount: Integer;
  end;

  lisa_NameList = record
    Names: array[0..15] of lisa_ColName;
    Count: Integer;
  end;

  lisa_BoolArray = array[0..255] of Boolean;

var
  lisa_TLastError: Integer;

procedure lisa_TableInit(var T: lisa_Table);
function lisa_TableAddColumn(var T: lisa_Table; Name: lisa_ColName;
  var ColData: lisa_NdVal): Boolean;
function lisa_TableAddColumnScalar(var T: lisa_Table;
  Name: lisa_ColName; V: Double): Boolean;
function lisa_TableAddRow(var T: lisa_Table;
  var Values: lisa_FlatData): Boolean;
function lisa_TableColumnCount(var T: lisa_Table): Integer;
function lisa_TableRowCount(var T: lisa_Table): Integer;
function lisa_TableFindColumn(var T: lisa_Table;
  Name: string): Integer;
procedure lisa_TableColumnName(var T: lisa_Table; Index: Integer;
  var Name: lisa_ColName);
function lisa_TableGet(var T: lisa_Table; Row: Integer;
  Name: lisa_ColName; var V: Double): Boolean;
function lisa_TableSet(var T: lisa_Table; Row: Integer;
  Name: lisa_ColName; V: Double): Boolean;
function lisa_TableColumnValues(var T: lisa_Table; Name: lisa_ColName;
  var OutCol: lisa_NdVal): Boolean;
function lisa_TableAddComputedColumn(var T: lisa_Table;
  Name: lisa_ColName; AName: string; BName: string;
  Op: Integer): Boolean;
function lisa_TableFilterRows(var T: lisa_Table;
  var Mask: lisa_BoolArray; var R: lisa_Table): Boolean;
function lisa_TableSelectColumns(var T: lisa_Table;
  var Names: lisa_NameList; var R: lisa_Table): Boolean;
function lisa_TableSortBy(var T: lisa_Table; Name: lisa_ColName;
  Ascending: Boolean; var R: lisa_Table): Boolean;
function lisa_TableHead(var T: lisa_Table; N: Integer;
  var R: lisa_Table): Boolean;
function lisa_TableDropColumn(var T: lisa_Table;
  Name: string): Boolean;
function lisa_TableRenameColumn(var T: lisa_Table;
  OldName: lisa_ColName; NewName: string): Boolean;
function lisa_TableColumnSum(var T: lisa_Table;
  Name: string): Double;
function lisa_TableColumnMean(var T: lisa_Table;
  Name: string): Double;
function lisa_TableColumnMin(var T: lisa_Table;
  Name: string): Double;
function lisa_TableColumnMax(var T: lisa_Table;
  Name: string): Double;
function lisa_TableColumnCountNonNaN(var T: lisa_Table;
  Name: string): Integer;
function lisa_TableGroupBy(var T: lisa_Table; KeyCol: lisa_ColName;
  ValCol: lisa_ColName; Agg: Integer; var R: lisa_Table): Boolean;
function lisa_TableToNDArray(var T: lisa_Table;
  var A: lisa_NdVal): Boolean;
function lisa_TableFromNDArray(var A: lisa_NdVal;
  var Names: lisa_NameList; var T: lisa_Table): Boolean;
procedure lisa_TableCopy(var T: lisa_Table; var R: lisa_Table);

implementation

function IsNanBits(V: Double): Boolean;
var
  Res: Boolean;
begin
  Res := lisa_IsNan(V);
  IsNanBits := Res;
end;

function RequireCol(var T: lisa_Table; Name: string): Integer;
var
  Idx: Integer;
begin
  Idx := lisa_TableFindColumn(T, Name);
  if Idx < 0 then
    lisa_TLastError := lisa_TErrNoColumn;
  RequireCol := Idx;
end;

procedure lisa_TableInit(var T: lisa_Table);
begin
  T.ColCount := 0;
  T.RowCount := 0;
  lisa_TLastError := lisa_TErrNone;
end;

function lisa_TableFindColumn(var T: lisa_Table;
  Name: string): Integer;
var
  I: Integer;
begin
  lisa_TableFindColumn := -1;
  for I := 0 to T.ColCount - 1 do
    if T.Cols[I].Name = Name then
      lisa_TableFindColumn := I;
end;

function lisa_TableAddColumn(var T: lisa_Table; Name: lisa_ColName;
  var ColData: lisa_NdVal): Boolean;
begin
  lisa_TLastError := lisa_TErrNone;
  lisa_TableAddColumn := False;
  if lisa_TableFindColumn(T, Name) >= 0 then
  begin
    lisa_TLastError := lisa_TErrDuplicate;
    Exit;
  end;
  if T.ColCount >= lisa_MaxCols then
  begin
    lisa_TLastError := lisa_TErrCapacity;
    Exit;
  end;
  if lisa_NDDims(ColData) <> 1 then
  begin
    lisa_TLastError := lisa_TErrLength;
    Exit;
  end;
  if T.ColCount = 0 then
    T.RowCount := lisa_NDSize(ColData)
  else if lisa_NDSize(ColData) <> T.RowCount then
  begin
    lisa_TLastError := lisa_TErrLength;
    Exit;
  end;
  T.Cols[T.ColCount].Name := Name;
  T.Cols[T.ColCount].Data := ColData;
  Inc(T.ColCount);
  lisa_TableAddColumn := True;
end;

function lisa_TableAddColumnScalar(var T: lisa_Table;
  Name: lisa_ColName; V: Double): Boolean;
var
  Col: lisa_NdVal;
  Ok: Boolean;
begin
  lisa_TLastError := lisa_TErrNone;
  if T.ColCount = 0 then
  begin
    lisa_NDInit(Col, 0, 0, 0);
    Col.NDims := 1;
    Col.Shape[0] := 0;
    Col.Shape[1] := 0;
    Col.Shape[2] := 0;
    lisa_TableAddColumnScalar := lisa_TableAddColumn(T, Name, Col);
    Exit;
  end;
  Ok := lisa_NDInit(Col, T.RowCount, 0, 0);
  lisa_NDFill(Col, V);
  lisa_TableAddColumnScalar := lisa_TableAddColumn(T, Name, Col);
end;

function lisa_TableAddRow(var T: lisa_Table;
  var Values: lisa_FlatData): Boolean;
var
  C: Integer;
begin
  lisa_TLastError := lisa_TErrNone;
  lisa_TableAddRow := False;
  if T.ColCount = 0 then
  begin
    lisa_TLastError := lisa_TErrNoColumn;
    Exit;
  end;
  if Values.Count <> T.ColCount then
  begin
    lisa_TLastError := lisa_TErrLength;
    Exit;
  end;
  if T.RowCount >= lisa_MaxElems then
  begin
    lisa_TLastError := lisa_TErrCapacity;
    Exit;
  end;
  for C := 0 to T.ColCount - 1 do
  begin
    T.Cols[C].Data.Data[T.RowCount] := Values.Data[C];
    Inc(T.Cols[C].Data.Shape[0]);
  end;
  Inc(T.RowCount);
  lisa_TableAddRow := True;
end;

function lisa_TableColumnCount(var T: lisa_Table): Integer;
begin
  lisa_TableColumnCount := T.ColCount;
end;

function lisa_TableRowCount(var T: lisa_Table): Integer;
begin
  lisa_TableRowCount := T.RowCount;
end;

procedure lisa_TableColumnName(var T: lisa_Table; Index: Integer;
  var Name: lisa_ColName);
begin
  if (Index < 0) or (Index >= T.ColCount) then
    Name := ''
  else
    Name := T.Cols[Index].Name;
end;

function CheckRowIndex(var T: lisa_Table; Row: Integer): Boolean;
begin
  if (Row < 0) or (Row >= T.RowCount) then
  begin
    lisa_TLastError := lisa_TErrRow;
    CheckRowIndex := False;
  end
  else
    CheckRowIndex := True;
end;

function lisa_TableGet(var T: lisa_Table; Row: Integer;
  Name: lisa_ColName; var V: Double): Boolean;
var
  Idx: Integer;
begin
  lisa_TLastError := lisa_TErrNone;
  V := 0.0;
  lisa_TableGet := False;
  Idx := RequireCol(T, Name);
  if Idx < 0 then
    Exit;
  if not CheckRowIndex(T, Row) then
    Exit;
  V := T.Cols[Idx].Data.Data[Row];
  lisa_TableGet := True;
end;

function lisa_TableSet(var T: lisa_Table; Row: Integer;
  Name: lisa_ColName; V: Double): Boolean;
var
  Idx: Integer;
begin
  lisa_TLastError := lisa_TErrNone;
  lisa_TableSet := False;
  Idx := RequireCol(T, Name);
  if Idx < 0 then
    Exit;
  if not CheckRowIndex(T, Row) then
    Exit;
  T.Cols[Idx].Data.Data[Row] := V;
  lisa_TableSet := True;
end;

function lisa_TableColumnValues(var T: lisa_Table; Name: lisa_ColName;
  var OutCol: lisa_NdVal): Boolean;
var
  Idx: Integer;
begin
  lisa_TLastError := lisa_TErrNone;
  lisa_TableColumnValues := False;
  Idx := RequireCol(T, Name);
  if Idx < 0 then
    Exit;
  OutCol := T.Cols[Idx].Data;
  lisa_TableColumnValues := True;
end;

function lisa_TableAddComputedColumn(var T: lisa_Table;
  Name: lisa_ColName; AName: string; BName: string;
  Op: Integer): Boolean;
var
  ACol, BCol, R: Integer;
  Col: lisa_NdVal;
begin
  lisa_TLastError := lisa_TErrNone;
  lisa_TableAddComputedColumn := False;
  ACol := RequireCol(T, AName);
  if ACol < 0 then
    Exit;
  BCol := RequireCol(T, BName);
  if BCol < 0 then
    Exit;
  if T.RowCount = 0 then
  begin
    if not lisa_NDInit(Col, 0, 0, 0) then
      Exit;
    Col.NDims := 1;
    Col.Shape[0] := 0;
    lisa_TableAddComputedColumn :=
      lisa_TableAddColumn(T, Name, Col);
    Exit;
  end;
  lisa_NDInit(Col, T.RowCount, 0, 0);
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
  lisa_TableAddComputedColumn := lisa_TableAddColumn(T, Name, Col);
end;

function lisa_TableFilterRows(var T: lisa_Table;
  var Mask: lisa_BoolArray; var R: lisa_Table): Boolean;
var
  C, I, Count, Dest: Integer;
  Col: lisa_NdVal;
  Ok: Boolean;
begin
  lisa_TLastError := lisa_TErrNone;
  lisa_TableFilterRows := False;
  lisa_TableInit(R);
  Count := 0;
  for I := 0 to T.RowCount - 1 do
    if Mask[I] then
      Inc(Count);
  for C := 0 to T.ColCount - 1 do
  begin
    if Count = 0 then
    begin
      lisa_NDInit(Col, 1, 0, 0);
      Col.Shape[0] := 0;
    end
    else
      lisa_NDInit(Col, Count, 0, 0);
    Dest := 0;
    for I := 0 to T.RowCount - 1 do
      if Mask[I] then
      begin
        Col.Data[Dest] := T.Cols[C].Data.Data[I];
        Inc(Dest);
      end;
    Ok := lisa_TableAddColumn(R, T.Cols[C].Name, Col);
    if not Ok then
      Exit;
  end;
  if T.ColCount = 0 then
    R.RowCount := Count;
  lisa_TableFilterRows := True;
end;

function lisa_TableSelectColumns(var T: lisa_Table;
  var Names: lisa_NameList; var R: lisa_Table): Boolean;
var
  I, Idx: Integer;
  Ok: Boolean;
begin
  lisa_TLastError := lisa_TErrNone;
  lisa_TableSelectColumns := False;
  lisa_TableInit(R);
  for I := 0 to Names.Count - 1 do
  begin
    Idx := RequireCol(T, Names.Names[I]);
    if Idx < 0 then
      Exit;
    Ok := lisa_TableAddColumn(R, Names.Names[I], T.Cols[Idx].Data);
    if not Ok then
      Exit;
  end;
  if Names.Count = 0 then
    R.RowCount := T.RowCount;
  lisa_TableSelectColumns := True;
end;

function lisa_TableSortBy(var T: lisa_Table; Name: lisa_ColName;
  Ascending: Boolean; var R: lisa_Table): Boolean;
var
  KeyCol, I, J, KeyRow: Integer;
  Order: array[0..255] of Integer;
  AVal, BVal: Double;
  Less: Boolean;
  C: Integer;
  Col: lisa_NdVal;
  Ok: Boolean;
begin
  lisa_TLastError := lisa_TErrNone;
  lisa_TableSortBy := False;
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
  lisa_TableInit(R);
  for C := 0 to T.ColCount - 1 do
  begin
    if T.RowCount = 0 then
    begin
      lisa_NDInit(Col, 1, 0, 0);
      Col.Shape[0] := 0;
    end
    else
      lisa_NDInit(Col, T.RowCount, 0, 0);
    for I := 0 to T.RowCount - 1 do
      Col.Data[I] := T.Cols[C].Data.Data[Order[I]];
    Ok := lisa_TableAddColumn(R, T.Cols[C].Name, Col);
    if not Ok then
      Exit;
  end;
  if T.ColCount = 0 then
    R.RowCount := T.RowCount;
  lisa_TableSortBy := True;
end;

function lisa_TableHead(var T: lisa_Table; N: Integer;
  var R: lisa_Table): Boolean;
var
  C, I, Count: Integer;
  Col: lisa_NdVal;
  Ok: Boolean;
begin
  lisa_TLastError := lisa_TErrNone;
  lisa_TableHead := False;
  if N < 0 then
  begin
    lisa_TLastError := lisa_TErrLength;
    Exit;
  end;
  Count := N;
  if Count > T.RowCount then
    Count := T.RowCount;
  lisa_TableInit(R);
  for C := 0 to T.ColCount - 1 do
  begin
    if Count = 0 then
    begin
      lisa_NDInit(Col, 1, 0, 0);
      Col.Shape[0] := 0;
    end
    else
      lisa_NDInit(Col, Count, 0, 0);
    for I := 0 to Count - 1 do
      Col.Data[I] := T.Cols[C].Data.Data[I];
    Ok := lisa_TableAddColumn(R, T.Cols[C].Name, Col);
    if not Ok then
      Exit;
  end;
  if T.ColCount = 0 then
    R.RowCount := Count;
  lisa_TableHead := True;
end;

function lisa_TableDropColumn(var T: lisa_Table;
  Name: string): Boolean;
var
  Idx, I: Integer;
begin
  lisa_TLastError := lisa_TErrNone;
  lisa_TableDropColumn := False;
  Idx := RequireCol(T, Name);
  if Idx < 0 then
    Exit;
  for I := Idx to T.ColCount - 2 do
    T.Cols[I] := T.Cols[I + 1];
  Dec(T.ColCount);
  lisa_TableDropColumn := True;
end;

function lisa_TableRenameColumn(var T: lisa_Table;
  OldName: lisa_ColName; NewName: string): Boolean;
var
  Idx: Integer;
begin
  lisa_TLastError := lisa_TErrNone;
  lisa_TableRenameColumn := False;
  Idx := RequireCol(T, OldName);
  if Idx < 0 then
    Exit;
  if lisa_TableFindColumn(T, NewName) >= 0 then
  begin
    lisa_TLastError := lisa_TErrDuplicate;
    Exit;
  end;
  T.Cols[Idx].Name := NewName;
  lisa_TableRenameColumn := True;
end;

function lisa_TableColumnCountNonNaN(var T: lisa_Table;
  Name: string): Integer;
var
  Idx, I, Cnt: Integer;
begin
  lisa_TLastError := lisa_TErrNone;
  Cnt := 0;
  Idx := RequireCol(T, Name);
  if Idx >= 0 then
    for I := 0 to T.RowCount - 1 do
      if not IsNanBits(T.Cols[Idx].Data.Data[I]) then
        Inc(Cnt);
  lisa_TableColumnCountNonNaN := Cnt;
end;

function lisa_TableColumnSum(var T: lisa_Table;
  Name: string): Double;
var
  Idx, I: Integer;
  S: Double;
begin
  lisa_TLastError := lisa_TErrNone;
  S := 0.0;
  Idx := RequireCol(T, Name);
  if Idx >= 0 then
    for I := 0 to T.RowCount - 1 do
      if not IsNanBits(T.Cols[Idx].Data.Data[I]) then
        S := S + T.Cols[Idx].Data.Data[I];
  lisa_TableColumnSum := S;
end;

function lisa_TableColumnMean(var T: lisa_Table;
  Name: string): Double;
var
  Cnt: Integer;
begin
  lisa_TLastError := lisa_TErrNone;
  Cnt := lisa_TableColumnCountNonNaN(T, Name);
  if Cnt = 0 then
  begin
    if lisa_TLastError = lisa_TErrNone then
      lisa_TLastError := lisa_TErrEmpty;
    lisa_TableColumnMean := 0.0;
    Exit;
  end;
  lisa_TableColumnMean := lisa_TableColumnSum(T, Name) / Cnt;
end;

function lisa_TableColumnMin(var T: lisa_Table;
  Name: string): Double;
var
  Idx, I: Integer;
  M: Double;
  Found: Boolean;
begin
  lisa_TLastError := lisa_TErrNone;
  lisa_TableColumnMin := 0.0;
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
    lisa_TLastError := lisa_TErrEmpty;
    Exit;
  end;
  lisa_TableColumnMin := M;
end;

function lisa_TableColumnMax(var T: lisa_Table;
  Name: string): Double;
var
  Idx, I: Integer;
  M: Double;
  Found: Boolean;
begin
  lisa_TLastError := lisa_TErrNone;
  lisa_TableColumnMax := 0.0;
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
    lisa_TLastError := lisa_TErrEmpty;
    Exit;
  end;
  lisa_TableColumnMax := M;
end;

function lisa_TableGroupBy(var T: lisa_Table; KeyCol: lisa_ColName;
  ValCol: lisa_ColName; Agg: Integer; var R: lisa_Table): Boolean;
var
  KIdx, VIdx, I, G, GS: Integer;
  Keys, Sums, Mins, Maxs: lisa_FlatData;
  Counts: array[0..255] of Integer;
  KeyVal, Val: Double;
  Found: Boolean;
  KeysCol, ValsCol: lisa_NdVal;
  AggName: string;
  Ok: Boolean;
begin
  lisa_TLastError := lisa_TErrNone;
  lisa_TableGroupBy := False;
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
    lisa_AggSum: AggName := 'sum';
    lisa_AggMean: AggName := 'mean';
    lisa_AggMin: AggName := 'min';
    lisa_AggMax: AggName := 'max';
    else AggName := 'count';
  end;
  lisa_TableInit(R);
  if Keys.Count = 0 then
  begin
    lisa_NDInit(KeysCol, 1, 0, 0);
    KeysCol.Shape[0] := 0;
    lisa_NDInit(ValsCol, 1, 0, 0);
    ValsCol.Shape[0] := 0;
  end
  else
  begin
    lisa_NDInit(KeysCol, Keys.Count, 0, 0);
    lisa_NDInit(ValsCol, Keys.Count, 0, 0);
    for G := 0 to Keys.Count - 1 do
    begin
      KeysCol.Data[G] := Keys.Data[G];
      Found := Counts[G] > 0;
      case Agg of
        lisa_AggSum: ValsCol.Data[G] := Sums.Data[G];
        lisa_AggMean:
          if Found then
            ValsCol.Data[G] := Sums.Data[G] / Counts[G]
          else
            ValsCol.Data[G] := lisa_NaN;
        lisa_AggMin:
          if Found then
            ValsCol.Data[G] := Mins.Data[G]
          else
            ValsCol.Data[G] := lisa_NaN;
        lisa_AggMax:
          if Found then
            ValsCol.Data[G] := Maxs.Data[G]
          else
            ValsCol.Data[G] := lisa_NaN;
        else ValsCol.Data[G] := Counts[G];
      end;
    end;
  end;
  Ok := lisa_TableAddColumn(R, KeyCol, KeysCol);
  if not Ok then
    Exit;
  Ok := lisa_TableAddColumn(R, ValCol + '_' + AggName, ValsCol);
  if not Ok then
    Exit;
  lisa_TableGroupBy := True;
end;

function lisa_TableToNDArray(var T: lisa_Table;
  var A: lisa_NdVal): Boolean;
var
  Rr, C: Integer;
  Ok: Boolean;
begin
  lisa_TLastError := lisa_TErrNone;
  lisa_TableToNDArray := False;
  if T.ColCount = 0 then
  begin
    lisa_NDInit(A, 1, 1, 0);
    A.Shape[0] := T.RowCount;
    A.Shape[1] := 0;
    lisa_TableToNDArray := True;
    Exit;
  end;
  Ok := lisa_NDInit(A, T.RowCount, T.ColCount, 0);
  if not Ok then
    Exit;
  if T.RowCount = 0 then
  begin
    A.Shape[0] := 0;
  end;
  for Rr := 0 to T.RowCount - 1 do
    for C := 0 to T.ColCount - 1 do
      A.Data[Rr * T.ColCount + C] := T.Cols[C].Data.Data[Rr];
  lisa_TableToNDArray := True;
end;

function lisa_TableFromNDArray(var A: lisa_NdVal;
  var Names: lisa_NameList; var T: lisa_Table): Boolean;
var
  C, Rr: Integer;
  Col: lisa_NdVal;
  Ok: Boolean;
begin
  lisa_TLastError := lisa_TErrNone;
  lisa_TableFromNDArray := False;
  if lisa_NDDims(A) <> 2 then
  begin
    lisa_TLastError := lisa_TErrLength;
    Exit;
  end;
  if Names.Count <> lisa_NDShapeDim(A, 1) then
  begin
    lisa_TLastError := lisa_TErrLength;
    Exit;
  end;
  lisa_TableInit(T);
  for C := 0 to Names.Count - 1 do
  begin
    if lisa_NDShapeDim(A, 0) = 0 then
    begin
      lisa_NDInit(Col, 1, 0, 0);
      Col.Shape[0] := 0;
    end
    else
      lisa_NDInit(Col, lisa_NDShapeDim(A, 0), 0, 0);
    for Rr := 0 to lisa_NDShapeDim(A, 0) - 1 do
      Col.Data[Rr] := lisa_NDGet3(A, Rr, C, 0);
    Ok := lisa_TableAddColumn(T, Names.Names[C], Col);
    if not Ok then
      Exit;
  end;
  if Names.Count = 0 then
    T.RowCount := lisa_NDShapeDim(A, 0);
  lisa_TableFromNDArray := True;
end;

procedure lisa_TableCopy(var T: lisa_Table; var R: lisa_Table);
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
