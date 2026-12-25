unit Options;

{ Options - the price of European options after Black, Scholes and Merton,
  how it changes with the share, the time, the volatility and the interest
  (the Greeks), the volatility that a price implies, and positions of
  several options: their quotes, what they are worth when they expire, and
  where they break even.

  For the options of chapters 1, 3, 12 and 13 of "Python for Algorithmic
  Trading Cookbook", where the data provider or the broker's program gives
  these numbers. Own code from the published formulas; the numbers agree
  with vollib 1.0.11 and QuantLib 1.44.1.

  Units: times are in years, rates and volatilities are parts of 1 (0.05 is
  5 percent), the interest and the dividend yield are paid continuously.
  As usual, Theta is the change over one day of 365, Vega that for one
  percentage point of volatility and Rho that for one of interest.

  Differences from vollib:
    - An implied volatility that does not exist is NaN, not an error: the
      price is below what the option is worth without any volatility, or
      above that of the share.
    - At the time 0 or without volatility the price is the one that is
      certain; the Greeks other than Delta are 0 then.

  Not here: early exercise, which makes American options worth a little
  more, and dividends on fixed days.

  Goldens: src/options_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EOptionError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;

  TOptionKind = (okCall, okPut);

  TGreeks = record
    Price, Delta, Gamma, Theta, Vega, Rho: Double;
  end;

  { A contract as its symbol names it, such as SPY241220C00550000 }
  TContract = record
    Underlying: string;
    Expiration: TDateTime;
    Kind: TOptionKind;
    Strike: Double;
  end;

  { A part of a position. Quantity is above 0 when bought and below when
    sold; Premium is the price for one share. A leg with IsShare is the
    share itself, bought at Premium. }
  TLeg = record
    IsShare: Boolean;
    Kind: TOptionKind;
    Strike, Premium: Double;
    Quantity: Integer;
  end;
  TLegs = array of TLeg;

  TQuote = record
    Bid, Mid, Ask: Double;
  end;
  TQuoteArray = array of TQuote;

  { The extremes when the options expire, for one share of each; infinite
    when there is no limit }
  TPayoffLimits = record
    MaxProfit, MaxLoss: Double;  { MaxLoss is below 0 for a loss }
    BreakEvens: TDoubleArray;    { ascending }
  end;

{ ---- Prices ---- }
function OptionPrice(Kind: TOptionKind; Share, Strike, Years, Rate,
  Volatility: Double; Yield: Double = 0): Double;
function OptionGreeks(Kind: TOptionKind; Share, Strike, Years, Rate,
  Volatility: Double; Yield: Double = 0): TGreeks;
{ The volatility with which OptionPrice gives this price }
function ImpliedVolatility(Kind: TOptionKind; Price, Share, Strike, Years,
  Rate: Double; Yield: Double = 0): Double;
{ The years from one day to another, 365 days each }
function YearsBetween(First, Last: TDateTime): Double;

{ ---- Contracts ---- }
{ Splits a symbol of the Options Clearing Corporation: the share, the day
  as yymmdd, C or P, and the strike times 1000 in eight digits }
function TryParseContract(const Symbol: string; out Contract: TContract):
  Boolean;
function ParseContract(const Symbol: string): TContract;
function ContractSymbol(const Contract: TContract): string;

{ ---- Positions ---- }
function Leg(Kind: TOptionKind; Strike, Premium: Double;
  Quantity: Integer = 1): TLeg;
function ShareLeg(Price: Double; Quantity: Integer = 1): TLeg;
{ A call and a put with the same strike; Quantity below 0 sells them }
function Straddle(Strike, CallPremium, PutPremium: Double;
  Quantity: Integer = 1): TLegs;
{ A put below and a call above }
function Strangle(PutStrike, CallStrike, PutPremium, CallPremium: Double;
  Quantity: Integer = 1): TLegs;
{ A short iron condor: the put and the call in the middle are sold, the
  ones further out bought. The strikes ascend: long put, short put, short
  call, long call; so do the premiums. }
function ShortIronCondor(const Strikes, Premiums: array of Double;
  Quantity: Integer = 1): TLegs;

{ What the position earns when all options expire at this price of the
  share, premiums included, for one share of each contract }
function Payoff(const Legs: TLegs; Share: Double): Double;
function PayoffLimits(const Legs: TLegs): TPayoffLimits;
{ The sum of the premiums: above 0 when the position costs money }
function PositionCost(const Legs: TLegs): Double;
{ The Greeks of the whole position before it expires }
function PositionGreeks(const Legs: TLegs; Share, Years, Rate,
  Volatility: Double; Yield: Double = 0): TGreeks;

{ The quote of a position from those of its legs, rounded to cents. To buy
  the position one pays the ask for what is bought and gets the bid for
  what is sold. With Crossed False both take the same side, which is how
  the book quotes the iron condor; its bid can then be above its ask. }
function PositionQuote(const Legs: TLegs; const Quotes: TQuoteArray;
  Crossed: Boolean = True): TQuote;
function Quote(Bid, Ask: Double): TQuote;

implementation

uses
  Math, MathX, FormatX;

const
  cInvSqrt2 = 0.70710678118654752440;
  cInvSqrt2Pi = 0.39894228040143267794;

function Cdf(X: Double): Double;
begin
  Result := 0.5 * MathX.Erfc(-X * cInvSqrt2);
end;

function Pdf(X: Double): Double;
begin
  Result := cInvSqrt2Pi * Exp(-0.5 * X * X);
end;

procedure CheckInputs(Share, Strike, Years, Rate, Yield: Double);
  { entry point }

  procedure Check(X: Double; Positive: Boolean; const Name: string);
  begin
    if Math.IsNan(X) or Math.IsInfinite(X) then
      raise EOptionError.Create(Name + ' is not a number');
    if Positive and (X <= 0.0) then
      raise EOptionError.Create(Name + ' must be above 0');
  end;

begin
  Check(Share, True, 'Share');
  Check(Strike, True, 'Strike');
  Check(Years, False, 'Years');
  Check(Rate, False, 'Rate');
  Check(Yield, False, 'Yield');
  if Years < 0.0 then
    raise EOptionError.Create('the option has expired');
end;

procedure CheckVolatility(X: Double);  { entry point }
begin
  if Math.IsNan(X) or Math.IsInfinite(X) or (X < 0.0) then
    raise EOptionError.Create('Volatility must be a number, 0 or more');
end;

{ ---- Prices ---- }

{ The price before discounting, for the forward price of the share. S is
  the volatility times the root of the time. Written for the side without
  value at once, which loses no digits. }
function Forwarded(Kind: TOptionKind; Forward, Strike, S: Double): Double;
var
  Sign, D1, Certain: Double;
  Swapped: Boolean;
begin
  Sign := 1.0;
  if Kind = okPut then
    Sign := -1.0;
  Certain := Sign * (Forward - Strike);
  if S <= 0.0 then
    Exit(Math.Max(Certain, 0.0));
  Swapped := Certain > 0.0;
  if Swapped then
    Sign := -Sign;
  D1 := Ln(Forward / Strike) / S + 0.5 * S;
  Result := Sign * (Forward * Cdf(Sign * D1) - Strike *
    Cdf(Sign * (D1 - S)));
  Result := Math.Max(Result, 0.0);
  if Swapped then
    Result := Result + Certain;
end;

function OptionPrice(Kind: TOptionKind; Share, Strike, Years, Rate,
  Volatility, Yield: Double): Double;
begin
  CheckInputs(Share, Strike, Years, Rate, Yield);
  CheckVolatility(Volatility);
  Result := Exp(-Rate * Years) * Forwarded(Kind, Share *
    Exp((Rate - Yield) * Years), Strike, Volatility * Sqrt(Years));
end;

function OptionGreeks(Kind: TOptionKind; Share, Strike, Years, Rate,
  Volatility, Yield: Double): TGreeks;
var
  Sign, S, D1, D2, Paid, Interest: Double;
begin
  Result := Default(TGreeks);
  Result.Price := OptionPrice(Kind, Share, Strike, Years, Rate, Volatility,
    Yield);
  Sign := 1.0;
  if Kind = okPut then
    Sign := -1.0;
  Paid := Exp(-Yield * Years);
  Interest := Exp(-Rate * Years);
  S := Volatility * Sqrt(Years);
  if S = 0.0 then
  begin
    if Sign * (Share * Paid - Strike * Interest) > 0.0 then
      Result.Delta := Sign * Paid;
    Exit;
  end;
  D1 := (Ln(Share / Strike) + (Rate - Yield) * Years) / S + 0.5 * S;
  D2 := D1 - S;
  Result.Delta := Sign * Paid * Cdf(Sign * D1);
  Result.Gamma := Paid * Pdf(D1) / (Share * S);
  Result.Vega := Share * Paid * Pdf(D1) * Sqrt(Years) / 100.0;
  Result.Rho := Sign * Strike * Years * Interest * Cdf(Sign * D2) / 100.0;
  Result.Theta := (-Share * Paid * Pdf(D1) * Volatility /
    (2.0 * Sqrt(Years)) - Sign * Rate * Strike * Interest * Cdf(Sign * D2) +
    Sign * Yield * Share * Paid * Cdf(Sign * D1)) / 365.0;
end;

function ImpliedVolatility(Kind: TOptionKind; Price, Share, Strike, Years,
  Rate, Yield: Double): Double;  { entry point }
var
  Forward, Target, Certain, Sign, Low, High, S, Next, Value, Slope, D1:
    Double;
  I: Integer;
begin
  CheckInputs(Share, Strike, Years, Rate, Yield);
  if Math.IsInfinite(Price) then
    raise EOptionError.Create('Price is infinite');
  Result := MathX.NaN;
  if Math.IsNan(Price) or (Years = 0.0) then
    Exit;
  Forward := Share * Exp((Rate - Yield) * Years);
  Target := Price * Exp(Rate * Years);
  Sign := 1.0;
  if Kind = okPut then
    Sign := -1.0;
  Certain := Sign * (Forward - Strike);
  { the option on the other side has the same volatility and holds only the
    value of the time }
  if Certain > 0.0 then
  begin
    Target := Target - Certain;
    if Abs(Target) <= 4e-16 * (Certain + Price) then
      Target := 0.0;
    if Kind = okCall then
      Kind := okPut
    else
      Kind := okCall;
  end;
  if (Target < 0.0) or (Target >= Math.Min(Forward, Strike)) then
    Exit;
  if Target = 0.0 then
    Exit(0.0);
  Low := 0.0;
  High := 1.0;
  while Forwarded(Kind, Forward, Strike, High) < Target do
  begin
    Low := High;
    High := 2.0 * High;
    if High > 1e3 then
      Exit;
  end;
  { Newton's method on the logarithm of the price, kept between bounds }
  S := 0.5 * (Low + High);
  for I := 1 to 200 do
  begin
    Value := Forwarded(Kind, Forward, Strike, S);
    if Value = Target then
      Break;
    if Value > Target then
      High := S
    else
      Low := S;
    Next := -1.0;
    if Value > 0.0 then
    begin
      D1 := Ln(Forward / Strike) / S + 0.5 * S;
      Slope := Forward * Pdf(D1) / Value;
      if Slope > 0.0 then
        Next := S - Ln(Value / Target) / Slope;
    end;
    if (Next <= Low) or (Next >= High) then
      Next := 0.5 * (Low + High);
    if Abs(Next - S) <= 1e-15 * S then
      Break;
    S := Next;
  end;
  Result := S / Sqrt(Years);
end;

function YearsBetween(First, Last: TDateTime): Double;
begin
  Result := (Last - First) / 365.0;
end;

{ ---- Contracts ---- }

function TryParseContract(const Symbol: string;
  out Contract: TContract): Boolean;
var
  S, Digits: string;
  I, Year, Month, Day: Integer;
  Strike: Int64;
begin
  Contract := Default(TContract);
  Result := False;
  S := Trim(Symbol);
  if Length(S) < 16 then
    Exit;
  Digits := Copy(S, Length(S) - 14, 15);
  for I := 1 to 15 do
    if (I <> 7) and not (Digits[I] in ['0'..'9']) then
      Exit;
  case Digits[7] of
    'C': Contract.Kind := okCall;
    'P': Contract.Kind := okPut;
  else
    Exit;
  end;
  Contract.Underlying := Trim(Copy(S, 1, Length(S) - 15));
  Year := 2000 + StrToInt(Copy(Digits, 1, 2));
  Month := StrToInt(Copy(Digits, 3, 2));
  Day := StrToInt(Copy(Digits, 5, 2));
  Strike := StrToInt64(Copy(Digits, 8, 8));
  Contract.Strike := Strike / 1000.0;
  Result := (Contract.Underlying <> '') and
    TryEncodeDate(Year, Month, Day, Contract.Expiration);
end;

function ParseContract(const Symbol: string): TContract;  { entry point }
begin
  if not TryParseContract(Symbol, Result) then
    raise EOptionError.CreateFmt('''%s'' is no symbol of an option',
      [Symbol]);
end;

function ContractSymbol(const Contract: TContract): string;  { entry point }
const
  cLetters: array[TOptionKind] of Char = ('C', 'P');
var
  Strike: Int64;
begin
  Strike := Round(Contract.Strike * 1000.0);
  if (Contract.Underlying = '') or (Strike < 0) or (Strike > 99999999) then
    raise EOptionError.Create('there is no symbol for this option');
  Result := Contract.Underlying +
    FormatDateTime('yymmdd', Contract.Expiration) +
    cLetters[Contract.Kind] + Format('%.8d', [Strike]);
end;

{ ---- Positions ---- }

function Leg(Kind: TOptionKind; Strike, Premium: Double;
  Quantity: Integer): TLeg;
begin
  Result.IsShare := False;
  Result.Kind := Kind;
  Result.Strike := Strike;
  Result.Premium := Premium;
  Result.Quantity := Quantity;
end;

function ShareLeg(Price: Double; Quantity: Integer): TLeg;
begin
  Result := Default(TLeg);
  Result.IsShare := True;
  Result.Premium := Price;
  Result.Quantity := Quantity;
end;

function Straddle(Strike, CallPremium, PutPremium: Double;
  Quantity: Integer): TLegs;
begin
  Result := nil;
  SetLength(Result, 2);
  Result[0] := Leg(okCall, Strike, CallPremium, Quantity);
  Result[1] := Leg(okPut, Strike, PutPremium, Quantity);
end;

function Strangle(PutStrike, CallStrike, PutPremium, CallPremium: Double;
  Quantity: Integer): TLegs;  { entry point }
begin
  if PutStrike >= CallStrike then
    raise EOptionError.Create('the put of a strangle is below its call');
  Result := nil;
  SetLength(Result, 2);
  Result[0] := Leg(okPut, PutStrike, PutPremium, Quantity);
  Result[1] := Leg(okCall, CallStrike, CallPremium, Quantity);
end;

function ShortIronCondor(const Strikes, Premiums: array of Double;
  Quantity: Integer): TLegs;  { entry point }
begin
  if (Length(Strikes) <> 4) or (Length(Premiums) <> 4) then
    raise EOptionError.Create('an iron condor has four strikes and four ' +
      'premiums');
  if not ((Strikes[0] < Strikes[1]) and (Strikes[1] < Strikes[2]) and
    (Strikes[2] < Strikes[3])) then
    raise EOptionError.Create('the strikes of an iron condor must ascend');
  Result := nil;
  SetLength(Result, 4);
  Result[0] := Leg(okPut, Strikes[0], Premiums[0], Quantity);
  Result[1] := Leg(okPut, Strikes[1], Premiums[1], -Quantity);
  Result[2] := Leg(okCall, Strikes[2], Premiums[2], -Quantity);
  Result[3] := Leg(okCall, Strikes[3], Premiums[3], Quantity);
end;

function Payoff(const Legs: TLegs; Share: Double): Double;
var
  I: Integer;
  Worth: Double;
begin
  Result := 0.0;
  for I := 0 to High(Legs) do
  begin
    if Legs[I].IsShare then
      Worth := Share
    else if Legs[I].Kind = okCall then
      Worth := Math.Max(Share - Legs[I].Strike, 0.0)
    else
      Worth := Math.Max(Legs[I].Strike - Share, 0.0);
    Result := Result + Legs[I].Quantity * (Worth - Legs[I].Premium);
  end;
end;

function PayoffLimits(const Legs: TLegs): TPayoffLimits;
var
  Corners: TDoubleArray;
  I, J, Slope: Integer;
  X, A, B: Double;

  procedure AddCorner(Value: Double);
  var
    K: Integer;
  begin
    K := High(Corners);
    while (K >= 0) and (Corners[K] > Value) do
      Dec(K);
    if (K >= 0) and (Corners[K] = Value) then
      Exit;
    Insert(Value, Corners, K + 1);
  end;

  procedure AddBreakEven(Value: Double);
  begin
    if (Result.BreakEvens <> nil) and
      (Result.BreakEvens[High(Result.BreakEvens)] = Value) then
      Exit;
    Insert(Value, Result.BreakEvens, Length(Result.BreakEvens));
  end;

begin
  Result.BreakEvens := nil;
  { a line between the strikes, from 0 on }
  Corners := nil;
  AddCorner(0.0);
  Slope := 0;                    { after the last strike }
  for I := 0 to High(Legs) do
  begin
    if not Legs[I].IsShare then
      AddCorner(Legs[I].Strike);
    if Legs[I].IsShare or (Legs[I].Kind = okCall) then
      Slope := Slope + Legs[I].Quantity;
  end;
  Result.MaxProfit := Payoff(Legs, 0.0);
  Result.MaxLoss := Result.MaxProfit;
  B := Result.MaxProfit;
  if B = 0.0 then
    AddBreakEven(0.0);
  for J := 1 to High(Corners) do
  begin
    A := B;
    B := Payoff(Legs, Corners[J]);
    Result.MaxProfit := Math.Max(Result.MaxProfit, B);
    Result.MaxLoss := Math.Min(Result.MaxLoss, B);
    if B = 0.0 then
      AddBreakEven(Corners[J])
    else if (A <> 0.0) and ((A > 0.0) <> (B > 0.0)) then
    begin
      X := Corners[J - 1] + (Corners[J] - Corners[J - 1]) * A / (A - B);
      AddBreakEven(X);
    end;
  end;
  if Slope > 0 then
    Result.MaxProfit := Math.Infinity
  else if Slope < 0 then
    Result.MaxLoss := Math.NegInfinity;
  if (Slope <> 0) and (B <> 0.0) and ((B > 0.0) <> (Slope > 0)) then
    AddBreakEven(Corners[High(Corners)] - B / Slope);
end;

function PositionCost(const Legs: TLegs): Double;
var
  I: Integer;
begin
  Result := 0.0;
  for I := 0 to High(Legs) do
    Result := Result + Legs[I].Quantity * Legs[I].Premium;
end;

function PositionGreeks(const Legs: TLegs; Share, Years, Rate, Volatility,
  Yield: Double): TGreeks;
var
  I: Integer;
  G: TGreeks;
begin
  Result := Default(TGreeks);
  for I := 0 to High(Legs) do
  begin
    if Legs[I].IsShare then
    begin
      G := Default(TGreeks);
      G.Price := Share;
      G.Delta := 1.0;
    end
    else
      G := OptionGreeks(Legs[I].Kind, Share, Legs[I].Strike, Years, Rate,
        Volatility, Yield);
    Result.Price := Result.Price + Legs[I].Quantity * G.Price;
    Result.Delta := Result.Delta + Legs[I].Quantity * G.Delta;
    Result.Gamma := Result.Gamma + Legs[I].Quantity * G.Gamma;
    Result.Theta := Result.Theta + Legs[I].Quantity * G.Theta;
    Result.Vega := Result.Vega + Legs[I].Quantity * G.Vega;
    Result.Rho := Result.Rho + Legs[I].Quantity * G.Rho;
  end;
end;

{ round(X, 2) }
function Cents(X: Double): Double;
var
  Code: Integer;
begin
  Val(FormatX.FormatFloatFixed(X, 2, False), Result, Code);
end;

function Quote(Bid, Ask: Double): TQuote;
begin
  Result.Bid := Bid;
  Result.Ask := Ask;
  Result.Mid := Cents((Bid + Ask) / 2.0);
end;

function PositionQuote(const Legs: TLegs; const Quotes: TQuoteArray;
  Crossed: Boolean): TQuote;  { entry point }
var
  I: Integer;
  Bid, Ask: Double;
begin
  if Length(Legs) <> Length(Quotes) then
    raise EOptionError.CreateFmt('%d quotes for %d legs', [Length(Quotes),
      Length(Legs)]);
  Bid := 0.0;
  Ask := 0.0;
  for I := 0 to High(Legs) do
    if (Legs[I].Quantity > 0) or not Crossed then
    begin
      Bid := Bid + Legs[I].Quantity * Quotes[I].Bid;
      Ask := Ask + Legs[I].Quantity * Quotes[I].Ask;
    end
    else
    begin
      Bid := Bid + Legs[I].Quantity * Quotes[I].Ask;
      Ask := Ask + Legs[I].Quantity * Quotes[I].Bid;
    end;
  Result := Quote(Cents(Bid), Cents(Ask));
end;

end.
