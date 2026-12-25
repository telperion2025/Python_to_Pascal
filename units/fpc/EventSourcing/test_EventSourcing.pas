program test_EventSourcing;

{ Console test runner for EventSourcing. The texts of events and snapshots
  are those that eventsourcing 9.5.10 stores for the same steps at the same
  times. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyTypes, Json, Sqlite3, TestKit, EventSourcing;

type
  TInventoryItem = class(TAggregate)
  protected
    procedure Apply(const Event: TDomainEvent); override;
    function SaveState: TJsonValue; override;
    procedure RestoreState(const State: TJsonValue); override;
  public
    Name: string;
    Quantity: Integer;
    constructor Create(const AName: string; AQuantity: Integer);
      reintroduce;
    procedure IncreaseQuantity(Amount: Integer);
    procedure DecreaseQuantity(Amount: Integer);
    class function Topic: string; override;
  end;

constructor TInventoryItem.Create(const AName: string; AQuantity: Integer);
begin
  inherited Create;
  TriggerCreated('ItemCreated', EventSourcing.EventData(['name', AName,
    'quantity', AQuantity]));
end;

class function TInventoryItem.Topic: string;
begin
  Result := '__main__:InventoryItem';
end;

procedure TInventoryItem.IncreaseQuantity(Amount: Integer);
begin
  TriggerEvent('QuantityIncreased', EventSourcing.EventData(['amount',
    Amount]));
end;

procedure TInventoryItem.DecreaseQuantity(Amount: Integer);
begin
  if Amount > Quantity then
    raise EArgumentException.Create('there are not so many');
  TriggerEvent('QuantityDecreased', EventSourcing.EventData(['amount',
    Amount]));
end;

procedure TInventoryItem.Apply(const Event: TDomainEvent);
begin
  case Event.Name of
    'ItemCreated':
      begin
        Name := Event.Str('name');
        Quantity := Event.Int('quantity');
      end;
    'QuantityIncreased': Inc(Quantity, Event.Int('amount'));
    'QuantityDecreased': Dec(Quantity, Event.Int('amount'));
  end;
end;

function TInventoryItem.SaveState: TJsonValue;
begin
  Result := EventSourcing.EventData(['name', Name, 'quantity', Quantity]);
end;

procedure TInventoryItem.RestoreState(const State: TJsonValue);
begin
  Name := Json.JsonGet(State, 'name').StringValue;
  Quantity := Json.JsonGet(State, 'quantity').IntValue;
end;

var
  Ticks: Integer = 0;

function TestClock: string;
begin
  Inc(Ticks);
  Result := Format('2024-03-18T08:05:10.%.6d+00:00', [Ticks]);
end;

const
  T1 = '{"timestamp":{"_type_":"datetime_iso","_data_":' +
    '"2024-03-18T08:05:10.00000';
  T2 = '+00:00"},';

procedure Change(App: TEventApplication; const Id: string; By: Integer);
var
  Item: TInventoryItem;
begin
  Item := App.Get(Id) as TInventoryItem;
  try
    if By >= 0 then
      Item.IncreaseQuantity(By)
    else
      Item.DecreaseQuantity(-By);
    App.Save([Item]);
  finally
    Item.Free;
  end;
end;

procedure TestApplication(App: TEventApplication; const What: string);
var
  Item, Same, Old, Other: TInventoryItem;
  Id, Msg: string;
  Log: TNotificationArray;
  Sec: TNotificationSection;
  Snap: TNotification;
  Ids: TInt64Array;
  Total: Integer;

  procedure AddUp(const Event: TDomainEvent; const N: TNotification);
  begin
    if N.Id = 4 then
      raise EAbort.Create('stop');
    if Event.Name = 'QuantityIncreased' then
      Inc(Total, Event.Int('amount'))
    else if Event.Name = 'QuantityDecreased' then
      Dec(Total, Event.Int('amount'))
    else
      Inc(Total, Event.Int('quantity'));
  end;

  procedure AddAll(const Event: TDomainEvent; const N: TNotification);
  begin
    TestKit.CheckStr(Event.OriginatorId, N.OriginatorId, What + ' id');
    Inc(Total);
  end;

var
  Follower: TFollower;
begin
  Ticks := 0;
  Item := TInventoryItem.Create('Laptop', 10);
  Id := Item.Id;
  TestKit.CheckInt(1, Length(Item.PendingEvents), What + ' pending');
  Ids := App.Save([Item]);
  TestKit.CheckInt(1, Length(Ids), What + ' one id');
  TestKit.CheckInt(0, Length(Item.PendingEvents), What + ' none pending');
  TestKit.CheckInt(0, Length(App.Save([Item])), What + ' nothing to save');
  Item.Free;
  Change(App, Id, 5);
  Change(App, Id, -3);

  Log := App.NotificationLog.Select(1, 5);
  TestKit.CheckInt(3, Length(Log), What + ' notifications');
  TestKit.CheckStr(T1 + '1' + T2 +
    '"originator_topic":"__main__:InventoryItem","name":"Laptop",' +
    '"quantity":10}', Log[0].State, What + ' state 1');
  TestKit.CheckStr(T1 + '2' + T2 + '"amount":5}', Log[1].State,
    What + ' state 2');
  TestKit.CheckStr(T1 + '3' + T2 + '"amount":3}', Log[2].State,
    What + ' state 3');
  TestKit.CheckStr('__main__:InventoryItem.QuantityDecreased', Log[2].Topic,
    What + ' topic');
  TestKit.CheckInt(3, Log[2].Id, What + ' notification id');
  TestKit.CheckInt(3, Log[2].OriginatorVersion, What + ' version');
  TestKit.CheckStr(Id, Log[2].OriginatorId, What + ' originator');

  Item := App.Get(Id) as TInventoryItem;
  Same := App.Get(Id) as TInventoryItem;
  Old := App.Get(Id, 2) as TInventoryItem;
  Other := TInventoryItem.Create('Maus "ä"', 1);
  try
    TestKit.CheckInt(12, Item.Quantity, What + ' quantity');
    TestKit.CheckStr('Laptop', Item.Name, What + ' name');
    TestKit.CheckInt(3, Item.Version, What + ' item version');
    TestKit.CheckInt(15, Old.Quantity, What + ' quantity in version 2');
    TestKit.CheckStr('2024-03-18T08:05:10.000001+00:00', Item.CreatedOn,
      What + ' created on');
    TestKit.CheckStr('2024-03-18T08:05:10.000003+00:00', Item.ModifiedOn,
      What + ' modified on');
    { two change the same aggregate: the second loses, and what it wanted
      to store with it is not stored either }
    Item.IncreaseQuantity(1);
    Same.IncreaseQuantity(2);
    App.Save([Item]);
    Msg := '';
    try
      App.Save([Other, Same]);
    except
      on E: EEventIntegrityError do Msg := E.ClassName;
    end;
    TestKit.CheckStr('EEventIntegrityError', Msg, What + ' conflict');
    TestKit.CheckInt(4, App.Recorder.MaxNotificationId, What +
      ' nothing of a failed save is kept');
    TestKit.Check(not App.Exists(Other.Id), What + ' Exists, no');
    TestKit.Check(App.Exists(Id), What + ' Exists, yes');
  finally
    Item.Free;
    Same.Free;
    Old.Free;
    Other.Free;
  end;
  Msg := '';
  try
    App.Get('ddd93b79-b7f4-42ab-ab63-6fa75ba3e46f');
  except
    on E: EAggregateNotFoundError do Msg := E.Message;
  end;
  TestKit.CheckStr('Aggregate UUID(''ddd93b79-b7f4-42ab-ab63-6fa75ba3e46f'')' +
    ' version None not found.', Msg, What + ' unknown id');
  Msg := '';
  try
    App.NotificationLog.Select(1, 11);
  except
    on E: EArgumentException do Msg := E.Message;
  end;
  TestKit.CheckStr('Requested limit 11 greater than section size 10', Msg,
    What + ' limit');

  Sec := App.NotificationLog.Section('1,2');
  TestKit.CheckStr('1,2', Sec.Id, What + ' section');
  TestKit.CheckStr('3,4', Sec.NextId, What + ' next section');
  Sec := App.NotificationLog.Section('3,12');
  TestKit.CheckStr('3,4', Sec.Id, What + ' last section');
  TestKit.CheckStr('', Sec.NextId, What + ' no next section');
  Sec := App.NotificationLog.Section('5,14');
  TestKit.CheckStr('', Sec.Id, What + ' empty section');

  { a follower stops at the event that failed }
  Follower := TFollower.Create(App);
  try
    Total := 0;
    Msg := '';
    try
      Follower.Pull(@AddUp);
    except
      on E: EAbort do Msg := E.Message;
    end;
    TestKit.CheckStr('stop', Msg, What + ' policy failed');
    TestKit.CheckInt(12, Total, What + ' total of the view');
    TestKit.CheckInt(3, Follower.Position, What + ' position');
    Total := 0;
    TestKit.CheckInt(1, Follower.Pull(@AddAll), What + ' the rest');
    TestKit.CheckInt(0, Follower.Pull(@AddAll), What + ' nothing new');
    { more events than a section has }
    App.SnapshotEvery(TInventoryItem, 5);
    for Total := 1 to 25 do
      Change(App, Id, 1);
    Total := 0;
    TestKit.CheckInt(25, Follower.Pull(@AddAll), What + ' many events');
    TestKit.CheckInt(25, Total, What + ' and each was handled');
  finally
    Follower.Free;
  end;
  { snapshots after 5, 10, ... events }
  TestKit.Check(App.Recorder.SelectSnapshot(Id, 14, Snap), What +
    ' snapshot');
  TestKit.CheckInt(10, Snap.OriginatorVersion, What + ' of version 10');
  TestKit.CheckStr('"topic":"__main__:InventoryItem","state":{' +
    '"_created_on":{"_type_":"datetime_iso","_data_":' +
    '"2024-03-18T08:05:10.000001+00:00"},"_modified_on":{"_type_":' +
    '"datetime_iso","_data_":"', Copy(Snap.State, Pos('"topic"',
    Snap.State), 176), What + ' snapshot text');
  TestKit.CheckStr('"name":"Laptop","quantity":19}}', Copy(Snap.State,
    Pos('"name"', Snap.State), MaxInt), What + ' snapshot state');
  Item := App.Get(Id) as TInventoryItem;
  Old := App.Get(Id, 12) as TInventoryItem;
  TestKit.CheckInt(38, Item.Quantity, What + ' with a snapshot');
  TestKit.CheckInt(29, Item.Version, What + ' version with a snapshot');
  TestKit.CheckStr('Laptop', Item.Name, What + ' name with a snapshot');
  TestKit.CheckStr('2024-03-18T08:05:10.000001+00:00', Item.CreatedOn,
    What + ' created on, from a snapshot');
  TestKit.CheckInt(21, Old.Quantity, What + ' an old version');
  Item.Free;
  Old.Free;
end;

procedure TestFile;
var
  FileName, Id: string;
  App: TEventApplication;
  Item: TInventoryItem;
  Conn: TSqliteConnection;
  Row: TSqlValue;
begin
  FileName := GetTempFileName('', 'events');
  App := TEventApplication.Create(FileName);
  try
    TestApplication(App, 'file');
    Id := App.NotificationLog.Select(1, 1)[0].OriginatorId;
  finally
    App.Free;
  end;
  { still there for the next program }
  App := TEventApplication.Create(FileName);
  try
    Item := App.Get(Id) as TInventoryItem;
    TestKit.CheckInt(38, Item.Quantity, 'from the file again');
    Item.Free;
  finally
    App.Free;
  end;
  { the table as the Python package has it }
  Conn := Sqlite3.SqliteConnect(FileName);
  try
    TestKit.Check(Conn.Execute('select * from stored_events ' +
      'order by rowid').FetchOne(Row), 'a row');
    TestKit.CheckStr(StringReplace(Id, '-', '', [rfReplaceAll]),
      Row.Items[0].S, 'the id is stored without strokes');
    TestKit.Check(Row.Items[3].Kind = sqBytes, 'the state is a blob');
  finally
    Conn.Close;
    Conn.Free;
  end;
  DeleteFile(FileName);
end;

procedure TestErrors;
var
  Item: TInventoryItem;
  Msg: string;
begin
  Item := TInventoryItem.Create('Pen', 2);
  try
    Msg := '';
    try
      Item.DecreaseQuantity(3);
    except
      on E: EArgumentException do Msg := E.Message;
    end;
    TestKit.CheckStr('there are not so many', Msg, 'a rule');
    TestKit.CheckInt(1, Item.Version, 'no event after a broken rule');
    TestKit.CheckStr('Pen', Item.PendingEvents[0].Str('name'), 'Str');
    Msg := '';
    try
      Item.PendingEvents[0].Int('name');
    except
      on E: EEventSourcingError do Msg := E.Message;
    end;
    TestKit.CheckStr('value ''name'' of event ItemCreated is no whole number',
      Msg, 'Int of a text');
  finally
    Item.Free;
  end;
  Msg := '';
  try
    EventSourcing.ResolveTopic('no:Such');
  except
    on E: ETopicError do Msg := E.ClassName;
  end;
  TestKit.CheckStr('ETopicError', Msg, 'an unknown topic');
end;

var
  App: TEventApplication;
begin
  TestKit.CheckInt(32, Length(EventSourcing.UtcTimestamp), 'length of a time');
  TestKit.CheckInt(36, Length(EventSourcing.NewAggregateId), 'length of an id');
  EventSourcing.EventClock := @TestClock;
  EventSourcing.RegisterAggregate(TInventoryItem);
  App := TEventApplication.Create;
  try
    TestApplication(App, 'memory');
  finally
    App.Free;
  end;
  TestFile;
  TestErrors;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
