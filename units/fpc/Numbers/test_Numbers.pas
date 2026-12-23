program test_Numbers;

{ Console test runner for Numbers. The steps of numbers_goldens.inc
  have the answers of real CPython 3.12 (src/numbers_goldens.py): the
  classes of the tower (reprs, docstrings, MROs, namespaces, abstract
  methods, object() of them), subclasses and registered classes in a
  module the object model runs, issubclass with built-in types, and
  isinstance with values. The checks of the Pascal API are from
  CPython 3.12 numbers probed 2026-12-12. Exits 0 on success, 1 on
  failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyErrors, Json, StringX, TestKit, ServerKit, PyObjects, Abc,
  Numbers;

{$I numbers_goldens.inc}

const
  DIR = '/tmp/numbers_goldens';

type
  TMyIntegral = class(TIntegral)
  end;
  TMyReal = class(TReal)
  end;
  TUnrelated = class
  end;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(TestKit.PassCount)
  else
  begin
    Inc(TestKit.FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

{ ---- the steps ---- }

function Resolve(const Path: string): TPyObj;
var
  Parts: TStringArray;
  I: Integer;
begin
  Parts := Path.Split(['.']);
  if Parts[0] = 'builtins' then
    Result := PyBuiltins
  else
    Result := PyModule(Parts[0]);
  if Result = nil then
    raise EPyKeyError.Create(PythonReprStr(Parts[0]));
  for I := 1 to High(Parts) do
    Result := PyGetAttr(Result, Parts[I]);
end;

function BoolRepr(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

procedure Sort(var A: TStringArray);
var
  I, J: Integer;
  T: string;
begin
  for I := 1 to High(A) do
  begin
    T := A[I];
    J := I - 1;
    while (J >= 0) and (A[J] > T) do
    begin
      A[J + 1] := A[J];
      Dec(J);
    end;
    A[J + 1] := T;
  end;
end;

function StrList(const A: TStringArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(A) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PythonReprStr(A[I]);
  end;
  Result := Result + ']';
end;

function Step(const Verb: string; const A: TStringArray): string;
var
  Mro: TPyObjArray;
  Names: TStringArray;
  C, V: TPyObj;
  I: Integer;
begin
  Result := '';
  if Verb = 'module' then
    PyLoadModule(A[0], DIR + '/' + A[0] + '.py', A[1])
  else if Verb = 'issub' then
    Result := BoolRepr(PyIsSubclass(Resolve(A[0]), Resolve(A[1])))
  else if Verb = 'isinst' then
    Result := BoolRepr(PyIsInstance(Resolve(A[0]), Resolve(A[1])))
  else if Verb = 'abstracts' then
    Result := StrList(AbcAbstractMethods(Resolve(A[0])))
  else if Verb = 'new' then
    PyNewInstance(Resolve(A[0]))
  else if Verb = 'repr' then
    Result := PyRepr(Resolve(A[0]))
  else if Verb = 'doc' then
    Result := PyRepr(PyGetAttr(Resolve(A[0]), '__doc__'))
  else if Verb = 'mro' then
  begin
    Mro := ComputeMro(Resolve(A[0]));
    Names := nil;
    for I := 0 to High(Mro) do
      AddStr(Names, Mro[I].QualName);
    Result := string.Join(' ', Names);
  end
  else if Verb = 'attrs' then
  begin
    C := Resolve(A[0]);
    Names := nil;
    for I := 0 to High(C.Dict.Names) do
      if not InStrs(['__module__', '__doc__', '__abstractmethods__',
        '_abc_impl'], C.Dict.Names[I]) then
        AddStr(Names, C.Dict.Names[I]);
    Sort(Names);
    Result := string.Join(' ', Names);
  end
  else if Verb = 'abstract' then
  begin
    if not NsFind(Resolve(A[0]).Dict, A[1], V) then
      raise EPyKeyError.Create(PythonReprStr(A[1]));
    Result := BoolRepr(PyIsAbstract(V));
  end
  else
    raise Exception.Create('unknown verb ' + Verb);
end;

procedure TestPascalApi;
begin

  { class hierarchy }
  Check(IsComplexClass(TIntegral), 'integral is complex golden');
  Check(IsRealClass(TRational), 'rational is real golden');
  Check(IsNumberClass(TComplex), 'complex is number golden');
  Check(IsIntegralClass(TIntegral), 'integral self golden');
  Check(not IsIntegralClass(TReal), 'real not integral golden');
  Check(not IsNumberClass(TUnrelated), 'unrelated golden');
  Check(not IsNumberClass(nil), 'nil class golden');

  { virtual registration }
  RegisterNumberVirtual(TReal, TMyReal);
  Check(IsRealClass(TMyReal), 'registered real golden');
  Check(IsNumberClass(TMyReal), 'registered real is number golden');
  Check(not IsIntegralClass(TMyReal), 'registered real not integral golden');
  RegisterNumberVirtual(TIntegral, TMyIntegral);
  Check(IsIntegralClass(TMyIntegral), 'registered integral golden');
  Check(IsRationalClass(TMyIntegral), 'registered integral rational golden');

  { value checks }
  Check(IsIntegralValue(JsonInt(5)), 'int integral golden');
  Check(IsIntegralValue(JsonBool(True)), 'bool integral golden');
  Check(not IsIntegralValue(JsonNumber(2.5)), 'float not integral golden');
  Check(IsRealValue(JsonNumber(2.5)), 'float real golden');
  Check(not IsRationalValue(JsonNumber(2.5)), 'float not rational golden');
  Check(IsRationalValue(JsonInt(3)), 'int rational golden');
  Check(IsComplexValue(JsonNumber(2.5)), 'float complex golden');
  Check(IsNumberValue(JsonBool(False)), 'bool number golden');
  Check(not IsNumberValue(JsonString('x')), 'str not number golden');
  Check(not IsNumberValue(JsonNull), 'none not number golden');
  Check(not IsRealValue(JsonArray([])), 'list not real golden');

end;

begin
  KitRun(STEPS, @Step);
  TestPascalApi;
  WriteLn('passed: ', TestKit.PassCount, ' failed: ', TestKit.FailCount);
  if TestKit.FailCount > 0 then
    Halt(1);
end.
