unit SerialReplay;

{ SerialReplay - writes down a talk over a serial port, and plays it again
  without the device (original code).

    once, with the board:
    Port := TSerialRecorder.CreateFor(TSerialPort.Create('/dev/ttyACM0', 57600));
    ...
    Script := TSerialRecorder(Port).Script;

    later, in a test:
    Port := TSerialReplay.CreateScript(Script);

  A script has one line for each piece of the talk: '>' and the bytes that
  were written, or '<' and the bytes that were read, in hexadecimal.

    > f9
    < f90205

  TSerialReplay gives the bytes of a '<' line as soon as everything before
  it was written, and raises ESerialReplay if the program writes anything
  else than in the recording. Done tells whether the talk is over. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, SerialPort;

type
  ESerialReplay = class(ESerialError);

  TSerialReplay = class(TSerialBase)
  private
    FScript: string;
    { where the next line begins }
    FPosition: Integer;
    { bytes that must be written next, and bytes that may be read now }
    FExpected, FIncoming: RawByteString;
    procedure Advance;
  protected
    procedure DoOpen; override;
    procedure DoClose; override;
    function DoRead(Count: Integer): RawByteString; override;
    function DoWrite(const Data: RawByteString): Integer; override;
    function DoInWaiting: Integer; override;
    procedure DoResetInput; override;
  public
    constructor CreateScript(const AScript: string;
      const ATimeout: Double = 1);
    { everything was written and read }
    function Done: Boolean;
  end;

  { stands before another port, which it owns, and passes everything on }
  TSerialRecorder = class(TSerialBase)
  private
    FTarget: TSerialBase;
    FScript: string;
    { of the last line }
    FMark: Char;
    procedure Note(Mark: Char; const Data: RawByteString);
  protected
    procedure DoOpen; override;
    procedure DoClose; override;
    procedure DoConfigure; override;
    function DoRead(Count: Integer): RawByteString; override;
    function DoWrite(const Data: RawByteString): Integer; override;
    function DoInWaiting: Integer; override;
    procedure DoFlush; override;
    procedure DoResetInput; override;
    procedure DoSetRts; override;
    procedure DoSetDtr; override;
  public
    constructor CreateFor(ATarget: TSerialBase);
    destructor Destroy; override;
    property Script: string read FScript;
  end;

{ bytes as hexadecimal digits, and back; blanks between them do not matter }
function BytesToHex(const Data: RawByteString): string;
function HexToBytes(const Hex: string): RawByteString;

implementation

function BytesToHex(const Data: RawByteString): string;
var
  C: Char;
begin
  Result := '';
  for C in Data do
    Result := Result + LowerCase(IntToHex(Ord(C), 2));
end;

function HexToBytes(const Hex: string): RawByteString;
var
  Digits: string;
  I, Value: Integer;
begin
  Digits := StringReplace(Hex, ' ', '', [rfReplaceAll]);
  if Odd(Length(Digits)) then
    raise ESerialReplay.Create('an odd number of digits: ' + Hex);
  Result := '';
  SetLength(Result, Length(Digits) div 2);
  for I := 1 to Length(Result) do
  begin
    Value := StrToIntDef('$' + Copy(Digits, 2 * I - 1, 2), -1);
    if Value < 0 then
      raise ESerialReplay.Create('not hexadecimal: ' + Hex);
    Result[I] := Chr(Value);
  end;
end;

{ ---- TSerialReplay ---- }

constructor TSerialReplay.CreateScript(const AScript: string;
  const ATimeout: Double);
begin
  { without a name, so that the port is not opened before the script is
    there }
  inherited Create('', 115200, ATimeout);
  FScript := AScript;
  FPosition := 1;
  Port := 'replay';
  Open;
end;

procedure TSerialReplay.DoOpen;
begin
  Advance;
end;

procedure TSerialReplay.DoClose;
begin
end;

{ goes on in the script as far as the program may see: up to bytes that it
  has to write first }
procedure TSerialReplay.Advance;
var
  Stop: Integer;
  Line: string;
begin
  while (FExpected = '') and (FPosition <= Length(FScript)) do
  begin
    Stop := FPosition;
    while (Stop <= Length(FScript)) and (FScript[Stop] <> #10) do
      Inc(Stop);
    Line := Trim(Copy(FScript, FPosition, Stop - FPosition));
    FPosition := Stop + 1;
    if Line = '' then
      Continue;
    case Line[1] of
      '>': FExpected := HexToBytes(Copy(Line, 2, MaxInt));
      '<': FIncoming := FIncoming + HexToBytes(Copy(Line, 2, MaxInt));
      { a remark }
      '#': ;
    else
      raise ESerialReplay.Create('not a line of a script: ' + Line);
    end;
  end;
end;

function TSerialReplay.DoRead(Count: Integer): RawByteString;
begin
  { there is nobody to wait for: what is not there now will not come }
  Result := Copy(FIncoming, 1, Count);
  Delete(FIncoming, 1, Length(Result));
end;

function TSerialReplay.DoWrite(const Data: RawByteString): Integer;
var
  Rest: RawByteString;
  Count: Integer;
begin
  Rest := Data;
  while Rest <> '' do
  begin
    if FExpected = '' then
      raise ESerialReplay.Create('nothing more should be written, but there ' +
        'was: ' + BytesToHex(Rest));
    Count := Length(Rest);
    if Count > Length(FExpected) then
      Count := Length(FExpected);
    if Copy(Rest, 1, Count) <> Copy(FExpected, 1, Count) then
      raise ESerialReplay.Create('written: ' + BytesToHex(Rest) +
        ', but expected: ' + BytesToHex(FExpected));
    Delete(Rest, 1, Count);
    Delete(FExpected, 1, Count);
    Advance;
  end;
  Result := Length(Data);
end;

function TSerialReplay.DoInWaiting: Integer;
begin
  Result := Length(FIncoming);
end;

procedure TSerialReplay.DoResetInput;
begin
  FIncoming := '';
end;

function TSerialReplay.Done: Boolean;
begin
  Result := (FExpected = '') and (FIncoming = '') and
    (FPosition > Length(FScript));
end;

{ ---- TSerialRecorder ---- }

constructor TSerialRecorder.CreateFor(ATarget: TSerialBase);
begin
  inherited Create('', ATarget.BaudRate, ATarget.Timeout);
  FTarget := ATarget;
  Port := ATarget.Port;
  Open;
end;

destructor TSerialRecorder.Destroy;
begin
  inherited Destroy;
  FTarget.Free;
end;

procedure TSerialRecorder.Note(Mark: Char; const Data: RawByteString);
begin
  if Data = '' then
    Exit;
  { how the bytes were cut into pieces is chance, so what follows in the same
    direction goes to the same line }
  if Mark = FMark then
    SetLength(FScript, Length(FScript) - 1)
  else
    FScript := FScript + Mark;
  FScript := FScript + ' ' + BytesToHex(Data) + #10;
  FMark := Mark;
end;

procedure TSerialRecorder.DoOpen;
begin
  if not FTarget.IsOpen then
    FTarget.Open;
end;

procedure TSerialRecorder.DoClose;
begin
  FTarget.Close;
end;

procedure TSerialRecorder.DoConfigure;
begin
  FTarget.ApplySettings(GetSettings);
end;

function TSerialRecorder.DoRead(Count: Integer): RawByteString;
begin
  Result := FTarget.Read(Count);
  Note('<', Result);
end;

function TSerialRecorder.DoWrite(const Data: RawByteString): Integer;
begin
  Result := FTarget.Write(Data);
  Note('>', Data);
end;

function TSerialRecorder.DoInWaiting: Integer;
begin
  Result := FTarget.InWaiting;
end;

procedure TSerialRecorder.DoFlush;
begin
  FTarget.Flush;
end;

procedure TSerialRecorder.DoResetInput;
begin
  { read, so that these bytes are written down as well }
  if FTarget.InWaiting > 0 then
    Note('<', FTarget.ReadAll);
end;

procedure TSerialRecorder.DoSetRts;
begin
  FTarget.Rts := Rts;
end;

procedure TSerialRecorder.DoSetDtr;
begin
  FTarget.Dtr := Dtr;
end;

end.
