program test_PyCompiler;

{ Console test runner for PyCompiler with PyNodes, SymTables, FlowGraph and
  PyCodes. The answers in the three files of goldens are those of CPython 3.12
  (src/compiler_goldens.py): the programs are written by hand or come from its
  standard library. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, Math, PyTypes, PyErrors, Ast, Code, Codecs, PyCodes,
  PyNodes,  SymTables, PyCompiler, Warnings, TestKit;

{$I compiler_goldens.inc}
{$I codes_goldens.inc}
{$I symtables_goldens.inc}

function Hex(const S: RawByteString): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    Result := Result + LowerCase(IntToHex(Ord(S[I]), 2));
end;

function DoubleHex(V: Double): string;
var
  Q: QWord absolute V;
begin
  Result := LowerCase(IntToHex(Q, 16));
end;

function ConstText(const C: TPyConst): string;
var
  List: TStringList;
  I: Integer;
begin
  Result := '';
  case C.Kind of
    pcNone:
      Result := 'None';
    pcEllipsis:
      Result := '...';
    pcBool:
      Result := BoolToStr(C.Bool, 'True', 'False');
    pcInt:
      Result := 'i' + C.Text;
    pcFloat:
      if Math.IsNan(C.Num) then
        Result := 'nan'
      else
        Result := 'f' + DoubleHex(C.Num);
    pcComplex:
      Result := 'j' + DoubleHex(C.Num) + DoubleHex(C.Imag);
    pcStr:
      Result := 's' + Hex(C.Text);
    pcBytes:
      Result := 'b' + Hex(C.Text);
    pcCode:
      Result := 'code:' + C.Code.QualName;
    pcTuple, pcFrozenSet:
      begin
        List := TStringList.Create;
        try
          List.UseLocale := False;
          List.CaseSensitive := True;
          for I := 0 to High(C.Items) do
            List.Add(ConstText(C.Items[I]));
          if C.Kind = pcFrozenSet then
          begin
            List.Sort;
            Result := 'F';
          end;
          Result := Result + '(';
          for I := 0 to List.Count - 1 do
            Result := Result + List[I] + ',';
          Result := Result + ')';
        finally
          List.Free;
        end;
      end;
  end;
end;

procedure Dump(C: TPyCode; var Text: string);

  procedure Line(const Name, Value: string);
  begin
    if Value <> '' then
      Text := Text + #10 + Name + ' ' + Value;
  end;

  function Listed(const A: TStringArray): string;
  var
    S: string;
  begin
    Result := '';
    for S in A do
      Result := Result + S + ' ';
  end;

var
  Consts: string;
  I: Integer;
begin
  if Text <> '' then
    Text := Text + #10;
  Text := Text + Format('= %s %s %d %d %d %d %d %d %d', [C.Name, C.QualName,
    C.Flags, C.ArgCount, C.PosOnlyArgCount, C.KwOnlyArgCount, C.NLocals,
    C.StackSize, C.FirstLineNo]);
  Line('code', Hex(C.Code));
  Line('line', Hex(C.LineTable));
  Line('exc', Hex(C.ExceptionTable));
  Line('names', Listed(C.Names));
  Line('var', Listed(C.VarNames));
  Line('cell', Listed(C.CellVars));
  Line('free', Listed(C.FreeVars));
  Consts := '';
  for I := 0 to High(C.Consts) do
    Consts := Consts + ConstText(C.Consts[I]) + ' ';
  Line('const', Consts);
  for I := 0 to High(C.Consts) do
    if C.Consts[I].Kind = pcCode then
      Dump(C.Consts[I].Code, Text);
end;

{ Options is "mode flags optimize" }
function Compiled(const Source, Options: string): TPyCode;
var
  Parts: TStringArray;
begin
  Parts := Options.Split([' ']);
  Result := PyCompiler.CompileCode(Source, '<c>', Parts[0],
    StrToInt(Parts[1]), StrToInt(Parts[2]));
end;

procedure TestCodes;
var
  I: Integer;
  C: TPyCode;
  Text: string;
begin
  for I := 0 to High(CODES) do
  begin
    Text := '';
    try
      C := Compiled(CODES[I, 0], CODES[I, 1]);
      try
        Dump(C, Text);
      finally
        C.Free;
      end;
    except
      on E: Exception do
        Text := E.ClassName + ': ' + E.Message;
    end;
    TestKit.CheckStr(CODES[I, 2], Text, CODES[I, 1] + ': ' + CODES[I, 0]);
  end;
end;

{ -1 stands for None }
function Place(const Numbers: array of Integer): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Numbers) do
  begin
    if I > 0 then
      Result := Result + ':';
    if Numbers[I] < 0 then
      Result := Result + '-'
    else
      Result := Result + IntToStr(Numbers[I]);
  end;
end;

procedure TestPlaces;
var
  I: Integer;
  C: TPyCode;
  L: TCodeLine;
  P: TCodePosition;
  K: TPyConst;
  Text, What: string;
begin
  for I := 0 to High(PLACES) do
  begin
    What := PLACES[I, 0];
    C := Compiled(What, PLACES[I, 1]);
    try
      Text := '';
      for L in C.Lines do
      begin
        Text := Text + ' ' + Place([L.StartOffset, L.EndOffset, L.Line]);
        TestKit.CheckInt(L.Line, C.LineOf(L.StartOffset), 'a line: ' + What);
      end;
      TestKit.CheckStr(PLACES[I, 2], Copy(Text, 2, MaxInt),
        'co_lines: ' + What);
      Text := '';
      for P in C.Positions do
        Text := Text + ' ' + Place([P.Line, P.EndLine, P.Col, P.EndCol]);
      TestKit.CheckStr(PLACES[I, 3], Copy(Text, 2, MaxInt),
        'co_positions: ' + What);
      Text := '';
      for K in C.Consts do
        if not (K.Kind in [pcCode, pcFrozenSet]) then
          Text := Text + ' ' + PyCodes.ConstRepr(K);
      TestKit.CheckStr(PLACES[I, 4], Copy(Text, 2, MaxInt),
        'repr: ' + What);
    finally
      C.Free;
    end;
  end;
end;

procedure TestEqual;
var
  I: Integer;
  A, B: TPyCode;
begin
  for I := 0 to High(PAIRS) do
  begin
    A := Compiled(PAIRS[I, 0], 'exec 0 0');
    B := Compiled(PAIRS[I, 1], 'exec 0 0');
    try
      TestKit.CheckStr(PAIRS[I, 2], BoolToStr(A.Equals(B), 'True', 'False'),
        PAIRS[I, 0] + ' == ' + PAIRS[I, 1]);
      TestKit.CheckBool(False, A.Equals(nil), 'a code and nothing');
    finally
      A.Free;
      B.Free;
    end;
  end;
end;

procedure TableText(T: TSymbolBlock; Depth: Integer; var Text: string);
var
  I: Integer;
begin
  if Text <> '' then
    Text := Text + #10;
  Text := Text + StringOfChar('.', Depth) + Format('%s %d %d %d (%s)',
    [T.Name, Ord(T.BlockType), Ord(T.Nested), T.LineNo,
    string.Join(' ', T.VarNames)]);
  for I := 0 to T.Symbols.Used - 1 do
    if not T.Symbols.Gone(I) then
      Text := Text + Format(' %s=%x', [T.Symbols.Names[I],
        T.Symbols.Values[I]]);
  for I := 0 to High(T.Children) do
    TableText(T.Children[I], Depth + 1, Text);
end;

procedure TestTables;
var
  I: Integer;
  Checked: TCodeObject;
  Tree: TSyntaxTree;
  Table: TSymbolTable;
  Text: string;
begin
  for I := 0 to High(TABLES) do
  begin
    Text := '';
    Checked := Code.CompileSource(TABLES[I, 0], '<c>', 'exec');
    Tree := TSyntaxTree.Create(Checked.Tree);
    Table := TSymbolTable.Create(Tree,
      (Checked.Flags and CO_FUTURE_ANNOTATIONS) <> 0);
    try
      TableText(Table.Top, 0, Text);
      TestKit.CheckStr(TABLES[I, 1], Text, 'symbols: ' + TABLES[I, 0]);
    finally
      Table.Free;
      Tree.Free;
      Checked.Free;
    end;
  end;
end;

{ sources as bytes, in the encoding that they name }
procedure TestSources;
var
  I, K: Integer;
  Source: RawByteString;
  Got: string;
  C: TPyCode;
begin
  for I := 0 to High(SOURCES) do
  begin
    Source := '';
    for K := 0 to Length(SOURCES[I, 0]) div 2 - 1 do
      Source := Source +
        AnsiChar(Chr(StrToInt('$' + Copy(SOURCES[I, 0], 2 * K + 1, 2))));
    try
      C := PyCompiler.CompileBytes(Source, '<c>');
      Got := 'ok ' + PyCodes.ConstRepr(PyCodes.ConstTuple(C.Consts));
      C.Free;
    except
      on E: ESyntaxError do
        Got := Format('%s %s %d %d %s %d %d', [Copy(E.ClassName, 2, MaxInt),
          Hex(E.Msg), E.Lineno, E.Offset, Hex(E.SourceText), E.EndLineno,
          E.EndOffset]);
      on E: ECodecsUnicodeDecodeError do
        Got := 'UnicodeDecodeError ' + Hex(E.Message);
    end;
    TestKit.CheckStr(SOURCES[I, 1], Got, 'the bytes ' + SOURCES[I, 0]);
  end;
end;

procedure TestErrors;

  procedure Refused(const Source, Want: string);
  var
    Text: string;
  begin
    Text := '';
    try
      PyCompiler.CompileCode(Source, '<c>', 'exec').Free;
    except
      on E: ESyntaxError do
        Text := E.Msg;
    end;
    TestKit.CheckStr(Want, Text, Source);
  end;

begin
  Refused('return', '''return'' outside function');
  Refused('def f(a, a): pass',
    'duplicate argument ''a'' in function definition');
  Refused('a b', 'invalid syntax');
  Refused('def f():'#10' a = 1'#10' global a',
    'name ''a'' is assigned to before global declaration');
end;

begin
  Warnings.DefaultWarnings.SimpleFilter(waIgnore);
  TestCodes;
  TestPlaces;
  TestEqual;
  TestTables;
  TestSources;
  TestErrors;
  Halt(TestKit.TestFinish);
end.
