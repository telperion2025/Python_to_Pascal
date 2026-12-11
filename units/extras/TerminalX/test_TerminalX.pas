program test_TerminalX;

{ Console test runner for TerminalX (units/extras). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, TerminalX;

var
  S: string;
  EMsg: string;
  Caught: Boolean;
  Rows: TTableRows;

procedure ResetCatch;
begin
  EMsg := '';
  Caught := False;
end;

begin
  S := StyledText('hi', ['1', '31']);
  CheckStr(#27 + '[1;31mhi' + #27 + '[0m', S, 'styled golden');
  CheckStr('hi', StyledText('hi', []), 'styled empty codes golden');
  CheckStr('31', FgBasicColor(1), 'fg basic golden');
  CheckStr('91', FgBasicColor(9), 'fg bright golden');
  CheckStr('44', BgBasicColor(4), 'bg basic golden');
  CheckStr('38;5;196', FgColor256(196), 'fg 256 golden');
  CheckStr('48;5;22', BgColor256(22), 'bg 256 golden');
  CheckStr('38;2;1;2;3', FgRgbColor(1, 2, 3), 'fg rgb golden');
  CheckStr('48;2;255;0;128', BgRgbColor(255, 0, 128), 'bg rgb golden');
  ResetCatch;
  try FgColor256(256);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('color index out of range', EMsg, 'color range msg golden');

  CheckStr(#27 + '[2;3H', CursorMoveTo(3, 2), 'cursor move golden');
  CheckStr(#27 + '[2A', CursorUp(2), 'cursor up golden');
  CheckStr(#27 + '[5C', CursorRight(5), 'cursor right golden');
  CheckStr(#27 + '[?25l', HideCursor, 'hide cursor golden');
  CheckStr(#27 + '[2J' + #27 + '[H', ClearScreenSeq, 'clear screen golden');
  CheckStr(#27 + '[2K', ClearLineSeq, 'clear line golden');
  ResetCatch;
  try CursorMoveTo(0, 1);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('cursor position must be >= 1', EMsg,
    'cursor pos msg golden');

  S := StyledText('hi', ['31']);
  CheckInt(2, VisibleLength(S), 'visible length styled golden');
  S := PadRightVisible(S, 5);
  CheckInt(5, VisibleLength(S), 'pad visible width golden');
  CheckStr('   ', Copy(S, Length(S) - 2, 3),
    'pad trailing spaces golden');

  CheckStr('[#####-----] 50%', ProgressBarString(0.5, 10),
    'progress half golden');
  CheckStr('[----------] 0%', ProgressBarString(0, 10),
    'progress zero golden');
  CheckStr('[####] 100%', ProgressBarString(1.5, 4),
    'progress clamp golden');
  CheckStr('[##------] 25%', ProgressBarString(0.25, 8),
    'progress quarter golden');

  SetLength(Rows, 2);
  Rows[0] := ['Al', '3'];
  Rows[1] := ['Bo', '22'];
  S := RenderTable(['Name', 'Age'], Rows);
  CheckStr('Name | Age' + #10 +
    '-----+----' + #10 +
    'Al   | 3  ' + #10 +
    'Bo   | 22 ' + #10, S, 'render table golden');

  if TestFinish <> 0 then
    Halt(1);
end.
