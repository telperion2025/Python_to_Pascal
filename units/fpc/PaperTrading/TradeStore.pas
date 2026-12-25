unit TradeStore;

{ TradeStore - keeps the quotes, the orders and the trades of a
  TPaperAccount in a SQLite database while it runs, for a report at the end
  of the day.

  The strategy_1.sqlite of chapters 10 and 13 of "Python for Algorithmic
  Trading Cookbook", with the tables bid_ask_data, open_orders and trades.
  Own code.

    Store := TTradeStore.Create('strategy_1.sqlite');
    Store.Attach(Account);
    ... the quotes ...
    WriteLn(TablesText.TableToText(Store.Read('trades')));

  Differences from the book:
    - The columns that describe a contract at the broker (sec_type,
      exchange, currency, last_liquidity) are left out; there are columns
      for limit, stop, filled shares, price and commission instead.
    - A row of trades has the time and the middle price at which the order
      was placed, too, so that the wait and the slippage can be read from
      it, which is what the book wants the table for.
    - The time is that of the quotes, not of the clock.
    - Rows are written in transactions of up to 1000, not one by one:
      Commit, Read and Free write the rest.

  Needs the SQLite library, as the unit Sqlite3 does. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Tables, Sqlite3, Portfolio, PaperTrading;

type
  TTradeStore = class
  private
    FConnection: TSqliteConnection;
    FOwned: Boolean;
    FWaiting: Integer;
    { the middle price when each order was placed, by its number }
    FPlaced: PyTypes.TDoubleArray;
    procedure CreateTables;
    procedure Run(const Statement: string; const Values: array of
      TSqlValue);
  public
    { ':memory:' keeps the database in memory }
    constructor Create(const FileName: string); overload;
    { Uses a connection that stays the caller's }
    constructor Create(Connection: TSqliteConnection); overload;
    destructor Destroy; override;
    { Takes over the events OnTick, OnOrder and OnFill of an account. The
      store must live as long as the account gets quotes. Quotes False
      keeps the orders and trades only. }
    procedure Attach(Account: TPaperAccount; Quotes: Boolean = True);
    procedure AddTick(Account: TPaperAccount; Asset: Integer;
      const Tick: TTick);
    procedure AddOrder(Account: TPaperAccount;
      const Order: TPortfolioOrder);
    procedure AddFill(Account: TPaperAccount; const Fill: TFill);
    procedure Commit;
    { bid_ask_data, open_orders or trades as a table, with dates }
    function Read(const Name: string): TTable;
    property Connection: TSqliteConnection read FConnection;
  end;

{ The type of an order as brokers name it: MKT, LMT, STP or STP LMT }
function OrderTypeName(const Order: TPortfolioOrder): string;

implementation

uses
  MathX, TablesSql;

{ The texts that the tables hold for the states and sides of an order }
const
  cStatus: array[TOrderStatus] of string = ('open', 'filled', 'cancelled');
  cSides: array[Boolean] of string = ('SELL', 'BUY');

function OrderTypeName(const Order: TPortfolioOrder): string;
begin
  { 0 means that the order has no such price }
  if (Order.Limit > 0.0) and (Order.Stop > 0.0) then
    Result := 'STP LMT'
  else if Order.Limit > 0.0 then
    Result := 'LMT'
  else if Order.Stop > 0.0 then
    Result := 'STP'
  else
    Result := 'MKT';
end;

{ NULL for 0 }
{ In the tables NULL says "none", where the account has 0 }
function PriceOrNull(Price: Double): TSqlValue;
begin
  if Price = 0.0 then
    Result := Sqlite3.SqlNone
  else
    Result := Sqlite3.SqlFloat(Price);
end;

{ The text that Python's sqlite3 writes for a datetime, with milliseconds;
  NULL for an order from before the first quote }
function TimeText(Time: TDateTime): TSqlValue;
begin
  if Time = 0.0 then
    Result := Sqlite3.SqlNone
  else
    Result := Sqlite3.SqlStr(FormatDateTime(
      'yyyy"-"mm"-"dd" "hh":"nn":"ss"."zzz', Time));
end;

constructor TTradeStore.Create(const FileName: string);
begin
  inherited Create;
  { The connection was opened here, so Destroy must close it }
  FOwned := True;
  FConnection := Sqlite3.SqliteConnect(FileName);
  CreateTables;
end;

constructor TTradeStore.Create(Connection: TSqliteConnection);
begin
  inherited Create;
  { FOwned stays False: the caller closes the connection }
  FConnection := Connection;
  CreateTables;
end;

destructor TTradeStore.Destroy;
begin
  { Writes the rows of the last, unfinished transaction. FConnection is nil
    when opening the file failed in Create. }
  if (FConnection <> nil) and (FWaiting > 0) then
    FConnection.Commit;
  if FOwned then
    FConnection.Free;
  inherited Destroy;
end;

procedure TTradeStore.CreateTables;
begin
  { IF NOT EXISTS: a file from an earlier day is continued, not overwritten }
  FConnection.Execute('CREATE TABLE IF NOT EXISTS bid_ask_data (' +
    'timestamp TIMESTAMP, symbol TEXT, bid_price REAL, ask_price REAL, ' +
    'bid_size REAL, ask_size REAL)');
  FConnection.Execute('CREATE TABLE IF NOT EXISTS open_orders (' +
    'timestamp TIMESTAMP, order_id INTEGER, symbol TEXT, action TEXT, ' +
    'order_type TEXT, quantity INTEGER, limit_price REAL, stop_price REAL, ' +
    'filled INTEGER, status TEXT)');
  FConnection.Execute('CREATE TABLE IF NOT EXISTS trades (' +
    'timestamp TIMESTAMP, order_id INTEGER, symbol TEXT, action TEXT, ' +
    'quantity INTEGER, price REAL, commission REAL, placed TIMESTAMP, ' +
    'placed_price REAL)');
  { The tables are there even if no row follows }
  FConnection.Commit;
end;

procedure TTradeStore.Run(const Statement: string;
  const Values: array of TSqlValue);
{ Runs a statement that adds one row. The values go in through the question
  marks, so no name of an asset can break the SQL. }
begin
  FConnection.Execute(Statement, Sqlite3.SqlTuple(Values));
  Inc(FWaiting);
  { A transaction for each row would wait for the disk each time }
  if FWaiting >= 1000 then
    Commit;
end;

procedure TTradeStore.Commit;
begin
  FConnection.Commit;
  FWaiting := 0;
end;

procedure TTradeStore.Attach(Account: TPaperAccount; Quotes: Boolean);
begin
  if Quotes then
    { Account keeps only the methods and this object, not a copy; that is why
      the store must live long enough }
    Account.OnTick := @AddTick;
  Account.OnOrder := @AddOrder;
  Account.OnFill := @AddFill;
end;

procedure TTradeStore.AddTick(Account: TPaperAccount; Asset: Integer;
  const Tick: TTick);
begin
  Run('INSERT INTO bid_ask_data VALUES (?, ?, ?, ?, ?, ?)',
    { In the order of the columns in CreateTables, here and in the two methods
      below }
    [TimeText(Tick.Time), Sqlite3.SqlStr(Account.Assets[Asset]),
    Sqlite3.SqlFloat(Tick.Bid), Sqlite3.SqlFloat(Tick.Ask),
    Sqlite3.SqlFloat(Tick.BidSize), Sqlite3.SqlFloat(Tick.AskSize)]);
end;

procedure TTradeStore.AddOrder(Account: TPaperAccount;
  const Order: TPortfolioOrder);
var
  I: Integer;
begin
  { The numbers of the orders are the places in FPlaced. New places are NaN,
    which stands for "price not known". }
  I := Length(FPlaced);
  if Order.Id >= I then
  begin
    SetLength(FPlaced, 2 * Order.Id + 16);
    for I := I to High(FPlaced) do
      FPlaced[I] := MathX.NaN;
  end;
  { This event comes for a new order, but also when it is filled or cancelled.
    Only the first one has the price at the time of placing. }
  if (Order.Status = osOpen) and (Order.Filled = 0) and
    Account.CanTrade(Order.Asset) then
    FPlaced[Order.Id] := PaperTrading.MidPrice(
      Account.LastTick(Order.Asset));
  { A row for each change, not one for each order: the table shows how the
    order went on }
  Run('INSERT INTO open_orders VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
    [TimeText(Account.Time), Sqlite3.SqlInt(Order.Id),
    Sqlite3.SqlStr(Account.Assets[Order.Asset]),
    { The sign of the amount is the side, so the amount itself is written
      without it }
    Sqlite3.SqlStr(cSides[Order.Amount > 0]),
    Sqlite3.SqlStr(OrderTypeName(Order)),
    Sqlite3.SqlInt(Abs(Order.Amount)), PriceOrNull(Order.Limit),
    PriceOrNull(Order.Stop), Sqlite3.SqlInt(Abs(Order.Filled)),
    Sqlite3.SqlStr(cStatus[Order.Status])]);
end;

procedure TTradeStore.AddFill(Account: TPaperAccount; const Fill: TFill);
var
  Placed, Price: TSqlValue;
begin
  { NULL unless the order of the fill is known }
  Placed := Sqlite3.SqlNone;
  Price := Sqlite3.SqlNone;
  if Fill.Order >= 0 then
  begin
    { Bar of the order is the number of the tick at which it was placed }
    Placed := TimeText(Account.TimeOf(Account.OrderAt(Fill.Order).Bar));
    { The order can be from before the store was attached }
    if Fill.Order <= High(FPlaced) then
      if not MathX.IsNaN(FPlaced[Fill.Order]) then
        Price := Sqlite3.SqlFloat(FPlaced[Fill.Order]);
  end;
  Run('INSERT INTO trades VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
    [TimeText(Account.TimeOf(Fill.Bar)), Sqlite3.SqlInt(Fill.Order),
    Sqlite3.SqlStr(Account.Assets[Fill.Asset]),
    Sqlite3.SqlStr(cSides[Fill.Amount > 0]),
    Sqlite3.SqlInt(Abs(Fill.Amount)), Sqlite3.SqlFloat(Fill.Price),
    Sqlite3.SqlFloat(Fill.Commission), Placed, Price]);
end;

function TTradeStore.Read(const Name: string): TTable;
begin
  { The table must include the rows that still wait }
  Commit;
  { rowid keeps the order in which the rows came }
  Result := TablesSql.TableReadSql(FConnection, 'SELECT * FROM ' +
    TablesSql.SqlName(Name) + ' ORDER BY rowid', ['timestamp', 'placed']);
end;

end.
