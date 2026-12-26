unit EventSourcing;

{ EventSourcing - keeps the events of objects and not their state, after
  the Python package eventsourcing 9.5 (BSD licence; original
  implementation, no code taken).

  An aggregate is an object whose every change is an event. A method that
  changes something calls TriggerEvent; Apply, the one place that alters
  fields, is called then, and again for every event when the object is
  read back. An application saves the new events of aggregates, all of one
  Save or none, and hands them out again in the order in which they were
  stored.

    type
      TInventoryItem = class(TAggregate)
        Name: string;
        Quantity: Integer;
        constructor Create(const AName: string; AQuantity: Integer);
        procedure Increase(Amount: Integer);
        procedure Apply(const Event: TDomainEvent); override;
      end;

    constructor TInventoryItem.Create(const AName: string; ...);
    begin
      inherited Create;
      TriggerCreated('ItemCreated',
        EventSourcing.EventData(['name', AName, 'quantity', AQuantity]));
    end;

  The state of events, the tables in an SQLite file and the topics are
  those of the Python package, so that either side can read what the other
  has stored when Topic gives the name that the Python class has.

  Differences: a class says what an event does in Apply, because there are
  no decorators; it has to be registered with RegisterAggregate before it
  can be read back; values of events are JSON values, with no transcoders
  for other types; an application has no cache of aggregates. Not ported:
  PostgreSQL recorder, compression and encryption, systems and runners
  (TFollower has the reading side of them). }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$modeswitch nestedprocvars}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, Json, Sqlite3, Threading;

const
  { LocalNotificationLog.DEFAULT_SECTION_SIZE }
  DEFAULT_SECTION_SIZE = 10;

type
  EEventSourcingError = class(Exception);
  EAggregateNotFoundError = class(EEventSourcingError);
  { an event that does not follow the ones the aggregate has }
  EOriginatorVersionError = class(EEventSourcingError);
  { the topic of a stored aggregate that was not registered }
  ETopicError = class(EEventSourcingError);
  EPersistenceError = class(Exception);
  { Somebody else has stored an event with that version meanwhile. Read
    the aggregate again and repeat the change. }
  EEventIntegrityError = class(EPersistenceError);

  TDomainEvent = record
    { such as 'QuantityIncreased' }
    Name: string;
    OriginatorId: string;
    OriginatorVersion: Integer;
    { UTC, as in 2026-12-25T17:03:59.123456+00:00 }
    Timestamp: string;
    { the values of the event, a JSON object }
    Data: TJsonValue;
    function Has(const Key: string): Boolean;
    function Int(const Key: string): Int64;
    function Float(const Key: string): Double;
    function Str(const Key: string): string;
    function Bool(const Key: string): Boolean;
    function Value(const Key: string): TJsonValue;
  end;
  TDomainEventArray = array of TDomainEvent;

  { an event as it is stored; Id counts them within the application, from
    1 }
  TNotification = record
    Id: Int64;
    OriginatorId: string;
    OriginatorVersion: Integer;
    Topic: string;
    State: string;
    { the event in it }
    function Event: TDomainEvent;
  end;
  TNotificationArray = array of TNotification;

  { a part of the log, for a reader far away }
  TNotificationSection = record
    { '' if there are no items }
    Id: string;
    Items: TNotificationArray;
    { '' if this was the last one }
    NextId: string;
  end;

  TAggregate = class
  private
    FId: string;
    FVersion: Integer;
    FCreatedOn, FModifiedOn: string;
    FPending: TDomainEventArray;
    procedure Mutate(const Event: TDomainEvent);
  protected
    { Alters the fields as this event asks. }
    procedure Apply(const Event: TDomainEvent); virtual; abstract;
    { The first event. Without an id a random one is made. }
    procedure TriggerCreated(const Name: string; const Data: TJsonValue;
      const AId: string = '');
    procedure TriggerEvent(const Name: string; const Data: TJsonValue);
    { The fields for a snapshot, and back. }
    function SaveState: TJsonValue; virtual;
    procedure RestoreState(const State: TJsonValue); virtual;
  public
    constructor Create; virtual;
    { What stands for the class in the store, 'module:Class' in Python;
      here the unit and the class without its T. }
    class function Topic: string; virtual;
    { The events that were not saved yet. }
    function PendingEvents: TDomainEventArray;
    function CollectEvents: TDomainEventArray;
    property Id: string read FId;
    property Version: Integer read FVersion;
    property CreatedOn: string read FCreatedOn;
    property ModifiedOn: string read FModifiedOn;
  end;
  TAggregateClass = class of TAggregate;

  { where events are kept; every method may be called from any thread }
  TEventRecorder = class
  protected
    FLock: TThrLock;
  public
    constructor Create;
    destructor Destroy; override;
    { All or nothing; the ids of the new notifications. }
    function InsertEvents(const Events: TNotificationArray): TInt64Array;
      virtual; abstract;
    procedure InsertSnapshot(const Snapshot: TNotification);
      virtual; abstract;
    { The events of one aggregate after Gt, up to Lte (-1 for all). }
    function SelectEvents(const OriginatorId: string; Gt: Integer = 0;
      Lte: Integer = -1): TNotificationArray; virtual; abstract;
    { The latest snapshot up to Lte; False if there is none. }
    function SelectSnapshot(const OriginatorId: string; Lte: Integer;
      out Snapshot: TNotification): Boolean; virtual; abstract;
    { At most Limit events from Start on, up to Stop (-1 for all). }
    function SelectNotifications(Start: Int64; Limit: Integer;
      Stop: Int64 = -1): TNotificationArray; virtual; abstract;
    function MaxNotificationId: Int64; virtual; abstract;
  end;

  { in memory }
  TMemoryRecorder = class(TEventRecorder)
  private
    FEvents, FSnapshots: TNotificationArray;
    FCount: Integer;
  public
    function InsertEvents(const Events: TNotificationArray): TInt64Array;
      override;
    procedure InsertSnapshot(const Snapshot: TNotification); override;
    function SelectEvents(const OriginatorId: string; Gt: Integer = 0;
      Lte: Integer = -1): TNotificationArray; override;
    function SelectSnapshot(const OriginatorId: string; Lte: Integer;
      out Snapshot: TNotification): Boolean; override;
    function SelectNotifications(Start: Int64; Limit: Integer;
      Stop: Int64 = -1): TNotificationArray; override;
    function MaxNotificationId: Int64; override;
  end;

  { in an SQLite file, with the tables of the Python package }
  TSqliteRecorder = class(TEventRecorder)
  private
    FConn: TSqliteConnection;
    function Rows(const Sql: string; const Params: array of TSqlValue):
      TNotificationArray;
  public
    constructor Create(const FileName: string);
    destructor Destroy; override;
    function InsertEvents(const Events: TNotificationArray): TInt64Array;
      override;
    procedure InsertSnapshot(const Snapshot: TNotification); override;
    function SelectEvents(const OriginatorId: string; Gt: Integer = 0;
      Lte: Integer = -1): TNotificationArray; override;
    function SelectSnapshot(const OriginatorId: string; Lte: Integer;
      out Snapshot: TNotification): Boolean; override;
    function SelectNotifications(Start: Int64; Limit: Integer;
      Stop: Int64 = -1): TNotificationArray; override;
    function MaxNotificationId: Int64; override;
  end;

  TNotificationLog = class
  private
    FRecorder: TEventRecorder;
    FSectionSize: Integer;
  public
    constructor Create(ARecorder: TEventRecorder;
      ASectionSize: Integer = DEFAULT_SECTION_SIZE);
    { Limit may not be more than the section size. }
    function Select(Start: Int64; Limit: Integer; Stop: Int64 = -1):
      TNotificationArray;
    { The section with an id such as '1,10'. }
    function Section(const Id: string): TNotificationSection;
    property SectionSize: Integer read FSectionSize;
  end;

  TEventApplication = class
  private
    FRecorder: TEventRecorder;
    FLog: TNotificationLog;
    FSnapshotClasses: array of TAggregateClass;
    FSnapshotEvery: array of Integer;
  public
    { FileName '' keeps the events in memory. }
    constructor Create(const FileName: string = '');
    { The application frees the recorder. }
    constructor Create(ARecorder: TEventRecorder);
    destructor Destroy; override;
    { Stores the new events, all of them or none. }
    function Save(const Aggregates: array of TAggregate): TInt64Array;
    { Builds the aggregate from its events, as it is now or as it was
      with that version. The caller frees it. }
    function Get(const Id: string; Version: Integer = 0): TAggregate;
    function Exists(const Id: string): Boolean;
    { Stores the state, so that Get need not start with the first event. }
    procedure TakeSnapshot(const Id: string; Version: Integer = 0);
    { Save takes a snapshot of these aggregates after so many events. }
    procedure SnapshotEvery(AClass: TAggregateClass; Interval: Integer);
    property Recorder: TEventRecorder read FRecorder;
    property NotificationLog: TNotificationLog read FLog;
  end;

  TEventPolicy = procedure(const Event: TDomainEvent;
    const Notification: TNotification) is nested;

  { Reads the events of an application one after the other, for a view of
    the data or for another application. Position is the last one that was
    handled: store it with what was made from the event, and start there
    the next time. }
  TFollower = class
  private
    FLog: TNotificationLog;
  public
    Position: Int64;
    constructor Create(App: TEventApplication; APosition: Int64 = 0);
    { Hands every new event to Policy; how many there were. An exception
      in Policy leaves Position before that event. }
    function Pull(Policy: TEventPolicy): Integer;
  end;

{ The JSON object of names and values in turn: strings, whole and real
  numbers and booleans. }
function EventData(const Pairs: array of const): TJsonValue;
{ An event without values. }
function EventData: TJsonValue;
{ Lets Get build aggregates of this class. }
procedure RegisterAggregate(AClass: TAggregateClass);
{ The class with this topic; ETopicError if there is none. }
function ResolveTopic(const Topic: string): TAggregateClass;
{ A random UUID in small letters. }
function NewAggregateId: string;
{ The time now, as events have it. }
function UtcTimestamp: string;

type
  TTimestampFunction = function: string;

var
  { Where events get their time from; a test can put its own here. }
  EventClock: TTimestampFunction = @UtcTimestamp;

implementation

uses
  DateTimeX, TimeX;

const
  { the names under which the Python package stores them, so that both can
    read one file }
  SNAPSHOT_TOPIC = 'eventsourcing.domain:Snapshot';
  EVENT_COLUMNS = 'originator_id, originator_version, topic, state ';

var
  { the classes that Get may create, found by their topics }
  Registry: array of TAggregateClass;

{ ---- small things ---- }

function EventData: TJsonValue;
begin
  Result := Json.JsonObject(nil, []);
end;

function EventData(const Pairs: array of const): TJsonValue;
var
  Keys: PyTypes.TStringArray;
  Values: array of TJsonValue;
  I, N: Integer;

  function TextOf(const R: TVarRec): string;
  begin
    { the text of a constant can come in any of these types, depending on how
      it is written }
    case R.VType of
      vtAnsiString: Result := AnsiString(R.VAnsiString);
      vtString: Result := R.VString^;
      vtChar: Result := R.VChar;
      vtPChar: Result := R.VPChar;
      vtUnicodeString: Result := UTF8Encode(UnicodeString(R.VUnicodeString));
      vtWideChar: Result := UTF8Encode(UnicodeString(R.VWideChar));
    else
      raise EEventSourcingError.Create('the names in EventData are texts');
    end;
  end;

begin
  if Odd(Length(Pairs)) then
    raise EEventSourcingError.Create('EventData needs a value for each name');
  N := Length(Pairs) div 2;
  Keys := nil;
  Values := nil;
  SetLength(Keys, N);
  SetLength(Values, N);
  for I := 0 to N - 1 do
  begin
    { names stand at the even places, values at the odd ones }
    Keys[I] := TextOf(Pairs[2 * I]);
    case Pairs[2 * I + 1].VType of
      vtInteger: Values[I] := Json.JsonInt(Pairs[2 * I + 1].VInteger);
      vtInt64: Values[I] := Json.JsonInt(Pairs[2 * I + 1].VInt64^);
      vtBoolean: Values[I] := Json.JsonBool(Pairs[2 * I + 1].VBoolean);
      { every real number arrives as Extended in an array of const }
      vtExtended: Values[I] := Json.JsonNumber(Pairs[2 * I + 1].VExtended^);
    else
      Values[I] := Json.JsonString(TextOf(Pairs[2 * I + 1]));
    end;
  end;
  Result := Json.JsonObject(Keys, Values);
end;

function UtcTimestamp: string;
var
  Micros: Int64;
  TD: TTimedelta;
begin
  { microseconds are what Python's datetime has }
  Micros := TimeX.PyTimeNs div 1000;
  { the days since 1970, and what is left of the last one }
  TD.Days := Micros div 86400000000;
  Micros := Micros mod 86400000000;
  TD.Seconds := Micros div 1000000;
  TD.Microseconds := Micros mod 1000000;
  Result := DateTimeX.DateTimeIsoFormat(DateTimeX.DateTimeAddTimedelta(
    DateTimeX.DateTimeWithOffset(1970, 1, 1, 0, 0, 0, 0, 0), TD));
end;

function NewAggregateId: string;
var
  G: TGuid;
begin
  if CreateGUID(G) <> 0 then
    raise EEventSourcingError.Create('no random numbers for an id');
  { without the braces of Windows }
  Result := LowerCase(Copy(GUIDToString(G), 2, 36));
end;

procedure RegisterAggregate(AClass: TAggregateClass);
var
  I: Integer;
begin
  { the same class again, or a new one for its topic, takes the place of the
    old one }
  for I := 0 to High(Registry) do
    if Registry[I].Topic = AClass.Topic then
    begin
      Registry[I] := AClass;
      Exit;
    end;
  Insert(AClass, Registry, Length(Registry));
end;

function ResolveTopic(const Topic: string): TAggregateClass;
var
  I: Integer;
begin
  for I := 0 to High(Registry) do
    if Registry[I].Topic = Topic then
      Exit(Registry[I]);
  { the store names a class that this program does not know; guessing would
    lose data }
  raise ETopicError.CreateFmt('Failed to resolve topic ''%s'': no class ' +
    'was registered for it', [Topic]);
end;

{ a time in the way that the transcoder of the package writes it }
function DatedJson(const Timestamp: string): TJsonValue;
var
  Keys: PyTypes.TStringArray;
begin
  Keys := nil;
  SetLength(Keys, 2);
  Keys[0] := '_type_';
  Keys[1] := '_data_';
  Result := Json.JsonObject(Keys, [Json.JsonString('datetime_iso'),
    Json.JsonString(Timestamp)]);
end;

function DateOfJson(const V: TJsonValue): string;
begin
  { only the one form that the unit writes itself }
  if (V.Kind <> jkObject) or (Json.JsonGet(V, '_type_').StringValue <>
    'datetime_iso') then
    raise EEventSourcingError.Create('a stored time has another form');
  Result := Json.JsonGet(V, '_data_').StringValue;
end;

function StateText(const V: TJsonValue): string;
begin
  { compact and in UTF-8, the same bytes as the package writes }
  Result := Json.JsonDump(V, -1, True, False);
end;

function WithField(const V: TJsonValue; const Key: string;
  const Value: TJsonValue; AtStart: Boolean): TJsonValue;
var
  At: Integer;
begin
  Result := V;
  { a copy of its own, not that of the caller }
  { to set the length makes an array unique, so Insert does not touch that of
    V }
  SetLength(Result.Keys, Length(Result.Keys));
  SetLength(Result.Values, Length(Result.Values));
  At := Length(Result.Keys);
  if AtStart then
    { Python has these fields first; the order does not matter to a reader }
    At := 0;
  Insert(Key, Result.Keys, At);
  Insert(Value, Result.Values, At);
end;

{ ---- TDomainEvent, TNotification ---- }

function TDomainEvent.Has(const Key: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(Data.Keys) do
    if Data.Keys[I] = Key then
      Exit(True);
end;

function TDomainEvent.Value(const Key: string): TJsonValue;
begin
  if not Has(Key) then
    raise EEventSourcingError.CreateFmt('event %s has no value ''%s''',
      [Name, Key]);
  Result := Json.JsonGet(Data, Key);
end;

function TDomainEvent.Int(const Key: string): Int64;
var
  { an event from an older version of the program can lack a value, so this is
    an error with a name }
  V: TJsonValue;
begin
  V := Value(Key);
  if (V.Kind <> jkNumber) or not V.IsInt then
    raise EEventSourcingError.CreateFmt(
      'value ''%s'' of event %s is no whole number', [Key, Name]);
  Result := V.IntValue;
end;

function TDomainEvent.Float(const Key: string): Double;
var
  V: TJsonValue;
begin
  V := Value(Key);
  if V.Kind <> jkNumber then
    raise EEventSourcingError.CreateFmt(
      'value ''%s'' of event %s is no number', [Key, Name]);
  { a whole number is stored without a point, even if the program wrote a real
    one }
  if V.IsInt then
    Result := V.IntValue
  else
    Result := V.NumberValue;
end;

function TDomainEvent.Str(const Key: string): string;
var
  V: TJsonValue;
begin
  V := Value(Key);
  if V.Kind <> jkString then
    raise EEventSourcingError.CreateFmt(
      'value ''%s'' of event %s is no text', [Key, Name]);
  Result := V.StringValue;
end;

function TDomainEvent.Bool(const Key: string): Boolean;
var
  V: TJsonValue;
begin
  V := Value(Key);
  if V.Kind <> jkBool then
    raise EEventSourcingError.CreateFmt(
      'value ''%s'' of event %s is neither true nor false', [Key, Name]);
  Result := V.BoolValue;
end;

function TNotification.Event: TDomainEvent;
var
  All: TJsonValue;
  I, P: Integer;
begin
  { the opposite of StoredEvent: the time is taken out and the rest are the
    values }
  All := Json.JsonParse(State);
  P := LastDelimiter('.', Topic);
  { the topic ends in the class and the name of the event: unit:Class.Event }
  Result.Name := Copy(Topic, P + 1, MaxInt);
  Result.OriginatorId := OriginatorId;
  Result.OriginatorVersion := OriginatorVersion;
  Result.Timestamp := '';
  Result.Data := EventData;
  for I := 0 to High(All.Keys) do
    if All.Keys[I] = 'timestamp' then
      Result.Timestamp := DateOfJson(All.Values[I])
    else
      Result.Data := WithField(Result.Data, All.Keys[I], All.Values[I],
        False);
end;

{ ---- TAggregate ---- }

constructor TAggregate.Create;
begin
  inherited Create;
end;

class function TAggregate.Topic: string;
begin
  Result := ClassName;
  { a T alone would leave no name }
  if (Length(Result) > 1) and (Result[1] = 'T') then
    Delete(Result, 1, 1);
  Result := UnitName + ':' + Result;
end;

function TAggregate.SaveState: TJsonValue;
begin
  { only so that the function has a result }
  Result := EventData;
  raise EEventSourcingError.CreateFmt('%s has no SaveState for snapshots',
    [ClassName]);
end;

procedure TAggregate.RestoreState(const State: TJsonValue);
begin
  raise EEventSourcingError.CreateFmt('%s has no RestoreState for ' +
    'snapshots (%d values)', [ClassName, Length(State.Keys)]);
end;

procedure TAggregate.Mutate(const Event: TDomainEvent);
begin
  { the versions rise by one without a gap, so a lost or doubled event is
    noticed }
  if Event.OriginatorVersion <> FVersion + 1 then
    raise EOriginatorVersionError.CreateFmt(
      'event %d of aggregate %s cannot follow version %d',
      [Event.OriginatorVersion, Event.OriginatorId, FVersion]);
  { the fields first: if Apply raises, the version still names the last good
    event }
  Apply(Event);
  { the first event brings the id and the time of creation }
  if FVersion = 0 then
  begin
    FId := Event.OriginatorId;
    FCreatedOn := Event.Timestamp;
  end;
  FVersion := Event.OriginatorVersion;
  FModifiedOn := Event.Timestamp;
end;

procedure TAggregate.TriggerCreated(const Name: string;
  const Data: TJsonValue; const AId: string);
begin
  if FVersion <> 0 then
    raise EEventSourcingError.Create('the aggregate was created already');
  FId := AId;
  if FId = '' then
    FId := NewAggregateId;
  TriggerEvent(Name, Data);
end;

procedure TAggregate.TriggerEvent(const Name: string;
  const Data: TJsonValue);
var
  Event: TDomainEvent;
begin
  { there is no aggregate yet that something could happen to }
  if FId = '' then
    raise EEventSourcingError.Create(
      'the first event comes from TriggerCreated');
  Event.Name := Name;
  Event.OriginatorId := FId;
  Event.OriginatorVersion := FVersion + 1;
  Event.Timestamp := EventClock();
  Event.Data := Data;
  { the same way as when it is read again later, so both must come to the same
    state }
  Mutate(Event);
  { after Mutate: an event that was refused is not kept }
  Insert(Event, FPending, Length(FPending));
end;

function TAggregate.PendingEvents: TDomainEventArray;
begin
  { a copy, so that nobody can change the ones that wait }
  Result := Copy(FPending);
end;

function TAggregate.CollectEvents: TDomainEventArray;
begin
  Result := FPending;
  { the caller has them now, and nothing waits any longer }
  FPending := nil;
end;

{ ---- recorders ---- }

constructor TEventRecorder.Create;
begin
  inherited Create;
  FLock := TThrLock.Create;
end;

destructor TEventRecorder.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

function TMemoryRecorder.InsertEvents(const Events: TNotificationArray):
  TInt64Array;
var
  I, J: Integer;
begin
  Result := nil;
  FLock.Acquire;
  try
    { everything is checked before anything is stored: all or nothing }
    for I := 0 to High(Events) do
    begin
      { the version was taken meanwhile, by another thread }
      for J := 0 to FCount - 1 do
        if (FEvents[J].OriginatorVersion = Events[I].OriginatorVersion) and
          (FEvents[J].OriginatorId = Events[I].OriginatorId) then
          raise EEventIntegrityError.CreateFmt(
            'event %d of aggregate %s is stored already',
            [Events[I].OriginatorVersion, Events[I].OriginatorId]);
      { or two objects of the same aggregate are saved in one call }
      for J := 0 to I - 1 do
        if (Events[J].OriginatorVersion = Events[I].OriginatorVersion) and
          (Events[J].OriginatorId = Events[I].OriginatorId) then
          raise EEventIntegrityError.CreateFmt(
            'event %d of aggregate %s is there twice',
            [Events[I].OriginatorVersion, Events[I].OriginatorId]);
    end;
    { room for twice as many, so that adding one at a time stays quick }
    if FCount + Length(Events) > Length(FEvents) then
      SetLength(FEvents, 2 * FCount + Length(Events));
    SetLength(Result, Length(Events));
    for I := 0 to High(Events) do
    begin
      FEvents[FCount] := Events[I];
      Inc(FCount);
      { ids start at 1 and have no gaps }
      FEvents[FCount - 1].Id := FCount;
      Result[I] := FCount;
    end;
  finally
    FLock.Release;
  end;
end;

procedure TMemoryRecorder.InsertSnapshot(const Snapshot: TNotification);
var
  I: Integer;
begin
  FLock.Acquire;
  try
    { a second snapshot of the same version replaces the first }
    for I := 0 to High(FSnapshots) do
      if (FSnapshots[I].OriginatorId = Snapshot.OriginatorId) and
        (FSnapshots[I].OriginatorVersion = Snapshot.OriginatorVersion) then
      begin
        FSnapshots[I] := Snapshot;
        Exit;
      end;
    Insert(Snapshot, FSnapshots, Length(FSnapshots));
  finally
    FLock.Release;
  end;
end;

function TMemoryRecorder.SelectEvents(const OriginatorId: string;
  Gt, Lte: Integer): TNotificationArray;
var
  I: Integer;
begin
  Result := nil;
  FLock.Acquire;
  try
    { the events lie in the order of their storing, so those of one aggregate
      come by version }
    for I := 0 to FCount - 1 do
      if (FEvents[I].OriginatorVersion > Gt) and ((Lte < 0) or
        (FEvents[I].OriginatorVersion <= Lte)) and
        (FEvents[I].OriginatorId = OriginatorId) then
        Insert(FEvents[I], Result, Length(Result));
  finally
    FLock.Release;
  end;
end;

function TMemoryRecorder.SelectSnapshot(const OriginatorId: string;
  Lte: Integer; out Snapshot: TNotification): Boolean;
var
  I, Best: Integer;
begin
  Snapshot := Default(TNotification);
  FLock.Acquire;
  try
    { snapshots can be taken of old versions too, so the last one stored need
      not be the latest }
    Best := -1;
    for I := 0 to High(FSnapshots) do
      if (FSnapshots[I].OriginatorId = OriginatorId) and ((Lte < 0) or
        (FSnapshots[I].OriginatorVersion <= Lte)) then
        if (Best < 0) or (FSnapshots[I].OriginatorVersion >
          FSnapshots[Best].OriginatorVersion) then
          Best := I;
    Result := Best >= 0;
    if Result then
      Snapshot := FSnapshots[Best];
  finally
    FLock.Release;
  end;
end;

function TMemoryRecorder.SelectNotifications(Start: Int64; Limit: Integer;
  Stop: Int64): TNotificationArray;
var
  I: Int64;
begin
  Result := nil;
  FLock.Acquire;
  try
    if Start < 1 then
      Start := 1;
    { beyond the end there is nothing }
    if (Stop < 0) or (Stop > FCount) then
      Stop := FCount;
    I := Start;
    while (I <= Stop) and (Length(Result) < Limit) do
    begin
      { the id is the position plus 1 }
      Insert(FEvents[I - 1], Result, Length(Result));
      Inc(I);
    end;
  finally
    FLock.Release;
  end;
end;

function TMemoryRecorder.MaxNotificationId: Int64;
begin
  FLock.Acquire;
  Result := FCount;
  FLock.Release;
end;

{ The package keeps ids without their strokes. }
function StoredId(const Id: string): string;
var
  G: TGuid;
begin
  Result := Id;
  { only a real UUID; any other id stays as it is }
  if (Length(Id) = 36) and TryStringToGUID('{' + Id + '}', G) then
    Result := StringReplace(Id, '-', '', [rfReplaceAll]);
end;

function IdOfStored(const S: string): string;
var
  C: Char;
begin
  Result := S;
  { not one of the package's own forms: leave it alone }
  if Length(S) <> 32 then
    Exit;
  for C in S do
    if not (C in ['0'..'9', 'a'..'f']) then
      Exit;
  { from the back, so that the earlier places do not move }
  Insert('-', Result, 21);
  Insert('-', Result, 17);
  Insert('-', Result, 13);
  Insert('-', Result, 9);
end;

constructor TSqliteRecorder.Create(const FileName: string);
begin
  inherited Create;
  { no transactions by the library: InsertEvents begins its own; 5 seconds of
    waiting for a lock }
  FConn := Sqlite3.SqliteConnect(FileName, 5.0, 0, Sqlite3.SqlNone, False);
  { the primary key is what refuses a second event with the same version }
  FConn.Execute('CREATE TABLE IF NOT EXISTS stored_events (' +
    'originator_id TEXT, originator_version INTEGER, topic TEXT, ' +
    'state BLOB, PRIMARY KEY (originator_id, originator_version))');
  { a snapshot is only found by its key, so it needs no rowid }
  FConn.Execute('CREATE TABLE IF NOT EXISTS stored_snapshots (' +
    'originator_id TEXT, originator_version INTEGER, topic TEXT, ' +
    'state BLOB, PRIMARY KEY (originator_id, originator_version)) ' +
    'WITHOUT ROWID');
end;

destructor TSqliteRecorder.Destroy;
begin
  if FConn <> nil then
    FConn.Close;
  FConn.Free;
  inherited Destroy;
end;

function TSqliteRecorder.Rows(const Sql: string;
  const Params: array of TSqlValue): TNotificationArray;
var
  Cur: TSqliteCursor;
  Row: TSqlValue;
  N: TNotification;
begin
  Result := nil;
  FLock.Acquire;
  try
    Cur := FConn.Cursor;
    try
      { every value goes in as a parameter, never into the text of the
        statement }
      Cur.Execute(Sql, Sqlite3.SqlTuple(Params));
      while Cur.Next(Row) do
      begin
        { the columns in the order of EVENT_COLUMNS, after the id }
        N.Id := Row.Items[0].I;
        N.OriginatorId := IdOfStored(Row.Items[1].S);
        N.OriginatorVersion := Row.Items[2].I;
        N.Topic := Row.Items[3].S;
        N.State := Row.Items[4].S;
        Insert(N, Result, Length(Result));
      end;
    finally
      Cur.Free;
    end;
  finally
    FLock.Release;
  end;
end;

function RowOf(const N: TNotification): TSqlValue;
begin
  Result := Sqlite3.SqlTuple([Sqlite3.SqlStr(StoredId(N.OriginatorId)),
    Sqlite3.SqlInt(N.OriginatorVersion), Sqlite3.SqlStr(N.Topic),
    { the state is a BLOB in the package, not a text }
    Sqlite3.SqlBytes(N.State)]);
end;

function TSqliteRecorder.InsertEvents(const Events: TNotificationArray):
  TInt64Array;
var
  Cur: TSqliteCursor;
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Events));
  FLock.Acquire;
  try
    Cur := FConn.Cursor;
    try
      { takes the lock for writing at once, so two writers follow each other }
      Cur.Execute('BEGIN IMMEDIATE');
      try
        for I := 0 to High(Events) do
        begin
          Cur.Execute('INSERT INTO stored_events VALUES (?, ?, ?, ?)',
            RowOf(Events[I]));
          { the rowid is the id of the notification }
          Result[I] := Cur.LastRowId;
        end;
        Cur.Execute('COMMIT');
      except
        on E: ESqliteError do
        { nothing of this call stays }
        begin
          Cur.Execute('ROLLBACK');
          { the event was there already: the caller can read again and repeat
            }
          if E is EIntegrityError then
            raise EEventIntegrityError.Create(E.Message);
          raise EPersistenceError.Create(E.Message);
        end;
      end;
    finally
      Cur.Free;
    end;
  finally
    FLock.Release;
  end;
end;

procedure TSqliteRecorder.InsertSnapshot(const Snapshot: TNotification);
var
  Cur: TSqliteCursor;
begin
  FLock.Acquire;
  try
    Cur := FConn.Cursor;
    try
      Cur.Execute('INSERT OR REPLACE INTO stored_snapshots ' +
        'VALUES (?, ?, ?, ?)', RowOf(Snapshot));
    finally
      Cur.Free;
    end;
  finally
    FLock.Release;
  end;
end;

function TSqliteRecorder.SelectEvents(const OriginatorId: string;
  Gt, Lte: Integer): TNotificationArray;
begin
  { no upper bound }
  if Lte < 0 then
    Lte := MaxInt;
  Result := Rows('SELECT rowid, ' + EVENT_COLUMNS + 'FROM stored_events ' +
    'WHERE originator_id=? AND originator_version>? AND ' +
    'originator_version<=? ORDER BY originator_version ASC',
    [Sqlite3.SqlStr(StoredId(OriginatorId)), Sqlite3.SqlInt(Gt),
    Sqlite3.SqlInt(Lte)]);
end;

function TSqliteRecorder.SelectSnapshot(const OriginatorId: string;
  Lte: Integer; out Snapshot: TNotification): Boolean;
var
  Found: TNotificationArray;
begin
  if Lte < 0 then
    Lte := MaxInt;
  { a table without rowid, so 0 stands in its place }
  Found := Rows('SELECT 0, ' + EVENT_COLUMNS + 'FROM stored_snapshots ' +
    'WHERE originator_id=? AND originator_version<=? ' +
    'ORDER BY originator_version DESC LIMIT 1',
    [Sqlite3.SqlStr(StoredId(OriginatorId)), Sqlite3.SqlInt(Lte)]);
  Result := Found <> nil;
  if Result then
    Snapshot := Found[0]
  else
    Snapshot := Default(TNotification);
end;

function TSqliteRecorder.SelectNotifications(Start: Int64; Limit: Integer;
  Stop: Int64): TNotificationArray;
begin
  if Stop < 0 then
    Stop := High(Int64);
  Result := Rows('SELECT rowid, ' + EVENT_COLUMNS + 'FROM stored_events ' +
    'WHERE rowid>=? AND rowid<=? ORDER BY rowid LIMIT ?',
    [Sqlite3.SqlInt(Start), Sqlite3.SqlInt(Stop), Sqlite3.SqlInt(Limit)]);
end;

function TSqliteRecorder.MaxNotificationId: Int64;
var
  Last: TNotificationArray;
begin
  Last := Rows('SELECT rowid, ' + EVENT_COLUMNS + 'FROM stored_events ' +
    'ORDER BY rowid DESC LIMIT ?', [Sqlite3.SqlInt(1)]);
  Result := 0;
  if Last <> nil then
    Result := Last[0].Id;
end;

{ ---- TNotificationLog ---- }

constructor TNotificationLog.Create(ARecorder: TEventRecorder;
  ASectionSize: Integer);
begin
  inherited Create;
  FRecorder := ARecorder;
  FSectionSize := ASectionSize;
end;

function TNotificationLog.Select(Start: Int64; Limit: Integer;
  Stop: Int64): TNotificationArray;
begin
  { a reader cannot ask for more than a section, so a request over a network
    stays small }
  if Limit > FSectionSize then
    raise EArgumentException.CreateFmt(
      'Requested limit %d greater than section size %d',
      [Limit, FSectionSize]);
  Result := FRecorder.SelectNotifications(Start, Limit, Stop);
end;

function TNotificationLog.Section(const Id: string): TNotificationSection;
var
  Parts: PyTypes.TStringArray;
  First, Last, Limit: Int64;
begin
  { with nothing in it: no Id, and no next section }
  Result := Default(TNotificationSection);
  Parts := Id.Split([',']);
  if (Length(Parts) < 2) or not TryStrToInt64(Trim(Parts[0]), First) or
    not TryStrToInt64(Trim(Parts[1]), Last) then
    raise EArgumentException.CreateFmt('no section id: ''%s''', [Id]);
  if First < 1 then
    First := 1;
  { as many as the id asks for, but no more than a section has }
  Limit := Last - First + 1;
  if Limit < 0 then
    Limit := 0;
  if Limit > FSectionSize then
    Limit := FSectionSize;
  Result.Items := Select(First, Limit);
  if Result.Items = nil then
    { past the end of the log: the empty section }
    Exit;
  Last := Result.Items[High(Result.Items)].Id;
  { the id names what is really there, which can be less than was asked for }
  Result.Id := Format('%d,%d', [Result.Items[0].Id, Last]);
  { a section that is not full is the last one, for now }
  if Length(Result.Items) = Limit then
    Result.NextId := Format('%d,%d', [Last + 1, Last + Limit]);
end;

{ ---- TEventApplication ---- }

constructor TEventApplication.Create(const FileName: string);
begin
  if FileName = '' then
    { in memory: gone when the application is freed }
    Create(TMemoryRecorder.Create)
  else
    Create(TSqliteRecorder.Create(FileName));
end;

constructor TEventApplication.Create(ARecorder: TEventRecorder);
begin
  inherited Create;
  FRecorder := ARecorder;
  FLog := TNotificationLog.Create(FRecorder);
end;

destructor TEventApplication.Destroy;
begin
  FLog.Free;
  { last, because the log uses it }
  FRecorder.Free;
  inherited Destroy;
end;

function StoredEvent(const Event: TDomainEvent; AClass: TAggregateClass):
  TNotification;
var
  State: TJsonValue;
begin
  Result.Id := 0;
  Result.OriginatorId := Event.OriginatorId;
  Result.OriginatorVersion := Event.OriginatorVersion;
  { as the package names a class inside of the class }
  Result.Topic := AClass.Topic + '.' + Event.Name;
  State := Event.Data;
  { only the first event says which class to create }
  if Event.OriginatorVersion = 1 then
    State := WithField(State, 'originator_topic',
      Json.JsonString(AClass.Topic), True);
  Result.State := StateText(WithField(State, 'timestamp',
    DatedJson(Event.Timestamp), True));
end;

function TEventApplication.Save(const Aggregates: array of TAggregate):
  TInt64Array;
var
  All: TNotificationArray;
  Event: TDomainEvent;
  A: TAggregate;
  Every, I: Integer;
begin
  All := nil;
  for A in Aggregates do
    { the events of all aggregates go into one transaction }
    for Event in A.FPending do
      Insert(StoredEvent(Event, TAggregateClass(A.ClassType)), All,
        Length(All));
  { as the package does: the events are gone from the aggregate even if
    they cannot be stored, because it has to be read again then }
  for A in Aggregates do
    A.CollectEvents;
  Result := nil;
  { nothing has changed, so nothing is stored }
  if All = nil then
    Exit;
  Result := FRecorder.InsertEvents(All);
  for A in Aggregates do
  begin
    Every := 0;
    { if a class was registered more than once, the last interval counts }
    for I := 0 to High(FSnapshotClasses) do
      if FSnapshotClasses[I] = A.ClassType then
        Every := FSnapshotEvery[I];
    if Every > 0 then
      for I := 0 to High(All) do
        if (All[I].OriginatorId = A.Id) and
          { at each multiple of the interval, also when several are passed at
            once }
          (All[I].OriginatorVersion mod Every = 0) then
          TakeSnapshot(A.Id, All[I].OriginatorVersion);
  end;
end;

function TEventApplication.Get(const Id: string; Version: Integer):
  TAggregate;
var
  Snapshot, Stored: TNotification;
  Events: TNotificationArray;
  State, Fields: TJsonValue;
  Event: TDomainEvent;
  Gt, Lte, I: Integer;
begin
  Lte := Version;
  { 0 stands for the version now }
  if Version = 0 then
    Lte := -1;
  Result := nil;
  Gt := 0;
  try
    { start from the latest snapshot that is not too new }
    if FRecorder.SelectSnapshot(Id, Lte, Snapshot) then
    begin
      Gt := Snapshot.OriginatorVersion;
      State := Json.JsonParse(Snapshot.State);
      Result := ResolveTopic(Json.JsonGet(State, 'topic').StringValue).
        Create;
      State := Json.JsonGet(State, 'state');
      { these fields belong to the base class; the rest go to RestoreState }
      Result.FId := Id;
      Result.FVersion := Gt;
      Fields := EventData;
      for I := 0 to High(State.Keys) do
        case State.Keys[I] of
          '_created_on': Result.FCreatedOn := DateOfJson(State.Values[I]);
          '_modified_on': Result.FModifiedOn := DateOfJson(State.Values[I]);
        else
          Fields := WithField(Fields, State.Keys[I], State.Values[I],
            False);
        end;
      Result.RestoreState(Fields);
    end;
    { only what happened after the snapshot }
    Events := FRecorder.SelectEvents(Id, Gt, Lte);
    for Stored in Events do
    begin
      Event := Stored.Event;
      { the first event, without a snapshot before it }
      if Result = nil then
        Result := ResolveTopic(Event.Str('originator_topic')).Create;
      { play the events again, one after the other }
      Result.Mutate(Event);
    end;
  except
    { half built: nobody else has a pointer to it }
    Result.Free;
    raise;
  end;
  if Result = nil then
    if Version = 0 then
      raise EAggregateNotFoundError.CreateFmt(
        'Aggregate UUID(''%s'') version None not found.', [Id])
    else
      raise EAggregateNotFoundError.CreateFmt(
        'Aggregate UUID(''%s'') version %d not found.', [Id, Version]);
end;

function TEventApplication.Exists(const Id: string): Boolean;
begin
  { one event is enough }
  Result := FRecorder.SelectEvents(Id, 0, 1) <> nil;
end;

procedure TEventApplication.TakeSnapshot(const Id: string;
  Version: Integer);
var
  A: TAggregate;
  Snapshot: TNotification;
  State: TJsonValue;
  Keys: PyTypes.TStringArray;
begin
  { built anew from the store, so changes that were not saved are not in it }
  A := Get(Id, Version);
  try
    { the times of the base class go in front of the fields of the program }
    State := WithField(WithField(A.SaveState, '_modified_on',
      DatedJson(A.ModifiedOn), True), '_created_on',
      DatedJson(A.CreatedOn), True);
    Keys := nil;
    SetLength(Keys, 3);
    Keys[0] := 'timestamp';
    Keys[1] := 'topic';
    Keys[2] := 'state';
    Snapshot.Id := 0;
    Snapshot.OriginatorId := Id;
    { the version that was really reached }
    Snapshot.OriginatorVersion := A.Version;
    Snapshot.Topic := SNAPSHOT_TOPIC;
    Snapshot.State := StateText(Json.JsonObject(Keys,
      [DatedJson(EventClock()), Json.JsonString(A.Topic), State]));
    FRecorder.InsertSnapshot(Snapshot);
  finally
    A.Free;
  end;
end;

procedure TEventApplication.SnapshotEvery(AClass: TAggregateClass;
  Interval: Integer);
begin
  { added even if the class is there already; Save takes the last one }
  Insert(AClass, FSnapshotClasses, Length(FSnapshotClasses));
  Insert(Interval, FSnapshotEvery, Length(FSnapshotEvery));
end;

{ ---- TFollower ---- }

constructor TFollower.Create(App: TEventApplication; APosition: Int64);
begin
  inherited Create;
  FLog := App.NotificationLog;
  Position := APosition;
end;

function TFollower.Pull(Policy: TEventPolicy): Integer;
var
  Batch: TNotificationArray;
  I: Integer;
begin
  Result := 0;
  repeat
    { in pieces of one section, so that a long log does not have to fit into
      memory }
    Batch := FLog.Select(Position + 1, FLog.SectionSize);
    for I := 0 to High(Batch) do
    begin
      Policy(Batch[I].Event, Batch[I]);
      { only after Policy is done: an event that failed comes again }
      Position := Batch[I].Id;
      Inc(Result);
    end;
  { an empty piece: the end of the log for now }
  until Batch = nil;
end;

end.
