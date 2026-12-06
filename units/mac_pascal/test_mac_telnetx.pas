program test_mac_telnetx;

{ Console test runner for the mac_telnetx unit (Macintosh Pascal).
  Goldens mirror the FPC TelnetX unit tests.
  Build: fpc test_mac_telnetx.pas
  Exits 0 on success, 1 on failure. }

{$mode macpas}

uses mac_telnetx;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  P: mac_Parser;
  Ev: mac_EventList;
  T: mac_Terminal;
  Chunk, OutChunk: mac_ByteChunk;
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
  mac_TelnetParserInit(P);
  SetChunk([104, 101, 108, 108, 111], 5);
  mac_TelnetFeed(P, Chunk, Ev);
  Check((Ev.Count = 1) and (Ev.Events[0].Kind = mac_EvData) and
    (Ev.Events[0].Data.Count = 5) and
    (Ev.Events[0].Data.Data[0] = 104), 'plain data event');

  { Escaped 255 in data }
  SetChunk([97, 255, 255], 3);
  mac_TelnetParserInit(P);
  mac_TelnetFeed(P, Chunk, Ev);
  Check((Ev.Count = 1) and (Ev.Events[0].Data.Count = 2) and
    (Ev.Events[0].Data.Data[1] = 255), 'escaped IAC data byte');

  { Negotiation split across chunks }
  mac_TelnetParserInit(P);
  SetChunk([255, 251], 2);
  mac_TelnetFeed(P, Chunk, Ev);
  Check(Ev.Count = 0, 'incomplete negotiation buffered');
  SetChunk([1], 1);
  mac_TelnetFeed(P, Chunk, Ev);
  Check((Ev.Count = 1) and (Ev.Events[0].Kind = mac_EvNegotiation) and
    (Ev.Events[0].Command = 251) and (Ev.Events[0].Option = 1),
    'WILL ECHO negotiation event');

  { Data / negotiation / data ordering }
  mac_TelnetParserInit(P);
  SetChunk([120, 255, 253, 3, 121, 255, 249], 7);
  mac_TelnetFeed(P, Chunk, Ev);
  Check((Ev.Count = 4) and (Ev.Events[0].Kind = mac_EvData) and
    (Ev.Events[1].Kind = mac_EvNegotiation) and
    (Ev.Events[1].Command = 253) and
    (Ev.Events[1].Option = 3) and
    (Ev.Events[2].Kind = mac_EvData), 'event ordering');

  { Subnegotiation with escaped 255 }
  mac_TelnetParserInit(P);
  SetChunk([255, 250, 24, 1, 255, 255, 255, 240], 8);
  mac_TelnetFeed(P, Chunk, Ev);
  Check((Ev.Count = 1) and (Ev.Events[0].Kind = mac_EvSubnegotiation) and
    (Ev.Events[0].Data.Count = 3) and
    (Ev.Events[0].Data.Data[2] = 255),
    'subnegotiation with escaped IAC');

  { Escape + respond helpers }
  SetChunk([1, 255, 2], 3);
  mac_TelnetEscapeData(Chunk, OutChunk);
  CheckBytes([1, 255, 255, 2], 4, 'escape data doubles IAC');
  Check(mac_TelnetRespondNegotiation(253, 1, True, OutChunk),
    'respond DO ok');
  CheckBytes([255, 251, 1], 3, 'respond DO accept bytes golden');
  Check(mac_TelnetRespondNegotiation(253, 1, False, OutChunk),
    'respond DO refuse ok');
  CheckBytes([255, 252, 1], 3, 'respond DO refuse bytes golden');
  Check(mac_TelnetRespondNegotiation(251, 3, True, OutChunk),
    'respond WILL ok');
  CheckBytes([255, 253, 3], 3, 'respond WILL accept bytes golden');
  Check(mac_TelnetRespondNegotiation(251, 3, False, OutChunk),
    'respond WILL refuse ok');
  CheckBytes([255, 254, 3], 3, 'respond WILL refuse bytes golden');
  Check(not mac_TelnetRespondNegotiation(254, 1, True, OutChunk),
    'respond DONT no reply');

  { Terminal screen }
  Check(mac_TerminalInit(T, 10, 3), 'terminal init ok');
  mac_TerminalFeed(T, 'hello');
  mac_TerminalLine(T, 0, S);
  Check(S = 'hello', 'terminal plain text');
  mac_TerminalFeed(T, #13#10 + 'world');
  mac_TerminalLine(T, 1, S);
  Check(S = 'world', 'terminal crlf');
  mac_TerminalFeed(T, #27 + '[1A');
  Check((T.CursorY = 0) and (T.CursorX = 5), 'terminal cursor up');
  mac_TerminalFeed(T, 'X');
  mac_TerminalLine(T, 0, S);
  Check(S = 'helloX', 'terminal write at cursor');
  mac_TerminalFeed(T, #27 + '[2;3H');
  Check((T.CursorY = 1) and (T.CursorX = 2), 'terminal CUP position');
  mac_TerminalFeed(T, 'Z');
  mac_TerminalLine(T, 1, S);
  Check(S = 'woZld', 'terminal CUP write');
  mac_TerminalFeed(T, #27 + '[K');
  mac_TerminalLine(T, 0, S);
  Check(S = 'helloX', 'terminal EL keeps prefix');
  mac_TerminalFeed(T, #27 + '[2J');
  mac_TerminalLine(T, 0, S);
  Check(S = '', 'terminal ED clear all');
  mac_TerminalFeed(T, #27 + '[H');
  mac_TerminalFeed(T, 'abcdefghijklm');
  mac_TerminalLine(T, 0, S);
  Check(S = 'abcdefghij', 'terminal autowrap line0');
  mac_TerminalLine(T, 1, S);
  Check(S = 'klm', 'terminal autowrap line1');
  mac_TerminalFeed(T, #27 + '[31mRED');
  mac_TerminalLine(T, 1, S);
  Check(S = 'klmRED', 'terminal SGR ignored content kept');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
