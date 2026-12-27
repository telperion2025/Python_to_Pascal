unit MicroPython;

{ MicroPython - runs Python code on a board from this computer: an ESP32, a
  Raspberry Pi Pico, a micro:bit, an STM32 or any other board that has
  MicroPython on it. After the package mpremote 1.29.0 by Damien P. George,
  Jim Mussared and others (MIT, LICENSE-micropython.txt).

    Board := TMicroPython.Create('/dev/ttyACM0');
    try
      Board.Exec('from machine import Pin');
      Board.Exec('led = Pin("LED", Pin.OUT); led.on()');
      WriteLn(Board.EvalInt('6 * 7'));
      Board.WriteFile('main.py', Program);
    finally
      Board.Free;
    end;

  The unit talks to the raw REPL, a mode of the Python prompt that is made
  for programs. Whatever ran on the board before is stopped. What Exec
  defines stays there for the next call, until the board starts anew.

  Differences from mpremote:
  - The start is repeated when the board does not answer, because an ESP32
    may just be starting when its port is opened.
  - Eval gives the text that repr() makes on the board; EvalInt, EvalStr and
    the others turn it into a value of Pascal.
  - ListDir also works with the older MicroPython of the micro:bit.
  Not here: mount, and the ways other than a serial line, such as WebREPL.
  mpremote's commands for the command line, such as mip and cp, are left
  out as well. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyErrors, SerialPort;

type
  { TransportError: the board does not answer as it should }
  EMicroPythonError = class(EPyRuntimeError);

  { TransportExecError: the Python code has raised an error }
  EMicroPythonExecError = class(EMicroPythonError)
  public
    { what was printed before }
    Output: RawByteString;
    { the whole traceback; Message is its last line }
    ErrorText: string;
    constructor CreateFrom(const AOutput: RawByteString;
      const AErrorText: string);
  end;

  { gets the output of the code while it runs }
  TMicroPythonOutput = procedure(Sender: TObject;
    const Data: RawByteString) of object;

  { one line of ListDir }
  TMicroPythonEntry = record
    Name: string;
    IsDir: Boolean;
    { 0 when the board does not tell }
    Size: Int64;
  end;
  TMicroPythonEntries = array of TMicroPythonEntry;

  { what Stat tells: the first, the seventh and the ninth number of
    os.stat }
  TMicroPythonStat = record
    Mode: Integer;
    Size: Int64;
    { in seconds since the epoch of the board, which is 1970 or 2000 }
    ModifiedTime: Int64;
  end;

  TMicroPython = class
  private
    FPort: TSerialBase;
    FOwnsPort: Boolean;
    FInRawRepl, FUseRawPaste: Boolean;
    FTimeout: Double;
    FBuffer: RawByteString;
    FOnOutput: TMicroPythonOutput;
    { reads up to and with Ending; Data has all of it. False if nothing came
      for Limit seconds, or if it took longer than Overall }
    function ReadUntil(const Ending: RawByteString; const Limit,
      Overall: Double; out Data: RawByteString;
      const Output: TMicroPythonOutput = nil): Boolean;
    { waits for so many bytes }
    function ReadBytes(Count: Integer): RawByteString;
    { takes in what is there already }
    procedure Collect;
    procedure Drain;
    procedure RawPasteWrite(const Code: RawByteString);
    { calls Exec, and turns an OSError of the board into one of ours }
    function FileExec(const Code, Path: string): RawByteString;
  public
    { opens the port. SoftReset clears the memory of the board first, so that
      nothing is left of an earlier program. StartTimeout is how long the
      board may need to answer }
    constructor Create(const PortName: string; BaudRate: Integer = 115200;
      SoftReset: Boolean = True; const StartTimeout: Double = 10);
    { with a port that is open already }
    constructor CreateOn(APort: TSerialBase; OwnsPort: Boolean = True;
      SoftReset: Boolean = True; const StartTimeout: Double = 10);
    { goes back to the normal prompt and closes the port }
    destructor Destroy; override;

    { ---- code ---- }
    { runs the code and gives what it printed, with lines that end in CR LF.
      Raises EMicroPythonExecError if the code raises an error }
    function Exec(const Code: string): RawByteString;
    { exec_raw: gives the output and the error text, '' for none }
    procedure ExecRaw(const Code: string; out Output: RawByteString;
      out ErrorText: string);
    { exec_raw_no_follow: only starts the code. Follow gets the rest }
    procedure Start(const Code: string);
    { waits for the end of the code. Timeout is the longest time without any
      output }
    procedure Follow(out Output: RawByteString; out ErrorText: string);
    { stops the code that Start has started: Ctrl-C }
    procedure Interrupt;
    { runs a file of this computer }
    function RunFile(const FileName: string): RawByteString;

    { ---- values ---- }
    { the text of repr(Expression) }
    function Eval(const Expression: string): string;
    function EvalInt(const Expression: string): Int64;
    function EvalFloat(const Expression: string): Double;
    function EvalBool(const Expression: string): Boolean;
    { for str }
    function EvalStr(const Expression: string): string;
    { for bytes and bytearray }
    function EvalBytes(const Expression: string): RawByteString;

    { ---- files on the board; an error is an EPyOSError ---- }
    function ListDir(const Path: string = ''): TMicroPythonEntries;
    function Stat(const Path: string): TMicroPythonStat;
    function Exists(const Path: string): Boolean;
    function IsDir(const Path: string): Boolean;
    function ReadFile(const Path: string; ChunkSize: Integer = 256):
      RawByteString;
    procedure WriteFile(const Path: string; const Data: RawByteString;
      ChunkSize: Integer = 256);
    procedure MkDir(const Path: string);
    procedure RmDir(const Path: string);
    procedure Remove(const Path: string);
    procedure Rename(const OldPath, NewPath: string);
    procedure Touch(const Path: string);

    { ---- the prompt ---- }
    procedure EnterRawRepl(SoftReset: Boolean = True;
      const Limit: Double = 10);
    { back to the prompt for people; main.py does not start by this }
    procedure ExitRawRepl;
    { sys.platform: 'esp32', 'rp2', 'pyboard', 'microbit' }
    function Platform: string;

    property Port: TSerialBase read FPort;
    property InRawRepl: Boolean read FInRawRepl;
    { in seconds; SerialPort.NO_TIMEOUT for code that is silent for long }
    property Timeout: Double read FTimeout write FTimeout;
    property OnOutput: TMicroPythonOutput read FOnOutput write FOnOutput;
  end;

{ writes a value the way Python code has it }
function QuoteStr(const Value: string): string;
function QuoteBytes(const Value: RawByteString): string;
{ the value of 'abc' or b'abc' as repr() writes it. Position is where it
  begins, and is moved behind it }
function ParseQuoted(const Text: string; var Position: Integer):
  RawByteString;

implementation

uses
  Classes{$IFDEF UNIX}, BaseUnix{$ENDIF};

const
  { keys of the prompt }
  CTRL_A = #1;
  CTRL_B = #2;
  CTRL_C = #3;
  CTRL_D = #4;
  CTRL_E = #5;
  BANNER = 'raw REPL; CTRL-B to exit'#13#10;
  REBOOTED = 'soft reboot'#13#10;
  { how long one look at the port lasts, in seconds }
  SLICE = 0.02;

{ ---- Text ---- }

{ everything that is not plain ASCII as \x.. }
function Escape(const Value: RawByteString): string;
var
  C: Char;
begin
  Result := '';
  for C in Value do
    case C of
      #10: Result := Result + '\n';
      #13: Result := Result + '\r';
      '\', '''': Result := Result + '\' + C;
      ' '..'&', '('..'[', ']'..'~': Result := Result + C;
    else
      Result := Result + '\x' + LowerCase(IntToHex(Ord(C), 2));
    end;
end;

function QuoteBytes(const Value: RawByteString): string;
begin
  Result := 'b''' + Escape(Value) + '''';
end;

function QuoteStr(const Value: string): string;
var
  C: Char;
begin
  { UTF-8 stays as it is, for \x means a character in a str }
  Result := '''';
  for C in Value do
    if Ord(C) >= $80 then
      Result := Result + C
    else
      Result := Result + Escape(C);
  Result := Result + '''';
end;

function ParseQuoted(const Text: string; var Position: Integer):
  RawByteString;
var
  Quote: Char;
  IsBytes: Boolean;
  Size: Integer;
  Code: LongInt;

  procedure Fail;
  begin
    raise EPyValueError.Create('not a text of Python: ' + Text);
  end;

  function At(Index: Integer): Char;
  begin
    Result := #0;
    if Index <= Length(Text) then
      Result := Text[Index];
  end;

begin
  Result := '';
  { bytearray(b'...') }
  if Copy(Text, Position, 10) = 'bytearray(' then
  begin
    Inc(Position, 10);
    Result := ParseQuoted(Text, Position);
    if At(Position) <> ')' then
      Fail;
    Inc(Position);
    Exit;
  end;
  IsBytes := At(Position) = 'b';
  if IsBytes then
    Inc(Position);
  Quote := At(Position);
  if not (Quote in ['''', '"']) then
    Fail;
  Inc(Position);
  while At(Position) <> Quote do
  begin
    if Position > Length(Text) then
      Fail;
    if Text[Position] <> '\' then
    begin
      Result := Result + Text[Position];
      Inc(Position);
      Continue;
    end;
    Size := 0;
    case At(Position + 1) of
      'n': Result := Result + #10;
      'r': Result := Result + #13;
      't': Result := Result + #9;
      '\', '''', '"': Result := Result + Text[Position + 1];
      'x': Size := 2;
      'u': Size := 4;
      'U': Size := 8;
    else
      Fail;
    end;
    if Size > 0 then
    begin
      Code := StrToIntDef('$' + Copy(Text, Position + 2, Size), -1);
      if (Code < 0) or (Code > $10FFFF) or
          (Position + 1 + Size > Length(Text)) then
        Fail;
      { one byte, or one character as UTF-8 }
      if IsBytes or (Code < $80) then
        Result := Result + Chr(Code and $FF)
      else if Code < $800 then
        Result := Result + Chr($C0 or (Code shr 6)) +
          Chr($80 or (Code and $3F))
      else if Code < $10000 then
        Result := Result + Chr($E0 or (Code shr 12)) +
          Chr($80 or ((Code shr 6) and $3F)) + Chr($80 or (Code and $3F))
      else
        Result := Result + Chr($F0 or (Code shr 18)) +
          Chr($80 or ((Code shr 12) and $3F)) +
          Chr($80 or ((Code shr 6) and $3F)) + Chr($80 or (Code and $3F));
    end;
    Inc(Position, 2 + Size);
  end;
  Inc(Position);
end;

{ ---- Errors ---- }

constructor EMicroPythonExecError.CreateFrom(const AOutput: RawByteString;
  const AErrorText: string);
var
  Text: string;
  P: Integer;
begin
  Text := TrimRight(AErrorText);
  { the last line has the name and the message of the error }
  P := Length(Text);
  while (P > 0) and (Text[P] <> #10) do
    Dec(P);
  inherited Create(Copy(Text, P + 1, MaxInt));
  Output := AOutput;
  ErrorText := AErrorText;
end;

type
  TErrorCode = record
    Name: string;
    { on the board, and on this computer }
    Board, Here: Integer;
  end;

const
  { the numbers differ from system to system, so the name counts }
  ERROR_CODES: array[0..15] of TErrorCode = (
    (Name: 'EPERM'; Board: 1; Here: 1),
    (Name: 'ENOENT'; Board: 2; Here: 2),
    (Name: 'EIO'; Board: 5; Here: 5),
    (Name: 'EBADF'; Board: 9; Here: 9),
    (Name: 'EAGAIN'; Board: 11;
      Here: {$IFDEF UNIX}ESysEAGAIN{$ELSE}11{$ENDIF}),
    (Name: 'ENOMEM'; Board: 12; Here: 12),
    (Name: 'EACCES'; Board: 13; Here: 13),
    (Name: 'EBUSY'; Board: 16; Here: 16),
    (Name: 'EEXIST'; Board: 17; Here: 17),
    (Name: 'ENODEV'; Board: 19; Here: 19),
    (Name: 'ENOTDIR'; Board: 20; Here: 20),
    (Name: 'EISDIR'; Board: 21; Here: 21),
    (Name: 'EINVAL'; Board: 22; Here: 22),
    (Name: 'ENOSPC'; Board: 28; Here: 28),
    (Name: 'EROFS'; Board: 30; Here: 30),
    (Name: 'ENOTEMPTY'; Board: 39;
      Here: {$IFDEF UNIX}ESysENOTEMPTY{$ELSE}41{$ENDIF}));

{ _convert_filesystem_error: the error number for this computer, 0 if it is
  another error }
function ErrorNumber(const Error: EMicroPythonExecError): Integer;
var
  I, Number: Integer;
begin
  Result := 0;
  if Pos('OSError', Error.Message) <> 1 then
    Exit;
  { OSError: 2 is all that some boards say }
  Number := StrToIntDef(Copy(Error.Message, 10, MaxInt), 0);
  for I := 0 to High(ERROR_CODES) do
    if (ERROR_CODES[I].Board = Number) or
        (Pos(ERROR_CODES[I].Name, Error.Message) > 0) or
        (Pos('[Errno ' + IntToStr(ERROR_CODES[I].Board) + ']',
          Error.Message) > 0) then
      Exit(ERROR_CODES[I].Here);
end;

{ ---- Start and end ---- }

constructor TMicroPython.Create(const PortName: string; BaudRate: Integer;
  SoftReset: Boolean; const StartTimeout: Double);
var
  APort: TSerialBase;
  {$IFDEF WINDOWS}
  Info: TSerialPortInfo;
  Quirk: Boolean;
  {$ENDIF}
begin
  if Pos('://', PortName) > 0 then
    APort := SerialPort.SerialForUrl(PortName, BaudRate)
  else
  begin
    { two programs that talk to one prompt would only disturb each other }
    APort := TSerialPort.Create('', BaudRate, SerialPort.NO_TIMEOUT, True);
    try
      APort.Port := PortName;
      {$IFDEF WINDOWS}
      { The driver of the CP210x chip sets DTR and RTS one after the other
        when the port is opened first, and that restarts an ESP32. In this
        order it does not. }
      Quirk := False;
      for Info in SerialPort.ComPorts do
        if SameText(Info.Device, PortName) and (Info.Vid = $10C4) then
          Quirk := True;
      if Quirk then
      begin
        APort.Dtr := False;
        APort.Rts := False;
      end;
      {$ENDIF}
      APort.Open;
      {$IFDEF WINDOWS}
      if Quirk then
      begin
        APort.Dtr := True;
        APort.Rts := True;
      end;
      {$ENDIF}
    except
      APort.Free;
      raise;
    end;
  end;
  CreateOn(APort, True, SoftReset, StartTimeout);
end;

constructor TMicroPython.CreateOn(APort: TSerialBase; OwnsPort,
  SoftReset: Boolean; const StartTimeout: Double);
begin
  inherited Create;
  FPort := APort;
  FOwnsPort := OwnsPort;
  FUseRawPaste := True;
  FTimeout := 10;
  FPort.Timeout := SLICE;
  EnterRawRepl(SoftReset, StartTimeout);
end;

destructor TMicroPython.Destroy;
begin
  try
    if (FPort <> nil) and FPort.IsOpen then
    begin
      if FInRawRepl then
        ExitRawRepl;
      if FOwnsPort then
      begin
        { in this order, or an ESP32 would start anew }
        FPort.Rts := False;
        FPort.Dtr := False;
      end;
    end;
  except
    { the board may be gone, and a destructor must not raise }
    on ESerialError do ;
  end;
  if FOwnsPort then
    FPort.Free;
  inherited Destroy;
end;

{ ---- Reading ---- }

procedure TMicroPython.Collect;
var
  Got: RawByteString;
begin
  Got := FPort.ReadAll;
  FBuffer := FBuffer + Got;
end;

{ throws away what is there }
procedure TMicroPython.Drain;
begin
  repeat
    FBuffer := '';
    Collect;
  until FBuffer = '';
end;

function TMicroPython.ReadUntil(const Ending: RawByteString; const Limit,
  Overall: Double; out Data: RawByteString;
  const Output: TMicroPythonOutput): Boolean;
var
  Began, LastByte, Now_: Int64;
  Scanned, P, Take: Integer;
  Part, Got: RawByteString;
begin
  Data := '';
  Began := SerialPort.MonotonicNs;
  LastByte := Began;
  { up to here there is no Ending in FBuffer }
  Scanned := 0;
  while True do
  begin
    P := Pos(Ending, FBuffer, Scanned + 1);
    if P > 0 then
    begin
      Take := P + Length(Ending) - 1;
      Part := Copy(FBuffer, 1, Take);
      Delete(FBuffer, 1, Take);
      Data := Data + Part;
      if Assigned(Output) and (P > 1) then
        Output(Self, Copy(Part, 1, P - 1));
      Exit(True);
    end;
    if Assigned(Output) then
    begin
      { pass it on at once; this is only used with an Ending of one byte }
      if FBuffer <> '' then
        Output(Self, FBuffer);
      Data := Data + FBuffer;
      FBuffer := '';
    end
    else
    begin
      Scanned := Length(FBuffer) - Length(Ending) + 1;
      if Scanned < 0 then
        Scanned := 0;
    end;
    Got := FPort.ReadAll;
    if Got = '' then
      Got := FPort.Read(1);
    Now_ := SerialPort.MonotonicNs;
    if Got <> '' then
    begin
      LastByte := Now_;
      FBuffer := FBuffer + Got;
    end
    else if ((Limit >= 0) and ((Now_ - LastByte) / 1e9 >= Limit)) or
        ((Overall >= 0) and ((Now_ - Began) / 1e9 >= Overall)) then
    begin
      Data := Data + FBuffer;
      FBuffer := '';
      Exit(False);
    end;
  end;
end;

function TMicroPython.ReadBytes(Count: Integer): RawByteString;
var
  Began: Int64;
  Got: RawByteString;
begin
  Began := SerialPort.MonotonicNs;
  while Length(FBuffer) < Count do
  begin
    Got := FPort.Read(Count - Length(FBuffer));
    FBuffer := FBuffer + Got;
    if (Got = '') and ((SerialPort.MonotonicNs - Began) / 1e9 >= 10) then
      raise EMicroPythonError.Create('the board does not answer');
  end;
  Result := Copy(FBuffer, 1, Count);
  Delete(FBuffer, 1, Count);
end;

{ ---- The prompt ---- }

procedure TMicroPython.EnterRawRepl(SoftReset: Boolean;
  const Limit: Double);
var
  Began: Int64;
  Data: RawByteString;
  Tries: Integer;

  function Rest: Double;
  begin
    Result := Limit - (SerialPort.MonotonicNs - Began) / 1e9;
    if Result < 0 then
      Result := 0;
  end;

  function Shorter(const A, B: Double): Double;
  begin
    Result := A;
    if B < A then
      Result := B;
  end;

  procedure Fail;
  begin
    raise EMicroPythonError.Create('could not enter raw repl on ' +
      FPort.Port + ': is MicroPython on the board?');
  end;

begin
  FInRawRepl := False;
  Began := SerialPort.MonotonicNs;
  Tries := 0;
  repeat
    Inc(Tries);
    { stops a program that is running, and leaves a line half typed }
    FPort.Write(#13 + CTRL_C);
    Drain;
    FPort.Write(#13 + CTRL_A);
    if ReadUntil(BANNER, NO_TIMEOUT, Shorter(2, Rest), Data) then
      Break;
    if Rest = 0 then
      Fail;
  until False;
  if Tries > 1 then
  begin
    { the earlier tries may have come through late, each with a banner of its
      own. Once more, now that the board listens }
    while ReadUntil(BANNER, 0.2, 1, Data) do ;
    FPort.Write(#13 + CTRL_A);
    if not ReadUntil(BANNER, NO_TIMEOUT, Shorter(2, Rest), Data) then
      Fail;
  end;
  if SoftReset then
  begin
    if not ReadUntil('>', NO_TIMEOUT, Rest, Data) then
      Fail;
    FPort.Write(CTRL_D);
    { one after the other, for boot.py may print something in between }
    if not (ReadUntil(REBOOTED, NO_TIMEOUT, Rest, Data) and
        ReadUntil(BANNER, NO_TIMEOUT, Rest, Data)) then
      Fail;
  end;
  FInRawRepl := True;
end;

procedure TMicroPython.ExitRawRepl;
begin
  FPort.Write(#13 + CTRL_B);
  FInRawRepl := False;
end;

{ ---- Code ---- }

procedure TMicroPython.RawPasteWrite(const Code: RawByteString);
var
  Got, Data: RawByteString;
  Window, Room, Done, Count: Integer;
begin
  { the board says how many bytes it takes at once }
  Got := ReadBytes(2);
  Window := Ord(Got[1]) or (Ord(Got[2]) shl 8);
  Room := Window;
  Done := 0;
  while Done < Length(Code) do
  begin
    Collect;
    while (Room = 0) or (FBuffer <> '') do
    begin
      Got := ReadBytes(1);
      case Got[1] of
        { it is ready for more }
        #1: Inc(Room, Window);
        #4:
          begin
            { it does not want any more, because of an error in the code }
            FPort.Write(CTRL_D);
            Exit;
          end;
      else
        raise EMicroPythonError.CreateFmt(
          'unexpected read during raw paste: %d', [Ord(Got[1])]);
      end;
    end;
    Count := Length(Code) - Done;
    if Count > Room then
      Count := Room;
    FPort.Write(Copy(Code, Done + 1, Count));
    Dec(Room, Count);
    Inc(Done, Count);
  end;
  FPort.Write(CTRL_D);
  { the board has seen the end; before it there may be more #1 }
  if not ReadUntil(CTRL_D, 10, NO_TIMEOUT, Data) then
    raise EMicroPythonError.Create('could not complete raw paste');
end;

procedure TMicroPython.Start(const Code: string);
var
  Data, Answer: RawByteString;
  Done: Integer;
begin
  if not FInRawRepl then
    EnterRawRepl(False);
  if not ReadUntil('>', 10, NO_TIMEOUT, Data) then
    raise EMicroPythonError.Create('no prompt: could not enter raw repl');
  if FUseRawPaste then
  begin
    FPort.Write(CTRL_E + 'A' + CTRL_A);
    Answer := ReadBytes(2);
    if Answer = 'R'#1 then
    begin
      RawPasteWrite(Code);
      Exit;
    end;
    { R#0 means no; an older board does not know the question, and shows its
      prompt once more }
    if (Answer <> 'R'#0) and not ReadUntil('w REPL; CTRL-B to exit'#13#10'>',
        10, NO_TIMEOUT, Data) then
      raise EMicroPythonError.Create('could not enter raw repl');
    FUseRawPaste := False;
  end;
  { slowly, or the board could miss some of it }
  Done := 0;
  while Done < Length(Code) do
  begin
    FPort.Write(Copy(Code, Done + 1, 256));
    Inc(Done, 256);
    Sleep(10);
  end;
  FPort.Write(CTRL_D);
  Answer := ReadBytes(2);
  if Answer <> 'OK' then
    raise EMicroPythonError.Create('could not exec command (response: ' +
      QuoteBytes(Answer) + ')');
end;

procedure TMicroPython.Follow(out Output: RawByteString;
  out ErrorText: string);
var
  Data: RawByteString;
begin
  if not ReadUntil(CTRL_D, FTimeout, NO_TIMEOUT, Output, FOnOutput) then
    raise EMicroPythonError.Create(
      'timeout waiting for first EOF reception');
  SetLength(Output, Length(Output) - 1);
  if not ReadUntil(CTRL_D, FTimeout, NO_TIMEOUT, Data) then
    raise EMicroPythonError.Create(
      'timeout waiting for second EOF reception');
  ErrorText := Copy(Data, 1, Length(Data) - 1);
end;

procedure TMicroPython.ExecRaw(const Code: string;
  out Output: RawByteString; out ErrorText: string);
begin
  Start(Code);
  Follow(Output, ErrorText);
end;

function TMicroPython.Exec(const Code: string): RawByteString;
var
  ErrorText: string;
begin
  ExecRaw(Code, Result, ErrorText);
  if ErrorText <> '' then
    raise EMicroPythonExecError.CreateFrom(Result, ErrorText);
end;

procedure TMicroPython.Interrupt;
begin
  FPort.Write(CTRL_C);
end;

function TMicroPython.RunFile(const FileName: string): RawByteString;
var
  Stream: TFileStream;
  Code: string;
begin
  Stream := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
  try
    Code := '';
    SetLength(Code, Stream.Size);
    if Code <> '' then
      Stream.ReadBuffer(Code[1], Length(Code));
  finally
    Stream.Free;
  end;
  Result := Exec(Code);
end;

{ ---- Values ---- }

function TMicroPython.Eval(const Expression: string): string;
begin
  Result := Trim(Exec('print(repr(' + Expression + '))'));
end;

function TMicroPython.EvalInt(const Expression: string): Int64;
var
  Text: string;
begin
  Text := Eval(Expression);
  if not TryStrToInt64(Text, Result) then
    raise EPyValueError.Create('not an int: ' + Text);
end;

function TMicroPython.EvalFloat(const Expression: string): Double;
var
  Text: string;
  Code: Integer;
begin
  Text := Eval(Expression);
  { with a point, whatever the language of this computer is }
  Val(Text, Result, Code);
  if Code <> 0 then
    raise EPyValueError.Create('not a float: ' + Text);
end;

function TMicroPython.EvalBool(const Expression: string): Boolean;
begin
  Result := Eval('bool(' + Expression + ')') = 'True';
end;

function TMicroPython.EvalStr(const Expression: string): string;
var
  Text: string;
  Position: Integer;
begin
  Text := Eval(Expression);
  Position := 1;
  Result := ParseQuoted(Text, Position);
  if (Position <= Length(Text)) or not (Text[1] in ['''', '"']) then
    raise EPyValueError.Create('not a str: ' + Text);
end;

function TMicroPython.EvalBytes(const Expression: string): RawByteString;
var
  Text: string;
  Position: Integer;
begin
  Text := Eval(Expression);
  Position := 1;
  Result := ParseQuoted(Text, Position);
  if (Position <= Length(Text)) or (Text[1] <> 'b') then
    raise EPyValueError.Create('not bytes: ' + Text);
end;

function TMicroPython.Platform: string;
begin
  Exec('import sys');
  Result := EvalStr('sys.platform');
end;

{ ---- Files ---- }

function TMicroPython.FileExec(const Code, Path: string): RawByteString;
var
  Number: Integer;
begin
  try
    Result := Exec(Code);
  except
    on E: EMicroPythonExecError do
    begin
      Number := ErrorNumber(E);
      if Number = 0 then
        raise;
      raise PyErrors.PyOSError(Number, QuoteStr(Path));
    end;
  end;
end;

function TMicroPython.ListDir(const Path: string): TMicroPythonEntries;
var
  Text, Code, Where: string;
  P: Integer;

  function Number: Int64;
  begin
    Result := 0;
    while (P <= Length(Text)) and (Text[P] in ['0'..'9']) do
    begin
      Result := 10 * Result + Ord(Text[P]) - Ord('0');
      Inc(P);
    end;
    { one blank behind it }
    Inc(P);
  end;

var
  Entry: TMicroPythonEntry;
begin
  Where := '';
  if Path <> '' then
    Where := QuoteStr(Path);
  { a name, the mode and the size on each line. The micro:bit has listdir and
    size only, and no directories }
  Code := 'import os'#10 +
    'if hasattr(os,"ilistdir"):'#10 +
    ' for f in os.ilistdir(' + Where + '):'#10 +
    '  print(repr(f[0]),f[1],f[3] if len(f)>3 else 0)'#10 +
    'else:'#10 +
    ' for f in os.listdir(' + Where + '):'#10 +
    '  print(repr(f),32768,os.size(f))'#10;
  Text := FileExec(Code, Path);
  Result := nil;
  P := 1;
  while P <= Length(Text) do
  begin
    if Text[P] <= ' ' then
    begin
      Inc(P);
      Continue;
    end;
    Entry.Name := ParseQuoted(Text, P);
    Inc(P);
    Entry.IsDir := Number and $4000 <> 0;
    Entry.Size := Number;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Entry;
  end;
end;

function TMicroPython.Stat(const Path: string): TMicroPythonStat;
var
  Parts: TStringArray;
  Text: string;
begin
  Text := FileExec('import os'#10's=os.stat(' + QuoteStr(Path) + ')'#10 +
    'print(s[0],s[6],s[8])', Path);
  Parts := Trim(Text).Split([' ']);
  if Length(Parts) <> 3 then
    raise EMicroPythonError.Create('not an answer to stat: ' + Text);
  Result.Mode := StrToInt(Parts[0]);
  Result.Size := StrToInt64(Parts[1]);
  Result.ModifiedTime := StrToInt64(Parts[2]);
end;

function TMicroPython.Exists(const Path: string): Boolean;
begin
  try
    Stat(Path);
    Result := True;
  except
    on EPyOSError do
      Result := False;
  end;
end;

function TMicroPython.IsDir(const Path: string): Boolean;
begin
  try
    Result := Stat(Path).Mode and $4000 <> 0;
  except
    { what is not there is no directory }
    on EPyOSError do
      Result := False;
  end;
end;

function TMicroPython.ReadFile(const Path: string; ChunkSize: Integer):
  RawByteString;
var
  Text, Chunk: string;
  Position: Integer;
begin
  Result := '';
  FileExec('f=open(' + QuoteStr(Path) + ',''rb'')'#10'r=f.read', Path);
  repeat
    Text := FileExec('print(repr(r(' + IntToStr(ChunkSize) + ')))', Path);
    Position := 1;
    Chunk := ParseQuoted(Text, Position);
    Result := Result + Chunk;
  until Chunk = '';
  FileExec('f.close()', Path);
end;

procedure TMicroPython.WriteFile(const Path: string;
  const Data: RawByteString; ChunkSize: Integer);
var
  Done: Integer;
begin
  if ChunkSize < 1 then
    raise EPyValueError.Create('ChunkSize must be 1 or more');
  FileExec('f=open(' + QuoteStr(Path) + ',''wb'')'#10'w=f.write', Path);
  Done := 0;
  while Done < Length(Data) do
  begin
    FileExec('w(' + QuoteBytes(Copy(Data, Done + 1, ChunkSize)) + ')', Path);
    Inc(Done, ChunkSize);
  end;
  FileExec('f.close()', Path);
end;

procedure TMicroPython.MkDir(const Path: string);
begin
  FileExec('import os'#10'os.mkdir(' + QuoteStr(Path) + ')', Path);
end;

procedure TMicroPython.RmDir(const Path: string);
begin
  FileExec('import os'#10'os.rmdir(' + QuoteStr(Path) + ')', Path);
end;

procedure TMicroPython.Remove(const Path: string);
begin
  FileExec('import os'#10'os.remove(' + QuoteStr(Path) + ')', Path);
end;

procedure TMicroPython.Rename(const OldPath, NewPath: string);
begin
  FileExec('import os'#10'os.rename(' + QuoteStr(OldPath) + ',' +
    QuoteStr(NewPath) + ')', OldPath);
end;

procedure TMicroPython.Touch(const Path: string);
begin
  FileExec('f=open(' + QuoteStr(Path) + ',''a'')'#10'f.close()', Path);
end;

end.
