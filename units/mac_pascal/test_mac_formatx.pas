program test_mac_formatx;

{ Console test runner for the mac_formatx unit (Macintosh Pascal dialect).
  Goldens mirror the FPC FormatX unit (CPython str semantics).
  Build: fpc test_mac_formatx.pas
  Exits 0 on success, 1 on failure. }

{$mode macpas}

uses mac_formatx;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  B: mac_Builder;
  S: mac_ShortString;
  Parts: mac_StringList;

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

  mac_SBInit(B);
  Check(mac_SBLength(B) = 0, 'builder empty');
  Check(mac_SBAppend(B, 'hello'), 'append hello');
  Check(mac_SBAppendChar(B, ' '), 'append space');
  Check(mac_SBAppend(B, 'world'), 'append world');
  Check(mac_SBAppendInt(B, 42), 'append int');
  Check(mac_SBAppendInt(B, -7), 'append negative int');
  Check(mac_SBLength(B) = 15, 'builder length tracks');
  mac_SBToString(B, S);
  Check(S = 'hello world42-7', 'builder concat golden');
  Check(mac_SBAppendLine(B, 'next'), 'append line');
  mac_SBToString(B, S);
  Check(S = 'hello world42-7next' + #10, 'builder line golden');
  mac_SBReset(B);
  Check(mac_SBLength(B) = 0, 'builder reset');

  Check(mac_FormatPadCenter('ab', 5, ' ') = '  ab ',
    'center 5 golden');
  Check(mac_FormatPadCenter('ab', 6, ' ') = '  ab  ',
    'center 6 golden');
  Check(mac_FormatPadCenter('a', 4, ' ') = ' a  ',
    'center 4 golden');
  Check(mac_FormatPadCenter('abc', 7, ' ') = '  abc  ',
    'center 7 golden');
  Check(mac_FormatPadRight('hi', 5, '.') = 'hi...', 'ljust golden');
  Check(mac_FormatPadLeft('hi', 5, ' ') = '   hi', 'rjust golden');
  Check(mac_FormatPadRight('hello', 3, ' ') = 'hello',
    'ljust no truncation golden');
  Check(mac_FormatRepeat('ab', 3) = 'ababab', 'repeat golden');
  Check(mac_FormatRepeat('ab', 0) = '', 'repeat zero golden');
  Check(mac_FormatRepeat('ab', -2) = '', 'repeat negative golden');

  Parts[0] := 'a';
  Parts[1] := 'b';
  Parts[2] := 'c';
  Check(mac_FormatJoin(Parts, 3, '-') = 'a-b-c', 'join golden');
  Check(mac_FormatJoin(Parts, 0, '-') = '', 'join empty golden');
  Check(mac_FormatJoin(Parts, 1, '-') = 'a', 'join single golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
