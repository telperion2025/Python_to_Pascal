program test_tp_formatx;

{ Console test runner for the tp_formatx unit (Turbo Pascal dialect).
  Goldens mirror the FPC FormatX unit (CPython str semantics).
  Build: fpc test_tp_formatx.pas
  Exits 0 on success, 1 on failure. }

{$mode tp}

uses tp_formatx;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  B: tp_Builder;
  S: tp_ShortString;
  Parts: tp_StringList;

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

begin
  PassCount := 0;
  FailCount := 0;

  tp_SBInit(B);
  Check(tp_SBLength(B) = 0, 'builder empty');
  Check(tp_SBAppend(B, 'hello'), 'append hello');
  Check(tp_SBAppendChar(B, ' '), 'append space');
  Check(tp_SBAppend(B, 'world'), 'append world');
  Check(tp_SBAppendInt(B, 42), 'append int');
  Check(tp_SBAppendInt(B, -7), 'append negative int');
  Check(tp_SBLength(B) = 15, 'builder length tracks');
  tp_SBToString(B, S);
  Check(S = 'hello world42-7', 'builder concat golden');
  Check(tp_SBAppendLine(B, 'next'), 'append line');
  tp_SBToString(B, S);
  Check(S = 'hello world42-7next' + #10, 'builder line golden');
  tp_SBReset(B);
  Check(tp_SBLength(B) = 0, 'builder reset');

  Check(tp_FormatPadCenter('ab', 5, ' ') = '  ab ',
    'center 5 golden');
  Check(tp_FormatPadCenter('ab', 6, ' ') = '  ab  ',
    'center 6 golden');
  Check(tp_FormatPadCenter('a', 4, ' ') = ' a  ',
    'center 4 golden');
  Check(tp_FormatPadCenter('abc', 7, ' ') = '  abc  ',
    'center 7 golden');
  Check(tp_FormatPadRight('hi', 5, '.') = 'hi...', 'ljust golden');
  Check(tp_FormatPadLeft('hi', 5, ' ') = '   hi', 'rjust golden');
  Check(tp_FormatPadRight('hello', 3, ' ') = 'hello',
    'ljust no truncation golden');
  Check(tp_FormatRepeat('ab', 3) = 'ababab', 'repeat golden');
  Check(tp_FormatRepeat('ab', 0) = '', 'repeat zero golden');
  Check(tp_FormatRepeat('ab', -2) = '', 'repeat negative golden');

  Parts[0] := 'a';
  Parts[1] := 'b';
  Parts[2] := 'c';
  Check(tp_FormatJoin(Parts, 3, '-') = 'a-b-c', 'join golden');
  Check(tp_FormatJoin(Parts, 0, '-') = '', 'join empty golden');
  Check(tp_FormatJoin(Parts, 1, '-') = 'a', 'join single golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
