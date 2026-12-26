program yaml_demo;

{ YamlX demo: parse a small YAML document, look values up,
  and dump it back in canonical block form. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, YamlX;

var
  V, Got: TYamlValue;
  Text: string;

begin
  { a mapping with a list and a second mapping in it }
  Text := 'app: demo' + #10 +
    'replicas: 3' + #10 +
    'features:' + #10 +
    '  - fast' + #10 +
    '  - exact' + #10 +
    'limits:' + #10 +
    '  ratio: 1.5' + #10 +
    '  enabled: true' + #10;
  V := YamlX.ParseYaml(Text);
  { YMapGet tells whether the key is there and puts its value into Got }
  if YamlX.YMapGet(V, 'app', Got) then
    { the unit has found out the types: S is the text of a string, I an
      integer }
    WriteLn('app = ', Got.S);
  if YamlX.YMapGet(V, 'replicas', Got) then
    WriteLn('replicas = ', Got.I);
  { the same data written in one fixed form, whatever the layout of the source
    was }
  WriteLn('--- canonical dump ---');
  Write(YamlX.DumpYaml(V));
end.
