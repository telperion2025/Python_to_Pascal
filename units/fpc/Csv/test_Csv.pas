program test_Csv;

{ Console test runner for the Csv unit.
  Golden values were generated from real CPython 3.12 (Lib/csv.py +
  _csv) on 2026-12-06. Since 2026-12-17 csv_goldens.inc
  (src/csv_goldens.py, recorded from CPython 3.12.13) drives the
  reader (file and list-of-lines input), the writer over None/bool/
  int/float/str values, DictReader/DictWriter, dialect validation
  and the Sniffer across random dialects, including their error
  paths; TestGoldens checks them all. Exits 0 on success, 1 on
  failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Json, Csv;

{$I csv_goldens.inc}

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


{ --- CPython-recorded goldens (csv_goldens.inc) --- }

function ExcName(E: Exception): string;
begin
  if E is ECsvValueError then Result := 'ValueError'
  else if E is ECsvTypeError then Result := 'TypeError'
  else if E is ECsvError then Result := 'Error'
  else Result := E.ClassName;
end;

function GDump(const V: TJsonValue): string;
begin
  Result := JsonDump(V, -1, True);
end;

function DialectOf(const J: TJsonValue; HasBase: Boolean = False): TDialect;
var
  I: Integer;
  K: string;
  V: TJsonValue;
  QuotingGiven, QuoteNone: Boolean;
begin
  Result := ExcelDialect;
  QuotingGiven := False;
  QuoteNone := False;
  for I := 0 to High(J.Keys) do
  begin
    K := J.Keys[I];
    V := J.Values[I];
    case K of
      'delimiter': Result.Delimiter := V.StringValue[1];
      'quotechar':
        if V.Kind = jkNull then
        begin
          Result.QuoteChar := #0;
          QuoteNone := True;
        end
        else
          Result.QuoteChar := V.StringValue[1];
      'escapechar':
        if V.Kind = jkNull then
          Result.EscapeChar := #0
        else
          Result.EscapeChar := V.StringValue[1];
      'doublequote': Result.DoubleQuote := V.BoolValue;
      'skipinitialspace': Result.SkipInitialSpace := V.BoolValue;
      'strict': Result.Strict := V.BoolValue;
      'quoting':
        begin
          Result.Quoting := V.IntValue;
          QuotingGiven := True;
        end;
      'lineterminator': Result.Lineterminator := V.StringValue;
    end;
  end;
  { quotechar=None without quoting= means QUOTE_NONE (dialect_new),
    unless a base dialect supplies quoting (DictReader/DictWriter
    pass dialect='excel') }
  if QuoteNone and not QuotingGiven and not HasBase then
    Result.Quoting := QUOTE_NONE;
end;

function StrRowsJson(const Rows: TStringsArray): TJsonValue;
var
  R, I: Integer;
  Row: array of TJsonValue = nil;
begin
  Result := JsonArray([]);
  SetLength(Result.Items, Length(Rows));
  for R := 0 to High(Rows) do
  begin
    SetLength(Row, Length(Rows[R]));
    for I := 0 to High(Rows[R]) do
      Row[I] := JsonString(Rows[R][I]);
    Result.Items[R] := JsonArray(Row);
  end;
end;

function RunCsvCase(const C: string): string;
var
  F: TStringArray;
  D, SD: TDialect;
  Rows: TStringsArray;
  Lines: TStringArray;
  L, Names, Vals: TJsonValue;
  NameArr: TStringArray;
  I: Integer;
  Out: array of TJsonValue = nil;
  Q: TJsonValue;
begin
  F := C.Split(['`']);
  try
    case F[0] of
      'r':
        begin
          D := DialectOf(JsonParse(F[1]));
          Result := GDump(JsonArray(ParseCsvValues(
            JsonParse(F[2]).StringValue, D)));
        end;
      'l':
        begin
          D := DialectOf(JsonParse(F[1]));
          L := JsonParse(F[2]);
          Lines := nil;
          SetLength(Lines, Length(L.Items));
          for I := 0 to High(L.Items) do
            Lines[I] := L.Items[I].StringValue;
          ParseCsvLines(Lines, D, Rows);
          Result := GDump(StrRowsJson(Rows));
        end;
      'w':
        begin
          D := DialectOf(JsonParse(F[1]));
          Result := GDump(JsonString(FormatCsvValues(
            JsonParse(F[2]).Items, D)));
        end;
      'd':
        begin
          D := DialectOf(JsonParse(F[1]), True);
          Names := JsonParse(F[2]);
          NameArr := nil;
          SetLength(NameArr, Length(Names.Items));
          for I := 0 to High(Names.Items) do
            NameArr[I] := Names.Items[I].StringValue;
          Vals := JsonParse(F[4]);
          Result := GDump(JsonArray(ParseCsvDictValues(
            JsonParse(F[5]).StringValue, D, NameArr, Names.Kind = jkNull,
            F[3], Vals)));
        end;
      'D':
        begin
          D := DialectOf(JsonParse(F[1]), True);
          Names := JsonParse(F[2]);
          NameArr := nil;
          SetLength(NameArr, Length(Names.Items));
          for I := 0 to High(Names.Items) do
            NameArr[I] := Names.Items[I].StringValue;
          Vals := JsonParse(F[3]);
          Result := GDump(JsonString(FormatCsvDictValues(NameArr,
            JsonParse(F[6]).Items, D, Vals, F[4], F[5] = 'true')));
        end;
      's':
        begin
          SD := SniffCsvDialect(JsonParse(F[1]).StringValue, F[2]);
          SetLength(Out, 4);
          Out[0] := JsonString(SD.Delimiter);
          if SD.QuoteChar = #0 then
            Q := JsonNull
          else
            Q := JsonString(SD.QuoteChar);
          Out[1] := Q;
          Out[2] := JsonBool(SD.DoubleQuote);
          Out[3] := JsonBool(SD.SkipInitialSpace);
          Result := GDump(JsonArray(Out));
        end;
      'h':
        Result := GDump(JsonBool(SniffHasHeader(JsonParse(F[1]).StringValue)));
    else
      Result := 'unknown case kind ' + F[0];
    end;
  except
    on E: Exception do
      Result := 'E:' + ExcName(E) + ':' + E.Message;
  end;
end;

procedure TestGoldens;
var
  I, Bad: Integer;
  Got: string;
begin
  Bad := 0;
  for I := 0 to CsvCaseCount - 1 do
  begin
    Got := RunCsvCase(CsvCases[I]);
    if Got <> CsvExpected[I] then
    begin
      Inc(Bad);
      if Bad <= 30 then
        WriteLn('golden ', I, ': ', Copy(CsvCases[I], 1, 220), LineEnding,
          '  got      ', Copy(Got, 1, 300), LineEnding,
          '  expected ', Copy(CsvExpected[I], 1, 300));
    end;
    Check(Got = CsvExpected[I], 'csv golden ' + IntToStr(I));
  end;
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
    { csv.reader(['a,b\rc,d\r']): one line holding a lone CR (a file
      opened with newline='' would split it into two rows instead) }
    ParseCsvLines(['a,b' + #13 + 'c,d' + #13], ExcelDialect, Rows);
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

  TestGoldens;

  // === Registry: list_dialects, validation, emptying (CPython 3.12.13) ===

  Names := ListDialects;
  Check((Length(Names) = 3) and (Names[0] = 'excel') and
    (Names[1] = 'excel-tab') and (Names[2] = 'unix'),
    'list_dialects golden');
  D := ExcelDialect;
  D.Delimiter := ';';
  RegisterDialect('excel', D);
  Names := ListDialects;
  Check((Length(Names) = 3) and (Names[0] = 'excel') and
    (GetDialect('excel').Delimiter = ';'),
    're-register keeps position golden');
  D := ExcelDialect;
  D.Quoting := 99;
  try
    RegisterDialect('x', D);
    Check(False, 'register bad quoting raises (no exception)');
  except
    on E: ECsvTypeError do
      Check(E.Message = 'bad "quoting" value',
        'register bad quoting raises');
  end;
  UnregisterDialect('excel');
  UnregisterDialect('excel-tab');
  UnregisterDialect('unix');
  Check(Length(ListDialects) = 0, 'unregister all leaves empty golden');
  try
    UnregisterDialect('nope');
    Check(False, 'unregister unknown raises (no exception)');
  except
    on E: ECsvError do
      Check(E.Message = 'unknown dialect', 'unregister unknown raises');
  end;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
