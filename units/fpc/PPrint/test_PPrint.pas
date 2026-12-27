program test_PPrint;

{ Console test runner for PPrint. Goldens from real CPython 3.12
  pprint.pformat on 2026-12-10 (differential: 2,870 option-matrix
  cases over Json-parsed values, byte-exact, 0 mismatches).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, PyIO, Json, Pickle, ReprLib, Sys, PPrint;

{$I pprint_goldens.inc}
{$I objects_goldens.inc}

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


{ ---- CPython 3.12.13 goldens over the full value model
  (src/pprint_goldens.py): the value arrives pickled. ---- }

function FromHex(const H: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(H) div 2);
  for I := 0 to High(Result) do
    Result[I] := StrToInt('$' + Copy(H, 2 * I + 1, 2));
end;

{$I ../ReprLib/objects_build.inc}

function RunPpCase(const C: string): string;
var
  J, D: TJsonValue;
  Op: TPPrintOptions;
begin
  J := JsonParse(C);
  Op := PpDefaultOptions;
  Op.Width := JsonGet(J, 'w').IntValue;
  Op.Indent := JsonGet(J, 'i').IntValue;
  D := JsonGet(J, 'd');
  if D.Kind = jkNull then
    Op.Depth := 0
  else
    Op.Depth := D.IntValue;
  Op.Compact := JsonGet(J, 'c').BoolValue;
  Op.SortDicts := JsonGet(J, 's').BoolValue;
  Op.UnderscoreNumbers := JsonGet(J, 'u').BoolValue;
  try
    if J.Keys[High(J.Keys)] = 'v' then
      Exit(PPrint.PpFormatValue(BuildObject(JsonGet(J, 'v')), Op));
    Result := PpFormatValue(
      PickleLoads(FromHex(JsonGet(J, 'p').StringValue)), Op);
  except
    on E: EPyCompareError do
      Result := 'E:TypeError:' + E.Message;
    on E: EPPrintError do
      Result := 'E:ValueError:' + E.Message;
  end;
end;

{ the forms that write into a stream }
procedure TestStreams;
var
  Dest: TStringIO;
  Before: TTextIOBase;
  D: TPickleValue;
begin
  D := Pickle.PickleDict;
  Pickle.PickleDictSet(D, Pickle.PickleStr('b'), Pickle.PickleInt(1));
  Pickle.PickleDictSet(D, Pickle.PickleStr('a'), Pickle.PickleInt(2));
  Dest := TStringIO.Create;
  PPrint.PpPrintValue(D, PPrint.PpDefaultOptions, Dest);
  PPrint.Pp(D, Dest);
  Before := Sys.SysStdout;
  Sys.SysStdout := Dest;
  PPrint.Pp(D);
  Sys.SysStdout := Before;
  CheckStr('{''a'': 2, ''b'': 1}'#10'{''b'': 1, ''a'': 2}'#10 +
    '{''b'': 1, ''a'': 2}'#10, Dest.GetValue, 'pprint and pp');
  Dest.Free;
  Check(not PPrint.PpIsRecursive(D), 'isrecursive');
end;

procedure TestGoldens;
var
  J: TJsonValue;
  I, Bad: Integer;
  Got: string;
begin
  Bad := 0;
  for I := 0 to PpCaseCount - 1 do
  begin
    Got := RunPpCase(PpCases[I]);
    if Got <> PpExpected[I] then
    begin
      Inc(Bad);
      if Bad <= 12 then
        WriteLn('golden ', I, ': ', Copy(PpCases[I], 1, 200), LineEnding,
          '  got      ', Copy(Got, 1, 700), LineEnding,
          '  expected ', Copy(PpExpected[I], 1, 700));
    end;
    Check(Got = PpExpected[I], 'pprint golden ' + IntToStr(I));
    J := Json.JsonParse(PpCases[I]);
    if J.Keys[High(J.Keys)] = 'r' then
      Check(PPrint.PpIsReadable(Pickle.PickleLoads(FromHex(
        Json.JsonGet(J, 'p').StringValue))) =
        Json.JsonGet(J, 'r').BoolValue, 'isreadable ' + IntToStr(I));
  end;
end;

{ the collection types (src/reprlib_objects_goldens.py) }
procedure TestObjects;
var
  I, Bad: Integer;
  Got: string;
begin
  Bad := 0;
  for I := 0 to PpObjCount - 1 do
  begin
    Got := RunPpCase(PpObjCases[I]);
    if Got <> PpObjExpected[I] then
    begin
      Inc(Bad);
      if Bad <= 12 then
        WriteLn('object ', I, ': ', Copy(PpObjCases[I], 1, 300), LineEnding,
          '  got      ', Copy(Got, 1, 700), LineEnding,
          '  expected ', Copy(PpObjExpected[I], 1, 700));
    end;
    Check(Got = PpObjExpected[I], 'pprint object ' + IntToStr(I));
  end;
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

  TestGoldens;
  TestObjects;
  TestStreams;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
