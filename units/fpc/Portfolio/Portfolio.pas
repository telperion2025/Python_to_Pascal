unit Portfolio;

{ Portfolio - an account with many assets, and the simulation of a strategy
  that trades them: orders in shares, in money or as a part of the account,
  limit and stop orders, commissions, and prices that get worse with the
  size of an order.

  What chapter 7 of "Python for Algorithmic Trading Cookbook" does with
  Zipline, and what chapter 12 does by hand with target orders. Own code,
  not translated; the numbers agree with zipline-reloaded 3.2.1.

  A strategy is a loop over the bars:

    Sim := Portfolio.TPortfolioSimulation.Create(Market,
      Portfolio.PortfolioOptions(100000));
    while Sim.NextBar do
      if Weekly[Sim.Bar] then
        for I := 0 to High(Market.Close) do
          if Sim.CanTrade(I) and not Sim.HasOpenOrders(I) then
            Sim.OrderTargetPercent(I, Weights[I]);
    Result := Sim.Outcome;

  How a bar runs:
    - NextBar goes on to the next bar and tries to fill the open orders at
      its close, the oldest first. So an order placed on a bar is filled on
      the next one at the earliest, never at a price that was known when it
      was placed.
    - On a bar without a price or without volume nothing is filled.
    - The strategy then sees the account with the prices of this bar.
    - When an asset has no more prices until the end, its position is sold
      at the last price on the bar after, without costs, and its orders are
      cancelled.

  Orders:
    - Whole shares only: parts of a share are cut off, unless they are
      within 0.0001 of a whole one.
    - A limit order is filled at the limit or better. A stop order becomes
      a market order when the price has reached the stop, a stop-limit
      order a limit order.
    - Money is not checked: an order for more than the cash makes the cash
      negative, which is a loan, and a sale of more than the position is a
      short sale. Neither costs interest.
    - An order stays open until it is filled or cancelled.

  Slippage: slVolumeShare fills at most VolumeLimit of the volume of a bar
  and moves the price by Impact times the square of the part taken;
  slBasisPoints moves it by Spread basis points; slSpread by half of
  Spread, in money.

  Differences from Zipline:
    - No splits and dividends: take adjusted prices.
    - Limit orders hold their limit with every kind of slippage. With
      FixedSlippage and FixedBasisPointsSlippage Zipline adds the slippage
      after the limit.
    - Contracts with a multiplier are paid in full like shares, where
      Zipline settles futures by the day. The value is the same.
    - One bar is one day, or whatever the data hold; Zipline knows minutes
      too.

  Goldens: src/portfolio_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Factors;

type
  EPortfolioError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;
  TIntArray = PyTypes.TIntArray;
  TStringArray = PyTypes.TStringArray;
  TPanel = Factors.TPanel;

  { Close and Volume hold a series for each asset. Volume nil: any order can
    be filled. Multipliers nil: 1 for each; an option contract has 100. }
  TMarketData = record
    Assets: TStringArray;
    Close, Volume: TPanel;
    Multipliers: TDoubleArray;
  end;

  TCommissionKind = (cmNone, cmPerShare, cmPerTrade, cmPerDollar);
  TCommission = record
    Kind: TCommissionKind;
    Cost: Double;                { per share, per order or per dollar }
    Minimum: Double;             { cmPerShare: for each order }
  end;

  TSlippageKind = (slNone, slSpread, slBasisPoints, slVolumeShare);
  TSlippage = record
    Kind: TSlippageKind;
    Spread: Double;              { slSpread: money; slBasisPoints }
    VolumeLimit: Double;         { slBasisPoints, slVolumeShare }
    Impact: Double;              { slVolumeShare }
  end;

  TPortfolioOptions = record
    InitCash: Double;
    Commission: TCommission;
    Slippage: TSlippage;
  end;

  TOrderStatus = (osOpen, osFilled, osCancelled);
  TPortfolioOrder = record
    Id, Asset: Integer;
    Bar: Integer;                { when it was placed }
    Amount, Filled: Int64;       { below 0 for a sale }
    Limit, Stop: Double;         { 0 = none }
    Triggered: Boolean;          { the stop has been reached }
    Status: TOrderStatus;
    Commission: Double;          { paid so far }
  end;
  TPortfolioOrders = array of TPortfolioOrder;

  { An order that was filled, or a part of it }
  TFill = record
    Order: Integer;              { its Id; -1: the asset has ended }
    Bar, Asset: Integer;
    Amount: Int64;
    Price: Double;
    Commission: Double;
  end;
  TFills = array of TFill;

  TPosition = record
    Amount: Int64;
    CostBasis: Double;           { for each share, commissions included }
    LastPrice: Double;           { NaN before the first one }
  end;

  TPortfolioAccount = class
  private
    FAssets: TStringArray;
    FMultipliers: TDoubleArray;
    FOptions: TPortfolioOptions;
    FCash: Double;
    FPositions: array of TPosition;
    FOpen: array of TIntArray;   { the open orders of each asset }
    FOrders: TPortfolioOrders;
    FFills: TFills;
    FOrderCount, FFillCount: Integer;
    function GetFills: TFills;
    function GetOrders: TPortfolioOrders;
    function GetPosition(Asset: Integer): TPosition;
    procedure CheckAsset(Asset: Integer);
    procedure Settle(Asset, Id: Integer; Amount: Int64; Price,
      Fee: Double);
    function FeeOf(const Order: TPortfolioOrder; Amount: Int64;
      Price: Double): Double;
  protected
    FBar: Integer;
    procedure Trade(Asset: Integer; BuyPrice, SellPrice, Volume: Double);
    procedure Mark(Asset: Integer; Price: Double);
    procedure CloseAt(Asset: Integer; Price: Double);
  public
    { Multipliers nil: 1 for each asset }
    constructor Create(const AssetNames: TStringArray;
      const AOptions: TPortfolioOptions;
      const Multipliers: TDoubleArray = nil);
    function AssetNumber(const Name: string): Integer;

    { Orders: above 0 to buy, below to sell. The result is the number of
      the order, or -1 when there is nothing to trade. Limit and Stop 0
      are none; both together make a stop-limit order. }
    function Order(Asset: Integer; Shares: Double; Limit: Double = 0;
      Stop: Double = 0): Integer; virtual;
    function OrderValue(Asset: Integer; Money: Double; Limit: Double = 0;
      Stop: Double = 0): Integer;
    function OrderPercent(Asset: Integer; Part: Double; Limit: Double = 0;
      Stop: Double = 0): Integer;
    { These bring the position to the target: shares, money, or a part of
      the value of the account, 0.1 being 10 percent. Open orders do not
      count for the position. }
    function OrderTarget(Asset: Integer; Shares: Double; Limit: Double = 0;
      Stop: Double = 0): Integer;
    function OrderTargetValue(Asset: Integer; Money: Double;
      Limit: Double = 0; Stop: Double = 0): Integer;
    function OrderTargetPercent(Asset: Integer; Part: Double;
      Limit: Double = 0; Stop: Double = 0): Integer;
    procedure Cancel(OrderId: Integer); virtual;
    procedure CancelAll(Asset: Integer);
    function HasOpenOrders(Asset: Integer): Boolean;
    { It has had a price }
    function CanTrade(Asset: Integer): Boolean;
    { One of the orders or fills, without a copy of all of them }
    function OrderAt(OrderId: Integer): TPortfolioOrder;
    function FillAt(Index: Integer): TFill;

    { Shares times price and multiplier, below 0 for short positions }
    function PositionValue(Asset: Integer): Double;
    { Cash and all positions }
    function Value: Double;
    { Of the open positions, against their cost basis }
    function UnrealizedProfit: Double;
    { The rest of the profit since the start }
    function RealizedProfit: Double;
    { The sum of all positions, short ones counted as positive, over the
      value of the account; NaN when that is not above 0 }
    function GrossLeverage: Double;
    function NetLeverage: Double;

    property Assets: TStringArray read FAssets;
    property Bar: Integer read FBar;         { -1 before the first one }
    property Cash: Double read FCash;
    property FillCount: Integer read FFillCount;
    property Fills: TFills read GetFills;
    property Options: TPortfolioOptions read FOptions;
    property OrderCount: Integer read FOrderCount;
    property Orders: TPortfolioOrders read GetOrders;
    property Positions[Asset: Integer]: TPosition read GetPosition;
  end;

  { The account after each bar }
  TPortfolioResult = record
    Assets: TStringArray;
    Value, Cash, Returns: TDoubleArray;
    Holdings: TPanel;            { the value of each position }
    Shares: TPanel;
    Orders: TPortfolioOrders;
    Fills: TFills;
    Multipliers: TDoubleArray;
  end;

  TPortfolioSimulation = class(TPortfolioAccount)
  private
    FMarket: TMarketData;
    FBarCount: Integer;
    FLastPriced: TIntArray;      { the last bar with a price }
    FResult: TPortfolioResult;
  public
    constructor Create(const Market: TMarketData;
      const AOptions: TPortfolioOptions);
    { False after the last bar }
    function NextBar: Boolean;
    { The bars so far }
    function Outcome: TPortfolioResult;
    property BarCount: Integer read FBarCount;
  end;

function PortfolioOptions(InitCash: Double = 100000): TPortfolioOptions;
  overload;
function PortfolioOptions(InitCash: Double; const Commission: TCommission;
  const Slippage: TSlippage): TPortfolioOptions; overload;
{ commission.PerShare, PerTrade and PerDollar }
function PerShare(Cost: Double = 0.001; Minimum: Double = 0): TCommission;
function PerTrade(Cost: Double): TCommission;
function PerDollar(Cost: Double = 0.0015): TCommission;
{ slippage.VolumeShareSlippage, FixedBasisPointsSlippage, FixedSlippage }
function VolumeShareSlippage(VolumeLimit: Double = 0.025;
  Impact: Double = 0.1): TSlippage;
function BasisPointsSlippage(BasisPoints: Double = 5;
  VolumeLimit: Double = 0.1): TSlippage;
function SpreadSlippage(Spread: Double): TSlippage;

function MarketData(const Assets: TStringArray; const Close: TPanel;
  const Volume: TPanel = nil): TMarketData;
{ Trades to the weights on each bar where they are not NaN: the part of the
  account for each asset, below 0 for a short position. An asset with an
  open order is left alone. }
function SimulateWeights(const Market: TMarketData; const Weights: TPanel;
  const Options: TPortfolioOptions): TPortfolioResult;

implementation

uses
  Math, MathX;

{ ---- Options ---- }

function PortfolioOptions(InitCash: Double): TPortfolioOptions;
begin
  { The kinds left at their defaults mean no costs and no slippage }
  Result := Default(TPortfolioOptions);
  Result.InitCash := InitCash;
end;

function PortfolioOptions(InitCash: Double; const Commission: TCommission;
  const Slippage: TSlippage): TPortfolioOptions;
begin
  Result.InitCash := InitCash;
  Result.Commission := Commission;
  Result.Slippage := Slippage;
end;

function PerShare(Cost, Minimum: Double): TCommission;
begin
  Result.Kind := cmPerShare;
  Result.Cost := Cost;
  Result.Minimum := Minimum;
end;

function PerTrade(Cost: Double): TCommission;
begin
  Result.Kind := cmPerTrade;
  Result.Cost := Cost;
  Result.Minimum := 0.0;
end;

function PerDollar(Cost: Double): TCommission;
begin
  Result.Kind := cmPerDollar;
  Result.Cost := Cost;
  Result.Minimum := 0.0;
end;

function VolumeShareSlippage(VolumeLimit, Impact: Double): TSlippage;
begin
  { Default clears the numbers that this kind does not use, here and in the
    two routines below }
  Result := Default(TSlippage);
  Result.Kind := slVolumeShare;
  Result.VolumeLimit := VolumeLimit;
  Result.Impact := Impact;
end;

function BasisPointsSlippage(BasisPoints, VolumeLimit: Double): TSlippage;
begin
  Result := Default(TSlippage);
  Result.Kind := slBasisPoints;
  Result.Spread := BasisPoints;
  Result.VolumeLimit := VolumeLimit;
end;

function SpreadSlippage(Spread: Double): TSlippage;
begin
  Result := Default(TSlippage);
  Result.Kind := slSpread;
  Result.Spread := Spread;
end;

function MarketData(const Assets: TStringArray; const Close,
  Volume: TPanel): TMarketData;
begin
  Result.Assets := Assets;
  Result.Close := Close;
  Result.Volume := Volume;
  Result.Multipliers := nil;
end;

{ Finite, not below 0, and above 0 if Positive }
procedure CheckNumber(Value: Double; Positive: Boolean; const Name: string);
  { entry point }
begin
  if Math.IsNan(Value) or Math.IsInfinite(Value) or (Value < 0.0) or
    (Positive and (Value = 0.0)) then
    raise EPortfolioError.Create(Name + ' has no valid value');
end;

procedure CheckOptions(const O: TPortfolioOptions);
begin
  CheckNumber(O.InitCash, True, 'InitCash');
  CheckNumber(O.Commission.Cost, False, 'Commission.Cost');
  CheckNumber(O.Commission.Minimum, False, 'Commission.Minimum');
  CheckNumber(O.Slippage.Spread, False, 'Slippage.Spread');
  CheckNumber(O.Slippage.Impact, False, 'Slippage.Impact');
  { The limit counts only for the two kinds that use it, and must allow
    something then }
  CheckNumber(O.Slippage.VolumeLimit,
    O.Slippage.Kind in [slBasisPoints, slVolumeShare],
    'Slippage.VolumeLimit');
end;

{ ---- TPortfolioAccount ---- }

constructor TPortfolioAccount.Create(const AssetNames: TStringArray;
  const AOptions: TPortfolioOptions; const Multipliers: TDoubleArray);
  { entry point }
var
  I: Integer;
begin
  inherited Create;
  CheckOptions(AOptions);
  { Multipliers are the units of a contract, such as 100 shares for one
    option; without any each is 1 }
  if (Multipliers <> nil) and
    (Length(Multipliers) <> Length(AssetNames)) then
    raise EPortfolioError.CreateFmt('%d multipliers for %d assets',
      [Length(Multipliers), Length(AssetNames)]);
  FAssets := Copy(AssetNames);
  FOptions := AOptions;
  FCash := AOptions.InitCash;
  { No bar has been seen yet }
  FBar := -1;
  SetLength(FMultipliers, Length(FAssets));
  SetLength(FPositions, Length(FAssets));
  SetLength(FOpen, Length(FAssets));
  for I := 0 to High(FAssets) do
  begin
    FMultipliers[I] := 1.0;
    if Multipliers <> nil then
    begin
      CheckNumber(Multipliers[I], True, 'Multipliers');
      FMultipliers[I] := Multipliers[I];
    end;
    { NaN: no price is known, so the asset can not be traded }
    FPositions[I].LastPrice := MathX.NaN;
  end;
end;

procedure TPortfolioAccount.CheckAsset(Asset: Integer);  { entry point }
begin
  if (Asset < 0) or (Asset > High(FAssets)) then
    raise EPortfolioError.CreateFmt('there is no asset %d', [Asset]);
end;

function TPortfolioAccount.AssetNumber(const Name: string): Integer;
  { entry point }
begin
  { Leaves the loop with the number in Result once the name is found }
  for Result := 0 to High(FAssets) do
    if FAssets[Result] = Name then
      Exit;
  raise EPortfolioError.CreateFmt('there is no asset ''%s''', [Name]);
end;

function TPortfolioAccount.GetFills: TFills;
begin
  { The list has room for more at its end; only the part in use is copied }
  Result := Copy(FFills, 0, FFillCount);
end;

function TPortfolioAccount.GetOrders: TPortfolioOrders;
begin
  Result := Copy(FOrders, 0, FOrderCount);
end;

function TPortfolioAccount.GetPosition(Asset: Integer): TPosition;
begin
  CheckAsset(Asset);
  Result := FPositions[Asset];
end;

function TPortfolioAccount.Order(Asset: Integer; Shares, Limit,
  Stop: Double): Integer;  { entry point }
const
  cMost = 1e11;
var
  Near: Double;
  New: TPortfolioOrder;
begin
  CheckAsset(Asset);
  if Math.IsNan(Shares) or Math.IsInfinite(Shares) then
    raise EPortfolioError.Create('an order needs a number of shares');
  { A bound that is far above all real orders and keeps the sums within Int64
    }
  if Abs(Shares) > cMost then
    raise EPortfolioError.Create('an order can not have more than ' +
      '100 billion shares');
  CheckNumber(Limit, False, 'Limit');
  CheckNumber(Stop, False, 'Stop');
  { Orders are for whole shares and are cut off. A number that is a whole one
    but for its rounding, such as 9.99999, counts as that; Zipline does the
    same. }
  Near := Int(Shares + Math.Sign(Shares) * 0.5);
  if Abs(Shares - Near) <= 0.0001 then
    Shares := Near;
  New := Default(TPortfolioOrder);
  New.Amount := Trunc(Shares);
  { Less than one share: there is nothing to order }
  if New.Amount = 0 then
    Exit(-1);
  { The number of an order is its place in the list }
  New.Id := FOrderCount;
  New.Asset := Asset;
  { The bar in which it was placed; it is filled by a later one }
  New.Bar := FBar;
  New.Limit := Limit;
  New.Stop := Stop;
  if FOrderCount = Length(FOrders) then
    SetLength(FOrders, 2 * FOrderCount + 64);
  FOrders[FOrderCount] := New;
  Inc(FOrderCount);
  { The open orders of each asset are listed apart, so that Trade need not
    look through all orders }
  SetLength(FOpen[Asset], Length(FOpen[Asset]) + 1);
  FOpen[Asset][High(FOpen[Asset])] := New.Id;
  Result := New.Id;
end;

function TPortfolioAccount.OrderValue(Asset: Integer; Money, Limit,
  Stop: Double): Integer;  { entry point }
var
  Price: Double;
begin
  CheckAsset(Asset);
  Price := FPositions[Asset].LastPrice;
  if Math.IsNan(Price) then
    raise EPortfolioError.CreateFmt('%s has no price yet', [FAssets[Asset]]);
  { How many shares the money buys at the last price }
  Result := Order(Asset, Money / (Price * FMultipliers[Asset]), Limit, Stop);
end;

function TPortfolioAccount.OrderPercent(Asset: Integer; Part, Limit,
  Stop: Double): Integer;
begin
  Result := OrderValue(Asset, Part * Value, Limit, Stop);
end;

function TPortfolioAccount.OrderTarget(Asset: Integer; Shares, Limit,
  Stop: Double): Integer;
begin
  CheckAsset(Asset);
  { The difference between what should be there and what is there. Open orders
    are not counted, so a caller with some still open would order twice. }
  Result := Order(Asset, Shares - FPositions[Asset].Amount, Limit, Stop);
end;

function TPortfolioAccount.OrderTargetValue(Asset: Integer; Money, Limit,
  Stop: Double): Integer;  { entry point }
var
  Price: Double;
begin
  CheckAsset(Asset);
  Price := FPositions[Asset].LastPrice;
  if Math.IsNan(Price) then
    raise EPortfolioError.CreateFmt('%s has no price yet', [FAssets[Asset]]);
  Result := OrderTarget(Asset, Money / (Price * FMultipliers[Asset]), Limit,
    Stop);
end;

function TPortfolioAccount.OrderTargetPercent(Asset: Integer; Part, Limit,
  Stop: Double): Integer;
begin
  Result := OrderTargetValue(Asset, Part * Value, Limit, Stop);
end;

procedure TPortfolioAccount.Cancel(OrderId: Integer);  { entry point }
var
  I, J, Asset: Integer;
begin
  if (OrderId < 0) or (OrderId >= FOrderCount) then
    raise EPortfolioError.CreateFmt('there is no order %d', [OrderId]);
  { A filled or cancelled order stays as it is }
  if FOrders[OrderId].Status <> osOpen then
    Exit;
  FOrders[OrderId].Status := osCancelled;
  Asset := FOrders[OrderId].Asset;
  { Closes the gap in the list and keeps the order of the others }
  J := 0;
  for I := 0 to High(FOpen[Asset]) do
    if FOpen[Asset][I] <> OrderId then
    begin
      FOpen[Asset][J] := FOpen[Asset][I];
      Inc(J);
    end;
  SetLength(FOpen[Asset], J);
end;

procedure TPortfolioAccount.CancelAll(Asset: Integer);
begin
  CheckAsset(Asset);
  { Each call takes the first one off the list }
  while FOpen[Asset] <> nil do
    Cancel(FOpen[Asset][0]);
end;

function TPortfolioAccount.HasOpenOrders(Asset: Integer): Boolean;
begin
  CheckAsset(Asset);
  Result := FOpen[Asset] <> nil;
end;

function TPortfolioAccount.CanTrade(Asset: Integer): Boolean;
begin
  CheckAsset(Asset);
  { The price is known from the first bar with one }
  Result := not Math.IsNan(FPositions[Asset].LastPrice);
end;

function TPortfolioAccount.OrderAt(OrderId: Integer): TPortfolioOrder;
  { entry point }
begin
  if (OrderId < 0) or (OrderId >= FOrderCount) then
    raise EPortfolioError.CreateFmt('there is no order %d', [OrderId]);
  Result := FOrders[OrderId];
end;

function TPortfolioAccount.FillAt(Index: Integer): TFill;  { entry point }
begin
  if (Index < 0) or (Index >= FFillCount) then
    raise EPortfolioError.CreateFmt('there is no fill %d', [Index]);
  Result := FFills[Index];
end;

function TPortfolioAccount.PositionValue(Asset: Integer): Double;
begin
  CheckAsset(Asset);
  { Comes first, because the last price may still be NaN }
  if FPositions[Asset].Amount = 0 then
    Exit(0.0);
  Result := FPositions[Asset].Amount * FPositions[Asset].LastPrice *
    FMultipliers[Asset];
end;

function TPortfolioAccount.Value: Double;
var
  I: Integer;
begin
  { Cash and positions together; a short position counts against it }
  Result := FCash;
  for I := 0 to High(FPositions) do
    Result := Result + PositionValue(I);
end;

function TPortfolioAccount.UnrealizedProfit: Double;
var
  I: Integer;
begin
  Result := 0.0;
  for I := 0 to High(FPositions) do
    if FPositions[I].Amount <> 0 then
      { What the open positions would bring over what they have cost. The sign
        of Amount makes it right for short ones too. }
      Result := Result + FPositions[I].Amount * FMultipliers[I] *
        (FPositions[I].LastPrice - FPositions[I].CostBasis);
end;

function TPortfolioAccount.RealizedProfit: Double;
begin
  { All that was gained, less what is still open }
  Result := Value - FOptions.InitCash - UnrealizedProfit;
end;

function TPortfolioAccount.GrossLeverage: Double;
var
  I: Integer;
begin
  { Of nothing or less there is no leverage }
  if Value <= 0.0 then
    Exit(MathX.NaN);
  Result := 0.0;
  for I := 0 to High(FPositions) do
    { Long and short positions add up here, in the net leverage below they
      cancel out }
    Result := Result + Abs(PositionValue(I));
  Result := Result / Value;
end;

function TPortfolioAccount.NetLeverage: Double;
begin
  if Value <= 0.0 then
    Exit(MathX.NaN);
  Result := (Value - FCash) / Value;
end;

{ The commission for Amount more shares of an order }
function TPortfolioAccount.FeeOf(const Order: TPortfolioOrder;
  Amount: Int64; Price: Double): Double;
var
  Total: Double;
begin
  Result := 0.0;
  case FOptions.Commission.Kind of
    cmPerTrade:
      { Only with the first part that is filled }
      if Order.Commission = 0.0 then
        Result := FOptions.Commission.Cost;
    cmPerDollar:
      Result := Abs(Amount) * Price * FMultipliers[Order.Asset] *
        FOptions.Commission.Cost;
    cmPerShare:
      begin
        { of the whole order so far, less what it has paid }
        { The minimum is for the order as a whole. So work out what the whole
          of it costs until now and subtract what was paid with the parts
          before. }
        Total := Abs(Order.Filled + Amount) * FOptions.Commission.Cost;
        Result := Math.Max(Total, FOptions.Commission.Minimum) -
          Order.Commission;
      end;
  end;
end;

{ Books the shares and the money }
procedure TPortfolioAccount.Settle(Asset, Id: Integer; Amount: Int64;
  Price, Fee: Double);
var
  Before, After: Int64;
  Basis: Double;
  Fill: TFill;
begin
  Before := FPositions[Asset].Amount;
  After := Before + Amount;
  Basis := FPositions[Asset].CostBasis;
  { Nothing is left, so there is no price that it has cost }
  if After = 0 then
    Basis := 0.0
  else
  begin
    { A new position, or one that has turned from long to short or back: only
      this price counts }
    if (Before = 0) or ((Before > 0) <> (After > 0)) then
      Basis := Price
    { More of the same side: the mean of both prices, weighted by the shares.
      When a part is closed, the basis of the rest stays. }
    else if (Before > 0) = (Amount > 0) then
      Basis := (Basis * Before + Price * Amount) / After;
    { The commission is part of the cost, spread over the shares that are
      there now. Below 0 for a short position, which lowers the price that was
      gained. }
    Basis := Basis + Fee / (FMultipliers[Asset] * After);
  end;
  FPositions[Asset].CostBasis := Basis;
  FPositions[Asset].Amount := After;
  { Buying takes cash and selling brings it; the commission always goes }
  FCash := FCash - Amount * Price * FMultipliers[Asset] - Fee;
  Fill.Order := Id;
  Fill.Bar := FBar;
  Fill.Asset := Asset;
  Fill.Amount := Amount;
  Fill.Price := Price;
  Fill.Commission := Fee;
  if FFillCount = Length(FFills) then
    SetLength(FFills, 2 * FFillCount + 64);
  FFills[FFillCount] := Fill;
  Inc(FFillCount);
end;

{ Tries to fill the open orders of an asset. BuyPrice is what a buyer pays
  before slippage, SellPrice what a seller gets; Volume below 0 is
  unlimited. }
procedure TPortfolioAccount.Trade(Asset: Integer; BuyPrice, SellPrice,
  Volume: Double);
var
  Ids: TIntArray;
  I, Side, Left: Integer;
  Taken, Most, Amount: Int64;
  Price, Quote, Fee, Share: Double;

  { Whether the price allows the order to be filled }
  { A stop order waits for its price; then it is triggered for good and goes
    on as a plain or a limit order. Side turns the comparisons around for
    sales: a stop to sell waits for the price to fall. }
  function Reached(var O: TPortfolioOrder): Boolean;
  begin
    if (O.Stop > 0.0) and not O.Triggered then
      O.Triggered := Side * (Quote - O.Stop) >= 0.0;
    Result := ((O.Stop = 0.0) or O.Triggered) and
      ((O.Limit = 0.0) or (Side * (O.Limit - Quote) >= 0.0));
  end;

begin
  { A copy, because the list of open orders is written anew at the end }
  Ids := Copy(FOpen[Asset]);
  { A bar in which nothing was traded can fill no order }
  if (Ids = nil) or (Volume = 0.0) then
    Exit;
  { Taken counts the shares of all orders in this bar, Most is how many there
    may be }
  Taken := 0;
  Most := High(Int64);
  { These kinds of slippage allow only a part of the volume of the bar }
  if (Volume > 0.0) and
    (FOptions.Slippage.Kind in [slBasisPoints, slVolumeShare]) then
    Most := Trunc(FOptions.Slippage.VolumeLimit * Volume);
  for I := 0 to High(Ids) do
  begin
    Side := Math.Sign(FOrders[Ids[I]].Amount);
    { A buyer and a seller can meet different prices }
    if Side > 0 then
      Quote := BuyPrice
    else
      Quote := SellPrice;
    if not Reached(FOrders[Ids[I]]) then
      Continue;
    { As much as is left, both of the bar and of the order; the rest waits for
      the next bar }
    Amount := Math.Min(Most - Taken,
      Abs(FOrders[Ids[I]].Amount - FOrders[Ids[I]].Filled));
    if Amount < 1 then
      Break;                     { the volume is used up }
    Price := Quote;
    { Side makes the price higher for a buyer and lower for a seller }
    case FOptions.Slippage.Kind of
      slSpread:
        { Half of the spread for each side }
        Price := Quote + Side * FOptions.Slippage.Spread / 2.0;
      slBasisPoints:
        { A basis point is a hundredth of a percent }
        Price := Quote + Side * Quote * (FOptions.Slippage.Spread / 10000.0);
      slVolumeShare:
        if Volume > 0.0 then
        begin
          { The more of the volume the orders take, the more they move the
            price: by the square of their share }
          Share := Math.Min((Taken + Amount) / Volume,
            FOptions.Slippage.VolumeLimit);
          Price := Quote + Side * Sqr(Share) * FOptions.Slippage.Impact *
            Quote;
        end;
    end;
    { The slippage has moved the price beyond the limit, so the order stays
      open }
    if (FOrders[Ids[I]].Limit > 0.0) and
      (Side * (Price - FOrders[Ids[I]].Limit) > 0.0) then
      Continue;                  { worse than the limit }
    Fee := FeeOf(FOrders[Ids[I]], Side * Amount, Price);
    Settle(Asset, Ids[I], Side * Amount, Price, Fee);
    Taken := Taken + Amount;
    { Amount is without a sign, what is filled has that of the order }
    FOrders[Ids[I]].Filled := FOrders[Ids[I]].Filled + Side * Amount;
    FOrders[Ids[I]].Commission := FOrders[Ids[I]].Commission + Fee;
    if FOrders[Ids[I]].Filled = FOrders[Ids[I]].Amount then
      FOrders[Ids[I]].Status := osFilled;
  end;
  { Keeps the orders that are still open, in their order }
  Left := 0;
  for I := 0 to High(Ids) do
    if FOrders[Ids[I]].Status = osOpen then
    begin
      Ids[Left] := Ids[I];
      Inc(Left);
    end;
  FOpen[Asset] := Copy(Ids, 0, Left);
end;

procedure TPortfolioAccount.Mark(Asset: Integer; Price: Double);
begin
  FPositions[Asset].LastPrice := Price;
end;

procedure TPortfolioAccount.CloseAt(Asset: Integer; Price: Double);
begin
  { Orders for an asset that is no longer traded would wait for ever }
  CancelAll(Asset);
  if FPositions[Asset].Amount <> 0 then
    { Order -1: this sale was not ordered by anyone. It costs no commission. }
    Settle(Asset, -1, -FPositions[Asset].Amount, Price, 0.0);
end;

{ ---- TPortfolioSimulation ---- }

constructor TPortfolioSimulation.Create(const Market: TMarketData;
  const AOptions: TPortfolioOptions);  { entry point }
var
  I, J: Integer;
begin
  inherited Create(Market.Assets, AOptions, Market.Multipliers);
  FMarket := Market;
  FBarCount := Factors.PanelBars(Market.Close);
  if Length(Market.Close) <> Length(Market.Assets) then
    raise EPortfolioError.CreateFmt('%d series of prices for %d assets',
      [Length(Market.Close), Length(Market.Assets)]);
  { The volume may be missing as a whole, but not in part }
  if (Market.Volume <> nil) and
    ((Length(Market.Volume) <> Length(Market.Close)) or
    (Factors.PanelBars(Market.Volume) <> FBarCount)) then
    raise EPortfolioError.Create('prices and volumes differ in size');
  { The last bar with a price for each asset. After it the asset is gone,
    unlike in a gap. }
  SetLength(FLastPriced, Length(Market.Close));
  for I := 0 to High(Market.Close) do
  begin
    FLastPriced[I] := -1;
    for J := 0 to FBarCount - 1 do
      if not Math.IsNan(Market.Close[I][J]) then
      begin
        if Market.Close[I][J] <= 0.0 then
          raise EPortfolioError.CreateFmt('the price of %s at bar %d is ' +
            'not above 0', [Market.Assets[I], J]);
        FLastPriced[I] := J;
      end;
  end;
  FResult.Assets := FAssets;
  FResult.Multipliers := FMultipliers;
  { Room for all bars from the start; Outcome cuts it to those that have run }
  SetLength(FResult.Value, FBarCount);
  SetLength(FResult.Cash, FBarCount);
  SetLength(FResult.Returns, FBarCount);
  { One series for each asset }
  FResult.Holdings := Factors.NewPanel(Length(FAssets), FBarCount);
  FResult.Shares := Factors.NewPanel(Length(FAssets), FBarCount);
end;

function TPortfolioSimulation.NextBar: Boolean;
var
  I: Integer;
  Price, Volume, Before: Double;
begin
  { False after the last bar, which ends the loop of the caller }
  Result := FBar < FBarCount - 1;
  if not Result then
    Exit;
  { Orders of the caller from the last bar are filled in this one, so no order
    uses a price that it has seen }
  Inc(FBar);
  for I := 0 to High(FAssets) do
  begin
    Price := FMarket.Close[I][FBar];
    if Math.IsNan(Price) then
    begin
      { The first bar after the last price: the asset has been taken off the
        market and is sold at that price. In a mere gap it is kept. }
      if (FLastPriced[I] >= 0) and (FBar = FLastPriced[I] + 1) then
        CloseAt(I, FPositions[I].LastPrice);
      Continue;
    end;
    { Below 0 stands for no limit, when the volume is not known at all }
    Volume := -1.0;
    if FMarket.Volume <> nil then
      Volume := FMarket.Volume[I][FBar];
    { A missing volume in a series that has them: nothing was traded }
    if Math.IsNan(Volume) then
      Volume := 0.0;
    { The open orders first, with the old position, then the new price for its
      value }
    Trade(I, Price, Price, Volume);
    Mark(I, Price);
  end;
  Before := FOptions.InitCash;
  { The first return is measured from the cash at the start }
  if FBar > 0 then
    Before := FResult.Value[FBar - 1];
  FResult.Value[FBar] := Value;
  FResult.Cash[FBar] := FCash;
  if Before = 0.0 then
    FResult.Returns[FBar] := 0.0
  else
    FResult.Returns[FBar] := FResult.Value[FBar] / Before - 1.0;
  { What there is of each asset at the end of the bar }
  for I := 0 to High(FAssets) do
  begin
    FResult.Holdings[I][FBar] := PositionValue(I);
    FResult.Shares[I][FBar] := FPositions[I].Amount;
  end;
end;

function TPortfolioSimulation.Outcome: TPortfolioResult;
var
  I: Integer;
begin
  { Copies, so that the simulation can go on without changing them; only the
    bars until now }
  Result.Assets := Copy(FAssets);
  Result.Multipliers := Copy(FMultipliers);
  Result.Value := Copy(FResult.Value, 0, FBar + 1);
  Result.Cash := Copy(FResult.Cash, 0, FBar + 1);
  Result.Returns := Copy(FResult.Returns, 0, FBar + 1);
  SetLength(Result.Holdings, Length(FAssets));
  SetLength(Result.Shares, Length(FAssets));
  for I := 0 to High(FAssets) do
  begin
    Result.Holdings[I] := Copy(FResult.Holdings[I], 0, FBar + 1);
    Result.Shares[I] := Copy(FResult.Shares[I], 0, FBar + 1);
  end;
  Result.Orders := Orders;
  Result.Fills := Fills;
end;

function SimulateWeights(const Market: TMarketData; const Weights: TPanel;
  const Options: TPortfolioOptions): TPortfolioResult;  { entry point }
var
  Sim: TPortfolioSimulation;
  I: Integer;
begin
  Sim := TPortfolioSimulation.Create(Market, Options);
  try
    if (Length(Weights) <> Length(Market.Close)) or
      (Factors.PanelBars(Weights) <> Sim.BarCount) then
      raise EPortfolioError.Create('prices and weights differ in size');
    { At each bar the weights are turned into orders, which the next bar fills
      }
    while Sim.NextBar do
      for I := 0 to High(Weights) do
        { NaN: keep what there is. An order that is still open is not placed
          again, or it would be counted twice. }
        if not Math.IsNan(Weights[I][Sim.Bar]) and Sim.CanTrade(I) and
          not Sim.HasOpenOrders(I) then
          Sim.OrderTargetPercent(I, Weights[I][Sim.Bar]);
    Result := Sim.Outcome;
  finally
    Sim.Free;
  end;
end;

end.
