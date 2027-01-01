{ streams.py }

type
  TStreamReader = class;
  TStreamWriter = class;

  { FlowControlMixin }
  TFlowProtocol = class(TAsyncProtocol)
  private
    FLoop: TAsyncLoop;
    FPaused, FLost: Boolean;
    FDrainWaiters: TAsyncFutureArray;
    procedure DrainHelper;
  protected
    { what wait_closed() waits for; nil for None }
    function CloseWaiter(Writer: TStreamWriter): IAsyncFuture; virtual;
    { this is the protocol of a server }
    function IsServer: Boolean; virtual;
    procedure ReplaceWriter(const Transport: IAsyncTransport;
      const Writer: IAsyncStreamWriter); virtual;
  public
    constructor CreateFlow(ALoop: TAsyncLoop);
    procedure PauseWriting; override;
    procedure ResumeWriting; override;
    procedure ConnectionLost(const Exc: IAsyncExc); override;
  end;

  { client_connected_cb and its task }
  { the function that the server calls for each client }
  TClientCallback = class(TInterfacedObject)
    Method: TAsyncClientConnected;
    Nested: TAsyncClientConnectedNested;
    procedure Call(const Reader: IAsyncStreamReader;
      const Writer: IAsyncStreamWriter);
  end;

  { the coroutine that runs it for one client }
  TClientJob = class(TInterfacedObject)
    Callback: TClientCallback;
    Keep: IInterface;
    Reader: IAsyncStreamReader;
    Writer: IAsyncStreamWriter;
    Transport: IAsyncTransport;
    Loop: TAsyncLoop;
    procedure Run;
    procedure Finished(const Fut: IAsyncFuture);
  end;

  StreamReaderProtocol = class(TFlowProtocol)
  private
    { a weak reference that the reader clears }
    FReader: TStreamReader;
    { until the callback has it }
    FStrongReader: IAsyncStreamReader;
    FCallback: TClientCallback;
    FCallbackKeep: IInterface;
    FTransport: IAsyncTransport;
    { of a server, or after StartTls: open as long as the connection }
    FWriter: IAsyncStreamWriter;
    FOverSsl: Boolean;
    { done when the connection has ended }
    FClosed: IAsyncFuture;
  protected
    function CloseWaiter(Writer: TStreamWriter): IAsyncFuture; override;
    function IsServer: Boolean; override;
    procedure ReplaceWriter(const Transport: IAsyncTransport;
      const Writer: IAsyncStreamWriter); override;
  public
    constructor CreateFor(const Reader: IAsyncStreamReader;
      ACallback: TClientCallback; ALoop: TAsyncLoop);
    destructor Destroy; override;
    function Repr: string; override;
    procedure ConnectionMade(const Transport: IAsyncTransport); override;
    procedure ConnectionLost(const Exc: IAsyncExc); override;
    procedure DataReceived(const Data: RawByteString); override;
    function EofReceived: Boolean; override;
    procedure Abandoned; override;
  end;

  TStreamReader = class(TInterfacedObject, IAsyncStreamReader)
  private
    FLoop: TAsyncLoop;
    FLimit: Integer;
    FBuffer: TByteQueue;
    FEof, FPaused: Boolean;
    FWaiter: IAsyncFuture;
    FExc: IAsyncExc;
    FTransport: IAsyncTransport;
    { cleared by the other side when it goes away first }
    FOwner: StreamReaderProtocol;
    procedure WakeupWaiter;
    procedure MaybeResumeTransport;
    procedure WaitForData(const Name: string);
    procedure CheckExc;
  public
    constructor Create(ALimit: Integer; ALoop: TAsyncLoop);
    destructor Destroy; override;
    function Repr: string;
    function GetExc: IAsyncExc;
    procedure SetExc(const Exc: IAsyncExc);
    procedure SetTransport(const Transport: IAsyncTransport);
    procedure FeedData(const Data: RawByteString);
    procedure FeedEof;
    function AtEof: Boolean;
    function Read(N: Int64 = -1): RawByteString;
    function ReadLine: RawByteString;
    function ReadExactly(N: Int64): RawByteString;
    function ReadUntil(const Separator: RawByteString = #10): RawByteString;
    function Next(out Line: RawByteString): Boolean;
  end;

  TStreamWriter = class(TInterfacedObject, IAsyncStreamWriter)
  private
    FTransport: IAsyncTransport;
    { the same object as FKeep, but as a class }
    FProtocol: TFlowProtocol;
    FKeep: IAsyncProtocol;
    FReader: IAsyncStreamReader;
    FRef: IAsyncLoopRef;
  public
    constructor Create(const ATransport: IAsyncTransport;
      const AProtocol: IAsyncProtocol; const AReader: IAsyncStreamReader;
      ALoop: TAsyncLoop);
    destructor Destroy; override;
    function Repr: string;
    function GetTransport: IAsyncTransport;
    procedure Write(const Data: RawByteString);
    procedure WriteLines(const Data: array of RawByteString);
    procedure WriteEof;
    function CanWriteEof: Boolean;
    procedure Close;
    function IsClosing: Boolean;
    procedure WaitClosed;
    procedure Drain;
    procedure StartTls(Context: TSSLContext;
      const ServerHostname: string = '';
      HandshakeTimeout: Double = ASYNC_NONE;
      ShutdownTimeout: Double = ASYNC_NONE);
  end;

procedure AssertionError(const Text: string);
begin
  raise EPyAssertionError.Create(Text);
end;

{ ---- TFlowProtocol ---- }

constructor TFlowProtocol.CreateFlow(ALoop: TAsyncLoop);
begin
  inherited Create;
  FLoop := ALoop;
  if ALoop = nil then
    FLoop := AsyncGetEventLoop;
end;

procedure TFlowProtocol.PauseWriting;
begin
  { the transport never calls it twice in a row }
  if FPaused then
    AssertionError('');
  FPaused := True;
  if FLoop.Debug then
    LogDebug(Repr + ' pauses writing');
end;

procedure TFlowProtocol.ResumeWriting;
var
  I: Integer;
begin
  if not FPaused then
    AssertionError('');
  FPaused := False;
  if FLoop.Debug then
    LogDebug(Repr + ' resumes writing');
  { wake all coroutines that wait in Drain }
  for I := 0 to High(FDrainWaiters) do
    if not FDrainWaiters[I].Done then
      FDrainWaiters[I].SetResult(JsonNull);
end;

procedure TFlowProtocol.ConnectionLost(const Exc: IAsyncExc);
var
  I: Integer;
begin
  FLost := True;
  { nobody can be waiting }
  if not FPaused then
    Exit;
  for I := 0 to High(FDrainWaiters) do
    if not FDrainWaiters[I].Done then
      { a normal end is no error for them }
      if Exc = nil then
        FDrainWaiters[I].SetResult(JsonNull)
      else
        FDrainWaiters[I].SetExc(Exc);
end;

procedure TFlowProtocol.DrainHelper;
var
  Waiter: IAsyncFuture;
  Keep: IAsyncProtocol;
  I: Integer;
begin
  { what was written will never arrive }
  if FLost then
    raise EPyConnectionResetError.Create('Connection lost');
  { there is room, so do not wait }
  if not FPaused then
    Exit;
  { the caller may be the only one that holds this object }
  Keep := Self;
  Waiter := FLoop.CreateFuture;
  SetLength(FDrainWaiters, Length(FDrainWaiters) + 1);
  FDrainWaiters[High(FDrainWaiters)] := Waiter;
  try
    Await(Waiter);
  finally
    { also when the coroutine was cancelled }
    for I := High(FDrainWaiters) downto 0 do
      if FDrainWaiters[I] = Waiter then
        Delete(FDrainWaiters, I, 1);
  end;
  Keep := nil;
end;

{$PUSH}{$WARN 5024 OFF}
function TFlowProtocol.CloseWaiter(Writer: TStreamWriter): IAsyncFuture;
begin
  Result := nil;
  { the two classes of protocols override it }
  NotImplemented;
end;

procedure TFlowProtocol.ReplaceWriter(const Transport: IAsyncTransport;
  const Writer: IAsyncStreamWriter);
begin
  NotImplemented;
end;
{$POP}

function TFlowProtocol.IsServer: Boolean;
begin
  Result := False;
end;

{ ---- the callback of a server ---- }

procedure TClientCallback.Call(const Reader: IAsyncStreamReader;
  const Writer: IAsyncStreamWriter);
begin
  { one of the two was given }
  if Assigned(Method) then
    Method(Reader, Writer)
  else
    Nested(Reader, Writer);
end;

procedure TClientJob.Run;
var
  R: IAsyncStreamReader;
  W: IAsyncStreamWriter;
begin
  { the job lets go, so that the streams end with the callback }
  R := Reader;
  W := Writer;
  Reader := nil;
  Writer := nil;
  Callback.Call(R, W);
end;

procedure TClientJob.Finished(const Fut: IAsyncFuture);
var
  Context: TAsyncErrorContext;
  T: IAsyncTransport;
begin
  T := Transport;
  Transport := nil;
  { the server was closed }
  if Fut.Cancelled then
  begin
    T.Close;
    Exit;
  end;
  { a normal end leaves the transport to the callback }
  if Fut.GetException = nil then
    Exit;
  Context := AsyncErrorContext('Unhandled exception in client_connected_cb',
    Fut.GetException);
  AsyncAddText(Context, 'transport', T.Repr);
  Loop.CallExceptionHandler(Context);
  T.Close;
end;

{ ---- StreamReaderProtocol ---- }

constructor StreamReaderProtocol.CreateFor(const Reader: IAsyncStreamReader;
  ACallback: TClientCallback; ALoop: TAsyncLoop);
begin
  inherited CreateFlow(ALoop);
  if Reader <> nil then
  begin
    FReader := Reader as TStreamReader;
    FReader.FOwner := Self;
  end;
  FCallback := ACallback;
  FCallbackKeep := ACallback;
  { for a client the program holds the reader itself }
  if ACallback <> nil then
    FStrongReader := Reader;
  FClosed := FLoop.CreateFuture;
end;

function StreamReaderProtocol.Repr: string;
begin
  Result := ObjectRepr('asyncio.streams.StreamReaderProtocol', Self);
end;

destructor StreamReaderProtocol.Destroy;
begin
  if FReader <> nil then
    FReader.FOwner := nil;
  { nobody may ever ask for it, so do not log the error }
  if FClosed <> nil then
    FClosed.Impl.LogTraceback := False;
  inherited Destroy;
end;

function StreamReaderProtocol.CloseWaiter(Writer: TStreamWriter):
  IAsyncFuture;
begin
  Result := FClosed;
end;

function StreamReaderProtocol.IsServer: Boolean;
begin
  { only a server has a callback }
  Result := FCallback <> nil;
end;

procedure StreamReaderProtocol.ReplaceWriter(
  const Transport: IAsyncTransport; const Writer: IAsyncStreamWriter);
begin
  FWriter := Writer;
  FTransport := Transport;
  { TLS cannot stay half open }
  FOverSsl := Transport.SslContext <> nil;
end;

procedure StreamReaderProtocol.ConnectionMade(
  const Transport: IAsyncTransport);
var
  Job: TClientJob;
  Keep: IInterface;
  Fn: TAsyncFn;
  Task: IAsyncTask;
begin
  FTransport := Transport;
  if FReader <> nil then
    FReader.SetTransport(Transport);
  FOverSsl := Transport.SslContext <> nil;
  { a client: the caller has its streams already }
  if FCallback = nil then
    Exit;
  Job := TClientJob.Create;
  Keep := Job;
  Job.Callback := FCallback;
  Job.Keep := FCallback;
  Job.Reader := FStrongReader;
  { the callback gets a reader and a writer }
  FWriter := TStreamWriter.Create(Transport, Self, FStrongReader, FLoop);
  Job.Writer := FWriter;
  Job.Transport := Transport;
  Job.Loop := FLoop;
  { from now on the callback holds it }
  FStrongReader := nil;
  Fn := AsyncFn(@Job.Run, 'client_connected_cb');
  Fn.Keep := Keep;
  Task := FLoop.CreateTask(Coro(Fn));
  Task.AddCallable(TAsyncMethodCallable.Create(@Job.Finished,
    'StreamReaderProtocol.connection_made.<locals>.callback', Keep));
end;

procedure StreamReaderProtocol.ConnectionLost(const Exc: IAsyncExc);
var
  Writer: IAsyncStreamWriter;
begin
  { let the reader end, or give it the error }
  if FReader <> nil then
    if Exc = nil then
      FReader.FeedEof
    else
      FReader.SetExc(Exc);
  { wake WaitClosed }
  if not FClosed.Done then
    if Exc = nil then
      FClosed.SetResult(JsonNull)
    else
      FClosed.SetExc(Exc);
  inherited ConnectionLost(Exc);
  { the reader may live on with the bytes it has }
  if FReader <> nil then
    FReader.FOwner := nil;
  FReader := nil;
  FStrongReader := nil;
  FTransport := nil;
  { the writer may hold the last reference to this object }
  Writer := FWriter;
  FWriter := nil;
  Writer := nil;
end;

procedure StreamReaderProtocol.DataReceived(const Data: RawByteString);
begin
  { the program has dropped the reader, so the bytes go too }
  if FReader <> nil then
    FReader.FeedData(Data);
end;

function StreamReaderProtocol.EofReceived: Boolean;
begin
  if FReader <> nil then
    FReader.FeedEof;
  { True keeps the connection open for writing }
  Result := not FOverSsl;
end;

procedure StreamReaderProtocol.Abandoned;
var
  Writer: IAsyncStreamWriter;
begin
  Writer := FWriter;
  FWriter := nil;
  FTransport := nil;
  FStrongReader := nil;
  { Drain must not wait any more }
  FLost := True;
  if FReader <> nil then
    FReader.FTransport := nil;
end;

{ ---- StreamReader ---- }

constructor TStreamReader.Create(ALimit: Integer; ALoop: TAsyncLoop);
begin
  inherited Create;
  if ALimit <= 0 then
    raise EPyValueError.Create('Limit cannot be <= 0');
  FLimit := ALimit;
  FLoop := ALoop;
  if ALoop = nil then
    FLoop := AsyncGetEventLoop;
end;

destructor TStreamReader.Destroy;
begin
  { the protocol may live longer }
  if FOwner <> nil then
    FOwner.FReader := nil;
  inherited Destroy;
end;

function TStreamReader.Repr: string;
begin
  Result := '<StreamReader';
  if FBuffer.Count > 0 then
    Result := Result + ' ' + IntToStr(FBuffer.Count) + ' bytes';
  if FEof then
    Result := Result + ' eof';
  { only a limit that is not the usual one shows }
  if FLimit <> ASYNC_DEFAULT_LIMIT then
    Result := Result + ' limit=' + IntToStr(FLimit);
  if FWaiter <> nil then
    Result := Result + ' waiter=' + FWaiter.Repr;
  if FExc <> nil then
    Result := Result + ' exception=' + AsyncExcRepr(FExc.Exc);
  if FTransport <> nil then
    Result := Result + ' transport=' + FTransport.Repr;
  if FPaused then
    Result := Result + ' paused';
  Result := Result + '>';
end;

function TStreamReader.GetExc: IAsyncExc;
begin
  Result := FExc;
end;

procedure TStreamReader.SetExc(const Exc: IAsyncExc);
var
  W: IAsyncFuture;
begin
  { every later read raises it }
  FExc := Exc;
  W := FWaiter;
  FWaiter := nil;
  if (W <> nil) and not W.Cancelled then
    W.SetExc(Exc);
end;

procedure TStreamReader.WakeupWaiter;
var
  W: IAsyncFuture;
begin
  W := FWaiter;
  FWaiter := nil;
  if (W <> nil) and not W.Cancelled then
    W.SetResult(JsonNull);
end;

procedure TStreamReader.SetTransport(const Transport: IAsyncTransport);
begin
  { a reader belongs to one connection }
  if FTransport <> nil then
    AssertionError('Transport already set');
  FTransport := Transport;
end;

procedure TStreamReader.MaybeResumeTransport;
begin
  { low enough again, so let the transport go on }
  if FPaused and (FBuffer.Count <= FLimit) then
  begin
    FPaused := False;
    if FTransport <> nil then
      FTransport.ResumeReading;
  end;
end;

procedure TStreamReader.FeedEof;
begin
  { what is in the buffer can still be read }
  FEof := True;
  WakeupWaiter;
end;

function TStreamReader.AtEof: Boolean;
begin
  Result := FEof and (FBuffer.Count = 0);
end;

procedure TStreamReader.FeedData(const Data: RawByteString);
begin
  if FEof then
    { the transport stops at the end }
    AssertionError('feed_data after feed_eof');
  if Data = '' then
    Exit;
  QueueAdd(FBuffer, PByte(Data), Length(Data));
  WakeupWaiter;
  { twice the limit: slow the other side down }
  if (FTransport <> nil) and not FPaused and (FBuffer.Count >
    2 * Int64(FLimit)) then
    try
      FTransport.PauseReading;
      FPaused := True;
    except
      { a pipe that cannot pause, so do not ask again }
      on E: EPyNotImplementedError do
        FTransport := nil;
    end;
end;

procedure TStreamReader.WaitForData(const Name: string);
begin
  { two readers would steal bytes from each other }
  if FWaiter <> nil then
    raise EPyRuntimeError.Create(Name + '() called while another ' +
      'coroutine is already waiting for incoming data');
  if FEof then
    AssertionError('_wait_for_data after EOF');
  { stopped for lack of room, but more is needed now }
  if FPaused then
  begin
    FPaused := False;
    if FTransport <> nil then
      FTransport.ResumeReading;
  end;
  FWaiter := FLoop.CreateFuture;
  try
    Await(FWaiter);
  finally
    { cleared in any case, also after a cancellation }
    FWaiter := nil;
  end;
end;

procedure TStreamReader.CheckExc;
begin
  if FExc <> nil then
    FExc.RaiseIt;
end;

function TStreamReader.ReadLine: RawByteString;
var
  Consumed: Int64;
  Msg: string;
  Keep: IAsyncStreamReader;
begin
  Keep := Self;
  try
    Exit(ReadUntil(#10));
  except
    { the last line has no end }
    on E: EAsyncIncompleteReadError do
      Exit(E.Partial);
    on E: EAsyncLimitOverrunError do
    begin
      Consumed := E.Consumed;
      Msg := E.Message;
    end;
  end;
  { the end of the line is there: drop the whole line }
  if (Consumed < FBuffer.Count) and (QueuePtr(FBuffer)[Consumed] = 10) then
    QueueSkip(FBuffer, Consumed + 1)
  else
    { too long, and the end is not in sight: drop it all }
    QueueClear(FBuffer);
  MaybeResumeTransport;
  Keep := nil;
  raise EPyValueError.Create(Msg);
end;

{ the place of Sep from Start on, or -1 }
function QueueFind(const Q: TByteQueue; const Sep: RawByteString;
  Start: SizeInt): SizeInt;
var
  P: PByte;
  I: SizeInt;
begin
  P := QueuePtr(Q);
  Result := Start;
  while Result + Length(Sep) <= Q.Count do
  begin
    { look for the first byte, then compare the rest }
    I := IndexByte(P[Result], Q.Count - Length(Sep) + 1 - Result,
      Byte(Sep[1]));
    if I < 0 then
      Break;
    Inc(Result, I);
    if CompareByte(P[Result], Sep[1], Length(Sep)) = 0 then
      Exit;
    Inc(Result);
  end;
  { not found }
  Result := -1;
end;

function TStreamReader.ReadUntil(const Separator: RawByteString):
  RawByteString;
var
  Offset, Place: SizeInt;
  Keep: IAsyncStreamReader;
begin
  if Separator = '' then
    raise EPyValueError.Create(
      'Separator should be at least one-byte string');
  CheckExc;
  Keep := Self;
  { the part before this was searched already }
  Offset := 0;
  while True do
  begin
    if FBuffer.Count - Offset >= Length(Separator) then
    begin
      Place := QueueFind(FBuffer, Separator, Offset);
      if Place >= 0 then
        Break;
      { the separator may begin in the last bytes }
      Offset := FBuffer.Count + 1 - Length(Separator);
      if Offset > FLimit then
        raise EAsyncLimitOverrunError.CreateLimit('Separator is not found, ' +
          'and chunk exceed the limit', Offset);
    end;
    if FEof then
      { the exception holds what was there }
      raise EAsyncIncompleteReadError.CreateRead(QueueTake(FBuffer,
        FBuffer.Count), -1);
    WaitForData('readuntil');
  end;
  { the bytes stay, so that the caller can read them in another way }
  if Place > FLimit then
    raise EAsyncLimitOverrunError.CreateLimit('Separator is found, but ' +
      'chunk is longer than limit', Place);
  Result := QueueTake(FBuffer, Place + Length(Separator));
  MaybeResumeTransport;
  Keep := nil;
end;

function TStreamReader.Read(N: Int64): RawByteString;
var
  Block: RawByteString;
  All: TByteQueue;
  Keep: IAsyncStreamReader;
begin
  CheckExc;
  Result := '';
  if N = 0 then
    Exit;
  Keep := Self;
  if N < 0 then
  { until the end, in pieces }
  begin
    All := Default(TByteQueue);
    while True do
    begin
      Block := Read(FLimit);
      { the end }
      if Block = '' then
        Break;
      QueueAdd(All, PByte(Block), Length(Block));
    end;
    Exit(QueueTake(All, All.Count));
  end;
  { wait only when there is nothing at all }
  if (FBuffer.Count = 0) and not FEof then
    WaitForData('read');
  { at most N, often fewer }
  Result := QueueTake(FBuffer, N);
  MaybeResumeTransport;
  Keep := nil;
end;

function TStreamReader.ReadExactly(N: Int64): RawByteString;
var
  Keep: IAsyncStreamReader;
begin
  if N < 0 then
    raise EPyValueError.Create(
      'readexactly size can not be less than zero');
  CheckExc;
  Result := '';
  if N = 0 then
    Exit;
  Keep := Self;
  while FBuffer.Count < N do
  begin
    { the exception holds what was there }
    if FEof then
      raise EAsyncIncompleteReadError.CreateRead(QueueTake(FBuffer,
        FBuffer.Count), N);
    WaitForData('readexactly');
  end;
  Result := QueueTake(FBuffer, N);
  MaybeResumeTransport;
  Keep := nil;
end;

function TStreamReader.Next(out Line: RawByteString): Boolean;
begin
  Line := ReadLine;
  { an empty line still has its end, so empty means the end }
  Result := Line <> '';
end;

{ ---- StreamWriter ---- }

constructor TStreamWriter.Create(const ATransport: IAsyncTransport;
  const AProtocol: IAsyncProtocol; const AReader: IAsyncStreamReader;
  ALoop: TAsyncLoop);
begin
  inherited Create;
  FTransport := ATransport;
  FKeep := AProtocol;
  FProtocol := AProtocol.Impl as TFlowProtocol;
  FReader := AReader;
  FRef := ALoop.Ref;
end;

destructor TStreamWriter.Destroy;
begin
  if FTransport <> nil then
    if FTransport.Impl.FAbandoned then
    begin
      { it was open when the loop went away }
      if not FTransport.Impl.FWarned then
        WarnUnclosed('loop is closed');
      FTransport.Impl.FWarned := True;
    end
    { a writer that is dropped closes its connection }
    else if (FRef <> nil) and (FRef.Loop <> nil) and
      not FTransport.IsClosing then
      if FRef.Loop.IsClosed then
        WarnUnclosed('loop is closed')
      else
      begin
        Close;
        WarnUnclosed('unclosed ' + Repr);
      end;
  inherited Destroy;
end;

function TStreamWriter.Repr: string;
begin
  Result := '<StreamWriter transport=' + FTransport.Repr;
  if FReader <> nil then
    Result := Result + ' reader=' + FReader.Repr;
  Result := Result + '>';
end;

function TStreamWriter.GetTransport: IAsyncTransport;
begin
  Result := FTransport;
end;

procedure TStreamWriter.Write(const Data: RawByteString);
begin
  FTransport.Write(Data);
end;

procedure TStreamWriter.WriteLines(const Data: array of RawByteString);
begin
  FTransport.WriteLines(Data);
end;

procedure TStreamWriter.WriteEof;
begin
  FTransport.WriteEof;
end;

function TStreamWriter.CanWriteEof: Boolean;
begin
  Result := FTransport.CanWriteEof;
end;

procedure TStreamWriter.Close;
begin
  FTransport.Close;
end;

function TStreamWriter.IsClosing: Boolean;
begin
  Result := FTransport.IsClosing;
end;

procedure TStreamWriter.WaitClosed;
var
  Fut: IAsyncFuture;
  Keep: IAsyncProtocol;
begin
  { the caller may drop the writer in the meantime }
  Keep := FKeep;
  Fut := FProtocol.CloseWaiter(Self);
  if Fut <> nil then
    Await(Fut);
  Keep := nil;
end;

procedure TStreamWriter.Drain;
var
  Exc: IAsyncExc;
begin
  { an error while reading shows here too }
  if FReader <> nil then
  begin
    Exc := FReader.GetExc;
    if Exc <> nil then
      Exc.RaiseIt;
  end;
  { let the loop run once, so that a lost connection is noticed }
  if FTransport.IsClosing then
    AsyncSleep(0);
  FProtocol.DrainHelper;
end;

procedure TStreamWriter.StartTls(Context: TSSLContext;
  const ServerHostname: string; HandshakeTimeout: Double;
  ShutdownTimeout: Double);
begin
  { all that was written so far goes out without TLS }
  Drain;
  FTransport := TAsyncNetLoop(FRef.Loop).StartTls(FTransport, FKeep, Context,
    FProtocol.IsServer, ServerHostname, HandshakeTimeout, ShutdownTimeout);
  { the protocol talks to the new transport from now on }
  FProtocol.ReplaceWriter(FTransport, Self);
end;

{ ---- functions ---- }

function AsyncStreamReader(Limit: Integer; Loop: TAsyncLoop):
  IAsyncStreamReader;
begin
  Result := TStreamReader.Create(Limit, Loop);
end;

function AsyncStreamProtocol(const Reader: IAsyncStreamReader;
  Loop: TAsyncLoop): IAsyncProtocol;
begin
  Result := StreamReaderProtocol.CreateFor(Reader, nil, Loop);
end;

function AsyncStreamWriter(const Transport: IAsyncTransport;
  const Protocol: IAsyncProtocol; const Reader: IAsyncStreamReader;
  Loop: TAsyncLoop): IAsyncStreamWriter;
begin
  Result := TStreamWriter.Create(Transport, Protocol, Reader, Loop);
end;

procedure AsyncOpenConnection(const Host: string; Port: Integer;
  out Reader: IAsyncStreamReader; out Writer: IAsyncStreamWriter);
begin
  AsyncOpenConnection(Host, Port, AsyncOptions, Reader, Writer);
end;

procedure AsyncOpenConnection(const Host: string; Port: Integer;
  const Opt: TAsyncNetOptions; out Reader: IAsyncStreamReader;
  out Writer: IAsyncStreamWriter);
var
  Loop: TAsyncNetLoop;
  Transport: IAsyncTransport;
  Protocol, Same: IAsyncProtocol;
begin
  Writer := nil;
  Loop := AsyncNetLoop;
  Reader := AsyncStreamReader(Opt.Limit, Loop);
  Protocol := AsyncStreamProtocol(Reader, Loop);
  { the protocol exists already, so the factory gives the same one }
  Loop.CreateConnection(FixedFactory(Protocol), Host, Port, Opt, Transport,
    Same);
  Writer := AsyncStreamWriter(Transport, Protocol, Reader, Loop);
end;

{ makes the protocol for each client of a server }
type
  TServerFactory = class(TInterfacedObject, IAsyncFactory)
    Callback: TClientCallback;
    Keep: IInterface;
    Loop: TAsyncLoop;
    Limit: Integer;
    function Make: IAsyncProtocol;
  end;

function TServerFactory.Make: IAsyncProtocol;
begin
  Result := StreamReaderProtocol.CreateFor(AsyncStreamReader(Limit, Loop),
    Callback, Loop);
end;

function StreamFactory(Method: TAsyncClientConnected;
  Nested: TAsyncClientConnectedNested; const Opt: TAsyncNetOptions):
  IAsyncFactory;
var
  F: TServerFactory;
begin
  F := TServerFactory.Create;
  Result := F;
  F.Callback := TClientCallback.Create;
  F.Keep := F.Callback;
  F.Callback.Method := Method;
  F.Callback.Nested := Nested;
  F.Loop := AsyncGetRunningLoop;
  F.Limit := Opt.Limit;
end;

function AsyncStartServer(Fn: TAsyncClientConnected; const Host: string;
  Port: Integer): IAsyncServer;
begin
  Result := AsyncStartServer(Fn, Host, Port, AsyncOptions);
end;

function AsyncStartServer(Fn: TAsyncClientConnected; const Host: string;
  Port: Integer; const Opt: TAsyncNetOptions): IAsyncServer;
begin
  Result := AsyncNetLoop.CreateServer(StreamFactory(Fn, nil, Opt), Host,
    Port, Opt);
end;

function AsyncStartServer(Fn: TAsyncClientConnectedNested;
  const Host: string; Port: Integer): IAsyncServer;
begin
  Result := AsyncStartServer(Fn, Host, Port, AsyncOptions);
end;

function AsyncStartServer(Fn: TAsyncClientConnectedNested;
  const Host: string; Port: Integer; const Opt: TAsyncNetOptions):
  IAsyncServer;
begin
  Result := AsyncNetLoop.CreateServer(StreamFactory(nil, Fn, Opt), Host,
    Port, Opt);
end;

procedure AsyncOpenUnixConnection(const Path: RawByteString;
  const Opt: TAsyncNetOptions; out Reader: IAsyncStreamReader;
  out Writer: IAsyncStreamWriter);
var
  Loop: TAsyncNetLoop;
  Transport: IAsyncTransport;
  Protocol, Same: IAsyncProtocol;
begin
  Writer := nil;
  Loop := AsyncNetLoop;
  Reader := AsyncStreamReader(Opt.Limit, Loop);
  Protocol := AsyncStreamProtocol(Reader, Loop);
  Loop.CreateUnixConnection(FixedFactory(Protocol), Path, Opt, Transport,
    Same);
  Writer := AsyncStreamWriter(Transport, Protocol, Reader, Loop);
end;

function AsyncStartUnixServer(Fn: TAsyncClientConnected;
  const Path: RawByteString; const Opt: TAsyncNetOptions): IAsyncServer;
begin
  Result := AsyncNetLoop.CreateUnixServer(StreamFactory(Fn, nil, Opt), Path,
    Opt);
end;

function AsyncStartUnixServer(Fn: TAsyncClientConnectedNested;
  const Path: RawByteString; const Opt: TAsyncNetOptions): IAsyncServer;
begin
  Result := AsyncNetLoop.CreateUnixServer(StreamFactory(nil, Fn, Opt), Path,
    Opt);
end;
