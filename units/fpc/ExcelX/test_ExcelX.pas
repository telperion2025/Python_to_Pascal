program test_ExcelX;

{ Compares what ExcelX reads with pandas and openpyxl (excelx_goldens.inc),
  and reads again what it writes. }

{$mode objfpc}{$H+}

uses
  {$ifdef UNIX}cthreads,{$endif}
  SysUtils, PyTypes, TestKit, Tables, TablesText, ExcelX;

{$I excelx_goldens.inc}

function BytesOf(const S: string): TByteArray;
begin
  Result := nil;
  SetLength(Result, Length(S));
  Move(S[1], Result[0], Length(S));
end;

{ one line for each column: name, kind, cells }
function Dump(const T: TTable): string;
var
  C, R: Integer;
  Line, Kind: string;
begin
  Result := '';
  for C := 0 to High(T.Columns) do
  begin
    Kind := Tables.TableKindName(T.Columns[C].Kind);
    Line := T.Columns[C].Name + #31 + Kind;
    for R := 0 to T.RowCount - 1 do
      Line := Line + #31 + Tables.TableCellText(T, R, T.Columns[C].Name);
    if C > 0 then
      Result := Result + #10;
    Result := Result + Line;
  end;
end;

procedure TestReads;
var
  Books: array[0..1] of TExcelBook;
  Options: TExcelOptions;
  I: Integer;
begin
  Books[0] := TExcelBook.CreateBytes(BytesOf(BOOK_0));
  Books[1] := TExcelBook.CreateBytes(BytesOf(BOOK_1));
  for I := 0 to High(READS) do
  begin
    Options := ExcelX.ExcelOptions;
    Options.HasHeader := READS[I, 2] = '1';
    Options.SkipRows := StrToInt(READS[I, 3]);
    Options.SkipFooter := StrToInt(READS[I, 4]);
    Options.UseColumns := READS[I, 5];
    Options.MaxRows := StrToInt(READS[I, 6]);
    TestKit.CheckStr(READS[I, 7], Dump(ExcelX.ReadExcelSheet(
      Books[StrToInt(READS[I, 0])].SheetNamed(READS[I, 1]), Options)),
      Format('table %d of %s', [I, READS[I, 1]]));
  end;
  TestKit.CheckStrArray(['OECD.Stat export', 'names', 'single', 'nothing',
    'head only', 'formulas'], Books[0].SheetNames, 'sheets');
  Books[0].Free;
  Books[1].Free;
end;

procedure CheckFirst(Book: TExcelBook; const What: string);
var
  Sheet: TExcelSheet;
begin
  Sheet := Book.SheetNamed('OECD.Stat export');
  TestKit.Check(Sheet[1, 1].Bold, What + ': bold');
  TestKit.Check(not Sheet[4, 1].Bold, What + ': not bold');
  TestKit.CheckStr('plain and bold', Sheet.At('B5').Text, What +
    ': rich text');
  TestKit.CheckStr('0.00', Sheet.At('$D$5').Format, What + ': format');
  TestKit.CheckStr('line'#10'break', Sheet.At('C8').Text, What +
    ': line break');
  TestKit.CheckStrArray(['A1:C1'], Sheet.Merged, What + ': merged');
  TestKit.CheckNear(30.5, Sheet.Widths[1], What + ': width');
  TestKit.CheckInt(9, Sheet.RowCount, What + ': rows');
  TestKit.CheckInt(17, Sheet.ColumnCount, What + ': columns');
  TestKit.Check(Sheet.At('ZZ100').Kind = ekEmpty, What + ': outside');
  TestKit.Check(Book.SheetNamed('head only').Hidden, What + ': hidden');
  Sheet := Book.SheetNamed('formulas');
  TestKit.CheckStr('A2*2', Sheet.At('B2').Formula, What + ': formula');
  TestKit.CheckStr('SUM(A2:A3)&"<"', Sheet.At('B3').Formula, What +
    ': formula with signs');
  TestKit.Check(Sheet.At('C2').Kind = ekError, What + ': error');
end;

procedure TestCells;
var
  Book, Copy_: TExcelBook;
  I: Integer;
begin
  Book := TExcelBook.CreateBytes(BytesOf(BOOK_0));
  CheckFirst(Book, 'read');
  Copy_ := TExcelBook.CreateBytes(Book.SaveBytes);
  CheckFirst(Copy_, 'read again');
  for I := 0 to Book.Count - 1 do
    TestKit.CheckStr(Dump(ExcelX.ReadExcelSheet(Book[I],
      ExcelX.ExcelOptions)), Dump(ExcelX.ReadExcelSheet(Copy_[I],
      ExcelX.ExcelOptions)), 'copy of sheet ' + Book[I].Name);
  Copy_.Free;
  Book.Free;
end;

procedure TestNumbers;
var
  I: Integer;
begin
  for I := 0 to High(FORMATS) do
    TestKit.CheckStr(BoolToStr(ARE_DATES[I], True),
      BoolToStr(ExcelX.IsDateFormat(FORMATS[I]), True), 'date format ' +
      FORMATS[I]);
  for I := 0 to High(SERIALS) do
    TestKit.CheckStr(MOMENTS[I], Tables.TableDateToText(
      ExcelX.ExcelToMicros(SERIALS[I])), 'date ' + FloatToStr(SERIALS[I]));
  TestKit.CheckStr('A', ExcelX.ColumnLetters(1), 'letters 1');
  TestKit.CheckStr('Z', ExcelX.ColumnLetters(26), 'letters 26');
  TestKit.CheckStr('AA', ExcelX.ColumnLetters(27), 'letters 27');
  TestKit.CheckStr('XFD', ExcelX.ColumnLetters(16384), 'letters 16384');
  for I := 1 to 1000 do
    if ExcelX.ColumnNumber(ExcelX.ColumnLetters(I)) <> I then
      TestKit.Check(False, 'column ' + IntToStr(I));
end;

procedure TestWrite;
var
  T, Back: TTable;
  Book: TExcelBook;
  Sheet: TExcelSheet;
  FileName: string;
begin
  T := Tables.TableCreate;
  Tables.TableAddStringColumn(T, 'name', ['a & b', '', ' <x> ']);
  Tables.TableSetMissing(T, 1, 'name');
  Tables.TableAddIntColumn(T, 'n', [1, -2, 1234567890123]);
  Tables.TableAddColumn(T, 'x', [0.1, Tables.TableNaN, 1e-300]);
  Tables.TableAddBoolColumn(T, 'ok', [True, False, True]);
  Tables.TableAddDateColumn(T, 'day', ['2024-02-29', '1999-12-31 23:59:58',
    '']);
  FileName := GetTempFileName(GetTempDir, 'xlsx');
  ExcelX.WriteExcel(T, FileName, 'Data');
  Back := ExcelX.ReadExcel(FileName);
  TestKit.CheckStr(Dump(T), Dump(Back), 'written and read');
  DeleteFile(FileName);

  Book := TExcelBook.Create;
  Sheet := Book.AddSheet('Report');
  Sheet.PutTable(T, 3, 2);
  Sheet.SetText(1, 1, 'Report');
  Sheet.SetFormula(7, 3, '=SUM(C4:C6)', '#,##0');
  Sheet.SetNumber(8, 3, 0.25, '0%');
  Sheet.SetDate(9, 3, '2024-01-01');
  Sheet.SetBool(9, 4, False);
  Sheet.Freeze(3, 0);
  Sheet.Widths[2] := 20;
  Book.AddSheet('Übersicht');
  Book.Save(FileName);
  Book.Free;
  Book := TExcelBook.CreateFile(FileName);
  Sheet := Book[0];
  TestKit.CheckStr('SUM(C4:C6)', Sheet[7, 3].Formula, 'formula');
  TestKit.CheckStr('#,##0', Sheet[7, 3].Format, 'format of a formula');
  TestKit.CheckStr('0%', Sheet[8, 3].Format, 'percent');
  TestKit.CheckStr('2024-01-01', Sheet.CellText(9, 3), 'date');
  TestKit.CheckStr('False', Sheet.CellText(9, 4), 'truth value');
  TestKit.CheckNear(20, Sheet.Widths[2], 'width');
  TestKit.CheckStr('Übersicht', Book[1].Name, 'second sheet');
  Book.Free;
  DeleteFile(FileName);
end;

procedure TestOptions;
var
  Book: TExcelBook;
  Sheet: TExcelSheet;
  Options: TExcelOptions;
  T: TTable;
begin
  Book := TExcelBook.Create;
  Sheet := Book.AddSheet('x');
  Sheet.SetText(1, 1, 'code');
  Sheet.SetText(2, 1, '007');
  Sheet.SetText(3, 1, '-');
  Sheet.SetText(1, 2, 'day');
  Sheet.SetText(2, 2, '2024-01-05');
  Sheet.SetText(3, 2, '-');
  Options := ExcelX.ExcelOptions;
  Options.AsText := ['code'];
  Options.MissingWords := ['-'];
  Options.ParseDates := ['day'];
  T := ExcelX.ReadExcelSheet(Sheet, Options);
  TestKit.CheckStr('code'#31'text'#31'007'#31#10'day'#31'date'#31 +
    '2024-01-05'#31, Dump(T), 'options');
  Options.Names := ['a', 'b'];
  Options.AsText := nil;
  Options.ParseDates := nil;
  T := ExcelX.ReadExcelSheet(Sheet, Options);
  TestKit.CheckStr('a'#31'float'#31'7.0'#31#10'b'#31'text'#31 +
    '2024-01-05'#31, Dump(T), 'other names');
  Book.Free;
end;

procedure TestErrors;
var
  Book: TExcelBook;
  Damaged: TByteArray;
  Options: TExcelOptions;
  I: Integer;

  procedure Fails(Step: Integer; const Message: string);
  var
    Raised: string;
  begin
    Raised := '';
    try
      case Step of
        0: Book.SheetNamed('none');
        1: Book.AddSheet('a/b');
        2: Book.AddSheet('ONE');
        3: Book.SaveBytes;
        4: Book.AddSheet('two').SetText(0, 1, 'x');
        5: TExcelBook.CreateBytes(BytesOf('no workbook')).Free;
        6: TExcelBook.CreateBytes(BytesOf(#$D0#$CF#$11#$E0'....')).Free;
        7: ExcelX.ReadExcelSheet(Book[0], Options);
        8: Book[0].SetDate(1, 1, 'soon');
        9: Book[5].Free;
      end;
    except
      on E: EExcelError do
        Raised := E.Message;
    end;
    TestKit.CheckStr(Message, Raised, 'error ' + IntToStr(Step));
  end;

begin
  Book := TExcelBook.Create;
  Fails(3, 'a workbook has at least one sheet');
  Book.AddSheet('one');
  Fails(0, 'Worksheet named ''none'' not found');
  Fails(1, 'Invalid character / found in sheet title');
  Fails(2, 'there is a sheet ''ONE'' already');
  Fails(4, 'no cell in row 0 and column 1');
  Fails(5, 'not a workbook');
  Fails(6, 'an old .xls file or an encrypted workbook; save it as .xlsx ' +
    'without a password');
  Options := ExcelX.ExcelOptions;
  Options.UseColumns := 'C';
  Fails(7, 'the sheet ends in column A, before C');
  Fails(8, 'not a date: soon');
  Fails(9, 'Worksheet index 5 is invalid, 2 worksheets found');
  Book[0].SetText(1, 1, #1);
  try
    Book.SaveBytes;
    TestKit.Check(False, 'a control character is refused');
  except
    on E: EExcelError do
      TestKit.Check(True, 'a control character is refused');
  end;
  Book.Free;
  { damaged files raise an error and nothing else }
  for I := 1 to 60 do
  begin
    Damaged := BytesOf(BOOK_1);
    if Odd(I) then
      SetLength(Damaged, Length(Damaged) * I div 61)
    else
      Damaged[Length(Damaged) * I div 61] :=
        Damaged[Length(Damaged) * I div 61] xor $55;
    try
      TExcelBook.CreateBytes(Damaged).Free;
    except
      on E: EAccessViolation do
        TestKit.Check(False, 'damaged file ' + IntToStr(I));
      on E: Exception do ;
    end;
  end;
end;

begin
  TestReads;
  TestCells;
  TestNumbers;
  TestWrite;
  TestOptions;
  TestErrors;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
