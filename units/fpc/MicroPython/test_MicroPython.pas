program test_MicroPython;

{ Test of MicroPython. board.txt is a talk with a real MicroPython 1.22.1,
  the unix port with the prompt for devices built in (see README.md in this
  directory). TalkBoard plays it again, and every byte that is written must be
  the same as then.

  To record it once more, with a board that has a file system:
  test_MicroPython record PORT

  The rest are talks made by hand: a board without raw paste, the old
  MicroPython of the micro:bit, and a board that starts slowly. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyErrors, TestKit, SerialPort, SerialReplay,
  MicroPython;

type
  TNotes = class
    Text: string;
    procedure Take(Sender: TObject; const Data: RawByteString);
  end;

procedure TNotes.Take(Sender: TObject; const Data: RawByteString);
begin
  Text := Text + Data;
end;

type
  TStep = (stValue, stOwn, stSyntax, stMissing, stExists, stNotEmpty,
    stNotInt, stNotFloat, stNotStr, stNotBytes);

function StepError(Board: TMicroPython; Step: TStep): string;
begin
  Result := 'no error';
  try
    case Step of
      stValue: Board.Exec('print(5)'#10'int("x")');
      stOwn: Board.Exec('raise OSError(5, "mine")');
      stSyntax: Board.Exec('a b');
      stMissing: Board.ReadFile('no-file');
      stExists: Board.MkDir('box');
      stNotEmpty: Board.RmDir('box');
      stNotInt: Board.EvalInt('"1"');
      stNotFloat: Board.EvalFloat('None');
      stNotStr: Board.EvalStr('b"1"');
      stNotBytes: Board.EvalBytes('"1"');
    end;
  except
    on E: EPyOSError do
      { the text comes from this computer }
      Result := E.ClassName + ': ' + E.Filename;
    on E: Exception do
      Result := E.ClassName + ': ' + E.Message;
  end;
end;

procedure TalkBoard(Port: TSerialBase);
const
  WANTED: array[TStep] of string = (
    'EMicroPythonExecError: ValueError: invalid syntax for integer with ' +
      'base 10: ''x''',
    'EMicroPythonExecError: OSError: [Errno 5] EIO: mine',
    'EMicroPythonExecError: SyntaxError: invalid syntax',
    'EPyFileNotFoundError: ''no-file''',
    'EPyFileExistsError: ''box''',
    'EPyOSError: ''box''',
    'EPyValueError: not an int: ''1''',
    'EPyValueError: not a float: None',
    'EPyValueError: not a str: b''1''',
    'EPyValueError: not bytes: ''1''');
var
  Board: TMicroPython;
  Data: RawByteString;
  Text, ErrorText: string;
  Entries: TMicroPythonEntries;
  I: Integer;
  Notes: TNotes;
  Step: TStep;
begin
  Board := TMicroPython.CreateOn(Port, False);
  TestKit.CheckBool(True, Board.InRawRepl, 'raw REPL');
  TestKit.CheckStr('hello'#13#10, Board.Exec('print("hello")'), 'Exec');
  TestKit.CheckStr('', Board.Exec(''), 'nothing to do');
  { memory stays from call to call }
  Board.Exec('def twice(x):'#10' return 2 * x'#10'big = 1 << 40');
  TestKit.CheckInt64(2199023255552, Board.EvalInt('twice(big)'), 'EvalInt');
  TestKit.CheckNear(-0.75, Board.EvalFloat('twice(-0.375)'), 'EvalFloat');
  TestKit.CheckNear(1e30, Board.EvalFloat('1e30'), 'a large number', 1e24);
  TestKit.CheckBool(True, Board.EvalBool('[0]'), 'EvalBool');
  TestKit.CheckBool(False, Board.EvalBool('[]'), 'EvalBool');
  Text := 'a''b"c\d'#9#10#13#1#127'gr'#195#188#195#159'e '#226#130#172 +
    #240#159#152#128;
  TestKit.CheckStr(Text, Board.EvalStr(MicroPython.QuoteStr(Text)),
    'EvalStr');
  Data := '';
  for I := 0 to 255 do
    Data := Data + Chr(I);
  TestKit.CheckStr(Data, Board.EvalBytes(MicroPython.QuoteBytes(Data)),
    'EvalBytes');
  TestKit.CheckStr(#1#2, Board.EvalBytes('bytearray(b"\x01\x02")'),
    'bytearray');
  TestKit.CheckStr('[1, ''x'']', Board.Eval('[1, "x"]'), 'Eval');

  { more code than the board takes at once }
  Text := '';
  for I := 1 to 200 do
    Text := Text + 'n = ' + IntToStr(I) + #10;
  Board.Exec(Text);
  TestKit.CheckInt64(200, Board.EvalInt('n'), 'long code');

  { an error keeps what was printed, and the board goes on }
  Board.ExecRaw('print(5)'#10'int("x")', Data, ErrorText);
  TestKit.CheckStr('5'#13#10, Data, 'output before the error');
  TestKit.CheckStr('Traceback (most recent call last):'#13#10 +
    '  File "<stdin>", line 2, in <module>'#13#10 +
    'ValueError: invalid syntax for integer with base 10: ''x'''#13#10, ErrorText,
    'traceback');

  { files }
  TestKit.CheckInt(0, Length(Board.ListDir), 'an empty board');
  Board.MkDir('box');
  Data := '';
  for I := 0 to 599 do
    Data := Data + Chr(I and $FF);
  Board.WriteFile('box/data.bin', Data);
  TestKit.CheckStr(Data, Board.ReadFile('box/data.bin'), 'ReadFile');
  Board.WriteFile('main.py', '');
  TestKit.CheckStr('', Board.ReadFile('main.py'), 'an empty file');
  TestKit.CheckInt64(600, Board.Stat('box/data.bin').Size, 'Stat');
  TestKit.CheckBool(True, Board.IsDir('box'), 'IsDir');
  TestKit.CheckBool(False, Board.IsDir('main.py'), 'a file');
  TestKit.CheckBool(False, Board.IsDir('nothing'), 'nothing');
  TestKit.CheckBool(False, Board.Exists('nothing'), 'Exists');
  Board.Rename('main.py', 'it''s.py');
  TestKit.CheckBool(True, Board.Exists('it''s.py'), 'after Rename');
  Entries := Board.ListDir;
  TestKit.CheckInt(2, Length(Entries), 'ListDir');
  { in the order that the board has them }
  I := Ord(Entries[1].Name = 'box');
  TestKit.CheckStr('box', Entries[I].Name, 'name');
  TestKit.CheckBool(True, Entries[I].IsDir, 'a directory');
  TestKit.CheckStr('it''s.py', Entries[1 - I].Name, 'the other name');
  TestKit.CheckBool(False, Entries[1 - I].IsDir, 'a file');

  for Step := Low(TStep) to High(TStep) do
    TestKit.CheckStr(WANTED[Step], StepError(Board, Step), 'error');

  Board.Remove('box/data.bin');
  Board.RmDir('box');
  Board.Remove('it''s.py');
  Board.Touch('t');
  TestKit.CheckBool(True, Board.Exists('t'), 'Touch');
  Board.Remove('t');

  { the output while the code runs, and the end of code that has none }
  Notes := TNotes.Create;
  Board.OnOutput := @Notes.Take;
  Board.Start('n = 0'#10'print("on")'#10'while True: n += 1');
  Sleep(200);
  Board.Interrupt;
  Board.Follow(Data, ErrorText);
  TestKit.CheckStr('on'#13#10, Notes.Text, 'OnOutput');
  TestKit.CheckStr('on'#13#10, Data, 'the output once more');
  TestKit.CheckBool(True, Pos('KeyboardInterrupt', ErrorText) > 0,
    'Interrupt');
  Board.OnOutput := nil;
  Notes.Free;

  { a new start forgets everything }
  Board.EnterRawRepl;
  TestKit.CheckBool(False, Board.EvalBool('"big" in globals()'),
    'after a soft reset');
  Board.Free;
end;

procedure RecordBoard(const PortName: string);
var
  Port: TSerialRecorder;
  Text: TextFile;
begin
  Port := TSerialRecorder.CreateFor(TSerialPort.Create(PortName, 115200));
  TalkBoard(Port);
  AssignFile(Text, 'board.txt');
  Rewrite(Text);
  WriteLn(Text, '# MicroPython 1.22.1, unix port with the device prompt');
  Write(Text, Port.Script);
  CloseFile(Text);
  Port.Free;
end;

procedure ReplayBoard;
var
  Port: TSerialReplay;
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  Lines.LoadFromFile('board.txt');
  Port := TSerialReplay.CreateScript(Lines.Text);
  Lines.Free;
  TalkBoard(Port);
  TestKit.CheckBool(True, Port.Done, 'nothing left');
  Port.Free;
end;

{ ---- Talks made by hand ---- }

{ lines for a script }
function Says(const Text: RawByteString): string;
begin
  Result := '< ' + SerialReplay.BytesToHex(Text) + #10;
end;

function Hears(const Text: RawByteString): string;
begin
  Result := '> ' + SerialReplay.BytesToHex(Text) + #10;
end;

const
  BANNER = 'raw REPL; CTRL-B to exit'#13#10;

{ from version 1.9 on the micro:bit: no raw paste, no soft reset asked for }
procedure TestOld;
var
  Port: TSerialReplay;
  Board: TMicroPython;
  Entries: TMicroPythonEntries;
begin
  Port := TSerialReplay.CreateScript(
    Hears(#13#3) + Says(#13#10'KeyboardInterrupt'#13#10'>>> ') +
    Hears(#13#1) + Says(#13#10 + BANNER + '>') +
    { it does not know raw paste: the A is a line of code, and the second
      #1 begins anew }
    Hears(#5'A'#1) + Says(BANNER + '>') +
    Hears('import os'#10'if hasattr(os,"ilistdir"):'#10 +
      ' for f in os.ilistdir():'#10 +
      '  print(repr(f[0]),f[1],f[3] if len(f)>3 else 0)'#10'else:'#10 +
      ' for f in os.listdir():'#10 +
      '  print(repr(f),32768,os.size(f))'#10#4) +
    Says('OK''main.py'' 32768 123'#13#10'"it''s" 32768 0'#13#10#4#4'>') +
    { and it is not asked again }
    Hears('print(repr(1))'#4) + Says('OK1'#13#10#4#4'>') +
    Hears('import os'#10'os.remove(''x'')'#4) +
    Says('OK'#4'Traceback (most recent call last):'#13#10 +
      'OSError: 2'#13#10#4'>') +
    Hears(#13#2));
  Board := TMicroPython.CreateOn(Port, False, False);
  Entries := Board.ListDir;
  TestKit.CheckInt(2, Length(Entries), 'two files');
  TestKit.CheckStr('main.py', Entries[0].Name, 'name');
  TestKit.CheckInt64(123, Entries[0].Size, 'size');
  TestKit.CheckBool(False, Entries[0].IsDir, 'a file');
  TestKit.CheckStr('it''s', Entries[1].Name, 'the other name');
  TestKit.CheckInt64(1, Board.EvalInt('1'), 'EvalInt');
  try
    Board.Remove('x');
    TestKit.Check(False, 'a number for the error');
  except
    on E: EPyFileNotFoundError do
      TestKit.CheckStr('''x''', E.Filename, 'a number for the error');
  end;
  Board.Free;
  TestKit.CheckBool(True, Port.Done, 'nothing left');
  Port.Free;
end;

{ the board starts when the port is opened and misses the first question;
  and raw paste stops at an error, or is not there }
procedure TestSlow;
var
  Port: TSerialReplay;
  Board: TMicroPython;
  Output: RawByteString;
  ErrorText: string;
begin
  Port := TSerialReplay.CreateScript(
    Hears(#13#3#13#1) + Says('rst:0x1 (POWERON_RESET)'#13#10) +
    Hears(#13#3#13#1) + Says(BANNER + '>') +
    Hears(#13#1) + Says(BANNER + '>') +
    Hears(#4) + Says('OK'#13#10'MPY: soft reboot'#13#10'from boot.py'#13#10 +
      BANNER + '>') +
    { four bytes at once, and it stops after the first eight }
    Hears(#5'A'#1) + Says('R'#1#4#0) + Hears('x = ') + Says(#1) +
    Hears(')))'#10) + Says(#4) + Hears(#4) +
    Says(#4'SyntaxError: invalid syntax'#13#10#4'>') +
    Hears(#5'A'#1) + Says('R'#0) + Hears('pass'#4) + Says('OK'#4#4'>') +
    Hears(#13#2));
  Board := TMicroPython.CreateOn(Port, False);
  Board.ExecRaw('x = )))'#10'y = 1'#10, Output, ErrorText);
  TestKit.CheckStr('SyntaxError: invalid syntax'#13#10, ErrorText,
    'raw paste stops');
  TestKit.CheckStr('', Board.Exec('pass'), 'no raw paste');
  Board.Free;
  TestKit.CheckBool(True, Port.Done, 'nothing left');
  Port.Free;
end;

procedure TestSilent;
var
  Port: TSerialReplay;
  Board: TMicroPython;
  Text: string;
begin
  Port := TSerialReplay.CreateScript(Hears(#13#3) + Hears(#13#1) +
    Says(BANNER + '>') + Hears(#13#3) + Hears(#13#1));
  Board := TMicroPython.CreateOn(Port, False, False);
  Text := 'no error';
  try
    Board.EnterRawRepl(False, 0.1);
  except
    on E: EMicroPythonError do
      Text := E.Message;
  end;
  TestKit.CheckStr('could not enter raw repl on replay: is MicroPython on ' +
    'the board?', Text, 'a silent board');
  Board.Free;
  Port.Free;
end;

function QuotedError(const Text: string): string;
var
  Position: Integer;
begin
  Position := 1;
  try
    Result := MicroPython.ParseQuoted(Text, Position);
  except
    on E: EPyValueError do
      Result := E.Message;
  end;
end;

procedure TestQuotes;
begin
  TestKit.CheckStr('''a\''b\\\n\x00''', MicroPython.QuoteStr('a''b\'#10#0),
    'QuoteStr');
  TestKit.CheckStr('b''\xff~''', MicroPython.QuoteBytes(#255'~'),
    'QuoteBytes');
  TestKit.CheckStr('A'#195#191#226#130#172#240#159#152#128,
    QuotedError('"\x41\xff\u20ac\U0001f600"'), 'characters');
  TestKit.CheckStr('A'#255, QuotedError('b"\x41\xff"'), 'bytes');
  TestKit.CheckStr('not a text of Python: "ab', QuotedError('"ab'), 'no end');
  TestKit.CheckStr('not a text of Python: "\x1"', QuotedError('"\x1"'),
    'a short number');
  TestKit.CheckStr('not a text of Python: "\q"', QuotedError('"\q"'),
    'an unknown sign');
  TestKit.CheckStr('not a text of Python: ', QuotedError(''), 'nothing');
end;

begin
  if ParamStr(1) = 'record' then
  begin
    RecordBoard(ParamStr(2));
    Halt(TestKit.TestFinish);
  end;
  TestQuotes;
  ReplayBoard;
  TestOld;
  TestSlow;
  TestSilent;
  Halt(TestKit.TestFinish);
end.
