program patterns_demo;

{ Design patterns in Pascal: the examples that books on Python patterns
  use, with the tools of this library where one of them does the work. }

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}
{$modeswitch advancedrecords}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyTypes, PyArgs, Resilience, FunctUtils, EventSourcing,
  Observables, FakerX;

{ a heading between the patterns }
procedure Title(const S: string);
begin
  WriteLn;
  WriteLn('== ', S);
end;

{ ---- Factory method and strategy: a table of functions ---- }

{ the two ways to pay have the same parameters, so one can stand for the other
  }
type
  TPayment = function(Amount: Currency): string;

function ByCard(Amount: Currency): string;
begin
  Result := Format('card is charged %.2f', [Amount * 1.02]);
end;

function ByTransfer(Amount: Currency): string;
begin
  Result := Format('transfer of %.2f', [Amount]);
end;

{ the factory: a name becomes a function. The caller does not know the
  functions }
function PaymentFor(const Name: string): TPayment;
begin
  case Name of
    'card': Result := @ByCard;
    'transfer': Result := @ByTransfer;
  else
    raise EArgumentException.CreateFmt('no payment called %s', [Name]);
  end;
end;

procedure FactoryAndStrategy;
const
  PAYMENTS: array[0..1] of string = ('card', 'transfer');
var
  Name: string;
begin
  Title('Factory and strategy');
  for Name in PAYMENTS do
    { the first brackets choose the function, the second ones call it }
    WriteLn(Name, ': ', PaymentFor(Name)(100));
end;

{ ---- Builder ---- }

{ On gives a new record each time, so the calls can be written one after the
  other }
type
  TPizza = record
    Dough: string;
    Toppings: TStringArray;
    function On(const Topping: string): TPizza;
    function Text: string;
  end;

function TPizza.On(const Topping: string): TPizza;
begin
  Result := Self;
  { an array is shared until it is copied }
  Result.Toppings := Copy(Toppings);
  Insert(Topping, Result.Toppings, Length(Result.Toppings));
end;

function TPizza.Text: string;
begin
  Result := Dough + ' dough with ' + string.Join(', ', Toppings);
end;

{ the start of the chain }
function PizzaOf(const Dough: string): TPizza;
begin
  Result := Default(TPizza);
  Result.Dough := Dough;
end;

procedure Builder;
begin
  Title('Builder');
  WriteLn(PizzaOf('thin').On('tomato').On('mozzarella').On('basil').Text);
end;

{ ---- Observer: a weather station ---- }

{ the station only knows this interface, not what stands behind it }
type
  IDisplay = interface
    procedure Update(Temperature, Humidity: Double);
  end;

  TDisplay = class(TInterfacedObject, IDisplay)
  private
    FName: string;
  public
    constructor Create(const AName: string);
    procedure Update(Temperature, Humidity: Double);
  end;

  TWeatherStation = class
  private
    { a reference in the list also keeps the display alive }
    FObservers: array of IDisplay;
  public
    procedure Add(const Observer: IDisplay);
    procedure Remove(const Observer: IDisplay);
    procedure Measure(Temperature, Humidity: Double);
  end;

constructor TDisplay.Create(const AName: string);
begin
  inherited Create;
  FName := AName;
end;

procedure TDisplay.Update(Temperature, Humidity: Double);
begin
  WriteLn(Format('%s: %.1f degrees, %.0f%% humidity', [FName, Temperature,
    Humidity]));
end;

procedure TWeatherStation.Add(const Observer: IDisplay);
begin
  Insert(Observer, FObservers, Length(FObservers));
end;

{ from the end, because Delete moves those behind }
procedure TWeatherStation.Remove(const Observer: IDisplay);
var
  I: Integer;
begin
  for I := High(FObservers) downto 0 do
    if FObservers[I] = Observer then
      Delete(FObservers, I, 1);
end;

procedure TWeatherStation.Measure(Temperature, Humidity: Double);
var
  Observer: IDisplay;
begin
  for Observer in FObservers do
    Observer.Update(Temperature, Humidity);
end;

{ two displays at first, then one }
procedure Observer;
var
  Station: TWeatherStation;
  Hall, Phone: IDisplay;
begin
  Title('Observer');
  Hall := TDisplay.Create('hall');
  Phone := TDisplay.Create('phone');
  Station := TWeatherStation.Create;
  try
    Station.Add(Hall);
    Station.Add(Phone);
    Station.Measure(21.5, 60);
    Station.Remove(Hall);
    Station.Measure(23, 55);
  finally
    Station.Free;
  end;
end;

{ ---- Command with undo ---- }

{ a command knows how to do something and how to take it back }
type
  TCommand = class
    procedure Execute; virtual; abstract;
    procedure Undo; virtual; abstract;
  end;

  TWriteWord = class(TCommand)
  private
    FWord: string;
  public
    constructor Create(const AWord: string);
    procedure Execute; override;
    procedure Undo; override;
  end;

{ what the commands change }
var
  Page: string = '';

constructor TWriteWord.Create(const AWord: string);
begin
  inherited Create;
  FWord := AWord;
end;

procedure TWriteWord.Execute;
begin
  Page := Page + FWord + ' ';
end;

{ takes off the word and the blank behind it }
procedure TWriteWord.Undo;
begin
  SetLength(Page, Length(Page) - Length(FWord) - 1);
end;

procedure Command;
const
  WORDS: array[0..4] of string = ('Pascal', 'was', 'made', 'in', 'Zurich');
var
  Done: array of TCommand;
  Word: string;
  I: Integer;
begin
  Title('Command');
  { the list of what was done }
  Done := nil;
  for Word in WORDS do
  begin
    Insert(TWriteWord.Create(Word), Done, Length(Done));
    Done[High(Done)].Execute;
  end;
  WriteLn('written: ', Page);
  { the last one is taken back }
  Done[High(Done)].Undo;
  WriteLn('undone:  ', Page);
  for I := 0 to High(Done) do
    Done[I].Free;
end;

{ ---- State: a process of an operating system ---- }

{ which change is allowed is written down once, and the machine refuses the
  others }
procedure State;
var
  Process: TStateMachine;
begin
  Title('State');
  Process := TStateMachine.Create(['created', 'waiting', 'running',
    'terminated'], 'created');
  try
    { the name of the event, the states it may start from, the state it leads
      to }
    Process.AddEvent('wait', ['created', 'running'], 'waiting');
    Process.AddEvent('run', ['waiting'], 'running');
    Process.AddEvent('terminate', ['running'], 'terminated');
    Process.Fire('wait');
    Process.Fire('run');
    WriteLn('now ', Process.State);
    Process.Fire('terminate');
    try
      { a process that has ended can not run again }
      Process.Fire('run');
    except
      on E: EInvalidStateTransition do
        WriteLn('refused, it is ', Process.State);
    end;
  finally
    Process.Free;
  end;
end;

{ ---- Event sourcing: an account ---- }

{ the balance is not stored: it follows from the events }
type
  TAccount = class(TAggregate)
  protected
    procedure Apply(const Event: TDomainEvent); override;
  public
    { changed by Apply only }
    Balance: Integer;
    constructor Open(const Owner: string);
    procedure Deposit(Amount: Integer);
  end;

{ the first event creates the account }
constructor TAccount.Open(const Owner: string);
begin
  inherited Create;
  TriggerCreated('Opened', EventSourcing.EventData(['owner', Owner]));
end;

procedure TAccount.Deposit(Amount: Integer);
begin
  TriggerEvent('Deposited', EventSourcing.EventData(['amount', Amount]));
end;

{ called for new events and again when old ones are read }
procedure TAccount.Apply(const Event: TDomainEvent);
begin
  if Event.Name = 'Deposited' then
    Inc(Balance, Event.Int('amount'));
end;

procedure Events;
var
  Bank: TEventApplication;
  Account: TAccount;
  Id: string;
  N: TNotification;
begin
  Title('Event sourcing');
  { so that the application can make an account when it reads events }
  EventSourcing.RegisterAggregate(TAccount);
  Bank := TEventApplication.Create;
  try
    Account := TAccount.Open('Ann');
    Account.Deposit(100);
    Account.Deposit(-30);
    { stores the events, not the account }
    Bank.Save([Account]);
    Id := Account.Id;
    Account.Free;
    { all events of the application in their order }
    for N in Bank.NotificationLog.Select(1, 10) do
      WriteLn(N.Id, ' ', N.Event.Name);
    { made anew from its events }
    Account := Bank.Get(Id) as TAccount;
    WriteLn('balance ', Account.Balance);
    Account.Free;
    { the account as it was after two events }
    Account := Bank.Get(Id, 2) as TAccount;
    WriteLn('and before the last event ', Account.Balance);
    Account.Free;
  finally
    Bank.Free;
  end;
end;

{ ---- Reactive streams: which first names come often? ---- }

{ the first word of a name }
function FirstNameOf(const V: TRxValue): TRxValue;
begin
  Result := PyArgs.PyAsStr(V).Split([' '])[0];
end;

{ a group becomes a pair: the name and how often it came }
function CountOf(const Key: TRxValue; const Group: IRxObservable):
  IRxObservable;
begin
  Result := Observables.RxCombineLatest([
    Observables.RxBehaviorSubject(Key), Group.Count]).Take(1);
{ a pair, as the value and the final number both are there }
end;

{ more than three times }
function Often(const V: TRxValue): Boolean;
begin
  Result := PyArgs.PyAsInt(V.Items[1]) > 3;
end;

{ 200 made-up names go through the stream }
procedure Streams;
var
  Fake: TFaker;
  Names: TStringArray;
  I: Integer;

  { called for each pair that arrives at the end }
  procedure Show(const V: TRxValue);
  begin
    WriteLn(PyArgs.PyRepr(V));
  end;

begin
  Title('Reactive streams');
  { the number is the seed: the same names on each run }
  Fake := TFaker.Create(12);
  try
    Names := nil;
    SetLength(Names, 200);
    for I := 0 to High(Names) do
      Names[I] := Fake.Name;
  finally
    Fake.Free;
  end;
  { groups by first name, counts, keeps the frequent ones }
  Observables.RxFromStrings(Names).GroupBy(@FirstNameOf, @CountOf)
    .Filter(@Often).Run(@Show);
end;

{ ---- Retry and circuit breaker ---- }

{ takes the place of the real pause, so that the demo does not have to wait }
procedure NoWait(Seconds: Double);
begin
  WriteLn('  waits ', Seconds:0:0, ' s');
end;

{ two ways to live with a service that fails }
procedure Distributed;
var
  Retry: TRetry;
  Breaker: TCircuitBreaker;
  Calls, I: Integer;

  { fails twice and then works }
  procedure Unreliable;
  begin
    Inc(Calls);
    if Calls < 3 then
      raise EInOutError.CreateFmt('call %d has failed', [Calls]);
    WriteLn('call ', Calls, ' has succeeded');
  end;

  procedure Broken;
  begin
    raise EInOutError.Create('the service is down');
  end;

begin
  Title('Retry and circuit breaker');
  { five attempts, a pause of 1 second, twice as long each time }
  Retry := TRetry.Create(5, 1, 2);
  { two failures open the circuit for 60 seconds }
  Breaker := TCircuitBreaker.Create(2, 60);
  try
    Retry.Sleep := @NoWait;
    Calls := 0;
    Retry.Call(@Unreliable);
    { from the third call on the service is not even asked }
    for I := 1 to 4 do
      try
        Breaker.Call(@Broken);
      except
        on E: Exception do
          WriteLn(E.Message);
      end;
  finally
    Retry.Free;
    Breaker.Free;
  end;
end;

begin
  FactoryAndStrategy;
  Builder;
  Observer;
  Command;
  State;
  Events;
  Streams;
  Distributed;
end.
