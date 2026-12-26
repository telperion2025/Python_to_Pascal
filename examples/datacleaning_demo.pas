program datacleaning_demo;

{ A small data-cleaning job with Tables and TablesText, in the order in
  which one does it with pandas: read the files, look for trouble, repair
  text, dates and numbers, fill the gaps, combine and reshape. The data
  are made up. Every step names its pandas counterpart. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Tables, TablesText;

{ every fault here is common: blanks around a name, capitals, words in a
  column of numbers, empty fields, a row that is there twice }
const
  Readings =
    'id,Station,Date,Temp,Rain,Status'#10 +
    '1, north ,2024-01-05,3.5,1.2,ok'#10 +
    '2,South,2024-01-05,7.1,0.0,ok'#10 +
    '3,north,2024-01-06,n.a.,0.4,sensor off'#10 +
    '4,south,2024-01-06,6.4,,ok'#10 +
    '4,south,2024-01-06,6.4,,ok'#10 +
    '5,NORTH,2024-02-05,4.0,2.2,ok'#10 +
    '6,South,2024-02-05,,0.1,no reading'#10 +
    '7,west,2024-02-06,5.2,0.3,ok'#10 +
    '8,south,2024-02-06,71.0,0.0,ok'#10;
  { with semicolons, and with dates in words }
  Stations =
    'station;height;opened'#10 +
    'north;240;12 March 1998'#10 +
    'south;15;1 July 2005'#10 +
    'east;80;not known'#10;
  { one row for each person and the years side by side }
  Wages =
    'person,wage17,wage18,job17,job18'#10 +
    'ann,31000,32500,clerk,clerk'#10 +
    'bob,28000,,cook,'#10;

{ a title and the table below it }
procedure Show(const Title: string; const T: TTable);
begin
  WriteLn(Title);
  WriteLn(TablesText.TableToText(T));
end;

{ a new column from two others, row by row }
function IsColdAndWet(const T: TTable; Row: Integer): string;
begin
  Result := 'no';
  if (Tables.TableGet(T, Row, 'temp') < 5.0) and
    (Tables.TableGet(T, Row, 'rain') > 1.0) then
    Result := 'yes';
end;

{ the steps in the order in which they depend on each other }
procedure CleanReadings(out T: TTable);
var
  Middle, Spread: Double;
  Outliers: TTableMask;
begin
  { pd.read_csv(..., parse_dates=['Date']) }
  T := TablesText.TableFromCsv(Readings);
  TablesText.TableToDates(T, 'Date');
  Show('As read, df.info():', TablesText.TableInfo(T));
  Show('df.isnull().sum():', Tables.TableMissingCounts(T));

  { names of columns are easier to type in small letters }
  { df.columns = df.columns.str.lower(); df.drop_duplicates() }
  Tables.TableRenameWith(T, @LowerCase);
  T := Tables.TableDropDuplicates(T, []);

  { df.station.str.strip().str.lower() }
  TablesText.TableTextStrip(T, 'station', 'station');
  TablesText.TableTextLower(T, 'station', 'station');
  { True: a text that is no number becomes a missing value }
  { pd.to_numeric(df.temp, errors='coerce') }
  Tables.TableToNumeric(T, 'temp', True);

  { more than two interquartile ranges from the median: missing }
  Spread := Tables.TableColumnQuantile(T, 'temp', 0.75) -
    Tables.TableColumnQuantile(T, 'temp', 0.25);
  Middle := Tables.TableColumnMedian(T, 'temp');
  { not between the two limits, and not missing }
  Outliers := Tables.MaskNot(Tables.TableBetween(T, 'temp',
    Middle - 2.0 * Spread, Middle + 2.0 * Spread));
  Outliers := Tables.MaskAnd(Outliers, Tables.TableNotNull(T, 'temp'));
  Show('Outliers, df.loc[mask]:', Tables.TableFilterRows(T, Outliers));
  Tables.TableSetMissingWhere(T, Outliers, 'temp');

  { df.temp.fillna(df.groupby('station').temp.transform('mean')) }
  { the mean of its station goes into a column of its own, which is only
    needed for the next step }
  Tables.TableGroupTransform(T, 'mean', ['station'], 'temp', gaMean);
  Tables.TableFillMissingFrom(T, 'temp', 'mean');
  Tables.TableDropColumn(T, 'mean');
  { no rain was written down, so there was none }
  Tables.TableFillMissing(T, 'rain', 0.0);
  Tables.TableApplyText(T, 'coldwet', @IsColdAndWet);
  Show('Cleaned:', T);
end;

{ four views of the clean table }
procedure Summarise(const T: TTable);
var
  Specs: TTableAggs;
  Monthly: TTable;
begin
  Show('df.describe():', Tables.TableDescribe(T));
  Show('df.status.value_counts():', Tables.TableValueCounts(T, 'status'));

  { df.groupby(['month', 'station']).agg(dict) }
  Monthly := Tables.TableCopy(T);
  Tables.TableAddDatePart(Monthly, 'month', 'date', dpMonth);
  { each entry: the column, what to do with it, the name of the result }
  Specs := nil;
  Tables.TableAggAdd(Specs, 'temp', gaMean, 'temp');
  Tables.TableAggAdd(Specs, 'rain', gaSum, 'rain');
  Tables.TableAggAdd(Specs, 'id', gaCount, 'days');
  Show('By month and station:',
    Tables.TableGroupAggList(Monthly, ['month', 'station'], Specs));
  { months side by side }
  Show('df.pivot_table(...):',
    Tables.TablePivotTable(Monthly, ['station'], 'month', 'rain', gaSum));
end;

{ joins the number of readings with the facts about the stations }
procedure Combine(const T: TTable);
var
  Options: TTableCsvOptions;
  Places, Sizes: TTable;
begin
  Options := TablesText.TableCsvOptions;
  Options.Delimiter := ';';
  Places := TablesText.TableFromCsv(Stations, Options);
  { pd.to_datetime(df.opened, format='%d %B %Y', errors='coerce') }
  { True: a text that is no date becomes a missing value }
  TablesText.TableToDates(Places, 'opened', '%d %B %Y', True);
  Sizes := Tables.TableGroupSize(T, ['station']);
  { outer keeps stations that are in one of the tables only; the last column
    tells in which }
  Places := Tables.TableMerge(Sizes, Places, ['station'],
    jkOuter, True);
  Show('pd.merge(..., how=''outer'', indicator=True):', Places);
end;

var
  T: TTable;

begin
  CleanReadings(T);
  Summarise(T);
  Combine(T);
  T := TablesText.TableFromCsv(Wages);
  Show('pd.wide_to_long(...):',
    { a row for each person and year }
    Tables.TableWideToLong(T, ['wage', 'job'], ['person'], 'year'));
  WriteLn('df.to_csv(index=False):');
  Write(TablesText.TableToCsv(T));
end.
