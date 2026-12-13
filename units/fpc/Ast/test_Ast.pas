program test_Ast;

{ Console test runner for Ast. Expected values from
  real CPython 3.12 ast.parse/ast.dump probed
  2026-12-13. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, Json, Ast;

type
  TJsonValueArray = array of TJsonValue;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg: string;
  ELineno, EOffset: Integer;
  EClass: string;
  EmptyArr: TJsonValueArray;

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
    AstParse('x = 1', 'single');
  except
    on E: Exception do Capture(E);
  end;
  Check(Caught and (EMsg = 'invalid mode: single'),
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
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.

