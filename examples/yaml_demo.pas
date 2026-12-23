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
  Text := 'app: demo' + #10 +
    'replicas: 3' + #10 +
    'features:' + #10 +
    '  - fast' + #10 +
    '  - exact' + #10 +
    'limits:' + #10 +
    '  ratio: 1.5' + #10 +
    '  enabled: true' + #10;
  V := YamlX.ParseYaml(Text);
  if YamlX.YMapGet(V, 'app', Got) then
    WriteLn('app = ', Got.S);
  if YamlX.YMapGet(V, 'replicas', Got) then
    WriteLn('replicas = ', Got.I);
  WriteLn('--- canonical dump ---');
  Write(YamlX.DumpYaml(V));
end.
