program test_StatFiles;

{ Tests of the unit StatFiles against pyreadstat: files that it and pandas
  wrote, and what pyreadstat reads from them. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyTypes, Base64X, GzipX, HashLib, Json, Tables, StatFiles,
  TestKit;

const
  cSep = #31;

var
  FileTitle: string;
  FileData: TByteArray;

procedure OpenFile(const Title, Packed_: string);
begin
  FileTitle := Title;
  FileData := GzipX.GzipDecompressBytes(Base64X.B64Decode(Packed_));
end;

function Dump(const T: TTable; const Meta: TStatMeta): string;
var
  C, R, I, S: Integer;
  Column: TStatColumn;
  Cells: string;
begin
  Result := 'file' + cSep + Meta.FileLabel + cSep + Meta.TableName + cSep +
    IntToStr(T.RowCount);
  for C := 0 to High(T.Columns) do
  begin
    Column := Meta.Columns[C];
    Result := Result + #10'column' + cSep + T.Columns[C].Name + cSep +
      Column.Caption + cSep + Column.Format + cSep + Column.Measure +
      #10'labels';
    for S := 0 to High(Meta.LabelSets) do
      if (Column.LabelSet <> '') and
        (Meta.LabelSets[S].Name = Column.LabelSet) then
        for I := 0 to High(Meta.LabelSets[S].Items) do
          with Meta.LabelSets[S].Items[I] do
            if IsText then
              Result := Result + cSep + Text + '=' + Caption
            else
              Result := Result + cSep + Json.PythonFloatRepr(Number) + '=' +
                Caption;
    Cells := '';
    for R := 0 to T.RowCount - 1 do
      if Tables.TableIsMissing(T, R, T.Columns[C].Name) then
        Cells := Cells + cSep + '~'
      else
        case T.Columns[C].Kind of
          tckString: Cells := Cells + cSep + T.Columns[C].Text[R];
          tckFloat: Cells := Cells + cSep +
            Json.PythonFloatRepr(T.Columns[C].Data[R]);
        else
          Cells := Cells + cSep + IntToStr(T.Columns[C].Ints[R]);
        end;
    Result := Result + #10'cells' + Cells;
  end;
end;

function Md5Of(const S: string): string;
var
  Bytes: TByteArray;
begin
  Bytes := nil;
  SetLength(Bytes, Length(S));
  Move(S[1], Bytes[0], Length(S));
  Result := HashLib.Md5(Bytes).HexDigest;
end;

procedure CheckText(const Expected, Actual, What: string);
var
  A, B: TStringArray;
  I: Integer;
begin
  if Copy(Expected, 1, 4) = 'md5 ' then
  begin
    TestKit.CheckStr(Copy(Expected, 5, 32), Md5Of(Actual), What);
    Exit;
  end;
  A := Expected.Split([#10]);
  B := Actual.Split([#10]);
  TestKit.CheckInt(Length(A), Length(B), What + ', lines');
  for I := 0 to High(A) do
    if I <= High(B) then
      TestKit.CheckStr(A[I], B[I], What + ', line ' + IntToStr(I + 1));
end;

{ the options are written as Python's keywords }
procedure CheckFile(const Names, Expected: string);
var
  Options: TStatOptions;
  Meta: TStatMeta;
  T: TTable;
  Part, Key, Value: string;
begin
  Options := StatFiles.StatOptions;
  for Part in Names.Replace(', ', ',').Split([' ']) do
  begin
    Key := Part.Split(['='])[0];
    Value := Copy(Part, Length(Key) + 2, MaxInt);
    if Key = 'row_offset' then
      Options.SkipRows := StrToInt(Value)
    else if Key = 'row_limit' then
      Options.MaxRows := StrToInt(Value)
    else if Key = 'usecols' then
      Options.Columns := Copy(Value, 2, Length(Value) - 2).Split([','])
    else if Key = 'disable_datetime_conversion' then
      Options.PlainDates := True
    else if Key = 'user_missing' then
      Options.KeepUserMissing := True
    else if Key <> '' then
      TestKit.Check(False, 'unknown option ' + Key);
  end;
  try
    T := StatFiles.ReadStatBytes(FileData, Meta, Options);
    CheckText(Expected, Dump(T, Meta), FileTitle + ' ' + Names);
  except
    on E: Exception do
      TestKit.Check(False, FileTitle + ' ' + Names + ': ' + E.ClassName +
        ' ' + E.Message);
  end;
end;

procedure CheckLabels(const Expected: string);
var
  Meta: TStatMeta;
  T: TTable;
  C, R, I: Integer;
  Text: string;
begin
  T := StatFiles.SetValueLabels(StatFiles.ReadStatBytes(FileData, Meta,
    StatFiles.StatOptions), Meta);
  Text := '';
  for C := 0 to High(T.Columns) do
    if T.Columns[C].Kind = tckCategory then
    begin
      if Text <> '' then
        Text := Text + #10;
      Text := Text + T.Columns[C].Name;
      for I := 0 to High(T.Columns[C].Categories) do
        Text := Text + cSep + T.Columns[C].Categories[I];
      Text := Text + cSep + 'cells';
      for R := 0 to T.RowCount - 1 do
        if Tables.TableIsMissing(T, R, T.Columns[C].Name) then
          Text := Text + cSep + '~'
        else
          Text := Text + cSep +
            Tables.TableCellText(T, R, T.Columns[C].Name);
    end;
  CheckText(Expected, Text, FileTitle + ' with labels');
end;

{ files that are cut short or damaged give an error, never a crash }
procedure CheckDamage;
var
  Whole: TByteArray;
  I, Good, Refused: Integer;
  Meta: TStatMeta;
  Seed: LongWord;

  function Next(Limit: Integer): Integer;
  begin
    Seed := LongWord((QWord(Seed) * 1103515245 + 12345) and $7FFFFFFF);
    Result := (Seed shr 8) mod LongWord(Limit);
  end;

  procedure Try_;
  begin
    try
      StatFiles.ReadStatBytes(FileData, Meta, StatFiles.StatOptions);
      Inc(Good);
    except
      on EStatFile do
        Inc(Refused);
    end;
  end;

begin
  Whole := FileData;
  Good := 0;
  Refused := 0;
  Seed := Length(Whole);
  for I := 1 to 40 do
  begin
    FileData := Copy(Whole, 0, Next(Length(Whole)));
    Try_;
    FileData := Copy(Whole, 0, Length(Whole));
    FileData[Next(Length(FileData))] := Next(256);
    { most of a SAS file is empty: aim at the start of a page, too }
    if Length(FileData) > 1024 then
      FileData[Next(1024)] := Next(256);
    Try_;
  end;
  FileData := Whole;
  TestKit.CheckInt(80, Good + Refused, FileTitle + ' damaged');
  TestKit.Check(Refused >= 20, FileTitle + ' cut short');
end;

{ The sum at the end of a zlib block is wrong; the rest is whole.
  pyreadstat 1.3.9 refuses such a file with this message. }
procedure CheckSum;
var
  Meta: TStatMeta;
begin
  { one block, then the trailer of 48 bytes }
  FileData[High(FileData) - 48] := FileData[High(FileData) - 48] xor 1;
  try
    StatFiles.ReadStatBytes(FileData, Meta, StatFiles.StatOptions);
    TestKit.Check(False, 'no error for a wrong sum');
  except
    on E: EStatFile do
      TestKit.CheckStr('Invalid file, or file has unsupported features',
        E.Message, 'a wrong sum');
  end;
  FileData[High(FileData) - 48] := FileData[High(FileData) - 48] xor 1;
end;

{$I statfiles_goldens.inc}

procedure TestSmall;
var
  Meta: TStatMeta;
  T: TTable;
  Data: TByteArray;
begin
  Meta := Default(TStatMeta);
  SetLength(Meta.Columns, 2);
  Meta.Columns[0].Name := 'a';
  Meta.Columns[0].Caption := 'how many';
  Meta.Columns[0].LabelSet := 'yes';
  Meta.Columns[1].Name := 'b';
  Meta.Columns[1].LabelSet := 'yes';
  SetLength(Meta.LabelSets, 1);
  Meta.LabelSets[0].Name := 'yes';
  SetLength(Meta.LabelSets[0].Items, 2);
  Meta.LabelSets[0].Items[0].Number := 1;
  Meta.LabelSets[0].Items[0].Caption := 'Yes';
  Meta.LabelSets[0].Items[1].IsText := True;
  Meta.LabelSets[0].Items[1].Text := 'n';
  Meta.LabelSets[0].Items[1].Caption := 'No';
  TestKit.CheckStr('Yes', StatFiles.ValueLabel(Meta, 'a', 1), 'number');
  TestKit.CheckStr('', StatFiles.ValueLabel(Meta, 'a', 2), 'no label');
  TestKit.CheckStr('No', StatFiles.ValueLabel(Meta, 'b', 'n'), 'text');
  TestKit.CheckStr('', StatFiles.ValueLabel(Meta, 'c', 'n'), 'no column');
  TestKit.CheckInt(1, StatFiles.FindColumn(Meta, 'b'), 'FindColumn');
  T := Tables.TableCreate;
  Tables.TableAddColumn(T, 'a', [1, 2, 1]);
  Tables.TableAddStringColumn(T, 'c', ['n', 'y', 'n']);
  T := StatFiles.SetValueLabels(T, Meta);
  TestKit.CheckStr('2.0', Tables.TableCellText(T, 1, 'a'), 'unlabelled');
  TestKit.Check(T.Columns[1].Kind = tckString, 'no labels, no category');
  StatFiles.UseColumnLabels(T, Meta);
  TestKit.CheckStr('how many', T.Columns[0].Name, 'column label');
  TestKit.CheckStr('c', T.Columns[1].Name, 'no column label');
  Data := nil;
  SetLength(Data, 300);
  FillChar(Data[0], 300, 65);
  try
    StatFiles.ReadStatBytes(Data, Meta, StatFiles.StatOptions);
    TestKit.Check(False, 'no error for another file');
  except
    on E: EStatFile do
      TestKit.CheckStr('Invalid file, or file has unsupported features',
        E.Message, 'another file');
  end;
  try
    StatFiles.ReadSas('no such file.sas7bdat', Meta);
    TestKit.Check(False, 'no error for a missing file');
  except
    on EFOpenError do
      TestKit.Check(True, 'a missing file');
  end;
end;

begin
  AllFiles;
  TestSmall;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
