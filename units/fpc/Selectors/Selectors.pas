unit Selectors;

{ Selectors - Free Pascal port of Python's selectors module.

  Retranslated from CPython 3.12.13 Lib/selectors.py in source order:
  _fileobj_to_fd, SelectorKey, _SelectorMapping, BaseSelector
  (get_key), _BaseSelectorImpl (_fileobj_lookup, register, unregister,
  modify, close, get_map, _key_from_fd), SelectSelector (the readers and
  writers sets over select.select, with the Windows _select variant),
  _PollLikeSelector (register/unregister/modify over the poller, the
  ROUND-up millisecond timeout, the readiness mapping), PollSelector,
  EpollSelector (seconds timeout rounded up to whole milliseconds,
  max_ev, fileno, close) and DefaultSelector chosen as _can_use picks
  it (epoll on Linux, poll on other POSIX hosts, select on Windows).
  The select module is the Select unit.

  Adaptations:
  - A file object is an integer descriptor (no fileno() protocol), so
    _fileobj_to_fd's 'Invalid file object' branch cannot occur; the
    exhaustive search of _fileobj_lookup compares descriptors.
  - Data is an untyped Pointer (nil for None); modify() compares it by
    value as Python compares the objects.
  - select() takes a Double timeout, or none (SelectNone for None); the
    ready list is an array of (key, events) records. Its order is the
    order the descriptors come back from the system call, where
    CPython walks a set; callers should not rely on either.
  - get_map() returns nil once the selector is closed, as CPython
    returns None; the mapping object is owned by the selector.
  - Exceptions are ESelectorError subclasses with PyName (KeyError,
    ValueError, RuntimeError) and CPython's message text; errors of the
    select module (OSError subclasses, ValueError) come through as
    Select's ESelectError classes.
  - KqueueSelector and DevpollSelector are not ported (no kqueue or
    /dev/poll on the supported hosts). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Select;

const
  EVENT_READ = 1 shl 0;
  EVENT_WRITE = 1 shl 1;

type
  ESelectorError = class(Exception)
  public
    PyName: string;
  end;
  ESelectorKeyError = class(ESelectorError);
  ESelectorValueError = class(ESelectorError);
  ESelectorRuntimeError = class(ESelectorError);

  { SelectorKey(fileobj, fd, events, data) }
  TSelectorKey = record
    FileObj: Integer;
    Fd: Integer;
    Events: Integer;
    Data: Pointer;
  end;
  PSelectorKey = ^TSelectorKey;

  TSelectorReady = record
    Key: TSelectorKey;
    Events: Integer;
  end;
  TSelectorReadyArray = array of TSelectorReady;
  TSelectorKeyArray = array of TSelectorKey;
  TIntArray = TFdArray;

  TBaseSelectorImpl = class;

  { _SelectorMapping }
  TSelectorMapping = class
  private
    FSelector: TBaseSelectorImpl;
  public
    constructor Create(ASelector: TBaseSelectorImpl);
    function Count: Integer;
    function GetItem(FileObj: Integer): TSelectorKey;
    { Mapping.__contains__ }
    function Contains(FileObj: Integer): Boolean;
    { iteration order: the descriptors in insertion order }
    function Keys: TIntArray;
  end;

  { BaseSelector + _BaseSelectorImpl }
  TBaseSelectorImpl = class
  protected
    FFdToKey: TSelectorKeyArray;
    FMap: TSelectorMapping;
    function IndexOfFd(Fd: Integer): Integer;
    function FileObjLookup(FileObj: Integer): Integer;
    procedure StoreKey(const Key: TSelectorKey);
    function PopFd(Fd: Integer; out Key: TSelectorKey): Boolean;
    function BaseRegister(FileObj, Events: Integer;
      Data: Pointer): TSelectorKey;
    function BaseUnregister(FileObj: Integer): TSelectorKey;
    function KeyFromFd(Fd: Integer; out Key: TSelectorKey): Boolean;
    function DoSelect(Timeout: Double; HasTimeout: Boolean):
      TSelectorReadyArray; virtual; abstract;
  public
    constructor Create;
    destructor Destroy; override;
    function RegisterFd(FileObj, Events: Integer;
      Data: Pointer = nil): TSelectorKey; virtual;
    function Unregister(FileObj: Integer): TSelectorKey; virtual;
    function Modify(FileObj, Events: Integer;
      Data: Pointer = nil): TSelectorKey; virtual;
    function SelectTimeout(Timeout: Double): TSelectorReadyArray;
    function SelectNone: TSelectorReadyArray;
    procedure Close; virtual;
    function GetKey(FileObj: Integer): TSelectorKey;
    function GetMap: TSelectorMapping;
  end;

  TSelectSelector = class(TBaseSelectorImpl)
  private
    FReaders: TIntArray;
    FWriters: TIntArray;
  protected
    function DoSelect(Timeout: Double; HasTimeout: Boolean):
      TSelectorReadyArray; override;
  public
    function RegisterFd(FileObj, Events: Integer;
      Data: Pointer = nil): TSelectorKey; override;
    function Unregister(FileObj: Integer): TSelectorKey; override;
  end;

  {$IFDEF UNIX}
  { _PollLikeSelector }
  TPollLikeSelector = class(TBaseSelectorImpl)
  protected
    FEventRead: Integer;
    FEventWrite: Integer;
    procedure PollerRegister(Fd, Events: Integer); virtual; abstract;
    procedure PollerUnregister(Fd: Integer); virtual; abstract;
    procedure PollerModify(Fd, Events: Integer); virtual; abstract;
    function PollerPoll(Timeout: Double; HasTimeout: Boolean):
      TPollResultArray; virtual; abstract;
    function MapEvents(const R: TPollResultArray): TSelectorReadyArray;
    function DoSelect(Timeout: Double; HasTimeout: Boolean):
      TSelectorReadyArray; override;
  public
    function RegisterFd(FileObj, Events: Integer;
      Data: Pointer = nil): TSelectorKey; override;
    function Unregister(FileObj: Integer): TSelectorKey; override;
    function Modify(FileObj, Events: Integer;
      Data: Pointer = nil): TSelectorKey; override;
  end;

  TPollSelector = class(TPollLikeSelector)
  private
    FPoller: TPollObject;
  protected
    procedure PollerRegister(Fd, Events: Integer); override;
    procedure PollerUnregister(Fd: Integer); override;
    procedure PollerModify(Fd, Events: Integer); override;
    function PollerPoll(Timeout: Double; HasTimeout: Boolean):
      TPollResultArray; override;
  public
    constructor Create;
    destructor Destroy; override;
  end;
  {$ENDIF}

  {$IFDEF LINUX}
  TEpollSelector = class(TPollLikeSelector)
  private
    FPoller: TEpollObject;
  protected
    procedure PollerRegister(Fd, Events: Integer); override;
    procedure PollerUnregister(Fd: Integer); override;
    procedure PollerModify(Fd, Events: Integer); override;
    function PollerPoll(Timeout: Double; HasTimeout: Boolean):
      TPollResultArray; override;
    function DoSelect(Timeout: Double; HasTimeout: Boolean):
      TSelectorReadyArray; override;
  public
    constructor Create;
    destructor Destroy; override;
    function FileNo: Integer;
    procedure Close; override;
  end;
  {$ENDIF}

  {$IF defined(LINUX)}
  TDefaultSelector = TEpollSelector;
  {$ELSEIF defined(UNIX)}
  TDefaultSelector = TPollSelector;
  {$ELSE}
  TDefaultSelector = TSelectSelector;
  {$ENDIF}

{ _fileobj_to_fd }
function FileObjToFd(FileObj: Integer): Integer;

implementation

uses
  Math;

function KeyErr(const Msg: string): ESelectorKeyError;
begin
  { str(KeyError(msg)) is repr(msg) }
  Result := ESelectorKeyError.Create('''' + Msg + '''');
  Result.PyName := 'KeyError';
end;

function FileObjToFd(FileObj: Integer): Integer;
var
  E: ESelectorValueError;
begin
  Result := FileObj;
  { a file is given by its number here }
  if Result < 0 then
  begin
    E := ESelectorValueError.Create(Format('Invalid file descriptor: %d',
      [Result]));
    E.PyName := 'ValueError';
    raise E;
  end;
end;

{ math.ceil / math.floor on a Double. Math.Ceil and Math.Floor return
  an Integer, which overflows past 2**31 (a 25-day timeout in
  milliseconds). }
function CeilF(X: Double): Double;
begin
  Result := Int(X);
  if Result < X then
    Result := Result + 1;
end;

{ TSelectorMapping }

constructor TSelectorMapping.Create(ASelector: TBaseSelectorImpl);
begin
  inherited Create;
  FSelector := ASelector;
end;

function TSelectorMapping.Count: Integer;
begin
  Result := Length(FSelector.FFdToKey);
end;

function TSelectorMapping.GetItem(FileObj: Integer): TSelectorKey;
var
  I: Integer;
begin
  { looks up closed files as well }
  I := FSelector.IndexOfFd(FSelector.FileObjLookup(FileObj));
  if I < 0 then
    raise KeyErr(Format('%d is not registered', [FileObj]));
  Result := FSelector.FFdToKey[I];
end;

function TSelectorMapping.Contains(FileObj: Integer): Boolean;
begin
  { not registered means not in the mapping }
  try
    GetItem(FileObj);
    Result := True;
  except
    on ESelectorKeyError do
      Result := False;
  end;
end;

function TSelectorMapping.Keys: TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FSelector.FFdToKey));
  for I := 0 to High(FSelector.FFdToKey) do
    { in the order in which they were registered }
    Result[I] := FSelector.FFdToKey[I].Fd;
end;

{ TBaseSelectorImpl }

constructor TBaseSelectorImpl.Create;
begin
  inherited Create;
  FFdToKey := nil;
  { the mapping only shows the data of the selector }
  FMap := TSelectorMapping.Create(Self);
end;

destructor TBaseSelectorImpl.Destroy;
begin
  FreeAndNil(FMap);
  inherited Destroy;
end;

function TBaseSelectorImpl.IndexOfFd(Fd: Integer): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FFdToKey) do
    if FFdToKey[I].Fd = Fd then
      Exit(I);
  Result := -1;
end;

function TBaseSelectorImpl.FileObjLookup(FileObj: Integer): Integer;
var
  I: Integer;
begin
  try
    Result := FileObjToFd(FileObj);
  except
    on ESelectorValueError do
    begin
      { a closed file may have lost its number, so look at the entries }
      { exhaustive search }
      for I := 0 to High(FFdToKey) do
        if FFdToKey[I].FileObj = FileObj then
          Exit(FFdToKey[I].Fd);
      raise;
    end;
  end;
end;

{ self._fd_to_key[key.fd] = key: an existing entry keeps its place }
procedure TBaseSelectorImpl.StoreKey(const Key: TSelectorKey);
var
  I: Integer;
begin
  I := IndexOfFd(Key.Fd);
  if I < 0 then
  begin
    I := Length(FFdToKey);
    SetLength(FFdToKey, I + 1);
  end;
  FFdToKey[I] := Key;
end;

function TBaseSelectorImpl.PopFd(Fd: Integer; out Key: TSelectorKey):
  Boolean;
var
  I, J: Integer;
begin
  I := IndexOfFd(Fd);
  Result := I >= 0;
  if not Result then
    Exit;
  Key := FFdToKey[I];
  for J := I to High(FFdToKey) - 1 do
    FFdToKey[J] := FFdToKey[J + 1];
  SetLength(FFdToKey, Length(FFdToKey) - 1);
end;

function TBaseSelectorImpl.BaseRegister(FileObj, Events: Integer;
  Data: Pointer): TSelectorKey;
var
  E: ESelectorValueError;
begin
  { at least one of the two, and nothing else }
  if (Events = 0) or ((Events and not (EVENT_READ or EVENT_WRITE)) <> 0)
    then
  begin
    E := ESelectorValueError.Create('Invalid events: ' + IntToStr(Events));
    E.PyName := 'ValueError';
    raise E;
  end;
  Result.FileObj := FileObj;
  Result.Fd := FileObjLookup(FileObj);
  Result.Events := Events;
  Result.Data := Data;
  { one entry for each descriptor }
  if IndexOfFd(Result.Fd) >= 0 then
    raise KeyErr(Format('%d (FD %d) is already registered',
      [FileObj, Result.Fd]));
  StoreKey(Result);
end;

function TBaseSelectorImpl.BaseUnregister(FileObj: Integer): TSelectorKey;
begin
  if not PopFd(FileObjLookup(FileObj), Result) then
    raise KeyErr(Format('%d is not registered', [FileObj]));
end;

function TBaseSelectorImpl.RegisterFd(FileObj, Events: Integer;
  Data: Pointer): TSelectorKey;
begin
  Result := BaseRegister(FileObj, Events, Data);
end;

function TBaseSelectorImpl.Unregister(FileObj: Integer): TSelectorKey;
begin
  Result := BaseUnregister(FileObj);
end;

function TBaseSelectorImpl.Modify(FileObj, Events: Integer;
  Data: Pointer): TSelectorKey;
var
  I: Integer;
begin
  I := IndexOfFd(FileObjLookup(FileObj));
  if I < 0 then
    raise KeyErr(Format('%d is not registered', [FileObj]));
  Result := FFdToKey[I];
  { new events need a new registration }
  if Events <> Result.Events then
  begin
    Unregister(FileObj);
    Result := RegisterFd(FileObj, Events, Data);
  end
  else if Data <> Result.Data then
  begin
    { a shortcut to update the data }
    Result.Data := Data;
    StoreKey(Result);
  end;
end;

function TBaseSelectorImpl.SelectTimeout(Timeout: Double):
  TSelectorReadyArray;
begin
  { waits for this number of seconds }
  Result := DoSelect(Timeout, True);
end;

function TBaseSelectorImpl.SelectNone: TSelectorReadyArray;
begin
  { waits until something is ready }
  Result := DoSelect(0, False);
end;

procedure TBaseSelectorImpl.Close;
begin
  { without a mapping the selector counts as closed }
  FFdToKey := nil;
  FreeAndNil(FMap);
end;

function TBaseSelectorImpl.GetMap: TSelectorMapping;
begin
  Result := FMap;
end;

{ BaseSelector.get_key }
function TBaseSelectorImpl.GetKey(FileObj: Integer): TSelectorKey;
var
  Mapping: TSelectorMapping;
  E: ESelectorRuntimeError;
begin
  Mapping := GetMap;
  if Mapping = nil then
  begin
    E := ESelectorRuntimeError.Create('Selector is closed');
    E.PyName := 'RuntimeError';
    raise E;
  end;
  try
    Result := Mapping.GetItem(FileObj);
  except
    on ESelectorKeyError do
      raise KeyErr(Format('%d is not registered', [FileObj]));
  end;
end;

function TBaseSelectorImpl.KeyFromFd(Fd: Integer; out Key: TSelectorKey):
  Boolean;
var
  I: Integer;
begin
  I := IndexOfFd(Fd);
  Result := I >= 0;
  if Result then
    Key := FFdToKey[I];
end;

{ TSelectSelector }

procedure AddFd(var A: TIntArray; Fd: Integer);
var
  I: Integer;
begin
  { used like a set, so each number is in it once }
  for I := 0 to High(A) do
    if A[I] = Fd then
      Exit;
  I := Length(A);
  SetLength(A, I + 1);
  A[I] := Fd;
end;

procedure DiscardFd(var A: TIntArray; Fd: Integer);
var
  I, J: Integer;
begin
  for I := 0 to High(A) do
    if A[I] = Fd then
    begin
      for J := I to High(A) - 1 do
        A[J] := A[J + 1];
      SetLength(A, Length(A) - 1);
      Exit;
    end;
end;

function InArr(const A: TIntArray; Fd: Integer): Boolean;
var
  I: Integer;
begin
  { is the number in the set? }
  for I := 0 to High(A) do
    if A[I] = Fd then
      Exit(True);
  Result := False;
end;

function TSelectSelector.RegisterFd(FileObj, Events: Integer;
  Data: Pointer): TSelectorKey;
begin
  Result := inherited RegisterFd(FileObj, Events, Data);
  { remember what to ask for }
  if (Events and EVENT_READ) <> 0 then
    AddFd(FReaders, Result.Fd);
  if (Events and EVENT_WRITE) <> 0 then
    AddFd(FWriters, Result.Fd);
end;

function TSelectSelector.Unregister(FileObj: Integer): TSelectorKey;
begin
  Result := inherited Unregister(FileObj);
  { it may be in both or in one of them }
  DiscardFd(FReaders, Result.Fd);
  DiscardFd(FWriters, Result.Fd);
end;

function TSelectSelector.DoSelect(Timeout: Double; HasTimeout: Boolean):
  TSelectorReadyArray;
var
  R, W, X: TFdArray;
  {$IFDEF WINDOWS}
  W2: TFdArray;
  I: Integer;
  {$ENDIF}
  All: TIntArray;
  I2, Events, N: Integer;
  Key: TSelectorKey;
begin
  Result := nil;
  if HasTimeout then
    { a negative time means not to wait }
    Timeout := Max(Timeout, 0);
  try
    {$IFDEF WINDOWS}
    SelectFds(FReaders, FWriters, FWriters, Timeout, HasTimeout, R, W2, X);
    { a failed connection is reported as an exception, so count it as ready }
    W := W2;
    for I := 0 to High(X) do
    begin
      SetLength(W, Length(W) + 1);
      W[High(W)] := X[I];
    end;
    {$ELSE}
    SelectFds(FReaders, FWriters, [], Timeout, HasTimeout, R, W, X);
    {$ENDIF}
  except
    on E: ESelectOSError do
      { a signal: nothing is ready }
      if E.PyName = 'InterruptedError' then
        Exit
      else
        raise;
  end;
  { for fd in r | w }
  All := nil;
  for I2 := 0 to High(R) do
    AddFd(All, R[I2]);
  for I2 := 0 to High(W) do
    AddFd(All, W[I2]);
  N := 0;
  for I2 := 0 to High(All) do
  begin
    Events := 0;
    if InArr(R, All[I2]) then
      Events := Events or EVENT_READ;
    if InArr(W, All[I2]) then
      Events := Events or EVENT_WRITE;
    if KeyFromFd(All[I2], Key) then
    begin
      SetLength(Result, N + 1);
      Result[N].Key := Key;
      { only what was asked for }
      Result[N].Events := Events and Key.Events;
      Inc(N);
    end;
  end;
end;

{$IFDEF UNIX}
{ TPollLikeSelector }

function TPollLikeSelector.RegisterFd(FileObj, Events: Integer;
  Data: Pointer): TSelectorKey;
var
  PollerEvents: Integer;
begin
  Result := inherited RegisterFd(FileObj, Events, Data);
  { the names of the events differ from system to system }
  PollerEvents := 0;
  if (Events and EVENT_READ) <> 0 then
    PollerEvents := PollerEvents or FEventRead;
  if (Events and EVENT_WRITE) <> 0 then
    PollerEvents := PollerEvents or FEventWrite;
  try
    PollerRegister(Result.Fd, PollerEvents);
  except
    { it was refused, so forget the entry }
    BaseUnregister(FileObj);
    raise;
  end;
end;

function TPollLikeSelector.Unregister(FileObj: Integer): TSelectorKey;
begin
  Result := inherited Unregister(FileObj);
  try
    PollerUnregister(Result.Fd);
  except
    { the FD may have been closed since it was registered }
    on ESelectOSError do ;
  end;
end;

function TPollLikeSelector.Modify(FileObj, Events: Integer;
  Data: Pointer): TSelectorKey;
var
  I, SelectorEvents: Integer;
  Changed: Boolean;
begin
  I := IndexOfFd(FileObjLookup(FileObj));
  if I < 0 then
    raise KeyErr(Format('%d is not registered', [FileObj]));
  Result := FFdToKey[I];
  Changed := False;
  if Events <> Result.Events then
  begin
    SelectorEvents := 0;
    { the same table as in RegisterFd }
    if (Events and EVENT_READ) <> 0 then
      SelectorEvents := SelectorEvents or FEventRead;
    if (Events and EVENT_WRITE) <> 0 then
      SelectorEvents := SelectorEvents or FEventWrite;
    try
      PollerModify(Result.Fd, SelectorEvents);
    except
      { the entry is not in the poller any more }
      BaseUnregister(FileObj);
      raise;
    end;
    Changed := True;
  end;
  if Data <> Result.Data then
    Changed := True;
  if Changed then
  begin
    Result.Events := Events;
    Result.Data := Data;
    StoreKey(Result);
  end;
end;

function TPollLikeSelector.MapEvents(const R: TPollResultArray):
  TSelectorReadyArray;
var
  I, N, Events: Integer;
  Key: TSelectorKey;
begin
  Result := nil;
  N := 0;
  for I := 0 to High(R) do
  begin
    Events := 0;
    { errors and hang-ups count for both, so test for "anything else" }
    if (R[I].Events and not FEventRead) <> 0 then
      Events := Events or EVENT_WRITE;
    if (R[I].Events and not FEventWrite) <> 0 then
      Events := Events or EVENT_READ;
    if KeyFromFd(R[I].Fd, Key) then
    begin
      SetLength(Result, N + 1);
      Result[N].Key := Key;
      Result[N].Events := Events and Key.Events;
      Inc(N);
    end;
  end;
end;

function TPollLikeSelector.DoSelect(Timeout: Double; HasTimeout: Boolean):
  TSelectorReadyArray;
var
  R: TPollResultArray;
begin
  Result := nil;
  if HasTimeout then
  begin
    if Timeout <= 0 then
      Timeout := 0
    else
      { poll() has a resolution of 1 millisecond, round away from zero }
      Timeout := CeilF(Timeout * 1e3);
  end;
  try
    R := PollerPoll(Timeout, HasTimeout);
  except
    { a signal: nothing is ready }
    on E: ESelectOSError do
      if E.PyName = 'InterruptedError' then
        Exit
      else
        raise;
  end;
  Result := MapEvents(R);
end;

{ TPollSelector }

constructor TPollSelector.Create;
begin
  inherited Create;
  FPoller := TPollObject.Create;
  { the events of poll }
  FEventRead := POLLIN;
  FEventWrite := POLLOUT;
end;

destructor TPollSelector.Destroy;
begin
  FreeAndNil(FPoller);
  inherited Destroy;
end;

procedure TPollSelector.PollerRegister(Fd, Events: Integer);
begin
  FPoller.RegisterFd(Fd, Events);
end;

procedure TPollSelector.PollerUnregister(Fd: Integer);
begin
  try
    FPoller.Unregister(Fd);
  except
    { poll.unregister raises KeyError, which _PollLikeSelector does not
      catch; it cannot happen here because the key was registered }
    on ESelectKeyError do
      raise;
  end;
end;

procedure TPollSelector.PollerModify(Fd, Events: Integer);
begin
  FPoller.Modify(Fd, Events);
end;

function TPollSelector.PollerPoll(Timeout: Double; HasTimeout: Boolean):
  TPollResultArray;
begin
  Result := FPoller.Poll(Timeout, HasTimeout);
end;
{$ENDIF}

{$IFDEF LINUX}
{ TEpollSelector }

constructor TEpollSelector.Create;
begin
  inherited Create;
  FPoller := TEpollObject.Create;
  { the events of epoll }
  FEventRead := EPOLLIN;
  FEventWrite := EPOLLOUT;
end;

destructor TEpollSelector.Destroy;
begin
  FreeAndNil(FPoller);
  inherited Destroy;
end;

function TEpollSelector.FileNo: Integer;
begin
  Result := FPoller.FileNo;
end;

procedure TEpollSelector.PollerRegister(Fd, Events: Integer);
begin
  FPoller.RegisterFd(Fd, Events);
end;

procedure TEpollSelector.PollerUnregister(Fd: Integer);
begin
  FPoller.Unregister(Fd);
end;

procedure TEpollSelector.PollerModify(Fd, Events: Integer);
begin
  FPoller.Modify(Fd, Events);
end;

function TEpollSelector.PollerPoll(Timeout: Double; HasTimeout: Boolean):
  TPollResultArray;
begin
  Result := FPoller.Poll(Timeout, HasTimeout, Max(Length(FFdToKey), 1));
end;

function TEpollSelector.DoSelect(Timeout: Double; HasTimeout: Boolean):
  TSelectorReadyArray;
var
  R: TPollResultArray;
  I, N, Events: Integer;
  Key: TSelectorKey;
begin
  Result := nil;
  if not HasTimeout then
    { epoll waits for ever with -1 }
    Timeout := -1
  else if Timeout <= 0 then
    Timeout := 0
  else
    { epoll_wait() has a resolution of 1 millisecond, round away from
      zero }
    Timeout := CeilF(Timeout * 1e3) * 1e-3;
  try
    { epoll_wait() expects maxevents to be greater than zero }
    R := FPoller.Poll(Timeout, True, Max(Length(FFdToKey), 1));
  except
    on E: ESelectOSError do
      if E.PyName = 'InterruptedError' then
        Exit
      else
        raise;
  end;
  N := 0;
  for I := 0 to High(R) do
  begin
    Events := 0;
    { as in MapEvents }
    if (R[I].Events and not EPOLLIN) <> 0 then
      Events := Events or EVENT_WRITE;
    if (R[I].Events and not EPOLLOUT) <> 0 then
      Events := Events or EVENT_READ;
    if KeyFromFd(R[I].Fd, Key) then
    begin
      SetLength(Result, N + 1);
      Result[N].Key := Key;
      Result[N].Events := Events and Key.Events;
      Inc(N);
    end;
  end;
end;

procedure TEpollSelector.Close;
begin
  { frees the number that the kernel gave out }
  FPoller.Close;
  inherited Close;
end;
{$ENDIF}

end.
