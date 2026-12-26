{ The ports of macOS: list_ports_osx.py. The IOKit framework keeps a tree of
  all devices; a serial port is a leaf of it, and the USB device it belongs
  to is one of the nodes above. Included by SerialPort.pas. }

type
  { io_object_t and io_iterator_t: numbers of the kernel, not pointers }
  TIoObject = LongWord;

function IOServiceMatching(Name: PChar): Pointer; cdecl;
  external name '_IOServiceMatching';
function IOServiceGetMatchingServices(MasterPort: LongWord;
  Matching: Pointer; out Iterator: TIoObject): LongInt; cdecl;
  external name '_IOServiceGetMatchingServices';
function IOIteratorNext(Iterator: TIoObject): TIoObject; cdecl;
  external name '_IOIteratorNext';
function IOObjectRelease(AnObject: TIoObject): LongInt; cdecl;
  external name '_IOObjectRelease';
function IOObjectGetClass(AnObject: TIoObject; Name: PChar): LongInt; cdecl;
  external name '_IOObjectGetClass';
function IORegistryEntryGetName(Entry: TIoObject; Name: PChar): LongInt;
  cdecl; external name '_IORegistryEntryGetName';
function IORegistryEntryGetParentEntry(Entry: TIoObject; Plane: PChar;
  out Parent: TIoObject): LongInt; cdecl;
  external name '_IORegistryEntryGetParentEntry';
function IORegistryEntryCreateCFProperty(Entry: TIoObject;
  Key, Allocator: Pointer; Options: LongWord): Pointer; cdecl;
  external name '_IORegistryEntryCreateCFProperty';
function CFStringCreateWithCString(Allocator: Pointer; Text: PChar;
  Encoding: LongWord): Pointer; cdecl;
  external name '_CFStringCreateWithCString';
function CFStringGetCString(Text: Pointer; Buffer: PChar; Size: PtrInt;
  Encoding: LongWord): Byte; cdecl; external name '_CFStringGetCString';
function CFNumberGetValue(Number: Pointer; Kind: PtrInt; Value: Pointer):
  Byte; cdecl; external name '_CFNumberGetValue';
function CFGetTypeID(Value: Pointer): PtrUInt; cdecl;
  external name '_CFGetTypeID';
function CFStringGetTypeID: PtrUInt; cdecl;
  external name '_CFStringGetTypeID';
function CFNumberGetTypeID: PtrUInt; cdecl;
  external name '_CFNumberGetTypeID';
procedure CFRelease(Value: Pointer); cdecl; external name '_CFRelease';

const
  UTF8_ENCODING = $08000100;
  { kCFNumberSInt64Type: large enough for all numbers here }
  NUMBER_INT64 = 4;

{ a value of a node; nil if it has none. The caller releases it }
function GetProperty(Entry: TIoObject; const Name: string): Pointer;
var
  Key: Pointer;
begin
  Key := CFStringCreateWithCString(nil, PChar(Name), UTF8_ENCODING);
  Result := IORegistryEntryCreateCFProperty(Entry, Key, nil, 0);
  CFRelease(Key);
end;

{ get_string_property }
function GetText(Entry: TIoObject; const Name: string): string;
var
  Value: Pointer;
  Buffer: array[0..1023] of Char;
begin
  Result := '';
  Value := GetProperty(Entry, Name);
  if Value = nil then
    Exit;
  if (CFGetTypeID(Value) = CFStringGetTypeID) and
      (CFStringGetCString(Value, @Buffer[0], SizeOf(Buffer),
      UTF8_ENCODING) <> 0) then
    Result := PChar(@Buffer[0]);
  CFRelease(Value);
end;

{ get_int_property }
function GetNumber(Entry: TIoObject; const Name: string): Int64;
var
  Value: Pointer;
begin
  Result := 0;
  Value := GetProperty(Entry, Name);
  if Value = nil then
    Exit;
  if CFGetTypeID(Value) = CFNumberGetTypeID then
    CFNumberGetValue(Value, NUMBER_INT64, @Result);
  CFRelease(Value);
end;

{ GetParentDeviceByType: the nearest node above of a class; 0 if there is
  none. The caller releases it }
function FindParent(Entry: TIoObject; const Kind: string): TIoObject;
var
  Current, Parent: TIoObject;
  { io_name_t }
  Name: array[0..127] of Char;
begin
  Current := Entry;
  repeat
    Name[0] := #0;
    IOObjectGetClass(Current, @Name[0]);
    if StrComp(@Name[0], PChar(Kind)) = 0 then
      Exit(Current);
    if IORegistryEntryGetParentEntry(Current, 'IOService', Parent) <> 0 then
      Parent := 0;
    if Current <> Entry then
      IOObjectRelease(Current);
    Current := Parent;
  until Current = 0;
  Result := 0;
end;

{ location_to_string: the bus, and the number of the plug on each hub }
function LocationText(Location: LongWord): string;
begin
  Result := IntToStr(Location shr 24) + '-';
  if Location and $F00000 <> 0 then
  begin
    Result := Result + IntToStr((Location shr 20) and $F);
    Location := (Location and $0FFFFFFF) shl 4;
    while Location and $F00000 <> 0 do
    begin
      Result := Result + '.' + IntToStr((Location shr 20) and $F);
      Location := (Location and $0FFFFFFF) shl 4;
    end;
  end;
end;

function SystemPorts: TSerialPortInfos;
var
  Iterator, Service, Usb: TIoObject;
  Device: string;
  Info: TSerialPortInfo;
  Name: array[0..127] of Char;
begin
  Result := nil;
  if IOServiceGetMatchingServices(0, IOServiceMatching('IOSerialBSDClient'),
      Iterator) <> 0 then
    Exit;
  repeat
    Service := IOIteratorNext(Iterator);
    if Service = 0 then
      Break;
    { the cu. file; the tty. file would wait for a carrier }
    Device := GetText(Service, 'IOCalloutDevice');
    if Device <> '' then
    begin
      Info := MakePortInfo(Device);
      { the second name is that of old systems }
      Usb := FindParent(Service, 'IOUSBHostDevice');
      if Usb = 0 then
        Usb := FindParent(Service, 'IOUSBDevice');
      if Usb <> 0 then
      begin
        Info.IsUsb := True;
        Info.Vid := GetNumber(Usb, 'idVendor') and $FFFF;
        Info.Pid := GetNumber(Usb, 'idProduct') and $FFFF;
        Info.SerialNumber := GetText(Usb, 'USB Serial Number');
        Name[0] := #0;
        IORegistryEntryGetName(Usb, @Name[0]);
        Info.Product := PChar(@Name[0]);
        if Info.Product = '' then
          Info.Product := 'n/a';
        Info.Manufacturer := GetText(Usb, 'USB Vendor Name');
        Info.Location := LocationText(LongWord(
          GetNumber(Usb, 'locationID') and $FFFFFFFF));
        IOObjectRelease(Usb);
        { scan_interfaces }
        Usb := FindParent(Service, 'IOUSBInterface');
        if Usb <> 0 then
        begin
          Info.InterfaceName := GetText(Usb, 'USB Interface Name');
          IOObjectRelease(Usb);
        end;
        ApplyUsbInfo(Info);
      end;
      AddPort(Result, Info);
    end;
    IOObjectRelease(Service);
  until False;
  IOObjectRelease(Iterator);
end;
