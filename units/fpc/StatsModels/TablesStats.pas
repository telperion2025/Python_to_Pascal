unit TablesStats;

{ TablesStats - the units StatsModels and StatsTime on the columns of a
  table.

  A regression takes the columns by name and adds the intercept, called
  'const', itself, as the formulas of statsmodels do. Rows with a missing
  value in one of the columns are left out, so Fitted and Resid of the
  result have one value for each complete row.

  The other functions of StatsModels and StatsTime need no counterpart
  here, because they take the result of Tables.TableColumnValues:

    D := StatsTime.Stl(Tables.TableColumnValues(T, 'sales'), 12);
    TablesStats.TableAddDecomposition(T, 'sales_', D);

  Own infrastructure; the results are those of the two units. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Tables, StatsModels, StatsTime;

{ sm.OLS(df[YCol], sm.add_constant(df[XCols])).fit() }
function TableOls(const T: TTable; const YCol: string;
  const XCols: array of string; AddConst: Boolean = True): TOlsResult;
{ The main table of results.summary(): term, coef, std_err, t, p_value,
  lower and upper }
function TableOlsCoefs(const R: TOlsResult; Alpha: Double = 0.05): TTable;
{ RollingOLS(df[YCol], sm.add_constant(df[XCols]), window=Window).fit():
  for each regressor the column Prefix + name, and with Bounds also
  Prefix + name + '_lower' and '_upper', the limits that
  plot_recursive_coefficient draws. Keys as in TablesTime. }
procedure TableRollingOls(var T: TTable; const Prefix, YCol: string;
  const XCols: array of string; Window: Integer;
  const Keys: array of string; AddConst: Boolean = True;
  Bounds: Boolean = False; Alpha: Double = 0.05);
{ The columns Prefix + 'trend', 'seasonal' and 'resid'; with several
  periods 'seasonal_24', 'seasonal_168' and so on }
procedure TableAddDecomposition(var T: TTable; const Prefix: string;
  const D: TDecomposition);

implementation

uses
  MathX;

const
  cConst = 'const';

{ The regressors as columns, with their names }
procedure TakeRegressors(const T: TTable; const XCols: array of string;
  AddConst: Boolean; out X: TStatsMatrix; out Names: TStringArray);
var
  I, First: Integer;
begin
  X := nil;
  Names := nil;
  { 1 with a constant, else 0: where the given columns begin }
  First := Ord(AddConst);
  SetLength(X, First + Length(XCols));
  SetLength(Names, First + Length(XCols));
  if AddConst then
  begin
    Names[0] := cConst;
    SetLength(X[0], Tables.TableRowCount(T));
    for I := 0 to High(X[0]) do
      X[0][I] := 1.0;
  end;
  for I := 0 to High(XCols) do
  begin
    Names[First + I] := XCols[I];
    X[First + I] := TDoubleArray(Tables.TableColumnValues(T, XCols[I]));
  end;
end;

function TableOls(const T: TTable; const YCol: string;
  const XCols: array of string; AddConst: Boolean): TOlsResult;
  { entry point }
var
  Complete: TTable;
  Columns: array of string = nil;
  X: TStatsMatrix;
  Names: TStringArray;
  I: Integer;
begin
  SetLength(Columns, Length(XCols) + 1);
  Columns[0] := YCol;
  for I := 0 to High(XCols) do
    Columns[I + 1] := XCols[I];
  { the rows with a value in every column; missing ones would spoil the
    regression }
  Complete := Tables.TableDropMissing(T, Columns);
  TakeRegressors(Complete, XCols, AddConst, X, Names);
  Result := StatsModels.Ols(
    TDoubleArray(Tables.TableColumnValues(Complete, YCol)), X);
  Result.Names := Names;
end;

function TableOlsCoefs(const R: TOlsResult; Alpha: Double): TTable;
var
  Lower, Upper: TDoubleArray;
begin
  if Length(R.Names) <> Length(R.Params) then
    raise EStatsError.Create('TableOlsCoefs needs a name for every ' +
      'coefficient, as TableOls gives them');
  { the interval belongs to the same coefficients, so it goes into the same
    table }
  StatsModels.OlsConfInt(R, Lower, Upper, Alpha);
  Result := Tables.TableCreate;
  Tables.TableAddStringColumn(Result, 'term', TTableStringData(R.Names));
  Tables.TableAddColumn(Result, 'coef', TTableColumnData(R.Params));
  Tables.TableAddColumn(Result, 'std_err', TTableColumnData(R.StdErr));
  Tables.TableAddColumn(Result, 't', TTableColumnData(R.TValues));
  Tables.TableAddColumn(Result, 'p_value', TTableColumnData(R.PValues));
  Tables.TableAddColumn(Result, 'lower', TTableColumnData(Lower));
  Tables.TableAddColumn(Result, 'upper', TTableColumnData(Upper));
end;

{ Puts a float column in place }
procedure PutFloats(var T: TTable; const Name: string;
  const Values: TDoubleArray);
var
  C: TTableColumn;
begin
  C := Default(TTableColumn);
  C.Name := Name;
  C.Kind := tckFloat;
  C.Data := TTableColumnData(Values);
  Tables.TablePutColumn(T, C);
end;

procedure TableRollingOls(var T: TTable; const Prefix, YCol: string;
  const XCols: array of string; Window: Integer;
  const Keys: array of string; AddConst, Bounds: Boolean; Alpha: Double);
  { entry point }
var
  Series: TTableRowGroups;
  Y, PartY: TDoubleArray;
  X, PartX, Lower, Upper: TStatsMatrix;
  { regressor, then coefficient, lower and upper bound }
  Found: array of array[0..2] of TDoubleArray = nil;
  Names: TStringArray;
  R: TRollingOlsResult;
  G, I, J, K, Row: Integer;
begin
  { the columns with their gaps, which RollingOls skips }
  Y := TDoubleArray(Tables.TableColumnValues(T, YCol));
  TakeRegressors(T, XCols, AddConst, X, Names);
  if Length(Keys) > 0 then
    Series := Tables.TableGroupRows(T, Keys)
  else
  { without keys the whole table is one series }
  begin
    Series := nil;
    SetLength(Series, 1, Length(Y));
    for I := 0 to High(Y) do
      Series[0][I] := I;
  end;
  SetLength(Found, Length(X));
  for J := 0 to High(X) do
    for K := 0 to 2 do
    begin
      SetLength(Found[J][K], Length(Y));
      { rows without a full window stay missing }
      for I := 0 to High(Y) do
        Found[J][K][I] := MathX.NaN;
    end;
  for G := 0 to High(Series) do
  begin
    { the rows of this group, close together and in order }
    PartY := nil;
    PartX := nil;
    SetLength(PartY, Length(Series[G]));
    SetLength(PartX, Length(X), Length(Series[G]));
    for I := 0 to High(Series[G]) do
    begin
      Row := Series[G][I];
      PartY[I] := Y[Row];
      for J := 0 to High(X) do
        PartX[J][I] := X[J][Row];
    end;
    R := StatsModels.RollingOls(PartY, PartX, Window);
    StatsModels.RollingOlsConfInt(R, Lower, Upper, Alpha);
    { back to the places in the table }
    for I := 0 to High(Series[G]) do
    begin
      Row := Series[G][I];
      for J := 0 to High(X) do
      begin
        Found[J][0][Row] := R.Params[J][I];
        Found[J][1][Row] := Lower[J][I];
        Found[J][2][Row] := Upper[J][I];
      end;
    end;
  end;
  { a column for each regressor, and two for its bounds }
  for J := 0 to High(X) do
  begin
    PutFloats(T, Prefix + Names[J], Found[J][0]);
    if Bounds then
    begin
      PutFloats(T, Prefix + Names[J] + '_lower', Found[J][1]);
      PutFloats(T, Prefix + Names[J] + '_upper', Found[J][2]);
    end;
  end;
end;

procedure TableAddDecomposition(var T: TTable; const Prefix: string;
  const D: TDecomposition);
  { entry point }
var
  I: Integer;
begin
  if Length(D.Trend) <> Tables.TableRowCount(T) then
    raise EStatsError.CreateFmt('the decomposition has %d values and the ' +
      'table %d rows', [Length(D.Trend), Tables.TableRowCount(T)]);
  PutFloats(T, Prefix + 'trend', D.Trend);
  { one season needs no number in its name; several are told apart by their
    period }
  if Length(D.Seasonal) = 1 then
    PutFloats(T, Prefix + 'seasonal', D.Seasonal[0])
  else
    for I := 0 to High(D.Seasonal) do
      PutFloats(T, Prefix + 'seasonal_' + IntToStr(D.Periods[I]),
        D.Seasonal[I]);
  PutFloats(T, Prefix + 'resid', D.Resid);
end;

end.
