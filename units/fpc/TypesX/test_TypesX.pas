program test_TypesX;

{ Console test runner for TypesX. The steps of typesx_goldens.inc have
  the answers of real CPython 3.12 (src/typesx_goldens.py); the functions
  of their module that call `native` are written in Pascal here.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, PyErrors, Json, TestKit, ServerKit, PyObjects, Abc,
  Typing, TypesX;

{$I typesx_goldens.inc}

const
  DIR = '/tmp/types_goldens';

var
  NsMod: TPyObj = nil;
  Extra: TPyNamespace;

{ ---- the functions of the module m ---- }

function Pairs(const Kw: TPyNamespace): TPyObj;
var
  I, J, Best: Integer;
  Used: array of Boolean;
  Items: TPyObjArray;
begin
  { tuple(sorted(kwds.items())) }
  Used := nil;
  SetLength(Used, Length(Kw.Names));
  Items := nil;
  for I := 0 to High(Kw.Names) do
  begin
    Best := -1;
    for J := 0 to High(Kw.Names) do
      if not Used[J] and ((Best < 0) or (Kw.Names[J] < Kw.Names[Best])) then
        Best := J;
    Used[Best] := True;
    AddObj(Items, PyTupleOf(TPyObjArray.Create(PyStr(Kw.Names[Best]),
      Kw.Objs[Best])));
  end;
  Result := PyTupleOf(Items);
end;

function Call(const Name: string; const Args: TPyObjArray;
  const Kw: TPyNamespace): TPyObj;
begin
  Result := PyTupleOf(TPyObjArray.Create(PyStr(Name), PyTupleOf(Args),
    Pairs(Kw)));
end;

function NGet(const Args: TPyObjArray; const Kw: TPyNamespace): TPyObj;
begin
  Result := Call('nget', Args, Kw);
end;

function NGet2(const Args: TPyObjArray; const Kw: TPyNamespace): TPyObj;
begin
  Result := Call('nget2', Args, Kw);
end;

function NAbs(const Args: TPyObjArray; const Kw: TPyNamespace): TPyObj;
begin
  Result := Call('nabs', Args, Kw);
end;

function NSetter(const Args: TPyObjArray; const Kw: TPyNamespace): TPyObj;
begin
  PyCheckArgs('nset', Args, Kw, ['self', 'value'], 2, False);
  Result := nil;
  raise EPyValueError.Create('nset ' + PyRepr(Args[1]));
end;

function NDel(const Args: TPyObjArray; const Kw: TPyNamespace): TPyObj;
begin
  PyCheckArgs('ndel', Args, Kw, ['self'], 1, False);
  Result := nil;
  raise EPyValueError.Create('ndel');
end;

function E1Entries(const Args: TPyObjArray;
  const Kw: TPyNamespace): TPyObj;
begin
  PyCheckArgs('__mro_entries__', Args, Kw, ['self', 'bases'], 2, False);
  Result := PyTupleOf(TPyObjArray.Create(PyGetAttr(NsMod, 'A'),
    PyGetAttr(NsMod, 'B')));
end;

function E0Entries(const Args: TPyObjArray;
  const Kw: TPyNamespace): TPyObj;
begin
  PyCheckArgs('__mro_entries__', Args, Kw, ['self', 'bases'], 2, False);
  Result := PyTupleOf(nil);
end;

function EBadEntries(const Args: TPyObjArray;
  const Kw: TPyNamespace): TPyObj;
begin
  PyCheckArgs('__mro_entries__', Args, Kw, ['self', 'bases'], 2, False);
  Result := PyData(JsonInt(1));
end;

function MetaPrepare(const Args: TPyObjArray;
  const Kw: TPyNamespace): TPyObj;
var
  Ns: TPyNamespace;
begin
  Ns := Default(TPyNamespace);
  NsSet(Ns, 'prepared', PyTupleOf(TPyObjArray.Create(
    PyGetAttr(Args[0], '__name__'), Args[1], Args[2], Pairs(Kw))));
  Result := PyDictOf(Ns);
end;

function MetaPrepareBad(const Args: TPyObjArray;
  const Kw: TPyNamespace): TPyObj;
begin
  Result := PyData(JsonInt(1 + 0 * (Length(Args) + Length(Kw.Names))));
end;

function MetaNew(const Args: TPyObjArray; const Kw: TPyNamespace): TPyObj;
var
  Bases: TPyObjArray;
begin
  if Length(Kw.Names) > 3 then
    raise Exception.Create('too many keywords');
  Bases := nil;
  if Args[2].Kind = okTuple then
    Bases := Args[2].Items;
  Result := PyNewClass(Args[1].Value.StringValue, Bases, Args[3].Dict, 'm',
    Args[0]);
end;

function InitSub(const Args: TPyObjArray; const Kw: TPyNamespace): TPyObj;
begin
  NsSet(Args[0].Dict, 'seen', Pairs(Kw));
  Result := PyNone;
end;

procedure SetNative(const Owner, Name: string; Func: TPyNativeFunc);
var
  O, F: TPyObj;
begin
  O := NsMod;
  if Owner <> '' then
    O := PyGetAttr(NsMod, Owner);
  if not NsFind(O.Dict, Name, F) then
    raise Exception.Create('no ' + Name);
  if F.Kind = okClassMethod then
    F := F.Func;
  F.Native := Func;
end;

procedure SetNatives;
begin
  SetNative('', 'nget', @NGet);
  SetNative('', 'nget2', @NGet2);
  SetNative('', 'nabs', @NAbs);
  SetNative('', 'nset', @NSetter);
  SetNative('', 'ndel', @NDel);
  SetNative('E1', '__mro_entries__', @E1Entries);
  SetNative('E0', '__mro_entries__', @E0Entries);
  SetNative('EBad', '__mro_entries__', @EBadEntries);
  SetNative('PrepMeta', '__prepare__', @MetaPrepare);
  SetNative('PrepMeta', '__new__', @MetaNew);
  SetNative('PrepBad', '__prepare__', @MetaPrepareBad);
  SetNative('Init', '__init_subclass__', @InitSub);
end;

{ ---- the steps ---- }

function BoolRepr(B: Boolean): string;
begin
  if B then
    Result := 'True'
  else
    Result := 'False';
end;

function Ev(const S: string): TPyObj;
begin
  Result := PyEval(S, NsMod);
end;

procedure Fill(Ns: TPyObj);
var
  I: Integer;
begin
  for I := 0 to High(Extra.Names) do
    NsSet(Ns.Dict, Extra.Names[I], Extra.Objs[I]);
end;

{ the sorted names of vars(O) }
function VarNames(O: TPyObj): string;
var
  Names: TStringArray;
  I, J: Integer;
  S: string;
begin
  Names := nil;
  for S in O.Dict.Names do
    if (S <> '__doc__') and (S <> '__module__') then
      AddStr(Names, S);
  for I := 1 to High(Names) do
    for J := I downto 1 do
      if Names[J] < Names[J - 1] then
      begin
        S := Names[J];
        Names[J] := Names[J - 1];
        Names[J - 1] := S;
      end;
  Result := JoinStr(Names, ' ');
end;

function Step(const Verb: string; const A: TStringArray): string;
var
  O: TPyObj;
begin
  Result := '';
  if Verb = 'module' then
  begin
    NsMod := PyLoadModule(A[0], DIR + '/' + A[0] + '.py', A[1]);
    SetNatives;
  end
  else if Verb = 'eval' then
    Result := PyRepr(Ev(A[0]))
  else if Verb = 'set' then
    NsSet(NsMod.Dict, A[0], Ev(A[1]))
  else if Verb = 'attr' then
    Result := PyRepr(PyGetAttr(Ev(A[0]), A[1]))
  else if Verb = 'eq' then
    Result := BoolRepr(TypesEq(Ev(A[0]), Ev(A[1])))
  else if Verb = 'is' then
    Result := BoolRepr(Ev(A[0]) = Ev(A[1]))
  else if Verb = 'type' then
    Result := PyRepr(PyTypeOf(Ev(A[0])))
  else if Verb = 'isinst' then
    Result := BoolRepr(PyIsInstance(Ev(A[0]), Ev(A[1])))
  else if Verb = 'issub' then
    Result := BoolRepr(PyIsSubclass(Ev(A[0]), Ev(A[1])))
  else if Verb = 'vars' then
    Result := VarNames(Ev(A[0]))
  else if Verb = 'newclass' then
  begin
    O := TypesMappingProxy(Ev(A[4]));
    O := PyCall(PyGetAttr(O, 'copy'), nil, Default(TPyNamespace));
    Extra := O.Dict;
    O := TypesNewClass(Ev(A[1]).Value.StringValue, Ev(A[2]), Ev(A[3]),
      @Fill);
    NsSet(NsMod.Dict, A[0], O);
    Result := PyRepr(O);
  end
  else if Verb = 'item' then
    Result := PyRepr(TypesProxyItem(Ev(A[0]), A[1]))
  else
    raise Exception.Create('unknown verb ' + Verb);
end;

{ the Pascal API, and what a script cannot show }
procedure TestApi;
var
  M, D, P, C, Meta, Ns, Kw: TPyObj;
begin
  M := TypesModule;
  Check(M = PyModule('types'), 'the module');
  { a mappingproxy shows its dict as it is now }
  D := PyDictOf(Default(TPyNamespace));
  P := TypesMappingProxy(D);
  CheckInt(0, TypesProxyLen(P), 'an empty proxy');
  NsSet(D.Dict, 'k', PyStr('v'));
  CheckStr('mappingproxy({''k'': ''v''})',
    PyRepr(P), 'a live proxy');
  Check(TypesProxyContains(P, 'k'), 'k in proxy');
  Check(not TypesProxyContains(P, 'x'), 'x not in proxy');
  CheckStr('''v''',
    PyRepr(TypesProxyItem(P, 'k')), 'proxy[k]');
  { a namespace that holds itself }
  C := TypesSimpleNamespace(D.Dict);
  NsSet(C.Dict, 'me', C);
  CheckStr('namespace(k=''v'', me=namespace(...))',
    PyRepr(C), 'a namespace in itself');
  CheckStr('<module ''mod''>',
    PyRepr(TypesNewModule('mod')), 'a module');
  CheckStr('<bound method coroutine of {''k'': ''v''}>',
    PyRepr(TypesMethod(PyGetAttr(M, 'coroutine'), D)), 'a method');
  CheckStr('{''k'': ''v''}',
    PyRepr(PyGetAttr(TypesCell(D), 'cell_contents')), 'a cell');
  CheckStr('list[int]',
    PyRepr(TypesGenericAlias(PyGetAttr(PyBuiltins, 'list'),
    PyGetAttr(PyBuiltins, 'int'))), 'an alias');
  TypesPrepareClass('C', PyTupleOf(nil), PyNone, Meta, Ns, Kw);
  Check((Meta = PyTypeClass) and (Length(Ns.Dict.Names) = 0) and
    (Length(Kw.Dict.Names) = 0), 'prepare_class');
  { everything works again after a reset }
  PyObjectsReset;
  CheckStr('<class ''types.C''>',
    PyRepr(TypesNewClass('C', PyTupleOf(nil), PyNone)), 'after a reset');
end;

begin
  KitRun(STEPS, @Step);
  PyObjectsReset;
  TestApi;
  PyObjectsReset;
  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
