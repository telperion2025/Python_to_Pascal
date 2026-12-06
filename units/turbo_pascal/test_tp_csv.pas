program test_tp_csv;

{ Console test runner for the tp_csv unit (Turbo Pascal).
  Goldens were generated from real CPython csv on 2026-12-06.
  Build: fpc test_tp_csv.pas
  Exits 0 on success, 1 on failure. }

{$mode tp}

uses tp_csv;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  D: tp_Dialect;
  Rows: tp_RowList;
  OutStr: string;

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

procedure SetRow(RowIdx: Integer; const F0: string;
  const F1: string; const F2: string; const F3: string;
  N: Integer);
var
  I: Integer;
begin
  Rows.Rows[RowIdx].Count := N;
  if N >= 1 then
    Rows.Rows[RowIdx].Fields[0] := F0;
  if N >= 2 then
    Rows.Rows[RowIdx].Fields[1] := F1;
  if N >= 3 then
    Rows.Rows[RowIdx].Fields[2] := F2;
  if N >= 4 then
    Rows.Rows[RowIdx].Fields[3] := F3;
  I := 0;
  if I <> 0 then
    Rows.Rows[RowIdx].Count := I;
end;

begin
  PassCount := 0;
  FailCount := 0;

  D := tp_ExcelDialect;
  Check(D.Delimiter = ',', 'excel delimiter golden');
  D := tp_ExcelTabDialect;
  Check(D.Delimiter = #9, 'excel-tab delimiter golden');
  D := tp_UnixDialect;
  Check(D.Lineterminator = #10, 'unix terminator golden');
  Check(D.Quoting = tp_QUOTE_ALL, 'unix quoting golden');

  D := tp_ExcelDialect;
  Check(tp_ParseCsv('a,"b,c",d' + #13#10 + '1,2,3' + #10, D, Rows),
    'parse ok');
  Check(Rows.Count = 2, 'parse rows golden');
  Check((Rows.Rows[0].Fields[1] = 'b,c') and
    (Rows.Rows[0].Fields[2] = 'd'), 'parse quoted golden');
  Check(Rows.Rows[1].Fields[2] = '3', 'parse row2 golden');

  Check(tp_ParseCsv('"a ""x"" b",c' + #10, D, Rows), 'parse doubled ok');
  CheckStr('a "x" b', Rows.Rows[0].Fields[0], 'parse doubled golden');

  D.SkipInitialSpace := True;
  Check(tp_ParseCsv('a, b, c' + #10, D, Rows), 'parse skipinitial ok');
  CheckStr('b', Rows.Rows[0].Fields[1], 'skipinitialspace golden');
  D := tp_ExcelDialect;

  Check(tp_ParseCsv('a,"b' + #10 + 'c",d' + #10, D, Rows),
    'parse multiline quoted ok');
  CheckStr('b' + #10 + 'c', Rows.Rows[0].Fields[1],
    'parse multiline golden');

  Check(tp_ParseCsv('a,b,', D, Rows), 'parse trailing delim ok');
  Check((Rows.Rows[0].Count = 3) and (Rows.Rows[0].Fields[2] = ''),
    'parse trailing golden');
  Check(tp_ParseCsv('', D, Rows), 'parse empty ok');
  Check(Rows.Count = 0, 'parse empty rows golden');

  D.Strict := True;
  Check(not tp_ParseCsv('"abc"x,1' + #10, D, Rows),
    'strict after quote fails');
  Check(tp_LastError = tp_CErrStrict, 'strict error code');
  Check(not tp_ParseCsv('"abc,1' + #10, D, Rows),
    'strict unterminated fails');
  D := tp_ExcelDialect;
  Check(tp_ParseCsv('"abc"x,1' + #10, D, Rows), 'nonstrict after quote ok');
  CheckStr('abcx', Rows.Rows[0].Fields[0], 'nonstrict appends golden');

  { Writer }
  Rows.Count := 1;
  SetRow(0, 'a', 'b,c', 'd"e', 'f' + #10 + 'g', 4);
  Check(tp_FormatCsv(Rows, D, OutStr), 'format minimal ok');
  CheckStr('a,"b,c","d""e","f' + #10 + 'g"' + #13#10, OutStr,
    'format minimal golden');

  D.Quoting := tp_QUOTE_ALL;
  Rows.Count := 1;
  SetRow(0, 'a', 'b', '', '', 2);
  Check(tp_FormatCsv(Rows, D, OutStr), 'format all ok');
  CheckStr('"a","b"' + #13#10, OutStr, 'format all golden');

  D := tp_ExcelDialect;
  D.Quoting := tp_QUOTE_NONE;
  D.EscapeChar := '\';
  Rows.Count := 1;
  SetRow(0, 'a,b', 'c', '', '', 2);
  Check(tp_FormatCsv(Rows, D, OutStr), 'format none ok');
  CheckStr('a\,b,c' + #13#10, OutStr, 'format none golden');

  D.EscapeChar := #0;
  Check(not tp_FormatCsv(Rows, D, OutStr), 'format none no escape fails');
  Check(tp_LastError = tp_CErrEscape, 'escape error code');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
