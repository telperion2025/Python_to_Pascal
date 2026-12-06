unit lisa_telnetx;

{ lisa_telnetx - Lisa Pascal (Clascal-era) dialect telnet subset (M9).

  Down-port subset of units/fpc/TelnetX/TelnetX.pas (own
  infrastructure, Field B): byte-fed IAC parser producing ordered
  data/negotiation/subnegotiation events, negotiation responder
  (3-byte IAC sequences), data escaping, and a VT100 terminal
  subset (CR/LF/BS/TAB, CSI A/B/C/D/H/f/J/K, SGR consumed,
  immediate autowrap, scroll-up; alternate screen/scrolling
  regions/charset switching are documented gaps, as in the FPC
  unit). Buffers are bounded (256-byte chunks/subnegotiations,
  64 events, terminal at most 80x24).

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. Translated from mac_telnetx (verified
  under FPC macpas mode) with lisa_ prefixes; a temporary FPC
  objfpc syntax/logic check passed, but Clascal-specific
  differences are unverified. See NOTICE.md. }


interface

const
  lisa_SE = 240;
  lisa_NOP = 241;
  lisa_DM = 242;
  lisa_BREAK = 243;
  lisa_IP = 244;
  lisa_AO = 245;
  lisa_AYT = 246;
  lisa_EC = 247;
  lisa_EL = 248;
  lisa_GA = 249;
  lisa_SB = 250;
  lisa_WILL = 251;
  lisa_WONT = 252;
  lisa_DO = 253;
  lisa_DONT = 254;
  lisa_IAC = 255;
  lisa_EOR = 239;

  lisa_MaxChunk = 256;
  lisa_MaxEvents = 64;
  lisa_MaxTermWidth = 80;
  lisa_MaxTermHeight = 24;

  lisa_EvData = 0;
  lisa_EvNegotiation = 1;
  lisa_EvSubnegotiation = 2;

type
  lisa_ByteChunk = record
    Data: array[0..lisa_MaxChunk - 1] of Byte;
    Count: Integer;
  end;

  lisa_Event = record
    Kind: Integer;
    Command: Byte;
    Option: Byte;
    Data: lisa_ByteChunk;
  end;

  lisa_EventList = record
    Events: array[0..lisa_MaxEvents - 1] of lisa_Event;
    Count: Integer;
  end;

  lisa_Parser = record
    State: Integer;   { 0 data, 1 iac, 2 negotiate, 3 subneg, 4 sub-iac }
    NegCommand: Byte;
    SubData: lisa_ByteChunk;
  end;

  lisa_Terminal = record
    Width: Integer;
    Height: Integer;
    Lines: array[0..lisa_MaxTermHeight - 1] of string[255];
    CursorX: Integer;
    CursorY: Integer;
  end;

procedure lisa_TelnetParserInit(var P: lisa_Parser);
procedure lisa_TelnetFeed(var P: lisa_Parser; var Chunk: lisa_ByteChunk;
  var Events: lisa_EventList);
procedure lisa_TelnetEscapeData(var Data: lisa_ByteChunk;
  var OutChunk: lisa_ByteChunk);
function lisa_TelnetRespondNegotiation(Command: Byte; Option: Byte;
  Accept: Boolean; var OutChunk: lisa_ByteChunk): Boolean;

function lisa_TerminalInit(var T: lisa_Terminal;
  Width: Integer; Height: Integer): Boolean;
procedure lisa_TerminalFeed(var T: lisa_Terminal; Text: string);
procedure lisa_TerminalLine(var T: lisa_Terminal; Row: Integer;
  var S: string);

implementation

procedure AppendEvent(var Events: lisa_EventList; EvKind: Integer;
  Cmd: Byte; Opt: Byte; var Data: lisa_ByteChunk);
begin
  if Events.Count >= lisa_MaxEvents then
    Exit;
  Events.Events[Events.Count].Kind := EvKind;
  Events.Events[Events.Count].Command := Cmd;
  Events.Events[Events.Count].Option := Opt;
  Events.Events[Events.Count].Data := Data;
  Events.Count := Events.Count + 1;
end;

procedure lisa_TelnetParserInit(var P: lisa_Parser);
begin
  P.State := 0;
  P.NegCommand := 0;
  P.SubData.Count := 0;
end;

procedure lisa_TelnetFeed(var P: lisa_Parser; var Chunk: lisa_ByteChunk;
  var Events: lisa_EventList);
var
  DataBuf: lisa_ByteChunk;
  I: Integer;
  B: Byte;

  procedure FlushData;
  begin
    if DataBuf.Count > 0 then
    begin
      AppendEvent(Events, lisa_EvData, 0, 0, DataBuf);
      DataBuf.Count := 0;
    end;
  end;

  procedure AppendData(X: Byte);
  begin
    if DataBuf.Count < lisa_MaxChunk then
    begin
      DataBuf.Data[DataBuf.Count] := X;
      DataBuf.Count := DataBuf.Count + 1;
    end;
    if DataBuf.Count >= lisa_MaxChunk then
      FlushData;
  end;

  procedure AppendSub(X: Byte);
  begin
    if P.SubData.Count < lisa_MaxChunk then
    begin
      P.SubData.Data[P.SubData.Count] := X;
      P.SubData.Count := P.SubData.Count + 1;
    end;
  end;

var
  Empty: lisa_ByteChunk;
begin
  Events.Count := 0;
  DataBuf.Count := 0;
  Empty.Count := 0;
  for I := 0 to Chunk.Count - 1 do
  begin
    B := Chunk.Data[I];
    case P.State of
      0: { data }
        if B = lisa_IAC then
          P.State := 1
        else
          AppendData(B);
      1: { iac }
        if B = lisa_IAC then
        begin
          AppendData(lisa_IAC);
          P.State := 0;
        end
        else if (B = lisa_WILL) or (B = lisa_WONT) or
            (B = lisa_DO) or (B = lisa_DONT) then
        begin
          FlushData;
          P.NegCommand := B;
          P.State := 2;
        end
        else if B = lisa_SB then
        begin
          FlushData;
          P.SubData.Count := 0;
          P.State := 3;
        end
        else
        begin
          FlushData;
          AppendEvent(Events, lisa_EvNegotiation, B, 0, Empty);
          P.State := 0;
        end;
      2: { negotiate }
        begin
          AppendEvent(Events, lisa_EvNegotiation, P.NegCommand, B, Empty);
          P.State := 0;
        end;
      3: { subnegotiation }
        if B = lisa_IAC then
          P.State := 4
        else
          AppendSub(B);
      else { sub-iac }
        if B = lisa_SE then
        begin
          AppendEvent(Events, lisa_EvSubnegotiation, 0, 0, P.SubData);
          P.SubData.Count := 0;
          P.State := 0;
        end
        else if B = lisa_IAC then
        begin
          AppendSub(lisa_IAC);
          P.State := 3;
        end
        else
        begin
          AppendSub(B);
          P.State := 3;
        end;
    end;
  end;
  FlushData;
end;

procedure lisa_TelnetEscapeData(var Data: lisa_ByteChunk;
  var OutChunk: lisa_ByteChunk);
var
  I: Integer;
begin
  OutChunk.Count := 0;
  for I := 0 to Data.Count - 1 do
  begin
    if OutChunk.Count < lisa_MaxChunk then
    begin
      OutChunk.Data[OutChunk.Count] := Data.Data[I];
      OutChunk.Count := OutChunk.Count + 1;
    end;
    if Data.Data[I] = lisa_IAC then
      if OutChunk.Count < lisa_MaxChunk then
      begin
        OutChunk.Data[OutChunk.Count] := lisa_IAC;
        OutChunk.Count := OutChunk.Count + 1;
      end;
  end;
end;

function lisa_TelnetRespondNegotiation(Command: Byte; Option: Byte;
  Accept: Boolean; var OutChunk: lisa_ByteChunk): Boolean;
begin
  OutChunk.Count := 0;
  lisa_TelnetRespondNegotiation := False;
  if Command = lisa_DO then
  begin
    OutChunk.Count := 3;
    OutChunk.Data[0] := lisa_IAC;
    if Accept then
      OutChunk.Data[1] := lisa_WILL
    else
      OutChunk.Data[1] := lisa_WONT;
    OutChunk.Data[2] := Option;
    lisa_TelnetRespondNegotiation := True;
  end
  else if Command = lisa_WILL then
  begin
    OutChunk.Count := 3;
    OutChunk.Data[0] := lisa_IAC;
    if Accept then
      OutChunk.Data[1] := lisa_DO
    else
      OutChunk.Data[1] := lisa_DONT;
    OutChunk.Data[2] := Option;
    lisa_TelnetRespondNegotiation := True;
  end;
end;

function BlankLine(Width: Integer): string;
var
  S: string;
  I: Integer;
begin
  S := '';
  for I := 1 to Width do
    S := S + ' ';
  BlankLine := S;
end;

function lisa_TerminalInit(var T: lisa_Terminal;
  Width: Integer; Height: Integer): Boolean;
var
  I: Integer;
begin
  if (Width <= 0) or (Width > lisa_MaxTermWidth) or
      (Height <= 0) or (Height > lisa_MaxTermHeight) then
  begin
    lisa_TerminalInit := False;
    Exit;
  end;
  T.Width := Width;
  T.Height := Height;
  for I := 0 to Height - 1 do
    T.Lines[I] := BlankLine(Width);
  T.CursorX := 0;
  T.CursorY := 0;
  lisa_TerminalInit := True;
end;

procedure ScrollUp(var T: lisa_Terminal);
var
  I: Integer;
begin
  for I := 0 to T.Height - 2 do
    T.Lines[I] := T.Lines[I + 1];
  T.Lines[T.Height - 1] := BlankLine(T.Width);
end;

procedure AdvanceLine(var T: lisa_Terminal);
begin
  Inc(T.CursorY);
  if T.CursorY >= T.Height then
  begin
    ScrollUp(T);
    T.CursorY := T.Height - 1;
  end;
end;

procedure ClearRange(var T: lisa_Terminal;
  R1: Integer; C1: Integer; R2: Integer; C2: Integer);
var
  R, C: Integer;
begin
  for R := R1 to R2 do
    if (R >= 0) and (R < T.Height) then
      for C := C1 to C2 do
        if (C >= 0) and (C < T.Width) then
          T.Lines[R][C + 1] := ' ';
end;

procedure lisa_TerminalFeed(var T: lisa_Terminal; Text: string);
var
  I, Param, Code, P: Integer;
  ParamCount: Integer;
  Params: array[0..3] of Integer;
  HasDigit: Boolean;
  FinalByte: Char;
  Ch: Char;

  procedure HandleControl(C: Char);
  begin
    case C of
      #13: T.CursorX := 0;
      #10: AdvanceLine(T);
      #8:
        if T.CursorX > 0 then
          Dec(T.CursorX);
      #9:
        begin
          T.CursorX := ((T.CursorX div 8) + 1) * 8;
          if T.CursorX > T.Width - 1 then
            T.CursorX := T.Width - 1;
        end;
    end;
  end;

begin
  I := 1;
  while I <= Length(Text) do
  begin
    Ch := Text[I];
    if Ch = #27 then
    begin
      Inc(I);
      if I > Length(Text) then
        Break;
      if Text[I] = '[' then
      begin
        Inc(I);
        ParamCount := 0;
        Param := 0;
        Params[0] := 0;
        Params[1] := 0;
        Params[2] := 0;
        Params[3] := 0;
        HasDigit := False;
        while (I <= Length(Text)) and
            (((Text[I] >= '0') and (Text[I] <= '9')) or
            (Text[I] = ';')) do
        begin
          if Text[I] = ';' then
          begin
            if ParamCount <= 3 then
              Params[ParamCount] := Param;
            Inc(ParamCount);
            Param := 0;
            HasDigit := False;
            Inc(I);
          end
          else
          begin
            Param := Param * 10 + (Ord(Text[I]) - Ord('0'));
            HasDigit := True;
            Inc(I);
          end;
        end;
        if HasDigit or (ParamCount > 0) then
        begin
          if ParamCount <= 3 then
            Params[ParamCount] := Param;
          Inc(ParamCount);
        end;
        if I > Length(Text) then
          Break;
        FinalByte := Text[I];
        Inc(I);
        P := Params[0];
        if (ParamCount = 0) or (P = 0) then
          P := 1;
        case FinalByte of
          'A':
            begin
              T.CursorY := T.CursorY - P;
              if T.CursorY < 0 then
                T.CursorY := 0;
            end;
          'B':
            begin
              T.CursorY := T.CursorY + P;
              if T.CursorY > T.Height - 1 then
                T.CursorY := T.Height - 1;
            end;
          'C':
            begin
              T.CursorX := T.CursorX + P;
              if T.CursorX > T.Width - 1 then
                T.CursorX := T.Width - 1;
            end;
          'D':
            begin
              T.CursorX := T.CursorX - P;
              if T.CursorX < 0 then
                T.CursorX := 0;
            end;
          'H', 'f':
            begin
              if ParamCount >= 1 then
              begin
                T.CursorY := Params[0] - 1;
                if T.CursorY < 0 then
                  T.CursorY := 0;
                if T.CursorY > T.Height - 1 then
                  T.CursorY := T.Height - 1;
              end
              else
                T.CursorY := 0;
              if ParamCount >= 2 then
              begin
                T.CursorX := Params[1] - 1;
                if T.CursorX < 0 then
                  T.CursorX := 0;
                if T.CursorX > T.Width - 1 then
                  T.CursorX := T.Width - 1;
              end
              else
                T.CursorX := 0;
            end;
          'J':
            begin
              Code := Params[0];
              if ParamCount = 0 then
                Code := 0;
              case Code of
                0: ClearRange(T, T.CursorY, T.CursorX,
                  T.Height - 1, T.Width - 1);
                1: ClearRange(T, 0, 0, T.CursorY, T.CursorX);
                2: ClearRange(T, 0, 0, T.Height - 1, T.Width - 1);
              end;
            end;
          'K':
            begin
              Code := Params[0];
              if ParamCount = 0 then
                Code := 0;
              case Code of
                0: ClearRange(T, T.CursorY, T.CursorX,
                  T.CursorY, T.Width - 1);
                1: ClearRange(T, T.CursorY, 0,
                  T.CursorY, T.CursorX);
                2: ClearRange(T, T.CursorY, 0,
                  T.CursorY, T.Width - 1);
              end;
            end;
        end;
      end
      else
      begin
        if (Text[I] = '(') or (Text[I] = ')') then
          Inc(I);
        if I <= Length(Text) then
          Inc(I);
      end;
      Continue;
    end;
    if Ord(Ch) < 32 then
    begin
      HandleControl(Ch);
      Inc(I);
      Continue;
    end;
    if Ord(Ch) = 127 then
    begin
      Inc(I);
      Continue;
    end;
    T.Lines[T.CursorY][T.CursorX + 1] := Ch;
    Inc(T.CursorX);
    if T.CursorX >= T.Width then
    begin
      T.CursorX := 0;
      AdvanceLine(T);
    end;
    Inc(I);
  end;
end;

procedure lisa_TerminalLine(var T: lisa_Terminal; Row: Integer;
  var S: string);
var
  Last: Integer;
begin
  if (Row < 0) or (Row >= T.Height) then
  begin
    S := '';
    Exit;
  end;
  S := T.Lines[Row];
  Last := Length(S);
  while (Last > 0) and (S[Last] = ' ') do
    Dec(Last);
  S := Copy(S, 1, Last);
end;

end.
