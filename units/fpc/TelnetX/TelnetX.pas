unit TelnetX;

{ TelnetX - telnet protocol core (own infrastructure unit, Field B).

  A byte-fed IAC parser producing data/negotiation/subnegotiation
  events, a negotiation responder helper, data escaping, and a small
  VT100-family terminal screen model. Transports (the Mac-Pi telnet
  harness) sit behind StreamX; this unit only moves bytes and events.
  See NOTICE.md.

  v0.1 scope / adaptations:
    - Event model instead of CPython telnetlib's socket methods:
      Feed returns maximal data runs and negotiation events in order.
    - Terminal model is a documented VT100 subset: CR/LF/BS/TAB,
      CSI cursor movement (A/B/C/D/H/f), ED (J) and EL (K) erasures,
      SGR/other sequences consumed and ignored, immediate autowrap.
      Alternate screen, scrolling regions and charset switching are
      out of scope.

  Layers: this unit is entirely portable core. Down-port seams:
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  ETelnetError = class(EArgumentException);
  TByteArray = PyTypes.TByteArray;
  TStringArray = PyTypes.TStringArray;

const
  TEL_SE = 240;
  TEL_NOP = 241;
  TEL_DM = 242;
  TEL_BREAK = 243;
  TEL_IP = 244;
  TEL_AO = 245;
  TEL_AYT = 246;
  TEL_EC = 247;
  TEL_EL = 248;
  TEL_GA = 249;
  TEL_SB = 250;
  TEL_WILL = 251;
  TEL_WONT = 252;
  TEL_DO = 253;
  TEL_DONT = 254;
  TEL_IAC = 255;
  TEL_EOR = 239;

type
  TTelnetEventKind = (tekData, tekNegotiation, tekSubnegotiation);

  TTelnetEvent = record
    Kind: TTelnetEventKind;
    Command: Byte;
    Option: Byte;
    Data: TByteArray;
  end;
  TTelnetEvents = array of TTelnetEvent;

  TTelnetParserState = (tpData, tpIac, tpNegotiate,
    tpSubnegotiation, tpSubIac);

  TTelnetParser = record
    State: TTelnetParserState;
    NegCommand: Byte;
    SubData: TByteArray;
  end;

procedure TelnetParserInit(var P: TTelnetParser);
procedure TelnetFeed(var P: TTelnetParser; const Chunk: TByteArray;
  out Events: TTelnetEvents);
function TelnetEscapeData(const Data: TByteArray): TByteArray;
function TelnetRespondNegotiation(Command, Option: Byte;
  Accept: Boolean): TByteArray;

{ ---- Terminal screen subset ---- }

type
  TTerminal = record
    Width: Integer;
    Height: Integer;
    Lines: TStringArray;
    CursorX: Integer;
    CursorY: Integer;
  end;

procedure TerminalInit(var T: TTerminal; Width, Height: Integer);
procedure TerminalFeed(var T: TTerminal; const Text: string);
function TerminalLine(const T: TTerminal; Row: Integer): string;
function TerminalText(const T: TTerminal): string;

implementation

// ---- IAC parser ---------------------------------------------------------

{ to be called once for each connection }
procedure TelnetParserInit(var P: TTelnetParser);
begin
  P.State := tpData;
  P.NegCommand := 0;
  P.SubData := nil;
end;

{ adds one event at the end of the list }
procedure AppendEvent(var Events: TTelnetEvents;
  EvKind: TTelnetEventKind; Cmd, Opt: Byte;
  const Data: TByteArray);
begin
  SetLength(Events, Length(Events) + 1);
  Events[High(Events)].Kind := EvKind;
  Events[High(Events)].Command := Cmd;
  Events[High(Events)].Option := Opt;
  Events[High(Events)].Data := Data;
end;

{ the state stays in P, so a command may be split between two chunks }
procedure TelnetFeed(var P: TTelnetParser; const Chunk: TByteArray;
  out Events: TTelnetEvents);
var
  DataBuf: TByteArray = nil;
  I: Integer;
  B: Byte;

  procedure FlushData;
  { plain data goes out as one event before anything else follows }
  begin
    if Length(DataBuf) > 0 then
    begin
      AppendEvent(Events, tekData, 0, 0, DataBuf);
      DataBuf := nil;
    end;
  end;

  procedure AppendDataByte(X: Byte);
  begin
    SetLength(DataBuf, Length(DataBuf) + 1);
    DataBuf[High(DataBuf)] := X;
  end;

begin
  Events := nil;
  for I := 0 to High(Chunk) do
  begin
    B := Chunk[I];
    case P.State of
      tpData:
        { IAC starts a command, or stands for a byte 255 when doubled }
        if B = TEL_IAC then
          P.State := tpIac
        else
          AppendDataByte(B);
      tpIac:
        if B = TEL_IAC then
        begin
          AppendDataByte(TEL_IAC);
          P.State := tpData;
        end
        { these four are followed by an option }
        else if B in [TEL_WILL, TEL_WONT, TEL_DO, TEL_DONT] then
        begin
          FlushData;
          P.NegCommand := B;
          P.State := tpNegotiate;
        end
        { the start of a subnegotiation, which ends with IAC SE }
        else if B = TEL_SB then
        begin
          FlushData;
          P.SubData := nil;
          P.State := tpSubnegotiation;
        end
        { a command without an option, such as a break }
        else
        begin
          FlushData;
          AppendEvent(Events, tekNegotiation, B, 0, nil);
          P.State := tpData;
        end;
      { the option completes the negotiation }
      tpNegotiate:
        begin
          AppendEvent(Events, tekNegotiation, P.NegCommand, B, nil);
          P.State := tpData;
        end;
      tpSubnegotiation:
        { inside a subnegotiation IAC needs a second look }
        if B = TEL_IAC then
          P.State := tpSubIac
        else
        begin
          SetLength(P.SubData, Length(P.SubData) + 1);
          P.SubData[High(P.SubData)] := B;
        end;
      tpSubIac:
        if B = TEL_SE then
        begin
          AppendEvent(Events, tekSubnegotiation, 0, 0, P.SubData);
          P.SubData := nil;
          P.State := tpData;
        end
        else if B = TEL_IAC then
        begin
          SetLength(P.SubData, Length(P.SubData) + 1);
          P.SubData[High(P.SubData)] := TEL_IAC;
          P.State := tpSubnegotiation;
        end
        else
        begin
          { unexpected byte after IAC inside subnegotiation: keep it }
          SetLength(P.SubData, Length(P.SubData) + 1);
          P.SubData[High(P.SubData)] := B;
          P.State := tpSubnegotiation;
        end;
    end;
  end;
  { data is not kept back until the next chunk }
  FlushData;
end;

{ a byte 255 in the data must be doubled }
function TelnetEscapeData(const Data: TByteArray): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(Data) do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Data[I];
    if Data[I] = TEL_IAC then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := TEL_IAC;
    end;
  end;
end;

{ DO is answered by WILL or WONT, WILL by DO or DONT }
function TelnetRespondNegotiation(Command, Option: Byte;
  Accept: Boolean): TByteArray;
begin
  Result := nil;
  case Command of
    TEL_DO:
      begin
        SetLength(Result, 3);
        Result[0] := Byte(TEL_IAC);
        Result[1] := Byte(TEL_WILL);
        Result[2] := Option;
        if not Accept then
          Result[1] := Byte(TEL_WONT);
      end;
    TEL_WILL:
      begin
        SetLength(Result, 3);
        Result[0] := Byte(TEL_IAC);
        Result[1] := Byte(TEL_DO);
        Result[2] := Option;
        if not Accept then
          Result[1] := Byte(TEL_DONT);
      end;
    else
      { DONT/WONT and other commands get no response }
      Result := nil;
  end;
end;

// ---- Terminal screen -----------------------------------------------------

{ a line of blanks }
function BlankLine(Width: Integer): string;
var
  I: Integer;
begin
  Result := '';
  SetLength(Result, Width);
  for I := 1 to Width do
    Result[I] := ' ';
end;

{ an empty screen with the cursor at the top left }
procedure TerminalInit(var T: TTerminal; Width, Height: Integer);
var
  I: Integer;
begin
  if (Width <= 0) or (Height <= 0) then
    raise ETelnetError.Create('terminal size must be positive');
  T.Width := Width;
  T.Height := Height;
  T.Lines := nil;
  SetLength(T.Lines, Height);
  for I := 0 to Height - 1 do
    T.Lines[I] := BlankLine(Width);
  T.CursorX := 0;
  T.CursorY := 0;
end;

{ the top line is lost, an empty one appears at the bottom }
procedure TerminalScrollUp(var T: TTerminal);
var
  I: Integer;
begin
  for I := 0 to T.Height - 2 do
    T.Lines[I] := T.Lines[I + 1];
  T.Lines[T.Height - 1] := BlankLine(T.Width);
end;

{ to the next line; at the bottom the screen moves up instead }
procedure TerminalAdvanceLine(var T: TTerminal);
begin
  Inc(T.CursorY);
  if T.CursorY >= T.Height then
  begin
    TerminalScrollUp(T);
    T.CursorY := T.Height - 1;
  end;
end;

{ blanks from column C1 to C2 in each of the rows R1 to R2 }
procedure TerminalClearRange(var T: TTerminal;
  R1, C1, R2, C2: Integer);
var
  R, C: Integer;
begin
  for R := R1 to R2 do
  begin
    if (R < 0) or (R > High(T.Lines)) then
      Continue;
    for C := C1 to C2 do
      if (C >= 0) and (C < T.Width) then
        T.Lines[R][C + 1] := ' ';
  end;
end;

{ shows a text; an escape sequence must be complete within it }
procedure TerminalFeed(var T: TTerminal; const Text: string);
var
  I, Param, Code: Integer;
  FinalByte: Char;
  Params: array[0..3] of Integer;
  ParamCount, P: Integer;
  HasDigit: Boolean;
  Ch: Char;

  { reads a number at I, or gives Default }
  function ParseParam(Default: Integer): Integer;
  var
    V, Digits: Integer;
  begin
    V := 0;
    Digits := 0;
    while (I <= Length(Text)) and (Text[I] >= '0') and
        (Text[I] <= '9') do
    begin
      V := V * 10 + (Ord(Text[I]) - Ord('0'));
      Inc(Digits);
      Inc(I);
    end;
    if Digits = 0 then
      Result := Default
    else
      Result := V;
  end;

begin
  I := 1;
  while I <= Length(Text) do
  begin
    Ch := Text[I];
    { an escape sequence }
    if Ch = #27 then
    begin
      Inc(I);
      if I > Length(Text) then
        Break;
      { ESC [ takes numbers with semicolons between them and a final letter }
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
        { the last number has no semicolon after it }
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
        { most commands count from 1, and 0 or nothing means 1 }
        P := Params[0];
        if (ParamCount = 0) or (P = 0) then
          P := 1;
        { the cursor stays on the screen in all of these }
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
          { row and column, both counted from 1 }
          'H', 'f':
            begin
              { Params[0] is row if any digits were present; our
                collection above stores first param at [0] only when
                digits present. Row/col default handling: }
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
          { erase to the end, up to the cursor, or all of the screen }
          'J':
            begin
              { Params[0] holds 0 when no digits; erase mode }
              Code := Params[0];
              if ParamCount = 0 then
                Code := 0;
              case Code of
                { the rest of this line, then the whole lines below }
                0: begin
                     TerminalClearRange(T, T.CursorY, T.CursorX,
                       T.CursorY, T.Width - 1);
                     TerminalClearRange(T, T.CursorY + 1, 0,
                       T.Height - 1, T.Width - 1);
                   end;
                { the whole lines above, then this line up to the cursor }
                1: begin
                     TerminalClearRange(T, 0, 0, T.CursorY - 1,
                       T.Width - 1);
                     TerminalClearRange(T, T.CursorY, 0, T.CursorY,
                       T.CursorX);
                   end;
                2: TerminalClearRange(T, 0, 0, T.Height - 1,
                  T.Width - 1);
              end;
            end;
          { the same for the line of the cursor }
          'K':
            begin
              Code := Params[0];
              if ParamCount = 0 then
                Code := 0;
              case Code of
                0: TerminalClearRange(T, T.CursorY, T.CursorX,
                  T.CursorY, T.Width - 1);
                1: TerminalClearRange(T, T.CursorY, 0,
                  T.CursorY, T.CursorX);
                2: TerminalClearRange(T, T.CursorY, 0,
                  T.CursorY, T.Width - 1);
              end;
            end;
            else
              { SGR and others: ignore }
              ;
        end;
        Continue;
      end
      else
      begin
        { ESC followed by one (or two for charset designators) chars }
        if (Text[I] = '(') or (Text[I] = ')') then
          Inc(I);
        if I <= Length(Text) then
          Inc(I);
        Continue;
      end;
    end;
    { control characters }
    if Ord(Ch) < 32 then
    begin
      case Ch of
        #13: T.CursorX := 0;
        #10: TerminalAdvanceLine(T);
        #8:
          if T.CursorX > 0 then
            Dec(T.CursorX);
        #9:
          begin
            { to the next multiple of 8 }
            T.CursorX := ((T.CursorX div 8) + 1) * 8;
            if T.CursorX > T.Width - 1 then
              T.CursorX := T.Width - 1;
          end;
      end;
      Inc(I);
      Continue;
    end;
    { DEL shows nothing }
    if Ord(Ch) = 127 then
    begin
      Inc(I);
      Continue;
    end;
    { printable }
    T.Lines[T.CursorY][T.CursorX + 1] := Ch;
    { at the right edge go on in the next line at once }
    Inc(T.CursorX);
    if T.CursorX >= T.Width then
    begin
      T.CursorX := 0;
      TerminalAdvanceLine(T);
    end;
    Inc(I);
  end;
end;

{ one row without the blanks at its end }
function TerminalLine(const T: TTerminal; Row: Integer): string;
var
  Last: Integer;
begin
  if (Row < 0) or (Row > High(T.Lines)) then
    raise ETelnetError.Create('terminal row out of range');
  Result := T.Lines[Row];
  { rtrim copy for convenience }
  Last := Length(Result);
  while (Last > 0) and (Result[Last] = ' ') do
    Dec(Last);
  Result := Copy(Result, 1, Last);
end;

{ all rows, with line feeds between them }
function TerminalText(const T: TTerminal): string;
var
  R: Integer;
  LineText: string;
begin
  Result := '';
  for R := 0 to High(T.Lines) do
  begin
    LineText := TerminalLine(T, R);
    if R > 0 then
      Result := Result + #10;
    Result := Result + LineText;
  end;
end;

end.
