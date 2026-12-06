unit mac_tables;

{ mac_tables - Macintosh Pascal dialect table subset (M9).

  Down-port subset of units/fpc/Tables/Tables.pas (own
  infrastructure, pandas-shaped): at most 16 named float64 columns
  (mac_ndarray 1-D storage, <= 256 rows), NaN = missing. Implements
  add column/row/scalar column, computed columns, cell access,
  head, column select/drop/rename, boolean-mask filter, stable
  sort (NaN last both directions), NaN-skipping reductions, and
  group-by aggregation (first-appearance order, NaN keys dropped)
  by linear scan. Indexes/joins/string columns are documented
  gaps, as in the FPC unit.

  Errors set mac_TLastError:
    1 = duplicate column, 2 = length mismatch, 3 = no such column,
    4 = row out of range, 5 = empty reduction, 6 = capacity

  Verified here by compiling and running with FPC in macpas mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode macpas}

interface

uses mac_ndarray, mac_mathx;

const
  mac_MaxCols = 16;
  mac_TErrNone = 0;
  mac_TErrDuplicate = 1;
  mac_TErrLength = 2;
  mac_TErrNoColumn = 3;
  mac_TErrRow = 4;
  mac_TErrEmpty = 5;
  mac_TErrCapacity = 6;

  mac_AggSum = 0;
  mac_AggMean = 1;
  mac_AggMin = 2;
  mac_AggMax = 3;
  mac_AggCount = 4;

type
  mac_ColName = string[63];

  mac_TableCol = record
    Name: mac_ColName;
    Data: mac_NdVal;
  end;

  mac_Table = record
    Cols: array[0..mac_MaxCols - 1] of mac_TableCol;
    ColCount: Integer;
    RowCount: Integer;
  end;

  mac_NameList = record
    Names: array[0..15] of mac_ColName;
    Count: Integer;
  end;

  mac_BoolArray = array[0..255] of Boolean;

var
  mac_TLastError: Integer;

procedure mac_TableInit(var T: mac_Table);
function mac_TableAddColumn(var T: mac_Table; Name: mac_ColName;
  var ColData: mac_NdVal): Boolean;
function mac_TableAddColumnScalar(var T: mac_Table;
  Name: mac_ColName; V: Double): Boolean;
function mac_TableAddRow(var T: mac_Table;
  var Values: mac_FlatData): Boolean;
function mac_TableColumnCount(var T: mac_Table): Integer;
function mac_TableRowCount(var T: mac_Table): Integer;
function mac_TableFindColumn(var T: mac_Table;
  Name: string): Integer;
procedure mac_TableColumnName(var T: mac_Table; Index: Integer;
  var Name: mac_ColName);
function mac_TableGet(var T: mac_Table; Row: Integer;
  Name: mac_ColName; var V: Double): Boolean;
function mac_TableSet(var T: mac_Table; Row: Integer;
  Name: mac_ColName; V: Double): Boolean;
function mac_TableColumnValues(var T: mac_Table; Name: mac_ColName;
  var OutCol: mac_NdVal): Boolean;
function mac_TableAddComputedColumn(var T: mac_Table;
  Name: mac_ColName; AName: string; BName: string;
  Op: Integer): Boolean;
function mac_TableFilterRows(var T: mac_Table;
  var Mask: mac_BoolArray; var R: mac_Table): Boolean;
function mac_TableSelectColumns(var T: mac_Table;
  var Names: mac_NameList; var R: mac_Table): Boolean;
function mac_TableSortBy(var T: mac_Table; Name: mac_ColName;
  Ascending: Boolean; var R: mac_Table): Boolean;
function mac_TableHead(var T: mac_Table; N: Integer;
  var R: mac_Table): Boolean;
function mac_TableDropColumn(var T: mac_Table;
  Name: string): Boolean;
function mac_TableRenameColumn(var T: mac_Table;
  OldName: mac_ColName; NewName: string): Boolean;
function mac_TableColumnSum(var T: mac_Table;
  Name: string): Double;
function mac_TableColumnMean(var T: mac_Table;
  Name: string): Double;
function mac_TableColumnMin(var T: mac_Table;
  Name: string): Double;
function mac_TableColumnMax(var T: mac_Table;
  Name: string): Double;
function mac_TableColumnCountNonNaN(var T: mac_Table;
  Name: string): Integer;
function mac_TableGroupBy(var T: mac_Table; KeyCol: mac_ColName;
  ValCol: mac_ColName; Agg: Integer; var R: mac_Table): Boolean;
function mac_TableToNDArray(var T: mac_Table;
  var A: mac_NdVal): Boolean;
function mac_TableFromNDArray(var A: mac_NdVal;
  var Names: mac_NameList; var T: mac_Table): Boolean;
procedure mac_TableCopy(var T: mac_Table; var R: mac_Table);

implementation

function IsNanBits(V: Double): Boolean;
var
  Res: Boolean;
begin
  Res := mac_IsNan(V);
  IsNanBits := Res;
end;

function RequireCol(var T: mac_Table; Name: string): Integer;
var
  Idx: Integer;
begin
  Idx := mac_TableFindColumn(T, Name);
  if Idx < 0 then
    mac_TLastError := mac_TErrNoColumn;
  RequireCol := Idx;
end;

procedure mac_TableInit(var T: mac_Table);
begin
  T.ColCount := 0;
  T.RowCount := 0;
  mac_TLastError := mac_TErrNone;
end;

function mac_TableFindColumn(var T: mac_Table;
  Name: string): Integer;
var
  I: Integer;
begin
  mac_TableFindColumn := -1;
  for I := 0 to T.ColCount - 1 do
    if T.Cols[I].Name = Name then
      mac_TableFindColumn := I;
end;

function mac_TableAddColumn(var T: mac_Table; Name: mac_ColName;
  var ColData: mac_NdVal): Boolean;
begin
  mac_TLastError := mac_TErrNone;
  mac_TableAddColumn := False;
  if mac_TableFindColumn(T, Name) >= 0 then
  begin
    mac_TLastError := mac_TErrDuplicate;
    Exit;
  end;
  if T.ColCount >= mac_MaxCols then
  begin
    mac_TLastError := mac_TErrCapacity;
    Exit;
  end;
  if mac_NDDims(ColData) <> 1 then
  begin
    mac_TLastError := mac_TErrLength;
    Exit;
  end;
  if T.ColCount = 0 then
    T.RowCount := mac_NDSize(ColData)
  else if mac_NDSize(ColData) <> T.RowCount then
  begin
    mac_TLastError := mac_TErrLength;
    Exit;
  end;
  T.Cols[T.ColCount].Name := Name;
  T.Cols[T.ColCount].Data := ColData;
  Inc(T.ColCount);
  mac_TableAddColumn := True;
end;

function mac_TableAddColumnScalar(var T: mac_Table;
  Name: mac_ColName; V: Double): Boolean;
var
  Col: mac_NdVal;
  Ok: Boolean;
begin
  mac_TLastError := mac_TErrNone;
  if T.ColCount = 0 then
  begin
    mac_NDInit(Col, 0, 0, 0);
    Col.NDims := 1;
    Col.Shape[0] := 0;
    Col.Shape[1] := 0;
    Col.Shape[2] := 0;
    mac_TableAddColumnScalar := mac_TableAddColumn(T, Name, Col);
    Exit;
  end;
  Ok := mac_NDInit(Col, T.RowCount, 0, 0);
  mac_NDFill(Col, V);
  mac_TableAddColumnScalar := mac_TableAddColumn(T, Name, Col);
end;

function mac_TableAddRow(var T: mac_Table;
  var Values: mac_FlatData): Boolean;
var
  C: Integer;
begin
  mac_TLastError := mac_TErrNone;
  mac_TableAddRow := False;
  if T.ColCount = 0 then
  begin
    mac_TLastError := mac_TErrNoColumn;
    Exit;
  end;
  if Values.Count <> T.ColCount then
  begin
    mac_TLastError := mac_TErrLength;
    Exit;
  end;
  if T.RowCount >= mac_MaxElems then
  begin
    mac_TLastError := mac_TErrCapacity;
    Exit;
  end;
  for C := 0 to T.ColCount - 1 do
  begin
    T.Cols[C].Data.Data[T.RowCount] := Values.Data[C];
    Inc(T.Cols[C].Data.Shape[0]);
  end;
  Inc(T.RowCount);
  mac_TableAddRow := True;
end;

function mac_TableColumnCount(var T: mac_Table): Integer;
begin
  mac_TableColumnCount := T.ColCount;
end;

function mac_TableRowCount(var T: mac_Table): Integer;
begin
  mac_TableRowCount := T.RowCount;
end;

procedure mac_TableColumnName(var T: mac_Table; Index: Integer;
  var Name: mac_ColName);
begin
  if (Index < 0) or (Index >= T.ColCount) then
    Name := ''
  else
    Name := T.Cols[Index].Name;
end;

function CheckRowIndex(var T: mac_Table; Row: Integer): Boolean;
begin
  if (Row < 0) or (Row >= T.RowCount) then
  begin
    mac_TLastError := mac_TErrRow;
    CheckRowIndex := False;
  end
  else
    CheckRowIndex := True;
end;

function mac_TableGet(var T: mac_Table; Row: Integer;
  Name: mac_ColName; var V: Double): Boolean;
var
  Idx: Integer;
begin
  mac_TLastError := mac_TErrNone;
  V := 0.0;
  mac_TableGet := False;
  Idx := RequireCol(T, Name);
  if Idx < 0 then
    Exit;
  if not CheckRowIndex(T, Row) then
    Exit;
  V := T.Cols[Idx].Data.Data[Row];
  mac_TableGet := True;
end;

function mac_TableSet(var T: mac_Table; Row: Integer;
  Name: mac_ColName; V: Double): Boolean;
var
  Idx: Integer;
begin
  mac_TLastError := mac_TErrNone;
  mac_TableSet := False;
  Idx := RequireCol(T, Name);
  if Idx < 0 then
    Exit;
  if not CheckRowIndex(T, Row) then
    Exit;
  T.Cols[Idx].Data.Data[Row] := V;
  mac_TableSet := True;
end;

function mac_TableColumnValues(var T: mac_Table; Name: mac_ColName;
  var OutCol: mac_NdVal): Boolean;
var
  Idx: Integer;
begin
  mac_TLastError := mac_TErrNone;
  mac_TableColumnValues := False;
  Idx := RequireCol(T, Name);
  if Idx < 0 then
    Exit;
  OutCol := T.Cols[Idx].Data;
  mac_TableColumnValues := True;
end;

function mac_TableAddComputedColumn(var T: mac_Table;
  Name: mac_ColName; AName: string; BName: string;
  Op: Integer): Boolean;
var
  ACol, BCol, R: Integer;
  Col: mac_NdVal;
begin
  mac_TLastError := mac_TErrNone;
  mac_TableAddComputedColumn := False;
  ACol := RequireCol(T, AName);
  if ACol < 0 then
    Exit;
  BCol := RequireCol(T, BName);
  if BCol < 0 then
    Exit;
  if T.RowCount = 0 then
  begin
    if not mac_NDInit(Col, 0, 0, 0) then
      Exit;
    Col.NDims := 1;
    Col.Shape[0] := 0;
    mac_TableAddComputedColumn :=
      mac_TableAddColumn(T, Name, Col);
    Exit;
  end;
  mac_NDInit(Col, T.RowCount, 0, 0);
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
  mac_TableAddComputedColumn := mac_TableAddColumn(T, Name, Col);
end;

function mac_TableFilterRows(var T: mac_Table;
  var Mask: mac_BoolArray; var R: mac_Table): Boolean;
var
  C, I, Count, Dest: Integer;
  Col: mac_NdVal;
  Ok: Boolean;
begin
  mac_TLastError := mac_TErrNone;
  mac_TableFilterRows := False;
  mac_TableInit(R);
  Count := 0;
  for I := 0 to T.RowCount - 1 do
    if Mask[I] then
      Inc(Count);
  for C := 0 to T.ColCount - 1 do
  begin
    if Count = 0 then
    begin
      mac_NDInit(Col, 1, 0, 0);
      Col.Shape[0] := 0;
    end
    else
      mac_NDInit(Col, Count, 0, 0);
    Dest := 0;
    for I := 0 to T.RowCount - 1 do
      if Mask[I] then
      begin
        Col.Data[Dest] := T.Cols[C].Data.Data[I];
        Inc(Dest);
      end;
    Ok := mac_TableAddColumn(R, T.Cols[C].Name, Col);
    if not Ok then
      Exit;
  end;
  if T.ColCount = 0 then
    R.RowCount := Count;
  mac_TableFilterRows := True;
end;

function mac_TableSelectColumns(var T: mac_Table;
  var Names: mac_NameList; var R: mac_Table): Boolean;
var
  I, Idx: Integer;
  Ok: Boolean;
begin
  mac_TLastError := mac_TErrNone;
  mac_TableSelectColumns := False;
  mac_TableInit(R);
  for I := 0 to Names.Count - 1 do
  begin
    Idx := RequireCol(T, Names.Names[I]);
    if Idx < 0 then
      Exit;
    Ok := mac_TableAddColumn(R, Names.Names[I], T.Cols[Idx].Data);
    if not Ok then
      Exit;
  end;
  if Names.Count = 0 then
    R.RowCount := T.RowCount;
  mac_TableSelectColumns := True;
end;

function mac_TableSortBy(var T: mac_Table; Name: mac_ColName;
  Ascending: Boolean; var R: mac_Table): Boolean;
var
  KeyCol, I, J, KeyRow: Integer;
  Order: array[0..255] of Integer;
  AVal, BVal: Double;
  Less: Boolean;
  C: Integer;
  Col: mac_NdVal;
  Ok: Boolean;
begin
  mac_TLastError := mac_TErrNone;
  mac_TableSortBy := False;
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
  mac_TableInit(R);
  for C := 0 to T.ColCount - 1 do
  begin
    if T.RowCount = 0 then
    begin
      mac_NDInit(Col, 1, 0, 0);
      Col.Shape[0] := 0;
    end
    else
      mac_NDInit(Col, T.RowCount, 0, 0);
    for I := 0 to T.RowCount - 1 do
      Col.Data[I] := T.Cols[C].Data.Data[Order[I]];
    Ok := mac_TableAddColumn(R, T.Cols[C].Name, Col);
    if not Ok then
      Exit;
  end;
  if T.ColCount = 0 then
    R.RowCount := T.RowCount;
  mac_TableSortBy := True;
end;

function mac_TableHead(var T: mac_Table; N: Integer;
  var R: mac_Table): Boolean;
var
  C, I, Count: Integer;
  Col: mac_NdVal;
  Ok: Boolean;
begin
  mac_TLastError := mac_TErrNone;
  mac_TableHead := False;
  if N < 0 then
  begin
    mac_TLastError := mac_TErrLength;
    Exit;
  end;
  Count := N;
  if Count > T.RowCount then
    Count := T.RowCount;
  mac_TableInit(R);
  for C := 0 to T.ColCount - 1 do
  begin
    if Count = 0 then
    begin
      mac_NDInit(Col, 1, 0, 0);
      Col.Shape[0] := 0;
    end
    else
      mac_NDInit(Col, Count, 0, 0);
    for I := 0 to Count - 1 do
      Col.Data[I] := T.Cols[C].Data.Data[I];
    Ok := mac_TableAddColumn(R, T.Cols[C].Name, Col);
    if not Ok then
      Exit;
  end;
  if T.ColCount = 0 then
    R.RowCount := Count;
  mac_TableHead := True;
end;

function mac_TableDropColumn(var T: mac_Table;
  Name: string): Boolean;
var
  Idx, I: Integer;
begin
  mac_TLastError := mac_TErrNone;
  mac_TableDropColumn := False;
  Idx := RequireCol(T, Name);
  if Idx < 0 then
    Exit;
  for I := Idx to T.ColCount - 2 do
    T.Cols[I] := T.Cols[I + 1];
  Dec(T.ColCount);
  mac_TableDropColumn := True;
end;

function mac_TableRenameColumn(var T: mac_Table;
  OldName: mac_ColName; NewName: string): Boolean;
var
  Idx: Integer;
begin
  mac_TLastError := mac_TErrNone;
  mac_TableRenameColumn := False;
  Idx := RequireCol(T, OldName);
  if Idx < 0 then
    Exit;
  if mac_TableFindColumn(T, NewName) >= 0 then
  begin
    mac_TLastError := mac_TErrDuplicate;
    Exit;
  end;
  T.Cols[Idx].Name := NewName;
  mac_TableRenameColumn := True;
end;

function mac_TableColumnCountNonNaN(var T: mac_Table;
  Name: string): Integer;
var
  Idx, I, Cnt: Integer;
begin
  mac_TLastError := mac_TErrNone;
  Cnt := 0;
  Idx := RequireCol(T, Name);
  if Idx >= 0 then
    for I := 0 to T.RowCount - 1 do
      if not IsNanBits(T.Cols[Idx].Data.Data[I]) then
        Inc(Cnt);
  mac_TableColumnCountNonNaN := Cnt;
end;

function mac_TableColumnSum(var T: mac_Table;
  Name: string): Double;
var
  Idx, I: Integer;
  S: Double;
begin
  mac_TLastError := mac_TErrNone;
  S := 0.0;
  Idx := RequireCol(T, Name);
  if Idx >= 0 then
    for I := 0 to T.RowCount - 1 do
      if not IsNanBits(T.Cols[Idx].Data.Data[I]) then
        S := S + T.Cols[Idx].Data.Data[I];
  mac_TableColumnSum := S;
end;

function mac_TableColumnMean(var T: mac_Table;
  Name: string): Double;
var
  Cnt: Integer;
begin
  mac_TLastError := mac_TErrNone;
  Cnt := mac_TableColumnCountNonNaN(T, Name);
  if Cnt = 0 then
  begin
    if mac_TLastError = mac_TErrNone then
      mac_TLastError := mac_TErrEmpty;
    mac_TableColumnMean := 0.0;
    Exit;
  end;
  mac_TableColumnMean := mac_TableColumnSum(T, Name) / Cnt;
end;

function mac_TableColumnMin(var T: mac_Table;
  Name: string): Double;
var
  Idx, I: Integer;
  M: Double;
  Found: Boolean;
begin
  mac_TLastError := mac_TErrNone;
  mac_TableColumnMin := 0.0;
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
    mac_TLastError := mac_TErrEmpty;
    Exit;
  end;
  mac_TableColumnMin := M;
end;

function mac_TableColumnMax(var T: mac_Table;
  Name: string): Double;
var
  Idx, I: Integer;
  M: Double;
  Found: Boolean;
begin
  mac_TLastError := mac_TErrNone;
  mac_TableColumnMax := 0.0;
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
    mac_TLastError := mac_TErrEmpty;
    Exit;
  end;
  mac_TableColumnMax := M;
end;

function mac_TableGroupBy(var T: mac_Table; KeyCol: mac_ColName;
  ValCol: mac_ColName; Agg: Integer; var R: mac_Table): Boolean;
var
  KIdx, VIdx, I, G, GS: Integer;
  Keys, Sums, Mins, Maxs: mac_FlatData;
  Counts: array[0..255] of Integer;
  KeyVal, Val: Double;
  Found: Boolean;
  KeysCol, ValsCol: mac_NdVal;
  AggName: string;
  Ok: Boolean;
begin
  mac_TLastError := mac_TErrNone;
  mac_TableGroupBy := False;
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
    mac_AggSum: AggName := 'sum';
    mac_AggMean: AggName := 'mean';
    mac_AggMin: AggName := 'min';
    mac_AggMax: AggName := 'max';
    else AggName := 'count';
  end;
  mac_TableInit(R);
  if Keys.Count = 0 then
  begin
    mac_NDInit(KeysCol, 1, 0, 0);
    KeysCol.Shape[0] := 0;
    mac_NDInit(ValsCol, 1, 0, 0);
    ValsCol.Shape[0] := 0;
  end
  else
  begin
    mac_NDInit(KeysCol, Keys.Count, 0, 0);
    mac_NDInit(ValsCol, Keys.Count, 0, 0);
    for G := 0 to Keys.Count - 1 do
    begin
      KeysCol.Data[G] := Keys.Data[G];
      Found := Counts[G] > 0;
      case Agg of
        mac_AggSum: ValsCol.Data[G] := Sums.Data[G];
        mac_AggMean:
          if Found then
            ValsCol.Data[G] := Sums.Data[G] / Counts[G]
          else
            ValsCol.Data[G] := mac_NaN;
        mac_AggMin:
          if Found then
            ValsCol.Data[G] := Mins.Data[G]
          else
            ValsCol.Data[G] := mac_NaN;
        mac_AggMax:
          if Found then
            ValsCol.Data[G] := Maxs.Data[G]
          else
            ValsCol.Data[G] := mac_NaN;
        else ValsCol.Data[G] := Counts[G];
      end;
    end;
  end;
  Ok := mac_TableAddColumn(R, KeyCol, KeysCol);
  if not Ok then
    Exit;
  Ok := mac_TableAddColumn(R, ValCol + '_' + AggName, ValsCol);
  if not Ok then
    Exit;
  mac_TableGroupBy := True;
end;

function mac_TableToNDArray(var T: mac_Table;
  var A: mac_NdVal): Boolean;
var
  Rr, C: Integer;
  Ok: Boolean;
begin
  mac_TLastError := mac_TErrNone;
  mac_TableToNDArray := False;
  if T.ColCount = 0 then
  begin
    mac_NDInit(A, 1, 1, 0);
    A.Shape[0] := T.RowCount;
    A.Shape[1] := 0;
    mac_TableToNDArray := True;
    Exit;
  end;
  Ok := mac_NDInit(A, T.RowCount, T.ColCount, 0);
  if not Ok then
    Exit;
  if T.RowCount = 0 then
  begin
    A.Shape[0] := 0;
  end;
  for Rr := 0 to T.RowCount - 1 do
    for C := 0 to T.ColCount - 1 do
      A.Data[Rr * T.ColCount + C] := T.Cols[C].Data.Data[Rr];
  mac_TableToNDArray := True;
end;

function mac_TableFromNDArray(var A: mac_NdVal;
  var Names: mac_NameList; var T: mac_Table): Boolean;
var
  C, Rr: Integer;
  Col: mac_NdVal;
  Ok: Boolean;
begin
  mac_TLastError := mac_TErrNone;
  mac_TableFromNDArray := False;
  if mac_NDDims(A) <> 2 then
  begin
    mac_TLastError := mac_TErrLength;
    Exit;
  end;
  if Names.Count <> mac_NDShapeDim(A, 1) then
  begin
    mac_TLastError := mac_TErrLength;
    Exit;
  end;
  mac_TableInit(T);
  for C := 0 to Names.Count - 1 do
  begin
    if mac_NDShapeDim(A, 0) = 0 then
    begin
      mac_NDInit(Col, 1, 0, 0);
      Col.Shape[0] := 0;
    end
    else
      mac_NDInit(Col, mac_NDShapeDim(A, 0), 0, 0);
    for Rr := 0 to mac_NDShapeDim(A, 0) - 1 do
      Col.Data[Rr] := mac_NDGet3(A, Rr, C, 0);
    Ok := mac_TableAddColumn(T, Names.Names[C], Col);
    if not Ok then
      Exit;
  end;
  if Names.Count = 0 then
    T.RowCount := mac_NDShapeDim(A, 0);
  mac_TableFromNDArray := True;
end;

procedure mac_TableCopy(var T: mac_Table; var R: mac_Table);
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
