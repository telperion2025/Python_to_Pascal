program test_Traceback;

{ Console test runner for Traceback. The steps in traceback_goldens.inc ran
  in real CPython 3.12 first; src/traceback_goldens.py explains them. The
  stacks of a running program are tested with tracedemo.pas, which this test
  compiles with debug information; that part is left out if there is no
  compiler in the search path. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX} cthreads, {$ENDIF} SysUtils, Classes, Process, PyTypes,
  PyErrors, PyIO, Json, StringX, Ast, TestKit, ServerKit, LineCache,
  Traceback;

{$I traceback_goldens.inc}

var
  Dir: string;
  Exc: TExcValue = nil;
  BuiltinNames: TStringArray;

function Full(const Name: string): string;
begin
  Result := StringReplace(Name, '<dir>', Dir, [rfReplaceAll]);
end;

procedure RemoveTree(const Name: string);
var
  R: TSearchRec;
begin
  if FindFirst(Name + '/*', faAnyFile, R) = 0 then
  begin
    repeat
      if (R.Name = '.') or (R.Name = '..') then
        Continue;
      if (R.Attr and faDirectory) <> 0 then
        RemoveTree(Name + '/' + R.Name)
      else
        DeleteFile(Name + '/' + R.Name);
    until FindNext(R) <> 0;
    FindClose(R);
  end;
  RemoveDir(Name);
end;

procedure WriteFile(const Name, Content: string);
var
  F: File;
begin
  Assign(F, Name);
  Rewrite(F, 1);
  if Content <> '' then
    BlockWrite(F, Content[1], Length(Content));
  Close(F);
end;

procedure NewDir;
begin
  if Dir <> '' then
    RemoveTree(Dir);
  Dir := StringReplace(GetTempFileName('', 'trace'), '\', '/',
    [rfReplaceAll]);
  DeleteFile(Dir);
  CreateDir(Dir);
  ClearCache;
end;

{ ---- exceptions from JSON ---- }

{ null if the key is missing }
function Get(const V: TJsonValue; const Key: string): TJsonValue;
var
  I: Integer;
begin
  Result := JsonNull;
  for I := 0 to High(V.Keys) do
    if V.Keys[I] = Key then
      Result := V.Values[I];
end;

function Num(const V: TJsonValue): Integer;
begin
  if V.Kind = jkNumber then
    Result := V.IntValue
  else
    Result := NoLine;
end;

function Texts(const V: TJsonValue): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V.Items));
  for I := 0 to High(Result) do
    Result[I] := V.Items[I].StringValue;
end;

function FrameOf(const V: TJsonValue): TFrameSummary;
var
  I: Integer;
begin
  Result := FrameSummary(Full(V.Items[0].StringValue), Num(V.Items[1]),
    V.Items[2].StringValue, False);
  Result.EndLineNo := Num(V.Items[3]);
  Result.ColNo := Num(V.Items[4]);
  Result.EndColNo := Num(V.Items[5]);
  Result.LocalNames := Copy(V.Items[6].Keys);
  SetLength(Result.LocalValues, Length(Result.LocalNames));
  for I := 0 to High(Result.LocalNames) do
    Result.LocalValues[I] := V.Items[6].Values[I].StringValue;
end;

function StackOf(const V: TJsonValue): TStackSummary;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V.Items));
  for I := 0 to High(Result) do
    Result[I] := FrameOf(V.Items[I]);
end;

function IsTrue(const V: TJsonValue): Boolean;
begin
  Result := (V.Kind = jkBool) and V.BoolValue;
end;

function ExcOf(const Text: string): TExcValue;
var
  Data, D, H: TJsonValue;
  All: TExcValueArray;
  I, J: Integer;
begin
  Data := JsonParse(Text);
  All := nil;
  SetLength(All, Length(Data.Items));
  All[0] := TExcValue.Create;
  for I := 1 to High(All) do
    All[I] := All[0].Another('');
  for I := 0 to High(All) do
  begin
    D := Data.Items[I];
    All[I].TypeName := Get(D, 'type').StringValue;
    All[I].Text := Get(D, 'text').StringValue;
    All[I].Stack := StackOf(Get(D, 'stack'));
    H := Get(D, 'cause');
    if H.Kind = jkNumber then
      All[I].Cause := All[Num(H)];
    H := Get(D, 'context');
    if H.Kind = jkNumber then
      All[I].Context := All[Num(H)];
    All[I].SuppressContext := IsTrue(Get(D, 'suppress'));
    All[I].Notes := Texts(Get(D, 'notes'));
    All[I].NotesRepr := Get(D, 'notes_repr').StringValue;
    H := Get(D, 'group');
    if H.Kind = jkArray then
    begin
      All[I].IsGroup := True;
      SetLength(All[I].Exceptions, Length(H.Items));
      for J := 0 to High(H.Items) do
        All[I].Exceptions[J] := All[Num(H.Items[J])];
    end;
    H := Get(D, 'syntax');
    if H.Kind = jkArray then
    begin
      All[I].IsSyntaxError := True;
      All[I].FileName := H.Items[0].StringValue;
      All[I].LineNo := Num(H.Items[1]);
      All[I].EndLineNo := Num(H.Items[2]);
      All[I].Offset := Num(H.Items[3]);
      All[I].EndOffset := Num(H.Items[4]);
      All[I].HasSource := H.Items[5].Kind = jkString;
      All[I].Source := H.Items[5].StringValue;
      All[I].Msg := H.Items[6].StringValue;
    end;
    H := Get(D, 'hint');
    if H.Kind = jkObject then
    begin
      All[I].WrongName := Get(H, 'wrong').StringValue;
      All[I].Candidates := Texts(Get(H, 'names'));
      case Get(H, 'kind').StringValue of
        'import': All[I].Suggestion := skImport;
        'attribute': All[I].Suggestion := skAttribute;
      else
        All[I].Suggestion := skName;
        All[I].SelfHasName := IsTrue(Get(H, 'self'));
        All[I].IsModule := IsTrue(Get(H, 'module'));
        All[I].Candidates := Concat(All[I].Candidates, BuiltinNames);
      end;
    end;
  end;
  Result := All[0];
end;

{ ---- the steps ---- }

function Join(const A: TStringArray): string;
var
  S: string;
begin
  Result := '';
  for S in A do
    Result := Result + S;
end;

function NumText(N: Integer): string;
begin
  if N = NoLine then
    Result := 'None'
  else
    Result := IntToStr(N);
end;

function DoFormat(const A: TStringArray): string;
var
  Options: TTracebackOptions;
  Te: TTracebackException;
  Chain: Boolean;
  Opt, Name: string;
  Value: Integer;
begin
  if A = nil then
    Exit(Join(FormatException(Exc)));
  Options := DefaultOptions;
  Chain := True;
  for Opt in A do
  begin
    Name := Copy(Opt, 1, Pos('=', Opt) - 1);
    Value := StrToInt(Copy(Opt, Pos('=', Opt) + 1, MaxInt));
    case Name of
      'chain': Chain := Value <> 0;
      'limit': Options.Limit := Value;
      'capture_locals': Options.CaptureLocals := Value <> 0;
      'lookup_lines': Options.LookupLines := Value <> 0;
      'compact': Options.Compact := Value <> 0;
      'max_group_width': Options.MaxGroupWidth := Value;
      'max_group_depth': Options.MaxGroupDepth := Value;
    end;
  end;
  Te := TTracebackException.Create(Exc, Options);
  try
    Result := Join(Te.Format(Chain));
  finally
    Te.Free;
  end;
end;

function DoTe: string;
var
  Te: TTracebackException;
  Count: Integer;
begin
  Te := TTracebackException.Create(Exc);
  try
    Count := -1;
    if Te.IsGroup then
      Count := Te.ExceptionCount;
    Result := Te.Str + '/' + KitBool(Te.SuppressContext) + '/' +
      KitBool(Te.Cause <> nil) + '/' + KitBool(Te.Context <> nil) + '/' +
      IntToStr(Length(Te.Stack)) + '/' + IntToStr(Count);
    if Exc.IsSyntaxError then
      Result := Result + '/' + Te.FileName + '/' + NumText(Te.LineNo) + '/' +
        NumText(Te.EndLineNo) + '/' + Te.Text + '/' + NumText(Te.Offset) +
        '/' + NumText(Te.EndOffset) + '/' + Te.Msg;
  finally
    Te.Free;
  end;
end;

function DoEq(const A, B: string): string;
var
  E1, E2: TExcValue;
  T1, T2: TTracebackException;
begin
  E1 := ExcOf(A);
  E2 := ExcOf(B);
  T1 := TTracebackException.Create(E1);
  T2 := TTracebackException.Create(E2);
  Result := KitBool(T1.SameAs(T2));
  T1.Free;
  T2.Free;
  E1.Free;
  E2.Free;
end;

function DoFrame(const A: TStringArray): string;
var
  Stack: TStackSummary;
  I, J: Integer;
begin
  Stack := nil;
  SetLength(Stack, Length(A));
  for I := 0 to High(A) do
    Stack[I] := FrameOf(JsonParse(A[I]));
  Result := '';
  for I := 0 to High(A) do
    Result := Result + FrameRepr(Stack[I]) + ' ' +
      PythonReprStr(FrameLine(Stack[I])) + #10;
  for I := 0 to High(A) do
    for J := 0 to High(A) do
      Result := Result + KitBool(SameFrame(Stack[I], Stack[J])) + #10;
  for I := 0 to High(FormatList(Stack)) do
    Result := Result + FormatList(Stack)[I] + #10;
  SetLength(Result, Length(Result) - 1);
end;

function DoStep(const Verb: string; const A: TStringArray): string;
var
  First, Last: Integer;
begin
  Result := '';
  case Verb of
    '':
      begin
        FreeAndNil(Exc);
        NewDir;
      end;
    'builtins': BuiltinNames := A;
    'file': WriteFile(Dir + '/' + A[0], KitArg(A, 1));
    'exc':
      begin
        FreeAndNil(Exc);
        Exc := ExcOf(A[0]);
        Result := Copy(Exc.TypeName, LastDelimiter('.', Exc.TypeName) + 1,
          MaxInt);
      end;
    'format': Result := DoFormat(A);
    'list': Result := KitStrList(FormatException(Exc));
    'only': Result := KitStrList(FormatExceptionOnly(Exc));
    'te': Result := DoTe;
    'tb': Result := Join(FormatList(StackExtract(Exc.Stack,
      StrToInt(KitArg(A, 0, IntToStr(NoLimit))))));
    'limit': TracebackLimit := StrToInt(KitArg(A, 0, IntToStr(NoLimit)));
    'eq': Result := DoEq(A[0], A[1]);
    'frame': Result := DoFrame(A);
    'lev': Result := IntToStr(LevenshteinDistance(A[0], A[1],
      StrToInt(A[2])));
    'anchors':
      if CaretAnchors(KitArg(A, 0), First, Last) then
        Result := IntToStr(First) + ' ' + IntToStr(Last)
      else
        Result := 'None';
    'width': Result := IntToStr(DisplayWidth(A[0], StrToInt(A[1])));
  else
    Result := 'unknown verb';
  end;
  Result := StringReplace(Result, Dir, '<dir>', [rfReplaceAll]);
end;

{ ---- the rest, which has no counterpart in Python ---- }

function OnlyB(const Frame: TFrameSummary; out Text: string): Boolean;
begin
  Text := Frame.Name + '!'#10;
  Result := Frame.Name <> 'a';
end;

procedure TestFormatter;
var
  Stack: TStackSummary;
  I: Integer;
begin
  Stack := nil;
  SetLength(Stack, 7);
  for I := 0 to 6 do
    Stack[I] := FrameSummary('f', 1, 'b', 'line');
  Stack[0].Name := 'a';
  Stack[4].Name := 'a';
  CheckStr('b!'#10'b!'#10'b!'#10'  [Previous line repeated 2 more times]'#10,
    Join(FormatList(Stack, @OnlyB)), 'a formatter');
end;

procedure TestOutput;
var
  Dest: TStringIO;
  Value: TExcValue;
begin
  Dest := TStringIO.Create;
  Value := TExcValue.Create('ValueError', 'v');
  try
    Value.Stack := StackOf(JsonParse('[["f",3,"g",null,null,null,{}]]'));
    PrintList(Value.Stack, Dest);
    PrintException(Value, NoLimit, Dest);
    CheckStr('  File "f", line 3, in g'#10 +
      'Traceback (most recent call last):'#10'  File "f", line 3, in g'#10 +
      'ValueError: v'#10, Dest.GetValue, 'printing to a file');
    try
      PrintLast(NoLimit, Dest);
      Check(False, 'print_last without an exception');
    except
      on E: EPyValueError do
        CheckStr('no last exception', E.Message, 'print_last');
    end;
    LastExc := Value;
    Dest.Truncate(0);
    Dest.Seek(0);
    PrintLast(0, Dest);
    LastExc := nil;
    CheckStr('ValueError: v'#10, Dest.GetValue, 'print_last with a limit');
  finally
    Value.Free;
    Dest.Free;
  end;
  CheckStr('NoneType: None'#10, FormatExc, 'format_exc() of nothing');
  Check(CurrentExcValue = nil, 'no exception');
  CheckInt(0, Length(ExtractTb), 'no traceback');
end;

procedure TestPascal;
var
  Text: string;
begin
  { without debug information there are at least frames }
  Check(ExtractStack <> nil, 'a stack');
  CheckInt(1, Length(ExtractStack(1)), 'a stack with a limit');
  try
    AstParse('x = (');
  except
    on E: Exception do
      Text := Join(FormatExceptionOnly(E));
  end;
  CheckStr('  File "<unknown>", line 1'#10'    x = ('#10'        ^'#10 +
    'SyntaxError: ''('' was never closed'#10, Text, 'an error of Ast');
  try
    raise EPyValueError.Create('of PyErrors');
  except
    on E: Exception do
      Text := Join(FormatExceptionOnly(E));
  end;
  CheckStr('ValueError: of PyErrors'#10, Text, 'an error of PyErrors');
  try
    raise EConvertError.Create('');
  except
    on E: Exception do
      Text := Join(FormatExceptionOnly(E));
  end;
  CheckStr('EConvertError'#10, Text, 'an error of Pascal');
end;

{ ---- tracedemo ---- }

function FindSelf: string;
begin
  { the test runs in its folder, or in the root of the repository }
  Result := 'tracedemo.pas';
  if not FileExists(Result) then
    Result := 'units/fpc/Traceback/tracedemo.pas';
  if not FileExists(Result) then
    Result := '';
end;

procedure TestDemo;
var
  Source, Units, Text, Want, Exe: string;
  Lines: TStringList;
  Status: Integer;
begin
  Source := FindSelf;
  Exe := ExeSearch('fpc' + ExtractFileExt(ParamStr(0)),
    GetEnvironmentVariable('PATH'));
  if (Source = '') or (Exe = '') then
  begin
    WriteLn('  skipped: the stacks of a program, without fpc or ' +
      'tracedemo.pas');
    Exit;
  end;
  NewDir;
  Units := ExpandFileName(ExtractFilePath(ExpandFileName(Source)) + '..');
  if not RunCommand(Exe, ['-P' + {$I %FPCTARGETCPU%}, '-gw3', '-B', '-Fu' + Units + '/*', '-FE' + Dir,
    '-FU' + Dir, Source], Text, [poStderrToOutPut, poNoConsole]) then
  begin
    CheckStr('', Copy(Text, Length(Text) - 600, 601),
      'tracedemo compiles');
    Exit;
  end;
  if RunCommandInDir(ExtractFilePath(ExpandFileName(Source)),
    Dir + '/tracedemo' + ExtractFileExt(ParamStr(0)), [], Text, Status,
    [poStderrToOutPut, poNoConsole]) <> 0 then
    Status := -1;
  CheckInt(0, Status, 'the status of tracedemo');
  Lines := TStringList.Create;
  try
    Lines.LoadFromFile(ExtractFilePath(ExpandFileName(Source)) +
      'tracedemo.txt');
    Want := Lines.Text;
    Lines.Text := Text;
    { the run-time library has no debug information }
    for Status := Lines.Count - 1 downto 0 do
      if Pos(', line None, in 0x', Lines[Status]) > 0 then
        Lines.Delete(Status);
    CheckStr(Want, Lines.Text, 'the output of tracedemo');
  finally
    Lines.Free;
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;
  NewDir;
  KitRun(STEPS, @DoStep);
  TestFormatter;
  TestOutput;
  TestPascal;
  TestDemo;
  RemoveTree(Dir);
  Halt(TestFinish);
end.
