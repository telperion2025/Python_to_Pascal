{ TSerialPort on Linux and macOS: serialposix.py. Included by
  SerialPort.pas.

  The calls go to the C library directly. The functions of Free Pascal's
  TermIO unit call ioctl without telling the compiler that it takes a
  variable number of arguments, and on Apple silicon such arguments are
  passed in another way. }

function c_ioctl(Fd: cint; Request: culong): cint; cdecl; varargs;
  external 'c' name 'ioctl';
{$IFDEF DARWIN}
function c_tcgetattr(Fd: cint; Attr: Pointer): cint; cdecl;
  external 'c' name 'tcgetattr';
function c_tcsetattr(Fd, Action: cint; Attr: Pointer): cint; cdecl;
  external 'c' name 'tcsetattr';
function c_cfsetispeed(Attr: Pointer; Speed: culong): cint; cdecl;
  external 'c' name 'cfsetispeed';
function c_cfsetospeed(Attr: Pointer; Speed: culong): cint; cdecl;
  external 'c' name 'cfsetospeed';
{$ENDIF}
function c_tcdrain(Fd: cint): cint; cdecl; external 'c' name 'tcdrain';
function c_tcflush(Fd, Queue: cint): cint; cdecl;
  external 'c' name 'tcflush';
function c_tcsendbreak(Fd, Duration: cint): cint; cdecl;
  external 'c' name 'tcsendbreak';
function c_flock(Fd, Operation: cint): cint; cdecl;
  external 'c' name 'flock';

{$IFDEF DARWIN}
function c_errno: pcint; cdecl; external 'c' name '__error';
{$ELSE}
function c_errno: pcint; cdecl; external 'c' name '__errno_location';
{$ENDIF}

const
  { of flock }
  LOCK_EXCLUSIVE = 2;
  LOCK_AT_ONCE = 4;
  LOCK_RELEASE = 8;
  NO_FD = -1;

  { lines of the modem, the same on both systems }
  LINE_DTR = $002;
  LINE_RTS = $004;
  LINE_CTS = $020;
  LINE_CAR = $040;
  LINE_RNG = $080;
  LINE_DSR = $100;

  {$IFDEF DARWIN}
  IO_LINES_GET = $4004746A;    { TIOCMGET }
  IO_LINES_SET = $8004746C;    { TIOCMBIS }
  IO_LINES_CLEAR = $8004746B;  { TIOCMBIC }
  IO_BREAK_ON = $2000747B;     { TIOCSBRK }
  IO_BREAK_OFF = $2000747A;    { TIOCCBRK }
  IO_IN_COUNT = $4004667F;     { FIONREAD }
  IO_OUT_COUNT = $40047473;    { TIOCOUTQ }
  IO_ANY_SPEED = $80045402;    { IOSSIOSPEED }
  { TermIO does not have this one here }
  OCRNL = $10;
  { mark and space parity do not exist here }
  STICK_PARITY = 0;
  { taken before the real speed is set }
  SPEED_ANY = 38400;
  {$ELSE}
  IO_LINES_GET = $5415;
  IO_LINES_SET = $5416;
  IO_LINES_CLEAR = $5417;
  IO_BREAK_ON = $5427;
  IO_BREAK_OFF = $5428;
  IO_IN_COUNT = $541B;
  IO_OUT_COUNT = $5411;
  IO_GET_TERMIOS2 = $802C542A; { TCGETS2 }
  IO_SET_TERMIOS2 = $402C542B; { TCSETS2 }
  IO_GET_RS485 = $542E;
  IO_SET_RS485 = $542F;
  STICK_PARITY = $40000000;    { CMSPAR }
  SPEED_MASK = $100F;          { CBAUD }
  SPEED_ANY = $1000;           { BOTHER }
  IN_SPEED_MASK = $100F0000;   { CIBAUD }
  UPPER_CASE = $200;           { IUCLC }

  RS485_ENABLED = 1;
  RS485_RTS_ON_SEND = 2;
  RS485_RTS_AFTER_SEND = 4;
  RS485_RX_DURING_TX = 16;
  {$ENDIF}

type
  TBaudCode = record
    Rate: Integer;
    Code: LongWord;
  end;

{$IFDEF LINUX}
const
  BAUD_CODES: array[0..30] of TBaudCode = (
    (Rate: 0; Code: &0), (Rate: 50; Code: &1), (Rate: 75; Code: &2),
    (Rate: 110; Code: &3), (Rate: 134; Code: &4), (Rate: 150; Code: &5),
    (Rate: 200; Code: &6), (Rate: 300; Code: &7), (Rate: 600; Code: &10),
    (Rate: 1200; Code: &11), (Rate: 1800; Code: &12),
    (Rate: 2400; Code: &13), (Rate: 4800; Code: &14),
    (Rate: 9600; Code: &15), (Rate: 19200; Code: &16),
    (Rate: 38400; Code: &17), (Rate: 57600; Code: &10001),
    (Rate: 115200; Code: &10002), (Rate: 230400; Code: &10003),
    (Rate: 460800; Code: &10004), (Rate: 500000; Code: &10005),
    (Rate: 576000; Code: &10006), (Rate: 921600; Code: &10007),
    (Rate: 1000000; Code: &10010), (Rate: 1152000; Code: &10011),
    (Rate: 1500000; Code: &10012), (Rate: 2000000; Code: &10013),
    (Rate: 2500000; Code: &10014), (Rate: 3000000; Code: &10015),
    (Rate: 3500000; Code: &10016), (Rate: 4000000; Code: &10017));

type
  { struct termios2 of the kernel }
  TTermios2 = packed record
    InFlags, OutFlags, ControlFlags, LocalFlags: LongWord;
    Line: Byte;
    Chars: array[0..18] of Byte;
    InSpeed, OutSpeed: LongWord;
  end;
{$ENDIF}

{$IFDEF LINUX}
{ The settings are read and written by the kernel's own calls. Those of the
  C library mean another number by a speed since glibc 2.42, 9600 instead of
  the code 13, and which of the two a program gets depends on the system it
  was linked on. Both give 0, or -1 and an error number. }
function GetAttributes(Fd: cint; out Attr: TermIO.Termios): cint;
var
  Raw: TTermios2;
begin
  Attr := Default(TermIO.Termios);
  Raw := Default(TTermios2);
  Result := c_ioctl(Fd, IO_GET_TERMIOS2, @Raw);
  if Result <> 0 then
    Exit;
  Attr.c_iflag := Raw.InFlags;
  Attr.c_oflag := Raw.OutFlags;
  Attr.c_cflag := Raw.ControlFlags;
  Attr.c_lflag := Raw.LocalFlags;
  Attr.c_line := Char(Raw.Line);
  System.Move(Raw.Chars, Attr.c_cc, SizeOf(Raw.Chars));
end;

{ Code is one of BAUD_CODES, or SPEED_ANY, and then Rate counts }
function SetAttributes(Fd: cint; const Attr: TermIO.Termios;
  Code, Rate: LongWord): cint;
var
  Raw: TTermios2;
begin
  Raw := Default(TTermios2);
  Raw.InFlags := Attr.c_iflag;
  Raw.OutFlags := Attr.c_oflag;
  { without a speed for input of its own it is the same as for output }
  Raw.ControlFlags := (Attr.c_cflag and
    not LongWord(SPEED_MASK or IN_SPEED_MASK)) or Code;
  Raw.LocalFlags := Attr.c_lflag;
  Raw.Line := Byte(Attr.c_line);
  System.Move(Attr.c_cc, Raw.Chars, SizeOf(Raw.Chars));
  Raw.InSpeed := Rate;
  Raw.OutSpeed := Rate;
  Result := c_ioctl(Fd, IO_SET_TERMIOS2, @Raw);
end;
{$ENDIF}

{ the code that stands for a speed; False if there is none }
function BaudCode(Rate: Integer; out Code: LongWord): Boolean;
{$IFDEF LINUX}
var
  I: Integer;
begin
  Code := SPEED_ANY;
  for I := 0 to High(BAUD_CODES) do
    if BAUD_CODES[I].Rate = Rate then
    begin
      Code := BAUD_CODES[I].Code;
      Exit(True);
    end;
  Result := False;
end;
{$ELSE}
begin
  { on macOS the codes are the numbers themselves }
  case Rate of
    0, 50, 75, 110, 134, 150, 200, 300, 600, 1200, 1800, 2400, 4800, 9600,
    19200, 38400, 57600, 115200, 230400:
      Code := Rate;
  else
    Code := SPEED_ANY;
  end;
  Result := Code = LongWord(Rate);
end;
{$ENDIF}

{ [Errno 5] Input/output error }
function ErrnoText(Code: Integer): string;
begin
  Result := '[Errno ' + IntToStr(Code) + '] ' + PyErrors.PyStrError(Code);
end;

{ the error of the functions above. fpGetErrno is another one on Linux, for
  there the calls of BaseUnix go past the C library }
function LibcErrno: Integer;
begin
  Result := c_errno()^;
end;

{ errors that only ask for another try }
function IsTransient(Code: Integer): Boolean;
begin
  Result := (Code = ESysEAGAIN) or (Code = ESysEINTR) or
    (Code = ESysEALREADY) or (Code = ESysEINPROGRESS);
end;

{ select() for one descriptor and the pipe that ends the wait. 0 when the
  time is over, 1 when the descriptor is ready, 2 for the pipe, and -1 for
  a signal }
function WaitFor(Fd, Pipe: cint; ForWriting: Boolean;
  const Seconds: Double): Integer;
var
  Reads, Writes: TFDSet;
  Top: cint;
  Limit: TTimeVal;
  LimitPointer: PTimeVal;
begin
  { a set has room for 1024 descriptors only }
  if (Fd >= FD_MAXFDSET) or (Pipe >= FD_MAXFDSET) then
    raise ESerialError.Create('too many open files for select()');
  BaseUnix.fpFD_ZERO(Reads);
  BaseUnix.fpFD_ZERO(Writes);
  BaseUnix.fpFD_SET(Pipe, Reads);
  if ForWriting then
    BaseUnix.fpFD_SET(Fd, Writes)
  else
    BaseUnix.fpFD_SET(Fd, Reads);
  Top := Fd;
  if Pipe > Top then
    Top := Pipe;
  LimitPointer := nil;
  if Seconds >= 0 then
  begin
    Limit.tv_sec := Trunc(Seconds);
    Limit.tv_usec := Trunc(Frac(Seconds) * 1000000);
    LimitPointer := @Limit;
  end;
  Result := BaseUnix.fpSelect(Top + 1, @Reads, @Writes, nil, LimitPointer);
  if Result < 0 then
  begin
    if not IsTransient(BaseUnix.fpGetErrno) then
      raise ESerialError.Create('select failed: ' +
        ErrnoText(BaseUnix.fpGetErrno));
    Exit(-1);
  end;
  if Result = 0 then
    Exit;
  if BaseUnix.fpFD_ISSET(Pipe, Reads) > 0 then
    Result := 2
  else
    Result := 1;
end;

{ takes the byte out again that ended the wait }
procedure EmptyPipe(Pipe: cint);
var
  Trash: array[0..63] of Byte;
begin
  BaseUnix.fpRead(Pipe, Trash, SizeOf(Trash));
end;

procedure MakePipe(out Pipe: array of LongInt);
var
  Both: TFilDes;
begin
  if BaseUnix.fpPipe(Both) <> 0 then
    raise ESerialError.Create('no pipe: ' + ErrnoText(BaseUnix.fpGetErrno));
  Pipe[0] := Both[0];
  Pipe[1] := Both[1];
  { to be emptied without waiting }
  BaseUnix.fpFcntl(Pipe[0], F_SETFL, O_NONBLOCK);
end;

procedure CloseFd(var Fd: LongInt);
begin
  if Fd <> NO_FD then
    BaseUnix.fpClose(Fd);
  Fd := NO_FD;
end;

constructor TSerialPort.Create(const APort: string; ABaudRate: Integer;
  ATimeout: Double; AExclusive: Boolean);
begin
  FFd := NO_FD;
  FAbortRead[0] := NO_FD;
  FAbortRead[1] := NO_FD;
  FAbortWrite[0] := NO_FD;
  FAbortWrite[1] := NO_FD;
  inherited Create(APort, ABaudRate, ATimeout, AExclusive);
end;

procedure TSerialPort.ClosePipes;
begin
  CloseFd(FAbortRead[0]);
  CloseFd(FAbortRead[1]);
  CloseFd(FAbortWrite[0]);
  CloseFd(FAbortWrite[1]);
end;

procedure TSerialPort.DoOpen;
var
  Error: Integer;
begin
  { O_NONBLOCK, or the call could wait for a modem to answer; O_NOCTTY, so
    that the port does not become the terminal of this program }
  FFd := BaseUnix.fpOpen(Port, O_RDWR or O_NOCTTY or O_NONBLOCK);
  if FFd < 0 then
  begin
    Error := BaseUnix.fpGetErrno;
    FFd := NO_FD;
    raise ESerialError.CreateErrno(Error, 'could not open port ' + Port +
      ': ' + ErrnoText(Error) + ': ''' + Port + '''');
  end;
  { a program that is started later does not get the port }
  BaseUnix.fpFcntl(FFd, F_SETFD, 1);
  try
    DoConfigure;
    if not DsrDtr then
      DoSetDtr;
    if not RtsCts then
      DoSetRts;
    DoResetInput;
    MakePipe(FAbortRead);
    MakePipe(FAbortWrite);
  except
    ClosePipes;
    CloseFd(FFd);
    raise;
  end;
end;

procedure TSerialPort.DoClose;
begin
  CloseFd(FFd);
  ClosePipes;
end;

{ _reconfigure_port }
procedure TSerialPort.DoConfigure;
var
  Attr: TermIO.Termios;
  Code: LongWord;
  Status: cint;
  Known: Boolean;
  MinCount, MaxTime: Integer;
  {$IFDEF LINUX}
  Line: array[0..7] of LongInt;
  I: Integer;
  {$ELSE}
  Speed: cint;
  {$ENDIF}
begin
  if Exclusive then
  begin
    if c_flock(FFd, LOCK_EXCLUSIVE or LOCK_AT_ONCE) <> 0 then
    begin
      Code := LibcErrno;
      raise ESerialError.CreateErrno(Code, 'Could not exclusively lock port ' +
        Port + ': ' + ErrnoText(Code));
    end;
  end
  else
    c_flock(FFd, LOCK_RELEASE);

  { the time limit is kept with select; only the time between two bytes is
    left to the driver, which counts in tenths of a second }
  MinCount := 0;
  MaxTime := 0;
  if InterByteTimeout >= 0 then
  begin
    MinCount := 1;
    MaxTime := Trunc(InterByteTimeout * 10);
    if MaxTime > 255 then
      raise EPyValueError.CreateFmt('Invalid vtime: %d', [MaxTime]);
  end;
  { this fails for a device file without a device }
  {$IFDEF LINUX}
  Status := GetAttributes(FFd, Attr);
  {$ELSE}
  Attr := Default(TermIO.Termios);
  Status := c_tcgetattr(FFd, @Attr);
  {$ENDIF}
  if Status <> 0 then
  begin
    Code := LibcErrno;
    raise ESerialError.CreateFmt('Could not configure port: (%d, ''%s'')',
      [Code, PyErrors.PyStrError(Code)]);
  end;

  { bytes only: no lines, no echo, no keys that mean something, and nothing
    is translated }
  Attr.c_cflag := Attr.c_cflag or CLOCAL or CREAD;
  Attr.c_lflag := Attr.c_lflag and not (ICANON or ECHO or ECHOE or ECHOK or
    ECHONL or ISIG or IEXTEN or ECHOCTL or ECHOKE);
  Attr.c_oflag := Attr.c_oflag and not (OPOST or ONLCR or OCRNL);
  Attr.c_iflag := Attr.c_iflag and not (INLCR or IGNCR or ICRNL or IGNBRK or
    PARMRK);
  {$IFDEF LINUX}
  Attr.c_iflag := Attr.c_iflag and not UPPER_CASE;
  {$ENDIF}

  Known := BaudCode(BaudRate, Code);
  {$IFDEF DARWIN}
  c_cfsetispeed(@Attr, Code);
  c_cfsetospeed(@Attr, Code);
  {$ENDIF}

  Attr.c_cflag := Attr.c_cflag and not CSIZE;
  case ByteSize of
    5: Attr.c_cflag := Attr.c_cflag or CS5;
    6: Attr.c_cflag := Attr.c_cflag or CS6;
    7: Attr.c_cflag := Attr.c_cflag or CS7;
  else
    Attr.c_cflag := Attr.c_cflag or CS8;
  end;
  { POSIX does not know 1.5 stop bits, two are the nearest }
  if StopBits = ssOne then
    Attr.c_cflag := Attr.c_cflag and not CSTOPB
  else
    Attr.c_cflag := Attr.c_cflag or CSTOPB;

  Attr.c_iflag := Attr.c_iflag and not (INPCK or ISTRIP);
  {$IFDEF DARWIN}
  if Parity in [spMark, spSpace] then
    raise EPyValueError.Create('Invalid parity: mark and space are not ' +
      'supported here');
  {$ENDIF}
  Attr.c_cflag := Attr.c_cflag and not (PARENB or PARODD or STICK_PARITY);
  case Parity of
    spNone: ;
    spEven: Attr.c_cflag := Attr.c_cflag or PARENB;
    spOdd: Attr.c_cflag := Attr.c_cflag or PARENB or PARODD;
    spMark: Attr.c_cflag := Attr.c_cflag or PARENB or PARODD or STICK_PARITY;
    spSpace: Attr.c_cflag := Attr.c_cflag or PARENB or STICK_PARITY;
  end;

  if XonXoff then
    Attr.c_iflag := Attr.c_iflag or IXON or IXOFF
  else
    Attr.c_iflag := Attr.c_iflag and not (IXON or IXOFF or IXANY);
  if RtsCts then
    Attr.c_cflag := Attr.c_cflag or CRTSCTS
  else
    Attr.c_cflag := Attr.c_cflag and not CRTSCTS;
  Attr.c_cc[VMIN] := MinCount;
  Attr.c_cc[VTIME] := MaxTime;
  {$IFDEF LINUX}
  { any other speed goes with the rest of the settings }
  Status := SetAttributes(FFd, Attr, Code, BaudRate);
  if (Status <> 0) and not Known then
    raise EPyValueError.CreateFmt('Failed to set custom baud rate (%d): %s',
      [BaudRate, ErrnoText(LibcErrno)]);
  {$ELSE}
  Status := c_tcsetattr(FFd, TCSANOW, @Attr);
  {$ENDIF}
  if Status <> 0 then
  begin
    Code := LibcErrno;
    raise ESerialError.CreateFmt('Could not configure port: (%d, ''%s'')',
      [Code, PyErrors.PyStrError(Code)]);
  end;

  {$IFNDEF LINUX}
  { _set_special_baudrate }
  if not Known then
  begin
    Speed := BaudRate;
    if c_ioctl(FFd, IO_ANY_SPEED, @Speed) <> 0 then
      raise EPyValueError.CreateFmt('Failed to set custom baud rate (%d): %s',
        [BaudRate, ErrnoText(LibcErrno)]);
  end;
  {$ENDIF}

  if Rs485.Enabled then
  begin
    {$IFDEF LINUX}
    { flags, delay before sending, delay after sending, and room }
    for I := 0 to High(Line) do
      Line[I] := 0;
    if c_ioctl(FFd, IO_GET_RS485, @Line) <> 0 then
      raise EPyValueError.Create('Failed to set RS485 mode: ' +
        ErrnoText(LibcErrno));
    Line[0] := Line[0] and not (RS485_RTS_ON_SEND or RS485_RTS_AFTER_SEND or
      RS485_RX_DURING_TX) or RS485_ENABLED;
    if Rs485.Loopback then
      Line[0] := Line[0] or RS485_RX_DURING_TX;
    if Rs485.RtsLevelForTx then
      Line[0] := Line[0] or RS485_RTS_ON_SEND;
    if Rs485.RtsLevelForRx then
      Line[0] := Line[0] or RS485_RTS_AFTER_SEND;
    { in milliseconds }
    if Rs485.DelayBeforeTx >= 0 then
      Line[1] := Trunc(Rs485.DelayBeforeTx * 1000);
    if Rs485.DelayBeforeRx >= 0 then
      Line[2] := Trunc(Rs485.DelayBeforeRx * 1000);
    if c_ioctl(FFd, IO_SET_RS485, @Line) <> 0 then
      raise EPyValueError.Create('Failed to set RS485 mode: ' +
        ErrnoText(LibcErrno));
    {$ELSE}
    raise EPyNotImplementedError.Create(
      'RS485 not supported on this platform');
    {$ENDIF}
  end;
end;

function TSerialPort.DoRead(Count: Integer): RawByteString;
var
  Clock: TTimeLimit;
  Got, Error: Integer;
  Part: RawByteString;
begin
  Result := '';
  Clock := StartLimit(Timeout);
  repeat
    case WaitFor(FFd, FAbortRead[0], False, TimeLeft(Clock)) of
      { the time is over }
      0: Exit;
      2:
        begin
          EmptyPipe(FAbortRead[0]);
          Exit;
        end;
      1:
        begin
          Part := '';
          SetLength(Part, Count - Length(Result));
          Got := BaseUnix.fpRead(FFd, Part[1], Length(Part));
          if Got < 0 then
          begin
            Error := BaseUnix.fpGetErrno;
            if not IsTransient(Error) then
              raise ESerialError.Create('read failed: ' + ErrnoText(Error));
          end
          else if Got = 0 then
            { a device that is pulled out is always ready and gives nothing }
            raise ESerialError.Create('device reports readiness to read ' +
              'but returned no data (device disconnected or multiple access ' +
              'on port?)')
          else
          begin
            SetLength(Part, Got);
            Result := Result + Part;
          end;
        end;
    end;
  until (Length(Result) >= Count) or Expired(Clock);
end;

function TSerialPort.DoWrite(const Data: RawByteString): Integer;
var
  Clock: TTimeLimit;
  Got, Error: Integer;
begin
  Result := 0;
  Clock := StartLimit(WriteTimeout);
  while Result < Length(Data) do
  begin
    Got := BaseUnix.fpWrite(FFd, Data[Result + 1], Length(Data) - Result);
    if Got < 0 then
    begin
      Error := BaseUnix.fpGetErrno;
      if not IsTransient(Error) then
        raise ESerialError.Create('write failed: ' + ErrnoText(Error));
    end
    else
      Inc(Result, Got);
    { without a wait it is as much as the system takes at once }
    if Clock.NonBlocking or (Result >= Length(Data)) then
      Exit;
    if Expired(Clock) then
      raise ESerialTimeout.Create('Write timeout');
    case WaitFor(FFd, FAbortWrite[0], True, TimeLeft(Clock)) of
      0: raise ESerialTimeout.Create('Write timeout');
      2:
        begin
          EmptyPipe(FAbortWrite[0]);
          Exit;
        end;
    end;
  end;
end;

function TSerialPort.DoInWaiting: Integer;
var
  Count: cint;
begin
  Count := 0;
  if c_ioctl(FFd, IO_IN_COUNT, @Count) <> 0 then
    raise ESerialError.CreateErrno(LibcErrno,
      PyErrors.PyStrError(LibcErrno));
  Result := Count;
end;

function TSerialPort.DoOutWaiting: Integer;
var
  Count: cint;
begin
  Count := 0;
  if c_ioctl(FFd, IO_OUT_COUNT, @Count) <> 0 then
    raise ESerialError.CreateErrno(LibcErrno,
      PyErrors.PyStrError(LibcErrno));
  Result := Count;
end;

procedure TSerialPort.DoFlush;
begin
  while (c_tcdrain(FFd) <> 0) and (LibcErrno = ESysEINTR) do ;
end;

procedure TSerialPort.DoResetInput;
begin
  c_tcflush(FFd, TCIFLUSH);
end;

procedure TSerialPort.DoResetOutput;
begin
  c_tcflush(FFd, TCOFLUSH);
end;

procedure TSerialPort.ModemLine(Line: LongInt; Value: Boolean);
var
  Request: culong;
  Error: Integer;
begin
  Request := IO_LINES_CLEAR;
  if Value then
    Request := IO_LINES_SET;
  if c_ioctl(FFd, Request, @Line) = 0 then
    Exit;
  Error := LibcErrno;
  { a terminal that only another program plays has no such lines. pySerial
    ignores this when it opens the port; here it is ignored always }
  if (Error <> ESysEINVAL) and (Error <> ESysENOTTY) then
    raise ESerialError.CreateErrno(Error, PyErrors.PyStrError(Error));
end;

procedure TSerialPort.DoSetRts;
begin
  ModemLine(LINE_RTS, Rts);
end;

procedure TSerialPort.DoSetDtr;
begin
  ModemLine(LINE_DTR, Dtr);
end;

procedure TSerialPort.DoSetBreak;
begin
  if BreakCondition then
    c_ioctl(FFd, IO_BREAK_ON, Pointer(nil))
  else
    c_ioctl(FFd, IO_BREAK_OFF, Pointer(nil));
end;

procedure TSerialPort.DoGetLines(out ACts, ADsr, ARi, ACd: Boolean);
var
  Lines: cint;
  Error: Integer;
begin
  Lines := 0;
  if c_ioctl(FFd, IO_LINES_GET, @Lines) <> 0 then
  begin
    Error := LibcErrno;
    raise ESerialError.CreateErrno(Error, PyErrors.PyStrError(Error));
  end;
  ACts := Lines and LINE_CTS <> 0;
  ADsr := Lines and LINE_DSR <> 0;
  ARi := Lines and LINE_RNG <> 0;
  ACd := Lines and LINE_CAR <> 0;
end;

procedure TSerialPort.CancelRead;
begin
  if IsOpen then
    BaseUnix.fpWrite(FAbortRead[1], 'x', 1);
end;

procedure TSerialPort.CancelWrite;
begin
  if IsOpen then
    BaseUnix.fpWrite(FAbortWrite[1], 'x', 1);
end;
