{ The interpreter for the programs in asyncnet_goldens.inc. It has the same
  operations as the class Program in src/asyncnet_goldens.py. }

type
  TNetProgram = class;
  TLogProtocol = class;

  { a variable: whatever kind of object it is }
  TNetVar = class
    Name: string;
    Reader: IAsyncStreamReader;
    Writer: IAsyncStreamWriter;
    Transport: IAsyncTransport;
    Server: IAsyncServer;
    Task: IAsyncTask;
    Process: IAsyncProcess;
    Sock: TPySocket;           { owned }
    Addr: TSockAddress;
    {$IFDEF WINDOWS}
    PipeServer: IAsyncPipeServer;
    {$ENDIF}
    Protocol: TLogProtocol;    { alive as long as its transport }
    Fd: Integer;               { owned, -1 without one }
    constructor Create(const AName: string);
    destructor Destroy; override;
  end;

  { the reader and writer of a server's callback }
  TNetScope = record
    Reader: IAsyncStreamReader;
    Writer: IAsyncStreamWriter;
  end;

  { an exception that ends a task }
  ECrash = class(Exception);

  TFakeTransport = class(TAsyncTransport)
  private
    FLog: TStringList;
    FAble: Boolean;
  public
    procedure PauseReading; override;
    procedure ResumeReading; override;
    function Repr: string; override;
  end;

  { logs its events; what it does besides is in the options }
  TLogProtocol = class(TAsyncProtocol)
  private
    FProgram: TNetProgram;
    FName: string;
    FOpts: TJsonValue;
    FLog: TStringList;
    FTotal: RawByteString;
    FJoined: Boolean;
    FBuf: TByteArray;
    FOuts: array[0..2] of RawByteString;
    FTransport: IAsyncTransport;
    procedure Event(const Text, Method: string);
    procedure Got(const Data: RawByteString);
  public
    function Buffered: Boolean; override;
    procedure ConnectionMade(const Transport: IAsyncTransport); override;
    procedure ConnectionLost(const Exc: IAsyncExc); override;
    procedure PauseWriting; override;
    procedure ResumeWriting; override;
    procedure DataReceived(const Data: RawByteString); override;
    function EofReceived: Boolean; override;
    function GetBuffer(SizeHint: SizeInt; out Size: SizeInt): PByte;
      override;
    procedure BufferUpdated(Count: SizeInt); override;
    procedure DatagramReceived(const Data: RawByteString;
      const Addr: TSockAddress); override;
    procedure ErrorReceived(const Exc: IAsyncExc); override;
    procedure PipeDataReceived(Fd: Integer; const Data: RawByteString);
      override;
    procedure PipeConnectionLost(Fd: Integer; const Exc: IAsyncExc);
      override;
    procedure ProcessExited; override;
    procedure Abandoned; override;
  end;

  TLogFactory = class(TInterfacedObject, IAsyncFactory)
    Prog: TNetProgram;
    Name: string;
    Opts: TJsonValue;
    Many: Boolean;
    function Make: IAsyncProtocol;
  end;

  { start_server's callback }
  TNetHandler = class
    Prog: TNetProgram;
    Proc: string;
    procedure Connected(const Reader: IAsyncStreamReader;
      const Writer: IAsyncStreamWriter);
  end;

  { add_reader's callback }
  TNetReady = class
    Prog: TNetProgram;
    Name: string;
    Sock: TPySocket;
    procedure Ready;
  end;

  TNetSpawn = class(TInterfacedObject)
    Prog: TNetProgram;
    Name, Proc: string;
    Scope: TNetScope;
    procedure Run;
  end;

  TNetProgram = class
  private
    FSource: TJsonValue;
    FTmp: string;
    FLogs: TStringList;        { names, with a TStringList each }
    FVars: TStringList;
    FEvents: TStringList;
    FNumbers: TStringList;
    FPorts: array of Integer;
    FOwned: TList;
    FLoop: TAsyncNetLoop;
    function Clean(const Text: string): string;
    function LogOf(const Name: string): TStringList;
    function Variable(const Name: string; Make: Boolean = True): TNetVar;
    procedure Drop(const Name: string);
    function EventOf(const Name: string): TAsyncEvent;
    function Number(const Name: string): string;
    procedure AddPort(const Addr: TSockAddress);
    procedure OnError(Loop: TAsyncLoop; const Context: TAsyncErrorContext);
    procedure Main;
    procedure Limited;
    procedure RunProc(const Name, Proc: string; const Scope: TNetScope);
    function Options(const Opts: TJsonValue; Server: Boolean):
      TAsyncNetOptions;
    function Factory(const Name: string; const Opts: TJsonValue;
      Many: Boolean): IAsyncFactory;
    function Where(const Name: string): TSockAddress;
    procedure Served(const Name: string; const Server: IAsyncServer);
    procedure Opened(const Name: string; const T: IAsyncTransport);
    function Temp(const Content: RawByteString): TFileIO;
    function Perform(const Op: TJsonValue; const Scope: TNetScope;
      Log: TStringList; out Res: string): Boolean;
    function OnReader(const Verb: string; const R: IAsyncStreamReader;
      const A: TJsonValue; out Res: string): Boolean;
    function OnWriter(const Verb: string; const W: IAsyncStreamWriter;
      const A: TJsonValue; out Res: string): Boolean;
    function OnTransport(const Verb: string; const T: IAsyncTransport;
      const A: TJsonValue; out Res: string): Boolean;
    function OnServer(const Verb: string; const S: IAsyncServer;
      out Res: string): Boolean;
    function OnProcess(const Verb: string; const P: IAsyncProcess;
      const A: TJsonValue; out Res: string): Boolean;
    function OnSocket(const Verb: string; const Name: string;
      const A: TJsonValue; out Res: string): Boolean;
    procedure Bad(const What: string; const Opts: TJsonValue);
    function PipesOf(const Opts: TJsonValue): TAsyncProcOptions;
  public
    constructor Create(const Source: string);
    destructor Destroy; override;
    procedure OnWarning(const Rec: TWarningRecord);
    procedure SortLog(const Name: string);
    function Run: string;
  end;

  TNetLogHandler = class(TLogHandler)
  public
    procedure Emit(var Rec: TLogRecord); override;
  end;

var
  CurrentNet: TNetProgram;
  NetLoopFactory: TAsyncLoopFactory = nil;

function Has(const Opts: TJsonValue; const Key: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(Opts.Keys) do
    Result := Result or (Opts.Keys[I] = Key);
end;

function OptText(const Opts: TJsonValue; const Key: string): string;
begin
  Result := '';
  if Has(Opts, Key) then
    Result := JsonGet(Opts, Key).StringValue;
end;

function OptNumber(const Opts: TJsonValue; const Key: string;
  Default_: Double): Double;
begin
  Result := Default_;
  if Has(Opts, Key) then
    Result := JsonGet(Opts, Key).NumberValue;
end;

function OptBool(const Opts: TJsonValue; const Key: string): Boolean;
var
  V: TJsonValue;
begin
  Result := False;
  if not Has(Opts, Key) then
    Exit;
  V := JsonGet(Opts, Key);
  Result := V.BoolValue or (V.IntValue <> 0);
end;

{ -1 for null }
function IntArg(const V: TJsonValue): Int64;
begin
  Result := -1;
  if V.Kind <> jkNull then
    Result := V.IntValue;
end;

function BytesOf(const Spec: TJsonValue): RawByteString;
var
  Text: RawByteString;
  I, N, L: Integer;
begin
  if Spec.Kind <> jkArray then
    Exit(Spec.StringValue);
  Text := Spec.Items[1].StringValue;
  N := Spec.Items[2].IntValue;
  L := Length(Text);
  Result := '';
  SetLength(Result, N * L);
  for I := 0 to N - 1 do
    Move(Text[1], Result[1 + I * L], L);
end;

function Fmt(const Data: RawByteString): string;
begin
  if Length(Data) <= 60 then
  begin
    Result := KitBytesList(TStringArray.Create(Data));
    Result := Copy(Result, 2, Length(Result) - 2);
  end
  else
    Result := Format('<%d bytes, crc %s>', [Length(Data),
      LowerCase(HexStr(crc32(0, PByte(Data), Length(Data)), 8))]);
end;

function ExcText(const Exc: IAsyncExc): string;
begin
  Result := 'None';
  if Exc <> nil then
    Result := AsyncExcRepr(Exc.Exc);
end;

{ ---- TNetVar ---- }

constructor TNetVar.Create(const AName: string);
begin
  inherited Create;
  Name := AName;
  Fd := -1;
  Addr := NoAddr;
end;

destructor TNetVar.Destroy;
begin
  Sock.Free;
  {$IFDEF UNIX}
  if Fd >= 0 then
    fpClose(Fd);
  {$ELSE}
  if Fd >= 0 then
    FileClose(THandle(Fd));
  {$ENDIF}
  inherited Destroy;
end;

{ ---- TFakeTransport ---- }

procedure TFakeTransport.PauseReading;
begin
  if not FAble then
    inherited PauseReading;
  FLog.Add('pause');
end;

procedure TFakeTransport.ResumeReading;
begin
  FLog.Add('resume');
end;

function TFakeTransport.Repr: string;
begin
  Result := '<FakeTransport>';
end;

{ ---- TLogProtocol ---- }

function TLogProtocol.Buffered: Boolean;
begin
  Result := Has(FOpts, 'buffered');
end;

procedure TLogProtocol.Event(const Text, Method: string);
begin
  FJoined := False;
  FLog.Add(Text);
  if OptText(FOpts, 'raise') = Method then
    raise EPyValueError.Create('raised in ' + Method);
end;

procedure TLogProtocol.ConnectionMade(const Transport: IAsyncTransport);
begin
  FTransport := Transport;
  FProgram.Variable(FName + '.t').Transport := Transport;
  FProgram.Variable(FName).Protocol := Self;
  Event('made', 'made');
end;

procedure TLogProtocol.ConnectionLost(const Exc: IAsyncExc);
begin
  FProgram.EventOf(FName + '.lost').SetEvent;
  Event('lost ' + ExcText(Exc), 'lost');
end;

procedure TLogProtocol.PauseWriting;
begin
  Event('pause', 'pause');
end;

procedure TLogProtocol.ResumeWriting;
begin
  Event('resume', 'resume');
end;

procedure TLogProtocol.Got(const Data: RawByteString);
begin
  if FJoined then
    FLog.Delete(FLog.Count - 1)
  else
    FTotal := '';
  FTotal := FTotal + Data;
  if Has(FOpts, 'quiet') then
    FLog.Add('data ')
  else
    FLog.Add('data ' + Fmt(FTotal));
  FJoined := True;
  if OptText(FOpts, 'raise') = 'data' then
    raise EPyValueError.Create('raised in data');
  if Has(FOpts, 'echo') then
    FTransport.Write(Data);
  if Has(FOpts, 'closeon') and (Pos(OptText(FOpts, 'closeon'), FTotal) > 0)
    then
    FTransport.Close;
  FProgram.EventOf(FName + '.data').SetEvent;
end;

procedure TLogProtocol.DataReceived(const Data: RawByteString);
begin
  Got(Data);
end;

function TLogProtocol.EofReceived: Boolean;
begin
  FProgram.EventOf(FName + '.eof').SetEvent;
  Event('eof', 'eof');
  Result := OptBool(FOpts, 'eof');
end;

function TLogProtocol.GetBuffer(SizeHint: SizeInt; out Size: SizeInt): PByte;
begin
  if OptText(FOpts, 'raise') = 'get_buffer' then
    raise EPyValueError.Create('raised in get_buffer');
  Size := Trunc(OptNumber(FOpts, 'buffered', 0));
  SetLength(FBuf, Size);
  Result := @FBuf[0];
end;

procedure TLogProtocol.BufferUpdated(Count: SizeInt);
var
  Data: RawByteString;
begin
  SetString(Data, PAnsiChar(@FBuf[0]), Count);
  Got(Data);
end;

procedure TLogProtocol.DatagramReceived(const Data: RawByteString;
  const Addr: TSockAddress);
begin
  FProgram.EventOf(FName + '.data').SetEvent;
  Event('dgram ' + Fmt(Data), 'dgram');
  if Has(FOpts, 'echo') then
    FTransport.SendTo(Data, Addr);
end;

procedure TLogProtocol.ErrorReceived(const Exc: IAsyncExc);
begin
  FProgram.EventOf(FName + '.err').SetEvent;
  Event('error ' + AsyncExcRepr(Exc.Exc), 'error');
end;

procedure TLogProtocol.PipeDataReceived(Fd: Integer;
  const Data: RawByteString);
begin
  FOuts[Fd] := FOuts[Fd] + Data;
  FProgram.EventOf(FName + '.data').SetEvent;
end;

procedure TLogProtocol.PipeConnectionLost(Fd: Integer; const Exc: IAsyncExc);
begin
  FProgram.LogOf(FName + ' fd ' + IntToStr(Fd)).Add('pipe lost ' +
    ExcText(Exc) + ' ' + Fmt(FOuts[Fd]));
end;

procedure TLogProtocol.ProcessExited;
var
  Code: Integer;
begin
  (FTransport as IAsyncProcessTransport).GetReturnCode(Code);
  Event('exited ' + IntToStr(Code), 'exited');
end;

procedure TLogProtocol.Abandoned;
begin
  FTransport := nil;
end;

function TLogFactory.Make: IAsyncProtocol;
var
  P: TLogProtocol;
begin
  if OptText(Opts, 'raise') = 'factory' then
    raise EPyValueError.Create('raised in factory');
  P := TLogProtocol.Create;
  Result := P;
  P.FProgram := Prog;
  P.FName := Name;
  if Many then
    P.FName := Prog.Number(Name);
  P.FOpts := Opts;
  P.FLog := Prog.LogOf(P.FName);
end;

procedure TNetHandler.Connected(const Reader: IAsyncStreamReader;
  const Writer: IAsyncStreamWriter);
var
  Scope: TNetScope;
begin
  Scope.Reader := Reader;
  Scope.Writer := Writer;
  Prog.RunProc(Prog.Number(Proc), Proc, Scope);
end;

procedure TNetReady.Ready;
begin
  Prog.LogOf(Name + ' reader').Add(Fmt(Sock.RecvStr(100)));
  Prog.EventOf(Name + '.read').SetEvent;
end;

procedure TNetSpawn.Run;
begin
  Prog.RunProc(Name, Proc, Scope);
end;

procedure TNetLogHandler.Emit(var Rec: TLogRecord);
begin
  if CurrentNet = nil then
    Exit;
  if Rec.LevelNo >= LOG_WARNING then
    CurrentNet.LogOf('loop').Add(Rec.LevelName + ' ' +
      LogRecordGetMessage(Rec))
  else
    CurrentNet.LogOf('debug').Add(Rec.LevelName + ' ' +
      LogRecordGetMessage(Rec));
end;

{ ---- TNetProgram ---- }

constructor TNetProgram.Create(const Source: string);

  function List: TStringList;
  begin
    Result := TStringList.Create;
    Result.CaseSensitive := True;
    Result.OwnsObjects := True;
  end;

begin
  inherited Create;
  FSource := JsonParse(Source);
  FLogs := List;
  FVars := List;
  FEvents := List;
  FNumbers := TStringList.Create;
  FOwned := TList.Create;
  FTmp := GetTempDir(False) + 'net' + IntToStr(GetProcessID);
  CreateDir(FTmp);
end;

destructor TNetProgram.Destroy;
var
  I: Integer;
  Info: TSearchRec;
begin
  FVars.Free;
  FEvents.Free;
  FNumbers.Free;
  for I := 0 to FOwned.Count - 1 do
    TObject(FOwned[I]).Free;
  FOwned.Free;
  FLogs.Free;
  if FindFirst(FTmp + PathDelim + '*', faAnyFile, Info) = 0 then
    repeat
      if (Info.Name <> '.') and (Info.Name <> '..') then
        DeleteFile(FTmp + PathDelim + Info.Name);
    until FindNext(Info) <> 0;
  FindClose(Info);
  RemoveDir(FTmp);
  inherited Destroy;
end;

{ replaces the digits after Prefix; Hex for hexadecimal ones }
function MaskDigits(const Text, Prefix, Mask: string; Hex: Boolean): string;
var
  I, J: Integer;
  Digits: TSysCharSet;
begin
  Digits := ['0'..'9'];
  if Hex then
    Digits := ['0'..'9', 'a'..'f'];
  Result := Text;
  I := Pos(Prefix, Result);
  while I > 0 do
  begin
    J := I + Length(Prefix);
    while (J <= Length(Result)) and (Result[J] in Digits) do
      Inc(J);
    if J > I + Length(Prefix) then
    begin
      Delete(Result, I + Length(Prefix), J - I - Length(Prefix));
      Insert(Mask, Result, I + Length(Prefix));
    end;
    I := Pos(Prefix, Result, I + Length(Prefix));
  end;
end;

{$IFDEF WINDOWS}
{ without " created at FILE:LINE", which debug mode adds }
function WithoutPlaces(const Text: string): string;
const
  Created = ' created at ';
var
  P, E: Integer;
begin
  Result := Text;
  P := Pos(Created, Result);
  while P > 0 do
  begin
    E := P + Length(Created);
    while (E <= Length(Result)) and not (Result[E] in [' ', '>']) do
      Inc(E);
    if (E <= Length(Result)) and (Result[E] = '>') then
      Delete(Result, P, E - P)
    else
      P := E;
    P := Pos(Created, Result, P);
  end;
end;

{ how far a read is when a debug message is written is a matter of luck }
function WithoutFutures(const Text: string): string;
var
  P, E: Integer;
begin
  Result := Text;
  P := Pos('read=<', Result);
  while P > 0 do
  begin
    E := Pos('>', Result, P);
    Result := Copy(Result, 1, P + 4) + 'F' + Copy(Result, E + 1, MaxInt);
    P := Pos('read=<', Result, P + 1);
  end;
end;
{$ENDIF}

function TNetProgram.Clean(const Text: string): string;
{$IFDEF WINDOWS}
const
  WINE_TEXTS: array[0..4, 0..1] of string = (
    ('''Connection refused''',
     '''The remote computer refused the network connection'''),
    ('''Broken pipe''', '''The pipe has been ended'''),
    ('''File not found''', '''The system cannot find the file specified'''),
    ('''Directory name invalid''', '''The directory name is invalid'''),
    { a datagram to a port where nobody is: Wine has another error, too }
    ('error ConnectionRefusedError(22, ''The remote computer refused the ' +
     'network connection'', None, 1225, None)',
     'error OSError(22, ''No service is operating at the destination ' +
     'network endpoint on the remote system'', None, 1234, None)'));
{$ENDIF}
var
  I, P, E: Integer;
  Port, Name: string;
begin
  Result := StringReplace(Text, FTmp, 'DIR', [rfReplaceAll]);
  for I := 0 to High(FPorts) do
  begin
    Port := IntToStr(FPorts[I]);
    P := Pos(Port, Result);
    while P > 0 do
    begin
      E := P + Length(Port);
      { a checksum such as 41876a99 can start with the digits of a port, and
        "46860 bytes" can be the same number }
      if ((P = 1) or not (Result[P - 1] in ['0'..'9', 'a'..'z'])) and
        ((E > Length(Result)) or
        not (Result[E] in ['0'..'9', 'a'..'z'])) and
        (Copy(Result, E, 6) <> ' bytes') then
      begin
        Delete(Result, P, Length(Port));
        Insert('PORT', Result, P);
      end;
      P := Pos(Port, Result, P + 1);
    end;
  end;
  Result := MaskDigits(Result, 'fd=', 'N', False);
  { OpenSSL 3.2 and later have another text for this error }
  Result := StringReplace(Result, '[SSL] record layer failure',
    '[SSL: WRONG_VERSION_NUMBER] wrong version number', [rfReplaceAll]);
  Result := MaskDigits(Result, 'pid=', 'N', False);
  Result := MaskDigits(Result, '<Process ', 'N', False);
  Result := MaskDigits(Result, '<PipeHandle handle=', 'N', False);
  Result := MaskDigits(Result, 'pid ', 'N', False);
  Result := MaskDigits(Result, 'pipe ', 'N', False);
  P := Pos(' took ', Result);
  while P > 0 do
  begin
    E := P + 6;
    while (E <= Length(Result)) and (Result[E] in ['0'..'9', '.', ' ']) do
      Inc(E);
    if Copy(Result, E, 2) = 'ms' then
      Result := Copy(Result, 1, P + 5) + 'T ' + Copy(Result, E, MaxInt);
    P := Pos(' took ', Result, P + 1);
  end;
  for Name in TStringArray.Create('Protocol', 'Buffered', 'Datagram',
    'Process') do
    Result := StringReplace(Result, '<TLog' + Name + ' object',
      '<Log object', [rfReplaceAll]);
  Result := MaskDigits(Result, ' at 0x', '', True);
  {$IFDEF WINDOWS}
  Result := StringReplace(Result, PythonReprStr(ParamStr(0)), '''EXE''',
    [rfReplaceAll]);
  Result := StringReplace(Result, 'asyncwin-' + IntToStr(GetProcessID),
    'asyncwin-N', [rfReplaceAll]);
  Result := WithoutPlaces(Result);
  { Wine has other texts for the errors than Windows }
  for I := 0 to High(WINE_TEXTS) do
    Result := StringReplace(Result, WINE_TEXTS[I, 0], WINE_TEXTS[I, 1],
      [rfReplaceAll]);
  { OpenSSL decides how long its messages are }
  Result := MaskDigits(Result, 'finished result=', 'N', False);
  { an unknown command, as the cmd.exe wants it }
  Result := StringReplace(Result, 'return code 9009', 'return code 1',
    [rfReplaceAll]);
  {$ENDIF}
  P := Pos(' (_ssl.c:', Result);
  while P > 0 do
  begin
    Delete(Result, P, Pos(')', Result, P) - P + 1);
    P := Pos(' (_ssl.c:', Result);
  end;
end;

function TNetProgram.LogOf(const Name: string): TStringList;
var
  I: Integer;
begin
  I := FLogs.IndexOf(Name);
  if I < 0 then
    I := FLogs.AddObject(Name, TStringList.Create);
  Result := TStringList(FLogs.Objects[I]);
end;

function TNetProgram.Variable(const Name: string; Make: Boolean): TNetVar;
var
  I: Integer;
begin
  I := FVars.IndexOf(Name);
  if I < 0 then
  begin
    if not Make then
      Exit(nil);
    I := FVars.AddObject(Name, TNetVar.Create(Name));
  end;
  Result := TNetVar(FVars.Objects[I]);
end;

procedure TNetProgram.Drop(const Name: string);
var
  I: Integer;
begin
  I := FVars.IndexOf(Name);
  if I >= 0 then
    FVars.Delete(I);
end;

function TNetProgram.EventOf(const Name: string): TAsyncEvent;
var
  I: Integer;
begin
  I := FEvents.IndexOf(Name);
  if I < 0 then
    I := FEvents.AddObject(Name, TAsyncEvent.Create);
  Result := TAsyncEvent(FEvents.Objects[I]);
end;

function TNetProgram.Number(const Name: string): string;
var
  N: Integer;
begin
  N := StrToIntDef(FNumbers.Values[Name], 0) + 1;
  FNumbers.Values[Name] := IntToStr(N);
  Result := Name + '#' + IntToStr(N);
end;

procedure TNetProgram.AddPort(const Addr: TSockAddress);
begin
  if not (Addr.Shape in [asInet, asInet6]) then
    Exit;
  SetLength(FPorts, Length(FPorts) + 1);
  FPorts[High(FPorts)] := Addr.Port;
end;

procedure TNetProgram.OnError(Loop: TAsyncLoop;
  const Context: TAsyncErrorContext);
var
  Text: string;
  P: Integer;
begin
  Text := Context.Message;
  P := Pos(' in callback ', Text);
  if P > 0 then
    Text := Copy(Text, 1, P + 11);
  if Context.Exc <> nil then
    Text := Text + ' | ' + AsyncExcRepr(Context.Exc)
  else
    Text := Text + ' | None';
  LogOf('loop').Add(Text);
end;

procedure TNetProgram.Main;
var
  I: Integer;
begin
  FLoop.ExceptionHandler := @OnError;
  if Has(FSource, 'debug') then
  begin
    FLoop.Debug := True;
    FLoop.SlowCallbackDuration := 1;
    LogGetLogger('asyncio').SetLevel(LOG_DEBUG);
  end;
  RunProc('main', 'main', Default(TNetScope));
  for I := 1 to 5 do
    AsyncSleep(0);
end;

procedure TNetProgram.Limited;
begin
  FLoop := AsyncNetLoop;
  AsyncWaitFor(Coro(@Main), 20);
end;

procedure TNetProgram.OnWarning(const Rec: TWarningRecord);
begin
  LogOf('warnings').Add(Rec.CategoryName + ' ' + Rec.Message);
end;

procedure TNetProgram.SortLog(const Name: string);
const
  {$IFDEF UNIX}
  Child = '<_UnixSubprocessTransport';
  {$ELSE}
  Child = '<_WindowsSubprocessTransport';
  {$ENDIF}
var
  Log: TStringList;
  I, J, P: Integer;
  Processes: Boolean;
begin
  Log := LogOf(Name);
  Processes := Pos('exec"', Json.JsonDump(FSource)) > 0;
  for I := Log.Count - 1 downto 0 do
    if (Copy(Log[I], 1, 13) = 'DEBUG Close <') or
      (Pos('communicate: stdin got', Log[I]) > 0) or (Processes and
      (Copy(Log[I], Length(Log[I]) - 18, 19) = ' was closed by peer')) then
      Log.Delete(I)
    else
    begin
      { which pipes are still open when a child ends is a matter of luck }
      P := Pos(Child, Log[I]);
      if (P > 0) and (Copy(Log[I], 1, 5) = 'INFO ') then
        Log[I] := Copy(Log[I], 1, P + Length(Child) - 1) +
          Copy(Log[I], RPos('>', Log[I]), MaxInt);
      {$IFDEF WINDOWS}
      Log[I] := WithoutFutures(Log[I]);
      {$ENDIF}
      Log[I] := Clean(Log[I]);
    end;
  for I := 1 to Log.Count - 1 do
  begin
    J := I;
    while (J > 0) and (CompareStr(Log[J - 1], Log[J]) > 0) do
    begin
      Log.Exchange(J - 1, J);
      Dec(J);
    end;
  end;
end;

function TNetProgram.Run: string;
var
  Names: TStringArray;
  I, J, Best: Integer;
  Log: TStringList;
  Swap: string;
  Keep: TCatchWarnings;
begin
  CurrentNet := Self;
  Keep := nil;
  if Has(FSource, 'debug') then
  begin
    Keep := TCatchWarnings.Create(DefaultWarnings);
    Keep.Enter;
    DefaultWarnings.SimpleFilterStr('always');
    DefaultWarnings.OnShowWarning := @OnWarning;
  end;
  try
    AsyncRun(Coro(@Limited), adDefault, NetLoopFactory);
  except
    on E: Exception do
      LogOf('main').Add('- ' + AsyncExcRepr(E));
  end;
  FLoop := nil;
  LogGetLogger('asyncio').SetLevel(LOG_NOTSET);
  if Keep <> nil then
  begin
    { what was not closed gives warnings }
    FVars.Clear;
    FEvents.Clear;
    Keep.Exit(Default(TContextExcInfo));
    Keep.Free;
    { tasks and transports come in any order }
    SortLog('debug');
    SortLog('warnings');
  end;
  CurrentNet := nil;
  Names := nil;
  SetLength(Names, FLogs.Count);
  for I := 0 to FLogs.Count - 1 do
    Names[I] := FLogs[I];
  Result := '';
  for I := 0 to High(Names) do
  begin
    Best := I;
    for J := I + 1 to High(Names) do
      if CompareStr(Names[J], Names[Best]) < 0 then
        Best := J;
    Swap := Names[I];
    Names[I] := Names[Best];
    Names[Best] := Swap;
    Log := LogOf(Names[I]);
    if Log.Count = 0 then
      Continue;
    Result := Result + '[' + Names[I] + ']'#10;
    for J := 0 to Log.Count - 1 do
      Result := Result + Log[J] + #10;
  end;
  if Result <> '' then
    SetLength(Result, Length(Result) - 1);
  Result := Clean(Result);
end;

procedure TNetProgram.RunProc(const Name, Proc: string;
  const Scope: TNetScope);
var
  Ops: TJsonValue;
  Verb, Res: string;
  Log: TStringList;
  I: Integer;
begin
  Log := LogOf(Name);
  Ops := JsonGet(FSource, Proc);
  for I := 0 to High(Ops.Items) do
  begin
    Verb := Ops.Items[I].Items[0].StringValue;
    try
      if Perform(Ops.Items[I], Scope, Log, Res) then
        Log.Add(Verb + ' ' + Res);
    except
      on E: ECrash do
        raise EPyRuntimeError.Create(E.Message);
      on E: EAsyncCancelledError do
      begin
        Log.Add(Verb + ' cancelled');
        raise;
      end;
      on E: EAsyncGeneratorExit do
        raise;
      on E: Exception do
        Log.Add(Verb + ' !' + AsyncExcRepr(E));
    end;
  end;
end;

function TNetProgram.Options(const Opts: TJsonValue; Server: Boolean):
  TAsyncNetOptions;
var
  Ctx: TSSLContext;
  CertFile, Tls: string;
  F: TFileStream;
begin
  Result := AsyncOptions;
  if Has(Opts, 'limit') then
    Result.Limit := Trunc(OptNumber(Opts, 'limit', 0));
  Result.ServerHostname := OptText(Opts, 'server_hostname');
  Result.SslHandshakeTimeout := OptNumber(Opts, 'ssl_handshake_timeout',
    ASYNC_NONE);
  Result.SslShutdownTimeout := OptNumber(Opts, 'ssl_shutdown_timeout',
    ASYNC_NONE);
  Result.HappyEyeballsDelay := OptNumber(Opts, 'happy_eyeballs_delay',
    ASYNC_NONE);
  Result.Interleave := Trunc(OptNumber(Opts, 'interleave', 0));
  Result.AllErrors := OptBool(Opts, 'all_errors');
  Result.NoStartServing := Has(Opts, 'start_serving');
  Result.Family := Trunc(OptNumber(Opts, 'family', 0));
  if Result.Family = 10 then
    Result.Family := AF_INET6;
  if not Has(Opts, 'tls') then
    Exit;
  CertFile := FTmp + PathDelim + 'cert.pem';
  if not FileExists(CertFile) then
  begin
    F := TFileStream.Create(CertFile, fmCreate);
    F.WriteBuffer(KitKeyCert[1], Length(KitKeyCert));
    F.Free;
  end;
  Tls := OptText(Opts, 'tls');
  if Server then
  begin
    Ctx := TSSLContext.Create(PROTOCOL_TLS_SERVER);
    Ctx.LoadCertChain(CertFile);
  end
  else if Tls = 'unknown' then
    Ctx := CreateDefaultContext(PurposeServerAuth, CertFile, '', '')
  else
    Ctx := CreateDefaultContext(PurposeServerAuth, '', '', KitCaCert);
  FOwned.Add(Ctx);
  if Tls = '1.2' then
    Ctx.MaximumVersion := TLSVersion_TLSv1_2;
  Result.Ssl := Ctx;
end;

function TNetProgram.Factory(const Name: string; const Opts: TJsonValue;
  Many: Boolean): IAsyncFactory;
var
  F: TLogFactory;
begin
  F := TLogFactory.Create;
  Result := F;
  F.Prog := Self;
  F.Name := Name;
  F.Opts := Opts;
  F.Many := Many;
end;

function TNetProgram.Where(const Name: string): TSockAddress;
var
  S: TPySocket;
  V: TNetVar;
begin
  V := Variable(Name + '.addr', False);
  if V <> nil then
    Exit(V.Addr);
  S := TPySocket.Create(AF_INET, SOCK_STREAM);
  S.Bind(InetAddr('127.0.0.1', 0));
  Result := S.GetSockName;
  S.Free;
  AddPort(Result);
end;

procedure TNetProgram.Served(const Name: string; const Server: IAsyncServer);
begin
  Drop(Name);
  Variable(Name).Server := Server;
  if Server.SocketCount = 0 then
    Exit;
  Variable(Name + '.addr').Addr := Server.Sockets[0].GetSockName;
  AddPort(Variable(Name + '.addr').Addr);
end;

procedure TNetProgram.Opened(const Name: string; const T: IAsyncTransport);
begin
  Variable(Name + '.t').Transport := T;
  AddPort(T.SockName);
end;

function TNetProgram.Temp(const Content: RawByteString): TFileIO;
var
  Name: string;
  F: TFileStream;
begin
  { Windows does not replace a file that is open }
  Name := FTmp + PathDelim + 'file' + IntToStr(FOwned.Count);
  F := TFileStream.Create(Name, fmCreate);
  if Content <> '' then
    F.WriteBuffer(Content[1], Length(Content));
  F.Free;
  Result := TFileIO.Create(Name, 'r');
  FOwned.Add(Result);
end;

function PyBool(B: Boolean): string;
begin
  Result := KitBool(B);
end;

function TNetProgram.OnReader(const Verb: string;
  const R: IAsyncStreamReader; const A: TJsonValue; out Res: string):
  Boolean;
var
  Line: RawByteString;
begin
  Result := True;
  Res := '';
  case Verb of
    'rl': Res := Fmt(R.ReadLine);
    'rn': Res := Fmt(R.Read(A.Items[2].IntValue));
    'rx': Res := Fmt(R.ReadExactly(A.Items[2].IntValue));
    'ru': Res := Fmt(R.ReadUntil(BytesOf(A.Items[2])));
    'all':
      while R.Next(Line) do
      begin
        if Res <> '' then
          Res := Res + ' ';
        Res := Res + Fmt(Line);
      end;
    'ateof': Res := PyBool(R.AtEof);
    'repr': Res := R.Repr;
    'exc': Res := ExcText(R.GetExc);
  else
    Result := False;
    case Verb of
      'feed': R.FeedData(BytesOf(A.Items[2]));
      'feedeof': R.FeedEof;
      'setexc': R.SetExc(TAsyncExc.Create(EPyValueError.Create(
        A.Items[2].StringValue)));
      'settransport': R.SetTransport(Variable(A.Items[2].StringValue).
        Transport);
      'skip': R.Read;
    else
      raise Exception.Create('unknown ' + Verb);
    end;
  end;
end;

function Chunks(const A: TJsonValue): TRawByteStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A.Items));
  for I := 0 to High(A.Items) do
    Result[I] := BytesOf(A.Items[I]);
end;

function TNetProgram.OnTransport(const Verb: string;
  const T: IAsyncTransport; const A: TJsonValue; out Res: string): Boolean;
var
  Low, High: Int64;
  Peer: string;
begin
  Result := True;
  Res := '';
  case Verb of
    'caneof': Res := PyBool(T.CanWriteEof);
    'closing': Res := PyBool(T.IsClosing);
    'getlimits':
      begin
        T.GetWriteBufferLimits(Low, High);
        Res := Format('(%d, %d)', [Low, High]);
      end;
    'bufsize': Res := IntToStr(T.GetWriteBufferSize);
    'reading': Res := PyBool(T.IsReading);
    'trepr', 'repr': Res := T.Repr;
    'extra':
      begin
        Peer := 'None';
        if T.PeerName.Shape = asUnix then
          Peer := AddrRepr(T.PeerName)
        else if T.PeerName.Shape <> asNone then
          Peer := T.PeerName.Host;
        Res := 'socket ' + PyBool(T.Socket <> nil) + ' peer ' + Peer +
          ' ssl ';
        if T.SslObject = nil then
          Res := Res + 'None'
        else
          Res := Res + T.SslObject.Version;
      end;
    'cert':
      with T.SslObject.GetPeerCert do
        Res := '{''' + Subject[System.High(Subject)][0].Key + ''': ''' +
          Subject[System.High(Subject)][0].Value + '''}';
  else
    Result := False;
    case Verb of
      'w': T.Write(BytesOf(A.Items[2]));
      'wl': T.WriteLines(Chunks(A.Items[2]));
      'eof': T.WriteEof;
      'close': T.Close;
      'abort': T.Abort;
      'limits': T.SetWriteBufferLimits(IntArg(A.Items[2]),
        IntArg(A.Items[3]));
      'pausereading': T.PauseReading;
      'resumereading': T.ResumeReading;
    else
      raise Exception.Create('unknown ' + Verb);
    end;
  end;
end;

function TNetProgram.OnWriter(const Verb: string;
  const W: IAsyncStreamWriter; const A: TJsonValue; out Res: string):
  Boolean;
var
  Opt: TAsyncNetOptions;
begin
  Result := False;
  Res := '';
  case Verb of
    'w': W.Write(BytesOf(A.Items[2]));
    'wl': W.WriteLines(Chunks(A.Items[2]));
    'eof': W.WriteEof;
    'drain': W.Drain;
    'close': W.Close;
    'waitclosed': W.WaitClosed;
    'starttls':
      begin
        Opt := Options(A.Items[3], A.Items[2].BoolValue);
        W.StartTls(Opt.Ssl, Opt.ServerHostname, Opt.SslHandshakeTimeout,
          Opt.SslShutdownTimeout);
      end;
    'repr':
      begin
        Result := True;
        Res := W.Repr;
      end;
  else
    Result := OnTransport(Verb, W.Transport, A, Res);
  end;
end;

function TNetProgram.OnServer(const Verb: string; const S: IAsyncServer;
  out Res: string): Boolean;
begin
  Result := False;
  Res := '';
  case Verb of
    'sclose': S.Close;
    'swaitclosed': S.WaitClosed;
    'sstart': S.StartServing;
    'forever': S.ServeForever;
  else
    Result := True;
    case Verb of
      'serving': Res := PyBool(S.IsServing);
      'sockets': Res := IntToStr(S.SocketCount);
      'repr': Res := S.Repr;
    else
      raise Exception.Create('unknown ' + Verb);
    end;
  end;
end;

function CodeText(Known: Boolean; Code: Integer): string;
begin
  Result := 'None';
  if Known then
    Result := IntToStr(Code);
end;

function TNetProgram.OnProcess(const Verb: string; const P: IAsyncProcess;
  const A: TJsonValue; out Res: string): Boolean;
var
  Code: Integer;
  Known: Boolean;
  Out_, Err: RawByteString;
begin
  Result := True;
  Res := '';
  case Verb of
    'pwait': Res := IntToStr(P.Wait);
    'repr': Res := P.Repr;
    'pcode':
      begin
        Known := P.GetReturnCode(Code);
        Res := CodeText(Known, Code);
      end;
    'comm':
      begin
        P.Communicate(BytesOf(A.Items[2]), A.Items[2].Kind <> jkNull, Out_,
          Err);
        if P.Stdout = nil then
          Res := 'None'
        else
          Res := Fmt(Out_);
        if P.Stderr = nil then
          Res := Res + ' None'
        else
          Res := Res + ' ' + Fmt(Err);
      end;
  else
    Result := False;
    case Verb of
      'psignal': P.SendSignal(A.Items[2].IntValue);
      'pterm': P.Terminate;
      'pkill': P.Kill;
    else
      raise Exception.Create('unknown ' + Verb);
    end;
  end;
end;

function TNetProgram.OnSocket(const Verb, Name: string; const A: TJsonValue;
  out Res: string): Boolean;
var
  S, S2: TPySocket;
  V: TNetVar;
  Data: RawByteString;
  Addr: TSockAddress;
  Buf: TByteArray;
  N: Int64;
  F: TFileIO;
  Kind: Integer;
  Text: string;
  R: TNetReady;
begin
  Result := False;
  Res := '';
  V := Variable(Name);
  S := V.Sock;
  case Verb of
    'sockpair':
      begin
        Drop(Name);
        SocketPair(S, S2);
        S.SetBlocking(False);
        S2.SetBlocking(False);
        Variable(Name).Sock := S;
        Variable(A.Items[2].StringValue).Sock := S2;
      end;
    'socks':
      begin
        Drop(Name);
        Text := A.Items[2].StringValue;
        Kind := SOCK_STREAM;
        if Text = 'udp' then
          Kind := SOCK_DGRAM;
        S := TPySocket.Create(AF_INET, Kind);
        S.SetBlocking(False);
        Variable(Name).Sock := S;
        if Text = 'client' then
          Exit;
        S.Bind(InetAddr('127.0.0.1', 0));
        if Text = 'server' then
          S.Listen;
        Variable(Name + '.addr').Addr := S.GetSockName;
        AddPort(S.GetSockName);
      end;
    'srecv':
      begin
        Res := Fmt(FLoop.SockRecv(S, A.Items[2].IntValue));
        Result := True;
      end;
    'srecvall':
      begin
        Data := FLoop.SockRecv(S, 65536);
        Text := '';
        while Data <> '' do
        begin
          Text := Text + Data;
          Data := FLoop.SockRecv(S, 65536);
        end;
        Res := Fmt(Text);
        Result := True;
      end;
    'srecvinto':
      begin
        Buf := nil;
        SetLength(Buf, A.Items[2].IntValue);
        N := FLoop.SockRecvInto(S, @Buf[0], Length(Buf));
        SetString(Data, PAnsiChar(@Buf[0]), N);
        Res := IntToStr(N) + ' ' + Fmt(Data);
        Result := True;
      end;
    'srecvfrom':
      begin
        Data := FLoop.SockRecvFrom(S, A.Items[2].IntValue, Addr);
        Res := Fmt(Data) + ' ' + Addr.Host;
        Result := True;
      end;
    'srecvfrominto':
      begin
        Buf := nil;
        SetLength(Buf, A.Items[2].IntValue);
        N := FLoop.SockRecvFromInto(S, @Buf[0], Length(Buf), Addr);
        SetString(Data, PAnsiChar(@Buf[0]), N);
        Res := IntToStr(N) + ' ' + Fmt(Data) + ' ' + Addr.Host;
        Result := True;
      end;
    'ssendall': FLoop.SockSendAll(S, BytesOf(A.Items[2]));
    'ssendto':
      begin
        Res := IntToStr(FLoop.SockSendTo(S, BytesOf(A.Items[2]),
          Where(A.Items[3].StringValue)));
        Result := True;
      end;
    'sconnect':
      begin
        FLoop.SockConnect(S, Where(A.Items[2].StringValue));
        AddPort(S.GetSockName);
      end;
    'saccept':
      begin
        S := FLoop.SockAccept(S, Addr);
        Variable(A.Items[2].StringValue).Sock := S;
        Res := Addr.Host;
        Result := True;
      end;
    'sockclose': S.Close;
    'ssendfile':
      begin
        F := Temp(BytesOf(A.Items[2]));
        N := A.Items[4].IntValue;
        if A.Items[4].Kind = jkNull then
          N := -1;
        N := FLoop.SockSendFile(S, F, A.Items[3].IntValue, N);
        Res := IntToStr(N) + ' ' + IntToStr(F.Tell);
        Result := True;
      end;
    'addreader':
      begin
        if S = nil then
          S := V.Transport.Socket;
        R := TNetReady.Create;
        FOwned.Add(R);
        R.Prog := Self;
        R.Name := Name;
        R.Sock := S;
        try
          FLoop.AddReader(S.Fileno, AsyncFn(@R.Ready, 'ready'));
        except
          on E: EPyRuntimeError do
          begin
            if E.Message = '' then
              raise;
            raise EPyRuntimeError.Create(StringReplace(E.Message,
              IntToStr(S.Fileno), 'N', []));
          end;
        end;
      end;
    'removereader':
      begin
        Res := PyBool(FLoop.RemoveReader(S.Fileno));
        Result := True;
      end;
  else
    raise Exception.Create('unknown ' + Verb);
  end;
end;

procedure TNetProgram.Bad(const What: string; const Opts: TJsonValue);
var
  Opt: TAsyncNetOptions;
  F: IAsyncFactory;
  T: IAsyncTransport;
  P: IAsyncProtocol;
  Host, Kind: string;
  Port, Family, K: Integer;

  function Address(const Key: string): TSockAddress;
  var
    V: TJsonValue;
  begin
    Result := NoAddr;
    if not Has(Opts, Key) then
      Exit;
    V := JsonGet(Opts, Key);
    Result := InetAddr(V.Items[0].StringValue, V.Items[1].IntValue);
  end;

begin
  Opt := Options(Opts, False);
  Kind := OptText(Opts, 'sock');
  if Kind <> '' then
  begin
    Family := AF_INET;
    K := SOCK_STREAM;
    {$IFDEF UNIX}
    if Kind = 'unix' then
      Family := AF_UNIX;
    {$ENDIF}
    if Kind = 'dgram' then
      K := SOCK_DGRAM;
    Opt.Sock := TPySocket.Create(Family, K);
  end;
  F := AsyncFactory(TAsyncProtocol);
  Host := OptText(Opts, 'host');
  Port := Trunc(OptNumber(Opts, 'port', NO_PORT));
  case What of
    'create_connection':
      begin
        if Has(Opts, 'local_addr') then
        begin
          Opt.LocalHost := Address('local_addr').Host;
          Opt.LocalPort := Address('local_addr').Port;
        end;
        FLoop.CreateConnection(F, Host, Port, Opt, T, P);
      end;
    'create_server': FLoop.CreateServer(F, Host, Port, Opt);
    'create_unix_connection':
      FLoop.CreateUnixConnection(F, OptText(Opts, 'path'), Opt, T, P);
    'create_unix_server':
      FLoop.CreateUnixServer(F, OptText(Opts, 'path'), Opt);
    'create_datagram_endpoint':
      FLoop.CreateDatagramEndpoint(F, Address('local_addr'),
        Address('remote_addr'), Opt, T, P);
  end;
end;

{$IFDEF WINDOWS}
function PipeAddress(const Name: string): string;
begin
  Result := '\\.\pipe\asyncwin-' + IntToStr(GetProcessID) + '-' + Name;
end;
{$ENDIF}

function TNetProgram.PipesOf(const Opts: TJsonValue): TAsyncProcOptions;
var
  V: TJsonValue;
  I: Integer;

  function Mode(const Key: string): Integer;
  begin
    Result := ASYNC_PIPE;
    case OptText(Opts, Key) of
      'none': Result := ASYNC_INHERIT;
      'null': Result := ASYNC_DEVNULL;
      'stdout': Result := ASYNC_STDOUT;
    end;
  end;

begin
  Result := AsyncProcOptions(Mode('stdin'), Mode('stdout'), Mode('stderr'));
  Result.Cwd := OptText(Opts, 'cwd');
  if Has(Opts, 'limit') then
    Result.Limit := Trunc(OptNumber(Opts, 'limit', 0));
  if Has(Opts, 'env') then
  begin
    Result.UseEnv := True;
    V := JsonGet(Opts, 'env');
    SetLength(Result.Env, Length(V.Keys));
    for I := 0 to High(V.Keys) do
      Result.Env[I] := V.Keys[I] + '=' + V.Values[I].StringValue;
  end;
end;

function TNetProgram.Perform(const Op: TJsonValue; const Scope: TNetScope;
  Log: TStringList; out Res: string): Boolean;
var
  Verb, Name: string;
  Opt: TAsyncNetOptions;
  PipeOpt: TAsyncProcOptions;
  V: TNetVar;
  T: IAsyncTransport;
  PT: IAsyncProcessTransport;
  P: IAsyncProtocol;
  R: IAsyncStreamReader;
  W: IAsyncStreamWriter;
  S: IAsyncServer;
  Pr: IAsyncProcess;
  Addr: TSockAddress;
  H: TNetHandler;
  Sp: TNetSpawn;
  Keep: IInterface;
  Fn: TAsyncFn;
  Fake: TFakeTransport;
  F: TFileIO;
  Infos: TAddrInfoArray;
  Done, Pending: TAsyncFutureArray;
  Args: TStringArray;
  I, Code: Integer;
  N: Int64;
  Known: Boolean;
  Host, Service: string;
  {$IFDEF UNIX}
  Fds: TFilDes;
  {$ELSE}
  Fds: array[0..1] of Integer;
  {$ENDIF}

  function Arg(I: Integer): TJsonValue;
  begin
    Result := Op.Items[I];
  end;

begin
  Result := False;
  Res := '';
  Verb := Op.Items[0].StringValue;
  Name := '';
  if Length(Op.Items) > 1 then
    Name := Arg(1).StringValue;
  case Verb of
    'log': Log.Add(Name);
    'crash': raise ECrash.Create(Name);
    'yield':
      for I := 1 to Arg(1).IntValue do
        AsyncSleep(0);
    'sleep': AsyncSleep(Arg(1).IntValue / 1000);
    'set': EventOf(Name).SetEvent;
    'wait': EventOf(Name).Wait;
    'clear': EventOf(Name).Clear;
    'until':
      while Length(Variable(Name).Protocol.FTotal) < Arg(2).IntValue do
      begin
        EventOf(Name + '.data').Clear;
        EventOf(Name + '.data').Wait;
      end;
    'spawn':
      begin
        Sp := TNetSpawn.Create;
        Keep := Sp;
        Sp.Prog := Self;
        Sp.Name := Name;
        Sp.Proc := Arg(2).StringValue;
        Sp.Scope := Scope;
        Fn := AsyncFn(@Sp.Run, 'run');
        Fn.Keep := Keep;
        Variable(Name).Task := AsyncCreateTask(Coro(Fn));
      end;
    'join':
      begin
        AsyncWait([Variable(Name).Task], Done, Pending, 5);
        Result := Pending <> nil;
        Res := 'pending';
        if Variable(Name).Task.Cancelled then
        begin
          Result := True;
          Res := 'cancelled';
        end;
      end;
    'cancel': Variable(Name).Task.Cancel;
    'drop': Drop(Name);
    'reader':
      Variable(Name).Reader := AsyncStreamReader(Arg(2).IntValue, FLoop);
    'fake':
      begin
        Fake := TFakeTransport.Create;
        Variable(Name).Transport := Fake;
        Fake.FLog := LogOf(Name);
        Fake.FAble := Arg(2).BoolValue;
      end;
    'serve':
      begin
        Opt := Options(Arg(3), True);
        H := TNetHandler.Create;
        FOwned.Add(H);
        H.Prog := Self;
        H.Proc := Arg(2).StringValue;
        if Has(Arg(3), 'unix') then
          S := AsyncStartUnixServer(@H.Connected, FTmp + PathDelim + Name,
            Opt)
        else
          S := AsyncStartServer(@H.Connected, '127.0.0.1', 0, Opt);
        Served(Name, S);
      end;
    'open':
      begin
        Opt := Options(Arg(3), False);
        Addr := Where(Arg(2).StringValue);
        if Addr.Shape = asInet then
        begin
          if (Opt.Ssl <> nil) and (Opt.ServerHostname = '') then
            Opt.ServerHostname := 'localhost';
          if Has(Arg(3), 'host') then
            Addr.Host := OptText(Arg(3), 'host');
          AsyncOpenConnection(Addr.Host, Addr.Port, Opt, R, W);
        end
        else
          AsyncOpenUnixConnection(Addr.Path, Opt, R, W);
        Variable(Name + '.r').Reader := R;
        Variable(Name + '.w').Writer := W;
        Opened(Name, W.Transport);
      end;
    'listen':
      begin
        Opt := Options(Arg(2), True);
        if Has(Arg(2), 'unix') then
          S := FLoop.CreateUnixServer(Factory(Name, Arg(2), True), FTmp +
            PathDelim + Name, Opt)
        else
          S := FLoop.CreateServer(Factory(Name, Arg(2), True), '127.0.0.1',
            0, Opt);
        Served(Name, S);
      end;
    'connect':
      begin
        Opt := Options(Arg(3), False);
        Addr := Where(Arg(2).StringValue);
        if Addr.Shape = asInet then
        begin
          if (Opt.Ssl <> nil) and (Opt.ServerHostname = '') then
            Opt.ServerHostname := 'localhost';
          FLoop.CreateConnection(Factory(Name, Arg(3), False), Addr.Host,
            Addr.Port, Opt, T, P);
        end
        else
          FLoop.CreateUnixConnection(Factory(Name, Arg(3), False), Addr.Path,
            Opt, T, P);
        Opened(Name, T);
      end;
    'sendfile':
      begin
        F := Temp(BytesOf(Arg(2)));
        if (Name = 'w') and (Scope.Writer <> nil) then
          T := Scope.Writer.Transport
        else if Variable(Name).Writer <> nil then
          T := Variable(Name).Writer.Transport
        else
          T := Variable(Name).Transport;
        N := FLoop.SendFile(T, F, Arg(3).IntValue, IntArg(Arg(4)),
          Arg(5).BoolValue);
        Res := IntToStr(N) + ' ' + IntToStr(F.Tell);
        Result := True;
      end;
    'udp':
      begin
        Opt := Options(Arg(2), False);
        Opt.AllowBroadcast := OptBool(Arg(2), 'allow_broadcast');
        if Has(Arg(2), 'remote') then
          Addr := Where(OptText(Arg(2), 'remote'))
        else
          Addr := NoAddr;
        if Has(Arg(2), 'local') then
          FLoop.CreateDatagramEndpoint(Factory(Name, Arg(2), False),
            InetAddr('127.0.0.1', 0), Addr, Opt, T, P)
        else
          FLoop.CreateDatagramEndpoint(Factory(Name, Arg(2), False), NoAddr,
            Addr, Opt, T, P);
        Variable(Name).Transport := T;
        Variable(Name + '.addr').Addr := T.SockName;
        Opened(Name, T);
      end;
    'sendto':
      if Arg(3).Kind = jkNull then
        Variable(Name).Transport.SendTo(BytesOf(Arg(2)))
      else
        Variable(Name).Transport.SendTo(BytesOf(Arg(2)),
          Where(Arg(3).StringValue));
    'bad': Bad(Name, Arg(2));
    'sockpair', 'socks', 'srecv', 'srecvall', 'srecvinto', 'srecvfrom',
    'srecvfrominto', 'ssendall', 'ssendto', 'sconnect', 'saccept',
    'sockclose', 'ssendfile', 'addreader', 'removereader':
      Result := OnSocket(Verb, Name, Op, Res);
    'accepted':
      begin
        V := Variable(Arg(2).StringValue);
        Opt := Options(Arg(3), True);
        FLoop.ConnectAcceptedSocket(Factory(Name, Arg(3), False), V.Sock,
          Opt, T, P);
        V.Sock := nil;
        Opened(Name, T);
      end;
    'resolve':
      begin
        Infos := FLoop.GetAddrInfo(Name, IntToStr(Arg(2).IntValue), AF_INET,
          SOCK_STREAM);
        for I := 0 to High(Infos) do
        begin
          { some systems have localhost twice in their hosts file }
          if Pos(AddrRepr(Infos[I].Addr), Res) > 0 then
            Continue;
          if I > 0 then
            Res := Res + ' ';
          Res := Res + AddrRepr(Infos[I].Addr);
        end;
        Result := True;
      end;
    'nameinfo':
      begin
        FLoop.GetNameInfo(InetAddr(Name, Arg(2).IntValue), NI_NUMERICHOST or
          NI_NUMERICSERV, Host, Service);
        Res := '(''' + Host + ''', ''' + Service + ''')';
        Result := True;
      end;
    'pipes':
      begin
        {$IFDEF UNIX}
        fpPipe(Fds);
        {$ELSE}
        AsyncNet.AsyncWinPipe(Fds[0], Fds[1], True, True, True);
        {$ENDIF}
        if Name <> '' then
        begin
          FLoop.ConnectReadPipe(Factory(Name, Arg(3), False), Fds[0], T, P);
          Variable(Name + '.t').Transport := T;
        end
        else
          Variable(Arg(2).StringValue + '.end').Fd := Fds[0];
        if Arg(2).StringValue <> '' then
        begin
          FLoop.ConnectWritePipe(Factory(Arg(2).StringValue, Arg(4), False),
            Fds[1], T, P);
          Variable(Arg(2).StringValue + '.t').Transport := T;
        end
        else
          Variable(Name + '.end').Fd := Fds[1];
      end;
    'closeend':
      begin
        V := Variable(Name + '.end');
        {$IFDEF UNIX}
        fpClose(V.Fd);
        {$ELSE}
        FileClose(THandle(V.Fd));
        {$ENDIF}
        V.Fd := -1;
      end;
    {$IFDEF UNIX}
    'filepipe':
      begin
        F := Temp('abc');
        if Name = 'read' then
          FLoop.ConnectReadPipe(AsyncFactory(TAsyncProtocol), F.Fileno, T, P)
        else
          FLoop.ConnectWritePipe(AsyncFactory(TAsyncProtocol), F.Fileno, T,
            P);
      end;
    {$ENDIF}
    {$IFDEF WINDOWS}
    'pserve':
      Variable(Name).PipeServer := (FLoop as TAsyncProactorLoop)
        .StartServingPipe(Factory(Name, Arg(2), True), PipeAddress(Name));
    'popen':
      begin
        (FLoop as TAsyncProactorLoop).CreatePipeConnection(Factory(Name,
          Arg(3), False), PipeAddress(Arg(2).StringValue), T, P);
        Variable(Name + '.t').Transport := T;
      end;
    'psclose':
      Variable(Name).PipeServer.Close;
    {$ENDIF}
    'exec', 'pexec':
      begin
        PipeOpt := PipesOf(Arg(3));
        Args := nil;
        for I := 0 to High(Arg(2).Items) do
          Args := Concat(Args, [Arg(2).Items[I].StringValue]);
        if (Args <> nil) and (Args[0] = '%child') then
        begin
          { this program, which then does what the verb says }
          Args[0] := 'child';
          Args := Concat([ParamStr(0)], Args);
        end;
        if Verb = 'pexec' then
        begin
          if Args = nil then
            FLoop.SubprocessShell(Factory(Name, Arg(3), False),
              Arg(2).StringValue, PipeOpt, PT, P)
          else
            FLoop.SubprocessExec(Factory(Name, Arg(3), False), Args, PipeOpt,
              PT, P);
          Exit;
        end;
        if Args = nil then
          Pr := AsyncCreateSubprocessShell(Arg(2).StringValue, PipeOpt)
        else
          Pr := AsyncCreateSubprocessExec(Args, PipeOpt);
        Variable(Name).Process := Pr;
        Variable(Name + '.w').Writer := Pr.Stdin;
        Variable(Name + '.r').Reader := Pr.Stdout;
        Variable(Name + '.e').Reader := Pr.Stderr;
        if Pr.Stdin = nil then
          Res := 'None'
        else
          Res := 'x';
        if Pr.Stdout = nil then
          Res := Res + ' None'
        else
          Res := Res + ' x';
        if Pr.Stderr = nil then
          Res := Res + ' None'
        else
          Res := Res + ' x';
        Result := True;
      end;
    'pinfo', 'pipew', 'pipeclose', 'tsignal':
      begin
        PT := Variable(Name + '.t').Transport as IAsyncProcessTransport;
        case Verb of
          'pipew': PT.GetPipeTransport(0).Write(BytesOf(Arg(2)));
          'pipeclose': PT.GetPipeTransport(Arg(2).IntValue).Close;
          'tsignal': PT.SendSignal(Arg(2).IntValue);
        else
          Known := PT.GetReturnCode(Code);
          Res := CodeText(Known, Code) + ' ' + PyBool(PT.IsClosing);
          for I := 0 to 3 do
            Res := Res + ' ' + PyBool(PT.GetPipeTransport(I) <> nil);
          Result := True;
        end;
      end;
  else
    if (Name = 'r') and (Scope.Reader <> nil) then
      Exit(OnReader(Verb, Scope.Reader, Op, Res));
    if (Name = 'w') and (Scope.Writer <> nil) then
      Exit(OnWriter(Verb, Scope.Writer, Op, Res));
    V := Variable(Name);
    { the objects can go away while the call waits }
    R := V.Reader;
    W := V.Writer;
    T := V.Transport;
    S := V.Server;
    Pr := V.Process;
    if R <> nil then
      Result := OnReader(Verb, R, Op, Res)
    else if W <> nil then
      Result := OnWriter(Verb, W, Op, Res)
    else if T <> nil then
      Result := OnTransport(Verb, T, Op, Res)
    else if S <> nil then
      Result := OnServer(Verb, S, Res)
    else if Pr <> nil then
      Result := OnProcess(Verb, Pr, Op, Res)
    else
      raise EPyKeyError.Create('''' + Name + '''');
  end;
end;
