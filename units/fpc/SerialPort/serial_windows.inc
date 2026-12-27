{ TSerialPort on Windows: serialwin32.py. Included by SerialPort.pas.

  The port is opened for overlapped work: a call that reads or writes comes
  back at once, and GetOverlappedResult waits for its end. This way one
  thread can read while another one writes. }

function CancelIoEx(Handle: THandle; Overlapped: POverlapped): BOOL; stdcall;
  external 'kernel32.dll' name 'CancelIoEx';

const
  ERROR_TIMED_OUT = 1460;

  { bits of TDCB.flags }
  DCB_BINARY = $0001;
  DCB_PARITY = $0002;
  DCB_OUT_CTS = $0004;
  DCB_OUT_DSR = $0008;
  { the DTR control takes two bits, and so does the RTS control }
  DCB_DTR_ON = $0010;
  DCB_DTR_HANDSHAKE = $0020;
  DCB_OUT_X = $0100;
  DCB_IN_X = $0200;
  DCB_RTS_ON = $1000;
  DCB_RTS_HANDSHAKE = $2000;
  DCB_RTS_TOGGLE = $3000;

  { of EscapeCommFunction }
  COMM_SET_RTS = 3;
  COMM_CLEAR_RTS = 4;
  COMM_SET_DTR = 5;
  COMM_CLEAR_DTR = 6;

  LINE_CTS = $10;
  LINE_DSR = $20;
  LINE_RING = $40;
  LINE_CAR = $80;

  XON_CHAR = #17;
  XOFF_CHAR = #19;

{ repr(ctypes.WinError()) }
function WinErrorText(Code: DWORD): string;
var
  Error: EPyOSError;
begin
  Error := PyErrors.PyWindowsError(Code);
  Result := Error.PyName + '(' + IntToStr(Error.Errno) + ', ''' +
    Error.StrError + ''', None, ' + IntToStr(Code) + ')';
  Error.Free;
end;

procedure RaiseLast(const What: string);
var
  Code: DWORD;
begin
  Code := Windows.GetLastError;
  raise ESerialError.Create(What + ' failed (' + WinErrorText(Code) + ')');
end;

constructor TSerialPort.Create(const APort: string; ABaudRate: Integer;
  ATimeout: Double; AExclusive: Boolean);
begin
  FHandle := INVALID_HANDLE_VALUE;
  { these three live as long as the port object, because the system writes
    into them }
  New(POverlapped(FReadOverlapped));
  New(POverlapped(FWriteOverlapped));
  New(PCOMMTIMEOUTS(FOldTimeouts));
  inherited Create(APort, ABaudRate, ATimeout, AExclusive);
end;

destructor TSerialPort.Destroy;
begin
  { closes the port, which still needs the three }
  inherited Destroy;
  Dispose(POverlapped(FReadOverlapped));
  Dispose(POverlapped(FWriteOverlapped));
  Dispose(PCOMMTIMEOUTS(FOldTimeouts));
end;

procedure TSerialPort.DoOpen;
var
  Name: string;
  Code: DWORD;
begin
  Name := Port;
  { from COM10 on a port is only found under its long name }
  if (UpperCase(Copy(Name, 1, 3)) = 'COM') and
      (StrToIntDef(Copy(Name, 4, MaxInt), 0) > 8) then
    Name := '\\.\' + Name;
  FHandle := Windows.CreateFile(PChar(Name), GENERIC_READ or GENERIC_WRITE,
    0, nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL or FILE_FLAG_OVERLAPPED, 0);
  if FHandle = INVALID_HANDLE_VALUE then
  begin
    Code := Windows.GetLastError;
    raise ESerialError.Create('could not open port ''' + Port + ''': ' +
      WinErrorText(Code));
  end;
  FillChar(FReadOverlapped^, SizeOf(TOverlapped), 0);
  FillChar(FWriteOverlapped^, SizeOf(TOverlapped), 0);
  FReadEvent := Windows.CreateEvent(nil, True, False, nil);
  FWriteEvent := Windows.CreateEvent(nil, False, False, nil);
  POverlapped(FReadOverlapped)^.hEvent := FReadEvent;
  POverlapped(FWriteOverlapped)^.hEvent := FWriteEvent;
  Windows.SetupComm(FHandle, 4096, 4096);
  Windows.GetCommTimeouts(FHandle, PCOMMTIMEOUTS(FOldTimeouts)^);
  try
    DoConfigure;
    { nothing of an earlier talk }
    Windows.PurgeComm(FHandle, PURGE_TXCLEAR or PURGE_TXABORT or
      PURGE_RXCLEAR or PURGE_RXABORT);
  except
    CloseHandles;
    raise;
  end;
end;

procedure TSerialPort.CloseHandles;
begin
  Windows.SetCommTimeouts(FHandle, PCOMMTIMEOUTS(FOldTimeouts)^);
  { whatever still waits ends now }
  CancelIoEx(FHandle, nil);
  Windows.CloseHandle(FReadEvent);
  Windows.CloseHandle(FWriteEvent);
  Windows.CloseHandle(FHandle);
  FHandle := INVALID_HANDLE_VALUE;
end;

procedure TSerialPort.DoClose;
begin
  CloseHandles;
end;

{ seconds as the milliseconds of a time limit; at least one }
function LimitMillis(const Seconds: Double): DWORD;
begin
  Result := Trunc(Seconds * 1000);
  if Result < 1 then
    Result := 1;
end;

{ _reconfigure_port }
procedure TSerialPort.DoConfigure;
const
  PARITIES: array[TSerialParity] of Byte = (NOPARITY, EVENPARITY, ODDPARITY,
    MARKPARITY, SPACEPARITY);
  STOPS: array[TSerialStopBits] of Byte = (ONESTOPBIT, ONE5STOPBITS,
    TWOSTOPBITS);
var
  Limits: TCOMMTIMEOUTS;
  State: TDCB;
  Flags: DWORD;
begin
  FillChar(Limits, SizeOf(Limits), 0);
  { all zero: no limit }
  if Timeout = 0 then
    { what is there already, at once }
    Limits.ReadIntervalTimeout := MAXDWORD
  else if Timeout > 0 then
    Limits.ReadTotalTimeoutConstant := LimitMillis(Timeout);
  if (Timeout <> 0) and (InterByteTimeout >= 0) then
    Limits.ReadIntervalTimeout := LimitMillis(InterByteTimeout);
  { here 0 is the shortest limit there is, a millisecond }
  if WriteTimeout >= 0 then
    Limits.WriteTotalTimeoutConstant := LimitMillis(WriteTimeout);
  Windows.SetCommTimeouts(FHandle, Limits);
  Windows.SetCommMask(FHandle, EV_ERR);

  FillChar(State, SizeOf(State), 0);
  State.DCBlength := SizeOf(State);
  Windows.GetCommState(FHandle, State);
  State.BaudRate := BaudRate;
  State.ByteSize := ByteSize;
  State.Parity := PARITIES[Parity];
  State.StopBits := STOPS[StopBits];
  Flags := DCB_BINARY;
  if Parity <> spNone then
    Flags := Flags or DCB_PARITY;
  if Rs485.Enabled then
  begin
    { the driver raises RTS while it sends, and more it cannot do }
    if not Rs485.RtsLevelForTx or Rs485.RtsLevelForRx or Rs485.Loopback or
        (Rs485.DelayBeforeTx >= 0) or (Rs485.DelayBeforeRx >= 0) then
      raise EPyValueError.Create('Unsupported value in Rs485: Windows only ' +
        'knows the settings of DefaultRs485');
    Flags := Flags or DCB_RTS_TOGGLE;
  end
  else if RtsCts then
    Flags := Flags or DCB_RTS_HANDSHAKE or DCB_OUT_CTS
  else if Rts then
    Flags := Flags or DCB_RTS_ON;
  if DsrDtr then
    Flags := Flags or DCB_DTR_HANDSHAKE or DCB_OUT_DSR
  else if Dtr then
    Flags := Flags or DCB_DTR_ON;
  if XonXoff then
    Flags := Flags or DCB_OUT_X or DCB_IN_X;
  State.flags := Flags;
  State.XonChar := XON_CHAR;
  State.XoffChar := XOFF_CHAR;
  if not Windows.SetCommState(FHandle, State) then
    raise ESerialError.Create('Cannot configure port, something went ' +
      'wrong. Original message: ' + WinErrorText(Windows.GetLastError));
end;

procedure TSerialPort.QueueSizes(out Incoming, Outgoing: Integer);
var
  Errors: DWORD;
  State: TCOMSTAT;
begin
  Errors := 0;
  FillChar(State, SizeOf(State), 0);
  if not Windows.ClearCommError(FHandle, Errors, @State) then
    RaiseLast('ClearCommError');
  Incoming := State.cbInQue;
  Outgoing := State.cbOutQue;
end;

function TSerialPort.DoRead(Count: Integer): RawByteString;
var
  Incoming, Outgoing: Integer;
  Got, Code: DWORD;
begin
  Result := '';
  Windows.ResetEvent(FReadEvent);
  QueueSizes(Incoming, Outgoing);
  if (Timeout = 0) and (Incoming < Count) then
    Count := Incoming;
  if Count <= 0 then
    Exit;
  SetLength(Result, Count);
  Got := 0;
  if not Windows.ReadFile(FHandle, Result[1], Count, Got,
      POverlapped(FReadOverlapped)) then
  begin
    Code := Windows.GetLastError;
    if (Code <> ERROR_SUCCESS) and (Code <> ERROR_IO_PENDING) then
      raise ESerialError.Create('ReadFile failed (' + WinErrorText(Code) +
        ')');
  end;
  if not Windows.GetOverlappedResult(FHandle, POverlapped(FReadOverlapped)^,
      Got, True) then
  begin
    Code := Windows.GetLastError;
    { CancelRead is no error, and the end of the time is none either. Windows
      does not report that one, but Wine does }
    if (Code <> ERROR_OPERATION_ABORTED) and (Code <> ERROR_TIMED_OUT) then
      RaiseLast('GetOverlappedResult');
  end;
  SetLength(Result, Got);
end;

function TSerialPort.DoWrite(const Data: RawByteString): Integer;
var
  Got, Code: DWORD;
begin
  Got := 0;
  Code := ERROR_SUCCESS;
  if not Windows.WriteFile(FHandle, Data[1], Length(Data), Got,
      POverlapped(FWriteOverlapped)) then
    Code := Windows.GetLastError;
  if (Code <> ERROR_SUCCESS) and (Code <> ERROR_IO_PENDING) then
  begin
    if (WriteTimeout = 0) and ((Code = ERROR_INVALID_USER_BUFFER) or
        (Code = ERROR_NOT_ENOUGH_MEMORY) or
        (Code = ERROR_OPERATION_ABORTED)) then
      Exit(0);
    raise ESerialError.Create('WriteFile failed (' + WinErrorText(Code) +
      ')');
  end;
  { Differs from pySerial, which does not wait here when WriteTimeout is 0:
    Data must stay in memory until the system has taken it }
  if not Windows.GetOverlappedResult(FHandle,
      POverlapped(FWriteOverlapped)^, Got, True) then
    if Windows.GetLastError = ERROR_OPERATION_ABORTED then
      Exit(Got);
  if (Got <> DWORD(Length(Data))) and (WriteTimeout <> 0) then
    raise ESerialTimeout.Create('Write timeout');
  Result := Got;
end;

function TSerialPort.DoInWaiting: Integer;
var
  Outgoing: Integer;
begin
  QueueSizes(Result, Outgoing);
end;

function TSerialPort.DoOutWaiting: Integer;
var
  Incoming: Integer;
begin
  QueueSizes(Incoming, Result);
end;

procedure TSerialPort.DoFlush;
begin
  while DoOutWaiting > 0 do
    Sleep(5);
end;

procedure TSerialPort.DoResetInput;
begin
  Windows.PurgeComm(FHandle, PURGE_RXCLEAR or PURGE_RXABORT);
end;

procedure TSerialPort.DoResetOutput;
begin
  Windows.PurgeComm(FHandle, PURGE_TXCLEAR or PURGE_TXABORT);
end;

procedure TSerialPort.DoSetRts;
begin
  if Rts then
    Windows.EscapeCommFunction(FHandle, COMM_SET_RTS)
  else
    Windows.EscapeCommFunction(FHandle, COMM_CLEAR_RTS);
end;

procedure TSerialPort.DoSetDtr;
begin
  if Dtr then
    Windows.EscapeCommFunction(FHandle, COMM_SET_DTR)
  else
    Windows.EscapeCommFunction(FHandle, COMM_CLEAR_DTR);
end;

procedure TSerialPort.DoSetBreak;
begin
  if BreakCondition then
    Windows.SetCommBreak(FHandle)
  else
    Windows.ClearCommBreak(FHandle);
end;

procedure TSerialPort.DoGetLines(out ACts, ADsr, ARi, ACd: Boolean);
var
  Lines: DWORD;
begin
  Lines := 0;
  Windows.GetCommModemStatus(FHandle, Lines);
  ACts := Lines and LINE_CTS <> 0;
  ADsr := Lines and LINE_DSR <> 0;
  ARi := Lines and LINE_RING <> 0;
  ACd := Lines and LINE_CAR <> 0;
end;

procedure TSerialPort.CancelRead;
begin
  if IsOpen then
    CancelIoEx(FHandle, POverlapped(FReadOverlapped));
end;

procedure TSerialPort.CancelWrite;
begin
  if IsOpen then
    CancelIoEx(FHandle, POverlapped(FWriteOverlapped));
end;
