program test_lisa_formatx;

{ Console test runner for the lisa_formatx unit (Lisa Pascal dialect).
  Goldens mirror the FPC FormatX unit (CPython str semantics).
  NOT built in the verification environment (no Lisa
  toolchain); kept for the target. Exits 0 on success,
  1 on failure. }


uses lisa_formatx;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  B: lisa_Builder;
  S: lisa_ShortString;
  Parts: lisa_StringList;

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

  lisa_SBInit(B);
  Check(lisa_SBLength(B) = 0, 'builder empty');
  Check(lisa_SBAppend(B, 'hello'), 'append hello');
  Check(lisa_SBAppendChar(B, ' '), 'append space');
  Check(lisa_SBAppend(B, 'world'), 'append world');
  Check(lisa_SBAppendInt(B, 42), 'append int');
  Check(lisa_SBAppendInt(B, -7), 'append negative int');
  Check(lisa_SBLength(B) = 15, 'builder length tracks');
  lisa_SBToString(B, S);
  Check(S = 'hello world42-7', 'builder concat golden');
  Check(lisa_SBAppendLine(B, 'next'), 'append line');
  lisa_SBToString(B, S);
  Check(S = 'hello world42-7next' + #10, 'builder line golden');
  lisa_SBReset(B);
  Check(lisa_SBLength(B) = 0, 'builder reset');

  Check(lisa_FormatPadCenter('ab', 5, ' ') = '  ab ',
    'center 5 golden');
  Check(lisa_FormatPadCenter('ab', 6, ' ') = '  ab  ',
    'center 6 golden');
  Check(lisa_FormatPadCenter('a', 4, ' ') = ' a  ',
    'center 4 golden');
  Check(lisa_FormatPadCenter('abc', 7, ' ') = '  abc  ',
    'center 7 golden');
  Check(lisa_FormatPadRight('hi', 5, '.') = 'hi...', 'ljust golden');
  Check(lisa_FormatPadLeft('hi', 5, ' ') = '   hi', 'rjust golden');
  Check(lisa_FormatPadRight('hello', 3, ' ') = 'hello',
    'ljust no truncation golden');
  Check(lisa_FormatRepeat('ab', 3) = 'ababab', 'repeat golden');
  Check(lisa_FormatRepeat('ab', 0) = '', 'repeat zero golden');
  Check(lisa_FormatRepeat('ab', -2) = '', 'repeat negative golden');

  Parts[0] := 'a';
  Parts[1] := 'b';
  Parts[2] := 'c';
  Check(lisa_FormatJoin(Parts, 3, '-') = 'a-b-c', 'join golden');
  Check(lisa_FormatJoin(Parts, 0, '-') = '', 'join empty golden');
  Check(lisa_FormatJoin(Parts, 1, '-') = 'a', 'join single golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
