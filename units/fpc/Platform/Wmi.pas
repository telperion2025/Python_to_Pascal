unit Wmi;

{ Wmi - Pascal port of Python's _wmi module: ExecQuery asks the system
  information service of Windows (Windows Management Instrumentation).

  Translated from CPython 3.12.13 PC/_wmimodule.cpp (PSF-2.0; see NOTICE.md
  and LICENSE-PSF.txt): exec_query with its thread of queries, its pipe and
  its two times to wait.

  Adaptations:
  - Text is UTF-8. The answer is one text, 'name=value' pairs with #0
    between them, as in Python.
  - What both threads use lives on the heap until both have let it go;
    CPython keeps it on the stack of the caller.
  - The interfaces of wbemcli.h are declared here, with the methods up to
    the last one that is needed.
  - Audit events are not raised.
  - On other systems the unit is empty: there is no _wmi in Python. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

{$IFDEF WINDOWS}
{ Runs a query of WMI on this computer. An EPyOSError tells what went wrong,
  and EPyValueError that it is no SELECT. }
function ExecQuery(const Query: string): string;
{$ENDIF}

implementation

{$IFDEF WINDOWS}
uses
  Windows, SysUtils, PyErrors;

const
  { the number of characters in an answer }
  cBufferSize = 8192;

  CLSID_WbemLocator: TGUID = '{4590F811-1D3A-11D0-891F-00AA004B2E24}';

  WBEM_FLAG_FORWARD_ONLY = $20;
  WBEM_FLAG_RETURN_IMMEDIATELY = $10;
  WBEM_INFINITE = -1;
  WBEM_S_FALSE = 1;
  WBEM_S_NO_MORE_DATA = $40005;
  WBEM_FLAVOR_MASK_ORIGIN = $60;
  WBEM_FLAVOR_ORIGIN_SYSTEM = $40;
  RPC_E_TOO_LATE_ = HRESULT($80010119);
  RPC_C_AUTHN_LEVEL_DEFAULT = 0;
  RPC_C_AUTHN_LEVEL_CALL = 3;
  RPC_C_IMP_LEVEL_IMPERSONATE = 3;
  RPC_C_AUTHN_WINNT = 10;
  RPC_C_AUTHZ_NONE = 0;
  COINIT_APARTMENTTHREADED = 2;
  CLSCTX_INPROC_SERVER = 1;
  ERROR_BROKEN_PIPE_ = 109;
  ERROR_MORE_DATA_ = 234;

type
  { room for a VARIANT, which has 16 or 24 bytes }
  TVariantBytes = array[0..2] of QWord;

  IWbemClassObject = interface(IUnknown)
    ['{DC12A681-737F-11CF-884D-00AA004B2E24}']
    function GetQualifierSet(out QualSet: Pointer): HRESULT; stdcall;
    function Get(Name: PWideChar; Flags: LongInt; Value: Pointer;
      CimType, Flavor: PLongInt): HRESULT; stdcall;
    function Put(Name: PWideChar; Flags: LongInt; Value: Pointer;
      CimType: LongInt): HRESULT; stdcall;
    function Delete(Name: PWideChar): HRESULT; stdcall;
    function GetNames(QualifierName: PWideChar; Flags: LongInt;
      QualifierValue: Pointer; out Names: Pointer): HRESULT; stdcall;
    function BeginEnumeration(EnumFlags: LongInt): HRESULT; stdcall;
    function Next(Flags: LongInt; out Name: PWideChar; Value: Pointer;
      CimType: PLongInt; out Flavor: LongInt): HRESULT; stdcall;
    function EndEnumeration: HRESULT; stdcall;
  end;

  IEnumWbemClassObject = interface(IUnknown)
    ['{027947E1-D731-11CE-A357-000000000001}']
    function Reset: HRESULT; stdcall;
    function Next(Timeout: LongInt; Count: ULONG;
      out Objects: IWbemClassObject; out Returned: ULONG): HRESULT; stdcall;
  end;

  IWbemServices = interface(IUnknown)
    ['{9556DC99-828C-11CF-A37E-00AA003240C7}']
    { these stand for the methods that are not used, only for their places }
    function OpenNamespace: HRESULT; stdcall;
    function CancelAsyncCall: HRESULT; stdcall;
    function QueryObjectSink: HRESULT; stdcall;
    function GetObject: HRESULT; stdcall;
    function GetObjectAsync: HRESULT; stdcall;
    function PutClass: HRESULT; stdcall;
    function PutClassAsync: HRESULT; stdcall;
    function DeleteClass: HRESULT; stdcall;
    function DeleteClassAsync: HRESULT; stdcall;
    function CreateClassEnum: HRESULT; stdcall;
    function CreateClassEnumAsync: HRESULT; stdcall;
    function PutInstance: HRESULT; stdcall;
    function PutInstanceAsync: HRESULT; stdcall;
    function DeleteInstance: HRESULT; stdcall;
    function DeleteInstanceAsync: HRESULT; stdcall;
    function CreateInstanceEnum: HRESULT; stdcall;
    function CreateInstanceEnumAsync: HRESULT; stdcall;
    function ExecQuery(QueryLanguage, Query: PWideChar; Flags: LongInt;
      Context: Pointer; out Enum: IEnumWbemClassObject): HRESULT; stdcall;
  end;

  IWbemLocator = interface(IUnknown)
    ['{DC12A687-737F-11CF-884D-00AA004B2E24}']
    function ConnectServer(NetworkResource, User, Password,
      Locale: PWideChar; SecurityFlags: LongInt; Authority: PWideChar;
      Context: Pointer; out Services: IWbemServices): HRESULT; stdcall;
  end;

  PQueryData = ^TQueryData;
  { struct _query_data }
  TQueryData = record
    { WideString is a BSTR here }
    Query: WideString;
    WritePipe, ReadPipe, InitEvent, ConnectEvent: THandle;
    { how many threads use it }
    Users: LongInt;
  end;

  TVariantToString = function(Value: Pointer; Buffer: PWideChar;
    Count: UINT): HRESULT; stdcall;

function CoInitializeEx(Reserved: Pointer; Flags: DWORD): HRESULT; stdcall;
  external 'ole32.dll' name 'CoInitializeEx';
procedure CoUninitialize; stdcall;
  external 'ole32.dll' name 'CoUninitialize';
function CoInitializeSecurity(SecDesc: Pointer; AuthSvcCount: LongInt;
  AuthSvc, Reserved1: Pointer; AuthnLevel, ImpLevel: DWORD;
  AuthList: Pointer; Capabilities: DWORD; Reserved3: Pointer): HRESULT;
  stdcall; external 'ole32.dll' name 'CoInitializeSecurity';
function CoCreateInstance(constref ClassId: TGUID; Outer: Pointer;
  Context: DWORD; constref InterfaceId: TGUID; out Obj): HRESULT; stdcall;
  external 'ole32.dll' name 'CoCreateInstance';
function CoSetProxyBlanket(Proxy: IUnknown; AuthnSvc, AuthzSvc: DWORD;
  ServerName: PWideChar; AuthnLevel, ImpLevel: DWORD; AuthInfo: Pointer;
  Capabilities: DWORD): HRESULT; stdcall;
  external 'ole32.dll' name 'CoSetProxyBlanket';
function VariantClear(Value: Pointer): HRESULT; stdcall;
  external 'oleaut32.dll' name 'VariantClear';
procedure SysFreeString(S: PWideChar); stdcall;
  external 'oleaut32.dll' name 'SysFreeString';

{ HRESULT_FROM_WIN32 of GetLastError }
function LastResult: HRESULT;
begin
  Result := HRESULT(DWORD($80070000) or (GetLastError and $FFFF));
end;

procedure Release(Data: PQueryData);
begin
  if InterlockedDecrement(Data^.Users) > 0 then
    Exit;
  CloseHandle(Data^.InitEvent);
  CloseHandle(Data^.ConnectEvent);
  Dispose(Data);
end;

function Put(Pipe: THandle; P: PWideChar; Count: SizeInt): Boolean;
var
  Written: DWORD;
begin
  Written := 0;
  if Count = 0 then
    Exit(True);
  Result := WriteFile(Pipe, P^, Count * SizeOf(WideChar), Written, nil);
end;

{ the pairs of one object }
function WriteObject(Value: IWbemClassObject; Pipe: THandle;
  ToText: TVariantToString): HRESULT;
const
  Zero: WideChar = #0;
  Equals: WideChar = '=';
var
  Name: PWideChar;
  V: TVariantBytes;
  Flavor: LongInt;
  Text: array of WideChar;
begin
  Text := nil;
  SetLength(Text, cBufferSize);
  Result := Value.BeginEnumeration(0);
  if Result < 0 then
    Exit;
  while Result >= 0 do
  begin
    Name := nil;
    V := Default(TVariantBytes);
    Flavor := 0;
    Result := Value.Next(0, Name, @V, nil, Flavor);
    if Result = WBEM_S_NO_MORE_DATA then
    begin
      Result := 0;
      Break;
    end;
    if (Result >= 0) and
      (Flavor and WBEM_FLAVOR_MASK_ORIGIN <> WBEM_FLAVOR_ORIGIN_SYSTEM) then
    begin
      Result := ToText(@V, @Text[0], Length(Text));
      if Result >= 0 then
        if not (Put(Pipe, Name, StrLen(Name)) and Put(Pipe, @Equals, 1) and
          Put(Pipe, @Text[0], StrLen(PWideChar(@Text[0]))) and
          Put(Pipe, @Zero, 1)) then
          Result := LastResult;
      VariantClear(@V);
      SysFreeString(Name);
    end;
  end;
  Value.EndEnumeration;
end;

{ the part of _query_thread between CoInitializeEx and CoUninitialize; it
  lets the interfaces go before the latter }
function RunQuery(Data: PQueryData): HRESULT;
const
  Zero: WideChar = #0;
var
  Locator: IWbemLocator;
  Services: IWbemServices;
  Enum: IEnumWbemClassObject;
  Value: IWbemClassObject;
  Space, Language: WideString;
  ToText: TVariantToString;
  Got: ULONG;
  First: Boolean;
begin
  { not in the units of FPC }
  Pointer(ToText) := GetProcAddress(LoadLibrary('propsys.dll'),
    'VariantToString');
  if Pointer(ToText) = nil then
    Exit(LastResult);
  Result := CoInitializeSecurity(nil, -1, nil, nil,
    RPC_C_AUTHN_LEVEL_DEFAULT, RPC_C_IMP_LEVEL_IMPERSONATE, nil, 0, nil);
  { this fails if another part of the program has already called it. With
    luck its settings are good enough, so go on }
  if Result = RPC_E_TOO_LATE_ then
    Result := 0;
  if Result >= 0 then
    Result := CoCreateInstance(CLSID_WbemLocator, nil, CLSCTX_INPROC_SERVER,
      IWbemLocator, Locator);
  if (Result >= 0) and not SetEvent(Data^.InitEvent) then
    Result := LastResult;
  if Result >= 0 then
  begin
    Space := 'ROOT\CIMV2';
    Result := Locator.ConnectServer(PWideChar(Space), nil, nil, nil, 0, nil,
      nil, Services);
  end;
  if (Result >= 0) and not SetEvent(Data^.ConnectEvent) then
    Result := LastResult;
  if Result >= 0 then
    Result := CoSetProxyBlanket(Services, RPC_C_AUTHN_WINNT,
      RPC_C_AUTHZ_NONE, nil, RPC_C_AUTHN_LEVEL_CALL,
      RPC_C_IMP_LEVEL_IMPERSONATE, nil, 0);
  if Result >= 0 then
  begin
    Language := 'WQL';
    Result := Services.ExecQuery(PWideChar(Language),
      PWideChar(Data^.Query),
      WBEM_FLAG_FORWARD_ONLY or WBEM_FLAG_RETURN_IMMEDIATELY, nil, Enum);
  end;
  { now write the results to the pipe }
  First := True;
  while Result >= 0 do
  begin
    Got := 0;
    Value := nil;
    Result := Enum.Next(WBEM_INFINITE, 1, Value, Got);
    if Result = WBEM_S_FALSE then
      Exit(0);
    if (Result < 0) or (Got <> 1) or (Value = nil) then
      Continue;
    if not First and not Put(Data^.WritePipe, @Zero, 1) then
      Exit(LastResult);
    First := False;
    Result := WriteObject(Value, Data^.WritePipe, ToText);
  end;
end;

{ _query_thread }
function QueryThread(Param: Pointer): PtrInt;
var
  Data: PQueryData;
  Code: HRESULT;
begin
  Data := PQueryData(Param);
  Code := CoInitializeEx(nil, COINIT_APARTMENTTHREADED);
  if Code >= 0 then
  begin
    try
      Code := RunQuery(Data);
    except
      { nothing may leave the thread }
      Code := HRESULT($8000FFFF);
    end;
    CoUninitialize;
  end;
  { this ends the reading }
  CloseHandle(Data^.WritePipe);
  Release(Data);
  Result := PtrInt(DWORD(Code));
end;

{ wait_event; 0 when it came in time }
function WaitEvent(Event: THandle; Timeout: DWORD): DWORD;
begin
  Result := WaitForSingleObject(Event, Timeout);
  if (Result <> WAIT_OBJECT_0) and (Result <> WAIT_TIMEOUT) then
    Result := GetLastError;
end;

function ExecQuery(const Query: string): string;
var
  Data: PQueryData;
  Thread: THandle;
  Id: TThreadID;
  Buffer: array of WideChar;
  Offset, Count, Err, ThreadErr: DWORD;
  ReadPipe: THandle;
  Text: UnicodeString;
begin
  if CompareText(Copy(Query, 1, 7), 'select ') <> 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('only SELECT queries are supported');
  Buffer := nil;
  SetLength(Buffer, cBufferSize);
  New(Data);
  Data^ := Default(TQueryData);
  Data^.Query := UTF8Decode(Query);
  Data^.Users := 2;
  Data^.InitEvent := CreateEventW(nil, True, False, nil);
  Data^.ConnectEvent := CreateEventW(nil, True, False, nil);
  Err := 0;
  Thread := 0;
  ReadPipe := 0;
  Id := 0;
  if (Data^.InitEvent = 0) or (Data^.ConnectEvent = 0) or
    not CreatePipe(Data^.ReadPipe, Data^.WritePipe, nil, 0) then
  begin
    Err := GetLastError;
    Release(Data);
  end
  else
  begin
    ReadPipe := Data^.ReadPipe;
    Thread := THandle(BeginThread(@QueryThread, Data, Id));
    if Thread = 0 then
    begin
      Err := GetLastError;
      { the thread closes it, but there is none }
      CloseHandle(Data^.WritePipe);
      Release(Data);
    end;
  end;
  { A user who may not ask WMI waits for 5 seconds in ConnectServer, and
    there is no way to give another time. So two events tell how far the
    thread is; the first one needs longer }
  if Err = 0 then
    Err := WaitEvent(Data^.InitEvent, 1000);
  if Err = 0 then
    Err := WaitEvent(Data^.ConnectEvent, 100);
  Offset := 0;
  while Err = 0 do
  begin
    Count := 0;
    if ReadFile(ReadPipe, PByte(@Buffer[0])[Offset],
      cBufferSize * SizeOf(WideChar) - Offset, Count, nil) then
    begin
      Offset := Offset + Count;
      if Offset >= cBufferSize * SizeOf(WideChar) then
        Err := ERROR_MORE_DATA_;
    end
    else
      Err := GetLastError;
  end;
  if ReadPipe <> 0 then
    CloseHandle(ReadPipe);
  if Thread <> 0 then
  begin
    { give the thread some time to clean up }
    ThreadErr := WaitForSingleObject(Thread, 100);
    if ThreadErr = WAIT_OBJECT_0 then
    begin
      if not GetExitCodeThread(Thread, ThreadErr) then
        ThreadErr := GetLastError;
    end
    else if ThreadErr <> WAIT_TIMEOUT then
      ThreadErr := GetLastError;
    { an error of this side says more than one of the thread }
    if (Err = 0) or (Err = ERROR_BROKEN_PIPE_) then
      Err := ThreadErr;
    CloseHandle(Thread);
  end;
  Release(Data);
  if Err = ERROR_MORE_DATA_ then
    { DOWNPORT: raise -> error code }
    raise EPyOSError.CreateFmt('Query returns more than %d characters',
      [cBufferSize]);
  if Err <> 0 then
    { DOWNPORT: raise -> error code }
    raise PyErrors.PyWindowsError(Integer(Err));
  Result := '';
  if Offset = 0 then
    Exit;
  { without the last zero }
  Text := '';
  SetString(Text, PWideChar(@Buffer[0]), Offset div SizeOf(WideChar) - 1);
  Result := UTF8Encode(Text);
  { the strings of these units have the label of the system }
  SetCodePage(RawByteString(Result), DefaultSystemCodePage, False);
end;
{$ENDIF}

end.
