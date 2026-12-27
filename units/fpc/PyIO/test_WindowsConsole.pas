program test_WindowsConsole;

{ TWindowsConsoleIO of PyIO, after Lib/test/test_winconsoleio.py. The keys
  are put into the console as if a user typed them. On other systems there
  is nothing to test. }

{$mode objfpc}{$H+}

uses
  {$IFDEF WINDOWS}
  Windows, SysUtils, PyTypes, PyErrors, PyIO,
  {$ENDIF}
  TestKit;

{$IFDEF WINDOWS}
type
  TKey = record
    Kind: Word;
    Down: LongBool;
    Count, Code, Scan: Word;
    Letter: WideChar;
    State: DWORD;
  end;

function WriteConsoleInputW(H: THandle; Keys: Pointer; Count: DWORD;
  Done: PDWORD): LongBool; stdcall; external 'kernel32.dll';
function ReadConsoleOutputCharacterW(H: THandle; Text: PWideChar;
  Count, Place: DWORD; Done: PDWORD): LongBool; stdcall;
  external 'kernel32.dll';

{ _testconsole.write_input; the end of a line is the key Enter, for which
  the console gives two characters }
procedure TypeKeys(Con: TWindowsConsoleIO; const Text: UnicodeString);
var
  Keys: array of TKey;
  I: Integer;
  Done: DWORD;
begin
  Keys := nil;
  SetLength(Keys, Length(Text));
  FillChar(Keys[0], Length(Keys) * SizeOf(TKey), 0);
  for I := 0 to High(Keys) do
  begin
    Keys[I].Kind := KEY_EVENT;
    Keys[I].Down := True;
    Keys[I].Count := 1;
    Keys[I].Letter := Text[I + 1];
    if Text[I + 1] = #13 then
      Keys[I].Code := VK_RETURN;
  end;
  Done := 0;
  TestKit.Check(WriteConsoleInputW(THandle(Con.Fileno), @Keys[0],
    Length(Keys), @Done) and (Done = DWORD(Length(Keys))), 'keys typed');
end;

function StrOf(const B: TByteArray): RawByteString;
begin
  Result := '';
  if Length(B) > 0 then
    SetString(Result, PAnsiChar(@B[0]), Length(B));
end;

function Hex(const S: RawByteString): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    Result := Result + IntToHex(Ord(S[I]), 2);
end;

{ the error of a constructor }
function OpenError(const Name, Mode: string; CloseFd: Boolean = True):
  string;
begin
  Result := 'none';
  try
    TWindowsConsoleIO.Create(Name, Mode, CloseFd).Free;
  except
    on E: EPyError do
      Result := E.PyName + ': ' + E.Message;
  end;
end;

procedure TestOpen;
var
  F: TWindowsConsoleIO;
  Raw: TIOBase;
  Name, Msg: string;
  H: THandle;
begin
  Msg := '';
  try
    TWindowsConsoleIO.CreateFd(-1).Free;
  except
    on E: EPyValueError do
      Msg := E.Message;
  end;
  TestKit.CheckStr('negative file descriptor', Msg, 'descriptor -1');
  TestKit.CheckStr('ValueError: Cannot open console output buffer for ' +
    'reading', OpenError(ParamStr(0), 'r'), 'no console');
  TestKit.CheckStr('ValueError: Must have exactly one of read or write ' +
    'mode', OpenError('CON', 'rw'), 'two modes');
  TestKit.CheckStr('ValueError: Must have exactly one of read or write ' +
    'mode', OpenError('CON', 'ab'), 'no mode');
  TestKit.CheckStr('ValueError: invalid mode: q', OpenError('CON', 'q'),
    'an unknown letter');
  TestKit.CheckStr('ValueError: Cannot use closefd=False with file name',
    OpenError('CON', 'r', False), 'closefd');
  TestKit.CheckStr('ValueError: Cannot open console input buffer for ' +
    'writing', OpenError('CONIN$', 'w'), 'writing to the keyboard');
  TestKit.CheckStr('ValueError: Cannot open console output buffer for ' +
    'reading', OpenError('conout$', 'r'), 'reading from the screen');

  F := TWindowsConsoleIO.Create('CON');
  TestKit.Check(F.Readable and not F.Writable and F.IsATTY and
    not F.Seekable, 'CON is for reading');
  TestKit.CheckStr('<_io._WindowsConsoleIO mode=''rb'' closefd=True>',
    F.Repr, 'repr');
  Name := '';
  Msg := '';
  try
    F.WriteStr('x');
  except
    on E: EPyUnsupportedOperation do
      Msg := E.Message;
  end;
  TestKit.CheckStr('Console buffer does not support writing', Msg,
    'write without the mode');
  F.Close;
  F.Close;
  TestKit.CheckStr('<_io._WindowsConsoleIO [closed]>', F.Repr, 'closed');
  Msg := '';
  try
    F.Readable;
  except
    on E: EPyValueError do
      Msg := E.Message;
  end;
  TestKit.CheckStr('I/O operation on closed file', Msg, 'closed file');
  F.Free;

  F := TWindowsConsoleIO.Create('CONOUT$', 'w');
  TestKit.Check(F.Writable and not F.Readable, 'CONOUT$ is for writing');
  Msg := '';
  try
    F.Read(1);
  except
    on E: EPyUnsupportedOperation do
      Msg := E.Message;
  end;
  TestKit.CheckStr('Console buffer does not support reading', Msg,
    'read without the mode');
  { a descriptor stays open }
  H := THandle(F.Fileno);
  Raw := PyIO.IoOpenFd(PtrInt(H), 'wb', 0);
  TestKit.CheckStr('<_io._WindowsConsoleIO mode=''wb'' closefd=False>',
    Raw.Repr, 'open() with a descriptor');
  Raw.Free;
  TestKit.CheckInt(1, F.WriteStr(#10), 'still open');
  F.Free;

  Raw := PyIO.IoOpen('\\.\conin$', 'rb', 0);
  TestKit.CheckStr('_io._WindowsConsoleIO', Raw.PyClass, 'a device name');
  Raw.Free;
  Raw := PyIO.IoOpen('//?/conout$', 'wb', 0);
  TestKit.CheckStr('_io._WindowsConsoleIO', Raw.PyClass, 'another one');
  Raw.Free;
  Raw := PyIO.IoOpen('CONOUT$', 'w', -1, 'latin-1');
  TestKit.Check((Raw as TTextIOWrapper).Encoding = 'utf-8',
    'text is always UTF-8');
  Raw.Free;
  Raw := PyIO.IoOpen(ParamStr(0), 'rb', 0);
  TestKit.CheckStr('_io.FileIO', Raw.PyClass, 'an ordinary file');
  Raw.Free;
end;

procedure TestWrite;
const
  Starts: array[0..3] of RawByteString = ('', 'abc',
    #$C2#$A7#$E2#$98#$83#$F0#$9F#$90#$8D,
    #$FF#$FF#$FF#$FF#$FF#$FF#$FF#$FF#$FF#$FF);
  Ends: array[0..2] of RawByteString = (#$C2#$A7, #$E2#$98#$83,
    #$F0#$9F#$90#$8D);
var
  F: TWindowsConsoleIO;
  I, K, N: Integer;
  Data: RawByteString;
  Info: TConsoleScreenBufferInfo;
  Place, Done: DWORD;
  Shown: array[0..7] of WideChar;
begin
  F := TWindowsConsoleIO.Create('CONOUT$', 'w');
  TestKit.CheckInt(0, F.WriteStr(''), 'nothing');
  for I := 0 to High(Starts) do
    for K := 0 to High(Ends) do
    begin
      Data := Starts[I] + Ends[K];
      TestKit.CheckInt(Length(Data), F.WriteStr(Data), 'a character');
      for N := 1 to Length(Ends[K]) - 1 do
      begin
        Data := Starts[I] + Copy(Ends[K], 1, N);
        { half a character waits for the rest }
        TestKit.CheckInt(Length(Starts[I]), F.WriteStr(Data),
          'an incomplete character');
        TestKit.CheckInt(Length(Data) + 1, F.WriteStr(Data + 'z'),
          'a wrong character');
        TestKit.CheckInt(Length(Data) + 1, F.WriteStr(Data + #$FF),
          'a wrong byte');
      end;
    end;
  { at most 16383 characters at once }
  Data := StringOfChar('x', 20000);
  N := F.WriteStr(Data);
  TestKit.Check((N > 0) and (N <= 16383), 'a long text in parts');
  F.WriteStr(#13#10);
  { what the console shows }
  TestKit.Check(GetConsoleScreenBufferInfo(THandle(F.Fileno), Info),
    'the cursor');
  F.WriteStr('a'#$C2#$A7'b');
  Place := DWORD(Word(Info.dwCursorPosition.X)) or
    (DWORD(Word(Info.dwCursorPosition.Y)) shl 16);
  FillChar(Shown, SizeOf(Shown), 0);
  Done := 0;
  if ReadConsoleOutputCharacterW(THandle(F.Fileno), @Shown[0], 3, Place,
    @Done) then
    TestKit.CheckStr('97 167 98', Format('%d %d %d', [Ord(Shown[0]),
      Ord(Shown[1]), Ord(Shown[2])]), 'on the screen');
  F.WriteStr(#13#10);
  F.Free;
end;

procedure TestRead;
const
  Source: UnicodeString = #$03FC#$045E#$0422#$03BB#$0424#$0419#13;
var
  F: TIOBase;
  Raw: TWindowsConsoleIO;
  N: Integer;
  Want, Got: RawByteString;
  Text: TTextIOWrapper;
begin
  { fewer bytes than a character has }
  Want := UTF8Encode(Source + WideChar(#10));
  for N := 1 to 15 do
  begin
    F := PyIO.IoOpen('CONIN$', 'rb', 0);
    Raw := F as TWindowsConsoleIO;
    TypeKeys(Raw, Source);
    Got := '';
    while Copy(Got, Length(Got), 1) <> #10 do
      Got := Got + StrOf(Raw.Read(N));
    TestKit.CheckStr(Hex(Want), Hex(Got), 'read ' + IntToStr(N));
    F.Free;
  end;
  { Ctrl-Z }
  Raw := TWindowsConsoleIO.Create('CONIN$');
  TypeKeys(Raw, #$C4#$1A#13);
  TestKit.CheckStr('C3', Hex(StrOf(Raw.Read(1))), 'half of a character');
  TestKit.CheckStr('84', Hex(StrOf(Raw.ReadAll)), 'the rest until Ctrl-Z');
  Raw.Free;
  { as text }
  Text := PyIO.OpenText('CONIN$');
  Raw := TWindowsConsoleIO.Create('CONIN$');
  TypeKeys(Raw, 'A'#$034F'B x'#13);
  TestKit.CheckStr('41CD8F4220780A', Hex(Text.ReadLine), 'a line of text');
  Raw.Free;
  Text.Free;
end;

procedure TestAll;
var
  H: THandle;
begin
  { a program that is started without a console makes one }
  H := CreateFileW('CONOUT$', GENERIC_READ or GENERIC_WRITE,
    FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, 0, 0);
  if H <> INVALID_HANDLE_VALUE then
    CloseHandle(H)
  else if not AllocConsole then
  begin
    WriteLn('no console here');
    Exit;
  end;
  TestOpen;
  TestWrite;
  TestRead;
end;
{$ENDIF}

begin
  {$IFDEF WINDOWS}
  TestAll;
  {$ENDIF}
  Halt(TestKit.TestFinish);
end.
