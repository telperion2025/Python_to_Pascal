unit TablesText;

{ TablesText - text around the unit Tables: CSV files, string columns
  (the pandas .str methods), date formats and printing.

  Own infrastructure, following pandas 2.2 where a pandas operation of
  the same purpose exists. The rules in the header of Tables hold here
  too: missing cells stay missing, a mask is False for them, and a
  NewName that exists is overwritten (give the same name twice to change
  a column in place).

  CSV reading follows pd.read_csv with the C parser: blank lines are
  skipped, a quoted field is still tested for missing-value words and
  numbers, a repeated name becomes name.1, short lines are filled with
  missing values and a line that is too long is an error. A column is
  read as int, float, bool or text, in that order of preference; a bool
  column with missing values stays tckBool. Integers beyond 64 bits are
  read as float.

  Differences from pandas:
    - Numbers are rounded correctly; pandas may differ in the last digit.
    - An extra leading column is an error, not a row index.
    - ParseDates and an empty Format accept ISO dates only.
    - TableTextContains and TableTextReplace take plain text unless
      Regex is True. Patterns are those of the unit Re.
    - TableTextUpper changes one character into one character.

  Text is UTF-8; positions and lengths count code points.

  Goldens: src/tables_goldens.py (pandas 2.2.3). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, Tables;

type
  TTableCsvOptions = record
    Delimiter: Char;
    HasHeader: Boolean;              { False: names from Names, or 0, 1 .. }
    Names: TTableStringData;         { replaces the names in the file }
    SkipRows: Integer;               { lines to leave out at the start }
    SkipFooter: Integer;             { records to leave out at the end }
    Columns: TTableStringData;       { usecols; empty = all }
    AsText: TTableStringData;        { columns that are not converted }
    ParseDates: TTableStringData;
    MissingWords: TTableStringData;  { besides the pandas defaults }
  end;

  TTableTextFunc = function(const S: string): string;

{ ---- CSV ---- }
function TableCsvOptions: TTableCsvOptions;
function TableFromCsv(const Text: string): TTable; overload;
function TableFromCsv(const Text: string;
  const Options: TTableCsvOptions): TTable; overload;
function TableReadCsv(const FileName: string): TTable; overload;
function TableReadCsv(const FileName: string;
  const Options: TTableCsvOptions): TTable; overload;
{ whether pandas takes this text for a missing value }
function TableIsMissingWord(const S: string): Boolean;
{ df.to_csv(index=False), lines ending in #10 }
function TableToCsv(const T: TTable; Delimiter: Char = ','): string;
procedure TableWriteCsv(const T: TTable; const FileName: string;
  Delimiter: Char = ',');

{ ---- String columns ---- }
procedure TableTextStrip(var T: TTable; const NewName, ColName: string);
procedure TableTextLower(var T: TTable; const NewName, ColName: string);
procedure TableTextUpper(var T: TTable; const NewName, ColName: string);
procedure TableTextReplace(var T: TTable; const NewName, ColName, OldText,
  NewText: string; Regex: Boolean = False);
{ .str[Start:Stop]; negative positions count from the end }
procedure TableTextSlice(var T: TTable; const NewName, ColName: string;
  Start: Integer; Stop: Integer = MaxInt);
{ .str.findall(Pattern).str[Index]: the match number Index, from 0 or,
  when negative, from the end; missing where there is none }
procedure TableTextMatch(var T: TTable; const NewName, ColName,
  Pattern: string; Index: Integer = 0);
{ .str.count(Pattern) }
procedure TableTextCount(var T: TTable; const NewName, ColName,
  Pattern: string);
procedure TableTextLength(var T: TTable; const NewName, ColName: string);
{ F for every value that is present }
procedure TableTextMap(var T: TTable; const NewName, ColName: string;
  F: TTableTextFunc);
function TableTextStartsWith(const T: TTable; const ColName,
  Part: string): TTableMask;
function TableTextEndsWith(const T: TTable; const ColName,
  Part: string): TTableMask;
function TableTextContains(const T: TTable; const ColName, Part: string;
  Regex: Boolean = False): TTableMask;
{ df.filter(regex=Pattern).columns }
function TableColumnsMatching(const T: TTable;
  const Pattern: string): TTableStringData;

{ ---- Dates ---- }
{ pd.to_datetime(df[col], format=Format); Coerce makes text that does not
  fit missing. Format '' reads ISO dates. }
procedure TableToDates(var T: TTable; const ColName: string;
  const Format: string = ''; Coerce: Boolean = False);
{ .dt.strftime(Format) }
procedure TableFormatDates(var T: TTable; const NewName, ColName,
  Format: string);

{ ---- Printing ---- }
{ df.info(): the columns column, kind, present }
function TableInfo(const T: TTable): TTable;
{ The table with aligned columns. With more than MaxRows rows the middle
  is left out. }
function TableToText(const T: TTable; MaxRows: Integer = 60): string;

implementation

uses
  UnicodeData, PyTypes, Re, DateTimeX, HtmlParser;

{ ---- CSV reading ---- }

type
  TCsvCells = record
    Fields: TTableStringData;      { all fields, one line after another }
    FieldCount: Integer;
    Starts: TTableRowIndex;        { the first field of each line }
    LineNo: TTableRowIndex;        { the line in the file, from 1 }
    LineCount: Integer;
  end;

function TableCsvOptions: TTableCsvOptions;
begin
  { the defaults of pd.read_csv: commas and a header line; a nil list means no
    wish of that sort }
  Result.Delimiter := ',';
  Result.HasHeader := True;
  Result.Names := nil;
  Result.SkipRows := 0;
  Result.SkipFooter := 0;
  Result.Columns := nil;
  Result.AsText := nil;
  Result.ParseDates := nil;
  Result.MissingWords := nil;
end;

procedure AddField(var Cells: TCsvCells; const S: string);
begin
  { grow by doubling, so a large file is not copied for every field }
  if Cells.FieldCount = Length(Cells.Fields) then
    SetLength(Cells.Fields, Cells.FieldCount * 2 + 64);
  Cells.Fields[Cells.FieldCount] := S;
  Inc(Cells.FieldCount);
end;

procedure AddLine(var Cells: TCsvCells; LineNo: Integer);
begin
  if Cells.LineCount = Length(Cells.Starts) then
  begin
    SetLength(Cells.Starts, Cells.LineCount * 2 + 64);
    SetLength(Cells.LineNo, Length(Cells.Starts));
  end;
  { the line's fields begin where the list of fields ends now; those of the
    next line end it }
  Cells.Starts[Cells.LineCount] := Cells.FieldCount;
  Cells.LineNo[Cells.LineCount] := LineNo;
  Inc(Cells.LineCount);
end;

{ Splits Text into fields; blank lines are left out. }
procedure SplitCsv(const Text: string; Delimiter: Char; SkipRows: Integer;
  out Cells: TCsvCells);  { entry point }
var
  { P is the reading place, N the length, LineNo the line of the file at P,
    Line the one where the record began }
  P, N, Start, LineNo, Line: Integer;
  Quoted: string;

  { the end of the text counts as a line end; the last line may lack its line
    feed }
  function AtLineEnd: Boolean;
  begin
    Result := (P > N) or (Text[P] in [#10, #13]);
  end;

  procedure EndLine;
  begin
    if P > N then
      Exit;
    { CR LF is one line end; a lone CR or a lone LF is one too }
    if (Text[P] = #13) and (P < N) and (Text[P + 1] = #10) then
      Inc(P);
    Inc(P);
    Inc(LineNo);
  end;

  { P is behind the opening quote; leaves P behind the closing one }
  procedure ReadQuoted;
  begin
    while True do
    begin
      Start := P;
      while (P <= N) and (Text[P] <> '"') do
      begin
        { a quoted field may hold line feeds, which count as lines of the file
          but not of the table }
        if Text[P] = #10 then
          Inc(LineNo);
        Inc(P);
      end;
      Quoted := Quoted + Copy(Text, Start, P - Start);
      if P > N then
        raise ETableError.CreateFmt('the quoted field that starts in line ' +
          '%d does not end', [Line]);
      { behind the quote }
      Inc(P);
      { a single quote ends the field; a doubled one stands for a quote in the
        text }
      if (P > N) or (Text[P] <> '"') then
        Exit;
      Quoted := Quoted + '"';
      Inc(P);
    end;
  end;

  procedure ReadField;
  begin
    Quoted := '';
    if (P <= N) and (Text[P] = '"') then
    begin
      Inc(P);
      ReadQuoted;
    end;
    { delimiters count again after the closing quote }
    { the rest up to the delimiter, normally empty after a quoted part }
    Start := P;
    while (not AtLineEnd) and (Text[P] <> Delimiter) do
      Inc(P);
    AddField(Cells, Quoted + Copy(Text, Start, P - Start));
  end;

begin
  Cells.Fields := nil;
  Cells.Starts := nil;
  Cells.LineNo := nil;
  Cells.FieldCount := 0;
  Cells.LineCount := 0;
  N := Length(Text);
  P := 1;
  { the byte order mark of UTF-8 is not data }
  if Copy(Text, 1, 3) = #$EF#$BB#$BF then
    P := 4;
  LineNo := 1;
  { lines are skipped as they are, without looking for quotes }
  while (LineNo <= SkipRows) and (P <= N) do
  begin
    while not AtLineEnd do
      Inc(P);
    EndLine;
  end;
  while P <= N do
  begin
    { a line with nothing but spaces is blank as well }
    Start := P;
    while (P <= N) and (Text[P] = ' ') do
      Inc(P);
    { at the end of the text there is no line to end, and EndLine does nothing
      }
    if AtLineEnd then
    begin
      EndLine;
      Continue;
    end;
    { not blank: the spaces belong to the first field }
    P := Start;
    Line := LineNo;
    AddLine(Cells, LineNo);
    ReadField;
    { a delimiter at the end of the line opens one more, empty field }
    while (P <= N) and (Text[P] = Delimiter) do
    begin
      Inc(P);
      ReadField;
    end;
    EndLine;
  end;
  AddLine(Cells, LineNo);            { the end of the last line }
  { the extra entry closes the last line but is no line itself }
  Dec(Cells.LineCount);
end;

function IndexOfText(const List: TTableStringData; const S: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(List) do
    if List[I] = S then
      Exit(I);
  Result := -1;
end;

function IsMissingWord(const S: string;
  const More: TTableStringData): Boolean;
begin
  { the words that pd.read_csv takes for NaN; upper and lower case matter }
  case S of
    '', '#N/A', '#N/A N/A', '#NA', '-1.#IND', '-1.#QNAN', '-NaN', '-nan',
    '1.#IND', '1.#QNAN', '<NA>', 'N/A', 'NA', 'NULL', 'NaN', 'None', 'n/a',
    'nan', 'null': Result := True;
  else
    Result := IndexOfText(More, S) >= 0;
  end;
end;

function TableIsMissingWord(const S: string): Boolean;
begin
  Result := IsMissingWord(S, nil);
end;

{ only these spellings make a bool column; yes, no, 1 and 0 do not }
function BoolOf(const S: string; out Value: Int64): Boolean;
begin
  Value := 0;
  Result := True;
  case S of
    'True', 'TRUE', 'true': Value := 1;
    'False', 'FALSE', 'false': ;
  else
    Result := False;
  end;
end;

{ A column of fields in the kind that fits all of them }
function InferColumn(const Name: string; const Fields: TTableStringData;
  const Missing: TTableMask; AsText: Boolean): TTableColumn;
var
  R, N, Present: Integer;
  AllInt, AllNumber, AllBool, AnyMissing, IsInt: Boolean;
  Numbers: TTableColumnData = nil;
  Ints: TTableIntData = nil;
  Bools: TTableIntData = nil;
begin
  N := Length(Fields);
  SetLength(Numbers, N);
  SetLength(Ints, N);
  SetLength(Bools, N);
  { each guess holds until a field disagrees }
  AllInt := not AsText;
  AllNumber := not AsText;
  AllBool := not AsText;
  AnyMissing := False;
  Present := 0;
  for R := 0 to N - 1 do
  begin
    if Missing[R] then
    begin
      AnyMissing := True;
      Numbers[R] := TableNaN;
      Bools[R] := cTableMissing;
      { a gap speaks against no kind here; int is ruled out below }
      Continue;
    end;
    Inc(Present);
    if AllNumber then
    begin
      AllNumber := TableTryParseNumber(Fields[R], Numbers[R], IsInt, Ints[R]);
      { a number too large for Int64 counts as float }
      AllInt := AllInt and AllNumber and IsInt;
    end;
    if AllBool then
      AllBool := BoolOf(Fields[R], Bools[R]);
    { the column is text and has gaps: the remaining fields can tell nothing
      new. Without a gap so far the search for one goes on }
    if not (AllNumber or AllBool) then
      if AnyMissing then
        Break;
  end;
  Result.Name := Name;
  Result.Data := nil;
  Result.Text := nil;
  Result.Null := nil;
  Result.Ints := nil;
  Result.Categories := nil;
  Result.Ordered := False;
  { int only without gaps, since int64 has no missing value }
  if AllInt and (Present = N) and (N > 0) then
  begin
    Result.Kind := tckInt;
    Result.Ints := Ints;
  end
  { also a column with gaps only, which pandas reads as float }
  else if AllNumber and ((Present > 0) or (N > 0)) then
  begin
    Result.Kind := tckFloat;
    Result.Data := Numbers;
  end
  { a bool column may have gaps here }
  else if AllBool and (Present > 0) then
  begin
    Result.Kind := tckBool;
    Result.Ints := Bools;
  end
  else
  begin
    Result.Kind := tckString;
    Result.Text := Copy(Fields, 0, N);
    if AnyMissing then
    { a word such as NA is not kept as the text of a missing cell }
    begin
      Result.Null := Copy(Missing, 0, N);
      for R := 0 to N - 1 do
        if Missing[R] then
          Result.Text[R] := '';
    end;
  end;
end;

{ Repeated names become name.1, name.2 ... }
procedure MakeNamesUnique(var Names: TTableStringData);
var
  I, K, Count: Integer;
  S: string;
begin
  for I := 0 to High(Names) do
  begin
    S := Names[I];
    Count := 0;
    K := 0;
    { compare with all names that are settled already; after a new suffix the
      search starts over }
    while K < I do
      if Names[K] = S then
      begin
        Inc(Count);
        S := Names[I] + '.' + IntToStr(Count);
        K := 0;
      end
      else
        Inc(K);
    Names[I] := S;
  end;
end;

{ a wrong column name in the options is an error rather than being passed over
  }
procedure RequireNames(const List, Names: TTableStringData);  { entry point }
var
  I: Integer;
begin
  for I := 0 to High(List) do
    if IndexOfText(Names, List[I]) < 0 then
      raise ETableError.CreateFmt('no column named ''%s''', [List[I]]);
end;

function TableFromCsv(const Text: string;
  const Options: TTableCsvOptions): TTable;  { entry point }
var
  Cells: TCsvCells;
  Names: TTableStringData = nil;
  Fields: TTableStringData = nil;
  Missing: TTableMask = nil;
  Width, First, Rows, I, C, R, Count: Integer;
  Column: TTableColumn;
begin
  SplitCsv(Text, Options.Delimiter, Options.SkipRows, Cells);
  if Cells.LineCount = 0 then
  begin
    { with names and no header line an empty file is a valid table without
      rows }
    if Options.HasHeader or (Length(Options.Names) = 0) then
      raise ETableError.Create('No columns to parse from file');
    Width := 0;
  end
  else
    { the first line sets the number of columns: it runs from field 0 to the
      start of line 1 }
    Width := Cells.Starts[1];
  { the first line of data: 1 behind a header, else 0 }
  First := Ord(Options.HasHeader);
  if Length(Options.Names) > 0 then
  begin
    { fewer fields than names is fine: the remaining columns are missing }
    if Width > Length(Options.Names) then
      raise ETableError.CreateFmt('the file has %d columns but %d names ' +
        'are given', [Width, Length(Options.Names)]);
    Names := Copy(Options.Names, 0, Length(Options.Names));
  end
  else
  begin
    SetLength(Names, Width);
    for C := 0 to Width - 1 do
      { without a header the columns are numbered from 0 }
      if not Options.HasHeader then
        Names[C] := IntToStr(C)
      { as pandas names a header field that is empty }
      else if Cells.Fields[C] = '' then
        Names[C] := 'Unnamed: ' + IntToStr(C)
      else
        Names[C] := Cells.Fields[C];
    MakeNamesUnique(Names);
  end;
  Width := Length(Names);
  RequireNames(Options.Columns, Names);
  { the footer is counted in lines that are not blank }
  Rows := Cells.LineCount - First - Options.SkipFooter;
  if Rows < 0 then
    Rows := 0;
  for R := 0 to Rows - 1 do
  begin
    I := First + R;
    { a line with too many fields is an error, one with too few gets missing
      values }
    Count := Cells.Starts[I + 1] - Cells.Starts[I];
    if Count > Width then
      raise ETableError.CreateFmt('Expected %d fields in line %d, saw %d',
        [Width, Cells.LineNo[I], Count]);
  end;
  Result := TableCreate;
  for C := 0 to Width - 1 do
  begin
    { a list of columns picks from the file; the order stays that of the file
      }
    if (Length(Options.Columns) > 0) and
      (IndexOfText(Options.Columns, Names[C]) < 0) then
      Continue;
    Fields := nil;
    Missing := nil;
    SetLength(Fields, Rows);
    SetLength(Missing, Rows);
    for R := 0 to Rows - 1 do
    begin
      { the field number C of the line, if the line is that long; otherwise
        the text is empty and so missing }
      I := Cells.Starts[First + R] + C;
      if I < Cells.Starts[First + R + 1] then
        Fields[R] := Cells.Fields[I];
      Missing[R] := IsMissingWord(Fields[R], Options.MissingWords);
    end;
    { columns with dates stay text here and are converted at the end }
    Column := InferColumn(Names[C], Fields, Missing,
      (IndexOfText(Options.AsText, Names[C]) >= 0) or
      (IndexOfText(Options.ParseDates, Names[C]) >= 0));
    TablePutColumn(Result, Column);
  end;
  { this is late enough, since a name that does not exist had no effect }
  RequireNames(Options.AsText, Names);
  { only ISO dates; other forms need TableToDates afterwards }
  for I := 0 to High(Options.ParseDates) do
    TableConvert(Result, Options.ParseDates[I], tckDate);
end;

function TableFromCsv(const Text: string): TTable;
begin
  Result := TableFromCsv(Text, TableCsvOptions);
end;

{ the whole file is read at once, as UTF-8 bytes }
function TableReadCsv(const FileName: string;
  const Options: TTableCsvOptions): TTable;
var
  F: TFileStream;
  Text: string = '';
begin
  F := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
  try
    SetLength(Text, F.Size);
    { Text[1] does not exist for an empty file }
    if Text <> '' then
      F.ReadBuffer(Text[1], Length(Text));
  finally
    F.Free;
  end;
  Result := TableFromCsv(Text, Options);
end;

function TableReadCsv(const FileName: string): TTable;
begin
  Result := TableReadCsv(FileName, TableCsvOptions);
end;

{ ---- CSV writing ---- }

function CsvField(const S: string; Delimiter: Char): string;
var
  I: Integer;
  Quote: Boolean;
begin
  Quote := False;
  for I := 1 to Length(S) do
    { only what would be misread is put into quotes, like csv.QUOTE_MINIMAL }
    Quote := Quote or (S[I] in [Delimiter, '"', #10, #13]);
  Result := S;
  if Quote then
    Result := '"' + StringReplace(S, '"', '""', [rfReplaceAll]) + '"';
end;

{ The cells of a column as text. Dates have a time of day in all rows as
  soon as one row needs it. }
function ColumnTexts(const T: TTable; const C: TTableColumn):
  TTableStringData;
var
  R: Integer;
  Clock: Boolean;
begin
  Result := nil;
  SetLength(Result, T.RowCount);
  Clock := False;
  { pandas writes the time in all rows or in none }
  if C.Kind = tckDate then
    for R := 0 to T.RowCount - 1 do
      Clock := Clock or ((C.Ints[R] <> cTableMissing) and
        (C.Ints[R] mod cTableDay <> 0));
  for R := 0 to T.RowCount - 1 do
  begin
    Result[R] := TableCellText(T, R, C.Name);
    { a date without a time has 10 characters }
    if Clock and (Length(Result[R]) = 10) then
      Result[R] := Result[R] + ' 00:00:00';
  end;
end;

function TableToCsv(const T: TTable; Delimiter: Char): string;
var
  Texts: array of TTableStringData = nil;
  Lines: TStringList;
  Line, Field: string;
  R, C: Integer;
begin
  SetLength(Texts, TableColumnCount(T));
  for C := 0 to High(Texts) do
    { the text of all cells is made column by column and written row by row }
    Texts[C] := ColumnTexts(T, T.Columns[C]);
  Lines := TStringList.Create;
  try
    { line feeds on every system, so that the file does not depend on where it
      was written }
    Lines.LineBreak := #10;
    { row -1 is the header line }
    for R := -1 to T.RowCount - 1 do
    begin
      Line := '';
      for C := 0 to High(Texts) do
      begin
        if R < 0 then
          Field := T.Columns[C].Name
        else
          Field := Texts[C][R];
        if C > 0 then
          Line := Line + Delimiter;
        Line := Line + CsvField(Field, Delimiter);
      end;
      { a blank line would be skipped by a reader }
      if (Line = '') and (Length(Texts) = 1) then
        Line := '""';
      Lines.Add(Line);
    end;
    Result := Lines.Text;
  finally
    Lines.Free;
  end;
end;

{ an existing file is replaced }
procedure TableWriteCsv(const T: TTable; const FileName: string;
  Delimiter: Char);
var
  F: TFileStream;
  Text: string;
begin
  Text := TableToCsv(T, Delimiter);
  F := TFileStream.Create(FileName, fmCreate);
  try
    F.WriteBuffer(Text[1], Length(Text));
  finally
    F.Free;
  end;
end;

{ ---- String columns ---- }

{ works for text and category columns, others raise. The text of missing cells
  is empty }
{ The column as text of its own, named NewName }
function TextColumn(const T: TTable; const NewName,
  ColName: string): TTableColumn;
var
  Missing: TTableMask;
begin
  Result.Name := NewName;
  Result.Kind := tckString;
  Result.Data := nil;
  Result.Ints := nil;
  Result.Categories := nil;
  Result.Ordered := False;
  Result.Text := TableColumnStrings(T, ColName);
  Missing := TableIsNull(T, ColName);
  Result.Null := nil;
  { the flags are kept only if there is a gap }
  if MaskAny(Missing) then
    Result.Null := Missing;
end;

function Present(const C: TTableColumn; R: Integer): Boolean;
begin
  Result := (C.Null = nil) or not C.Null[R];
end;

{ str.strip(): Unicode white space at both ends }
function StripText(const S: string): string;
var
  First, Last, P: Integer;

  { The length of the white space at I, or 0 }
  function SpaceAt(I: Integer): Integer;
  begin
    Result := 0;
    case S[I] of
      { tab to carriage return, the four separators 28 to 31, and the space }
      #9..#13, #28..#32: Result := 1;
      #$C2:
        { next line and no-break space }
        if (Copy(S, I, 2) = #$C2#$85) or (Copy(S, I, 2) = #$C2#$A0) then
          Result := 2;
      #$E1:
        { ogham space mark }
        if Copy(S, I, 3) = #$E1#$9A#$80 then
          Result := 3;
      #$E2:
        { the spaces U+2000 to U+200A, the line and paragraph separators, the
          narrow no-break space and U+205F }
        if (I + 2 <= Length(S)) and
          ((S[I + 1] = #$80) and (S[I + 2] in [#$80..#$8A, #$A8, #$A9,
          #$AF]) or (S[I + 1] = #$81) and (S[I + 2] = #$9F)) then
          Result := 3;
      #$E3:
        { ideographic space }
        if Copy(S, I, 3) = #$E3#$80#$80 then
          Result := 3;
    end;
  end;

begin
  First := 1;
  while (First <= Length(S)) and (SpaceAt(First) > 0) do
    Inc(First, SpaceAt(First));
  Last := Length(S);
  while Last >= First do
  begin
    { go back to the first byte of the last character; bytes 10xxxxxx continue
      one }
    P := Last;
    while (P > First) and ((Ord(S[P]) and $C0) = $80) do
      Dec(P);
    { the white space must end exactly at Last }
    if (SpaceAt(P) = 0) or (P + SpaceAt(P) - 1 <> Last) then
      Break;
    Last := P - 1;
  end;
  Result := Copy(S, First, Last - First + 1);
end;

function UpperText(const S: string): string;
var
  U: UnicodeString;
  Bytes: RawByteString;
begin
  U := '';
  { True: with the full mapping, in which a letter may become two }
  UnicodeToUpper(UTF8Decode(S), True, U);
  Bytes := UTF8Encode(U);
  { the same bytes, marked like every other string of the program; on
    Windows a comparison would convert them otherwise }
  SetCodePage(Bytes, DefaultSystemCodePage, False);
  Result := Bytes;
end;

{ missing cells stay missing and F never sees them }
procedure TableTextMap(var T: TTable; const NewName, ColName: string;
  F: TTableTextFunc);
var
  C: TTableColumn;
  R: Integer;
begin
  C := TextColumn(T, NewName, ColName);
  for R := 0 to High(C.Text) do
    if Present(C, R) then
      C.Text[R] := F(C.Text[R]);
  TablePutColumn(T, C);
end;

procedure TableTextStrip(var T: TTable; const NewName, ColName: string);
begin
  TableTextMap(T, NewName, ColName, @StripText);
end;

procedure TableTextLower(var T: TTable; const NewName, ColName: string);
begin
  TableTextMap(T, NewName, ColName, @PyStrLower);
end;

procedure TableTextUpper(var T: TTable; const NewName, ColName: string);
begin
  TableTextMap(T, NewName, ColName, @UpperText);
end;

procedure TableTextReplace(var T: TTable; const NewName, ColName, OldText,
  NewText: string; Regex: Boolean);
var
  C: TTableColumn;
  R: Integer;
begin
  C := TextColumn(T, NewName, ColName);
  for R := 0 to High(C.Text) do
    { an empty OldText would be found nowhere and everywhere, so it changes
      nothing }
    if Present(C, R) then
      if Regex then
        C.Text[R] := ReSub(OldText, NewText, C.Text[R])
      else if OldText <> '' then
        C.Text[R] := StringReplace(C.Text[R], OldText, NewText,
          [rfReplaceAll]);
  TablePutColumn(T, C);
end;

{ characters, not bytes, as Python counts them }
function CodePointCount(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    { every byte that does not continue a character starts one }
    if (Ord(S[I]) and $C0) <> $80 then
      Inc(Result);
end;

{ a Python slice of characters: negative places count from the end, and the
  ends are moved into the text }
function SliceText(const S: string; Start, Stop: Integer): string;
var
  Count, I, At, First, Last: Integer;
begin
  Count := CodePointCount(S);
  if Start < 0 then
    Start := Start + Count;
  if Start < 0 then
    Start := 0;
  if Stop < 0 then
    Stop := Stop + Count;
  if Stop > Count then
    Stop := Count;
  if Start >= Stop then
    Exit('');
  First := 1;
  Last := Length(S);
  At := -1;
  { walk over the characters to find the bytes at which the slice starts and
    stops }
  for I := 1 to Length(S) do
    if (Ord(S[I]) and $C0) <> $80 then
    begin
      Inc(At);
      if At = Start then
        First := I;
      if At = Stop then
      { the slice ends before the character Stop. If Stop is the length this
        is never reached, and Last stays the last byte }
      begin
        Last := I - 1;
        Break;
      end;
    end;
  Result := Copy(S, First, Last - First + 1);
end;

procedure TableTextSlice(var T: TTable; const NewName, ColName: string;
  Start, Stop: Integer);
var
  C: TTableColumn;
  R: Integer;
begin
  C := TextColumn(T, NewName, ColName);
  for R := 0 to High(C.Text) do
    { missing cells hold an empty text, whose slices are empty }
    C.Text[R] := SliceText(C.Text[R], Start, Stop);
  TablePutColumn(T, C);
end;

{ str.findall(Pattern).str[Index] }
procedure TableTextMatch(var T: TTable; const NewName, ColName,
  Pattern: string; Index: Integer);
var
  C: TTableColumn;
  Found: TStringArray;
  R, K: Integer;
begin
  C := TextColumn(T, NewName, ColName);
  { a cell without a match becomes missing, so the flags are needed now }
  if C.Null = nil then
    SetLength(C.Null, Length(C.Text));
  for R := 0 to High(C.Text) do
  begin
    if C.Null[R] then
      Continue;
    Found := ReFindAll(Pattern, C.Text[R]);
    K := Index;
    { -1 is the last match }
    if K < 0 then
      K := K + Length(Found);
    if (K >= 0) and (K <= High(Found)) then
      C.Text[R] := Found[K]
    else
    begin
      C.Text[R] := '';
      C.Null[R] := True;
    end;
  end;
  { no gap after all }
  if not MaskAny(C.Null) then
    C.Null := nil;
  TablePutColumn(T, C);
end;

{ Numbers for the values of a text column that are present }
procedure PutCounts(var T: TTable; const NewName: string;
  const Source: TTableColumn; const Counts: TTableIntData);
var
  Work: TTable;
  R: Integer;
begin
  { a table of its own, since the missing cells may turn the column into float
    }
  Work := TableCreate;
  TableAddIntColumn(Work, NewName, Counts);
  for R := 0 to High(Counts) do
    if not Present(Source, R) then
      TableSetMissing(Work, R, NewName);
  TablePutColumn(T, Work.Columns[0]);
end;

procedure TableTextCount(var T: TTable; const NewName, ColName,
  Pattern: string);
var
  C: TTableColumn;
  Counts: TTableIntData = nil;
  R: Integer;
begin
  C := TextColumn(T, NewName, ColName);
  SetLength(Counts, Length(C.Text));
  for R := 0 to High(C.Text) do
    if Present(C, R) then
      { matches that do not overlap, whatever groups the pattern has }
      Counts[R] := Length(ReFindAllGroups(Pattern, C.Text[R]));
  PutCounts(T, NewName, C, Counts);
end;

procedure TableTextLength(var T: TTable; const NewName, ColName: string);
var
  C: TTableColumn;
  Counts: TTableIntData = nil;
  R: Integer;
begin
  C := TextColumn(T, NewName, ColName);
  SetLength(Counts, Length(C.Text));
  for R := 0 to High(C.Text) do
    Counts[R] := CodePointCount(C.Text[R]);
  PutCounts(T, NewName, C, Counts);
end;

{ plain text, no pattern; missing cells give False }
function TableTextStartsWith(const T: TTable; const ColName,
  Part: string): TTableMask;
var
  C: TTableColumn;
  R: Integer;
begin
  C := TextColumn(T, '', ColName);
  Result := nil;
  SetLength(Result, Length(C.Text));
  for R := 0 to High(C.Text) do
    Result[R] := Present(C, R) and
      (Copy(C.Text[R], 1, Length(Part)) = Part);
end;

function TableTextEndsWith(const T: TTable; const ColName,
  Part: string): TTableMask;
var
  C: TTableColumn;
  R: Integer;
begin
  C := TextColumn(T, '', ColName);
  Result := nil;
  SetLength(Result, Length(C.Text));
  for R := 0 to High(C.Text) do
    Result[R] := Present(C, R) and (Length(C.Text[R]) >= Length(Part)) and
      (Copy(C.Text[R], Length(C.Text[R]) - Length(Part) + 1,
      Length(Part)) = Part);
end;

{ anywhere in S, like re.search }
function Matches(const Pattern, S: string): Boolean;
var
  M: TReMatch;
begin
  M := ReSearch(Pattern, S);
  Result := M <> nil;
  M.Free;
end;

function TableTextContains(const T: TTable; const ColName, Part: string;
  Regex: Boolean): TTableMask;
var
  C: TTableColumn;
  R: Integer;
begin
  C := TextColumn(T, '', ColName);
  Result := nil;
  SetLength(Result, Length(C.Text));
  for R := 0 to High(C.Text) do
    if Present(C, R) then
      if Regex then
        Result[R] := Matches(Part, C.Text[R])
      else
        { Pos does not find an empty text, which every string contains }
        Result[R] := (Part = '') or (Pos(Part, C.Text[R]) > 0);
end;

function TableColumnsMatching(const T: TTable;
  const Pattern: string): TTableStringData;
var
  Names: TTableStringData;
  I: Integer;
begin
  Names := TableColumnNames(T);
  Result := nil;
  for I := 0 to High(Names) do
    if Matches(Pattern, Names[I]) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Names[I];
    end;
end;

{ ---- Dates ---- }

{ Text in the given format to microseconds; False when it does not fit }
function TryFormat(const S, Format: string; out Micros: Int64): Boolean;
var
  D: TDateTimeRec;
begin
  { without a format the ISO form is meant }
  if Format = '' then
    Exit(TableTryParseDate(S, Micros));
  Micros := cTableMissing;
  { the parser reports a mismatch by an exception }
  try
    D := DateTimeParse(S, Format);
  except
    on EDateTimeError do
      Exit(False);
  end;
  { the columns have no time zone, and dropping it would change the moment }
  if D.HasTz then
    raise ETableError.Create('dates with a time zone are not supported');
  Micros := TableDateMicros(D.Date.Year, D.Date.Month, D.Date.Day) +
    TimeToMicroseconds(D.Time);
  Result := True;
end;

procedure TableToDates(var T: TTable; const ColName, Format: string;
  Coerce: Boolean);  { entry point }
var
  C: TTableColumn;
  Micros: TTableIntData = nil;
  R: Integer;
begin
  { converted already }
  if TableColumnKindOf(T, ColName) = tckDate then
    Exit;
  C := TextColumn(T, ColName, ColName);
  SetLength(Micros, Length(C.Text));
  for R := 0 to High(C.Text) do
  begin
    Micros[R] := cTableMissing;
    { words such as NaN are missing, not wrong }
    if (not Present(C, R)) or IsMissingWord(C.Text[R], nil) then
      Continue;
    { with Coerce a text that does not fit stays missing }
    if not TryFormat(C.Text[R], Format, Micros[R]) and not Coerce then
      raise ETableError.CreateFmt(
        'time data "%s" at position %d doesn''t match format "%s"',
        [C.Text[R], R, Format]);
  end;
  { the same record becomes the date column }
  C.Kind := tckDate;
  C.Ints := Micros;
  C.Text := nil;
  C.Null := nil;
  TablePutColumn(T, C);
end;

procedure TableFormatDates(var T: TTable; const NewName, ColName,
  Format: string);  { entry point }
var
  C, N: TTableColumn;
  D: TDateTimeRec;
  R: Integer;
begin
  C := TableColumnOf(T, ColName);
  if C.Kind <> tckDate then
    raise ETableError.CreateFmt('column ''%s'' is of kind %s, not date',
      [ColName, TableKindName(C.Kind)]);
  N := C;
  { every field that is not set anew comes from the date column }
  N.Name := NewName;
  N.Kind := tckString;
  N.Ints := nil;
  SetLength(N.Text, Length(C.Ints));
  SetLength(N.Null, Length(C.Ints));
  for R := 0 to High(C.Ints) do
  begin
    N.Null[R] := C.Ints[R] = cTableMissing;
    if N.Null[R] then
      Continue;
    { through the ISO text into the record that DateTimeFormat takes }
    D := DateTimeFromIsoFormat(TableDateToText(C.Ints[R]));
    N.Text[R] := DateTimeFormat(D, Format);
  end;
  if not MaskAny(N.Null) then
    N.Null := nil;
  TablePutColumn(T, N);
end;

{ ---- Printing ---- }

function TableInfo(const T: TTable): TTable;
var
  Names: TTableStringData;
  Kinds: TTableStringData = nil;
  Counts: TTableIntData = nil;
  I: Integer;
begin
  Names := TableColumnNames(T);
  SetLength(Kinds, Length(Names));
  SetLength(Counts, Length(Names));
  for I := 0 to High(Names) do
  begin
    Kinds[I] := TableKindName(T.Columns[I].Kind);
    Counts[I] := TableColumnCountPresent(T, Names[I]);
  end;
  Result := TableCreate;
  TableAddStringColumn(Result, 'column', Names);
  TableAddStringColumn(Result, 'kind', Kinds);
  TableAddIntColumn(Result, 'present', Counts);
end;

{ Rows of a float column with as many decimals as they need, 1 to 6 }
procedure FloatTexts(const C: TTableColumn; var Texts: TTableStringData);
var
  Settings: TFormatSettings;
  R, K, Decimals: Integer;
  Plain: Boolean;
  Whole: TTableStringData;
begin
  Settings := DefaultFormatSettings;
  Settings.DecimalSeparator := '.';
  Plain := True;
  { the text of an infinity stays as it is }
  for R := 0 to High(Texts) do
    if (Texts[R] <> '') and not (Pos('inf', Texts[R]) > 0) then
      { from 1e15 on six decimals would show digits that a Double does not
        have }
      Plain := Plain and (Abs(C.Data[R]) < 1.0e15);
  if not Plain then
    Exit;                          { the shortest exact form }
  Whole := Copy(Texts, 0, Length(Texts));
  Decimals := 1;
  for R := 0 to High(Texts) do
  begin
    if (Texts[R] = '') or (Pos('inf', Texts[R]) > 0) then
      Continue;
    Whole[R] := FloatToStrF(C.Data[R], ffFixed, 18, 6, Settings);
    K := 6;
    { take away zeros at the end, but not below what an earlier row needs. The
      first decimal stays }
    while (K > Decimals) and
      (Whole[R][Length(Whole[R]) - 6 + K] = '0') do
      Dec(K);
    Decimals := K;
  end;
  for R := 0 to High(Texts) do
    { untouched texts are missing cells and infinities; the others are cut to
      the common number of decimals }
    if Texts[R] <> Whole[R] then
      Texts[R] := Copy(Whole[R], 1, Length(Whole[R]) - 6 + Decimals);
end;

{ by characters; wide letters are not taken into account }
function Pad(const S: string; Width: Integer; Right: Boolean): string;
var
  Fill: string;
begin
  Fill := StringOfChar(' ', Width - CodePointCount(S));
  if Right then
    Result := Fill + S
  else
    Result := S + Fill;
end;

function TableToText(const T: TTable; MaxRows: Integer): string;
var
  Shown: TTable;
  Rows: TTableRowIndex = nil;
  Lines, Texts: TTableStringData;
  Cut, Width, R, C: Integer;
  Numeric: Boolean;
  Name, S: string;
begin
  { room for one row above and one below the gap }
  if MaxRows < 2 then
    MaxRows := 2;
  Shown := T;
  Cut := -1;
  { like pandas: the first and the last rows, with dots between them }
  if TableRowCount(T) > MaxRows then
  begin
    SetLength(Rows, MaxRows);
    { the upper half gets the odd row }
    Cut := (MaxRows + 1) div 2;
    for R := 0 to MaxRows - 1 do
      if R < Cut then
        Rows[R] := R
      else
        Rows[R] := T.RowCount - MaxRows + R;
    Shown := TableTakeRows(T, Rows);
  end;
  Lines := nil;
  SetLength(Lines, Shown.RowCount + 1);
  for C := 0 to High(Shown.Columns) do
  begin
    Name := Shown.Columns[C].Name;
    Texts := ColumnTexts(Shown, Shown.Columns[C]);
    Numeric := Shown.Columns[C].Kind in [tckFloat, tckInt];
    if Shown.Columns[C].Kind = tckFloat then
      FloatTexts(Shown.Columns[C], Texts);
    { the column is as wide as its name or its longest cell }
    Width := CodePointCount(Name);
    for R := 0 to High(Texts) do
    begin
      if TableIsMissing(Shown, R, Name) then
        Texts[R] := '-';
      if CodePointCount(Texts[R]) > Width then
        Width := CodePointCount(Texts[R]);
    end;
    { line 0 is the header }
    for R := 0 to High(Lines) do
    begin
      S := Name;
      if R > 0 then
        S := Texts[R - 1];
      if C > 0 then
        Lines[R] := Lines[R] + '  ';
      { numbers to the right, everything else to the left }
      Lines[R] := Lines[R] + Pad(S, Width, Numeric);
    end;
  end;
  Result := '';
  for R := 0 to High(Lines) do
  begin
    Result := Result + TrimRight(Lines[R]) + #10;
    { line R holds row R - 1, so the dots come behind the last row of the
      upper half. Without a gap Cut is -1 }
    if R = Cut then
      Result := Result + '...' + #10;
  end;
  if Cut >= 0 then
    Result := Result + SysUtils.Format('(%d rows)', [T.RowCount]) + #10;
end;

end.
