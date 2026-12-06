unit Csv;

{ Csv - Free Pascal port of Python's csv module.

  Translated from CPython Lib/csv.py (dialect handling) and the
  behaviour of the _csv C parser/writer, 3.12 branch, SHA 40533a4, per
  the Python_to_Pascal doctrine: translate the source as closely as
  possible; documented behaviour fills gaps. See NOTICE.md for
  attribution and the change summary (PSF-2.0; full license text in
  LICENSE-PSF.txt).

  v0.1 scope / adaptations:
    - In-memory strings instead of file objects/iterables: ParseCsv
      takes the whole input, FormatCsv returns the whole output.
      Rows are arrays of strings (all fields are strings, where
      Python would also accept numbers when writing).
    - Sniffer is not ported (documented gap; dialect detection
      heuristics have no byte-exact contract to translate against).
    - DictReader restval/restkey: missing values read as '' (Python
      None), extra fields come back in the parallel Extras output.
    - QUOTE_NONNUMERIC quotes every field (all fields are strings
      here, matching CPython's treatment of str values).
    - csv.Error maps to ECsvError with CPython 3.12 messages.

  Layers: this unit is entirely portable core. The FPC veneer is deferred.
  Down-port seams:
    - open-array parameters -> pointer+count parameters
    - default parameter values -> explicit overloads
    - dynamic arrays (TStringArray arrays) -> caller buffers + count
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}

interface

uses
  SysUtils;

type
  ECsvError = class(EArgumentException);
  TStringArray = array of string;
  TStringsArray = array of TStringArray;

  { CPython dialect record (csv.Dialect attributes). EscapeChar #0
    means no escape character. }
  TDialect = record
    Delimiter: Char;
    QuoteChar: Char;
    EscapeChar: Char;
    DoubleQuote: Boolean;
    SkipInitialSpace: Boolean;
    Lineterminator: string;
    Quoting: Integer;
    Strict: Boolean;
  end;

const
  QUOTE_MINIMAL = 0;
  QUOTE_ALL = 1;
  QUOTE_NONNUMERIC = 2;
  QUOTE_NONE = 3;
  QUOTE_STRINGS = 4;

function ExcelDialect: TDialect;
function ExcelTabDialect: TDialect;
function UnixDialect: TDialect;

procedure RegisterDialect(const Name: string; D: TDialect);
function GetDialect(const Name: string): TDialect;
procedure UnregisterDialect(const Name: string);

function GetFieldSizeLimit: Int64;
procedure SetFieldSizeLimit(V: Int64);

procedure ParseCsv(const Input: string; const D: TDialect;
  out Rows: TStringsArray);
procedure ParseCsvNamed(const Input: string; const DialectName: string;
  out Rows: TStringsArray);
function FormatCsv(const Rows: TStringsArray;
  const D: TDialect): string;
function FormatCsvNamed(const Rows: TStringsArray;
  const DialectName: string): string;

procedure ParseCsvDict(const Input: string; const D: TDialect;
  out FieldNames: TStringArray; out Rows: TStringsArray;
  out Extras: TStringsArray);
function FormatCsvDict(const FieldNames: TStringArray;
  const Rows: TStringsArray; const D: TDialect;
  WriteHeader: Boolean): string;

implementation

// ---- Dialect registry ------------------------------------------------------

var
  RegistryNames: TStringArray = nil;
  RegistryDialects: array of TDialect = nil;
  FieldSizeLimitValue: Int64 = 131072;

function ExcelDialect: TDialect;
begin
  Result.Delimiter := ',';
  Result.QuoteChar := '"';
  Result.EscapeChar := #0;
  Result.DoubleQuote := True;
  Result.SkipInitialSpace := False;
  Result.Lineterminator := #13#10;
  Result.Quoting := QUOTE_MINIMAL;
  Result.Strict := False;
end;

function ExcelTabDialect: TDialect;
begin
  Result := ExcelDialect;
  Result.Delimiter := #9;
end;

function UnixDialect: TDialect;
begin
  Result.Delimiter := ',';
  Result.QuoteChar := '"';
  Result.EscapeChar := #0;
  Result.DoubleQuote := True;
  Result.SkipInitialSpace := False;
  Result.Lineterminator := #10;
  Result.Quoting := QUOTE_ALL;
  Result.Strict := False;
end;

procedure AppendDialect(const Name: string; D: TDialect);
begin
  SetLength(RegistryNames, Length(RegistryNames) + 1);
  SetLength(RegistryDialects, Length(RegistryDialects) + 1);
  RegistryNames[High(RegistryNames)] := Name;
  RegistryDialects[High(RegistryDialects)] := D;
end;

procedure EnsureRegistered;
begin
  if Length(RegistryNames) > 0 then
    Exit;
  AppendDialect('excel', ExcelDialect);
  AppendDialect('excel-tab', ExcelTabDialect);
  AppendDialect('unix', UnixDialect);
end;

procedure RegisterDialect(const Name: string; D: TDialect);
var
  I: Integer;
begin
  EnsureRegistered;
  for I := 0 to High(RegistryNames) do
    if RegistryNames[I] = Name then
    begin
      RegistryDialects[I] := D;
      Exit;
    end;
  SetLength(RegistryNames, Length(RegistryNames) + 1);
  SetLength(RegistryDialects, Length(RegistryDialects) + 1);
  RegistryNames[High(RegistryNames)] := Name;
  RegistryDialects[High(RegistryDialects)] := D;
end;

function GetDialect(const Name: string): TDialect;
var
  I: Integer;
begin
  EnsureRegistered;
  for I := 0 to High(RegistryNames) do
    if RegistryNames[I] = Name then
    begin
      Result := RegistryDialects[I];
      Exit;
    end;
  raise ECsvError.Create('unknown dialect');
end;

procedure UnregisterDialect(const Name: string);
var
  I, J: Integer;
begin
  EnsureRegistered;
  for I := 0 to High(RegistryNames) do
    if RegistryNames[I] = Name then
    begin
      for J := I + 1 to High(RegistryNames) do
      begin
        RegistryNames[J - 1] := RegistryNames[J];
        RegistryDialects[J - 1] := RegistryDialects[J];
      end;
      SetLength(RegistryNames, Length(RegistryNames) - 1);
      SetLength(RegistryDialects, Length(RegistryDialects) - 1);
      Exit;
    end;
  raise ECsvError.Create('unknown dialect');
end;

function GetFieldSizeLimit: Int64;
begin
  Result := FieldSizeLimitValue;
end;

procedure SetFieldSizeLimit(V: Int64);
begin
  if V < 0 then
    raise ECsvError.Create('field limit must be non-negative');
  FieldSizeLimitValue := V;
end;

// ---- Reader (state machine mirroring _csv.c) --------------------------------

type
  TParseState = (psStart, psField, psQuoted, psQuoteInQuoted,
    psEscapeField, psEscapeQuoted);

procedure ParseCsv(const Input: string; const D: TDialect;
  out Rows: TStringsArray);
var
  Row: TStringArray = nil;
  Field: string;
  State: TParseState;
  FieldStarted: Boolean;
  I, L: Integer;
  C: Char;
  HonourQuote: Boolean;

  procedure EndField;
  begin
    SetLength(Row, Length(Row) + 1);
    Row[High(Row)] := Field;
    Field := '';
    FieldStarted := False;
    State := psStart;
  end;

  procedure EndRowEmit;
  begin
    if (State = psStart) and (Length(Row) = 0) and
        (Field = '') and (not FieldStarted) then
    begin
      { blank line: a row with zero fields }
      SetLength(Rows, Length(Rows) + 1);
      Rows[High(Rows)] := nil;
      Row := nil;
      Exit;
    end;
    EndField;
    SetLength(Rows, Length(Rows) + 1);
    Rows[High(Rows)] := Row;
    Row := nil;
  end;

  procedure AppendCh(Ch: Char);
  begin
    Field := Field + Ch;
    FieldStarted := True;
    if Int64(Length(Field)) > FieldSizeLimitValue then
      raise ECsvError.Create(
        Format('field larger than field limit (%d)',
          [FieldSizeLimitValue]));
  end;

begin
  Rows := nil;
  Row := nil;
  Field := '';
  State := psStart;
  FieldStarted := False;
  HonourQuote := (D.QuoteChar <> #0) and (D.Quoting <> QUOTE_NONE);
  L := Length(Input);
  I := 1;
  while I <= L do
  begin
    C := Input[I];
    case State of
      psStart:
        begin
          if D.SkipInitialSpace and (C = ' ') then
          begin
            { skip leading space }
          end
          else if (D.EscapeChar <> #0) and (C = D.EscapeChar) then
          begin
            FieldStarted := True;
            State := psEscapeField;
          end
          else if HonourQuote and (C = D.QuoteChar) then
          begin
            FieldStarted := True;
            State := psQuoted;
          end
          else if C = D.Delimiter then
            EndField
          else if C = #13 then
          begin
            if (I < L) and (Input[I + 1] = #10) then
            begin
              Inc(I);
              EndRowEmit;
            end
            else
              raise ECsvError.Create(
                'new-line character seen in unquoted field - do you need to open the file with newline=''''?');
          end
          else if C = #10 then
            EndRowEmit
          else
          begin
            AppendCh(C);
            State := psField;
          end;
        end;
      psField:
        begin
          if (D.EscapeChar <> #0) and (C = D.EscapeChar) then
          begin
            FieldStarted := True;
            State := psEscapeField;
          end
          else if C = D.Delimiter then
            EndField
          else if C = #13 then
          begin
            if (I < L) and (Input[I + 1] = #10) then
            begin
              Inc(I);
              EndRowEmit;
            end
            else
              raise ECsvError.Create(
                'new-line character seen in unquoted field - do you need to open the file with newline=''''?');
          end
          else if C = #10 then
            EndRowEmit
          else
            AppendCh(C);
        end;
      psQuoted:
        begin
          if (D.EscapeChar <> #0) and (C = D.EscapeChar) then
            State := psEscapeQuoted
          else if HonourQuote and (C = D.QuoteChar) then
            State := psQuoteInQuoted
          else
            AppendCh(C);
        end;
      psQuoteInQuoted:
        begin
          if D.DoubleQuote and HonourQuote and (C = D.QuoteChar) then
          begin
            AppendCh(C);
            State := psQuoted;
          end
          else if C = D.Delimiter then
            EndField
          else if C = #13 then
          begin
            if (I < L) and (Input[I + 1] = #10) then
            begin
              Inc(I);
              EndRowEmit;
            end
            else
              raise ECsvError.Create(
                'new-line character seen in unquoted field - do you need to open the file with newline=''''?');
          end
          else if C = #10 then
            EndRowEmit
          else if D.Strict then
            raise ECsvError.Create(Format(
              '''%s'' expected after ''%s''', [D.Delimiter, D.QuoteChar]))
          else
          begin
            AppendCh(C);
            State := psField;
          end;
        end;
      psEscapeField:
        begin
          AppendCh(C);
          State := psField;
        end;
      psEscapeQuoted:
        begin
          AppendCh(C);
          State := psQuoted;
        end;
    end;
    Inc(I);
  end;
  { EOF handling }
  if State = psQuoted then
  begin
    if D.Strict then
      raise ECsvError.Create('unexpected end of data');
  end
  else if State = psEscapeQuoted then
  begin
    if D.Strict then
      raise ECsvError.Create('unexpected end of data');
  end;
  if (Length(Row) > 0) or FieldStarted or (Field <> '') or
      (State <> psStart) then
    EndRowEmit;
end;

procedure ParseCsvNamed(const Input: string; const DialectName: string;
  out Rows: TStringsArray);
begin
  ParseCsv(Input, GetDialect(DialectName), Rows);
end;

// ---- Writer -------------------------------------------------------------------

function ContainsAnyChar(const S: string; const Chars: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to Length(S) do
    if Pos(S[I], Chars) > 0 then
    begin
      Result := True;
      Exit;
    end;
end;

procedure AppendEscapedNone(var OutStr: string; const S: string;
  const D: TDialect; const SpecialChars: string);
var
  I: Integer;
begin
  for I := 1 to Length(S) do
  begin
    if Pos(S[I], SpecialChars) > 0 then
    begin
      if D.EscapeChar = #0 then
        raise ECsvError.Create('need to escape, but no escapechar set');
      OutStr := OutStr + D.EscapeChar;
    end;
    OutStr := OutStr + S[I];
  end;
end;

function FormatCsv(const Rows: TStringsArray;
  const D: TDialect): string;
var
  R, FIdx, I: Integer;
  S: string;
  SpecialChars: string;
  NeedsQuote, QuoteIt: Boolean;
  OutStr: string;
begin
  Result := '';
  OutStr := '';
  SpecialChars := D.Delimiter + D.QuoteChar + D.Lineterminator;
  for R := 0 to High(Rows) do
  begin
    for FIdx := 0 to High(Rows[R]) do
    begin
      if FIdx > 0 then
        OutStr := OutStr + D.Delimiter;
      S := Rows[R][FIdx];
      NeedsQuote := ContainsAnyChar(S, SpecialChars);
      QuoteIt := False;
      case D.Quoting of
        QUOTE_MINIMAL: QuoteIt := NeedsQuote;
        QUOTE_ALL, QUOTE_STRINGS, QUOTE_NONNUMERIC: QuoteIt := True;
        QUOTE_NONE: QuoteIt := False;
        else
          QuoteIt := NeedsQuote;
      end;
      if D.Quoting = QUOTE_NONE then
      begin
        if NeedsQuote then
          AppendEscapedNone(OutStr, S, D, SpecialChars)
        else
          OutStr := OutStr + S;
      end
      else if QuoteIt then
      begin
        OutStr := OutStr + D.QuoteChar;
        for I := 1 to Length(S) do
        begin
          if (D.QuoteChar <> #0) and (S[I] = D.QuoteChar) then
          begin
            if D.DoubleQuote then
              OutStr := OutStr + D.QuoteChar + D.QuoteChar
            else if D.EscapeChar <> #0 then
              OutStr := OutStr + D.EscapeChar + S[I]
            else
              raise ECsvError.Create(
                'need to escape, but no escapechar set');
          end
          else
            OutStr := OutStr + S[I];
        end;
        OutStr := OutStr + D.QuoteChar;
      end
      else
        OutStr := OutStr + S;
    end;
    OutStr := OutStr + D.Lineterminator;
  end;
  Result := OutStr;
end;

function FormatCsvNamed(const Rows: TStringsArray;
  const DialectName: string): string;
begin
  Result := FormatCsv(Rows, GetDialect(DialectName));
end;

// ---- Dict reader / writer ----------------------------------------------------------

procedure ParseCsvDict(const Input: string; const D: TDialect;
  out FieldNames: TStringArray; out Rows: TStringsArray;
  out Extras: TStringsArray);
var
  AllRows: TStringsArray;
  R, I: Integer;
  Row: TStringArray;
begin
  ParseCsv(Input, D, AllRows);
  FieldNames := nil;
  Rows := nil;
  Extras := nil;
  if Length(AllRows) = 0 then
    Exit;
  FieldNames := AllRows[0];
  SetLength(Rows, Length(AllRows) - 1);
  SetLength(Extras, Length(AllRows) - 1);
  for R := 1 to High(AllRows) do
  begin
    Row := AllRows[R];
    SetLength(Rows[R - 1], Length(FieldNames));
    for I := 0 to High(FieldNames) do
      if I <= High(Row) then
        Rows[R - 1][I] := Row[I]
      else
        Rows[R - 1][I] := '';
    if Length(Row) > Length(FieldNames) then
    begin
      SetLength(Extras[R - 1], Length(Row) - Length(FieldNames));
      for I := Length(FieldNames) to High(Row) do
        Extras[R - 1][I - Length(FieldNames)] := Row[I];
    end
    else
      Extras[R - 1] := nil;
  end;
end;

function FormatCsvDict(const FieldNames: TStringArray;
  const Rows: TStringsArray; const D: TDialect;
  WriteHeader: Boolean): string;
var
  AllRows: TStringsArray = nil;
  R, I: Integer;
  Row: TStringArray;
begin
  if WriteHeader then
  begin
    SetLength(AllRows, Length(Rows) + 1);
    AllRows[0] := FieldNames;
    for R := 0 to High(Rows) do
      AllRows[R + 1] := Rows[R];
  end
  else
  begin
    SetLength(AllRows, Length(Rows));
    for R := 0 to High(Rows) do
      AllRows[R] := Rows[R];
  end;
  for R := 0 to High(AllRows) do
  begin
    if Length(AllRows[R]) > Length(FieldNames) then
      raise ECsvError.Create(
        'dict contains fields not in fieldnames');
    if Length(AllRows[R]) < Length(FieldNames) then
    begin
      Row := AllRows[R];
      SetLength(Row, Length(FieldNames));
      for I := 0 to High(FieldNames) do
        if I > High(AllRows[R]) then
          Row[I] := '';
      AllRows[R] := Row;
    end;
  end;
  Result := FormatCsv(AllRows, D);
end;

end.
