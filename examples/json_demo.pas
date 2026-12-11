program json_demo;

{ Json demo: parse, inspect, dump (compact and pretty),
  and exact float formatting at the edges of the range. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Json;

var
  V: TJsonValue;
  MinSubnormal: Double;
  One: UInt64;
  PointOne: Double;

begin
  V := JsonParse(
    '{"name": "demo", "values": [0.1, 1.5, 1e308], ' +
    '"nested": {"ok": true, "nothing": null}}');
  WriteLn('parsed name: ', JsonGet(V, 'name').StringValue);
  WriteLn('compact: ', JsonDump(V));
  WriteLn('pretty:');
  WriteLn(JsonDump(V, 2));

  { exact float repr at the range edges }
  One := 1;
  Move(One, MinSubnormal, SizeOf(MinSubnormal));
  WriteLn('DBL_MAX dump: ',
    JsonDump(JsonNumber(1.7976931348623157e308)));
  WriteLn('min subnormal dump: ',
    JsonDump(JsonNumber(MinSubnormal)));
  PointOne := 0.1;
  WriteLn('roundtrip 0.1 bits equal: ',
    JsonParse('0.1').NumberValue = PointOne);
end.
