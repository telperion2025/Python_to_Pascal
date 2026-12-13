unit Selectors;

{ Selectors - Pascal port of Python's selectors and
  select modules (poll subset).

  Ported from CPython 3.12 Lib/selectors.py and the
  select module's poll/select documented behaviour:
  PollSelector (register/unregister/modify/select/
  get_map/close with CPython KeyError/ValueError
  messages), the select() function emulated over poll(),
  and a poll() object mirroring select.poll.

  Documented gaps and adaptations:
  - File objects are plain Integer file descriptors (no
    fileno() object protocol); data payloads are Pointer.
  - Only the poll backend is ported: DefaultSelector is
    PollSelector here (CPython prefers epoll/kqueue where
    available). SelectSelector (select(2)) and
    Epoll/Kqueue/Devpoll selectors are not ported.
  - select() is emulated over poll(): exceptional
    conditions map to POLLPRI, and the FD_SETSIZE limit
    of select(2) does not apply. Timeout rounding is to
    whole milliseconds (ceil), as in _PollLikeSelector.
  - Interrupted poll/epoll waits return an empty ready
    list, as CPython does on InterruptedError. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Math;

const
  EVENT_READ = 1;
  EVENT_WRITE = 2;

type
  ESelectorError = class(Exception);
  ESelectorKeyError = class(ESelectorError);
  ESelectorValueError = class(ESelectorError);
  ESelectorOSError = class(ESelectorError);

  TSelectorKey = record
    FileObj: Integer;
    Fd: Integer;
    Events: Integer;
    Data: Pointer;
  end;

  TSelectorEvent = record
    Key: TSelectorKey;
    Events: Integer;
  end;

  TSelectorKeyArray = array of TSelectorKey;
  TSelectorEventArray = array of TSelectorEvent;
  TIntArray = array of Integer;

  TPollSelector = class
  private
    FMap: TSelectorKeyArray;
    FClosed: Boolean;
    function FindFd(Fd: Integer): Integer;
    function PackedEvents(Events: Integer): Integer;
    function SelectWithMs(TimeoutMs: Integer): TSelectorEventArray;
  public
    constructor Create;
    function RegisterFd(Fd: Integer; Events: Integer;
      Data: Pointer = nil): TSelectorKey;
    function Unregister(Fd: Integer): TSelectorKey;
    function Modify(Fd: Integer; Events: Integer;
      Data: Pointer = nil): TSelectorKey;
    function GetKey(Fd: Integer): TSelectorKey;
    function GetMap: TSelectorKeyArray;
    function Count: Integer;
    function SelectNow: TSelectorEventArray;
    function SelectWait: TSelectorEventArray;
    function SelectTimeout(Seconds: Double): TSelectorEventArray;
    procedure Close;
  end;

  TPollEvent = record
    Fd: Integer;
    Event: Integer;
  end;

  TPollEventArray = array of TPollEvent;

  TPollObject = class
  private
    FFds: TIntArray;
    FEvents: TIntArray;
    function FindFd(Fd: Integer): Integer;
  public
    constructor Create;
    procedure RegisterFd(Fd: Integer;
      EventMask: Integer);
    procedure Modify(Fd: Integer; EventMask: Integer);
    procedure Unregister(Fd: Integer);
    function Poll(TimeoutMs: Integer = -1): TPollEventArray;
  end;

function SelectFds(const ReadFds, WriteFds,
  ExceptFds: array of Integer;
  Timeout: Double; HasTimeout: Boolean;
  out RList, WList, XList: TIntArray): Boolean;

implementation

uses
  BaseUnix, UnixType;

const
  EINTRC = 4; { EINTR on Linux and Darwin }

function FileObjToFd(Fd: Integer): Integer;
begin
  if Fd < 0 then
    raise ESelectorValueError.Create(Format(
      'Invalid file descriptor: %d', [Fd]));
  Result := Fd;
end;

procedure CheckEvents(Events: Integer);
begin
  if (Events = 0) or
    ((Events and (not (EVENT_READ or EVENT_WRITE))) <> 0) then
    raise ESelectorValueError.Create(Format(
      'Invalid events: %s', [IntToStr(Events)]));
end;

constructor TPollSelector.Create;
begin
  inherited Create;
  FMap := nil;
  FClosed := False;
end;

function TPollSelector.FindFd(Fd: Integer): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(FMap) do
    if FMap[I].Fd = Fd then
      Exit(I);
end;

function TPollSelector.PackedEvents(Events: Integer): Integer;
begin
  Result := 0;
  if (Events and EVENT_READ) <> 0 then
    Result := Result or POLLIN;
  if (Events and EVENT_WRITE) <> 0 then
    Result := Result or POLLOUT;
end;

function TPollSelector.RegisterFd(Fd: Integer;
  Events: Integer; Data: Pointer): TSelectorKey;
begin
  CheckEvents(Events);
  Fd := FileObjToFd(Fd);
  if FindFd(Fd) >= 0 then
    raise ESelectorKeyError.Create(Format(
      '%d (FD %d) is already registered', [Fd, Fd]));
  Result.FileObj := Fd;
  Result.Fd := Fd;
  Result.Events := Events;
  Result.Data := Data;
  SetLength(FMap, Length(FMap) + 1);
  FMap[High(FMap)] := Result;
end;

function TPollSelector.Unregister(Fd: Integer): TSelectorKey;
var
  Idx, I: Integer;
begin
  Fd := FileObjToFd(Fd);
  Idx := FindFd(Fd);
  if Idx < 0 then
    raise ESelectorKeyError.Create(Format(
      '%d is not registered', [Fd]));
  Result := FMap[Idx];
  for I := Idx to High(FMap) - 1 do
    FMap[I] := FMap[I + 1];
  SetLength(FMap, Length(FMap) - 1);
end;

function TPollSelector.Modify(Fd: Integer;
  Events: Integer; Data: Pointer): TSelectorKey;
var
  Idx: Integer;
begin
  Fd := FileObjToFd(Fd);
  Idx := FindFd(Fd);
  if Idx < 0 then
    raise ESelectorKeyError.Create(Format(
      '%d is not registered', [Fd]));
  if Events <> FMap[Idx].Events then
  begin
    Unregister(Fd);
    Exit(RegisterFd(Fd, Events, Data));
  end;
  if Data <> FMap[Idx].Data then
  begin
    FMap[Idx].Data := Data;
    Result := FMap[Idx];
  end
  else
    Result := FMap[Idx];
end;

function TPollSelector.GetKey(Fd: Integer): TSelectorKey;
var
  Idx: Integer;
begin
  if FClosed then
    raise ESelectorError.Create('Selector is closed');
  Fd := FileObjToFd(Fd);
  Idx := FindFd(Fd);
  if Idx < 0 then
    raise ESelectorKeyError.Create(Format(
      '%d is not registered', [Fd]));
  Result := FMap[Idx];
end;

function TPollSelector.GetMap: TSelectorKeyArray;
begin
  if FClosed then
  begin
    Result := nil;
    Exit;
  end;
  Result := System.Copy(FMap);
end;

function TPollSelector.Count: Integer;
begin
  Result := Length(FMap);
end;

function PollFdArray(const Keys: TSelectorKeyArray;
  TimeoutMs: Integer): TPollEventArray;
var
  Fds: array of TPollFd;
  I, Rc: Integer;
begin
  Result := nil;
  SetLength(Fds, Length(Keys));
  for I := 0 to High(Keys) do
  begin
    Fds[I].fd := Keys[I].Fd;
    Fds[I].events := 0;
    if (Keys[I].Events and EVENT_READ) <> 0 then
      Fds[I].events := Fds[I].events or POLLIN;
    if (Keys[I].Events and EVENT_WRITE) <> 0 then
      Fds[I].events := Fds[I].events or POLLOUT;
    Fds[I].revents := 0;
  end;
  if Length(Fds) = 0 then
  begin
    { CPython poll with no fds still honours the timeout }
    if TimeoutMs > 0 then
      FpPoll(nil, 0, TimeoutMs);
    Exit;
  end;
  Rc := FpPoll(@Fds[0], Length(Fds), TimeoutMs);
  if Rc < 0 then
  begin
    if GetLastOSError = EINTRC then
      Exit;
    raise ESelectorOSError.Create(Format('[Errno %d] %s',
      [GetLastOSError, SysErrorMessage(GetLastOSError)]));
  end;
  for I := 0 to High(Fds) do
    if Fds[I].revents <> 0 then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)].Fd := Fds[I].fd;
      Result[High(Result)].Event := Fds[I].revents;
    end;
end;

function TimeoutMsOf(Seconds: Double): Integer;
begin
  if Seconds <= 0 then
    Exit(0);
  Result := Integer(Ceil(Seconds * 1000.0));
end;

function TPollSelector.SelectNow: TSelectorEventArray;
begin
  Result := SelectWithMs(0);
end;

function TPollSelector.SelectWait: TSelectorEventArray;
begin
  Result := SelectWithMs(-1);
end;

function TPollSelector.SelectTimeout(
  Seconds: Double): TSelectorEventArray;
begin
  Result := SelectWithMs(TimeoutMsOf(Seconds));
end;

function TPollSelector.SelectWithMs(
  TimeoutMs: Integer): TSelectorEventArray;
var
  Polled: TPollEventArray;
  I, Idx: Integer;
  Ev: Integer;
  Key: TSelectorKey;
begin
  Result := nil;
  Polled := PollFdArray(FMap, TimeoutMs);
  for I := 0 to High(Polled) do
  begin
    Idx := FindFd(Polled[I].Fd);
    if Idx < 0 then
      Continue;
    Key := FMap[Idx];
    Ev := 0;
    if (Polled[I].Event and (not POLLIN)) <> 0 then
      Ev := Ev or EVENT_WRITE;
    if (Polled[I].Event and (not POLLOUT)) <> 0 then
      Ev := Ev or EVENT_READ;
    Ev := Ev and Key.Events;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)].Key := Key;
    Result[High(Result)].Events := Ev;
  end;
end;

procedure TPollSelector.Close;
begin
  FMap := nil;
  FClosed := True;
end;

{ ---- select.poll object ---- }

constructor TPollObject.Create;
begin
  inherited Create;
  FFds := nil;
  FEvents := nil;
end;

function TPollObject.FindFd(Fd: Integer): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(FFds) do
    if FFds[I] = Fd then
      Exit(I);
end;

procedure TPollObject.RegisterFd(Fd: Integer;
  EventMask: Integer);
begin
  Fd := FileObjToFd(Fd);
  if FindFd(Fd) >= 0 then
    raise ESelectorOSError.Create('[Errno 22] Invalid argument');
  SetLength(FFds, Length(FFds) + 1);
  SetLength(FEvents, Length(FEvents) + 1);
  FFds[High(FFds)] := Fd;
  FEvents[High(FEvents)] := EventMask;
end;

procedure TPollObject.Modify(Fd: Integer;
  EventMask: Integer);
var
  Idx: Integer;
begin
  Fd := FileObjToFd(Fd);
  Idx := FindFd(Fd);
  if Idx < 0 then
    raise ESelectorKeyError.Create(Format(
      '%d is not registered', [Fd]));
  FEvents[Idx] := EventMask;
end;

procedure TPollObject.Unregister(Fd: Integer);
var
  Idx, I: Integer;
begin
  Fd := FileObjToFd(Fd);
  Idx := FindFd(Fd);
  if Idx < 0 then
    raise ESelectorKeyError.Create(Format(
      '%d is not registered', [Fd]));
  for I := Idx to High(FFds) - 1 do
  begin
    FFds[I] := FFds[I + 1];
    FEvents[I] := FEvents[I + 1];
  end;
  SetLength(FFds, Length(FFds) - 1);
  SetLength(FEvents, Length(FEvents) - 1);
end;

function TPollObject.Poll(TimeoutMs: Integer): TPollEventArray;
var
  Fds: array of TPollFd;
  Rc, J: Integer;
begin
  Result := nil;
  if Length(FFds) = 0 then
  begin
    if TimeoutMs > 0 then
      FpPoll(nil, 0, TimeoutMs);
    Exit;
  end;
  SetLength(Fds, Length(FFds));
  for J := 0 to High(FFds) do
  begin
    Fds[J].fd := FFds[J];
    Fds[J].events := FEvents[J];
    Fds[J].revents := 0;
  end;
  Rc := FpPoll(@Fds[0], Length(Fds), TimeoutMs);
  if Rc < 0 then
  begin
    if GetLastOSError = EINTRC then
      Exit;
    raise ESelectorOSError.Create(Format('[Errno %d] %s',
      [GetLastOSError, SysErrorMessage(GetLastOSError)]));
  end;
  for J := 0 to High(Fds) do
    if Fds[J].revents <> 0 then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)].Fd := Fds[J].fd;
      Result[High(Result)].Event := Fds[J].revents;
    end;
end;

{ ---- select() function over poll ---- }

function SelectFds(const ReadFds, WriteFds,
  ExceptFds: array of Integer;
  Timeout: Double; HasTimeout: Boolean;
  out RList, WList, XList: TIntArray): Boolean;
var
  AllFds: TIntArray;
  Fds: array of TPollFd;
  I, Rc, TimeoutMs, N: Integer;
  InRead, InWrite, InExcept: Boolean;

  function ContainsFd(const Arr: array of Integer;
    V: Integer): Boolean;
  var
    K: Integer;
  begin
    Result := False;
    for K := 0 to High(Arr) do
      if Arr[K] = V then
        Exit(True);
  end;

begin
  RList := nil;
  WList := nil;
  XList := nil;
  if HasTimeout and (Timeout < 0) then
    raise ESelectorValueError.Create(
      'timeout must be non-negative');
  TimeoutMs := -1;
  if HasTimeout then
    TimeoutMs := TimeoutMsOf(Timeout);
  AllFds := nil;
  for I := 0 to High(ReadFds) do
  begin
    SetLength(AllFds, Length(AllFds) + 1);
    AllFds[High(AllFds)] := ReadFds[I];
  end;
  for I := 0 to High(WriteFds) do
  begin
    SetLength(AllFds, Length(AllFds) + 1);
    AllFds[High(AllFds)] := WriteFds[I];
  end;
  for I := 0 to High(ExceptFds) do
  begin
    SetLength(AllFds, Length(AllFds) + 1);
    AllFds[High(AllFds)] := ExceptFds[I];
  end;
  N := Length(AllFds);
  SetLength(Fds, N);
  for I := 0 to N - 1 do
  begin
    Fds[I].fd := AllFds[I];
    Fds[I].events := 0;
    Fds[I].revents := 0;
  end;
  { merge masks for duplicate fds by scanning lists per fd }
  for I := 0 to N - 1 do
  begin
    if ContainsFd(ReadFds, AllFds[I]) then
      Fds[I].events := Fds[I].events or POLLIN;
    if ContainsFd(WriteFds, AllFds[I]) then
      Fds[I].events := Fds[I].events or POLLOUT;
    if ContainsFd(ExceptFds, AllFds[I]) then
      Fds[I].events := Fds[I].events or POLLPRI;
  end;
  if N = 0 then
  begin
    if TimeoutMs > 0 then
      FpPoll(nil, 0, TimeoutMs);
    Result := True;
    Exit;
  end;
  Rc := FpPoll(@Fds[0], N, TimeoutMs);
  if Rc < 0 then
  begin
    if GetLastOSError = EINTRC then
    begin
      Result := False;
      Exit;
    end;
    raise ESelectorOSError.Create(Format('[Errno %d] %s',
      [GetLastOSError, SysErrorMessage(GetLastOSError)]));
  end;
  for I := 0 to N - 1 do
  begin
    InRead := ContainsFd(ReadFds, AllFds[I]) and
      ((Fds[I].revents and (POLLIN or POLLHUP or POLLERR)) <> 0);
    InWrite := ContainsFd(WriteFds, AllFds[I]) and
      ((Fds[I].revents and (POLLOUT or POLLHUP or POLLERR)) <> 0);
    InExcept := ContainsFd(ExceptFds, AllFds[I]) and
      ((Fds[I].revents and POLLPRI) <> 0);
    if InRead then
    begin
      SetLength(RList, Length(RList) + 1);
      RList[High(RList)] := AllFds[I];
    end;
    if InWrite then
    begin
      SetLength(WList, Length(WList) + 1);
      WList[High(WList)] := AllFds[I];
    end;
    if InExcept then
    begin
      SetLength(XList, Length(XList) + 1);
      XList[High(XList)] := AllFds[I];
    end;
  end;
  Result := True;
end;

end.
