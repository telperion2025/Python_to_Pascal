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
  { a tree of records comes out of the text }
  V := Json.JsonParse(
    '{"name": "demo", "values": [0.1, 1.5, 1e308], ' +
    '"nested": {"ok": true, "nothing": null}}');
  WriteLn('parsed name: ', Json.JsonGet(V, 'name').StringValue);
  { without a second argument all is on one line }
  WriteLn('compact: ', Json.JsonDump(V));
  WriteLn('pretty:');
  { 2 is the indent }
  WriteLn(Json.JsonDump(V, 2));

  { One is the smallest number above 0 when its bits are read as a Double }
  { exact float repr at the range edges }
  One := 1;
  Move(One, MinSubnormal, SizeOf(MinSubnormal));
  WriteLn('DBL_MAX dump: ',
    Json.JsonDump(Json.JsonNumber(1.7976931348623157e308)));
  WriteLn('min subnormal dump: ',
    Json.JsonDump(Json.JsonNumber(MinSubnormal)));
  { the comparison is exact, no tolerance is needed }
  PointOne := 0.1;
  WriteLn('roundtrip 0.1 bits equal: ',
    Json.JsonParse('0.1').NumberValue = PointOne);
end.
