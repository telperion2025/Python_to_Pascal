program test_lisa_telnetx;

{ Console test runner for the lisa_telnetx unit (Lisa Pascal).
  Goldens mirror the FPC TelnetX unit tests.
  NOT built in the verification environment (no Lisa
  toolchain); kept for the target. Exits 0 on success,
  1 on failure. }


uses lisa_telnetx;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  P: lisa_Parser;
  Ev: lisa_EventList;
  T: lisa_Terminal;
  Chunk, OutChunk: lisa_ByteChunk;
  S: string;

procedure Check(Cond: Boolean; Msg: TMsg);
begin
  if Cond then
    PassCount := PassCount + 1
  else
  begin
    FailCount := FailCount + 1;
    WriteLn('FAIL: ', Msg);
  end;
end;

procedure CheckBytes(const Expected: array of Byte; Count: Integer;
  Msg: TMsg);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := OutChunk.Count = Count;
  if Ok then
    for I := 0 to Count - 1 do
      if OutChunk.Data[I] <> Expected[I] then
        Ok := False;
  Check(Ok, Msg);
end;

procedure SetChunk(const Bytes: array of Byte; N: Integer);
var
  I: Integer;
begin
  Chunk.Count := N;
  for I := 0 to N - 1 do
    Chunk.Data[I] := Bytes[I];
end;

begin
  PassCount := 0;
  FailCount := 0;

  { Plain data }
  lisa_TelnetParserInit(P);
  SetChunk([104, 101, 108, 108, 111], 5);
  lisa_TelnetFeed(P, Chunk, Ev);
  Check((Ev.Count = 1) and (Ev.Events[0].Kind = lisa_EvData) and
    (Ev.Events[0].Data.Count = 5) and
    (Ev.Events[0].Data.Data[0] = 104), 'plain data event');

  { Escaped 255 in data }
  SetChunk([97, 255, 255], 3);
  lisa_TelnetParserInit(P);
  lisa_TelnetFeed(P, Chunk, Ev);
  Check((Ev.Count = 1) and (Ev.Events[0].Data.Count = 2) and
    (Ev.Events[0].Data.Data[1] = 255), 'escaped IAC data byte');

  { Negotiation split across chunks }
  lisa_TelnetParserInit(P);
  SetChunk([255, 251], 2);
  lisa_TelnetFeed(P, Chunk, Ev);
  Check(Ev.Count = 0, 'incomplete negotiation buffered');
  SetChunk([1], 1);
  lisa_TelnetFeed(P, Chunk, Ev);
  Check((Ev.Count = 1) and (Ev.Events[0].Kind = lisa_EvNegotiation) and
    (Ev.Events[0].Command = 251) and (Ev.Events[0].Option = 1),
    'WILL ECHO negotiation event');

  { Data / negotiation / data ordering }
  lisa_TelnetParserInit(P);
  SetChunk([120, 255, 253, 3, 121, 255, 249], 7);
  lisa_TelnetFeed(P, Chunk, Ev);
  Check((Ev.Count = 4) and (Ev.Events[0].Kind = lisa_EvData) and
    (Ev.Events[1].Kind = lisa_EvNegotiation) and
    (Ev.Events[1].Command = 253) and
    (Ev.Events[1].Option = 3) and
    (Ev.Events[2].Kind = lisa_EvData), 'event ordering');

  { Subnegotiation with escaped 255 }
  lisa_TelnetParserInit(P);
  SetChunk([255, 250, 24, 1, 255, 255, 255, 240], 8);
  lisa_TelnetFeed(P, Chunk, Ev);
  Check((Ev.Count = 1) and (Ev.Events[0].Kind = lisa_EvSubnegotiation) and
    (Ev.Events[0].Data.Count = 3) and
    (Ev.Events[0].Data.Data[2] = 255),
    'subnegotiation with escaped IAC');

  { Escape + respond helpers }
  SetChunk([1, 255, 2], 3);
  lisa_TelnetEscapeData(Chunk, OutChunk);
  CheckBytes([1, 255, 255, 2], 4, 'escape data doubles IAC');
  Check(lisa_TelnetRespondNegotiation(253, 1, True, OutChunk),
    'respond DO ok');
  CheckBytes([255, 251, 1], 3, 'respond DO accept bytes golden');
  Check(lisa_TelnetRespondNegotiation(253, 1, False, OutChunk),
    'respond DO refuse ok');
  CheckBytes([255, 252, 1], 3, 'respond DO refuse bytes golden');
  Check(lisa_TelnetRespondNegotiation(251, 3, True, OutChunk),
    'respond WILL ok');
  CheckBytes([255, 253, 3], 3, 'respond WILL accept bytes golden');
  Check(lisa_TelnetRespondNegotiation(251, 3, False, OutChunk),
    'respond WILL refuse ok');
  CheckBytes([255, 254, 3], 3, 'respond WILL refuse bytes golden');
  Check(not lisa_TelnetRespondNegotiation(254, 1, True, OutChunk),
    'respond DONT no reply');

  { Terminal screen }
  Check(lisa_TerminalInit(T, 10, 3), 'terminal init ok');
  lisa_TerminalFeed(T, 'hello');
  lisa_TerminalLine(T, 0, S);
  Check(S = 'hello', 'terminal plain text');
  lisa_TerminalFeed(T, #13#10 + 'world');
  lisa_TerminalLine(T, 1, S);
  Check(S = 'world', 'terminal crlf');
  lisa_TerminalFeed(T, #27 + '[1A');
  Check((T.CursorY = 0) and (T.CursorX = 5), 'terminal cursor up');
  lisa_TerminalFeed(T, 'X');
  lisa_TerminalLine(T, 0, S);
  Check(S = 'helloX', 'terminal write at cursor');
  lisa_TerminalFeed(T, #27 + '[2;3H');
  Check((T.CursorY = 1) and (T.CursorX = 2), 'terminal CUP position');
  lisa_TerminalFeed(T, 'Z');
  lisa_TerminalLine(T, 1, S);
  Check(S = 'woZld', 'terminal CUP write');
  lisa_TerminalFeed(T, #27 + '[K');
  lisa_TerminalLine(T, 0, S);
  Check(S = 'helloX', 'terminal EL keeps prefix');
  lisa_TerminalFeed(T, #27 + '[2J');
  lisa_TerminalLine(T, 0, S);
  Check(S = '', 'terminal ED clear all');
  lisa_TerminalFeed(T, #27 + '[H');
  lisa_TerminalFeed(T, 'abcdefghijklm');
  lisa_TerminalLine(T, 0, S);
  Check(S = 'abcdefghij', 'terminal autowrap line0');
  lisa_TerminalLine(T, 1, S);
  Check(S = 'klm', 'terminal autowrap line1');
  lisa_TerminalFeed(T, #27 + '[31mRED');
  lisa_TerminalLine(T, 1, S);
  Check(S = 'klmRED', 'terminal SGR ignored content kept');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
