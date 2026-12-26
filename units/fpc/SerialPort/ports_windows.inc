{ The ports of Windows: list_ports_windows.py, over SetupAPI, the part of
  Windows that the device manager uses too. Included by SerialPort.pas. }

type
  TDevInfoData = record
    Size: DWORD;
    ClassGuid: TGUID;
    DevInst: DWORD;
    Reserved: PtrUInt;
  end;

function SetupDiClassGuidsFromNameW(Name: PWideChar; Guids: PGUID;
  Count: DWORD; out Needed: DWORD): BOOL; stdcall;
  external 'setupapi.dll' name 'SetupDiClassGuidsFromNameW';
function SetupDiGetClassDevsW(Guid: PGUID; Enumerator: PWideChar;
  Parent: HWND; Flags: DWORD): THandle; stdcall;
  external 'setupapi.dll' name 'SetupDiGetClassDevsW';
function SetupDiEnumDeviceInfo(List: THandle; Index: DWORD;
  var Data: TDevInfoData): BOOL; stdcall;
  external 'setupapi.dll' name 'SetupDiEnumDeviceInfo';
function SetupDiDestroyDeviceInfoList(List: THandle): BOOL; stdcall;
  external 'setupapi.dll' name 'SetupDiDestroyDeviceInfoList';
function SetupDiGetDeviceInstanceIdW(List: THandle;
  const Data: TDevInfoData; Id: PWideChar; Size: DWORD; Needed: PDWORD):
  BOOL; stdcall; external 'setupapi.dll' name 'SetupDiGetDeviceInstanceIdW';
function SetupDiGetDeviceRegistryPropertyW(List: THandle;
  const Data: TDevInfoData; Prop: DWORD; Kind: PDWORD; Buffer: Pointer;
  Size: DWORD; Needed: PDWORD): BOOL; stdcall;
  external 'setupapi.dll' name 'SetupDiGetDeviceRegistryPropertyW';
function SetupDiOpenDevRegKey(List: THandle; const Data: TDevInfoData;
  Scope, Profile, Kind: DWORD; Access: REGSAM): HKEY; stdcall;
  external 'setupapi.dll' name 'SetupDiOpenDevRegKey';
function CM_Get_Parent(out Parent: DWORD; Child, Flags: DWORD): DWORD;
  stdcall; external 'cfgmgr32.dll' name 'CM_Get_Parent';
function CM_Get_Device_IDW(DevInst: DWORD; Id: PWideChar;
  Count, Flags: DWORD): DWORD; stdcall;
  external 'cfgmgr32.dll' name 'CM_Get_Device_IDW';

const
  DEV_PRESENT = 2;
  DEV_KEY_GLOBAL = 1;
  DEV_KEY_HARDWARE = 1;
  PROP_MANUFACTURER = 11;
  PROP_FRIENDLY_NAME = 12;
  PROP_LOCATION_PATHS = 35;
  { how many devices above a port are asked for a serial number }
  MAX_DEPTH = 5;
  TEXT_SIZE = 1024;

type
  TWideText = array[0..TEXT_SIZE - 1] of WideChar;

{ a property of a device as text; '' if it has none }
function DeviceProperty(List: THandle; const Data: TDevInfoData;
  Prop: DWORD): string;
var
  Text: TWideText;
begin
  FillChar(Text, SizeOf(Text), 0);
  Result := '';
  if SetupDiGetDeviceRegistryPropertyW(List, Data, Prop, nil, @Text,
      SizeOf(Text) - SizeOf(WideChar), nil) then
    Result := UTF8Encode(WideString(PWideChar(@Text[0])));
end;

{ the hexadecimal number behind a mark, as in VID_2341; False if the mark is
  not there }
function NumberAfter(const Id, Mark: string; out Value: Word): Boolean;
var
  P, Number: Integer;
begin
  Value := 0;
  P := Pos(Mark, UpperCase(Id));
  if P = 0 then
    Exit(False);
  Number := StrToIntDef('$' + Copy(Id, P + Length(Mark), 4), -1);
  Result := Number >= 0;
  if Result then
    Value := Number;
end;

{ ^\w+$ : a serial number has only letters and digits; what Windows makes up
  for a device without one has & in it }
function IsSerialNumber(const Text: string): Boolean;
var
  C: Char;
begin
  Result := Text <> '';
  for C in Text do
    if not (C in ['0'..'9', 'A'..'Z', 'a'..'z', '_', #128..#255]) then
      Exit(False);
end;

{ what follows the last \ of a name like USB\VID_2341&PID_0043\7583 }
function LastPart(const Id: string): string;
var
  P: Integer;
begin
  P := LastDelimiter('\', Id);
  Result := '';
  if P > 0 then
    Result := Copy(Id, P + 1, MaxInt);
end;

{ get_parent_serial_number: a board with several interfaces has its number
  on the device above them }
function ParentSerial(Child: DWORD; Vid, Pid: Word): string;
var
  Parent: DWORD;
  Text: TWideText;
  Id, Serial: string;
  ParentVid, ParentPid: Word;
  Depth: Integer;
begin
  Result := '';
  for Depth := 0 to MAX_DEPTH do
  begin
    { nobody above }
    if CM_Get_Parent(Parent, Child, 0) <> 0 then
      Exit;
    FillChar(Text, SizeOf(Text), 0);
    if CM_Get_Device_IDW(Parent, @Text[0], TEXT_SIZE - 1, 0) <> 0 then
      Exit;
    Id := UTF8Encode(WideString(PWideChar(@Text[0])));
    if not NumberAfter(Id, 'VID_', ParentVid) then
      Exit;
    if NumberAfter(Id, 'PID_', ParentPid) then
    begin
      { a hub, for instance: no longer the same device }
      if (ParentVid <> Vid) or (ParentPid <> Pid) then
        Exit;
      Serial := LastPart(Id);
      if IsSerialNumber(Serial) then
        Exit(Serial);
      { better than nothing, if no better one comes }
      if Serial <> '' then
        Result := Serial;
    end;
    Child := Parent;
  end;
end;

{ turns USBROOT(0)#USB(1)#USB(4) into 1-1.4 }
function LocationText(const Paths: string; MultiInterface: Integer): string;
var
  Rest, Part: string;
  P, Count: Integer;
begin
  Result := '';
  Rest := Paths;
  Count := 0;
  while Rest <> '' do
  begin
    P := Pos('#', Rest);
    if P = 0 then
      P := Length(Rest) + 1;
    Part := Copy(Rest, 1, P - 1);
    Delete(Rest, 1, P);
    if Copy(Part, 1, 8) = 'USBROOT(' then
      Result := Result + IntToStr(StrToIntDef(
        Copy(Part, 9, Length(Part) - 9), 0) + 1)
    else if Copy(Part, 1, 4) = 'USB(' then
    begin
      if Count > 1 then
        Result := Result + '.'
      else
        Result := Result + '-';
      Result := Result + Copy(Part, 5, Length(Part) - 5);
    end
    else
      Continue;
    Inc(Count);
  end;
  if (MultiInterface >= 0) and (Result <> '') then
    Result := Result + ':x.' + IntToStr(MultiInterface);
end;

{ the name of the port, such as COM3, from the registry }
function PortName(List: THandle; const Data: TDevInfoData): string;
var
  Key: HKEY;
  Text: TWideText;
  Size: DWORD;
begin
  Result := '';
  Key := SetupDiOpenDevRegKey(List, Data, DEV_KEY_GLOBAL, 0,
    DEV_KEY_HARDWARE, KEY_READ);
  if Key = HKEY(INVALID_HANDLE_VALUE) then
    Exit;
  FillChar(Text, SizeOf(Text), 0);
  Size := SizeOf(Text) - SizeOf(WideChar);
  if Windows.RegQueryValueExW(Key, 'PortName', nil, nil, @Text, @Size) =
      ERROR_SUCCESS then
    Result := UTF8Encode(WideString(PWideChar(@Text[0])));
  Windows.RegCloseKey(Key);
end;

procedure ReadDevice(List: THandle; const Data: TDevInfoData;
  var Infos: TSerialPortInfos);
var
  Name, Id, Extra: string;
  Info: TSerialPortInfo;
  Text: TWideText;
  P, InterfaceNumber: Integer;
  Number: Word;
begin
  Name := PortName(List, Data);
  { printer ports are of the same class }
  if (Name = '') or (Copy(Name, 1, 3) = 'LPT') then
    Exit;
  Info := MakePortInfo(Name);
  FillChar(Text, SizeOf(Text), 0);
  SetupDiGetDeviceInstanceIdW(List, Data, @Text[0], TEXT_SIZE - 1, nil);
  Id := UTF8Encode(WideString(PWideChar(@Text[0])));
  Info.HardwareId := Id;
  if (Copy(Id, 1, 3) = 'USB') or (Copy(Id, 1, 7) = 'FTDIBUS') then
  begin
    Info.IsUsb := NumberAfter(Id, 'VID_', Info.Vid);
    NumberAfter(Id, 'PID_', Info.Pid);
    if Copy(Id, 1, 3) = 'USB' then
    begin
      InterfaceNumber := -1;
      P := Pos('&MI_', UpperCase(Id));
      if P > 0 then
        InterfaceNumber := StrToIntDef(Copy(Id, P + 4, 2), -1);
      Info.SerialNumber := LastPart(Id);
      if not IsSerialNumber(Info.SerialNumber) then
        Info.SerialNumber := ParentSerial(Data.DevInst, Info.Vid, Info.Pid);
      Info.Location := LocationText(DeviceProperty(List, Data,
        PROP_LOCATION_PATHS), InterfaceNumber);
    end
    else
    begin
      { FTDIBUS\VID_0403+PID_6001+A6008isPA\0000 }
      P := Pos('PID_', UpperCase(Id));
      Extra := Copy(Id, P + 8, MaxInt);
      if (P > 0) and (Copy(Extra, 1, 1) = '+') then
      begin
        Delete(Extra, 1, 1);
        P := Pos('\', Extra);
        if P > 0 then
          Extra := Copy(Extra, 1, P - 1);
        Info.SerialNumber := Extra;
      end;
    end;
    ApplyUsbInfo(Info);
    Info.Description := 'n/a';
  end;
  { Windows has its own words for a device: Arduino Uno (COM3) }
  Extra := DeviceProperty(List, Data, PROP_FRIENDLY_NAME);
  if Extra <> '' then
    Info.Description := Extra;
  Info.Manufacturer := DeviceProperty(List, Data, PROP_MANUFACTURER);
  AddPort(Infos, Info);
end;

function SystemPorts: TSerialPortInfos;
const
  CLASSES: array[0..1] of WideString = ('Ports', 'Modem');
var
  Kind: Integer;
  Guids: array[0..7] of TGUID;
  Count, I, Index: DWORD;
  List: THandle;
  Data: TDevInfoData;
begin
  Result := nil;
  for Kind := 0 to High(CLASSES) do
  begin
    Count := 0;
    if not SetupDiClassGuidsFromNameW(PWideChar(CLASSES[Kind]), @Guids[0],
        Length(Guids), Count) then
      Continue;
    I := 0;
    while I < Count do
    begin
      List := SetupDiGetClassDevsW(@Guids[I], nil, 0, DEV_PRESENT);
      Inc(I);
      if List = INVALID_HANDLE_VALUE then
        Continue;
      Index := 0;
      FillChar(Data, SizeOf(Data), 0);
      Data.Size := SizeOf(Data);
      while SetupDiEnumDeviceInfo(List, Index, Data) do
      begin
        ReadDevice(List, Data, Result);
        Inc(Index);
      end;
      SetupDiDestroyDeviceInfoList(List);
    end;
  end;
end;
