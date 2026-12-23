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
  V := Json.JsonParse(
    '{"name": "demo", "values": [0.1, 1.5, 1e308], ' +
    '"nested": {"ok": true, "nothing": null}}');
  WriteLn('parsed name: ', Json.JsonGet(V, 'name').StringValue);
  WriteLn('compact: ', Json.JsonDump(V));
  WriteLn('pretty:');
  WriteLn(Json.JsonDump(V, 2));

  { exact float repr at the range edges }
  One := 1;
  Move(One, MinSubnormal, SizeOf(MinSubnormal));
  WriteLn('DBL_MAX dump: ',
    Json.JsonDump(Json.JsonNumber(1.7976931348623157e308)));
  WriteLn('min subnormal dump: ',
    Json.JsonDump(Json.JsonNumber(MinSubnormal)));
  PointOne := 0.1;
  WriteLn('roundtrip 0.1 bits equal: ',
    Json.JsonParse('0.1').NumberValue = PointOne);
end.
