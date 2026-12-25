unit Csv;

{ Csv - Free Pascal port of Python's csv module.

  Translated from CPython Lib/csv.py (dialect handling) and the
  behaviour of the _csv C parser/writer, 3.12 branch, SHA 40533a4, per
  the Python_to_Pascal doctrine: translate the source as closely as
  possible; documented behaviour fills gaps. See NOTICE.md for
  attribution and the change summary (PSF-2.0; full license text in
  LICENSE-PSF.txt).

  Depth pass (solid): the reader is a line-by-line transliteration
  of _csv.c parse_process_char / Reader_iternext, the writer of
  join_append_data / join_append / csv_writerow, and the Sniffer of
  Lib/csv.py (_guess_quote_and_delimiter, _guess_delimiter,
  has_header). Checked against CPython 3.12 goldens
  (src/csv_goldens.py).

  Adaptations:
    - In-memory strings instead of file objects: ParseCsv takes the
      whole input as a file opened with newline='' would deliver it;
      ParseCsvLines takes an explicit iterable of lines. FormatCsv
      returns the whole output.
    - Dialect characters are single ASCII chars; #0 stands for None
      (no quotechar / escapechar).
    - The string API (ParseCsv/FormatCsv) keeps every field a
      string. QUOTE_NONNUMERIC conversion to float, QUOTE_NOTNULL and
      QUOTE_STRINGS None handling live in the value API
      (ParseCsvValues / FormatCsvValues, fields as TJsonValue).
    - DictReader: the caller names RestKey (Python's default is
      None, which has no JSON object key). The older string
      ParseCsvDict returns extra fields in the parallel Extras
      output.
    - SniffHasHeader on an empty sample raises ECsvError where
      Python raises StopIteration.
    - csv.Error maps to ECsvError; ValueError and TypeError to its
      subclasses ECsvValueError and ECsvTypeError, with CPython 3.12
      messages.

  Layers: this unit is portable core (it depends on Json and Re).
  The FPC veneer is deferred.
  Down-port seams:
    - open-array parameters -> pointer+count parameters
    - default parameter values -> explicit overloads
    - dynamic arrays (TStringArray arrays) -> caller buffers + count
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Json;

type
  ECsvError = class(EArgumentException);
  { CPython ValueError / TypeError raised by csv (subclasses, so
    existing ECsvError handlers still catch them). }
  ECsvValueError = class(ECsvError);
  ECsvTypeError = class(ECsvError);
  TStringArray = PyTypes.TStringArray;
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
{ csv.list_dialects(): names in registration order }
function ListDialects: TStringArray;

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

{ Sniffer subset (see header). Delimiters = '' means unrestricted
  (CPython's None). Raises ECsvError('Could not determine delimiter')
  when no candidate fits. }
function SniffCsvDialect(const Sample: string;
  const Delimiters: string): TDialect;
function SniffCsvDialectDefault(const Sample: string): TDialect;
function SniffHasHeader(const Sample: string): Boolean;

{ ==== Depth pass 2026-12-17 ====
  The reader and writer are now transliterations of _csv.c
  (parse_process_char / Reader_iternext, join_append / csv_writerow)
  over the input split into lines as io.StringIO(newline='') does.
  The value-model routines read and write None/bool/int/float/str
  fields (TJsonValue), with QUOTE_NONNUMERIC/QUOTE_STRINGS/
  QUOTE_NOTNULL behaving as in CPython. }
type
  TJsonValueArray = array of TJsonValue;

  TCsvRawField = record
    Text: string;
    Numeric: Boolean;   { QUOTE_NONNUMERIC: convert with float() }
    Unquoted: Boolean;
  end;
  TCsvRawFieldArray = array of TCsvRawField;

  TCsvParseState = (cpStartRecord, cpStartField, cpEscapedChar, cpInField,
    cpInQuotedField, cpEscapeInQuotedField, cpQuoteInQuotedField,
    cpEatCrnl, cpAfterEscapedCrnl);

  { csv.reader over an in-memory text. }
  TCsvReader = class
  private
    FDialect: TDialect;
    FLines: TStringArray;
    FNext: Integer;
    FLineNum: Int64;
    FState: TCsvParseState;
    FFields: TCsvRawFieldArray;
    FField: string;
    FFieldLen: Int64;
    FNumericField: Boolean;
    FFieldQuoted: Boolean;
    procedure SaveField;
    procedure AddChar(const C: string);
    procedure ProcessChar(const C: string; IsEol: Boolean);
  public
    constructor Create(const Input: string; const D: TDialect);
    { csv.reader over an iterable of lines, exactly as given }
    constructor CreateLines(const Lines: array of string; const D: TDialect);
    function NextRaw(out Fields: TCsvRawFieldArray): Boolean;
    { next(reader) with str fields (no float conversion) }
    function Next(out Row: TStringArray): Boolean;
    { next(reader) with QUOTE_NONNUMERIC fields as floats }
    function NextValues(out Row: TJsonValueArray): Boolean;
    property LineNum: Int64 read FLineNum;
  end;

  TCsvFieldKind = (cfNone, cfStr, cfNumber);
  TCsvField = record
    Kind: TCsvFieldKind;
    Text: string;       { str(value) }
  end;

const
  QUOTE_NOTNULL = 5;

{ io.StringIO(text, newline='') lines. }
function SplitCsvLines(const Input: string): TStringArray;
{ csv.reader(list_of_lines): each string is one line as the reader
  sees it (a lone '\r' inside one is an error, as in CPython). }
procedure ParseCsvLines(const Lines: array of string; const D: TDialect;
  out Rows: TStringsArray);
{ csv.reader rows as JSON arrays of str (floats for QUOTE_NONNUMERIC
  unquoted fields; ValueError when float() rejects one). }
function ParseCsvValues(const Input: string;
  const D: TDialect): TJsonValueArray;
{ writer.writerow over None/bool/int/float/str values. }
function FormatCsvRowValues(const Row: array of TJsonValue;
  const D: TDialect): string;
function FormatCsvValues(const Rows: array of TJsonValue;
  const D: TDialect): string;
{ The Dialect constructor's option checks: TypeError 'bad "quoting"
  value' / 'quotechar must be set if quoting enabled'. }
procedure ValidateDialect(const D: TDialect);
{ DictReader: rows as dicts; FieldNames used unless UseHeader (then
  the first row). Long rows put the rest under RestKey (Python's
  default None key has no str form, so the caller names it); short
  rows fill RestVal. Blank rows are skipped. }
function ParseCsvDictValues(const Input: string; const D: TDialect;
  const FieldNames: TStringArray; UseHeader: Boolean;
  const RestKey: string; const RestVal: TJsonValue): TJsonValueArray;
{ DictWriter.writerows (+ writeheader): ExtrasAction 'raise' or
  'ignore'. }
function FormatCsvDictValues(const FieldNames: TStringArray;
  const Rows: array of TJsonValue; const D: TDialect;
  const RestVal: TJsonValue; const ExtrasAction: string;
  WriteHeader: Boolean): string;
{ float(str) as PyNumber_Float does on a str, and repr(str). }
function PyFloatFromStr(const S: string): Double;
function PyStrRepr(const S: string): string;

implementation

uses
  StrUtils, MathX, Re;

// ---- Dialect registry ------------------------------------------------------

var
  RegistryNames: TStringArray = nil;
  RegistryReady: Boolean = False;
  RegistryDialects: array of TDialect = nil;
  FieldSizeLimitValue: Int64 = 131072;

function ExcelDialect: TDialect;
begin
  Result.Delimiter := ',';
  Result.QuoteChar := '"';
  { #0 means that there is none }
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
  { a new dialect goes to the end }
  SetLength(RegistryNames, Length(RegistryNames) + 1);
  SetLength(RegistryDialects, Length(RegistryDialects) + 1);
  RegistryNames[High(RegistryNames)] := Name;
  RegistryDialects[High(RegistryDialects)] := D;
end;

procedure EnsureRegistered;
begin
  { once only: unregistering every dialect leaves the registry empty,
    as in CPython }
  if RegistryReady then
    Exit;
  RegistryReady := True;
  AppendDialect('excel', ExcelDialect);
  AppendDialect('excel-tab', ExcelTabDialect);
  AppendDialect('unix', UnixDialect);
end;

procedure RegisterDialect(const Name: string; D: TDialect);
var
  I: Integer;
begin
  ValidateDialect(D);  { register_dialect builds the Dialect first }
  EnsureRegistered;
  { a dialect with the same name is replaced }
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
      { close the gap }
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

function ListDialects: TStringArray;
var
  I: Integer;
begin
  EnsureRegistered;
  { a copy, so the caller can not change the list }
  Result := nil;
  SetLength(Result, Length(RegistryNames));
  for I := 0 to High(RegistryNames) do
    Result[I] := RegistryNames[I];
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

// ---- Reader: transliteration of _csv.c parse_process_char / Reader_iternext


{ io.StringIO(text, newline='') line splitting: a line ends after
  '\n', after '\r\n', or after a '\r' not followed by '\n'. }
function SplitCsvLines(const Input: string): TStringArray;
var
  I, Start, N: Integer;
begin
  Result := nil;
  N := 0;
  Start := 1;
  I := 1;
  while I <= Length(Input) do
  begin
    if (Input[I] = #10) or (Input[I] = #13) then
    begin
      { a return and a line feed end one line together }
      if (Input[I] = #13) and (I < Length(Input)) and (Input[I + 1] = #10) then
        Inc(I);
      { the line keeps its end, as the reader looks at it }
      SetLength(Result, N + 1);
      Result[N] := Copy(Input, Start, I - Start + 1);
      Inc(N);
      Start := I + 1;
    end;
    Inc(I);
  end;
  { the last line may have no end }
  if Start <= Length(Input) then
  begin
    SetLength(Result, N + 1);
    Result[N] := Copy(Input, Start, MaxInt);
  end;
end;

constructor TCsvReader.Create(const Input: string; const D: TDialect);
begin
  inherited Create;
  ValidateDialect(D);  { csv.reader builds its Dialect first }
  { no line has been read yet }
  FDialect := D;
  FLines := SplitCsvLines(Input);
  FNext := 0;
  FLineNum := 0;
end;

constructor TCsvReader.CreateLines(const Lines: array of string;
  const D: TDialect);
var
  I: Integer;
begin
  inherited Create;
  ValidateDialect(D);
  FDialect := D;
  FLines := nil;
  SetLength(FLines, Length(Lines));
  for I := 0 to High(Lines) do
    { taken as they are: each string is one line for the reader }
    FLines[I] := Lines[I];
  FNext := 0;
  FLineNum := 0;
end;

procedure TCsvReader.SaveField;
var
  N: Integer;
begin
  N := Length(FFields);
  { the field goes to the row, and all is set back for the next one }
  SetLength(FFields, N + 1);
  FFields[N].Text := FField;
  FFields[N].Numeric := FNumericField;
  FFields[N].Unquoted := not FFieldQuoted;
  FField := '';
  FFieldLen := 0;
  FNumericField := False;
  FFieldQuoted := False;
end;

procedure TCsvReader.AddChar(const C: string);
begin
  { the limit counts characters, not bytes }
  if FFieldLen >= FieldSizeLimitValue then
    raise ECsvError.Create(Format('field larger than field limit (%d)',
      [FieldSizeLimitValue]));
  FField := FField + C;
  Inc(FFieldLen);
end;

{ One code point C (a UTF-8 sequence) or the end-of-line marker. }
procedure TCsvReader.ProcessChar(const C: string; IsEol: Boolean);
var
  Ch: Char;
  IsCrLf: Boolean;
begin
  if IsEol then
    Ch := #0
  else
    Ch := C[1];
  { the end of the line itself, as text }
  IsCrLf := (not IsEol) and ((C = #10) or (C = #13));
  case FState of
    cpStartRecord, cpStartField:
      begin
        if FState = cpStartRecord then
        begin
          if IsEol then
            Exit;  { empty line - return [] }
          if IsCrLf then
          begin
            FState := cpEatCrnl;
            Exit;
          end;
          FState := cpStartField;
        end;
        if IsCrLf or IsEol then
        { a line that ends right here still has an empty field }
        begin
          SaveField;
          if IsEol then
            FState := cpStartRecord
          else
            FState := cpEatCrnl;
        end
        else if (FDialect.QuoteChar <> #0) and (C = FDialect.QuoteChar) and
          (FDialect.Quoting <> QUOTE_NONE) then
        begin
          FFieldQuoted := True;
          FState := cpInQuotedField;
        end
        else if (FDialect.EscapeChar <> #0) and (C = FDialect.EscapeChar) then
        begin
          { with this style, a field without quotes is a number }
          if FDialect.Quoting = QUOTE_NONNUMERIC then
            FNumericField := True;
          FState := cpEscapedChar;
        end
        else if (C = ' ') and FDialect.SkipInitialSpace then
          { ignore spaces at start of field }
        else if C = FDialect.Delimiter then
          SaveField
        else
        begin
          if FDialect.Quoting = QUOTE_NONNUMERIC then
            FNumericField := True;
          AddChar(C);
          FState := cpInField;
        end;
      end;
    cpEscapedChar:
      begin
        if IsCrLf then
        begin
          { the line break belongs to the field, which goes on in the next
            line }
          AddChar(C);
          FState := cpAfterEscapedCrnl;
          Exit;
        end;
        if IsEol then
          AddChar(#10)
        else
          AddChar(C);
        FState := cpInField;
      end;
    cpAfterEscapedCrnl, cpInField:
      begin
        { the field goes on in the next line }
        if (FState = cpAfterEscapedCrnl) and IsEol then
          Exit;
        { the fall-through keeps AFTER_ESCAPED_CRNL until a transition
          below changes it, exactly as in _csv.c }
        if IsCrLf or IsEol then
        begin
          SaveField;
          if IsEol then
            FState := cpStartRecord
          else
            FState := cpEatCrnl;
        end
        else if (FDialect.EscapeChar <> #0) and (C = FDialect.EscapeChar) then
          FState := cpEscapedChar
        else if C = FDialect.Delimiter then
        begin
          SaveField;
          FState := cpStartField;
        end
        else
          AddChar(C);
      end;
    cpInQuotedField:
      begin
        { no change of state, so the reader fetches one more line }
        if IsEol then
          { a quoted field continues on the next line }
        else if (FDialect.EscapeChar <> #0) and (C = FDialect.EscapeChar) then
          FState := cpEscapeInQuotedField
        else if (FDialect.QuoteChar <> #0) and (C = FDialect.QuoteChar) and
          (FDialect.Quoting <> QUOTE_NONE) then
        begin
          { a quote may end the field or be the first of two }
          if FDialect.DoubleQuote then
            FState := cpQuoteInQuotedField
          else
            { the quote ends the field; what follows is added without quotes }
            FState := cpInField;
        end
        else
          AddChar(C);
      end;
    cpEscapeInQuotedField:
      begin
        if IsEol then
          AddChar(#10)
        else
          AddChar(C);
        FState := cpInQuotedField;
      end;
    cpQuoteInQuotedField:
      begin
        { two quotes in a row stand for one }
        if (FDialect.Quoting <> QUOTE_NONE) and (not IsEol) and
          (FDialect.QuoteChar <> #0) and (C = FDialect.QuoteChar) then
        begin
          AddChar(C);
          FState := cpInQuotedField;
        end
        else if (not IsEol) and (C = FDialect.Delimiter) then
        begin
          SaveField;
          FState := cpStartField;
        end
        else if IsCrLf or IsEol then
        begin
          SaveField;
          if IsEol then
            FState := cpStartRecord
          else
            FState := cpEatCrnl;
        end
        { text behind the closing quote is an error only in strict style }
        else if not FDialect.Strict then
        begin
          AddChar(C);
          FState := cpInField;
        end
        else
          raise ECsvError.Create(Format('''%s'' expected after ''%s''',
            [FDialect.Delimiter, FDialect.QuoteChar]));
      end;
    cpEatCrnl:
      begin
        { the rest of the line end }
        if IsCrLf then
          { stay }
        else if IsEol then
          FState := cpStartRecord
        else
          { anything behind a lone return is an error }
          raise ECsvError.Create('new-line character seen in unquoted ' +
            'field - do you need to open the file with newline=''''?');
      end;
  end;
  { no effect; it uses the variable }
  if Ch = #0 then ;
end;

function TCsvReader.NextRaw(out Fields: TCsvRawFieldArray): Boolean;
var
  Line, C: string;
  I, N, K: Integer;
begin
  { parse_reset }
  FFields := nil;
  FField := '';
  FFieldLen := 0;
  FState := cpStartRecord;
  FNumericField := False;
  FFieldQuoted := False;
  Fields := nil;
  repeat
    if FNext > High(FLines) then
    begin
      { end of input }
      { the text ends within a field }
      if (FFieldLen <> 0) or (FState = cpInQuotedField) then
      begin
        if FDialect.Strict then
          raise ECsvError.Create('unexpected end of data');
        SaveField;
        Break;
      end;
      Exit(False);
    end;
    Line := FLines[FNext];
    Inc(FNext);
    Inc(FLineNum);
    I := 1;
    N := Length(Line);
    while I <= N do
    begin
      { one UTF-8 code point }
      K := 1;
      if Ord(Line[I]) >= $F0 then K := 4
      else if Ord(Line[I]) >= $E0 then K := 3
      else if Ord(Line[I]) >= $C0 then K := 2;
      C := Copy(Line, I, K);
      ProcessChar(C, False);
      Inc(I, K);
    end;
    ProcessChar('', True);
  { a row may take several lines when a field holds line breaks }
  until FState = cpStartRecord;
  Fields := FFields;
  FFields := nil;
  Result := True;
end;

function TCsvReader.Next(out Row: TStringArray): Boolean;
var
  F: TCsvRawFieldArray;
  I: Integer;
begin
  Row := nil;
  Result := NextRaw(F);
  if not Result then
    Exit;
  SetLength(Row, Length(F));
  for I := 0 to High(F) do
    Row[I] := F[I].Text;
end;

function TCsvReader.NextValues(out Row: TJsonValueArray): Boolean;
var
  F: TCsvRawFieldArray;
  I: Integer;
begin
  Row := nil;
  Result := NextRaw(F);
  if not Result then
    Exit;
  SetLength(Row, Length(F));
  for I := 0 to High(F) do
    { only with the style that turns unquoted fields into numbers }
    if F[I].Numeric then
      Row[I] := JsonNumber(PyFloatFromStr(F[I].Text))  { PyNumber_Float }
    else
      Row[I] := JsonString(F[I].Text);
end;

procedure ParseCsv(const Input: string; const D: TDialect;
  out Rows: TStringsArray);
var
  R: TCsvReader;
  Row: TStringArray;
begin
  Rows := nil;
  R := TCsvReader.Create(Input, D);
  try
    while R.Next(Row) do
    begin
      SetLength(Rows, Length(Rows) + 1);
      Rows[High(Rows)] := Row;
    end;
  finally
    R.Free;
  end;
end;

procedure ParseCsvLines(const Lines: array of string; const D: TDialect;
  out Rows: TStringsArray);
var
  R: TCsvReader;
  Row: TStringArray;
begin
  Rows := nil;
  R := TCsvReader.CreateLines(Lines, D);
  try
    while R.Next(Row) do
    begin
      SetLength(Rows, Length(Rows) + 1);
      Rows[High(Rows)] := Row;
    end;
  finally
    R.Free;
  end;
end;

procedure ParseCsvNamed(const Input: string; const DialectName: string;
  out Rows: TStringsArray);
begin
  { an unknown name raises here }
  ParseCsv(Input, GetDialect(DialectName), Rows);
end;

function ParseCsvValues(const Input: string;
  const D: TDialect): TJsonValueArray;
var
  R: TCsvReader;
  Row: TJsonValueArray;
begin
  Result := nil;
  R := TCsvReader.Create(Input, D);
  try
    while R.NextValues(Row) do
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := JsonArray(Row);
    end;
  finally
    R.Free;
  end;
end;

// ---- float(str), as PyNumber_Float on a str does ---------------------------

function IsPyFloatSpace(const S: string; I: Integer; out Len: Integer): Boolean;
var
  B: Byte;
begin
  B := Ord(S[I]);
  Len := 1;
  if B in [9..13, 28..32] then
    Exit(True);
  Result := False;
  { U+0085 and U+00A0 }
  if (B = $C2) and (I < Length(S)) and (Ord(S[I + 1]) in [$85, $A0]) then
  begin
    Len := 2;
    Exit(True);
  end;
  { U+1680 }
  if (B = $E1) and (Copy(S, I, 3) = #$E1#$9A#$80) then
  begin
    Len := 3;
    Exit(True);
  end;
  if (B = $E2) and (I + 2 <= Length(S)) then
  begin
    Len := 3;
    { U+2000 to U+200A, U+2028, U+2029 and U+202F }
    if (Ord(S[I + 1]) = $80) and
      ((Ord(S[I + 2]) in [$80..$8A, $A8, $A9, $AF])) then
      Exit(True);
    { U+205F }
    if (Ord(S[I + 1]) = $81) and (Ord(S[I + 2]) = $9F) then
      Exit(True);
  end;
  { U+3000 }
  if (B = $E3) and (Copy(S, I, 3) = #$E3#$80#$80) then
  begin
    Len := 3;
    Exit(True);
  end;
  { no white space }
  Len := 1;
end;

function PyStrRepr(const S: string): string;
var
  I: Integer;
  Q: Char;
  B: Byte;
begin
  { Python prefers single quotes, unless only they are in the text }
  if (Pos('''', S) > 0) and (Pos('"', S) = 0) then
    Q := '"'
  else
    Q := '''';
  Result := Q;
  for I := 1 to Length(S) do
  begin
    B := Ord(S[I]);
    if S[I] = Q then
      Result := Result + '\' + Q
    else if S[I] = '\' then
      Result := Result + '\\'
    else if B = 10 then
      Result := Result + '\n'
    else if B = 13 then
      Result := Result + '\r'
    else if B = 9 then
      Result := Result + '\t'
    { other control characters as \xNN }
    else if (B < 32) or (B = 127) then
      Result := Result + '\x' + LowerCase(IntToHex(B, 2))
    else
      Result := Result + S[I];
  end;
  Result := Result + Q;
end;

function PyFloatFromStr(const S: string): Double;
var
  I, J, L, SpaceLen: Integer;
  T, Low, Digits: string;
  Neg, SawDigit, PrevDigit, Ok: Boolean;

  procedure Fail;
  begin
    raise ECsvValueError.Create('could not convert string to float: ' +
      PyStrRepr(S));
  end;

  { digitpart: digit (["_"] digit)*; appends the digits to Digits }
  function DigitPart(var P: Integer): Boolean;
  begin
    Result := False;
    if (P > Length(T)) or not (T[P] in ['0'..'9']) then
      Exit;
    while P <= Length(T) do
    begin
      if T[P] in ['0'..'9'] then
      begin
        Digits := Digits + T[P];
        Inc(P);
      end
      { an underscore only between two digits }
      else if (T[P] = '_') and (P < Length(T)) and (T[P + 1] in ['0'..'9']) then
        Inc(P)
      else
        Break;
    end;
    Result := True;
  end;

begin
  { strip leading and trailing whitespace }
  I := 1;
  L := Length(S);
  while (I <= L) and IsPyFloatSpace(S, I, SpaceLen) do
    Inc(I, SpaceLen);
  J := L;
  while J >= I do
  begin
    { find the start of the last code point }
    L := J;
    while (L > I) and ((Ord(S[L]) and $C0) = $80) do
      Dec(L);
    { the whole character has to be one of white space }
    if IsPyFloatSpace(S, L, SpaceLen) and (L + SpaceLen - 1 = J) then
      J := L - 1
    else
      Break;
  end;
  T := Copy(S, I, J - I + 1);
  if T = '' then
    Fail;
  Low := LowerCase(T);
  Neg := False;
  I := 1;
  { the sign is kept apart and applied at the end }
  if (Low[1] = '+') or (Low[1] = '-') then
  begin
    Neg := Low[1] = '-';
    I := 2;
  end;
  Low := Copy(Low, I, MaxInt);
  { the special names in any case }
  if (Low = 'inf') or (Low = 'infinity') then
  begin
    if Neg then
      Exit(-MathX.Inf)
    else
      Exit(MathX.Inf);
  end;
  if Low = 'nan' then
  begin
    if Neg then
      Exit(-MathX.NaN)
    else
      Exit(MathX.NaN);
  end;
  { [digitpart] ["." [digitpart]] [e [sign] digitpart] }
  Digits := '';
  J := I;
  SawDigit := DigitPart(J);
  if (J <= Length(T)) and (T[J] = '.') then
  begin
    Digits := Digits + '.';
    Inc(J);
    PrevDigit := DigitPart(J);
    SawDigit := SawDigit or PrevDigit;
  end;
  if not SawDigit then
    Fail;
  if (J <= Length(T)) and (T[J] in ['e', 'E']) then
  begin
    Digits := Digits + 'e';
    Inc(J);
    if (J <= Length(T)) and (T[J] in ['+', '-']) then
    begin
      if T[J] = '-' then
        Digits := Digits + '-';
      Inc(J);
    end;
    Ok := DigitPart(J);
    if not Ok then
      Fail;
  end;
  if J <= Length(T) then
    Fail;
  { PythonFloatParse wants a digit on both sides of the point }
  if Digits[1] = '.' then
    Digits := '0' + Digits;
  I := Pos('.', Digits);
  { PythonFloatParse wants a digit on both sides of the point }
  if (I > 0) and ((I = Length(Digits)) or not (Digits[I + 1] in ['0'..'9'])) then
    Insert('0', Digits, I + 1);
  Result := PythonFloatParse(Digits);
  if Neg then
    Result := -Result;
end;

// ---- Writer: transliteration of _csv.c join_append / csv_writerow ----------

function CsvStrField(const S: string): TCsvField;
begin
  Result.Kind := cfStr;
  Result.Text := S;
end;

function CsvValueField(const V: TJsonValue): TCsvField;
begin
  case V.Kind of
    jkNull:
      begin
        Result.Kind := cfNone;
        Result.Text := '';
      end;
    jkString: Result := CsvStrField(V.StringValue);
    jkBool:
      begin
        Result.Kind := cfNumber;  { bool is an int: PyNumber_Check }
        if V.BoolValue then
          Result.Text := 'True'
        else
          Result.Text := 'False';
      end;
    jkNumber:
      begin
        Result.Kind := cfNumber;
        if V.IsInt then
          Result.Text := IntToStr(V.IntValue)
        else
          Result.Text := PythonFloatRepr(V.NumberValue);
      end;
  else
    raise ECsvTypeError.Create(
      'only None, bool, int, float and str fields can be written');
  end;
end;

function InLineterminator(const D: TDialect; const C: string): Boolean;
begin
  Result := (C <> '') and (Pos(C, D.Lineterminator) > 0);
end;

{ join_append_data: the field's text (with quotes when Quoted ends
  up set) appended to Rec. }
procedure JoinAppendData(const D: TDialect; var Rec: string;
  NumFields: Integer; const Field: string; var Quoted: Boolean);
var
  Body, C: string;
  I, K: Integer;
  WantEscape, Special: Boolean;
begin
  if NumFields > 0 then
    Rec := Rec + D.Delimiter;
  Body := '';
  I := 1;
  while I <= Length(Field) do
  begin
    K := 1;
    { the first byte tells the length of the UTF-8 character }
    if Ord(Field[I]) >= $F0 then K := 4
    else if Ord(Field[I]) >= $E0 then K := 3
    else if Ord(Field[I]) >= $C0 then K := 2;
    C := Copy(Field, I, K);
    Inc(I, K);
    WantEscape := False;
    { characters that can not stand in a plain field }
    Special := (C = D.Delimiter) or
      ((D.EscapeChar <> #0) and (C = D.EscapeChar)) or
      ((D.QuoteChar <> #0) and (C = D.QuoteChar)) or
      (C = #10) or (C = #13) or InLineterminator(D, C);
    if Special then
    begin
      { no quotes at all, so there is only the escape character }
      if D.Quoting = QUOTE_NONE then
        WantEscape := True
      else
      begin
        if (D.QuoteChar <> #0) and (C = D.QuoteChar) then
        begin
          { a quote inside is written twice }
          if D.DoubleQuote then
            Body := Body + D.QuoteChar
          else
            WantEscape := True;
        end
        { the escape character itself needs one as well }
        else if (D.EscapeChar <> #0) and (C = D.EscapeChar) then
          WantEscape := True;
        { quotes around the field do for the rest }
        if not WantEscape then
          Quoted := True;
      end;
      if WantEscape then
      begin
        if D.EscapeChar = #0 then
          raise ECsvError.Create('need to escape, but no escapechar set');
        Body := Body + D.EscapeChar;
      end;
    end;
    Body := Body + C;
  end;
  { decided only now, after the whole field was looked at }
  if Quoted then
    Rec := Rec + D.QuoteChar + Body + D.QuoteChar
  else
    Rec := Rec + Body;
end;

procedure JoinAppend(const D: TDialect; var Rec: string;
  var NumFields: Integer; const F: TCsvField; Quoted: Boolean);
begin
  { the reader would skip an empty field together with the space }
  if (F.Text = '') and (D.Delimiter = ' ') and D.SkipInitialSpace then
  begin
    if (D.Quoting = QUOTE_NONE) or ((F.Kind = cfNone) and
      ((D.Quoting = QUOTE_STRINGS) or (D.Quoting = QUOTE_NOTNULL))) then
      raise ECsvError.Create('empty field must be quoted if delimiter is ' +
        'a space and skipinitialspace is true');
    Quoted := True;
  end;
  JoinAppendData(D, Rec, NumFields, F.Text, Quoted);
  Inc(NumFields);
end;


function CsvWriteRowFields(const Fields: array of TCsvField;
  const D: TDialect): string;
var
  Rec: string;
  NumFields, I: Integer;
  Quoted, NullField: Boolean;
  Empty: TCsvField;
begin
  Rec := '';
  NumFields := 0;
  NullField := False;
  for I := 0 to High(Fields) do
  begin
    { the style decides first; the characters may still ask for quotes }
    case D.Quoting of
      QUOTE_NONNUMERIC: Quoted := Fields[I].Kind <> cfNumber;
      QUOTE_ALL: Quoted := True;
      QUOTE_STRINGS: Quoted := Fields[I].Kind = cfStr;
      QUOTE_NOTNULL: Quoted := not (Fields[I].Kind = cfNone);
    else
      Quoted := False;
    end;
    NullField := (Fields[I].Kind = cfNone);
    JoinAppend(D, Rec, NumFields, Fields[I], Quoted);
  end;
  { a single empty field would look like an empty row }
  if (NumFields > 0) and (Rec = '') then
  begin
    if (D.Quoting = QUOTE_NONE) or (NullField and
      ((D.Quoting = QUOTE_STRINGS) or (D.Quoting = QUOTE_NOTNULL))) then
      raise ECsvError.Create('single empty field record must be quoted');
    { write it again, this time with quotes }
    Dec(NumFields);
    Empty.Kind := cfNone;
    Empty.Text := '';
    JoinAppend(D, Rec, NumFields, Empty, True);
  end;
  Result := Rec + D.Lineterminator;
end;

function FormatCsv(const Rows: TStringsArray;
  const D: TDialect): string;
var
  R, I: Integer;
  F: array of TCsvField = nil;
begin
  ValidateDialect(D);
  Result := '';
  for R := 0 to High(Rows) do
  begin
    { Python's writer sees strings only here }
    SetLength(F, Length(Rows[R]));
    for I := 0 to High(Rows[R]) do
      F[I] := CsvStrField(Rows[R][I]);
    Result := Result + CsvWriteRowFields(F, D);
  end;
end;

function FormatCsvNamed(const Rows: TStringsArray;
  const DialectName: string): string;
begin
  Result := FormatCsv(Rows, GetDialect(DialectName));
end;

function FormatCsvRowValues(const Row: array of TJsonValue;
  const D: TDialect): string;
var
  F: array of TCsvField = nil;
  I: Integer;
begin
  SetLength(F, Length(Row));
  for I := 0 to High(Row) do
    F[I] := CsvValueField(Row[I]);
  Result := CsvWriteRowFields(F, D);
end;

function FormatCsvValues(const Rows: array of TJsonValue;
  const D: TDialect): string;
var
  R: Integer;
begin
  { also when there are no rows to write }
  ValidateDialect(D);
  Result := '';
  for R := 0 to High(Rows) do
    Result := Result + FormatCsvRowValues(Rows[R].Items, D);
end;

procedure ValidateDialect(const D: TDialect);
begin
  if (D.Quoting < QUOTE_MINIMAL) or (D.Quoting > QUOTE_NOTNULL) then
    raise ECsvTypeError.Create('bad "quoting" value');
  { without quoting the quote character is of no use }
  if (D.Quoting <> QUOTE_NONE) and (D.QuoteChar = #0) then
    raise ECsvTypeError.Create('quotechar must be set if quoting enabled');
end;

// ---- Dict reader / writer (Lib/csv.py DictReader / DictWriter) ------------

procedure ParseCsvDict(const Input: string; const D: TDialect;
  out FieldNames: TStringArray; out Rows: TStringsArray;
  out Extras: TStringsArray);
var
  R: TCsvReader;
  Row: TStringArray;
  I, N: Integer;
begin
  FieldNames := nil;
  Rows := nil;
  Extras := nil;
  R := TCsvReader.Create(Input, D);
  try
    { the first row holds the names }
    if not R.Next(FieldNames) then
      Exit;
    while R.Next(Row) do
    begin
      if Length(Row) = 0 then
        Continue;  { DictReader skips blank rows }
      N := Length(Rows);
      SetLength(Rows, N + 1);
      SetLength(Extras, N + 1);
      SetLength(Rows[N], Length(FieldNames));
      { a short row is filled with empty strings }
      for I := 0 to High(FieldNames) do
        if I <= High(Row) then
          Rows[N][I] := Row[I]
        else
          Rows[N][I] := '';
      Extras[N] := nil;
      { what is more than the names is kept apart }
      if Length(Row) > Length(FieldNames) then
      begin
        SetLength(Extras[N], Length(Row) - Length(FieldNames));
        for I := Length(FieldNames) to High(Row) do
          Extras[N][I - Length(FieldNames)] := Row[I];
      end;
    end;
  finally
    R.Free;
  end;
end;

function FormatCsvDict(const FieldNames: TStringArray;
  const Rows: TStringsArray; const D: TDialect;
  WriteHeader: Boolean): string;
var
  R, I: Integer;
  Row: TStringArray;
begin
  Result := '';
  if WriteHeader then
    { with a list of one row }
    Result := FormatCsv([FieldNames], D);
  for R := 0 to High(Rows) do
  begin
    { there is no name for the field }
    if Length(Rows[R]) > Length(FieldNames) then
      raise ECsvValueError.Create('dict contains fields not in fieldnames');
    { a copy, so that the rows of the caller stay as they are }
    Row := Copy(Rows[R], 0, Length(Rows[R]));
    SetLength(Row, Length(FieldNames));
    for I := Length(Rows[R]) to High(FieldNames) do
      Row[I] := '';
    Result := Result + FormatCsv([Row], D);
  end;
end;

function ObjIndex(const Obj: TJsonValue; const Key: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(Obj.Keys) do
    if Obj.Keys[I] = Key then
      Exit(I);
  Result := -1;
end;

procedure ObjSet(var Obj: TJsonValue; const Key: string; const V: TJsonValue);
var
  I: Integer;
begin
  { a key that exists keeps its place }
  I := ObjIndex(Obj, Key);
  if I < 0 then
  begin
    I := Length(Obj.Keys);
    SetLength(Obj.Keys, I + 1);
    SetLength(Obj.Values, I + 1);
    Obj.Keys[I] := Key;
  end;
  Obj.Values[I] := V;
end;

function ParseCsvDictValues(const Input: string; const D: TDialect;
  const FieldNames: TStringArray; UseHeader: Boolean;
  const RestKey: string; const RestVal: TJsonValue): TJsonValueArray;
var
  R: TCsvReader;
  Names: TStringArray;
  Row: TJsonValueArray;
  Raw: TStringArray;
  Obj, Extra: TJsonValue;
  I, LF, LR: Integer;
begin
  Result := nil;
  R := TCsvReader.Create(Input, D);
  try
    Names := FieldNames;
    if UseHeader then
    begin
      { a text without a header has no rows either }
      if not R.Next(Raw) then
        Exit;
      Names := Raw;
    end;
    while R.NextValues(Row) do
    begin
      { blank rows are skipped }
      if Length(Row) = 0 then
        Continue;
      { dict(zip(fieldnames, row)) }
      Obj := JsonObject(nil, []);
      for I := 0 to High(Names) do
        if I <= High(Row) then
          { of two equal names the later value wins }
          ObjSet(Obj, Names[I], Row[I]);
      LF := Length(Names);
      LR := Length(Row);
      { the rest of a long row goes under a name of its own }
      if LF < LR then
      begin
        Extra := JsonArray(Copy(Row, LF, LR - LF));
        ObjSet(Obj, RestKey, Extra);
      end
      { a short row gets the replacement value }
      else if LF > LR then
        for I := LR to LF - 1 do
          ObjSet(Obj, Names[I], RestVal);
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Obj;
    end;
  finally
    R.Free;
  end;
end;

function FormatCsvDictValues(const FieldNames: TStringArray;
  const Rows: array of TJsonValue; const D: TDialect;
  const RestVal: TJsonValue; const ExtrasAction: string;
  WriteHeader: Boolean): string;
var
  Action, Wrong: string;
  R, I, J: Integer;
  Vals: TJsonValueArray = nil;
  Header: TJsonValueArray = nil;
  Found: Boolean;
begin
  Action := LowerCase(ExtrasAction);
  if (Action <> 'raise') and (Action <> 'ignore') then
    raise ECsvValueError.Create(Format(
      'extrasaction (%s) must be ''raise'' or ''ignore''', [Action]));
  ValidateDialect(D);  { DictWriter.__init__ builds the writer next }
  Result := '';
  if WriteHeader then
  begin
    SetLength(Header, Length(FieldNames));
    for I := 0 to High(FieldNames) do
      Header[I] := JsonString(FieldNames[I]);
    Result := FormatCsvRowValues(Header, D);
  end;
  for R := 0 to High(Rows) do
  begin
    { collect all unknown names for one message }
    if Action = 'raise' then
    begin
      Wrong := '';
      for I := 0 to High(Rows[R].Keys) do
      begin
        Found := False;
        for J := 0 to High(FieldNames) do
          if FieldNames[J] = Rows[R].Keys[I] then
            Found := True;
        if not Found then
        begin
          if Wrong <> '' then
            Wrong := Wrong + ', ';
          Wrong := Wrong + PyStrRepr(Rows[R].Keys[I]);
        end;
      end;
      if Wrong <> '' then
        raise ECsvValueError.Create(
          'dict contains fields not in fieldnames: ' + Wrong);
    end;
    SetLength(Vals, Length(FieldNames));
    for I := 0 to High(FieldNames) do
    begin
      { a name the row does not have gets the replacement value }
      J := ObjIndex(Rows[R], FieldNames[I]);
      if J >= 0 then
        Vals[I] := Rows[R].Values[J]
      else
        Vals[I] := RestVal;
    end;
    Result := Result + FormatCsvRowValues(Vals, D);
  end;
end;


// ---- Sniffer: transliteration of Lib/csv.py Sniffer -------------------------

type
  TCharCount = record
    Key: string;
    Count: Integer;
  end;
  TCharCounts = array of TCharCount;

procedure BumpCount(var A: TCharCounts; const Key: string);
var
  I: Integer;
begin
  { the order of the first appearance is kept }
  for I := 0 to High(A) do
    if A[I].Key = Key then
    begin
      Inc(A[I].Count);
      Exit;
    end;
  SetLength(A, Length(A) + 1);
  A[High(A)].Key := Key;
  A[High(A)].Count := 1;
end;

{ max(d, key=d.get): the first key with the largest count }
function MaxKey(const A: TCharCounts): string;
var
  I, Best: Integer;
begin
  Best := 0;
  for I := 1 to High(A) do
    { ">" keeps the first of equal ones }
    if A[I].Count > A[Best].Count then
      Best := I;
  Result := A[Best].Key;
end;

function CountOf(const A: TCharCounts; const Key: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(A) do
    if A[I].Key = Key then
      Exit(A[I].Count);
  Result := 0;
end;

function GroupIdx(P: TRePattern; const Name: string): Integer;
var
  I: Integer;
begin
  { group 0 is the whole match and has no name }
  for I := 1 to High(P.IndexGroup) do
    if P.IndexGroup[I] = Name then
      Exit(I);
  Result := -1;
end;

{ _guess_quote_and_delimiter }
procedure GuessQuoteAndDelimiter(const Data, Delimiters: string;
  HasDelimiters: Boolean; out QuoteChar: string; out DoubleQuote: Boolean;
  out Delim: string; out SkipInitialSpace: Boolean);
const
  { a quoted field between, before, after and without delimiters }
  Patterns: array[0..3] of string = (
    '(?P<delim>[^\w\n"''])(?P<space> ?)(?P<quote>["'']).*?(?P=quote)(?P=delim)',
    '(?:^|\n)(?P<quote>["'']).*?(?P=quote)(?P<delim>[^\w\n"''])(?P<space> ?)',
    '(?P<delim>[^\w\n"''])(?P<space> ?)(?P<quote>["'']).*?(?P=quote)(?:$|\n)',
    '(?:^|\n)(?P<quote>["'']).*?(?P=quote)(?:$|\n)');
var
  I, J, QIdx, DIdx, SIdx, Spaces: Integer;
  P, DQ: TRePattern;
  Matches: TReStringMatches;
  Quotes, Delims: TCharCounts;
  Key, D: string;
  M: TReMatch;
begin
  QuoteChar := '';
  DoubleQuote := False;
  Delim := '';
  SkipInitialSpace := False;
  Matches := nil;
  P := nil;
  { the first pattern that finds anything decides }
  for I := 0 to High(Patterns) do
  begin
    P := ReCompile(Patterns[I], RE_DOTALL or RE_MULTILINE);
    Matches := P.FindAllGroups(Data);
    if Length(Matches) > 0 then
      Break;
  end;
  if Length(Matches) = 0 then
    Exit;  { ('', False, None, 0) }
  Quotes := nil;
  Delims := nil;
  Spaces := 0;
  { the last pattern has no delimiter and no space }
  QIdx := GroupIdx(P, 'quote');
  DIdx := GroupIdx(P, 'delim');
  SIdx := GroupIdx(P, 'space');
  for J := 0 to High(Matches) do
  begin
    { the matches do not include group 0, so one less }
    Key := Matches[J][QIdx - 1];
    if Key <> '' then
      BumpCount(Quotes, Key);
    if DIdx < 0 then
      Continue;
    Key := Matches[J][DIdx - 1];
    if (Key <> '') and ((not HasDelimiters) or (Pos(Key, Delimiters) > 0)) then
      BumpCount(Delims, Key);
    if SIdx < 0 then
      Continue;
    { only the last pattern lacks this group }
    if Matches[J][SIdx - 1] <> '' then
      Inc(Spaces);
  end;
  QuoteChar := MaxKey(Quotes);
  if Length(Delims) > 0 then
  begin
    Delim := MaxKey(Delims);
    { a space behind the delimiter every time }
    SkipInitialSpace := CountOf(Delims, Delim) = Spaces;
    { most likely a single column, whose line end was taken for one }
    if Delim = #10 then
      Delim := '';
  end
  else
  begin
    Delim := '';
    SkipInitialSpace := False;
  end;
  { an extra quote between delimiters means a doubled-quote format }
  D := ReEscape(Delim);
  DQ := ReCompile('((' + D + ')|^)\W*' + QuoteChar + '[^' + D + '\n]*' +
    QuoteChar + '[^' + D + '\n]*' + QuoteChar + '\W*((' + D + ')|$)',
    RE_MULTILINE);
  M := DQ.Search(Data);
  DoubleQuote := M <> nil;
  M.Free;
end;

function CountSub(const S, Sub: string): Integer;
var
  P, K: Integer;
begin
  Result := 0;
  P := 1;
  repeat
    K := PosEx(Sub, S, P);
    if K = 0 then
      Break;
    Inc(Result);
    { matches do not overlap }
    P := K + Length(Sub);
  until False;
end;

type
  TFreqPair = record
    Freq, Count: Integer;
  end;
  TFreqPairs = array of TFreqPair;
  TModeEntry = record
    Ch: Integer;
    Freq, Count: Integer;
  end;

{ _guess_delimiter }
procedure GuessDelimiter(const Sample, Delimiters: string;
  HasDelimiters: Boolean; out Delim: string; out SkipInitialSpace: Boolean);
const
  Preferred: array[0..4] of Char = (',', #9, ';', ' ', ':');
var
  Raw, Data: TStringArray;
  CharFreq: array[0..126] of TFreqPairs;
  Modes: array of TModeEntry = nil;
  Delims: array of TModeEntry = nil;
  I, J, K, C, Freq, ChunkLength, Iteration, StartI, EndI, Best: Integer;
  Total, Consistency, Threshold: Double;
  Found: Boolean;
  Sum: Integer;
  Pair: TFreqPair;
  Items: TFreqPairs;
  Tmp: TModeEntry;

  procedure SetMode(Ch, F, N: Integer);
  var
    Q: Integer;
  begin
    for Q := 0 to High(Modes) do
      { each character keeps the place where it first appeared }
      if Modes[Q].Ch = Ch then
      begin
        Modes[Q].Freq := F;
        Modes[Q].Count := N;
        Exit;
      end;
    SetLength(Modes, Length(Modes) + 1);
    Modes[High(Modes)].Ch := Ch;
    Modes[High(Modes)].Freq := F;
    Modes[High(Modes)].Count := N;
  end;

  function SkipFor(const D: string): Boolean;
  begin
    { every delimiter is followed by a space }
    Result := CountSub(Data[0], D) = CountSub(Data[0], D + ' ');
  end;

  function LessEntry(const A, B: TModeEntry): Boolean;
  begin
    { (v, k) ordering: (freq, count) then the character }
    { the frequency within a line first }
    if A.Freq <> B.Freq then Exit(A.Freq < B.Freq);
    if A.Count <> B.Count then Exit(A.Count < B.Count);
    Result := A.Ch < B.Ch;
  end;

begin
  Delim := '';
  SkipInitialSpace := False;
  { list(filter(None, data.split('\n'))) }
  Raw := Sample.Split([#10]);
  Data := nil;
  for I := 0 to High(Raw) do
    if Raw[I] <> '' then
    begin
      SetLength(Data, Length(Data) + 1);
      Data[High(Data)] := Raw[I];
    end;
  ChunkLength := Length(Data);
  { look at ten lines at a time }
  if ChunkLength > 10 then
    ChunkLength := 10;
  Iteration := 0;
  for C := 0 to 126 do
    CharFreq[C] := nil;
  StartI := 0;
  EndI := ChunkLength;
  while StartI < Length(Data) do
  begin
    Inc(Iteration);
    for I := StartI to EndI - 1 do
    begin
      if I > High(Data) then
        Break;
      { how often is each ASCII character in this line? }
      for C := 0 to 126 do
      begin
        Freq := CountSub(Data[I], Chr(C));
        Found := False;
        { count the lines with the same number }
        for K := 0 to High(CharFreq[C]) do
          if CharFreq[C][K].Freq = Freq then
          begin
            Inc(CharFreq[C][K].Count);
            Found := True;
            Break;
          end;
        if not Found then
        begin
          SetLength(CharFreq[C], Length(CharFreq[C]) + 1);
          CharFreq[C][High(CharFreq[C])].Freq := Freq;
          CharFreq[C][High(CharFreq[C])].Count := 1;
        end;
      end;
    end;
    for C := 0 to 126 do
    begin
      Items := CharFreq[C];
      if Length(Items) = 0 then
        Continue;
      { a character that never appears }
      if (Length(Items) = 1) and (Items[0].Freq = 0) then
        Continue;
      if Length(Items) > 1 then
      begin
        { max(items, key=count): the first largest; minus the rest }
        Best := 0;
        for K := 1 to High(Items) do
          if Items[K].Count > Items[Best].Count then
            Best := K;
        Pair := Items[Best];
        { lines with another number speak against the character }
        Sum := 0;
        for K := 0 to High(Items) do
          if K <> Best then
            Sum := Sum + Items[K].Count;
        SetMode(C, Pair.Freq, Pair.Count - Sum);
      end
      else
        SetMode(C, Items[0].Freq, Items[0].Count);
    end;
    Total := Iteration * ChunkLength;
    if Total > Length(Data) then
      Total := Length(Data);
    Consistency := 1.0;
    Threshold := 0.9;
    { first ask for full agreement, then for less and less }
    while (Length(Delims) = 0) and (Consistency >= Threshold) do
    begin
      for K := 0 to High(Modes) do
        if (Modes[K].Freq > 0) and (Modes[K].Count > 0) then
          if (Modes[K].Count / Total >= Consistency) and
            ((not HasDelimiters) or (Pos(Chr(Modes[K].Ch), Delimiters) > 0)) then
          begin
            Found := False;
            for J := 0 to High(Delims) do
              if Delims[J].Ch = Modes[K].Ch then
              begin
                Delims[J] := Modes[K];
                Found := True;
              end;
            if not Found then
            begin
              SetLength(Delims, Length(Delims) + 1);
              Delims[High(Delims)] := Modes[K];
            end;
          end;
      Consistency := Consistency - 0.01;
    end;
    { a clear answer ends the search }
    if Length(Delims) = 1 then
    begin
      Delim := Chr(Delims[0].Ch);
      SkipInitialSpace := SkipFor(Delim);
      Exit;
    end;
    StartI := EndI;
    EndI := EndI + ChunkLength;
  end;
  if Length(Delims) = 0 then
    Exit;  { ('', 0) }
  { of several, the usual delimiters come first }
  if Length(Delims) > 1 then
    for I := 0 to High(Preferred) do
      for J := 0 to High(Delims) do
        if Chr(Delims[J].Ch) = Preferred[I] then
        begin
          Delim := Preferred[I];
          SkipInitialSpace := SkipFor(Delim);
          Exit;
        end;
  { items.sort(); items[-1] }
  { the largest one after sorting }
  Tmp := Delims[0];
  for J := 1 to High(Delims) do
    if LessEntry(Tmp, Delims[J]) then
      Tmp := Delims[J];
  Delim := Chr(Tmp.Ch);
  SkipInitialSpace := SkipFor(Delim);
end;

function SniffCsvDialect(const Sample: string;
  const Delimiters: string): TDialect;
var
  QuoteChar, Delim: string;
  DoubleQuote, Skip, Has: Boolean;
begin
  Has := Delimiters <> '';
  GuessQuoteAndDelimiter(Sample, Delimiters, Has, QuoteChar, DoubleQuote,
    Delim, Skip);
  { no quotes found: judge by how even the characters are spread }
  if Delim = '' then
    GuessDelimiter(Sample, Delimiters, Has, Delim, Skip);
  if Delim = '' then
    raise ECsvError.Create('Could not determine delimiter');
  Result := ExcelDialect;
  Result.Lineterminator := #13#10;
  Result.Quoting := QUOTE_MINIMAL;
  Result.DoubleQuote := DoubleQuote;
  Result.Delimiter := Delim[1];
  { the sample had no quotes }
  if QuoteChar = '' then
    Result.QuoteChar := '"'
  else
    Result.QuoteChar := QuoteChar[1];
  Result.SkipInitialSpace := Skip;
end;

function SniffCsvDialectDefault(const Sample: string): TDialect;
begin
  Result := SniffCsvDialect(Sample, '');
end;

{ complex(s) accepts s (Objects/complexobject.c complex_from_string_inner) }
function PyComplexParses(const S: string): Boolean;
var
  T: string;
  P: Integer;

  function SkipSpace(var Q: Integer; const U: string): Boolean;
  var
    L: Integer;
  begin
    while (Q <= Length(U)) and IsPyFloatSpace(U, Q, L) do
      Inc(Q, L);
    Result := True;
  end;

  { a float literal at Q (sign optional); advances Q }
  function FloatAt(var Q: Integer; const U: string; AllowSign: Boolean): Boolean;
  var
    Start, R: Integer;
    Low: string;
    Digit: Boolean;

    function DigitRun: Boolean;
    begin
      Result := False;
      if (R > Length(U)) or not (U[R] in ['0'..'9']) then
        Exit;
      while R <= Length(U) do
        if U[R] in ['0'..'9'] then
          Inc(R)
        else if (U[R] = '_') and (R < Length(U)) and (U[R + 1] in ['0'..'9']) then
          Inc(R)
        else
          Break;
      Result := True;
    end;

  begin
    Result := False;
    Start := Q;
    R := Q;
    { the sign may have been read by the caller }
    if AllowSign and (R <= Length(U)) and (U[R] in ['+', '-']) then
      Inc(R);
    Low := LowerCase(Copy(U, R, 8));
    { the long name first, as it begins with the short one }
    if Copy(Low, 1, 8) = 'infinity' then
    begin
      Q := R + 8;
      Exit(True);
    end;
    if (Copy(Low, 1, 3) = 'inf') or (Copy(Low, 1, 3) = 'nan') then
    begin
      Q := R + 3;
      Exit(True);
    end;
    Digit := DigitRun;
    if (R <= Length(U)) and (U[R] = '.') then
    begin
      Inc(R);
      { digits on one side of the point are enough }
      Digit := DigitRun or Digit;
    end;
    if not Digit then
      Exit;
    if (R <= Length(U)) and (U[R] in ['e', 'E']) then
    begin
      { where to go back to if there are no digits }
      Q := R;
      Inc(R);
      if (R <= Length(U)) and (U[R] in ['+', '-']) then
        Inc(R);
      if not DigitRun then
        R := Q;  { the exponent is not part of the number }
    end;
    Q := R;
    Result := Q > Start;
  end;

  function Parse(const U: string): Boolean;
  var
    Q, Save: Integer;
  begin
    Q := 1;
    SkipSpace(Q, U);
    if Q > Length(U) then
      Exit(False);
    { real [ (+|-) imag j ] | imag j | [+|-] j }
    Save := Q;
    if FloatAt(Q, U, True) then
    begin
      if (Q <= Length(U)) and (U[Q] in ['j', 'J']) then
        Inc(Q)  { pure imaginary }
      { the second part has to be imaginary }
      else if (Q <= Length(U)) and (U[Q] in ['+', '-']) then
      begin
        { real followed by an imaginary part }
        Save := Q;
        Inc(Q);
        { a sign and "j" mean one }
        if (Q <= Length(U)) and (U[Q] in ['j', 'J']) then
          Inc(Q)
        else
        begin
          Q := Save;
          if not FloatAt(Q, U, True) then
            Exit(False);
          if (Q > Length(U)) or not (U[Q] in ['j', 'J']) then
            Exit(False);
          Inc(Q);
        end;
      end;
    end
    else
    begin
      { no number: only "j" with a sign or without }
      Q := Save;
      if (Q <= Length(U)) and (U[Q] in ['+', '-']) then
        Inc(Q);
      if (Q > Length(U)) or not (U[Q] in ['j', 'J']) then
        Exit(False);
      Inc(Q);
    end;
    SkipSpace(Q, U);
    { nothing may be left }
    Result := Q > Length(U);
  end;

begin
  T := S;
  P := 1;
  SkipSpace(P, T);
  T := Copy(T, P, MaxInt);
  if (T <> '') and (T[1] = '(') then
  begin
    { a parenthesised form: strip the parens and surrounding space }
    P := Length(T);
    while (P > 0) and (T[P] in [#9..#13, ' ']) do
      Dec(P);
    { the bracket is never closed }
    if (P = 0) or (T[P] <> ')') then
      Exit(False);
    T := Copy(T, 2, P - 2);
  end;
  Result := Parse(T);
end;

function SniffHasHeader(const Sample: string): Boolean;
var
  D: TDialect;
  Lines: TStringArray;
  R: TCsvReader;
  Header, Row: TStringArray;
  Columns, Checked, I, Col, Vote: Integer;
  { columnTypes[col]: -2 = None, -1 = complex, >= 0 a length;
    Alive marks keys still in the dict }
  ColType: array of Integer = nil;
  Alive: array of Boolean = nil;
  ThisType: Integer;

  function CpLength(const S: string): Integer;
  var
    Q: Integer;
  begin
    Result := 0;
    for Q := 1 to Length(S) do
      { bytes 80 to BF belong to a character that was counted }
      if (Ord(S[Q]) and $C0) <> $80 then
        Inc(Result);
  end;

begin
  D := SniffCsvDialect(Sample, '');
  { reader(StringIO(sample), dialect): StringIO splits on '\n' only }
  Lines := nil;
  I := 1;
  Col := 1;
  while I <= Length(Sample) do
  begin
    if Sample[I] = #10 then
    begin
      SetLength(Lines, Length(Lines) + 1);
      Lines[High(Lines)] := Copy(Sample, Col, I - Col + 1);
      Col := I + 1;
    end;
    Inc(I);
  end;
  if Col <= Length(Sample) then
  begin
    SetLength(Lines, Length(Lines) + 1);
    Lines[High(Lines)] := Copy(Sample, Col, MaxInt);
  end;
  R := TCsvReader.CreateLines(Lines, D);
  try
    { the first row might be the header }
    if not R.Next(Header) then
      raise ECsvError.Create('has_header: the sample has no rows');
    Columns := Length(Header);
    SetLength(ColType, Columns);
    SetLength(Alive, Columns);
    for I := 0 to Columns - 1 do
    begin
      { nothing known about any column yet }
      ColType[I] := -2;
      Alive[I] := True;
    end;
    Checked := 0;
    while R.Next(Row) do
    begin
      { a few rows are enough }
      if Checked > 20 then
        Break;
      Inc(Checked);
      { rows of another length tell nothing }
      if Length(Row) <> Columns then
        Continue;
      for Col := 0 to Columns - 1 do
      begin
        if not Alive[Col] then
          Continue;
        { complex() accepts all kinds of numbers }
        if PyComplexParses(Row[Col]) then
          ThisType := -1
        else
          ThisType := CpLength(Row[Col]);
        if ThisType <> ColType[Col] then
        begin
          { the first row sets the type }
          if ColType[Col] = -2 then
            ColType[Col] := ThisType
          else
            { a mixed column tells nothing }
            Alive[Col] := False;
        end;
      end;
    end;
  finally
    R.Free;
  end;
  Vote := 0;
  for Col := 0 to Columns - 1 do
  begin
    if not Alive[Col] then
      Continue;
    { all values had one length: a header would have another one }
    if ColType[Col] >= 0 then
    begin
      if CpLength(Header[Col]) <> ColType[Col] then
        Inc(Vote)
      else
        Dec(Vote);
    end
    else if ColType[Col] = -1 then
    begin
      { a number on top of numbers speaks against a header }
      if PyComplexParses(Header[Col]) then
        Dec(Vote)
      else
        Inc(Vote);
    end
    else
      { colType None: None(header[col]) raises TypeError }
      Inc(Vote);
  end;
  { more votes for a header than against it }
  Result := Vote > 0;
end;


end.
