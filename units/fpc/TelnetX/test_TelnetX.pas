program test_TelnetX;

{ Console test runner for the TelnetX unit. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, TelnetX;

var
  PassCount, FailCount: Integer;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

function BytesOf(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

procedure CheckBytes(const Expected: array of Byte;
  const Actual: TByteArray; const What: string);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := Length(Actual) = Length(Expected);
  if Ok then
    for I := 0 to High(Expected) do
      if Actual[I] <> Expected[I] then
        Ok := False;
  Check(Ok, What);
end;

{ values from Python 3.12 for faults that were found while commenting }
procedure TestLaterFixes;
var
  T: TTerminal;

  procedure Fill;
  begin
    TelnetX.TerminalInit(T, 4, 3);
    TelnetX.TerminalFeed(T, #27'[1;1Habcd'#27'[2;1Hefgh'#27'[3;1Hijk');
    TelnetX.TerminalFeed(T, #27'[2;2H');
  end;

begin
  { from the cursor to the end: whole lines below it }
  Fill;
  TelnetX.TerminalFeed(T, #27'[0J');
  Check(TelnetX.TerminalLine(T, 0) = 'abcd', 'ED 0 above');
  Check(TelnetX.TerminalLine(T, 1) = 'e', 'ED 0 cursor line');
  Check(TelnetX.TerminalLine(T, 2) = '', 'ED 0 below');
  { from the start to the cursor: whole lines above it }
  Fill;
  TelnetX.TerminalFeed(T, #27'[1J');
  Check(TelnetX.TerminalLine(T, 0) = '', 'ED 1 above');
  Check(TelnetX.TerminalLine(T, 1) = '  gh', 'ED 1 cursor line');
  Check(TelnetX.TerminalLine(T, 2) = 'ijk', 'ED 1 below');
end;

var
  P: TTelnetParser;
  Ev: TTelnetEvents;
  T: TTerminal;
  Chunk: TByteArray;

begin
  PassCount := 0;
  FailCount := 0;

  // Plain data
  TelnetParserInit(P);
  TelnetFeed(P, BytesOf('hello'), Ev);
  Check((Length(Ev) = 1) and (Ev[0].Kind = tekData) and
    (Length(Ev[0].Data) = 5) and (Ev[0].Data[0] = Ord('h')),
    'plain data event');

  // Escaped 255 in data
  SetLength(Chunk, 3);
  Chunk[0] := Ord('a');
  Chunk[1] := 255;
  Chunk[2] := 255;
  TelnetParserInit(P);
  TelnetFeed(P, Chunk, Ev);
  Check((Length(Ev) = 1) and (Length(Ev[0].Data) = 2) and
    (Ev[0].Data[1] = 255), 'escaped IAC data byte');

  // Negotiation split across chunks
  TelnetParserInit(P);
  SetLength(Chunk, 2);
  Chunk[0] := 255;
  Chunk[1] := 251;
  TelnetFeed(P, Chunk, Ev);
  Check(Length(Ev) = 0, 'incomplete negotiation buffered');
  SetLength(Chunk, 1);
  Chunk[0] := 1;
  TelnetFeed(P, Chunk, Ev);
  Check((Length(Ev) = 1) and (Ev[0].Kind = tekNegotiation) and
    (Ev[0].Command = 251) and (Ev[0].Option = 1),
    'WILL ECHO negotiation event');

  // Data / negotiation / data ordering in one chunk
  TelnetParserInit(P);
  Chunk := nil;
  SetLength(Chunk, 7);
  Chunk[0] := Ord('x');
  Chunk[1] := 255;
  Chunk[2] := 253;
  Chunk[3] := 3;
  Chunk[4] := Ord('y');
  Chunk[5] := 255;
  Chunk[6] := 249;
  TelnetFeed(P, Chunk, Ev);
  Check((Length(Ev) = 4) and (Ev[0].Kind = tekData) and
    (Ev[1].Kind = tekNegotiation) and (Ev[1].Command = 253) and
    (Ev[1].Option = 3) and (Ev[2].Kind = tekData) and
    (Ev[3].Kind = tekNegotiation) and (Ev[3].Command = 249),
    'event ordering');

  // Subnegotiation with escaped 255
  TelnetParserInit(P);
  SetLength(Chunk, 8);
  Chunk[0] := 255;
  Chunk[1] := 250;
  Chunk[2] := 24;
  Chunk[3] := 1;
  Chunk[4] := 255;
  Chunk[5] := 255;
  Chunk[6] := 255;
  Chunk[7] := 240;
  TelnetFeed(P, Chunk, Ev);
  Check((Length(Ev) = 1) and (Ev[0].Kind = tekSubnegotiation) and
    (Length(Ev[0].Data) = 3) and (Ev[0].Data[2] = 255),
    'subnegotiation with escaped IAC');

  // Escape + respond helpers
  SetLength(Chunk, 3);
  Chunk[0] := 1;
  Chunk[1] := 255;
  Chunk[2] := 2;
  CheckBytes([1, 255, 255, 2], TelnetEscapeData(Chunk), 'escape data doubles IAC');
  CheckBytes([255, 251, 1], TelnetRespondNegotiation(253, 1, True),
    'respond DO accept -> WILL');
  CheckBytes([255, 252, 1], TelnetRespondNegotiation(253, 1, False),
    'respond DO refuse -> WONT');
  CheckBytes([255, 253, 3], TelnetRespondNegotiation(251, 3, True),
    'respond WILL accept -> DO');
  CheckBytes([255, 254, 3], TelnetRespondNegotiation(251, 3, False),
    'respond WILL refuse -> DONT');
  Check(Length(TelnetRespondNegotiation(254, 1, True)) = 0,
    'respond DONT no reply');

  // Terminal screen
  TerminalInit(T, 10, 3);
  TerminalFeed(T, 'hello');
  Check(TerminalLine(T, 0) = 'hello', 'terminal plain text');
  TerminalFeed(T, #13#10 + 'world');
  Check(TerminalLine(T, 1) = 'world', 'terminal crlf');
  TerminalFeed(T, #27 + '[1A');
  Check((T.CursorY = 0) and (T.CursorX = 5), 'terminal cursor up');
  TerminalFeed(T, 'X');
  Check(TerminalLine(T, 0) = 'helloX', 'terminal write at cursor');
  TerminalFeed(T, #27 + '[2;3H');
  Check((T.CursorY = 1) and (T.CursorX = 2), 'terminal CUP position');
  TerminalFeed(T, 'Z');
  Check(TerminalLine(T, 1) = 'woZld', 'terminal CUP write');
  TerminalFeed(T, #27 + '[K');
  Check(TerminalLine(T, 0) = 'helloX',
    'terminal EL from cursor keeps prefix');
  TerminalFeed(T, #27 + '[2J');
  Check(TerminalLine(T, 0) = '', 'terminal ED clear all');
  TerminalFeed(T, #27 + '[H');
  TerminalFeed(T, 'abcdefghijklm');
  Check(TerminalLine(T, 0) = 'abcdefghij', 'terminal autowrap line0');
  Check(TerminalLine(T, 1) = 'klm', 'terminal autowrap line1');
  TerminalFeed(T, #27 + '[31mRED');
  Check(TerminalLine(T, 1) = 'klmRED', 'terminal SGR ignored content kept');

  TestLaterFixes;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
