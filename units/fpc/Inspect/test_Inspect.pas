program test_Inspect;

{ Console test runner for Inspect. Expected values from
  real CPython 3.12 inspect probed 2026-12-13.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, Json, Ast, Inspect;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass: string;
  Sig: TSignatureInfo;
  Node, FuncNode: TJsonValue;
  Lines: TStringArray;
  FirstLine: Integer;
  Src: string;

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
end;

procedure Capture(E: Exception);
begin
  Caught := True;
  EMsg := E.Message;
  EClass := E.ClassName;
end;

procedure CheckErr(const ExpMsg, ExpClass,
  What: string);
begin
  Check(Caught and (EMsg = ExpMsg) and
    (EClass = ExpClass),
    What + Format(
      ' (expected [%s] [%s], got [%s] [%s])',
      [ExpClass, ExpMsg, EClass, EMsg]));
end;

begin
  PassCount := 0;
  FailCount := 0;

  Node := AstParse(
    'def f(a, b=2, *args, c, d=4, **kw):' + #10 +
    '    pass');
  FuncNode := JsonGet(Node, 'body').Items[0];
  Sig := SignatureFromDef(FuncNode);
  CheckStr('(a, b=2, *args, c, d=4, **kw)',
    FormatSignature(Sig), 'signature f');
  CheckStr(
    '{"args": ["a", "b"], "varargs": "args", "varkw": "kw", ' +
    '"defaults": [2], "kwonlyargs": ["c", "d"], ' +
    '"kwonlydefaults": {"d": 4}, "annotations": {}}',
    JsonDump(FullArgSpecJson(Sig)), 'fullargspec f');

  Node := AstParse(
    'def g(x: int, y: str = ''a'') -> bool:' + #10 +
    '    pass');
  Sig := SignatureFromDef(
    JsonGet(Node, 'body').Items[0]);
  CheckStr('(x: int, y: str = ''a'') -> bool',
    FormatSignature(Sig), 'signature g');
  CheckStr(
    '{"args": ["x", "y"], "varargs": null, "varkw": null, ' +
    '"defaults": ["a"], "kwonlyargs": [], ' +
    '"kwonlydefaults": null, "annotations": ' +
    '{"x": "int", "y": "str", "return": "bool"}}',
    JsonDump(FullArgSpecJson(Sig)), 'fullargspec g');

  CheckStr('(a, /, b) -> int',
    FormatSignature(MakeSignature(
      [MakeParameter('a', pkPositionalOnly, False,
        JsonNull, ''),
       MakeParameter('b', pkPositionalOrKeyword, False,
        JsonNull, '')], 'int')),
    'posonly signature');
  CheckStr('(a=1)',
    FormatSignature(MakeSignature(
      [MakeParameter('a', pkPositionalOrKeyword, True,
        JsonInt(1), '')], '')),
    'default signature');
  CheckStr('(*args, **kw)',
    FormatSignature(MakeSignature(
      [MakeParameter('args', pkVarPositional, False,
        JsonNull, ''),
       MakeParameter('kw', pkVarKeyword, False,
        JsonNull, '')], '')),
    'varargs signature');
  CheckStr('a: int = 3',
    FormatParameter(MakeParameter('a',
      pkPositionalOrKeyword, True, JsonInt(3), 'int')),
    'annotated default param');
  CheckStr('c',
    FormatParameter(MakeParameter('c', pkKeywordOnly,
      False, JsonNull, '')), 'kwonly param');
  CheckStr('()', FormatSignature(MakeSignature(
    nil, '')), 'empty signature');

  ResetCatch;
  try
    MakeSignature(
      [MakeParameter('a', pkVarKeyword, False,
        JsonNull, ''),
       MakeParameter('b', pkPositionalOnly, False,
        JsonNull, '')], '');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('wrong parameter order: variadic keyword ' +
    'parameter before positional-only parameter',
    'EInspectValueError', 'order var-kw before pos-only');

  ResetCatch;
  try
    MakeSignature(
      [MakeParameter('a', pkPositionalOrKeyword, False,
        JsonNull, ''),
       MakeParameter('a', pkPositionalOrKeyword, False,
        JsonNull, '')], '');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('duplicate parameter name: ''a''',
    'EInspectValueError', 'duplicate name');

  ResetCatch;
  try
    MakeSignature(
      [MakeParameter('a-b', pkPositionalOrKeyword, False,
        JsonNull, '')], '');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('''a-b'' is not a valid parameter name',
    'EInspectValueError', 'invalid name');

  ResetCatch;
  try
    MakeSignature(
      [MakeParameter('a', pkKeywordOnly, False,
        JsonNull, ''),
       MakeParameter('b', pkPositionalOrKeyword, False,
        JsonNull, '')], '');
  except
    on E: Exception do Capture(E);
  end;
  CheckErr('wrong parameter order: keyword-only ' +
    'parameter before positional or keyword parameter',
    'EInspectValueError', 'order kwonly before pos');

  { predicates over descriptors }
  Check(IsFunctionDesc(MakeCallableDesc('function')),
    'isfunction');
  Check(not IsFunctionDesc(MakeCallableDesc('builtin')),
    'builtin not function');
  Check(IsBuiltinDesc(MakeCallableDesc('builtin')),
    'isbuiltin');
  Check(IsRoutineDesc(MakeCallableDesc('builtin')),
    'isroutine builtin');
  Check(IsRoutineDesc(MakeCallableDesc('function')),
    'isroutine function');
  Check(IsMethodDesc(MakeCallableDesc('boundmethod')),
    'ismethod bound');
  Check(IsClassDesc(MakeCallableDesc('class')), 'isclass');
  Check(IsDataDescriptorDesc(
    MakeCallableDesc('data-descriptor')),
    'isdatadescriptor');
  Check(not IsFunctionDesc(JsonInt(42)), 'int not function');

  { source lines }
  Src :=
    'x = 1' + #10 +
    '@dec' + #10 +
    'def f(a):' + #10 +
    '    return a' + #10 +
    'y = 2' + #10;
  Node := AstParse(Src);
  FuncNode := JsonGet(Node, 'body').Items[1];
  Lines := GetSourceLines(Src, FuncNode, FirstLine);
  Check(FirstLine = 2, 'source first line includes decorator');
  Check(Length(Lines) = 3, 'source line count');
  CheckStr('@dec', Lines[0], 'source decorator line');
  CheckStr('def f(a):', Lines[1], 'source def line');
  CheckStr('    return a', Lines[2], 'source body line');

  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
