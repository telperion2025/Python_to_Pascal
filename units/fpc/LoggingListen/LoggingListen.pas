unit LoggingListen;

{ LoggingListen - listen and stopListening of Python's logging.config: a
  server that takes new settings for logging over a socket.

  Translated from CPython 3.12.13 Lib/logging/config.py (listen, with
  ConfigStreamHandler, ConfigSocketReceiver and Server, and stopListening).
  See NOTICE.md for attribution and the change summary (PSF-2.0; full license
  text in LICENSE-PSF.txt).

    Server := LoggingListen.Listen(9030);
    Server.Start;
    ...
    LoggingListen.StopListening;
    Server.Join;
    Server.Free;

  A client connects and sends the length of the settings in four bytes, the
  highest first, and then the settings: a JSON object for dictConfig, or an
  ini file for fileConfig. As in Python, the server listens on localhost
  only; what a configuration may name is what the program has registered with
  LoggingConfig. Give Listen a Verify function if other users of the machine
  can connect.

  Adaptations:
    - Listen gives a TConfigServer, a thread of Threading that is not
      started. The caller frees it, after StopListening and Join.
    - Verify returns False where the function of Python returns None.
    - Python prints the traceback of settings that cannot be used. Here the
      errors go to PrintError without the lines of the calls: first the one
      of dictConfig, then the one of fileConfig.
    - If the client goes away before all bytes have come, Python reads
      nothing for ever; here this ends the request, and nothing changes. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, LoggingConfig, SocketServer, Threading;

type
  { gets the bytes that came; False throws them away. Verified is what the
    configuration is made from, which may be other bytes: the text after a
    signature, for example. }
  TVerifyFunc = function(const Data: TByteArray; out Verified: TByteArray):
    Boolean of object;

  TPrintErrorProc = procedure(const Text: string);

  { listen.ConfigStreamHandler }
  TConfigStreamHandler = class(TStreamRequestHandler)
  private
    procedure Apply(const Text: string);
  public
    procedure Handle; override;
  end;

  { listen.ConfigSocketReceiver }
  TConfigSocketReceiver = class(TThreadingTCPServer)
  private
    FAbort: Boolean;
    FReady: TThrEvent;
    FVerify: TVerifyFunc;
  protected
    procedure InitAttributes; override;
    procedure PrintError(const Line: string); override;
  public
    constructor CreateReceiver(const Host: string; Port: Integer;
      Ready: TThrEvent; Verify: TVerifyFunc);
    procedure ServeUntilStopped;
    { set when the server listens, and after each request }
    property Ready: TThrEvent read FReady;
    property Verify: TVerifyFunc read FVerify;
  end;

  { listen.Server: the thread }
  TConfigServer = class(TThrThread)
  private
    FPort: Integer;
    FReady: TThrEvent;
    FVerify: TVerifyFunc;
  protected
    function PyClassName: string; override;
  public
    constructor CreateServer(APort: Integer; AVerify: TVerifyFunc);
    destructor Destroy; override;
    procedure Run; override;
    { with port 0 the system chooses one; it is known once Ready is set }
    property Port: Integer read FPort;
    property Ready: TThrEvent read FReady;
  end;

var
  { where errors go; nil is the standard error stream }
  PrintError: TPrintErrorProc = nil;

{ Start up a socket server on the port, and listen for new configurations.
  The result is a thread: call its Start. }
function Listen(Port: Integer = DEFAULT_LOGGING_CONFIG_PORT;
  Verify: TVerifyFunc = nil): TConfigServer;
{ Stop the server that was made by Listen. Its thread ends within a second. }
procedure StopListening;

implementation

uses
  PyErrors, Json, Logging, Codecs;

const
  DuringHandling = #10'During handling of the above exception, another ' +
    'exception occurred:'#10#10;
  DirectCause = #10'The above exception was the direct cause of the ' +
    'following exception:'#10#10;

type
  { so that the server prints the name that Python has }
  EListenDecodeError = class(EPyUnicodeError)
  public
    function PyName: string; override;
  end;

var
  { _listener, and the lock for it }
  Listener: TConfigSocketReceiver = nil;
  ListenerLock: TRTLCriticalSection;

function EListenDecodeError.PyName: string;
begin
  Result := 'UnicodeDecodeError';
end;

{ chunk.decode('utf-8') }
function DecodeText(const Data: TByteArray): string;
begin
  try
    Result := Codecs.CodecDecodeBytes(Data, 'utf-8');
  except
    on E: ECodecsUnicodeDecodeError do
      { DOWNPORT: raise -> error code }
      raise EListenDecodeError.Create(E.Message);
  end;
end;

procedure WriteError(const Text: string);
begin
  if Assigned(PrintError) then
    PrintError(Text)
  else
  begin
    { one write, so that the lines of two threads do not mix }
    Write(ErrOutput, Text);
    Flush(ErrOutput);
  end;
end;

{ an error with its causes, the first one on top }
function ErrorText(E: Exception): string;
begin
  if E is EJsonError then
    Result := 'JSONDecodeError'
  else
    Result := Logging.LogPyTypeOf(E);
  if E.Message <> '' then
    Result := Result + ': ' + E.Message;
  Result := Result + #10;
  if (E is ELoggingError) and (ELoggingError(E).Cause <> nil) then
    Result := ErrorText(ELoggingError(E).Cause) + DirectCause + Result;
end;

{ ---- a request ---- }

procedure TConfigStreamHandler.Apply(const Text: string);
var
  First: string;
  D: TJsonValue;
begin
  First := '';
  try
    D := Json.JsonParse(Text);
    if D.Kind <> jkObject then
      { DOWNPORT: raise -> error code }
      raise ELoggingError.CreatePy('AssertionError', '');
    LoggingConfig.LogDictConfig(D);
    Exit;
  except
    on E: Exception do
      First := ErrorText(E);
  end;
  { no JSON object that can be used, so it is a file for fileConfig }
  try
    LoggingConfig.LogFileConfigText(Text, nil, nil);
  except
    on E: Exception do
      WriteError(First + DuringHandling + ErrorText(E));
  end;
end;

procedure TConfigStreamHandler.Handle;
var
  Receiver: TConfigSocketReceiver;
  Head, Data, Part, Checked: TByteArray;
  Size: Int64;
  Old: SizeInt;
begin
  Receiver := Server as TConfigSocketReceiver;
  try
    Head := Connection.Recv(4);
    if Length(Head) <> 4 then
      Exit;
    { struct.unpack('>L') }
    Size := (Int64(Head[0]) shl 24) or (Int64(Head[1]) shl 16) or
      (Int64(Head[2]) shl 8) or Head[3];
    Data := nil;
    while Length(Data) < Size do
    begin
      Part := Connection.Recv(Size - Length(Data));
      { the client is gone }
      if Part = nil then
        Exit;
      Old := Length(Data);
      SetLength(Data, Old + Length(Part));
      Move(Part[0], Data[Old], Length(Part));
    end;
    if Assigned(Receiver.Verify) then
    begin
      if Receiver.Verify(Data, Checked) then
        Apply(DecodeText(Checked));
    end
    else
      Apply(DecodeText(Data));
    if Receiver.Ready <> nil then
      Receiver.Ready.SetEvent;
  except
    on E: EPyConnectionResetError do
      { the client has closed the connection in a hurry }
      Exit;
  end;
end;

{ ---- the server ---- }

procedure TConfigSocketReceiver.InitAttributes;
begin
  inherited InitAttributes;
  AllowReuseAddress := True;
end;

procedure TConfigSocketReceiver.PrintError(const Line: string);
begin
  WriteError(Line + LineEnding);
end;

constructor TConfigSocketReceiver.CreateReceiver(const Host: string;
  Port: Integer; Ready: TThrEvent; Verify: TVerifyFunc);
begin
  inherited Create(Host, Port, TConfigStreamHandler);
  { after this time HandleRequest comes back, to look at FAbort }
  Timeout := 1;
  FReady := Ready;
  FVerify := Verify;
end;

procedure TConfigSocketReceiver.ServeUntilStopped;
var
  Stop: Boolean;
begin
  repeat
    HandleRequest;
    EnterCriticalSection(ListenerLock);
    Stop := FAbort;
    LeaveCriticalSection(ListenerLock);
  until Stop;
  ServerClose;
end;

{ ---- the thread ---- }

constructor TConfigServer.CreateServer(APort: Integer; AVerify: TVerifyFunc);
begin
  inherited Create;
  FPort := APort;
  FVerify := AVerify;
  FReady := TThrEvent.Create;
end;

destructor TConfigServer.Destroy;
begin
  FreeAndNil(FReady);
  inherited Destroy;
end;

function TConfigServer.PyClassName: string;
begin
  Result := 'Server';
end;

procedure TConfigServer.Run;
var
  Receiver: TConfigSocketReceiver;
begin
  Receiver := TConfigSocketReceiver.CreateReceiver('localhost', FPort,
    FReady, FVerify);
  try
    if FPort = 0 then
      FPort := Receiver.ServerAddress.Port;
    { before Ready, so that StopListening finds it }
    EnterCriticalSection(ListenerLock);
    Listener := Receiver;
    LeaveCriticalSection(ListenerLock);
    FReady.SetEvent;
    Receiver.ServeUntilStopped;
  finally
    { StopListening must not find an object that is gone }
    EnterCriticalSection(ListenerLock);
    if Listener = Receiver then
      Listener := nil;
    LeaveCriticalSection(ListenerLock);
    Receiver.Free;
  end;
end;

function Listen(Port: Integer; Verify: TVerifyFunc): TConfigServer;
begin
  Result := TConfigServer.CreateServer(Port, Verify);
end;

procedure StopListening;
begin
  EnterCriticalSection(ListenerLock);
  try
    if Listener <> nil then
    begin
      Listener.FAbort := True;
      Listener := nil;
    end;
  finally
    LeaveCriticalSection(ListenerLock);
  end;
end;

initialization
  InitCriticalSection(ListenerLock);

finalization
  DoneCriticalSection(ListenerLock);

end.
