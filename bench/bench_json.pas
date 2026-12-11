program bench_json;
{ JSON dump benchmark: 5000 objects, compact. See bench/README.md. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses SysUtils, Json;
var
  Root: TJsonValue;
  Items: array of TJsonValue;
  I, Rep: Integer;
  S: string;
  T0: QWord;
  TotalMs: Int64;
const
  N = 5000;
  REPS = 20;
begin
  SetLength(Items, N);
  for I := 0 to N - 1 do
    Items[I] := JsonObject(['name', 'value', 'score'],
      [JsonString('item-' + IntToStr(I) + ' padding padding padding'),
       JsonNumber(I * 1.5), JsonInt(I)]);
  Root := JsonArray(Items);
  TotalMs := 0;
  for Rep := 1 to REPS do
  begin
    T0 := GetTickCount64;
    S := JsonDump(Root, -1, True, True, False, True);
    TotalMs := TotalMs + (GetTickCount64 - T0);
  end;
  WriteLn('json_dump_fpc: chars=', Length(S),
    ' avg_ms=', Format('%.1f', [TotalMs / REPS]));
end.
