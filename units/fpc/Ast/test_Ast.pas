program test_Ast;

{ Console test runner for Ast. Expected values from
  real CPython 3.12 ast.parse/ast.dump probed
  2026-12-13. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, PyErrors, Json, StringX,
  ContextLib, Warnings, Ast;

{ the scripted-step infrastructure of ServerKit, inlined so that this
  test needs no network units: TKitStep, the handler types, KitArg and
  KitRun with the Unescape of the netscript arguments }
type
  TKitStep = record
    C, R: string;
  end;

  TKitHandler = function(const Verb: string;
    const A: TStringArray): string;
  TKitErrorText = function(E: Exception): string;

  TJsonValueArray = array of TJsonValue;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg: string;
  ELineno, EOffset: Integer;
  EClass: string;
  EmptyArr: TJsonValueArray;

function SplitAt(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

function Unescape(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if S[I] <> '\' then
      Result := Result + S[I]
    else
    begin
      Inc(I);
      case S[I] of
        'r': Result := Result + #13;
        'n': Result := Result + #10;
        't': Result := Result + #9;
        'p': Result := Result + '|';
        'x':
          begin
            Result := Result + Chr(StrToInt('$' + Copy(S, I + 1, 2)));
            Inc(I, 2);
          end;
      else
        Result := Result + S[I];
      end;
    end;
    Inc(I);
  end;
end;

function KitArg(const A: TStringArray; I: Integer;
  const Default: string = ''): string;
begin
  if I <= High(A) then
    Result := A[I]
  else
    Result := Default;
end;

function KitRunStep(const Step: string; Handler: TKitHandler;
  ErrorText: TKitErrorText): string;
var
  P, I: Integer;
  Verb, Rest: string;
  Args: TStringArray;
begin
  P := Pos('|', Step + '|');
  Verb := Copy(Step, 1, P - 1);
  Rest := Copy(Step, P + 1, MaxInt);
  Result := '';
  Args := nil;
  if Rest <> '' then
    Args := SplitAt(Rest, '|');
  for I := 0 to High(Args) do
    Args[I] := Unescape(Args[I]);
  try
    Result := Handler(Verb, Args);
  except
    on E: Exception do
    begin
      Result := '';
      if ErrorText <> nil then
        Result := ErrorText(E);
      if Result = '' then
        if E is EPyError then
          Result := EPyError(E).PyName + ': ' + E.Message
        else
          Result := E.ClassName + ': ' + E.Message;
    end;
  end;
end;

procedure KitRun(const Steps: array of TKitStep; Handler: TKitHandler;
  ErrorText: TKitErrorText);
var
  I: Integer;
  Title, Got: string;
begin
  Title := '';
  for I := 0 to High(Steps) do
    if Steps[I].C = '' then
      Title := Steps[I].R
    else
    begin
      Got := KitRunStep(Steps[I].C, Handler, ErrorText);
      if Got = Steps[I].R then
        Inc(PassCount)
      else
      begin
        Inc(FailCount);
        WriteLn('FAIL ', Title, ': ', Steps[I].C);
        WriteLn('  got:  ', Got);
        WriteLn('  want: ', Steps[I].R);
      end;
    end;
end;

{$I ast_goldens.inc}

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

procedure CheckStr(const Expected, Actual: string;
  const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])',
      [Expected, Actual]));
end;

procedure ResetCatch;
begin
  Caught := False;
  EMsg := '';
  EClass := '';
  ELineno := 0;
  EOffset := 0;
end;

procedure Capture(E: Exception);
begin
  Caught := True;
  EMsg := E.Message;
  EClass := E.ClassName;
  if E is ESyntaxError then
  begin
    EMsg := ESyntaxError(E).Msg;
    ELineno := ESyntaxError(E).Lineno;
    EOffset := ESyntaxError(E).Offset;
  end;
end;

{ ---- the steps of src/ast_goldens.py, with the answers of CPython ---- }

function StripAddress(const S: string): string;
var
  P, Q: Integer;
begin
  Result := S;
  repeat
    P := Pos(' at 0x', Result);
    if P = 0 then
      Break;
    Q := P + 6;
    while (Q <= Length(Result)) and
      (Result[Q] in ['0'..'9', 'a'..'f']) do
      Inc(Q);
    Delete(Result, P, Q - P);
  until False;
end;

function ErrorText(E: Exception): string;
begin
  if E is ESyntaxError then
    Result := Format('SyntaxError: %s @%d:%d', [ESyntaxError(E).Msg,
      ESyntaxError(E).Lineno, ESyntaxError(E).Offset])
  else if E is EPyError then
    Result := EPyError(E).PyName + ': ' + E.Message
  else
    Result := E.ClassName + ': ' + E.Message;
  Result := StripAddress(Result);
end;

{ the node at a path of fields and list indexes joined with dots }
function At(const Tree: TJsonValue; const Path: string): TJsonValue;
var
  Parts: TStringArray;
  I: Integer;
begin
  Result := Tree;
  if Path = '' then
    Exit;
  Parts := Path.Split(['.']);
  for I := 0 to High(Parts) do
    if Parts[I][1] in ['0'..'9'] then
      Result := Result.Items[StrToInt(Parts[I])]
    else
      Result := AstGetField(Result, Parts[I]);
end;

function ReprOf(const V: TJsonValue): string;
var
  I: Integer;
begin
  if AstIsNode(V) then
    Exit(AstNodeType(V));
  case V.Kind of
    jkNull: Result := 'None';
    jkBool:
      if V.BoolValue then Result := 'True' else Result := 'False';
    jkString: Result := PythonReprStr(V.StringValue);
    jkArray:
      begin
        Result := '[';
        for I := 0 to High(V.Items) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + ReprOf(V.Items[I]);
        end;
        Result := Result + ']';
      end;
  else
    Result := AstLiteralRepr(V);
  end;
end;

{ a field's value as the generator formats it; the value of a Constant
  is a Python value, which literal_eval gives }
function FieldText(const Node: TJsonValue; const Name: string;
  const V: TJsonValue): string;
begin
  if (AstNodeType(Node) = 'Constant') and (Name = 'value') then
    Result := AstLiteralRepr(AstLiteralEvalNode(Node))
  else
    Result := ReprOf(V);
end;

function DumpWith(const Node: TJsonValue; const Opts: string): string;
var
  Parts: TStringArray;
  I: Integer;
  Annotate, Attrs, HasIndent: Boolean;
  Indent: string;
begin
  Annotate := True;
  Attrs := False;
  HasIndent := False;
  Indent := '';
  if Opts <> '' then
  begin
    Parts := Opts.Split([',']);
    for I := 0 to High(Parts) do
      if Parts[I] = 'a' then
        Attrs := True
      else if Parts[I] = 'n' then
        Annotate := False
      else if Parts[I] = 'it' then
      begin
        HasIndent := True;
        Indent := #9;
      end
      else if Parts[I][1] = 'i' then
      begin
        HasIndent := True;
        Indent := StringOfChar(' ', StrToInt(Copy(Parts[I], 2, 9)));
      end;
  end;
  Result := AstDumpOpts(Node, Annotate, Attrs, Indent, HasIndent);
end;

function DumpA(const Node: TJsonValue): string;
begin
  Result := AstDumpOpts(Node, True, True, '', False);
end;

function NodeNames(const Nodes: TAstNodeArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Nodes) do
  begin
    if I > 0 then
      Result := Result + ' ';
    Result := Result + AstNodeType(Nodes[I]);
  end;
end;

type
  { the visitors and transformers of the generator }
  TRecorder = class(TAstNodeVisitor)
  public
    Kind, Seen: string;
    procedure Add(const S: string);
  published
    function visit_Name(const Node: TJsonValue): TJsonValue;
    function visit_FunctionDef(const Node: TJsonValue): TJsonValue;
  end;

  TLegacy = class(TAstNodeVisitor)
  public
    Seen: string;
    procedure Add(const Node: TJsonValue; const Name: string);
  published
    function visit_Num(const Node: TJsonValue): TJsonValue;
    function visit_Str(const Node: TJsonValue): TJsonValue;
    function visit_NameConstant(const Node: TJsonValue): TJsonValue;
    function visit_Bytes(const Node: TJsonValue): TJsonValue;
    function visit_Ellipsis(const Node: TJsonValue): TJsonValue;
  end;

  TAll = class(TAstNodeVisitor)
  public
    Seen: string;
    function GenericVisit(const Node: TJsonValue): TJsonValue; override;
  end;

  TUpper = class(TAstNodeTransformer)
  published
    function visit_Name(const Node: TJsonValue): TJsonValue;
  end;

  TDropExpr = class(TAstNodeTransformer)
  published
    function visit_Expr(const Node: TJsonValue): TJsonValue;
  end;

  TSplitAssign = class(TAstNodeTransformer)
  published
    function visit_Assign(const Node: TJsonValue): TJsonValue;
  end;

  TAddOne = class(TAstNodeTransformer)
  published
    function visit_Constant(const Node: TJsonValue): TJsonValue; override;
  end;

  TDropCall = class(TAstNodeTransformer)
  published
    function visit_Return(const Node: TJsonValue): TJsonValue;
    function visit_Call(const Node: TJsonValue): TJsonValue;
  end;

procedure TRecorder.Add(const S: string);
begin
  if Seen <> '' then
    Seen := Seen + ' ';
  Seen := Seen + S;
end;

function TRecorder.visit_Name(const Node: TJsonValue): TJsonValue;
begin
  Add('Name:' + AstGetField(Node, 'id').StringValue);
  if Kind = 'deep' then
    GenericVisit(Node);
  Result := JsonNull;
end;

function TRecorder.visit_FunctionDef(const Node: TJsonValue): TJsonValue;
begin
  Add('def:' + AstGetField(Node, 'name').StringValue);
  if Kind <> 'shallow' then
    GenericVisit(Node);
  Result := JsonNull;
end;

procedure TLegacy.Add(const Node: TJsonValue; const Name: string);
begin
  if Seen <> '' then
    Seen := Seen + ' ';
  Seen := Seen + Name;
  if Name <> 'Ellipsis' then
    Seen := Seen + ':' + AstLiteralRepr(AstLiteralEvalNode(Node));
end;

function TLegacy.visit_Num(const Node: TJsonValue): TJsonValue;
begin
  Add(Node, 'Num');
  Result := JsonNull;
end;

function TLegacy.visit_Str(const Node: TJsonValue): TJsonValue;
begin
  Add(Node, 'Str');
  Result := JsonNull;
end;

function TLegacy.visit_NameConstant(const Node: TJsonValue): TJsonValue;
begin
  Add(Node, 'NameConstant');
  Result := JsonNull;
end;

function TLegacy.visit_Bytes(const Node: TJsonValue): TJsonValue;
begin
  Add(Node, 'Bytes');
  Result := JsonNull;
end;

function TLegacy.visit_Ellipsis(const Node: TJsonValue): TJsonValue;
begin
  Add(Node, 'Ellipsis');
  Result := JsonNull;
end;

function TAll.GenericVisit(const Node: TJsonValue): TJsonValue;
begin
  if Seen <> '' then
    Seen := Seen + ' ';
  Seen := Seen + AstNodeType(Node);
  Result := inherited GenericVisit(Node);
end;

function TUpper.visit_Name(const Node: TJsonValue): TJsonValue;
begin
  Result := Node;
  AstSetField(Result, 'id',
    JsonString(UpperCase(AstGetField(Node, 'id').StringValue)));
end;

function TDropExpr.visit_Expr(const Node: TJsonValue): TJsonValue;
begin
  Result := JsonNull;
end;

function TSplitAssign.visit_Assign(const Node: TJsonValue): TJsonValue;
begin
  Result := JsonArray([Node, AstNew('Expr', [],
    ['value'], [AstNew('Name', [], ['id', 'ctx'],
    [JsonString('after'), AstNew('Load', [])])])]);
end;

function TAddOne.visit_Constant(const Node: TJsonValue): TJsonValue;
var
  V: TJsonValue;
begin
  V := AstGetField(Node, 'value');
  if (V.Kind = jkNumber) and V.IsInt and
    not AstHasField(Node, '_ckind') then
    Result := AstNew('Constant', [], ['value'], [JsonInt(V.IntValue + 1)])
  else
    Result := Node;
end;

function TDropCall.visit_Return(const Node: TJsonValue): TJsonValue;
begin
  Result := GenericVisit(Node);
end;

function TDropCall.visit_Call(const Node: TJsonValue): TJsonValue;
begin
  Result := JsonNull;
end;

{ fix_missing_locations is tried on trees whose nodes lost their
  positions; the nodes are records that share their arrays, so the
  positions go by building the changed path anew }
function NoPos(const Node: TJsonValue): TJsonValue;
const
  POS_NAMES: array[0..3] of string = ('lineno', 'col_offset',
    'end_lineno', 'end_col_offset');
var
  I: Integer;
begin
  Result := Node;
  for I := 0 to High(POS_NAMES) do
    if AstHasField(Result, POS_NAMES[I]) then
      AstDelField(Result, POS_NAMES[I]);
end;

function StripAt(const Node: TJsonValue; const Parts: TStringArray;
  Level: Integer): TJsonValue;
var
  K: Integer;
begin
  if Level > High(Parts) then
    Exit(NoPos(Node));
  Result := Node;
  if Parts[Level][1] in ['0'..'9'] then
  begin
    K := StrToInt(Parts[Level]);
    Result.Items := Copy(Result.Items);
    Result.Items[K] := StripAt(Result.Items[K], Parts, Level + 1);
  end
  else
    AstSetField(Result, Parts[Level], StripAt(AstGetField(Result,
      Parts[Level]), Parts, Level + 1));
end;

function StripAll(const V: TJsonValue): TJsonValue;
var
  Names: TStringArray;
  Values: TAstNodeArray;
  I: Integer;
begin
  Result := V;
  if V.Kind = jkArray then
  begin
    Result.Items := Copy(V.Items);
    for I := 0 to High(Result.Items) do
      Result.Items[I] := StripAll(Result.Items[I]);
  end
  else if AstIsNode(V) then
  begin
    Result := NoPos(V);
    AstIterFields(V, Names, Values);
    for I := 0 to High(Names) do
      if (Values[I].Kind = jkArray) or AstIsNode(Values[I]) then
        AstSetField(Result, Names[I], StripAll(Values[I]));
  end;
end;

function Step(const Verb: string; const A: TStringArray): string;
var
  Tree, N, Nw: TJsonValue;
  Found: Boolean;
  S: string;
  I: Integer;
  Names, Paths: TStringArray;
  Values: TAstNodeArray;
  Pos: array of TJsonValue;
  V: TAstNodeVisitor;
begin
  Result := '';
  if Verb = 'parse' then
    Result := DumpWith(AstParse(KitArg(A, 2), KitArg(A, 0)), KitArg(A, 1))
  else if Verb = 'parsefv' then
  begin
    { feature_version as an int or as maj,min }
    S := KitArg(A, 0);
    if System.Pos(',', S) > 0 then
      Result := DumpWith(AstParse(KitArg(A, 1), 'exec', 0, '<unknown>',
        False, StrToInt(Copy(S, 1, System.Pos(',', S) - 1)),
        StrToInt(Copy(S, System.Pos(',', S) + 1, MaxInt))), '')
    else
      Result := DumpWith(AstParse(KitArg(A, 1), 'exec', 0, '<unknown>',
        False, StrToInt(S)), '');
  end
  else if Verb = 'parsetc' then
    Result := DumpWith(AstParse(KitArg(A, 0), 'exec', 0, '<unknown>',
      True), '')
  else if Verb = 'parsetcm' then
    Result := DumpWith(AstParse(KitArg(A, 0), 'func_type', 0, '<unknown>',
      True), '')
  else if Verb = 'parsetcfv' then
  begin
    { type_comments with feature_version, as an int or as maj,min }
    S := KitArg(A, 0);
    if System.Pos(',', S) > 0 then
      Result := DumpWith(AstParse(KitArg(A, 1), 'exec', 0, '<unknown>',
        True, StrToInt(Copy(S, 1, System.Pos(',', S) - 1)),
        StrToInt(Copy(S, System.Pos(',', S) + 1, MaxInt))), '')
    else
      Result := DumpWith(AstParse(KitArg(A, 1), 'exec', 0, '<unknown>',
        True, StrToInt(S)), '');
  end
  else if Verb = 'unparse' then
    Result := AstUnparse(AstParse(KitArg(A, 1), KitArg(A, 0)))
  else if Verb = 'unparsetc' then
    Result := AstUnparse(AstParse(KitArg(A, 0), 'exec', 0, '<unknown>',
      True))
  else if Verb = 'unparsetcm' then
    Result := AstUnparse(AstParse(KitArg(A, 0), 'func_type', 0, '<unknown>',
      True))
  else if Verb = 'leval' then
    Result := AstLiteralRepr(AstLiteralEval(KitArg(A, 0)), True)
  else if Verb = 'levalnode' then
    Result := AstLiteralRepr(AstLiteralEvalNode(
      At(AstParse(KitArg(A, 0)), KitArg(A, 1))), True)
  else if Verb = 'doc' then
  begin
    S := AstGetDocstring(At(AstParse(KitArg(A, 0)), KitArg(A, 1)),
      KitArg(A, 2) = '1', Found);
    if Found then
      Result := PythonReprStr(S)
    else
      Result := 'None';
  end
  else if Verb = 'cleandoc' then
    Result := PythonReprStr(InspectCleandoc(KitArg(A, 0)))
  else if Verb = 'seg' then
  begin
    S := AstGetSourceSegment(KitArg(A, 0),
      At(AstParse(KitArg(A, 0)), KitArg(A, 1)), KitArg(A, 2) = '1', Found);
    if Found then
      Result := PythonReprStr(S)
    else
      Result := 'None';
  end
  else if Verb = 'walk' then
    Result := NodeNames(AstWalk(AstParse(KitArg(A, 0))))
  else if Verb = 'children' then
    Result := NodeNames(AstIterChildNodes(
      At(AstParse(KitArg(A, 0)), KitArg(A, 1))))
  else if Verb = 'fields' then
  begin
    N := At(AstParse(KitArg(A, 0)), KitArg(A, 1));
    AstIterFields(N, Names, Values);
    for I := 0 to High(Names) do
    begin
      if I > 0 then
        Result := Result + ', ';
      Result := Result + Names[I] + '=' + FieldText(N, Names[I], Values[I]);
    end;
  end
  else if Verb = 'getattr' then
  begin
    N := At(AstParse(KitArg(A, 0)), KitArg(A, 1));
    Result := FieldText(N, KitArg(A, 2), AstGetField(N, KitArg(A, 2)));
  end
  else if Verb = 'fixloc' then
  begin
    Tree := AstParse(KitArg(A, 0));
    if KitArg(A, 1) = '*' then
      Tree := StripAll(Tree)
    else
    begin
      Paths := KitArg(A, 1).Split([',']);
      for I := 0 to High(Paths) do
        if Paths[I] <> '' then
          Tree := StripAt(Tree, Paths[I].Split(['.']), 0)
        else
          Tree := NoPos(Tree);
    end;
    Result := DumpA(AstFixMissingLocations(Tree));
  end
  else if Verb = 'incr' then
  begin
    Tree := AstParse(KitArg(A, 0));
    Result := DumpA(AstIncrementLineno(Tree, StrToInt(KitArg(A, 1))));
  end
  else if Verb = 'copyloc' then
  begin
    N := At(AstParse(KitArg(A, 0)), KitArg(A, 1));
    if KitArg(A, 2) = '1' then
    begin
      AstSetField(N, 'end_lineno', JsonNull);
      AstSetField(N, 'end_col_offset', JsonNull);
    end;
    Nw := AstNew('Name', [], ['id', 'ctx'],
      [JsonString('x'), AstNew('Load', [])]);
    Result := DumpA(AstCopyLocation(Nw, N));
  end
  else if Verb = 'new' then
  begin
    SetLength(Pos, Length(A) - 1);
    for I := 1 to High(A) do
      Pos[I - 1] := JsonString(A[I]);
    Result := AstDump(AstNew(A[0], Pos));
  end
  else if Verb = 'visit' then
  begin
    Tree := AstParse(KitArg(A, 0));
    S := KitArg(A, 1);
    if S = 'legacy' then
      V := TLegacy.Create
    else if S = 'all' then
      V := TAll.Create
    else
    begin
      V := TRecorder.Create;
      TRecorder(V).Kind := S;
    end;
    try
      V.Visit(Tree);
      if V is TLegacy then
        Result := TLegacy(V).Seen
      else if V is TAll then
        Result := TAll(V).Seen
      else
        Result := TRecorder(V).Seen;
    finally
      V.Free;
    end;
  end
  else if Verb = 'transform' then
  begin
    S := KitArg(A, 1);
    if S = 'upper' then
      V := TUpper.Create
    else if S = 'dropexpr' then
      V := TDropExpr.Create
    else if S = 'split' then
      V := TSplitAssign.Create
    else if S = 'addone' then
      V := TAddOne.Create
    else
      V := TDropCall.Create;
    try
      Tree := V.Visit(AstParse(KitArg(A, 0)));
    finally
      V.Free;
    end;
    Result := AstUnparse(Tree) + #10 + AstDump(Tree);
  end
  else
    raise Exception.Create('unknown verb ' + Verb);
end;

{ ---- the deprecated classes and their DeprecationWarnings ---- }

function EvalConst(const S: string): TJsonValue;
var
  Tree: TJsonValue;
begin
  Tree := AstParse(S, 'eval');
  Result := AstGetField(Tree, 'body');
end;

procedure TestDeprecated;
var
  CW: TCatchWarnings;
  NoExc: TContextExcInfo;
  Node, V: TJsonValue;
  Leg: TLegacy;
  N0: Integer;

  { the record of the warning a call added, and that it added one }
  function Added: TWarningRecord;
  begin
    Check(CW.RecordCount = N0 + 1, 'deprecated warning count');
    Result := CW.GetRecord(N0);
  end;

var
  R: TWarningRecord;
begin
  FillChar(NoExc, SizeOf(NoExc), 0);
  { catch_warnings(record=True): the warnings go into its log and the
    filters are put back on exit }
  CW := TCatchWarnings.Create(DefaultWarnings, True);
  CW.Enter;
  Warnings.SimpleFilter(waAlways);
  { isinstance follows _const_types of Lib/ast.py: a u-prefixed str is
    a str; complex numbers and big integers are kept as text but are
    not str; the ellipsis is kept as null but is neither None nor
    bool; bool is not a Num }
  Check(AstIsDeprecatedInstance(EvalConst('u''x'''), 'Str'),
    'deprecated isinstance u-str Str');
  Check(AstIsDeprecatedInstance(EvalConst('''x'''), 'Str'),
    'deprecated isinstance str Str');
  Check(not AstIsDeprecatedInstance(EvalConst('b''x'''), 'Str'),
    'deprecated isinstance bytes not Str');
  Check(AstIsDeprecatedInstance(EvalConst('b''x'''), 'Bytes'),
    'deprecated isinstance bytes Bytes');
  Check(AstIsDeprecatedInstance(EvalConst('1j'), 'Num'),
    'deprecated isinstance complex Num');
  Check(not AstIsDeprecatedInstance(EvalConst('1j'), 'Str'),
    'deprecated isinstance complex not Str');
  Check(AstIsDeprecatedInstance(
    EvalConst('1000000000000000000000000000000'), 'Num'),
    'deprecated isinstance bigint Num');
  Check(not AstIsDeprecatedInstance(
    EvalConst('1000000000000000000000000000000'), 'Str'),
    'deprecated isinstance bigint not Str');
  Check(AstIsDeprecatedInstance(EvalConst('...'), 'Ellipsis'),
    'deprecated isinstance ellipsis Ellipsis');
  Check(not AstIsDeprecatedInstance(EvalConst('...'), 'NameConstant'),
    'deprecated isinstance ellipsis not NameConstant');
  Check(not AstIsDeprecatedInstance(EvalConst('True'), 'Num'),
    'deprecated isinstance bool not Num');
  Check(AstIsDeprecatedInstance(EvalConst('True'), 'NameConstant'),
    'deprecated isinstance bool NameConstant');
  Check(AstIsDeprecatedInstance(EvalConst('None'), 'NameConstant'),
    'deprecated isinstance None NameConstant');
  Check(AstIsDeprecatedInstance(EvalConst('5'), 'Num'),
    'deprecated isinstance int Num');
  Check(not AstIsDeprecatedInstance(EvalConst('x'), 'Str'),
    'deprecated isinstance Name not Str');
  { a Constant made by construction with kind='u', as
    ast.Constant('x', kind='u') makes it: isinstance of it and ast.Str
    is True in Python, for its value is a str }
  Node := AstNew('Constant', [JsonString('x')], ['kind'],
    [JsonString('u')]);
  Check(AstIsDeprecatedInstance(Node, 'Str'),
    'deprecated isinstance constructed kind=u Str');
  Check(not AstIsDeprecatedInstance(Node, 'Num'),
    'deprecated isinstance constructed kind=u not Num');
  Node := AstConstant(JsonString('x'), 'u');
  Check(AstIsDeprecatedInstance(Node, 'Str'),
    'deprecated isinstance AstConstant kind=u Str');
  { the warning of warnings._deprecated carries the call site its
    parameters give, as stacklevel=3 attributes it to the caller }
  N0 := CW.RecordCount;
  V := AstNew('Str', [JsonString('x')], 'myfile.pas', 42, '__main__');
  R := Added;
  CheckStr('Constant(value=''x'')', AstDump(V), 'deprecated new Str');
  CheckStr('ast.Str is deprecated and will be removed in Python ' +
    '3.14; use ast.Constant instead', R.Message,
    'deprecated new Str message');
  CheckStr('myfile.pas', R.Filename, 'deprecated new Str file');
  Check(R.Lineno = 42, 'deprecated new Str line');
  CheckStr('__main__', R.ModuleName, 'deprecated new Str module');
  N0 := CW.RecordCount;
  Node := EvalConst('5');
  Check(AstIsDeprecatedInstance(Node, 'Num', 'myfile.pas', 43,
    '__main__'), 'deprecated isinstance with site');
  R := Added;
  CheckStr('myfile.pas', R.Filename, 'deprecated isinstance file');
  Check(R.Lineno = 43, 'deprecated isinstance line');
  N0 := CW.RecordCount;
  V := AstGetField(Node, 'n', 'myfile.pas', 44, '__main__');
  R := Added;
  CheckStr('5', JsonDump(V), 'deprecated get n value');
  CheckStr('Attribute n is deprecated and will be removed in ' +
    'Python 3.14; use value instead', R.Message,
    'deprecated get n message');
  CheckStr('myfile.pas', R.Filename, 'deprecated get n file');
  Check(R.Lineno = 44, 'deprecated get n line');
  { without a call site the warning carries none }
  N0 := CW.RecordCount;
  V := AstNew('Str', [JsonString('x')]);
  R := Added;
  CheckStr('', R.Filename, 'deprecated nosite file');
  Check(R.Lineno = 0, 'deprecated nosite line');
  { visit_Constant warns with stacklevel=2, which CPython attributes
    to the dispatch of visit inside ast.py itself (line 407) }
  N0 := CW.RecordCount;
  Leg := TLegacy.Create;
  Leg.Visit(EvalConst('''x'''));
  Leg.Free;
  R := Added;
  CheckStr('visit_Str is deprecated; add visit_Constant', R.Message,
    'deprecated visit message');
  CheckStr('ast.py', R.Filename, 'deprecated visit file');
  Check(R.Lineno = 407, 'deprecated visit line');
  CheckStr('ast', R.ModuleName, 'deprecated visit module');
  CW.Exit(NoExc);
  CW.Free;
end;


begin
  PassCount := 0;
  FailCount := 0;
  EmptyArr := nil;

  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=BinOp(left=Constant(value=1), op=Add(), right=BinOp(left=Constant(value=2), op=Mult(), right=Call(func=Name(id=''f'', ctx=Load()), args=[Name(id=''y'', ctx=Load())], keywords=[keyword(arg=''z'', value=Constant(value=3))]))))], type_ignores=[])', AstDump(AstParse('x = 1 + 2 * f(y, z=3)')), 'dump ''x = 1 + 2 * f(y, z=3)''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=IfExp(test=Name(id=''c'', ctx=Load()), body=UnaryOp(op=USub(), operand=BinOp(left=Name(id=''y'', ctx=Load()), op=Pow(), right=Constant(value=2))), orelse=Lambda(args=arguments(posonlyargs=[], args=[arg(arg=''t'')], kwonlyargs=[], kw_defaults=[], defaults=[]), body=Name(id=''t'', ctx=Load()))))], type_ignores=[])', AstDump(AstParse('x = -y ** 2 if c else lambda t: t')), 'dump ''x = -y ** 2 if c else la''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=BoolOp(op=Or(), values=[BoolOp(op=And(), values=[Name(id=''a'', ctx=Load()), Name(id=''b'', ctx=Load())]), UnaryOp(op=Not(), operand=Name(id=''c'', ctx=Load()))]))], type_ignores=[])', AstDump(AstParse('x = a and b or not c')), 'dump ''x = a and b or not c''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=ListComp(elt=BinOp(left=Name(id=''i'', ctx=Load()), op=Mult(), right=Constant(value=2)), generators=[comprehension(target=Name(id=''i'', ctx=Store()), iter=Call(func=Name(id=''range'', ctx=Load()), args=[Constant(value=10)], keywords=[]), ifs=[BinOp(left=Name(id=''i'', ctx=Load()), op=Mod(), right=Constant(value=2))], is_async=0)]))], type_ignores=[])', AstDump(AstParse('x = [i * 2 for i in range(10) if i % 2]')), 'dump ''x = [i * 2 for i in rang''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=DictComp(key=Constant(value=''k''), value=Name(id=''v'', ctx=Load()), generators=[comprehension(target=Tuple(elts=[Name(id=''k'', ctx=Store()), Name(id=''v'', ctx=Store())], ctx=Store()), iter=Name(id=''items'', ctx=Load()), ifs=[], is_async=0)]))], type_ignores=[])', AstDump(AstParse('x = {''k'': v for k, v in items}')), 'dump "x = {''k'': v for k, v in "');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=Subscript(value=Name(id=''a'', ctx=Load()), slice=Slice(lower=Constant(value=1), upper=Constant(value=2), step=Constant(value=3)), ctx=Load()))], type_ignores=[])', AstDump(AstParse('x = a[1:2:3]')), 'dump ''x = a[1:2:3]''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=Subscript(value=Name(id=''a'', ctx=Load()), slice=Slice(), ctx=Load()))], type_ignores=[])', AstDump(AstParse('x = a[:]')), 'dump ''x = a[:]''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=Subscript(value=Name(id=''a'', ctx=Load()), slice=Tuple(elts=[Constant(value=1), Constant(value=2)], ctx=Load()), ctx=Load()))], type_ignores=[])', AstDump(AstParse('x = a[1, 2]')), 'dump ''x = a[1, 2]''');
  CheckStr('Module(body=[FunctionDef(name=''f'', args=arguments(posonlyargs=[arg(arg=''a'')], args=[arg(arg=''b'')], vararg=arg(arg=''args''), kwonlyargs=[arg(arg=''c'')], kw_defaults=[None], kwarg=arg(arg=''kw''), defaults=[Constant(value=2)]), body=[Return(value=Name(id=''a'', ctx=Load()))], decorator_list=[], type_params=[])], type_ignores=[])', AstDump(AstParse('def f(a, /, b=2, *args, c, **kw):' + Chr(10) + '    return a')), 'dump ''def f(a, /, b=2, *args, ''');
  CheckStr('Module(body=[ClassDef(name=''C'', bases=[Name(id=''A'', ctx=Load())], keywords=[keyword(arg=''metaclass'', value=Name(id=''M'', ctx=Load()))], body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=Constant(value=1))], decorator_list=[], type_params=[])], type_ignores=[])', AstDump(AstParse('class C(A, metaclass=M):' + Chr(10) + '    x = 1')), 'dump ''class C(A, metaclass=M):''');
  CheckStr('Module(body=[Try(body=[Expr(value=Call(func=Name(id=''f'', ctx=Load()), args=[], keywords=[]))], handlers=[ExceptHandler(type=Name(id=''ValueError'', ctx=Load()), name=''e'', body=[Pass()])], orelse=[], finalbody=[Expr(value=Call(func=Name(id=''g'', ctx=Load()), args=[], keywords=[]))])], type_ignores=[])', AstDump(AstParse('try:' + Chr(10) + '    f()' + Chr(10) + 'except ValueError as e:' + Chr(10) + '    pass' + Chr(10) + 'finally:' + Chr(10) + '    g()')), 'dump ''try:' + Chr(92) + 'n    f()' + Chr(92) + 'nexcept Valu''');
  CheckStr('Module(body=[With(items=[withitem(context_expr=Call(func=Name(id=''open'', ctx=Load()), args=[Constant(value=''f'')], keywords=[]), optional_vars=Name(id=''fh'', ctx=Store()))], body=[Assign(targets=[Name(id=''data'', ctx=Store())], value=Call(func=Attribute(value=Name(id=''fh'', ctx=Load()), attr=''read'', ctx=Load()), args=[], keywords=[]))])], type_ignores=[])', AstDump(AstParse('with open(''f'') as fh:' + Chr(10) + '    data = fh.read()')), 'dump "with open(''f'') as fh:' + Chr(92) + 'n  "');
  CheckStr('Module(body=[Assign(targets=[Name(id=''s'', ctx=Store())], value=JoinedStr(values=[FormattedValue(value=Name(id=''x'', ctx=Load()), conversion=114, format_spec=JoinedStr(values=[Constant(value=''>''), FormattedValue(value=Name(id=''w'', ctx=Load()), conversion=-1), Constant(value=''.''), FormattedValue(value=Name(id=''p'', ctx=Load()), conversion=-1), Constant(value=''f'')]))]))], type_ignores=[])', AstDump(AstParse('s = f''{x!r:>{w}.{p}f}''')), 'dump "s = f''{x!r:>{w}.{p}f}''"');
  CheckStr('Module(body=[Assign(targets=[Name(id=''s'', ctx=Store())], value=JoinedStr(values=[Constant(value=''x=''), FormattedValue(value=Name(id=''x'', ctx=Load()), conversion=114), Constant(value='' and ''), FormattedValue(value=Name(id=''y'', ctx=Load()), conversion=-1)]))], type_ignores=[])', AstDump(AstParse('s = f''{x=} and {y}''')), 'dump "s = f''{x=} and {y}''"');
  CheckStr('Module(body=[Assign(targets=[Name(id=''s'', ctx=Store())], value=JoinedStr(values=[Constant(value=''{lit} ''), FormattedValue(value=Name(id=''v'', ctx=Load()), conversion=-1), Constant(value='' end'')]))], type_ignores=[])', AstDump(AstParse('s = f''{{lit}} {v} end''')), 'dump "s = f''{{lit}} {v} end''"');
  CheckStr('Module(body=[Assign(targets=[Name(id=''msg'', ctx=Store())], value=JoinedStr(values=[Constant(value=''hi ''), FormattedValue(value=Name(id=''name'', ctx=Load()), conversion=-1)]))], type_ignores=[])', AstDump(AstParse('msg = ''hi '' f''{name}''')), 'dump "msg = ''hi '' f''{name}''"');
  ResetCatch;
  try
    AstParse('x = ''a'' b''b''');
  except
    on E: ESyntaxError do Capture(E);
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg + '@' + IntToStr(ELineno) + ':' +
    IntToStr(EOffset) = 'cannot mix bytes and nonbytes literals@1:13'),
    'error case ' + '"x = ''a'' b''b''"');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=Constant(value=b''abcd''))], type_ignores=[])', AstDump(AstParse('x = b''ab'' b''cd''')), 'dump "x = b''ab'' b''cd''"');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=Constant(value=''A' + Chr(195) + '' + Chr(169) + 'A''))], type_ignores=[])', AstDump(AstParse('x = ''' + Chr(92) + 'x41' + Chr(92) + 'u00e9' + Chr(92) + '101''')), 'dump "x = ''' + Chr(92) + '' + Chr(92) + 'x41' + Chr(92) + '' + Chr(92) + 'u00e9' + Chr(92) + '' + Chr(92) + '101''"');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=Constant(value=255))], type_ignores=[])', AstDump(AstParse('x = 0xFF')), 'dump ''x = 0xFF''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=Constant(value=1000))], type_ignores=[])', AstDump(AstParse('x = 1_000')), 'dump ''x = 1_000''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=Constant(value=0.0015))], type_ignores=[])', AstDump(AstParse('x = 1.5e-3')), 'dump ''x = 1.5e-3''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=Constant(value=2j))], type_ignores=[])', AstDump(AstParse('x = 2j')), 'dump ''x = 2j''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=BinOp(left=Constant(value=1), op=Add(), right=Constant(value=2j)))], type_ignores=[])', AstDump(AstParse('x = 1 + 2j')), 'dump ''x = 1 + 2j''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=Constant(value=9999999999999999999999))], type_ignores=[])', AstDump(AstParse('x = 9999999999999999999999')), 'dump ''x = 99999999999999999999''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=Constant(value=True))], type_ignores=[])', AstDump(AstParse('x = True')), 'dump ''x = True''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=Constant(value=None))], type_ignores=[])', AstDump(AstParse('x = None')), 'dump ''x = None''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=Constant(value=Ellipsis))], type_ignores=[])', AstDump(AstParse('x = ...')), 'dump ''x = ...''');
  CheckStr('Module(body=[Import(names=[alias(name=''os.path'', asname=''p''), alias(name=''sys'')])], type_ignores=[])', AstDump(AstParse('import os.path as p, sys')), 'dump ''import os.path as p, sys''');
  CheckStr('Module(body=[ImportFrom(module=''pkg'', names=[alias(name=''a''), alias(name=''b'', asname=''c'')], level=1)], type_ignores=[])', AstDump(AstParse('from .pkg import a, b as c')), 'dump ''from .pkg import a, b as''');
  CheckStr('Module(body=[ImportFrom(module=''pkg'', names=[alias(name=''*'')], level=0)], type_ignores=[])', AstDump(AstParse('from pkg import *')), 'dump ''from pkg import *''');
  CheckStr('Module(body=[FunctionDef(name=''g'', args=arguments(posonlyargs=[], args=[], kwonlyargs=[], kw_defaults=[], defaults=[]), body=[Expr(value=Yield(value=Constant(value=1))), Expr(value=YieldFrom(value=Call(func=Name(id=''h'', ctx=Load()), args=[], keywords=[])))], decorator_list=[], type_params=[])], type_ignores=[])', AstDump(AstParse('def g():' + Chr(10) + '    yield 1' + Chr(10) + '    yield from h()')), 'dump ''def g():' + Chr(92) + 'n    yield 1' + Chr(92) + 'n   ''');
  CheckStr('Module(body=[AsyncFunctionDef(name=''f'', args=arguments(posonlyargs=[], args=[], kwonlyargs=[], kw_defaults=[], defaults=[]), body=[Expr(value=Await(value=Call(func=Name(id=''g'', ctx=Load()), args=[], keywords=[]))), AsyncWith(items=[withitem(context_expr=Name(id=''x'', ctx=Load()))], body=[Pass()])], decorator_list=[], type_params=[])], type_ignores=[])', AstDump(AstParse('async def f():' + Chr(10) + '    await g()' + Chr(10) + '    async with x:' + Chr(10) + '        pass')), 'dump ''async def f():' + Chr(92) + 'n    await''');
  CheckStr('Module(body=[FunctionDef(name=''f'', args=arguments(posonlyargs=[], args=[], kwonlyargs=[], kw_defaults=[], defaults=[]), body=[Pass()], decorator_list=[Name(id=''dec'', ctx=Load())], type_params=[])], type_ignores=[])', AstDump(AstParse('@dec' + Chr(10) + 'def f():' + Chr(10) + '    pass')), 'dump ''@dec' + Chr(92) + 'ndef f():' + Chr(92) + 'n    pass''');
  CheckStr('Module(body=[AnnAssign(target=Name(id=''x'', ctx=Store()), annotation=Name(id=''int'', ctx=Load()), value=Constant(value=5), simple=1)], type_ignores=[])', AstDump(AstParse('x: int = 5')), 'dump ''x: int = 5''');
  CheckStr('Module(body=[AnnAssign(target=Name(id=''x'', ctx=Store()), annotation=Subscript(value=Name(id=''list'', ctx=Load()), slice=Name(id=''int'', ctx=Load()), ctx=Load()), simple=1)], type_ignores=[])', AstDump(AstParse('x: list[int]')), 'dump ''x: list[int]''');
  CheckStr('Module(body=[Assign(targets=[Tuple(elts=[Name(id=''a'', ctx=Store()), Starred(value=Name(id=''b'', ctx=Store()), ctx=Store())], ctx=Store())], value=Name(id=''c'', ctx=Load()))], type_ignores=[])', AstDump(AstParse('a, *b = c')), 'dump ''a, *b = c''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''a'', ctx=Store()), Name(id=''b'', ctx=Store())], value=Constant(value=1))], type_ignores=[])', AstDump(AstParse('a = b = 1')), 'dump ''a = b = 1''');
  CheckStr('Module(body=[AugAssign(target=Name(id=''x'', ctx=Store()), op=Add(), value=Constant(value=1))], type_ignores=[])', AstDump(AstParse('x += 1')), 'dump ''x += 1''');
  CheckStr('Module(body=[AugAssign(target=Name(id=''x'', ctx=Store()), op=Pow(), value=Constant(value=2))], type_ignores=[])', AstDump(AstParse('x **= 2')), 'dump ''x **= 2''');
  CheckStr('Module(body=[Delete(targets=[Subscript(value=Name(id=''a'', ctx=Load()), slice=Constant(value=0), ctx=Del()), Name(id=''b'', ctx=Del())])], type_ignores=[])', AstDump(AstParse('del a[0], b')), 'dump ''del a[0], b''');
  CheckStr('Module(body=[Assert(test=Compare(left=Name(id=''x'', ctx=Load()), ops=[Gt()], comparators=[Constant(value=0)]), msg=Constant(value=''bad''))], type_ignores=[])', AstDump(AstParse('assert x > 0, ''bad''')), 'dump "assert x > 0, ''bad''"');
  CheckStr('Module(body=[While(test=Name(id=''x'', ctx=Load()), body=[Break()], orelse=[Continue()])], type_ignores=[])', AstDump(AstParse('while x:' + Chr(10) + '    break' + Chr(10) + 'else:' + Chr(10) + '    continue')), 'dump ''while x:' + Chr(92) + 'n    break' + Chr(92) + 'nelse:''');
  CheckStr('Module(body=[For(target=Name(id=''i'', ctx=Store()), iter=Name(id=''xs'', ctx=Load()), body=[Expr(value=Call(func=Name(id=''print'', ctx=Load()), args=[Name(id=''i'', ctx=Load())], keywords=[]))], orelse=[])], type_ignores=[])', AstDump(AstParse('for i in xs:' + Chr(10) + '    print(i)')), 'dump ''for i in xs:' + Chr(92) + 'n    print(i''');
  CheckStr('Module(body=[If(test=Name(id=''a'', ctx=Load()), body=[Pass()], orelse=[If(test=Name(id=''b'', ctx=Load()), body=[Pass()], orelse=[Pass()])])], type_ignores=[])', AstDump(AstParse('if a:' + Chr(10) + '    pass' + Chr(10) + 'elif b:' + Chr(10) + '    pass' + Chr(10) + 'else:' + Chr(10) + '    pass')), 'dump ''if a:' + Chr(92) + 'n    pass' + Chr(92) + 'nelif b:' + Chr(92) + 'n ''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=NamedExpr(target=Name(id=''y'', ctx=Store()), value=Constant(value=1)))], type_ignores=[])', AstDump(AstParse('x = (y := 1)')), 'dump ''x = (y := 1)''');
  CheckStr('Module(body=[If(test=Compare(left=NamedExpr(target=Name(id=''n'', ctx=Store()), value=Call(func=Name(id=''len'', ctx=Load()), args=[Name(id=''a'', ctx=Load())], keywords=[])), ops=[Gt()], comparators=[Constant(value=0)]), body=[Pass()], orelse=[])], type_ignores=[])', AstDump(AstParse('if (n := len(a)) > 0:' + Chr(10) + '    pass')), 'dump ''if (n := len(a)) > 0:' + Chr(92) + 'n  ''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''gen'', ctx=Store())], value=GeneratorExp(elt=Name(id=''i'', ctx=Load()), generators=[comprehension(target=Name(id=''i'', ctx=Store()), iter=Name(id=''r'', ctx=Load()), ifs=[], is_async=0)]))], type_ignores=[])', AstDump(AstParse('gen = (i for i in r)')), 'dump ''gen = (i for i in r)''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=BinOp(left=Name(id=''a'', ctx=Load()), op=MatMult(), right=Name(id=''b'', ctx=Load())))], type_ignores=[])', AstDump(AstParse('x = a @ b')), 'dump ''x = a @ b''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=BinOp(left=BinOp(left=Name(id=''a'', ctx=Load()), op=FloorDiv(), right=Name(id=''b'', ctx=Load())), op=Mod(), right=Name(id=''c'', ctx=Load())))], type_ignores=[])', AstDump(AstParse('x = a // b % c')), 'dump ''x = a // b % c''');
  CheckStr('Module(body=[Raise(exc=Call(func=Name(id=''ValueError'', ctx=Load()), args=[Constant(value=''x'')], keywords=[]), cause=Name(id=''e'', ctx=Load()))], type_ignores=[])', AstDump(AstParse('raise ValueError(''x'') from e')), 'dump "raise ValueError(''x'') fr"');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=Dict(keys=[Constant(value=''a''), None], values=[Constant(value=1), Name(id=''d'', ctx=Load())]))], type_ignores=[])', AstDump(AstParse('x = {''a'': 1, **d}')), 'dump "x = {''a'': 1, **d}"');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=Set(elts=[Constant(value=1), Constant(value=2), Starred(value=Name(id=''s'', ctx=Load()), ctx=Load())]))], type_ignores=[])', AstDump(AstParse('x = {1, 2, *s}')), 'dump ''x = {1, 2, *s}''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=Constant(value=''abc'', kind=''u''))], type_ignores=[])', AstDump(AstParse('x = u''abc''')), 'dump "x = u''abc''"');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=Constant(value=b''a' + Chr(92) + '' + Chr(92) + 'n' + Chr(92) + '' + Chr(92) + 'x41''))], type_ignores=[])', AstDump(AstParse('x = rb''a' + Chr(92) + 'n' + Chr(92) + 'x41''')), 'dump "x = rb''a' + Chr(92) + '' + Chr(92) + 'n' + Chr(92) + '' + Chr(92) + 'x41''"');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=Constant(value=''m' + Chr(92) + 'nl''))], type_ignores=[])', AstDump(AstParse('x = ''''''m' + Chr(10) + 'l''''''')), 'dump "x = ''''''m' + Chr(92) + 'nl''''''"');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=UnaryOp(op=USub(), operand=Constant(value=16)))], type_ignores=[])', AstDump(AstParse('x = -0x10')), 'dump ''x = -0x10''');
  CheckStr('Module(body=[Expr(value=Call(func=Name(id=''print'', ctx=Load()), args=[Starred(value=Name(id=''args'', ctx=Load()), ctx=Load())], keywords=[keyword(value=Name(id=''kwargs'', ctx=Load()))]))], type_ignores=[])', AstDump(AstParse('print(*args, **kwargs)')), 'dump ''print(*args, **kwargs)''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=JoinedStr(values=[FormattedValue(value=Call(func=Subscript(value=Attribute(value=Name(id=''obj'', ctx=Load()), attr=''attr'', ctx=Load()), slice=Constant(value=0), ctx=Load()), args=[Constant(value=1)], keywords=[keyword(arg=''k'', value=Constant(value=2))]), conversion=115)]))], type_ignores=[])', AstDump(AstParse('x = f''{obj.attr[0](1, k=2)!s}''')), 'dump "x = f''{obj.attr[0](1, k="');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store())], value=Lambda(args=arguments(posonlyargs=[], args=[arg(arg=''x'')], vararg=arg(arg=''a''), kwonlyargs=[], kw_defaults=[], kwarg=arg(arg=''k''), defaults=[Constant(value=1)]), body=Name(id=''x'', ctx=Load())))], type_ignores=[])', AstDump(AstParse('x = lambda x=1, *a, **k: x')), 'dump ''x = lambda x=1, *a, **k:''');
  ResetCatch;
  try
    AstParse('x = = 1');
  except
    on E: ESyntaxError do Capture(E);
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg + '@' + IntToStr(ELineno) + ':' +
    IntToStr(EOffset) = 'invalid syntax@1:5'),
    'error case ' + '''x = = 1''');
  ResetCatch;
  try
    AstParse('def f(:' + Chr(10) + '    pass');
  except
    on E: ESyntaxError do Capture(E);
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg + '@' + IntToStr(ELineno) + ':' +
    IntToStr(EOffset) = 'invalid syntax@1:7'),
    'error case ' + '''def f(:' + Chr(92) + 'n    pass''');
  ResetCatch;
  try
    AstParse('x = ''abc');
  except
    on E: ESyntaxError do Capture(E);
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg + '@' + IntToStr(ELineno) + ':' +
    IntToStr(EOffset) = 'unterminated string literal (detected at line 1)@1:5'),
    'error case ' + '"x = ''abc"');
  ResetCatch;
  try
    AstParse('if x:' + Chr(10) + 'pass');
  except
    on E: ESyntaxError do Capture(E);
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg + '@' + IntToStr(ELineno) + ':' +
    IntToStr(EOffset) = 'expected an indented block after ''if'' statement on line 1@2:1'),
    'error case ' + '''if x:' + Chr(92) + 'npass''');
  ResetCatch;
  try
    AstParse('1 = x');
  except
    on E: ESyntaxError do Capture(E);
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg + '@' + IntToStr(ELineno) + ':' +
    IntToStr(EOffset) = 'cannot assign to literal here. Maybe you meant ''=='' instead of ''=''?@1:1'),
    'error case ' + '''1 = x''');
  ResetCatch;
  try
    AstParse('x = 007');
  except
    on E: ESyntaxError do Capture(E);
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg + '@' + IntToStr(ELineno) + ':' +
    IntToStr(EOffset) = 'leading zeros in decimal integer literals are not permitted; use an 0o prefix for octal integers@1:5'),
    'error case ' + '''x = 007''');
  ResetCatch;
  try
    AstParse('x = 0x');
  except
    on E: ESyntaxError do Capture(E);
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg + '@' + IntToStr(ELineno) + ':' +
    IntToStr(EOffset) = 'invalid hexadecimal literal@1:6'),
    'error case ' + '''x = 0x''');
  ResetCatch;
  try
    AstParse('}');
  except
    on E: ESyntaxError do Capture(E);
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg + '@' + IntToStr(ELineno) + ':' +
    IntToStr(EOffset) = 'unmatched ''}''@1:1'),
    'error case ' + '''}''');
  ResetCatch;
  try
    AstParse('x = (1,');
  except
    on E: ESyntaxError do Capture(E);
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg + '@' + IntToStr(ELineno) + ':' +
    IntToStr(EOffset) = '''('' was never closed@1:5'),
    'error case ' + '''x = (1,''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''x'', ctx=Store(), lineno=1, col_offset=0, end_lineno=1, end_col_offset=1)], value=BinOp(left=Constant(value=1, lineno=1, col_offset=4, end_lineno=1, end_col_offset=5), op=Add(), right=Constant(value=2, lineno=1, col_offset=8, end_lineno=1, end_col_offset=9), lineno=1, col_offset=4, end_lineno=1, end_col_offset=9), lineno=1, col_offset=0, end_lineno=1, end_col_offset=9)], type_ignores=[])', AstDumpOpts(AstParse('x = 1 + 2'), True, True, '', False), 'attrs');
  CheckStr('Module([Assign([Name(''x'', Store())], BinOp(Constant(1), Add(), Constant(2)))], [])', AstDumpOpts(AstParse('x = 1 + 2'), False, False, '', False), 'plain');
  CheckStr('Module(' + Chr(10) + '  body=[' + Chr(10) + '    Assign(' + Chr(10) + '      targets=[' + Chr(10) + '        Name(id=''x'', ctx=Store())],' + Chr(10) + '      value=BinOp(' + Chr(10) + '        left=Constant(value=1),' + Chr(10) + '        op=Add(),' + Chr(10) + '        right=Constant(value=2)))],' + Chr(10) + '  type_ignores=[])', AstDumpOpts(AstParse('x = 1 + 2'), True, False, '  ', True), 'indent');
  CheckStr('Module(body=[FunctionDef(name=''f'', args=arguments(posonlyargs=[], args=[arg(arg=''a'', lineno=1, col_offset=6, end_lineno=1, end_col_offset=7)], kwonlyargs=[], kw_defaults=[], defaults=[]), body=[Return(value=Name(id=''a'', ctx=Load(), lineno=2, col_offset=11, end_lineno=2, end_col_offset=12), lineno=2, col_offset=4, end_lineno=2, end_col_offset=12)], decorator_list=[], type_params=[], lineno=1, col_offset=0, end_lineno=2, end_col_offset=12)], type_ignores=[])', AstDumpOpts(AstParse('def f(a):' + Chr(10) + '    return a'), True, True, '', False), 'attrs');
  CheckStr('Module([FunctionDef(''f'', arguments([], [arg(''a'')], kwonlyargs=[], kw_defaults=[], defaults=[]), [Return(Name(''a'', Load()))], [], type_params=[])], [])', AstDumpOpts(AstParse('def f(a):' + Chr(10) + '    return a'), False, False, '', False), 'plain');
  CheckStr('Module(' + Chr(10) + '  body=[' + Chr(10) + '    FunctionDef(' + Chr(10) + '      name=''f'',' + Chr(10) + '      args=arguments(' + Chr(10) + '        posonlyargs=[],' + Chr(10) + '        args=[' + Chr(10) + '          arg(arg=''a'')],' + Chr(10) + '        kwonlyargs=[],' + Chr(10) + '        kw_defaults=[],' + Chr(10) + '        defaults=[]),' + Chr(10) + '      body=[' + Chr(10) + '        Return(' + Chr(10) + '          value=Name(id=''a'', ctx=Load()))],' + Chr(10) + '      decorator_list=[],' + Chr(10) + '      type_params=[])],' + Chr(10) + '  type_ignores=[])', AstDumpOpts(AstParse('def f(a):' + Chr(10) + '    return a'), True, False, '  ', True), 'indent');
  CheckStr('Expression(body=BinOp(left=Constant(value=1), op=Add(), right=Constant(value=2)))', AstDump(AstParse('1 + 2', 'eval')), 'eval mode');
  ResetCatch;
  try
    AstDump(JsonArray(EmptyArr));
  except
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg = 'expected AST, got ''list'''),
    'dump type error');
  ResetCatch;
  try
    AstParse('x = 1', 'bad');
  except
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg = 'compile() mode must be ''exec'', ''eval'', ''single'' or ''func_type'''),
    'invalid mode');


  CheckStr('Module(body=[Match(subject=Name(id=''x'', ctx=Load()), cases=[match_case(pattern=MatchValue(value=Constant(value=1)), body=[Pass()])])], type_ignores=[])', AstDump(AstParse('match x:' + Chr(10) + '    case 1:' + Chr(10) + '        pass')), 'match dump');
  CheckStr('Module(body=[Match(subject=Name(id=''x'', ctx=Load()), cases=[match_case(pattern=MatchSequence(patterns=[MatchAs(name=''a''), MatchStar(name=''rest'')]), body=[Pass()])])], type_ignores=[])', AstDump(AstParse('match x:' + Chr(10) + '    case [a, *rest]:' + Chr(10) + '        pass')), 'match dump');
  CheckStr('Module(body=[Match(subject=Name(id=''x'', ctx=Load()), cases=[match_case(pattern=MatchMapping(keys=[Constant(value=''k'')], patterns=[MatchAs(name=''v'')], rest=''rest''), body=[Pass()])])], type_ignores=[])', AstDump(AstParse('match x:' + Chr(10) + '    case {''k'': v, **rest}:' + Chr(10) + '        pass')), 'match dump');
  CheckStr('Module(body=[Match(subject=Name(id=''x'', ctx=Load()), cases=[match_case(pattern=MatchAs(pattern=MatchClass(cls=Name(id=''Point'', ctx=Load()), patterns=[], kwd_attrs=[''x'', ''y''], kwd_patterns=[MatchValue(value=Constant(value=0)), MatchValue(value=Constant(value=0))]), name=''p''), body=[Pass()])])], type_ignores=[])', AstDump(AstParse('match x:' + Chr(10) + '    case Point(x=0, y=0) as p:' + Chr(10) + '        pass')), 'match dump');
  CheckStr('Module(body=[Match(subject=Name(id=''x'', ctx=Load()), cases=[match_case(pattern=MatchOr(patterns=[MatchValue(value=Attribute(value=Name(id=''Color'', ctx=Load()), attr=''RED'', ctx=Load())), MatchSingleton(value=None)]), body=[Pass()])])], type_ignores=[])', AstDump(AstParse('match x:' + Chr(10) + '    case Color.RED | None:' + Chr(10) + '        pass')), 'match dump');
  CheckStr('Module(body=[Match(subject=Name(id=''x'', ctx=Load()), cases=[match_case(pattern=MatchAs(name=''n''), guard=Compare(left=Name(id=''n'', ctx=Load()), ops=[Gt()], comparators=[Constant(value=0)]), body=[Pass()])])], type_ignores=[])', AstDump(AstParse('match x:' + Chr(10) + '    case n if n > 0:' + Chr(10) + '        pass')), 'match dump');
  CheckStr('Module(body=[Match(subject=Tuple(elts=[Name(id=''x'', ctx=Load()), Name(id=''y'', ctx=Load())], ctx=Load()), cases=[match_case(pattern=MatchSequence(patterns=[MatchValue(value=Constant(value=1)), MatchAs()]), body=[Pass()])])], type_ignores=[])', AstDump(AstParse('match (x, y):' + Chr(10) + '    case (1, _):' + Chr(10) + '        pass')), 'match dump');
  CheckStr('Module(body=[Match(subject=Name(id=''x'', ctx=Load()), cases=[match_case(pattern=MatchValue(value=UnaryOp(op=USub(), operand=Constant(value=1.5))), body=[Pass()])])], type_ignores=[])', AstDump(AstParse('match x:' + Chr(10) + '    case -1.5:' + Chr(10) + '        pass')), 'match dump');
  CheckStr('Module(body=[Match(subject=Name(id=''x'', ctx=Load()), cases=[match_case(pattern=MatchValue(value=Constant(value=''ab'')), body=[Pass()])])], type_ignores=[])', AstDump(AstParse('match x:' + Chr(10) + '    case ''a'' ''b'':' + Chr(10) + '        pass')), 'match dump');
  CheckStr('Module(body=[Assign(targets=[Name(id=''match'', ctx=Store())], value=Constant(value=5))], type_ignores=[])', AstDump(AstParse('match = 5')), 'match dump');
  CheckStr('Module(body=[Expr(value=Call(func=Name(id=''match'', ctx=Load()), args=[Name(id=''x'', ctx=Load())], keywords=[]))], type_ignores=[])', AstDump(AstParse('match(x)')), 'match dump');
  CheckStr('Module(body=[FunctionDef(name=''f'', args=arguments(posonlyargs=[], args=[arg(arg=''x'', annotation=Name(id=''T'', ctx=Load()))], kwonlyargs=[], kw_defaults=[], defaults=[]), body=[Pass()], decorator_list=[], returns=Name(id=''T'', ctx=Load()), type_params=[TypeVar(name=''T'')])], type_ignores=[])', AstDump(AstParse('def f[T](x: T) -> T:' + Chr(10) + '    pass')), 'typeparams dump');
  CheckStr('Module(body=[FunctionDef(name=''f'', args=arguments(posonlyargs=[], args=[arg(arg=''x'', annotation=Name(id=''T'', ctx=Load()))], kwonlyargs=[], kw_defaults=[], defaults=[]), body=[Pass()], decorator_list=[], type_params=[TypeVar(name=''T'', bound=Name(id=''Bound'', ctx=Load())), TypeVarTuple(name=''Ts''), ParamSpec(name=''P'')])], type_ignores=[])', AstDump(AstParse('def f[T: Bound, *Ts, **P](x: T):' + Chr(10) + '    pass')), 'typeparams dump');
  CheckStr('Module(body=[ClassDef(name=''C'', bases=[Subscript(value=Name(id=''Base'', ctx=Load()), slice=Name(id=''T'', ctx=Load()), ctx=Load())], keywords=[], body=[Pass()], decorator_list=[], type_params=[TypeVar(name=''T'')])], type_ignores=[])', AstDump(AstParse('class C[T](Base[T]):' + Chr(10) + '    pass')), 'typeparams dump');
  CheckStr('Module(body=[TypeAlias(name=Name(id=''Alias'', ctx=Store()), type_params=[TypeVar(name=''T'')], value=Subscript(value=Name(id=''list'', ctx=Load()), slice=Name(id=''T'', ctx=Load()), ctx=Load()))], type_ignores=[])', AstDump(AstParse('type Alias[T] = list[T]')), 'typeparams dump');
  CheckStr('Module(body=[TypeAlias(name=Name(id=''X'', ctx=Store()), type_params=[], value=BinOp(left=Name(id=''int'', ctx=Load()), op=BitOr(), right=Name(id=''str'', ctx=Load())))], type_ignores=[])', AstDump(AstParse('type X = int | str')), 'typeparams dump');
  CheckStr('Module(body=[AsyncFunctionDef(name=''f'', args=arguments(posonlyargs=[], args=[arg(arg=''x'', annotation=Name(id=''T'', ctx=Load()))], kwonlyargs=[], kw_defaults=[], defaults=[]), body=[Pass()], decorator_list=[], type_params=[TypeVar(name=''T'')])], type_ignores=[])', AstDump(AstParse('async def f[T](x: T):' + Chr(10) + '    pass')), 'typeparams dump');
  CheckStr('Module(body=[Assign(targets=[Name(id=''s'', ctx=Store(), lineno=1, col_offset=0, end_lineno=1, end_col_offset=1)], value=JoinedStr(values=[FormattedValue(value=Name(id=''x'', ctx=Load(), lineno=1, col_offset=7, end_lineno=1, end_col_offset=8), conversion=-1, lineno=1, col_offset=6, end_lineno=1, end_col_offset=9)], lineno=1, col_offset=4, end_lineno=1, end_col_offset=10), lineno=1, col_offset=0, end_lineno=1, end_col_offset=10)], type_ignores=[])', AstDumpOpts(AstParse('s = f''{x}'''), True, True, '', False), 'fstring attr s = f''{x}''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''s'', ctx=Store(), lineno=1, col_offset=0, end_lineno=1, end_col_offset=1)], value=JoinedStr(values=[Constant(value=''ab'', lineno=1, col_offset=6, end_lineno=1, end_col_offset=8), FormattedValue(value=Name(id=''x'', ctx=Load(), lineno=1, col_offset=9, end_lineno=1, end_col_offset=10), conversion=-1, lineno=1, col_offset=8, end_lineno=1, end_col_offset=11), Constant(value=''cd'', lineno=1, col_offset=11, end_lineno=1, end_col_offset=13), FormattedValue(value=Name(id=''y'', ctx=Load(), lineno=1, col_offset=14, end_lineno=1, end_col_offset=15), conversion=114, format_spec=JoinedStr(values=[Constant(value=''>'', lineno=1, col_offset=18, end_lineno=1, end_col_offset=19), FormattedValue(value=Name(id=''w'', ctx=Load(), lineno=1, col_offset=20, end_lineno=1, end_col_offset=21), conversion=-1, lineno=1, col_offset=19, end_lineno=1, end_col_offset=22)], lineno=1, col_offset=17, end_lineno=1, end_col_offset=22), lineno=1, col_offset=13, end_lineno=1, end_col_offset=23), Constant(value=''ef'', lineno=1, col_offset=23, end_lineno=1, end_col_offset=25)], lineno=1, col_offset=4, end_lineno=1, end_col_offset=26), lineno=1, col_offset=0, end_lineno=1, end_col_offset=26)], type_ignores=[])', AstDumpOpts(AstParse('s = f''ab{x}cd{y!r:>{w}}ef'''), True, True, '', False), 'fstring attr s = f''ab{x}cd{y!r:>{w}}e');
  CheckStr('Module(body=[Assign(targets=[Name(id=''s'', ctx=Store(), lineno=1, col_offset=0, end_lineno=1, end_col_offset=1)], value=JoinedStr(values=[Constant(value=''line1' + Chr(92) + 'n'', lineno=1, col_offset=8, end_lineno=2, end_col_offset=0), FormattedValue(value=Name(id=''x'', ctx=Load(), lineno=2, col_offset=1, end_lineno=2, end_col_offset=2), conversion=-1, lineno=2, col_offset=0, end_lineno=2, end_col_offset=3), Constant(value='' tail'', lineno=2, col_offset=3, end_lineno=2, end_col_offset=8)], lineno=1, col_offset=4, end_lineno=2, end_col_offset=11), lineno=1, col_offset=0, end_lineno=2, end_col_offset=11)], type_ignores=[])', AstDumpOpts(AstParse('s = f"""line1' + Chr(10) + '{x} tail"""'), True, True, '', False), 'fstring attr s = f"""line1' + Chr(10) + '{x} tail""');
  CheckStr('Module(body=[Assign(targets=[Name(id=''s'', ctx=Store(), lineno=1, col_offset=0, end_lineno=1, end_col_offset=1)], value=JoinedStr(values=[FormattedValue(value=Name(id=''x'', ctx=Load(), lineno=1, col_offset=7, end_lineno=1, end_col_offset=8), conversion=-1, format_spec=JoinedStr(values=[FormattedValue(value=Name(id=''w'', ctx=Load(), lineno=1, col_offset=10, end_lineno=1, end_col_offset=11), conversion=-1, format_spec=JoinedStr(values=[Constant(value=''>'', lineno=1, col_offset=12, end_lineno=1, end_col_offset=13), FormattedValue(value=Name(id=''v'', ctx=Load(), lineno=1, col_offset=14, end_lineno=1, end_col_offset=15), conversion=-1, lineno=1, col_offset=13, end_lineno=1, end_col_offset=16)], lineno=1, col_offset=11, end_lineno=1, end_col_offset=16), lineno=1, col_offset=9, end_lineno=1, end_col_offset=17)], lineno=1, col_offset=8, end_lineno=1, end_col_offset=17), lineno=1, col_offset=6, end_lineno=1, end_col_offset=18)], lineno=1, col_offset=4, end_lineno=1, end_col_offset=19), lineno=1, col_offset=0, end_lineno=1, end_col_offset=19)], type_ignores=[])', AstDumpOpts(AstParse('s = f''{x:{w:>{v}}}'''), True, True, '', False), 'fstring attr s = f''{x:{w:>{v}}}''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''s'', ctx=Store(), lineno=1, col_offset=0, end_lineno=1, end_col_offset=1)], value=JoinedStr(values=[Constant(value=''{lit} '', lineno=1, col_offset=6, end_lineno=1, end_col_offset=14), FormattedValue(value=Name(id=''v'', ctx=Load(), lineno=1, col_offset=15, end_lineno=1, end_col_offset=16), conversion=-1, lineno=1, col_offset=14, end_lineno=1, end_col_offset=17)], lineno=1, col_offset=4, end_lineno=1, end_col_offset=18), lineno=1, col_offset=0, end_lineno=1, end_col_offset=18)], type_ignores=[])', AstDumpOpts(AstParse('s = f''{{lit}} {v}'''), True, True, '', False), 'fstring attr s = f''{{lit}} {v}''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''s'', ctx=Store(), lineno=1, col_offset=0, end_lineno=1, end_col_offset=1)], value=JoinedStr(values=[Constant(value=''x='', lineno=1, col_offset=7, end_lineno=1, end_col_offset=9), FormattedValue(value=Name(id=''x'', ctx=Load(), lineno=1, col_offset=7, end_lineno=1, end_col_offset=8), conversion=114, lineno=1, col_offset=6, end_lineno=1, end_col_offset=10)], lineno=1, col_offset=4, end_lineno=1, end_col_offset=11), lineno=1, col_offset=0, end_lineno=1, end_col_offset=11)], type_ignores=[])', AstDumpOpts(AstParse('s = f''{x=}'''), True, True, '', False), 'fstring attr s = f''{x=}''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''s'', ctx=Store(), lineno=1, col_offset=0, end_lineno=1, end_col_offset=1)], value=JoinedStr(values=[Constant(value=''x = '', lineno=1, col_offset=7, end_lineno=1, end_col_offset=11), FormattedValue(value=Name(id=''x'', ctx=Load(), lineno=1, col_offset=7, end_lineno=1, end_col_offset=8), conversion=114, lineno=1, col_offset=6, end_lineno=1, end_col_offset=14)], lineno=1, col_offset=4, end_lineno=1, end_col_offset=15), lineno=1, col_offset=0, end_lineno=1, end_col_offset=15)], type_ignores=[])', AstDumpOpts(AstParse('s = f''{x = !r}'''), True, True, '', False), 'fstring attr s = f''{x = !r}''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''s'', ctx=Store(), lineno=1, col_offset=0, end_lineno=1, end_col_offset=1)], value=JoinedStr(values=[], lineno=1, col_offset=4, end_lineno=1, end_col_offset=7), lineno=1, col_offset=0, end_lineno=1, end_col_offset=7)], type_ignores=[])', AstDumpOpts(AstParse('s = f'''''), True, True, '', False), 'fstring attr s = f''''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''s'', ctx=Store(), lineno=1, col_offset=0, end_lineno=1, end_col_offset=1)], value=JoinedStr(values=[Constant(value=''plain'', lineno=1, col_offset=6, end_lineno=1, end_col_offset=11)], lineno=1, col_offset=4, end_lineno=1, end_col_offset=12), lineno=1, col_offset=0, end_lineno=1, end_col_offset=12)], type_ignores=[])', AstDumpOpts(AstParse('s = f''plain'''), True, True, '', False), 'fstring attr s = f''plain''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''s'', ctx=Store(), lineno=1, col_offset=0, end_lineno=1, end_col_offset=1)], value=JoinedStr(values=[FormattedValue(value=Subscript(value=Name(id=''x'', ctx=Load(), lineno=1, col_offset=7, end_lineno=1, end_col_offset=8), slice=Slice(lower=Constant(value=1, lineno=1, col_offset=9, end_lineno=1, end_col_offset=10), upper=Constant(value=2, lineno=1, col_offset=11, end_lineno=1, end_col_offset=12), lineno=1, col_offset=9, end_lineno=1, end_col_offset=12), ctx=Load(), lineno=1, col_offset=7, end_lineno=1, end_col_offset=13), conversion=-1, lineno=1, col_offset=6, end_lineno=1, end_col_offset=14)], lineno=1, col_offset=4, end_lineno=1, end_col_offset=15), lineno=1, col_offset=0, end_lineno=1, end_col_offset=15)], type_ignores=[])', AstDumpOpts(AstParse('s = f''{x[1:2]}'''), True, True, '', False), 'fstring attr s = f''{x[1:2]}''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''s'', ctx=Store(), lineno=1, col_offset=0, end_lineno=1, end_col_offset=1)], value=JoinedStr(values=[FormattedValue(value=Tuple(elts=[Name(id=''x'', ctx=Load(), lineno=1, col_offset=7, end_lineno=1, end_col_offset=8)], ctx=Load(), lineno=1, col_offset=7, end_lineno=1, end_col_offset=9), conversion=-1, lineno=1, col_offset=6, end_lineno=1, end_col_offset=10)], lineno=1, col_offset=4, end_lineno=1, end_col_offset=11), lineno=1, col_offset=0, end_lineno=1, end_col_offset=11)], type_ignores=[])', AstDumpOpts(AstParse('s = f''{x,}'''), True, True, '', False), 'fstring attr s = f''{x,}''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''s'', ctx=Store(), lineno=1, col_offset=0, end_lineno=1, end_col_offset=1)], value=JoinedStr(values=[FormattedValue(value=NamedExpr(target=Name(id=''x'', ctx=Store(), lineno=1, col_offset=8, end_lineno=1, end_col_offset=9), value=Name(id=''y'', ctx=Load(), lineno=1, col_offset=11, end_lineno=1, end_col_offset=12), lineno=1, col_offset=8, end_lineno=1, end_col_offset=12), conversion=-1, lineno=1, col_offset=6, end_lineno=1, end_col_offset=14)], lineno=1, col_offset=4, end_lineno=1, end_col_offset=15), lineno=1, col_offset=0, end_lineno=1, end_col_offset=15)], type_ignores=[])', AstDumpOpts(AstParse('s = f''{(x:=y)}'''), True, True, '', False), 'fstring attr s = f''{(x:=y)}''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''s'', ctx=Store(), lineno=1, col_offset=0, end_lineno=1, end_col_offset=1)], value=JoinedStr(values=[Constant(value=''a' + Chr(92) + 'n'', lineno=1, col_offset=6, end_lineno=1, end_col_offset=9), FormattedValue(value=Name(id=''x'', ctx=Load(), lineno=1, col_offset=10, end_lineno=1, end_col_offset=11), conversion=-1, lineno=1, col_offset=9, end_lineno=1, end_col_offset=12)], lineno=1, col_offset=4, end_lineno=1, end_col_offset=13), lineno=1, col_offset=0, end_lineno=1, end_col_offset=13)], type_ignores=[])', AstDumpOpts(AstParse('s = f''a' + Chr(92) + 'n{x}'''), True, True, '', False), 'fstring attr s = f''a' + Chr(92) + 'n{x}''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''s'', ctx=Store(), lineno=1, col_offset=0, end_lineno=1, end_col_offset=1)], value=JoinedStr(values=[FormattedValue(value=Name(id=''x'', ctx=Load(), lineno=1, col_offset=7, end_lineno=1, end_col_offset=8), conversion=-1, format_spec=JoinedStr(values=[FormattedValue(value=Name(id=''w'', ctx=Load(), lineno=1, col_offset=10, end_lineno=1, end_col_offset=11), conversion=-1, lineno=1, col_offset=9, end_lineno=1, end_col_offset=12)], lineno=1, col_offset=8, end_lineno=1, end_col_offset=12), lineno=1, col_offset=6, end_lineno=1, end_col_offset=13)], lineno=1, col_offset=4, end_lineno=1, end_col_offset=14), lineno=1, col_offset=0, end_lineno=1, end_col_offset=14)], type_ignores=[])', AstDumpOpts(AstParse('s = f''{x:{w}}'''), True, True, '', False), 'fstring attr s = f''{x:{w}}''');
  CheckStr('Module(body=[Assign(targets=[Name(id=''s'', ctx=Store(), lineno=1, col_offset=0, end_lineno=1, end_col_offset=1)], value=JoinedStr(values=[FormattedValue(value=BinOp(left=Name(id=''x'', ctx=Load(), lineno=1, col_offset=7, end_lineno=1, end_col_offset=8), op=Add(), right=Name(id=''y'', ctx=Load(), lineno=3, col_offset=0, end_lineno=3, end_col_offset=1), lineno=1, col_offset=7, end_lineno=3, end_col_offset=1), conversion=-1, lineno=1, col_offset=6, end_lineno=3, end_col_offset=2)], lineno=1, col_offset=4, end_lineno=3, end_col_offset=3), lineno=1, col_offset=0, end_lineno=3, end_col_offset=3)], type_ignores=[])', AstDumpOpts(AstParse('s = f''{x' + Chr(10) + '+' + Chr(10) + 'y}'''), True, True, '', False), 'fstring attr s = f''{x' + Chr(10) + '+' + Chr(10) + 'y}''');
  ResetCatch;
  try
    AstParse('s = f''{}''');
  except
    on E: ESyntaxError do Capture(E);
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg + '@' + IntToStr(ELineno) + ':' + IntToStr(EOffset) = 'f-string: valid expression required before ''}''@1:8'), 'fstring error s = f''{}''');
  ResetCatch;
  try
    AstParse('s = f''{x!q}''');
  except
    on E: ESyntaxError do Capture(E);
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg + '@' + IntToStr(ELineno) + ':' + IntToStr(EOffset) = 'f-string: invalid conversion character ''q'': expected ''s'', ''r'', or ''a''@1:10'), 'fstring error s = f''{x!q}''');
  ResetCatch;
  try
    AstParse('s = f''{x!}''');
  except
    on E: ESyntaxError do Capture(E);
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg + '@' + IntToStr(ELineno) + ':' + IntToStr(EOffset) = 'f-string: missing conversion character@1:10'), 'fstring error s = f''{x!}''');
  ResetCatch;
  try
    AstParse('s = f''}''');
  except
    on E: ESyntaxError do Capture(E);
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg + '@' + IntToStr(ELineno) + ':' + IntToStr(EOffset) = 'f-string: single ''}'' is not allowed@1:7'), 'fstring error s = f''}''');
  ResetCatch;
  try
    AstParse('s = f''{x''');
  except
    on E: ESyntaxError do Capture(E);
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg + '@' + IntToStr(ELineno) + ':' + IntToStr(EOffset) = 'f-string: expecting ''}''@1:9'), 'fstring error s = f''{x''');
  ResetCatch;
  try
    AstParse('s = f''{x==}''');
  except
    on E: ESyntaxError do Capture(E);
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg + '@' + IntToStr(ELineno) + ':' + IntToStr(EOffset) = 'f-string: expecting ''='', or ''!'', or '':'', or ''}''@1:9'), 'fstring error s = f''{x==}''');
  ResetCatch;
  try
    AstParse('s = f''{lambda: 1}''');
  except
    on E: ESyntaxError do Capture(E);
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg + '@' + IntToStr(ELineno) + ':' + IntToStr(EOffset) = 'f-string: lambda expressions are not allowed without parentheses@1:8'), 'fstring error s = f''{lambda: 1}''');
  ResetCatch;
  try
    AstParse('s = f''{x:{y}''');
  except
    on E: ESyntaxError do Capture(E);
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg + '@' + IntToStr(ELineno) + ':' + IntToStr(EOffset) = 'f-string: expecting ''}'', or format specs@1:13'), 'fstring error s = f''{x:{y}''');
  ResetCatch;
  try
    AstParse('s = f''{x!r!}''');
  except
    on E: ESyntaxError do Capture(E);
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg + '@' + IntToStr(ELineno) + ':' + IntToStr(EOffset) = 'f-string: expecting '':'' or ''}''@1:11'), 'fstring error s = f''{x!r!}''');
  ResetCatch;
  try
    AstParse('s = f''{x = =}''');
  except
    on E: ESyntaxError do Capture(E);
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg + '@' + IntToStr(ELineno) + ':' + IntToStr(EOffset) = 'f-string: expecting ''!'', or '':'', or ''}''@1:12'), 'fstring error s = f''{x = =}''');
  TestDeprecated;
  KitRun(STEPS, @Step, @ErrorText);
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.

