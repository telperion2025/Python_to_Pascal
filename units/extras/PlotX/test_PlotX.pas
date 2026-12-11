program test_PlotX;

{ Console test runner for PlotX (units/extras). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, PlotX;

var
  S: string;
  EMsg: string;
  Caught: Boolean;

procedure ResetCatch;
begin
  EMsg := '';
  Caught := False;
end;

begin
  S := RenderAsciiPlot('Demo', [0, 1, 2], [0, 1, 4], 9, 3);
  CheckStr('Demo' + #10 +
    '+---------+' + #10 +
    '|      ***|' + #10 +
    '|  ****   |' + #10 +
    '|**       |' + #10 +
    '+---------+' + #10 +
    '-0.1    2.1' + #10, S, 'ascii plot golden');

  S := RenderAsciiBars('Sales', ['Q1', 'Q22'], [50, 100], 10);
  CheckStr('Sales' + #10 +
    'Q1  | ##### 50' + #10 +
    'Q22 | ########## 100' + #10, S, 'ascii bars golden');

  S := RenderSvgLinePlot('', [0, 10], [0, 100], 220, 120);
  CheckStr('<svg xmlns="http://www.w3.org/2000/svg" width="220" height="120" viewBox="0 0 220 120">' +
    '<polyline fill="none" stroke="black" points="19.09,105.45 200.91,14.55"/></svg>',
    S, 'svg plot golden');

  S := RenderSvgLinePlot('T & <x>', [0, 1], [0, 1], 110, 60);
  Check(Pos('<text x="10" y="14">T &amp; &lt;x&gt;</text>', S) > 0,
    'svg title escape golden');

  ResetCatch;
  try RenderAsciiPlot('x', [1], [1, 2], 5, 3);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('xs and ys must have the same length', EMsg,
    'plot length mismatch golden');

  ResetCatch;
  try RenderAsciiPlot('x', [], [], 5, 3);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('no data', EMsg, 'plot empty golden');

  if TestFinish <> 0 then
    Halt(1);
end.
