program test_PyObjects;

{ Console test runner for PyObjects: a module loaded from source, its
  attributes, MRO and reprs, the built-ins, eval and the AttributeError
  messages. The expected values are what CPython 3.12 printed for the
  same module (2026-12-23), with addresses written 0x?. The Inspect
  goldens exercise the model much further. Exits 0 on success, 1 on
  failure. }

{$mode objfpc}{$H+}

uses
  SysUtils, PyTypes, PyErrors, Json, TestKit, PyObjects;

const
  SRC = 'import abc' + #10 +
    'class A:' + #10 +
    '    """Doc A."""' + #10 +
    '    x = 1' + #10 +
    '    def m(self, a, b=2): pass' + #10 +
    '    @classmethod' + #10 +
    '    def c(cls): pass' + #10 +
    '    @staticmethod' + #10 +
    '    def s(): pass' + #10 +
    '    @property' + #10 +
    '    def p(self): return 1' + #10 +
    'class B(A): pass' + #10 +
    'class C(A): pass' + #10 +
    'class D(B, C): pass' + #10 +
    'class X(abc.ABC):' + #10 +
    '    @abc.abstractmethod' + #10 +
    '    def run(self): pass' + #10 +
    'def f(a: int = 1) -> str: pass' + #10;

var
  M: TPyObj;

function Path(const P: string): TPyObj;
var
  Parts: TStringArray;
  I: Integer;
begin
  Parts := P.Split(['.']);
  if Parts[0] = 'mo' then
    Result := M
  else
    Result := PyBuiltins;
  for I := 1 to High(Parts) do
    if Parts[I] = '()' then
      Result := PyNewInstance(Result)
    else
      Result := PyGetAttr(Result, Parts[I]);
end;

procedure CheckRepr(const P, Want: string);
begin
  CheckStr(Want, PyRepr(Path(P)), 'repr ' + P);
end;

procedure CheckAttrError(const P, Want: string);
begin
  try
    Path(P);
    Check(False, 'AttributeError ' + P);
  except
    on E: EPyAttributeError do
      CheckStr(Want, E.Message, 'AttributeError ' + P);
  end;
end;

procedure TestModel;
var
  Mro: TPyObjArray;
  Names: string;
  I: Integer;
begin
  M := PyLoadModule('mo', '/tmp/pyo/mo.py', SRC);
  Check(PyModule('mo') = M, 'sys.modules');
  Mro := ComputeMro(Path('mo.D'));
  Names := '';
  for I := 0 to High(Mro) do
    Names := Names + Mro[I].QualName + ' ';
  CheckStr('D B C A object ', Names, 'C3 MRO');
  CheckRepr('mo.A', '<class ''mo.A''>');
  CheckRepr('mo.A.m', '<function A.m at 0x?>');
  CheckRepr('mo.A.().m', '<bound method A.m of <mo.A object at 0x?>>');
  CheckRepr('mo.A.c', '<bound method A.c of <class ''mo.A''>>');
  CheckRepr('mo.A.s', '<function A.s at 0x?>');
  CheckRepr('mo.f', '<function f at 0x?>');
  CheckRepr('mo', '<module ''mo'' from ''/tmp/pyo/mo.py''>');
  CheckRepr('builtins.len', '<built-in function len>');
  CheckRepr('builtins.dict.get', '<method ''get'' of ''dict'' objects>');
  CheckRepr('builtins.list.().append',
    '<built-in method append of list object at 0x?>');
  CheckRepr('builtins.object.__init__',
    '<slot wrapper ''__init__'' of ''object'' objects>');
  CheckRepr('builtins.int.real', '<attribute ''real'' of ''int'' objects>');
  CheckRepr('mo.f.__annotations__',
    '{''a'': <class ''int''>, ''return'': <class ''str''>}');
  CheckRepr('mo.f.__defaults__', '(1,)');
  CheckRepr('mo.A.__doc__', '''Doc A.''');
  CheckRepr('mo.D.__bases__', '(<class ''mo.B''>, <class ''mo.C''>)');
  CheckRepr('mo.A.x', '1');
  Check(Path('mo.X').HasAbstractMethods and
    (Length(Path('mo.X').AbstractMethods) = 1) and
    (Path('mo.X').AbstractMethods[0] = 'run'), '__abstractmethods__');
  CheckAttrError('mo.A.zz', 'type object ''A'' has no attribute ''zz''');
  CheckAttrError('mo.A.().zz', '''A'' object has no attribute ''zz''');
  CheckAttrError('mo.zz', 'module ''mo'' has no attribute ''zz''');
  CheckStr('typing.Optional[int]', PyRepr(PyEval('Optional[int]',
    PyModule('typing'))), 'eval of a typing form');
  CheckStr('list[int]', PyRepr(PyEval('list[int]')), 'eval of an alias');
  Check(PyCallable(Path('mo.A')) and not PyCallable(Path('mo.A.x')),
    'callable');
  Check(PyIsKeyword('def') and not PyIsKeyword('x'), 'iskeyword');
  Check(PyIsIdentifier('_a1') and not PyIsIdentifier('1a'), 'isidentifier');
  try
    PyLoadModule('bad', '/tmp/pyo/bad.py', 'while True: pass' + #10);
    Check(False, 'a loop is not run');
  except
    on EPyObjectsError do
      Check(True, 'a loop is not run');
  end;
end;

begin
  TestModel;
  PyObjectsReset;
  Check(PyModule('mo') = nil, 'reset forgets the modules');
  WriteLn('passed: ', TestKit.PassCount, ' failed: ', TestKit.FailCount);
  if TestKit.FailCount > 0 then
    Halt(1);
end.
