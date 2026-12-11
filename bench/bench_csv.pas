program bench_csv;
{ CSV parse+format benchmark: 50k rows x 4 cols. See bench/README.md. }
{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
uses SysUtils, Csv;
var
  Input: string;
  Rows: TStringsArray;
  OutText: string;
  I, Rep: Integer;
  T0: QWord;
  TotalMs: Int64;
  Checksum: Int64;
const
  N = 50000;
  REPS = 10;
begin
  Input := 'id,name,value,tag' + #10;
  for I := 1 to N do
    Input := Input + IntToStr(I) + ',item-' + IntToStr(I) + ',' +
      Format('%.2f', [I * 1.25]) + ',"tag, x"' + #10;
  TotalMs := 0;
  Rows := nil;
  for Rep := 1 to REPS do
  begin
    T0 := GetTickCount64;
    ParseCsv(Input, ExcelDialect, Rows);
    OutText := FormatCsv(Rows, ExcelDialect);
    TotalMs := TotalMs + (GetTickCount64 - T0);
  end;
  Checksum := 0;
  for I := 0 to High(Rows) do
    Checksum := Checksum + Length(Rows[I]);
  WriteLn('csv_roundtrip_fpc: rows=', Length(Rows), ' cols=', Length(Rows[0]),
    ' out_chars=', Length(OutText), ' checksum=', Checksum,
    ' avg_ms=', Format('%.1f', [TotalMs / REPS]));
end.
