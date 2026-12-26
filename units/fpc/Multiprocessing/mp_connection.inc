{ connection.py }

const
  { seconds to wait until the pipe of a listener is free }
  CONNECTION_TIMEOUT = 20.0;
  {$IFDEF WINDOWS}
  PIPE_BUFSIZE = 8192;
  DEFAULT_FAMILY = 'AF_PIPE';
  {$ELSE}
  DEFAULT_FAMILY = 'AF_UNIX';
  {$ENDIF}

{ BigEndian order for the length of a message }
procedure PutHeader(P: PByte; V: QWord; Size: Integer);
var
  I: Integer;
begin
  for I := 0 to Size - 1 do
    { the highest byte first }
    P[I] := Byte(V shr (8 * (Size - 1 - I)));
end;

function GetHeader(P: PByte; Size: Integer): QWord;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to Size - 1 do
    { shift what is there and add the next byte }
    Result := (Result shl 8) or P[I];
end;

{ ---- the base ---- }

constructor TMpHandleBox.Create(AHandle: TMpHandle);
begin
  inherited Create;
  Handle := AHandle;
end;

constructor TMpConnection.Create(AHandle: TMpHandle; AReadable,
  AWritable: Boolean);
begin
  inherited Create;
  { so that Destroy does not close a handle that was refused }
  FClosed := True;
  if AHandle < 0 then
    raise EPyValueError.Create('invalid handle');
  if not AReadable and not AWritable then
    raise EPyValueError.Create('at least one of `readable` and `writable` ' +
      'must be True');
  FHandle := AHandle;
  FReadable := AReadable;
  FWritable := AWritable;
  FClosed := False;
end;

destructor TMpConnection.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TMpConnection.Close;
begin
  if FClosed then
    Exit;
  { first, so an error in DoClose does not lead to a second try }
  FClosed := True;
  DoClose;
end;

function TMpConnection.PyType: string;
begin
  Result := 'Connection';
end;

function TMpConnection.PyModule: string;
begin
  Result := 'multiprocessing.connection';
end;

function TMpConnection.GetState: TPickleValue;
begin
  { a handle has no meaning in another process, so it cannot just be sent }
  if SpawningPopen = nil then
    raise EPyNotImplementedError.Create('a connection can only be given to ' +
      'a new process');
  CheckClosed;
  { the child gets its own number for it }
  Result := MpArgs([Int64(SpawningPopen.DuplicateForChild(FHandle)),
    FReadable, FWritable]);
end;

procedure TMpConnection.SetState(const State: TPickleValue);
begin
  FHandle := MpInt(State.Items[0]);
  FReadable := State.Items[1].BoolValue;
  FWritable := State.Items[2].BoolValue;
end;

procedure TMpConnection.CheckClosed;
begin
  if FClosed then
    raise EPyOSError.Create('handle is closed');
end;

procedure TMpConnection.CheckReadable;
begin
  if not FReadable then
    raise EPyOSError.Create('connection is write-only');
end;

procedure TMpConnection.CheckWritable;
begin
  if not FWritable then
    raise EPyOSError.Create('connection is read-only');
end;

procedure TMpConnection.BadMessageLength;
begin
  { the rest of the message is still there, so reading makes no sense now }
  if FWritable then
    FReadable := False
  { nothing else is possible with it }
  else
    Close;
  raise EPyOSError.Create('bad message length');
end;

function TMpConnection.Fileno: TMpHandle;
begin
  CheckClosed;
  Result := FHandle;
end;

procedure TMpConnection.SendBytes(const Data: TByteArray; Offset: Int64);
begin
  CheckClosed;
  CheckWritable;
  if Offset < 0 then
    raise EPyValueError.Create('offset is negative');
  if Length(Data) < Offset then
    raise EPyValueError.Create('buffer length < offset');
  DoSend(PByte(Data) + Offset, Length(Data) - Offset);
end;

procedure TMpConnection.SendBytes(const Data: TByteArray; Offset,
  Size: Int64);
begin
  CheckClosed;
  CheckWritable;
  if Offset < 0 then
    raise EPyValueError.Create('offset is negative');
  if Length(Data) < Offset then
    raise EPyValueError.Create('buffer length < offset');
  if Size < 0 then
    raise EPyValueError.Create('size is negative');
  if Offset + Size > Length(Data) then
    raise EPyValueError.Create('buffer length < offset + size');
  DoSend(PByte(Data) + Offset, Size);
end;

procedure TMpConnection.SendBytes(const Data: RawByteString);
begin
  CheckClosed;
  CheckWritable;
  DoSend(PByte(PChar(Data)), Length(Data));
end;

procedure TMpConnection.Send(const V: TPickleValue);
var
  Data: TByteArray;
begin
  CheckClosed;
  CheckWritable;
  { a value travels as its pickle }
  Data := MpDumps(V);
  DoSend(PByte(Data), Length(Data));
end;

function TMpConnection.RecvBytes: TByteArray;
begin
  CheckClosed;
  CheckReadable;
  { -1 is for no limit }
  if not DoRecv(-1, Result) then
    BadMessageLength;
end;

function TMpConnection.RecvBytes(MaxLength: Int64): TByteArray;
begin
  CheckClosed;
  CheckReadable;
  if MaxLength < 0 then
    raise EPyValueError.Create('negative maxlength');
  if not DoRecv(MaxLength, Result) then
    BadMessageLength;
end;

function TMpConnection.RecvBytesStr: RawByteString;
begin
  Result := ToText(RecvBytes);
end;

function TMpConnection.RecvBytesInto(var Data: TByteArray; Offset: Int64):
  Int64;
var
  Got: TByteArray;
  E: EMpBufferTooShort;
begin
  CheckClosed;
  CheckReadable;
  if Offset < 0 then
    raise EPyValueError.Create('negative offset');
  if Offset > Length(Data) then
    raise EPyValueError.Create('offset too large');
  Got := RecvBytes;
  Result := Length(Got);
  if Length(Data) < Offset + Result then
  begin
    { as in Python, the error has the whole message }
    E := EMpBufferTooShort.Create(PythonReprBytes(ToText(Got)));
    E.Data := Got;
    raise E;
  end;
  if Result > 0 then
    Move(Got[0], Data[Offset], Result);
end;

function TMpConnection.Recv: TPickleValue;
begin
  Result := MpLoads(RecvBytes);
end;

function TMpConnection.Poll(Timeout: Double): Boolean;
begin
  CheckClosed;
  CheckReadable;
  Result := DoPoll(Timeout);
end;

function TMpConnection.DoPoll(Timeout: Double): Boolean;
begin
  Result := MpWait([Self], Timeout) <> nil;
end;

{ ---- over a file descriptor ---- }

{$IFDEF UNIX}
function c_write(Fd: LongInt; Buf: Pointer; N: SizeUInt): SizeInt; cdecl;
  external 'c' name 'write';
function c_read(Fd: LongInt; Buf: Pointer; N: SizeUInt): SizeInt; cdecl;
  external 'c' name 'read';

{ a write to a pipe without a reader gives an error, as in Python, and does
  not end the process }
procedure IgnoreSigPipe;
var
  Old, New: SigActionRec;
begin
  Old := Default(SigActionRec);
  if (fpSigAction(SIGPIPE, nil, @Old) = 0) and
    { only if the program has no handler of its own }
    (PtrUInt(Old.sa_handler) = 0) then
  begin
    New := Default(SigActionRec);
    New.sa_handler := SigActionHandler(SIG_IGN);
    fpSigAction(SIGPIPE, @New, nil);
  end;
end;

procedure CloseFd(Fd: TMpHandle);
begin
  if fpClose(Fd) < 0 then
    raise PyOSError(fpGetErrno);
end;

procedure TMpStreamConnection.WriteAll(Buf: PByte; Size: Int64);
var
  N: SizeInt;
begin
  repeat
    N := c_write(FHandle, Buf, Size);
    if N < 0 then
    begin
      { a signal came in between, so try again }
      if fpGetCErrno = ESysEINTR then
        Continue;
      RaiseLastError;
    end;
    { a pipe can take less than was offered }
    Inc(Buf, N);
    Dec(Size, N);
  until Size <= 0;
end;

procedure TMpStreamConnection.ReadAll(Buf: PByte; Size: Int64);
var
  N: SizeInt;
  Left: Int64;
begin
  Left := Size;
  while Left > 0 do
  begin
    N := c_read(FHandle, Buf, Left);
    if N < 0 then
    begin
      { a signal came in between, so try again }
      if fpGetCErrno = ESysEINTR then
        Continue;
      RaiseLastError;
    end;
    { 0 means that the other end is closed }
    if N = 0 then
    begin
      { at the start of a message this is the normal end }
      if Left = Size then
        raise EPyEOFError.Create('');
      raise EPyOSError.Create('got end of file during message');
    end;
    Inc(Buf, N);
    Dec(Left, N);
  end;
end;

procedure TMpStreamConnection.DoClose;
begin
  CloseFd(FHandle);
end;
{ on Windows these are sockets }
{$ELSE}
function ws_send(S: PtrUInt; Buf: Pointer; Len, Flags: LongInt): LongInt;
  stdcall; external 'ws2_32.dll' name 'send';
function ws_recv(S: PtrUInt; Buf: Pointer; Len, Flags: LongInt): LongInt;
  stdcall; external 'ws2_32.dll' name 'recv';
function ws_error: LongInt; stdcall;
  external 'ws2_32.dll' name 'WSAGetLastError';

procedure TMpStreamConnection.WriteAll(Buf: PByte; Size: Int64);
var
  N: LongInt;
begin
  repeat
    { the length of the call has only 32 bits }
    N := ws_send(PtrUInt(FHandle), Buf, Min(Size, High(LongInt)), 0);
    if N < 0 then
      raise PyWindowsError(ws_error);
    Inc(Buf, N);
    Dec(Size, N);
  until Size <= 0;
end;

procedure TMpStreamConnection.ReadAll(Buf: PByte; Size: Int64);
var
  N: LongInt;
  Left: Int64;
begin
  Left := Size;
  while Left > 0 do
  begin
    { the length of the call has only 32 bits }
    N := ws_recv(PtrUInt(FHandle), Buf, Min(Left, High(LongInt)), 0);
    if N < 0 then
      raise PyWindowsError(ws_error);
    if N = 0 then
    begin
      { at the start of a message this is the normal end }
      if Left = Size then
        raise EPyEOFError.Create('');
      raise EPyOSError.Create('got end of file during message');
    end;
    Inc(Buf, N);
    Dec(Left, N);
  end;
end;

procedure TMpStreamConnection.DoClose;
begin
  CloseSocketFd(FHandle);
end;
{$ENDIF}

procedure TMpStreamConnection.DoSend(Buf: PByte; Size: Int64);
var
  Header: array[0..11] of Byte;
  Whole: TByteArray;
begin
  if Size > High(LongInt) then
  begin
    { -1 in four bytes, then the size in eight }
    PutHeader(@Header[0], QWord(-1), 4);
    PutHeader(@Header[4], Size, 8);
    WriteAll(@Header[0], 12);
    WriteAll(Buf, Size);
    Exit;
  end;
  PutHeader(@Header[0], Size, 4);
  { large ones in two calls, which saves a copy }
  if Size > 16384 then
  begin
    WriteAll(@Header[0], 4);
    WriteAll(Buf, Size);
    Exit;
  end;
  { in one piece, for small messages without a delay of Nagle }
  Whole := nil;
  SetLength(Whole, Size + 4);
  Move(Header[0], Whole[0], 4);
  if Size > 0 then
    Move(Buf^, Whole[4], Size);
  WriteAll(@Whole[0], Size + 4);
end;

function TMpStreamConnection.DoRecv(MaxSize: Int64; out Data: TByteArray):
  Boolean;
var
  Header: array[0..7] of Byte;
  Size: Int64;
  Got, Step: Int64;
begin
  Data := nil;
  ReadAll(@Header[0], 4);
  Size := LongInt(GetHeader(@Header[0], 4));
  { -1 tells that the size follows in eight bytes }
  if Size = -1 then
  begin
    ReadAll(@Header[0], 8);
    Size := Int64(GetHeader(@Header[0], 8));
  end;
  { the caller raises the error, and stops reading }
  if (MaxSize >= 0) and (Size > MaxSize) then
    Exit(False);
  Result := True;
  { the memory grows with what arrives, in case the length is nonsense }
  Got := 0;
  while Got < Size do
  begin
    { at first 1 MB, then twice as much each time }
    Step := Min(Size - Got, Max(Int64(1) shl 20, Got));
    SetLength(Data, Got + Step);
    try
      ReadAll(@Data[Got], Step);
    except
      on E: EPyEOFError do
        if Got > 0 then
          { part of the message was there, so this is no normal end }
          raise EPyOSError.Create('got end of file during message')
        else
          raise;
    end;
    Inc(Got, Step);
  end;
end;

{$IFDEF WINDOWS}
{ ---- over a named pipe ---- }

const
  PIPE_ACCESS_DUPLEX = 3;
  PIPE_ACCESS_INBOUND = 1;
  FILE_FLAG_OVERLAPPED = $40000000;
  FILE_FLAG_FIRST_PIPE_INSTANCE = $00080000;
  PIPE_TYPE_MESSAGE = 4;
  PIPE_READMODE_MESSAGE = 2;
  PIPE_UNLIMITED_INSTANCES = 255;
  NMPWAIT_WAIT_FOREVER = DWORD(-1);
  ERROR_BROKEN_PIPE_ = 109;
  ERROR_SEM_TIMEOUT_ = 121;
  ERROR_NETNAME_DELETED_ = 64;
  ERROR_PIPE_BUSY_ = 231;
  ERROR_NO_DATA_ = 232;
  ERROR_MORE_DATA_ = 234;
  ERROR_PIPE_CONNECTED_ = 535;
  ERROR_OPERATION_ABORTED_ = 995;
  ERROR_IO_PENDING_ = 997;

{ from here on the calls of Windows }
function win_ReadFile(H: THandle; Buf: Pointer; N: DWORD; Got: PDWORD;
  Ov: POverlapped): LongBool; stdcall; external 'kernel32' name 'ReadFile';
function win_WriteFile(H: THandle; Buf: Pointer; N: DWORD; Got: PDWORD;
  Ov: POverlapped): LongBool; stdcall; external 'kernel32' name 'WriteFile';
function win_GetOverlappedResult(H: THandle; Ov: POverlapped; out N: DWORD;
  Wait: LongBool): LongBool; stdcall;
  external 'kernel32' name 'GetOverlappedResult';
function win_CancelIoEx(H: THandle; Ov: POverlapped): LongBool; stdcall;
  external 'kernel32' name 'CancelIoEx';
function win_PeekNamedPipe(H: THandle; Buf: Pointer; Size: DWORD;
  Got, Avail, Left: PDWORD): LongBool; stdcall;
  external 'kernel32' name 'PeekNamedPipe';
function win_CreateNamedPipe(Name: PChar; Mode, PipeMode, MaxInst, OutSize,
  InSize, Timeout: DWORD; Security: Pointer): THandle; stdcall;
  external 'kernel32' name 'CreateNamedPipeA';
function win_SetNamedPipeHandleState(H: THandle; Mode, A, B: PDWORD):
  LongBool; stdcall; external 'kernel32' name 'SetNamedPipeHandleState';
function win_ConnectNamedPipe(H: THandle; Ov: POverlapped): LongBool;
  stdcall; external 'kernel32' name 'ConnectNamedPipe';
function win_WaitNamedPipe(Name: PChar; Timeout: DWORD): LongBool; stdcall;
  external 'kernel32' name 'WaitNamedPipeA';

type
  { _winapi.Overlapped }
  TOverlappedIo = class
  private
    FFile: THandle;
    FOv: TOverlapped;
    FBuffer: TByteArray;
    FPending: Boolean;
    FError: DWORD;
  public
    constructor Create(AFile: THandle; Size: SizeInt);
    destructor Destroy; override;
    { returns the error: 0, ERROR_IO_PENDING or ERROR_MORE_DATA }
    function Read(Size: DWORD): DWORD;
    function Write(Buf: Pointer; Size: DWORD): DWORD;
    { the same errors, or ERROR_OPERATION_ABORTED; others are raised }
    function GetResult(Wait: Boolean; out N: DWORD): DWORD;
    procedure Cancel;
    function Event: THandle;
  end;

constructor TOverlappedIo.Create(AFile: THandle; Size: SizeInt);
begin
  inherited Create;
  FFile := AFile;
  { one more, so that there is an address also for size 0 }
  SetLength(FBuffer, Size + 1);
  { one that must be reset by hand and is not set }
  FOv.hEvent := CreateEvent(nil, True, False, nil);
  if FOv.hEvent = 0 then
    RaiseLastError;
end;

destructor TOverlappedIo.Destroy;
var
  N: DWORD;
begin
  { Windows still uses the buffer, so wait until it has stopped }
  if FPending then
  begin
    win_CancelIoEx(FFile, @FOv);
    win_GetOverlappedResult(FFile, @FOv, N, True);
  end;
  if FOv.hEvent <> 0 then
    CloseHandle(FOv.hEvent);
  inherited Destroy;
end;

function TOverlappedIo.Event: THandle;
begin
  Result := FOv.hEvent;
end;

function TOverlappedIo.Read(Size: DWORD): DWORD;
begin
  FError := 0;
  { the call returns at once, the data can come later }
  if not win_ReadFile(FFile, @FBuffer[0], Size, nil, @FOv) then
  begin
    FError := GetLastError;
    { it still runs }
    if FError = ERROR_IO_PENDING_ then
      FPending := True
    { part of a message has come; the rest is fetched later }
    else if FError <> ERROR_MORE_DATA_ then
      raise PyWindowsError(FError);
  end;
  Result := FError;
end;

function TOverlappedIo.Write(Buf: Pointer; Size: DWORD): DWORD;
begin
  FError := 0;
  if not win_WriteFile(FFile, Buf, Size, nil, @FOv) then
  begin
    FError := GetLastError;
    if FError <> ERROR_IO_PENDING_ then
      raise PyWindowsError(FError);
    FPending := True;
  end;
  Result := FError;
end;

function TOverlappedIo.GetResult(Wait: Boolean; out N: DWORD): DWORD;
begin
  Result := 0;
  { with Wait it stays here until the call is done }
  if not win_GetOverlappedResult(FFile, @FOv, N, Wait) then
    Result := GetLastError;
  case Result of
    { all these are an end }
    0, ERROR_MORE_DATA_, ERROR_OPERATION_ABORTED_: FPending := False;
    996 { ERROR_IO_INCOMPLETE }: ;
  else
    FPending := False;
    raise PyWindowsError(Result);
  end;
end;

procedure TOverlappedIo.Cancel;
begin
  if FPending then
    win_CancelIoEx(FFile, @FOv);
end;

function TMpPipeConnection.PyType: string;
begin
  Result := 'PipeConnection';
end;

procedure TMpPipeConnection.DoClose;
begin
  CloseHandle(THandle(FHandle));
end;

procedure TMpPipeConnection.DoSend(Buf: PByte; Size: Int64);
var
  Ov: TOverlappedIo;
  N: DWORD;
begin
  { for a write it needs no buffer }
  Ov := TOverlappedIo.Create(THandle(FHandle), 0);
  try
    Ov.Write(Buf, Size);
    if Ov.GetResult(True, N) = ERROR_OPERATION_ABORTED_ then
      raise PyOSErrorText(PY_EPIPE, 'handle is closed');
  finally
    Ov.Free;
  end;
end;

function TMpPipeConnection.DoRecv(MaxSize: Int64; out Data: TByteArray):
  Boolean;
var
  Ov: TOverlappedIo;
  N, Left, Err, BSize: DWORD;
begin
  Data := nil;
  { MpWait has already taken an empty message }
  if FGotEmpty then
  begin
    FGotEmpty := False;
    Exit(True);
  end;
  Result := True;
  { enough for most messages }
  BSize := 128;
  if (MaxSize >= 0) and (MaxSize < 128) then
    BSize := MaxSize;
  Ov := TOverlappedIo.Create(THandle(FHandle), BSize);
  try
    try
      Ov.Read(BSize);
      Err := Ov.GetResult(True, N);
    except
      on E: EPyOSError do
      begin
        { the other end is closed }
        if E.WinError = ERROR_BROKEN_PIPE_ then
          raise EPyEOFError.Create('');
        raise;
      end;
    end;
    Data := Copy(Ov.FBuffer, 0, N);
  finally
    Ov.Free;
  end;
  if Err = 0 then
    Exit;
  if Err <> ERROR_MORE_DATA_ then
    raise EPyRuntimeError.Create('shouldn''t get here; expected ' +
      'KeyboardInterrupt');
  { how much of this message is left }
  Left := 0;
  if not win_PeekNamedPipe(THandle(FHandle), nil, 0, nil, nil, @Left) then
    RaiseLastError;
  if (MaxSize >= 0) and (Int64(Length(Data)) + Left > MaxSize) then
    Exit(False);
  { now the exact size is known }
  Ov := TOverlappedIo.Create(THandle(FHandle), Left);
  try
    { the message is complete after this }
    Ov.Read(Left);
    Ov.GetResult(True, N);
    SetLength(Data, Length(Data) + N);
    Move(Ov.FBuffer[0], Data[Length(Data) - N], N);
  finally
    Ov.Free;
  end;
end;

function TMpPipeConnection.DoPoll(Timeout: Double): Boolean;
var
  Avail: DWORD;
begin
  { an empty message has been read already }
  if FGotEmpty then
    Exit(True);
  Avail := 0;
  if not win_PeekNamedPipe(THandle(FHandle), nil, 0, nil, @Avail, nil) then
    RaiseLastError;
  { there may be something already, else wait }
  Result := (Avail <> 0) or (MpWait([Self], Timeout) <> nil);
end;
{$ENDIF}

{ ---- addresses ---- }

{ get_temp_dir }
type
  TTempDir = class
    Path: string;
    procedure Remove;
  end;

var
  TempDirectory: string = '';
  {$IFDEF WINDOWS}
  PipeCounter: LongInt = 0;
  {$ENDIF}

procedure RemoveTree(const Path: string);
const
  LINK = $400;               { faSymLink }
var
  R: TSearchRec;
begin
  if FindFirst(Path + PathDelim + '*', faAnyFile or LINK, R) = 0 then
  begin
    repeat
      { the folder itself and the one above }
      if (R.Name = '.') or (R.Name = '..') then
        Continue;
      { a link to a folder is removed, not followed }
      if (R.Attr and (faDirectory or LINK)) = faDirectory then
        RemoveTree(Path + PathDelim + R.Name)
      else
        { without an error if it does not work }
        SysUtils.DeleteFile(Path + PathDelim + R.Name);
    until FindNext(R) <> 0;
    SysUtils.FindClose(R);
  end;
  RemoveDir(Path);
end;

procedure TTempDir.Remove;
begin
  RemoveTree(Path);
  { a later call makes a new one }
  if TempDirectory = Path then
    TempDirectory := '';
  Free;
end;

function TempDir: string;
var
  D: TTempDir;
begin
  if TempDirectory = '' then
  begin
    TempDirectory := Mkdtemp('', 'pymp-');
    Info('created temp directory ' + TempDirectory);
    D := TTempDir.Create;
    D.Path := TempDirectory;
    { late, when the listeners have removed their files }
    TFinalizer.Create(@D.Remove, -100);
  end;
  Result := TempDirectory;
end;

function MpInetAddress(const Host: string; Port: Integer): TPickleValue;
begin
  Result := MpArgs([Host, Port]);
end;

function IsNoAddress(const A: TPickleValue): Boolean;
begin
  Result := (A.Kind = pkNone) or ((A.Kind in [pkStr, pkBytes]) and
    (MpText(A) = '')) or ((A.Kind = pkTuple) and (A.Items = nil));
end;

function IsAbstract(const A: TPickleValue): Boolean;
begin
  { names on Linux that start with a zero byte are not in the file system }
  Result := (A.Kind in [pkStr, pkBytes]) and (Copy(MpText(A), 1, 1) = #0);
end;

function ArbitraryAddress(const Family: string): TPickleValue;
begin
  if Family = 'AF_INET' then
    Result := MpInetAddress('localhost', 0)
  else if Family = 'AF_UNIX' then
    { a new name in the folder of this process }
    Result := PickleStr(TempDir + '/listener-' + RandomName)
  {$IFDEF WINDOWS}
  else if Family = 'AF_PIPE' then
    { the names of pipes stand in a place of their own }
    Result := PickleStr(Format('\\.\pipe\pyc-%d-%d-%s', [CurrentPid,
      InterlockedIncrement(PipeCounter) - 1, RandomName]))
  {$ENDIF}
  else
    raise EPyValueError.Create('unrecognized family');
end;

function AddressType(const A: TPickleValue): string;
begin
  { a pair of host and port }
  if A.Kind = pkTuple then
    Result := 'AF_INET'
  { the two backslashes start the name of a pipe }
  else if (A.Kind = pkStr) and (Copy(A.StringValue, 1, 2) = '\\') then
    Result := 'AF_PIPE'
  else if (A.Kind = pkStr) or IsAbstract(A) then
    Result := 'AF_UNIX'
  else if (A.Kind = pkBytes) or not Truth(A) then
    raise EPyValueError.Create('address type of ' + MpRepr(A) +
      ' unrecognized')
  else
    raise EPyTypeError.Create('address type of ' + MpRepr(A) +
      ' unrecognized');
end;

procedure ValidateFamily(const Family: string);
begin
  if Family = {$IFDEF WINDOWS}'AF_UNIX'{$ELSE}'AF_PIPE'{$ENDIF} then
    raise EPyValueError.Create('Family ' + Family + ' is not recognized.');
end;

function FamilyNumber(const Family: string): Integer;
begin
  if Family = 'AF_INET' then
    Exit(AF_INET);
  {$IFDEF UNIX}
  if Family = 'AF_UNIX' then
    Exit(AF_UNIX);
  {$ENDIF}
  raise EPyAttributeError.Create('module ''socket'' has no attribute ' +
    PythonReprStr(Family));
end;

function ToSockAddress(const A: TPickleValue): TSockAddress;
begin
  if A.Kind = pkTuple then
  begin
    { what Python says for a wrong tuple }
    if Length(A.Items) <> 2 then
      raise EPyTypeError.Create('AF_INET address must be a pair ' +
        '(host, port)');
    Result := InetAddr(MpText(A.Items[0]), MpInt(A.Items[1]));
  end
  else
    Result := UnixAddr(MpText(A));
end;

function FromSockAddress(const A: TSockAddress): TPickleValue;
begin
  case A.Shape of
    asInet: Result := MpInetAddress(A.Host, A.Port);
    asUnix:
      if Copy(A.Path, 1, 1) = #0 then
        { str cannot stand for a name that starts with a zero }
        Result := MpBytes(A.Path)
      else
        Result := PickleStr(A.Path);
  else
    Result := PickleNone;
  end;
end;

{ ---- listeners ---- }

type
  TSocketListener = class(TMpListenerImpl)
  private
    FSocket: TPySocket;
    FUnlink: TFinalizer;
    FPath: string;
    procedure RemovePath;
  public
    constructor Create(const Address: TPickleValue; const Family: string;
      Backlog: Integer);
    destructor Destroy; override;
    function Accept: TMpConnection; override;
    procedure Close; override;
  end;

constructor TSocketListener.Create(const Address: TPickleValue;
  const Family: string; Backlog: Integer);
begin
  inherited Create;
  {$IFDEF UNIX}
  IgnoreSigPipe;
  {$ENDIF}
  FSocket := TPySocket.Create(FamilyNumber(Family));
  {$IFDEF UNIX}
  { so the address can be used again at once }
  FSocket.SetSockOpt(SOL_SOCKET, SO_REUSEADDR, 1);
  {$ENDIF}
  FSocket.SetBlocking(True);
  FSocket.Bind(ToSockAddress(Address));
  FSocket.Listen(Backlog);
  { for port 0 this has the one that was chosen }
  FAddress := FromSockAddress(FSocket.GetSockName);
  FLastAccepted := PickleNone;
  { the file of the socket must be removed at the end }
  if (Family = 'AF_UNIX') and not IsAbstract(Address) then
  begin
    FPath := MpText(Address);
    FUnlink := TFinalizer.Create(@RemovePath, 0);
  end;
end;

destructor TSocketListener.Destroy;
begin
  if FUnlink <> nil then
    FUnlink.Call;
  FSocket.Free;
  inherited Destroy;
end;

procedure TSocketListener.RemovePath;
begin
  SysUtils.DeleteFile(FPath);
end;

function TSocketListener.Accept: TMpConnection;
var
  S: TPySocket;
  Addr: TSockAddress;
begin
  S := FSocket.Accept(Addr);
  try
    FLastAccepted := FromSockAddress(Addr);
    S.SetBlocking(True);
    { from here on the connection owns the handle }
    Result := TMpStreamConnection.Create(S.Detach);
  finally
    S.Free;
  end;
end;

procedure TSocketListener.Close;
var
  F: TFinalizer;
begin
  FSocket.Close;
  F := FUnlink;
  FUnlink := nil;
  { Call also frees it }
  if F <> nil then
    F.Call;
end;

function SocketClient(const Address: TPickleValue): TMpConnection;
var
  S: TPySocket;
begin
  {$IFDEF UNIX}
  IgnoreSigPipe;
  {$ENDIF}
  S := TPySocket.Create(FamilyNumber(AddressType(Address)));
  try
    S.SetBlocking(True);
    S.Connect(ToSockAddress(Address));
    Result := TMpStreamConnection.Create(S.Detach);
  finally
    S.Free;
  { it has no handle any more, or the connection failed }
  end;
end;

{$IFDEF WINDOWS}
type
  TPipeListener = class(TMpListenerImpl)
  private
    FNext: THandle;
    FFinal: TFinalizer;
    function NewHandle(First: Boolean): THandle;
    procedure CloseNext;
  public
    constructor Create(const Address: TPickleValue);
    destructor Destroy; override;
    function Accept: TMpConnection; override;
    procedure Close; override;
  end;

constructor TPipeListener.Create(const Address: TPickleValue);
begin
  inherited Create;
  FAddress := Address;
  FLastAccepted := PickleNone;
  FNext := NewHandle(True);
  SubDebug('listener created with address=' + MpRepr(Address));
  FFinal := TFinalizer.Create(@CloseNext, 0);
end;

destructor TPipeListener.Destroy;
begin
  Close;
  inherited Destroy;
end;

function TPipeListener.NewHandle(First: Boolean): THandle;
var
  Flags: DWORD;
begin
  { both ways, and calls that do not wait }
  Flags := PIPE_ACCESS_DUPLEX or FILE_FLAG_OVERLAPPED;
  if First then
    { an error if somebody else has this name already }
    Flags := Flags or FILE_FLAG_FIRST_PIPE_INSTANCE;
  Result := win_CreateNamedPipe(PChar(MpText(FAddress)), Flags,
    PIPE_TYPE_MESSAGE or PIPE_READMODE_MESSAGE, PIPE_UNLIMITED_INSTANCES,
    PIPE_BUFSIZE, PIPE_BUFSIZE, NMPWAIT_WAIT_FOREVER, nil);
  { the call could not make the pipe }
  if Result = INVALID_HANDLE_VALUE then
    RaiseLastError;
end;

{ waits until the other end of a new pipe is opened }
procedure ConnectPipe(H: THandle);
var
  Ov: TOverlappedIo;
  Err, N: DWORD;
begin
  Ov := TOverlappedIo.Create(H, 0);
  try
    Err := 0;
    { False is normal here, the error tells what it means }
    if not win_ConnectNamedPipe(H, @Ov.FOv) then
      Err := GetLastError;
    if Err = ERROR_IO_PENDING_ then
    begin
      Ov.FPending := True;
      Ov.GetResult(True, N);
    end
    { the client can have come and gone }
    else if (Err <> 0) and (Err <> ERROR_PIPE_CONNECTED_) and
      (Err <> ERROR_NO_DATA_) then
      raise PyWindowsError(Err);
  finally
    Ov.Free;
  end;
end;

function TPipeListener.Accept: TMpConnection;
var
  H: THandle;
begin
  H := FNext;
  { the next client must always find a pipe }
  FNext := NewHandle(False);
  try
    ConnectPipe(H);
  except
    CloseHandle(H);
    raise;
  end;
  Result := TMpPipeConnection.Create(H);
end;

procedure TPipeListener.CloseNext;
begin
  SubDebug('closing listener with address=' + MpRepr(FAddress));
  CloseHandle(FNext);
end;

procedure TPipeListener.Close;
var
  F: TFinalizer;
begin
  F := FFinal;
  FFinal := nil;
  if F <> nil then
    F.Call;
end;

procedure SetMessageMode(H: THandle);
var
  Mode: DWORD;
begin
  Mode := PIPE_READMODE_MESSAGE;
  if not win_SetNamedPipeHandleState(H, @Mode, nil, nil) then
    RaiseLastError;
end;

function PipeClient(const Address: TPickleValue): TMpConnection;
var
  EndTime: Double;
  Err: DWORD;
  H: THandle;
  Name: string;
begin
  EndTime := MonoTime + CONNECTION_TIMEOUT;
  Name := MpText(Address);
  repeat
    H := INVALID_HANDLE_VALUE;
    { waits up to a second until a pipe is free }
    if win_WaitNamedPipe(PChar(Name), 1000) then
      H := CreateFileA(PChar(Name), GENERIC_READ or GENERIC_WRITE, 0, nil,
        OPEN_EXISTING, FILE_FLAG_OVERLAPPED, 0);
    if H = INVALID_HANDLE_VALUE then
    begin
      Err := GetLastError;
      { only a busy pipe is a reason to try again }
      if ((Err <> ERROR_SEM_TIMEOUT_) and (Err <> ERROR_PIPE_BUSY_)) or
        (MonoTime > EndTime) then
        raise PyWindowsError(Err);
    end;
  until H <> INVALID_HANDLE_VALUE;
  { a client starts in the other mode }
  SetMessageMode(H);
  Result := TMpPipeConnection.Create(H);
end;
{$ENDIF}

constructor TMpListener.Create(const AAddress: TPickleValue;
  const AFamily: string; ABacklog: Integer; const AAuthkey: RawByteString);
var
  Family: string;
  Addr: TPickleValue;
begin
  inherited Create;
  Family := AFamily;
  Addr := AAddress;
  { the address tells the family }
  if Family = '' then
    if IsNoAddress(Addr) then
      Family := DEFAULT_FAMILY
    else
      Family := AddressType(Addr);
  { no address: choose one }
  if IsNoAddress(Addr) then
    Addr := ArbitraryAddress(Family);
  ValidateFamily(Family);
  { a pipe on Windows, else a socket }
  {$IFDEF WINDOWS}
  if Family = 'AF_PIPE' then
    FImpl := TPipeListener.Create(Addr)
  else
  {$ENDIF}
    FImpl := TSocketListener.Create(Addr, Family, ABacklog);
  FAuthkey := AAuthkey;
end;

constructor TMpListener.Create;
begin
  Create(PickleNone);
end;

destructor TMpListener.Destroy;
begin
  Close;
  inherited Destroy;
end;

function TMpListener.Accept: TMpConnection;
begin
  if FImpl = nil then
    raise EPyOSError.Create('listener is closed');
  Result := FImpl.Accept;
  if FAuthkey = '' then
    Exit;
  try
    { both ends must show that they know the key }
    MpDeliverChallenge(Result, FAuthkey);
    MpAnswerChallenge(Result, FAuthkey);
  except
    Result.Free;
    raise;
  end;
end;

procedure TMpListener.Close;
var
  L: TMpListenerImpl;
{ so a second call does nothing }
begin
  L := FImpl;
  FImpl := nil;
  if L <> nil then
    try
      L.Close;
    finally
      L.Free;
    end;
end;

function TMpListener.GetAddress: TPickleValue;
begin
  if FImpl = nil then
    raise EPyAttributeError.Create('''NoneType'' object has no attribute ' +
      '''_address''');
  Result := FImpl.FAddress;
end;

function TMpListener.GetLastAccepted: TPickleValue;
begin
  if FImpl = nil then
    raise EPyAttributeError.Create('''NoneType'' object has no attribute ' +
      '''_last_accepted''');
  Result := FImpl.FLastAccepted;
end;

function MpClient(const Address: TPickleValue; const Family: string;
  const Authkey: RawByteString): TMpConnection;
var
  F: string;
begin
  F := Family;
  { the address tells the family }
  if F = '' then
    F := AddressType(Address);
  ValidateFamily(F);
  {$IFDEF WINDOWS}
  if F = 'AF_PIPE' then
    Result := PipeClient(Address)
  else
  {$ENDIF}
    Result := SocketClient(Address);
  if Authkey = '' then
    Exit;
  try
    { the other order than in Accept }
    MpAnswerChallenge(Result, Authkey);
    MpDeliverChallenge(Result, Authkey);
  except
    Result.Free;
    raise;
  end;
end;

{ ---- pipe ---- }

{$IFDEF UNIX}
procedure SetCloseOnExec(Fd: LongInt);
begin
  { other programs started from here do not get it }
  fpFcntl(Fd, F_SETFD, 1 { FD_CLOEXEC });
end;

procedure OpenPipe(out R, W: LongInt);
var
  Fds: TFilDes;
begin
  if fpPipe(Fds) < 0 then
    raise PyOSError(fpGetErrno);
  R := Fds[0];
  W := Fds[1];
  SetCloseOnExec(R);
  SetCloseOnExec(W);
end;

procedure MpPipe(out A, B: TMpConnection; Duplex: Boolean);
var
  S1, S2: TPySocket;
  R, W: LongInt;
begin
  IgnoreSigPipe;
  if not Duplex then
  begin
    OpenPipe(R, W);
    { A only reads, B only writes }
    A := TMpStreamConnection.Create(R, True, False);
    B := TMpStreamConnection.Create(W, False, True);
    Exit;
  end;
  SocketPair(S1, S2);
  try
    S1.SetBlocking(True);
    S2.SetBlocking(True);
    { the sockets give up their handles }
    A := TMpStreamConnection.Create(S1.Detach);
    B := TMpStreamConnection.Create(S2.Detach);
  finally
    S1.Free;
    S2.Free;
  end;
end;
{$ELSE}
procedure MpPipe(out A, B: TMpConnection; Duplex: Boolean);
var
  Name: string;
  Mode, Access, OutSize: DWORD;
  H1, H2: THandle;
begin
  { a pipe with a name that nobody else knows }
  Name := MpText(ArbitraryAddress('AF_PIPE'));
  if Duplex then
  begin
    Mode := PIPE_ACCESS_DUPLEX;
    Access := GENERIC_READ or GENERIC_WRITE;
    OutSize := PIPE_BUFSIZE;
  end
  else
  { A only reads, B only writes }
  begin
    Mode := PIPE_ACCESS_INBOUND;
    Access := GENERIC_WRITE;
    OutSize := 0;
  end;
  H1 := win_CreateNamedPipe(PChar(Name), Mode or FILE_FLAG_OVERLAPPED or
    FILE_FLAG_FIRST_PIPE_INSTANCE, PIPE_TYPE_MESSAGE or
    PIPE_READMODE_MESSAGE, 1, OutSize, PIPE_BUFSIZE, NMPWAIT_WAIT_FOREVER,
    nil);
  if H1 = INVALID_HANDLE_VALUE then
    RaiseLastError;
  H2 := CreateFileA(PChar(Name), Access, 0, nil, OPEN_EXISTING,
    FILE_FLAG_OVERLAPPED, 0);
  if H2 = INVALID_HANDLE_VALUE then
    RaiseLastError;
  { B gets whole messages too }
  SetMessageMode(H2);
  { both ends are in this process, so this does not wait }
  ConnectPipe(H1);
  A := TMpPipeConnection.Create(H1, True, Duplex);
  B := TMpPipeConnection.Create(H2, Duplex, True);
end;
{$ENDIF}

{ ---- authentication ---- }

const
  MESSAGE_LENGTH = 40;
  CHALLENGE = '#CHALLENGE#';
  WELCOME = '#WELCOME#';
  FAILURE = '#FAILURE#';

{ '' as the name for a peer that only knows md5 }
procedure SplitDigest(const Msg: RawByteString; out Name: string;
  out Payload: RawByteString);
var
  P: Integer;
begin
  Name := '';
  Payload := Msg;
  { the length of sha1 or md5, from old versions of Python }
  if (Length(Msg) = 20) or (Length(Msg) = 16) then
    Exit;
  if Copy(Msg, 1, 1) = '{' then
  begin
    { the name stands in braces, right at the start }
    P := Pos('}', Copy(Msg, 1, 10));
    if P > 0 then
    begin
      Name := Copy(Msg, 2, P - 2);
      Payload := Copy(Msg, P + 1, MaxInt);
      if (Name = 'md5') or (Name = 'sha256') or (Name = 'sha384') or
        (Name = 'sha3_256') or (Name = 'sha3_384') then
        Exit;
    end;
  end;
  raise EMpAuthenticationError.Create('unsupported message length, missing ' +
    'digest prefix, or unsupported digest: message=' +
    PythonReprBytes(Msg));
end;

function HmacText(const Key, Msg: RawByteString; const Name: string):
  RawByteString;
begin
  Result := ToText(HmacDigest(ToBytes(Key), ToBytes(Msg),
    HashAlgFromName(Name)));
end;

function SameDigest(const A, B: RawByteString): Boolean;
var
  { all of it is compared, so the time tells nothing }
  I, D: Integer;
begin
  D := 0;
  for I := 1 to Length(A) do
    D := D or (Ord(A[I]) xor Ord(B[I]));
  Result := D = 0;
end;

procedure VerifyChallenge(const Key, Msg, Response: RawByteString);
var
  Name: string;
  Mac, Expected: RawByteString;
begin
  SplitDigest(Response, Name, Mac);
  { old versions use md5 }
  if Name = '' then
    Name := 'md5';
  Expected := HmacText(Key, Msg, Name);
  if Length(Expected) <> Length(Mac) then
    raise EMpAuthenticationError.Create(Format(
      'expected ''%s'' of length %d got %d', [Name, Length(Expected),
      Length(Mac)]));
  if not SameDigest(Expected, Mac) then
    raise EMpAuthenticationError.Create('digest received was wrong');
end;

procedure MpDeliverChallenge(C: TMpConnection; const Authkey: RawByteString;
  const DigestName: string);
var
  Msg, Response: RawByteString;
begin
  { random bytes that are new each time }
  Msg := '{' + DigestName + '}' + ToText(SysRand.RandBytes(MESSAGE_LENGTH));
  C.SendBytes(CHALLENGE + Msg);
  Response := ToText(C.RecvBytes(256));
  try
    VerifyChallenge(Authkey, Msg, Response);
  except
    { tell the other side before the error }
    on EMpAuthenticationError do
    begin
      C.SendBytes(FAILURE);
      raise;
    end;
  end;
  C.SendBytes(WELCOME);
end;

procedure MpAnswerChallenge(C: TMpConnection; const Authkey: RawByteString);
var
  Msg, Payload: RawByteString;
  Name: string;
begin
  Msg := ToText(C.RecvBytes(256));
  { anything else is no server of this kind }
  if Copy(Msg, 1, Length(CHALLENGE)) <> CHALLENGE then
    raise EMpAuthenticationError.Create('Protocol error, expected ' +
      'challenge: message=' + PythonReprBytes(Msg));
  Delete(Msg, 1, Length(CHALLENGE));
  if Length(Msg) < 20 then
    raise EMpAuthenticationError.Create(Format(
      'challenge too short: %d bytes', [Length(Msg)]));
  { the server says which hash it wants }
  SplitDigest(Msg, Name, Payload);
  if Name = '' then
    C.SendBytes(HmacText(Authkey, Msg, 'md5'))
  else
    C.SendBytes('{' + Name + '}' + HmacText(Authkey, Msg, Name));
  if ToText(C.RecvBytes(256)) <> WELCOME then
    raise EMpAuthenticationError.Create('digest sent was rejected');
end;

{ ---- wait ---- }

{ the handle of an object to wait for; Direct if it is one that gets
  signalled itself, on Windows }
function WaitHandle(O: TObject; out Direct: Boolean): TMpHandle;
begin
  Direct := False;
  if O is TMpConnection then
    Result := TMpConnection(O).Fileno
  else if O is TPySocket then
    Result := TPySocket(O).Fileno
  else
  begin
    Direct := True;
    if O is TMpProcess then
      Result := TMpProcess(O).Sentinel
    else if O is TMpParentProcess then
      Result := TMpParentProcess(O).Sentinel
    else if O is TMpHandleBox then
      Result := TMpHandleBox(O).Handle
    else
      raise EPyValueError.Create('Invalid file object');
  end;
end;

{$IFDEF UNIX}
function MpWait(const Objects: array of TObject; Timeout: Double):
  TMpObjects;
var
  Fds: array of TPollFd;
  I, N, Ms: Integer;
  Direct: Boolean;
  Deadline: Double;
begin
  Result := nil;
  Fds := nil;
  { one more, so that there is an address also for an empty list }
  SetLength(Fds, Length(Objects) + 1);
  for I := 0 to High(Objects) do
  begin
    Fds[I].fd := WaitHandle(Objects[I], Direct);
    Fds[I].events := POLLIN;
  end;
  Deadline := MonoTime;
  if not IsNone(Timeout) then
    Deadline := Deadline + Timeout;
  repeat
    if IsNone(Timeout) then
      Ms := -1
    else if Timeout <= 0 then
      Ms := 0
    else if Timeout > 1e6 then
      Ms := 1000000000
    else
      Ms := Ceil(Timeout * 1000);
    N := fpPoll(@Fds[0], Length(Objects), Ms);
    { a signal is no error here }
    if (N < 0) and (fpGetErrno <> ESysEINTR) then
      raise PyOSError(fpGetErrno);
    if N > 0 then
    begin
      for I := 0 to High(Objects) do
        if Fds[I].revents <> 0 then
        begin
          { anything that happened counts, also an end or an error }
          SetLength(Result, Length(Result) + 1);
          Result[High(Result)] := Objects[I];
        end;
      Exit;
    end;
    if not IsNone(Timeout) then
    begin
      { after a signal only the rest of the time }
      Timeout := Deadline - MonoTime;
      if Timeout < 0 then
        Exit;
    end;
  until False;
end;
{$ELSE}
function MpWait(const Objects: array of TObject; Timeout: Double):
  TMpObjects;
var
  Ms, Err, N, Res: DWORD;
  I, J, First: Integer;
  Direct: Boolean;
  H: THandle;
  Ovs: array of TOverlappedIo;
  Handles: array of THandle;
  Owner: array of Integer;
  Ready: array of Boolean;

  function IsPipe(K: Integer): Boolean;
  begin
    Result := Objects[K] is TMpPipeConnection;
  end;

begin
  Result := nil;
  if IsNone(Timeout) then
    Ms := INFINITE
  else if Timeout < 0 then
    Ms := 0
  { longer than the call allows }
  else if Timeout > 4e6 then
    Ms := 4000000000
  else
    Ms := Trunc(Timeout * 1000 + 0.5);
  Ovs := nil;
  Handles := nil;
  Owner := nil;
  Ready := nil;
  SetLength(Ovs, Length(Objects));
  SetLength(Ready, Length(Objects));
  try
    for I := 0 to High(Objects) do
    begin
      H := THandle(WaitHandle(Objects[I], Direct));
      if not Direct then
      begin
        { a pipe or a socket }
        { a read of nothing ends when there is something to read }
        Ovs[I] := TOverlappedIo.Create(H, 0);
        try
          Err := Ovs[I].Read(0);
        except
          on E: EPyOSError do
          begin
            Err := E.WinError;
            if (Err <> ERROR_BROKEN_PIPE_) and
              (Err <> ERROR_NETNAME_DELETED_) then
              raise;
          end;
        end;
        { it has something now, or its end }
        if Err <> ERROR_IO_PENDING_ then
        begin
          { an empty message is gone from the pipe by this read }
          if (Err = 0) and (Ovs[I].GetResult(False, N) = 0) and IsPipe(I)
            then
            TMpPipeConnection(Objects[I]).FGotEmpty := True;
          Ready[I] := True;
          { the others are only looked at, without waiting }
          Ms := 0;
          Continue;
        end;
        H := Ovs[I].Event;
      end;
      { the handles to wait for, and to which object they belong }
      SetLength(Handles, Length(Handles) + 1);
      Handles[High(Handles)] := H;
      SetLength(Owner, Length(Owner) + 1);
      Owner[High(Owner)] := I;
    end;
    if Length(Handles) > 64 then
      raise EPyValueError.Create('need at most 63 handles, got a sequence ' +
        'of length ' + IntToStr(Length(Handles)));
    First := 0;
    if (Handles = nil) and (Ms <> 0) then
      Sleep(Ms);
    while First < Length(Handles) do
    begin
      { returns the first that is ready }
      Res := WaitForMultipleObjects(Length(Handles) - First,
        @Handles[First], False, Ms);
      if Res = WAIT_TIMEOUT then
        Break;
      if Res = WAIT_FAILED then
        RaiseLastError;
      { a lock whose owner has ended counts too }
      if Res >= WAIT_ABANDONED_0 then
        Dec(Res, WAIT_ABANDONED_0);
      { go on after it, to find all that are ready }
      First := First + Integer(Res);
      Ready[Owner[First]] := True;
      Inc(First);
      Ms := 0;
    end;
  finally
    { stop the reads that still run }
    for I := 0 to High(Ovs) do
      if (Ovs[I] <> nil) and Ovs[I].FPending then
        Ovs[I].Cancel;
    for I := 0 to High(Ovs) do
      if (Ovs[I] <> nil) and Ovs[I].FPending then
      begin
        try
          Err := Ovs[I].GetResult(True, N);
        except
          on E: EPyOSError do
            Err := E.WinError;
        end;
        { it was done before it could be stopped }
        if Err <> ERROR_OPERATION_ABORTED_ then
        begin
          Ready[I] := True;
          if (Err = 0) and IsPipe(I) then
            TMpPipeConnection(Objects[I]).FGotEmpty := True;
        end;
      end;
    for I := 0 to High(Ovs) do
      Ovs[I].Free;
  end;
  { in the order in which they were given }
  for J := 0 to High(Objects) do
    if Ready[J] then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Objects[J];
    end;
end;
{$ENDIF}
