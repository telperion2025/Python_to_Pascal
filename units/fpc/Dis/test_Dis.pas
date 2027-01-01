program test_Dis;

{ Console test runner for Dis. The answers in dis_goldens.inc are those of
  CPython 3.12 (src/dis_goldens.py). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, PyErrors, PyIO, Sys, Os, OsPath, Tempfile, Warnings,
  Opcode, PyCodes, Dis, TestKit;

{$I dis_goldens.inc}

{ without the addresses }
function Plain(const S: string): string;
var
  P, From: Integer;
begin
  Result := S;
  From := 1;
  repeat
    P := Pos(' at 0x', Result, From);
    if P = 0 then
      Exit;
    From := P + 6;
    while (From <= Length(Result)) and
      (Result[From] in ['0'..'9', 'a'..'f']) do
      Delete(Result, From, 1);
  until False;
end;

function NoneOr(V, None: Integer): string;
begin
  Result := '-';
  if V <> None then
    Result := IntToStr(V);
end;

function FieldsOf(const I: TInstruction): string;
var
  Arg, Value: string;
begin
  Arg := '-';
  if I.HasArg then
    Arg := IntToStr(I.Arg);
  Value := PyCodes.ConstRepr(I.ArgVal);
  Result := Plain(Format('%s %d %s %d %s %d %s,%s,%s,%s %s %s', [I.OpName,
    I.Op, Arg, I.Offset, NoneOr(I.StartsLine, NO_LINE), Ord(I.IsJumpTarget),
    NoneOr(I.Positions.Line, -1), NoneOr(I.Positions.EndLine, -1),
    NoneOr(I.Positions.Col, -1), NoneOr(I.Positions.EndCol, -1), Value,
    I.ArgRepr]));
end;

function FirstLineOf(const S: string): Integer;
begin
  Result := StrToInt(S);
  if Result = -1 then
    Result := NO_LINE;
end;

{ the code object with this name, in the first one inside of each }
function Inside(Code: TPyCode; const Name: string; Depth: Integer): TPyCode;
var
  C: TPyConst;
begin
  Result := Code;
  while Depth > 0 do
  begin
    for C in Result.Consts do
      if C.Kind = pcCode then
      begin
        Result := C.Code;
        Break;
      end;
    Dec(Depth);
  end;
  TestKit.CheckStr(Name, Result.Name, 'the code object');
end;

procedure TestPrograms;
var
  I: Integer;
  Output: TStringIO;
begin
  for I := 0 to High(PROGRAMS) do
  begin
    Output := TStringIO.Create;
    Dis.Disassemble(PROGRAMS[I, 0], Output, StrToInt(PROGRAMS[I, 1]),
      PROGRAMS[I, 2] = '1');
    TestKit.CheckStr(PROGRAMS[I, 3], Plain(Output.GetValue),
      'dis ' + Copy(PROGRAMS[I, 0], 1, 200));
    Output.Free;
  end;
end;

procedure TestInstructions;
var
  I, Depth: Integer;
  Code: TPyCode;
  Got: string;
  X: TInstruction;
begin
  Depth := 0;
  for I := 0 to High(INSTRUCTIONS) do
  begin
    { the rows of one program follow each other }
    if (I > 0) and (INSTRUCTIONS[I, 0] = INSTRUCTIONS[I - 1, 0]) then
      Inc(Depth)
    else
      Depth := 0;
    Code := Dis.TryCompile(INSTRUCTIONS[I, 0], 'dir/f.py');
    Got := '';
    for X in Dis.GetInstructions(Inside(Code, INSTRUCTIONS[I, 1], Depth),
      FirstLineOf(INSTRUCTIONS[I, 2]), INSTRUCTIONS[I, 3] = '1') do
      Got := Got + #10 + FieldsOf(X);
    TestKit.CheckStr(INSTRUCTIONS[I, 4], Copy(Got, 2, MaxInt),
      'instructions of ' + INSTRUCTIONS[I, 0]);
    Code.Free;
  end;
end;

function BytesOfHex(const S: string): RawByteString;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to Length(S) div 2 - 1 do
    Result := Result + AnsiChar(Chr(StrToInt('$' + Copy(S, 2 * I + 1, 2))));
end;

procedure TestRaw;
var
  I, K, L: Integer;
  Output: TStringIO;
  Got: string;
  Code: RawByteString;
begin
  for I := 0 to High(RAW) do
  begin
    Code := BytesOfHex(RAW[I, 0]);
    for K := 0 to 1 do
    begin
      Output := TStringIO.Create;
      try
        Dis.DisassembleBytes(Code, Output, K = 1);
        Got := Output.GetValue;
      except
        on E: EPyIndexError do
          Got := 'IndexError: ' + E.Message;
      end;
      TestKit.CheckStr(RAW[I, 1 + K], Got, 'the bytes ' + RAW[I, 0]);
      Output.Free;
    end;
    if Odd(Length(Code)) then
      Continue;
    Got := '';
    for L in Dis.FindLabels(Code) do
      Got := Got + ' ' + IntToStr(L);
    TestKit.CheckStr(RAW[I, 3], Copy(Got, 2, MaxInt),
      'the labels of ' + RAW[I, 0]);
  end;
end;

procedure TestCodes;
var
  I, Depth: Integer;
  Code, C: TPyCode;
  Got, Names: string;
  L: TLineStart;
  F: TImportFound;
  View: TBytecode;
begin
  Depth := 0;
  for I := 0 to High(CODES) do
  begin
    if (I > 0) and (CODES[I, 0] = CODES[I - 1, 0]) then
      Inc(Depth)
    else
      Depth := 0;
    Code := Dis.TryCompile(CODES[I, 0], 'dir/f.py');
    C := Inside(Code, CODES[I, 1], Depth);
    TestKit.CheckStr(CODES[I, 2], Plain(Dis.CodeInfo(C)),
      'code_info of ' + CODES[I, 0]);
    Got := '';
    for L in Dis.FindLineStarts(C) do
      Got := Got + Format(' %d:%d', [L.Offset, L.Line]);
    TestKit.CheckStr(CODES[I, 3], Copy(Got, 2, MaxInt),
      'the lines of ' + CODES[I, 0]);
    Got := '';
    for F in Dis.FindImports(C) do
    begin
      Names := StringReplace(PyCodes.ConstRepr(F.FromList), ' ', '',
        [rfReplaceAll]);
      Got := Got + ' ' + F.Name + '/' + PyCodes.ConstRepr(F.Level) + '/' +
        Names;
    end;
    TestKit.CheckStr(CODES[I, 4], Copy(Got, 2, MaxInt),
      'the imports of ' + CODES[I, 0]);
    TestKit.CheckStr(CODES[I, 5], string.Join(' ', Dis.FindStoreNames(C)),
      'the names that are stored in ' + CODES[I, 0]);
    View := TBytecode.Create(C, FirstLineOf(CODES[I, 7]),
      StrToInt(CODES[I, 6]));
    TestKit.CheckStr(CODES[I, 8], Plain(View.Text),
      'Bytecode of ' + CODES[I, 0]);
    TestKit.CheckStr(CODES[I, 2], Plain(View.Info), 'info()');
    TestKit.CheckInt(Length(Dis.GetInstructions(C)),
      Length(View.Instructions), 'iter()');
    View.Free;
    Code.Free;
  end;
end;

procedure TestRest;
var
  I: Integer;
  View: TBytecode;
  Output, Before: TStringIO;
  Kept: TTextIOBase;
  Name: string;
  F: file of Byte;
begin
  for I := 0 to High(FLAGS) do
    TestKit.CheckStr(FLAGS[I, 1],
      Dis.PrettyFlags(LongWord(StrToInt64(FLAGS[I, 0]))), 'pretty_flags');
  View := TBytecode.Create('a');
  TestKit.CheckStr('Bytecode(''a'')', View.ToString, 'repr()');
  TestKit.CheckStr(Dis.CodeInfo('a'), View.Info, 'info() of a source');
  View.Free;
  Output := TStringIO.Create;
  Dis.DisFile('-', 'x = "'#$C3#$A9'"', Output);
  TestKit.CheckBool(True, Pos('(''é'')', Output.GetValue) > 0,
    'a program in the input');
  Output.Free;
  Name := Tempfile.Mkdtemp;
  AssignFile(F, Name + '/a.py');
  Rewrite(F);
  BlockWrite(F, PChar('b = 1')^, 5);
  CloseFile(F);
  { without a file the text goes to sys.stdout }
  Before := TStringIO.Create;
  Kept := Sys.SysStdout;
  Sys.SysStdout := Before;
  Dis.DisFile(Name + '/a.py');
  Dis.ShowCode('a');
  Sys.SysStdout := Kept;
  TestKit.CheckBool(True, Pos('0 (b)', Before.GetValue) > 0,
    'a program in a file');
  TestKit.CheckBool(True, Pos('Name:  ', Before.GetValue) > 0,
    'show_code');
  Before.Free;
  Os.OsRemove(Name + '/a.py');
  Os.OsRmdir(Name);
end;

begin
  Warnings.DefaultWarnings.SimpleFilter(waIgnore);
  TestPrograms;
  TestInstructions;
  TestRaw;
  TestCodes;
  TestRest;
  Halt(TestKit.TestFinish);
end.
