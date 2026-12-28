unit WsProtocol;

{ WsProtocol - the WebSocket protocol, RFC 6455, without any input or
  output of its own.

  A part of WebSockets; see there. A protocol object takes the bytes that
  came from the other side (ReceiveData, ReceiveEof), gives the messages in
  them (EventsReceived) and the bytes to send (DataToSend). That way it
  works over any transport, and in a test without one.

  Translated from the package websockets 17.4 (BSD-3-Clause; see NOTICE.md
  and LICENSE-websockets.txt): protocol.py, client.py and server.py.

  Adaptations:
  - The arguments of the constructors are properties, to be set before the
    first use.
  - An empty list of origins, extensions or subprotocols stands for None.
  - An empty text among the bytes to send is the end of what this side
    sends (SEND_EOF).
  - The function connect() of ClientProtocol is MakeRequest. The connect()
    and the serve() that open connections are in the unit WebSockets.
  - A callback of a server gives the protocol it chose, or '' for None. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors, Logging, WsCommon;

type
  TWsSide = (wsServer, wsClient);
  TWsState = (wsConnecting, wsOpen, wsClosing, wsClosed);

  TWsEventKind = (ekRequest, ekResponse, ekFrame);
  TWsEvent = record
    Kind: TWsEventKind;
    Request: TWsRequest;
    Response: TWsResponse;
    Frame: TWsFrame;
  end;
  TWsEventArray = array of TWsEvent;
  TWsWrites = array of RawByteString;

  TWsProtocol = class
  private type
    TPhase = (phHandshake, phFrames, phDiscard, phFinished);
  private
    FSide: TWsSide;
    FState: TWsState;
    FLogger: TLogLogger;
    FDebug: Boolean;
    FId: string;
    FMaxMessageSize, FMaxFragmentSize: Int64;
    { -1 without a message in parts }
    FCurrentSize: Int64;
    FExpectContinuationFrame: Boolean;
    FHasOrigin: Boolean;
    FOrigin: string;
    FExtensions: TWsExtensionArray;
    FSubprotocol: string;
    FHasRcvd, FHasSent: Boolean;
    FCloseRcvd, FCloseSent: TWsClose;
    FCloseOrder: TWsCloseOrder;
    FHandshakeExc: EWebSocketError;
    FEofSent: Boolean;
    FReader: TWsStreamReader;
    FEvents: TWsEventArray;
    FWrites: TWsWrites;
    FPhase: TPhase;
    FFrameParser: TWsFrameParser;
    FParserExcName, FParserExcText: string;
    procedure SetState(AState: TWsState);
    procedure SetLogger(ALogger: TLogLogger);
    function GetId: string;
    function GetCloseCode: Integer;
    function GetCloseReason: string;
    procedure StepParser;
    function StepFrame: Boolean;
    procedure StepFrames;
    procedure StepDiscard;
    procedure RecvFrame(const Frame: TWsFrame);
    procedure SendFrame(const Frame: TWsFrame);
    procedure NeedOpen(OrClosing: Boolean);
    procedure SendMessageFrame(Opcode: Integer; const Data: RawByteString;
      Fin: Boolean);
  protected
    procedure Write(const Data: RawByteString);
    procedure AddEvent(const Event: TWsEvent);
    { the parser gives up, and drops all that comes }
    procedure StartDiscard;
    { the opening handshake; False when it needs more data }
    function StepHandshake: Boolean; virtual; abstract;
    { keeps a copy of an error; Cause may be nil }
    procedure KeepHandshakeExc(E: Exception);
    procedure KeepExtensions(const List: TWsExtensionArray);
    procedure LogHeaders(const Mark: string; const Headers: TWsHeaders);
    procedure LogError(const Text: string; E: Exception);
    property Reader: TWsStreamReader read FReader;
  public
    { ALogger nil for websockets.client or websockets.server }
    constructor CreateSide(ASide: TWsSide; AState: TWsState;
      ALogger: TLogLogger = nil);
    destructor Destroy; override;

    { ---- what comes ---- }
    procedure ReceiveData(const Data: RawByteString);
    procedure ReceiveEof;
    { ---- what goes out ---- }
    procedure SendContinuation(const Data: RawByteString; Fin: Boolean);
    procedure SendText(const Data: RawByteString; Fin: Boolean = True);
    procedure SendBinary(const Data: RawByteString; Fin: Boolean = True);
    { without a code }
    procedure SendClose; overload;
    procedure SendClose(Code: Integer; const Reason: string = '');
      overload;
    procedure SendPing(const Data: RawByteString);
    procedure SendPong(const Data: RawByteString);
    procedure SendEof;
    { ends the connection because of an error }
    procedure Fail(Code: Integer; const Reason: string = '');
    { ---- what is to do ---- }
    function EventsReceived: TWsEventArray;
    function DataToSend: TWsWrites;
    { whether the other side should close the connection soon }
    function CloseExpected: Boolean;

    { the error for a closed connection, to raise or to free }
    function CloseExc: EWsConnectionClosed;
    property Side: TWsSide read FSide;
    property State: TWsState read FState write SetState;
    property Id: string read GetId;
    property Logger: TLogLogger read FLogger write SetLogger;
    property Debug: Boolean read FDebug;
    { limits for a message and for a part of one; -1 for none }
    property MaxMessageSize: Int64 read FMaxMessageSize
      write FMaxMessageSize;
    property MaxFragmentSize: Int64 read FMaxFragmentSize
      write FMaxFragmentSize;
    property HasOrigin: Boolean read FHasOrigin;
    property Origin: string read FOrigin;
    { of this connection; they belong to it }
    property Extensions: TWsExtensionArray read FExtensions
      write KeepExtensions;
    { '' for None }
    property Subprotocol: string read FSubprotocol;
    { -1 while the connection is not closed }
    property CloseCode: Integer read GetCloseCode;
    property CloseReason: string read GetCloseReason;
    property HasCloseRcvd: Boolean read FHasRcvd;
    property CloseRcvd: TWsClose read FCloseRcvd;
    property HasCloseSent: Boolean read FHasSent;
    property CloseSent: TWsClose read FCloseSent;
    property EofSent: Boolean read FEofSent;
    { why the opening handshake failed; nil if it did not }
    property HandshakeExc: EWebSocketError read FHandshakeExc;
    { why the parser stopped: the name and the text of an error }
    property ParserExcName: string read FParserExcName;
    property ParserExcText: string read FParserExcText;
  end;

  TWsClientProtocol = class(TWsProtocol)
  private
    FUri: TWsURI;
    FKey: string;
    FAvailableExtensions: TWsClientExtensionArray;
    FAvailableSubprotocols: TStringArray;
    FHttp: TWsHttpParser;
    procedure ProcessResponse(const Response: TWsResponse);
    procedure SetOrigin(const AOrigin: string);
  protected
    function StepHandshake: Boolean; override;
  public
    constructor Create(const AUri: TWsURI; AState: TWsState =
      wsConnecting; ALogger: TLogLogger = nil);
    destructor Destroy; override;
    { connect(): the request that opens the connection }
    function MakeRequest: TWsRequest;
    procedure SendRequest(const Request: TWsRequest);
    { of an answer; the new extensions belong to the caller }
    function ProcessExtensions(const Headers: TWsHeaders):
      TWsExtensionArray;
    function ProcessSubprotocol(const Headers: TWsHeaders): string;
    property Uri: TWsURI read FUri;
    property Key: string read FKey write FKey;
    property Origin: string read FOrigin write SetOrigin;
    property AvailableExtensions: TWsClientExtensionArray
      read FAvailableExtensions write FAvailableExtensions;
    property AvailableSubprotocols: TStringArray
      read FAvailableSubprotocols write FAvailableSubprotocols;
  end;

  { an item of origins: a text, a pattern for the whole, or None, which
    lets clients in that send no origin }
  TWsOriginKind = (okNone, okText, okPattern);
  TWsOrigin = record
    Kind: TWsOriginKind;
    Value: string;
  end;
  TWsOriginArray = array of TWsOrigin;

  TWsServerProtocol = class;
  TWsSelectSubprotocol = function(Protocol: TWsServerProtocol;
    const Offered: TStringArray): string of object;

  TWsServerProtocol = class(TWsProtocol)
  private
    FOrigins: TWsOriginArray;
    FAvailableExtensions: TWsServerExtensionArray;
    FAvailableSubprotocols: TStringArray;
    FSelectSubprotocol: TWsSelectSubprotocol;
    FAcceptCalled: Boolean;
    FHttp: TWsHttpParser;
    procedure ProcessRequest(const Request: TWsRequest;
      out AcceptHeader, ExtensionsHeader, ProtocolHeader: string);
    procedure ProcessOrigin(const Headers: TWsHeaders);
    procedure Refuse(E: Exception; const What: string; Status: Integer;
      const Text: string; out Response: TWsResponse);
  protected
    function StepHandshake: Boolean; override;
  public
    constructor Create(AState: TWsState = wsConnecting;
      ALogger: TLogLogger = nil);
    destructor Destroy; override;
    { the answer to a request: status 101, or an error. The reason for an
      error is in HandshakeExc. }
    function Accept(const Request: TWsRequest): TWsResponse;
    { an answer that refuses the connection }
    function Reject(Status: Integer; const Text: string): TWsResponse;
    procedure SendResponse(const Response: TWsResponse);
    { of a request: the value for the answer, '' for None. The new
      extensions belong to the caller. }
    function ProcessExtensions(const Headers: TWsHeaders;
      out Accepted: TWsExtensionArray): string;
    function ProcessSubprotocol(const Headers: TWsHeaders): string;
    { select_subprotocol(): the first of its own that the client offers }
    function ChooseSubprotocol(const Offered: TStringArray): string;
    property Origins: TWsOriginArray read FOrigins write FOrigins;
    property AvailableExtensions: TWsServerExtensionArray
      read FAvailableExtensions write FAvailableExtensions;
    property AvailableSubprotocols: TStringArray
      read FAvailableSubprotocols write FAvailableSubprotocols;
    property SelectSubprotocol: TWsSelectSubprotocol
      read FSelectSubprotocol write FSelectSubprotocol;
  end;

function StateName(State: TWsState): string;
function OriginText(const Value: string): TWsOrigin;
function OriginPattern(const Pattern: string): TWsOrigin;
function OriginNone: TWsOrigin;

implementation

uses
  PyStr, StringX, Base64X, Re, Http, Email;

function StateName(State: TWsState): string;
const
  Names: array[TWsState] of string = ('CONNECTING', 'OPEN', 'CLOSING',
    'CLOSED');
begin
  Result := Names[State];
end;

{ ---- TWsProtocol ---- }

constructor TWsProtocol.CreateSide(ASide: TWsSide; AState: TWsState;
  ALogger: TLogLogger);
begin
  inherited Create;
  FSide := ASide;
  FMaxMessageSize := 1 shl 20;
  FMaxFragmentSize := WS_NO_LIMIT;
  FCurrentSize := -1;
  FReader := TWsStreamReader.Create;
  FFrameParser := TWsFrameParser.Create;
  FPhase := phFrames;
  if AState = wsConnecting then
    FPhase := phHandshake;
  if ALogger <> nil then
    SetLogger(ALogger)
  else if ASide = wsServer then
    SetLogger(Logging.LogGetLogger('websockets.server'))
  else
    SetLogger(Logging.LogGetLogger('websockets.client'));
  SetState(AState);
end;

destructor TWsProtocol.Destroy;
begin
  KeepExtensions(nil);
  FHandshakeExc.Free;
  FFrameParser.Free;
  FReader.Free;
  inherited Destroy;
end;

procedure TWsProtocol.SetLogger(ALogger: TLogLogger);
begin
  FLogger := ALogger;
  FDebug := FLogger.IsEnabledFor(LOG_DEBUG);
end;

function TWsProtocol.GetId: string;
var
  G: TGUID;
begin
  if FId = '' then
  begin
    CreateGUID(G);
    FId := LowerCase(Copy(GUIDToString(G), 2, 36));
  end;
  Result := FId;
end;

procedure TWsProtocol.SetState(AState: TWsState);
begin
  if FDebug then
    FLogger.Debug('= connection is %s', [StateName(AState)]);
  FState := AState;
end;

function TWsProtocol.GetCloseCode: Integer;
begin
  if FState <> wsClosed then
    Result := -1
  else if not FHasRcvd then
    Result := CLOSE_ABNORMAL_CLOSURE
  else
    Result := FCloseRcvd.Code;
end;

function TWsProtocol.GetCloseReason: string;
begin
  Result := '';
  if (FState = wsClosed) and FHasRcvd then
    Result := FCloseRcvd.Reason;
end;

function TWsProtocol.CloseExc: EWsConnectionClosed;
var
  Kind: EWsConnectionClosedClass;
begin
  if FState <> wsClosed then
    { DOWNPORT: raise -> error code }
    raise EPyAssertionError.Create('connection isn''t closed yet');
  Kind := EWsConnectionClosedError;
  if FHasRcvd and FHasSent and WsCommon.IsOkCloseCode(FCloseRcvd.Code) and
    WsCommon.IsOkCloseCode(FCloseSent.Code) then
    Kind := EWsConnectionClosedOK;
  Result := Kind.CreateClosed(FHasRcvd, FCloseRcvd, FHasSent, FCloseSent,
    FCloseOrder);
  Result.CauseName := FParserExcName;
  Result.CauseText := FParserExcText;
end;

procedure TWsProtocol.KeepHandshakeExc(E: Exception);
begin
  FreeAndNil(FHandshakeExc);
  if E is EWebSocketError then
    FHandshakeExc := EWebSocketError(E).Clone
  else
    FHandshakeExc := EWsForeignError.CreateFrom(E);
end;

procedure TWsProtocol.KeepExtensions(const List: TWsExtensionArray);
var
  I: Integer;
begin
  for I := 0 to High(FExtensions) do
    FExtensions[I].Free;
  FExtensions := List;
end;

procedure TWsProtocol.LogHeaders(const Mark: string;
  const Headers: TWsHeaders);
var
  Items: TWsHeaderArray;
  I: Integer;
begin
  Items := Headers.RawItems;
  for I := 0 to High(Items) do
    FLogger.Debug(Mark + ' %s: %s', [Items[I].Name, Items[I].Value]);
end;

procedure TWsProtocol.LogError(const Text: string; E: Exception);
begin
  FLogger.Error(Text, [], Logging.LogKwExcInfo(
    Logging.LogExcInfo(WsCommon.ErrorName(E), E.Message)));
end;

{ ---- receiving ---- }

procedure TWsProtocol.ReceiveData(const Data: RawByteString);
begin
  FReader.FeedData(Data);
  StepParser;
end;

procedure TWsProtocol.ReceiveEof;
begin
  if FReader.Eof then
    Exit;
  FReader.FeedEof;
  StepParser;
end;

{ Works until more data is needed }
procedure TWsProtocol.StepParser;
begin
  if FPhase = phHandshake then
    { StepHandshake may have given up }
    if StepHandshake and (FPhase = phHandshake) then
      FPhase := phFrames;
  if FPhase = phFrames then
    StepFrames
  else if FPhase = phDiscard then
    StepDiscard;
end;

{ One frame; False without the whole of it }
function TWsProtocol.StepFrame: Boolean;
var
  AtEnd: Boolean;
  MaxSize: Int64;
  Frame: TWsFrame;
  I: Integer;
begin
  Result := False;
  if not FReader.AtEof(AtEnd) and (FFrameParser.Idle) then
    Exit;
  if AtEnd and FFrameParser.Idle then
  begin
    if FDebug then
      FLogger.Debug('< EOF');
    { DOWNPORT: raise -> error code }
    raise EPyEOFError.Create('unexpected end of stream');
  end;
  MaxSize := WS_NO_LIMIT;
  if FMaxMessageSize >= 0 then
  begin
    MaxSize := FMaxMessageSize;
    if FCurrentSize >= 0 then
      Dec(MaxSize, FCurrentSize);
  end;
  if FMaxFragmentSize >= 0 then
    if (MaxSize < 0) or (FMaxFragmentSize < MaxSize) then
      MaxSize := FMaxFragmentSize;
  if not FFrameParser.Step(FReader, FSide = wsServer, MaxSize, Frame) then
    Exit;
  for I := High(FExtensions) downto 0 do
    FExtensions[I].Decode(Frame, MaxSize);
  Frame.Check;
  if FDebug then
    FLogger.Debug('< %s', [Frame.Text]);
  RecvFrame(Frame);
  Result := True;
end;

procedure TWsProtocol.StepFrames;

  procedure Stopped(E: Exception);
  begin
    FParserExcName := WsCommon.ErrorName(E);
    FParserExcText := E.Message;
  end;

begin
  try
    { a close frame ends this phase }
    while (FPhase = phFrames) and StepFrame do
      ;
  except
    on E: EWsProtocolError do
    begin
      Fail(CLOSE_PROTOCOL_ERROR, E.Message);
      Stopped(E);
    end;
    on E: EPyEOFError do
    begin
      Fail(CLOSE_ABNORMAL_CLOSURE, E.Message);
      Stopped(E);
    end;
    on E: EWsUnicodeDecodeError do
    begin
      Fail(CLOSE_INVALID_DATA, E.Reason + ' at position ' +
        IntToStr(E.StartPos));
      Stopped(E);
    end;
    on E: EWsPayloadTooBig do
    begin
      E.SetCurrentSize(FCurrentSize);
      Fail(CLOSE_MESSAGE_TOO_BIG, E.Message);
      Stopped(E);
    end;
    on E: Exception do
    begin
      LogError('parser failed', E);
      Fail(CLOSE_INTERNAL_ERROR);
      Stopped(E);
    end;
  end;
end;

procedure TWsProtocol.StartDiscard;
begin
  FPhase := phDiscard;
  StepDiscard;
end;

procedure TWsProtocol.StepDiscard;
begin
  { the server closes the connection at once; the client waits for that }
  if ((FSide = wsServer) or (FState = wsConnecting)) <> FEofSent then
    { DOWNPORT: raise -> error code }
    raise EPyAssertionError.Create('');
  FReader.Discard;
  if not FReader.Eof then
    Exit;
  if (FSide = wsClient) and (FState <> wsConnecting) then
    SendEof;
  FPhase := phFinished;
  State := wsClosed;
  if FSide = wsServer then
    FLogger.Info('connection closed');
end;

procedure TWsProtocol.RecvFrame(const Frame: TWsFrame);
var
  Event: TWsEvent;
begin
  case Frame.Opcode of
    OP_TEXT, OP_BINARY:
      begin
        if FCurrentSize >= 0 then
          { DOWNPORT: raise -> error code }
          raise EWsProtocolError.Create('expected a continuation frame');
        if not Frame.Fin then
          FCurrentSize := Length(Frame.Data);
      end;
    OP_CONT:
      begin
        if FCurrentSize < 0 then
          { DOWNPORT: raise -> error code }
          raise EWsProtocolError.Create('unexpected continuation frame');
        if Frame.Fin then
          FCurrentSize := -1
        else
          Inc(FCurrentSize, Length(Frame.Data));
      end;
    OP_PING:
      { "Upon receipt of a Ping frame, an endpoint MUST send a Pong frame
        in response" }
      SendFrame(WsCommon.MakeFrame(OP_PONG, Frame.Data));
    OP_PONG:
      { "A response to an unsolicited Pong frame is not expected." }
      ;
    OP_CLOSE:
      begin
        FCloseRcvd := WsCommon.ParseClose(Frame.Data);
        FHasRcvd := True;
        if FState = wsClosing then
          FCloseOrder := coSentThenRcvd;
        if FCurrentSize >= 0 then
          { DOWNPORT: raise -> error code }
          raise EWsProtocolError.Create('incomplete fragmented message');
        { "If an endpoint receives a Close frame and did not previously
          send a Close frame, the endpoint MUST send a Close frame in
          response." }
        if FState = wsOpen then
        begin
          SendFrame(WsCommon.MakeFrame(OP_CLOSE, Frame.Data));
          FCloseSent := FCloseRcvd;
          FHasSent := True;
          FCloseOrder := coRcvdThenSent;
          State := wsClosing;
        end;
        { "The server MUST close the underlying TCP connection" first }
        if FSide = wsServer then
          SendEof;
        StartDiscard;
      end;
  end;
  Event := Default(TWsEvent);
  Event.Kind := ekFrame;
  Event.Frame := Frame;
  AddEvent(Event);
end;

procedure TWsProtocol.AddEvent(const Event: TWsEvent);
begin
  SetLength(FEvents, Length(FEvents) + 1);
  FEvents[High(FEvents)] := Event;
end;

function TWsProtocol.EventsReceived: TWsEventArray;
begin
  Result := FEvents;
  FEvents := nil;
end;

{ ---- sending ---- }

procedure TWsProtocol.Write(const Data: RawByteString);
begin
  SetLength(FWrites, Length(FWrites) + 1);
  FWrites[High(FWrites)] := Data;
end;

function TWsProtocol.DataToSend: TWsWrites;
begin
  Result := FWrites;
  FWrites := nil;
end;

procedure TWsProtocol.SendFrame(const Frame: TWsFrame);
begin
  if FDebug then
    FLogger.Debug('> %s', [Frame.Text]);
  Write(WsCommon.SerializeFrame(Frame, FSide = wsClient, FExtensions));
end;

procedure TWsProtocol.SendEof;
begin
  if FEofSent then
    { DOWNPORT: raise -> error code }
    raise EPyAssertionError.Create('');
  FEofSent := True;
  if FDebug then
    FLogger.Debug('> EOF');
  Write('');
end;

procedure TWsProtocol.NeedOpen(OrClosing: Boolean);
begin
  if (FState <> wsOpen) and not (OrClosing and (FState = wsClosing)) then
    { DOWNPORT: raise -> error code }
    raise EWsInvalidState.Create('connection is ' +
      LowerCase(StateName(FState)));
end;

procedure TWsProtocol.SendMessageFrame(Opcode: Integer;
  const Data: RawByteString; Fin: Boolean);
begin
  if FExpectContinuationFrame <> (Opcode = OP_CONT) then
    if Opcode = OP_CONT then
      { DOWNPORT: raise -> error code }
      raise EWsProtocolError.Create('unexpected continuation frame')
    else
      { DOWNPORT: raise -> error code }
      raise EWsProtocolError.Create('expected a continuation frame');
  NeedOpen(False);
  FExpectContinuationFrame := not Fin;
  SendFrame(WsCommon.MakeFrame(Opcode, Data, Fin));
end;

procedure TWsProtocol.SendContinuation(const Data: RawByteString;
  Fin: Boolean);
begin
  SendMessageFrame(OP_CONT, Data, Fin);
end;

procedure TWsProtocol.SendText(const Data: RawByteString; Fin: Boolean);
begin
  SendMessageFrame(OP_TEXT, Data, Fin);
end;

procedure TWsProtocol.SendBinary(const Data: RawByteString; Fin: Boolean);
begin
  SendMessageFrame(OP_BINARY, Data, Fin);
end;

procedure TWsProtocol.SendClose;
begin
  NeedOpen(False);
  SendFrame(WsCommon.MakeFrame(OP_CLOSE, ''));
  FCloseSent := WsCommon.MakeClose(CLOSE_NO_STATUS_RCVD, '');
  FHasSent := True;
  State := wsClosing;
end;

procedure TWsProtocol.SendClose(Code: Integer; const Reason: string);
var
  C: TWsClose;
begin
  { "While all three of these are the case, the data to send is a Close" }
  NeedOpen(False);
  C := WsCommon.MakeClose(Code, Reason);
  SendFrame(WsCommon.MakeFrame(OP_CLOSE, C.Serialize));
  FCloseSent := C;
  FHasSent := True;
  State := wsClosing;
end;

procedure TWsProtocol.SendPing(const Data: RawByteString);
begin
  NeedOpen(True);
  SendFrame(WsCommon.MakeFrame(OP_PING, Data));
end;

procedure TWsProtocol.SendPong(const Data: RawByteString);
begin
  NeedOpen(True);
  SendFrame(WsCommon.MakeFrame(OP_PONG, Data));
end;

procedure TWsProtocol.Fail(Code: Integer; const Reason: string);
var
  C: TWsClose;
begin
  { "send a Close frame with an appropriate status code" }
  if (FState = wsOpen) and (Code <> CLOSE_ABNORMAL_CLOSURE) then
  begin
    C := WsCommon.MakeClose(Code, Reason);
    SendFrame(WsCommon.MakeFrame(OP_CLOSE, C.Serialize));
    FCloseSent := C;
    FHasSent := True;
    { a close frame that is in error itself }
    if FHasRcvd then
      FCloseOrder := coRcvdThenSent;
    State := wsClosing;
  end;
  if (FSide = wsServer) and not FEofSent then
    SendEof;
  StartDiscard;
end;

function TWsProtocol.CloseExpected: Boolean;
begin
  case FState of
    wsClosing: Result := True;
    { the handshake failed }
    wsConnecting: Result := FEofSent;
  else
    Result := False;
  end;
end;

{ ---- both sides of the handshake ---- }

function JoinAll(const A, B: TStringArray): TStringArray;
var
  I, N: Integer;
begin
  Result := Copy(A);
  N := Length(Result);
  SetLength(Result, N + Length(B));
  for I := 0 to High(B) do
    Result[N + I] := B[I];
end;

{ Connection: Upgrade and Upgrade: websocket }
procedure CheckUpgrade(const Headers: TWsHeaders);
var
  Values, Found: TStringArray;
  I: Integer;
  Good: Boolean;
begin
  Found := nil;
  Values := Headers.GetAll('Connection');
  for I := 0 to High(Values) do
    Found := JoinAll(Found, WsCommon.ParseConnection(Values[I]));
  Good := False;
  for I := 0 to High(Found) do
    if LowerCase(Found[I]) = 'upgrade' then
      Good := True;
  if not Good then
  begin
    if Found = nil then
      { DOWNPORT: raise -> error code }
      raise EWsInvalidUpgrade.CreateMissing('Connection');
    { DOWNPORT: raise -> error code }
    raise EWsInvalidUpgrade.CreateHeader('Connection',
      PyStr.Join(', ', Found));
  end;
  Found := nil;
  Values := Headers.GetAll('Upgrade');
  for I := 0 to High(Values) do
    Found := JoinAll(Found, WsCommon.ParseUpgrade(Values[I]));
  if Found = nil then
    { DOWNPORT: raise -> error code }
    raise EWsInvalidUpgrade.CreateMissing('Upgrade');
  if (Length(Found) > 1) or (LowerCase(Found[0]) <> 'websocket') then
    { DOWNPORT: raise -> error code }
    raise EWsInvalidUpgrade.CreateHeader('Upgrade',
      PyStr.Join(', ', Found));
end;

{ a header that must be there once }
function OneHeader(const Headers: TWsHeaders; const Name: string): string;
begin
  try
    if not Headers.TryGet(Name, Result) then
      { DOWNPORT: raise -> error code }
      raise EWsInvalidHeader.CreateMissing(Name);
  except
    on EWsMultipleValuesError do
      { DOWNPORT: raise -> error code }
      raise EWsInvalidHeader.CreateHeader(Name, 'multiple values');
  end;
end;

function AllExtensions(const Headers: TWsHeaders): TWsExtensionHeaders;
var
  Values: TStringArray;
  Some: TWsExtensionHeaders;
  I, J, N: Integer;
begin
  Result := nil;
  Values := Headers.GetAll('Sec-WebSocket-Extensions');
  for I := 0 to High(Values) do
  begin
    Some := WsCommon.ParseExtension(Values[I]);
    N := Length(Result);
    SetLength(Result, N + Length(Some));
    for J := 0 to High(Some) do
      Result[N + J] := Some[J];
  end;
end;

function AllSubprotocols(const Headers: TWsHeaders): TStringArray;
var
  Values: TStringArray;
  I: Integer;
begin
  Result := nil;
  Values := Headers.GetAll('Sec-WebSocket-Protocol');
  for I := 0 to High(Values) do
    Result := JoinAll(Result, WsCommon.ParseSubprotocol(Values[I]));
end;

function Contains(const List: TStringArray; const S: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(List) do
    if List[I] = S then
      Exit(True);
  Result := False;
end;

procedure FreeExtensions(var List: TWsExtensionArray);
var
  I: Integer;
begin
  for I := 0 to High(List) do
    List[I].Free;
  List := nil;
end;

{ ---- TWsClientProtocol ---- }

constructor TWsClientProtocol.Create(const AUri: TWsURI; AState: TWsState;
  ALogger: TLogLogger);
begin
  CreateSide(wsClient, AState, ALogger);
  FUri := AUri;
  FKey := WsCommon.GenerateKey;
  FHttp := TWsHttpParser.Create(hkResponse);
end;

destructor TWsClientProtocol.Destroy;
begin
  FHttp.Free;
  inherited Destroy;
end;

procedure TWsClientProtocol.SetOrigin(const AOrigin: string);
begin
  FOrigin := AOrigin;
  FHasOrigin := True;
end;

function TWsClientProtocol.MakeRequest: TWsRequest;
var
  Headers: TWsHeaders;
  Offers: TWsExtensionHeaders;
  I: Integer;
begin
  Headers := Default(TWsHeaders);
  Headers.Add('Host', WsCommon.BuildHost(FUri.Host, FUri.Port,
    FUri.Secure));
  if FUri.HasUser then
    Headers.Add('Authorization', WsCommon.BuildAuthorizationBasic(
      FUri.Username, FUri.Password));
  if FHasOrigin then
    Headers.Add('Origin', FOrigin);
  Headers.Add('Upgrade', 'websocket');
  Headers.Add('Connection', 'Upgrade');
  Headers.Add('Sec-WebSocket-Key', FKey);
  Headers.Add('Sec-WebSocket-Version', '13');
  if FAvailableExtensions <> nil then
  begin
    Offers := nil;
    SetLength(Offers, Length(FAvailableExtensions));
    for I := 0 to High(Offers) do
    begin
      Offers[I].Name := FAvailableExtensions[I].Name;
      Offers[I].Parameters := FAvailableExtensions[I].GetRequestParams;
    end;
    Headers.Add('Sec-WebSocket-Extensions',
      WsCommon.BuildExtension(Offers));
  end;
  if FAvailableSubprotocols <> nil then
    Headers.Add('Sec-WebSocket-Protocol',
      WsCommon.BuildSubprotocol(FAvailableSubprotocols));
  Result := WsCommon.MakeRequest(FUri.ResourceName, Headers);
end;

procedure TWsClientProtocol.SendRequest(const Request: TWsRequest);
begin
  if FDebug then
  begin
    FLogger.Debug('> GET %s HTTP/1.1', [Request.Path]);
    LogHeaders('>', Request.Headers);
  end;
  Write(Request.Serialize);
end;

function TWsClientProtocol.ProcessExtensions(const Headers: TWsHeaders):
  TWsExtensionArray;
var
  Answers: TWsExtensionHeaders;
  Extension: TWsExtension;
  I, J: Integer;
begin
  Result := nil;
  if Headers.GetAll('Sec-WebSocket-Extensions') = nil then
    Exit;
  if FAvailableExtensions = nil then
    { DOWNPORT: raise -> error code }
    raise EWsNegotiationError.Create('no extensions supported');
  Answers := AllExtensions(Headers);
  try
    for I := 0 to High(Answers) do
    begin
      { the first one that takes the parameters }
      Extension := nil;
      for J := 0 to High(FAvailableExtensions) do
        if (Extension = nil) and
          (FAvailableExtensions[J].Name = Answers[I].Name) then
          try
            Extension := FAvailableExtensions[J].ProcessResponseParams(
              Answers[I].Parameters, Result);
          except
            on EWsNegotiationError do
              ;
          end;
      if Extension = nil then
        { DOWNPORT: raise -> error code }
        raise EWsNegotiationError.Create('Unsupported extension: name = ' +
          Answers[I].Name + ', params = ' +
          WsCommon.ParametersRepr(Answers[I].Parameters));
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Extension;
    end;
  except
    FreeExtensions(Result);
    raise;
  end;
end;

function TWsClientProtocol.ProcessSubprotocol(const Headers: TWsHeaders):
  string;
var
  Found: TStringArray;
begin
  if Headers.GetAll('Sec-WebSocket-Protocol') = nil then
    Exit('');
  if FAvailableSubprotocols = nil then
    { DOWNPORT: raise -> error code }
    raise EWsNegotiationError.Create('no subprotocols supported');
  Found := AllSubprotocols(Headers);
  if Length(Found) > 1 then
    { DOWNPORT: raise -> error code }
    raise EWsInvalidHeader.CreateHeader('Sec-WebSocket-Protocol',
      'multiple values: ' + PyStr.Join(', ', Found));
  Result := Found[0];
  if not Contains(FAvailableSubprotocols, Result) then
    { DOWNPORT: raise -> error code }
    raise EWsNegotiationError.Create('unsupported subprotocol: ' + Result);
end;

procedure TWsClientProtocol.ProcessResponse(const Response: TWsResponse);
var
  Value: string;
begin
  if Response.StatusCode <> 101 then
    { DOWNPORT: raise -> error code }
    raise EWsInvalidStatus.CreateResponse(Response);
  CheckUpgrade(Response.Headers);
  Value := OneHeader(Response.Headers, 'Sec-WebSocket-Accept');
  if Value <> WsCommon.AcceptKey(FKey) then
    { DOWNPORT: raise -> error code }
    raise EWsInvalidHeaderValue.CreateHeader('Sec-WebSocket-Accept', Value);
  Extensions := ProcessExtensions(Response.Headers);
  FSubprotocol := ProcessSubprotocol(Response.Headers);
end;

function TWsClientProtocol.StepHandshake: Boolean;
var
  Event: TWsEvent;
  Outer: EWsInvalidMessage;
begin
  try
    if not FHttp.Step(FReader) then
      Exit(False);
  except
    on E: EWsStatusLineTooLong do
    begin
      KeepHandshakeExc(E);
      SendEof;
      StartDiscard;
      Exit(False);
    end;
    on E: Exception do
    begin
      Outer := EWsInvalidMessage.Create(
        'did not receive a valid HTTP response');
      try
        Outer.SetCause(E);
        KeepHandshakeExc(Outer);
      finally
        Outer.Free;
      end;
      SendEof;
      StartDiscard;
      Exit(False);
    end;
  end;
  Event := Default(TWsEvent);
  Event.Kind := ekResponse;
  Event.Response := FHttp.Response;
  if FDebug then
  begin
    FLogger.Debug('< HTTP/1.1 %d %s', [Event.Response.StatusCode,
      Event.Response.ReasonPhrase]);
    LogHeaders('<', Event.Response.Headers);
    if Event.Response.Body <> '' then
      FLogger.Debug('< [body] (%d bytes)', [Length(Event.Response.Body)]);
  end;
  try
    ProcessResponse(Event.Response);
  except
    on E: EWsInvalidHandshake do
    begin
      AddEvent(Event);
      KeepHandshakeExc(E);
      SendEof;
      StartDiscard;
      Exit(False);
    end;
  end;
  State := wsOpen;
  AddEvent(Event);
  Result := True;
end;

{ ---- TWsServerProtocol ---- }

function OriginText(const Value: string): TWsOrigin;
begin
  Result.Kind := okText;
  Result.Value := Value;
end;

function OriginPattern(const Pattern: string): TWsOrigin;
begin
  Result.Kind := okPattern;
  Result.Value := Pattern;
end;

function OriginNone: TWsOrigin;
begin
  Result.Kind := okNone;
  Result.Value := '';
end;

constructor TWsServerProtocol.Create(AState: TWsState;
  ALogger: TLogLogger);
begin
  CreateSide(wsServer, AState, ALogger);
  FHttp := TWsHttpParser.Create(hkRequest);
end;

destructor TWsServerProtocol.Destroy;
begin
  FHttp.Free;
  inherited Destroy;
end;

procedure TWsServerProtocol.ProcessOrigin(const Headers: TWsHeaders);
var
  Pattern: TRePattern;
  M: TReMatch;
  I: Integer;
  Given: Boolean;
  Value: string;

  procedure Take;
  begin
    FHasOrigin := Given;
    FOrigin := Value;
  end;

begin
  try
    Given := Headers.TryGet('Origin', Value);
  except
    on EWsMultipleValuesError do
      { DOWNPORT: raise -> error code }
      raise EWsInvalidHeader.CreateHeader('Origin', 'multiple values');
  end;
  if FOrigins = nil then
  begin
    Take;
    Exit;
  end;
  for I := 0 to High(FOrigins) do
    case FOrigins[I].Kind of
      okNone:
        if not Given then
        begin
          Take;
          Exit;
        end;
      okText:
        if Given and (FOrigins[I].Value = Value) then
        begin
          Take;
          Exit;
        end;
      okPattern:
        if Given then
        begin
          M := nil;
          { of its own, for another thread may use the cache of Re }
          Pattern := TRePattern.Create(FOrigins[I].Value, 0);
          try
            M := Pattern.FullMatch(Value);
            if M <> nil then
            begin
              Take;
              Exit;
            end;
          finally
            M.Free;
            Pattern.Free;
          end;
        end;
    end;
  if not Given then
    { DOWNPORT: raise -> error code }
    raise EWsInvalidOrigin.CreateMissing('Origin');
  { DOWNPORT: raise -> error code }
  raise EWsInvalidOrigin.CreateHeader('Origin', Value);
end;

function TWsServerProtocol.ProcessExtensions(const Headers: TWsHeaders;
  out Accepted: TWsExtensionArray): string;
var
  Offers, Answers: TWsExtensionHeaders;
  Params: TWsExtensionParameters;
  Extension: TWsExtension;
  I, J: Integer;
begin
  Accepted := nil;
  Answers := nil;
  Result := '';
  if FAvailableExtensions = nil then
    Exit;
  Offers := AllExtensions(Headers);
  try
    for I := 0 to High(Offers) do
    begin
      { the first one that takes the parameters; other offers are passed
        over }
      Extension := nil;
      for J := 0 to High(FAvailableExtensions) do
        if (Extension = nil) and
          (FAvailableExtensions[J].Name = Offers[I].Name) then
          try
            Extension := FAvailableExtensions[J].ProcessRequestParams(
              Offers[I].Parameters, Accepted, Params);
          except
            on EWsNegotiationError do
              ;
          end;
      if Extension = nil then
        Continue;
      SetLength(Accepted, Length(Accepted) + 1);
      Accepted[High(Accepted)] := Extension;
      SetLength(Answers, Length(Answers) + 1);
      Answers[High(Answers)].Name := Offers[I].Name;
      Answers[High(Answers)].Parameters := Params;
    end;
  except
    FreeExtensions(Accepted);
    raise;
  end;
  Result := WsCommon.BuildExtension(Answers);
end;

function TWsServerProtocol.ProcessSubprotocol(const Headers: TWsHeaders):
  string;
var
  Offered: TStringArray;
begin
  Offered := AllSubprotocols(Headers);
  if FSelectSubprotocol <> nil then
    Result := FSelectSubprotocol(Self, Offered)
  else
    Result := ChooseSubprotocol(Offered);
end;

function TWsServerProtocol.ChooseSubprotocol(const Offered: TStringArray):
  string;
var
  I: Integer;
begin
  if FAvailableSubprotocols = nil then
    Exit('');
  if Offered = nil then
    { DOWNPORT: raise -> error code }
    raise EWsNegotiationError.Create('missing subprotocol');
  for I := 0 to High(FAvailableSubprotocols) do
    if Contains(Offered, FAvailableSubprotocols[I]) then
      Exit(FAvailableSubprotocols[I]);
  { DOWNPORT: raise -> error code }
  raise EWsNegotiationError.Create('invalid subprotocol; expected one of ' +
    PyStr.Join(', ', FAvailableSubprotocols));
end;

procedure TWsServerProtocol.ProcessRequest(const Request: TWsRequest;
  out AcceptHeader, ExtensionsHeader, ProtocolHeader: string);
var
  Key, Version: string;
  Raw: TByteArray;
  Accepted: TWsExtensionArray;
  Outer: EWsInvalidHeaderValue;
begin
  AcceptHeader := '';
  ExtensionsHeader := '';
  ProtocolHeader := '';
  if Request.Method <> 'GET' then
    { DOWNPORT: raise -> error code }
    raise EWsInvalidMethod.CreateMethod(Request.Method);
  if Request.Protocol <> 'HTTP/1.1' then
    { DOWNPORT: raise -> error code }
    raise EWsInvalidProtocol.CreateProtocol(Request.Protocol);
  CheckUpgrade(Request.Headers);
  Key := OneHeader(Request.Headers, 'Sec-WebSocket-Key');
  try
    Raw := Base64X.B64DecodeStrict(Key);
  except
    on E: EBase64Error do
    begin
      Outer := EWsInvalidHeaderValue.CreateHeader('Sec-WebSocket-Key', Key);
      Outer.SetCause(E);
      { DOWNPORT: raise -> error code }
      raise Outer;
    end;
  end;
  if Length(Raw) <> 16 then
    { DOWNPORT: raise -> error code }
    raise EWsInvalidHeaderValue.CreateHeader('Sec-WebSocket-Key', Key);
  AcceptHeader := WsCommon.AcceptKey(Key);
  Version := OneHeader(Request.Headers, 'Sec-WebSocket-Version');
  if Version <> '13' then
    { DOWNPORT: raise -> error code }
    raise EWsInvalidHeaderValue.CreateHeader('Sec-WebSocket-Version',
      Version);
  ProcessOrigin(Request.Headers);
  ExtensionsHeader := ProcessExtensions(Request.Headers, Accepted);
  KeepExtensions(Accepted);
  ProtocolHeader := ProcessSubprotocol(Request.Headers);
  FSubprotocol := ProtocolHeader;
end;

procedure TWsServerProtocol.Refuse(E: Exception; const What: string;
  Status: Integer; const Text: string; out Response: TWsResponse);
begin
  KeepHandshakeExc(E);
  if FDebug then
    FLogger.Debug('! ' + What, [], Logging.LogKwExcInfo(
      Logging.LogExcInfo(WsCommon.ErrorName(E), E.Message)));
  Response := Reject(Status, 'Failed to open a WebSocket connection: ' +
    Text + '.'#10);
end;

function TWsServerProtocol.Accept(const Request: TWsRequest): TWsResponse;
var
  AcceptHeader, ExtensionsHeader, ProtocolHeader, Text: string;
  Headers: TWsHeaders;
begin
  FAcceptCalled := True;
  try
    ProcessRequest(Request, AcceptHeader, ExtensionsHeader,
      ProtocolHeader);
  except
    on E: EWsInvalidOrigin do
    begin
      Refuse(E, 'invalid origin', 403, E.Message, Result);
      Exit;
    end;
    on E: EWsInvalidMethod do
    begin
      Refuse(E, 'invalid method', 405, E.Message, Result);
      Result.Headers.Add('Allow', 'GET');
      Exit;
    end;
    on E: EWsInvalidProtocol do
    begin
      Refuse(E, 'invalid protocol', 505, E.Message, Result);
      Exit;
    end;
    on E: EWsInvalidUpgrade do
    begin
      Refuse(E, 'invalid upgrade', 426, E.Message + '.'#10#10 +
        'You cannot access a WebSocket server directly with a browser. ' +
        'You need a WebSocket client', Result);
      Result.Headers.Add('Upgrade', 'websocket');
      Exit;
    end;
    on E: EWsInvalidHandshake do
    begin
      Text := E.Message;
      if E.CauseName <> '' then
        Text := Text + '; ' + E.CauseText;
      Refuse(E, 'invalid handshake', 400, Text, Result);
      Exit;
    end;
    on E: Exception do
    begin
      { an error of the program: the client is not told }
      KeepHandshakeExc(E);
      LogError('opening handshake failed', E);
      Result := Reject(500, 'Failed to open a WebSocket connection.'#10 +
        'See server log for more information.'#10);
      Exit;
    end;
  end;
  Headers := Default(TWsHeaders);
  Headers.Add('Date', Email.FormatDate(False, True));
  Headers.Add('Upgrade', 'websocket');
  Headers.Add('Connection', 'Upgrade');
  Headers.Add('Sec-WebSocket-Accept', AcceptHeader);
  if ExtensionsHeader <> '' then
    Headers.Add('Sec-WebSocket-Extensions', ExtensionsHeader);
  if ProtocolHeader <> '' then
    Headers.Add('Sec-WebSocket-Protocol', ProtocolHeader);
  Result := WsCommon.MakeResponse(101, 'Switching Protocols', Headers);
end;

function TWsServerProtocol.Reject(Status: Integer; const Text: string):
  TWsResponse;
var
  Headers: TWsHeaders;
  Entry: THttpStatusEntry;
begin
  if not Http.HttpStatusByCode(Status, Entry) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.CreateFmt('%d is not a valid HTTPStatus', [Status]);
  Headers := Default(TWsHeaders);
  Headers.Add('Date', Email.FormatDate(False, True));
  Headers.Add('Connection', 'close');
  Headers.Add('Content-Length', IntToStr(Length(Text)));
  Headers.Add('Content-Type', 'text/plain; charset=utf-8');
  Result := WsCommon.MakeResponse(Status, Entry.Phrase, Headers, Text);
end;

procedure TWsServerProtocol.SendResponse(const Response: TWsResponse);
begin
  if FDebug then
  begin
    FLogger.Debug('> HTTP/1.1 %d %s', [Response.StatusCode,
      Response.ReasonPhrase]);
    LogHeaders('>', Response.Headers);
    if Response.Body <> '' then
      FLogger.Debug('> [body] (%d bytes)', [Length(Response.Body)]);
  end;
  Write(Response.Serialize);
  if Response.StatusCode = 101 then
  begin
    if FState <> wsConnecting then
      { DOWNPORT: raise -> error code }
      raise EPyAssertionError.Create('');
    State := wsOpen;
    FLogger.Info('connection open');
    Exit;
  end;
  if FAcceptCalled then
    FLogger.Info('connection rejected (%d %s)', [Response.StatusCode,
      Response.ReasonPhrase])
  else
    FLogger.Info('HTTP response sent (%d %s)', [Response.StatusCode,
      Response.ReasonPhrase]);
  SendEof;
  StartDiscard;
end;

function TWsServerProtocol.StepHandshake: Boolean;
var
  Event: TWsEvent;
  Outer: EWsInvalidMessage;

  procedure TooMuch(E: Exception; const What: string; Status: Integer);
  var
    Response: TWsResponse;
  begin
    Refuse(E, What, Status, E.Message, Response);
    SendResponse(Response);
  end;

begin
  Result := False;
  try
    if not FHttp.Step(FReader) then
      Exit;
  except
    on E: EWsRequestLineTooLong do
    begin
      TooMuch(E, 'request line too long', 414);
      Exit;
    end;
    on E: EWsHeaderLineTooLong do
    begin
      TooMuch(E, 'header fields too large', 431);
      Exit;
    end;
    on E: EWsTooManyHeaders do
    begin
      TooMuch(E, 'header fields too large', 431);
      Exit;
    end;
    on E: Exception do
    begin
      if FDebug then
        FLogger.Debug('! no valid HTTP request', [], Logging.LogKwExcInfo(
          Logging.LogExcInfo(WsCommon.ErrorName(E), E.Message)));
      Outer := EWsInvalidMessage.Create(
        'did not receive a valid HTTP request');
      try
        Outer.SetCause(E);
        KeepHandshakeExc(Outer);
      finally
        Outer.Free;
      end;
      SendEof;
      StartDiscard;
      Exit;
    end;
  end;
  Event := Default(TWsEvent);
  Event.Kind := ekRequest;
  Event.Request := FHttp.Request;
  if FDebug then
  begin
    FLogger.Debug('< %s %s %s', [Event.Request.Method, Event.Request.Path,
      Event.Request.Protocol]);
    LogHeaders('<', Event.Request.Headers);
  end;
  AddEvent(Event);
  Result := True;
end;

end.
