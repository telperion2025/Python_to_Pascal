program test_mac_json;

{ Console test runner for the mac_json unit (Macintosh Pascal).
  Goldens mirror CPython json behaviour (see FPC Json tests).
  Build: fpc test_mac_json.pas
  Exits 0 on success, 1 on failure. }

{$mode macpas}

uses mac_json;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  D: mac_JsonDoc;
  Root, Idx: Integer;
  OutStr: string;
  Kids: mac_IntList;
  Keys: mac_StrList;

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
  Check(mac_JsonParse(D, '{"a": [1, 2.5, true, null], "b": "x"}', Root),
    'parse object ok');
  Check(mac_JsonDump(D, Root, -1, True, OutStr), 'dump ok');
  CheckStr('{"a": [1, 2.5, true, null], "b": "x"}', OutStr,
    'roundtrip golden');
  Check(mac_JsonGet(D, Root, 'a', Idx), 'get a ok');
  Check(mac_JsonKindOf(D, Idx) = mac_JArray, 'kind array golden');
  Check(not mac_JsonGet(D, Root, 'missing', Idx), 'get missing fails');

  Check(mac_JsonParse(D, '[1,2,3]', Root), 'parse array ok');
  Check(mac_JsonDump(D, Root, -2, True, OutStr), 'dump compact ok');
  CheckStr('[1,2,3]', OutStr, 'compact golden');
  Check(mac_JsonDump(D, Root, 2, True, OutStr), 'dump pretty ok');
  CheckStr('[' + #10 + '  1,' + #10 + '  2,' + #10 + '  3' + #10 + ']',
    OutStr, 'pretty golden');

  Check(mac_JsonParse(D, '123', Root), 'parse int ok');
  Check(mac_JsonKindOf(D, Root) = mac_JInt, 'int kind golden');
  Check(mac_JsonDump(D, Root, -1, True, OutStr), 'dump int ok');
  CheckStr('123', OutStr, 'int golden');

  Check(mac_JsonParse(D, '-2.5', Root), 'parse float ok');
  Check(mac_JsonDump(D, Root, -1, True, OutStr), 'dump float ok');
  CheckStr('-2.5', OutStr, 'float golden');

  Check(mac_JsonParse(D, '0.1', Root), 'parse 0.1 ok');
  mac_JsonDump(D, Root, -1, True, OutStr);
  CheckStr('0.1', OutStr, 'float 0.1 golden');

  Check(mac_JsonParse(D, '"a\nb\t\"q\""', Root), 'parse escapes ok');
  Check(mac_JsonDump(D, Root, -1, True, OutStr), 'dump escapes ok');
  CheckStr('"a\nb\t\"q\""', OutStr, 'escapes golden');
  Check(mac_JsonParse(D, '"é"', Root), 'parse utf8 ok');
  Check(mac_JsonDump(D, Root, -1, True, OutStr), 'dump utf8 ok');
  CheckStr('"\u00e9"', OutStr, 'ensure_ascii golden');
  Check(mac_JsonDump(D, Root, -1, False, OutStr), 'dump raw utf8 ok');
  CheckStr('"é"', OutStr, 'raw utf8 golden');

  Check(mac_JsonParse(D, 'true', Root), 'parse true ok');
  mac_JsonDump(D, Root, -1, True, OutStr);
  CheckStr('true', OutStr, 'true golden');
  Check(mac_JsonParse(D, 'null', Root), 'parse null ok');
  mac_JsonDump(D, Root, -1, True, OutStr);
  CheckStr('null', OutStr, 'null golden');

  { Errors }
  Check(not mac_JsonParse(D, '{bad}', Root), 'bad object fails');
  Check(mac_JLastError = mac_JErrSyntax, 'syntax error code');
  Check(not mac_JsonParse(D, '[1,', Root), 'unterminated fails');
  Check(not mac_JsonParse(D, '{"a":1} extra', Root), 'trailing fails');
  Check(mac_JLastError = mac_JErrTrailing, 'trailing error code');
  Check(not mac_JsonParse(D, '"unterminated', Root),
    'unterminated string fails');

  { Constructors }
  mac_JsonInit(D);
  Kids.Count := 2;
  Kids.Values[0] := mac_JsonAddInt(D, 7);
  Kids.Values[1] := mac_JsonAddString(D, 'hi');
  Root := mac_JsonAddArray(D, Kids);
  Check(Root >= 0, 'add array ok');
  Check(mac_JsonDump(D, Root, -1, True, OutStr), 'dump built ok');
  CheckStr('[7, "hi"]', OutStr, 'built array golden');

  Kids.Count := 1;
  Kids.Values[0] := mac_JsonAddBool(D, False);
  Keys.Count := 1;
  Keys.Items[0] := 'k';
  Root := mac_JsonAddObject(D, Kids, Keys);
  Check(Root >= 0, 'add object ok');
  Check(mac_JsonDump(D, Root, -2, True, OutStr), 'dump built object ok');
  CheckStr('{"k":false}', OutStr, 'built object golden');
  Check(mac_JsonGet(D, Root, 'k', Idx), 'built get ok');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
