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
    - Sniffer is ported as a subset (SniffCsvDialect /
      SniffHasHeader): quote+delimiter pattern guessing and the
      delimiter consistency algorithm follow CPython Lib/csv.py,
      with documented adaptations (candidate delimiters are the
      preferred set plus punctuation present in the sample rather
      than every ASCII char; has_header numeric detection is
      float-only, not complex(); an empty sample returns False
      instead of raising StopIteration).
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
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  ECsvError = class(EArgumentException);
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


// ---- Sniffer subset ---------------------------------------------------------

type
  TCharArray = array of Char;
  TIntArray = PyTypes.TIntArray;

  TQuoteMatch = record
    Quote: Char;
    PreDelim: Char;
    PostDelim: Char;
    SpaceBefore: Boolean;
    SpaceAfterPost: Boolean;
    HasDouble: Boolean;
  end;
  TQuoteMatches = array of TQuoteMatch;

function NormalizeNewlines(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if S[I] = #13 then
    begin
      Result := Result + #10;
      if (I < Length(S)) and (S[I + 1] = #10) then
        Inc(I);
    end
    else
      Result := Result + S[I];
    Inc(I);
  end;
end;

function SplitSampleLines(const S: string): TStringArray;
var
  Start, I: Integer;
  Line: string;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
  begin
    if (I > Length(S)) or (S[I] = #10) then
    begin
      Line := Copy(S, Start, I - Start);
      if Line <> '' then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Line;
      end;
      Start := I + 1;
    end;
  end;
end;

function CountCharIn(const Line: string; C: Char): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(Line) do
    if Line[I] = C then
      Inc(Result);
end;

function CountSubstrIn(const Line, Sub: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  I := 1;
  while I + Length(Sub) - 1 <= Length(Line) do
  begin
    if Copy(Line, I, Length(Sub)) = Sub then
    begin
      Inc(Result);
      Inc(I, Length(Sub));
    end
    else
      Inc(I);
  end;
end;

function CharInList(C: Char; const List: TCharArray): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(List) do
    if List[I] = C then
      Result := True;
end;

function BuildCandidates(const Delimiters, Sample: string): TCharArray;
var
  I: Integer;
  C: Char;
  IsWord: Boolean;
begin
  Result := nil;
  if Delimiters <> '' then
  begin
    for I := 1 to Length(Delimiters) do
    begin
      C := Delimiters[I];
      if not CharInList(C, Result) then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := C;
      end;
    end;
    Exit;
  end;
  SetLength(Result, 5);
  Result[0] := ',';
  Result[1] := #9;
  Result[2] := ';';
  Result[3] := ' ';
  Result[4] := ':';
  for I := 1 to Length(Sample) do
  begin
    C := Sample[I];
    IsWord := ((C >= '0') and (C <= '9')) or
      ((C >= 'A') and (C <= 'Z')) or ((C >= 'a') and (C <= 'z')) or
      (C = '_') or (C = '"') or (C = '''') or (C = #10) or (C = #13);
    if (not IsWord) and (not CharInList(C, Result)) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := C;
    end;
  end;
end;

procedure ScanQuoteMatches(const Line: string;
  const Candidates: TCharArray; var Matches: TQuoteMatches);
var
  I, J: Integer;
  Q, PreDelim, PostDelim: Char;
  SpaceBefore, SpaceAfterPost, HasDouble, Closed: Boolean;
begin
  for I := 1 to Length(Line) do
  begin
    Q := Line[I];
    if (Q <> '"') and (Q <> '''') then
      Continue;
    PreDelim := #0;
    SpaceBefore := False;
    if I > 1 then
    begin
      if CharInList(Line[I - 1], Candidates) then
        PreDelim := Line[I - 1]
      else if Line[I - 1] = ' ' then
      begin
        if I = 2 then
          SpaceBefore := True
        else if CharInList(Line[I - 2], Candidates) then
        begin
          SpaceBefore := True;
          PreDelim := Line[I - 2];
        end
        else
          Continue;
      end
      else
        Continue;
    end;
    { find closing quote (doubled quotes stay inside the body) }
    HasDouble := False;
    Closed := False;
    J := I + 1;
    while J <= Length(Line) do
    begin
      if Line[J] = Q then
      begin
        if (J < Length(Line)) and (Line[J + 1] = Q) then
        begin
          HasDouble := True;
          J := J + 2;
        end
        else
        begin
          Closed := True;
          Break;
        end;
      end
      else
        Inc(J);
    end;
    if not Closed then
      Continue;
    PostDelim := #0;
    SpaceAfterPost := False;
    if J < Length(Line) then
    begin
      if CharInList(Line[J + 1], Candidates) then
      begin
        PostDelim := Line[J + 1];
        if (J + 2 <= Length(Line)) and (Line[J + 2] = ' ') then
          SpaceAfterPost := True;
      end
      else
        Continue;
    end;
    if (PreDelim <> #0) and (PostDelim <> #0) and
        (PreDelim <> PostDelim) then
      Continue;
    SetLength(Matches, Length(Matches) + 1);
    Matches[High(Matches)].Quote := Q;
    Matches[High(Matches)].PreDelim := PreDelim;
    Matches[High(Matches)].PostDelim := PostDelim;
    Matches[High(Matches)].SpaceBefore := SpaceBefore;
    Matches[High(Matches)].SpaceAfterPost := SpaceAfterPost;
    Matches[High(Matches)].HasDouble := HasDouble;
  end;
end;

function GuessQuoteAndDelimiter(const Lines: TStringArray;
  const Candidates: TCharArray; out QuoteChar: Char;
  out DoubleQuote: Boolean; out Delim: Char;
  out SkipInitSpace: Boolean): Boolean;
var
  Matches: TQuoteMatches = nil;
  QuoteSeen: array[0..1] of Char;
  I, M, Cnt, BestCount, Spaces: Integer;
  Involved: Boolean;
begin
  QuoteChar := #0;
  DoubleQuote := False;
  Delim := #0;
  SkipInitSpace := False;
  for I := 0 to High(Lines) do
    ScanQuoteMatches(Lines[I], Candidates, Matches);
  if Length(Matches) = 0 then
    Exit(False);
  QuoteSeen[0] := '"';
  QuoteSeen[1] := '''';
  QuoteChar := QuoteSeen[0];
  BestCount := -1;
  for I := 0 to 1 do
  begin
    Cnt := 0;
    for M := 0 to High(Matches) do
      if Matches[M].Quote = QuoteSeen[I] then
        Inc(Cnt);
    if Cnt > BestCount then
    begin
      BestCount := Cnt;
      QuoteChar := QuoteSeen[I];
    end;
  end;
  if BestCount <= 0 then
    Exit(False);
  Delim := #0;
  BestCount := -1;
  for I := 0 to High(Candidates) do
  begin
    Cnt := 0;
    for M := 0 to High(Matches) do
      if Matches[M].Quote = QuoteChar then
      begin
        if (Matches[M].PostDelim = Candidates[I]) or
            ((Matches[M].PostDelim = #0) and
            (Matches[M].PreDelim = Candidates[I])) then
          Inc(Cnt);
      end;
    if Cnt > BestCount then
    begin
      BestCount := Cnt;
      Delim := Candidates[I];
    end;
  end;
  if BestCount <= 0 then
  begin
    Delim := #0;
    Result := True;
    Exit;
  end;
  Spaces := 0;
  Cnt := 0;
  for M := 0 to High(Matches) do
    if Matches[M].Quote = QuoteChar then
    begin
      Involved := (Matches[M].PostDelim = Delim) or
        ((Matches[M].PostDelim = #0) and
        (Matches[M].PreDelim = Delim));
      if Involved then
      begin
        Inc(Cnt);
        if ((Matches[M].PreDelim = Delim) and
            Matches[M].SpaceBefore) or
            ((Matches[M].PostDelim = Delim) and
            Matches[M].SpaceAfterPost) then
          Inc(Spaces);
        if Matches[M].HasDouble then
          DoubleQuote := True;
      end;
    end;
  SkipInitSpace := Spaces = Cnt;
  Result := True;
end;

function ComputeSkipInitialSpace(const FirstLine: string;
  D: Char): Boolean;
begin
  Result := CountCharIn(FirstLine, D) =
    CountSubstrIn(FirstLine, D + ' ');
end;

function GuessDelimiter(const Lines: TStringArray;
  const Candidates: TCharArray; out Delim: Char;
  out SkipInitSpace: Boolean): Boolean;
var
  Meta: array of TIntArray = nil;
  ModeFreqArr, ModeAdjArr: TIntArray;
  FoundList: TCharArray = nil;
  ChunkSize, Processed, StartIdx, EndIdx, LI, CI, Freq, F, Items, ModeF,
    ModeMeta, Pct, I, J: Integer;
  PrefFound: Boolean;
begin
  Delim := #0;
  SkipInitSpace := False;
  Result := False;
  if Length(Lines) = 0 then
    Exit;
  ChunkSize := 10;
  if Length(Lines) < ChunkSize then
    ChunkSize := Length(Lines);
  SetLength(Meta, Length(Candidates));
  for CI := 0 to High(Candidates) do
    Meta[CI] := nil;
  SetLength(ModeFreqArr, Length(Candidates));
  SetLength(ModeAdjArr, Length(Candidates));
  StartIdx := 0;
  Processed := 0;
  while StartIdx < Length(Lines) do
  begin
    EndIdx := StartIdx + ChunkSize;
    if EndIdx > Length(Lines) then
      EndIdx := Length(Lines);
    for LI := StartIdx to EndIdx - 1 do
      for CI := 0 to High(Candidates) do
      begin
        Freq := CountCharIn(Lines[LI], Candidates[CI]);
        if Freq >= Length(Meta[CI]) then
          SetLength(Meta[CI], Freq + 1);
        Meta[CI][Freq] := Meta[CI][Freq] + 1;
      end;
    Processed := EndIdx;
    for CI := 0 to High(Candidates) do
    begin
      ModeFreqArr[CI] := 0;
      ModeAdjArr[CI] := 0;
      Items := 0;
      ModeF := 0;
      ModeMeta := -1;
      for F := 0 to High(Meta[CI]) do
        if Meta[CI][F] > 0 then
        begin
          Inc(Items);
          if Meta[CI][F] > ModeMeta then
          begin
            ModeMeta := Meta[CI][F];
            ModeF := F;
          end;
        end;
      if (Items = 1) and (ModeF = 0) then
        Continue;
      ModeFreqArr[CI] := ModeF;
      if Items > 1 then
        ModeAdjArr[CI] := ModeMeta - (Processed - ModeMeta)
      else
        ModeAdjArr[CI] := ModeMeta;
    end;
    if Length(FoundList) = 0 then
    begin
      Pct := 100;
      while (Pct >= 90) and (Length(FoundList) = 0) do
      begin
        for CI := 0 to High(Candidates) do
          if (ModeFreqArr[CI] > 0) and (ModeAdjArr[CI] > 0) and
              (ModeAdjArr[CI] * 100 >= Pct * Processed) then
          begin
            SetLength(FoundList, Length(FoundList) + 1);
            FoundList[High(FoundList)] := Candidates[CI];
          end;
        Dec(Pct);
      end;
    end;
    if Length(FoundList) = 1 then
    begin
      Delim := FoundList[0];
      SkipInitSpace := ComputeSkipInitialSpace(Lines[0], Delim);
      Result := True;
      Exit;
    end;
    StartIdx := EndIdx;
  end;
  if Length(FoundList) = 0 then
    Exit(False);
  { preferred order fallback: comma, tab, semicolon, space, colon }
  Delim := FoundList[High(FoundList)];
  PrefFound := False;
  I := 0;
  while (I <= 4) and not PrefFound do
  begin
    case I of
      0: F := Ord(',');
      1: F := Ord(#9);
      2: F := Ord(';');
      3: F := Ord(' ');
      else F := Ord(':');
    end;
    for J := 0 to High(FoundList) do
      if Ord(FoundList[J]) = F then
      begin
        Delim := FoundList[J];
        PrefFound := True;
        Break;
      end;
    Inc(I);
  end;
  SkipInitSpace := ComputeSkipInitialSpace(Lines[0], Delim);
  Result := True;
end;

function SniffCsvDialect(const Sample: string;
  const Delimiters: string): TDialect;
var
  Lines: TStringArray = nil;
  Candidates: TCharArray = nil;
  Normalized: string;
  QuoteChar, Delim: Char;
  DoubleQuote, SkipInitSpace, FoundQuote: Boolean;
begin
  Normalized := NormalizeNewlines(Sample);
  Lines := SplitSampleLines(Normalized);
  Candidates := BuildCandidates(Delimiters, Normalized);
  QuoteChar := #0;
  DoubleQuote := False;
  Delim := #0;
  SkipInitSpace := False;
  FoundQuote := GuessQuoteAndDelimiter(Lines, Candidates, QuoteChar,
    DoubleQuote, Delim, SkipInitSpace);
  if not FoundQuote then
    DoubleQuote := False;
  if Delim = #0 then
  begin
    if not GuessDelimiter(Lines, Candidates, Delim, SkipInitSpace) then
      raise ECsvError.Create('Could not determine delimiter');
  end;
  Result := ExcelDialect;
  Result.Delimiter := Delim;
  if QuoteChar <> #0 then
    Result.QuoteChar := QuoteChar
  else
    Result.QuoteChar := '"';
  Result.DoubleQuote := DoubleQuote;
  Result.SkipInitialSpace := SkipInitSpace;
end;

function SniffCsvDialectDefault(const Sample: string): TDialect;
begin
  Result := SniffCsvDialect(Sample, '');
end;

function IsNumericText(const S: string): Boolean;
var
  T: string;
  I, Len, Digits: Integer;
begin
  T := S;
  while (Length(T) > 0) and (T[1] = ' ') do
    Delete(T, 1, 1);
  while (Length(T) > 0) and (T[Length(T)] = ' ') do
    Delete(T, Length(T), 1);
  if T = '' then
    Exit(False);
  I := 1;
  Len := Length(T);
  if (I <= Len) and ((T[I] = '+') or (T[I] = '-')) then
    Inc(I);
  if (UpperCase(Copy(T, I, 3)) = 'INF') or
      (UpperCase(Copy(T, I, 8)) = 'INFINITY') or
      (UpperCase(Copy(T, I, 3)) = 'NAN') then
  begin
    Result := (I + 3 = Len + 1) or (I + 8 = Len + 1);
    Exit;
  end;
  Digits := 0;
  while (I <= Len) and (T[I] >= '0') and (T[I] <= '9') do
  begin
    Inc(I);
    Inc(Digits);
  end;
  if (I <= Len) and (T[I] = '.') then
  begin
    Inc(I);
    while (I <= Len) and (T[I] >= '0') and (T[I] <= '9') do
    begin
      Inc(I);
      Inc(Digits);
    end;
  end;
  if Digits = 0 then
    Exit(False);
  if (I <= Len) and ((T[I] = 'e') or (T[I] = 'E')) then
  begin
    Inc(I);
    if (I <= Len) and ((T[I] = '+') or (T[I] = '-')) then
      Inc(I);
    Digits := 0;
    while (I <= Len) and (T[I] >= '0') and (T[I] <= '9') do
    begin
      Inc(I);
      Inc(Digits);
    end;
    if Digits = 0 then
      Exit(False);
  end;
  Result := I > Len;
end;

function SniffHasHeader(const Sample: string): Boolean;
var
  D: TDialect;
  Rows: TStringsArray = nil;
  Cols, R, C, Checked, Vote: Integer;
  Kinds: TIntArray = nil;
  Lens: TIntArray = nil;
  ThisKind, ThisLen: Integer;
begin
  D := SniffCsvDialectDefault(Sample);
  ParseCsv(Sample, D, Rows);
  if Length(Rows) = 0 then
    Exit(False);
  Cols := Length(Rows[0]);
  if Cols = 0 then
    Exit(False);
  SetLength(Kinds, Cols);
  SetLength(Lens, Cols);
  Checked := 0;
  for R := 1 to High(Rows) do
  begin
    Inc(Checked);
    if Checked > 20 then
      Break;
    if Length(Rows[R]) <> Cols then
      Continue;
    for C := 0 to Cols - 1 do
    begin
      if Kinds[C] = 3 then
        Continue;
      if IsNumericText(Rows[R][C]) then
      begin
        ThisKind := 1;
        ThisLen := 0;
      end
      else
      begin
        ThisKind := 2;
        ThisLen := Length(Rows[R][C]);
      end;
      if Kinds[C] = 0 then
      begin
        Kinds[C] := ThisKind;
        Lens[C] := ThisLen;
      end
      else if (Kinds[C] <> ThisKind) or
          ((Kinds[C] = 2) and (Lens[C] <> ThisLen)) then
        Kinds[C] := 3;
    end;
  end;
  Vote := 0;
  for C := 0 to Cols - 1 do
  begin
    if Kinds[C] = 3 then
      Continue;
    if Kinds[C] = 2 then
    begin
      if Length(Rows[0][C]) <> Lens[C] then
        Inc(Vote)
      else
        Dec(Vote);
    end
    else if (Kinds[C] = 1) and IsNumericText(Rows[0][C]) then
      Dec(Vote)
    else
      Inc(Vote);
  end;
  Result := Vote > 0;
end;

end.
