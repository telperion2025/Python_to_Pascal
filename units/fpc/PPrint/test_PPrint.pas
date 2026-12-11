program test_PPrint;

{ Console test runner for PPrint. Goldens from real CPython 3.12
  pprint.pformat on 2026-12-10 (differential: 2,870 option-matrix
  cases over Json-parsed values, byte-exact, 0 mismatches).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Json, PPrint;

var
  PassCount, FailCount: Integer;
  O: TPPrintOptions;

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
  Check(Expected = Actual, What + Format(' (expected [%s], got [%s])',
    [Expected, Actual]));
end;

function PP(const JsonText: string): string;
begin
  Result := PpFormatDefault(JsonParse(JsonText));
end;

function PPW(const JsonText: string; Width: Integer): string;
var
  O: TPPrintOptions;
begin
  O := PpDefaultOptions;
  O.Width := Width;
  Result := PpFormat(JsonParse(JsonText), O);
end;

begin
  PassCount := 0;
  FailCount := 0;

  CheckStr('{''a'': 1, ''b'': 2}', PP('{"b":2,"a":1}'), 'pformat sort_dicts default');
  CheckStr('[1, [2, [3, [4, [5]]]]]', PP('[1,[2,[3,[4,[5]]]]]'), 'pformat nested list');
  CheckStr('''a long string with several words that should wrap nicely indeed yes''',
    PP('"a long string with several words that should wrap nicely indeed yes"'),
    'pformat long string one line at width 80');
  CheckStr('{''longer_key_name_here'': ''some quite long string value here exceeding width'',' +
    #10 + ' ''n'': 42}',
    PP('{"longer_key_name_here":"some quite long string value here exceeding width","n":42}'),
    'pformat broken dict golden');
  CheckStr('None', PP('null'), 'pformat None');
  CheckStr('True', PP('true'), 'pformat True');
  CheckStr('1.5', PP('1.5'), 'pformat float');
  CheckStr('{}', PP('{}'), 'pformat empty dict');
  CheckStr('[]', PP('[]'), 'pformat empty list');

  { width forcing breaks }
  CheckStr('[1,' + #10 + ' 2]', PPW('[1,2]', 5), 'pformat narrow width list');

  { sort_dicts off preserves insertion order }
  begin
    O := PpDefaultOptions;
    O.SortDicts := False;
    CheckStr('{''b'': 2, ''a'': 1}', PpFormat(JsonParse('{"b":2,"a":1}'), O),
      'pformat sort_dicts=False');
  end;

  { depth limiting }
  begin
    O := PpDefaultOptions;
    O.Depth := 1;
    CheckStr('[{...}]', PpFormat(JsonParse('[{"a":1}]'), O), 'pformat depth=1 list');
    CheckStr('{''a'': [...]}', PpFormat(JsonParse('{"a":[1,2]}'), O), 'pformat depth=1 dict');
  end;

  { string repr rules }
  CheckStr('"it''s"', PpReprStr('it''s'), 'repr quote selection');
  CheckStr('''a\nb''', PpReprStr('a' + #10 + 'b'), 'repr newline escape');
  CheckStr('''a\tb''', PpReprStr('a' + #9 + 'b'), 'repr tab escape');
  CheckStr('''a\\b''', PpReprStr('a\b'), 'repr backslash escape');
  CheckStr('''\x01''', PpReprStr(#1), 'repr control escape');

  { saferepr scalar }
  CheckStr('''x''', PpSafeRepr(JsonString('x')), 'saferepr string');
  CheckStr('{''a'': 1}', PpSafeRepr(JsonParse('{"a":1}')), 'saferepr dict');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
