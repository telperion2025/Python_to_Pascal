program timeseries_demo;

{ Time series with Tables and TablesTime: returns, moving averages, falls
  from the peak, weekly bars, filled gaps and matching trades with the
  last price. The data are made up. Every step names its pandas
  counterpart. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Tables, TablesText, TablesTime;

const
  { prices at the close for two shares, one below the other; Monday the 8th is
    missing }
  Prices =
    'date,symbol,close'#10 +
    '2024-01-02,AAA,100.0'#10'2024-01-02,BBB,50.0'#10 +
    '2024-01-03,AAA,102.0'#10'2024-01-03,BBB,49.0'#10 +
    '2024-01-04,AAA,101.0'#10'2024-01-04,BBB,51.5'#10 +
    '2024-01-05,AAA,105.0'#10'2024-01-05,BBB,52.0'#10 +
    '2024-01-09,AAA,103.5'#10'2024-01-09,BBB,50.5'#10 +
    '2024-01-10,AAA,108.0'#10'2024-01-10,BBB,54.0'#10;
  { when shares were bought, with the time of day }
  Trades =
    'time,symbol,shares'#10 +
    '2024-01-03 10:15,BBB,20'#10 +
    '2024-01-08 09:30,AAA,5'#10 +
    '2024-01-10 16:00,BBB,10'#10;

procedure Show(const Title: string; const T: TTable);
begin
  WriteLn(Title);
  WriteLn(TablesText.TableToText(T));
end;

{ reads a CSV text and turns one of its columns into dates }
function ReadTable(const Text, DateCol: string): TTable;
var
  Options: TTableCsvOptions;
begin
  Options := TablesText.TableCsvOptions;
  Options.ParseDates := [DateCol];
  Result := TablesText.TableFromCsv(Text, Options);
end;

procedure ShowReturns(T: TTable);
var
  Window: TTableWindow;
begin
  { df.groupby('symbol').close.pct_change() }
  { the change since the row before of the same share }
  TablesTime.TablePctChange(T, 'return', 'close', 1, ['symbol']);
  { ....rolling(3).mean() }
  { a window of three rows; without Keys it would go from one share into the
    next }
  Window := TablesTime.TableWindow(3);
  Window.Keys := ['symbol'];
  TablesTime.TableRolling(T, 'average', 'close', Window, gaMean);
  { the highest price so far, and how far the price is below it }
  { close / close.cummax() - 1 }
  TablesTime.TableCumulate(T, 'peak', 'close', cuMax, ['symbol']);
  Tables.TableAddComputedColumn(T, 'share', 'close', 'peak', toDiv);
  Tables.TableAddScaledColumn(T, 'drawdown', 'share', toSub, 1.0);
  { the columns that were only needed on the way }
  Tables.TableDropColumns(T, ['peak', 'share']);
  Show('Returns, moving average, fall from the peak:', T);
end;

procedure ShowCalendar(const T: TTable);
var
  One, Days: TTable;
begin
  { weeks that end on a Friday, with first, highest, lowest and last price }
  Show('.resample(''W-FRI'').ohlc() for each symbol:',
    TablesTime.TableResampleOhlc(T, 'date', 'close', 'W-FRI', ['symbol']));
  { every business day, with the missing Monday filled in }
  One := Tables.TableFilterRows(T,
    Tables.TableWhere(T, 'symbol', tcEqual, 'AAA'));
  Days := TablesTime.TableAsFreq(One, 'date', 'B', []);
  { a straight line between the days before and after }
  TablesTime.TableInterpolate(Days, 'filled', 'close', inLinear, []);
  { the value of two days before }
  TablesTime.TableShift(Days, 'lag 2', 'filled', 2, []);
  Show('.asfreq(''B''), .interpolate(), .shift(2):', Days);
end;

var
  T, Orders: TTable;

begin
  T := ReadTable(Prices, 'date');
  ShowReturns(T);
  ShowCalendar(T);
  { both tables need the same name for the time }
  Tables.TableRenameColumn(T, 'date', 'time');
  Orders := ReadTable(Trades, 'time');
  { for each order the last price that was known at that time }
  Show('pd.merge_asof(trades, prices, on=''time'', by=''symbol''):',
    TablesTime.TableMergeAsOf(Orders, T, 'time', ['symbol']));
  { the last days of four months }
  Show('pd.date_range(''2024-01-31'', periods=4, freq=''ME''):',
    TablesTime.TableDateRange('month', '2024-01-31', 4, 'ME'));
end.
