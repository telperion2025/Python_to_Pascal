unit ExcelX;

{ ExcelX - reads and writes Excel workbooks (.xlsx), and brings tables of
  the unit Tables in and out: pandas.read_excel and DataFrame.to_excel.
  Own code after the file format (ECMA-376); what is read follows
  openpyxl 3.1 and pandas 2.2.

    Options := ExcelX.ExcelOptions;
    Options.SkipRows := 4;
    Options.SkipFooter := 1;
    Options.UseColumns := 'A,C:W';
    Gdp := ExcelX.ReadExcel('GDPpercapita22b.xlsx', Options);
    ExcelX.WriteExcel(Gdp, 'clean.xlsx');

  TExcelBook gives access to every cell, and builds workbooks with several
  sheets, formulas, number formats, bold cells, column widths and a frozen
  header. Rows and columns count from 1, as in Excel and openpyxl.

  A cell holds what a formula gave when the file was saved; a formula that
  this unit writes has no value until Excel opens the file. Whether a
  number is a date says its number format.

  Tables are read as pandas does it: the first row that is not skipped has
  the names, an empty one is called "Unnamed: 1" and a repeated one gets
  .1; the words that mean "missing" are those of read_csv; text that is a
  number in the whole column becomes one, unless the column is in AsText.

  Differences from pandas:
    - A column with values of several kinds is text; pandas keeps the
      objects. An error such as #N/A is missing.
    - A truth column with missing cells stays tckBool (pandas: float).
    - A time without a date is a duration since midnight.
    - Names of columns are text, also when they are numbers in the file.
    - No column for row labels when writing (index=False).

  Not here: the old .xls format, encrypted files, charts, pictures, other
  colours and borders; they are lost when a workbook is read and saved.

  Goldens: src/excelx_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Tables;

type
  EExcelError = class(Exception);

  { ekDuration: a time of the day, or [h]:mm:ss }
  TExcelCellKind = (ekEmpty, ekNumber, ekText, ekBool, ekDate, ekDuration,
    ekError);

  TExcelCell = record
    Kind: TExcelCellKind;
    { ekNumber; 0 or 1 for ekBool }
    Number: Double;
    { ekText, ekError }
    Text: string;
    { ekDate as in the unit Tables, ekDuration: microseconds }
    Micros: Int64;
    { without the = ; '' for none }
    Formula: string;
    { '' for General }
    Format: string;
    Bold: Boolean;
  end;

  TExcelSheet = class
  private
    FName: string;
    FHidden: Boolean;
    FRows: array of array of TExcelCell;
    FMerged: TStringArray;
    FWidths: array of Double;
    FFrozenRows, FFrozenColumns: Integer;
    function GetCell(Row, Column: Integer): TExcelCell;
    procedure SetCell(Row, Column: Integer; const Cell: TExcelCell);
    function GetWidth(Column: Integer): Double;
    procedure SetWidth(Column: Integer; Value: Double);
    procedure Reach(Row, Column: Integer);
  public
    { up to the last row and column that hold something }
    function RowCount: Integer;
    function ColumnCount: Integer;
    { empty outside of what the sheet holds }
    property Cells[Row, Column: Integer]: TExcelCell read GetCell
      write SetCell; default;
    { by its address, as 'B7' }
    function At(const Address: string): TExcelCell;
    { what the cell shows, as Python's str() }
    function CellText(Row, Column: Integer): string;
    procedure SetText(Row, Column: Integer; const Value: string);
    procedure SetNumber(Row, Column: Integer; Value: Double;
      const Format: string = '');
    procedure SetBool(Row, Column: Integer; Value: Boolean);
    { ISO text, as in Tables }
    procedure SetDate(Row, Column: Integer; const Value: string;
      const Format: string = '');
    { with or without = }
    procedure SetFormula(Row, Column: Integer; const Formula: string;
      const Format: string = '');
    procedure SetFormat(Row, Column: Integer; const Format: string);
    procedure SetBold(Row, Column: Integer; Bold: Boolean = True);
    { 'A1:C1'; the cells stay as they are }
    procedure Merge(const Range: string);
    procedure Freeze(Rows, Columns: Integer);
    { the table with its names, the names in bold, from this cell on }
    procedure PutTable(const T: TTable; Row: Integer = 1;
      Column: Integer = 1);
    property Name: string read FName write FName;
    property Hidden: Boolean read FHidden write FHidden;
    property Merged: TStringArray read FMerged;
    { in characters; 0 for the usual one }
    property Widths[Column: Integer]: Double read GetWidth write SetWidth;
  end;

  TExcelBook = class
  private
    FSheets: array of TExcelSheet;
    function GetSheet(Index: Integer): TExcelSheet;
    procedure Load(const Data: TByteArray);
  public
    { an empty workbook }
    constructor Create;
    constructor CreateFile(const FileName: string);
    constructor CreateBytes(const Data: TByteArray);
    destructor Destroy; override;
    { the workbook owns its sheets }
    function AddSheet(const AName: string): TExcelSheet;
    function Count: Integer;
    { from 0 }
    property Sheets[Index: Integer]: TExcelSheet read GetSheet; default;
    { EExcelError without it }
    function SheetNamed(const AName: string): TExcelSheet;
    function SheetNames: TStringArray;
    function SaveBytes: TByteArray;
    procedure Save(const FileName: string);
  end;

  { the arguments of read_excel }
  TExcelOptions = record
    { '' for the sheet with the number SheetIndex }
    Sheet: string;
    SheetIndex: Integer;
    HasHeader: Boolean;              { False: names from Names, or 0, 1 .. }
    Names: TStringArray;             { replaces the names in the file }
    SkipRows: Integer;
    SkipFooter: Integer;
    UseColumns: string;              { 'A,C:W'; '' for all }
    AsText: TStringArray;            { columns that are not converted }
    ParseDates: TStringArray;        { text columns with ISO dates }
    MissingWords: TStringArray;      { besides the pandas defaults }
    MaxRows: Integer;                { nrows; -1 for all }
  end;

function ExcelOptions: TExcelOptions;
function ReadExcel(const FileName: string): TTable; overload;
function ReadExcel(const FileName: string; const Options: TExcelOptions):
  TTable; overload;
function ReadExcelSheet(Sheet: TExcelSheet; const Options: TExcelOptions):
  TTable;
procedure WriteExcel(const T: TTable; const FileName: string;
  const SheetName: string = 'Sheet1');

{ 'C' for 3, 'AA' for 27 }
function ColumnLetters(Column: Integer): string;
function ColumnNumber(const Letters: string): Integer;
{ whether numbers in this format are dates or times }
function IsDateFormat(const Format: string): Boolean;
{ the date that a number stands for, in microseconds as in Tables }
function ExcelToMicros(Value: Double; Date1904: Boolean = False): Int64;
function MicrosToExcel(Micros: Int64): Double;

implementation

uses
  Classes, Math, Json, TablesText, ZipFileX;

{ a day in microseconds, which is how all times are kept here }
const
  DAY = Int64(86400000000);
  { day 0 of the two ways to count, in days from 1970-01-01 }
  { 1899-12-30 and 1904-01-01 }
  EPOCH_1900 = -25569;
  EPOCH_1904 = -24107;

  DATE_FORMAT = 'yyyy-mm-dd';
  TIME_FORMAT = 'yyyy-mm-dd hh:mm:ss';
  DURATION_FORMAT = '[h]:mm:ss';

  { the formats that a file names by number alone }
  BUILTIN: array[0..49] of string = ('', '0', '0.00', '#,##0', '#,##0.00',
    '"$"#,##0_);("$"#,##0)', '"$"#,##0_);[Red]("$"#,##0)',
    '"$"#,##0.00_);("$"#,##0.00)', '"$"#,##0.00_);[Red]("$"#,##0.00)',
    '0%', '0.00%', '0.00E+00', '# ?/?', '# ??/??', 'mm-dd-yy', 'd-mmm-yy',
    'd-mmm', 'mmm-yy', 'h:mm AM/PM', 'h:mm:ss AM/PM', 'h:mm', 'h:mm:ss',
    'm/d/yy h:mm', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
    '#,##0_);(#,##0)', '#,##0_);[Red](#,##0)', '#,##0.00_);(#,##0.00)',
    '#,##0.00_);[Red](#,##0.00)', '', '', '', '', 'mm:ss', '[h]:mm:ss',
    'mmss.0', '##0.0E+0', '@');

  MAIN_NS = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  REL_NS =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  PACKAGE_NS = 'http://schemas.openxmlformats.org/package/2006/';
  XML_HEAD = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'#10;

type
  TXmlEvent = (xeEnd, xeOpen, xeClose, xeText);

  { goes through the XML of one part of the file; names lose their prefix }
  TXmlScan = class
  { the part of the file, the place in it, and the attributes of the element
    that was opened last }
  private
    FText: string;
    FPos: Integer;
    { an element such as <c/> gives an opening and then a closing event }
    FPendingClose: Boolean;
    FNames, FValues: TStringArray;
    procedure Fail(const What: string);
  public
    Event: TXmlEvent;
    Name: string;
    Text: string;
    constructor Create(const AText: string);
    function Next: TXmlEvent;
    function Attr(const AName: string; const Default: string = ''): string;
    { the text up to the end of the element that was opened last }
    function InnerText: string;
  end;

{ ---- XML ---- }

{ a mark for UTF-8 at the start is passed over; UTF-16 has another }
constructor TXmlScan.Create(const AText: string);
begin
  inherited Create;
  FText := AText;
  FPos := 1;
  if System.Copy(FText, 1, 3) = #$EF#$BB#$BF then
    FPos := 4
  else if (System.Copy(FText, 1, 2) = #$FF#$FE) or
    (System.Copy(FText, 1, 2) = #$FE#$FF) then
    raise EExcelError.Create('XML in UTF-16 is not supported');
end;

procedure TXmlScan.Fail(const What: string);
begin
  raise EExcelError.CreateFmt('damaged XML at %d: %s', [FPos, What]);
end;

{ adds a character in UTF-8 }
procedure AddUtf8(var S: string; Code: Cardinal);
begin
  if Code < $80 then
    S := S + Chr(Code)
  else if Code < $800 then
    S := S + Chr($C0 or (Code shr 6)) + Chr($80 or (Code and $3F))
  else if Code < $10000 then
    S := S + Chr($E0 or (Code shr 12)) +
      Chr($80 or ((Code shr 6) and $3F)) + Chr($80 or (Code and $3F))
  else
    S := S + Chr($F0 or ((Code shr 18) and 7)) +
      Chr($80 or ((Code shr 12) and $3F)) +
      Chr($80 or ((Code shr 6) and $3F)) + Chr($80 or (Code and $3F));
end;

{ the characters behind &lt; and the like; line ends become #10 }
function Unescape(const S: string): string;
var
  I, J, Code: Integer;
  Word: string;
begin
  { most texts have neither, and need no copy }
  if (Pos('&', S) = 0) and (Pos(#13, S) = 0) then
    Exit(S);
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if S[I] = '&' then
    begin
      { the name between & and ; }
      J := Pos(';', S, I);
      if J = 0 then
        raise EExcelError.Create('damaged XML: & without ;');
      Word := System.Copy(S, I + 1, J - I - 1);
      I := J;
      case Word of
        'lt': Result := Result + '<';
        'gt': Result := Result + '>';
        'amp': Result := Result + '&';
        'quot': Result := Result + '"';
        'apos': Result := Result + '''';
      { by number, hexadecimal with an x }
      else
        if System.Copy(Word, 1, 2) = '#x' then
          Word := '$' + System.Copy(Word, 3, MaxInt)
        else if System.Copy(Word, 1, 1) = '#' then
          Delete(Word, 1, 1)
        else
          Word := '';
        if not TryStrToInt(Word, Code) or (Code < 0) or
          (Code > $10FFFF) then
          raise EExcelError.Create('damaged XML: unknown entity');
        AddUtf8(Result, Code);
      end;
    end
    else if S[I] = #13 then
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

{ the name without the prefix that programs choose freely }
function LocalName(const S: string): string;
begin
  Result := System.Copy(S, Pos(':', S) + 1, MaxInt);
end;

{ goes to the next event; comments and processing instructions give none }
function TXmlScan.Next: TXmlEvent;
var
  Start, N: Integer;
  Quote: Char;

  { to behind the Mark; the error names the place where the search began }
  procedure SkipTo(const Mark: string);
  begin
    FPos := Pos(Mark, FText, FPos);
    if FPos = 0 then
    begin
      FPos := Start;
      Fail(Mark + ' is missing');
    end;
    Inc(FPos, Length(Mark));
  end;

  procedure SkipSpace;
  begin
    while (FPos <= Length(FText)) and (FText[FPos] <= ' ') do
      Inc(FPos);
  end;

  { a name: up to a blank or a character with a meaning }
  function Token: string;
  var
    First: Integer;
  begin
    First := FPos;
    while (FPos <= Length(FText)) and
      not (FText[FPos] in [#0..' ', '=', '/', '>', '<']) do
      Inc(FPos);
    Result := System.Copy(FText, First, FPos - First);
    if Result = '' then
      Fail('a name is missing');
  end;

begin
  { the second half of an element without content }
  if FPendingClose then
  begin
    FPendingClose := False;
    Event := xeClose;
    Exit(Event);
  end;
  repeat
    Start := FPos;
    if FPos > Length(FText) then
    begin
      Event := xeEnd;
      Exit(Event);
    end;
    { text up to the next tag }
    if FText[FPos] <> '<' then
    begin
      FPos := Pos('<', FText, FPos);
      { text at the very end, which is only blanks in a good file }
      if FPos = 0 then
        FPos := Length(FText) + 1;
      Text := Unescape(System.Copy(FText, Start, FPos - Start));
      Event := xeText;
      Exit(Event);
    end;
    if FPos = Length(FText) then
      Fail('it ends in a tag');
    case FText[FPos + 1] of
      '?': SkipTo('?>');
      '!':
        if System.Copy(FText, FPos, 4) = '<!--' then
          SkipTo('-->')
        else if System.Copy(FText, FPos, 9) = '<![CDATA[' then
        begin
          SkipTo(']]>');
          { 9 characters of the start and 3 of the end are not part of it }
          Text := System.Copy(FText, Start + 9, FPos - Start - 12);
          Event := xeText;
          Exit(Event);
        end
        else
          { no entities of its own, as in openpyxl }
          Fail('a document type is not allowed');
      { a closing tag; its name is not compared with the opening one }
      '/':
        begin
          Inc(FPos, 2);
          Name := LocalName(Token);
          SkipTo('>');
          Event := xeClose;
          Exit(Event);
        end;
    else
      Inc(FPos);
      Name := LocalName(Token);
      { the attributes, one after the other, until the tag ends }
      N := 0;
      repeat
        SkipSpace;
        if FPos > Length(FText) then
          Fail('it ends in a tag');
        if FText[FPos] = '>' then
        begin
          Inc(FPos);
          Break;
        end;
        if FText[FPos] = '/' then
        begin
          Inc(FPos);
          { only remembered here; the bracket behind it ends the loop }
          FPendingClose := True;
          Continue;
        end;
        { the lists grow in steps and are cut to size at the end }
        if N = Length(FNames) then
        begin
          SetLength(FNames, N + 8);
          SetLength(FValues, N + 8);
        end;
        FNames[N] := LocalName(Token);
        SkipSpace;
        if (FPos >= Length(FText)) or (FText[FPos] <> '=') then
          Fail('= is missing');
        Inc(FPos);
        SkipSpace;
        Quote := FText[FPos];
        if not (Quote in ['"', '''']) then
          Fail('a value without quotes');
        Start := FPos + 1;
        FPos := Pos(Quote, FText, Start);
        if FPos = 0 then
          Fail('it ends in a value');
        FValues[N] := Unescape(System.Copy(FText, Start, FPos - Start));
        Inc(FPos);
        Inc(N);
      until False;
      SetLength(FNames, N);
      SetLength(FValues, N);
      Event := xeOpen;
      Exit(Event);
    end;
  until False;
end;

{ an attribute of the element that was opened last }
function TXmlScan.Attr(const AName: string; const Default: string): string;
var
  I: Integer;
begin
  for I := 0 to High(FNames) do
    if FNames[I] = AName then
      Exit(FValues[I]);
  Result := Default;
end;

{ text of the element and of all inside of it }
function TXmlScan.InnerText: string;
var
  Depth: Integer;
begin
  Result := '';
  Depth := 1;
  while Depth > 0 do
    case Next of
      xeOpen: Inc(Depth);
      xeClose: Dec(Depth);
      xeText: Result := Result + Text;
      xeEnd: Fail('it ends in an element');
    end;
end;

{ the characters that XML gives a meaning }
{ for text and for values in " }
function Escape(const S: string): string;
var
  I: Integer;
begin
  { XML cannot hold these control characters at all, not even by number }
  for I := 1 to Length(S) do
    if S[I] in [#0..#8, #11, #12, #14..#31] then
      raise EExcelError.Create('a character that a workbook cannot hold: ' +
        Json.JsonDump(Json.JsonString(S)));
  Result := StringReplace(S, '&', '&amp;', [rfReplaceAll]);
  Result := StringReplace(Result, '<', '&lt;', [rfReplaceAll]);
  Result := StringReplace(Result, '>', '&gt;', [rfReplaceAll]);
  Result := StringReplace(Result, '"', '&quot;', [rfReplaceAll]);
  { written as it is, a reader would turn it into a line feed }
  Result := StringReplace(Result, #13, '&#13;', [rfReplaceAll]);
end;

{ ---- numbers, dates and addresses ---- }

{ the shortest text that gives the same number back, without .0 for whole ones
  }
function FloatText(D: Double): string;
begin
  if (Abs(D) < 1e15) and (Frac(D) = 0) then
    Result := IntToStr(Trunc(D))
  else
    Result := Json.PythonFloatRepr(D);
end;

{ numbers in the file have a point in every country }
function ParseFloat(const S: string): Double;
var
  Format: TFormatSettings;
begin
  Format := DefaultFormatSettings;
  Format.DecimalSeparator := '.';
  if not TryStrToFloat(Trim(S), Result, Format) then
    raise EExcelError.Create('damaged workbook: not a number: ' + S);
end;

function ParseInt(const S: string): Integer;
begin
  if not TryStrToInt(Trim(S), Result) then
    raise EExcelError.Create('damaged workbook: not a whole number: ' + S);
end;

{ A to Z, then AA: a number to the base 26 without a zero, hence the step down
  by one }
function ColumnLetters(Column: Integer): string;
begin
  if Column < 1 then
    raise EExcelError.Create('columns count from 1');
  Result := '';
  while Column > 0 do
  begin
    Dec(Column);
    Result := Chr(Ord('A') + Column mod 26) + Result;
    Column := Column div 26;
  end;
end;

{ the other way round; at most three letters }
function ColumnNumber(const Letters: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(Letters) do
  begin
    if not (UpCase(Letters[I]) in ['A'..'Z']) or (I > 3) then
      raise EExcelError.Create('not a column: ' + Letters);
    Result := Result * 26 + Ord(UpCase(Letters[I])) - Ord('A') + 1;
  end;
  if Result = 0 then
    raise EExcelError.Create('a column without letters');
end;

{ 'B7'; the row or the column can be 0 when it is missing }
procedure ParseAddress(const S: string; out Row, Column: Integer);
var
  I: Integer;
  T: string;
begin
  { $ only matters when a formula is copied }
  T := StringReplace(S, '$', '', [rfReplaceAll]);
  I := 1;
  while (I <= Length(T)) and (UpCase(T[I]) in ['A'..'Z']) do
    Inc(I);
  Column := ColumnNumber(System.Copy(T, 1, I - 1));
  Row := 0;
  { 1048576 is the last row of a sheet }
  if (I <= Length(T)) and (not TryStrToInt(System.Copy(T, I, MaxInt), Row) or
    (Row < 1) or (Row > 1048576)) then
    raise EExcelError.Create('not the address of a cell: ' + S);
end;

{ is_date_format of openpyxl: d, m, h, y or s outside of quotes and
  brackets, in the part for positive numbers }
{ the kind of a cell is only "number"; whether it is a date shows in its
  format }
function IsDateFormat(const Format: string): Boolean;
var
  I, J: Integer;
  Inside: string;
begin
  Result := False;
  I := 1;
  { behind the semicolon is the format for negative numbers }
  while (I <= Length(Format)) and (Format[I] <> ';') do
  begin
    case Format[I] of
      { text in quotes is shown as it is }
      '"':
        begin
          J := Pos('"', Format, I + 1);
          if J > 0 then
            I := J;
        end;
      '[':
        begin
          J := Pos(']', Format, I + 1);
          if J > 0 then
          begin
            { elapsed hours, minutes or seconds }
            Inside := LowerCase(System.Copy(Format, I + 1, J - I - 1));
            if (Inside = 'h') or (Inside = 'hh') or (Inside = 'm') or
              (Inside = 'mm') or (Inside = 's') or (Inside = 'ss') then
              Exit(True);
            I := J;
          end;
        end;
      { the character behind these two is shown or only leaves a gap }
      '\', '_': Inc(I);
      'd', 'm', 'h', 'y', 's', 'D', 'M', 'H', 'Y', 'S': Exit(True);
    end;
    Inc(I);
  end;
end;

{ [h]:mm:ss and the like }
function IsDurationFormat(const Format: string): Boolean;
var
  S: string;
begin
  S := LowerCase(Format);
  if Pos(';', S) > 0 then
    S := System.Copy(S, 1, Pos(';', S) - 1);
  Result := (Pos('[h]', S) > 0) or (Pos('[hh]', S) > 0) or
    (Pos('[m]', S) > 0) or (Pos('[mm]', S) > 0) or
    (Pos('[s]', S) > 0) or (Pos('[ss]', S) > 0);
end;

{ to the millisecond, as Excel counts }
{ the part of the day is rounded to a millisecond, as the values in the file
  come from Double }
function DaysToMicros(Value: Double): Int64;
begin
  Result := Floor64(Value) * DAY +
    Round((Value - Floor64(Value)) * 86400000) * 1000;
end;

{ a date in days, as Excel has it, in microseconds from 1970 }
function ExcelToMicros(Value: Double; Date1904: Boolean): Int64;
begin
  { no later than the end of the year 9999, which is where Excel stops, too }
  if (Value < -700000) or (Value > 2958466) then
    raise EExcelError.Create('not a date: ' + FloatText(Value));
  Result := DaysToMicros(Value);
  if Date1904 then
    Exit(Result + EPOCH_1904 * DAY);
  { Excel has a 29 February 1900 }
  { before the day that never was, the numbers are one too small }
  if (Result >= DAY) and (Value < 60) then
    Inc(Result, DAY);
  Inc(Result, EPOCH_1900 * DAY);
end;

function MicrosToExcel(Micros: Int64): Double;
begin
  Result := (Micros - EPOCH_1900 * DAY) / DAY;
  { the same step on the way back }
  if (Result > 0) and (Result < 61) then
    Result := Result - 1;
end;

{ ---- TExcelSheet ---- }

{ makes the arrays large enough for a cell; each row is only as long as it
  needs to be }
procedure TExcelSheet.Reach(Row, Column: Integer);
begin
  if (Row < 1) or (Column < 1) or (Row > 1048576) or (Column > 16384) then
    raise EExcelError.CreateFmt('no cell in row %d and column %d', [Row,
      Column]);
  if Row > Length(FRows) then
    { half as much again, so that adding row by row stays fast }
    SetLength(FRows, Max(Row, Length(FRows) + Length(FRows) div 2));
  if Column > Length(FRows[Row - 1]) then
    SetLength(FRows[Row - 1], Column);
end;

{ a cell that was never set is empty, not an error }
function TExcelSheet.GetCell(Row, Column: Integer): TExcelCell;
begin
  if (Row < 1) or (Column < 1) or (Row > Length(FRows)) or
    (Column > Length(FRows[Row - 1])) then
    Result := Default(TExcelCell)
  else
    Result := FRows[Row - 1][Column - 1];
end;

procedure TExcelSheet.SetCell(Row, Column: Integer; const Cell: TExcelCell);
begin
  Reach(Row, Column);
  FRows[Row - 1][Column - 1] := Cell;
end;

{ a format alone is no value }
function HoldsValue(const Cell: TExcelCell): Boolean;
begin
  Result := (Cell.Kind <> ekEmpty) or (Cell.Formula <> '');
end;

{ the last row with a value; rows below may only have formats }
function TExcelSheet.RowCount: Integer;
var
  C: Integer;
begin
  Result := Length(FRows);
  while Result > 0 do
  begin
    for C := 0 to High(FRows[Result - 1]) do
      if HoldsValue(FRows[Result - 1][C]) then
        Exit;
    Dec(Result);
  end;
end;

{ the widest row; those that cannot be wider are not looked at }
function TExcelSheet.ColumnCount: Integer;
var
  R, C: Integer;
begin
  Result := 0;
  for R := 0 to High(FRows) do
    for C := High(FRows[R]) downto Result do
      if HoldsValue(FRows[R][C]) then
      begin
        Result := C + 1;
        Break;
      end;
end;

function TExcelSheet.At(const Address: string): TExcelCell;
var
  Row, Column: Integer;
begin
  ParseAddress(Address, Row, Column);
  Result := GetCell(Row, Column);
end;

{ the value as pandas would write it in a CSV file }
function TextOfCell(const Cell: TExcelCell): string;
begin
  Result := '';
  case Cell.Kind of
    ekNumber: Result := FloatText(Cell.Number);
    ekText, ekError: Result := Cell.Text;
    ekBool: Result := BoolToStr(Cell.Number <> 0, 'True', 'False');
    ekDate: Result := Tables.TableDateToText(Cell.Micros);
    ekDuration: Result := Tables.TableDurationToText(Cell.Micros);
  end;
end;

function TExcelSheet.CellText(Row, Column: Integer): string;
begin
  Result := TextOfCell(GetCell(Row, Column));
end;

{ format and bold of the cell stay when it gets a new value }
procedure TExcelSheet.SetText(Row, Column: Integer; const Value: string);
var
  Cell: TExcelCell;
begin
  Cell := GetCell(Row, Column);
  Cell.Kind := ekText;
  Cell.Text := Value;
  Cell.Formula := '';
  SetCell(Row, Column, Cell);
end;

procedure TExcelSheet.SetNumber(Row, Column: Integer; Value: Double;
  const Format: string);
var
  Cell: TExcelCell;
begin
  if IsNan(Value) or IsInfinite(Value) then
    raise EExcelError.Create('a cell cannot hold ' + FloatText(Value));
  Cell := GetCell(Row, Column);
  Cell.Kind := ekNumber;
  Cell.Number := Value;
  Cell.Formula := '';
  if Format <> '' then
    Cell.Format := Format;
  SetCell(Row, Column, Cell);
end;

procedure TExcelSheet.SetBool(Row, Column: Integer; Value: Boolean);
var
  Cell: TExcelCell;
begin
  Cell := GetCell(Row, Column);
  Cell.Kind := ekBool;
  Cell.Number := Ord(Value);
  Cell.Formula := '';
  SetCell(Row, Column, Cell);
end;

procedure TExcelSheet.SetDate(Row, Column: Integer; const Value: string;
  const Format: string);
var
  Cell: TExcelCell;
begin
  Cell := GetCell(Row, Column);
  Cell.Kind := ekDate;
  Cell.Formula := '';
  if not Tables.TableTryParseDate(Value, Cell.Micros) then
    raise EExcelError.Create('not a date: ' + Value);
  { without a format given, the time is only shown if there is one }
  if Format <> '' then
    Cell.Format := Format
  else if Cell.Micros mod DAY = 0 then
    Cell.Format := DATE_FORMAT
  else
    Cell.Format := TIME_FORMAT;
  SetCell(Row, Column, Cell);
end;

procedure TExcelSheet.SetFormula(Row, Column: Integer;
  const Formula, Format: string);
var
  Cell: TExcelCell;
begin
  { only bold stays; the old value would be wrong }
  Cell := Default(TExcelCell);
  Cell.Bold := GetCell(Row, Column).Bold;
  Cell.Formula := Formula;
  { the file has formulas without the equals sign }
  if System.Copy(Formula, 1, 1) = '=' then
    Delete(Cell.Formula, 1, 1);
  Cell.Format := Format;
  SetCell(Row, Column, Cell);
end;

procedure TExcelSheet.SetFormat(Row, Column: Integer; const Format: string);
begin
  Reach(Row, Column);
  FRows[Row - 1][Column - 1].Format := Format;
end;

procedure TExcelSheet.SetBold(Row, Column: Integer; Bold: Boolean);
begin
  Reach(Row, Column);
  FRows[Row - 1][Column - 1].Bold := Bold;
end;

{ both ends have to be addresses; the cells below the first keep their values,
  but are not shown }
procedure TExcelSheet.Merge(const Range: string);
var
  P, Row, Column: Integer;
begin
  P := Pos(':', Range);
  ParseAddress(System.Copy(Range, 1, P - 1), Row, Column);
  ParseAddress(System.Copy(Range, P + 1, MaxInt), Row, Column);
  SetLength(FMerged, Length(FMerged) + 1);
  FMerged[High(FMerged)] := UpperCase(Range);
end;

{ how many rows and columns stay when the rest is scrolled }
procedure TExcelSheet.Freeze(Rows, Columns: Integer);
begin
  FFrozenRows := Rows;
  FFrozenColumns := Columns;
end;

function TExcelSheet.GetWidth(Column: Integer): Double;
begin
  Result := 0;
  if (Column >= 1) and (Column <= Length(FWidths)) then
    Result := FWidths[Column - 1];
end;

procedure TExcelSheet.SetWidth(Column: Integer; Value: Double);
begin
  if (Column < 1) or (Column > 16384) then
    raise EExcelError.CreateFmt('no column %d', [Column]);
  if Column > Length(FWidths) then
    SetLength(FWidths, Column);
  FWidths[Column - 1] := Value;
end;

{ writes a table with its names in bold as the first row, as to_excel does }
procedure TExcelSheet.PutTable(const T: TTable; Row, Column: Integer);
var
  R, C: Integer;
  Title: string;
  Cell: TExcelCell;
  Micros: Int64;
begin
  for C := 0 to High(T.Columns) do
  begin
    Title := T.Columns[C].Name;
    SetText(Row, Column + C, Title);
    SetBold(Row, Column + C);
    for R := 0 to T.RowCount - 1 do
    begin
      { a missing value leaves the cell empty }
      if Tables.TableIsMissing(T, R, Title) then
        Continue;
      Cell := Default(TExcelCell);
      case T.Columns[C].Kind of
        tckFloat, tckInt:
          begin
            Cell.Kind := ekNumber;
            Cell.Number := Tables.TableGetByIndex(T, R, C);
            if IsInfinite(Cell.Number) then
            begin
              { inf_rep of to_excel }
              Cell.Kind := ekText;
              Cell.Text := FloatText(Cell.Number);
            end;
          end;
        tckBool:
          begin
            Cell.Kind := ekBool;
            Cell.Number := Tables.TableGetByIndex(T, R, C);
          end;
        tckDate:
          begin
            Micros := T.Columns[C].Ints[R];
            Cell.Kind := ekDate;
            Cell.Micros := Micros;
            Cell.Format := TIME_FORMAT;
          end;
        tckDuration:
          begin
            Cell.Kind := ekDuration;
            Cell.Micros := T.Columns[C].Ints[R];
            Cell.Format := DURATION_FORMAT;
          end;
      else
        Cell.Kind := ekText;
        Cell.Text := Tables.TableGetString(T, R, Title);
      end;
      SetCell(Row + 1 + R, Column + C, Cell);
    end;
  end;
end;

{ ---- TExcelBook ---- }

constructor TExcelBook.Create;
begin
  inherited Create;
end;

constructor TExcelBook.CreateFile(const FileName: string);
var
  Stream: TFileStream;
  Data: TByteArray;
begin
  inherited Create;
  Data := nil;
  Stream := TFileStream.Create(FileName, fmOpenRead or fmShareDenyWrite);
  try
    SetLength(Data, Stream.Size);
    if Length(Data) > 0 then
      Stream.ReadBuffer(Data[0], Length(Data));
  finally
    Stream.Free;
  end;
  Load(Data);
end;

constructor TExcelBook.CreateBytes(const Data: TByteArray);
begin
  inherited Create;
  Load(Data);
end;

destructor TExcelBook.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FSheets) do
    FSheets[I].Free;
  inherited Destroy;
end;

{ the messages are those of openpyxl }
function TExcelBook.GetSheet(Index: Integer): TExcelSheet;
begin
  if (Index < 0) or (Index > High(FSheets)) then
    raise EExcelError.CreateFmt('Worksheet index %d is invalid, %d ' +
      'worksheets found', [Index, Length(FSheets)]);
  Result := FSheets[Index];
end;

function TExcelBook.Count: Integer;
begin
  Result := Length(FSheets);
end;

function TExcelBook.SheetNamed(const AName: string): TExcelSheet;
var
  I: Integer;
begin
  for I := 0 to High(FSheets) do
    if FSheets[I].Name = AName then
      Exit(FSheets[I]);
  raise EExcelError.CreateFmt('Worksheet named ''%s'' not found', [AName]);
end;

function TExcelBook.SheetNames: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FSheets));
  for I := 0 to High(FSheets) do
    Result[I] := FSheets[I].Name;
end;

function TExcelBook.AddSheet(const AName: string): TExcelSheet;
var
  I, Letters: Integer;
begin
  Letters := 0;
  { characters that Excel does not allow in the name of a sheet }
  for I := 1 to Length(AName) do
  begin
    if AName[I] in ['\', '*', '?', ':', '/', '[', ']'] then
      raise EExcelError.CreateFmt('Invalid character %s found in sheet ' +
        'title', [AName[I]]);
    { bytes that go on with a character in UTF-8 do not count }
    if Ord(AName[I]) and $C0 <> $80 then
      Inc(Letters);
  end;
  if (Letters = 0) or (Letters > 31) then
    raise EExcelError.Create('the name of a sheet has 1 to 31 characters');
  for I := 0 to High(FSheets) do
    { Excel takes Data and data for the same name }
    if SameText(FSheets[I].Name, AName) then
      raise EExcelError.CreateFmt('there is a sheet ''%s'' already',
        [AName]);
  Result := TExcelSheet.Create;
  Result.FName := AName;
  SetLength(FSheets, Length(FSheets) + 1);
  FSheets[High(FSheets)] := Result;
end;

{ ---- reading ---- }

{ what a style of the file means for a cell }
type
  TCellStyle = record
    Format: string;
    IsDate, IsDuration, Bold: Boolean;
  end;

  { reads the parts of a file; texts and styles are shared by all sheets }
  TBookReader = class
  private
    FZip: TZipFile;
    FNames: TStringArray;
    FShared: TStringArray;
    FStyles: array of TCellStyle;
    FDate1904: Boolean;
    function PartText(const Name: string; Needed: Boolean): string;
    procedure ReadShared(const Part: string);
    procedure ReadStyles(const Part: string);
    procedure ReadSheet(Sheet: TExcelSheet; const Part: string);
  end;

{ a part by its name; upper and lower case do not count, as programs differ }
function TBookReader.PartText(const Name: string; Needed: Boolean): string;
var
  I: Integer;
  Data: TByteArray;
begin
  Result := '';
  for I := 0 to High(FNames) do
    if SameText(FNames[I], Name) then
    begin
      Data := FZip.Read(FNames[I]);
      if Length(Data) > 0 then
        SetString(Result, PChar(@Data[0]), Length(Data));
      Exit;
    end;
  { a book without texts or styles is still a good one }
  if Needed then
    raise EExcelError.CreateFmt('damaged workbook: no %s in it', [Name]);
end;

{ the text of <si> or <is>: that of <t> and <r><t>, not the reading aids }
function RichText(Scan: TXmlScan): string;
var
  Depth: Integer;
begin
  Result := '';
  Depth := 1;
  while Depth > 0 do
    case Scan.Next of
      xeOpen:
        if Scan.Name = 't' then
          Result := Result + Scan.InnerText
        { rPh is how a Japanese word is read, which would double the text }
        else if Scan.Name = 'rPh' then
          Scan.InnerText
        else
          Inc(Depth);
      xeClose: Dec(Depth);
      xeEnd: Scan.Fail('it ends in a text');
    end;
end;

{ most texts of a book are in one list, and the cells only have numbers }
procedure TBookReader.ReadShared(const Part: string);
var
  Scan: TXmlScan;
  N: Integer;
begin
  Scan := TXmlScan.Create(PartText(Part, False));
  try
    N := 0;
    while Scan.Next <> xeEnd do
      if (Scan.Event = xeOpen) and (Scan.Name = 'si') then
      begin
        if N = Length(FShared) then
          SetLength(FShared, N * 2 + 64);
        FShared[N] := RichText(Scan);
        Inc(N);
      end;
    SetLength(FShared, N);
  finally
    Scan.Free;
  end;
end;

{ cells name a style by its number in cellXfs; it leads to a format and a font
  }
procedure TBookReader.ReadStyles(const Part: string);
var
  Scan: TXmlScan;
  Ids: array of Integer;
  Formats: TStringArray;
  BoldFonts: array of Boolean;
  Style: TCellStyle;
  I, Id: Integer;
  InFonts, InCells: Boolean;
begin
  Ids := nil;
  Formats := nil;
  BoldFonts := nil;
  InFonts := False;
  InCells := False;
  Scan := TXmlScan.Create(PartText(Part, False));
  try
    while Scan.Next <> xeEnd do
    begin
      if Scan.Event = xeText then
        Continue;
      case Scan.Name of
        { elements of the same name occur in other lists as well, so it
          matters inside of which list they are }
        'fonts': InFonts := Scan.Event = xeOpen;
        'cellXfs': InCells := Scan.Event = xeOpen;
        'numFmt':
          if Scan.Event = xeOpen then
          begin
            SetLength(Ids, Length(Ids) + 1);
            SetLength(Formats, Length(Ids));
            Ids[High(Ids)] := ParseInt(Scan.Attr('numFmtId', '0'));
            Formats[High(Ids)] := Scan.Attr('formatCode');
          end;
        { a font counts even when it is not bold, because styles name it by
          number }
        'font':
          if (Scan.Event = xeOpen) and InFonts then
          begin
            SetLength(BoldFonts, Length(BoldFonts) + 1);
            BoldFonts[High(BoldFonts)] := False;
          end;
        'b':
          if (Scan.Event = xeOpen) and InFonts and (BoldFonts <> nil) and
            { <b/> means bold, <b val="0"/> does not }
            (Scan.Attr('val', '1') <> '0') then
            BoldFonts[High(BoldFonts)] := True;
        'xf':
          if (Scan.Event = xeOpen) and InCells then
          begin
            Style := Default(TCellStyle);
            Id := ParseInt(Scan.Attr('numFmtId', '0'));
            if (Id >= 0) and (Id <= High(BUILTIN)) then
              Style.Format := BUILTIN[Id];
            { formats that the file defines itself go before those known by
              number }
            for I := 0 to High(Ids) do
              if Ids[I] = Id then
                Style.Format := Formats[I];
            if Style.Format = 'General' then
              Style.Format := '';
            Style.IsDate := IsDateFormat(Style.Format);
            Style.IsDuration := IsDurationFormat(Style.Format);
            Id := ParseInt(Scan.Attr('fontId', '0'));
            Style.Bold := (Id >= 0) and (Id <= High(BoldFonts)) and
              BoldFonts[Id];
            SetLength(FStyles, Length(FStyles) + 1);
            FStyles[High(FStyles)] := Style;
          end;
      end;
    end;
  finally
    Scan.Free;
  end;
end;

{ reads all cells of a sheet, and what else is kept of it }
procedure TBookReader.ReadSheet(Sheet: TExcelSheet; const Part: string);
var
  Scan: TXmlScan;
  Row, Column, FromColumn, ToColumn, I, Style, Index: Integer;
  Cell: TExcelCell;
  Kind, Value: string;
  HasValue: Boolean;

  { the value of a cell by its kind: s is a number in the list of texts, n the
    usual one }
  procedure Convert;
  begin
    case Kind of
      's':
        begin
          Index := ParseInt(Value);
          if (Index < 0) or (Index > High(FShared)) then
            raise EExcelError.Create('damaged workbook: no text ' + Value);
          Cell.Kind := ekText;
          Cell.Text := FShared[Index];
        end;
      'str', 'inlineStr':
        begin
          Cell.Kind := ekText;
          Cell.Text := Value;
        end;
      'b':
        begin
          Cell.Kind := ekBool;
          Cell.Number := Ord(ParseInt(Value) <> 0);
        end;
      'e':
        begin
          Cell.Kind := ekError;
          Cell.Text := Value;
        end;
      { a date as text, which only few programs write }
      'd':
        begin
          Cell.Kind := ekDate;
          if not Tables.TableTryParseDate(Value, Cell.Micros) then
            raise EExcelError.Create('damaged workbook: not a date: ' +
              Value);
        end;
    else
      Cell.Kind := ekNumber;
      Cell.Number := ParseFloat(Value);
      { a number is a date only if its style says so }
      if (Style < 0) or (Style > High(FStyles)) or
        not FStyles[Style].IsDate then
        Exit;
      { less than one day is a time without a date }
      if FStyles[Style].IsDuration or ((Cell.Number >= 0) and
        (Cell.Number < 1) and (DaysToMicros(Cell.Number) < DAY)) then
      begin
        Cell.Kind := ekDuration;
        Cell.Micros := DaysToMicros(Cell.Number);
      end
      else
        try
          Cell.Micros := ExcelToMicros(Cell.Number, FDate1904);
          Cell.Kind := ekDate;
        except
          on E: EExcelError do
          begin
            { as openpyxl marks it }
            Cell.Kind := ekError;
            Cell.Text := '#VALUE!';
          end;
        end;
      { the value is in Micros or in Text now }
      Cell.Number := 0;
    end;
  end;

begin
  Row := 0;
  Column := 0;
  Scan := TXmlScan.Create(PartText(Part, True));
  try
    while Scan.Next <> xeEnd do
    begin
      if Scan.Event <> xeOpen then
        Continue;
      case Scan.Name of
        'row':
          begin
            { rows and cells may leave out their address; then they follow the
              one before }
            Row := ParseInt(Scan.Attr('r', IntToStr(Row + 1)));
            Column := 0;
          end;
        'c':
          begin
            Inc(Column);
            if Scan.Attr('r') <> '' then
              ParseAddress(Scan.Attr('r'), Row, Column);
            Kind := Scan.Attr('t', 'n');
            Style := ParseInt(Scan.Attr('s', '0'));
            Cell := Default(TExcelCell);
            if (Style >= 0) and (Style <= High(FStyles)) then
            begin
              Cell.Format := FStyles[Style].Format;
              Cell.Bold := FStyles[Style].Bold;
            end;
            Value := '';
            HasValue := False;
            { goes through the elements inside of the cell }
            while Scan.Next <> xeEnd do
            begin
              if (Scan.Event = xeClose) and (Scan.Name = 'c') then
                Break;
              if Scan.Event <> xeOpen then
                Continue;
              if Scan.Name = 'v' then
              begin
                Value := Scan.InnerText;
                { v is the value, or the number of the text }
                HasValue := Value <> '';
              end
              else if Scan.Name = 'is' then
              begin
                Value := RichText(Scan);
                HasValue := True;
              end
              { of a shared formula only the first cell has the text }
              else if Scan.Name = 'f' then
                Cell.Formula := Scan.InnerText;
            end;
            { the value is only understood when kind and style are known and
              all of it was read }
            if HasValue then
              Convert;
            { an empty cell without any format is not kept }
            if HasValue or (Cell.Formula <> '') or Cell.Bold or
              (Cell.Format <> '') then
              Sheet.SetCell(Row, Column, Cell);
          end;
        'mergeCell':
          begin
            SetLength(Sheet.FMerged, Length(Sheet.FMerged) + 1);
            Sheet.FMerged[High(Sheet.FMerged)] := Scan.Attr('ref');
          end;
        { frozen rows and columns; a split window is something else }
        'pane':
          if Scan.Attr('state') <> 'split' then
          begin
            Sheet.FFrozenColumns := Round(ParseFloat(Scan.Attr('xSplit',
              '0')));
            Sheet.FFrozenRows := Round(ParseFloat(Scan.Attr('ySplit',
              '0')));
          end;
        'col':
          if Scan.Attr('width') <> '' then
          begin
            FromColumn := ParseInt(Scan.Attr('min', '1'));
            ToColumn := ParseInt(Scan.Attr('max', '1'));
            { one that goes to the last column is the usual width }
            if ToColumn < 16384 then
              for I := FromColumn to ToColumn do
                Sheet.SetWidth(I, ParseFloat(Scan.Attr('width')));
          end;
      end;
    end;
  finally
    Scan.Free;
  end;
end;

{ the name of a part that a relation of Base names }
function Resolve(const Base, Target: string): string;
begin
  if System.Copy(Target, 1, 1) = '/' then
    Exit(System.Copy(Target, 2, MaxInt));
  Result := System.Copy(Base, 1, LastDelimiter('/', Base)) + Target;
  { each step up takes the folder in front of it away }
  while Pos('/../', Result) > 0 do
    Delete(Result, LastDelimiter('/', System.Copy(Result, 1,
      Pos('/../', Result) - 1)) + 1, Pos('/../', Result) + 4 -
      LastDelimiter('/', System.Copy(Result, 1, Pos('/../', Result) - 1)) -
      1);
end;

procedure TExcelBook.Load(const Data: TByteArray);
var
  Reader: TBookReader;
  Scan: TXmlScan;
  Ids, Kinds, Targets: TStringArray;
  Main, Id: string;
  Sheet: TExcelSheet;
  I: Integer;

  { beside each part is a list that leads from short ids to other parts and
    says what they are }
  procedure ReadRelations(const Part: string);
  var
    N: Integer;
  begin
    Ids := nil;
    Kinds := nil;
    Targets := nil;
    Scan := TXmlScan.Create(Reader.PartText(
      System.Copy(Part, 1, LastDelimiter('/', Part)) + '_rels/' +
      System.Copy(Part, LastDelimiter('/', Part) + 1, MaxInt) + '.rels',
      True));
    try
      while Scan.Next <> xeEnd do
        if (Scan.Event = xeOpen) and (Scan.Name = 'Relationship') then
        begin
          N := Length(Ids);
          SetLength(Ids, N + 1);
          SetLength(Kinds, N + 1);
          SetLength(Targets, N + 1);
          Ids[N] := Scan.Attr('Id');
          { the type is a long address, and only its last word matters }
          Kinds[N] := System.Copy(Scan.Attr('Type'),
            LastDelimiter('/', Scan.Attr('Type')) + 1, MaxInt);
          Targets[N] := Resolve(Part, Scan.Attr('Target'));
        end;
    finally
      FreeAndNil(Scan);
    end;
  end;

begin
  { a workbook is a ZIP file, which starts with PK }
  if (Length(Data) < 4) or (Data[0] <> Ord('P')) or (Data[1] <> Ord('K')) then
  begin
    { the old format and encrypted books are both in a container that starts
      with D0 CF }
    if (Length(Data) >= 4) and (Data[0] = $D0) and (Data[1] = $CF) then
      raise EExcelError.Create('an old .xls file or an encrypted ' +
        'workbook; save it as .xlsx without a password');
    raise EExcelError.Create('not a workbook');
  end;
  Scan := nil;
  Reader := TBookReader.Create;
  try
    Reader.FZip := TZipFile.CreateFromBytes(Data);
    Reader.FZip.NameList(Reader.FNames);
    { the list of the whole file leads to the main part, whatever it is called
      }
    ReadRelations('');
    Main := '';
    for I := 0 to High(Ids) do
      if Kinds[I] = 'officeDocument' then
        Main := Targets[I];
    if Main = '' then
      raise EExcelError.Create('not a workbook');
    ReadRelations(Main);
    { texts and styles first, since the sheets need them }
    for I := 0 to High(Ids) do
      if Kinds[I] = 'sharedStrings' then
        Reader.ReadShared(Targets[I])
      else if Kinds[I] = 'styles' then
        Reader.ReadStyles(Targets[I]);
    Scan := TXmlScan.Create(Reader.PartText(Main, True));
    while Scan.Next <> xeEnd do
      if (Scan.Event = xeOpen) and (Scan.Name = 'workbookPr') then
        Reader.FDate1904 := (Scan.Attr('date1904') = '1') or
          (Scan.Attr('date1904') = 'true')
      else if (Scan.Event = xeOpen) and (Scan.Name = 'sheet') then
      begin
        Id := Scan.Attr('id');
        { the sheet names its part by the id }
        for I := 0 to High(Ids) do
          { charts can be sheets, too }
          if (Ids[I] = Id) and (Kinds[I] = 'worksheet') then
          begin
            Sheet := TExcelSheet.Create;
            SetLength(FSheets, Length(FSheets) + 1);
            FSheets[High(FSheets)] := Sheet;
            Sheet.FName := Scan.Attr('name');
            Sheet.FHidden := Scan.Attr('state', 'visible') <> 'visible';
            Reader.ReadSheet(Sheet, Targets[I]);
          end;
      end;
  finally
    Scan.Free;
    Reader.FZip.Free;
    Reader.Free;
  end;
end;

{ ---- writing ---- }

{ the whole file in memory. The sheets come first, because writing them
  collects the texts and styles that the other parts need }
function TExcelBook.SaveBytes: TByteArray;
var
  Stream: TMemoryStream;
  Zip: TZipFile;
  Body: TStringStream;
  Shared: TStringList;
  { format, #0 and whether bold }
  Styles: TStringArray;
  I: Integer;

  { adds one part to the ZIP file }
  procedure Part(const Name, Text: string);
  var
    Bytes: TByteArray;
  begin
    Bytes := nil;
    SetLength(Bytes, Length(Text));
    if Text <> '' then
      Move(Text[1], Bytes[0], Length(Text));
    Zip.WriteStr(Name, Bytes);
  end;

  { the number of the style for a cell; a new one is added when it is needed }
  function StyleOf(const Cell: TExcelCell): Integer;
  var
    Key, Format: string;
  begin
    Format := Cell.Format;
    { a date without a format of a date would show as a number }
    if (Cell.Kind = ekDate) and not IsDateFormat(Format) then
      Format := TIME_FORMAT
    else if (Cell.Kind = ekDuration) and not IsDateFormat(Format) then
      Format := DURATION_FORMAT;
    Key := Format + #0 + Chr(Ord(Cell.Bold));
    for Result := 0 to High(Styles) do
      if Styles[Result] = Key then
        Exit;
    Result := Length(Styles);
    SetLength(Styles, Result + 1);
    Styles[Result] := Key;
  end;

  procedure WriteCell(const Cell: TExcelCell; Row, Column: Integer);
  var
    Line: string;
    Style, Index: Integer;
  begin
    Style := StyleOf(Cell);
    { an empty cell in the usual style is left out }
    if (Style = 0) and not HoldsValue(Cell) then
      Exit;
    Line := '<c r="' + ColumnLetters(Column) + IntToStr(Row) + '"';
    if Style > 0 then
      Line := Line + ' s="' + IntToStr(Style) + '"';
    if Cell.Formula <> '' then
    begin
      Line := Line + '><f>' + Escape(Cell.Formula) + '</f>';
      { the value that was read stays until Excel counts again }
      if Cell.Kind = ekNumber then
        Line := Line + '<v>' + FloatText(Cell.Number) + '</v>';
      Body.WriteString(Line + '</c>');
      { texts of formulas are left to Excel, which works them out when it
        opens the file }
      Exit;
    end;
    case Cell.Kind of
      ekEmpty: Line := Line + '/>';
      ekNumber:
        Line := Line + '><v>' + FloatText(Cell.Number) + '</v></c>';
      ekBool:
        Line := Line + ' t="b"><v>' + FloatText(Cell.Number) + '</v></c>';
      ekError:
        Line := Line + ' t="e"><v>' + Escape(Cell.Text) + '</v></c>';
      ekDate:
        Line := Line + '><v>' + FloatText(MicrosToExcel(Cell.Micros)) +
          '</v></c>';
      ekDuration:
        Line := Line + '><v>' + FloatText(Cell.Micros / DAY) + '</v></c>';
      { the list is sorted to find a text fast, so its place is no use as a
        number: the number is kept beside it }
      ekText:
        begin
          Index := Shared.IndexOf(Cell.Text);
          if Index < 0 then
            Index := Shared.AddObject(Cell.Text,
              TObject(PtrInt(Shared.Count)));
          Line := Line + ' t="s"><v>' +
            IntToStr(PtrInt(Shared.Objects[Index])) + '</v></c>';
        end;
    end;
    Body.WriteString(Line);
  end;

  function SheetXml(Sheet: TExcelSheet; First: Boolean): string;
  var
    R, C: Integer;
    Corner, Pane: string;
    Started: Boolean;
  begin
    Body := TStringStream.Create('');
    try
      Body.WriteString(XML_HEAD + '<worksheet xmlns="' + MAIN_NS +
        '"><sheetViews><sheetView workbookViewId="0"');
      if First then
        Body.WriteString(' tabSelected="1"');
      { the frozen part: how many columns and rows, the first cell that moves,
        and which of the four panes is in use }
      if (Sheet.FFrozenRows > 0) or (Sheet.FFrozenColumns > 0) then
      begin
        Corner := ColumnLetters(Sheet.FFrozenColumns + 1) +
          IntToStr(Sheet.FFrozenRows + 1);
        Pane := 'bottomRight';
        if Sheet.FFrozenColumns = 0 then
          Pane := 'bottomLeft'
        else if Sheet.FFrozenRows = 0 then
          Pane := 'topRight';
        Body.WriteString('><pane');
        if Sheet.FFrozenColumns > 0 then
          Body.WriteString(' xSplit="' + IntToStr(Sheet.FFrozenColumns) +
            '"');
        if Sheet.FFrozenRows > 0 then
          Body.WriteString(' ySplit="' + IntToStr(Sheet.FFrozenRows) + '"');
        Body.WriteString(' topLeftCell="' + Corner + '" activePane="' +
          Pane + '" state="frozen"/><selection pane="' + Pane +
          '"/></sheetView></sheetViews>');
      end
      else
        Body.WriteString('/></sheetViews>');
      Started := False;
      for C := 0 to High(Sheet.FWidths) do
        if Sheet.FWidths[C] > 0 then
        begin
          if not Started then
            Body.WriteString('<cols>');
          Started := True;
          Body.WriteString('<col min="' + IntToStr(C + 1) + '" max="' +
            IntToStr(C + 1) + '" width="' + FloatText(Sheet.FWidths[C]) +
            '" customWidth="1"/>');
        end;
      if Started then
        Body.WriteString('</cols>');
      Body.WriteString('<sheetData>');
      { rows without cells are left out }
      for R := 0 to High(Sheet.FRows) do
      begin
        if Length(Sheet.FRows[R]) = 0 then
          Continue;
        Body.WriteString('<row r="' + IntToStr(R + 1) + '">');
        for C := 0 to High(Sheet.FRows[R]) do
          WriteCell(Sheet.FRows[R][C], R + 1, C + 1);
        Body.WriteString('</row>');
      end;
      Body.WriteString('</sheetData>');
      if Length(Sheet.FMerged) > 0 then
      begin
        Body.WriteString('<mergeCells count="' +
          IntToStr(Length(Sheet.FMerged)) + '">');
        for R := 0 to High(Sheet.FMerged) do
          Body.WriteString('<mergeCell ref="' + Escape(Sheet.FMerged[R]) +
            '"/>');
        Body.WriteString('</mergeCells>');
      end;
      Body.WriteString('</worksheet>');
      Result := Body.DataString;
    finally
      FreeAndNil(Body);
    end;
  end;

  function StylesXml: string;
  var
    J, Id, Formats: Integer;
    Format, FormatPart, CellPart: string;
  begin
    FormatPart := '';
    CellPart := '';
    Formats := 0;
    for J := 0 to High(Styles) do
    begin
      { without the #0 and the letter for bold at the end }
      Format := System.Copy(Styles[J], 1, Length(Styles[J]) - 2);
      Id := 0;
      if Format <> '' then
      begin
        { the formats that every program knows are named by number only }
        for Id := High(BUILTIN) downto 0 do
          if BUILTIN[Id] = Format then
            Break;
        if Id <= 0 then
        begin
          { numbers of your own begin at 164 }
          Id := 164 + Formats;
          Inc(Formats);
          FormatPart := FormatPart + '<numFmt numFmtId="' + IntToStr(Id) +
            '" formatCode="' + Escape(Format) + '"/>';
        end;
      end;
      { font 0 is the plain one, font 1 the bold one, as listed below }
      CellPart := CellPart + '<xf numFmtId="' + IntToStr(Id) + '" fontId="' +
        IntToStr(Ord(Styles[J][Length(Styles[J])])) +
        '" fillId="0" borderId="0" xfId="0" applyNumberFormat="1" ' +
        'applyFont="1"/>';
    end;
    { Excel refuses a file without two fills, one border and the style Normal
      }
    Result := XML_HEAD + '<styleSheet xmlns="' + MAIN_NS + '">';
    if Formats > 0 then
      Result := Result + '<numFmts count="' + IntToStr(Formats) + '">' +
        FormatPart + '</numFmts>';
    Result := Result + '<fonts count="2"><font><sz val="11"/>' +
      '<name val="Calibri"/><family val="2"/></font><font><b/>' +
      '<sz val="11"/><name val="Calibri"/><family val="2"/></font></fonts>' +
      '<fills count="2"><fill><patternFill patternType="none"/></fill>' +
      '<fill><patternFill patternType="gray125"/></fill></fills>' +
      '<borders count="1"><border><left/><right/><top/><bottom/>' +
      '<diagonal/></border></borders><cellStyleXfs count="1"><xf ' +
      'numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>' +
      '<cellXfs count="' + IntToStr(Length(Styles)) + '">' + CellPart +
      '</cellXfs><cellStyles count="1"><cellStyle name="Normal" xfId="0" ' +
      'builtinId="0"/></cellStyles></styleSheet>';
  end;

  { all texts, now in the order of their numbers }
  procedure WriteShared;
  var
    Order: TStringArray;
    J: Integer;
    Text: TStringStream;
  begin
    Order := nil;
    SetLength(Order, Shared.Count);
    for J := 0 to Shared.Count - 1 do
      Order[PtrInt(Shared.Objects[J])] := Shared[J];
    Text := TStringStream.Create('');
    try
      Text.WriteString(XML_HEAD + '<sst xmlns="' + MAIN_NS +
        '" uniqueCount="' + IntToStr(Length(Order)) + '">');
      for J := 0 to High(Order) do
        { without preserve, blanks at the ends would be lost }
        Text.WriteString('<si><t xml:space="preserve">' + Escape(Order[J]) +
          '</t></si>');
      Text.WriteString('</sst>');
      Part('xl/sharedStrings.xml', Text.DataString);
    finally
      Text.Free;
    end;
  end;

var
  Types, Book, Relations: string;
begin
  if Length(FSheets) = 0 then
    raise EExcelError.Create('a workbook has at least one sheet');
  Result := nil;
  Zip := nil;
  Body := nil;
  Styles := nil;
  { style 0 is the one for cells that do not name any }
  SetLength(Styles, 1);
  Styles[0] := #0#0;
  Shared := TStringList.Create;
  Stream := TMemoryStream.Create;
  try
    { compared byte by byte, so that A and a stay two texts }
    Shared.CaseSensitive := True;
    Shared.UseLocale := False;
    Shared.Sorted := True;
    Zip := TZipFile.CreateStream(Stream, 'w', ZIP_DEFLATED);
    Types := '';
    Book := '';
    Relations := '';
    { three lists name the sheets: the kinds of all parts, the book, and the
      relations }
    for I := 0 to High(FSheets) do
    begin
      Types := Types + '<Override PartName="/xl/worksheets/sheet' +
        IntToStr(I + 1) + '.xml" ContentType="application/' +
        'vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>';
      Book := Book + '<sheet name="' + Escape(FSheets[I].FName) +
        '" sheetId="' + IntToStr(I + 1) + '"';
      if FSheets[I].FHidden then
        Book := Book + ' state="hidden"';
      Book := Book + ' r:id="rId' + IntToStr(I + 1) + '"/>';
      Relations := Relations + '<Relationship Id="rId' + IntToStr(I + 1) +
        '" Type="' + REL_NS + '/worksheet" Target="worksheets/sheet' +
        IntToStr(I + 1) + '.xml"/>';
    end;
    { the first part says what kind each other part is }
    Part('[Content_Types].xml', XML_HEAD + '<Types xmlns="' + PACKAGE_NS +
      'content-types"><Default Extension="rels" ContentType="application/' +
      'vnd.openxmlformats-package.relationships+xml"/><Default ' +
      'Extension="xml" ContentType="application/xml"/><Override ' +
      'PartName="/xl/workbook.xml" ContentType="application/' +
      'vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>' +
      '<Override PartName="/xl/styles.xml" ContentType="application/' +
      'vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>' +
      '<Override PartName="/xl/sharedStrings.xml" ContentType="' +
      'application/vnd.openxmlformats-officedocument.spreadsheetml.' +
      'sharedStrings+xml"/>' + Types + '</Types>');
    Part('_rels/.rels', XML_HEAD + '<Relationships xmlns="' + PACKAGE_NS +
      'relationships"><Relationship Id="rId1" Type="' + REL_NS +
      '/officeDocument" Target="xl/workbook.xml"/></Relationships>');
    { fullCalcOnLoad makes Excel work out all formulas when it opens the file
      }
    Part('xl/workbook.xml', XML_HEAD + '<workbook xmlns="' + MAIN_NS +
      '" xmlns:r="' + REL_NS + '"><bookViews><workbookView/></bookViews>' +
      '<sheets>' + Book + '</sheets><calcPr calcId="124519" ' +
      'fullCalcOnLoad="1"/></workbook>');
    Part('xl/_rels/workbook.xml.rels', XML_HEAD + '<Relationships xmlns="' +
      PACKAGE_NS + 'relationships">' + Relations + '<Relationship Id="rId' +
      IntToStr(Length(FSheets) + 1) + '" Type="' + REL_NS +
      '/styles" Target="styles.xml"/><Relationship Id="rId' +
      IntToStr(Length(FSheets) + 2) + '" Type="' + REL_NS +
      '/sharedStrings" Target="sharedStrings.xml"/></Relationships>');
    for I := 0 to High(FSheets) do
      Part('xl/worksheets/sheet' + IntToStr(I + 1) + '.xml',
        SheetXml(FSheets[I], I = 0));
    Part('xl/styles.xml', StylesXml);
    WriteShared;
    { the end of the ZIP file is only written here }
    Zip.Close;
    SetLength(Result, Stream.Size);
    Move(Stream.Memory^, Result[0], Length(Result));
  finally
    Body.Free;
    Zip.Free;
    Stream.Free;
    Shared.Free;
  end;
end;

procedure TExcelBook.Save(const FileName: string);
var
  Data: TByteArray;
  Stream: TFileStream;
begin
  Data := SaveBytes;
  Stream := TFileStream.Create(FileName, fmCreate);
  try
    Stream.WriteBuffer(Data[0], Length(Data));
  finally
    Stream.Free;
  end;
end;

{ ---- tables ---- }

{ as read_excel without arguments: a header, and all rows }
function ExcelOptions: TExcelOptions;
begin
  Result := Default(TExcelOptions);
  Result.HasHeader := True;
  Result.MaxRows := -1;
end;

function IsIn(const S: string; const Words: array of string): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Words) do
    if Words[I] = S then
      Exit(True);
  Result := False;
end;

{ 'A,C:W' as numbers }
function ColumnList(const Text: string): TTableRowIndex;
var
  Part, Rest: string;
  P, First, Last, I, J: Integer;
  Found: Boolean;
begin
  Result := nil;
  Rest := Text;
  while Rest <> '' do
  begin
    P := Pos(',', Rest);
    if P = 0 then
      P := Length(Rest) + 1;
    Part := Trim(System.Copy(Rest, 1, P - 1));
    Delete(Rest, 1, P);
    P := Pos(':', Part);
    if P = 0 then
    { a single column is a range of one }
    begin
      First := ColumnNumber(Part);
      Last := First;
    end
    else
    begin
      First := ColumnNumber(Trim(System.Copy(Part, 1, P - 1)));
      Last := ColumnNumber(Trim(System.Copy(Part, P + 1, MaxInt)));
    end;
    { a column that is named twice is taken once }
    for I := First to Last do
    begin
      Found := False;
      for J := 0 to High(Result) do
        Found := Found or (Result[J] = I);
      if Found then
        Continue;
      { in the order of the sheet }
      SetLength(Result, Length(Result) + 1);
      J := High(Result);
      while (J > 0) and (Result[J - 1] > I) do
      begin
        Result[J] := Result[J - 1];
        Dec(J);
      end;
      Result[J] := I;
    end;
  end;
end;

{ one column, from cells to the kind that holds them all }
{ the kinds of the cells decide: dates only if all are dates, numbers only if
  all can be read as numbers, and otherwise text }
procedure AddCells(var T: TTable; const Name: string;
  const Cells: array of TExcelCell; const Options: TExcelOptions);
var
  Seen: set of TExcelCellKind;
  Missing: TTableMask;
  Numbers: TTableColumnData;
  Ints: TTableIntData;
  Texts: TTableStringData;
  Column: TTableColumn;
  I: Integer;
  AllInt, AllNumbers, AllBools, AnyMissing, IsInt, KeepText: Boolean;
  Number: Double;
  Int: Int64;
begin
  Column := Default(TTableColumn);
  Column.Name := Name;
  Seen := [];
  Missing := nil;
  Numbers := nil;
  Ints := nil;
  Texts := nil;
  SetLength(Missing, Length(Cells));
  SetLength(Numbers, Length(Cells));
  SetLength(Ints, Length(Cells));
  SetLength(Texts, Length(Cells));
  { columns that the caller wants as text are not converted }
  KeepText := IsIn(Name, Options.AsText) or (Length(Cells) = 0);
  AllInt := True;
  AllNumbers := True;
  AllBools := True;
  AnyMissing := False;
  for I := 0 to High(Cells) do
  begin
    Texts[I] := TextOfCell(Cells[I]);
    { empty cells, errors, and words such as NA are all missing }
    Missing[I] := (Cells[I].Kind in [ekEmpty, ekError]) or
      ((Cells[I].Kind = ekText) and (TablesText.TableIsMissingWord(Texts[I])
      or IsIn(Texts[I], Options.MissingWords)));
    if Missing[I] then
    begin
      Texts[I] := '';
      Numbers[I] := Tables.TableNaN;
      Ints[I] := cTableMissing;
      AnyMissing := True;
      Continue;
    end;
    Include(Seen, Cells[I].Kind);
    { the words true and false also count as such, as in pandas }
    AllBools := AllBools and ((Cells[I].Kind = ekBool) or
      ((Cells[I].Kind = ekText) and IsIn(LowerCase(Texts[I]), ['true',
      'false'])));
    Number := 0;
    Int := 0;
    IsInt := False;
    case Cells[I].Kind of
      ekNumber:
        begin
          Number := Cells[I].Number;
          IsInt := (Frac(Number) = 0) and (Abs(Number) < 9e18);
          if IsInt then
            Int := Trunc(Number);
        end;
      { once a text is no number, the others need no try }
      ekText:
        if AllNumbers then
          AllNumbers := Tables.TableTryParseNumber(Texts[I], Number, IsInt,
            Int);
      ekBool:
        begin
          Number := Cells[I].Number;
          IsInt := True;
          Int := Trunc(Number);
        end;
    else
      AllNumbers := False;
    end;
    AllInt := AllInt and IsInt;
    Numbers[I] := Number;
    Ints[I] := Int;
  end;
  { a column without any value is a column of NaN, as in pandas }
  if (Seen = []) and not KeepText then
  begin
    Column.Kind := tckFloat;
    Column.Data := Numbers;
  end
  else if (Seen = [ekDate]) and not KeepText then
  begin
    Column.Kind := tckDate;
    for I := 0 to High(Cells) do
      if not Missing[I] then
        Ints[I] := Cells[I].Micros;
    Column.Ints := Ints;
  end
  else if (Seen = [ekDuration]) and not KeepText then
  begin
    Column.Kind := tckDuration;
    for I := 0 to High(Cells) do
      if not Missing[I] then
        Ints[I] := Cells[I].Micros;
    Column.Ints := Ints;
  end
  else if AllBools and not KeepText then
  begin
    Column.Kind := tckBool;
    for I := 0 to High(Cells) do
      if not Missing[I] then
        Ints[I] := Ord(LowerCase(Texts[I]) = 'true');
    Column.Ints := Ints;
  end
  else if AllNumbers and not KeepText then
    { whole numbers with a gap become real ones, because only those have NaN }
    if AllInt and not AnyMissing then
    begin
      Column.Kind := tckInt;
      Column.Ints := Ints;
    end
    else
    begin
      Column.Kind := tckFloat;
      Column.Data := Numbers;
    end
  else
  begin
    Column.Kind := tckString;
    Column.Text := Texts;
    if AnyMissing then
      Column.Null := Missing;
  end;
  SetLength(T.Columns, Length(T.Columns) + 1);
  T.Columns[High(T.Columns)] := Column;
  T.RowCount := Length(Cells);
end;

{ as pandas names the columns: an empty name is "Unnamed: 1", and a name
  that was there before gets the next number that no other name has }
{ the numbers for names that occur more than once }
procedure MakeNames(var Names: TStringArray);
var
  Counts: TStringList;
  Unnamed: array of Boolean;
  I, Round_: Integer;

  function CountOf(const Name: string): Integer;
  begin
    Result := Counts.IndexOf(Name);
    if Result >= 0 then
      Result := PtrInt(Counts.Objects[Result]);
    if Result < 0 then
      Result := 0;
  end;

  { how often a name was used so far, kept as the object beside it }
  procedure SetCount(const Name: string; Value: Integer);
  var
    J: Integer;
  begin
    J := Counts.IndexOf(Name);
    if J < 0 then
      J := Counts.Add(Name);
    Counts.Objects[J] := TObject(PtrInt(Value));
  end;

  { gives the column a name that nobody has }
  procedure NameColumn(var Name: string);
  var
    New: string;
    Count: Integer;
  begin
    New := Name;
    Count := CountOf(Name);
    while Count > 0 do
    begin
      SetCount(Name, Count + 1);
      New := Name + '.' + IntToStr(Count);
      { a name with a number may be in the file as well }
      if IsIn(New, Names) then
        Inc(Count)
      else
        Count := CountOf(New);
    end;
    SetCount(New, Count + 1);
    Name := New;
  end;

begin
  Unnamed := nil;
  SetLength(Unnamed, Length(Names));
  Counts := TStringList.Create;
  try
    { names that differ only in case are different }
    Counts.CaseSensitive := True;
    Counts.UseLocale := False;
    for I := 0 to High(Names) do
      if Names[I] = '' then
      begin
        Unnamed[I] := True;
        Names[I] := 'Unnamed: ' + IntToStr(I);
      end;
    { a name of the file goes before one that is made up }
    for Round_ := 0 to 1 do
      for I := 0 to High(Names) do
        if Unnamed[I] = (Round_ = 1) then
          NameColumn(Names[I]);
  finally
    Counts.Free;
  end;
end;

{ one sheet as a table: where it ends, which columns, their names, and then
  the cells column by column }
function ReadExcelSheet(Sheet: TExcelSheet; const Options: TExcelOptions):
  TTable;
var
  Columns: TTableRowIndex;
  Names: TStringArray;
  Cells: array of TExcelCell;
  First, Last, Width, Count, C, R: Integer;
begin
  Result := Tables.TableCreate;
  { formulas without a value do not count }
  Last := 0;
  Width := 0;
  for R := 0 to High(Sheet.FRows) do
    for C := 0 to High(Sheet.FRows[R]) do
      if Sheet.FRows[R][C].Kind <> ekEmpty then
      begin
        Last := R + 1;
        Width := Max(Width, C + 1);
      end;
  Columns := nil;
  if Options.UseColumns <> '' then
  begin
    Columns := ColumnList(Options.UseColumns);
    if Columns[High(Columns)] > Width then
      raise EExcelError.CreateFmt('the sheet ends in column %s, before %s',
        [ColumnLetters(Max(1, Width)),
        ColumnLetters(Columns[High(Columns)])]);
  end
  else
  begin
    SetLength(Columns, Width);
    for C := 0 to High(Columns) do
      Columns[C] := C + 1;
  end;
  First := Options.SkipRows + 1;
  Names := nil;
  SetLength(Names, Width);
  { the first row that is not skipped has the names }
  if Options.HasHeader and (First <= Last) then
  begin
    for C := 0 to High(Names) do
      Names[C] := Sheet.CellText(First, C + 1);
    MakeNames(Names);
    Inc(First);
  end
  else
    { without a header the columns are numbered from 0 }
    for C := 0 to High(Names) do
      Names[C] := IntToStr(C);
  { those that are wanted; they are in order }
  { the target is never to the right of the source, so nothing is lost }
  for C := 0 to High(Columns) do
    Names[C] := Names[Columns[C] - 1];
  SetLength(Names, Length(Columns));
  if Options.Names <> nil then
  begin
    if Length(Options.Names) <> Length(Columns) then
      raise EExcelError.CreateFmt('%d names for %d columns',
        [Length(Options.Names), Length(Columns)]);
    Names := Options.Names;
  end;
  { what is left after the rows to skip at the end, and at most MaxRows }
  Count := Max(0, Last - First + 1 - Options.SkipFooter);
  if (Options.MaxRows >= 0) and (Count > Options.MaxRows) then
    Count := Options.MaxRows;
  Cells := nil;
  SetLength(Cells, Count);
  for C := 0 to High(Columns) do
  begin
    for R := 0 to Count - 1 do
      Cells[R] := Sheet.GetCell(First + R, Columns[C]);
    AddCells(Result, Names[C], Cells, Options);
    { texts in columns that the caller names are read as dates }
    if IsIn(Names[C], Options.ParseDates) and
      (Result.Columns[C].Kind = tckString) then
      TablesText.TableToDates(Result, Names[C]);
  end;
end;

function ReadExcel(const FileName: string; const Options: TExcelOptions):
  TTable;
var
  Book: TExcelBook;
begin
  Book := TExcelBook.CreateFile(FileName);
  try
    if Options.Sheet <> '' then
      Result := ReadExcelSheet(Book.SheetNamed(Options.Sheet), Options)
    else
      Result := ReadExcelSheet(Book.Sheets[Options.SheetIndex], Options);
  finally
    Book.Free;
  end;
end;

function ReadExcel(const FileName: string): TTable;
begin
  Result := ReadExcel(FileName, ExcelOptions);
end;

procedure WriteExcel(const T: TTable; const FileName: string;
  const SheetName: string);
var
  Book: TExcelBook;
begin
  Book := TExcelBook.Create;
  try
    Book.AddSheet(SheetName).PutTable(T);
    Book.Save(FileName);
  finally
    Book.Free;
  end;
end;

end.
