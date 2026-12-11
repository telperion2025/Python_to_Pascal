program test_Csv;

{ Console test runner for the Csv unit.
  Golden values were generated from real CPython 3.12 (Lib/csv.py +
  _csv) on 2026-12-06. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Csv;

var
  PassCount, FailCount: Integer;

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

function RowIs(const Rows: TStringsArray; R: Integer;
  const Expected: array of string): Boolean;
var
  I: Integer;
begin
  Result := (R >= 0) and (R <= High(Rows)) and
    (Length(Rows[R]) = Length(Expected));
  if Result then
    for I := 0 to High(Expected) do
      if Rows[R][I] <> Expected[I] then
        Result := False;
end;

var
  Rows: TStringsArray;
  Names: TStringArray;
  Extras: TStringsArray;
  D: TDialect;
  Raised: Boolean;
  S: string;

begin
  PassCount := 0;
  FailCount := 0;

  // === Reader goldens (excel dialect) ===

  ParseCsv('a,b,c' + #10 + '1,2,3' + #10, ExcelDialect, Rows);
  Check((Length(Rows) = 2) and RowIs(Rows, 0, ['a', 'b', 'c']) and
    RowIs(Rows, 1, ['1', '2', '3']), 'basic golden');
  ParseCsv('a' + #10 + #10 + 'b' + #10, ExcelDialect, Rows);
  Check((Length(Rows) = 3) and RowIs(Rows, 0, ['a']) and
    (Length(Rows[1]) = 0) and RowIs(Rows, 2, ['b']),
    'blank line golden');
  ParseCsv('', ExcelDialect, Rows);
  Check(Length(Rows) = 0, 'empty input golden');
  ParseCsv('a,b', ExcelDialect, Rows);
  Check((Length(Rows) = 1) and RowIs(Rows, 0, ['a', 'b']),
    'no trailing newline golden');
  ParseCsv('"a""b",c' + #10, ExcelDialect, Rows);
  Check(RowIs(Rows, 0, ['a"b', 'c']), 'doubled quote golden');
  ParseCsv('"a' + #10 + 'b",c' + #10, ExcelDialect, Rows);
  Check(RowIs(Rows, 0, ['a' + #10 + 'b', 'c']), 'quoted newline golden');
  ParseCsv('"ab"cd,e' + #10, ExcelDialect, Rows);
  Check(RowIs(Rows, 0, ['abcd', 'e']), 'junk after quote non-strict golden');
  ParseCsv('"abc', ExcelDialect, Rows);
  Check(RowIs(Rows, 0, ['abc']), 'eof in quote non-strict golden');
  ParseCsv('a, b' + #10, ExcelDialect, Rows);
  Check(RowIs(Rows, 0, ['a', ' b']), 'space kept golden');
  ParseCsv('a,b' + #13#10 + 'c,d' + #13#10, ExcelDialect, Rows);
  Check((Length(Rows) = 2) and RowIs(Rows, 1, ['c', 'd']), 'crlf golden');

  D := ExcelDialect;
  D.SkipInitialSpace := True;
  ParseCsv('a, b,  c' + #10, D, Rows);
  Check(RowIs(Rows, 0, ['a', 'b', 'c']), 'skipinitialspace golden');
  D := ExcelDialect;
  D.EscapeChar := '\';
  ParseCsv('a\,b,c' + #10, D, Rows);
  Check(RowIs(Rows, 0, ['a,b', 'c']), 'escapechar golden');
  D := ExcelDialect;
  D.Quoting := QUOTE_NONE;
  D.EscapeChar := '\';
  ParseCsv('"a",b' + #10, D, Rows);
  Check(RowIs(Rows, 0, ['"a"', 'b']), 'quote_none reading golden');

  ParseCsvNamed('a' + #9 + 'b' + #10, 'excel-tab', Rows);
  Check(RowIs(Rows, 0, ['a', 'b']), 'excel-tab dialect golden');

  // === Writer goldens ===

  Rows := nil;
  SetLength(Rows, 2);
  Rows[0] := nil; SetLength(Rows[0], 2);
  Rows[0][0] := 'a'; Rows[0][1] := 'b,c';
  Rows[1] := nil; SetLength(Rows[1], 2);
  Rows[1][0] := 'd"e'; Rows[1][1] := 'f' + #10 + 'g';
  S := FormatCsv(Rows, ExcelDialect);
  Check(S = 'a,"b,c"' + #13#10 + '"d""e","f' + #10 + 'g"' + #13#10,
    'write minimal golden');

  Rows[0][0] := 'a'; Rows[0][1] := '1';
  SetLength(Rows, 1);
  D := ExcelDialect; D.Quoting := QUOTE_ALL;
  Check(FormatCsv(Rows, D) = '"a","1"' + #13#10, 'write QUOTE_ALL golden');
  D.Quoting := QUOTE_STRINGS;
  Check(FormatCsv(Rows, D) = '"a","1"' + #13#10, 'write QUOTE_STRINGS golden');
  D := ExcelDialect; D.Quoting := QUOTE_NONE; D.EscapeChar := '\';
  SetLength(Rows[0], 1);
  Rows[0][0] := 'a,b';
  Check(FormatCsv(Rows, D) = 'a\,b' + #13#10, 'write QUOTE_NONE escape golden');
  D := ExcelDialect; D.Quoting := QUOTE_ALL;
  D.DoubleQuote := False; D.EscapeChar := '\';
  Rows[0][0] := 'a"b';
  Check(FormatCsv(Rows, D) = '"a\"b"' + #13#10,
    'write no-doublequote escape golden');
  D := ExcelDialect; D.Lineterminator := ';';
  Rows[0][0] := 'a';
  Check(FormatCsv(Rows, D) = 'a;', 'write lineterminator golden');
  Check(FormatCsvNamed(Rows, 'unix') = '"a"' + #10,
    'write unix dialect golden');

  // === Dict reader/writer goldens ===

  ParseCsvDict('a,b' + #10 + '1,2' + #10 + '3' + #10 + '4,5,6' + #10,
    ExcelDialect, Names, Rows, Extras);
  Check((Length(Names) = 2) and (Names[0] = 'a') and (Names[1] = 'b'),
    'dictreader fieldnames golden');
  Check((Length(Rows) = 3) and RowIs(Rows, 0, ['1', '2']) and
    RowIs(Rows, 1, ['3', '']) and RowIs(Rows, 2, ['4', '5']),
    'dictreader rows golden');
  Check((Length(Extras[2]) = 1) and (Extras[2][0] = '6') and
    (Length(Extras[0]) = 0), 'dictreader extras golden');

  Names := nil;
  SetLength(Names, 2);
  Names[0] := 'a'; Names[1] := 'b';
  Rows := nil;
  SetLength(Rows, 1);
  Rows[0] := nil; SetLength(Rows[0], 2);
  Rows[0][0] := '1'; Rows[0][1] := '2';
  Check(FormatCsvDict(Names, Rows, ExcelDialect, True) =
    'a,b' + #13#10 + '1,2' + #13#10, 'dictwriter header golden');
  Check(FormatCsvDict(Names, Rows, ExcelDialect, False) =
    '1,2' + #13#10, 'dictwriter no header golden');

  // === Dialect registry ===

  Check(GetDialect('excel').Delimiter = ',', 'registry excel delimiter');
  Check(GetDialect('unix').Lineterminator = #10, 'registry unix lineterminator');
  D := ExcelDialect;
  D.Delimiter := ';';
  RegisterDialect('semi', D);
  ParseCsvNamed('a;b' + #10, 'semi', Rows);
  Check(RowIs(Rows, 0, ['a', 'b']), 'registered dialect golden');
  UnregisterDialect('semi');
  try
    GetDialect('semi');
    Check(False, 'unregistered dialect raises (no exception)');
  except
    on E: ECsvError do
      Check(E.Message = 'unknown dialect', 'unregistered dialect raises');
  end;
  Check(GetFieldSizeLimit = 131072, 'default field size limit golden');

  // === Errors ===

  D := ExcelDialect;
  D.Strict := True;
  try
    ParseCsv('"ab"cd,e' + #10, D, Rows);
    Check(False, 'junk after quote strict raises (no exception)');
  except
    on E: ECsvError do
      Check(E.Message = ''','' expected after ''"''',
        'junk after quote strict raises');
  end;
  try
    ParseCsv('"abc', D, Rows);
    Check(False, 'eof in quote strict raises (no exception)');
  except
    on E: ECsvError do
      Check(E.Message = 'unexpected end of data',
        'eof in quote strict raises');
  end;
  try
    ParseCsv('a,b' + #13 + 'c,d' + #13, ExcelDialect, Rows);
    Check(False, 'lone CR raises (no exception)');
  except
    on E: ECsvError do
      Check(E.Message =
        'new-line character seen in unquoted field - do you need to open the file with newline=''''?',
        'lone CR raises');
  end;
  SetFieldSizeLimit(3);
  try
    ParseCsv('abcd' + #10, ExcelDialect, Rows);
    Check(False, 'field limit raises (no exception)');
  except
    on E: ECsvError do
      Check(E.Message = 'field larger than field limit (3)',
        'field limit raises');
  end;
  SetFieldSizeLimit(131072);
  try
    Rows := nil;
    SetLength(Rows, 1);
    Rows[0] := nil; SetLength(Rows[0], 1);
    Rows[0][0] := 'a,b';
    D := ExcelDialect; D.Quoting := QUOTE_NONE;
    FormatCsv(Rows, D);
    Check(False, 'write none no-escape raises (no exception)');
  except
    on E: ECsvError do
      Check(E.Message = 'need to escape, but no escapechar set',
        'write none no-escape raises');
  end;
  try
    Rows := nil;
    SetLength(Rows, 1);
    Rows[0] := nil; SetLength(Rows[0], 1);
    Rows[0][0] := 'a"b';
    D := ExcelDialect; D.Quoting := QUOTE_ALL; D.DoubleQuote := False;
    FormatCsv(Rows, D);
    Check(False, 'write quote no-escape raises (no exception)');
  except
    on E: ECsvError do
      Check(E.Message = 'need to escape, but no escapechar set',
        'write quote no-escape raises');
  end;
  try
    GetDialect('nope');
    Check(False, 'unknown dialect raises (no exception)');
  except
    on E: ECsvError do
      Check(E.Message = 'unknown dialect', 'unknown dialect raises');
  end;
  try
    Names := nil;
    SetLength(Names, 1);
    Names[0] := 'a';
    Rows := nil;
    SetLength(Rows, 1);
    Rows[0] := nil; SetLength(Rows[0], 2);
    Rows[0][0] := '1'; Rows[0][1] := '2';
    FormatCsvDict(Names, Rows, ExcelDialect, False);
    Check(False, 'dictwriter extra fields raises (no exception)');
  except
    on E: ECsvError do
      Check(E.Message = 'dict contains fields not in fieldnames',
        'dictwriter extra fields raises');
  end;

  // === Sniffer goldens (CPython csv.Sniffer probes) ===

  D := SniffCsvDialectDefault('a,b,c' + #10 + '1,2,3' + #10 + '4,5,6' + #10);
  Check(D.Delimiter = ',', 'sniff comma delimiter golden');
  Check(not D.DoubleQuote and not D.SkipInitialSpace,
    'sniff comma flags golden');
  D := SniffCsvDialectDefault('a;b;c' + #10 + '1;2;3' + #10);
  Check(D.Delimiter = ';', 'sniff semicolon delimiter golden');
  D := SniffCsvDialectDefault('a' + #9 + 'b' + #9 + 'c' + #10 +
    '1' + #9 + '2' + #9 + '3' + #10);
  Check(D.Delimiter = #9, 'sniff tab delimiter golden');
  D := SniffCsvDialectDefault('a:b:c' + #10 + '1:2:3' + #10);
  Check(D.Delimiter = ':', 'sniff colon delimiter golden');
  D := SniffCsvDialectDefault('a|b|c' + #10 + '1|2|3' + #10);
  Check(D.Delimiter = '|', 'sniff pipe delimiter golden');
  D := SniffCsvDialectDefault('"a","b"' + #10 + '"1","2"' + #10);
  Check((D.Delimiter = ',') and (D.QuoteChar = '"'),
    'sniff quoted comma golden');
  D := SniffCsvDialectDefault('''a'',''b''' + #10 + '''1'',''2''' + #10);
  Check((D.Delimiter = ',') and (D.QuoteChar = ''''),
    'sniff single-quoted comma golden');
  D := SniffCsvDialectDefault('"a ""x"" b","c"' + #10 + '"1","2"' + #10);
  Check(D.DoubleQuote, 'sniff doubled quotes golden');
  D := SniffCsvDialectDefault('a, b, c' + #10 + '1, 2, 3' + #10);
  Check((D.Delimiter = ',') and D.SkipInitialSpace,
    'sniff skipinitialspace golden');
  D := SniffCsvDialect('a;b;c' + #10 + '1;2;3' + #10, ';');
  Check(D.Delimiter = ';', 'sniff restricted delimiters golden');
  Raised := False;
  try
    SniffCsvDialect('a;b;c' + #10 + '1;2;3' + #10, ',');
  except
    on E: ECsvError do
    begin
      Raised := True;
      Check(E.Message = 'Could not determine delimiter',
        'sniff restricted miss message golden');
    end;
  end;
  Check(Raised, 'sniff restricted miss raises');

  Check(SniffHasHeader('a,b,c' + #10 + '1,2,3' + #10),
    'has_header true golden');
  Check(not SniffHasHeader('1,2,3' + #10 + '4,5,6' + #10),
    'has_header numeric first row golden');
  Check(SniffHasHeader('aa,bb' + #10 + 'ccc,ddd' + #10),
    'has_header strings golden');
  Check(SniffHasHeader('a,b,c' + #10),
    'has_header single row golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
