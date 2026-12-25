unit TablesOptions;

{ TablesOptions - chains of options as tables: takes the symbols of the
  contracts apart, adds implied volatilities and Greeks to each row, puts
  the volatilities in a grid of strikes and days, and prices straddles for
  each strike.

  For chapters 1 to 3 of "Python for Algorithmic Trading Cookbook". The
  names of the columns are those of obb.derivatives.options.chains:
  contract_symbol, expiration, option_type ('call' or 'put'), strike,
  implied_volatility.

  Own infrastructure; the numbers are those of the unit Options. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Tables, Options;

{ Adds underlying, expiration, option_type and strike from the column with
  the symbols; a missing or unknown symbol leaves them missing }
procedure TableAddContracts(var T: TTable;
  const SymbolCol: string = 'contract_symbol');
{ Adds dte, the days from Today to the expiration }
procedure TableAddDaysLeft(var T: TTable; Today: TDateTime;
  const ExpirationCol: string = 'expiration');
{ Adds implied_volatility from the prices in PriceCol. Needs option_type,
  strike and dte. }
procedure TableAddImplied(var T: TTable; const PriceCol: string; Share,
  Rate: Double; Yield: Double = 0);
{ Adds price, delta, gamma, theta, vega and rho, each with Prefix. Needs
  option_type, strike, dte and implied_volatility. }
procedure TableAddGreeks(var T: TTable; Share, Rate: Double;
  Yield: Double = 0; const Prefix: string = '');
{ calls.pivot(index='strike', columns='dte', values='implied_volatility'):
  only calls or puts, in the order of the strikes; the mean where several
  options have the same strike and days }
function TableVolatilities(const T: TTable; Kind: TOptionKind): TTable;
{ strike, call, put, straddle_price for each strike of one expiration that
  has both: T holds the options of that expiration }
function TableStraddles(const T: TTable; const PriceCol: string): TTable;
{ share, payoff: what the position earns at Count prices from First to
  Last }
function TablePayoff(const Legs: TLegs; First, Last: Double;
  Count: Integer = 101): TTable;

implementation

uses
  Math, MathX;

function KindOf(const T: TTable; Row: Integer): TOptionKind;
  { entry point }
var
  S: string;
begin
  S := LowerCase(Tables.TableGetString(T, Row, 'option_type'));
  if (S = 'call') or (S = 'c') then
    Result := okCall
  else if (S = 'put') or (S = 'p') then
    Result := okPut
  else
    raise EOptionError.CreateFmt('row %d is neither a call nor a put',
      [Row]);
end;

procedure PutNumbers(var T: TTable; const Name: string;
  const Values: TTableColumnData);
var
  C: TTableColumn;
begin
  C := Default(TTableColumn);
  C.Name := Name;
  C.Kind := tckFloat;
  C.Data := Values;
  Tables.TablePutColumn(T, C);
end;

procedure TableAddContracts(var T: TTable; const SymbolCol: string);
var
  Names, Kinds, Days: TTable;
  Strikes: TTableColumnData = nil;
  Under: TTableStringData = nil;
  Types: TTableStringData = nil;
  Dates: TTableStringData = nil;
  Contract: TContract;
  I, Rows: Integer;
begin
  Rows := Tables.TableRowCount(T);
  SetLength(Strikes, Rows);
  SetLength(Under, Rows);
  SetLength(Types, Rows);
  SetLength(Dates, Rows);
  for I := 0 to Rows - 1 do
  begin
    Strikes[I] := MathX.NaN;
    if Tables.TableIsMissing(T, I, SymbolCol) or
      not Options.TryParseContract(Tables.TableGetString(T, I, SymbolCol),
      Contract) then
      Continue;
    Strikes[I] := Contract.Strike;
    Under[I] := Contract.Underlying;
    Types[I] := 'call';
    if Contract.Kind = okPut then
      Types[I] := 'put';
    Dates[I] := FormatDateTime('yyyy"-"mm"-"dd', Contract.Expiration);
  end;
  Names := Tables.TableCreate;
  Tables.TableAddStringColumn(Names, 'underlying', Under);
  Kinds := Tables.TableCreate;
  Tables.TableAddStringColumn(Kinds, 'option_type', Types);
  for I := 0 to Rows - 1 do
    if Math.IsNan(Strikes[I]) then
    begin
      Tables.TableSetMissing(Names, I, 'underlying');
      Tables.TableSetMissing(Kinds, I, 'option_type');
    end;
  Days := Tables.TableCreate;
  Tables.TableAddDateColumn(Days, 'expiration', Dates);
  Tables.TablePutColumn(T, Tables.TableColumnOf(Names, 'underlying'));
  Tables.TablePutColumn(T, Tables.TableColumnOf(Days, 'expiration'));
  Tables.TablePutColumn(T, Tables.TableColumnOf(Kinds, 'option_type'));
  PutNumbers(T, 'strike', Strikes);
end;

procedure TableAddDaysLeft(var T: TTable; Today: TDateTime;
  const ExpirationCol: string);
var
  Values: TTableColumnData = nil;
  I: Integer;
begin
  SetLength(Values, Tables.TableRowCount(T));
  for I := 0 to High(Values) do
    if Tables.TableIsMissing(T, I, ExpirationCol) then
      Values[I] := MathX.NaN
    else
      Values[I] := Int(Tables.TableGetDateTime(T, I, ExpirationCol)) -
        Int(Today);
  PutNumbers(T, 'dte', Values);
end;

procedure TableAddImplied(var T: TTable; const PriceCol: string; Share,
  Rate, Yield: Double);
var
  Values: TTableColumnData = nil;
  I: Integer;
begin
  SetLength(Values, Tables.TableRowCount(T));
  for I := 0 to High(Values) do
    if Tables.TableIsMissing(T, I, PriceCol) or
      Tables.TableIsMissing(T, I, 'strike') or
      Tables.TableIsMissing(T, I, 'dte') or
      (Tables.TableGet(T, I, 'dte') <= 0.0) then
      Values[I] := MathX.NaN
    else
      Values[I] := Options.ImpliedVolatility(KindOf(T, I),
        Tables.TableGet(T, I, PriceCol), Share,
        Tables.TableGet(T, I, 'strike'), Tables.TableGet(T, I, 'dte') /
        365.0, Rate, Yield);
  PutNumbers(T, 'implied_volatility', Values);
end;

procedure TableAddGreeks(var T: TTable; Share, Rate, Yield: Double;
  const Prefix: string);
const
  cNames: array[0..5] of string = ('price', 'delta', 'gamma', 'theta',
    'vega', 'rho');
var
  Columns: array[0..5] of TTableColumnData;
  G: TGreeks;
  I, K: Integer;
begin
  for K := 0 to 5 do
  begin
    Columns[K] := nil;
    SetLength(Columns[K], Tables.TableRowCount(T));
  end;
  for I := 0 to Tables.TableRowCount(T) - 1 do
  begin
    if Tables.TableIsMissing(T, I, 'implied_volatility') or
      Tables.TableIsMissing(T, I, 'strike') or
      Tables.TableIsMissing(T, I, 'dte') or
      (Tables.TableGet(T, I, 'dte') < 0.0) then
    begin
      for K := 0 to 5 do
        Columns[K][I] := MathX.NaN;
      Continue;
    end;
    G := Options.OptionGreeks(KindOf(T, I), Share,
      Tables.TableGet(T, I, 'strike'), Tables.TableGet(T, I, 'dte') / 365.0,
      Rate, Tables.TableGet(T, I, 'implied_volatility'), Yield);
    Columns[0][I] := G.Price;
    Columns[1][I] := G.Delta;
    Columns[2][I] := G.Gamma;
    Columns[3][I] := G.Theta;
    Columns[4][I] := G.Vega;
    Columns[5][I] := G.Rho;
  end;
  for K := 0 to 5 do
    PutNumbers(T, Prefix + cNames[K], Columns[K]);
end;

function OnlyKind(const T: TTable; Kind: TOptionKind): TTable;
var
  Mask: TTableMask = nil;
  I: Integer;
begin
  SetLength(Mask, Tables.TableRowCount(T));
  for I := 0 to High(Mask) do
    Mask[I] := not Tables.TableIsMissing(T, I, 'option_type') and
      (KindOf(T, I) = Kind);
  Result := Tables.TableFilterRows(T, Mask);
end;

function TableVolatilities(const T: TTable; Kind: TOptionKind): TTable;
var
  Chosen: TTable;
  Need: TTableStringData;
begin
  Chosen := OnlyKind(T, Kind);
  Need := TTableStringData.Create('strike', 'dte', 'implied_volatility');
  Chosen := Tables.TableDropMissing(Chosen, Need);
  Tables.TableConvert(Chosen, 'dte', tckInt);
  Result := Tables.TablePivotTable(Chosen, ['strike'], 'dte',
    'implied_volatility', gaMean);
end;

function TableStraddles(const T: TTable; const PriceCol: string): TTable;
var
  Calls, Puts: TTable;
  Values: TTableColumnData = nil;
  I: Integer;
begin
  Calls := Tables.TableSelectColumns(OnlyKind(T, okCall), ['strike',
    PriceCol]);
  Puts := Tables.TableSelectColumns(OnlyKind(T, okPut), ['strike',
    PriceCol]);
  Tables.TableRenameColumn(Calls, PriceCol, 'call');
  Tables.TableRenameColumn(Puts, PriceCol, 'put');
  Result := Tables.TableSortBy(Tables.TableMerge(Calls, Puts, ['strike'],
    jkInner), 'strike', True);
  SetLength(Values, Tables.TableRowCount(Result));
  for I := 0 to High(Values) do
    Values[I] := Tables.TableGet(Result, I, 'call') +
      Tables.TableGet(Result, I, 'put');
  Tables.TableAddColumn(Result, 'straddle_price', Values);
end;

function TablePayoff(const Legs: TLegs; First, Last: Double;
  Count: Integer): TTable;  { entry point }
var
  Shares: TTableColumnData = nil;
  Earned: TTableColumnData = nil;
  I: Integer;
begin
  if Count < 2 then
    raise EOptionError.Create('a payoff needs two prices at least');
  SetLength(Shares, Count);
  SetLength(Earned, Count);
  for I := 0 to Count - 1 do
  begin
    Shares[I] := First + (Last - First) * I / (Count - 1);
    Earned[I] := Options.Payoff(Legs, Shares[I]);
  end;
  Result := Tables.TableCreate;
  Tables.TableAddColumn(Result, 'share', Shares);
  Tables.TableAddColumn(Result, 'payoff', Earned);
end;

end.
