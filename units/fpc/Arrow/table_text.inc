{ A table as text, as `dump` in src/arrow_goldens.py writes it: the number of
  rows, then a line for each column. For the tests of Arrow, Parquet and
  DeltaLake. }

const
  cSep = #31;

function ColumnText(const C: TTableColumn; Count: Integer): string;
const
  cNames: array[TTableColumnKind] of string = ('float', 'text', 'int',
    'bool', 'date', 'duration', 'category');
var
  R: Integer;
  Cell: string;
begin
  Result := 'column' + cSep + C.Name + cSep + cNames[C.Kind];
  if C.Kind = tckCategory then
  begin
    if C.Ordered then
      Result := 'column' + cSep + C.Name + cSep + 'ordered';
    Result := Result + cSep + string.Join('|', C.Categories);
  end;
  for R := 0 to Count - 1 do
  begin
    Cell := '~';
    case C.Kind of
      tckFloat:
        if not Tables.TableIsNaN(C.Data[R]) then
          Cell := LowerCase(Json.PythonFloatRepr(C.Data[R])).Replace(
            'infinity', 'inf');
      tckString:
        if (C.Null = nil) or not C.Null[R] then
          Cell := C.Text[R];
    else
      if C.Ints[R] <> cTableMissing then
        if C.Kind = tckCategory then
          Cell := C.Categories[C.Ints[R]]
        else
          Cell := IntToStr(C.Ints[R]);
    end;
    Result := Result + cSep + Cell;
  end;
end;

procedure CheckTable(const T: TTable; const Expected, What: string);
var
  Lines: TStringArray;
  C: Integer;
begin
  Lines := Expected.Split([#10]);
  TestKit.CheckInt(StrToInt(Lines[0]), T.RowCount, What + ', rows');
  TestKit.CheckInt(High(Lines), Length(T.Columns), What + ', columns');
  for C := 0 to High(T.Columns) do
    if C < High(Lines) then
      TestKit.CheckStr(Lines[C + 1], ColumnText(T.Columns[C], T.RowCount),
        What);
end;
