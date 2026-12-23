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
  Prices =
    'date,symbol,close'#10 +
    '2024-01-02,AAA,100.0'#10'2024-01-02,BBB,50.0'#10 +
    '2024-01-03,AAA,102.0'#10'2024-01-03,BBB,49.0'#10 +
    '2024-01-04,AAA,101.0'#10'2024-01-04,BBB,51.5'#10 +
    '2024-01-05,AAA,105.0'#10'2024-01-05,BBB,52.0'#10 +
    '2024-01-09,AAA,103.5'#10'2024-01-09,BBB,50.5'#10 +
    '2024-01-10,AAA,108.0'#10'2024-01-10,BBB,54.0'#10;
  Trades =
    'time,symbol,shares'#10 +
    '2024-01-03 10:15,BBB,20'#10 +
    '2024-01-08 09:30,AAA,5'#10 +
    '2024-01-10 16:00,BBB,10'#10;

procedure Show(const Title: string; const T: TTable);
begin
  WriteLn(Title);
  WriteLn(TableToText(T));
end;

function ReadTable(const Text, DateCol: string): TTable;
var
  Options: TTableCsvOptions;
begin
  Options := TableCsvOptions;
  Options.ParseDates := [DateCol];
  Result := TableFromCsv(Text, Options);
end;

procedure ShowReturns(T: TTable);
var
  Window: TTableWindow;
begin
  { df.groupby('symbol').close.pct_change() }
  TablePctChange(T, 'return', 'close', 1, ['symbol']);
  { ....rolling(3).mean() }
  Window := TableWindow(3);
  Window.Keys := ['symbol'];
  TableRolling(T, 'average', 'close', Window, gaMean);
  { close / close.cummax() - 1 }
  TableCumulate(T, 'peak', 'close', cuMax, ['symbol']);
  TableAddComputedColumn(T, 'share', 'close', 'peak', toDiv);
  TableAddScaledColumn(T, 'drawdown', 'share', toSub, 1.0);
  TableDropColumns(T, ['peak', 'share']);
  Show('Returns, moving average, fall from the peak:', T);
end;

procedure ShowCalendar(const T: TTable);
var
  One, Days: TTable;
begin
  Show('.resample(''W-FRI'').ohlc() for each symbol:',
    TableResampleOhlc(T, 'date', 'close', 'W-FRI', ['symbol']));
  { every business day, with the missing Monday filled in }
  One := TableFilterRows(T, TableWhere(T, 'symbol', tcEqual, 'AAA'));
  Days := TableAsFreq(One, 'date', 'B', []);
  TableInterpolate(Days, 'filled', 'close', inLinear, []);
  TableShift(Days, 'lag 2', 'filled', 2, []);
  Show('.asfreq(''B''), .interpolate(), .shift(2):', Days);
end;

var
  T, Orders: TTable;

begin
  T := ReadTable(Prices, 'date');
  ShowReturns(T);
  ShowCalendar(T);
  TableRenameColumn(T, 'date', 'time');
  Orders := ReadTable(Trades, 'time');
  Show('pd.merge_asof(trades, prices, on=''time'', by=''symbol''):',
    TableMergeAsOf(Orders, T, 'time', ['symbol']));
  Show('pd.date_range(''2024-01-31'', periods=4, freq=''ME''):',
    TableDateRange('month', '2024-01-31', 4, 'ME'));
end.
