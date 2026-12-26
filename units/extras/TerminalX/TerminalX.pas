unit TerminalX;

{ TerminalX - terminal styling helpers (original design,
  units/extras): ANSI SGR styling, cursor movement, visible-
  width measurement/padding, progress bars, and plain-text
  tables. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  ETerminalError = class(Exception);

  TTableRows = array of TStringArray;

const
  tsReset = '0';
  tsBold = '1';
  tsDim = '2';
  tsItalic = '3';
  tsUnderline = '4';
  tsReverse = '7';

function FgBasicColor(Index: Integer): string;
function BgBasicColor(Index: Integer): string;
function FgColor256(N: Integer): string;
function BgColor256(N: Integer): string;
function FgRgbColor(R, G, B: Integer): string;
function BgRgbColor(R, G, B: Integer): string;
function StyledText(const Text: string;
  const Codes: array of string): string;
function CursorMoveTo(Col, Row: Integer): string;
function CursorUp(N: Integer): string;
function CursorDown(N: Integer): string;
function CursorRight(N: Integer): string;
function CursorLeft(N: Integer): string;
function CursorSave: string;
function CursorRestore: string;
function HideCursor: string;
function ShowCursor: string;
function ClearScreenSeq: string;
function ClearLineSeq: string;
function VisibleLength(const S: string): Integer;
function PadRightVisible(const S: string;
  Width: Integer): string;
function ProgressBarString(Fraction: Double;
  Width: Integer): string;
function RenderTable(const Headers: TStringArray;
  const Rows: TTableRows): string;

implementation

const
  ESC = #27;

function CheckColorIndex(N: Integer): Integer;
begin
  { the palette of a terminal has 256 entries }
  if (N < 0) or (N > 255) then
    raise ETerminalError.Create('color index out of range');
  Result := N;
end;

function CheckByteValue(N: Integer): Integer;
begin
  { one part of an RGB colour }
  if (N < 0) or (N > 255) then
    raise ETerminalError.Create('color component out of range');
  Result := N;
end;

function FgBasicColor(Index: Integer): string;
begin
  { 0 to 7 are the normal colours (30 to 37), 8 to 15 the bright ones (90 to
    97) }
  CheckColorIndex(Index);
  if Index < 8 then
    Result := IntToStr(30 + Index)
  else
    Result := IntToStr(82 + Index);
end;

function BgBasicColor(Index: Integer): string;
begin
  { the same for the background: 40 to 47 and 100 to 107 }
  CheckColorIndex(Index);
  if Index < 8 then
    Result := IntToStr(40 + Index)
  else
    Result := IntToStr(92 + Index);
end;

function FgColor256(N: Integer): string;
begin
  { 38;5;n chooses a text colour from the palette of 256 }
  Result := '38;5;' + IntToStr(CheckColorIndex(N));
end;

function BgColor256(N: Integer): string;
begin
  { 48;5;n is the same for the background }
  Result := '48;5;' + IntToStr(CheckColorIndex(N));
end;

function FgRgbColor(R, G, B: Integer): string;
begin
  { 38;2;r;g;b is a text colour given by its three parts }
  Result := '38;2;' + IntToStr(CheckByteValue(R)) + ';' +
    IntToStr(CheckByteValue(G)) + ';' +
    IntToStr(CheckByteValue(B));
end;

function BgRgbColor(R, G, B: Integer): string;
begin
  { 48;2;r;g;b is the same for the background }
  Result := '48;2;' + IntToStr(CheckByteValue(R)) + ';' +
    IntToStr(CheckByteValue(G)) + ';' +
    IntToStr(CheckByteValue(B));
end;

function StyledText(const Text: string;
  const Codes: array of string): string;
var
  I: Integer;
  CodeStr: string;
begin
  { no style: the text goes out without escape codes }
  if Length(Codes) = 0 then
    Exit(Text);
  CodeStr := '';
  for I := 0 to High(Codes) do
  begin
    { an empty code would mean 0, which resets all styles }
    if Codes[I] = '' then
      raise ETerminalError.Create('empty style code');
    if I > 0 then
      CodeStr := CodeStr + ';';
    CodeStr := CodeStr + Codes[I];
  end;
  { the codes, the text, and a reset so that what follows is plain }
  Result := ESC + '[' + CodeStr + 'm' + Text + ESC + '[0m';
end;

function CursorMoveTo(Col, Row: Integer): string;
begin
  { the terminal counts rows and columns from 1 }
  if (Col < 1) or (Row < 1) then
    raise ETerminalError.Create('cursor position must be >= 1');
  { the row comes first in the sequence }
  Result := ESC + '[' + IntToStr(Row) + ';' +
    IntToStr(Col) + 'H';
end;

function CursorUp(N: Integer): string;
begin
  Result := ESC + '[' + IntToStr(N) + 'A';
end;

function CursorDown(N: Integer): string;
begin
  Result := ESC + '[' + IntToStr(N) + 'B';
end;

function CursorRight(N: Integer): string;
begin
  Result := ESC + '[' + IntToStr(N) + 'C';
end;

function CursorLeft(N: Integer): string;
begin
  Result := ESC + '[' + IntToStr(N) + 'D';
end;

function CursorSave: string;
begin
  Result := ESC + '[s';
end;

function CursorRestore: string;
begin
  Result := ESC + '[u';
end;

{ mode 25 is the visibility of the cursor: l switches it off, h on }
function HideCursor: string;
begin
  Result := ESC + '[?25l';
end;

function ShowCursor: string;
begin
  Result := ESC + '[?25h';
end;

function ClearScreenSeq: string;
begin
  { erase everything, then go to the upper left corner }
  Result := ESC + '[2J' + ESC + '[H';
end;

function ClearLineSeq: string;
begin
  { erase the whole line; the cursor stays where it is }
  Result := ESC + '[2K';
end;

function VisibleLength(const S: string): Integer;
var
  I: Integer;
  InCsi: Boolean;
begin
  Result := 0;
  InCsi := False;
  I := 1;
  while I <= Length(S) do
  begin
    { ESC [ starts a control sequence that takes no room on the screen }
    if (S[I] = ESC) and (I < Length(S)) and
      (S[I + 1] = '[') then
    begin
      InCsi := True;
      Inc(I, 2);
      Continue;
    end;
    if InCsi then
    begin
      { a sequence ends with the first character from @ to the tilde }
      if (S[I] >= '@') and (S[I] <= '~') then
        InCsi := False;
      Inc(I);
      Continue;
    end;
    { all other bytes count as one column, so a letter of several UTF-8 bytes
      counts more than once }
    Inc(Result);
    Inc(I);
  end;
end;

function PadRightVisible(const S: string;
  Width: Integer): string;
var
  VL: Integer;
begin
  Result := S;
  VL := VisibleLength(S);
  { blanks for the visible width only; escape codes are not counted }
  while VL < Width do
  begin
    Result := Result + ' ';
    Inc(VL);
  end;
end;

function ProgressBarString(Fraction: Double;
  Width: Integer): string;
var
  F, Clamped: Double;
  Filled, Pct: Integer;
begin
  if Width < 1 then
    raise ETerminalError.Create('width must be positive');
  F := Fraction;
  { written with NOT, so that NaN also becomes 0 }
  if not (F >= 0) then
    Clamped := 0
  else if F > 1 then
    Clamped := 1
  else
    Clamped := F;
  { rounded to the nearest whole character and percent }
  Filled := Trunc(Clamped * Width + 0.5);
  Pct := Trunc(Clamped * 100 + 0.5);
  Result := '[' + StringOfChar('#', Filled) +
    StringOfChar('-', Width - Filled) + '] ' +
    IntToStr(Pct) + '%';
end;

function RenderTable(const Headers: TStringArray;
  const Rows: TTableRows): string;
var
  Cols, I, J, W: Integer;
  Widths: array of Integer;
  Line, Sep: string;

  function CellLine(const Cells: TStringArray): string;
  var
    K: Integer;
  begin
    Result := '';
    for K := 0 to Cols - 1 do
    begin
      if K > 0 then
        Result := Result + ' | ';
      { a row that is too short gets empty cells }
      if K <= High(Cells) then
        Result := Result + PadRightVisible(Cells[K], Widths[K])
      else
        Result := Result + PadRightVisible('', Widths[K]);
    end;
  end;

begin
  Cols := Length(Headers);
  if Cols = 0 then
    { no columns, no table }
    Exit('');
  SetLength(Widths, Cols);
  { each column is as wide as its widest visible text }
  for I := 0 to Cols - 1 do
    Widths[I] := VisibleLength(Headers[I]);
  for I := 0 to High(Rows) do
    for J := 0 to Cols - 1 do
      if J <= High(Rows[I]) then
      begin
        W := VisibleLength(Rows[I][J]);
        if W > Widths[J] then
          Widths[J] := W;
      end;
  Result := CellLine(Headers) + #10;
  { the line between head and rows, with a + where the columns meet }
  Sep := '';
  for I := 0 to Cols - 1 do
  begin
    if I > 0 then
      Sep := Sep + '-+-';
    Sep := Sep + StringOfChar('-', Widths[I]);
  end;
  Result := Result + Sep + #10;
  for I := 0 to High(Rows) do
    Result := Result + CellLine(Rows[I]) + #10;
  { without effect; it only keeps the compiler from reporting an unused
    variable }
  Line := '';
  Line := Line;
end;

end.
