program test_Traceback;

{ Console test runner for Traceback. Expected values from
  real CPython 3.12 traceback probed 2026-12-13.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, Traceback;

type
  EMyError = class(Exception);

var
  PassCount, FailCount: Integer;
  Info, Inner: TExcInfo;
  Lines: TStringArray;
  Joined: string;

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

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

function JoinLines(const Arr: TStringArray): string;
var
  J: Integer;
begin
  Result := '';
  for J := 0 to High(Arr) do
    Result := Result + Arr[J];
end;

function Frame(const FN: string; LN: Integer;
  const NM, Text: string): TFrameInfo;
begin
  Result.Filename := FN;
  Result.Lineno := LN;
  Result.Name := NM;
  Result.Line := Text;
end;

begin
  PassCount := 0;
  FailCount := 0;

  FillChar(Info, SizeOf(Info), 0);
  Info.ExcTypeName := 'ValueError';
  Info.Message := 'bad things';
  SetLength(Info.Frames, 1);
  Info.Frames[0] := Frame('<stdin>', 6, '<module>', '');

  Lines := FormatExceptionOnly(Info);
  CheckStr('ValueError: bad things' + #10, JoinLines(Lines),
    'exception only golden');

  Lines := FormatException(Info);
  CheckStr('Traceback (most recent call last):' + #10 +
    '  File "<stdin>", line 6, in <module>' + #10 +
    'ValueError: bad things' + #10, JoinLines(Lines),
    'format exception golden');

  CheckStr('Traceback (most recent call last):' + #10 +
    '  File "<stdin>", line 6, in <module>' + #10 +
    'ValueError: bad things' + #10, FormatExc(Info),
    'format_exc golden');

  Lines := FormatTb(Info.Frames);
  CheckStr('  File "<stdin>", line 6, in <module>' + #10,
    JoinLines(Lines), 'format_tb golden');

  { frame with source line }
  Info.Frames[0].Line := '    raise ValueError(x)   ';
  Lines := FormatFrameLine(Info.Frames[0]);
  CheckStr('  File "<stdin>", line 6, in <module>' + #10 +
    '    raise ValueError(x)' + #10, JoinLines(Lines),
    'frame source golden');

  Lines := FormatStack(Info.Frames);
  CheckStr('  File "<stdin>", line 6, in <module>' + #10 +
    '    raise ValueError(x)' + #10, JoinLines(Lines),
    'format_stack golden');

  { syntax error rendering (probed) }
  FillChar(Info, SizeOf(Info), 0);
  Info.ExcTypeName := 'SyntaxError';
  Info.Message := 'invalid syntax';
  Info.IsSyntaxError := True;
  Info.SyntaxFilename := 'myfile.py';
  Info.SyntaxLineno := 1;
  Info.SyntaxText := 'x = = 1';
  Info.SyntaxOffset := 5;
  Info.SyntaxEndOffset := 0;
  Lines := FormatExceptionOnly(Info);
  CheckStr('  File "myfile.py", line 1' + #10 +
    '    x = = 1' + #10 +
    '        ^' + #10 +
    'SyntaxError: invalid syntax' + #10, JoinLines(Lines),
    'syntax only golden');

  { caret span }
  Info.SyntaxEndOffset := 8;
  Lines := FormatExceptionOnly(Info);
  CheckStr('  File "myfile.py", line 1' + #10 +
    '    x = = 1' + #10 +
    '        ^^^' + #10 +
    'SyntaxError: invalid syntax' + #10, JoinLines(Lines),
    'syntax span golden');

  { exception chaining: __context__ }
  FillChar(Inner, SizeOf(Inner), 0);
  Inner.ExcTypeName := 'KeyError';
  Inner.Message := '''k''';
  SetLength(Inner.Frames, 1);
  Inner.Frames[0] := Frame('app.py', 10, 'run', 'd[k]');
  FillChar(Info, SizeOf(Info), 0);
  Info.ExcTypeName := 'RuntimeError';
  Info.Message := 'wrap failed';
  SetLength(Info.Frames, 1);
  Info.Frames[0] := Frame('app.py', 20, 'main', '');
  Info.Context := @Inner;
  Info.IsCause := False;
  Joined := FormatExc(Info);
  CheckStr('Traceback (most recent call last):' + #10 +
    '  File "app.py", line 10, in run' + #10 +
    '    d[k]' + #10 +
    'KeyError: ''k''' + #10 +
    #10 +
    'During handling of the above exception, another exception occurred:' + #10 +
    #10 +
    'Traceback (most recent call last):' + #10 +
    '  File "app.py", line 20, in main' + #10 +
    'RuntimeError: wrap failed' + #10, Joined,
    'chain context golden');

  { exception chaining: __cause__ }
  Info.IsCause := True;
  Joined := FormatExc(Info);
  Check(Pos('The above exception was the direct cause of ' +
    'the following exception:', Joined) > 0, 'chain cause golden');

  { MakeExcInfo }
  Info := MakeExcInfo(EMyError.Create('custom boom'));
  CheckStr('EMyError', Info.ExcTypeName, 'make info class golden');
  CheckStr('custom boom', Info.Message, 'make info msg golden');
  Lines := FormatExceptionOnly(Info);
  CheckStr('EMyError: custom boom' + #10, JoinLines(Lines),
    'make info only golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
