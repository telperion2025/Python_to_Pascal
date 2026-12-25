program test_YamlX;

{ Console test runner for YamlX (units/extras). Expected values
  from real PyYAML 6.0.3 (probed 2026-12-11). Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, YamlX;

var
  V, M: TYamlValue;
  Docs: TYamlArray;
  Got: TYamlValue;
  EMsg: string;
  Caught: Boolean;
  S: string;

procedure ResetCatch;
begin
  EMsg := '';
  Caught := False;
end;

begin
  { basic mapping + multiline plain }
  V := ParseYaml('a: 1' + #10 + 'b: two' + #10 +
    'multi: first' + #10 + '  second' + #10 + '  third' + #10 +
    'next: 1' + #10);
  Check(V.Kind = ykMap, 'basic is map golden');
  Check(YMapGetInt(V, 'a') = 1, 'basic int golden');
  Check(YMapGet(V, 'b', Got) and (Got.S = 'two'), 'basic text golden');
  Check(YMapGet(V, 'multi', Got) and
    (Got.S = 'first second third'), 'plain multiline golden');

  { scalar resolution table }
  V := ParseYaml('~');
  Check(V.Kind = ykNull, 'null tilde golden');
  V := ParseYaml('Null');
  Check(V.Kind = ykNull, 'null word golden');
  V := ParseYaml('yes');
  Check((V.Kind = ykBool) and V.B, 'yes bool golden');
  V := ParseYaml('Off');
  Check((V.Kind = ykBool) and not V.B, 'Off bool golden');
  V := ParseYaml('0777');
  Check((V.Kind = ykInt) and (V.I = 511), 'octal golden');
  V := ParseYaml('0xFF');
  Check((V.Kind = ykInt) and (V.I = 255), 'hex golden');
  V := ParseYaml('1_000');
  Check((V.Kind = ykInt) and (V.I = 1000), 'underscore int golden');
  V := ParseYaml('1.5');
  Check((V.Kind = ykFloat) and (V.F = 1.5), 'float golden');
  V := ParseYaml('1e3');
  Check((V.Kind = ykText) and (V.S = '1e3'), '1e3 stays text golden');
  V := ParseYaml('.inf');
  Check((V.Kind = ykFloat) and (V.F > 1e308), 'inf golden');
  V := ParseYaml('1:30');
  Check((V.Kind = ykInt) and (V.I = 90), 'sexagesimal int golden');
  V := ParseYaml('12:30:00');
  Check((V.Kind = ykInt) and (V.I = 45000),
    'sexagesimal hms golden');
  V := ParseYaml('2024-01-15');
  Check((V.Kind = ykText) and (V.S = '2024-01-15'),
    'timestamp as text golden');
  V := ParseYaml('');
  Check(V.Kind = ykNull, 'empty doc null golden');

  { collections }
  V := ParseYaml('- a' + #10 + '- - nested' + #10 +
    '  - deep' + #10 + '- b' + #10);
  Check((V.Kind = ykSeq) and (Length(V.Items) = 3) and
    (V.Items[1].Items[1].S = 'deep'), 'nested seq golden');
  V := ParseYaml('- name: x' + #10 + '  v: 1' + #10 +
    '- name: y' + #10 + '  v: 2' + #10);
  Check((Length(V.Items) = 2) and
    YMapGet(V.Items[1], 'name', Got) and (Got.S = 'y'),
    'seq of maps golden');
  V := ParseYaml('[1, 2]');
  Check((V.Kind = ykSeq) and (V.Items[1].I = 2), 'flow seq golden');
  V := ParseYaml('{a: 1}');
  Check(YMapGetInt(V, 'a') = 1, 'flow map golden');

  { block scalars }
  V := ParseYaml('k: |' + #10 + '  line1' + #10 + '  line2' + #10);
  Check(YMapGet(V, 'k', Got) and (Got.S = 'line1' + #10 + 'line2' + #10),
    'literal block golden');
  V := ParseYaml('k: |-' + #10 + '  line1' + #10 + '  line2' + #10);
  Check(YMapGet(V, 'k', Got) and (Got.S = 'line1' + #10 + 'line2'),
    'literal strip golden');
  V := ParseYaml('k: >' + #10 + '  line1' + #10 + '  line2' + #10 +
    #10 + '  para2' + #10);
  Check(YMapGet(V, 'k', Got) and
    (Got.S = 'line1 line2' + #10 + 'para2' + #10),
    'folded block golden');

  { anchors, aliases, merge }
  V := ParseYaml('x: &base 5' + #10 + 'y: *base' + #10);
  Check(YMapGetInt(V, 'y') = 5, 'alias golden');
  V := ParseYaml('base: &b' + #10 + '  a: 1' + #10 +
    '  c: 2' + #10 + 'derived:' + #10 + '  <<: *b' + #10 +
    '  c: 3' + #10);
  Check(YMapGet(V, 'derived', Got) and
    (YMapGetInt(Got, 'a') = 1) and
    (YMapGetInt(Got, 'c') = 3), 'merge key golden');
  ResetCatch;
  try ParseYaml('a: *missing' + #10);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  Check(Pos('undefined alias', EMsg) > 0, 'undefined alias msg golden');

  { comments / quotes }
  V := ParseYaml('# top' + #10 + 'a: 1 # inline' + #10 +
    'b: "# not comment"' + #10);
  Check(YMapGet(V, 'b', Got) and (Got.S = '# not comment'),
    'comment handling golden');
  V := ParseYaml('a: ''it''''s''' + #10);
  Check(YMapGet(V, 'a', Got) and (Got.S = 'it''s'),
    'single quote escape golden');
  V := ParseYaml('a: "tab\tnl\n"' + #10);
  Check(YMapGet(V, 'a', Got) and (Got.S = 'tab' + #9 + 'nl' + #10),
    'double quote escapes golden');

  { duplicate keys last wins, key order }
  V := ParseYaml('z: 1' + #10 + 'a: 2' + #10 + 'z: 3' + #10);
  Check(YMapGetInt(V, 'z') = 3, 'dup keys last wins golden');
  Check((V.Keys[0].S = 'z') and (V.Keys[1].S = 'a'),
    'key order golden');

  { tags }
  V := ParseYaml('a: !!str 42' + #10);
  Check(YMapGet(V, 'a', Got) and (Got.Kind = ykText) and
    (Got.S = '42'), 'tag str golden');
  V := ParseYaml('a: !!int "42"' + #10);
  Check(YMapGetInt(V, 'a') = 42, 'tag int golden');

  { multi-document }
  Docs := ParseYamlAll('---' + #10 + 'a: 1' + #10 +
    '---' + #10 + 'b: 2' + #10);
  Check((Length(Docs) = 2) and (YMapGetInt(Docs[1], 'b') = 2),
    'multi doc golden');

  { errors }
  ResetCatch;
  try ParseYaml('a:' + #10 + #9 + 'b: 1' + #10);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  Check(Pos('cannot start any token', EMsg) > 0, 'tab indent msg golden');
  ResetCatch;
  try ParseYaml('a: 1' + #10 + ' b: 2' + #10);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('mapping values are not allowed here', EMsg,
    'bad indent msg golden');
  ResetCatch;
  try ParseYaml('a: [1, 2' + #10);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  Check(Pos('flow', EMsg) > 0, 'unclosed flow msg golden');

  { dumping }
  M := YMapEmpty;
  YMapSet(M, YText('a'), YInt(1));
  V := YSeqEmpty;
  YSeqAppend(V, YInt(1));
  YSeqAppend(V, YInt(2));
  YMapSet(M, YText('b'), V);
  V := YMapEmpty;
  YMapSet(V, YText('d'), YNull);
  YMapSet(M, YText('c'), V);
  CheckStr('a: 1' + #10 + 'b:' + #10 + '- 1' + #10 + '- 2' + #10 +
    'c:' + #10 + '  d: null' + #10, DumpYaml(M), 'dump simple map golden');

  M := YMapEmpty;
  YMapSet(M, YText('k'), YText('yes'));
  CheckStr('k: ''yes''' + #10, DumpYaml(M), 'dump yes quoted golden');
  M := YMapEmpty;
  YMapSet(M, YText('k'), YText('123'));
  CheckStr('k: ''123''' + #10, DumpYaml(M), 'dump numeric quoted golden');
  M := YMapEmpty;
  YMapSet(M, YText('k'), YText('a: b # c'));
  CheckStr('k: ''a: b # c''' + #10, DumpYaml(M),
    'dump special quoted golden');
  M := YMapEmpty;
  YMapSet(M, YText('k'), YText(''));
  CheckStr('k: ''''' + #10, DumpYaml(M), 'dump empty string golden');
  M := YMapEmpty;
  YMapSet(M, YText('k'), YText('line1' + #10 + 'line2'));
  CheckStr('k: "line1\nline2"' + #10, DumpYaml(M),
    'dump multiline golden');
  M := YMapEmpty;
  YMapSet(M, YText('t'), YBool(True));
  YMapSet(M, YText('x'), YFloat(1.5));
  YMapSet(M, YText('y'), YFloat(2.0));
  CheckStr('t: true' + #10 + 'x: 1.5' + #10 + 'y: 2.0' + #10,
    DumpYaml(M), 'dump scalars golden');
  V := YSeqEmpty;
  M := YMapEmpty;
  YMapSet(M, YText('a'), YInt(1));
  YSeqAppend(V, M);
  M := YMapEmpty;
  YMapSet(M, YText('b'), YInt(2));
  YSeqAppend(V, M);
  CheckStr('- a: 1' + #10 + '- b: 2' + #10, DumpYaml(V),
    'dump list of maps golden');
  M := YMapEmpty;
  YMapSet(M, YText('a'), YSeqEmpty);
  YMapSet(M, YText('b'), YMapEmpty);
  CheckStr('a: []' + #10 + 'b: {}' + #10, DumpYaml(M),
    'dump empty collections golden');

  { roundtrip }
  V := ParseYaml(DumpYaml(M));
  Check(YMapGet(V, 'a', Got) and (Got.Kind = ykSeq),
    'dump roundtrip golden');

  { the results are those of PyYAML 6.0.3 }
  V := YamlX.ParseYaml('a: >'#10'  x'#10#10'    more'#10#10'  y'#10);
  Check(YamlX.YMapGet(V, 'a', Got), 'folded lines with more indent, key');
  CheckStr('x'#10#10'  more'#10#10'y'#10, Got.S,
    'folded lines with more indent');
  V := YamlX.ParseYaml('a: | # 3 items'#10'  one'#10'  two'#10);
  Check(YamlX.YMapGet(V, 'a', Got), 'comment after the block sign, key');
  CheckStr('one'#10'two'#10, Got.S, 'comment after the block sign');
  V := YamlX.ParseYaml('a: >+'#10'  one'#10'  two'#10#10);
  Check(YamlX.YMapGet(V, 'a', Got),
    'folded text keeps its last blank lines, key');
  CheckStr('one two'#10#10, Got.S, 'folded text keeps its last blank lines');
  CheckStr('one'#10' two'#10,
    YamlX.ParseYaml('--- |2'#10'  one'#10'   two'#10).S,
    'indent sign at the top');
  V := YamlX.ParseYaml('- &a {x: 1, z: 5}'#10'- &b {x: 2}'#10 +
    '- {}'#10'- z: 7'#10'  <<: [*a, *b]'#10);
  CheckStr('x: 1'#10'z: 7'#10, YamlX.DumpYaml(V.Items[3]),
    'the first merged mapping wins');
  V := YamlX.ParseYaml('[&a [], *a, !!str 12, !!int "7"]');
  Check((V.Items[1].Kind = ykSeq) and (V.Items[1].Items = nil),
    'anchor of an empty list');
  Check((V.Items[2].Kind = ykText) and (V.Items[2].S = '12'),
    'text tag in a list');
  Check((V.Items[3].Kind = ykInt) and (V.Items[3].I = 7),
    'number tag in a list');

  if TestFinish <> 0 then
    Halt(1);
end.
