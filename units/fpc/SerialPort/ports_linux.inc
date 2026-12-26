{ The ports of Linux: list_ports_linux.py. The kernel shows its devices as
  directories below /sys. Included by SerialPort.pas. }

function c_realpath(Path, Buffer: PChar): PChar; cdecl;
  external 'c' name 'realpath';

{ os.path.realpath: the path without links; '' if there is no such file }
function RealPath(const Path: string): string;
var
  { PATH_MAX and the zero at the end }
  Buffer: array[0..4096] of Char;
begin
  Result := '';
  if c_realpath(PChar(Path), @Buffer[0]) <> nil then
    Result := PChar(@Buffer[0]);
end;

{ the first line of a small file; '' if there is no such file }
function FirstLine(const Dir, Name: string): string;
var
  Source: TextFile;
begin
  Result := '';
  if (Dir = '') or not FileExists(Dir + '/' + Name) then
    Exit;
  AssignFile(Source, Dir + '/' + Name);
  {$push}{$I-}
  Reset(Source);
  {$pop}
  if IOResult <> 0 then
    Exit;
  try
    {$push}{$I-}
    ReadLn(Source, Result);
    {$pop}
    { a file that may not be read counts as none }
    if IOResult <> 0 then
      Result := '';
  finally
    CloseFile(Source);
  end;
  Result := Trim(Result);
end;

{ SysFS. False for the ports that the kernel only thinks of: a computer has
  many ttyS files and seldom a port behind them }
function ReadPort(const Device, SysDir: string; out Info: TSerialPortInfo):
  Boolean;
var
  Target, Name, DevicePath, Subsystem, InterfacePath, UsbPath: string;
  IsLink: Boolean;
begin
  Info := MakePortInfo(Device);
  Target := Device;
  Name := Info.Name;
  IsLink := BaseUnix.fpReadLink(Device) <> '';
  if IsLink then
  begin
    Target := RealPath(Device);
    Info.HardwareId := 'LINK=' + Target;
    { pySerial looks for the name of the link in /sys, where it cannot be,
      and so knows nothing of the device }
    Name := ExtractFileName(Target);
  end;
  DevicePath := '';
  Subsystem := '';
  if DirectoryExists(SysDir + '/class/tty/' + Name + '/device') then
  begin
    DevicePath := RealPath(SysDir + '/class/tty/' + Name + '/device');
    Subsystem := ExtractFileName(RealPath(DevicePath + '/subsystem'));
  end;
  { hide non-present internal serial ports. "serial-base" is what newer
    kernels put between a platform port and its tty }
  if (Subsystem = 'platform') or ((Subsystem = 'serial-base') and
      (FirstLine(SysDir + '/class/tty/' + Name, 'type') = '0')) then
    Exit(False);
  InterfacePath := '';
  if Subsystem = 'usb-serial' then
    { a converter chip: one level more }
    InterfacePath := ExtractFileDir(DevicePath)
  else if Subsystem = 'usb' then
    InterfacePath := DevicePath;
  if InterfacePath <> '' then
  begin
    UsbPath := ExtractFileDir(InterfacePath);
    Info.IsUsb := True;
    Info.Vid := StrToIntDef('$' + FirstLine(UsbPath, 'idVendor'), 0);
    Info.Pid := StrToIntDef('$' + FirstLine(UsbPath, 'idProduct'), 0);
    Info.SerialNumber := FirstLine(UsbPath, 'serial');
    { with several interfaces the place of the device is not enough }
    if StrToIntDef(FirstLine(UsbPath, 'bNumInterfaces'), 1) > 1 then
      Info.Location := ExtractFileName(InterfacePath)
    else
      Info.Location := ExtractFileName(UsbPath);
    Info.Manufacturer := FirstLine(UsbPath, 'manufacturer');
    Info.Product := FirstLine(UsbPath, 'product');
    Info.InterfaceName := FirstLine(InterfacePath, 'interface');
    ApplyUsbInfo(Info);
  end
  else if Subsystem = 'pnp' then
  begin
    { on a card in the computer }
    Info.Description := Info.Name;
    Info.HardwareId := FirstLine(DevicePath, 'id');
  end
  else if Subsystem = 'amba' then
  begin
    { the port on the pins of a Raspberry Pi }
    Info.Description := Info.Name;
    Info.HardwareId := ExtractFileName(DevicePath);
  end;
  if IsLink and (Subsystem <> '') then
    Info.HardwareId := Info.HardwareId + ' LINK=' + Target;
  Result := True;
end;

{$push}{$warn SYMBOL_PLATFORM off}
function ComPortsIn(const DevDir, SysDir: string; IncludeLinks: Boolean):
  TSerialPortInfos;
const
  { built in; USB with a converter chip; USB with a chip of Exar; USB
    without a converter; the pins of a Raspberry Pi; Bluetooth; cards with
    many ports }
  PATTERNS: array[0..6] of string = ('ttyS*', 'ttyUSB*', 'ttyXRUSB*',
    'ttyACM*', 'ttyAMA*', 'rfcomm*', 'ttyAP*');
var
  Pattern, Device: string;
  Found: TSearchRec;
  Info: TSerialPortInfo;
  Devices: TStringList;
  I, Known: Integer;
begin
  Result := nil;
  Devices := TStringList.Create;
  try
    Devices.CaseSensitive := True;
    { faSysFile, as device files are not plain files }
    for Pattern in PATTERNS do
    begin
      if SysUtils.FindFirst(DevDir + '/' + Pattern, faAnyFile or faSysFile or faSymLink, Found) = 0
      then
        repeat
          Devices.Add(DevDir + '/' + Found.Name);
        until SysUtils.FindNext(Found) <> 0;
      SysUtils.FindClose(Found);
    end;
    if IncludeLinks then
    begin
      { list_links: other names of the ports found so far }
      Known := Devices.Count;
      if SysUtils.FindFirst(DevDir + '/*', faAnyFile or faSysFile or faSymLink, Found) = 0
      then
        repeat
          Device := DevDir + '/' + Found.Name;
          if BaseUnix.fpReadLink(Device) <> '' then
          begin
            I := Devices.IndexOf(RealPath(Device));
            if (I >= 0) and (I < Known) and (Devices.IndexOf(Device) < 0) then
              Devices.Add(Device);
          end;
        until SysUtils.FindNext(Found) <> 0;
      SysUtils.FindClose(Found);
    end;
    for I := 0 to Devices.Count - 1 do
      if ReadPort(Devices[I], SysDir, Info) then
        AddPort(Result, Info);
  finally
    Devices.Free;
  end;
  SortPorts(Result);
end;
{$pop}
