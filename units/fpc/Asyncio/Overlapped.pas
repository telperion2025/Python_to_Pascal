unit Overlapped;

{ Overlapped - Free Pascal port of CPython 3.12.13 Modules/overlapped.c,
  the _overlapped module of Windows (PSF-2.0; see NOTICE.md and
  LICENSE-PSF.txt).

  Translated line by line from the C source: the completion port
  functions, the wait and event functions, BindLocal, FormatMessage,
  WSAConnect, ConnectPipe and the Overlapped object with its operations
  ReadFile, ReadFileInto, WSARecv, WSARecvInto, WSARecvFrom,
  WSARecvFromInto, WriteFile, WSASend, WSASendTo, AcceptEx, ConnectEx,
  DisconnectEx, TransmitFile and ConnectNamedPipe.

  Deviations from the C source:
  - The OVERLAPPED, the buffers and the address of an operation live
    in one record on the heap, because the kernel writes into them
    after the call returns. The ...Into methods take a pointer and
    the caller keeps that buffer alive until the operation is done.
    A write keeps a reference to its data in the record, and the
    caller must not change the data while the write is pending.
  - An empty write passes a pointer to a zero byte of the record,
    because an empty string has no data pointer here.
  - AcceptEx, ConnectEx, DisconnectEx and TransmitFile are found with
    WSAIoctl on the first use of one of them, not at import, and the
    error number is taken before closesocket there.
  - When the destructor finds an operation that will not end, it
    prints the RuntimeError of C with the repr of the object to
    ErrOutput and frees nothing of the heap record: the buffers
    stay allocated and the event stays open, because the kernel
    may still write into them.
  - The EventAttributes argument of CreateEvent does not exist; in C
    it had to be None.
  - GetResult gives a record instead of the varying Python values,
    and GetResultFrom gives the message and the address of
    WSARecvFrom.
  - An address is a TSockAddress of SocketX instead of a Python
    tuple.
  - On systems without Windows the unit is empty. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

{$IFDEF WINDOWS}
uses
  SocketX;

const
  { the constants of the module }
  ERROR_IO_PENDING = 997;
  ERROR_NETNAME_DELETED = 64;
  ERROR_OPERATION_ABORTED = 995;
  ERROR_SEM_TIMEOUT = 121;
  ERROR_PIPE_BUSY = 231;
  ERROR_PORT_UNREACHABLE = 1234;
  INFINITE_ = $FFFFFFFF;
  INVALID_HANDLE_VALUE_ = THandle(-1);
  SO_UPDATE_ACCEPT_CONTEXT = $700B;
  SO_UPDATE_CONNECT_CONTEXT = $7010;
  TF_REUSE_SOCKET = 2;

type
  { the four values that GetQueuedCompletionStatus gives }
  TCompletionStatus = record
    Err, Transferred: LongWord;
    Key: PtrUInt;
    Address: PtrUInt;
  end;

  { the result of GetResult }
  TOverlappedResult = record
    Data: RawByteString;      { the bytes of a read, else empty }
    Transferred: LongWord;    { the number of bytes }
    Addr: TSockAddress;       { of WSARecvFrom and WSARecvFromInto }
  end;

{ create a completion port or register a handle with one }
function CreateIoCompletionPort(FileHandle, Port: THandle; Key: PtrUInt;
  Concurrency: LongWord): THandle;
{ get a message from a port; False is None: the time is up }
function GetQueuedCompletionStatus(Port: THandle; Milliseconds: LongWord;
  out Status: TCompletionStatus): Boolean;
{ post a message to a port }
procedure PostQueuedCompletionStatus(Port: THandle; Bytes: LongWord;
  Key, Address: PtrUInt);
{ register a wait on Obj; when it ends, Port is notified }
function RegisterWaitWithQueue(Obj, Port: THandle; Address: PtrUInt;
  Milliseconds: LongWord): THandle;
{ unregister a wait handle }
procedure UnregisterWait(WaitHandle: THandle);
procedure UnregisterWaitEx(WaitHandle, Event: THandle);
{ create an event; '' is None }
function CreateEvent(ManualReset, InitialState: Boolean;
  const Name: UnicodeString = ''): THandle;
{ set event }
procedure SetEvent(Handle: THandle);
{ reset event }
procedure ResetEvent(Handle: THandle);
{ bind a socket to an arbitrary local port; Family is AF_INET or
  AF_INET6 }
procedure BindLocal(Socket: THandle; Family: Integer);
{ the message of an error code, as UTF-8 }
function FormatMessage(Code: LongWord): string;
{ bind a remote address to a connectionless (UDP) socket }
procedure WSAConnect(Socket: THandle; const Addr: TSockAddress);
{ connect to a pipe for overlapped I/O }
function ConnectPipe(const Address: UnicodeString): THandle;

type
  { an OVERLAPPED structure with the data of one operation }
  TOverlapped = class
    private
      FData: Pointer;
      function GetAddress: PtrUInt;
      function GetPending: Boolean;
      function GetError: LongWord;
      function GetEvent: THandle;
    public
      constructor Create(AEvent: THandle = INVALID_HANDLE_VALUE_);
      destructor Destroy; override;
      { cancel the overlapped operation }
      procedure Cancel;
      { retrieve the result of the operation }
      function GetResult(Wait: Boolean = False): TOverlappedResult;
      { the message of WSARecvFrom with the address of its sender }
      function GetResultFrom(out Addr: TSockAddress;
        Wait: Boolean = False): RawByteString;
      { start an overlapped read }
      procedure ReadFile(Handle: THandle; Size: LongWord);
      { start an overlapped read into a buffer of the caller }
      procedure ReadFileInto(Handle: THandle; Buf: PByte;
        Count: PtrUInt);
      { start an overlapped receive }
      procedure WSARecv(Handle: THandle; Size: LongWord;
        Flags: LongWord = 0);
      { start an overlapped receive into a buffer of the caller }
      procedure WSARecvInto(Handle: THandle; Buf: PByte;
        Count: PtrUInt; Flags: LongWord);
      { start an overlapped receive from a connectionless socket }
      procedure WSARecvFrom(Handle: THandle; Size: LongWord;
        Flags: LongWord = 0);
      { start an overlapped receive from a connectionless socket
        into a buffer of the caller }
      procedure WSARecvFromInto(Handle: THandle; Buf: PByte;
        Count: PtrUInt; Size: LongWord; Flags: LongWord = 0);
      { start an overlapped write }
      procedure WriteFile(Handle: THandle; const Data: RawByteString);
      { start an overlapped send }
      procedure WSASend(Handle: THandle; const Data: RawByteString;
        Flags: LongWord);
      { start an overlapped send to a connectionless socket }
      procedure WSASendTo(Handle: THandle; const Data: RawByteString;
        Flags: LongWord; const Addr: TSockAddress);
      { start an overlapped wait for a client to connect }
      procedure AcceptEx(ListenHandle, AcceptHandle: THandle);
      { start an overlapped connect; the socket must be bound already }
      procedure ConnectEx(Handle: THandle; const Addr: TSockAddress);
      { start an overlapped disconnect }
      procedure DisconnectEx(Handle: THandle; Flags: LongWord);
      { transmit file data over a connected socket }
      procedure TransmitFile(Socket, FileHandle: THandle;
        Offset, OffsetHigh, CountToWrite, CountPerSend, Flags: LongWord);
      { start an overlapped wait for a client to connect to a pipe;
        True when the pipe is connected already }
      function ConnectNamedPipe(Pipe: THandle): Boolean;
      { the address of the OVERLAPPED structure }
      property Address: PtrUInt read GetAddress;
      { whether the operation is pending }
      property Pending: Boolean read GetPending;
      { the error of the last method call }
      property Error: LongWord read GetError;
      { the event handle of the OVERLAPPED structure }
      property Event: THandle read GetEvent;
    end;
{$ENDIF}

implementation

{$IFDEF WINDOWS}
uses
  SysUtils, PyTypes, PyErrors;

{$PACKRECORDS C}
type
  { OVERLAPPED }
  POvl = ^TOvl;
  TOvl = record
    Internal, InternalHigh: PtrUInt;
    Offset, OffsetHigh: LongWord;
    hEvent: THandle;
  end;
  PPOvl = ^POvl;

  { WSABUF }
  PWSABuf = ^TWSABuf;
  TWSABuf = record
    len: LongWord;
    buf: Pointer;
  end;

  { sockaddr_in and sockaddr_in6, which is 28 bytes }
  PSockAddrIn = ^TSockAddrIn;
  TSockAddrIn = record
    Family: Word;
    Port: Word;
    Addr: array[0..3] of Byte;
    Zero: array[0..7] of Byte;
  end;
  TSockAddrIn6 = record
    Family: Word;
    Port: Word;
    FlowInfo: LongWord;
    Addr: array[0..15] of Byte;
    ScopeId: LongWord;
  end;

  PLongWord = ^LongWord;
  PPtrUInt = ^PtrUInt;

  { the type of an operation, with the names of C }
  TOpType = (TYPE_NONE, TYPE_NOT_STARTED, TYPE_READ, TYPE_READINTO,
    TYPE_WRITE, TYPE_ACCEPT, TYPE_CONNECT, TYPE_DISCONNECT,
    TYPE_CONNECT_NAMED_PIPE, TYPE_WAIT_NAMED_PIPE_AND_CONNECT,
    TYPE_TRANSMIT_FILE, TYPE_READ_FROM, TYPE_WRITE_TO,
    TYPE_READ_FROM_INTO);

  { the data of an operation. it lies on the heap because the kernel
    writes into it after the call returns. the fields are those of
    the union of C, each with a name of its own. }
  POverlappedData = ^TOverlappedData;
  TOverlappedData = record
    Ovl: TOvl;
    Handle: THandle;            { the file handle, for convenience }
    Error: LongWord;            { the error of the last method call }
    OpType: TOpType;
    { TYPE_READ and TYPE_ACCEPT: the buffer allocated by us }
    AllocatedBuffer: RawByteString;
    { TYPE_WRITE, TYPE_WRITE_TO and TYPE_READINTO: the buffer of the
      caller; WriteData keeps the string of a write alive }
    UserBuf: PByte;
    UserLen: PtrUInt;
    WriteData: RawByteString;
    { TYPE_READ_FROM }
    ReadFromResult: Boolean;
    ReadFromHasBuffer: Boolean;
    ReadFromBuffer: RawByteString;
    ReadFromAddress: TSockAddrIn6;
    ReadFromAddressLength: LongInt;
    { TYPE_READ_FROM_INTO }
    ReadFromIntoResult: Boolean;
    ReadFromIntoBuf: PByte;
    ReadFromIntoLen: PtrUInt;
    ReadFromIntoAddress: TSockAddrIn6;
    ReadFromIntoAddressLength: LongInt;
    { a valid pointer for a write of no bytes }
    Dummy: Byte;
  end;

  { the data of the callback of RegisterWaitWithQueue }
  PPostCallbackData = ^TPostCallbackData;
  TPostCallbackData = record
    CompletionPort: THandle;
    Overlapped: Pointer;
  end;

  { the callback of RegisterWaitForSingleObject }
  TWaitOrTimerCallback = procedure(Parameter: Pointer;
    TimerOrWaitFired: Byte) stdcall;

  { the extension functions of mswsock.h, found with WSAIoctl }
  TAcceptExFunc = function(ListenSocket, AcceptSocket: PtrUInt;
    OutputBuffer: Pointer; ReceiveDataLength, LocalAddressLength,
    RemoteAddressLength: LongWord; BytesReceived: PLongWord;
    Overlapped: POvl): LongBool; stdcall;
  TConnectExFunc = function(S: PtrUInt; Name: Pointer; NameLen: LongInt;
    SendBuffer: Pointer; SendDataLength: LongWord; BytesSent: PLongWord;
    Overlapped: POvl): LongBool; stdcall;
  TDisconnectExFunc = function(S: PtrUInt; Overlapped: POvl;
    Flags, Reserved: LongWord): LongBool; stdcall;
  TTransmitFileFunc = function(S: PtrUInt; FileHandle: THandle;
    NumberOfBytesToWrite, NumberOfBytesPerSend: LongWord;
    Overlapped: POvl; TransmitBuffers: Pointer; Flags: LongWord):
    LongBool; stdcall;

const
  { the error numbers of the C source }
  ERROR_SUCCESS = 0;
  ERROR_BROKEN_PIPE = 109;
  ERROR_MORE_DATA = 234;
  ERROR_PIPE_CONNECTED = 535;
  ERROR_NOT_FOUND = 1168;
  ERROR_CONNECTION_REFUSED = 1225;
  ERROR_CONNECTION_ABORTED = 1236;
  WAIT_TIMEOUT = 258;
  STATUS_PENDING = $103;
  SOCKET_ERROR = -1;
  ULONG_MAX_: PtrUInt = $FFFFFFFF;
  SIO_GET_EXTENSION_FUNCTION_POINTER = $C8000006;
  WT_EXECUTEINWAITTHREAD = 2;
  WT_EXECUTEONLYONCE = 8;
  FORMAT_MESSAGE_ALLOCATE_BUFFER = $100;
  FORMAT_MESSAGE_IGNORE_INSERTS = $200;
  FORMAT_MESSAGE_FROM_SYSTEM = $1000;
  { MAKELANGID(LANG_NEUTRAL, SUBLANG_DEFAULT) }
  LANG_NEUTRAL_DEFAULT = $400;
  GENERIC_READ = $80000000;
  GENERIC_WRITE = $40000000;
  OPEN_EXISTING = 3;
  FILE_FLAG_OVERLAPPED = $40000000;

  { the GUIDs of mswsock.h }
  WSAID_ACCEPTEX: TGUID = (D1: $b5367df1; D2: $cbac; D3: $11cf;
    D4: ($95, $ca, $00, $80, $5f, $48, $a1, $92));
  WSAID_CONNECTEX: TGUID = (D1: $25a207b9; D2: $ddf3; D3: $4660;
    D4: ($8e, $e9, $76, $e5, $8c, $74, $06, $3e));
  WSAID_DISCONNECTEX: TGUID = (D1: $7fda2e11; D2: $8630; D3: $436f;
    D4: ($a0, $31, $f5, $36, $a6, $ee, $c1, $57));
  WSAID_TRANSMITFILE: TGUID = (D1: $b5367df0; D2: $cbac; D3: $11cf;
    D4: ($95, $ca, $00, $80, $5f, $48, $a1, $92));

{ the Windows functions, declared here so that the unit does not
  depend on how a given FPC unit declares them }
function c_CreateIoCompletionPort(FileHandle, ExistingPort: THandle;
  CompletionKey: PtrUInt; Concurrency: LongWord): THandle; stdcall;
  external 'kernel32.dll' name 'CreateIoCompletionPort';
function c_GetQueuedCompletionStatus(Port: THandle;
  NumberOfBytes: PLongWord; CompletionKey: PPtrUInt; Overlapped: PPOvl;
  Milliseconds: LongWord): LongBool; stdcall;
  external 'kernel32.dll' name 'GetQueuedCompletionStatus';
function c_PostQueuedCompletionStatus(Port: THandle; Bytes: LongWord;
  Key: PtrUInt; Overlapped: Pointer): LongBool; stdcall;
  external 'kernel32.dll' name 'PostQueuedCompletionStatus';
function c_RegisterWaitForSingleObject(out NewWaitObject: THandle;
  Obj: THandle; Callback: TWaitOrTimerCallback; Context: Pointer;
  Milliseconds, Flags: LongWord): LongBool; stdcall;
  external 'kernel32.dll' name 'RegisterWaitForSingleObject';
function c_UnregisterWait(WaitHandle: THandle): LongBool; stdcall;
  external 'kernel32.dll' name 'UnregisterWait';
function c_UnregisterWaitEx(WaitHandle, CompletionEvent: THandle):
  LongBool; stdcall; external 'kernel32.dll' name 'UnregisterWaitEx';
function c_CreateEventW(Attributes: Pointer; ManualReset,
  InitialState: LongBool; Name: PWideChar): THandle; stdcall;
  external 'kernel32.dll' name 'CreateEventW';
function c_SetEvent(Handle: THandle): LongBool; stdcall;
  external 'kernel32.dll' name 'SetEvent';
function c_ResetEvent(Handle: THandle): LongBool; stdcall;
  external 'kernel32.dll' name 'ResetEvent';
function c_CloseHandle(Handle: THandle): LongBool; stdcall;
  external 'kernel32.dll' name 'CloseHandle';
function c_CancelIoEx(Handle: THandle; Overlapped: POvl): LongBool;
  stdcall; external 'kernel32.dll' name 'CancelIoEx';
function c_GetOverlappedResult(Handle: THandle; Overlapped: POvl;
  Bytes: PLongWord; Wait: LongBool): LongBool; stdcall;
  external 'kernel32.dll' name 'GetOverlappedResult';
function c_ReadFile(Handle: THandle; Buffer: Pointer;
  BytesToRead: LongWord; BytesRead: PLongWord; Overlapped: POvl):
  LongBool; stdcall; external 'kernel32.dll' name 'ReadFile';
function c_WriteFile(Handle: THandle; Buffer: Pointer;
  BytesToWrite: LongWord; BytesWritten: PLongWord; Overlapped: POvl):
  LongBool; stdcall; external 'kernel32.dll' name 'WriteFile';
function c_CreateFileW(Name: PWideChar; Access, ShareMode: LongWord;
  SecurityAttributes: Pointer; CreationDisposition,
  FlagsAndAttributes: LongWord; TemplateFile: THandle): THandle;
  stdcall; external 'kernel32.dll' name 'CreateFileW';
function c_ConnectNamedPipe(Pipe: THandle; Overlapped: POvl): LongBool;
  stdcall; external 'kernel32.dll' name 'ConnectNamedPipe';
function c_FormatMessageW(Flags: LongWord; Source: Pointer;
  MessageId, LanguageId: LongWord; Buffer: Pointer; Size: LongWord;
  Arguments: Pointer): LongWord; stdcall;
  external 'kernel32.dll' name 'FormatMessageW';
function c_LocalFree(Mem: Pointer): Pointer; stdcall;
  external 'kernel32.dll' name 'LocalFree';
procedure c_SetLastError(Err: LongWord); stdcall;
  external 'kernel32.dll' name 'SetLastError';
function c_HeapAlloc(Heap: THandle; Flags: LongWord; Bytes: PtrUInt):
  Pointer; stdcall; external 'kernel32.dll' name 'HeapAlloc';
function c_HeapFree(Heap: THandle; Flags: LongWord; Mem: Pointer):
  LongBool; stdcall; external 'kernel32.dll' name 'HeapFree';
function c_GetProcessHeap: THandle; stdcall;
  external 'kernel32.dll' name 'GetProcessHeap';
function c_WSAGetLastError: LongInt; stdcall;
  external 'ws2_32.dll' name 'WSAGetLastError';
function c_WSAIoctl(S: PtrUInt; Code: LongWord; InBuf: Pointer;
  InLen: LongWord; OutBuf: Pointer; OutLen: LongWord; out Got: LongWord;
  Overlapped, Completion: Pointer): LongInt; stdcall;
  external 'ws2_32.dll' name 'WSAIoctl';
function c_socket(Af, Kind, Proto: LongInt): PtrUInt; stdcall;
  external 'ws2_32.dll' name 'socket';
function c_closesocket(S: PtrUInt): LongInt; stdcall;
  external 'ws2_32.dll' name 'closesocket';
function c_bind(S: PtrUInt; Addr: Pointer; Len: LongInt): LongInt;
  stdcall; external 'ws2_32.dll' name 'bind';
function c_WSAConnect(S: PtrUInt; Name: Pointer; NameLen: LongInt;
  CallerData, CalleeData, SQOS, GQOS: Pointer): LongInt; stdcall;
  external 'ws2_32.dll' name 'WSAConnect';
function c_WSAStringToAddressW(Str: PWideChar; Family: LongInt;
  ProtocolInfo: Pointer; Address: Pointer; AddressLength: PLongInt):
  LongInt; stdcall; external 'ws2_32.dll' name 'WSAStringToAddressW';
function c_WSARecv(S: PtrUInt; Buffers: PWSABuf; BufferCount: LongWord;
  BytesRecvd: PLongWord; Flags: PLongWord; Overlapped: POvl;
  Completion: Pointer): LongInt; stdcall;
  external 'ws2_32.dll' name 'WSARecv';
function c_WSARecvFrom(S: PtrUInt; Buffers: PWSABuf;
  BufferCount: LongWord; BytesRecvd: PLongWord; Flags: PLongWord;
  From: Pointer; FromLen: PLongInt; Overlapped: POvl;
  Completion: Pointer): LongInt; stdcall;
  external 'ws2_32.dll' name 'WSARecvFrom';
function c_WSASend(S: PtrUInt; Buffers: PWSABuf; BufferCount: LongWord;
  BytesSent: PLongWord; Flags: LongWord; Overlapped: POvl;
  Completion: Pointer): LongInt; stdcall;
  external 'ws2_32.dll' name 'WSASend';
function c_WSASendTo(S: PtrUInt; Buffers: PWSABuf; BufferCount: LongWord;
  BytesSent: PLongWord; Flags: LongWord; ToAddr: Pointer; ToLen: LongInt;
  Overlapped: POvl; Completion: Pointer): LongInt; stdcall;
  external 'ws2_32.dll' name 'WSASendTo';

var
  { the extension functions, nil until the first use }
  PAcceptEx: TAcceptExFunc = nil;
  PConnectEx: TConnectExFunc = nil;
  PDisconnectEx: TDisconnectExFunc = nil;
  PTransmitFile: TTransmitFileFunc = nil;

{ HasOverlappedIoCompleted }
function HasOverlappedIoCompleted(Ovl: POvl): Boolean;
begin
  Result := Ovl^.Internal <> STATUS_PENDING;
end;

{ mark_as_completed: used when a read produces ERROR_BROKEN_PIPE }
procedure MarkAsCompleted(Ovl: POvl);
begin
  Ovl^.Internal := 0;
  if Ovl^.hEvent <> 0 then
    c_SetEvent(Ovl^.hEvent);
end;

{ SetFromWindowsErr: 0 means the last error. the two connection
  errors have classes of their own; all others are OSError with the
  Windows text. the exception is returned, the caller raises it. }
function FromWindowsErr(Err: LongWord): EPyOSError;
var
  E: EPyOSError;
begin
  if Err = 0 then
    Err := GetLastOSError;
  case Err of
    ERROR_CONNECTION_REFUSED:
      begin
        E := PyErrors.PyWindowsError(Integer(Err));
        Result := EPyConnectionRefusedError.CreateWin(E.WinError,
          E.Errno, E.StrError, '');
        E.Free;
      end;
    ERROR_CONNECTION_ABORTED:
      begin
        E := PyErrors.PyWindowsError(Integer(Err));
        Result := EPyConnectionAbortedError.CreateWin(E.WinError,
          E.Errno, E.StrError, '');
        E.Free;
      end;
  else
    Result := PyErrors.PyWindowsError(Integer(Err));
  end;
end;

{ Overlapped_clear }
procedure OverlappedClear(D: POverlappedData);
begin
  case D^.OpType of
    TYPE_READ, TYPE_ACCEPT:
      D^.AllocatedBuffer := '';
    TYPE_READ_FROM:
      begin
        D^.ReadFromResult := False;
        D^.ReadFromHasBuffer := False;
        D^.ReadFromBuffer := '';
      end;
    TYPE_READ_FROM_INTO:
      begin
        D^.ReadFromIntoResult := False;
        D^.ReadFromIntoBuf := nil;
        D^.ReadFromIntoLen := 0;
      end;
    TYPE_WRITE, TYPE_WRITE_TO, TYPE_READINTO:
      begin
        D^.UserBuf := nil;
        D^.UserLen := 0;
        D^.WriteData := '';
      end;
  end;
  D^.OpType := TYPE_NOT_STARTED;
end;

{ parse_address: the address of a TSockAddress in the record of the
  system; the result is its length }
function ParseAddress(const Addr: TSockAddress;
  out Address: TSockAddrIn6): LongInt;
var
  Host: UnicodeString;
  Len: LongInt;
  PIn4: PSockAddrIn;
  Err: LongWord;
begin
  FillChar(Address, SizeOf(Address), 0);
  Len := LongInt(SizeOf(Address));
  case Addr.Shape of
    SocketX.asInet:
      begin
        Address.Family := SocketX.AF_INET;
        Host := UTF8Decode(Addr.Host);
        if c_WSAStringToAddressW(PWideChar(Host), SocketX.AF_INET, nil,
          @Address, @Len) < 0 then
        begin
          Err := LongWord(c_WSAGetLastError);
          raise FromWindowsErr(Err);
        end;
        { the port is in the order of the network; the format H of
          Python takes the low 16 bits of it without an error }
        PIn4 := PSockAddrIn(@Address);
        PIn4^.Port := Word(SocketX.Htons(Addr.Port and $FFFF));
        Result := Len;
      end;
    SocketX.asInet6:
      begin
        Address.Family := SocketX.AF_INET6;
        Host := UTF8Decode(Addr.Host);
        if c_WSAStringToAddressW(PWideChar(Host), SocketX.AF_INET6, nil,
          @Address, @Len) < 0 then
        begin
          Err := LongWord(c_WSAGetLastError);
          raise FromWindowsErr(Err);
        end;
        { the low 16 bits of the port, as the format H of Python }
        Address.Port := Word(SocketX.Htons(Addr.Port and $FFFF));
        { the flow number goes in without byte swapping, as in C }
        Address.FlowInfo := Addr.FlowInfo;
        Address.ScopeId := Addr.ScopeId;
        Result := Len;
      end;
  else
    raise EPyValueError.Create('illegal address_as_bytes argument');
  end;
end;

{ unparse_address: the TSockAddress of an address that the kernel
  wrote }
function UnparseAddress(const Address: TSockAddrIn6): TSockAddress;
var
  PIn4: PSockAddrIn;
  Bytes: TByteArray;
  Host: string;
  Port: Integer;
  Flow: LongWord;
begin
  case Address.Family of
    SocketX.AF_INET:
      begin
        PIn4 := PSockAddrIn(@Address);
        SetLength(Bytes, 4);
        Move(PIn4^.Addr[0], Bytes[0], 4);
        Host := SocketX.InetNtop(SocketX.AF_INET, Bytes);
        Port := SocketX.Ntohs(Int64(PIn4^.Port));
        Result := SocketX.InetAddr(Host, Port);
      end;
    SocketX.AF_INET6:
      begin
        SetLength(Bytes, 16);
        Move(Address.Addr[0], Bytes[0], 16);
        Host := SocketX.InetNtop(SocketX.AF_INET6, Bytes);
        Port := SocketX.Ntohs(Int64(Address.Port));
        { the flow number comes out through ntohl, as in C }
        Flow := SocketX.Ntohl(Int64(Address.FlowInfo));
        Result := SocketX.Inet6Addr(Host, Port, Flow, Address.ScopeId);
      end;
  else
    raise EPyValueError.Create(
      'recvfrom returned unsupported address family');
  end;
end;

{ initialize_function_pointers, called on the first use of one of the
  extension functions instead of at import }
procedure EnsureFunctions;
var
  S: PtrUInt;
  DwBytes: LongWord;
  Err: LongWord;
  Ok: Boolean;
begin
  if (PAcceptEx <> nil) and (PConnectEx <> nil) and
    (PDisconnectEx <> nil) and (PTransmitFile <> nil) then
    Exit;
  S := c_socket(SocketX.AF_INET, SocketX.SOCK_STREAM,
    SocketX.IPPROTO_TCP);
  if S = PtrUInt(-1) then
    raise FromWindowsErr(LongWord(c_WSAGetLastError));
  DwBytes := 0;
  Ok := c_WSAIoctl(S, SIO_GET_EXTENSION_FUNCTION_POINTER,
    @WSAID_ACCEPTEX, SizeOf(WSAID_ACCEPTEX), @PAcceptEx,
    SizeOf(PAcceptEx), DwBytes, nil, nil) <> SOCKET_ERROR;
  if Ok then
    Ok := c_WSAIoctl(S, SIO_GET_EXTENSION_FUNCTION_POINTER,
      @WSAID_CONNECTEX, SizeOf(WSAID_CONNECTEX), @PConnectEx,
      SizeOf(PConnectEx), DwBytes, nil, nil) <> SOCKET_ERROR;
  if Ok then
    Ok := c_WSAIoctl(S, SIO_GET_EXTENSION_FUNCTION_POINTER,
      @WSAID_DISCONNECTEX, SizeOf(WSAID_DISCONNECTEX), @PDisconnectEx,
      SizeOf(PDisconnectEx), DwBytes, nil, nil) <> SOCKET_ERROR;
  if Ok then
    Ok := c_WSAIoctl(S, SIO_GET_EXTENSION_FUNCTION_POINTER,
      @WSAID_TRANSMITFILE, SizeOf(WSAID_TRANSMITFILE), @PTransmitFile,
      SizeOf(PTransmitFile), DwBytes, nil, nil) <> SOCKET_ERROR;
  if not Ok then
  begin
    { the error number is taken before closesocket, unlike in C }
    Err := LongWord(c_WSAGetLastError);
    c_closesocket(S);
    raise FromWindowsErr(Err);
  end;
  c_closesocket(S);
end;

{$PUSH}{$R-}{$Q-}{$S-}{$I-}
{ PostToQueueCallback runs on a thread of Windows that the Free Pascal
  runtime does not know. it uses no strings, no exceptions and no heap
  of Free Pascal. }
procedure PostToQueueCallback(Parameter: Pointer;
  TimerOrWaitFired: Byte); stdcall;
var
  D: PPostCallbackData;
begin
  D := PPostCallbackData(Parameter);
  c_PostQueuedCompletionStatus(D^.CompletionPort,
    LongWord(TimerOrWaitFired), 0, D^.Overlapped);
  { the possible error is ignored, as in C }
  c_HeapFree(c_GetProcessHeap, 0, D);
end;
{$POP}

{ do_ReadFile }
procedure DoReadFile(D: POverlappedData; Handle: THandle;
  BufStart: PByte; BufLen: LongWord);
var
  NRead: LongWord;
  Ret: LongBool;
  Err: LongWord;
begin
  NRead := 0;
  Ret := c_ReadFile(Handle, BufStart, BufLen, @NRead, @D^.Ovl);
  if Ret then
    Err := ERROR_SUCCESS
  else
    Err := GetLastOSError;
  D^.Error := Err;
  case Err of
    ERROR_BROKEN_PIPE:
      begin
        MarkAsCompleted(@D^.Ovl);
        raise FromWindowsErr(Err);
      end;
    ERROR_SUCCESS, ERROR_MORE_DATA, ERROR_IO_PENDING: ;
  else
    OverlappedClear(D);
    raise FromWindowsErr(Err);
  end;
end;

{ do_WSARecv }
procedure DoWSARecv(D: POverlappedData; Handle: THandle;
  BufStart: PByte; BufLen, Flags: LongWord);
var
  NRead: LongWord;
  WsaBuf: TWSABuf;
  Flg: LongWord;
  Ret: LongInt;
  Err: LongWord;
begin
  NRead := 0;
  WsaBuf.len := BufLen;
  WsaBuf.buf := BufStart;
  Flg := Flags;
  Ret := c_WSARecv(PtrUInt(Handle), @WsaBuf, 1, @NRead, @Flg,
    @D^.Ovl, nil);
  if Ret < 0 then
    Err := LongWord(c_WSAGetLastError)
  else
    Err := ERROR_SUCCESS;
  D^.Error := Err;
  case Err of
    ERROR_BROKEN_PIPE:
      begin
        MarkAsCompleted(@D^.Ovl);
        raise FromWindowsErr(Err);
      end;
    ERROR_SUCCESS, ERROR_MORE_DATA, ERROR_IO_PENDING: ;
  else
    OverlappedClear(D);
    raise FromWindowsErr(Err);
  end;
end;

{ ---- the completion port ---- }

function CreateIoCompletionPort(FileHandle, Port: THandle; Key: PtrUInt;
  Concurrency: LongWord): THandle;
var
  Ret: THandle;
begin
  Ret := c_CreateIoCompletionPort(FileHandle, Port, Key, Concurrency);
  if Ret = 0 then
    raise FromWindowsErr(0);
  Result := Ret;
end;

function GetQueuedCompletionStatus(Port: THandle; Milliseconds: LongWord;
  out Status: TCompletionStatus): Boolean;
var
  NumberOfBytes: LongWord;
  CompletionKey: PtrUInt;
  Overlapped: POvl;
  Ret: LongBool;
  Err: LongWord;
begin
  NumberOfBytes := 0;
  CompletionKey := 0;
  Overlapped := nil;
  Ret := c_GetQueuedCompletionStatus(Port, @NumberOfBytes,
    @CompletionKey, @Overlapped, Milliseconds);
  if Ret then
    Err := ERROR_SUCCESS
  else
    Err := GetLastOSError;
  if Overlapped = nil then
  begin
    if Err = WAIT_TIMEOUT then
      Exit(False);
    raise FromWindowsErr(Err);
  end;
  Status.Err := Err;
  Status.Transferred := NumberOfBytes;
  Status.Key := CompletionKey;
  Status.Address := PtrUInt(Overlapped);
  Result := True;
end;

procedure PostQueuedCompletionStatus(Port: THandle; Bytes: LongWord;
  Key, Address: PtrUInt);
var
  Ret: LongBool;
begin
  Ret := c_PostQueuedCompletionStatus(Port, Bytes, Key,
    Pointer(Address));
  if not Ret then
    raise FromWindowsErr(0);
end;

{ ---- waits and events ---- }

function RegisterWaitWithQueue(Obj, Port: THandle; Address: PtrUInt;
  Milliseconds: LongWord): THandle;
var
  NewWaitObject: THandle;
  D: PPostCallbackData;
  Err: LongWord;
begin
  { HeapAlloc, because the callback runs on a thread that the Free
    Pascal runtime does not know }
  D := PPostCallbackData(c_HeapAlloc(c_GetProcessHeap, 0,
    PtrUInt(SizeOf(TPostCallbackData))));
  if D = nil then
    raise FromWindowsErr(0);
  D^.CompletionPort := Port;
  D^.Overlapped := Pointer(Address);
  NewWaitObject := 0;
  if not c_RegisterWaitForSingleObject(NewWaitObject, Obj,
    @PostToQueueCallback, D, Milliseconds,
    WT_EXECUTEINWAITTHREAD or WT_EXECUTEONLYONCE) then
  begin
    Err := GetLastOSError;
    c_HeapFree(c_GetProcessHeap, 0, D);
    raise FromWindowsErr(Err);
  end;
  Result := NewWaitObject;
end;

procedure UnregisterWait(WaitHandle: THandle);
var
  Ret: LongBool;
begin
  Ret := c_UnregisterWait(WaitHandle);
  if not Ret then
    raise FromWindowsErr(0);
end;

procedure UnregisterWaitEx(WaitHandle, Event: THandle);
var
  Ret: LongBool;
begin
  Ret := c_UnregisterWaitEx(WaitHandle, Event);
  if not Ret then
    raise FromWindowsErr(0);
end;

function CreateEvent(ManualReset, InitialState: Boolean;
  const Name: UnicodeString): THandle;
var
  PName: PWideChar;
  Ret: THandle;
begin
  { '' stands for None }
  if Name = '' then
    PName := nil
  else
    PName := PWideChar(Name);
  Ret := c_CreateEventW(nil, ManualReset, InitialState, PName);
  if Ret = 0 then
    raise FromWindowsErr(0);
  Result := Ret;
end;

procedure SetEvent(Handle: THandle);
var
  Ret: LongBool;
begin
  Ret := c_SetEvent(Handle);
  if not Ret then
    raise FromWindowsErr(0);
end;

procedure ResetEvent(Handle: THandle);
var
  Ret: LongBool;
begin
  Ret := c_ResetEvent(Handle);
  if not Ret then
    raise FromWindowsErr(0);
end;

{ ---- sockets ---- }

procedure BindLocal(Socket: THandle; Family: Integer);
var
  Addr4: TSockAddrIn;
  Addr6: TSockAddrIn6;
  Ret: LongInt;
  Err: LongWord;
begin
  Ret := 0;
  Err := 0;
  if Family = SocketX.AF_INET then
  begin
    FillChar(Addr4, SizeOf(Addr4), 0);
    Addr4.Family := SocketX.AF_INET;
    Addr4.Port := 0;
    Ret := c_bind(PtrUInt(Socket), @Addr4, LongInt(SizeOf(Addr4)));
    Err := LongWord(c_WSAGetLastError);
  end
  else if Family = SocketX.AF_INET6 then
  begin
    FillChar(Addr6, SizeOf(Addr6), 0);
    Addr6.Family := SocketX.AF_INET6;
    Addr6.Port := 0;
    Ret := c_bind(PtrUInt(Socket), @Addr6, LongInt(SizeOf(Addr6)));
    Err := LongWord(c_WSAGetLastError);
  end
  else
    raise EPyValueError.Create('expected tuple of length 2 or 4');
  if Ret = SOCKET_ERROR then
    raise FromWindowsErr(Err);
end;

function FormatMessage(Code: LongWord): string;
var
  MsgBuf: PWideChar;
  N: LongWord;
  W: UnicodeString;

  { iswspace of C for the characters that can end a message }
  function IsSpace(C: WideChar): Boolean;
  begin
    case Ord(C) of
      9, 10, 11, 12, 13, 32: Result := True;
    else
      Result := False;
    end;
  end;

begin
  { C frees an unset pointer when the call fails, so start with nil }
  MsgBuf := nil;
  N := c_FormatMessageW(FORMAT_MESSAGE_ALLOCATE_BUFFER or
    FORMAT_MESSAGE_FROM_SYSTEM or FORMAT_MESSAGE_IGNORE_INSERTS,
    nil, Code, LANG_NEUTRAL_DEFAULT, @MsgBuf, 0, nil);
  if N <> 0 then
  begin
    while (N > 0) and IsSpace(MsgBuf[N - 1]) do
      Dec(N);
    SetLength(W, SizeInt(N));
    if N > 0 then
      Move(MsgBuf[0], W[1], PtrUInt(N) * PtrUInt(SizeOf(WideChar)));
    Result := string(UTF8Encode(W));
  end
  else
    Result := 'unknown error code ' + IntToStr(Int64(Code));
  c_LocalFree(MsgBuf);
end;

procedure WSAConnect(Socket: THandle; const Addr: TSockAddress);
var
  Address: TSockAddrIn6;
  Len: LongInt;
  Ret: LongInt;
begin
  Len := ParseAddress(Addr, Address);
  { WSAConnect does not support overlapped I/O, so the call completes
    at once; only connectionless sockets may use it }
  Ret := c_WSAConnect(PtrUInt(Socket), @Address, Len, nil, nil, nil,
    nil);
  if Ret <> 0 then
    raise FromWindowsErr(LongWord(c_WSAGetLastError));
end;

function ConnectPipe(const Address: UnicodeString): THandle;
var
  Ret: THandle;
begin
  Ret := c_CreateFileW(PWideChar(Address),
    GENERIC_READ or GENERIC_WRITE, 0, nil, OPEN_EXISTING,
    FILE_FLAG_OVERLAPPED, 0);
  if Ret = INVALID_HANDLE_VALUE_ then
    raise FromWindowsErr(0);
  Result := Ret;
end;

{ ---- TOverlapped ---- }

constructor TOverlapped.Create(AEvent: THandle);
var
  Ev: THandle;
  D: POverlappedData;
begin
  inherited Create;
  FData := nil;
  Ev := AEvent;
  if Ev = INVALID_HANDLE_VALUE_ then
  begin
    Ev := c_CreateEventW(nil, True, False, nil);
    if Ev = 0 then
      raise FromWindowsErr(0);
  end;
  try
    New(D);
  except
    if Ev <> 0 then
      c_CloseHandle(Ev);
    raise;
  end;
  FData := D;
  FillChar(D^.Ovl, SizeOf(D^.Ovl), 0);
  D^.Handle := 0;
  D^.Error := 0;
  D^.OpType := TYPE_NONE;
  D^.UserBuf := nil;
  D^.UserLen := 0;
  D^.ReadFromResult := False;
  D^.ReadFromHasBuffer := False;
  D^.ReadFromAddressLength := 0;
  D^.ReadFromIntoResult := False;
  D^.ReadFromIntoBuf := nil;
  D^.ReadFromIntoLen := 0;
  D^.ReadFromIntoAddressLength := 0;
  D^.Dummy := 0;
  FillChar(D^.ReadFromAddress, SizeOf(D^.ReadFromAddress), 0);
  FillChar(D^.ReadFromIntoAddress, SizeOf(D^.ReadFromIntoAddress), 0);
  if Ev <> 0 then
    D^.Ovl.hEvent := Ev;
end;

destructor TOverlapped.Destroy;
var
  D: POverlappedData;
  OlderErr, Bytes, Err: LongWord;
  Wait, Ret: LongBool;
  Leak: Boolean;
begin
  if FData = nil then
  begin
    inherited Destroy;
    Exit;
  end;
  D := POverlappedData(FData);
  OlderErr := GetLastOSError;
  Bytes := 0;
  Err := 0;
  Wait := False;
  Ret := False;
  Leak := False;
  if (not HasOverlappedIoCompleted(@D^.Ovl)) and
    (D^.OpType <> TYPE_NOT_STARTED) then
  begin
    { the operation has not ended; cancel it and wait for the end }
    if c_CancelIoEx(D^.Handle, @D^.Ovl) then
      Wait := True;
    Ret := c_GetOverlappedResult(D^.Handle, @D^.Ovl, @Bytes, Wait);
    if Ret then
      Err := ERROR_SUCCESS
    else
      Err := GetLastOSError;
    case Err of
      ERROR_SUCCESS, ERROR_NOT_FOUND, ERROR_OPERATION_ABORTED: ;
    else
      { the message of C, with the repr of the object as Python
        prints it. a destructor must not raise, so the write is
        guarded and its result is read. }
      {$PUSH}{$I-}
      WriteLn(ErrOutput, 'RuntimeError: <_overlapped.Overlapped ' +
        'object at 0x' +
        LowerCase(IntToHex(Int64(PtrUInt(Self)), 1)) +
        '> still has pending operation at deallocation, the ' +
        'process may crash');
      if IOResult <> 0 then
        { there is no console; the message is lost }
        ;
      {$POP}
      { the kernel may still write into the record and into its
        buffers: nothing of it is freed, not even the event }
      Leak := True;
    end;
  end;
  if not Leak then
  begin
    if D^.Ovl.hEvent <> 0 then
      c_CloseHandle(D^.Ovl.hEvent);
    OverlappedClear(D);
  end;
  c_SetLastError(OlderErr);
  if not Leak then
  begin
    Dispose(D);
    FData := nil;
  end;
  inherited Destroy;
end;

procedure TOverlapped.Cancel;
var
  D: POverlappedData;
  Ret: LongBool;
  Err: LongWord;
begin
  D := POverlappedData(FData);
  if (D^.OpType = TYPE_NOT_STARTED) or
    (D^.OpType = TYPE_WAIT_NAMED_PIPE_AND_CONNECT) then
    Exit;
  Ret := True;
  Err := 0;
  if not HasOverlappedIoCompleted(@D^.Ovl) then
  begin
    Ret := c_CancelIoEx(D^.Handle, @D^.Ovl);
    Err := GetLastOSError;
  end;
  { CancelIoEx gives ERROR_NOT_FOUND when the I/O completed in
    between }
  if not Ret and (Err <> ERROR_NOT_FOUND) then
    raise FromWindowsErr(Err);
end;

function TOverlapped.GetResult(Wait: Boolean): TOverlappedResult;
var
  D: POverlappedData;
  Transferred: LongWord;
  Ret: LongBool;
  Err: LongWord;
begin
  D := POverlappedData(FData);
  Result.Data := '';
  Result.Transferred := 0;
  Result.Addr := SocketX.NoAddr;
  if D^.OpType = TYPE_NONE then
    raise EPyValueError.Create('operation not yet attempted');
  if D^.OpType = TYPE_NOT_STARTED then
    raise EPyValueError.Create('operation failed to start');
  Transferred := 0;
  Ret := c_GetOverlappedResult(D^.Handle, @D^.Ovl, @Transferred, Wait);
  if Ret then
    Err := ERROR_SUCCESS
  else
    Err := GetLastOSError;
  D^.Error := Err;
  case Err of
    ERROR_SUCCESS, ERROR_MORE_DATA: ;
    ERROR_BROKEN_PIPE:
      case D^.OpType of
        TYPE_READ, TYPE_READINTO: ;
        TYPE_READ_FROM:
          begin
            if not D^.ReadFromResult and not D^.ReadFromHasBuffer then
              raise FromWindowsErr(Err);
          end;
        TYPE_READ_FROM_INTO:
          begin
            if not D^.ReadFromIntoResult then
              raise FromWindowsErr(Err);
          end;
      else
        raise FromWindowsErr(Err);
      end;
  else
    raise FromWindowsErr(Err);
  end;
  Result.Transferred := Transferred;
  case D^.OpType of
    TYPE_READ:
      begin
        SetLength(D^.AllocatedBuffer, SizeInt(Transferred));
        Result.Data := D^.AllocatedBuffer;
      end;
    TYPE_READ_FROM:
      begin
        SetLength(D^.ReadFromBuffer, SizeInt(Transferred));
        Result.Data := D^.ReadFromBuffer;
        Result.Addr := UnparseAddress(D^.ReadFromAddress);
        D^.ReadFromResult := True;
      end;
    TYPE_READ_FROM_INTO:
      begin
        Result.Addr := UnparseAddress(D^.ReadFromIntoAddress);
        D^.ReadFromIntoResult := True;
      end;
  end;
end;

function TOverlapped.GetResultFrom(out Addr: TSockAddress;
  Wait: Boolean): RawByteString;
var
  Res: TOverlappedResult;
begin
  Res := GetResult(Wait);
  Addr := Res.Addr;
  Result := Res.Data;
end;

procedure TOverlapped.ReadFile(Handle: THandle; Size: LongWord);
var
  D: POverlappedData;
  BufLen: LongWord;
begin
  D := POverlappedData(FData);
  if D^.OpType <> TYPE_NONE then
    raise EPyValueError.Create('operation already attempted');
  BufLen := Size;
  if BufLen = 0 then
    BufLen := 1;
  SetLength(D^.AllocatedBuffer, SizeInt(BufLen));
  D^.OpType := TYPE_READ;
  D^.Handle := Handle;
  DoReadFile(D, Handle, PByte(D^.AllocatedBuffer), Size);
end;

procedure TOverlapped.ReadFileInto(Handle: THandle; Buf: PByte;
  Count: PtrUInt);
var
  D: POverlappedData;
begin
  D := POverlappedData(FData);
  if D^.OpType <> TYPE_NONE then
    raise EPyValueError.Create('operation already attempted');
  if Count > ULONG_MAX_ then
    raise EPyValueError.Create('buffer too large');
  D^.UserBuf := Buf;
  D^.UserLen := Count;
  D^.OpType := TYPE_READINTO;
  D^.Handle := Handle;
  DoReadFile(D, Handle, Buf, LongWord(Count));
end;

procedure TOverlapped.WSARecv(Handle: THandle; Size: LongWord;
  Flags: LongWord);
var
  D: POverlappedData;
  BufLen: LongWord;
begin
  D := POverlappedData(FData);
  if D^.OpType <> TYPE_NONE then
    raise EPyValueError.Create('operation already attempted');
  BufLen := Size;
  if BufLen = 0 then
    BufLen := 1;
  SetLength(D^.AllocatedBuffer, SizeInt(BufLen));
  D^.OpType := TYPE_READ;
  D^.Handle := Handle;
  DoWSARecv(D, Handle, PByte(D^.AllocatedBuffer), Size, Flags);
end;

procedure TOverlapped.WSARecvInto(Handle: THandle; Buf: PByte;
  Count: PtrUInt; Flags: LongWord);
var
  D: POverlappedData;
begin
  D := POverlappedData(FData);
  if D^.OpType <> TYPE_NONE then
    raise EPyValueError.Create('operation already attempted');
  if Count > ULONG_MAX_ then
    raise EPyValueError.Create('buffer too large');
  D^.UserBuf := Buf;
  D^.UserLen := Count;
  D^.OpType := TYPE_READINTO;
  D^.Handle := Handle;
  DoWSARecv(D, Handle, Buf, LongWord(Count), Flags);
end;

procedure TOverlapped.WSARecvFrom(Handle: THandle; Size: LongWord;
  Flags: LongWord);
var
  D: POverlappedData;
  BufLen: LongWord;
  NRead: LongWord;
  WsaBuf: TWSABuf;
  Flg: LongWord;
  Ret: LongInt;
  Err: LongWord;
begin
  D := POverlappedData(FData);
  if D^.OpType <> TYPE_NONE then
    raise EPyValueError.Create('operation already attempted');
  BufLen := Size;
  if BufLen = 0 then
    BufLen := 1;
  SetLength(D^.ReadFromBuffer, SizeInt(BufLen));
  WsaBuf.buf := PByte(D^.ReadFromBuffer);
  WsaBuf.len := Size;
  D^.OpType := TYPE_READ_FROM;
  D^.Handle := Handle;
  D^.ReadFromHasBuffer := True;
  FillChar(D^.ReadFromAddress, SizeOf(D^.ReadFromAddress), 0);
  D^.ReadFromAddressLength := LongInt(SizeOf(D^.ReadFromAddress));
  NRead := 0;
  Flg := Flags;
  Ret := c_WSARecvFrom(PtrUInt(Handle), @WsaBuf, 1, @NRead, @Flg,
    @D^.ReadFromAddress, @D^.ReadFromAddressLength, @D^.Ovl, nil);
  if Ret < 0 then
    Err := LongWord(c_WSAGetLastError)
  else
    Err := ERROR_SUCCESS;
  D^.Error := Err;
  case Err of
    ERROR_BROKEN_PIPE:
      begin
        MarkAsCompleted(@D^.Ovl);
        raise FromWindowsErr(Err);
      end;
    ERROR_SUCCESS, ERROR_MORE_DATA, ERROR_IO_PENDING: ;
  else
    { only the type is reset, the buffer is not cleared, as in C }
    D^.OpType := TYPE_NOT_STARTED;
    raise FromWindowsErr(Err);
  end;
end;

procedure TOverlapped.WSARecvFromInto(Handle: THandle; Buf: PByte;
  Count: PtrUInt; Size: LongWord; Flags: LongWord);
var
  D: POverlappedData;
  NRead: LongWord;
  WsaBuf: TWSABuf;
  Flg: LongWord;
  Ret: LongInt;
  Err: LongWord;
begin
  D := POverlappedData(FData);
  if D^.OpType <> TYPE_NONE then
    raise EPyValueError.Create('operation already attempted');
  if Count > ULONG_MAX_ then
    raise EPyValueError.Create('buffer too large');
  WsaBuf.buf := Buf;
  WsaBuf.len := Size;
  D^.OpType := TYPE_READ_FROM_INTO;
  D^.Handle := Handle;
  D^.ReadFromIntoBuf := Buf;
  D^.ReadFromIntoLen := Count;
  FillChar(D^.ReadFromIntoAddress, SizeOf(D^.ReadFromIntoAddress), 0);
  D^.ReadFromIntoAddressLength :=
    LongInt(SizeOf(D^.ReadFromIntoAddress));
  NRead := 0;
  Flg := Flags;
  Ret := c_WSARecvFrom(PtrUInt(Handle), @WsaBuf, 1, @NRead, @Flg,
    @D^.ReadFromIntoAddress, @D^.ReadFromIntoAddressLength, @D^.Ovl,
    nil);
  if Ret < 0 then
    Err := LongWord(c_WSAGetLastError)
  else
    Err := ERROR_SUCCESS;
  D^.Error := Err;
  case Err of
    ERROR_BROKEN_PIPE:
      begin
        MarkAsCompleted(@D^.Ovl);
        raise FromWindowsErr(Err);
      end;
    ERROR_SUCCESS, ERROR_MORE_DATA, ERROR_IO_PENDING: ;
  else
    D^.OpType := TYPE_NOT_STARTED;
    raise FromWindowsErr(Err);
  end;
end;

procedure TOverlapped.WriteFile(Handle: THandle;
  const Data: RawByteString);
var
  D: POverlappedData;
  Written: LongWord;
  Ret: LongBool;
  Err: LongWord;
begin
  D := POverlappedData(FData);
  if D^.OpType <> TYPE_NONE then
    raise EPyValueError.Create('operation already attempted');
  if Length(Data) > $FFFFFFFF then
    raise EPyValueError.Create('buffer too large');
  D^.WriteData := Data;
  if Length(Data) = 0 then
    { an empty string has no data pointer here }
    D^.UserBuf := @D^.Dummy
  else
    D^.UserBuf := PByte(D^.WriteData);
  D^.UserLen := PtrUInt(Length(Data));
  D^.OpType := TYPE_WRITE;
  D^.Handle := Handle;
  Written := 0;
  Ret := c_WriteFile(Handle, D^.UserBuf, LongWord(D^.UserLen),
    @Written, @D^.Ovl);
  if Ret then
    Err := ERROR_SUCCESS
  else
    Err := GetLastOSError;
  D^.Error := Err;
  case Err of
    ERROR_SUCCESS, ERROR_IO_PENDING: ;
  else
    OverlappedClear(D);
    raise FromWindowsErr(Err);
  end;
end;

procedure TOverlapped.WSASend(Handle: THandle;
  const Data: RawByteString; Flags: LongWord);
var
  D: POverlappedData;
  Written: LongWord;
  WsaBuf: TWSABuf;
  Ret: LongInt;
  Err: LongWord;
begin
  D := POverlappedData(FData);
  if D^.OpType <> TYPE_NONE then
    raise EPyValueError.Create('operation already attempted');
  if Length(Data) > $FFFFFFFF then
    raise EPyValueError.Create('buffer too large');
  D^.WriteData := Data;
  if Length(Data) = 0 then
    D^.UserBuf := @D^.Dummy
  else
    D^.UserBuf := PByte(D^.WriteData);
  D^.UserLen := PtrUInt(Length(Data));
  D^.OpType := TYPE_WRITE;
  D^.Handle := Handle;
  WsaBuf.len := LongWord(D^.UserLen);
  WsaBuf.buf := D^.UserBuf;
  Written := 0;
  Ret := c_WSASend(PtrUInt(Handle), @WsaBuf, 1, @Written, Flags,
    @D^.Ovl, nil);
  if Ret < 0 then
    Err := LongWord(c_WSAGetLastError)
  else
    Err := ERROR_SUCCESS;
  D^.Error := Err;
  case Err of
    ERROR_SUCCESS, ERROR_IO_PENDING: ;
  else
    OverlappedClear(D);
    raise FromWindowsErr(Err);
  end;
end;

procedure TOverlapped.WSASendTo(Handle: THandle;
  const Data: RawByteString; Flags: LongWord; const Addr: TSockAddress);
var
  D: POverlappedData;
  SockAddr: TSockAddrIn6;
  AddressLength: LongInt;
  Written: LongWord;
  WsaBuf: TWSABuf;
  Ret: LongInt;
  Err: LongWord;
begin
  D := POverlappedData(FData);
  { the address is parsed first, as in C }
  AddressLength := ParseAddress(Addr, SockAddr);
  if D^.OpType <> TYPE_NONE then
    raise EPyValueError.Create('operation already attempted');
  if Length(Data) > $FFFFFFFF then
    raise EPyValueError.Create('buffer too large');
  D^.WriteData := Data;
  if Length(Data) = 0 then
    D^.UserBuf := @D^.Dummy
  else
    D^.UserBuf := PByte(D^.WriteData);
  D^.UserLen := PtrUInt(Length(Data));
  D^.OpType := TYPE_WRITE_TO;
  D^.Handle := Handle;
  WsaBuf.len := LongWord(D^.UserLen);
  WsaBuf.buf := D^.UserBuf;
  Written := 0;
  Ret := c_WSASendTo(PtrUInt(Handle), @WsaBuf, 1, @Written, Flags,
    @SockAddr, AddressLength, @D^.Ovl, nil);
  if Ret = SOCKET_ERROR then
    Err := LongWord(c_WSAGetLastError)
  else
    Err := ERROR_SUCCESS;
  D^.Error := Err;
  case Err of
    ERROR_SUCCESS, ERROR_IO_PENDING: ;
  else
    { only the type is reset, the buffer is not cleared, as in C }
    D^.OpType := TYPE_NOT_STARTED;
    raise FromWindowsErr(Err);
  end;
end;

procedure TOverlapped.AcceptEx(ListenHandle, AcceptHandle: THandle);
var
  D: POverlappedData;
  Size: LongWord;
  BytesReceived: LongWord;
  Ret: LongBool;
  Err: LongWord;
begin
  D := POverlappedData(FData);
  if D^.OpType <> TYPE_NONE then
    raise EPyValueError.Create('operation already attempted');
  EnsureFunctions;
  { room for two addresses of the largest kind, plus 16 bytes each }
  Size := LongWord(SizeOf(TSockAddrIn6)) + 16;
  SetLength(D^.AllocatedBuffer, SizeInt(Size * 2));
  D^.OpType := TYPE_ACCEPT;
  D^.Handle := ListenHandle;
  BytesReceived := 0;
  Ret := PAcceptEx(PtrUInt(ListenHandle), PtrUInt(AcceptHandle),
    PByte(D^.AllocatedBuffer), 0, Size, Size, @BytesReceived,
    @D^.Ovl);
  if Ret then
    Err := ERROR_SUCCESS
  else
    Err := LongWord(c_WSAGetLastError);
  D^.Error := Err;
  case Err of
    ERROR_SUCCESS, ERROR_IO_PENDING: ;
  else
    OverlappedClear(D);
    raise FromWindowsErr(Err);
  end;
end;

procedure TOverlapped.ConnectEx(Handle: THandle;
  const Addr: TSockAddress);
var
  D: POverlappedData;
  SockAddr: TSockAddrIn6;
  Len: LongInt;
  Ret: LongBool;
  Err: LongWord;
begin
  D := POverlappedData(FData);
  if D^.OpType <> TYPE_NONE then
    raise EPyValueError.Create('operation already attempted');
  EnsureFunctions;
  Len := ParseAddress(Addr, SockAddr);
  D^.OpType := TYPE_CONNECT;
  D^.Handle := Handle;
  Ret := PConnectEx(PtrUInt(Handle), @SockAddr, Len, nil, 0, nil,
    @D^.Ovl);
  if Ret then
    Err := ERROR_SUCCESS
  else
    Err := LongWord(c_WSAGetLastError);
  D^.Error := Err;
  case Err of
    ERROR_SUCCESS, ERROR_IO_PENDING: ;
  else
    OverlappedClear(D);
    raise FromWindowsErr(Err);
  end;
end;

procedure TOverlapped.DisconnectEx(Handle: THandle; Flags: LongWord);
var
  D: POverlappedData;
  Ret: LongBool;
  Err: LongWord;
begin
  D := POverlappedData(FData);
  if D^.OpType <> TYPE_NONE then
    raise EPyValueError.Create('operation already attempted');
  EnsureFunctions;
  D^.OpType := TYPE_DISCONNECT;
  D^.Handle := Handle;
  Ret := PDisconnectEx(PtrUInt(Handle), @D^.Ovl, Flags, 0);
  if Ret then
    Err := ERROR_SUCCESS
  else
    Err := LongWord(c_WSAGetLastError);
  D^.Error := Err;
  case Err of
    ERROR_SUCCESS, ERROR_IO_PENDING: ;
  else
    OverlappedClear(D);
    raise FromWindowsErr(Err);
  end;
end;

procedure TOverlapped.TransmitFile(Socket, FileHandle: THandle;
  Offset, OffsetHigh, CountToWrite, CountPerSend, Flags: LongWord);
var
  D: POverlappedData;
  Ret: LongBool;
  Err: LongWord;
begin
  D := POverlappedData(FData);
  if D^.OpType <> TYPE_NONE then
    raise EPyValueError.Create('operation already attempted');
  EnsureFunctions;
  D^.OpType := TYPE_TRANSMIT_FILE;
  D^.Handle := Socket;
  D^.Ovl.Offset := Offset;
  D^.Ovl.OffsetHigh := OffsetHigh;
  Ret := PTransmitFile(PtrUInt(Socket), FileHandle, CountToWrite,
    CountPerSend, @D^.Ovl, nil, Flags);
  if Ret then
    Err := ERROR_SUCCESS
  else
    Err := LongWord(c_WSAGetLastError);
  D^.Error := Err;
  case Err of
    ERROR_SUCCESS, ERROR_IO_PENDING: ;
  else
    OverlappedClear(D);
    raise FromWindowsErr(Err);
  end;
end;

function TOverlapped.ConnectNamedPipe(Pipe: THandle): Boolean;
var
  D: POverlappedData;
  Ret: LongBool;
  Err: LongWord;
begin
  D := POverlappedData(FData);
  if D^.OpType <> TYPE_NONE then
    raise EPyValueError.Create('operation already attempted');
  D^.OpType := TYPE_CONNECT_NAMED_PIPE;
  D^.Handle := Pipe;
  Ret := c_ConnectNamedPipe(Pipe, @D^.Ovl);
  if Ret then
    Err := ERROR_SUCCESS
  else
    Err := GetLastOSError;
  D^.Error := Err;
  case Err of
    ERROR_PIPE_CONNECTED:
      begin
        MarkAsCompleted(@D^.Ovl);
        Result := True;
      end;
    ERROR_SUCCESS, ERROR_IO_PENDING:
      Result := False;
  else
    OverlappedClear(D);
    raise FromWindowsErr(Err);
  end;
end;

function TOverlapped.GetAddress: PtrUInt;
var
  D: POverlappedData;
begin
  D := POverlappedData(FData);
  Result := PtrUInt(@D^.Ovl);
end;

function TOverlapped.GetPending: Boolean;
var
  D: POverlappedData;
begin
  D := POverlappedData(FData);
  Result := not HasOverlappedIoCompleted(@D^.Ovl) and
    (D^.OpType <> TYPE_NOT_STARTED);
end;

function TOverlapped.GetError: LongWord;
var
  D: POverlappedData;
begin
  D := POverlappedData(FData);
  Result := D^.Error;
end;

function TOverlapped.GetEvent: THandle;
var
  D: POverlappedData;
begin
  D := POverlappedData(FData);
  Result := D^.Ovl.hEvent;
end;
{$ENDIF}

end.
