program test_tp_json;

{ Console test runner for the tp_json unit (Turbo Pascal).
  Goldens mirror CPython json behaviour (see FPC Json tests).
  Build: fpc test_tp_json.pas
  Exits 0 on success, 1 on failure. }

{$mode tp}

uses tp_json;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  D: tp_JsonDoc;
  Root, Idx: Integer;
  OutStr: string;
  Kids: tp_IntList;
  Keys: tp_StrList;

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

procedure CheckStr(Expected: string; Actual: string; Msg: TMsg);
begin
  Check(Expected = Actual, Msg);
  if Expected <> Actual then
    WriteLn('  expected [', Expected, '] got [', Actual, ']');
end;

begin
  PassCount := 0;
  FailCount := 0;

  { Parse + dump round trips }
  Check(tp_JsonParse(D, '{"a": [1, 2.5, true, null], "b": "x"}', Root),
    'parse object ok');
  Check(tp_JsonDump(D, Root, -1, True, OutStr), 'dump ok');
  CheckStr('{"a": [1, 2.5, true, null], "b": "x"}', OutStr,
    'roundtrip golden');
  Check(tp_JsonGet(D, Root, 'a', Idx), 'get a ok');
  Check(tp_JsonKindOf(D, Idx) = tp_JArray, 'kind array golden');
  Check(not tp_JsonGet(D, Root, 'missing', Idx), 'get missing fails');

  Check(tp_JsonParse(D, '[1,2,3]', Root), 'parse array ok');
  Check(tp_JsonDump(D, Root, -2, True, OutStr), 'dump compact ok');
  CheckStr('[1,2,3]', OutStr, 'compact golden');
  Check(tp_JsonDump(D, Root, 2, True, OutStr), 'dump pretty ok');
  CheckStr('[' + #10 + '  1,' + #10 + '  2,' + #10 + '  3' + #10 + ']',
    OutStr, 'pretty golden');

  Check(tp_JsonParse(D, '123', Root), 'parse int ok');
  Check(tp_JsonKindOf(D, Root) = tp_JInt, 'int kind golden');
  Check(tp_JsonDump(D, Root, -1, True, OutStr), 'dump int ok');
  CheckStr('123', OutStr, 'int golden');

  Check(tp_JsonParse(D, '-2.5', Root), 'parse float ok');
  Check(tp_JsonDump(D, Root, -1, True, OutStr), 'dump float ok');
  CheckStr('-2.5', OutStr, 'float golden');

  Check(tp_JsonParse(D, '0.1', Root), 'parse 0.1 ok');
  tp_JsonDump(D, Root, -1, True, OutStr);
  CheckStr('0.1', OutStr, 'float 0.1 golden');

  Check(tp_JsonParse(D, '"a\nb\t\"q\""', Root), 'parse escapes ok');
  Check(tp_JsonDump(D, Root, -1, True, OutStr), 'dump escapes ok');
  CheckStr('"a\nb\t\"q\""', OutStr, 'escapes golden');
  Check(tp_JsonParse(D, '"é"', Root), 'parse utf8 ok');
  Check(tp_JsonDump(D, Root, -1, True, OutStr), 'dump utf8 ok');
  CheckStr('"\u00e9"', OutStr, 'ensure_ascii golden');
  Check(tp_JsonDump(D, Root, -1, False, OutStr), 'dump raw utf8 ok');
  CheckStr('"é"', OutStr, 'raw utf8 golden');

  Check(tp_JsonParse(D, 'true', Root), 'parse true ok');
  tp_JsonDump(D, Root, -1, True, OutStr);
  CheckStr('true', OutStr, 'true golden');
  Check(tp_JsonParse(D, 'null', Root), 'parse null ok');
  tp_JsonDump(D, Root, -1, True, OutStr);
  CheckStr('null', OutStr, 'null golden');

  { Errors }
  Check(not tp_JsonParse(D, '{bad}', Root), 'bad object fails');
  Check(tp_JLastError = tp_JErrSyntax, 'syntax error code');
  Check(not tp_JsonParse(D, '[1,', Root), 'unterminated fails');
  Check(not tp_JsonParse(D, '{"a":1} extra', Root), 'trailing fails');
  Check(tp_JLastError = tp_JErrTrailing, 'trailing error code');
  Check(not tp_JsonParse(D, '"unterminated', Root),
    'unterminated string fails');

  { Constructors }
  tp_JsonInit(D);
  Kids.Count := 2;
  Kids.Values[0] := tp_JsonAddInt(D, 7);
  Kids.Values[1] := tp_JsonAddString(D, 'hi');
  Root := tp_JsonAddArray(D, Kids);
  Check(Root >= 0, 'add array ok');
  Check(tp_JsonDump(D, Root, -1, True, OutStr), 'dump built ok');
  CheckStr('[7, "hi"]', OutStr, 'built array golden');

  Kids.Count := 1;
  Kids.Values[0] := tp_JsonAddBool(D, False);
  Keys.Count := 1;
  Keys.Items[0] := 'k';
  Root := tp_JsonAddObject(D, Kids, Keys);
  Check(Root >= 0, 'add object ok');
  Check(tp_JsonDump(D, Root, -2, True, OutStr), 'dump built object ok');
  CheckStr('{"k":false}', OutStr, 'built object golden');
  Check(tp_JsonGet(D, Root, 'k', Idx), 'built get ok');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
