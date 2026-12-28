program test_PyEngine;

{ The bridge between Pascal and Python, run on MicroPython. Expected texts
  of Python itself are those of CPython 3.12 unless a comment says that
  MicroPython differs. }

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyTypes, PyErrors, PyEngine, MicroPyEngine, TestKit;

type
  ECashError = class(Exception);
  EDeepCashError = class(ECashError);
  EOtherError = class(Exception);

  { a counter that Python can create, call and iterate over }
  TCounter = class(TPyObject)
    N: Int64;
    class procedure PyDefine(C: TPyClass); override;
    class function PyNew(A: TPyArgs): TPyObject; override;
    function Method(A: TPyArgs): TPyValue; override;
    function GetAttr(const Name: string; out V: TPyValue): Boolean; override;
    function SetAttr(const Name: string; const V: TPyValue): Boolean;
      override;
    function Call(A: TPyArgs): TPyValue; override;
    function Repr: string; override;
    function Unary(Op: TPyOp; out R: TPyValue): Boolean; override;
    function Binary(Op: TPyOp; const Other: TPyValue; Reversed: Boolean;
      out R: TPyValue): Boolean; override;
    function Next(out R: TPyValue): Boolean; override;
    destructor Destroy; override;
  end;

  { a table with rows by number and by slice; nothing else is defined }
  TTable = class(TPyObject)
    Rows: TPyValueArray;
    function GetItem(const Key: TPyValue; out R: TPyValue): Boolean;
      override;
    function SetItem(const Key, V: TPyValue): Boolean; override;
    function DelItem(const Key: TPyValue): Boolean; override;
  end;

  TOutput = class
    Text, Errors: string;
    Lines: TStringArray;
    procedure Take(const S: string);
    procedure TakeError(const S: string);
    function Line(out S: string): Boolean;
    function Hello(A: TPyArgs): TPyValue;
  end;

var
  Py: TMicroPyEngine;
  Out_: TOutput;
  Freed: Integer = 0;
  { the counter with 777 is freed }
  Gone: Boolean = False;

{ ---- the classes ---- }

class procedure TCounter.PyDefine(C: TPyClass);
begin
  C.CanCreate := True;
  C.CanCall := True;
  C.CanIterate := True;
  C.Methods(['add', 'fail', 'same']);
  C.Value('LIMIT', 99);
end;

class function TCounter.PyNew(A: TPyArgs): TPyObject;
var
  R: TCounter;
begin
  A.Bind(['start'], 0);
  R := TCounter.Create;
  R.N := A.Int(0);
  Result := R;
end;

function TCounter.Method(A: TPyArgs): TPyValue;
begin
  case A.Name of
    'add':
      begin
        A.Bind(['by', '*', 'times'], 1);
        Inc(N, A.Int(0) * A.Int(1, 1));
        Result := N;
      end;
    'same':
      Result := PyEngine.PyObj(Self);
  else
    raise ECashError.Create('no money');
  end;
end;

function TCounter.GetAttr(const Name: string; out V: TPyValue): Boolean;
begin
  Result := Name = 'n';
  if Result then
    V := N;
end;

function TCounter.SetAttr(const Name: string; const V: TPyValue): Boolean;
begin
  Result := Name = 'n';
  if Result then
    N := V.AsInt;
end;

function TCounter.Call(A: TPyArgs): TPyValue;
begin
  Result := A.Count;
end;

function TCounter.Repr: string;
begin
  Result := 'Counter(' + IntToStr(N) + ')';
end;

function TCounter.Unary(Op: TPyOp; out R: TPyValue): Boolean;
begin
  Result := True;
  case Op of
    opLen: R := N;
    opNeg: R := -N;
    opBool: R := N <> 0;
    opHash: R := N;
  else
    Result := False;
  end;
end;

function TCounter.Binary(Op: TPyOp; const Other: TPyValue;
  Reversed: Boolean; out R: TPyValue): Boolean;
begin
  Result := Other.Kind = pvInt;
  if Result then
    case Op of
      opAdd: R := N + Other.I;
      opSub:
        if Reversed then
          R := Other.I - N
        else
          R := N - Other.I;
      opEq: R := N = Other.I;
      opLt: R := N < Other.I;
      opGt: R := N > Other.I;
      opContains: R := (Other.I >= 0) and (Other.I < N);
    else
      Result := False;
    end;
end;

function TCounter.Next(out R: TPyValue): Boolean;
begin
  Result := N > 0;
  if Result then
  begin
    R := N;
    Dec(N);
  end;
end;

destructor TCounter.Destroy;
begin
  Inc(Freed);
  if N = 777 then
    Gone := True;
  inherited Destroy;
end;

function TTable.GetItem(const Key: TPyValue; out R: TPyValue): Boolean;
var
  Start, Stop, Step: Int64;
begin
  Result := True;
  if Key.IsSlice(Length(Rows), Start, Stop, Step) then
  begin
    R := PyEngine.PyList([]);
    while ((Step > 0) and (Start < Stop)) or
      ((Step < 0) and (Start > Stop)) do
    begin
      Insert(Rows[Start], R.Items, Length(R.Items));
      Inc(Start, Step);
    end;
  end
  else if (Key.AsInt < 0) or (Key.I >= Length(Rows)) then
    raise EPyIndexError.Create('no such row')
  else
    R := Rows[Key.I];
end;

function TTable.SetItem(const Key, V: TPyValue): Boolean;
begin
  Rows[Key.AsInt] := V;
  Result := True;
end;

function TTable.DelItem(const Key: TPyValue): Boolean;
begin
  Delete(Rows, Key.AsInt, 1);
  Result := True;
end;

procedure TOutput.Take(const S: string);
begin
  Text := Text + S;
end;

procedure TOutput.TakeError(const S: string);
begin
  Errors := Errors + S;
end;

function TOutput.Line(out S: string): Boolean;
begin
  Result := Lines <> nil;
  if Result then
  begin
    S := Lines[0];
    Delete(Lines, 0, 1);
  end;
end;

function TOutput.Hello(A: TPyArgs): TPyValue;
begin
  A.CheckCount(0, 0);
  Text := Text + 'hello';
  Result := PyEngine.PyNone;
end;

{ ---- functions for Python ---- }

function Twice(A: TPyArgs): TPyValue;
begin
  A.CheckCount(1, 1);
  Result := 2 * A.Int(0);
end;

function Area(A: TPyArgs): TPyValue;
begin
  A.Bind(['width', 'height', '*', 'unit'], 2);
  Result := FloatToStr(A.Float(0) * A.Float(1), PyTypes.InvariantFloatSettings)
    + A.Str(2, 'm2');
end;

function Apply(A: TPyArgs): TPyValue;
begin
  Result := A[0].Call([A[1]]);
end;

function ApplyQuietly(A: TPyArgs): TPyValue;
begin
  try
    Result := A[0].Call([A[1]]);
  except
    on E: EPythonError do
      Result := E.TypeName;
  end;
end;

function Fail(A: TPyArgs): TPyValue;
begin
  Result := PyEngine.PyNone;
  case A.Str(0) of
    'convert': Result := StrToInt('zz');
    'key': raise EPyKeyError.Create('k');
    'file': raise EPyFileNotFoundError.Create('nothing there');
    'cash': raise ECashError.Create('no money');
    'deep': raise EDeepCashError.Create('no money at all');
    'other': raise EOtherError.Create('strange');
    'hook': raise EAbort.Create('hooked');
    'zero': raise EDivByZero.Create('Division by zero');
    'memory': raise EOutOfMemory.Create('Out of memory');
  end;
end;

function Echo(A: TPyArgs): TPyValue;
begin
  Result := A[0];
end;

function AbortHook(Engine: TPyEngine; E: Exception;
  out Exc: TPyValue): Boolean;
begin
  Result := E is EAbort;
  if Result then
    Exc := Engine.Builtin('ArithmeticError').Call(['by the hook']);
end;

var
  { what 1 / 0 does in this program before there is an engine: EZeroDivide
    on x86-64, inf on the many Arm processors that raise no exceptions for
    floating-point numbers }
  Division: string;

function Divide: string;
var
  Zero, R: Double;
begin
  Zero := 0;
  try
    R := 1 / Zero;
    if R > 1e308 then
      Result := 'inf'
    else
      Result := 'a number';
  except
    on E: Exception do
      Result := E.ClassName;
  end;
end;

{ 1 / 0 in a function that Python calls }
function Divides(A: TPyArgs): TPyValue;
begin
  Result := Divide;
end;

{ ---- helpers ---- }

{ what Source prints; the exception if there is one }
function Run(const Source: string): string;
begin
  Out_.Text := '';
  try
    Py.Exec(Source);
  except
    on E: EPythonError do
      Out_.Take(E.TypeName + ': ' + E.Message);
  end;
  Result := TrimRight(Out_.Text);
  { as Python writes it, on every system }
  Result := StringReplace(Result, #13, '', [rfReplaceAll]);
end;

procedure Prints(const Name, Source, Expected: string);
begin
  TestKit.CheckStr(Expected, Run(Source), Name);
end;

{ ---- tests ---- }

procedure TestValues;
var
  V, B: TPyValue;
begin
  Py['x'] := 21;
  Py.Exec('y = x * 2');
  TestKit.CheckInt(42, Py['y'].AsInt, 'int');
  TestKit.CheckStr('[1, 2.5, ''h'#$C3#$A9'\n'', b''\x00a'', bytearray(b''x''), (1,), ' +
        '(), {}, None, True, 1180591620717411303424, -9223372036854775808, 0.1, ' +
        '1e+22, 1e-07, -inf]', Py.Eval(
        '[1, 2.5, "h\u00e9\n", b"\0a", bytearray(b"x"), (1,), (), {}, None,' +
        ' True, 2**70, -2**63, 0.1, 1e22, 1e-7, float("-inf")]').Repr,
          'repr of all kinds');
  TestKit.Check(Py.Eval('-2**63').AsInt = Low(Int64), 'smallest Int64');
  TestKit.Check(Py.Eval('2**63-1').AsInt = High(Int64), 'largest Int64');
  V := Py.Eval('2**63');
  TestKit.Check((V.Kind = pvBigInt) and (V.S = '9223372036854775808'),
    'big int');
  Py['big'] := PyEngine.PyIntText('-123456789012345678901234567890');
  Prints('big int to Python', 'print(big + 1)',
    '-123456789012345678901234567889');
  Py['v'] := PyEngine.PyList([1, 2.5, 'a', True, PyEngine.PyNone,
    PyEngine.PyBytes(#0#255), PyEngine.PyTuple([]),
    PyEngine.PyDict(['k', PyEngine.PyList([1])]), Low(Int64)]);
  Prints('values to Python', 'print(v, [type(i).__name__ for i in v])',
    '[1, 2.5, ''a'', True, None, b''\x00\xff'', (), {''k'': [1]}, ' +
    '-9223372036854775808] [''int'', ''float'', ''str'', ''bool'', ' +
    '''NoneType'', ''bytes'', ''tuple'', ''dict'', ''int'']');
  V := Py.Eval('{"a": 1, "b": [2, 3]}');
  TestKit.Check(V.Get('b', B) and (B.Count = 2) and (B.Items[1].AsInt = 3),
    'dict');
  TestKit.Check(not Py.Eval('{"a": 1}').Get('z', V), 'no key');
  TestKit.Check(Py.Eval('3').AsFloat = 3, 'float from int');
  TestKit.Check(Py.Eval('[0]').AsBool and not Py.Eval('""').AsBool, 'truth');
  try
    Py.Eval('"a"').AsInt;
    TestKit.Check(False, 'type error');
  except
    on E: EPyTypeError do
      TestKit.Check(True, 'type error');
  end;
  try
    Py.Eval('2**64').AsInt;
    TestKit.Check(False, 'overflow');
  except
    on E: EPyOverflowError do
      TestKit.Check(True, 'overflow');
  end;
  TestKit.Check(PyEngine.PyEqual(Py.Eval('[1, (2.0, "a"), {1: 2, 3: 4}]'),
        PyEngine.PyList([1.0, PyEngine.PyTuple([2, 'a']),
        PyEngine.PyDict([3, 4, 1, 2])])), 'equal');
  TestKit.Check(not PyEngine.PyEqual(Py.Eval('[1]'), Py.Eval('(1,)')),
    'not equal');
  { a value that is too deep to copy }
  Py.Exec('deep = []'#10'deep.append(deep)');
  try
    V := Py['deep'];
    TestKit.Check(False, 'a list in itself');
  except
    on E: EPyValueError do
      TestKit.Check(True, 'a list in itself');
  end;
  TestKit.Check(Py.HasVar('x') and not Py.HasVar('nothing'), 'has');
end;

procedure TestObjects;
var
  F, V: TPyValue;
begin
  Py.Exec('class P:'#10 +
    '  def __init__(self, x): self.x = x'#10 +
    '  def scaled(self, by, plus=0): return self.x * by + plus'#10 +
    'p = P(5)'#10'def f(a, b=2, *c, **d): return (a, b, c, d)');
  V := Py['p'];
  TestKit.Check(V.Kind = pvRef, 'reference');
  TestKit.CheckStr('P', V.TypeName, 'type name');
  TestKit.CheckInt(5, V.Attr('x').AsInt, 'attribute');
  V.SetAttr('x', 7);
  TestKit.CheckStr('21', V.CallMethod('scaled', [3]).Repr, 'method');
  TestKit.CheckInt(7, Py.Eval('p.x').AsInt, 'object of Python');
  F := Py['f'];
  TestKit.Check(F.Callable and not V.Callable, 'callable');
  TestKit.CheckStr('(1, 2, (), {})', F.Call([1]).Repr, 'call');
  TestKit.CheckStr('(1, 2, (), {''z'': None})', F.CallKw([1], ['z'],
    [PyEngine.PyNone]).Repr, 'call with names');
  TestKit.CheckStr('(1, 2, (3,), {})', Py.Call('f', [1, 2, 3]).Repr,
    'call by name');
  TestKit.CheckInt(6, Py.Call('sum', [PyEngine.PyList([1, 2, 3])])
        .AsInt, 'built-in function');
  TestKit.CheckStr('[0, 1, 4, 9]',
    Py.Eval('(i * i for i in range(4))').ToList.Repr,
    'iterating');
  TestKit.CheckInt(13, Py.Eval('range(10, 20)').Subscript(3).AsInt,
    'subscript');
  TestKit.CheckInt(2, Py.Import('math').CallMethod('floor', [2.5]).AsInt,
    'import');
  Py['same'] := V;
  TestKit.Check(Py.Eval('same is p').AsBool, 'the same object');
  { a reference keeps the object alive without any name in Python }
  Py.Exec('del p, same');
  Py.Collect;
  Py.Exec('junk = [[i] for i in range(20000)]; junk = None');
  Py.Collect;
  TestKit.CheckInt(7, V.Attr('x').AsInt, 'kept');
end;

procedure TestFunctions;
begin
  Py.Func('twice', @Twice);
  Py.Func('area', @Area);
  Py.Func('apply', @Apply);
  Py.Func('quietly', @ApplyQuietly);
  Py.Func('echo', @Echo);
  Py.Func('hello', @Out_.Hello);
  Prints('function', 'print(twice(21))', '42');
  Prints('method of an object', 'print(hello())', 'helloNone');
  Prints('named arguments', 'print(area(2, height=1.5, unit="ft"))', '3ft');
  Prints('default', 'print(area(2, 3))', '6m2');
  Prints('missing argument', 'area(2)',
    'TypeError: area() missing required argument ''height'' (pos 2)');
  Prints('unknown name', 'area(2, 3, colour=1)',
    'TypeError: area() got an unexpected keyword argument ''colour''');
  Prints('wrong type', 'twice("a")',
    'TypeError: twice() argument 1 must be int, not str');
  Prints('Python in Pascal in Python',
    'print(apply(lambda x: x + 1, 4), list(map(twice, [1, 2])))',
    '5 [2, 4]');
  Prints('through both', 'try:'#10 +
    '  apply(lambda x: x / 0, 1)'#10 +
    'except ZeroDivisionError as e:'#10'  print("caught", type(e).__name__)',
    'caught ZeroDivisionError');
  Prints('the same exception', 'err = ValueError("m")'#10 +
    'def r(x): raise err'#10 +
    'try: apply(r, 1)'#10'except ValueError as e: print(e is err, e.args)',
    'True (''m'',)');
  Prints('caught in Pascal', 'print(quietly(lambda x: [][x], 1))',
    'IndexError');
  Prints('echo', 'l = [1, {"a": (2,)}]; g = echo(l)'#10 +
    'print(g == l, g is l, echo(echo) is echo)', 'True False True');
  Prints('deep in both', 'def down(n): return 0 if n == 0 else ' +
    '1 + apply(down, n - 1)'#10'print(down(40))', '40');
end;

procedure TestErrors;
var
  M: TPyModule;
begin
  Prints('syntax', 'x = = 2', 'SyntaxError: invalid syntax');
  Prints('import', 'import nothing',
    'ImportError: no module named ''nothing''');
  try
    Py.Exec('def f():'#10'  return 1/0'#10#10'f()'#10, 'job.py');
    TestKit.Check(False, 'raises');
  except
    on E: EPythonError do
    begin
      TestKit.CheckStr('ZeroDivisionError', E.TypeName, 'type');
      TestKit.CheckStr('ZeroDivisionError', E.PyName, 'name');
      { MicroPython has its own texts }
      TestKit.CheckStr('divide by zero', E.Message, 'text');
      TestKit.CheckStr('Traceback (most recent call last):'#10 +
        '  File "job.py", line 4, in <module>'#10 +
        '  File "job.py", line 2, in f'#10 +
        'ZeroDivisionError: divide by zero'#10, StringReplace(E.Traceback,
          #13, '',
        [rfReplaceAll]), 'traceback');
      Py['e'] := E.Exc;
      TestKit.Check(Py.Eval('isinstance(e, ArithmeticError)').AsBool,
        'object');
    end;
  end;
  Py.Func('fail', @Fail);
  M := Py.Module('cash');
  M.Error('CashError', Py.Builtin('ValueError'), ECashError);
  Prints('own exception', 'import cash'#10 +
    'try: fail("cash")'#10'except cash.CashError as e:'#10 +
    '  print(type(e).__name__, e, isinstance(e, ValueError))',
    'CashError no money True');
  Prints('derived in Pascal', 'fail("deep")', 'CashError: no money at all');
  Prints('of SysUtils', 'fail("convert")',
    'ValueError: "zz" is an invalid integer');
  Prints('KeyError', 'fail("key")', 'KeyError: k');
  Prints('zero', 'fail("zero")', 'ZeroDivisionError: Division by zero');
  Prints('memory', 'fail("memory")', 'MemoryError: Out of memory');
  Prints('any other', 'fail("other")', 'RuntimeError: EOtherError: strange');
  Prints('file', 'try: fail("file")'#10 +
    'except OSError as e: print("OSError", e)', 'OSError nothing there');
  Py.AddErrorHook(@AbortHook);
  Prints('hook', 'fail("hook")', 'ArithmeticError: by the hook');
  Prints('finally', 'try:'#10'  fail("other")'#10'except RuntimeError:'#10 +
    '  print("a")'#10'finally:'#10'  print("b")', 'a'#10'b');
  Prints('exit', 'import sys; sys.exit(3)', 'SystemExit: 3');
end;

procedure TestClasses;
var
  O: TCounter;
  V, Held: TPyValue;
begin
  Py.Module('demo').AddClass(TCounter);
  Py.Exec('import demo'#10'from demo import Counter');
  Prints('create', 'c = Counter(3); print(c, repr(c), c.n, Counter().n)',
    'Counter(3) Counter(3) 3 0');
  Prints('by name', 'print(Counter(start=4))', 'Counter(4)');
  Prints('wrong name', 'Counter(x=1)', 'TypeError: Counter() got an ' +
    'unexpected keyword argument ''x''');
  Prints('method', 'print(c.add(4), c.add(1, times=3), c.n)', '7 10 10');
  Prints('bound method', 'a = c.add; print(a(1))', '11');
  Prints('attribute', 'c.n = 5; print(c.n, c.LIMIT, Counter.LIMIT)',
    '5 99 99');
  Prints('no attribute', 'c.zzz',
    'AttributeError: ''Counter'' object has no attribute ''zzz''');
  Prints('cannot set', 'try: c.zzz = 1'#10 +
    'except AttributeError: print("no")', 'no');
  Prints('operators', 'print(len(c), -c, bool(Counter()), hash(c), c + 1, ' +
    '1 + c, c - 1, 1 - c, c == 5, c != 5, c < 9, c > 9, 4 in c, 5 in c)',
    '5 -5 False 5 6 6 4 -4 True False True False True False');
  Prints('no operator', 'try: c * 2'#10'except TypeError: print("no")',
    'no');
  Prints('call', 'print(c(1, 2, 3))', '3');
  Prints('iterate', 'print([i for i in Counter(3)], sum(Counter(4)))',
    '[3, 2, 1] 10');
  Prints('type', 'print(type(c) is Counter, isinstance(c, Counter), ' +
    'type(c).__name__, isinstance(3, Counter))', 'True True Counter False');
  Prints('identity', 'print(c.same() is c)', 'True');
  Prints('exception in a method', 'try: c.fail()'#10 +
    'except ValueError as e: print(e)', 'no money');
  Prints('method of the class', 'print(Counter.add(c, 2))', '7');
  Prints('wrong self', 'Counter.add(5, 5)',
    'TypeError: add() needs a ''Counter'' object');
  Prints('derived class', 'class D(Counter):'#10 +
    '  def __init__(self, a, b):'#10 +
    '    super().__init__(a)'#10'    self.b = b'#10 +
    '  def both(self): return self.add(self.b)'#10 +
    '  def add(self, x): return super().add(x) * 10'#10 +
    'd = D(4, 2); print(d.both(), d.n, d.b, isinstance(d, Counter), len(d))',
    '60 6 2 True 6');

  { an object that Pascal makes }
  O := TCounter.Create;
  Held := PyEngine.PyObj(O);
  O.N := 8;
  Py['o'] := Held;
  Prints('made in Pascal', 'print(o, o.add(1)); q = o', 'Counter(9) 9');
  TestKit.CheckInt(9, O.N, 'changed by Python');
  TestKit.Check(Py['q'].Obj = O, 'comes back');
  V := Py['d'];
  TestKit.Check(V.Kind = pvRef, 'derived objects are references');

  { when they are freed }
  Freed := 0;
  O.N := 777;
  Py.Exec('o = q = None');
  Py.Collect;
  TestKit.Check(not Gone, 'held by Pascal');
  Held := PyEngine.PyNone;
  TestKit.Check(Gone, 'and then let go');
  Py.Exec('x = [Counter(i) for i in range(500)]; x = 0');
  Py.Exec('def clean(n): return clean(n-1) if n else 0'#10'clean(20)');
  Py.Collect;
  TestKit.Check(Freed > 450, 'freed by Python');

  Py.Module('demo').AddClass(TTable);
  V := PyEngine.PyObj(TTable.Create);
  TTable(V.Obj).Rows := Py.Eval('[10, 20, 30, 40]').Items;
  Py['t'] := V;
  Prints('items', 't[1] = "b"; print(t[0], t[1], t[1:3], t[::-1])'#10 +
    'del t[0]; print(t[0:9])',
    '10 b [''b'', 30] [40, 30, ''b'', 10]'#10'[''b'', 30, 40]');
  Prints('index error', 't[9]', 'IndexError: no such row');
  Prints('cannot create', 'try: type(t)()'#10 +
    'except TypeError: print("no")', 'no');
  Prints('repr of any object', 'print(t)', '<Table object>');
end;

procedure TestModules;
var
  M: TPyModule;
  Dir: string;
  F: TextFile;
begin
  M := Py.Module('tools.text');
  M.Value('SIZE', 10);
  M.Func('twice', @Twice);
  M.Source('def four(x): return twice(twice(x))'#10'_hidden = 1');
  Prints('module', 'from tools.text import four, SIZE'#10 +
    'print(four(SIZE))', '40');
  Py.Module('tools').Value('name', 'the outer one');
  Py.Module('tools').Value('text', M.Module);
  Prints('module in a module',
    'import tools.text'#10'print(tools.text.SIZE, tools.name)',
    '10 the outer one');
  { a built-in module keeps what it has }
  Py.Module('math').Func('twice', @Twice);
  Prints('added to math', 'import math; print(math.twice(4), ' +
    'math.floor(2.5))', '8 2');
  Py.Module('builtins').Value('everywhere', 5);
  Prints('added to builtins', 'print(everywhere)', '5');

  Dir := GetTempDir(False) + 'pyengine_' + IntToStr(GetProcessID);
  CreateDir(Dir);
  CreateDir(Dir + '/pack');
  AssignFile(F, Dir + '/onfile.py');
  Rewrite(F);
  WriteLn(F, 'def f():');
  WriteLn(F, '    return __name__');
  CloseFile(F);
  AssignFile(F, Dir + '/pack/__init__.py');
  Rewrite(F);
  WriteLn(F, 'from .inner import V');
  CloseFile(F);
  AssignFile(F, Dir + '/pack/inner.py');
  Rewrite(F);
  WriteLn(F, 'V = 77');
  CloseFile(F);
  Prints('no files at first', 'import onfile',
    'ImportError: no module named ''onfile''');
  Py.SearchPath := [Dir];
  Prints('file', 'import onfile; print(onfile.f())', 'onfile');
  Prints('package', 'import pack, pack.inner'#10 +
    'print(pack.V, pack.inner.V)', '77 77');
  Prints('modules of the program still there', 'import tools.text as x'#10 +
    'print(x.SIZE)', '10');
  Py.ExecFile(Dir + '/onfile.py');
  TestKit.CheckStr('__main__', Py.Call('f', []).AsStr, 'ExecFile');
  Py.SearchPath := [];
  DeleteFile(Dir + '/onfile.py');
  DeleteFile(Dir + '/pack/__init__.py');
  DeleteFile(Dir + '/pack/inner.py');
  RemoveDir(Dir + '/pack');
  RemoveDir(Dir);
end;

{ what port/core.patch adds to MicroPython }
procedure TestPatches;
begin
  Py.Exec('class T:'#10 +
    '    def __format__(self, spec): return "<" + spec + ">"'#10 +
    '    def __gt__(self, other): return "gt"'#10 +
    '    def __le__(self, other): return "le"'#10 +
    't = T()');
  TestKit.CheckStr('<> <.2f> <x>', Py.Eval('f"{t} {t:.2f} " + ' +
    '"{:x}".format(t)').AsStr, '__format__');
  TestKit.CheckStr('gt le', Py.Eval('(1 < t) + " " + (1 >= t)').AsStr,
    'reflected comparisons');
  Py.Exec('class A(ZeroDivisionError, KeyError): pass'#10 +
    'def f(kind):'#10 +
    '    try: raise A("m")'#10 +
    '    except kind as e: return e.args[0]');
  TestKit.CheckStr('mm', Py.Eval('f(KeyError) + f(ArithmeticError)').AsStr,
    'an exception with two built-in bases');
end;

procedure TestStreams;
begin
  Out_.Lines := ['Ann', '7'];
  Py.OnInput := @Out_.Line;
  Py.OnErrorOutput := @Out_.TakeError;
  Prints('input', 'n = input("name? "); print(n * int(input()))',
    'name? AnnAnnAnnAnnAnnAnnAnn');
  Prints('end of input', 'try: input()'#10'except EOFError: print("end")',
    'end');
  Py.Exec('import sys; print("bad", file=sys.stderr); ' +
    'sys.stdout.write("x")');
  TestKit.CheckStr('bad', TrimRight(Out_.Errors), 'stderr');
end;

type
  TWorker = class(TThread)
    Total: Int64;
    procedure Execute; override;
  end;
  TStopper = class(TThread)
    procedure Execute; override;
  end;

procedure TWorker.Execute;
var
  I: Integer;
  V: TPyValue;
begin
  for I := 1 to 300 do
  begin
    V := Py.Call('work', [I]);
    Inc(Total, V.Attr('v').AsInt);
  end;
end;

procedure TStopper.Execute;
begin
  { again and again, because the code may not have started yet }
  repeat
    Sleep(20);
    Py.Interrupt;
  until Terminated;
end;

procedure TestThreads;
var
  W: array[0..2] of TWorker;
  S: TStopper;
  I: Integer;
begin
  Py.Exec('class W: pass'#10'def work(n):'#10'  w = W(); w.v = 2 * n'#10 +
    '  w.junk = [str(i) for i in range(20)]'#10'  return w');
  for I := 0 to High(W) do
    W[I] := TWorker.Create(False);
  for I := 0 to High(W) do
  begin
    W[I].WaitFor;
    TestKit.CheckInt(90300, W[I].Total, 'thread ' + IntToStr(I));
    W[I].Free;
  end;
  S := TStopper.Create(False);
  Prints('interrupt', 'while True: pass', 'KeyboardInterrupt:');
  S.Terminate;
  S.WaitFor;
  S.Free;
  { one that came late }
  Run('for i in range(1000): pass');
  Prints('goes on', 'print(1)', '1');
end;

procedure TestLimits;
begin
  Prints('recursion', 'def r(n): return r(n + 1)'#10 +
    'try: r(0)'#10'except RuntimeError: print("too deep")', 'too deep');
  Prints('recursion through Pascal', 'def r(n): return apply(r, n + 1)'#10 +
    'try: r(0)'#10'except RuntimeError: print("too deep")', 'too deep');
  Prints('memory', 'a = []'#10'try:'#10'  while True: a.append(' +
    'bytearray(100000))'#10'except MemoryError:'#10'  a = None'#10 +
    '  print("full")', 'full');
  Prints('works on', 'print(len([0] * 1000))', '1000');
  { Python computes without exceptions of the processor; Pascal keeps its }
  Prints('infinity', 'print(1e308 * 10, float("inf") - float("inf"))',
    'inf nan');
  Py.Func('divides', @Divides);
  Prints('in a function', 'print(divides())', Division);
  try
    Py.Exec('1/0');
  except
    on E: EPythonError do
      ;
  end;
  TestKit.CheckStr(Division, Divide, 'afterwards');
end;

procedure TestEngines;
var
  Old: TPyValue;
  I: Integer;
begin
  try
    TMicroPyEngine.Create.Free;
    TestKit.Check(False, 'one at a time');
  except
    on E: EPyRuntimeError do
      TestKit.Check(True, 'one at a time');
  end;
  Py.Exec('def f(): pass');
  Old := Py['f'];
  Freed := 0;
  Py.Exec('import demo; c = demo.Counter(1)');
  FreeAndNil(Py);
  TestKit.Check(Freed > 0, 'objects go with the engine');
  try
    Old.Call([]);
    TestKit.Check(False, 'old reference');
  except
    on E: EPyRuntimeError do
      TestKit.Check(True, 'old reference');
  end;
  for I := 1 to 3 do
  begin
    Py := TMicroPyEngine.Create(65536, 1000000);
    TestKit.Check(not Py.HasVar('f') and
        (Py.Eval('len(str(2**1000))').AsInt = 302), 'a new one ' +
          IntToStr(I));
    try
      Py['z'] := Old;
      TestKit.Check(False, 'of another engine');
    except
      on E: EPyRuntimeError do
        TestKit.Check(True, 'of another engine');
    end;
    FreeAndNil(Py);
  end;
end;

begin
  Division := Divide;
{$IFDEF CPUX86_64}
  TestKit.CheckStr('EZeroDivide', Division, 'division in Pascal');
{$ENDIF}
  Out_ := TOutput.Create;
  Py := TMicroPyEngine.Create(65536, 16 * 1024 * 1024);
  Py.OnOutput := @Out_.Take;
  TestKit.Check(Pos('MicroPython 1.', Py.Version) = 1, 'version');
  TestValues;
  TestObjects;
  TestFunctions;
  TestErrors;
  TestClasses;
  TestModules;
  TestPatches;
  TestStreams;
  TestThreads;
  TestLimits;
  TestEngines;
  Out_.Free;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
