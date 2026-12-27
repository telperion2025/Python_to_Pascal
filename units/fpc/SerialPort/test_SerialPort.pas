program test_SerialPort;

{ Test of SerialPort and SerialReplay: loop:// and socket:// everywhere, and
  on Linux a pty in the place of a serial line, with the settings a terminal
  gets from pySerial and the ports of a made-up /sys (sysfs.txt), both
  recorded by src/serial_goldens.py. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cthreads, BaseUnix,{$ENDIF}
  SysUtils, Classes, Sockets,
  {$IFDEF LINUX}OsPosix, Shutil, Tempfile,{$ENDIF}
  TestKit, SerialPort, SerialReplay;

{ ---- Errors ---- }

type
  TAction = procedure;

{ the message of the error that Action raises }
function ErrorOf(Action: TAction): string;
begin
  Result := 'no error';
  try
    Action();
  except
    on E: Exception do
      Result := E.ClassName + ': ' + E.Message;
  end;
end;

procedure OpenNothing;
var
  Port: TSerialPort;
begin
  Port := TSerialPort.Create;
  try
    Port.Open;
  finally
    Port.Free;
  end;
end;

procedure OpenMissing;
begin
  {$IFDEF UNIX}
  TSerialPort.Create('/dev/no-such-port').Free;
  {$ELSE}
  TSerialPort.Create('COM99').Free;
  {$ENDIF}
end;

procedure BadBaud;
begin
  TSerialPort.Create('', -1).Free;
end;

procedure BadSize;
var
  Port: TSerialPort;
begin
  Port := TSerialPort.Create;
  try
    Port.ByteSize := 9;
  finally
    Port.Free;
  end;
end;

procedure ReadClosed;
var
  Port: TSerialPort;
begin
  Port := TSerialPort.Create;
  try
    Port.Read(1);
  finally
    Port.Free;
  end;
end;

procedure BadUrl;
begin
  SerialPort.SerialForUrl('nothing://x').Free;
end;

procedure BadSocket;
begin
  SerialPort.SerialForUrl('socket://host').Free;
end;

procedure TestErrors;
begin
  TestKit.CheckStr('ESerialError: Port must be configured before it can be ' +
    'used.', ErrorOf(@OpenNothing), 'no name');
  {$IFDEF UNIX}
  TestKit.CheckStr('ESerialError: [Errno 2] could not open port ' +
    '/dev/no-such-port: [Errno 2] No such file or directory: ' +
    '''/dev/no-such-port''', ErrorOf(@OpenMissing), 'no such port');
  {$ELSE}
  { the text comes from Windows, in its own language }
  TestKit.CheckStr('ESerialError: could not open port ''COM99'': ' +
    'FileNotFoundError(2, ', System.Copy(ErrorOf(@OpenMissing), 1, 64),
    'no such port');
  {$ENDIF}
  TestKit.CheckStr('EPyValueError: Not a valid baudrate: -1',
    ErrorOf(@BadBaud), 'baud rate');
  TestKit.CheckStr('EPyValueError: Not a valid byte size: 9',
    ErrorOf(@BadSize), 'byte size');
  TestKit.CheckStr('EPortNotOpen: Attempting to use a port that is not open',
    ErrorOf(@ReadClosed), 'closed');
  TestKit.CheckStr('EPyValueError: invalid URL, protocol ''nothing'' not ' +
    'known', ErrorOf(@BadUrl), 'unknown protocol');
  TestKit.CheckStr('ESerialError: expected a string in the form ' +
    '"socket://<host>:<port>": socket://host', ErrorOf(@BadSocket),
    'socket without a port');
end;

{ ---- loop:// ---- }

procedure TestLoop;
var
  Port: TSerialBase;
  Settings: TSerialSettings;
begin
  Port := SerialPort.SerialForUrl('loop://', 115200, 0);
  TestKit.CheckBool(True, Port.IsOpen, 'open');
  TestKit.CheckStr('', Port.Read(5), 'nothing yet');
  TestKit.CheckInt(4, Port.Write(#0#255'ab'), 'written');
  TestKit.CheckInt(4, Port.InWaiting, 'waiting');
  TestKit.CheckStr(#0, Port.Read, 'one byte');
  TestKit.CheckStr(#255'ab', Port.Read(10), 'the rest');
  { without a time limit to wait there is only one try, as in pySerial }
  Port.Write('x'#10);
  TestKit.CheckStr('x', Port.ReadUntil, 'read_until without waiting');
  Port.ResetInputBuffer;
  Port.Write('first'#13#10'second'#10'third');
  TestKit.CheckStr('first', Port.ReadLine, 'line with CR LF');
  Port.Timeout := 0.2;
  TestKit.CheckStr('second'#10, Port.ReadUntil, 'line');
  TestKit.CheckStr('thi', Port.ReadUntil('i'), 'up to a letter');
  TestKit.CheckStr('rd', Port.ReadAll, 'all');
  Port.Write('abcdef');
  TestKit.CheckStr('abc', Port.ReadUntil('x', 3), 'limit');
  Port.ResetInputBuffer;
  TestKit.CheckInt(0, Port.InWaiting, 'thrown away');
  TestKit.CheckStr('', Port.ReadUntil('>>'), 'until without input');
  Port.Write('a>>b');
  TestKit.CheckStr('a>>', Port.ReadUntil('>>'), 'two characters');
  Port.ReadAll;
  { the lines are wired to each other }
  TestKit.CheckBool(True, Port.Cts, 'CTS');
  Port.Rts := False;
  TestKit.CheckBool(False, Port.Cts, 'CTS follows RTS');
  Port.Dtr := False;
  TestKit.CheckBool(False, Port.Dsr, 'DSR follows DTR');
  TestKit.CheckStr('TLoopSerial<open=True>(port=''loop://'', ' +
    'baudrate=115200, bytesize=8, parity=''N'', stopbits=1, timeout=0.2, ' +
    'xonxoff=False, rtscts=False, dsrdtr=False)', Port.ToString, 'ToString');
  Settings := Port.GetSettings;
  Settings.BaudRate := 300;
  Settings.Parity := spEven;
  Settings.Timeout := -7;
  Port.ApplySettings(Settings);
  TestKit.CheckInt(300, Port.BaudRate, 'ApplySettings');
  TestKit.CheckNear(NO_TIMEOUT, Port.Timeout, 'a negative time');
  Port.Close;
  Port.Close;
  TestKit.CheckBool(False, Port.IsOpen, 'closed twice');
  Port.Free;
end;

{ ---- socket:// ---- }

var
  Server: Sockets.TSocket;

{ answers each line with the same in brackets, until "bye" }
function ServeLines(Parameter: Pointer): PtrInt;
var
  Client: Sockets.TSocket;
  Buffer: array[0..99] of Char;
  Answer: string;
  Count: Integer;
begin
  Client := Sockets.fpAccept(Server, nil, nil);
  repeat
    Count := Sockets.fpRecv(Client, @Buffer, SizeOf(Buffer), 0);
    if Count <= 0 then
      Break;
    Answer := '[' + System.Copy(Buffer, 1, Count) + ']';
    Sockets.fpSend(Client, @Answer[1], Length(Answer), 0);
  until Pos('bye', Answer) > 0;
  Sockets.CloseSocket(Client);
  Result := 0;
end;

procedure TestSocket;
var
  Port: TSerialBase;
  Thread: TThreadID;
  Started: Int64;
  Got: string;
  Address: TInetSockAddr;
  Size: TSockLen;
begin
  Server := Sockets.fpSocket(AF_INET, SOCK_STREAM, 0);
  Address := Default(TInetSockAddr);
  Address.sin_family := AF_INET;
  Address.sin_addr := Sockets.StrToNetAddr('127.0.0.1');
  { any port that is free }
  Sockets.fpBind(Server, @Address, SizeOf(Address));
  Size := SizeOf(Address);
  Sockets.fpGetSockName(Server, @Address, @Size);
  Sockets.fpListen(Server, 1);
  Thread := BeginThread(@ServeLines, nil);
  Port := SerialPort.SerialForUrl('socket://127.0.0.1:' +
    IntToStr(Sockets.NToHs(Address.sin_port)), 9600, 5);
  Port.Write('hello');
  TestKit.CheckStr('[hello]', Port.Read(7), 'an answer');
  Port.Timeout := 0.05;
  Started := SerialPort.MonotonicNs;
  TestKit.CheckStr('', Port.Read(1), 'no answer');
  TestKit.CheckBool(True, SerialPort.MonotonicNs - Started >= 45000000,
    'it has waited');
  Port.Timeout := 0;
  TestKit.CheckStr('', Port.Read(1), 'without waiting');
  Port.Timeout := 5;
  Port.Write('ab');
  TestKit.CheckStr('[a', Port.Read(2), 'half of it');
  TestKit.CheckBool(True, Port.InWaiting > 0, 'the other half');
  TestKit.CheckStr('b]', Port.Read(2), 'and here it is');
  Port.Write('bye');
  TestKit.CheckStr('[bye]', Port.Read(5), 'the last words');
  Got := '';
  try
    Port.Read(1);
  except
    on E: ESerialError do
      Got := E.Message;
  end;
  TestKit.CheckStr('socket disconnected', Got, 'the end');
  Port.Free;
  WaitForThreadTerminate(Thread, 10000);
  CloseThread(Thread);
  Sockets.CloseSocket(Server);
end;

{ ---- SerialReplay ---- }

procedure TestReplay;
var
  Recorder: TSerialRecorder;
  Replay: TSerialReplay;
  Script, Got: string;
begin
  Recorder := TSerialRecorder.CreateFor(TLoopSerial.Create('loop://', 9600,
    0));
  Recorder.Write('ab');
  Recorder.Read(1);
  Recorder.Read(1);
  Recorder.Write(#255);
  Recorder.ReadAll;
  Script := Recorder.Script;
  Recorder.Free;
  TestKit.CheckStr('> 6162'#10'< 61 62'#10'> ff'#10'< ff'#10, Script,
    'recorded');

  Replay := TSerialReplay.CreateScript('# a remark'#10 + Script);
  TestKit.CheckStr('', Replay.Read(1), 'nothing before the question');
  Replay.Write('a');
  TestKit.CheckStr('', Replay.Read(1), 'half a question');
  Replay.Write('b');
  TestKit.CheckStr('ab', Replay.Read(9), 'the answer');
  TestKit.CheckBool(False, Replay.Done, 'not over');
  Got := '';
  try
    Replay.Write('x');
  except
    on E: ESerialReplay do
      Got := E.Message;
  end;
  TestKit.CheckStr('written: 78, but expected: ff', Got, 'something else');
  Replay.Write(#255);
  TestKit.CheckStr(#255, Replay.ReadAll, 'the last answer');
  TestKit.CheckBool(True, Replay.Done, 'over');
  Got := '';
  try
    Replay.Write('x');
  except
    on E: ESerialReplay do
      Got := E.Message;
  end;
  TestKit.CheckStr('nothing more should be written, but there was: 78', Got,
    'after the end');
  Replay.Free;
  TestKit.CheckStr(#1#171, SerialReplay.HexToBytes('01 aB'), 'HexToBytes');
end;

{ ---- A pty ---- }

{$IFDEF LINUX}
{ the attributes of a terminal in the form of the goldens }
function Attributes(Fd: Integer): string;
var
  Values: array[0..63] of LongWord;
  Chars: PByte;
const
  TCGETS = $5401;
  SPEED_BITS = $100F;
begin
  FillChar(Values, SizeOf(Values), 0);
  BaseUnix.fpIOCtl(Fd, TCGETS, @Values);
  { four numbers, one byte for the line discipline, then the characters }
  Chars := PByte(@Values[4]) + 1;
  Result := LowerCase(Format('%x %x %x %x %x %x %x', [Values[0], Values[1],
    Values[2] and not LongWord(SPEED_BITS), Values[3],
    Values[2] and SPEED_BITS, Chars[6], Chars[5]]));
end;

procedure CheckAttributes(Baud, Size: Integer; Parity: Char;
  const Stops: Double; XonXoff, RtsCts: Boolean; const InterByte: Double;
  const Expected: string);
var
  Master, Slave: Integer;
  Port: TSerialPort;
begin
  OsPosix.OpenPty(Master, Slave);
  Port := TSerialPort.Create('', Baud);
  Port.Port := OsPosix.TtyName(Slave);
  Port.ByteSize := Size;
  Port.Parity := TSerialParity(Pos(Parity, 'NEOMS') - 1);
  if Stops = 2 then
    Port.StopBits := ssTwo
  else if Stops > 1 then
    Port.StopBits := ssOnePointFive;
  Port.XonXoff := XonXoff;
  Port.RtsCts := RtsCts;
  Port.InterByteTimeout := InterByte;
  Port.Open;
  TestKit.CheckStr(Expected, Attributes(Port.Fileno),
    'settings ' + Port.ToString);
  Port.Free;
  BaseUnix.fpClose(Master);
  BaseUnix.fpClose(Slave);
end;

procedure CheckPort(const Device, Name, Description, HardwareId,
  Manufacturer, Product, InterfaceName: string); forward;

var
  Found: TSerialPortInfos;
  FoundAt: Integer;
  RootDir: string;

{$ENDIF}

{$I serial_goldens.inc}

{$IFDEF LINUX}
procedure CheckPort(const Device, Name, Description, HardwareId,
  Manufacturer, Product, InterfaceName: string);
var
  Info: TSerialPortInfo;
begin
  if FoundAt > High(Found) then
  begin
    TestKit.Check(False, 'too few ports: ' + Device);
    Exit;
  end;
  Info := Found[FoundAt];
  Inc(FoundAt);
  TestKit.CheckStr(RootDir + Device, Info.Device, 'device');
  TestKit.CheckStr(Name, Info.Name, Device + ' name');
  TestKit.CheckStr(Description, Info.Description, Device + ' description');
  TestKit.CheckStr(HardwareId, Info.HardwareId, Device + ' hardware id');
  TestKit.CheckStr(Manufacturer, Info.Manufacturer, Device + ' maker');
  TestKit.CheckStr(Product, Info.Product, Device + ' product');
  TestKit.CheckStr(InterfaceName, Info.InterfaceName, Device + ' interface');
  TestKit.CheckBool(Pos('USB', HardwareId) = 1, Info.IsUsb, Device + ' USB');
end;

{ builds the directories that sysfs.txt describes }
procedure MakeTree;
var
  Lines: TStringList;
  Line, Path, Rest: string;
  P: Integer;
  Text: TextFile;
begin
  Lines := TStringList.Create;
  Lines.LoadFromFile('sysfs.txt');
  for Line in Lines do
  begin
    if (Line = '') or (Line[1] = '#') then
      Continue;
    { kind|path|rest }
    Path := System.Copy(Line, 3, MaxInt);
    Rest := '';
    P := Pos('|', Path);
    if P > 0 then
    begin
      Rest := System.Copy(Path, P + 1, MaxInt);
      Path := System.Copy(Path, 1, P - 1);
    end;
    Path := RootDir + '/' + Path;
    SysUtils.ForceDirectories(ExtractFileDir(Path));
    case Line[1] of
      'd': SysUtils.ForceDirectories(Path);
      'l': BaseUnix.fpSymlink(PChar(RootDir + '/' + Rest), PChar(Path));
      'f':
        begin
          AssignFile(Text, Path);
          Rewrite(Text);
          WriteLn(Text, Rest);
          CloseFile(Text);
        end;
    end;
  end;
  Lines.Free;
end;

procedure TestPorts;
var
  Info: TSerialPortInfo;
begin
  RootDir := Tempfile.MkDTemp;
  MakeTree;
  Found := SerialPort.ComPortsIn(RootDir + '/dev', RootDir + '/sys', False);
  RunPorts;
  TestKit.CheckInt(Length(Found), FoundAt, 'no more ports');
  TestKit.CheckInt($2341, Found[0].Vid, 'VID');
  TestKit.CheckInt($0043, Found[0].Pid, 'PID');
  TestKit.CheckStr('75830303934351E0D0A1', Found[0].SerialNumber, 'number');
  TestKit.CheckStr('1-1:1.0', Found[0].Location, 'place');
  { another name for a port }
  BaseUnix.fpSymlink(PChar(RootDir + '/dev/ttyACM1'),
    PChar(RootDir + '/dev/microbit'));
  Found := SerialPort.ComPortsIn(RootDir + '/dev', RootDir + '/sys', True);
  TestKit.CheckInt(FoundAt + 1, Length(Found), 'one more');
  Info := Found[0];
  TestKit.CheckStr('microbit', Info.Name, 'the link');
  TestKit.CheckInt($0D28, Info.Vid, 'the device of the link');
  TestKit.CheckStr('USB VID:PID=0D28:0204 SER=9904360259864e45 ' +
    'LOCATION=1-2:1.1 LINK=' + RootDir + '/dev/ttyACM1', Info.HardwareId,
    'and where it leads');
  Shutil.RmTree(RootDir);
end;

var
  Shared: TSerialPort;

function CancelSoon(Parameter: Pointer): PtrInt;
begin
  Sleep(100);
  Shared.CancelRead;
  Result := 0;
end;

procedure TestPty;
var
  Master, Slave, I: Integer;
  Port, Second: TSerialPort;
  Name, Got: string;
  Buffer: array[0..99] of Char;
  Started: Int64;
  Thread: TThreadID;
begin
  OsPosix.OpenPty(Master, Slave);
  Name := OsPosix.TtyName(Slave);
  Port := TSerialPort.Create(Name, 115200, 2, True);
  { every byte has to pass, also those that mean something to a terminal }
  Got := '';
  for I := 0 to 255 do
    Got := Got + Chr(I);
  BaseUnix.fpWrite(Master, Got[1], 256);
  TestKit.CheckStr(Got, Port.Read(256), 'all bytes in');
  Port.Write(#3#4#10#13#17#19#26#255);
  I := BaseUnix.fpRead(Master, Buffer, SizeOf(Buffer));
  TestKit.CheckStr(#3#4#10#13#17#19#26#255, System.Copy(Buffer, 1, I), 'bytes out');
  BaseUnix.fpWrite(Master, 'abc', 3);
  { a pty hands the bytes over a moment later }
  Started := SerialPort.MonotonicNs;
  while (Port.InWaiting < 3) and
      (SerialPort.MonotonicNs - Started < 5000000000) do
    Sleep(1);
  TestKit.CheckInt(3, Port.InWaiting, 'waiting');
  Port.Timeout := 0.1;
  Started := SerialPort.MonotonicNs;
  TestKit.CheckStr('abc', Port.Read(4), 'fewer when the time is over');
  TestKit.CheckBool(True, SerialPort.MonotonicNs - Started >= 95000000,
    'it has waited');
  BaseUnix.fpWrite(Master, 'abc', 3);
  while Port.InWaiting < 3 do
    Sleep(1);
  Port.ResetInputBuffer;
  Port.Timeout := 0;
  TestKit.CheckStr('', Port.Read(3), 'thrown away');
  Port.Flush;
  TestKit.CheckInt(0, Port.OutWaiting, 'all sent');
  { nobody takes the bytes, so the terminal is full at some time }
  Port.WriteTimeout := 0.1;
  Got := '';
  try
    Port.Write(StringOfChar('x', 1000000));
  except
    on E: ESerialTimeout do
      Got := E.Message;
  end;
  TestKit.CheckStr('Write timeout', Got, 'a full line');
  Port.WriteTimeout := 0;
  TestKit.CheckBool(True, Port.Write(StringOfChar('x', 1000000)) < 1000000,
    'a part, without waiting');
  Port.WriteTimeout := NO_TIMEOUT;
  { a second user }
  Got := '';
  try
    Second := TSerialPort.Create(Name, 115200, 0, True);
    Second.Free;
  except
    on E: ESerialError do
      Got := E.Message;
  end;
  TestKit.CheckStr('[Errno 11] Could not exclusively lock port ' + Name +
    ': [Errno 11] Resource temporarily unavailable', Got, 'locked');
  { a wait without end is ended by another thread }
  Shared := Port;
  Port.Timeout := NO_TIMEOUT;
  Thread := BeginThread(@CancelSoon, nil);
  TestKit.CheckStr('', Port.Read(1), 'CancelRead');
  WaitForThreadTerminate(Thread, 5000);
  CloseThread(Thread);
  { the cable is pulled out }
  Port.Timeout := 1;
  BaseUnix.fpClose(Slave);
  BaseUnix.fpClose(Master);
  Got := '';
  try
    Port.Read(1);
  except
    on E: ESerialError do
      Got := System.Copy(E.Message, 1, 11);
  end;
  TestKit.CheckStr('device repo', Got, 'pulled out');
  Port.Free;
end;
{$ENDIF}

procedure TestOrder;
var
  Names: TStringList;
  Infos: TSerialPortInfos;
  I: Integer;
  Text: string;
begin
  Names := TStringList.Create;
  Names.Delimiter := ' ';
  Names.DelimitedText := PORT_NAMES;
  Infos := nil;
  SetLength(Infos, Names.Count);
  for I := 0 to Names.Count - 1 do
    Infos[I] := SerialPort.MakePortInfo(Names[I]);
  SerialPort.SortPorts(Infos);
  Text := '';
  for I := 0 to High(Infos) do
    Text := Text + ' ' + Infos[I].Device;
  TestKit.CheckStr(PORT_ORDER, Trim(Text), 'order');
  Names.Free;
  TestKit.CheckStr('COM3 - n/a',
    SerialPort.PortText(SerialPort.MakePortInfo('COM3')), 'PortText');
  { whatever ports this computer has, asking for them must work }
  TestKit.CheckInt(Length(SerialPort.ComPorts),
    Length(SerialPort.GrepPorts('.')), 'the real ports');
  TestKit.CheckInt(0, Length(SerialPort.GrepPorts('no such port')),
    'none of them');
end;

begin
  TestErrors;
  TestLoop;
  TestSocket;
  TestReplay;
  TestOrder;
  {$IFDEF LINUX}
  RunAttributes;
  TestPorts;
  TestPty;
  {$ENDIF}
  Halt(TestKit.TestFinish);
end.
