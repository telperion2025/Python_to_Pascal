unit mac_csv;

{ mac_csv - Macintosh Pascal dialect csv subset (M9).

  Down-port subset of units/fpc/Csv/Csv.pas (itself a port of
  CPython Lib/csv.py + _csv behaviour): dialect records (excel,
  excel-tab, unix), in-memory reader (quoted fields, doubled
  quotes, escapechar, skipinitialspace, CRLF/LF/CR rows, strict
  errors) and writer (QUOTE_MINIMAL/ALL/NONNUMERIC/NONE + STRING
  alias handling as in the FPC unit). Input is a short string
  (<= 255 chars), at most 64 rows of 32 fields — documented
  subset bounds. DictReader/DictWriter, the dialect registry and
  the Sniffer are documented gaps in this subset.

  Errors set mac_LastError:
    1 = strict quoting error, 2 = capacity exceeded,
    3 = QUOTE_NONE needs an escape character

  Verified here by compiling and running with FPC in macpas mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode macpas}

interface

const
  mac_QUOTE_MINIMAL = 0;
  mac_QUOTE_ALL = 1;
  mac_QUOTE_NONNUMERIC = 2;
  mac_QUOTE_NONE = 3;
  mac_QUOTE_STRINGS = 4;

  mac_MaxRows = 64;
  mac_MaxFields = 32;

  mac_CErrNone = 0;
  mac_CErrStrict = 1;
  mac_CErrCapacity = 2;
  mac_CErrEscape = 3;

type
  mac_Dialect = record
    Delimiter: Char;
    QuoteChar: Char;
    EscapeChar: Char;
    DoubleQuote: Boolean;
    SkipInitialSpace: Boolean;
    Lineterminator: string[8];
    Quoting: Integer;
    Strict: Boolean;
  end;

  mac_Row = record
    Fields: array[0..mac_MaxFields - 1] of string[255];
    Count: Integer;
  end;

  mac_RowList = record
    Rows: array[0..mac_MaxRows - 1] of mac_Row;
    Count: Integer;
  end;

var
  mac_LastError: Integer;

function mac_ExcelDialect: mac_Dialect;
function mac_ExcelTabDialect: mac_Dialect;
function mac_UnixDialect: mac_Dialect;
function mac_ParseCsv(Input: string; var D: mac_Dialect;
  var Rows: mac_RowList): Boolean;
function mac_FormatCsv(var Rows: mac_RowList; var D: mac_Dialect;
  var OutStr: string): Boolean;

implementation

function mac_ExcelDialect: mac_Dialect;
var
  D: mac_Dialect;
begin
  D.Delimiter := ',';
  D.QuoteChar := '"';
  D.EscapeChar := #0;
  D.DoubleQuote := True;
  D.SkipInitialSpace := False;
  D.Lineterminator := #13#10;
  D.Quoting := mac_QUOTE_MINIMAL;
  D.Strict := False;
  mac_ExcelDialect := D;
end;

function mac_ExcelTabDialect: mac_Dialect;
var
  D: mac_Dialect;
begin
  D := mac_ExcelDialect;
  D.Delimiter := #9;
  mac_ExcelTabDialect := D;
end;

function mac_UnixDialect: mac_Dialect;
var
  D: mac_Dialect;
begin
  D := mac_ExcelDialect;
  D.QuoteChar := '"';
  D.Lineterminator := #10;
  D.Quoting := mac_QUOTE_ALL;
  mac_UnixDialect := D;
end;

procedure RowInit(var Row: mac_Row);
begin
  Row.Count := 0;
end;

function RowAppend(var Row: mac_Row; S: string): Boolean;
begin
  if Row.Count >= mac_MaxFields then
  begin
    mac_LastError := mac_CErrCapacity;
    RowAppend := False;
    Exit;
  end;
  Row.Fields[Row.Count] := S;
  Inc(Row.Count);
  RowAppend := True;
end;

function mac_ParseCsv(Input: string; var D: mac_Dialect;
  var Rows: mac_RowList): Boolean;
var
  I, Len: Integer;
  C, NextC: Char;
  InQuotes, AtFieldStart, FieldQuoted, RowStarted: Boolean;
  AfterQuote: Boolean;
  Field: string;
  CurRow: mac_Row;
  Ok: Boolean;

  function AtEndOfRow(C: Char): Boolean;
  begin
    AtEndOfRow := (C = #10) or (C = #13);
  end;

  procedure EndField;
  begin
    if not RowAppend(CurRow, Field) then
      Ok := False;
    Field := '';
    AtFieldStart := True;
    FieldQuoted := False;
    AfterQuote := False;
  end;

  procedure EndRow;
  begin
    if RowStarted or (CurRow.Count > 0) or (Field <> '') or
        FieldQuoted then
    begin
      EndField;
      if Rows.Count < mac_MaxRows then
      begin
        Rows.Rows[Rows.Count] := CurRow;
        Inc(Rows.Count);
      end
      else
        Ok := False;
    end;
    RowInit(CurRow);
    RowStarted := False;
  end;

begin
  mac_LastError := mac_CErrNone;
  Rows.Count := 0;
  RowInit(CurRow);
  Field := '';
  InQuotes := False;
  AtFieldStart := True;
  FieldQuoted := False;
  AfterQuote := False;
  RowStarted := False;
  Ok := True;
  Len := Length(Input);
  I := 1;
  while (I <= Len) and Ok do
  begin
    C := Input[I];
    if InQuotes then
    begin
      if (D.DoubleQuote) and (C = D.QuoteChar) and
          (I < Len) and (Input[I + 1] = D.QuoteChar) then
      begin
        Field := Field + C;
        Inc(I);
        RowStarted := True;
      end
      else if C = D.QuoteChar then
      begin
        InQuotes := False;
        AfterQuote := True;
        if D.Strict then
        begin
          { next char must be delimiter, EOL, or EOF }
          if I < Len then
          begin
            NextC := Input[I + 1];
            if (NextC <> D.Delimiter) and not AtEndOfRow(NextC) then
            begin
              mac_LastError := mac_CErrStrict;
              Ok := False;
            end;
          end;
        end;
      end
      else if (D.EscapeChar <> #0) and (C = D.EscapeChar) and
          (I < Len) then
      begin
        Field := Field + Input[I + 1];
        Inc(I);
        RowStarted := True;
      end
      else
      begin
        Field := Field + C;
        RowStarted := True;
      end;
    end
    else if AtFieldStart and D.SkipInitialSpace and (C = ' ') then
    begin
      { skip leading space before field content }
    end
    else if AtFieldStart and (C = D.QuoteChar) and
        (D.QuoteChar <> #0) then
    begin
      InQuotes := True;
      FieldQuoted := True;
      AtFieldStart := False;
      RowStarted := True;
    end
    else if C = D.Delimiter then
    begin
      EndField;
      RowStarted := True;
    end
    else if AtEndOfRow(C) then
    begin
      if (C = #13) and (I < Len) and (Input[I + 1] = #10) then
        Inc(I);
      EndRow;
    end
    else if AfterQuote and D.Strict then
    begin
      mac_LastError := mac_CErrStrict;
      Ok := False;
    end
    else if (D.EscapeChar <> #0) and (C = D.EscapeChar) and
        (I < Len) and (not FieldQuoted) then
    begin
      Field := Field + Input[I + 1];
      Inc(I);
      AtFieldStart := False;
      RowStarted := True;
    end
    else
    begin
      Field := Field + C;
      AtFieldStart := False;
      RowStarted := True;
    end;
    Inc(I);
  end;
  if Ok and InQuotes and D.Strict then
  begin
    mac_LastError := mac_CErrStrict;
    Ok := False;
  end;
  if Ok then
    EndRow;
  if not Ok then
  begin
    if mac_LastError = mac_CErrNone then
      mac_LastError := mac_CErrCapacity;
    mac_ParseCsv := False;
    Exit;
  end;
  mac_ParseCsv := True;
end;

function NeedsQuoting(const Field: string; var D: mac_Dialect): Boolean;
var
  I: Integer;
  Res: Boolean;
begin
  Res := False;
  for I := 1 to Length(Field) do
    if (Field[I] = D.Delimiter) or (Field[I] = D.QuoteChar) or
        (Field[I] = #13) or (Field[I] = #10) then
      Res := True;
  NeedsQuoting := Res;
end;

function QuoteField(const Field: string; var D: mac_Dialect;
  var OutStr: string): Boolean;
var
  I: Integer;
  Res: string;
begin
  QuoteField := True;
  Res := '';
  if D.QuoteChar <> #0 then
    Res := Res + D.QuoteChar;
  for I := 1 to Length(Field) do
  begin
    if Field[I] = D.QuoteChar then
    begin
      if D.DoubleQuote then
        Res := Res + D.QuoteChar + D.QuoteChar
      else if D.EscapeChar <> #0 then
        Res := Res + D.EscapeChar + Field[I]
      else
      begin
        mac_LastError := mac_CErrEscape;
        QuoteField := False;
      end;
    end
    else
      Res := Res + Field[I];
  end;
  if D.QuoteChar <> #0 then
    Res := Res + D.QuoteChar;
  OutStr := Res;
end;

function EscapeFieldNone(const Field: string; var D: mac_Dialect;
  var OutStr: string): Boolean;
var
  I: Integer;
  Res: string;
begin
  EscapeFieldNone := True;
  Res := '';
  for I := 1 to Length(Field) do
  begin
    if (Field[I] = D.Delimiter) or (Field[I] = D.QuoteChar) or
        (Field[I] = #13) or (Field[I] = #10) or
        ((D.EscapeChar <> #0) and (Field[I] = D.EscapeChar)) then
    begin
      if D.EscapeChar = #0 then
      begin
        mac_LastError := mac_CErrEscape;
        EscapeFieldNone := False;
      end
      else
        Res := Res + D.EscapeChar + Field[I];
    end
    else
      Res := Res + Field[I];
  end;
  OutStr := Res;
end;

function mac_FormatCsv(var Rows: mac_RowList; var D: mac_Dialect;
  var OutStr: string): Boolean;
var
  R, F: Integer;
  FieldOut: string;
  Ok: Boolean;
  QuoteIt: Boolean;
begin
  mac_LastError := mac_CErrNone;
  OutStr := '';
  mac_FormatCsv := False;
  Ok := True;
  for R := 0 to Rows.Count - 1 do
  begin
    for F := 0 to Rows.Rows[R].Count - 1 do
    begin
      if F > 0 then
        OutStr := OutStr + D.Delimiter;
      if D.Quoting = mac_QUOTE_ALL then
        QuoteIt := True
      else if D.Quoting = mac_QUOTE_NONNUMERIC then
        QuoteIt := True
      else if D.Quoting = mac_QUOTE_NONE then
        QuoteIt := False
      else
        QuoteIt := NeedsQuoting(Rows.Rows[R].Fields[F], D);
      if D.Quoting = mac_QUOTE_NONE then
      begin
        Ok := EscapeFieldNone(Rows.Rows[R].Fields[F], D, FieldOut)
          and Ok;
      end
      else if QuoteIt then
      begin
        Ok := QuoteField(Rows.Rows[R].Fields[F], D, FieldOut) and Ok;
      end
      else
        FieldOut := Rows.Rows[R].Fields[F];
      OutStr := OutStr + FieldOut;
      if Length(OutStr) >= 250 then
      begin
        mac_LastError := mac_CErrCapacity;
        Ok := False;
      end;
    end;
    OutStr := OutStr + D.Lineterminator;
  end;
  if not Ok then
    Exit;
  mac_FormatCsv := True;
end;

end.
