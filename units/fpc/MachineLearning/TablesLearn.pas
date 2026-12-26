unit TablesLearn;

{ TablesLearn - the bridge between Tables and MachineLearning.

  A model learns from columns of numbers, a table holds columns with names:

    Features := TablesLearn.FeatureNames(Train, ['date', 'demand']);
    Model.Fit(TablesLearn.TableMatrix(Train, Features),
      TablesLearn.TableTarget(Train, 'demand'));
    Tables.TableAddColumn(Test, 'forecast', TablesLearn.TablePredict(Model,
      Test, Features));

  Not here: columns that a model remembers by name. The names have to be
  given in the same order for training and forecast. }

{$mode objfpc}{$H+}

interface

uses
  SysUtils, PyTypes, Tables, MachineLearning;

{ The columns with numbers, or with True and False, but not those named in
  Without }
function FeatureNames(const T: TTable; const Without: array of string):
  TStringArray;
{ df[Columns].to_numpy(); a missing value is NaN }
function TableMatrix(const T: TTable; const Columns: TStringArray):
  TMlMatrix;
function TableTarget(const T: TTable; const Column: string): TDoubleArray;
function TablePredict(Model: TRegressor; const T: TTable;
  const Columns: TStringArray): TTableColumnData;
{ Replaces a column of text by the numbers of an encoder. If Fitting, the
  encoder learns from this table first, for ekTarget with the column
  Target. A missing text counts as the category ''. }
procedure TableEncode(var T: TTable; const Column: string;
  Encoder: TCategoryEncoder; Fitting: Boolean; const Target: string = '');
{ feature, importance: the most important first }
function ImportanceTable(const Names: TStringArray;
  const Importance: TDoubleArray): TTable;

implementation

uses
  MathX;

const
  cNumbers = [tckFloat, tckInt, tckBool];

function FeatureNames(const T: TTable; const Without: array of string):
  TStringArray;  { entry point }
var
  Name, Other: string;
  Wanted: Boolean;
begin
  Result := nil;
  for Name in Tables.TableColumnNames(T) do
  begin
    { text and dates must be encoded first }
    Wanted := Tables.TableColumnKindOf(T, Name) in cNumbers;
    for Other in Without do
      if Other = Name then
        Wanted := False;
    if Wanted then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Name;
    end;
  end;
end;

function TableTarget(const T: TTable; const Column: string): TDoubleArray;
  { entry point }
begin
  if not (Tables.TableColumnKindOf(T, Column) in cNumbers) then
    raise EMlError.CreateFmt('column %s does not hold numbers: encode it ' +
      'first', [Column]);
  { whole numbers and Booleans become Double here; missing values are NaN }
  Result := TDoubleArray(Tables.TableColumnValues(T, Column));
end;

function TableMatrix(const T: TTable; const Columns: TStringArray):
  TMlMatrix;  { entry point }
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Columns));
  for I := 0 to High(Columns) do
    Result[I] := TableTarget(T, Columns[I]);
end;

function TablePredict(Model: TRegressor; const T: TTable;
  const Columns: TStringArray): TTableColumnData;
begin
  Result := TTableColumnData(Model.Predict(TableMatrix(T, Columns)));
end;

procedure TableEncode(var T: TTable; const Column: string;
  Encoder: TCategoryEncoder; Fitting: Boolean; const Target: string);
  { entry point }
var
  Texts: TStringArray;
  Values: TDoubleArray;
  Numbers: TMlMatrix;
  Names: TStringArray;
  I: Integer;
begin
  Texts := TStringArray(Tables.TableColumnStrings(T, Column));
  { with new rows the categories of the training are used }
  if Fitting then
  begin
    Values := nil;
    if Target <> '' then
      Values := TableTarget(T, Target);
    Encoder.Fit(Texts, Values);
  end;
  Numbers := Encoder.Transform(Texts);
  Names := Encoder.Names(Column);
  { the numbers take the place of the text column }
  Tables.TableDropColumn(T, Column);
  for I := 0 to High(Names) do
    Tables.TableAddColumn(T, Names[I], TTableColumnData(Numbers[I]));
end;

function ImportanceTable(const Names: TStringArray;
  const Importance: TDoubleArray): TTable;  { entry point }
begin
  if Length(Names) <> Length(Importance) then
    raise EMlError.Create('there must be one importance per name');
  Result := Tables.TableCreate;
  Tables.TableAddStringColumn(Result, 'feature', TTableStringData(Names));
  Tables.TableAddColumn(Result, 'importance', TTableColumnData(Importance));
  { the most important feature first }
  Result := Tables.TableSortBy(Result, 'importance', False);
end;

end.
