program test_Options;

{ Console test runner for Options and TablesOptions.
  The first part compares prices, Greeks, implied volatilities and quotes
  with options_goldens.inc, recorded from vollib and QuantLib by
  src/options_goldens.py. The second part checks limits, positions and
  tables against numbers worked out by hand.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, TestKit, MathX, Tables, Options, TablesOptions;

{$I options_goldens.inc}

type
  TAction = procedure;

function Near(A, B: Double; Tol: Double = 1e-9): Boolean;
begin
  if Math.IsNan(A) or Math.IsNan(B) then
    Exit(Math.IsNan(A) and Math.IsNan(B));
  Result := Abs(A - B) <= Tol * Math.Max(1.0, Abs(B));
end;

procedure RunPrices;
var
  I: Integer;
  G: TGreeks;
  Kind: TOptionKind;
  V, Allowed: Double;
begin
  for I := 0 to High(OptionPrices) do
  begin
    Kind := okCall;
    if OptionPrices[I][0] > 0 then
      Kind := okPut;
    G := Options.OptionGreeks(Kind, OptionPrices[I][1], OptionPrices[I][2],
      OptionPrices[I][3], OptionPrices[I][4], OptionPrices[I][5],
      OptionPrices[I][6]);
    TestKit.Check(Near(G.Price, OptionPrices[I][7], 1e-12) and
      Near(G.Delta, OptionPrices[I][8], 1e-12) and
      Near(G.Gamma, OptionPrices[I][9], 1e-12) and
      Near(G.Theta, OptionPrices[I][10], 1e-12) and
      Near(G.Vega, OptionPrices[I][11], 1e-12) and
      Near(G.Rho, OptionPrices[I][12], 1e-12),
      Format('option %d', [I]));
    V := Options.ImpliedVolatility(Kind, OptionPrices[I][7],
      OptionPrices[I][1], OptionPrices[I][2], OptionPrices[I][3],
      OptionPrices[I][4], OptionPrices[I][6]);
    { as exact as the digits of the price allow: Vega is for 0.01 }
    Allowed := 1e-12 + 4e-15 * (OptionPrices[I][7] + OptionPrices[I][1] +
      OptionPrices[I][2]) / (100.0 * OptionPrices[I][11] + 1e-300);
    if Allowed < 0.01 then
      TestKit.Check(Abs(V - OptionPrices[I][5]) <= Allowed,
        Format('implied volatility %d: %g for %g, allowed %g', [I, V,
        OptionPrices[I][5], Allowed]));
  end;
end;

procedure RunQuotes;
var
  I, K: Integer;
  Quotes: TQuoteArray = nil;
  Two, Q: TQuote;
begin
  for I := 0 to High(OptionQuotes) do
  begin
    SetLength(Quotes, 2);
    for K := 0 to 1 do
      Quotes[K] := Options.Quote(OptionQuotes[I][2 * K],
        OptionQuotes[I][2 * K + 1]);
    Two := Options.PositionQuote(Options.Straddle(100, 1, 1), Quotes);
    TestKit.Check((Two.Bid = OptionQuotes[I][8]) and
      (Two.Mid = OptionQuotes[I][9]) and (Two.Ask = OptionQuotes[I][10]),
      Format('straddle %d', [I]));
    SetLength(Quotes, 4);
    for K := 2 to 3 do
      Quotes[K] := Options.Quote(OptionQuotes[I][2 * K],
        OptionQuotes[I][2 * K + 1]);
    Two := Options.PositionQuote(Options.ShortIronCondor([460, 465, 480,
      485], [1, 2, 2, 1]), Quotes, False);
    TestKit.Check(Near(Two.Bid, OptionQuotes[I][11]) and
      Near(Two.Mid, OptionQuotes[I][12]) and
      Near(Two.Ask, OptionQuotes[I][13]), Format('iron condor %d', [I]));
    Q := Options.PositionQuote(Options.ShortIronCondor([460, 465, 480,
      485], [1, 2, 2, 1]), Quotes);
    TestKit.Check(Near(Q.Bid + Q.Ask, Two.Bid + Two.Ask) and
      (Q.Bid < Q.Ask), Format('crossed iron condor %d', [I]));
  end;
end;

{ ---- By hand ---- }

procedure RunLimits;
var
  G: TGreeks;
  L: TPayoffLimits;
  Legs: TLegs;
begin
  TestKit.Check(Near(Options.OptionPrice(okCall, 110, 100, 0, 0.05, 0.2),
    10), 'an option that expires now');
  G := Options.OptionGreeks(okPut, 90, 100, 1, 0, 0);
  TestKit.Check(Near(G.Price, 10) and Near(G.Delta, -1) and
    (G.Vega = 0), 'an option without volatility');
  TestKit.Check(Near(Options.OptionPrice(okCall, 100, 90, 0.5, 0.04, 0.3,
    0.01) - Options.OptionPrice(okPut, 100, 90, 0.5, 0.04, 0.3, 0.01),
    100 * Exp(-0.005) - 90 * Exp(-0.02), 1e-13), 'put-call parity');
  TestKit.Check(Math.IsNan(Options.ImpliedVolatility(okCall, 9, 110, 100, 1,
    0)), 'a price below the certain one');
  TestKit.Check(Math.IsNan(Options.ImpliedVolatility(okCall, 111, 110, 100,
    1, 0)), 'a price above the share');
  TestKit.Check(Options.ImpliedVolatility(okCall, 10, 110, 100, 1, 0) = 0,
    'a price without volatility');
  TestKit.Check(Math.IsNan(Options.ImpliedVolatility(okCall, 5, 100, 100, 0,
    0)), 'no volatility at the end');
  TestKit.Check(Near(Options.ImpliedVolatility(okPut, Options.OptionPrice(
    okPut, 100, 100, 1, 0, 6), 100, 100, 1, 0), 6, 1e-6),
    'a volatility of 600 percent');
  TestKit.Check(Near(Options.YearsBetween(EncodeDate(2023, 1, 1),
    EncodeDate(2024, 1, 1)), 1), 'a year');

  { a straddle of 100 for 7 }
  L := Options.PayoffLimits(Options.Straddle(100, 4, 3));
  TestKit.Check(Math.IsInfinite(L.MaxProfit) and Near(L.MaxLoss, -7) and
    (Length(L.BreakEvens) = 2) and Near(L.BreakEvens[0], 93) and
    Near(L.BreakEvens[1], 107), 'straddle');
  L := Options.PayoffLimits(Options.Straddle(100, 4, 3, -2));
  TestKit.Check(Near(L.MaxProfit, 14) and Math.IsInfinite(L.MaxLoss) and
    (L.MaxLoss < 0), 'two straddles sold');
  L := Options.PayoffLimits(Options.Strangle(90, 110, 2, 1));
  TestKit.Check(Near(L.MaxLoss, -3) and Near(L.BreakEvens[0], 87) and
    Near(L.BreakEvens[1], 113), 'strangle');
  { the iron condor of the book, 1.90 collected }
  Legs := Options.ShortIronCondor([460, 465, 480, 485], [1.1, 2, 2.2, 1.2]);
  L := Options.PayoffLimits(Legs);
  TestKit.Check(Near(L.MaxProfit, 1.9) and Near(L.MaxLoss, -3.1) and
    Near(L.BreakEvens[0], 463.1) and Near(L.BreakEvens[1], 481.9),
    'iron condor');
  TestKit.Check(Near(Options.PositionCost(Legs), -1.9), 'money collected');
  { a covered call }
  SetLength(Legs, 2);
  Legs[0] := Options.ShareLeg(50);
  Legs[1] := Options.Leg(okCall, 55, 2, -1);
  L := Options.PayoffLimits(Legs);
  TestKit.Check(Near(L.MaxProfit, 7) and Near(L.MaxLoss, -48) and
    (Length(L.BreakEvens) = 1) and Near(L.BreakEvens[0], 48),
    'covered call');
  G := Options.PositionGreeks(Legs, 50, 0.25, 0.03, 0.3);
  TestKit.Check(Near(G.Delta, 1 - Options.OptionGreeks(okCall, 50, 55, 0.25,
    0.03, 0.3).Delta), 'delta of a covered call');
end;

procedure RunContracts;
var
  C: TContract;
begin
  C := Options.ParseContract('SPY241220C00550000');
  TestKit.Check((C.Underlying = 'SPY') and (C.Kind = okCall) and
    (C.Strike = 550) and (C.Expiration = EncodeDate(2024, 12, 20)),
    'symbol of the book');
  C := Options.ParseContract('F     250117P00012500');
  TestKit.Check((C.Underlying = 'F') and (C.Kind = okPut) and
    (C.Strike = 12.5), 'symbol with blanks');
  TestKit.Check(Options.ContractSymbol(C) = 'F250117P00012500', 'back');
  TestKit.Check(not Options.TryParseContract('SPY241320C00550000', C),
    'month 13');
  TestKit.Check(not Options.TryParseContract('241220C00550000', C),
    'no share');
  TestKit.Check(not Options.TryParseContract('SPY241220X00550000', C),
    'neither call nor put');
end;

{ ---- Tables ---- }

procedure RunTables;
var
  T, V: TTable;
begin
  T := Tables.TableCreate;
  Tables.TableAddStringColumn(T, 'contract_symbol',
    TTableStringData.Create('X240131C00100000', 'X240131P00100000',
    'X240301C00100000', 'X240131C00110000', 'junk'));
  Tables.TableAddColumn(T, 'price', TTableColumnData.Create(4, 3, 5, 0.5,
    1));
  TablesOptions.TableAddContracts(T);
  TestKit.Check((Tables.TableGetString(T, 1, 'option_type') = 'put') and
    (Tables.TableCellText(T, 2, 'expiration') = '2024-03-01') and
    Tables.TableIsMissing(T, 4, 'strike') and
    Tables.TableIsMissing(T, 4, 'underlying'), 'parts of the symbols');
  TablesOptions.TableAddDaysLeft(T, EncodeDate(2024, 1, 1));
  TestKit.Check(Near(Tables.TableGet(T, 2, 'dte'), 60), 'days left');
  TablesOptions.TableAddImplied(T, 'price', 101, 0.05);
  TablesOptions.TableAddGreeks(T, 101, 0.05, 0, 'bs_');
  TestKit.Check(Near(Tables.TableGet(T, 0, 'bs_price'), 4, 1e-12) and
    Near(Tables.TableGet(T, 3, 'bs_price'), 0.5, 1e-12) and
    (Tables.TableGet(T, 1, 'bs_delta') < 0) and
    Tables.TableIsMissing(T, 4, 'bs_rho'), 'implied volatility and Greeks');
  V := TablesOptions.TableVolatilities(T, okCall);
  TestKit.Check((Tables.TableRowCount(V) = 2) and
    Near(Tables.TableGet(V, 0, '60'), Tables.TableGet(T, 2,
    'implied_volatility')) and Tables.TableIsMissing(V, 1, '60'),
    'grid of volatilities');
  T := Tables.TableHead(T, 2);
  V := TablesOptions.TableStraddles(T, 'price');
  TestKit.Check((Tables.TableRowCount(V) = 1) and
    Near(Tables.TableGet(V, 0, 'straddle_price'), 7), 'straddles');
  V := TablesOptions.TablePayoff(Options.Straddle(100, 4, 3), 80, 120, 5);
  TestKit.Check(Near(Tables.TableGet(V, 2, 'payoff'), -7) and
    Near(Tables.TableGet(V, 4, 'payoff'), 13), 'payoff');
end;

{ ---- Errors ---- }

procedure Raises(Action: TAction; const What: string);
begin
  try
    Action();
    TestKit.Check(False, What + ' should raise');
  except
    on X: Exception do
      TestKit.Check(X is EOptionError, What + ' raised ' + X.ClassName);
  end;
end;

procedure NoShare;
begin
  Options.OptionPrice(okCall, 0, 1, 1, 0, 0.2);
end;

procedure Expired;
begin
  Options.OptionPrice(okCall, 1, 1, -1, 0, 0.2);
end;

procedure NegativeVolatility;
begin
  Options.OptionPrice(okCall, 1, 1, 1, 0, -0.2);
end;

procedure CondorOrder;
begin
  Options.ShortIronCondor([1, 3, 2, 4], [1, 1, 1, 1]);
end;

procedure StrangleOrder;
begin
  Options.Strangle(110, 90, 1, 1);
end;

procedure BadSymbol;
begin
  Options.ParseContract('SPY');
end;

procedure TooFewQuotes;
begin
  Options.PositionQuote(Options.Straddle(1, 1, 1), nil);
end;

begin
  RunPrices;
  RunQuotes;
  RunLimits;
  RunContracts;
  RunTables;
  Raises(@NoShare, 'a share for nothing');
  Raises(@Expired, 'a time below 0');
  Raises(@NegativeVolatility, 'a volatility below 0');
  Raises(@CondorOrder, 'strikes out of order');
  Raises(@StrangleOrder, 'a strangle upside down');
  Raises(@BadSymbol, 'a wrong symbol');
  Raises(@TooFewQuotes, 'too few quotes');
  if TestKit.TestFinish > 0 then
    Halt(1);
end.
